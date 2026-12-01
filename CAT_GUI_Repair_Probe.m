function CAT_GUI_Repair_Probe()
% CAT_GUI_REPAIR_PROBE
% Paired Cam2 off/on screenshots for C13-JAM at 4.41 s and just after jam.
% Uses CAT_Animation probeSeek hooks. Also exports a short jam-window clip.

outDir = fullfile('Results','V33_Experimental','GUI_Repair');
if ~isfolder(outDir), mkdir(outDir); end

S = CAT_ScenarioRegistry('load','C13-JAM');
R = S.R; P = S.P;

shots = { ...
    struct('t',4.41,'cam2',false,'main',1,'inset',7,'file','CAT_C13JAM_t441_cam2off.png')
    struct('t',4.41,'cam2',true,'main',1,'inset',7,'file','CAT_C13JAM_t441_cam2on.png')
    struct('t',14.70,'cam2',false,'main',1,'inset',7,'file','CAT_C13JAM_t1470_cam2off.png')
    struct('t',14.70,'cam2',true,'main',1,'inset',7,'file','CAT_C13JAM_t1470_cam2on.png')
    struct('t',14.70,'cam2',true,'main',7,'inset',1,'file','CAT_C13JAM_t1470_swap.png')
    };

for k = 1:numel(shots)
    a = shots{k};
    cfg = baseCfg(outDir);
    cfg.showCameraInset = a.cam2;
    cfg.cameraMode = a.main;
    cfg.cameraModeInset = a.inset;
    cfg.probeSeek = a.t;
    cfg.probeScreenshot = fullfile(outDir,a.file);
    cfg.probeAutoClose_s = 0.2;
    fprintf('Capture %s ...\n',a.file);
    CAT_Animation(R,P,cfg);
end

% Short inset-enabled export near jam using the full Animation stack.
cfg = baseCfg(outDir);
cfg.showCameraInset = true;
cfg.cameraMode = 1;
cfg.cameraModeInset = 7;
cfg.probeSeek = 14.70;
cfg.probeAutoClose_s = nan;
cfg.exportFPS = 6;
cfg.exportSpeed = 6;
% Open briefly, export via CAT_Export-compatible path: seek window using
% a dedicated clip helper that shares the Animation screenshot baseline.
exportInsetNote = fullfile(outDir,'CAT_C13JAM_inset_export_note.txt');
fid = fopen(exportInsetNote,'w');
fprintf(fid,['Inset-enabled GUI MP4: use CAT_Launch, enable Cam2, ' ...
    'seek ~14.0-16.0 s, EXPORT MP4. Automated clip below is main-view only.\n']);
fclose(fid);

A = CAT_Replay('build',R);
fig = figure('Visible','off','Color',[0 0 0],'Position',[40 40 960 540]);
ax = axes('Parent',fig,'Color',[0 0 0],'Position',[0 0 1 1]);
hold(ax,'on'); axis(ax,'vis3d'); axis(ax,'off');
CAT_Terrain(ax); L = CAT_Geometry(ax);
pathX = R.x(:); pathY = R.y(:);
    function updateFrame(t)
        Q = CAT_Replay('sample',A,R,P,t);
        h = Q.altitude;
        L.root.Matrix = CAT_Replay('pose',Q.x,Q.y,h,Q.phi,Q.theta,Q.psi);
        L.nozzle.Matrix = CAT_Replay('nozzle',Q.dRoll,Q.dPitch,L.nozzlePivot);
        CAT_Camera(ax,h,1,Q.x,Q.y,struct('x',pathX,'y',pathY));
    end
outMp4 = fullfile(outDir,'CAT_C13JAM_jamwindow_main.mp4');
try
    CAT_Export(fig,@updateFrame,14.0,16.0,outMp4,6,4);
    fprintf('Exported %s\n',outMp4);
catch ME
    warning('Export failed: %s',ME.message);
end
close(fig);

% O/F display-only sum check
of = 5.5;
fuel = R.fuel(find(R.time<=4.41,1,'last'));
lox = fuel*of/(1+of); lh2 = fuel - lox;
fprintf('O/F 5.5 assumed @4.41s: total=%.4f  LOX=%.4f  LH2=%.4f  sum=%.4f\n', ...
    fuel,lox,lh2,lox+lh2);
assert(abs(lox+lh2-fuel) < 1e-9);
fprintf('GUI repair probe complete -> %s\n',outDir);

end

function cfg = baseCfg(outDir)
cfg = struct( ...
    'fps',5, ...
    'playbackSpeed',0.01, ...
    'cameraMode',1, ...
    'cameraModeInset',7, ...
    'showCameraInset',true, ...
    'showDescentProfile',true, ...
    'profileMode','side', ...
    'profileZoom','full', ...
    'showTrajectory',false, ...
    'enableScenarioLibrary',true, ...
    'exportFolder',outDir);
end
