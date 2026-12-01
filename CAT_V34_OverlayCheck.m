function CAT_V34_OverlayCheck()
% Headless O/F overlay checks, then one PNG and a short MP4 across a switch.

checkConstant('C15-OF4p5', 4.5);
checkConstant('C15-OF5p5', 5.5);
checkSteps('C16-STEPUP', [4.5 5.0 5.5 6.0 6.5]);
checkSteps('C16-STEPDOWN', [6.5 6.0 5.5 5.0 4.5]);
checkBraking();
exportSwitchMedia();
fprintf('OVERLAY CHECK PASS\n');

end

function checkConstant(id, ratio)

loaded = CAT_ScenarioRegistry('load', id);
R = loaded.R;
M = CAT_Replay('mixture', R, [], R.time);
assert(all(abs(M.of - ratio) < 1e-9), '%s is not a constant O/F.', id);
rgb = CAT_Replay('ofColor', M.of);
assert(max(max(abs(rgb - CAT_Replay('ofColor', ratio)))) < 1e-12);
[prof, cleaner] = profileFor(loaded, 'side'); %#ok<ASGLU>
for t = [R.time(1), R.time(round(end/2)), R.time(end), R.time(1)]
    Q = sampleAt(R, loaded.P, t);
    prof.update(R, t, Q);
    assert(abs(Q.OF - ratio) < 1e-9);
    assert(scatterCount(prof.open2) == 0 && scatterCount(prof.fill2) == 0);
    assert(strcmp(prof.ref.LineStyle, '--'));
end
prof.setMode('isometric');
prof.update(R, R.time(end), sampleAt(R, loaded.P, R.time(end)));
assert(strcmp(prof.ref3.LineStyle, '--'));
assert(scatterCount(prof.open3) == 0 && scatterCount(prof.fill3) == 0);
fprintf('%s stays O/F %g.\n', id, ratio);

end

function checkSteps(id, ratios)

loaded = CAT_ScenarioRegistry('load', id);
R = loaded.R;
sw = R.metrics.switchTimes_s(:).';
assert(numel(sw) == 4, '%s does not have four switches.', id);
assert(all(diff(sw) > 0.2), '%s switches are out of order.', id);
alts = [650 550 450 350];
for i = 1:4
    alt = interp1(R.time, R.altitude, sw(i));
    assert(abs(alt - alts(i)) < 0.05, '%s switch %d altitude is %.2f.', id, i, alt);
    before = sampleAt(R, loaded.P, sw(i) - 0.05);
    at = sampleAt(R, loaded.P, sw(i));
    assert(abs(before.OF - ratios(i)) < 1e-6);
    assert(abs(at.OF - ratios(i + 1)) < 1e-6);
end
[side, cleanSide] = profileFor(loaded, 'side'); %#ok<ASGLU>
[iso, cleanIso] = profileFor(loaded, 'isometric'); %#ok<ASGLU>
scrub(side, loaded, sw, false);
scrub(iso, loaded, sw, true);
fprintf('%s shows four switches forward and backward.\n', id);

end

function scrub(prof, loaded, sw, is3d)

R = loaded.R;
P = loaded.P;
if is3d
    openH = prof.open3;
    fillH = prof.fill3;
else
    openH = prof.open2;
    fillH = prof.fill2;
end
times = [sw(1) - 0.2, sw + 0.05, sw(1) - 0.2];
expectFill = [0 1 2 3 4 0];
for k = 1:numel(times)
    t = times(k);
    prof.update(R, t, sampleAt(R, P, t));
    assert(scatterCount(fillH) == expectFill(k), ...
        'Filled markers = %d, expected %d.', scatterCount(fillH), expectFill(k));
    assert(scatterCount(openH) == 4 - expectFill(k));
    colored = CAT_Replay('coloredPath', R.x, R.y, R.altitude, ...
        CAT_Replay('mixture', R, [], R.time).of);
    assert(size(colored.C, 3) == 3);
end

end

function checkBraking()

loaded = CAT_ScenarioRegistry('load', 'V34BR-LOSS24-SCHED-T3');
R = loaded.R;
P = loaded.P;
sw = R.metrics.switchTime_s;
early = sampleAt(R, P, 19.47);
assert(abs(early.OF - 4.5) < 1e-6);
assert(abs(early.altitude - 260.74) < 0.2);
assert(contains(early.eventText, 'THRUST LOSS 400 m'));
assert(~contains(early.eventText, '250 m'));
assert(abs(early.availableThrust / 1000 - 32.99) < 0.02);
assert(abs(early.thrust / 1000 - 32.99) < 0.02);
assert(abs(100 * early.throttle - 100) < 0.2);
at = sampleAt(R, P, sw);
assert(abs(at.OF - 5.5) < 1e-6);
assert(abs(at.availableThrust / 1000 - 33.82) < 0.02);
assert(abs(at.thrust / 1000 - 33.82) < 0.02);
assert(abs(100 * at.throttle - 100) < 0.2);
assert(contains(at.eventText, 'THRUST LOSS 400 m'));
assert(contains(at.eventText, 'O/F 4.5 → 5.5 · 250 m'));
[prof, cleaner] = profileFor(loaded, 'side'); %#ok<ASGLU>
prof.update(R, 19.47, early);
assert(scatterCount(prof.fill2) == 0 && scatterCount(prof.open2) == 1);
prof.update(R, sw, at);
assert(scatterCount(prof.fill2) == 1 && scatterCount(prof.open2) == 0);
M = CAT_Replay('mixture', R, [], R.time);
kBefore = find(R.time < sw - 1e-3, 1, 'last');
kAt = find(R.time >= sw - 1e-9, 1, 'first');
assert(abs(M.of(kBefore) - 4.5) < 1e-9 && abs(M.of(kAt) - 5.5) < 1e-9);
fprintf('Braking replay keeps the 400 m loss distinct from the 250 m switch.\n');

end

function exportSwitchMedia()

root = fileparts(which('CAT_Parameters'));
outDir = fullfile(root, 'Results', 'V34_Cases');
loaded = CAT_ScenarioRegistry('load', 'C16-STEPUP');
sw = loaded.R.metrics.switchTimes_s;
png = fullfile(outDir, 'CAT_V34_OF_OVERLAY_STEPUP.png');
mp4 = fullfile(outDir, 'CAT_V34_OF_OVERLAY_STEPUP.mp4');
if isfile(mp4)
    delete(mp4);
end
cfg.showTrajectory = true;
cfg.profileMode = 'side';
cfg.profileZoom = 'full';
cfg.cameraMode = 3;
cfg.showCameraInset = false;
cfg.showDescentProfile = true;
cfg.probeSeek = sw(2) + 0.15;
cfg.probeScreenshot = png;
cfg.probeClip = [sw(1) - 1, sw(1) + 1];
cfg.probeClipFile = mp4;
cfg.exportFPS = 8;
cfg.exportSpeed = 1;
cfg.probeAutoClose_s = 0;
cfg.probeInspect = @inspectExport;
CAT_Animation(loaded.R, loaded.P, cfg);
assert(isfile(png), 'Overlay PNG was not written.');
assert(isfile(mp4) && dir(mp4).bytes > 1000, 'Overlay MP4 was not written.');
fprintf('Overlay PNG and MP4 written.\n');

end

function inspectExport(fig)

lines = findall(fig, 'Type', 'line', 'LineStyle', '--');
assert(~isempty(lines), 'Dashed guidance reference is missing.');
surfs = findall(fig, 'Type', 'surface', 'FaceColor', 'none');
assert(~isempty(surfs), 'Colored trajectory is missing.');
dots = findall(fig, 'Marker', 'o', 'Visible', 'on');
assert(~isempty(dots), 'Vehicle marker is hidden.');

end

function [prof, cleaner] = profileFor(loaded, mode)

meta = loaded.meta;
if ~isfield(meta, 'model')
    meta.model = 'rigid';
end
ref = CAT_MissionPaths('build', loaded.R, loaded.P, meta);
fig = figure('Visible', 'off', 'Color', [0.02 0.04 0.07]);
panel = uipanel(fig, 'Units', 'normalized', 'Position', [0 0 1 1]);
prof = CAT_DescentProfile(panel, ref, mode);
prof.setFullTrajectory(loaded.R);
prof.setZoom('full');
cleaner = onCleanup(@() closeFigure(fig));

end

function Q = sampleAt(R, P, time)

Q = CAT_Replay('sample', CAT_Replay('build', R), R, P, time);

end

function n = scatterCount(h)

n = nnz(isfinite(h.XData));

end

function closeFigure(fig)

if isgraphics(fig)
    close(fig);
end

end
