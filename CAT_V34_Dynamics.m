function [dx, info] = CAT_V34_Dynamics(t, x, P, health)
% CAT_V34_DYNAMICS
% Rigid V3.1 body and guidance, with the frozen CEA engine and two tanks.
% State adds mLOX and mLH2 after the 15 V3.1 states.
% Existing CAT_RigidDynamicsV31 is not called and is not modified.

if nargin < 4
    health = 1;
end

m = max(x(13), P.vehicle.dryMass);
phi = x(7);
theta = x(8);
psi = x(9);
omega = x(10:12);
dRoll = x(14);
dPitch = x(15);
of = activeOF(P);
if isfield(P, 'v34') && isfield(P.v34, 'engineTable') && isstruct(P.v34.engineTable)
    perf = CAT_V34_EngineTable('evaluate', of, P.v34.engineTable);
else
    perf = CAT_V34_EngineTable('evaluate', of);
end
if isfield(P, 'v34') && isfield(P.v34, 'thrustScale') && ...
        isfinite(P.v34.thrustScale) && P.v34.thrustScale > 0
    perf.Ffull_N = perf.Ffull_N * P.v34.thrustScale;
end

depleted = logical(P.v34.depleted) || x(16) <= 0 || x(17) <= 0 || ...
    x(13) <= P.vehicle.dryMass;

Plocal = P;
Plocal.engine.maxThrust = perf.Ffull_N;
Plocal.engine.exhaustVelocity = perf.Ivac_mps;
if depleted
    Plocal.engine.maxThrust = 0;
end

[throttle, G] = CAT_RigidGuidance(t, x, Plocal, health);

if depleted || perf.Ffull_N <= 0
    F = 0;
    mdot = 0;
    throttle = 0;
else
    F = throttle * health * perf.Ffull_N;
    mdot = F / perf.Ivac_mps;
end

if mdot > 0
    mdotLh2 = mdot / (1 + of);
    mdotLox = mdot - mdotLh2;
else
    mdotLh2 = 0;
    mdotLox = 0;
end

forceBody = F * [ ...
    sin(dPitch)
    -cos(dPitch) * sin(dRoll)
    cos(dPitch) * cos(dRoll)
];

moment = [ P.rigid.momentArm * forceBody(2)
          -P.rigid.momentArm * forceBody(1)
           0 ] + G.rcs;

Rot = rotation321(phi, theta, psi);
forceInertial = Rot * forceBody;

I = diag([P.rigid.Ixx, P.rigid.Iyy, P.rigid.Izz]);
omegaDot = I \ (moment - cross(omega, I * omega));
eulerDot = eulerRates(phi, theta, omega);

dRollUnsat = (G.deltaRollCommand - dRoll) / P.rigid.gimbalTau;
dPitchUnsat = (G.deltaPitchCommand - dPitch) / P.rigid.gimbalTau;
dRollRate = min(max(dRollUnsat, -P.rigid.gimbalRate), P.rigid.gimbalRate);
dPitchRate = min(max(dPitchUnsat, -P.rigid.gimbalRate), P.rigid.gimbalRate);

dx = zeros(17, 1);
dx(1:3) = x(4:6);
dx(4:6) = forceInertial / m - [0; 0; P.env.gMoon];
dx(7:9) = eulerDot;
dx(10:12) = omegaDot;
dx(13) = -(mdotLox + mdotLh2);
dx(14) = dRollRate;
dx(15) = dPitchRate;
dx(16) = -mdotLox;
dx(17) = -mdotLh2;

info.thrust = F;
info.throttle = throttle;
info.massFlow = mdotLox + mdotLh2;
info.massFlowLOX = mdotLox;
info.massFlowLH2 = mdotLh2;
info.OF = of;
info.Ivac = perf.Ivac_mps;
info.cstar = perf.cstar_mps;
info.Ffull = perf.Ffull_N;
info.depleted = depleted;
info.saturated = G.saturated;
info.health = health;
if isfield(G, 'commandedThrust')
    info.commandedThrust = G.commandedThrust;
else
    info.commandedThrust = NaN;
end
info.availableThrust = Plocal.engine.maxThrust * health;
info.forceBody = forceBody;
info.moment = moment;
info.gimbalRate = [dRollRate; dPitchRate];
info.gimbalRateSaturated = [ ...
    abs(dRollUnsat) > P.rigid.gimbalRate + 1e-12
    abs(dPitchUnsat) > P.rigid.gimbalRate + 1e-12];
info.deltaRollCommand = G.deltaRollCommand;
info.deltaPitchCommand = G.deltaPitchCommand;
info.deltaRollRaw = G.deltaRollRaw;
info.deltaPitchRaw = G.deltaPitchRaw;
info.rcs = G.rcs;

end

function of = activeOF(P)

if isfield(P.v34, 'scheduleOF') && numel(P.v34.scheduleOF) >= 2
    k = min(max(round(P.v34.phase), 1), numel(P.v34.scheduleOF));
    of = P.v34.scheduleOF(k);
    return
end
if P.v34.phase >= 2
    of = P.v34.of2;
else
    of = P.v34.of1;
end

end

function R = rotation321(phi, theta, psi)

cphi = cos(phi); sphi = sin(phi);
cth = cos(theta); sth = sin(theta);
cps = cos(psi); sps = sin(psi);

Rz = [cps -sps 0; sps cps 0; 0 0 1];
Ry = [cth 0 sth; 0 1 0; -sth 0 cth];
Rx = [1 0 0; 0 cphi -sphi; 0 sphi cphi];
R = Rz * Ry * Rx;

end

function rates = eulerRates(phi, theta, omega)

cphi = cos(phi); sphi = sin(phi);
cth = max(cos(theta), 0.2);

rates = [
    omega(1) + (omega(2) * sphi + omega(3) * cphi) * tan(theta)
    omega(2) * cphi - omega(3) * sphi
    (omega(2) * sphi + omega(3) * cphi) / cth
];

end
