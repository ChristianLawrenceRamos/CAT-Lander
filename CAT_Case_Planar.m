% CAT_CASE_PLANAR V2.0
% Nominal planar reference, then Cases 4, 5 and 6.
% Stops before the failure matrix if the nominal
% model does not reproduce one-dimensional flight.

clear;
clc;
close all;

outDir = fullfile('Results','Planar_V2');

if ~isfolder(outDir)
    mkdir(outDir);
end

P0 = CAT_PlanarConfigure(CAT_Parameters());
P0.failure.enabled = false;

%% DERIVATIVE AGREEMENT WITH THE 1-D MODEL

[throttle,G] = CAT_Guidance(0,[ ...
    P0.initial.altitude
    P0.initial.velocity
    P0.initial.mass],P0,1);

dx1 = CAT_Dynamics(0,[ ...
    P0.initial.altitude
    P0.initial.velocity
    P0.initial.mass],P0,throttle,1);

xP = P0.planar.x0;
[dxP,info0] = CAT_PlanarDynamics(0,xP,P0,1);

derivativeError = norm([ ...
    dxP(3)-dx1(1)
    dxP(4)-dx1(2)
    dxP(7)-dx1(3)
    dxP(1)
    dxP(2)
    dxP(5)
    dxP(6)
]);

assert(derivativeError < 1e-8, ...
    'Planar derivatives do not match 1-D flight.');

% Positive pitch error must command a positive gimbal,
% and that gimbal must produce a restoring moment
% once the actuator has reached the command.
xErr = xP;
xErr(5) = 10*pi/180;
[~,infoErr] = CAT_PlanarDynamics(0,xErr,P0,1);

assert(infoErr.deltaCommand > 0);

xHeld = xErr;
xHeld(8) = infoErr.deltaCommand;
[~,infoHeld] = CAT_PlanarDynamics(0,xHeld,P0,1);

assert(infoHeld.moment < 0);

fprintf('[PASS] Planar derivative match: %.3e\n', ...
    derivativeError);
fprintf('[PASS] Restoring gimbal torque\n');

%% NOMINAL REFERENCE

fprintf('\nIntegrating nominal planar reference...\n');

Rref = CAT_PlanarSimulate(P0);
R1 = CAT_Simulate(P0);

nominalPass = Rref.metrics.safeTouchdown && ...
    Rref.metrics.reserveSatisfied && ...
    abs(Rref.metrics.flightTime-R1.metrics.flightTime) < 0.20 && ...
    abs(Rref.metrics.fuelUsed-R1.metrics.fuelUsed) < 2 && ...
    abs(Rref.metrics.finalVelocity-R1.metrics.finalVelocity) < 0.05 && ...
    abs(Rref.metrics.finalDownrange) < 1 && ...
    Rref.metrics.maxPitchDeg < 2;

fprintf('Nominal planar flight time: %.4f s\n', ...
    Rref.metrics.flightTime);
fprintf('One-dimensional flight time: %.4f s\n', ...
    R1.metrics.flightTime);
fprintf('Downrange at contact: %.4f m\n', ...
    Rref.metrics.finalDownrange);
fprintf('Peak pitch: %.4f deg\n', ...
    Rref.metrics.maxPitchDeg);
fprintf('Nominal agreement: %d\n',nominalPass);

runs = struct([]);
runs = addRun(runs,'NOMINAL','Planar reference',P0,Rref);

if ~nominalPass

    save(fullfile(outDir,'CAT_V20_Planar.mat'), ...
        'runs','Rref','R1','derivativeError','nominalPass');

    error(['Nominal planar reference failed verification. ' ...
        'Failure cases were not run.']);

end

%% FAILURE AND DISTURBANCE MATRIX

specs = {
    '4A','Gimbal limited to +/-3 deg at 400 m', ...
        struct('limit',3,'lock',false,'health',1,'theta',0,'rate',0); ...
    '4B','Gimbal locked at 0 deg at 400 m', ...
        struct('limit',0,'lock',true,'health',1,'theta',0,'rate',0); ...
    '5A','Initial pitch +10 deg', ...
        struct('limit',[],'lock',false,'health',1,'theta',10,'rate',0); ...
    '5B','Initial pitch -10 deg', ...
        struct('limit',[],'lock',false,'health',1,'theta',-10,'rate',0); ...
    '5C','Initial pitch rate +5 deg/s', ...
        struct('limit',[],'lock',false,'health',1,'theta',0,'rate',5); ...
    '5D','Initial pitch rate -5 deg/s', ...
        struct('limit',[],'lock',false,'health',1,'theta',0,'rate',-5); ...
    '6','20% thrust loss and +/-3 deg gimbal at 400 m', ...
        struct('limit',3,'lock',false,'health',0.80,'theta',0,'rate',0)
    };

for k = 1:size(specs,1)

    id = specs{k,1};
    description = specs{k,2};
    spec = specs{k,3};

    fprintf('\nIntegrating Case %s...\n',id);

    P = P0;
    P.planar.x0(5) = spec.theta*pi/180;
    P.planar.x0(6) = spec.rate*pi/180;

    altitudeFailure = ~isempty(spec.limit);

    P.planar.failureEnabled = altitudeFailure;

    if altitudeFailure
        P.planar.gimbalLimitAfter = spec.limit*pi/180;
        P.planar.lockAfter = spec.lock;
        P.planar.healthAfter = spec.health;
    end

    R = CAT_PlanarSimulate(P);
    runs = addRun(runs,id,description,P,R);

    fprintf('  touchdown speed %.3f m/s, miss %.2f m, pitch %.2f deg, success %d\n', ...
        abs(R.metrics.finalVelocity), ...
        R.metrics.finalDownrange, ...
        R.metrics.finalPitchDeg, ...
        R.metrics.missionSuccess);

end

%% EXPORT

summary = struct2table(arrayfun(@(r) r.summary,runs));
writetable(summary,fullfile(outDir,'CAT_Planar_Summary.csv'));

save(fullfile(outDir,'CAT_V20_Planar.mat'), ...
    'runs','Rref','R1','derivativeError','nominalPass');

plotPlanar(runs,outDir);

fprintf('\nPLANAR VERIFICATION COMPLETE\n');
fprintf('Derivative error: %.3e\n',derivativeError);
fprintf('Nominal agreement: %d\n',nominalPass);

function runs = addRun(runs,id,description,P,R)

s.id = string(id);
s.description = string(description);
s.flightTime_s = R.metrics.flightTime;
s.touchdownSpeed_mps = abs(R.metrics.finalVelocity);
s.downrange_m = R.metrics.finalDownrange;
s.finalPitch_deg = R.metrics.finalPitchDeg;
s.maxPitch_deg = R.metrics.maxPitchDeg;
s.maxGimbal_deg = R.metrics.maxGimbalDeg;
s.fuelUsed_kg = R.metrics.fuelUsed;
s.fuelRemaining_kg = R.metrics.fuelRemaining;
s.safeTouchdown = R.metrics.safeTouchdown;
s.reserveSatisfied = R.metrics.reserveSatisfied;
s.insideCorridor = R.metrics.insideCorridor;
s.missionSuccess = R.metrics.missionSuccess;
s.saturationTime_s = R.metrics.saturationTime;

item.id = id;
item.description = description;
item.P = P;
item.R = R;
item.summary = s;

if isempty(runs)
    runs = item;
else
    runs(end+1) = item; %#ok<AGROW>
end

end

function plotPlanar(runs,outDir)

fig = figure('Visible','off','Color','w','Position',[80 80 1100 720]);
tiledlayout(2,2,'Padding','compact');

colors = lines(numel(runs));

nexttile;
hold on;
for k = 1:numel(runs)
    plot(runs(k).R.time,runs(k).R.altitude, ...
        'Color',colors(k,:),'LineWidth',1.1, ...
        'DisplayName',runs(k).id);
end
grid on;
xlabel('Time [s]');
ylabel('Altitude [m]');
title('Altitude');
legend('Location','northeast');

nexttile;
hold on;
for k = 1:numel(runs)
    plot(runs(k).R.x,runs(k).R.altitude, ...
        'Color',colors(k,:),'LineWidth',1.1);
end
grid on;
xlabel('Downrange [m]');
ylabel('Altitude [m]');
title('Vertical profile');

nexttile;
hold on;
for k = 1:numel(runs)
    plot(runs(k).R.time,runs(k).R.theta*180/pi, ...
        'Color',colors(k,:),'LineWidth',1.1);
end
grid on;
xlabel('Time [s]');
ylabel('Pitch [deg]');
title('Pitch attitude');

nexttile;
names = {runs.id};
speed = arrayfun(@(r) abs(r.R.metrics.finalVelocity),runs);
bar(categorical(names),speed);
yline(1,'r--','1 m/s limit');
ylabel('Touchdown speed [m/s]');
title('Vertical touchdown speed');
grid on;

exportgraphics(fig,fullfile(outDir,'CAT_Planar_Overview.png'), ...
    'Resolution',140);
close(fig);

end
