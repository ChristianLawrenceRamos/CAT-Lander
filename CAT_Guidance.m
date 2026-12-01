
function [throttle, G] = CAT_Guidance(~, x, P, health)
% CAT-LANDER V1.5
% AE 267 - Space Propulsion Systems
% Health-aware autonomous vertical descent guidance
%
% INPUTS:
% x      = [altitude; velocity; mass]
% P      = Master engineering parameters
% health = Available engine capacity fraction
%
% OUTPUTS:
% throttle = Applied engine throttle
% G        = Guidance telemetry structure

%% 1. DEFAULT ENGINE HEALTH

if nargin < 4
    health = 1.0;
end

%% 2. GUIDANCE PARAMETERS

aRef = P.guidance.aRef;

vTouchdown = P.guidance.vTouchdown;

Kv = P.guidance.Kv;

%% 3. EXTRACT VEHICLE STATES

h = max(x(1),0);

v = x(2);

m = max(x(3),P.vehicle.dryMass);

fuelRemaining = max( ...
    m-P.vehicle.dryMass,0);

%% 4. REFERENCE DESCENT VELOCITY

vRef = -sqrt(vTouchdown^2 + 2*aRef*h);

%% 5. VELOCITY ERROR

velocityError = vRef-v;

%% 6. FEEDFORWARD ACCELERATION

aFeedforward = -aRef*v/abs(vRef);

%% 7. COMMANDED ACCELERATION

aCommand = aFeedforward + Kv*velocityError;

%% 8. REQUIRED ENGINE THRUST

thrustCommand = m*(P.env.gMoon+aCommand);

%% 9. AVAILABLE ENGINE CAPACITY

Ecapacity = CAT_Engine(x,P,0,health);

availableThrust = Ecapacity.availableThrust;

%% 10. HEALTH-AWARE THROTTLE COMMAND

if availableThrust > 0

    rawThrottle = ...
        thrustCommand/availableThrust;

elseif thrustCommand > 0

    % No thrust capacity remains.
    % Use a finite command to represent
    % maximum requested engine effort.

    rawThrottle = P.engine.maxThrottle;

else

    rawThrottle = 0;

end

%% 11. CENTRALIZED ENGINE MODEL

E = CAT_Engine(x,P,rawThrottle,health);

throttle = E.throttle;

%% 12. GUIDANCE TELEMETRY

G.altitude = h;

G.velocity = v;

G.referenceVelocity = vRef;

G.velocityError = velocityError;

G.feedforwardAcceleration = aFeedforward;

G.commandedAcceleration = aCommand;

G.commandedThrust = thrustCommand;

G.rawThrottle = rawThrottle;

G.actualThrottle = throttle;

G.actualThrust = E.actualThrust;

G.actualAcceleration = E.netAcceleration;

G.fuelRemaining = fuelRemaining;

G.thrustToWeight = E.thrustToWeight;

G.saturated = E.saturated;

%% 13. ENGINE HEALTH TELEMETRY

G.engineHealth = E.health;

G.thrustLoss = E.thrustLoss;

G.nominalThrust = E.nominalThrust;

G.availableThrust = E.availableThrust;

G.massFlow = E.massFlow;

G.engineOn = E.engineOn;

G.engineDegraded = E.degraded;

G.engineStatus = E.status;

G.thrustDeficit = max( ...
    thrustCommand-E.actualThrust,0);

G.thrustDemandSatisfied = ...
    G.thrustDeficit <= 1e-6;

%% 14. FLIGHT PHASE IDENTIFICATION

if fuelRemaining <= 0

    G.phase = 'PROPELLANT DEPLETED';

elseif h > 500

    G.phase = 'POWERED BRAKING';

elseif h > 100

    G.phase = 'CONTROLLED DESCENT';

elseif h > 10

    G.phase = 'APPROACH';

elseif h > 0

    G.phase = 'TERMINAL DESCENT';

else

    G.phase = 'SURFACE CONTACT';

end

end
