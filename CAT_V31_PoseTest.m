% CAT_V31_POSETEST
% Known-angle checks and a few closed figures.
% Does not open the interactive animation loop.

clear;
clc;

outDir = fullfile('Results','V31_Frames');
if ~isfolder(outDir)
    mkdir(outDir);
end

rows = {};
dp = 10*pi/180;
dr = 10*pi/180;
n = CAT_Replay('thrustBody',dp,dr);
rows = add(rows,'Simultaneous gimbal has unit thrust', ...
    abs(norm(n)-1),1e-12);

n0 = CAT_Replay('thrustBody',0,0);
rows = add(rows,'Zero gimbal thrust is +z',norm(n0-[0;0;1]),1e-12);

pitchOnly = CAT_Replay('thrustBody',dp,0);
rows = add(rows,'Pitch gimbal has no roll component', ...
    abs(pitchOnly(2)),1e-12);

M = CAT_Replay('pose',20,10,400,0,dp,0);
bodyZ = M(1:3,1:3)*[0;0;1];
expected = [sin(dp);0;cos(dp)];
rows = add(rows,'Positive pitch points body +z toward +x', ...
    norm(bodyZ-expected),1e-12);
rows = add(rows,'Pose translation is the lateral position', ...
    norm(M(1:3,4)-[20;10;400]),1e-12);

N0 = CAT_Replay('nozzle',0,0,[0 0 1.65]);
rows = add(rows,'Zero gimbal nozzle matrix is identity', ...
    norm(N0-eye(4)),1e-12);

pivot = [0;0;1.65];
exitLocal = [0;0;0.58;1];
Nw = CAT_Replay('nozzle',dr,dp,pivot.');
exitWorld = Nw*exitLocal;
offset = exitWorld(1:3)-pivot;
thrust = CAT_Replay('thrustBody',dp,dr);
align = norm(cross(offset,thrust))/norm(offset);
rows = add(rows,'Nozzle exit stays opposite thrust', ...
    align,1e-10);
rows = add(rows,'Nozzle exit is anti-parallel to thrust', ...
    max(dot(offset,thrust),0),0);

exhaust = CAT_Replay('exhaustDirection',0,dp,0,dr,dp);
bodyExhaust = -CAT_Replay('thrustBody',dp,dr);
R = CAT_Replay('pose',0,0,0,0,dp,0);
worldExhaust = R(1:3,1:3)*bodyExhaust;
rows = add(rows,'Exhaust is opposite delivered thrust', ...
    norm(exhaust-worldExhaust/norm(worldExhaust)),1e-12);

legacy.time = [0;1];
legacy.altitude = [1000;0];
legacy.velocity = [-50;-0.5];
legacy.acceleration = [0;0];
legacy.mass = [12000;11700];
legacy.fuel = [2400;2100];
legacy.thrust = [30000;30000];
legacy.throttle = [0.7;0.7];
legacy.massFlow = [7;7];
legacy.engineHealth = [1;1];
A = CAT_Replay('build',legacy);
S = CAT_Replay('sample',A,legacy,CAT_Parameters(),0.5);
rows = add(rows,'One-dimensional replay has zero lateral state', ...
    abs(S.x)+abs(S.y)+abs(S.phi)+abs(S.theta)+abs(S.dRoll)+abs(S.dPitch), ...
    1e-12);

fig = figure('Visible','off','Color','k','Position',[80 80 960 720]);
ax = axes(fig,'Color','k');
hold(ax,'on');
L = CAT_Geometry(ax);
rows = add(rows,'Geometry nozzle starts at identity', ...
    norm(L.nozzle.Matrix-eye(4)),1e-12);
L.root.Matrix = CAT_Replay('pose',20,10,40,0,dp,0);
L.nozzle.Matrix = CAT_Replay('nozzle',dr,dp,L.nozzlePivot);
plot3(ax,[0 20],[0 10],[0 0],'c-','LineWidth',1.2);
plot3(ax,0,0,0,'wo','MarkerSize',8);
axis(ax,'equal');
grid(ax,'on');
xlabel(ax,'x [m]'); ylabel(ax,'y [m]'); zlabel(ax,'z [m]');
title(ax,'V3.1 pose: 20 m, 10 m, 10 deg pitch, 10 deg gimbal');
CAT_Camera(ax,40,7,20,10);
exportgraphics(fig,fullfile(outDir,'CAT_V31_Pose_Closeup.png'), ...
    'Resolution',140);
CAT_Camera(ax,40,8,20,10);
exportgraphics(fig,fullfile(outDir,'CAT_V31_Pose_TopDown.png'), ...
    'Resolution',140);
close(fig);

T = cell2table(rows,'VariableNames',{'Check','Error','Tolerance','Pass'});
writetable(T,fullfile(outDir,'CAT_V31_PoseChecks.csv'));
fprintf('POSE CHECKS %d / %d PASS\n',sum(T.Pass),height(T));
if ~all(T.Pass)
    disp(T);
    error('Pose checks failed.');
end

function rows = add(rows,name,err,tol)
rows(end+1,:) = {string(name),err,tol,err<=tol}; %#ok<AGROW>
end
