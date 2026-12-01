
% CAT-LANDER V1.5
% Flight dynamics integration verification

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
fprintf(' CAT-LANDER V1.5 DYNAMICS VERIFICATION\n');
fprintf('========================================\n\n');

%% TEST 1: BACKWARD COMPATIBILITY

dxOld = CAT_Dynamics(0,x,P,1.0);

dxNew = CAT_Dynamics(0,x,P,1.0,1.0);

assert(norm(dxOld-dxNew) < tol);

fprintf('[PASS] Backward compatibility\n');

%% TEST 2: ALTITUDE DERIVATIVE

dx = CAT_Dynamics(0,x,P,1.0,1.0);

assert(abs(dx(1)-x(2)) < tol);

fprintf('[PASS] Altitude derivative: %.2f m/s\n', ...
    dx(1));

%% TEST 3: NOMINAL MAXIMUM THRUST

[dx,E] = CAT_Dynamics(0,x,P,1.0,1.0);

expectedAcceleration = ...
    P.engine.maxThrust/x(3)-P.env.gMoon;

assert(abs(dx(2)-expectedAcceleration) < tol);

fprintf('[PASS] Nominal acceleration: %.4f m/s^2\n', ...
    dx(2));

%% TEST 4: 20 PERCENT THRUST LOSS

[dx,E] = CAT_Dynamics(0,x,P,1.0,0.80);

expectedAcceleration = ...
    35600/x(3)-P.env.gMoon;

assert(abs(dx(2)-expectedAcceleration) < tol);
assert(abs(E.actualThrust-35600) < tol);

fprintf('[PASS] 20%% loss acceleration: %.4f m/s^2\n', ...
    dx(2));

%% TEST 5: 30 PERCENT THRUST LOSS

[dx,E] = CAT_Dynamics(0,x,P,1.0,0.70);

expectedAcceleration = ...
    31150/x(3)-P.env.gMoon;

assert(abs(dx(2)-expectedAcceleration) < tol);
assert(abs(E.actualThrust-31150) < tol);

fprintf('[PASS] 30%% loss acceleration: %.4f m/s^2\n', ...
    dx(2));

%% TEST 6: ENGINE SHUTDOWN

[dx,E] = CAT_Dynamics(0,x,P,0,1.0);

assert(abs(dx(2)+P.env.gMoon) < tol);
assert(abs(dx(3)) < tol);

fprintf('[PASS] Engine-off ballistic dynamics\n');

%% TEST 7: TOTAL ENGINE FAILURE

[dx,E] = CAT_Dynamics(0,x,P,1.0,0.0);

assert(abs(dx(2)+P.env.gMoon) < tol);
assert(abs(dx(3)) < tol);
assert(~E.engineOn);

fprintf('[PASS] Total engine failure dynamics\n');

%% TEST 8: PROPELLANT DEPLETION

xEmpty = x;
xEmpty(3) = P.vehicle.dryMass;

[dx,E] = CAT_Dynamics(0,xEmpty,P,1.0,1.0);

assert(abs(dx(2)+P.env.gMoon) < tol);
assert(abs(dx(3)) < tol);
assert(E.actualThrust == 0);

fprintf('[PASS] Propellant depletion dynamics\n');

%% TEST 9: MASS FLOW CONSISTENCY

[dx,E] = CAT_Dynamics(0,x,P,1.0,0.80);

assert(abs(dx(3)+E.massFlow) < tol);

fprintf('[PASS] Mass derivative: %.4f kg/s\n', ...
    dx(3));

%% TEST 10: DEGRADED HOVER EQUILIBRIUM

health = 0.80;

hoverThrottle = ...
    x(3)*P.env.gMoon / ...
    (health*P.engine.maxThrust);

[dx,E] = CAT_Dynamics( ...
    0,x,P,hoverThrottle,health);

assert(abs(dx(2)) < tol);

fprintf('[PASS] Degraded hover throttle: %.2f%%\n', ...
    100*hoverThrottle);

%% FINAL VERIFICATION

fprintf('\n========================================\n');
fprintf(' DYNAMICS VERIFICATION: 10/10 PASS\n');
fprintf('========================================\n');
