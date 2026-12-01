
function E = CAT_Engine(x, P, throttleCommand, health)
% CAT-LANDER V1.5
% AE 267 - Space Propulsion Systems
% Centralized propulsion model
%
% INPUTS:
% x               = Vehicle state [h; v; m]
% P               = Master engineering parameters
% throttleCommand = Requested throttle [fraction]
% health          = Available thrust fraction [0-1]
%
% OUTPUT:
% E = Engine state and propulsion telemetry

%% 1. DEFAULT ENGINE HEALTH

if nargin < 4
    health = 1.0;
end

validateattributes(health, {'numeric'}, ...
    {'scalar','real','finite','>=',0,'<=',1});

validateattributes(throttleCommand, {'numeric'}, ...
    {'scalar','real','finite'});

%% 2. VEHICLE STATE

m = max(x(3), P.vehicle.dryMass);

fuelRemaining = max( ...
    m - P.vehicle.dryMass, 0);

%% 3. AVAILABLE ENGINE CAPACITY

nominalThrust = P.engine.maxThrust;

availableThrust = health * nominalThrust;

thrustLoss = 1 - health;

%% 4. ENGINE OPERATING LIMITS

if fuelRemaining <= 0

    throttle = 0;

elseif availableThrust <= 0

    throttle = 0;

elseif throttleCommand <= 0 && ...
        P.engine.allowShutdown

    throttle = 0;

else

    throttle = min(max(throttleCommand, ...
        P.engine.minThrottle), ...
        P.engine.maxThrottle);

end

%% 5. PROPULSION PERFORMANCE

actualThrust = throttle * availableThrust;

massFlow = actualThrust / ...
    P.engine.exhaustVelocity;

%% 6. ENGINE TELEMETRY

E.health = health;

E.thrustLoss = thrustLoss;

E.nominalThrust = nominalThrust;

E.availableThrust = availableThrust;

E.throttleCommand = throttleCommand;

E.throttle = throttle;

E.actualThrust = actualThrust;

E.massFlow = massFlow;

E.fuelRemaining = fuelRemaining;

E.engineOn = actualThrust > 0;

E.degraded = health < 1;

% A dry engine is depleted, not throttle-saturated.
E.saturated = fuelRemaining > 0 && ...
    availableThrust > 0 && ...
    abs(throttleCommand - throttle) > 1e-9;

E.thrustToWeight = ...
    actualThrust / (m * P.env.gMoon);

E.netAcceleration = ...
    actualThrust / m - P.env.gMoon;

%% 7. ENGINE STATUS

if fuelRemaining <= 0

    E.status = 'PROPELLANT DEPLETED';

elseif health <= 0

    E.status = 'ENGINE FAILURE';

elseif ~E.engineOn

    E.status = 'ENGINE OFF';

elseif E.degraded

    E.status = 'DEGRADED';

else

    E.status = 'NOMINAL';

end

end
