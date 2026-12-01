function R = CAT_CustomLab_JamRigid(P,jamAltitude)
% CAT_CUSTOMLAB_JAMRIGID
% Two-segment rigid run: freeze actual gimbal after altitude trigger.
% Isolated helper for Case 10 custom lab — does not alter archived solvers.

x0 = P.rigid.x0(:);
health = P.engine.nominalHealth;
options = odeset('RelTol',1e-7,'AbsTol',1e-8, ...
    'MaxStep',P.sim.dt, ...
    'Events',@(t,x) jamEvents(t,x,P,true,jamAltitude));

[t,X,te,Xe,ie] = ode45( ...
    @(t,x) CAT_RigidDynamicsV31(t,x,P,health), ...
    [0 P.sim.maxTime],x0,options);

jamTime = nan; jamRoll = nan; jamPitch = nan;
hit = find(ie == 3,1,'first');
if ~isempty(hit) && ~any(ie == 1) && ~any(ie == 2)
    jamTime = te(hit);
    xf = Xe(hit,:)';
    jamRoll = xf(14);
    jamPitch = xf(15);
    P2 = P;
    P2.case13.holdGimbal = true;
    P2.case13.heldRoll = jamRoll;
    P2.case13.heldPitch = jamPitch;
    options2 = odeset('RelTol',1e-7,'AbsTol',1e-8, ...
        'MaxStep',P.sim.dt, ...
        'Events',@(t,x) jamEvents(t,x,P2,false,jamAltitude));
    [t2,X2,te2,~,ie2] = ode45( ...
        @(t,x) jammedDynamics(t,x,P2,health), ...
        [jamTime P.sim.maxTime],xf,options2);
    t = [t; t2(2:end)];
    X = [X; X2(2:end,:)];
    te = [te; te2];
    ie = [ie; ie2];
end

% Pack via a normal rigid simulate path on the logged states is heavy;
% reuse CAT_RigidSimulateV31 packing by temporary assignment is awkward.
% Delegate to Case13 pack by calling a thin local packer.
R = packFromState(t,X,te,ie,P,health,jamTime,jamRoll,jamPitch,jamAltitude);

end

function [dx,info] = jammedDynamics(t,x,P,health)

x = x(:);
x(14) = P.case13.heldRoll;
x(15) = P.case13.heldPitch;
[dx,info] = CAT_RigidDynamicsV31(t,x,P,health);
dx(14) = 0;
dx(15) = 0;

end

function [value,isterminal,direction] = jamEvents(~,x,P,detect,jamAltitude)

value = [
    x(3)-P.env.surfaceAltitude
    x(13)-P.vehicle.dryMass
];
isterminal = [1;1];
direction = [-1;-1];
if detect
    value(3,1) = x(3)-jamAltitude;
    isterminal(3,1) = 1;
    direction(3,1) = -1;
end

end

function R = packFromState(t,X,te,ie,P,health,jamTime,jamRoll,jamPitch,jamAltitude)

if nargin < 10 || isempty(jamAltitude)
    jamAltitude = nan;
end

N = numel(t);
thrust = zeros(N,1); throttle = zeros(N,1); massFlow = zeros(N,1);
saturated = false(N,1);
dRollCmd = zeros(N,1); dPitchCmd = zeros(N,1);
dRollRaw = zeros(N,1); dPitchRaw = zeros(N,1);
dRollRate = zeros(N,1); dPitchRate = zeros(N,1);
rateSat = false(N,2); moment = zeros(N,3); forceBody = zeros(N,3);
healthHistory = health*ones(N,1);

for k = 1:N
    xk = X(k,:)';
    if isfinite(jamTime) && t(k) >= jamTime - 1e-9
        xk(14) = jamRoll;
        xk(15) = jamPitch;
    end
    [~,info] = CAT_RigidDynamicsV31(t(k),xk,P,health);
    thrust(k) = info.thrust;
    throttle(k) = info.throttle;
    massFlow(k) = info.massFlow;
    saturated(k) = info.saturated;
    dRollCmd(k) = info.deltaRollCommand;
    dPitchCmd(k) = info.deltaPitchCommand;
    dRollRaw(k) = info.deltaRollRaw;
    dPitchRaw(k) = info.deltaPitchRaw;
    dRollRate(k) = info.gimbalRate(1);
    dPitchRate(k) = info.gimbalRate(2);
    rateSat(k,:) = info.gimbalRateSaturated.';
    moment(k,:) = info.moment.';
    forceBody(k,:) = info.forceBody.';
end

R.time = t;
R.state = X;
R.x = X(:,1); R.y = X(:,2); R.altitude = X(:,3);
R.vx = X(:,4); R.vy = X(:,5); R.velocity = X(:,6);
R.phi = X(:,7); R.theta = X(:,8); R.psi = X(:,9);
R.p = X(:,10); R.q = X(:,11); R.r = X(:,12);
R.mass = X(:,13);
R.dRoll = X(:,14); R.dPitch = X(:,15);
if isfinite(jamTime)
    freeze = t >= jamTime - 1e-9;
    R.dRoll(freeze) = jamRoll;
    R.dPitch(freeze) = jamPitch;
end
R.fuel = max(R.mass-P.vehicle.dryMass,0);
R.thrust = thrust; R.throttle = throttle; R.massFlow = massFlow;
R.saturated = saturated;
R.deltaRollCommand = dRollCmd; R.deltaPitchCommand = dPitchCmd;
R.deltaRollRaw = dRollRaw; R.deltaPitchRaw = dPitchRaw;
R.dRollRate = dRollRate; R.dPitchRate = dPitchRate;
R.gimbalRateSaturated = rateSat;
R.moment = moment; R.forceBody = forceBody;
R.engineHealth = healthHistory;
R.eventTime = te; R.eventID = ie;
R.touchdown = ~isempty(ie) && any(ie == 1);
R.fuelDepleted = ~isempty(ie) && any(ie == 2);
R.failure.occurred = false; R.failure.time = nan;
R.case13.jamTime = jamTime;
R.case13.jamRoll = jamRoll;
R.case13.jamPitch = jamPitch;
R.case13.jamAltitude = jamAltitude;

horizontal = hypot(R.vx(end),R.vy(end));
R.metrics.flightTime = t(end);
R.metrics.finalVelocity = R.velocity(end);
R.metrics.finalHorizontalSpeed = horizontal;
R.metrics.finalX = R.x(end); R.metrics.finalY = R.y(end);
R.metrics.finalMiss = hypot(R.x(end),R.y(end));
R.metrics.finalPitchDeg = R.theta(end)*180/pi;
R.metrics.finalRollDeg = R.phi(end)*180/pi;
R.metrics.finalYawDeg = R.psi(end)*180/pi;
R.metrics.maxPitchDeg = max(abs(R.theta))*180/pi;
R.metrics.maxRollDeg = max(abs(R.phi))*180/pi;
R.metrics.finalPitchRate = R.q(end);
R.metrics.finalRollRate = R.p(end);
R.metrics.finalYawRate = R.r(end);
R.metrics.fuelUsed = P.rigid.x0(13)-R.mass(end);
R.metrics.fuelRemaining = R.fuel(end);
R.metrics.saturationTime = trapz(t,double(saturated));
R.metrics.safeTouchdown = R.touchdown && ...
    abs(R.velocity(end)) <= P.requirements.maxTouchdownSpeed;
R.metrics.reserveSatisfied = R.fuel(end) >= P.requirements.minPropellant;
R.metrics.insideCorridor = ...
    R.metrics.finalMiss <= P.rigid.maxMiss && ...
    R.metrics.maxPitchDeg <= 8 && R.metrics.maxRollDeg <= 8;
R.metrics.missionSuccess = R.metrics.safeTouchdown && ...
    R.metrics.reserveSatisfied && R.metrics.insideCorridor;

end
