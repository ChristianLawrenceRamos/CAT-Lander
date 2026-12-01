function CAT_V34_HUD_EventAudit()
% Read the replay HUD at saved mixture and thrust-loss events.
% Does not integrate and does not overwrite saved campaigns.

root = fileparts(which('CAT_Parameters'));
review = fullfile(root, 'CAT_V34_ChatGPT_Review', 'tables');
if ~isfolder(review)
    mkdir(review);
end

cases = {
    'C16-45-55-H250', 'mixture', 'O/F 4.5 → 5.5 · 250 m'
    'C16-65-45-H500', 'mixture', 'O/F 6.5 → 4.5 · 500 m'
    'V34BR-LOSS24-SCHED-T3', 'thrust-loss', 'THRUST LOSS 400 m'
    'V34BR-LOSS24-SCHED-T3', 'mixture', 'O/F 4.5 → 5.5 · 250 m'
    };

rows = cell(0, 9);
for i = 1:size(cases, 1)
    loaded = CAT_ScenarioRegistry('load', cases{i, 1});
    [eventTime, marker] = eventInstant(loaded.R, cases{i, 2});
    frames = frameTimes(loaded.R, eventTime);
    names = {'before', 'at', 'after'};
    for f = 1:3
        rows = [rows; auditFrame(loaded, cases{i, 1}, cases{i, 2}, ...
            names{f}, frames(f), marker)]; %#ok<AGROW>
    end
end

T = cell2table(rows, 'VariableNames', { ...
    'case_id', 'event', 'frame', 'time_s', 'quantity', ...
    'expected', 'displayed', 'residual', 'pass'});
out = fullfile(review, 'CAT_V34_HUD_EVENT_AUDIT.csv');
writetable(T, out);
fprintf('HUD audit written: %s\n', out);
fprintf('Rows %d, failures %d\n', height(T), sum(~T.pass));

checkFixedCamera();
checkPathColor('C16-45-55-H250');
checkAnimationProbe();

if any(~T.pass)
    bad = T(~T.pass, :);
    disp(bad);
    error('HUD event audit failed.');
end
fprintf('HUD EVENT AUDIT PASS\n');

end

function rows = auditFrame(loaded, id, eventName, frame, time, marker)

R = loaded.R;
P = loaded.P;
meta = loaded.meta;
E = independentFrame(R, time);
Q = CAT_Replay('sample', CAT_Replay('build', R), R, P, time);
fig = figure('Visible', 'off', 'Color', [0.04 0.05 0.08]);
cleanup = onCleanup(@() closeFigure(fig));
panel = uipanel(fig, 'Units', 'normalized', 'Position', [0 0 0.42 1]);
H = CAT_Telemetry(panel);
H.propellantHUD = CAT_PropellantHUD(fig);
CAT_TelemetryApply(H, Q, R, P, meta, time, R.time(end));
drawnow;

titles = findall(H.ax, 'Type', 'text');
baseTitle = any(strcmp(string({titles.String}), 'O/F 5.5 BASE'));
rows = [
    row(id, eventName, frame, time, 'commanded_OF', E.of, Q.OF, 1e-6)
    row(id, eventName, frame, time, 'healthy_ceiling_kN', E.Ffull / 1000, ...
        parseOne(H.engine.String, 'OF CEILING ([0-9.]+) kN'), 0.006)
    row(id, eventName, frame, time, 'fault_limited_available_kN', E.available / 1000, ...
        str2double(H.available.String), 0.006)
    row(id, eventName, frame, time, 'delivered_kN', E.thrust / 1000, ...
        str2double(H.thrust.String), 0.006)
    textRow(id, eventName, frame, time, 'arrow_matches_HUD_delivered_kN', ...
        sprintf('%.2f', E.thrust / 1000), sprintf('%.2f', Q.thrust / 1000), ...
        abs(E.thrust - Q.thrust) < 1)
    row(id, eventName, frame, time, 'throttle_percent_of_available', 100 * E.throttle, ...
        str2double(H.utilization.String), 0.06)
    textRow(id, eventName, frame, time, 'throttle_denominator', ...
        'available thrust', H.throttleText.String, contains(H.throttleText.String, 'of avail'))
    textRow(id, eventName, frame, time, 'saturation', ...
        satWord(E), H.saturation.String, ...
        contains(H.saturation.String, satWord(E)))
    row(id, eventName, frame, time, 'mass_flow_kg_s', E.mdot, ...
        str2double(H.flow.String), 0.006)
    row(id, eventName, frame, time, 'LOX_flow_kg_s', E.mdotLox, ...
        parseOne(H.speciesFlow.String, 'LOX ([0-9.]+)'), 0.0006)
    row(id, eventName, frame, time, 'LH2_flow_kg_s', E.mdotLh2, ...
        parseOne(H.speciesFlow.String, 'LH2 ([0-9.]+)'), 0.0006)
    row(id, eventName, frame, time, 'LOX_mass_kg', E.lox, ...
        parseOne(H.propellantHUD.loxText.String, '([0-9.]+) kg'), 0.51)
    row(id, eventName, frame, time, 'LH2_mass_kg', E.lh2, ...
        parseOne(H.propellantHUD.lh2Text.String, '([0-9.]+) kg'), 0.51)
    textRow(id, eventName, frame, time, 'OF55_baseline_44p50_kN', ...
        '44.50', H.nominal.String, ...
        abs(str2double(H.nominal.String) - 44.50) < 1e-6 && baseTitle)
    textRow(id, eventName, frame, time, 'event_line', marker, H.event.String, ...
        eventLinePass(id, eventName, frame, marker, H.event.String))
    ];
note = H.propellantHUD.note.String;
note = char(strjoin(string(note), ' '));
rows(end + 1, :) = textRow(id, eventName, frame, time, 'commanded_OF_note', ...
    sprintf('Commanded O/F %g', E.of), note, contains(note, sprintf('Commanded O/F %g', E.of))); %#ok<AGROW>

end

function out = row(id, eventName, frame, time, quantity, expected, displayed, tol)

residual = displayed - expected;
out = {string(id), string(eventName), string(frame), time, string(quantity), ...
    sprintf('%.6g', expected), sprintf('%.6g', displayed), ...
    sprintf('%.3g', residual), abs(residual) <= tol};

end

function out = textRow(id, eventName, frame, time, quantity, expected, displayed, pass)

out = {string(id), string(eventName), string(frame), time, string(quantity), ...
    string(expected), string(displayed), "", logical(pass)};

end

function pass = eventLinePass(id, eventName, frame, marker, shown)

shown = char(string(shown));
lossCase = strcmp(id, 'V34BR-LOSS24-SCHED-T3');
if strcmp(frame, 'before')
    if lossCase && strcmp(eventName, 'mixture')
        pass = contains(shown, 'THRUST LOSS 400 m') && ~contains(shown, 'O/F');
    else
        pass = ~contains(shown, marker);
    end
    return
end
pass = contains(shown, marker);
if strcmp(eventName, 'thrust-loss')
    pass = pass && ~contains(shown, 'O/F');
elseif lossCase
    pass = pass && contains(shown, 'THRUST LOSS 400 m');
else
    pass = pass && ~contains(shown, 'THRUST LOSS');
end

end

function word = satWord(E)

if E.saturated
    word = 'THROTTLE SATURATED';
elseif isfield(E, 'raw') && isfinite(E.raw) && abs(E.raw) > 1.001
    word = 'RAW DEMAND > 100% | DELIVERED LIMITED';
else
    word = 'THROTTLE WITHIN LIMITS';
end

end

function value = parseOne(text, pattern)

value = nan;
token = regexp(char(string(text)), pattern, 'tokens', 'once');
if ~isempty(token)
    value = str2double(token{1});
end

end

function [eventTime, marker] = eventInstant(R, kind)

if strcmp(kind, 'thrust-loss')
    eventTime = R.failure.time;
    marker = 'THRUST LOSS 400 m';
    return
end
if isfield(R, 'metrics') && isfield(R.metrics, 'switchTimes_s') && ...
        numel(R.metrics.switchTimes_s) > 1
    eventTime = R.metrics.switchTimes_s(end);
else
    eventTime = R.metrics.switchTime_s;
end
of1 = R.schedule.of1;
of2 = R.schedule.of2;
alt = R.schedule.switchAltitude_m;
marker = sprintf('O/F %g → %g · %g m', of1, of2, alt);

end

function times = frameTimes(R, eventTime)

before = eventTime - 0.05;
after = eventTime + 0.05;
if before < R.time(1)
    before = R.time(1);
end
if after > R.time(end)
    after = R.time(end);
end
if before >= eventTime - 1e-4
    error('No sample is clearly before %.6f s.', eventTime);
end
times = [before, eventTime, after];

end

function E = independentFrame(R, time)

k = find(R.time <= time + 1e-12, 1, 'last');
of = R.OF(k);
sws = [];
if isfield(R, 'metrics') && isfield(R.metrics, 'switchTimes_s')
    sws = R.metrics.switchTimes_s(:).';
elseif isfinite(R.metrics.switchTime_s)
    sws = R.metrics.switchTime_s;
end
sws = sws(isfinite(sws));
for i = 1:numel(sws)
    if sws(i) <= time + 1e-9
        kPost = find(R.time > sws(i) + 1e-12, 1, 'first');
        if ~isempty(kPost)
            of = R.OF(kPost);
        end
    end
end
prop = k;
if abs(R.OF(k) - of) > 1e-6
    hit = find(R.time > R.time(k) + 1e-12 & abs(R.OF - of) < 1e-4, 1, 'first');
    if ~isempty(hit)
        prop = hit;
    end
elseif isfield(R, 'failure') && isfinite(R.failure.time) && ...
        time >= R.failure.time - 1e-9 && R.time(k) <= R.failure.time + 1e-12
    hit = find(R.time > R.failure.time + 1e-12, 1, 'first');
    if ~isempty(hit)
        prop = hit;
    end
end
E.of = of;
E.Ffull = R.Ffull(prop);
if isfield(R, 'availableThrust')
    E.available = R.availableThrust(prop);
else
    E.available = R.Ffull(prop) * R.engineHealth(prop);
end
E.thrust = R.thrust(prop);
E.throttle = R.throttle(prop);
E.saturated = logical(R.saturated(prop));
E.raw = nan;
if isfield(R, 'rawThrottle')
    E.raw = R.rawThrottle(prop);
end
E.mdot = R.massFlow(prop);
E.mdotLox = R.massFlowLOX(prop);
E.mdotLh2 = R.massFlowLH2(prop);
E.lox = interp1(R.time, R.LOX, time, 'linear');
E.lh2 = interp1(R.time, R.LH2, time, 'linear');

end

function checkFixedCamera()

loaded = CAT_ScenarioRegistry('load', 'C16-45-55-H250');
R = loaded.R;
ref = CAT_MissionPaths('build', R, loaded.P, loaded.meta);
trail = struct('x', R.x, 'y', R.y, 'z', R.altitude, ...
    'refX', ref.x, 'refY', ref.y, 'refZ', ref.z);
fig = figure('Visible', 'off');
cleanup = onCleanup(@() closeFigure(fig));
ax = axes(fig);
daspect(ax, [1 1 1]);
CAT_Camera(ax, R.altitude(1), 6, R.x(1), R.y(1), trail, 'default', []);
high = snapshot(ax);
CAT_Camera(ax, R.altitude(end), 6, R.x(end), R.y(end), trail, 'default', []);
low = snapshot(ax);
assert(max(abs(high - low)) < 1e-6, 'Fixed World camera moved while scrubbing.');
assert(high(1) <= 0 && high(2) >= max(R.x), 'Fixed frame misses the pad or the flight.');
assert(high(5) <= 0 && high(6) >= max(R.altitude), 'Fixed frame misses the pad or the descent.');
d = daspect(ax);
assert(max(abs(d - [1 1 1])) < 1e-12, 'Fixed World is not true scale.');
CAT_Camera(ax, 100, 1, 0, 0, trail, 'default', []);
assert(~isappdata(ax, 'catFixedWorld'), 'Fixed World limits leaked into another camera.');
fprintf('Fixed World frame is stable and true scale.\n');

end

function s = snapshot(ax)

s = [xlim(ax), ylim(ax), zlim(ax), campos(ax), camtarget(ax)];

end

function checkPathColor(id)

loaded = CAT_ScenarioRegistry('load', id);
R = loaded.R;
M = CAT_Replay('mixture', R, [], R.time);
colored = CAT_Replay('coloredPath', R.x, R.y, R.altitude, M.of);
sw = R.metrics.switchTime_s;
k = find(R.time >= sw - 1e-9, 1, 'first');
before = find(R.time < sw - 1e-4, 1, 'last');
assert(max(abs(M.of(before) - 4.5)) < 1e-9, 'Replay O/F before the switch is not 4.5.');
assert(max(abs(M.of(k) - 5.5)) < 1e-9, 'Replay O/F at the switch is not 5.5.');
C = squeeze(colored.C(1, :, :));
xs = colored.X(1, :).';
ys = colored.Y(1, :).';
nearBefore = hypot(xs - R.x(before), ys - R.y(before)) < 1e-6;
nearSwitch = hypot(xs - R.x(k), ys - R.y(k)) < 1e-6;
assert(all(max(abs(C(nearBefore, :) - CAT_Replay('ofColor', 4.5)), [], 2) < 1e-9), ...
    'Path color before the switch is not O/F 4.5.');
atSwitch = C(nearSwitch, :);
assert(any(max(abs(atSwitch - CAT_Replay('ofColor', 4.5)), [], 2) < 1e-9) && ...
    any(max(abs(atSwitch - CAT_Replay('ofColor', 5.5)), [], 2) < 1e-9), ...
    'The switch vertex does not keep the incoming color and the new color.');
fprintf('Main-path colors match the descent-profile palette.\n');

end

function checkAnimationProbe()

loaded = CAT_ScenarioRegistry('load', 'C16-45-55-H250');
sw = loaded.R.metrics.switchTime_s;
cfg.cameraMode = 6;
cfg.showTrajectory = true;
cfg.showDescentProfile = true;
cfg.showCameraInset = false;
cfg.probeSeek = sw;
cfg.probeAutoClose_s = 0;
cfg.probeInspect = @inspectProbe;
CAT_Animation(loaded.R, loaded.P, cfg);
fprintf('Animation probe passed at the 250 m switch.\n');

end

function inspectProbe(fig)

note = findall(fig, 'Type', 'uicontrol', 'Style', 'text');
noteText = controlText(note);
noteText = noteText(:);
visible = strcmp({note.Visible}, 'on');
visible = visible(:);
assert(any(visible & contains(noteText, 'FIXED WORLD') & contains(noteText, 'true scale')), ...
    'Fixed World scale note is missing or hidden.');
lines = findall(fig, 'Type', 'line', 'LineStyle', '--');
assert(~isempty(lines), 'Guidance reference is not dashed.');
dots = findall(fig, 'Marker', 'o', 'Visible', 'on');
assert(~isempty(dots), 'Vehicle-position marker is hidden.');
surfs = findall(fig, 'Type', 'surface', 'FaceColor', 'none');
assert(~isempty(surfs), 'Colored trajectory surface is missing.');
texts = findall(fig, 'Type', 'text');
strings = controlText(texts);
assert(any(contains(strings, 'O/F 5.5 BASE')), 'O/F 5.5 baseline label is missing.');
assert(any(contains(strings, 'O/F 4.5 → 5.5 · 250 m')), 'Switch label is missing.');
assert(~any(contains(strings, 'THRUST LOSS')), 'The mixture frame also shows a thrust loss.');
loaded = CAT_ScenarioRegistry('load', 'C16-45-55-H250');
sw = loaded.R.metrics.switchTime_s;
Q = CAT_Replay('sample', CAT_Replay('build', loaded.R), loaded.R, loaded.P, sw);
expectedArrow = sprintf('%.2f kN', Q.thrust / 1000);
expectedHud = sprintf('%.2f', Q.thrust / 1000);
assert(any(strcmp(strings, expectedArrow)), 'Thrust arrow does not show delivered thrust.');
hudValues = string({texts(strcmp({texts.FontName}, 'Consolas')).String});
assert(any(strcmp(hudValues, expectedHud)), 'HUD delivered thrust does not match the arrow.');

end

function text = controlText(controls)

text = strings(numel(controls), 1);
for k = 1:numel(controls)
    value = controls(k).String;
    if iscell(value) || (isstring(value) && numel(value) > 1)
        value = strjoin(string(value(:)), ' ');
    elseif ischar(value)
        value = strjoin(string(cellstr(value)), ' ');
    end
    text(k) = string(value);
end

end

function closeFigure(fig)

if isgraphics(fig)
    close(fig);
end

end
