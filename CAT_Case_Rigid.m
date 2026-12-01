% CAT_CASE_RIGID V3.0
% Runs only the checks and the two requested cases.
% The planar agreement test is a hard gate.

clear;
clc;
close all;

outDir = fullfile('Results','Rigid_V3');

if ~isfolder(outDir)
    mkdir(outDir);
end

P = CAT_RigidConfigure(CAT_Parameters());
P.failure.enabled = false;

% Planar slice: no lateral state and no gimbal.
x = P.rigid.x0;
[dxR,infoR] = CAT_RigidDynamics(0,x,P,1);

Pp = CAT_PlanarConfigure(CAT_Parameters());
Pp.failure.enabled = false;
[dxP,infoP] = CAT_PlanarDynamics(0,Pp.planar.x0,Pp,1);

sliceError = norm([ ...
    dxR(4)-dxP(2)
    dxR(6)-dxP(4)
    dxR(13)-dxP(7)
    dxR(5)
    dxR(8)-dxP(6)
    infoR.thrust-infoP.thrust
]);

assert(sliceError < 1e-6, ...
    'Rigid-body planar slice does not match planar dynamics.');

xRoll = P.rigid.x0;
xRoll(7) = 10*pi/180;
[~,Groll] = CAT_RigidGuidance(0,xRoll,P,1);
assert(Groll.deltaRollCommand > 0);
xHeld = xRoll;
xHeld(14) = Groll.deltaRollCommand;
dxHeld = CAT_RigidDynamics(0,xHeld,P,1);
assert(dxHeld(10) < 0, ...
    'Roll gimbal torque is not restoring.');

fprintf('[PASS] Rigid planar-slice error: %.3e\n',sliceError);
fprintf('[PASS] Restoring roll torque\n');

fprintf('Integrating centered 3-D reference...\n');
R0 = CAT_RigidSimulate(P);
Rplanar = CAT_PlanarSimulate(Pp);

centeredPass = R0.metrics.safeTouchdown && ...
    abs(R0.metrics.flightTime-Rplanar.metrics.flightTime) < 0.5 && ...
    abs(R0.metrics.fuelUsed-Rplanar.metrics.fuelUsed) < 3 && ...
    R0.metrics.finalMiss < 1;

fprintf('3-D reference flight time %.4f s, planar %.4f s\n', ...
    R0.metrics.flightTime,Rplanar.metrics.flightTime);
fprintf('3-D miss %.4f m, fuel %.3f kg\n', ...
    R0.metrics.finalMiss,R0.metrics.fuelUsed);
fprintf('Centered agreement: %d\n',centeredPass);

if ~centeredPass
    save(fullfile(outDir,'CAT_V30_Rigid.mat'), ...
        'R0','Rplanar','sliceError','centeredPass');
    error(['Centered 3-D reference failed. ' ...
        'Cases 8 and 9 were not run.']);
end

fprintf('Integrating Case 8...\n');
P8 = P;
P8.rigid.x0(1) = 20;
P8.rigid.x0(2) = 10;
P8.sim.fileTag = "Case08";
P8.sim.caseLabel = 'CASE 8 | LATERAL OFFSET 20 m, 10 m';
R8 = CAT_RigidSimulate(P8);

fprintf('Integrating Case 9...\n');
P9 = P8;
P9.rigid.failureEnabled = true;
P9.rigid.healthAfter = 0.70;
P9.sim.fileTag = "Case09";
P9.sim.caseLabel = 'CASE 9 | OFFSET PLUS 30% THRUST LOSS AT 400 m';
R9 = CAT_RigidSimulate(P9);

rows = {
    '3D-N',R0.metrics.flightTime,abs(R0.metrics.finalVelocity), ...
        R0.metrics.finalMiss,R0.metrics.fuelUsed, ...
        R0.metrics.safeTouchdown,R0.metrics.missionSuccess
    '8',R8.metrics.flightTime,abs(R8.metrics.finalVelocity), ...
        R8.metrics.finalMiss,R8.metrics.fuelUsed, ...
        R8.metrics.safeTouchdown,R8.metrics.missionSuccess
    '9',R9.metrics.flightTime,abs(R9.metrics.finalVelocity), ...
        R9.metrics.finalMiss,R9.metrics.fuelUsed, ...
        R9.metrics.safeTouchdown,R9.metrics.missionSuccess
    };

summary = cell2table(rows,'VariableNames',{ ...
    'Case','FlightTime_s','TouchdownSpeed_mps','Miss_m', ...
    'FuelUsed_kg','SafeTouchdown','MissionSuccess'});

writetable(summary,fullfile(outDir,'CAT_Rigid_Summary.csv'));
save(fullfile(outDir,'CAT_V30_Rigid.mat'), ...
    'R0','R8','R9','Rplanar','sliceError','centeredPass','summary');

fig = figure('Visible','off','Color','w','Position',[80 80 980 420]);
tiledlayout(1,2,'Padding','compact');
nexttile;
hold on;
plot(R8.time,R8.altitude,'b','LineWidth',1.2);
plot(R9.time,R9.altitude,'r','LineWidth',1.2);
grid on;
xlabel('Time [s]');
ylabel('Altitude [m]');
legend('Case 8','Case 9');
title('Altitude');
nexttile;
hold on;
plot(R8.x,R8.y,'b','LineWidth',1.2);
plot(R9.x,R9.y,'r','LineWidth',1.2);
plot(0,0,'ko');
grid on;
axis equal;
xlabel('x [m]');
ylabel('y [m]');
title('Ground track');
exportgraphics(fig,fullfile(outDir,'CAT_Rigid_Overview.png'), ...
    'Resolution',140);
close(fig);

fprintf('\nRIGID CASES COMPLETE\n');
fprintf('Case 8 success %d, miss %.2f m, speed %.3f m/s\n', ...
    R8.metrics.missionSuccess,R8.metrics.finalMiss, ...
    abs(R8.metrics.finalVelocity));
fprintf('Case 9 success %d, miss %.2f m, speed %.3f m/s\n', ...
    R9.metrics.missionSuccess,R9.metrics.finalMiss, ...
    abs(R9.metrics.finalVelocity));
