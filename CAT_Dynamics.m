
function [dx, E] = CAT_Dynamics(~, x, P, throttle, health)
% CAT-LANDER V1.5
% AE 267 - Space Propulsion Systems
% 1-D vertical flight dynamics
%
% STATE VECTOR:
% x(1) = Altitude [m]
% x(2) = Vertical velocity [m/s]
% x(3) = Total vehicle mass [kg]
%
% INPUTS:
% throttle = Commanded throttle fraction
% health   = Available engine capacity fraction
%
% OUTPUTS:
% dx = State derivative
% E  = Engine telemetry
%
% Positive direction: upward

%% 1. DEFAULT ENGINE HEALTH

% Preserve compatibility with V1.4 function calls.

if nargin < 5
    health = 1.0;
end

%% 2. EXTRACT VEHICLE STATES

v = x(2);

m = max(x(3), P.vehicle.dryMass);

%% 3. CENTRALIZED PROPULSION MODEL

E = CAT_Engine(x, P, throttle, health);

F = E.actualThrust;

massFlow = E.massFlow;

%% 4. EQUATIONS OF MOTION

dhdt = v;

dvdt = F/m - P.env.gMoon;

dmdt = -massFlow;

%% 5. STATE DERIVATIVE

dx = [
    dhdt;
    dvdt;
    dmdt
];

end
