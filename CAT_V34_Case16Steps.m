function CAT_V34_Case16Steps()
% Four-step Case 16 schedules beside the saved 500 m jumps.
% Does not rerun CAT_V34_Cases and does not touch paired Monte Carlo files.

root = fileparts(which('CAT_Parameters'));
case16 = fullfile(root, 'Results', 'V34_Cases', 'Case16');
review = fullfile(root, 'CAT_V34_ChatGPT_Review', 'tables');
if ~isfolder(review)
    mkdir(review);
end
watched = existingCampaignFiles(root);
guard = onCleanup(@() assertCampaignUntouched(watched));

fprintf('Checking the two-phase integrator against saved Case 15 and Case 16...\n');
assertReplayMatch('C15-OF5p5');
assertReplayMatch('C16-45-55-H250');

upJump = CAT_ScenarioRegistry('load', 'C16-45-65-H500');
downJump = CAT_ScenarioRegistry('load', 'C16-65-45-H500');
assertJump(upJump, 4.5, 6.5);
assertJump(downJump, 6.5, 4.5);
assertSameSetup(upJump, downJump);

fprintf('Integrating the four-step schedules...\n');
stepUp = simulateSchedule(downJump.P, [4.5 5.0 5.5 6.0 6.5], [650 550 450 350], ...
    'C16-STEPUP', 'Case 16 | O/F 4.5 to 6.5 in four steps at 650/550/450/350 m', ...
    'Healthy four-step mixture increase. Same curved start as the 500 m jumps.');
stepDown = simulateSchedule(downJump.P, [6.5 6.0 5.5 5.0 4.5], [650 550 450 350], ...
    'C16-STEPDOWN', 'Case 16 | O/F 6.5 to 4.5 in four steps at 650/550/450/350 m', ...
    'Healthy four-step mixture decrease. Same curved start as the 500 m jumps.');

runs = {upJump, downJump, stepUp, stepDown};
labels = { ...
    'Direct 4.5 → 6.5 at 500 m', ...
    'Direct 6.5 → 4.5 at 500 m', ...
    'Steps 4.5 → 5.0 → 5.5 → 6.0 → 6.5', ...
    'Steps 6.5 → 6.0 → 5.5 → 5.0 → 4.5'};
T = comparisonTable(runs, labels);
csv = fullfile(root, 'Results', 'V34_Cases', 'CAT_V34_C16_SCHEDULE_COMPARE.csv');
writetable(T, csv);
copyfile(csv, fullfile(review, 'CAT_V34_C16_SCHEDULE_COMPARE.csv'));
writeFigure(runs, labels, root);
disp(T);
fprintf('SCHEDULE COMPARISON PASS\n');

end

function assertReplayMatch(id)

saved = CAT_ScenarioRegistry('load', id);
P = saved.P;
P.v34.phase = 1;
P.v34.switchTime_s = NaN;
if isfield(P.v34, 'switchTimes_s')
    P.v34 = rmfield(P.v34, 'switchTimes_s');
end
if isfield(P.v34, 'scheduleOF')
    P.v34 = rmfield(P.v34, 'scheduleOF');
end
if isfield(P.v34, 'scheduleAlt_m')
    P.v34 = rmfield(P.v34, 'scheduleAlt_m');
end
fresh = CAT_V34_Simulate(P);
A = saved.R;
dFuel = fresh.metrics.fuelUsed - A.metrics.fuelUsed;
dMiss = fresh.metrics.finalMiss - A.metrics.finalMiss;
dVz = fresh.metrics.finalVelocity - A.metrics.finalVelocity;
assert(numel(fresh.time) == numel(A.time), '%s sample count changed.', id);
assert(max(abs(fresh.time - A.time)) < 1e-6, '%s time grid changed.', id);
dOF = max(abs(fresh.OF - A.OF));
dSwitch = fresh.metrics.switchTime_s - A.metrics.switchTime_s;
fprintf('%s residuals: fuel %.3e kg, miss %.3e m, vz %.3e m/s, OF %.3e, switch %.3e s\n', ...
    id, dFuel, dMiss, dVz, dOF, dSwitch);
assert(abs(dFuel) < 1e-4, '%s fuel changed.', id);
assert(abs(dMiss) < 1e-4, '%s miss changed.', id);
assert(abs(dVz) < 1e-5, '%s touchdown speed changed.', id);
assert(dOF < 1e-8, '%s O/F history changed.', id);
if isfinite(A.metrics.switchTime_s)
    assert(abs(dSwitch) < 1e-4, '%s switch time changed.', id);
end

end

function assertJump(loaded, of1, of2)

R = loaded.R;
P = loaded.P;
assert(abs(P.v34.of1 - of1) < 1e-12 && abs(P.v34.of2 - of2) < 1e-12, ...
    '%s ratios do not match.', loaded.meta.id);
assert(abs(P.v34.switchAltitude_m - 500) < 1e-9, '%s is not a 500 m switch.', loaded.meta.id);
assert(~R.failure.occurred, '%s is not a healthy run.', loaded.meta.id);
assert(abs(P.sim.missionX0 - 8) < 1e-9 && abs(P.sim.missionY0 - 4) < 1e-9, ...
    '%s is not the curved start.', loaded.meta.id);
assert(abs(R.altitude(1) - 1000) < 1e-6, '%s does not start at 1000 m.', loaded.meta.id);
assert(abs(R.velocity(1) + 50) < 1e-6, '%s does not start at -50 m/s.', loaded.meta.id);
assert(abs(P.v34.inventoryOF - 5.5) < 1e-12, '%s tanks are not the 5.5 inventory.', loaded.meta.id);

end

function assertSameSetup(A, B)

assert(abs(A.P.v34.LOX0_kg - B.P.v34.LOX0_kg) < 1e-9, 'Jump runs do not share LOX.');
assert(abs(A.P.v34.LH20_kg - B.P.v34.LH20_kg) < 1e-9, 'Jump runs do not share LH2.');
assert(abs(A.P.engine.maxThrust - B.P.engine.maxThrust) < 1e-6, 'Jump runs do not share the rating.');
assert(abs(A.P.engine.maxThrust - 44500) < 1e-6, 'The O/F 5.5 baseline is not 44.50 kN.');

end

function bundle = simulateSchedule(template, ratios, altitudes, id, label, note)

root = fileparts(which('CAT_Parameters'));
file = fullfile(root, 'Results', 'V34_Cases', 'Case16', ['CAT_' id '.mat']);
if isfile(file)
    S = load(file, 'R', 'P', 'meta');
    assert(isfield(S.R.metrics, 'switchTimes_s') && numel(S.R.metrics.switchTimes_s) == 4, ...
        '%s is not a four-step replay.', id);
    assert(~S.R.failure.occurred, '%s is not a healthy replay.', id);
    bundle.R = S.R;
    bundle.P = S.P;
    bundle.meta = S.meta;
    bundle.id = id;
    fprintf('Reusing %s\n', id);
    return
end
P = template;
P.v34.scheduleOF = ratios(:).';
P.v34.scheduleAlt_m = altitudes(:).';
P.v34.of1 = ratios(1);
P.v34.of2 = ratios(end);
P.v34.switchAltitude_m = NaN;
P.v34.switchTime_s = NaN;
P.v34.phase = 1;
if isfield(P, 'rigid')
    P.rigid.failureEnabled = false;
end
R = CAT_V34_Simulate(P);
assert(numel(R.metrics.switchTimes_s) == 4, '%s did not take four steps.', id);
assert(all(abs(diff(R.metrics.switchTimes_s)) > 0.1), '%s steps are not separated.', id);
assert(~R.failure.occurred, '%s armed a fault.', id);
P.v34.switchTime_s = R.metrics.switchTime_s;
P.sim.registryId = id;
meta.id = id;
meta.label = label;
meta.note = note;
meta.solver = 'CAT_V34_Case16Steps';
meta.verified = true;
meta.missionSuccess = R.metrics.missionSuccess;
save(file, 'R', 'P', 'meta', '-v7');
bundle.R = R;
bundle.P = P;
bundle.meta = meta;
bundle.id = id;
fprintf('%s touchdown vz %.4f m/s, fuel %.3f kg, mission %d\n', ...
    id, R.metrics.finalVelocity, R.metrics.fuelUsed, R.metrics.missionSuccess);

end

function T = comparisonTable(runs, labels)

rows = cell(1, numel(runs));
for k = 1:numel(runs)
    R = runs{k}.R.metrics;
    if R.missionSuccess
        result = "PASS";
    else
        result = "FAIL";
    end
    rows{k} = struct( ...
        'id', string(runs{k}.meta.id), ...
        'schedule', string(labels{k}), ...
        'fuelUsed_kg', R.fuelUsed, ...
        'LOXRemaining_kg', R.LOXRemaining, ...
        'LH2Remaining_kg', R.LH2Remaining, ...
        'usableRemaining_kg', R.usableRemaining_kg, ...
        'usableReserve_kg', R.usableRemaining_kg - 360, ...
        'totalRemaining_kg', R.fuelRemaining, ...
        'vz_mps', R.finalVelocity, ...
        'touchdownSpeed_mps', abs(R.finalVelocity), ...
        'mission', result);
end
T = struct2table([rows{:}]);

end

function writeFigure(runs, labels, root)

colors = [0.80 0.30 0.75; 0.20 0.55 0.85; 0.95 0.45 0.12; 0.15 0.55 0.35];
fig = figure('Visible', 'off', 'Color', 'w', 'Units', 'inches', ...
    'Position', [0.5 0.5 13.33 7.5]);
tlo = tiledlayout(fig, 2, 2, 'Padding', 'compact', 'TileSpacing', 'compact');
title(tlo, 'Case 16 healthy mixture schedules', 'Color', [0.1 0.1 0.12]);
ax = nexttile(tlo); hold(ax, 'on'); grid(ax, 'on');
for k = 1:numel(runs)
    plot(ax, runs{k}.R.time, runs{k}.R.OF, 'Color', colors(k, :), 'LineWidth', 1.6);
end
ylabel(ax, 'Commanded O/F');
xlabel(ax, 'Time (s)');
legend(ax, labels, 'Location', 'best');
styleAxis(ax);

ax = nexttile(tlo); hold(ax, 'on'); grid(ax, 'on');
for k = 1:numel(runs)
    plot(ax, runs{k}.R.time, availableKN(runs{k}.R), '--', ...
        'Color', colors(k, :), 'LineWidth', 1.1);
    plot(ax, runs{k}.R.time, runs{k}.R.thrust / 1000, '-', ...
        'Color', colors(k, :), 'LineWidth', 1.5);
end
ylabel(ax, 'Thrust (kN)');
xlabel(ax, 'Time (s)');
text(ax, 0.02, 0.95, 'Dashed = available, solid = delivered', ...
    'Units', 'normalized', 'Color', [0.2 0.2 0.22]);
styleAxis(ax);

ax = nexttile(tlo); hold(ax, 'on'); grid(ax, 'on');
for k = 1:numel(runs)
    plot(ax, runs{k}.R.time, runs{k}.R.throttle, 'Color', colors(k, :), 'LineWidth', 1.4);
end
yline(ax, 1, ':', 'Color', [0.35 0.35 0.38]);
ylabel(ax, 'Throttle fraction of available');
xlabel(ax, 'Time (s)');
ylim(ax, [0 1.05]);
styleAxis(ax);

ax = nexttile(tlo); hold(ax, 'on'); grid(ax, 'on');
for k = 1:numel(runs)
    used = runs{k}.R.fuel(1) - runs{k}.R.fuel;
    plot(ax, runs{k}.R.time, used, 'Color', colors(k, :), 'LineWidth', 1.5);
end
ylabel(ax, 'Cumulative propellant (kg)');
xlabel(ax, 'Time (s)');
styleAxis(ax);

png = fullfile(root, 'Results', 'V34_Cases', 'CAT_V34_C16_SCHEDULE_COMPARE.png');
figFile = fullfile(root, 'Results', 'V34_Cases', 'CAT_V34_C16_SCHEDULE_COMPARE.fig');
exportgraphics(fig, png, 'Resolution', 180);
savefig(fig, figFile);
close(fig);

end

function y = availableKN(R)

if isfield(R, 'availableThrust')
    y = R.availableThrust / 1000;
else
    y = R.Ffull .* R.engineHealth / 1000;
end

end

function styleAxis(ax)

ax.Color = 'w';
ax.XColor = [0.15 0.15 0.18];
ax.YColor = [0.15 0.15 0.18];
ax.GridColor = [0.75 0.75 0.78];
ax.FontSize = 9;

end

function watched = existingCampaignFiles(root)

folders = { ...
    fullfile(root, 'Results', 'V34_Cases', 'Case15'), ...
    fullfile(root, 'Results', 'V34_Cases', 'Case16'), ...
    fullfile(root, 'Results', 'V34_PairedMC'), ...
    fullfile(root, 'Results', 'V34_BrakingPilot')};
files = {};
for i = 1:numel(folders)
    found = dir(fullfile(folders{i}, '**', '*.mat'));
    for k = 1:numel(found)
        files{end + 1} = fullfile(found(k).folder, found(k).name); %#ok<AGROW>
    end
end
files{end + 1} = fullfile(root, 'Results', 'V34_Cases', 'CAT_V34_POLICY_RANK.csv'); %#ok<AGROW>
watched = repmat(struct('file', '', 'hash', ''), 1, numel(files));
for k = 1:numel(files)
    watched(k).file = files{k};
    watched(k).hash = fileHash(files{k});
end

end

function assertCampaignUntouched(watched)

for k = 1:numel(watched)
    assert(isfile(watched(k).file), 'Missing preserved file %s.', watched(k).file);
    assert(strcmp(fileHash(watched(k).file), watched(k).hash), ...
        'Preserved file changed: %s', watched(k).file);
end

end

function hash = fileHash(path)

md = java.security.MessageDigest.getInstance('SHA-256');
fid = fopen(path, 'r');
bytes = fread(fid, Inf, '*uint8');
fclose(fid);
md.update(bytes);
raw = typecast(md.digest(), 'uint8');
hash = lower(reshape(dec2hex(raw)', 1, []));

end
