
function P = CAT_Parameters()
% CAT-LANDER V1.5
% AE 267 - Space Propulsion Systems
% Numerical Baseline: Rev A
% Centralized simulation and failure configuration
% All engineering quantities use SI units.

%% 1. SIMULATION SETTINGS

P.sim.caseID = 1;
P.sim.dt = 0.01;
P.sim.maxTime = 300;
P.sim.animationFPS = 30;
P.sim.playbackSpeed = 1.0;
P.sim.enableAnimation = true;

% Off by default so verified Case 1 and Case 2
% trajectories stay on the powered-flight solver.
% Case 3 enables this to continue a depleted
% vehicle on a ballistic coast to the surface.

P.sim.continueAfterDepletion = false;

%% 2. LUNAR ENVIRONMENT

P.env.gMoon = 1.62;
P.env.g0 = 9.80665;
P.env.surfaceAltitude = 0;

%% 3. VEHICLE MASS

P.vehicle.wetMass = 12000;
P.vehicle.dryMass = 9600;

P.vehicle.propellantMass = ...
    P.vehicle.wetMass - P.vehicle.dryMass;

P.vehicle.reserveFraction = 0.15;

P.vehicle.reserveMass = ...
    P.vehicle.propellantMass * ...
    P.vehicle.reserveFraction;

%% 4. PROPULSION SYSTEM

P.engine.maxThrust = 44500;
P.engine.Isp = 452.3;

P.engine.minThrottle = 0.20;
P.engine.maxThrottle = 1.00;
P.engine.allowShutdown = true;

P.engine.exhaustVelocity = ...
    P.engine.Isp * P.env.g0;

P.engine.maxMassFlow = ...
    P.engine.maxThrust / ...
    P.engine.exhaustVelocity;

P.engine.nominalHealth = 1.0;

%% 5. INITIAL CONDITIONS

P.initial.altitude = 1000;
P.initial.velocity = -50;
P.initial.mass = P.vehicle.wetMass;

%% 6. LANDING REQUIREMENTS

P.requirements.maxTouchdownSpeed = 1.0;

P.requirements.minPropellant = ...
    P.vehicle.reserveMass;

%% 7. GUIDANCE CONFIGURATION

% Preserve the verified V1.4 guidance gains.

P.guidance.aRef = 1.25;
P.guidance.vTouchdown = 0.50;
P.guidance.Kv = 1.50;

%% 8. PROPULSION FAILURE CONFIGURATION

% Case 1 remains nominal by default.
% Failure parameters are inactive until enabled.

P.failure.enabled = false;

P.failure.type = 'THRUST_LOSS';

P.failure.thrustLoss = 0.20;

P.failure.triggerAltitude = 800;

P.failure.permanent = true;

P.failure.healthAfter = ...
    1 - P.failure.thrustLoss;

P.failure.availableThrustAfter = ...
    P.engine.maxThrust * ...
    P.failure.healthAfter;

%% 9. CASE 2 EXPERIMENTAL TEST MATRIX

% Column 1: Thrust loss fraction
% Column 2: Failure altitude [m]

P.experiments.case2.matrix = [
    0.20, 800;
    0.20, 400;
    0.20, 100;
    0.30, 800;
    0.30, 400;
    0.30, 100
];

P.experiments.case2.labels = [
    "2A";
    "2B";
    "2C";
    "2D";
    "2E";
    "2F"
];

P.experiments.case2.count = ...
    size(P.experiments.case2.matrix,1);

%% 10. DERIVED ENGINEERING PARAMETERS

P.derived.lunarWeight = ...
    P.vehicle.wetMass * P.env.gMoon;

P.derived.thrustToWeight = ...
    P.engine.maxThrust / ...
    P.derived.lunarWeight;

P.derived.hoverThrottle = ...
    P.derived.lunarWeight / ...
    P.engine.maxThrust;

P.derived.maxNetAcceleration = ...
    P.engine.maxThrust / ...
    P.vehicle.wetMass - P.env.gMoon;

P.derived.stoppingDistance = ...
    P.initial.velocity^2 / ...
    (2 * P.derived.maxNetAcceleration);

P.derived.totalDeltaV = ...
    P.engine.exhaustVelocity * ...
    log(P.vehicle.wetMass / ...
    P.vehicle.dryMass);

P.derived.reserveLimitedDeltaV = ...
    P.engine.exhaustVelocity * ...
    log(P.vehicle.wetMass / ...
    (P.vehicle.dryMass + ...
    P.vehicle.reserveMass));

%% 11. PARAMETER VALIDATION

assert(P.vehicle.wetMass > ...
    P.vehicle.dryMass, ...
    'Invalid vehicle mass configuration.');

assert(P.engine.maxThrust > 0, ...
    'Maximum thrust must be positive.');

assert(P.engine.Isp > 0, ...
    'Specific impulse must be positive.');

assert(P.engine.minThrottle >= 0 && ...
    P.engine.maxThrottle <= 1 && ...
    P.engine.minThrottle <= ...
    P.engine.maxThrottle, ...
    'Invalid throttle limits.');

assert(P.failure.thrustLoss >= 0 && ...
    P.failure.thrustLoss <= 1, ...
    'Thrust loss must be between 0 and 1.');

assert(P.failure.triggerAltitude > ...
    P.env.surfaceAltitude && ...
    P.failure.triggerAltitude < ...
    P.initial.altitude, ...
    'Invalid failure trigger altitude.');

assert(P.guidance.aRef > 0 && ...
    P.guidance.vTouchdown > 0 && ...
    P.guidance.Kv > 0, ...
    'Invalid guidance configuration.');

assert(P.failure.permanent, ...
    'V1.5 requires permanent degradation.');

end
