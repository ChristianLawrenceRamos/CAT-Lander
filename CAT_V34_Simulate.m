function R = CAT_V34_Simulate(P)
% CAT_V34_SIMULATE
% Curved rigid descent with a frozen CEA mixture schedule.
% A two-phase schedule stops at the first descending switch altitude
% and continues at the second ratio. Component depletion stops thrust
% and leaves the unused component on board.

P = prepare(P);
x = P.rigid.x0(:);
tStart = 0;
tAll = [];
XAll = [];
teAll = [];
ieAll = [];
guard = 0;

while tStart < P.sim.maxTime - 1e-9 && guard < 12
    guard = guard + 1;
    options = odeset( ...
        'RelTol', 1e-7, ...
        'AbsTol', 1e-8, ...
        'MaxStep', P.sim.dt, ...
        'Events', @(t, x) v34Events(t, x, P));
    [ts, Xs, te, Xe, ie] = ode45( ...
        @(t, x) CAT_V34_Dynamics(t, x, P, P.v34.segmentHealth), ...
        [tStart P.sim.maxTime], x, options);

    if isempty(tAll)
        tAll = ts;
        XAll = Xs;
    else
        tAll = [tAll; ts(2:end)]; %#ok<AGROW>
        XAll = [XAll; Xs(2:end, :)]; %#ok<AGROW>
    end
    teAll = [teAll; te]; %#ok<AGROW>
    ieAll = [ieAll; ie]; %#ok<AGROW>

    if isempty(ie)
        break
    end

    x = Xe(1, :)';
    tStart = te(1);
    codes = eventCodes(P);
    kind = codes(ie(1));
    if kind == 1
        break
    elseif kind == 2 || kind == 3 || kind == 4
        P.v34.depleted = true;
        x(16) = max(x(16), 0);
        x(17) = max(x(17), 0);
        x(13) = P.vehicle.dryMass + x(16) + x(17);
    elseif kind == 5
        if isfield(P.v34, 'scheduleOF') && numel(P.v34.scheduleOF) >= 2
            P.v34.phase = P.v34.phase + 1;
            if ~isfield(P.v34, 'switchTimes_s') || isempty(P.v34.switchTimes_s)
                P.v34.switchTimes_s = tStart;
            else
                P.v34.switchTimes_s(end + 1) = tStart; %#ok<AGROW>
            end
        else
            P.v34.phase = 2;
        end
        P.v34.switchTime_s = tStart;
    elseif kind == 6
        P.v34.segmentHealth = P.rigid.healthAfter;
        P.v34.failureTime_s = tStart;
        P.v34.failureArmed = false;
    else
        break
    end
end

R = pack(tAll, XAll, teAll, ieAll, P);

end

function P = prepare(P)

if ~isfield(P, 'v34') || ~isfield(P.v34, 'of1')
    error('CAT_V34_Simulate requires P.v34.of1.');
end
if ~isfield(P.v34, 'of2') || isempty(P.v34.of2)
    P.v34.of2 = P.v34.of1;
end
if ~isfield(P.v34, 'switchAltitude_m')
    P.v34.switchAltitude_m = NaN;
end
P.v34.phase = 1;
if isfield(P.v34, 'scheduleOF') && numel(P.v34.scheduleOF) >= 2
    if ~isfield(P.v34, 'scheduleAlt_m') || numel(P.v34.scheduleAlt_m) ~= numel(P.v34.scheduleOF) - 1
        error('A mixture schedule needs one altitude for each step after the first ratio.');
    end
    P.v34.switchTime_s = NaN;
    P.v34.switchTimes_s = [];
    P.v34.of1 = P.v34.scheduleOF(1);
    P.v34.of2 = P.v34.scheduleOF(end);
    P.v34.switchAltitude_m = NaN;
end
P.v34.depleted = false;
P.v34.segmentHealth = P.engine.nominalHealth;
P.v34.failureTime_s = NaN;
P.v34.failureArmed = isfield(P, 'rigid') && isfield(P.rigid, 'failureEnabled') && ...
    logical(P.rigid.failureEnabled);
if P.v34.failureArmed && (~isfield(P.rigid, 'healthAfter') || ...
        ~isfield(P.rigid, 'failureAltitude'))
    error('Thrust-loss runs require healthAfter and failureAltitude.');
end
if ~isfield(P.v34, 'switchTime_s')
    P.v34.switchTime_s = NaN;
end
if numel(P.rigid.x0) ~= 17
    error('V3.4 state must be 17 elements (15 rigid states plus LOX and LH2).');
end

end

function [value, isterminal, direction] = v34Events(~, x, P)

value = [
    x(3) - P.env.surfaceAltitude
    x(13) - P.vehicle.dryMass
    x(16)
    x(17)
];
isterminal = [1; 1; 1; 1];
direction = [-1; -1; -1; -1];

nextAlt = nextSwitchAltitude(P);
if isfinite(nextAlt)
    value(5, 1) = x(3) - nextAlt;
    isterminal(5, 1) = 1;
    direction(5, 1) = -1;
end
if P.v34.failureArmed
    value(end + 1, 1) = x(3) - P.rigid.failureAltitude; %#ok<AGROW>
    isterminal(end + 1, 1) = 1; %#ok<AGROW>
    direction(end + 1, 1) = -1; %#ok<AGROW>
end

if P.v34.depleted
    isterminal(2:4) = 0;
end

end

function alt = nextSwitchAltitude(P)

alt = nan;
if isfield(P.v34, 'scheduleOF') && numel(P.v34.scheduleOF) >= 2 && ...
        isfield(P.v34, 'scheduleAlt_m')
    k = min(max(round(P.v34.phase), 1), numel(P.v34.scheduleOF));
    if k <= numel(P.v34.scheduleAlt_m)
        alt = P.v34.scheduleAlt_m(k);
    end
    return
end
if P.v34.phase < 2 && isfinite(P.v34.switchAltitude_m)
    alt = P.v34.switchAltitude_m;
end

end

function flag = depletedAt(time, te, ie)

flag = false;
if isempty(te) || isempty(ie)
    return
end
dep = te(ie == 2 | ie == 3 | ie == 4);
if ~isempty(dep) && time >= min(dep) - 1e-12
    flag = true;
end

end

function phase = phaseAt(time, P)

if isfield(P.v34, 'scheduleOF') && numel(P.v34.scheduleOF) >= 2 && ...
        isfield(P.v34, 'switchTimes_s') && ~isempty(P.v34.switchTimes_s)
    sw = P.v34.switchTimes_s(:).';
    phase = 1 + sum(time > sw + 1e-12);
    phase = min(phase, numel(P.v34.scheduleOF));
    return
end
if isfinite(P.v34.switchTime_s) && time > P.v34.switchTime_s + 1e-12
    phase = 2;
else
    phase = 1;
end

end

function codes = eventCodes(P)

codes = [1; 2; 3; 4];
if isfinite(nextSwitchAltitude(P))
    codes(end + 1) = 5; %#ok<AGROW>
end
if P.v34.failureArmed
    codes(end + 1) = 6; %#ok<AGROW>
end

end

function R = pack(t, X, te, ie, P)

N = numel(t);
thrust = zeros(N, 1);
throttle = zeros(N, 1);
massFlow = zeros(N, 1);
mdotLox = zeros(N, 1);
mdotLh2 = zeros(N, 1);
ofHist = zeros(N, 1);
Ivac = zeros(N, 1);
cstar = zeros(N, 1);
Ffull = zeros(N, 1);
depleted = false(N, 1);
saturated = false(N, 1);
commanded = zeros(N, 1);
available = zeros(N, 1);
healthHist = zeros(N, 1);
dRollCmd = zeros(N, 1);
dPitchCmd = zeros(N, 1);
dRollRaw = zeros(N, 1);
dPitchRaw = zeros(N, 1);
dRollRate = zeros(N, 1);
dPitchRate = zeros(N, 1);
rateSat = false(N, 2);
moment = zeros(N, 3);
forceBody = zeros(N, 3);

for k = 1:N
    Pk = P;
    Pk.v34.depleted = depletedAt(t(k), te, ie);
    Pk.v34.phase = phaseAt(t(k), P);
    hk = P.engine.nominalHealth;
    if isfinite(P.v34.failureTime_s) && t(k) > P.v34.failureTime_s + 1e-12
        hk = P.rigid.healthAfter;
    end
    [~, info] = CAT_V34_Dynamics(t(k), X(k, :)', Pk, hk);
    healthHist(k) = hk;
    commanded(k) = info.commandedThrust;
    available(k) = info.availableThrust;
    thrust(k) = info.thrust;
    throttle(k) = info.throttle;
    massFlow(k) = info.massFlow;
    mdotLox(k) = info.massFlowLOX;
    mdotLh2(k) = info.massFlowLH2;
    ofHist(k) = info.OF;
    Ivac(k) = info.Ivac;
    cstar(k) = info.cstar;
    Ffull(k) = info.Ffull;
    depleted(k) = info.depleted;
    saturated(k) = info.saturated;
    dRollCmd(k) = info.deltaRollCommand;
    dPitchCmd(k) = info.deltaPitchCommand;
    dRollRaw(k) = info.deltaRollRaw;
    dPitchRaw(k) = info.deltaPitchRaw;
    dRollRate(k) = info.gimbalRate(1);
    dPitchRate(k) = info.gimbalRate(2);
    rateSat(k, :) = info.gimbalRateSaturated.';
    moment(k, :) = info.moment.';
    forceBody(k, :) = info.forceBody.';
end

x0 = P.rigid.x0(:);
R.time = t;
R.state = X;
R.x = X(:, 1);
R.y = X(:, 2);
R.altitude = X(:, 3);
R.vx = X(:, 4);
R.vy = X(:, 5);
R.velocity = X(:, 6);
R.phi = X(:, 7);
R.theta = X(:, 8);
R.psi = X(:, 9);
R.p = X(:, 10);
R.q = X(:, 11);
R.r = X(:, 12);
R.mass = X(:, 13);
R.dRoll = X(:, 14);
R.dPitch = X(:, 15);
R.LOX = max(X(:, 16), 0);
R.LH2 = max(X(:, 17), 0);
R.fuel = max(R.mass - P.vehicle.dryMass, 0);
R.thrust = thrust;
R.throttle = throttle;
R.massFlow = massFlow;
R.massFlowLOX = mdotLox;
R.massFlowLH2 = mdotLh2;
R.OF = ofHist;
R.Ivac = Ivac;
R.cstar = cstar;
R.Ffull = Ffull;
R.componentDepleted = depleted;
R.saturated = saturated;
R.commandedThrust = commanded;
R.availableThrust = available;
R.deltaRollCommand = dRollCmd;
R.deltaPitchCommand = dPitchCmd;
R.deltaRollRaw = dRollRaw;
R.deltaPitchRaw = dPitchRaw;
R.dRollRate = dRollRate;
R.dPitchRate = dPitchRate;
R.gimbalRateSaturated = rateSat;
R.moment = moment;
R.forceBody = forceBody;
R.engineHealth = healthHist;
R.eventTime = te;
R.eventID = ie;
R.touchdown = ~isempty(ie) && any(ie == 1);
R.fuelDepleted = ~isempty(ie) && any(ie == 2 | ie == 3 | ie == 4);
R.failure.occurred = isfinite(P.v34.failureTime_s);
R.failure.time = P.v34.failureTime_s;
R.schedule = P.v34;

horizontal = hypot(R.vx(end), R.vy(end));
R.metrics.flightTime = t(end);
R.metrics.finalVelocity = R.velocity(end);
R.metrics.finalHorizontalSpeed = horizontal;
R.metrics.finalX = R.x(end);
R.metrics.finalY = R.y(end);
R.metrics.finalMiss = hypot(R.x(end), R.y(end));
R.metrics.finalPitchDeg = R.theta(end) * 180 / pi;
R.metrics.finalRollDeg = R.phi(end) * 180 / pi;
R.metrics.finalYawDeg = R.psi(end) * 180 / pi;
R.metrics.maxPitchDeg = max(abs(R.theta)) * 180 / pi;
R.metrics.maxRollDeg = max(abs(R.phi)) * 180 / pi;
R.metrics.finalPitchRate = R.q(end);
R.metrics.finalRollRate = R.p(end);
R.metrics.finalYawRate = R.r(end);
R.metrics.fuelUsed = x0(13) - R.mass(end);
R.metrics.fuelRemaining = R.fuel(end);
R.metrics.LOXUsed = x0(16) - R.LOX(end);
R.metrics.LH2Used = x0(17) - R.LH2(end);
R.metrics.LOXRemaining = R.LOX(end);
R.metrics.LH2Remaining = R.LH2(end);
R.metrics.saturationTime = trapz(t, double(saturated));
R.metrics.timeAtMaxThrottle_s = trapz(t, double(abs(throttle - P.engine.maxThrottle) < 1e-6));
R.metrics.safeTouchdown = R.touchdown && ...
    abs(R.velocity(end)) <= P.requirements.maxTouchdownSpeed;
R.metrics.reserveSatisfied = R.fuel(end) >= P.requirements.minPropellant;
R.metrics.insideCorridor = ...
    R.metrics.finalMiss <= P.rigid.maxMiss && ...
    R.metrics.maxPitchDeg <= 8 && ...
    R.metrics.maxRollDeg <= 8;
R.metrics.missionSuccess = R.metrics.safeTouchdown && ...
    R.metrics.reserveSatisfied && R.metrics.insideCorridor;

usedFlow = trapz(t, R.massFlow);
usedLoxFlow = trapz(t, R.massFlowLOX);
usedLh2Flow = trapz(t, R.massFlowLH2);
balance = R.mass - (P.vehicle.dryMass + R.LOX + R.LH2);
R.metrics.massClosure_kg = usedFlow - R.metrics.fuelUsed;
R.metrics.loxClosure_kg = usedLoxFlow - R.metrics.LOXUsed;
R.metrics.lh2Closure_kg = usedLh2Flow - R.metrics.LH2Used;
R.metrics.componentBalanceMax_kg = max(abs(balance));
R.metrics.switchTime_s = P.v34.switchTime_s;
if isfield(P.v34, 'switchTimes_s') && ~isempty(P.v34.switchTimes_s)
    R.metrics.switchTimes_s = P.v34.switchTimes_s(:).';
end

ofEnd = R.OF(end);
usable = usableAt(R.LOX(end), R.LH2(end), ofEnd);
R.metrics.usableRemaining_kg = usable.usable;
R.metrics.stranded_kg = usable.stranded;
R.metrics.limiter = usable.limiter;
usable0 = usableAt(x0(16), x0(17), P.v34.of1);
R.metrics.initialUsable_kg = usable0.usable;
R.metrics.initialStranded_kg = usable0.stranded;
R.metrics.initialLimiter = usable0.limiter;

end

function U = usableAt(lox, lh2, of)

capLox = lox * (1 + of) / of;
capLh2 = lh2 * (1 + of);
U.usable = min(capLox, capLh2);
U.stranded = max(lox + lh2 - U.usable, 0);
if abs(capLox - capLh2) <= 1e-6 * max(U.usable, 1)
    U.limiter = 'both';
elseif capLox < capLh2
    U.limiter = 'LOX';
else
    U.limiter = 'LH2';
end

end
