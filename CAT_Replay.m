function varargout = CAT_Replay(action,varargin)
% CAT_REPLAY V1.5
% Failure-aware animation support.
% Pure data helpers. No graphics and no file writes.

switch action

    case 'build'
        varargout{1} = buildInterpolants(varargin{1});

    case 'sample'
        varargout{1} = sampleState( ...
            varargin{1},varargin{2},varargin{3},varargin{4});

    case 'describe'
        meta = [];
        if numel(varargin) >= 3
            meta = varargin{3};
        end
        varargout{1} = describeCase(varargin{1},varargin{2},meta);

    case 'banner'
        meta = [];
        if numel(varargin) >= 4
            meta = varargin{4};
        end
        varargout{1} = bannerText( ...
            varargin{1},varargin{2},varargin{3},meta);

    case 'exportName'
        varargout{1} = exportName(varargin{:});

    case 'library'
        varargout{1} = loadLibrary();

    case 'exhaustFraction'
        varargout{1} = exhaustFraction(varargin{1},varargin{2});

    case 'pose'
        varargout{1} = poseMatrix(varargin{:});

    case 'nozzle'
        varargout{1} = nozzleMatrix(varargin{:});

    case 'thrustBody'
        varargout{1} = thrustBody(varargin{1},varargin{2});

    case 'exhaustDirection'
        varargout{1} = exhaustDirection(varargin{:});

    case 'assess'
        varargout{1} = assessRun(varargin{:});

    case 'mixture'
        Pmix = struct();
        if numel(varargin) >= 2 && ~isempty(varargin{2})
            Pmix = varargin{2};
        end
        varargout{1} = mixtureState(varargin{1}, Pmix, varargin{3});

    case 'ofColor'
        varargout{1} = ofColor(varargin{1});

    case 'legendOF'
        varargout{1} = legendOF(varargin{1});

    case 'propellantNote'
        varargout{1} = propellantNote(varargin{1}, varargin{2});

    case 'camPropellant'
        varargout{1} = camPropellant(varargin{1});

    case 'coloredPath'
        [X, Y, Z, C] = coloredPath(varargin{:});
        out.X = X; out.Y = Y; out.Z = Z; out.C = C;
        varargout{1} = out;

    otherwise
        error('Unknown replay action: %s',action);

end

end

function A = buildInterpolants(R)

[t,index] = unique(R.time(:),'stable');

A.time = t;
A.originalIndex = index;

continuous = {'altitude','velocity','mass','fuel'};

for k = 1:numel(continuous)

    name = continuous{k};
    values = column(R.(name));
    A.(name) = griddedInterpolant( ...
        t,values(index),'linear','nearest');

end

if isfield(R,'acceleration')
    values = column(R.acceleration);
    A.acceleration = griddedInterpolant( ...
        t,values(index),'linear','nearest');
    A.hasAcceleration = true;
else
    A.acceleration = griddedInterpolant( ...
        t,nan(numel(t),1),'linear','nearest');
    A.hasAcceleration = false;
end

A.hasAttitude = isfield(R,'theta') || isfield(R,'phi') || ...
    isfield(R,'psi');
A.hasGimbal = isfield(R,'gimbal') || isfield(R,'dPitch') || ...
    isfield(R,'dRoll');
A.hasLateral = isfield(R,'x') || isfield(R,'y');

lateral = {'x','y','phi','theta','psi','vx','vy'};
for k = 1:numel(lateral)
    A.(lateral{k}) = linearOrZero(R,t,index,lateral{k});
end
if isfield(R,'dPitch')
    A.dPitch = previousField(R,t,index,'dPitch',0);
elseif isfield(R,'gimbal')
    A.dPitch = previousField(R,t,index,'gimbal',0);
else
    A.dPitch = previousField(R,t,index,'dPitch',0);
end
A.dRoll = previousField(R,t,index,'dRoll',0);

A.thrust = previousField(R,t,index,'thrust',0);
A.throttle = previousField(R,t,index,'throttle',0);
A.massFlow = previousField(R,t,index,'massFlow',0);
A.massFlowLOX = previousField(R,t,index,'massFlowLOX',nan);
A.massFlowLH2 = previousField(R,t,index,'massFlowLH2',nan);
A.Ffull = previousField(R,t,index,'Ffull',nan);
A.hasSpeciesFlow = isfield(R,'massFlowLOX') && isfield(R,'massFlowLH2');
A.hasFfull = isfield(R,'Ffull');
A.engineHealth = previousField( ...
    R,t,index,'engineHealth',1);
A.availableThrust = previousField( ...
    R,t,index,'availableThrust',nan);
A.hasRawThrottle = isfield(R,'rawThrottle');
A.hasAvailable = isfield(R,'availableThrust');
A.rawThrottle = previousField( ...
    R,t,index,'rawThrottle',nan);
A.thrustDeficit = previousField( ...
    R,t,index,'thrustDeficit',0);

if isfield(R,'saturated')
    sat = double(R.saturated(:));
else
    sat = zeros(numel(R.time),1);
end

A.saturated = griddedInterpolant( ...
    t,sat(index),'previous','nearest');

A.phaseIndex = griddedInterpolant( ...
    t,(1:numel(t))','previous','nearest');

[A.pitchCommand,A.hasPitchCommand] = previousNamed( ...
    R,t,index,{'deltaCommand','deltaPitchCommand'});
[A.pitchRaw,A.hasPitchRaw] = previousNamed( ...
    R,t,index,{'deltaRaw','deltaPitchRaw'});
[A.rollCommand,A.hasRollCommand] = previousNamed( ...
    R,t,index,{'deltaRollCommand'});
[A.rollRaw,A.hasRollRaw] = previousNamed( ...
    R,t,index,{'deltaRollRaw'});

[A.pitchRate,A.hasPitchRate] = linearNamed( ...
    R,t,index,{'q','pitchRate'});
[A.rollRate,A.hasRollRate] = linearNamed( ...
    R,t,index,{'p'});
[A.yawRate,A.hasYawRate] = linearNamed( ...
    R,t,index,{'r'});

A.hasMoment = isfield(R,'moment');
if A.hasMoment && ~isvector(R.moment)
    moment = R.moment;
    A.momentX = griddedInterpolant( ...
        t,moment(index,1),'previous','nearest');
    A.momentY = griddedInterpolant( ...
        t,moment(index,2),'previous','nearest');
    A.momentZ = griddedInterpolant( ...
        t,moment(index,3),'previous','nearest');
elseif A.hasMoment
    moment = column(R.moment);
    A.momentX = griddedInterpolant( ...
        t,zeros(numel(t),1),'previous','nearest');
    A.momentY = griddedInterpolant( ...
        t,moment(index),'previous','nearest');
    A.momentZ = griddedInterpolant( ...
        t,zeros(numel(t),1),'previous','nearest');
else
    empty = griddedInterpolant( ...
        t,nan(numel(t),1),'previous','nearest');
    A.momentX = empty;
    A.momentY = empty;
    A.momentZ = empty;
end

end

function F = previousField(R,t,index,name,fallback)

if isfield(R,name)
    values = column(R.(name));
else
    values = fallback*ones(numel(R.time),1);
end

F = griddedInterpolant( ...
    t,values(index),'previous','nearest');

end

function S = sampleState(A,R,P,time)

S.time = time;
S.altitude = max(A.altitude(time),0);
S.velocity = A.velocity(time);
S.acceleration = A.acceleration(time);
S.mass = A.mass(time);
S.fuel = max(A.fuel(time),0);
S.thrust = max(A.thrust(time),0);
S.throttle = A.throttle(time);
S.massFlow = max(A.massFlow(time),0);
S.massFlowLOX = A.massFlowLOX(time);
S.massFlowLH2 = A.massFlowLH2(time);
S.Ffull = A.Ffull(time);
S.hasSpeciesFlow = A.hasSpeciesFlow;
S.hasFfull = A.hasFfull;
S.health = min(max(A.engineHealth(time),0),1);
S.thrustDeficit = max(A.thrustDeficit(time),0);
S.saturated = A.saturated(time) >= 0.5;

available = A.availableThrust(time);

if ~isfinite(available)
    if isfinite(S.Ffull)
        available = S.health * S.Ffull;
    else
        available = S.health * P.engine.maxThrust;
    end
end

S.availableThrust = max(available,0);

raw = A.rawThrottle(time);
S.hasRawThrottle = A.hasRawThrottle;
S.hasAvailable = A.hasAvailable;

if A.hasRawThrottle && ~isfinite(raw)
    raw = S.throttle;
end

S.rawThrottle = raw;
S.x = A.x(time);
S.y = A.y(time);
S.phi = A.phi(time);
S.theta = A.theta(time);
S.psi = A.psi(time);
S.vx = A.vx(time);
S.vy = A.vy(time);
S.dRoll = A.dRoll(time);
S.dPitch = A.dPitch(time);
S.hasAcceleration = A.hasAcceleration;
S.hasAttitude = A.hasAttitude;
S.hasGimbal = A.hasGimbal;
S.hasLateral = A.hasLateral;
S.hasPitchCommand = A.hasPitchCommand;
S.hasPitchRaw = A.hasPitchRaw;
S.hasRollCommand = A.hasRollCommand;
S.hasRollRaw = A.hasRollRaw;
S.hasPitchRate = A.hasPitchRate;
S.hasRollRate = A.hasRollRate;
S.hasYawRate = A.hasYawRate;
S.hasMoment = A.hasMoment;

if A.hasAcceleration
    S.acceleration = A.acceleration(time);
else
    S.acceleration = nan;
end
S.pitchCommand = namedOrNan(A.pitchCommand,time,A.hasPitchCommand);
S.pitchRaw = namedOrNan(A.pitchRaw,time,A.hasPitchRaw);
S.rollCommand = namedOrNan(A.rollCommand,time,A.hasRollCommand);
S.rollRaw = namedOrNan(A.rollRaw,time,A.hasRollRaw);
S.pitchRate = namedOrNan(A.pitchRate,time,A.hasPitchRate);
S.rollRate = namedOrNan(A.rollRate,time,A.hasRollRate);
S.yawRate = namedOrNan(A.yawRate,time,A.hasYawRate);
S.moment = [A.momentX(time); A.momentY(time); A.momentZ(time)];
if ~A.hasMoment
    S.moment = [nan; nan; nan];
end

k = round(A.phaseIndex(time));
k = min(max(k,1),numel(A.originalIndex));
source = A.originalIndex(k);

if isfield(R,'phase') && numel(R.phase) >= source
    S.phase = char(string(R.phase(source)));
else
    S.phase = 'DESCENT';
end

S.eventText = eventText(R,time);
M = mixtureState(R, P, time);
S.OF = M.of;
S.hasOF = M.hasOF;
S.LOX = M.lox;
S.LH2 = M.lh2;
S.hasSpecies = M.hasSpecies;
S.splitOF = M.splitOF;
S.splitEstimated = M.splitEstimated;
S.lox0 = M.lox0;
S.lh20 = M.lh20;
S.switchTime = M.switchTime;
S.switchLabel = M.switchLabel;
S.switchTimes = switchTimes(R);
if isempty(S.switchTimes) && isfinite(M.switchTime)
    S.switchTimes = M.switchTime;
end
S.switchLabels = {};
if isfield(M, 'switchLabels')
    S.switchLabels = M.switchLabels;
elseif strlength(string(M.switchLabel)) > 0
    S.switchLabels = {M.switchLabel};
end
S = alignPropulsion(S, A, R);

end

function M = mixtureState(R, P, time)

time = time(:);
n = numel(time);
M.of = nan(n, 1);
M.hasOF = false;
M.lox = nan(n, 1);
M.lh2 = nan(n, 1);
M.hasSpecies = false;
M.splitOF = 5.5 * ones(n, 1);
M.splitEstimated = true;
M.switchTime = nan;
M.switchLabel = '';
M.lox0 = nan;
M.lh20 = nan;

[tSw, of1, of2, alt] = savedSwitch(R);
if isfinite(tSw) && isfinite(of1) && isfinite(of2) && abs(of1 - of2) > 1e-6
    M.switchTime = tSw;
    if ~isfinite(alt) && isfield(R, 'altitude') && isfield(R, 'time')
        kAlt = find(R.time >= tSw - 1e-9, 1, 'first');
        if ~isempty(kAlt)
            alt = R.altitude(kAlt);
        end
    end
    if isfinite(alt)
        M.switchLabel = sprintf('O/F %g → %g · %g m', of1, of2, alt);
    else
        M.switchLabel = sprintf('O/F %g → %g', of1, of2);
    end
end

if isfield(R, 'OF') && isfield(R, 'time') && numel(R.OF) == numel(R.time) && ...
        any(isfinite(R.OF))
    [tu, ofu] = seriesSamples(R.time, R.OF);
    M.of = previousAt(tu, ofu, time);
    if isfinite(tSw)
        kPost = find(tu > tSw + 1e-12, 1, 'first');
        if isempty(kPost)
            post = ofu(end);
        else
            post = ofu(kPost);
        end
        M.of(time >= tSw - 1e-9) = post;
    end
    M.hasOF = true;
    M.splitOF = M.of;
    sws = switchTimes(R);
    if numel(sws) > 1
        for i = 1:numel(sws)
            kPost = find(tu > sws(i) + 1e-12, 1, 'first');
            if ~isempty(kPost)
                M.of(time >= sws(i) - 1e-9) = ofu(kPost);
            end
        end
        M.splitOF = M.of;
        M.switchTimes = sws;
        M.switchLabels = switchLabels(R, sws);
        M.switchTime = sws(1);
        if ~isempty(M.switchLabels)
            M.switchLabel = M.switchLabels{1};
        end
    end
elseif isfield(P, 'propellant') && isfield(P.propellant, 'OF') && ...
        isfinite(P.propellant.OF)
    M.of(:) = P.propellant.OF;
    M.hasOF = true;
    M.splitOF(:) = P.propellant.OF;
end

if isfield(R, 'LOX') && isfield(R, 'LH2') && isfield(R, 'time') && ...
        numel(R.LOX) == numel(R.time) && numel(R.LH2) == numel(R.time) && ...
        any(isfinite(R.LOX)) && any(isfinite(R.LH2))
    [tu, loxu] = seriesSamples(R.time, R.LOX);
    [~, lh2u] = seriesSamples(R.time, R.LH2);
    M.lox = interp1(tu, loxu, time, 'linear', 'extrap');
    M.lh2 = interp1(tu, lh2u, time, 'linear', 'extrap');
    M.lox = max(M.lox, 0);
    M.lh2 = max(M.lh2, 0);
    M.lox0 = loxu(1);
    M.lh20 = lh2u(1);
    M.hasSpecies = true;
    M.splitEstimated = false;
else
    fuel = zeros(n, 1);
    if isfield(R, 'fuel') && isfield(R, 'time') && numel(R.fuel) == numel(R.time)
        [tu, fuelu] = seriesSamples(R.time, R.fuel);
        fuel = interp1(tu, fuelu, time, 'linear', 'extrap');
        fuel = max(fuel, 0);
    end
    ratio = M.splitOF;
    ratio(~isfinite(ratio)) = 5.5;
    M.lox = fuel .* ratio ./ (1 + ratio);
    M.lh2 = fuel - M.lox;
    M.lox0 = M.lox(1);
    M.lh20 = M.lh2(1);
    M.splitEstimated = true;
end

end

function [tu, vu] = seriesSamples(time, values)

t = time(:);
v = values(:);
keep = isfinite(t);
t = t(keep);
v = v(keep);
[tu, idx] = unique(t, 'last');
vu = v(idx);

end

function vq = previousAt(tu, vu, time)

vq = nan(size(time));
if isempty(tu)
    return
end
vq(:) = interp1(tu, vu, time, 'previous', nan);
before = time < tu(1);
after = time > tu(end);
vq(before) = vu(1);
vq(after) = vu(end);

end

function sws = switchTimes(R)

sws = [];
if isfield(R, 'metrics') && isfield(R.metrics, 'switchTimes_s')
    sws = R.metrics.switchTimes_s(:).';
elseif isfield(R, 'schedule') && isfield(R.schedule, 'switchTimes_s')
    sws = R.schedule.switchTimes_s(:).';
end
sws = sws(isfinite(sws));

end

function labels = switchLabels(R, sws)

labels = cell(1, numel(sws));
ofs = [];
alts = [];
if isfield(R, 'schedule') && isfield(R.schedule, 'scheduleOF')
    ofs = R.schedule.scheduleOF(:).';
end
if isfield(R, 'schedule') && isfield(R.schedule, 'scheduleAlt_m')
    alts = R.schedule.scheduleAlt_m(:).';
end
for i = 1:numel(sws)
    if numel(ofs) >= i + 1
        ofA = ofs(i);
        ofB = ofs(i + 1);
    else
        ofA = nan;
        ofB = nan;
    end
    alt = nan;
    if numel(alts) >= i
        alt = alts(i);
    end
    if isfinite(alt)
        labels{i} = sprintf('O/F %g → %g · %g m', ofA, ofB, alt);
    else
        labels{i} = sprintf('O/F %g → %g', ofA, ofB);
    end
end

end

function [tSw, of1, of2, alt] = savedSwitch(R)

tSw = nan;
of1 = nan;
of2 = nan;
alt = nan;
if isfield(R, 'metrics') && isfield(R.metrics, 'switchTime_s')
    tSw = R.metrics.switchTime_s;
end
if isfield(R, 'schedule')
    if ~isfinite(tSw) && isfield(R.schedule, 'switchTime_s')
        tSw = R.schedule.switchTime_s;
    end
    if isfield(R.schedule, 'of1'), of1 = R.schedule.of1; end
    if isfield(R.schedule, 'of2'), of2 = R.schedule.of2; end
    if isfield(R.schedule, 'switchAltitude_m')
        alt = R.schedule.switchAltitude_m;
    end
end
if isfinite(tSw) && isfield(R, 'eventTime') && ~isempty(R.eventTime)
    [gap, k] = min(abs(R.eventTime(:) - tSw));
    if gap <= 1e-6
        tSw = R.eventTime(k);
    end
end

end

function rgb = ofColor(of)

% Display palette only. Knot colors stay put. Values outside the five
% swatches get a distinct hue so an imported ratio is not drawn as 4.5
% or 6.5. This does not change the engine lookup.
knots = [4.5 5.0 5.5 6.0 6.5];
palette = [
    0.20 0.90 0.85
    0.25 0.55 0.95
    0.95 0.85 0.15
    0.95 0.45 0.12
    0.80 0.30 0.75];
v = double(of(:));
rgb = nan(numel(v), 3);
inside = isfinite(v) & v >= knots(1) - 1e-9 & v <= knots(end) + 1e-9;
if any(inside)
    rgb(inside, :) = interp1(knots, palette, v(inside), 'linear');
end
outside = isfinite(v) & ~inside;
if any(outside)
    hue = mod(v(outside) * 0.17, 1);
    rgb(outside, :) = hsv2rgb([hue, 0.55 * ones(sum(outside), 1), ...
        0.90 * ones(sum(outside), 1)]);
end
missing = ~isfinite(v);
rgb(missing, :) = repmat([0.15 0.95 0.85], sum(missing), 1);

end

function ratios = legendOF(R)

ratios = zeros(1, 0);
if isstruct(R) && isfield(R, 'OF')
    v = double(R.OF(:));
    for k = 1:numel(v)
        if ~isfinite(v(k))
            continue
        end
        if isempty(ratios) || all(abs(ratios - v(k)) > 1e-6)
            ratios(end + 1) = v(k); %#ok<AGROW>
        end
    end
end
if isempty(ratios)
    ratios = [4.5 5.0 5.5 6.0 6.5];
end

end

function text = propellantNote(Q, capacity)

if nargin < 2 || isempty(capacity) || ~isfinite(capacity)
    capacity = 2400;
end
if isfield(Q, 'hasOF') && Q.hasOF && isfinite(Q.OF)
    cmd = sprintf('Commanded O/F %g', Q.OF);
else
    cmd = 'Commanded O/F —';
end
if isfield(Q, 'splitEstimated') && Q.splitEstimated
    ratio = 5.5;
    if isfield(Q, 'splitOF') && isfinite(Q.splitOF)
        ratio = Q.splitOF;
    end
    est = sprintf('Tank split estimated at O/F %g', ratio);
    text = sprintf('%s\n%s | bars = kg / %.0f', cmd, est, capacity);
else
    text = sprintf('%s | bars = kg / %.0f', cmd, capacity);
end

end

function text = camPropellant(Q)

if isfield(Q, 'hasOF') && Q.hasOF && isfinite(Q.OF)
    cmd = sprintf('Commanded O/F %g', Q.OF);
else
    cmd = 'Commanded O/F —';
end
tag = '';
if isfield(Q, 'splitEstimated') && Q.splitEstimated
    tag = ' est.';
    ratio = 5.5;
    if isfield(Q, 'splitOF') && isfinite(Q.splitOF)
        ratio = Q.splitOF;
    end
    cmd = sprintf('%s | split est. O/F %g', cmd, ratio);
end
lox = nan;
lh2 = nan;
if isfield(Q, 'LOX'), lox = Q.LOX; end
if isfield(Q, 'LH2'), lh2 = Q.LH2; end
text = sprintf('TOTAL  %.0f kg\nLOX  %.0f kg%s\nLH2  %.0f kg%s\n%s', ...
    Q.fuel, lox, tag, lh2, tag, cmd);

end

function S = alignPropulsion(S, A, R)

if ~isfield(R, 'time')
    return
end
k = round(A.phaseIndex(S.time));
k = min(max(k, 1), numel(A.originalIndex));
source = A.originalIndex(k);
post = [];
if isfield(S, 'OF') && S.hasOF && isfield(R, 'OF') && ...
        abs(R.OF(source) - S.OF) > 1e-6
    post = find(R.time > R.time(source) + 1e-12 & abs(R.OF - S.OF) < 1e-4, 1, 'first');
end
if isempty(post) && isfield(R, 'failure') && isfield(R.failure, 'time') && ...
        isfinite(R.failure.time) && S.time >= R.failure.time - 1e-9 && ...
        R.time(source) <= R.failure.time + 1e-12
    post = find(R.time > R.failure.time + 1e-12, 1, 'first');
end
if isempty(post)
    return
end
S.thrust = max(R.thrust(post), 0);
S.throttle = R.throttle(post);
S.massFlow = max(R.massFlow(post), 0);
if isfield(R, 'engineHealth')
    S.health = min(max(R.engineHealth(post), 0), 1);
end
if isfield(R, 'availableThrust')
    S.availableThrust = max(R.availableThrust(post), 0);
elseif isfield(R, 'Ffull') && isfield(R, 'engineHealth')
    S.availableThrust = max(R.Ffull(post) * R.engineHealth(post), 0);
end
if isfield(R, 'saturated')
    S.saturated = logical(R.saturated(post));
end
if isfield(R, 'Ffull')
    S.Ffull = R.Ffull(post);
    S.hasFfull = true;
end
if isfield(R, 'massFlowLOX') && isfield(R, 'massFlowLH2')
    S.massFlowLOX = R.massFlowLOX(post);
    S.massFlowLH2 = R.massFlowLH2(post);
    S.hasSpeciesFlow = true;
end
if isfield(R, 'rawThrottle')
    S.rawThrottle = R.rawThrottle(post);
    S.hasRawThrottle = true;
end

end

function [X, Y, Z, C] = coloredPath(x, y, z, of)

x = x(:); y = y(:); z = z(:); of = of(:);
n = min([numel(x), numel(y), numel(z), numel(of)]);
x = x(1:n); y = y(1:n); z = z(1:n); of = of(1:n);
rgb = ofColor(of);
if n >= 2
    jump = find(abs(diff(of)) > 1e-6);
    if ~isempty(jump)
        xo = zeros(n + numel(jump), 1);
        yo = xo; zo = xo;
        co = zeros(numel(xo), 3);
        w = 1;
        for i = 1:n
            xo(w) = x(i); yo(w) = y(i); zo(w) = z(i); co(w, :) = rgb(i, :);
            w = w + 1;
            if i < n && abs(of(i) - of(i + 1)) > 1e-6
                xo(w) = x(i + 1); yo(w) = y(i + 1); zo(w) = z(i + 1);
                co(w, :) = rgb(i, :);
                w = w + 1;
            end
        end
        x = xo; y = yo; z = zo; rgb = co;
    end
end
if numel(x) < 2
    x(2, 1) = x(1); y(2, 1) = y(1); z(2, 1) = z(1); rgb(2, :) = rgb(1, :);
end
X = [x.'; x.'];
Y = [y.'; y.'];
Z = [z.'; z.'];
C = zeros(2, numel(x), 3);
C(1, :, :) = reshape(rgb, 1, [], 3);
C(2, :, :) = C(1, :, :);

end

function text = eventText(R,time)

if isfield(R, 'OF') && isfield(R, 'schedule')
    text = v34EventText(R, time);
    return
end

text = 'NO EVENT';

if ~isfield(R,'eventTime') || isempty(R.eventTime)
    return
end

occurred = R.eventTime <= time+1e-9;

if ~any(occurred)
    return
end

[eventTime,k] = max(R.eventTime(occurred));
ids = R.eventID(occurred);
eventID = ids(k);

switch eventID
    case 1
        name = 'SURFACE CONTACT';
    case 2
        name = 'PROPELLANT DEPLETED';
    case 3
        name = scheduledSegmentLabel(R,eventTime);
    otherwise
        name = sprintf('EVENT %d',eventID);
end

text = sprintf('T+%07.2f s  %s',eventTime,name);

end

function text = v34EventText(R, time)

bits = {};
if isfield(R, 'failure') && isfield(R.failure, 'time') && ...
        isfinite(R.failure.time) && R.failure.time <= time + 1e-9
    alt = eventAltitude(R, R.failure.time);
    bits{end + 1} = sprintf('THRUST LOSS %.0f m', alt); %#ok<AGROW>
end
sws = switchTimes(R);
if isempty(sws)
    [one, ~, ~, ~] = savedSwitch(R);
    if isfinite(one)
        sws = one;
    end
end
labels = {};
if numel(sws) > 1
    labels = switchLabels(R, sws);
elseif numel(sws) == 1
    [~, of1, of2, alt] = savedSwitch(R);
    if ~isfinite(alt)
        alt = eventAltitude(R, sws(1));
    end
    if isfinite(of1) && isfinite(of2) && abs(of1 - of2) > 1e-6
        labels = {sprintf('O/F %g → %g · %g m', of1, of2, alt)};
    end
end
for i = 1:numel(sws)
    if sws(i) <= time + 1e-9 && i <= numel(labels)
        bits{end + 1} = labels{i}; %#ok<AGROW>
    end
end
if isfield(R, 'touchdown') && R.touchdown && isfield(R, 'eventTime') && ...
        isfield(R, 'eventID') && any(R.eventID == 1 & R.eventTime <= time + 1e-9)
    bits{end + 1} = 'SURFACE CONTACT'; %#ok<AGROW>
end
if isempty(bits)
    text = 'NO EVENT';
else
    text = strjoin(bits, ' | ');
end

end

function alt = eventAltitude(R, eventTime)

alt = nan;
if isfield(R, 'time') && isfield(R, 'altitude')
    k = find(R.time >= eventTime - 1e-9, 1, 'first');
    if ~isempty(k)
        alt = R.altitude(k);
    end
end
if isfinite(alt) && abs(alt - round(alt)) < 0.05
    alt = round(alt);
end

end

function name = scheduledSegmentLabel(R,eventTime)

% Event ID 3 is the scheduled altitude-trigger segment
% boundary. It is not automatically a thrust failure.
% Label from the actual stored health / gimbal change.

name = 'SCHEDULED SEGMENT EVENT';

% Case 13 gimbal jam: recorded jamTime with event ID 3.
if isfield(R,'case13') && isfield(R.case13,'jamTime') && ...
        isfinite(R.case13.jamTime) && abs(eventTime-R.case13.jamTime) < 0.05
    name = 'GIMBAL JAM';
    return
end

% Case 14 point-of-no-return events (stored times; ID 3/4).
if isfield(R,'case14')
    hasSw = isfield(R.case14,'switchTime') && isfinite(R.case14.switchTime) && ...
        abs(eventTime-R.case14.switchTime) < 0.05;
    hasD = isfield(R.case14,'disturbTime') && isfinite(R.case14.disturbTime) && ...
        abs(eventTime-R.case14.disturbTime) < 0.05;
    if hasSw && ~(hasD && abs(R.case14.switchTime-R.case14.disturbTime) < 1e-6)
        name = 'BRAKING-FIRST SWITCH';
        return
    end
    if hasD
        if hasSw
            name = 'DISTURBANCE + BRAKING-FIRST SWITCH';
        else
            name = 'CROSS-TRACK DISTURBANCE';
        end
        return
    end
end

healthBefore = nan;
healthAfter = nan;
if isfield(R,'engineHealth') && ~isempty(R.engineHealth) && ...
        isfield(R,'time') && ~isempty(R.time)
    kBefore = find(R.time <= eventTime+1e-9,1,'last');
    kAfter = find(R.time > eventTime+1e-9,1,'first');
    if ~isempty(kBefore)
        healthBefore = R.engineHealth(kBefore);
    end
    if ~isempty(kAfter)
        healthAfter = R.engineHealth(kAfter);
    elseif ~isempty(kBefore)
        healthAfter = R.engineHealth(kBefore);
    end
end

if isfinite(healthBefore) && isfinite(healthAfter)
    if healthAfter < healthBefore - 1e-6
        lossPct = 100*(1 - healthAfter/max(healthBefore,eps));
        name = sprintf('PROPULSION DEGRADATION | %.0f%% THRUST LOSS', ...
            lossPct);
        return
    end
    if abs(healthAfter - healthBefore) <= 1e-6 && healthAfter >= 0.999
        name = 'SCHEDULED EVENT | NO THRUST LOSS';
        return
    end
end

if isfield(R,'failure') && isfield(R.failure,'occurred') && ...
        R.failure.occurred
    if isfinite(healthAfter) && healthAfter >= 0.999
        name = 'SCHEDULED EVENT | NO THRUST LOSS';
    elseif isfinite(healthAfter)
        name = sprintf('PROPULSION DEGRADATION | HEALTH %.0f%%', ...
            100*healthAfter);
    else
        name = 'PROPULSION FAILURE';
    end
    return
end

end

function D = describeCase(P,R,meta)

if nargin < 3
    meta = [];
end

D.identity = 'CASE 01';
D.header = 'CASE 01 | NOMINAL DESCENT';
D.fileTag = 'Case01';
D.caseFamily = 'Case01';
D.scenarioId = 'Case01';
D.scenarioName = 'Nominal descent';
D.trial = '';
D.dynamicsModel = 'oned';
D.failureDescription = 'none';
D.missionOutcome = '';

% Registry metadata is authoritative when present.
if ~isempty(meta) && isstruct(meta)
    if isfield(meta,'id') && strlength(string(meta.id)) > 0 && ...
            ~strcmp(meta.id,'ACTIVE')
        D.scenarioId = char(string(meta.id));
        D.fileTag = regexprep(D.scenarioId,'[^A-Za-z0-9_]','');
    end
    if isfield(meta,'label') && strlength(string(meta.label)) > 0
        D.header = char(string(meta.label));
        parts = split(string(D.header),'|');
        D.identity = char(strtrim(parts(1)));
        if numel(parts) > 1
            D.scenarioName = char(strtrim(parts(2)));
        else
            D.scenarioName = D.header;
        end
    end
    if isfield(meta,'model')
        D.dynamicsModel = char(string(meta.model));
    end
    if isfield(meta,'caseFamily') && strlength(string(meta.caseFamily)) > 0
        D.caseFamily = char(string(meta.caseFamily));
        D.identity = D.caseFamily;
    end
    if isfield(meta,'trial') && strlength(string(meta.trial)) > 0
        D.trial = char(string(meta.trial));
        D.identity = [D.caseFamily ' | TRIAL ' D.trial];
    end
    if isfield(meta,'failureDescription')
        D.failureDescription = char(string(meta.failureDescription));
    end
    if isfield(meta,'header') && strlength(string(meta.header)) > 0
        D.header = char(string(meta.header));
    elseif isfield(meta,'displayHeader') && ...
            strlength(string(meta.displayHeader)) > 0
        D.header = char(string(meta.displayHeader));
    end
    if isfield(R,'metrics') && isfield(R.metrics,'missionSuccess')
        if R.metrics.missionSuccess
            D.missionOutcome = 'MISSION SUCCESS';
        else
            D.missionOutcome = 'MISSION REQUIREMENTS NOT MET';
        end
    end
    D.fileTag = regexprep(D.fileTag,'[^A-Za-z0-9_]','');
    return
end

if isfield(P,'sim') && isfield(P.sim,'fileTag') && ...
        strlength(string(P.sim.fileTag)) > 0

    D.fileTag = char(string(P.sim.fileTag));
    D.scenarioId = D.fileTag;

    if isfield(P.sim,'caseLabel') && ...
            strlength(string(P.sim.caseLabel)) > 0
        D.header = char(string(P.sim.caseLabel));
    else
        D.header = D.fileTag;
    end

    parts = split(string(D.header),'|');
    D.identity = char(strtrim(parts(1)));
    D.fileTag = regexprep(D.fileTag,'[^A-Za-z0-9_]','');
    return

end

if isfield(P,'failure') && isfield(P.failure,'enabled') && ...
        P.failure.enabled

    labels = ["2A","2B","2C","2D","2E","2F"];
    matrix = [
        0.20 800
        0.20 400
        0.20 100
        0.30 800
        0.30 400
        0.30 100
    ];

    if isfield(P,'experiments') && ...
            isfield(P.experiments,'case2')
        labels = string(P.experiments.case2.labels);
        matrix = P.experiments.case2.matrix;
    end

    loss = P.failure.thrustLoss;
    altitude = P.failure.triggerAltitude;
    matched = false;

    for k = 1:size(matrix,1)

        if abs(loss-matrix(k,1)) < 1e-6 && ...
                abs(altitude-matrix(k,2)) < 1e-3

            D.identity = char("CASE "+labels(k));
            D.fileTag = char("Case0"+labels(k));
            D.header = sprintf( ...
                '%s | %.0f%% THRUST LOSS AT %.0f m', ...
                D.identity,100*loss,altitude);
            matched = true;
            break

        end

    end

    if ~matched

        D.identity = 'CASE 02';
        D.fileTag = 'Case02';
        D.header = sprintf( ...
            'CASE 02 | %.0f%% THRUST LOSS AT %.0f m', ...
            100*loss,altitude);

    end

end

if nargin > 1 && isstruct(R)
    D.fileTag = regexprep(D.fileTag,'[^A-Za-z0-9_]','');
end

end

function text = bannerText(P,R,atEnd,meta)

if nargin < 4
    meta = [];
end

D = describeCase(P,R,meta);

if ~atEnd
    text = D.header;
    return
end

if ~isfield(R,'touchdown')
    text = D.header;
    return
end

safe = flag(R,'safeTouchdown');
reserve = flag(R,'reserveSatisfied');

if isfield(R,'metrics') && ...
        ~isfield(R.metrics,'safeTouchdown') && ...
        isfield(R.metrics,'missionSuccess')
    safe = logical(R.metrics.missionSuccess);
    reserve = safe;
end

if R.touchdown && safe && reserve
    outcome = 'SUCCESSFUL TOUCHDOWN';
elseif R.touchdown && safe
    outcome = 'SAFE TOUCHDOWN | RESERVE SHORT';
elseif R.touchdown
    outcome = 'UNSAFE TOUCHDOWN';
elseif isfield(R,'fuelDepleted') && R.fuelDepleted
    outcome = 'PROPELLANT DEPLETED';
else
    outcome = 'CONTACT NOT DETECTED';
end

text = [D.identity ' | ' outcome];

end

function name = exportName(fileTag,kind,simTime,cameraMode)

fileTag = regexprep(char(fileTag),'[^A-Za-z0-9_]','');

if strcmp(kind,'png')
    name = sprintf('%s_T%07.2f_Cam%d.png', ...
        fileTag,simTime,cameraMode);
else
    name = sprintf('%s_Camera%d.mp4', ...
        fileTag,cameraMode);
end

end

function library = loadLibrary()

root = fileparts(which('CAT_Parameters'));

relative = {
    fullfile('Results','CAT_V15_Case01_Regression.mat')
    fullfile('Results','Case02_Batch','CAT_V15_Case02A.mat')
    fullfile('Results','Case02_Batch','CAT_V15_Case02B.mat')
    fullfile('Results','Case02_Batch','CAT_V15_Case02C.mat')
    fullfile('Results','Case02_Batch','CAT_V15_Case02D.mat')
    fullfile('Results','Case02_Batch','CAT_V15_Case02E.mat')
    fullfile('Results','Case02_Batch','CAT_V15_Case02F.mat')
};

library = struct( ...
    'label',{},'fileTag',{},'file',{},'R',{},'P',{});

for k = 1:numel(relative)

    file = fullfile(root,relative{k});

    if ~isfile(file)
        continue
    end

    S = load(file,'P','R');
    D = describeCase(S.P,S.R);

    library(end+1).label = D.header; %#ok<AGROW>
    library(end).fileTag = D.fileTag;
    library(end).file = file;
    library(end).R = S.R;
    library(end).P = S.P;

end

end

function u = exhaustFraction(thrust,nominalThrust)

% Same normalization as CAT_Exhaust:
% u = min(max(F/cfg.nominalThrust,0),1)

u = min(max(thrust./nominalThrust,0),1);

end

function F = linearOrZero(R,t,index,name)

if isfield(R,name)
    values = column(R.(name));
    F = griddedInterpolant(t,values(index),'linear','nearest');
else
    F = griddedInterpolant(t,zeros(numel(t),1),'linear','nearest');
end

end

function M = poseMatrix(x,y,z,phi,theta,psi)

R = makehgtform('zrotate',psi) * ...
    makehgtform('yrotate',theta) * ...
    makehgtform('xrotate',phi);
M = makehgtform('translate',[x y z]) * R;

end

function M = nozzleMatrix(dRoll,dPitch,pivot)

if nargin < 3
    pivot = [0 0 1.65];
end

R = makehgtform('xrotate',dRoll) * ...
    makehgtform('yrotate',dPitch);
M = makehgtform('translate',pivot) * R * ...
    makehgtform('translate',-pivot);

end

function n = thrustBody(dPitch,dRoll)

n = [ ...
    sin(dPitch)
    -cos(dPitch)*sin(dRoll)
    cos(dPitch)*cos(dRoll)];
n = n/norm(n);

end

function direction = exhaustDirection(phi,theta,psi,dRoll,dPitch)

body = -thrustBody(dPitch,dRoll);
R = poseMatrix(0,0,0,phi,theta,psi);
direction = R(1:3,1:3)*body;
direction = direction/norm(direction);

end

function values = column(values)

values = values(:);

end

function value = flag(R,name)

value = false;

if isfield(R,'metrics') && isfield(R.metrics,name)
    value = logical(R.metrics.(name));
end

end

function [F,present] = previousNamed(R,t,index,names)

present = false;
F = griddedInterpolant(t,nan(numel(t),1),'previous','nearest');
for k = 1:numel(names)
    if isfield(R,names{k})
        F = previousField(R,t,index,names{k},nan);
        present = true;
        return
    end
end

end

function [F,present] = linearNamed(R,t,index,names)

present = false;
F = griddedInterpolant(t,nan(numel(t),1),'linear','nearest');
for k = 1:numel(names)
    if isfield(R,names{k})
        values = column(R.(names{k}));
        F = griddedInterpolant(t,values(index),'linear','nearest');
        present = true;
        return
    end
end

end

function value = namedOrNan(F,time,present)

if present
    value = F(time);
else
    value = nan;
end

end

function A = assessRun(R,P,meta)

if nargin < 3 || isempty(meta)
    meta = struct('model','oned','gimbalLimitDeg',nan, ...
        'locked',false,'missLimit_m',nan, ...
        'attitudeLimit_deg',nan,'attitudeUsesPeak',false);
end

A.model = meta.model;
A.vertical = statusTouchdown(R);
A.reserve = statusReserve(R,P);
A.accuracy = statusAccuracy(R,meta);
A.attitude = statusAttitude(R,meta);
A.gimbal = statusGimbal(R,meta);
A.mission = statusMission(R,meta);
A.peakPitchDeg = peakAngle(R,'theta','maxPitchDeg');
A.finalPitchDeg = finalAngle(R,'theta','finalPitchDeg');
A.peakRollDeg = peakAngle(R,'phi','maxRollDeg');
A.finalMiss_m = finalMiss(R);

end

function text = statusTouchdown(R)

if ~isfield(R,'touchdown') || ~R.touchdown
    text = 'not applicable';
    return
end
if isfield(R,'metrics') && isfield(R.metrics,'safeTouchdown')
    text = passFail(R.metrics.safeTouchdown);
else
    text = 'not applicable';
end

end

function text = statusReserve(R,P)

if ~isfield(R,'fuel')
    text = 'not applicable';
    return
end
if isfield(R,'metrics') && isfield(R.metrics,'reserveSatisfied')
    text = passFail(R.metrics.reserveSatisfied);
    return
end
limit = P.vehicle.reserveMass;
if isfield(P,'requirements') && isfield(P.requirements,'minPropellant')
    limit = P.requirements.minPropellant;
end
text = passFail(R.fuel(end) >= limit);

end

function text = statusAccuracy(R,meta)

if ~isfinite(meta.missLimit_m)
    text = 'not applicable';
    return
end
miss = finalMiss(R);
if ~isfinite(miss)
    text = 'not applicable';
    return
end
text = passFail(miss <= meta.missLimit_m);

end

function text = statusAttitude(R,meta)

if ~isfinite(meta.attitudeLimit_deg)
    text = 'not applicable';
    return
end
if meta.attitudeUsesPeak
    pitch = peakAngle(R,'theta','maxPitchDeg');
    roll = peakAngle(R,'phi','maxRollDeg');
    if ~isfinite(pitch) || ~isfinite(roll)
        text = 'not applicable';
        return
    end
    text = passFail(pitch <= meta.attitudeLimit_deg && ...
        roll <= meta.attitudeLimit_deg);
    return
end
finalPitch = finalAngle(R,'theta','finalPitchDeg');
if ~isfinite(finalPitch)
    text = 'not applicable';
    return
end
text = passFail(abs(finalPitch) <= meta.attitudeLimit_deg);

end

function text = statusMission(R,meta)

if isfield(R,'metrics') && isfield(R.metrics,'missionSuccess')
    if R.metrics.missionSuccess
        text = 'satisfied';
    else
        text = 'violated';
    end
    return
end
if strcmp(meta.model,'oned')
    text = 'not applicable';
else
    text = 'not applicable';
end

end

function text = statusGimbal(R,meta)

if strcmp(meta.model,'oned') || ...
        (~isfield(R,'gimbal') && ~isfield(R,'dPitch') && ~isfield(R,'dRoll'))
    text = 'not applicable';
    return
end
actual = gimbalSeries(R);
peakActual = max(abs(actual))*180/pi;
if meta.locked
    text = passFail(peakActual <= 1e-3);
    return
end
if ~isfinite(meta.gimbalLimitDeg)
    text = 'not applicable';
    return
end
command = commandSeries(R);
if isempty(command)
    if peakActual <= meta.gimbalLimitDeg+0.05
        text = 'satisfied';
    else
        text = 'violated';
    end
    return
end
peakCommand = max(abs(command))*180/pi;
if peakActual > meta.gimbalLimitDeg+0.05
    text = 'violated';
elseif peakCommand >= meta.gimbalLimitDeg-0.05
    text = 'satisfied';
else
    text = 'not exercised';
end

end

function text = passFail(ok)

if ok
    text = 'satisfied';
else
    text = 'violated';
end

end

function series = gimbalSeries(R)

if isfield(R,'gimbal')
    series = R.gimbal(:);
elseif isfield(R,'dPitch')
    series = R.dPitch(:);
    if isfield(R,'dRoll')
        series = max(abs(series),abs(R.dRoll(:)));
    end
else
    series = R.dRoll(:);
end

end

function series = commandSeries(R)

series = [];
if isfield(R,'deltaCommand')
    series = R.deltaCommand(:);
end
if isfield(R,'deltaPitchCommand')
    series = R.deltaPitchCommand(:);
    if isfield(R,'deltaRollCommand')
        series = max(abs(series),abs(R.deltaRollCommand(:)));
    end
elseif isfield(R,'deltaRaw') && isempty(series)
    series = R.deltaRaw(:);
end

end

function value = finalMiss(R)

if isfield(R,'metrics') && isfield(R.metrics,'finalMiss')
    value = R.metrics.finalMiss;
    return
end
if isfield(R,'x')
    y = 0;
    if isfield(R,'y')
        y = R.y(end);
    end
    value = hypot(R.x(end),y);
else
    value = nan;
end

end

function value = peakAngle(R,fieldName,metricName)

if isfield(R,'metrics') && isfield(R.metrics,metricName)
    value = R.metrics.(metricName);
    return
end
if isfield(R,fieldName)
    value = max(abs(R.(fieldName)))*180/pi;
else
    value = nan;
end

end

function value = finalAngle(R,fieldName,metricName)

if isfield(R,'metrics') && isfield(R.metrics,metricName)
    value = R.metrics.(metricName);
    return
end
if isfield(R,fieldName)
    value = R.(fieldName)(end)*180/pi;
else
    value = nan;
end

end
