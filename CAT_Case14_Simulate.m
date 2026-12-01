function R = CAT_Case14_Simulate(P,opts)
% CAT_CASE14_SIMULATE
% Multi-segment rigid run for Point of No Return:
%   1) fly to disturbAltitude with pad-tracking guidance
%   2) apply cross-track velocity step (shared post-disturbance state)
%   3) continue TRACK or brake-first, optionally switching at switchAltitude
%
% opts fields:
%   disturbAltitude_m, dVcross_mps, mode ('track'|'early'|'late')
%   switchAltitude_m (late / sweep), packFrom (optional shared pre-state)

if nargin < 2, opts = struct; end
opts = fillOpts(opts,P);

health = 1;
x0 = P.rigid.x0(:);
P.case14.brakeFirst = false;

% --- Segment 1: to disturbance altitude ---
if isfield(opts,'packFrom') && ~isempty(opts.packFrom)
    S0 = opts.packFrom;
    t1 = S0.t; X1 = S0.X;
    disturbTime = S0.disturbTime;
    xf = S0.xfAfter;
    te = S0.te; ie = S0.ie;
else
    options = odeset('RelTol',1e-7,'AbsTol',1e-8,'MaxStep',P.sim.dt, ...
        'Events',@(t,x) eventsSeg1(t,x,P,opts.disturbAltitude_m));
    [t1,X1,te1,Xe1,ie1] = ode45( ...
        @(t,x) CAT_RigidDynamicsV31(t,x,P,health), ...
        [0 P.sim.maxTime],x0,options);
    hit = find(ie1 == 3,1,'first');
    assert(~isempty(hit) && ~any(ie1 == 1) && ~any(ie1 == 2), ...
        'Case14: disturbance altitude not reached.');
    disturbTime = te1(hit);
    xf = Xe1(hit,:)';
    % Apply cross-track velocity step in pad-plane.
    [cx,cy] = crossTrackUnit(P);
    xf(4) = xf(4) + opts.dVcross_mps * cx;
    xf(5) = xf(5) + opts.dVcross_mps * cy;
    te = te1; ie = ie1;
end

% --- Segment 2 ---
mode = lower(char(string(opts.mode)));
switch mode
    case 'track'
        P.case14.brakeFirst = false;
        [t2,X2,te2,ie2] = integrateToSurface(P,xf,disturbTime,health);
        switchTime = nan;
    case 'early'
        P.case14.brakeFirst = true;
        [t2,X2,te2,ie2] = integrateToSurface(P,xf,disturbTime,health);
        switchTime = disturbTime;
    case 'late'
        assert(isfinite(opts.switchAltitude_m),'late mode needs switchAltitude_m');
        P.case14.brakeFirst = false;
        options = odeset('RelTol',1e-7,'AbsTol',1e-8,'MaxStep',P.sim.dt, ...
            'Events',@(t,x) eventsSeg1(t,x,P,opts.switchAltitude_m));
        [tA,XA,teA,XeA,ieA] = ode45( ...
            @(t,x) CAT_RigidDynamicsV31(t,x,P,health), ...
            [disturbTime P.sim.maxTime],xf,options);
        if any(ieA == 1) || any(ieA == 2)
            t2 = tA; X2 = XA; te2 = teA; ie2 = ieA;
            switchTime = nan;
        else
            hitS = find(ieA == 3,1,'first');
            assert(~isempty(hitS),'Case14: switch altitude not reached.');
            switchTime = teA(hitS);
            xs = XeA(hitS,:)';
            P.case14.brakeFirst = true;
            [tB,XB,teB,ieB] = integrateToSurface(P,xs,switchTime,health);
            t2 = [tA; tB(2:end)];
            X2 = [XA; XB(2:end,:)];
            te2 = [teA; teB];
            ie2 = [ieA; ieB];
        end
    otherwise
        error('Unknown Case14 mode: %s',opts.mode);
end

t = [t1; t2(2:end)];
X = [X1; X2(2:end,:)];
teAll = [te(:); te2(:)];
ieAll = [ie(:); ie2(:)];
if isfinite(switchTime)
    teAll(end+1,1) = switchTime; %#ok<AGROW>
    ieAll(end+1,1) = 4; %#ok<AGROW>
end

R = packRigid(t,X,teAll,ieAll,P,health,mode,disturbTime,switchTime);
R.case14.mode = mode;
R.case14.disturbTime = disturbTime;
R.case14.disturbAltitude = opts.disturbAltitude_m;
R.case14.dVcross_mps = opts.dVcross_mps;
R.case14.switchTime = switchTime;
R.case14.switchAltitude = opts.switchAltitude_m;
[cx,cy] = crossTrackUnit(P);
R.case14.crossUx = cx;
R.case14.crossUy = cy;
R.case14.crossSignConvention = [ ...
    '+dVcross along c=(-uy,ux), 90 deg CCW about +Z from pad->IC approach'];
R.case14.baselineId = 'C12-PRES-baseline-(8,4)';
R.case14.sharedPostDisturbance = xf(:).';
% Compact shared prehistory handle for matched variants (optional reuse).
R.case14.prepack = struct('t',t1,'X',X1,'disturbTime',disturbTime, ...
    'xfAfter',xf,'te',te,'ie',ie);

end

function [t,X,te,ie] = integrateToSurface(P,x0,t0,health)
options = odeset('RelTol',1e-7,'AbsTol',1e-8,'MaxStep',P.sim.dt, ...
    'Events',@(t,x) eventsSurface(t,x,P));
[t,X,te,~,ie] = ode45( ...
    @(t,x) CAT_RigidDynamicsV31(t,x,P,health), ...
    [t0 P.sim.maxTime],x0(:),options);
end

function [value,isterminal,direction] = eventsSeg1(~,x,P,alt)
value = [x(3)-P.env.surfaceAltitude; x(13)-P.vehicle.dryMass; x(3)-alt];
isterminal = [1;1;1];
direction = [-1;-1;-1];
end

function [value,isterminal,direction] = eventsSurface(~,x,P)
value = [x(3)-P.env.surfaceAltitude; x(13)-P.vehicle.dryMass];
isterminal = [1;1];
direction = [-1;-1];
end

function [cx,cy] = crossTrackUnit(P)
x0 = P.sim.missionX0; y0 = P.sim.missionY0;
L = hypot(x0,y0);
ux = x0/L; uy = y0/L;
cx = -uy; cy = ux;
end

function opts = fillOpts(opts,P)
if ~isfield(opts,'disturbAltitude_m'), opts.disturbAltitude_m = 400; end
if ~isfield(opts,'dVcross_mps'), opts.dVcross_mps = 2; end
if ~isfield(opts,'mode'), opts.mode = 'track'; end
if ~isfield(opts,'switchAltitude_m'), opts.switchAltitude_m = nan; end
end

function R = packRigid(t,X,te,ie,P,health,mode,disturbTime,switchTime)
N = numel(t);
thrust = zeros(N,1); throttle = zeros(N,1); massFlow = zeros(N,1);
saturated = false(N,1);
dRollCmd = zeros(N,1); dPitchCmd = zeros(N,1);
dRollRaw = zeros(N,1); dPitchRaw = zeros(N,1);
dRollRate = zeros(N,1); dPitchRate = zeros(N,1);
rateSat = false(N,2); moment = zeros(N,3); forceBody = zeros(N,3);
healthHistory = health*ones(N,1);
for k = 1:N
    P.case14.brakeFirst = guidanceBrake(mode,t(k),disturbTime,switchTime);
    [~,info] = CAT_RigidDynamicsV31(t(k),X(k,:)',P,health);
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
R.time = t; R.state = X;
R.x = X(:,1); R.y = X(:,2); R.altitude = X(:,3);
R.vx = X(:,4); R.vy = X(:,5); R.velocity = X(:,6);
R.phi = X(:,7); R.theta = X(:,8); R.psi = X(:,9);
R.p = X(:,10); R.q = X(:,11); R.r = X(:,12);
R.mass = X(:,13); R.dRoll = X(:,14); R.dPitch = X(:,15);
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
% Alternate modeled touchdown (no terrain model): vertical + reserve +
% contact attitude within documented alternate limits.
R.metrics.altContactPitchLimit_deg = 15;
R.metrics.altContactRollLimit_deg = 15;
R.metrics.altVerticalOK = R.metrics.safeTouchdown;
R.metrics.altAttitudeOK = abs(R.metrics.finalPitchDeg) <= 15 && ...
    abs(R.metrics.finalRollDeg) <= 15;
R.metrics.altModeledTouchdownOK = R.metrics.altVerticalOK && ...
    R.metrics.reserveSatisfied && R.metrics.altAttitudeOK;
end

function tf = guidanceBrake(mode,tk,disturbTime,switchTime)
switch mode
    case 'early'
        tf = tk >= disturbTime - 1e-9;
    case 'late'
        tf = isfinite(switchTime) && tk >= switchTime - 1e-9;
    otherwise
        tf = false;
end
end
