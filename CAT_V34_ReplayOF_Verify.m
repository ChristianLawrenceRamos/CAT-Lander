function CAT_V34_ReplayOF_Verify()
% Read-only check of the replay mixture display.
% Does not integrate and does not write saved results.

root = fileparts(which('CAT_Parameters'));
c45 = CAT_ScenarioRegistry('load', 'C15-OF4p5');
c55 = CAT_ScenarioRegistry('load', 'C15-OF5p5');
c16 = CAT_ScenarioRegistry('load', 'C16-45-55-H250');
mc = CAT_ScenarioRegistry('load', 'V34MC-SCHED-T466');

assertConstant(c45, 4.5, 'C15-OF4p5');
assertConstant(c55, 5.5, 'C15-OF5p5');
assertSwitch(c16, 'C16-45-55-H250');
assertSwitch(mc, 'V34MC-SCHED-T466');
assertCaseSwitch(c16, c45, c55, mc);
assertIntermediate();
assertLegacy();
assertPathMatchesHud(c16);
assertPathMatchesHud(c45);
fprintf('REPLAY OF DISPLAY PASS\n');

end

function assertConstant(loaded, ratio, name)

R = loaded.R;
P = loaded.P;
times = [R.time(1), R.time(round(end/2)), R.time(end)];
scrub = [times, fliplr(times)];
for t = scrub
    Q = sampleAt(R, P, t);
    assert(Q.hasOF && abs(Q.OF - ratio) < 1e-9, '%s OF at %.6f', name, t);
    assert(Q.hasSpecies, '%s missing tanks', name);
    assert(~Q.splitEstimated, '%s tanks labeled estimated', name);
    note = CAT_Replay('propellantNote', Q, 2400);
    cam = CAT_Replay('camPropellant', Q);
    assert(contains(note, sprintf('Commanded O/F %g', ratio)), note);
    assert(contains(cam, sprintf('Commanded O/F %g', ratio)), cam);
    assert(~contains(note, 'estimated') && ~contains(cam, 'est.'), cam);
    assert(strlength(string(Q.switchLabel)) == 0, '%s has a switch label', name);
end
k = round(numel(R.time)/2);
Q = sampleAt(R, P, R.time(k));
assert(abs(Q.LOX - R.LOX(k)) < 1e-6, '%s LOX not the saved history', name);
assert(abs(Q.LH2 - R.LH2(k)) < 1e-6, '%s LH2 not the saved history', name);
if abs(ratio - 5.5) > 1e-6
    legacy = Q.fuel * 5.5 / 6.5;
    assert(abs(Q.LOX - legacy) > 0.5, '%s tanks still use the 5.5 estimate', name);
end

end

function assertSwitch(loaded, name)

R = loaded.R;
P = loaded.P;
sw = R.metrics.switchTime_s;
assert(abs(sw - R.eventTime(R.eventID == 5)) < 1e-9, '%s event', name);
seq = [sw - 0.05, sw - 1e-4, sw, sw + 1e-4, sw + 0.05, sw, sw - 0.05];
expect = [4.5 4.5 5.5 5.5 5.5 5.5 4.5];
for i = 1:numel(seq)
    Q = sampleAt(R, P, seq(i));
    assert(abs(Q.OF - expect(i)) < 1e-9, '%s t=%.8f OF=%.4f', name, seq(i), Q.OF);
    assert(strcmp(Q.switchLabel, 'O/F 4.5 → 5.5 · 250 m'), Q.switchLabel);
    assert(abs(Q.switchTime - sw) < 1e-9, '%s switch time', name);
end

end

function assertCaseSwitch(c16, c45, c55, mc)

sw = c16.R.metrics.switchTime_s;
Q = sampleAt(c16.R, c16.P, sw);
assert(abs(Q.OF - 5.5) < 1e-9);
Q = sampleAt(c45.R, c45.P, sw);
assert(abs(Q.OF - 4.5) < 1e-9);
Q = sampleAt(c55.R, c55.P, min(sw, c55.R.time(end)));
assert(abs(Q.OF - 5.5) < 1e-9);
Q = sampleAt(c16.R, c16.P, sw - 0.05);
assert(abs(Q.OF - 4.5) < 1e-9);
assert(abs(mc.R.metrics.switchTime_s - c16.R.metrics.switchTime_s) > 1e-3);
Q = sampleAt(mc.R, mc.P, mc.R.metrics.switchTime_s);
assert(abs(Q.OF - 5.5) < 1e-9);
assert(strcmp(Q.switchLabel, 'O/F 4.5 → 5.5 · 250 m'));
Q = sampleAt(mc.R, mc.P, mc.R.metrics.switchTime_s - 0.05);
assert(abs(Q.OF - 4.5) < 1e-9);

end

function assertIntermediate()

R = bareReplay((0:4)');
R.OF = 5.25 * ones(5, 1);
R.fuel = 2000 * ones(5, 1);
R.altitude = (1000:-100:600)';
Q = sampleAt(R, struct(), 2);
assert(abs(Q.OF - 5.25) < 1e-12);
rgb = CAT_Replay('ofColor', 5.25);
ends = CAT_Replay('ofColor', [5.0; 5.5]);
assert(norm(rgb - 0.5 * (ends(1, :) + ends(2, :))) < 1e-12);
note = CAT_Replay('propellantNote', Q, 2400);
assert(contains(note, 'Commanded O/F 5.25'), note);
assert(contains(note, 'Tank split estimated'), note);

end

function assertLegacy()

R = bareReplay((0:4)');
R.fuel = 2400 - 20 * R.time;
R.altitude = 1000 - 50 * R.time;
Q = sampleAt(R, struct(), 2);
assert(~Q.hasOF && Q.splitEstimated);
note = CAT_Replay('propellantNote', Q, 2400);
cam = CAT_Replay('camPropellant', Q);
assert(contains(note, 'Commanded O/F —'), note);
assert(contains(note, 'Tank split estimated at O/F 5.5'), note);
assert(contains(cam, 'split est. O/F 5.5'), cam);
assert(~contains(note, 'Commanded O/F 5.5'), note);

end

function assertPathMatchesHud(loaded)

R = loaded.R;
P = loaded.P;
meta = loaded.meta;
if ~isfield(meta, 'model'), meta.model = 'rigid'; end
ref = CAT_MissionPaths('build', R, P, meta);
fig = figure('Visible', 'off', 'Color', 'w');
cleaner = onCleanup(@() close(fig)); %#ok<NASGU>
panel = uipanel(fig, 'Units', 'normalized', 'Position', [0 0 1 1]);
prof = CAT_DescentProfile(panel, ref, 'side');
prof.setFullTrajectory(R);
hudFig = figure('Visible', 'off');
hudClean = onCleanup(@() close(hudFig)); %#ok<NASGU>
hud = CAT_PropellantHUD(hudFig);
times = [R.time(1), R.time(round(end/3))];
if isfield(R, 'metrics') && isfield(R.metrics, 'switchTime_s') && isfinite(R.metrics.switchTime_s)
    sw = R.metrics.switchTime_s;
    times = [sw - 0.05, sw, sw + 0.05, sw - 0.05];
end
for t = times
    A = CAT_Replay('build', R);
    Q = CAT_Replay('sample', A, R, P, t);
    hud.update(Q, P, R.fuel(1), Q.fuel / 2400, Q.fuel / R.fuel(1), 2400);
    note = hud.note.String;
    assert(contains(string(note), sprintf('Commanded O/F %g', Q.OF)));
    prof.update(R, t, Q);
    trail = CAT_MissionPaths('actual', R, t);
    M = CAT_Replay('mixture', R, P, R.time(1:trail.k));
    assert(abs(M.of(end) - Q.OF) < 1e-9);
    C = prof.ofPath.CData;
    rgb = squeeze(C(1, end, :)).';
    expect = CAT_Replay('ofColor', Q.OF);
    assert(norm(rgb - expect) < 1e-9);
    assert(norm(prof.dot.MarkerFaceColor - expect) < 1e-9);
    assert(any(isfinite(prof.ref.XData)), 'reference line missing');
    if isfinite(Q.switchTime) && t + 1e-9 < Q.switchTime
        assert(strcmp(prof.markText.Visible, 'off'));
        assert(scatterCount(prof.open2) >= 1 && scatterCount(prof.fill2) == 0);
    elseif isfinite(Q.switchTime)
        assert(strcmp(prof.markText.Visible, 'on'));
        assert(strcmp(prof.markText.String, Q.switchLabel));
        assert(scatterCount(prof.fill2) >= 1 && scatterCount(prof.open2) == 0);
    end
    assert(strcmp(prof.ref.LineStyle, '--'));
end
prof.setMode('isometric');
prof.setFullTrajectory(R);
Q = CAT_Replay('sample', CAT_Replay('build', R), R, P, times(end));
prof.update(R, times(end), Q);
C = prof.ofPath3.CData;
rgb = squeeze(C(1, end, :)).';
assert(norm(rgb - CAT_Replay('ofColor', Q.OF)) < 1e-9);
assert(any(isfinite(prof.ref3.XData)));

end

function n = scatterCount(h)

n = nnz(isfinite(h.XData));

end

function R = bareReplay(time)

R.time = time(:);
n = numel(R.time);
R.altitude = zeros(n, 1);
R.velocity = zeros(n, 1);
R.mass = zeros(n, 1);
R.fuel = zeros(n, 1);

end

function Q = sampleAt(R, P, time)

if ~isfield(P, 'engine')
    P.engine.maxThrust = 1;
    P.engine.nominalHealth = 1;
end
Q = CAT_Replay('sample', CAT_Replay('build', R), R, P, time);

end
