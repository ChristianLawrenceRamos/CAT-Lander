function R = CAT_PlanarRunV31(P,perturb)
% Supplementary planar integration.
% A mid-flight pitch change is an imposed state
% perturbation. It is not represented as a torque.

if nargin < 2 || isempty(perturb)
    perturb = struct('enabled',false);
end
if ~isfield(perturb,'enabled')
    perturb.enabled = isfield(perturb,'altitude');
end

x0 = P.planar.x0(:);
health = P.engine.nominalHealth;
opts = odeset('RelTol',1e-8,'AbsTol',1e-9, ...
    'MaxStep',P.sim.dt, ...
    'Events',@(t,x) events(t,x,P,perturb.enabled,perturb));

[t,X,te,~,ie] = ode45( ...
    @(t,x) CAT_PlanarDynamics(t,x,P,health), ...
    [0 P.sim.maxTime],x0,opts);
healthHist = health*ones(numel(t),1);
mode = repmat("pre",numel(t),1);
perturbTime = NaN;

hit = [];
if perturb.enabled && ~isempty(ie)
    hit = find(ie == 3,1,'first');
end

if ~isempty(hit) && ~any(ie == 1) && ~any(ie == 2)
    perturbTime = te(hit);
    xJump = X(end,:)';
    xJump(5) = xJump(5)+perturb.dTheta;
    P2 = P;
    if perturb.lock
        P2.planar.lockGimbal = true;
    elseif isfinite(perturb.gimbalLimit)
        P2.planar.gimbalLimit = perturb.gimbalLimit;
    end
    health2 = perturb.health;
    opts2 = odeset('RelTol',1e-8,'AbsTol',1e-9, ...
        'MaxStep',P.sim.dt, ...
        'Events',@(t,x) events(t,x,P2,false,perturb));
    [t2,X2,te2,~,ie2] = ode45( ...
        @(t,x) CAT_PlanarDynamics(t,x,P2,health2), ...
        [perturbTime P.sim.maxTime],xJump,opts2);
    [A1,B1] = logSegment(t,X,healthHist,P);
    [A2,B2] = logSegment(t2(2:end),X2(2:end,:), ...
        health2*ones(numel(t2)-1,1),P2);
    t = [t; t2(2:end)];
    X = [X; X2(2:end,:)];
    healthHist = [healthHist; health2*ones(numel(t2)-1,1)];
    A = concatLog(A1,A2);
    te = [te; te2];
    ie = [ie; ie2];
else
    [A,~] = logSegment(t,X,healthHist,P);
end

R.time = t;
R.x = X(:,1);
R.vx = X(:,2);
R.altitude = X(:,3);
R.velocity = X(:,4);
R.theta = X(:,5);
R.pitchRate = X(:,6);
R.mass = X(:,7);
R.gimbal = X(:,8);
R.thrust = A.thrust;
R.throttle = A.throttle;
R.massFlow = A.massFlow;
R.saturated = A.saturated;
R.deltaRaw = A.raw;
R.deltaCommand = A.limited;
R.gimbalRate = A.rate;
R.moment = A.moment;
R.engineHealth = healthHist;
R.perturbTime = perturbTime;
R.eventTime = te;
R.eventID = ie;
R.fuel = max(R.mass-P.vehicle.dryMass,0);
R.touchdown = ~isempty(ie) && any(ie == 1);
R.fuelDepleted = ~isempty(ie) && any(ie == 2);
R.metrics = score(R,P);

end

function [A,B] = logSegment(t,X,health,P)

N = numel(t);
A.thrust = zeros(N,1);
A.throttle = zeros(N,1);
A.massFlow = zeros(N,1);
A.saturated = false(N,1);
A.raw = zeros(N,1);
A.limited = zeros(N,1);
A.rate = zeros(N,1);
A.moment = zeros(N,1);
for k = 1:N
    [~,info] = CAT_PlanarDynamics(t(k),X(k,:)',P,health(k));
    A.thrust(k) = info.thrust;
    A.throttle(k) = info.throttle;
    A.massFlow(k) = info.massFlow;
    A.saturated(k) = info.saturated;
    A.raw(k) = info.deltaCommandRaw;
    A.limited(k) = info.deltaCommand;
    A.rate(k) = info.gimbalRate;
    A.moment(k) = info.moment;
end
B = A;

end

function A = concatLog(A,B)

names = fieldnames(A);
for k = 1:numel(names)
    A.(names{k}) = [A.(names{k}); B.(names{k})];
end

end

function M = score(R,P)

M.flightTime = R.time(end);
M.touchdownSpeed = abs(R.velocity(end));
M.finalHorizontal = R.vx(end);
M.finalDownrange = R.x(end);
M.finalPitchDeg = R.theta(end)*180/pi;
M.maxPitchDeg = max(abs(R.theta))*180/pi;
M.maxGimbalDeg = max(abs(R.gimbal))*180/pi;
M.maxRawDeg = max(abs(R.deltaRaw))*180/pi;
M.fuelUsed = R.mass(1)-R.mass(end);
M.fuelRemaining = R.fuel(end);
M.safeTouchdown = R.touchdown && ...
    M.touchdownSpeed <= P.requirements.maxTouchdownSpeed;
M.reserveSatisfied = R.fuel(end) >= P.requirements.minPropellant;
M.insideCorridor = abs(R.x(end)) <= P.planar.maxMiss && ...
    abs(R.theta(end))*180/pi <= P.planar.maxPitchDeg;
M.missionSuccess = M.safeTouchdown && ...
    M.reserveSatisfied && M.insideCorridor;
M.massError = abs(trapz(R.time,R.massFlow) - ...
    (R.mass(1)-R.mass(end)));
M.commandSaturationTime = commandSaturation(R,P);
M.rateSaturationTime = trapz(R.time, ...
    double(abs(R.gimbalRate) >= P.planar.gimbalRate-1e-6));
M.recoveryTime = recoveryTime(R);

end

function tSat = commandSaturation(R,~)

over = abs(R.deltaRaw) > abs(R.deltaCommand)+1e-5;
if isfinite(R.perturbTime)
    over = over & R.time > R.perturbTime;
end
tSat = trapz(R.time,double(over));

end

function tRec = recoveryTime(R)

if ~isfinite(R.perturbTime)
    tRec = 0;
    return;
end
band = abs(R.theta)*180/pi < 1 & ...
    abs(R.pitchRate)*180/pi < 1 & ...
    R.time > R.perturbTime;
k = find(band,1,'first');
if isempty(k)
    tRec = NaN;
else
    tRec = R.time(k)-R.perturbTime;
end

end

function [value,isterminal,direction] = ...
    events(~,x,P,detect,perturb)

value = [
    x(3)-P.env.surfaceAltitude
    x(7)-P.vehicle.dryMass
];
isterminal = [1;1];
direction = [-1;-1];
if detect
    value(3,1) = x(3)-perturb.altitude;
    isterminal(3,1) = 1;
    direction(3,1) = -1;
end

end
