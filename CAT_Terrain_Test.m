
%% CAT-LANDER TERRAIN TEST V1.0
% AE 267 - Space Propulsion Systems

clear;
clc;
close all;

%% 1. USER CONFIGURATION

enableDetails = true;
showGrid = false;
showLandingZone = true;

% Camera modes:
% 1 = Cinematic spacecraft view
% 2 = Wide terrain view
% 3 = Top-down landing zone
% 4 = Ground observer

cameraMode = 1;

% Spacecraft altitude above landing surface
landerAltitude = 0;

%% 2. CREATE FIGURE

fig = figure( ...
    'Name','CAT-Lander | Lunar Environment V1.0', ...
    'Color',[0 0 0], ...
    'NumberTitle','off', ...
    'WindowState','maximized', ...
    'Renderer','opengl');

ax = axes('Parent',fig);

hold(ax,'on');

set(ax, ...
    'Color',[0 0 0], ...
    'XColor',[0.65 0.70 0.75], ...
    'YColor',[0.65 0.70 0.75], ...
    'ZColor',[0.65 0.70 0.75], ...
    'FontSize',11);

axis(ax,'equal');
axis(ax,'vis3d');

%% 3. GENERATE LUNAR TERRAIN

fprintf('Generating lunar terrain...\n');

T = CAT_Terrain(ax);

if ~showLandingZone
    set(T.markings,'Visible','off');
end

%% 4. GENERATE SPACECRAFT

fprintf('Generating CAT-Lander geometry...\n');

L = CAT_Geometry(ax);

if enableDetails
    CAT_Geometry_Details(L);
end

L.root.Matrix = makehgtform( ...
    'translate',[0 0 landerAltitude]);

%% 5. LIGHTING

% Main directional sunlight
light(ax, ...
    'Position',[-100 -60 35], ...
    'Style','infinite', ...
    'Color',[1.00 0.96 0.88]);

% Weak fill light for geometry visibility
light(ax, ...
    'Position',[40 70 25], ...
    'Style','infinite', ...
    'Color',[0.18 0.20 0.24]);

lighting(ax,'gouraud');
material(ax,'dull');

%% 6. CAMERA CONFIGURATION

switch cameraMode

    case 1

        cameraName = 'Cinematic spacecraft';

        xlim(ax,[-22 22]);
        ylim(ax,[-22 22]);
        zlim(ax,[-5 18]);

        campos(ax,[24 -30 14]);
        camtarget(ax,[0 0 2.5]);
        camup(ax,[0 0 1]);
        camva(ax,36);

        camproj(ax,'perspective');

    case 2

        cameraName = 'Wide terrain';

        xlim(ax,[-100 100]);
        ylim(ax,[-100 100]);
        zlim(ax,[-10 30]);

        view(ax,40,30);

        camproj(ax,'orthographic');

    case 3

        cameraName = 'Top-down landing zone';

        xlim(ax,[-35 35]);
        ylim(ax,[-35 35]);
        zlim(ax,[-5 15]);

        view(ax,0,90);

        camproj(ax,'orthographic');

    case 4

        cameraName = 'Ground observer';

        xlim(ax,[-30 30]);
        ylim(ax,[-30 30]);
        zlim(ax,[-5 18]);

        campos(ax,[18 -22 2.5]);
        camtarget(ax,[0 0 3]);
        camup(ax,[0 0 1]);
        camva(ax,40);

        camproj(ax,'perspective');

    otherwise

        error('Invalid cameraMode. Select 1-4.');

end

%% 7. DISPLAY SETTINGS

if showGrid

    axis(ax,'on');
    grid(ax,'on');

    xlabel(ax,'X [m]');
    ylabel(ax,'Y [m]');
    zlabel(ax,'Altitude [m]');

else

    axis(ax,'off');

end

title(ax, ...
    'CAT-LANDER | LUNAR ENVIRONMENT', ...
    'Color',[0.90 0.93 0.97], ...
    'FontSize',18, ...
    'FontWeight','bold');

rotate3d(fig,'on');

drawnow;

%% 8. VERIFY LANDING ZONE

R = hypot(T.X,T.Y);

landingMask = R <= T.landingRadius;

maxLandingError = max(abs(T.Z(landingMask)));

assert(maxLandingError < 1e-10, ...
    'Landing zone is not flat.');

assert(all(isfinite(T.Z(:))), ...
    'Terrain contains invalid elevation values.');

%% 9. EXPORT RESULTS

if ~exist('Results','dir')
    mkdir('Results');
end

filename = sprintf( ...
    'CAT_Terrain_View%02d.png',cameraMode);

outputPath = fullfile('Results',filename);

exportgraphics(ax,outputPath, ...
    'Resolution',300, ...
    'BackgroundColor',[0 0 0]);

%% 10. TEST SUMMARY

fprintf('\n');
fprintf('====================================\n');
fprintf(' CAT-LANDER TERRAIN TEST V1.0\n');
fprintf('====================================\n');

fprintf('Terrain size:       %.0f x %.0f m\n', ...
    T.config.terrainSize,T.config.terrainSize);

fprintf('Grid resolution:    %.2f m\n', ...
    T.config.resolution);

fprintf('Crater count:       %d\n', ...
    T.craterCount);

fprintf('Rock count:         %d\n', ...
    T.rockCount);

fprintf('Landing radius:     %.2f m\n', ...
    T.landingRadius);

fprintf('Landing flatness:   %.3e m\n', ...
    maxLandingError);

fprintf('Minimum elevation:  %.3f m\n', ...
    min(T.Z(:)));

fprintf('Maximum elevation:  %.3f m\n', ...
    max(T.Z(:)));

fprintf('Spacecraft altitude: %.2f m\n', ...
    landerAltitude);

fprintf('Camera:             %s\n',cameraName);

fprintf('Terrain checks:     PASS\n');

fprintf('Image saved:        %s\n',outputPath);

fprintf('====================================\n');
