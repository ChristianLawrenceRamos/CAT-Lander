
% CAT-LANDER V1.5
% Numerical solver regression verification
% Case 1: Nominal lunar descent

clear;
clc;

P = CAT_Parameters();

P.sim.caseID = 1;
P.failure.enabled = false;

fprintf('\n========================================\n');
fprintf(' CAT-LANDER V1.5 SOLVER VERIFICATION\n');
fprintf('========================================\n\n');

tic;

R = CAT_Simulate(P);

runtime = toc;

%% TEST 1: SUCCESSFUL TOUCHDOWN

assert(R.touchdown);

fprintf('[PASS] Lunar surface contact\n');

%% TEST 2: BASELINE FLIGHT TIME

assert(abs(R.metrics.flightTime-39.602) ...
    < 0.002);

fprintf('[PASS] Flight time: %.6f s\n', ...
    R.metrics.flightTime);

%% TEST 3: BASELINE TOUCHDOWN VELOCITY

assert(abs(R.metrics.finalVelocity+0.5) ...
    < 0.001);

fprintf('[PASS] Touchdown velocity: %.6f m/s\n', ...
    R.metrics.finalVelocity);

%% TEST 4: BASELINE FUEL CONSUMPTION

assert(abs(R.metrics.fuelUsed-303.578782) ...
    < 0.01);

fprintf('[PASS] Fuel consumed: %.6f kg\n', ...
    R.metrics.fuelUsed);

%% TEST 5: NOMINAL ENGINE HEALTH

assert(all(abs(R.engineHealth-1) < 1e-10));

fprintf('[PASS] Nominal engine health maintained\n');

%% TEST 6: NO FAILURE ACTIVATION

assert(~R.failure.occurred);
assert(~any(R.failureActive));
assert(~any(R.eventID == 3));

fprintf('[PASS] Failure correctly disabled\n');

%% TEST 7: AVAILABLE THRUST

assert(all(abs(R.availableThrust-44500) ...
    < 1e-8));

fprintf('[PASS] Nominal available thrust\n');

%% TEST 8: ENGINE OPERATING LIMITS

assert(all(R.thrust >= -1e-8));

assert(all(R.thrust <= ...
    R.availableThrust+1e-8));

assert(all(R.throttle <= ...
    P.engine.maxThrottle+1e-8));

assert(all(R.throttle == 0 | ...
    R.throttle >= P.engine.minThrottle-1e-8));

fprintf('[PASS] Engine operating limits\n');

%% TEST 9: TIME HISTORY INTEGRITY

assert(all(diff(R.time) > 0));

assert(length(R.time) == length(R.engineHealth));

assert(length(R.time) == length(R.thrust));

assert(length(R.time) == length(R.mass));

fprintf('[PASS] Time history integrity\n');

%% TEST 10: MISSION ACCEPTANCE

assert(R.metrics.safeTouchdown);

assert(R.metrics.reserveSatisfied);

assert(R.metrics.missionSuccess);

fprintf('[PASS] Mission acceptance criteria\n');

%% SUMMARY

fprintf('\n========================================\n');
fprintf(' SOLVER VERIFICATION: 10/10 PASS\n');
fprintf('========================================\n');

fprintf('\nSimulation runtime: %.3f s\n',runtime);

fprintf('Numerical samples: %d\n',length(R.time));

fprintf('Remaining propellant: %.4f kg\n', ...
    R.metrics.fuelRemaining);

fprintf('Peak thrust: %.4f kN\n', ...
    R.metrics.peakThrust/1000);

fprintf('Peak throttle: %.4f %%\n', ...
    R.metrics.peakThrottle*100);

fprintf('Saturation time: %.6f s\n', ...
    R.metrics.saturationTime);

fprintf('Delivered Delta-V: %.6f m/s\n', ...
    R.metrics.deliveredDeltaV);

%% SAVE SEPARATE REGRESSION RESULT

if ~isfolder('Results')
    mkdir('Results');
end

save(fullfile('Results', ...
    'CAT_V15_Case01_Regression.mat'),'P','R');

fprintf('\nRegression result saved successfully.\n');
