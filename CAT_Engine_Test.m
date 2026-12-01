
% CAT-LANDER V1.5
% Centralized engine unit verification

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
fprintf(' CAT-LANDER V1.5 ENGINE VERIFICATION\n');
fprintf('========================================\n\n');

%% TEST 1: NOMINAL MAXIMUM THRUST

E = CAT_Engine(x,P,1.0,1.0);

assert(abs(E.actualThrust - 44500) < tol);

fprintf('[PASS] Nominal maximum thrust: %.2f kN\n', ...
    E.actualThrust/1000);

%% TEST 2: MINIMUM THROTTLE

E = CAT_Engine(x,P,0.1,1.0);

assert(abs(E.throttle - 0.20) < tol);
assert(abs(E.actualThrust - 8900) < tol);

fprintf('[PASS] Minimum throttle: %.2f kN\n', ...
    E.actualThrust/1000);

%% TEST 3: UPPER THROTTLE SATURATION

E = CAT_Engine(x,P,1.5,1.0);

assert(abs(E.throttle - 1.0) < tol);
assert(E.saturated);

fprintf('[PASS] Maximum throttle saturation\n');

%% TEST 4: ENGINE SHUTDOWN

E = CAT_Engine(x,P,0,1.0);

assert(E.actualThrust == 0);
assert(E.massFlow == 0);
assert(~E.engineOn);

fprintf('[PASS] Engine shutdown\n');

%% TEST 5: 20 PERCENT THRUST LOSS

E = CAT_Engine(x,P,1.0,0.80);

assert(abs(E.actualThrust - 35600) < tol);
assert(E.degraded);

fprintf('[PASS] 20%% thrust loss: %.2f kN\n', ...
    E.actualThrust/1000);

%% TEST 6: 30 PERCENT THRUST LOSS

E = CAT_Engine(x,P,1.0,0.70);

assert(abs(E.actualThrust - 31150) < tol);
assert(E.degraded);

fprintf('[PASS] 30%% thrust loss: %.2f kN\n', ...
    E.actualThrust/1000);

%% TEST 7: TOTAL ENGINE FAILURE

E = CAT_Engine(x,P,1.0,0.0);

assert(E.actualThrust == 0);
assert(E.massFlow == 0);
assert(~E.engineOn);

fprintf('[PASS] Total engine failure\n');

%% TEST 8: PROPELLANT DEPLETION

xEmpty = x;
xEmpty(3) = P.vehicle.dryMass;

E = CAT_Engine(xEmpty,P,1.0,1.0);

assert(E.actualThrust == 0);
assert(E.massFlow == 0);

fprintf('[PASS] Propellant depletion\n');

%% TEST 9: MASS FLOW CONSISTENCY

E = CAT_Engine(x,P,1.0,0.80);

expectedMassFlow = ...
    35600 / (P.engine.Isp * P.env.g0);

assert(abs(E.massFlow - expectedMassFlow) < tol);

fprintf('[PASS] Mass flow: %.4f kg/s\n', ...
    E.massFlow);

%% TEST 10: HOVER THRUST

hoverThrottle = ...
    x(3)*P.env.gMoon/P.engine.maxThrust;

E = CAT_Engine(x,P,hoverThrottle,1.0);

assert(abs(E.netAcceleration) < tol);

fprintf('[PASS] Hover equilibrium\n');

%% FINAL VERIFICATION

fprintf('\n========================================\n');
fprintf(' ENGINE VERIFICATION: 10/10 PASS\n');
fprintf('========================================\n');
