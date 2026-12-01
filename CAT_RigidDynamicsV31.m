function [dx,info] = CAT_RigidDynamicsV31(t,x,P,health)
% CAT_RIGIDDYNAMICSV31
% Versioned correction of CAT_RigidDynamics.
% The V3.0 function and its saved cases are unchanged.
%
% State:
% x y z vx vy vz phi theta psi p q r m dRoll dPitch
%
% Nozzle direction, body axes. Zero gimbal is +z.
% Pitch about +y, then roll about +x:
%   n = Rx(dRoll) * Ry(dPitch) * [0;0;1]
%     = [sin(dPitch);
%        -cos(dPitch)*sin(dRoll);
%         cos(dPitch)*cos(dRoll)]
% This has unit length for every gimbal pair, and it
% matches the V3.0 vector when either angle is zero.
%
% Nozzle position relative to the mass center is
% r = [0;0;-L]. M = r cross F.

if nargin < 4
    health = 1;
end

m = max(x(13),P.vehicle.dryMass);
phi = x(7);
theta = x(8);
psi = x(9);
omega = x(10:12);
dRoll = x(14);
dPitch = x(15);

[throttle,G] = CAT_RigidGuidance(t,x,P,health);

E = CAT_Engine([x(3);x(6);x(13)],P,throttle,health);
F = E.actualThrust;

forceBody = F*[ ...
    sin(dPitch)
    -cos(dPitch)*sin(dRoll)
    cos(dPitch)*cos(dRoll)
];

moment = [ P.rigid.momentArm*forceBody(2)
          -P.rigid.momentArm*forceBody(1)
           0 ]+G.rcs;

R = rotation321(phi,theta,psi);
forceInertial = R*forceBody;

I = diag([P.rigid.Ixx,P.rigid.Iyy,P.rigid.Izz]);
omegaDot = I\(moment-cross(omega,I*omega));

eulerDot = eulerRates(phi,theta,omega);

dRollUnsat = (G.deltaRollCommand-dRoll)/P.rigid.gimbalTau;
dPitchUnsat = (G.deltaPitchCommand-dPitch)/P.rigid.gimbalTau;
dRollRate = min(max(dRollUnsat,-P.rigid.gimbalRate), ...
    P.rigid.gimbalRate);
dPitchRate = min(max(dPitchUnsat,-P.rigid.gimbalRate), ...
    P.rigid.gimbalRate);

dx = [
    x(4:6)
    forceInertial/m-[0;0;P.env.gMoon]
    eulerDot
    omegaDot
    -E.massFlow
    dRollRate
    dPitchRate
];

info.thrust = F;
info.throttle = E.throttle;
info.massFlow = E.massFlow;
info.saturated = G.saturated;
info.health = health;
info.forceBody = forceBody;
info.moment = moment;
info.gimbalRate = [dRollRate;dPitchRate];
info.gimbalRateSaturated = [ ...
    abs(dRollUnsat) > P.rigid.gimbalRate+1e-12
    abs(dPitchUnsat) > P.rigid.gimbalRate+1e-12];
info.deltaRollCommand = G.deltaRollCommand;
info.deltaPitchCommand = G.deltaPitchCommand;
info.deltaRollRaw = G.deltaRollRaw;
info.deltaPitchRaw = G.deltaPitchRaw;
info.rcs = G.rcs;

end

function R = rotation321(phi,theta,psi)

cphi = cos(phi); sphi = sin(phi);
cth = cos(theta); sth = sin(theta);
cps = cos(psi); sps = sin(psi);

Rz = [cps -sps 0; sps cps 0; 0 0 1];
Ry = [cth 0 sth; 0 1 0; -sth 0 cth];
Rx = [1 0 0; 0 cphi -sphi; 0 sphi cphi];

R = Rz*Ry*Rx;

end

function rates = eulerRates(phi,theta,omega)

cphi = cos(phi); sphi = sin(phi);
cth = max(cos(theta),0.2);

rates = [
    omega(1)+(omega(2)*sphi+omega(3)*cphi)*tan(theta)
    omega(2)*cphi-omega(3)*sphi
    (omega(2)*sphi+omega(3)*cphi)/cth
];

end
