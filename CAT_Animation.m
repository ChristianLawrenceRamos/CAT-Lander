function CAT_Animation(R,P,cfg)
% CAT_ANIMATION V3.3 Phase 1
% CAT-Lander Lunar Flight Simulator
% AE 267 - Space Propulsion Systems
%
% Replays existing numerical simulation data.
% Does not modify propulsion or guidance physics.

%% 1. DEFAULT CONFIGURATION

if nargin<3
    cfg = struct;
end

defaults.fps = 30;
defaults.playbackSpeed = 1;
defaults.cameraMode = 1;
defaults.enableDetails = true;
defaults.showTrajectory = false;
defaults.showDescentProfile = true;
defaults.profileMode = 'side'; % side | isometric
defaults.showCameraInset = true;
defaults.cameraModeInset = 7; % engine close-up
defaults.profileZoom = 'full'; % full | approach
defaults.showLandingZone = true;
defaults.showIdentification = false;
defaults.exportFPS = 30;
defaults.exportSpeed = 1;

%% V1.3 PROPULSION VISUAL EFFECTS

defaults.showExhaust = true;
defaults.showThrustVector = true;
defaults.showExhaustParticles = true;
defaults.showDust = true;
defaults.showShadow = true;

defaults.exhaustIntensity = 1.0;
defaults.exhaustParticleCount = 150;
defaults.enableScenarioLibrary = true;
defaults.exportFolder = fullfile('Results','V33_Replay');
defaults.presentation = false;

defaults.dustIntensity = 1.0;
defaults.dustParticleCount = 250;
defaults.dustActivationAltitude = 18;
defaults.probeSeek = nan;
defaults.probeScreenshot = '';
defaults.probeAutoClose_s = nan;

names = fieldnames(defaults);

for k = 1:numel(names)

    name = names{k};

    if ~isfield(cfg,name)
        cfg.(name) = defaults.(name);
    end

end

assert(cfg.fps>0);
assert(cfg.playbackSpeed>0);

%% 2. PREPARE TRAJECTORY

% Kinematic states stay linear.
% Thrust, throttle, health and the failure flag use
% previous-neighbor interpolation so a thrust jump
% is not smeared across the failure sample.

library = CAT_ScenarioRegistry('menu',P,R,cfg.enableScenarioLibrary);

scenarioIndex = 1;
A = CAT_Replay('build',R);
meta = library(scenarioIndex).meta;
active = CAT_Replay('describe',P,R,meta);
pathX = zeros(numel(R.time),1);
pathY = pathX;
if isfield(R,'x')
    pathX = R.x(:);
end
if isfield(R,'y')
    pathY = R.y(:);
end
t = A.time;
tStart = t(1);
tEnd = t(end);
duration = tEnd-tStart;

assert(duration>0);

%% 3. COLOR PALETTE

bg = [0.025 0.035 0.050];

panelColor = [0.045 0.065 0.090];

primary = [0.88 0.94 0.98];

secondary = [0.48 0.60 0.70];

cyan = [0.25 0.85 0.95];

green = [0.30 0.90 0.55];

red = [1.00 0.35 0.30];

%% 4. MAIN WINDOW

fig = figure( ...
    'Name','CAT-Lander | Flight Simulator V3.3', ...
    'Color',bg, ...
    'NumberTitle','off', ...
    'MenuBar','none', ...
    'ToolBar','none', ...
    'WindowState','maximized');

%% 5. HEADER

header = uipanel(fig, ...
    'Units','normalized', ...
    'Position',[0 0.915 1 0.085], ...
    'BackgroundColor',panelColor, ...
    'BorderType','none');

uicontrol(header, ...
    'Style','text', ...
    'Units','normalized', ...
    'Position',[0.01 0.52 0.28 0.40], ...
    'String','CAT-LANDER / LUNAR FLIGHT SIMULATOR', ...
    'BackgroundColor',panelColor, ...
    'ForegroundColor',primary, ...
    'FontSize',12, ...
    'FontWeight','bold', ...
    'HorizontalAlignment','left');

scenarioMenu = uicontrol(header, ...
    'Style','popupmenu', ...
    'Units','normalized', ...
    'Position',[0.30 0.48 0.38 0.42], ...
    'String',{library.label}, ...
    'Value',1, ...
    'Callback',@changeScenario);

scenarioStatus = uicontrol(header, ...
    'Style','text', ...
    'Units','normalized', ...
    'Position',[0.01 0.06 0.28 0.42], ...
    'String',scenarioStatusText(library), ...
    'BackgroundColor',panelColor, ...
    'ForegroundColor',secondary, ...
    'FontSize',9, ...
    'FontWeight','bold', ...
    'HorizontalAlignment','left');

missionLabel = uicontrol(header, ...
    'Style','text', ...
    'Units','normalized', ...
    'Position',[0.69 0.12 0.30 0.76], ...
    'String',active.header, ...
    'BackgroundColor',panelColor, ...
    'ForegroundColor',cyan, ...
    'FontSize',9, ...
    'FontWeight','bold', ...
    'HorizontalAlignment','right');

%% 6. TELEMETRY + DESCENT PROFILE (LEFT HUD)

telemetryPanel = uipanel(fig, ...
    'Units','normalized', ...
    'Position',[0.008 0.37 0.225 0.535], ...
    'BackgroundColor',panelColor, ...
    'BorderType','none');

H = CAT_Telemetry(telemetryPanel);

profilePanel = uipanel(fig, ...
    'Units','normalized', ...
    'Position',[0.008 0.105 0.225 0.255], ...
    'BackgroundColor',panelColor, ...
    'ForegroundColor',cyan, ...
    'Title','','FontWeight','bold', ...
    'BorderType','line','HighlightColor',[0.25 0.35 0.45]);

%% 7. DEDICATED FLIGHT VIEWPORT

viewport = uipanel(fig, ...
    'Units','normalized', ...
    'Position',[0.24 0.105 0.752 0.80], ...
    'BackgroundColor',[0 0 0], ...
    'BorderType','none');

ax = axes(viewport, ...
    'Units','normalized', ...
    'Position',[0 0 1 1], ...
    'Color',[0 0 0], ...
    'Clipping','on', ...
    'HandleVisibility','on');

hold(ax,'on');

axis(ax,'equal');
axis(ax,'vis3d');
axis(ax,'off');

%% 8. GENERATE TERRAIN

fprintf('Generating lunar environment...\n');

T = CAT_Terrain(ax);

if ~cfg.showLandingZone
    set(T.markings,'Visible','off');
end

%% 9. GENERATE SPACECRAFT

fprintf('Generating spacecraft...\n');

L = CAT_Geometry(ax);

if cfg.enableDetails
    CAT_Geometry_Details(L);
end

if ~cfg.showIdentification

    labels = findall(L.root,'Type','text');

    for j = 1:numel(labels)

        if any(contains( ...
                string(labels(j).String),'CAT-01'))

            labels(j).Visible = 'off';

        end

    end

end

%% 10. LIGHTING

%% 9B. PROPULSION VISUAL EFFECTS

fprintf('Initializing propulsion effects...\n');

cfg.nominalThrust = P.engine.maxThrust;
cfg.nominalMassFlow = P.engine.maxThrust/(P.engine.Isp*P.env.g0);
E = CAT_Exhaust(ax,L,cfg);
V = CAT_ThrustVector(ax,L,cfg);

% Named dustFX (not D): export/screenshot describe structs
% previously overwrote D and broke D.update during MP4 export.
dustFX = CAT_Dust(ax,T,cfg);

groundShadow = CAT_Shadow(ax,T,cfg);
light(ax, ...
    'Position',[-100 -60 80], ...
    'Style','infinite', ...
    'Color',[1.00 0.97 0.92]);

light(ax, ...
    'Position',[60 80 40], ...
    'Style','infinite', ...
    'Color',[0.35 0.38 0.42]);

lighting(ax,'gouraud');
material(ax,'dull');

%% 11. WORLD LIMITS

maxAltitude = max(R.altitude);

xlim(ax,[-5000 5000]);
ylim(ax,[-5000 5000]);

zlim(ax,[-250 maxAltitude+200]);

daspect(ax,[1 1 1]);

camproj(ax,'perspective');

%% 12. TRAJECTORY OVERLAY

pathRef = CAT_MissionPaths('build',R,P,meta);
meta.pathLabel = pathRef.label;

referencePath = plot3(ax, ...
    pathRef.x,pathRef.y,pathRef.z, ...
    '--', ...
    'Color',[0.95 0.80 0.25], ...
    'LineWidth',1.8);

blank = nan(2, 2);
trajectory = surface(ax, blank, blank, blank, ...
    'EdgeColor','interp', ...
    'FaceColor','none', ...
    'LineWidth',2.2);

vehicleDot = plot3(ax,nan,nan,nan,'o', ...
    'MarkerSize',14,'MarkerFaceColor',[1 0.95 0.2], ...
    'MarkerEdgeColor',[1 1 1],'LineWidth',1.4, ...
    'Visible','off');

worldNote = uicontrol(viewport, ...
    'Style','text', ...
    'Units','normalized', ...
    'Position',[0.28 0.012 0.70 0.045], ...
    'String','FIXED WORLD · true scale. Horizontal offset is a few meters — see Side profile.', ...
    'ForegroundColor',[0.95 0.86 0.45], ...
    'BackgroundColor',[0.04 0.05 0.08], ...
    'FontSize',9, ...
    'HorizontalAlignment','left', ...
    'Visible','off');

if cfg.showTrajectory
    referencePath.Visible = 'on';
    trajectory.Visible = 'on';
    vehicleDot.Visible = 'on';
else
    referencePath.Visible = 'off';
    trajectory.Visible = 'off';
    vehicleDot.Visible = 'off';
end
vectors = CAT_Vectors(ax);
showCommand = true;
presentation = cfg.presentation;
outcomeDismissed = false;

%% 12B. DESCENT PROFILE (left HUD) + PROPELLANT HUD + CAMERA INSET

descentProfile = CAT_DescentProfile(profilePanel,pathRef,cfg.profileMode);
descentProfile.setFullTrajectory(R);
if isfield(cfg,'profileZoom')
    descentProfile.setZoom(cfg.profileZoom);
end
descentProfile.setVisible(cfg.showDescentProfile);

propHUD = CAT_PropellantHUD(viewport);
H.propellantHUD = propHUD;

showCameraInset = cfg.showCameraInset;
cameraModeInset = cfg.cameraModeInset;
profileZoom = 'full';
if isfield(cfg,'profileZoom'), profileZoom = cfg.profileZoom; end

% Cam 2: upper-left of the main viewport (just right of the telemetry HUD).
insetVis = 'off';
if showCameraInset, insetVis = 'on'; end
insetPanel = uipanel(viewport, ...
    'Units','normalized', ...
    'Position',[0.015 0.58 0.32 0.40], ...
    'BackgroundColor',[0.02 0.04 0.07], ...
    'ForegroundColor',cyan, ...
    'Title','CAM 2','FontWeight','bold', ...
    'BorderType','line','HighlightColor',[0.30 0.55 0.70], ...
    'Visible',insetVis, ...
    'Clipping','on');
axInset = axes('Parent',insetPanel, ...
    'Units','normalized', ...
    'Position',[0.04 0.30 0.92 0.66], ...
    'Color',[0 0 0], ...
    'Visible','off', ...
    'HandleVisibility','off', ...
    'HitTest','off');
hold(axInset,'on');
axis(axInset,'vis3d');
axis(axInset,'off');
L2 = [];
V2 = [];
insetGimbalLabel = uicontrol(insetPanel,'Style','text', ...
    'Units','normalized','Position',[0.03 0.20 0.94 0.09], ...
    'BackgroundColor',[0.02 0.04 0.07],'ForegroundColor',cyan, ...
    'FontName','Consolas','FontSize',8,'FontWeight','bold', ...
    'HorizontalAlignment','left', ...
    'Visible','off', ...
    'String','GIMBAL CMD  — / —   ACT  — / —  deg');
% Compact propellant footer (reuses main O/F 5.5 display-only split).
insetProp = uicontrol(insetPanel,'Style','text', ...
    'Units','normalized','Position',[0.03 0.01 0.94 0.18], ...
    'BackgroundColor',[0.02 0.04 0.07],'ForegroundColor',primary, ...
    'FontName','Consolas','FontSize',7,'FontWeight','bold', ...
    'HorizontalAlignment','left','Visible','off', ...
    'String',sprintf(['TOTAL  —\nLOX  —\nLH2  —\nCommanded O/F — | split est. O/F 5.5']));
if showCameraInset
    setupCameraInset();
else
    teardownCameraInset();
end

%% 13. ALTITUDE INDICATOR

altAx = axes(viewport, ...
    'Units','normalized', ...
    'Position',[0.925 0.16 0.065 0.55], ...
    'XLim',[0 1], ...
    'YLim',[0 1], ...
    'Color','none', ...
    'Visible','off', ...
    'HandleVisibility','off');

hold(altAx,'on');

plot(altAx,[0.25 0.25],[0.05 0.95], ...
    'Color',secondary, ...
    'LineWidth',1.2);

altScale = max(maxAltitude,1);

for j = 0:4

    yy = 0.05+0.90*j/4;

    plot(altAx,[0.18 0.32],[yy yy], ...
        'Color',secondary);

    altTick(j+1) = text(altAx,0.38,yy, ...
        sprintf('%.0f',altScale*j/4), ...
        'Color',primary, ...
        'FontSize',9);

end

text(altAx,0.25,0.99,'ALT [m]', ...
    'Color',cyan, ...
    'FontSize',9, ...
    'HorizontalAlignment','center');

altPointer = patch(altAx, ...
    [0.04 0.20 0.04], ...
    [0.93 0.95 0.97], ...
    cyan, ...
    'EdgeColor','none');

%% 13B. TERMINAL OUTCOME BANNER

outcomePanel = uipanel(viewport, ...
    'Units','normalized', ...
    'Position',[0.08 0.28 0.48 0.28], ...
    'BackgroundColor',[0.02 0.04 0.06], ...
    'ForegroundColor',cyan, ...
    'BorderType','line', ...
    'HighlightColor',cyan, ...
    'Visible','off');
outcomeTitle = uicontrol(outcomePanel,'Style','text', ...
    'Units','normalized','Position',[0.03 0.62 0.94 0.30], ...
    'BackgroundColor',[0.02 0.04 0.06],'ForegroundColor',green, ...
    'FontSize',15,'FontWeight','bold','HorizontalAlignment','center', ...
    'String','');
outcomeDetail = uicontrol(outcomePanel,'Style','text', ...
    'Units','normalized','Position',[0.03 0.18 0.94 0.44], ...
    'BackgroundColor',[0.02 0.04 0.06],'ForegroundColor',primary, ...
    'FontSize',10,'FontWeight','bold','HorizontalAlignment','center', ...
    'String','');
uicontrol(outcomePanel,'Style','pushbutton', ...
    'Units','normalized','Position',[0.30 0.03 0.18 0.14], ...
    'String','DISMISS','Callback',@dismissOutcome);
uicontrol(outcomePanel,'Style','pushbutton', ...
    'Units','normalized','Position',[0.52 0.03 0.22 0.14], ...
    'String','SHOW RESULT','Callback',@showOutcome);

%% 14. PLAYBACK CONTROLS

controls = uipanel(fig, ...
    'Units','normalized', ...
    'Position',[0 0 1 0.095], ...
    'BackgroundColor',panelColor, ...
    'BorderType','none');

playButton = uicontrol(controls, ...
    'Style','pushbutton', ...
    'Units','normalized', ...
    'Position',[0.01 0.53 0.065 0.38], ...
    'String','PAUSE', ...
    'Callback',@togglePlayback);

uicontrol(controls, ...
    'Style','pushbutton', ...
    'Units','normalized', ...
    'Position',[0.08 0.53 0.065 0.38], ...
    'String','RESTART', ...
    'Callback',@restartPlayback);

timeline = uicontrol(controls, ...
    'Style','slider', ...
    'Units','normalized', ...
    'Position',[0.16 0.60 0.48 0.24], ...
    'Min',tStart, ...
    'Max',tEnd, ...
    'Value',tStart, ...
    'SliderStep',[min(0.1/duration,1) ...
                  min(2/duration,1)], ...
    'Callback',@seekPlayback);

timeLabel = uicontrol(controls, ...
    'Style','text', ...
    'Units','normalized', ...
    'Position',[0.65 0.53 0.10 0.38], ...
    'String','0.00 / 0.00 s', ...
    'BackgroundColor',panelColor, ...
    'ForegroundColor',primary, ...
    'FontName','Consolas', ...
    'FontSize',9);

%% 15. SPEED AND CAMERA SELECTION

speeds = [0.1 0.25 0.5 1 2 5 10];

speedNames = { ...
    '0.1x','0.25x','0.5x','1x','2x','5x','10x'};

[~,speedIndex] = min( ...
    abs(speeds-cfg.playbackSpeed));

speedMenu = uicontrol(controls, ...
    'Style','popupmenu', ...
    'Units','normalized', ...
    'Position',[0.75 0.53 0.07 0.38], ...
    'String',speedNames, ...
    'Value',speedIndex, ...
    'Callback',@changeSpeed);

cameraNames = { ...
    'Adaptive cinematic', ...
    'Close tracking', ...
    'Side profile', ...
    'Ground observer', ...
    'Downward camera', ...
    'Fixed world overview', ...
    'Engine close-up', ...
    'Top-down trajectory'};

cameraMenu = uicontrol(controls, ...
    'Style','popupmenu', ...
    'Units','normalized', ...
    'Position',[0.01 0.06 0.19 0.38], ...
    'String',cameraNames, ...
    'Value',cfg.cameraMode, ...
    'Callback',@changeCamera);

%% 16. OVERLAY CONTROLS

trajectoryToggle = uicontrol(controls, ...
    'Style','checkbox', ...
    'Units','normalized', ...
    'Position',[0.21 0.06 0.07 0.38], ...
    'String','Paths', ...
    'Value',cfg.showTrajectory, ...
    'BackgroundColor',panelColor, ...
    'ForegroundColor',primary, ...
    'Callback',@toggleTrajectory);

profileToggle = uicontrol(controls, ...
    'Style','checkbox', ...
    'Units','normalized', ...
    'Position',[0.28 0.06 0.06 0.38], ...
    'String','Profile', ...
    'Value',cfg.showDescentProfile, ...
    'BackgroundColor',panelColor, ...
    'ForegroundColor',primary, ...
    'Callback',@toggleDescentProfile);

profileModeMenu = uicontrol(controls, ...
    'Style','popupmenu', ...
    'Units','normalized', ...
    'Position',[0.34 0.06 0.07 0.38], ...
    'String',{'Side','Isometric'}, ...
    'Value',1+strcmpi(cfg.profileMode,'isometric'), ...
    'Callback',@changeProfileMode);

profileZoomMenu = uicontrol(controls, ...
    'Style','popupmenu', ...
    'Units','normalized', ...
    'Position',[0.41 0.06 0.07 0.38], ...
    'String',{'Full Run','Approach Zoom'}, ...
    'Value',1+strcmpi(cfg.profileZoom,'approach'), ...
    'Callback',@changeProfileZoom);

landingToggle = uicontrol(controls, ...
    'Style','checkbox', ...
    'Units','normalized', ...
    'Position',[0.48 0.06 0.07 0.38], ...
    'String','LZ', ...
    'Value',cfg.showLandingZone, ...
    'BackgroundColor',panelColor, ...
    'ForegroundColor',primary, ...
    'Callback',@toggleLandingZone);

thrustToggle = uicontrol(controls,'Style','checkbox','Units','normalized', ...
    'Position',[0.55 0.06 0.06 0.38],'String','TVC vec', ...
    'Value',cfg.showThrustVector,'BackgroundColor',panelColor, ...
    'ForegroundColor',primary,'Callback',@toggleThrustVector);

insetToggle = uicontrol(controls,'Style','checkbox','Units','normalized', ...
    'Position',[0.61 0.06 0.05 0.38],'String','Cam2', ...
    'Value',cfg.showCameraInset,'BackgroundColor',panelColor, ...
    'ForegroundColor',primary,'Callback',@toggleCameraInset);

insetCameraMenu = uicontrol(controls,'Style','popupmenu','Units','normalized', ...
    'Position',[0.66 0.06 0.09 0.38],'String',cameraNames, ...
    'Value',min(max(cfg.cameraModeInset,1),numel(cameraNames)), ...
    'Callback',@changeInsetCamera);

presentationToggle = uicontrol(controls,'Style','checkbox', ...
    'Units','normalized','Position',[0.75 0.06 0.05 0.38], ...
    'String','Pres', ...
    'Value',cfg.presentation, ...
    'BackgroundColor',panelColor,'ForegroundColor',primary, ...
    'Callback',@togglePresentation);

uicontrol(controls,'Style','pushbutton','Units','normalized', ...
    'Position',[0.80 0.06 0.04 0.38],'String','TVC', ...
    'Callback',@jumpTvcEvent);

uicontrol(controls,'Style','pushbutton','Units','normalized', ...
    'Position',[0.84 0.06 0.05 0.38],'String','RESULT', ...
    'Callback',@showOutcome);

uicontrol(controls,'Style','pushbutton','Units','normalized', ...
    'Position',[0.89 0.06 0.05 0.38],'String','CUSTOM', ...
    'Callback',@openCustomRuns);

%% 17. EXPORT CONTROLS

shotButton = uicontrol(controls, ...
    'Style','pushbutton', ...
    'Units','normalized', ...
    'Position',[0.83 0.53 0.07 0.38], ...
    'String','PNG', ...
    'Callback',@saveScreenshot);

videoButton = uicontrol(controls, ...
    'Style','pushbutton', ...
    'Units','normalized', ...
    'Position',[0.91 0.53 0.08 0.38], ...
    'String','MP4', ...
    'Callback',@exportVideo);

%% 18. PLAYBACK STATE

simTime = tStart;

playing = true;
exporting = false;

playbackSpeed = speeds(speedIndex);

cameraMode = cfg.cameraMode;

showTrajectory = cfg.showTrajectory;
showDescentProfile = cfg.showDescentProfile;
profileMode = cfg.profileMode;
if ~exist('profileZoom','var') || isempty(profileZoom)
    profileZoom = 'full';
    if isfield(cfg,'profileZoom'), profileZoom = cfg.profileZoom; end
end

showLandingZone = cfg.showLandingZone;
showThrustVector = cfg.showThrustVector;

lastClock = tic;

if presentation
    applyPresentation();
end

fprintf('\nSimulator V3.3 initialized.\n');
fprintf('Close the window to exit.\n\n');

%% 18B. OPTIONAL HEADLESS PROBE CAPTURE
if isfield(cfg,'probeSeek') && isfinite(cfg.probeSeek)
    simTime = min(max(cfg.probeSeek,tStart),tEnd);
    playing = false;
    playButton.String = 'PLAY';
    updateFrame(simTime);
    drawnow;
    pause(0.35);
    updateFrame(simTime);
    drawnow;
    if isfield(cfg,'probeScreenshot') && strlength(string(cfg.probeScreenshot)) > 0
        outPng = char(string(cfg.probeScreenshot));
        folder = fileparts(outPng);
        if strlength(string(folder)) > 0 && ~isfolder(folder)
            mkdir(folder);
        end
        fr = getframe(fig);
        imwrite(fr.cdata,outPng);
        fprintf('Probe screenshot: %s\n',outPng);
    end
    if isfield(cfg, 'probeInspect') && ~isempty(cfg.probeInspect)
        cfg.probeInspect(fig);
    end
    if isfield(cfg, 'probeClip') && numel(cfg.probeClip) == 2 && ...
            isfield(cfg, 'probeClipFile')
        clip = cfg.probeClip(:).';
        clip(1) = min(max(clip(1), tStart), tEnd);
        clip(2) = min(max(clip(2), tStart), tEnd);
        if clip(2) > clip(1)
            folder = fileparts(char(string(cfg.probeClipFile)));
            if strlength(string(folder)) > 0 && ~isfolder(folder)
                mkdir(folder);
            end
            CAT_Export(fig, @updateFrame, clip(1), clip(2), ...
                char(string(cfg.probeClipFile)), cfg.exportFPS, cfg.exportSpeed);
        end
    end
    if isfield(cfg,'probeAutoClose_s') && isfinite(cfg.probeAutoClose_s) && ...
            cfg.probeAutoClose_s >= 0
        pause(cfg.probeAutoClose_s);
        if isgraphics(fig), close(fig); end
        return
    end
end

%% 19. MAIN PLAYBACK LOOP

while isgraphics(fig)

    elapsed = toc(lastClock);

    lastClock = tic;

    if playing && ~exporting

        simTime = min( ...
            simTime+elapsed*playbackSpeed,tEnd);

    end

    updateFrame(simTime);

    if simTime>=tEnd

        playing = false;
        playButton.String = 'PLAY';

    end

    drawnow;

    pause(1/cfg.fps);

end

%% 20. FRAME UPDATE FUNCTION

    function updateFrame(currentTime)

        Q = CAT_Replay('sample',A,R,P,currentTime);
        if presentation
            showThrustVector = true;
        end

        h = Q.altitude;
        v = Q.velocity;
        a = Q.acceleration;
        mass = Q.mass;
        fuel = Q.fuel;
        thrust = Q.thrust;
        throttle = Q.throttle;

        fuelFraction = min(max( ...
            fuel/max(P.vehicle.propellantMass,eps), ...
            0),1);

        throttleFraction = min(max(throttle,0),1);

        tw = thrust/(mass*P.env.gMoon);

      %% Spacecraft pose

L.root.Matrix = CAT_Replay('pose', ...
    Q.x,Q.y,h,Q.phi,Q.theta,Q.psi);
L.nozzle.Matrix = CAT_Replay('nozzle', ...
    Q.dRoll,Q.dPitch,L.nozzlePivot);

%% V1.3 PROPULSION VISUAL EFFECTS

% Use the numerical throttle during descent.
% Visually extinguish the engine at touchdown.
% Preserve the original pre-contact telemetry.

massFlow = Q.massFlow;
engineOn = thrust>0.001 && ...
           fuel>0 && ...
           ~(R.touchdown && currentTime>=tEnd);

% The plume mesh is parented to the vehicle, so its
% direction is the body-frame exhaust. The root
% transform carries that plume into the inertial frame.
% At zero attitude and zero gimbal this is still -z.

exhaustDir = -CAT_Replay('thrustBody',Q.dPitch,Q.dRoll);
E.update( ...
    currentTime, ...
    h, ...
    thrust,massFlow,engineOn,exhaustDir);
pose = CAT_Replay('pose',0,0,0,Q.phi,Q.theta,Q.psi);
thrustWorld = pose(1:3,1:3)*CAT_Replay('thrustBody', ...
    Q.dPitch,Q.dRoll);
exitWorld = CAT_Replay('pose',Q.x,Q.y,h, ...
    Q.phi,Q.theta,Q.psi)* ...
    CAT_Replay('nozzle',Q.dRoll,Q.dPitch,L.nozzlePivot)* ...
    [0;0;0.58;1];
V.update(h,thrust,engineOn && showThrustVector, ...
    exitWorld(1:3),thrustWorld);

% Update lunar surface dust.

dustFX.update( ...
    currentTime, ...
    h, ...
    thrust/P.engine.maxThrust, ...
    engineOn,Q.x,Q.y);

% Update the ground shadow.

groundShadow.update(h,Q.x,Q.y);
        %% Camera

        trail = struct('x',pathX,'y',pathY,'z',R.altitude(:), ...
            'refX',pathRef.x(:),'refY',pathRef.y(:),'refZ',pathRef.z(:));
        att = struct('phi',Q.phi,'theta',Q.theta,'psi',Q.psi);
        CAT_Camera(ax,h,cameraMode,Q.x,Q.y,trail,'default',att);
        if cameraMode == 6
            worldNote.Visible = 'on';
        else
            worldNote.Visible = 'off';
        end
        if presentation
            showThrustVector = true;
        end
        vectors.update(Q,showCommand);

        %% Second camera inset (own panel/axes; same replay state)
        if showCameraInset
            updateCameraInset(Q,h,trail,currentTime,engineOn,thrustWorld,exitWorld,att);
            % Re-assert main camera after inset so gca / limit changes
            % cannot leave the primary viewport empty.
            CAT_Camera(ax,h,cameraMode,Q.x,Q.y,trail,'default',att);
        end

        %% Trajectory: full reference + actual up to current time

        if showTrajectory
            set(referencePath, ...
                'XData',pathRef.x,'YData',pathRef.y,'ZData',pathRef.z, ...
                'Visible','on');
            flown = CAT_MissionPaths('actual',R,currentTime);
            mix = CAT_Replay('mixture', R, [], R.time(1:flown.k));
            colored = CAT_Replay('coloredPath', flown.x, flown.y, flown.z, mix.of);
            set(trajectory, ...
                'XData',colored.X, ...
                'YData',colored.Y, ...
                'ZData',colored.Z, ...
                'CData',colored.C, ...
                'Visible','on');
            uistack(referencePath, 'top');
        else
            referencePath.Visible = 'off';
            trajectory.Visible = 'off';
        end
        if showTrajectory || cameraMode == 6
            set(vehicleDot,'XData',Q.x,'YData',Q.y,'ZData',h,'Visible','on');
            uistack(vehicleDot, 'top');
        else
            vehicleDot.Visible = 'off';
        end

        %% Descent profile (left HUD; independent of Paths)
        if showDescentProfile
            descentProfile.setVisible(true);
            descentProfile.setZoom(profileZoom);
            descentProfile.update(R,currentTime,Q);
        else
            descentProfile.setVisible(false);
        end

        %% Landing zone

        if showLandingZone
            set(T.markings,'Visible','on');
        else
            set(T.markings,'Visible','off');
        end

        %% Altitude indicator

        normalizedAltitude = ...
            min(max(h/altScale,0),1);

        yy = 0.05+0.90*normalizedAltitude;

        altPointer.YData = ...
            [yy-0.015 yy yy+0.015];

        CAT_TelemetryApply(H,Q,R,P,meta,currentTime,tEnd);
        missionLabel.String = CAT_OutcomeText('banner',R,P,meta,currentTime>=tEnd);
        if currentTime>=tEnd
            Sban = CAT_OutcomeText('summary',R,P,meta);
            switch Sban.color
                case 'green', missionLabel.ForegroundColor = green;
                case 'amber', missionLabel.ForegroundColor = [0.95 0.75 0.25];
                case 'red', missionLabel.ForegroundColor = red;
                otherwise, missionLabel.ForegroundColor = primary;
            end
        else
            missionLabel.ForegroundColor = cyan;
        end
        updateOutcomeBanner(currentTime>=tEnd);

        %% Playback timeline

        timeline.Value = currentTime;

        timeLabel.String = sprintf( ...
            '%.2f / %.2f s',currentTime,tEnd);

    end

    function updateOutcomeBanner(atEnd)
        if ~atEnd
            outcomePanel.Visible = 'off';
            return
        end
        S = CAT_OutcomeText('summary',R,P,meta);
        outcomeTitle.String = S.title;
        outcomeDetail.String = CAT_OutcomeText('lines',S);
        switch S.color
            case 'green', outcomeTitle.ForegroundColor = green;
            case 'amber', outcomeTitle.ForegroundColor = [0.95 0.75 0.25];
            case 'red', outcomeTitle.ForegroundColor = red;
            otherwise, outcomeTitle.ForegroundColor = primary;
        end
        % Honor dismissal for this playback; do not force reopen.
        if outcomeDismissed
            outcomePanel.Visible = 'off';
        else
            outcomePanel.Visible = 'on';
        end
    end

    function dismissOutcome(~,~)
        outcomeDismissed = true;
        outcomePanel.Visible = 'off';
    end

    function showOutcome(~,~)
        outcomeDismissed = false;
        if simTime >= tEnd - 1e-9
            updateOutcomeBanner(true);
        end
    end

%% 21. PLAYBACK CALLBACKS

    function togglePlayback(~,~)

        if exporting
            return
        end

        if simTime>=tEnd

            simTime = tStart;
            playing = true;
            outcomeDismissed = false;
            outcomePanel.Visible = 'off';

        else

            playing = ~playing;

        end

        if playing
            playButton.String = 'PAUSE';
        else
            playButton.String = 'PLAY';
        end

        lastClock = tic;

    end

    function restartPlayback(~,~)

        if exporting
            return
        end

        simTime = tStart;
        playing = true;
        outcomeDismissed = false;
        outcomePanel.Visible = 'off';

        playButton.String = 'PAUSE';

        lastClock = tic;

    end

    function seekPlayback(src,~)

        if exporting
            return
        end

        simTime = src.Value;
        playing = false;

        playButton.String = 'PLAY';

        lastClock = tic;

    end

    function changeSpeed(src,~)

        if exporting
            return
        end

        playbackSpeed = speeds(src.Value);

        lastClock = tic;

    end

    function changeScenario(src,~)

        if exporting
            return
        end

        scenarioIndex = src.Value;
        item = library(scenarioIndex);
        if isfield(item,'playable') && ~item.playable
            note = '';
            if isfield(item,'note'), note = item.note; end
            if strcmp(item.kind,'separator')
                % Ignore section headers.
            else
                if strlength(string(note)) == 0, note = item.label; end
                warndlg(note,'Scenario unavailable');
            end
            % Restore previous playable selection if possible.
            return
        end
        if ~item.loaded
            loaded = CAT_ScenarioRegistry('load',item.id);
            library(scenarioIndex).R = loaded.R;
            library(scenarioIndex).P = loaded.P;
            if isfield(loaded,'meta')
                library(scenarioIndex).meta = loaded.meta;
            end
            library(scenarioIndex).loaded = true;
            item = library(scenarioIndex);
        end
        R = item.R;
        P = item.P;
        meta = item.meta;
        active = CAT_Replay('describe',P,R,meta);
        pathX = zeros(numel(R.time),1);
        pathY = pathX;
        if isfield(R,'x')
            pathX = R.x(:);
        end
        if isfield(R,'y')
            pathY = R.y(:);
        end

        A = CAT_Replay('build',R);
        t = A.time;
        tStart = t(1);
        tEnd = t(end);
        duration = max(tEnd-tStart,eps);
        pathRef = CAT_MissionPaths('build',R,P,meta);
        meta.pathLabel = pathRef.label;
        descentProfile.rebuild(pathRef);
        descentProfile.setFullTrajectory(R);
        descentProfile.setVisible(showDescentProfile);

        maxAltitude = max(R.altitude);
        altScale = max(maxAltitude,1);
        for j = 0:4
            altTick(j+1).String = sprintf('%.0f',altScale*j/4);
        end

        zlim(ax,[-250 maxAltitude+200]);

        timeline.Min = tStart;
        timeline.Max = tEnd;
        timeline.Value = tStart;
        timeline.SliderStep = [ ...
            min(0.1/duration,1) ...
            min(2/duration,1)];

        simTime = tStart;
        playing = false;
        playButton.String = 'PLAY';
        outcomeDismissed = false;
        outcomePanel.Visible = 'off';
        % Keep the user-selected camera modes across scenario changes.
        lastClock = tic;

        updateFrame(simTime);

    end

    function changeCamera(src,~)

        if ~exporting
            cameraMode = src.Value;
            if isgraphics(cameraMenu)
                cameraMenu.Value = cameraMode;
            end
        end

    end

    function toggleTrajectory(src,~)

        if ~exporting
            showTrajectory = logical(src.Value);
        end

    end

    function toggleDescentProfile(src,~)

        if ~exporting
            showDescentProfile = logical(src.Value);
            descentProfile.setVisible(showDescentProfile);
        end

    end

    function changeProfileMode(src,~)

        if exporting, return; end
        if src.Value == 2
            profileMode = 'isometric';
        else
            profileMode = 'side';
        end
        descentProfile.setMode(profileMode);
        descentProfile.setFullTrajectory(R);
        descentProfile.setZoom(profileZoom);
        updateFrame(simTime);

    end

    function changeProfileZoom(src,~)

        if exporting, return; end
        if src.Value == 2
            profileZoom = 'approach';
        else
            profileZoom = 'full';
        end
        descentProfile.setZoom(profileZoom);
        updateFrame(simTime);

    end

    function toggleCameraInset(src,~)

        if exporting, return; end
        showCameraInset = logical(src.Value);
        if showCameraInset
            setupCameraInset();
        else
            teardownCameraInset();
        end
        updateFrame(simTime);

    end

    function changeInsetCamera(src,~)

        if ~exporting
            cameraModeInset = src.Value;
            if isgraphics(insetCameraMenu)
                insetCameraMenu.Value = cameraModeInset;
            end
            updateFrame(simTime);
        end

    end

    function setupCameraInset()

        insetPanel.Visible = 'on';
        set(axInset,'Visible','on','HandleVisibility','off');
        if isempty(L2) || ~isvalidInsetGeom()
            cla(axInset);
            hold(axInset,'on');
            axis(axInset,'vis3d');
            axis(axInset,'off');
            % Local pad only — avoid a second 10 km terrain that fights
            % the main camera / lighting context.
            [xg,yg] = meshgrid(linspace(-40,40,12),linspace(-40,40,12));
            surf(axInset,xg,yg,zeros(size(xg)), ...
                'FaceColor',[0.18 0.18 0.16],'EdgeColor','none', ...
                'FaceAlpha',0.85);
            L2 = CAT_Geometry(axInset);
            V2 = CAT_ThrustVector(axInset,L2,cfg);
            light(axInset,'Position',[-20 -10 30],'Style','infinite', ...
                'Color',[1 0.97 0.92]);
            lighting(axInset,'gouraud');
            material(axInset,'dull');
        else
            kids = findall(insetPanel);
            for ii = 1:numel(kids)
                if isprop(kids(ii),'Visible')
                    try, kids(ii).Visible = 'on'; catch, end %#ok<CTCH>
                end
            end
            insetPanel.Visible = 'on';
            set(axInset,'Visible','on');
        end
        insetGimbalLabel.Visible = 'on';
        insetProp.Visible = 'on';
        showCameraInset = true;
        % Keep figure current axes on the main flight view.
        axes(ax); %#ok<LAXES>

    end

    function teardownCameraInset()

        showCameraInset = false;
        insetPanel.Visible = 'off';
        % Fully suppress inset drawables so they cannot ghost into the
        % main viewport when Cam 2 is off.
        kids = findall(insetPanel);
        for ii = 1:numel(kids)
            if isprop(kids(ii),'Visible')
                try, kids(ii).Visible = 'off'; catch, end %#ok<CTCH>
            end
        end
        axes(ax); %#ok<LAXES>

    end

    function tf = isvalidInsetGeom()
        tf = ~isempty(L2) && isfield(L2,'root') && isgraphics(L2.root);
    end

    function updateCameraInset(Q,h,trail,~,engineOn,thrustWorld,exitWorld,att)

        if ~isvalidInsetGeom()
            setupCameraInset();
        end
        insetPanel.Visible = 'on';
        set(axInset,'Visible','on','HandleVisibility','off');
        L2.root.Matrix = CAT_Replay('pose',Q.x,Q.y,h,Q.phi,Q.theta,Q.psi);
        L2.nozzle.Matrix = CAT_Replay('nozzle',Q.dRoll,Q.dPitch,L2.nozzlePivot);
        CAT_Camera(axInset,h,cameraModeInset,Q.x,Q.y,trail,'default',att);
        if ~isempty(V2)
            V2.update(h,Q.thrust,engineOn && showThrustVector, ...
                exitWorld(1:3),thrustWorld);
        end
        % Match left-HUD convention: pitch / roll for CMD and ACT.
        cmdPitch = '—'; cmdRoll = '—';
        actPitch = '—'; actRoll = '—';
        if isfield(Q,'hasPitchCommand') && Q.hasPitchCommand
            cmdPitch = sprintf('%+.2f',Q.pitchCommand*180/pi);
        end
        if isfield(Q,'hasRollCommand') && Q.hasRollCommand
            cmdRoll = sprintf('%+.2f',Q.rollCommand*180/pi);
        end
        if isfield(Q,'dPitch')
            actPitch = sprintf('%+.2f',Q.dPitch*180/pi);
            actRoll = sprintf('%+.2f',Q.dRoll*180/pi);
        end
        insetGimbalLabel.String = sprintf( ...
            'GIMBAL CMD  %s / %s   ACT  %s / %s  deg', ...
            cmdPitch,cmdRoll,actPitch,actRoll);
        insetGimbalLabel.Visible = 'on';
        insetProp.String = CAT_Replay('camPropellant', Q);
        insetProp.Visible = 'on';

    end

    function jumpTvcEvent(~,~)

        if exporting
            return
        end
        % Jump to a useful TVC correction sample when gimbal motion exists.
        tJump = nan;
        if isfield(R,'gimbal') && isfield(R,'time')
            g = abs(R.gimbal(:));
            k = find(g >= max(g)*0.85 & g > 1e-3,1,'first');
            if ~isempty(k), tJump = R.time(k); end
        elseif isfield(R,'dPitch') && isfield(R,'time')
            g = max(abs(R.dPitch(:)),abs(R.dRoll(:)));
            k = find(g >= max(g)*0.85 & g > 1e-4,1,'first');
            if ~isempty(k), tJump = R.time(k); end
        end
        if ~isfinite(tJump)
            warndlg('No TVC correction event found in this run.','TVC EVT');
            return
        end
        simTime = min(max(tJump,tStart),tEnd);
        playing = false;
        playButton.String = 'PLAY';
        cameraMode = 7;
        if isgraphics(cameraMenu)
            cameraMenu.Value = 7;
        end
        lastClock = tic;
        updateFrame(simTime);

    end

    function openCustomRuns(~,~)

        if exporting
            return
        end
        formOut = CAT_CustomForm();
        refreshScenarioMenu();
        if isempty(formOut)
            return
        end
        if isfield(formOut,'ok') && formOut.ok && isfield(formOut,'out')
            [~,name,ext] = fileparts(formOut.out.file);
            target = ['CUSTOM-' name ext];
            ids = {library.id};
            hit = find(strcmp(ids,target),1,'first');
            if isempty(hit)
                labs = string({library.label});
                hit = find(contains(labs,string(name)),1,'first');
            end
            if ~isempty(hit)
                scenarioMenu.Value = hit;
                if isfield(formOut,'replay') && formOut.replay
                    changeScenario(scenarioMenu);
                end
            end
        elseif isfield(formOut,'menuRefresh') && formOut.menuRefresh
            % Rename/delete may have removed the active custom replay.
            ids = {library.id};
            if ~any(strcmp(ids,library(scenarioIndex).id))
                scenarioMenu.Value = 1;
                changeScenario(scenarioMenu);
            end
        end

    end

    function refreshScenarioMenu()

        keepId = library(scenarioIndex).id;
        library = CAT_ScenarioRegistry('menu',P,R,cfg.enableScenarioLibrary);
        scenarioMenu.String = {library.label};
        scenarioStatus.String = scenarioStatusText(library);
        ids = {library.id};
        hit = find(strcmp(ids,keepId),1,'first');
        if isempty(hit), hit = 1; end
        scenarioIndex = hit;
        scenarioMenu.Value = hit;

    end

    function toggleLandingZone(src,~)

        if ~exporting
            showLandingZone = logical(src.Value);
        end

    end

    function toggleThrustVector(src,~)
        if ~exporting
            showThrustVector = logical(src.Value);
        end
    end

    function togglePresentation(src,~)
        if exporting
            return
        end
        presentation = logical(src.Value);
        applyPresentation();
    end

    function applyPresentation()
        extra = [speedMenu,cameraMenu,trajectoryToggle, ...
            landingToggle,thrustToggle,shotButton,videoButton];
        if presentation
            set(extra,'Visible','off');
            showThrustVector = true;
            showCommand = true;
        else
            set(extra,'Visible','on');
        end
    end

%% 22. SCREENSHOT EXPORT

    function saveScreenshot(~,~)

        if exporting
            return
        end

        playing = false;

        playButton.String = 'PLAY';

        if ~exist(cfg.exportFolder,'dir')
            mkdir(cfg.exportFolder);
        end

        desc = CAT_Replay('describe',P,R,meta);

        filename = CAT_Replay('exportName', ...
            desc.fileTag,'png',simTime,cameraMode);

        outputPath = fullfile(cfg.exportFolder,filename);

        updateFrame(simTime);

        drawnow;

        frame = getframe(fig);

        imwrite(frame.cdata,outputPath);

        fprintf('Screenshot saved:\n%s\n',outputPath);

        lastClock = tic;

    end

%% 23. MP4 EXPORT CALLBACK

    function exportVideo(~,~)

        if exporting
            return
        end

        playing = false;
        exporting = true;

        playButton.String = 'PLAY';

        previousTime = simTime;
        previousPlaying = playing;
        previousSpeed = playbackSpeed;
        previousCamera = cameraMode;
        previousScenario = scenarioIndex;
        previousTrajectory = showTrajectory;
        previousLanding = showLandingZone;
        previousThrust = showThrustVector;
        previousPresentation = presentation;

        if ~exist(cfg.exportFolder,'dir')
            mkdir(cfg.exportFolder);
        end

        desc = CAT_Replay('describe',P,R,meta);

        filename = CAT_Replay('exportName', ...
            desc.fileTag,'mp4',simTime,cameraMode);

        outputPath = fullfile(cfg.exportFolder,filename);
        if isfile(outputPath)
            [folder,base,ext] = fileparts(outputPath);
            outputPath = fullfile(folder, ...
                sprintf('%s_%s%s',base, ...
                datestr(now,'yyyymmdd_HHMMSS'),ext));
        end

        allControls = findall(fig,'Type','uicontrol');

        oldEnable = get(allControls,{'Enable'});

        set(allControls,'Enable','off');

        exportOk = false;

        try

            CAT_Export(fig,@updateFrame, ...
                tStart,tEnd,outputPath, ...
                cfg.exportFPS,cfg.exportSpeed);
            exportOk = true;

        catch ME

            warning('Video export failed: %s', ...
                ME.message);
            if isfile(outputPath)
                try
                    delete(outputPath);
                catch
                end
            end

        end

        if isgraphics(fig)

            for j = 1:numel(allControls)

                if isgraphics(allControls(j))

                    allControls(j).Enable = ...
                        oldEnable{j};

                end

            end

            scenarioIndex = previousScenario;
            cameraMode = previousCamera;
            playbackSpeed = previousSpeed;
            showTrajectory = previousTrajectory;
            showLandingZone = previousLanding;
            showThrustVector = previousThrust;
            presentation = previousPresentation;
            if isgraphics(cameraMenu)
                cameraMenu.Value = cameraMode;
            end
            if isgraphics(trajectoryToggle)
                trajectoryToggle.Value = showTrajectory;
            end
            if isgraphics(landingToggle)
                landingToggle.Value = showLandingZone;
            end
            if isgraphics(thrustToggle)
                thrustToggle.Value = showThrustVector;
            end
            if isgraphics(presentationToggle)
                presentationToggle.Value = presentation;
                applyPresentation();
            end

            simTime = previousTime;
            playing = false;
            playButton.String = 'PLAY';

            try
                updateFrame(simTime);
            catch restoreME
                warning('Post-export restore failed: %s', ...
                    restoreME.message);
            end

        end

        exporting = false;

        if exportOk
            fprintf('Export restored interactive state.\n');
        end

        lastClock = tic;

    end

    function txt = scenarioStatusText(lib)
        has11 = any(strcmp({lib.id},'Case11'));
        has12 = any(strcmp({lib.id},'Case12-PENDING'));
        n13 = sum(startsWith({lib.id},'C13-'));
        n10 = sum(startsWith({lib.id},'CUSTOM-'));
        % Single readable strip (avoids clipped multi-line status).
        txt = sprintf('C10:%d saved | C11:%s | C12:%s | C13:%d playable', ...
            n10, ...
            ternaryStr(has11,'playable','unavailable'), ...
            ternaryStr(has12,'pilot pending','—'), ...
            n13);
    end

end

function s = ternaryStr(tf,a,b)
if tf, s = a; else, s = b; end
end