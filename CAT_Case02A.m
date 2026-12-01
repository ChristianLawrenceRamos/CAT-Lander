
% CAT-LANDER V1.5
% AE 267 - Space Propulsion Systems
%
% CASE 2A:
% Permanent 20% thrust loss at 800 m
%
% Objectives:
% 1. Verify altitude-triggered failure activation
% 2. Verify permanent propulsion degradation
% 3. Evaluate guidance compensation
% 4. Compare against nominal Case 1
% 5. Export engineering results

clear;
clc;
close all;

%% 1. LOAD MASTER PARAMETERS

P = CAT_Parameters();

%% 2. CONFIGURE CASE 2A

P.sim.caseID = 2;

P.failure.enabled = true;

P.failure.thrustLoss = 0.20;

P.failure.triggerAltitude = 800;

P.failure.permanent = true;

P.failure.healthAfter = ...
    1-P.failure.thrustLoss;

P.failure.availableThrustAfter = ...
    P.engine.maxThrust * ...
    P.failure.healthAfter;

caseLabel = '2A';

%% 3. PRINT EXPERIMENT CONFIGURATION

fprintf('\n========================================\n');
fprintf(' CAT-LANDER V1.5 - CASE 2A\n');
fprintf('========================================\n\n');

fprintf('Initial altitude:       %.2f m\n', ...
    P.initial.altitude);

fprintf('Initial velocity:       %.2f m/s\n', ...
    P.initial.velocity);

fprintf('Initial vehicle mass:   %.2f kg\n', ...
    P.initial.mass);

fprintf('Nominal thrust:         %.2f kN\n', ...
    P.engine.maxThrust/1000);

fprintf('Thrust loss:            %.2f %%\n', ...
    100*P.failure.thrustLoss);

fprintf('Failure altitude:       %.2f m\n', ...
    P.failure.triggerAltitude);

fprintf('Post-failure health:    %.2f %%\n', ...
    100*P.failure.healthAfter);

fprintf('Degraded capacity:      %.2f kN\n', ...
    P.failure.availableThrustAfter/1000);

%% 4. LOAD VERIFIED NOMINAL BASELINE

baselineFile = fullfile( ...
    'Results','CAT_V15_Case01_Regression.mat');

assert(isfile(baselineFile), ...
    'Verified Case 1 baseline file not found.');

B = load(baselineFile,'P','R');

R0 = B.R;

%% 5. RUN FAILURE SIMULATION

fprintf('\nRunning Case 2A simulation...\n');

tic;

R = CAT_Simulate(P);

runtime = toc;

fprintf('Simulation completed in %.3f s.\n', ...
    runtime);

%% 6. FAILURE EVENT VERIFICATION

fprintf('\n========================================\n');
fprintf(' FAILURE EVENT VERIFICATION\n');
fprintf('========================================\n\n');

tol = 1e-8;

% Test 1: Failure detected

assert(R.failure.occurred);

fprintf('[PASS] Failure successfully activated\n');

% Test 2: Exactly one failure event

assert(sum(R.eventID == 3) == 1);

fprintf('[PASS] Single failure activation\n');

% Test 3: Correct failure altitude

assert(abs(R.failure.altitude-800) < 1e-6);

fprintf('[PASS] Failure altitude: %.6f m\n', ...
    R.failure.altitude);

% Test 4: Valid failure time

assert(R.failure.time > 0);

assert(R.failure.time < R.time(end));

fprintf('[PASS] Failure time: %.6f s\n', ...
    R.failure.time);

% Test 5: Nominal health before failure

pre = R.time < R.failure.time;

post = R.time >= R.failure.time;

assert(any(pre) && any(post));

assert(all(abs(R.engineHealth(pre)-1) < tol));

fprintf('[PASS] Nominal health before failure\n');

% Test 6: Permanent degraded health

assert(all(abs(R.engineHealth(post)-0.8) ...
    < tol));

assert(all(R.failureActive(post)));

assert(~any(R.failureActive(pre)));

fprintf('[PASS] Permanent degraded health\n');

% Test 7: Correct available thrust

assert(all(abs(R.availableThrust(pre)-44500) ...
    < tol));

assert(all(abs(R.availableThrust(post)-35600) ...
    < tol));

fprintf('[PASS] Available thrust transition\n');

% Test 8: Actual thrust within capacity

assert(all(R.thrust >= -tol));

assert(all(R.thrust <= ...
    R.availableThrust+tol));

fprintf('[PASS] Thrust operating limits\n');

% Test 9: Failure event state consistency

kf = find(post,1,'first');

assert(abs(R.time(kf)-R.failure.time) < tol);

assert(abs(R.altitude(kf)- ...
    R.failure.altitude) < 1e-6);

assert(abs(R.velocity(kf)- ...
    R.failure.velocity) < 1e-6);

assert(abs(R.mass(kf)- ...
    R.failure.mass) < 1e-6);

fprintf('[PASS] Failure event state consistency\n');

% Test 10: Time history integrity

assert(all(diff(R.time) > 0));

assert(length(R.time) == ...
    length(R.engineHealth));

assert(length(R.time) == ...
    length(R.availableThrust));

fprintf('[PASS] Time history integrity\n');

fprintf('\n========================================\n');
fprintf(' FAILURE EVENT CHECKS: 10/10 PASS\n');
fprintf('========================================\n');

%% 7. ANALYZE FAILURE TRANSITION

xf = [
    R.failure.altitude;
    R.failure.velocity;
    R.failure.mass
];

[uBefore,GBefore] = CAT_Guidance( ...
    R.failure.time,xf,P,1.0);

[uAfter,GAfter] = CAT_Guidance( ...
    R.failure.time,xf,P,0.8);

fprintf('\nFAILURE TRANSITION\n');

fprintf('Failure velocity:       %.6f m/s\n', ...
    R.failure.velocity);

fprintf('Failure mass:           %.6f kg\n', ...
    R.failure.mass);

fprintf('Throttle before:        %.4f %%\n', ...
    100*uBefore);

fprintf('Throttle after:         %.4f %%\n', ...
    100*uAfter);

fprintf('Thrust before:          %.4f kN\n', ...
    GBefore.actualThrust/1000);

fprintf('Thrust after:           %.4f kN\n', ...
    GAfter.actualThrust/1000);

fprintf('Acceleration before:    %.6f m/s^2\n', ...
    GBefore.actualAcceleration);

fprintf('Acceleration after:     %.6f m/s^2\n', ...
    GAfter.actualAcceleration);

fprintf('Mass flow before:       %.6f kg/s\n', ...
    GBefore.massFlow);

fprintf('Mass flow after:        %.6f kg/s\n', ...
    GAfter.massFlow);

%% 8. MISSION PERFORMANCE

fprintf('\n========================================\n');
fprintf(' CASE 2A MISSION PERFORMANCE\n');
fprintf('========================================\n\n');

fprintf('Termination status:     %s\n', ...
    R.status);

fprintf('Flight time:            %.6f s\n', ...
    R.metrics.flightTime);

fprintf('Touchdown velocity:     %.6f m/s\n', ...
    R.metrics.finalVelocity);

fprintf('Fuel consumed:          %.6f kg\n', ...
    R.metrics.fuelUsed);

fprintf('Fuel remaining:         %.6f kg\n', ...
    R.metrics.fuelRemaining);

fprintf('Reserve margin:         %.6f kg\n', ...
    R.metrics.reserveMargin);

fprintf('Peak thrust:            %.6f kN\n', ...
    R.metrics.peakThrust/1000);

fprintf('Peak throttle:          %.6f %%\n', ...
    100*R.metrics.peakThrottle);

fprintf('Peak requested throttle: %.6f %%\n', ...
    100*R.metrics.peakRawThrottle);

fprintf('Peak thrust deficit:    %.6f N\n', ...
    R.metrics.peakThrustDeficit);

fprintf('Saturation time:        %.6f s\n', ...
    R.metrics.saturationTime);

fprintf('Post-failure duration:  %.6f s\n', ...
    R.metrics.postFailureDuration);

fprintf('Delivered Delta-V:      %.6f m/s\n', ...
    R.metrics.deliveredDeltaV);

%% 9. MISSION ACCEPTANCE

fprintf('\nMISSION ACCEPTANCE\n');

if R.metrics.safeTouchdown
    fprintf('Safe touchdown:         PASS\n');
else
    fprintf('Safe touchdown:         FAIL\n');
end

if R.metrics.reserveSatisfied
    fprintf('Propellant reserve:     PASS\n');
else
    fprintf('Propellant reserve:     FAIL\n');
end

if R.metrics.missionSuccess
    fprintf('Mission outcome:        SUCCESS\n');
else
    fprintf('Mission outcome:        FAILURE\n');
end

%% 10. COMPARE WITH NOMINAL BASELINE

Metric = [
    "Flight time [s]";
    "Final velocity [m/s]";
    "Fuel consumed [kg]";
    "Fuel remaining [kg]";
    "Peak thrust [kN]";
    "Peak throttle [%]";
    "Saturation time [s]";
    "Delivered Delta-V [m/s]"
];

Case1 = [
    R0.metrics.flightTime;
    R0.metrics.finalVelocity;
    R0.metrics.fuelUsed;
    R0.metrics.fuelRemaining;
    R0.metrics.peakThrust/1000;
    100*R0.metrics.peakThrottle;
    R0.metrics.saturationTime;
    R0.metrics.deliveredDeltaV
];

Case2A = [
    R.metrics.flightTime;
    R.metrics.finalVelocity;
    R.metrics.fuelUsed;
    R.metrics.fuelRemaining;
    R.metrics.peakThrust/1000;
    100*R.metrics.peakThrottle;
    R.metrics.saturationTime;
    R.metrics.deliveredDeltaV
];

Difference = Case2A-Case1;

Comparison = table( ...
    Metric,Case1,Case2A,Difference);

fprintf('\n========================================\n');
fprintf(' CASE 1 VS CASE 2A\n');
fprintf('========================================\n\n');

disp(Comparison);

%% 11. CREATE COMPARATIVE FIGURE

fig = figure( ...
    'Name','CAT-Lander Case 2A', ...
    'Color',[0.08 0.09 0.12], ...
    'Position',[100 100 1500 900]);

tl = tiledlayout(fig,3,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

title(tl, ...
    'CAT-LANDER | CASE 2A | 20% THRUST LOSS AT 800 m', ...
    'Color','w', ...
    'FontSize',16, ...
    'FontWeight','bold');

cNom = [0.35 0.75 1.00];

cFail = [1.00 0.65 0.20];

cLimit = [1.00 0.35 0.35];

tf = R.failure.time;

% Plot 1: Altitude

ax = nexttile;

plot(R0.time,R0.altitude, ...
    '--','Color',cNom,'LineWidth',2);

hold on;

plot(R.time,R.altitude, ...
    'Color',cFail,'LineWidth',1.5);

xline(tf,':r','Failure');

ylabel('Altitude [m]');

title('Descent Trajectory');

legend('Case 1','Case 2A', ...
    'Location','northeast');

styleAxes(ax);

% Plot 2: Vertical velocity

ax = nexttile;

plot(R0.time,R0.velocity, ...
    '--','Color',cNom,'LineWidth',2);

hold on;

plot(R.time,R.velocity, ...
    'Color',cFail,'LineWidth',1.5);

xline(tf,':r');

yline(-P.requirements.maxTouchdownSpeed, ...
    ':','Color',cLimit);

ylabel('Velocity [m/s]');

title('Vertical Velocity');

styleAxes(ax);

% Plot 3: Actual and available thrust

ax = nexttile;

plot(R0.time,R0.thrust/1000, ...
    '--','Color',cNom,'LineWidth',2);

hold on;

plot(R.time,R.thrust/1000, ...
    'Color',cFail,'LineWidth',1.5);

stairs(R.time,R.availableThrust/1000, ...
    'Color',cLimit,'LineWidth',2);

xline(tf,':r');

ylabel('Thrust [kN]');

title('Propulsion Performance');

legend('Nominal actual thrust', ...
    'Degraded actual thrust', ...
    'Available thrust', ...
    'Location','best');

styleAxes(ax);

% Plot 4: Throttle compensation

ax = nexttile;

plot(R0.time,100*R0.throttle, ...
    '--','Color',cNom,'LineWidth',2);

hold on;

plot(R.time,100*R.throttle, ...
    'Color',cFail,'LineWidth',1.5);

yline(100,':','Color',cLimit);

xline(tf,':r');

ylabel('Throttle [%]');

ylim([0 110]);

title('Guidance Compensation');

legend('Case 1','Case 2A', ...
    'Location','best');

styleAxes(ax);

% Plot 5: Remaining propellant

ax = nexttile;

plot(R0.time,R0.fuel, ...
    '--','Color',cNom,'LineWidth',2);

hold on;

plot(R.time,R.fuel, ...
    'Color',cFail,'LineWidth',1.5);

yline(P.requirements.minPropellant, ...
    ':','Color',cLimit);

xline(tf,':r');

ylabel('Propellant [kg]');

title('Propellant Consumption');

styleAxes(ax);

% Plot 6: Engine health

ax = nexttile;

stairs(R.time,100*R.engineHealth, ...
    'Color',cFail,'LineWidth',2);

hold on;

xline(tf,':r');

ylabel('Engine Health [%]');

ylim([0 110]);

title('Permanent Propulsion Degradation');

styleAxes(ax);

%% 12. EXPORT RESULTS

if ~isfolder('Results')
    mkdir('Results');
end

save(fullfile('Results', ...
    'CAT_V15_Case02A.mat'), ...
    'P','R','R0','Comparison','caseLabel');

writetable(Comparison, ...
    fullfile('Results', ...
    'CAT_V15_Case02A_Comparison.csv'));

exportgraphics(fig, ...
    fullfile('Results', ...
    'CAT_V15_Case02A_Analysis.png'), ...
    'Resolution',300);

fprintf('\n========================================\n');
fprintf(' CASE 2A RESULTS EXPORTED\n');
fprintf('========================================\n');

fprintf('CAT_V15_Case02A.mat\n');
fprintf('CAT_V15_Case02A_Comparison.csv\n');
fprintf('CAT_V15_Case02A_Analysis.png\n');

%% LOCAL FUNCTION: PLOT STYLING

function styleAxes(ax)

set(ax, ...
    'Color',[0.12 0.14 0.18], ...
    'XColor',[0.9 0.9 0.9], ...
    'YColor',[0.9 0.9 0.9], ...
    'GridColor',[0.6 0.6 0.6], ...
    'GridAlpha',0.18, ...
    'FontSize',11, ...
    'LineWidth',1);

grid(ax,'on');

xlabel(ax,'Time [s]');

ax.Title.Color = [1 1 1];

lgd = ax.Legend;

if ~isempty(lgd)
    lgd.TextColor = [1 1 1];
    lgd.Color = [0.12 0.14 0.18];
    lgd.EdgeColor = [0.4 0.4 0.4];
end

end
