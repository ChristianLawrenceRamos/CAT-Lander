function CAT_V34_Depletion()
% Matched O/F 5.5 depletion pair. Does not rewrite Cases 15-16 or Monte Carlo.

root = fileparts(which('CAT_Parameters'));
outDir = fullfile(root, 'Results', 'V34_Cases', 'Depletion');
if ~isfolder(outDir)
    mkdir(outDir);
end
watched = existingCampaignFiles(root);
guard = onCleanup(@() assertCampaignUntouched(watched)); %#ok<NASGU>

base = CAT_ScenarioRegistry('load', 'C15-OF5p5');
template = base.P;
[coast, early, tried, altitude0] = findPair(template);
saveRun(coast, 'V34DEP-COAST', ...
    'Zero-Reserve Touchdown | O/F 5.5, thrust ends, coast within 1 m/s', ...
    coastNote(coast, altitude0), outDir);
saveRun(early, 'V34DEP-EARLY', ...
    'Early Depletion | O/F 5.5, cutoff leaves contact faster than 1 m/s', ...
    earlyNote(early, altitude0), outDir);
T = pairTable(coast, early, altitude0, base);
csv = fullfile(outDir, 'CAT_V34_DEPLETION_COMPARE.csv');
writetable(T, csv);
writeFigure(coast, early, outDir);
writeCheck(outDir, coast, early, altitude0, base);
disp(T);
fprintf('DEPLETION PAIR PASS\n');
printTried(tried);

end

function [coast, early, tried, altitude0] = findPair(template)

altitude0 = template.rigid.x0(3);
% A full bracket showed the 1 m/s coast is between about 247 and 249 kg
% at the baseline 1000 m start. 304 kg still lands powered. This pass
% re-integrates that neighborhood with depletion allowed to coast.
masses = [304 248.66 248.44 248.05 247.66 247.05 246.05];
tried = cell(1, numel(masses));
cache = containers.Map('KeyType', 'char', 'ValueType', 'any');
for k = 1:numel(masses)
    tried{k} = evalMass(template, masses(k), altitude0, cache);
end
[coast, early] = choosePair(tried);
if isempty(coast) || isempty(early)
    printTried(tried);
    error(['No matched pair straddles 1 m/s with depletion before contact. ' ...
        'Closest results are listed above.']);
end

end

function [coast, early, tried] = searchAt(template, altitude)

cache = containers.Map('KeyType', 'char', 'ValueType', 'any');
first = evalMass(template, 304, altitude, cache);
tried = {first};
if first.depleted && first.speed > 1
    seeds = [340 380 420 460 500];
else
    seeds = [250 200 160 120 90 60 40];
end
for k = 1:numel(seeds)
    tried{end + 1} = evalMass(template, seeds(k), altitude, cache); %#ok<AGROW>
    if bracketed(tried)
        break
    end
end
masses = cellfun(@(s) s.propKg, tried);
[~, order] = sort(masses);
tried = tried(order);
lo = nan;
hi = nan;
for k = 1:numel(tried)
    s = tried{k};
    if s.depleted && s.speed > 1
        lo = s.propKg;
    elseif s.speed <= 1 && isnan(hi)
        hi = s.propKg;
    end
end
if isfinite(lo) && isfinite(hi) && hi > lo
    for k = 1:7
        mid = 0.5 * (lo + hi);
        s = evalMass(template, mid, altitude, cache);
        tried{end + 1} = s; %#ok<AGROW>
        if s.depleted && s.speed > 1
            lo = mid;
        else
            hi = mid;
        end
        if hi - lo < 0.5
            break
        end
    end
    for extra = [hi, hi - 1, hi - 2, lo, lo + 1]
        if extra > 0
            tried{end + 1} = evalMass(template, extra, altitude, cache); %#ok<AGROW>
        end
    end
end
[coast, early] = choosePair(tried);

end

function ok = bracketed(tried)

fast = false;
slow = false;
for k = 1:numel(tried)
    s = tried{k};
    fast = fast || (s.depleted && s.speed > 1);
    slow = slow || s.speed <= 1;
end
ok = fast && slow;

end

function [coast, early] = choosePair(tried)

coast = [];
early = [];
for k = 1:numel(tried)
    s = tried{k};
    if ~qualifiesCoast(s) || s.speed > 0.95
        continue
    end
    if isempty(coast) || abs(s.speed - 0.85) < abs(coast.speed - 0.85)
        coast = s;
    end
end
if isempty(coast)
    return
end
bestGap = inf;
for k = 1:numel(tried)
    s = tried{k};
    if ~qualifiesEarly(s) || s.propKg >= coast.propKg - 0.25 || s.speed < 1.1
        continue
    end
    gap = coast.propKg - s.propKg;
    if gap < bestGap
        early = s;
        bestGap = gap;
    end
end

end

function ok = qualifiesCoast(s)

ok = s.depleted && s.touchdown && s.speed <= 1 && s.coast_s > 0.01 && ...
    s.maxCoastThrust_N < 1e-3 && s.minLOX_kg >= -1e-8 && s.minLH2_kg >= -1e-8;

end

function ok = qualifiesEarly(s)

ok = s.depleted && s.touchdown && s.speed > 1 && s.coast_s > 0.01 && ...
    s.maxCoastThrust_N < 1e-3 && s.minLOX_kg >= -1e-8 && s.minLH2_kg >= -1e-8;

end

function S = evalMass(template, propKg, altitude, cache)

key = sprintf('%.4f|%.3f', propKg, altitude);
if isKey(cache, key)
    S = cache(key);
    return
end
P = withProp(template, propKg, altitude);
fprintf('Integrating %.3f kg at %.1f m...\n', propKg, P.rigid.x0(3));
R = CAT_V34_Simulate(P);
S = summarize(R, P, propKg);
cache(key) = S; %#ok<NASGU>

end

function P = withProp(template, propKg, altitude)

P = template;
P.v34.phase = 1;
P.v34.of1 = 5.5;
P.v34.of2 = 5.5;
P.v34.switchAltitude_m = NaN;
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
if isfield(P, 'rigid')
    P.rigid.failureEnabled = false;
end
Inv = CAT_V34_EngineTable('inventory', propKg);
P.rigid.x0(13) = P.vehicle.dryMass + propKg;
P.rigid.x0(16) = Inv.LOX_kg;
P.rigid.x0(17) = Inv.LH2_kg;
P.v34.LOX0_kg = Inv.LOX_kg;
P.v34.LH20_kg = Inv.LH2_kg;
P.v34.inventoryOF = 5.5;
if nargin >= 3 && isfinite(altitude)
    P.rigid.x0(3) = altitude;
end

end

function S = summarize(R, P, propKg)

S.propKg = propKg;
S.R = R;
S.P = P;
S.depleted = logical(R.fuelDepleted);
S.touchdown = logical(R.touchdown);
hit = find(R.eventID == 2 | R.eventID == 3 | R.eventID == 4, 1, 'first');
if isempty(hit)
    S.depletionTime_s = nan;
    S.depletionAltitude_m = nan;
else
    S.depletionTime_s = R.eventTime(hit);
    S.depletionAltitude_m = interp1(R.time, R.altitude, S.depletionTime_s, 'linear');
end
S.touchdownTime_s = R.time(end);
S.coast_s = S.touchdownTime_s - S.depletionTime_s;
S.vz_mps = R.metrics.finalVelocity;
S.speed = abs(S.vz_mps);
if S.depleted && isfinite(S.depletionTime_s)
    mask = R.time >= S.depletionTime_s + 1e-4;
    S.maxCoastThrust_N = max([0; R.thrust(mask)]);
else
    S.maxCoastThrust_N = nan;
end
S.LOXEnd_kg = R.LOX(end);
S.LH2End_kg = R.LH2(end);
S.minLOX_kg = min(R.LOX);
S.minLH2_kg = min(R.LH2);
S.miss_m = R.metrics.finalMiss;
S.peakPitch_deg = R.metrics.maxPitchDeg;
S.peakRoll_deg = R.metrics.maxRollDeg;
S.reserveGate = logical(R.metrics.reserveSatisfied);
S.mission = logical(R.metrics.missionSuccess);
S.fuelRemaining_kg = R.metrics.fuelRemaining;
fprintf(['  %.2f kg | depleted %d | cutoff %.2f m | coast %.2f s | ' ...
    'speed %.3f m/s | coast thrust %.3g N | LOX %.4g | LH2 %.4g\n'], ...
    propKg, S.depleted, S.depletionAltitude_m, S.coast_s, S.speed, ...
    S.maxCoastThrust_N, S.LOXEnd_kg, S.LH2End_kg);

end

function saveRun(S, id, label, note, outDir)

R = S.R;
P = S.P;
P.sim.registryId = id;
meta.id = id;
meta.label = label;
meta.note = note;
meta.solver = 'CAT_V34_Depletion';
meta.verified = true;
meta.missionSuccess = R.metrics.missionSuccess;
file = fullfile(outDir, ['CAT_' id '.mat']);
save(file, 'R', 'P', 'meta', '-v7');

end

function T = pairTable(coast, early, altitude0, base)

rows = {resultRow(coast, 'V34DEP-COAST', 'Zero-Reserve Touchdown', altitude0, base)
    resultRow(early, 'V34DEP-EARLY', 'Early Depletion', altitude0, base)};
T = struct2table([rows{:}]);

end

function row = resultRow(S, id, name, altitude0, base)

x0 = S.P.rigid.x0;
zeroTol_kg = 1e-3;
bothEmpty = S.LOXEnd_kg <= zeroTol_kg && S.LH2End_kg <= zeroTol_kg;
row = struct( ...
    'id', string(id), ...
    'name', string(name), ...
    'initialPropellant_kg', S.propKg, ...
    'altitude0_m', altitude0, ...
    'baselineAltitude_m', base.P.rigid.x0(3), ...
    'x0_m', x0(1), 'y0_m', x0(2), 'z0_m', x0(3), ...
    'vx0_mps', x0(4), 'vy0_mps', x0(5), 'vz0_mps', x0(6), ...
    'phi0_rad', x0(7), 'theta0_rad', x0(8), 'psi0_rad', x0(9), ...
    'p0_radps', x0(10), 'q0_radps', x0(11), 'r0_radps', x0(12), ...
    'dryMass_kg', S.P.vehicle.dryMass, ...
    'LOX0_kg', x0(16), 'LH20_kg', x0(17), ...
    'OF', 5.5, ...
    'depletionTime_s', S.depletionTime_s, ...
    'depletionAltitude_m', S.depletionAltitude_m, ...
    'coast_s', S.coast_s, ...
    'touchdownSpeed_mps', S.speed, ...
    'vz_mps', S.vz_mps, ...
    'miss_m', S.miss_m, ...
    'peakPitch_deg', S.peakPitch_deg, ...
    'peakRoll_deg', S.peakRoll_deg, ...
    'pitchGate_deg', 8, 'rollGate_deg', 8, 'speedGate_mps', 1, ...
    'reserveGate_kg', 360, ...
    'reserveSatisfied', S.reserveGate, ...
    'missionSuccess', S.mission, ...
    'LOXRemaining_kg', S.LOXEnd_kg, ...
    'LH2Remaining_kg', S.LH2End_kg, ...
    'zeroPropellantWithin_kg', zeroTol_kg, ...
    'bothTanksEmpty', bothEmpty, ...
    'maxCoastThrust_N', S.maxCoastThrust_N);

end

function writeFigure(coast, early, outDir)

fig = figure('Visible', 'off', 'Color', 'w', 'Units', 'inches', ...
    'Position', [0.5 0.5 13.33 7.5]);
tlo = tiledlayout(fig, 3, 1, 'Padding', 'compact', 'TileSpacing', 'compact');
title(tlo, 'Matched O/F 5.5 depletion', 'Color', [0.1 0.1 0.12]);
runs = {coast, early};
colors = [0.15 0.45 0.75; 0.75 0.25 0.18];
names = {'Zero-reserve coast', 'Early depletion'};
ax = nexttile(tlo); hold(ax, 'on'); grid(ax, 'on');
for k = 1:2
    plot(ax, runs{k}.R.time, runs{k}.R.LOX, '-', 'Color', colors(k, :), 'LineWidth', 1.4);
    plot(ax, runs{k}.R.time, runs{k}.R.LH2, '--', 'Color', colors(k, :), 'LineWidth', 1.2);
    xline(ax, runs{k}.depletionTime_s, ':', 'Color', colors(k, :));
end
ylabel(ax, 'Remaining (kg)');
legend(ax, {'Coast LOX', 'Coast LH2', 'Early LOX', 'Early LH2'}, 'Location', 'northeast');
styleAxis(ax);
ax = nexttile(tlo); hold(ax, 'on'); grid(ax, 'on');
for k = 1:2
    plot(ax, runs{k}.R.time, runs{k}.R.thrust / 1000, 'Color', colors(k, :), 'LineWidth', 1.4);
    xline(ax, runs{k}.depletionTime_s, ':', 'Color', colors(k, :));
end
ylabel(ax, 'Delivered thrust (kN)');
styleAxis(ax);
ax = nexttile(tlo); hold(ax, 'on'); grid(ax, 'on');
for k = 1:2
    plot(ax, runs{k}.R.time, -runs{k}.R.velocity, 'Color', colors(k, :), 'LineWidth', 1.4);
    xline(ax, runs{k}.touchdownTime_s, '--', 'Color', colors(k, :));
end
yline(ax, 1, ':', 'Color', [0.2 0.2 0.2]);
ylabel(ax, 'Downward speed (m/s)');
xlabel(ax, 'Time (s)');
legend(ax, names, 'Location', 'northwest');
styleAxis(ax);
exportgraphics(fig, fullfile(outDir, 'CAT_V34_DEPLETION_COMPARE.png'), 'Resolution', 180);
savefig(fig, fullfile(outDir, 'CAT_V34_DEPLETION_COMPARE.fig'));
close(fig);

end

function styleAxis(ax)

ax.Color = 'w';
ax.XColor = [0.15 0.15 0.18];
ax.YColor = [0.15 0.15 0.18];
ax.GridColor = [0.75 0.75 0.78];
ax.FontSize = 9;

end

function writeCheck(outDir, coast, early, altitude0, base)

file = fullfile(outDir, 'CAT_V34_DEPLETION_CHECK.txt');
fid = fopen(file, 'w');
cleaner = onCleanup(@() fclose(fid)); %#ok<NASGU>
fprintf(fid, 'Baseline replay: C15-OF5p5\n');
fprintf(fid, 'Baseline altitude %.6f m. Pair altitude %.6f m.\n', ...
    base.P.rigid.x0(3), altitude0);
fprintf(fid, 'Both runs use O/F 5.5, the 5.5:1 tank split, and the curved baseline state except propellant mass');
if abs(altitude0 - base.P.rigid.x0(3)) > 1e-6
    fprintf(fid, ' and initial altitude');
end
fprintf(fid, '.\n');
fprintf(fid, 'Zero-propellant tolerance: both tanks <= 1e-3 kg at contact.\n');
fprintf(fid, 'Coast %s: propellant %.6f kg, speed %.6f m/s, reserve %d, mission %d.\n', ...
    'V34DEP-COAST', coast.propKg, coast.speed, coast.reserveGate, coast.mission);
fprintf(fid, 'Early %s: propellant %.6f kg, speed %.6f m/s, reserve %d, mission %d.\n', ...
    'V34DEP-EARLY', early.propKg, early.speed, early.reserveGate, early.mission);
cmd = sprintf(['matlab -batch "cd(''%s''); ' ...
    'c=CAT_ScenarioRegistry(''load'',''V34DEP-COAST''); ' ...
    'e=CAT_ScenarioRegistry(''load'',''V34DEP-EARLY''); ' ...
    'disp([abs(c.R.metrics.finalVelocity) abs(e.R.metrics.finalVelocity)]);"'], ...
    fileparts(which('CAT_Parameters')));
fprintf(fid, 'Check command:\n%s\n', cmd);
fprintf(fid, 'Replay files:\n%s\n%s\n', ...
    fullfile(outDir, 'CAT_V34DEP-COAST.mat'), ...
    fullfile(outDir, 'CAT_V34DEP-EARLY.mat'));

end

function note = coastNote(S, altitude0)

note = sprintf(['Healthy O/F 5.5 curved descent. Initial propellant %.3f kg, ' ...
    'altitude %.3f m. Depletes at %.2f m and coasts %.2f s to %.3f m/s. ' ...
    'Reserve gate uses 360 kg and is separate from touchdown speed.'], ...
    S.propKg, altitude0, S.depletionAltitude_m, S.coast_s, S.speed);

end

function note = earlyNote(S, altitude0)

note = sprintf(['Matched to the zero-reserve coast except initial propellant %.3f kg. ' ...
    'Altitude %.3f m. Depletes at %.2f m and contacts at %.3f m/s.'], ...
    S.propKg, altitude0, S.depletionAltitude_m, S.speed);

end

function printTried(tried)

for k = 1:numel(tried)
    s = tried{k};
    fprintf('tried %.3f kg alt %.1f depleted %d speed %.3f\n', ...
        s.propKg, s.P.rigid.x0(3), s.depleted, s.speed);
end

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
