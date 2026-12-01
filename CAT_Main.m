
%% CAT-LANDER MISSION SIMULATOR
% AE 267 - Space Propulsion Systems
% Version 1.1
% Numerical Baseline Rev A
%
% Case 1: Nominal Lunar Descent

clear;
clc;
close all;

%% 1. LOAD MASTER PARAMETERS

P = CAT_Parameters();

x0 = [
    P.initial.altitude;
    P.initial.velocity;
    P.initial.mass
];

fprintf('\n========================================\n');
fprintf('      CAT-LANDER MISSION SIMULATOR\n');
fprintf('      V1.1 | NUMERICAL BASELINE REV A\n');
fprintf('========================================\n');

%% 2. BASELINE PARAMETERS

fprintf('\nVEHICLE PARAMETERS\n');

fprintf('Wet mass:          %.2f kg\n', ...
    P.vehicle.wetMass);

fprintf('Dry mass:          %.2f kg\n', ...
    P.vehicle.dryMass);

fprintf('Propellant:        %.2f kg\n', ...
    P.vehicle.propellantMass);

fprintf('Required reserve:  %.2f kg\n', ...
    P.vehicle.reserveMass);

fprintf('\nPROPULSION PARAMETERS\n');

fprintf('Maximum thrust:    %.2f kN\n', ...
    P.engine.maxThrust/1000);

fprintf('Specific impulse:  %.2f s\n', ...
    P.engine.Isp);

fprintf('Exhaust velocity:  %.2f m/s\n', ...
    P.engine.exhaustVelocity);

fprintf('Maximum mass flow: %.2f kg/s\n', ...
    P.engine.maxMassFlow);

fprintf('\nINITIAL CONDITIONS\n');

fprintf('Altitude:          %.2f m\n', ...
    P.initial.altitude);

fprintf('Vertical velocity: %.2f m/s\n', ...
    P.initial.velocity);

fprintf('\nENGINEERING PERFORMANCE\n');

fprintf('Lunar weight:      %.2f kN\n', ...
    P.derived.lunarWeight/1000);

fprintf('Thrust-to-weight:  %.3f\n', ...
    P.derived.thrustToWeight);

fprintf('Hover throttle:    %.2f %%\n', ...
    P.derived.hoverThrottle*100);

fprintf('Max net accel:     %.3f m/s^2\n', ...
    P.derived.maxNetAcceleration);

fprintf('Stopping distance: %.2f m\n', ...
    P.derived.stoppingDistance);

fprintf('Ideal total dV:    %.2f m/s\n', ...
    P.derived.totalDeltaV);

fprintf('Reserve-limited dV: %.2f m/s\n', ...
    P.derived.reserveLimitedDeltaV);

%% 3. BASELINE VERIFICATION

assert(P.vehicle.wetMass > P.vehicle.dryMass);
assert(P.derived.thrustToWeight > 1);

assert(P.derived.hoverThrottle >= ...
    P.engine.minThrottle && ...
    P.derived.hoverThrottle <= ...
    P.engine.maxThrottle);

fprintf('\nBASELINE PARAMETER CHECKS PASSED\n');

%% 4. FLIGHT DYNAMICS VERIFICATION

tol = 1e-9;

dxOff = CAT_Dynamics(0,x0,P,0);

dxMin = CAT_Dynamics(0,x0,P, ...
    P.engine.minThrottle);

dxHover = CAT_Dynamics(0,x0,P, ...
    P.derived.hoverThrottle);

dxMax = CAT_Dynamics(0,x0,P,1);

assert(abs(dxOff(2)+P.env.gMoon) < tol);
assert(abs(dxOff(3)) < tol);
assert(abs(dxHover(2)) < tol);

assert(abs(dxMax(2)- ...
    P.derived.maxNetAcceleration) < tol);

assert(abs(dxMax(3)+ ...
    P.engine.maxMassFlow) < tol);

expectedMinAccel = ...
    P.engine.minThrottle*P.engine.maxThrust ...
    /x0(3) - P.env.gMoon;

assert(abs(dxMin(2)-expectedMinAccel) < tol);
assert(abs(dxMax(1)-x0(2)) < tol);

fprintf('FLIGHT DYNAMICS CHECKS PASSED\n');

%% 5. THROTTLE LIMIT VERIFICATION

dxOver = CAT_Dynamics(0,x0,P,1.5);
dxUnder = CAT_Dynamics(0,x0,P,0.1);

assert(norm(dxOver-dxMax,inf) < tol);
assert(norm(dxUnder-dxMin,inf) < tol);

fprintf('THROTTLE LIMIT CHECKS PASSED\n');

%% 6. PROPELLANT DEPLETION VERIFICATION

xEmpty = [
    P.initial.altitude;
    P.initial.velocity;
    P.vehicle.dryMass
];

dxEmpty = CAT_Dynamics(0,xEmpty,P,1);

assert(abs(dxEmpty(3)) < tol);
assert(abs(dxEmpty(2)+P.env.gMoon) < tol);

fprintf('PROPELLANT DEPLETION CHECKS PASSED\n');

%% 7. GUIDANCE VERIFICATION

[throttle,G] = CAT_Guidance(0,x0,P);

assert(isfinite(throttle));

assert(throttle == 0 || ...
    (throttle >= P.engine.minThrottle && ...
     throttle <= P.engine.maxThrottle));

fprintf('\nINITIAL GUIDANCE TELEMETRY\n');

fprintf('Flight phase:      %s\n',G.phase);

fprintf('Reference velocity: %.4f m/s\n', ...
    G.referenceVelocity);

fprintf('Velocity error:    %.4f m/s\n', ...
    G.velocityError);

fprintf('Initial throttle:  %.2f %%\n', ...
    throttle*100);

fprintf('Initial thrust:    %.2f kN\n', ...
    G.actualThrust/1000);

fprintf('Initial net accel: %.4f m/s^2\n', ...
    G.actualAcceleration);

fprintf('\nINITIAL GUIDANCE CHECKS PASSED\n');

%% 8. RUN NOMINAL LUNAR DESCENT

fprintf('\n========================================\n');
fprintf('STARTING CASE 1 SIMULATION\n');
fprintf('========================================\n');

tic;

R = CAT_Simulate(P);

runtime = toc;

fprintf('Solver runtime: %.3f s\n',runtime);
fprintf('Recorded samples: %d\n',length(R.time));

%% 9. ENGINEERING ANALYSIS

CAT_Analysis(R,P);

%% 10. SAVE SIMULATION DATA

if ~exist('Results','dir')
    mkdir('Results');
end

save(fullfile('Results','CAT_Case01.mat'),'P','R');

fprintf('\nSimulation data saved to:\n');
fprintf('Results/CAT_Case01.mat\n');

fprintf('\n========================================\n');
fprintf('SIMULATION COMPLETE\n');
fprintf('========================================\n');
