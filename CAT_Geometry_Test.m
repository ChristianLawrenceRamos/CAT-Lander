
%% CAT-LANDER GEOMETRY TEST BENCH
% Apollo-inspired configuration V1.2

clear;
clc;
close all;

%% 1. USER SETTINGS

enableDetails = true;
showGrid = true;
showLandingZone = true;

%% 2. CREATE FIGURE

fig = figure( ...
    'Name','CAT-Lander | Geometry V1.2', ...
    'Color',[0.04 0.06 0.10], ...
    'WindowState','maximized');

ax = axes('Parent',fig);

hold(ax,'on');
axis(ax,'equal');
axis(ax,'vis3d');

set(ax, ...
    'Color',[0.04 0.06 0.10], ...
    'XColor',[0.8 0.85 0.9], ...
    'YColor',[0.8 0.85 0.9], ...
    'ZColor',[0.8 0.85 0.9], ...
    'GridAlpha',0.15, ...
    'FontSize',12);

%% 3. CREATE SPACECRAFT

L = CAT_Geometry(ax);

if enableDetails
    CAT_Geometry_Details(L);
end

%% 4. TEST SURFACE

[X,Y] = meshgrid(-8:0.5:8);

Z = zeros(size(X))-0.015;

surf(ax,X,Y,Z, ...
    'FaceColor',[0.30 0.32 0.35], ...
    'EdgeColor','none', ...
    'FaceLighting','gouraud');

%% 5. LANDING ZONE

if showLandingZone

    theta = linspace(0,2*pi,200);

    plot3(ax, ...
        5*cos(theta), ...
        5*sin(theta), ...
        0.02*ones(size(theta)), ...
        '--', ...
        'Color',[0.20 0.75 0.90], ...
        'LineWidth',1.5);

end

%% 6. CAMERA

view(ax,35,18);

xlim(ax,[-6 6]);
ylim(ax,[-6 6]);
zlim(ax,[0 8]);

camproj(ax,'perspective');

%% 7. LIGHTING

light(ax, ...
    'Position',[-10 -8 15], ...
    'Style','infinite', ...
    'Color',[1.0 0.96 0.88]);

light(ax, ...
    'Position',[8 10 6], ...
    'Style','infinite', ...
    'Color',[0.35 0.45 0.60]);

lighting(ax,'gouraud');
material(ax,'dull');

%% 8. ENGINEERING DISPLAY

title(ax, ...
    'CAT-LANDER | APOLLO-INSPIRED CONFIGURATION', ...
    'Color',[0.9 0.95 1.0], ...
    'FontSize',18, ...
    'FontWeight','bold');

xlabel(ax,'X [m]');
ylabel(ax,'Y [m]');
zlabel(ax,'Z [m]');

if showGrid
    grid(ax,'on');
else
    axis(ax,'off');
end

rotate3d(fig,'on');

%% 9. EXPORT PRESENTATION IMAGE

if ~exist('Results','dir')
    mkdir('Results');
end

drawnow;

exportgraphics(ax, ...
    fullfile('Results','CAT_Geometry_V12.png'), ...
    'Resolution',300);

%% 10. STATUS

fprintf('\n========================================\n');
fprintf('CAT-LANDER GEOMETRY V1.2\n');
fprintf('========================================\n');

fprintf('Vehicle height: %.2f m\n',L.height);
fprintf('Landing footprint: %.2f m\n', ...
    L.footprintDiameter);

fprintf('Geometry details enabled: %d\n', ...
    enableDetails);

fprintf('Presentation image exported.\n');
fprintf('Results/CAT_Geometry_V12.png\n');

fprintf('========================================\n');
        