
% CAT-LANDER V1.5
% Health-aware guidance verification

clear;
clc;

P = CAT_Parameters();

x = [
    P.initial.altitude;
    P.initial.velocity;
    P.initial.mass
];

tol = 1e-8;

fprintf('\n========================================\n');
fprintf(' CAT-LANDER V1.5 GUIDANCE VERIFICATION\n');
fprintf('========================================\n\n');

%% TEST 1: BACKWARD COMPATIBILITY

[uOld,GOld] = CAT_Guidance(0,x,P);

[uNom,GNom] = CAT_Guidance(0,x,P,1.0);

assert(abs(uOld-uNom) < tol);

assert(abs(GOld.actualThrust - ...
    GNom.actualThrust) < tol);

fprintf('[PASS] Backward compatibility\n');

%% TEST 2: NOMINAL REFERENCE VELOCITY

expectedVref = -sqrt( ...
    P.guidance.vTouchdown^2 + ...
    2*P.guidance.aRef*x(1));

assert(abs(GNom.referenceVelocity - ...
    expectedVref) < tol);

fprintf('[PASS] Reference velocity: %.4f m/s\n', ...
    GNom.referenceVelocity);

%% TEST 3: NOMINAL GUIDANCE COMMAND

assert(uNom >= P.engine.minThrottle);
assert(uNom <= P.engine.maxThrottle);
assert(~GNom.saturated);

fprintf('[PASS] Nominal throttle: %.2f%%\n', ...
    100*uNom);

fprintf('       Commanded thrust: %.2f kN\n', ...
    GNom.commandedThrust/1000);

%% TEST 4: 20 PERCENT LOSS COMPENSATION

[u20,G20] = CAT_Guidance(0,x,P,0.80);

assert(u20 > uNom);

assert(abs(G20.actualThrust - ...
    GNom.actualThrust) < tol);

assert(~G20.saturated);

assert(G20.thrustDemandSatisfied);

fprintf('[PASS] 20%% loss compensation: %.2f%% throttle\n', ...
    100*u20);

%% TEST 5: 30 PERCENT LOSS SATURATION

[u30,G30] = CAT_Guidance(0,x,P,0.70);

assert(abs(u30-P.engine.maxThrottle) < tol);

assert(G30.saturated);

assert(abs(G30.actualThrust-31150) < tol);

assert(G30.thrustDeficit > 0);

fprintf('[PASS] 30%% loss saturation\n');

fprintf('       Requested throttle: %.2f%%\n', ...
    100*G30.rawThrottle);

fprintf('       Actual throttle: %.2f%%\n', ...
    100*u30);

fprintf('       Thrust deficit: %.2f kN\n', ...
    G30.thrustDeficit/1000);

%% TEST 6: TOTAL ENGINE FAILURE

[uFail,GFail] = CAT_Guidance(0,x,P,0);

assert(uFail == 0);
assert(GFail.actualThrust == 0);
assert(GFail.massFlow == 0);
assert(isfinite(GFail.rawThrottle));
assert(~GFail.thrustDemandSatisfied);

fprintf('[PASS] Total engine failure handling\n');

%% TEST 7: PROPELLANT DEPLETION

xEmpty = x;

xEmpty(3) = P.vehicle.dryMass;

[uEmpty,GEmpty] = ...
    CAT_Guidance(0,xEmpty,P,1.0);

assert(uEmpty == 0);
assert(GEmpty.actualThrust == 0);
assert(GEmpty.massFlow == 0);

fprintf('[PASS] Propellant depletion handling\n');

%% TEST 8: GUIDANCE-DYNAMICS CONSISTENCY

healthValues = [1.0,0.80,0.70,0.0];

for k = 1:length(healthValues)

    health = healthValues(k);

    [u,G] = CAT_Guidance(0,x,P,health);

    [dx,E] = CAT_Dynamics( ...
        0,x,P,u,health);

    assert(abs(G.actualThrust - ...
        E.actualThrust) < tol);

    assert(abs(G.actualAcceleration - ...
        dx(2)) < tol);

    assert(abs(G.massFlow + ...
        dx(3)) < tol);

end

fprintf('[PASS] Guidance-dynamics consistency\n');

%% TEST 9: ENGINE HEALTH TELEMETRY

assert(abs(G20.engineHealth-0.80) < tol);

assert(abs(G20.thrustLoss-0.20) < tol);

assert(abs(G20.availableThrust-35600) < tol);

assert(G20.engineDegraded);

assert(strcmp(G20.engineStatus,'DEGRADED'));

fprintf('[PASS] Engine health telemetry\n');

%% TEST 10: TERMINAL DESCENT GUIDANCE

xTerminal = [
    5;
    -sqrt(P.guidance.vTouchdown^2 + ...
    2*P.guidance.aRef*5);
    11700
];

[uTerminal,GTerminal] = ...
    CAT_Guidance(0,xTerminal,P,1.0);

assert(strcmp(GTerminal.phase, ...
    'TERMINAL DESCENT'));

assert(isfinite(uTerminal));

assert(abs(GTerminal.velocityError) < tol);

fprintf('[PASS] Terminal descent guidance\n');

%% FINAL VERIFICATION

fprintf('\n========================================\n');
fprintf(' GUIDANCE VERIFICATION: 10/10 PASS\n');
fprintf('========================================\n');
