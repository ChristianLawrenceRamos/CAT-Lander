function [dx,info] = CAT_PlanarDynamics(t,x,P,health)
% CAT_PLANARDYNAMICS V2.0
% Pitch-plane point-mass and rigid-pitch model.
%
% State:
% x, vx, z, vz, theta, q, m, delta
%
% theta = 0 is upright. Positive theta points the
% body thrust axis toward +x.
% Positive gimbal delta adds to that angle.
% Gimbal torque about the center of mass is
% M = -L*F*sin(delta) plus the RCS torque.

if nargin < 4
    health = 1;
end

m = max(x(7),P.vehicle.dryMass);
theta = x(5);
delta = x(8);
q = x(6);

[throttle,G] = CAT_PlanarGuidance(t,x,P,health);

E = CAT_Engine( ...
    [x(3);x(4);x(7)],P,throttle,health);

F = E.actualThrust;
angle = theta+delta;

forceX = F*sin(angle);
forceZ = F*cos(angle);

moment = -P.planar.momentArm*F*sin(delta)+ ...
    G.rcsTorque;

deltaRate = (G.deltaCommand-delta)/ ...
    P.planar.gimbalTau;

deltaRate = min(max(deltaRate, ...
    -P.planar.gimbalRate),P.planar.gimbalRate);

dx = [
    x(2)
    forceX/m
    x(4)
    forceZ/m-P.env.gMoon
    q
    moment/P.planar.inertia
    -E.massFlow
    deltaRate
];

info.thrust = F;
info.throttle = E.throttle;
info.massFlow = E.massFlow;
info.health = health;
info.saturated = G.saturated;
info.availableThrust = E.availableThrust;
info.deltaCommand = G.deltaCommand;
info.deltaCommandRaw = G.deltaCommandRaw;
info.gimbalRate = deltaRate;
info.gamma = G.gamma;
info.rcsTorque = G.rcsTorque;
info.moment = moment;

end
