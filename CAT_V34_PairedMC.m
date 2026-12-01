function CAT_V34_PairedMC()
% CAT_V34_PAIREDMC
% 500 seed-12500 Case 12 starts, three frozen V3.4 policies.
% Does not rewrite Case 12 archives or Case 14.

root = fileparts(which('CAT_Parameters'));
outDir = fullfile(root, 'Results', 'V34_PairedMC');
if ~isfolder(outDir), mkdir(outDir); end
repDir = fullfile(outDir, 'Representatives');
if ~isfolder(repDir), mkdir(repDir); end

before = archiveHashes(root);
writeStruct(fullfile(outDir, 'CAT_V34_ARCHIVE_HASHES_BEFORE.txt'), before);

fprintf('Nominal O/F 5.5 regression against the saved Case 15 file...\n');
regressNominal(root);

[input, csvOk] = loadStarts(root);
assert(csvOk, 'Seed 12500 starting rows do not match the saved trials CSV.');
n = numel(input.v_down_mps);
assert(n == 500, 'Expected 500 saved starts.');

policies = CAT_V34_Policy('list');
progressFile = fullfile(outDir, 'CAT_V34_PAIRED_Progress.mat');
if isfile(progressFile)
    S = load(progressFile);
    result = S.result;
    nDone = S.nDone;
    assert(isequaln(S.policies, policies), 'Frozen policies changed.');
else
    result = emptyAll(n, policies);
    nDone = zeros(1, numel(policies));
    save(progressFile, 'input', 'result', 'nDone', 'policies', '-v7');
end

for p = 1:numel(policies)
    for k = (nDone(p) + 1):n
        t0 = tic;
        try
            P = CAT_V34_Policy('build', input, k, policies(p), 0);
            R = CAT_V34_Simulate(P);
            result = storeTrial(result, p, k, R, '');
        catch ME
            result = storeTrial(result, p, k, [], ME.message);
            warning('CAT_V34_PairedMC:Fail', '%s trial %d: %s', ...
                policies(p).id, k, ME.message);
        end
        nDone(p) = k;
        if mod(k, 10) == 0 || k == n
            save(progressFile, 'input', 'result', 'nDone', 'policies', '-v7');
            fprintf('%s  %d / %d  (%.1f s)\n', policies(p).id, k, n, toc(t0));
        end
    end
end

T = trialsTable(input, result, policies);
writetable(T, fullfile(outDir, 'CAT_V34_PAIRED_Trials.csv'));
summary = summarize(T, policies);
save(fullfile(outDir, 'CAT_V34_PAIRED_Report.mat'), ...
    'summary', 'T', 'input', 'result', 'policies', 'nDone', '-v7');
writeSummary(fullfile(outDir, 'CAT_V34_PAIRED_SUMMARY.md'), summary, policies);

repTrial = chooseHighlight(T);
saveRepresentatives(input, policies, repTrial, repDir);
summary.highlightTrial = repTrial;
save(fullfile(outDir, 'CAT_V34_PAIRED_Report.mat'), ...
    'summary', 'T', 'input', 'result', 'policies', 'nDone', '-v7');

after = archiveHashes(root);
writeStruct(fullfile(outDir, 'CAT_V34_ARCHIVE_HASHES_AFTER.txt'), after);
if ~isequal(before, after)
    error('An archived Case 12 or Case 14 file changed during the paired batch.');
end
fprintf('PAIRED MC COMPLETE\n');
disp(summary.counts);

end

function regressNominal(root)

file = fullfile(root, 'Results', 'V34_Cases', 'Case15', 'CAT_C15-OF5p5.mat');
S = load(file, 'R', 'P');
R = CAT_V34_Simulate(S.P);
dFuel = R.metrics.fuelUsed - S.R.metrics.fuelUsed;
dMiss = R.metrics.finalMiss - S.R.metrics.finalMiss;
dVz = R.metrics.finalVelocity - S.R.metrics.finalVelocity;
fprintf('Regression dFuel=%.3e kg  dMiss=%.3e m  dVz=%.3e m/s\n', dFuel, dMiss, dVz);
if abs(dFuel) > 1e-6 || abs(dMiss) > 1e-6 || abs(dVz) > 1e-8
    error('Nominal V3.4 simulator no longer matches the saved O/F 5.5 run.');
end

end

function [input, ok] = loadStarts(root)

prog = fullfile(root, 'Results', 'V33_Experimental', 'Case12', ...
    'PresentationMC', 'CAT_C12_PRES_Progress.mat');
csvFile = fullfile(root, 'Results', 'V33_Experimental', 'Case12', ...
    'PresentationMC', 'CAT_C12_PRES_Trials.csv');
S = load(prog, 'input', 'seed', 'targetCount');
assert(S.seed == 12500, 'Presentation MC seed is not 12500.');
assert(S.targetCount == 500, 'Presentation MC count is not 500.');
input = S.input;
C = readtable(csvFile);
ok = height(C) == 500 && max(abs(C.v_down_mps - input.v_down_mps(:))) < 1e-9 && ...
    max(abs(C.v_cross_mps - input.v_cross_mps(:))) < 1e-9 && ...
    max(abs(C.pitch0_deg - input.pitch0_deg(:))) < 1e-9 && ...
    max(abs(C.vx0_mps - input.vx0_mps(:))) < 1e-9 && ...
    max(abs(C.vy0_mps - input.vy0_mps(:))) < 1e-9 && ...
    max(abs(C.vz0_mps - input.vz0_mps(:))) < 1e-9 && ...
    all(C.x0_m == 8) && all(C.y0_m == 4) && all(input.altitude_m == 1000);
input.trial = (1:500)';

end

function result = emptyAll(n, policies)

for p = 1:numel(policies)
    result(p).id = policies(p).id; %#ok<AGROW>
    result(p).touchdown = false(n, 1);
    result(p).touchdownSpeed_mps = nan(n, 1);
    result(p).touchdownX_m = nan(n, 1);
    result(p).touchdownY_m = nan(n, 1);
    result(p).finalMiss_m = nan(n, 1);
    result(p).peakPitch_deg = nan(n, 1);
    result(p).peakRoll_deg = nan(n, 1);
    result(p).fuelUsed_kg = nan(n, 1);
    result(p).LOXUsed_kg = nan(n, 1);
    result(p).LH2Used_kg = nan(n, 1);
    result(p).fuelRemaining_kg = nan(n, 1);
    result(p).LOXRemaining_kg = nan(n, 1);
    result(p).LH2Remaining_kg = nan(n, 1);
    result(p).reserveMargin_kg = nan(n, 1);
    result(p).usableRemaining_kg = nan(n, 1);
    result(p).usableReserveMargin_kg = nan(n, 1);
    result(p).stranded_kg = nan(n, 1);
    result(p).depleted = false(n, 1);
    result(p).timeAtMaxThrottle_s = nan(n, 1);
    result(p).massClosure_kg = nan(n, 1);
    result(p).componentBalanceMax_kg = nan(n, 1);
    result(p).missionSuccess = false(n, 1);
    result(p).req_vertical = false(n, 1);
    result(p).req_miss = false(n, 1);
    result(p).req_pitch = false(n, 1);
    result(p).req_roll = false(n, 1);
    result(p).req_reserve = false(n, 1);
    result(p).outcome = strings(n, 1);
    result(p).solverFailed = false(n, 1);
    result(p).solverMessage = repmat({''}, n, 1);
    result(p).switchTime_s = nan(n, 1);
end

end

function result = storeTrial(result, p, k, R, msg)

result(p).solverFailed(k) = ~isempty(msg);
result(p).solverMessage{k} = msg;
if ~isempty(msg)
    result(p).outcome(k) = "SOLVER_FAIL";
    return
end
m = R.metrics;
result(p).touchdown(k) = logical(R.touchdown);
result(p).touchdownSpeed_mps(k) = abs(m.finalVelocity);
result(p).touchdownX_m(k) = m.finalX;
result(p).touchdownY_m(k) = m.finalY;
result(p).finalMiss_m(k) = m.finalMiss;
result(p).peakPitch_deg(k) = m.maxPitchDeg;
result(p).peakRoll_deg(k) = m.maxRollDeg;
result(p).fuelUsed_kg(k) = m.fuelUsed;
result(p).LOXUsed_kg(k) = m.LOXUsed;
result(p).LH2Used_kg(k) = m.LH2Used;
result(p).fuelRemaining_kg(k) = m.fuelRemaining;
result(p).LOXRemaining_kg(k) = m.LOXRemaining;
result(p).LH2Remaining_kg(k) = m.LH2Remaining;
result(p).reserveMargin_kg(k) = m.fuelRemaining - 360;
result(p).usableRemaining_kg(k) = m.usableRemaining_kg;
result(p).usableReserveMargin_kg(k) = m.usableRemaining_kg - 360;
result(p).stranded_kg(k) = m.stranded_kg;
result(p).depleted(k) = logical(R.fuelDepleted) || any(R.componentDepleted);
result(p).timeAtMaxThrottle_s(k) = m.timeAtMaxThrottle_s;
result(p).massClosure_kg(k) = m.massClosure_kg;
result(p).componentBalanceMax_kg(k) = m.componentBalanceMax_kg;
result(p).req_vertical(k) = logical(m.safeTouchdown);
result(p).req_miss(k) = m.finalMiss <= 15;
result(p).req_pitch(k) = m.maxPitchDeg <= 8;
result(p).req_roll(k) = m.maxRollDeg <= 8;
result(p).req_reserve(k) = logical(m.reserveSatisfied);
result(p).missionSuccess(k) = result(p).req_vertical(k) && result(p).req_miss(k) && ...
    result(p).req_pitch(k) && result(p).req_roll(k) && result(p).req_reserve(k);
result(p).switchTime_s(k) = m.switchTime_s;
if result(p).missionSuccess(k)
    result(p).outcome(k) = "GREEN";
elseif result(p).req_vertical(k)
    result(p).outcome(k) = "ORANGE";
else
    result(p).outcome(k) = "RED";
end

end

function T = trialsTable(input, result, policies)

n = numel(input.v_down_mps);
T = table(input.trial, input.v_down_mps(:), input.v_cross_mps(:), ...
    input.pitch0_deg(:), input.x0_m(:), input.y0_m(:), input.altitude_m(:), ...
    input.vx0_mps(:), input.vy0_mps(:), input.vz0_mps(:), ...
    'VariableNames', {'trial', 'v_down_mps', 'v_cross_mps', 'pitch0_deg', ...
    'x0_m', 'y0_m', 'altitude_m', 'vx0_mps', 'vy0_mps', 'vz0_mps'});
for p = 1:numel(policies)
    id = policies(p).id;
    r = result(p);
    T.(id + "_outcome") = r.outcome;
    T.(id + "_mission") = r.missionSuccess;
    T.(id + "_touchdown") = r.touchdown;
    T.(id + "_vz") = r.touchdownSpeed_mps;
    T.(id + "_x") = r.touchdownX_m;
    T.(id + "_y") = r.touchdownY_m;
    T.(id + "_miss") = r.finalMiss_m;
    T.(id + "_peakPitch") = r.peakPitch_deg;
    T.(id + "_peakRoll") = r.peakRoll_deg;
    T.(id + "_fuel") = r.fuelUsed_kg;
    T.(id + "_lox") = r.LOXUsed_kg;
    T.(id + "_lh2") = r.LH2Used_kg;
    T.(id + "_fuelRem") = r.fuelRemaining_kg;
    T.(id + "_loxRem") = r.LOXRemaining_kg;
    T.(id + "_lh2Rem") = r.LH2Remaining_kg;
    T.(id + "_reserveMargin") = r.reserveMargin_kg;
    T.(id + "_usableRem") = r.usableRemaining_kg;
    T.(id + "_usableMargin") = r.usableReserveMargin_kg;
    T.(id + "_stranded") = r.stranded_kg;
    T.(id + "_depleted") = r.depleted;
    T.(id + "_tMax") = r.timeAtMaxThrottle_s;
    T.(id + "_closure") = r.massClosure_kg;
    T.(id + "_balance") = r.componentBalanceMax_kg;
    T.(id + "_solver") = r.solverFailed;
    T.(id + "_vertical") = r.req_vertical;
    T.(id + "_missOK") = r.req_miss;
    T.(id + "_pitchOK") = r.req_pitch;
    T.(id + "_rollOK") = r.req_roll;
    T.(id + "_reserveOK") = r.req_reserve;
end

end

function summary = summarize(T, policies)

summary.n = height(T);
summary.maxBalance_kg = max(max([T.OF55_balance, T.OF45_balance, T.SCHED_balance]));
summary.maxClosure_kg = max(max(abs([T.OF55_closure, T.OF45_closure, T.SCHED_closure])));
rows = cell(numel(policies), 1);
for p = 1:numel(policies)
    id = policies(p).id;
    out = T.(id + "_outcome");
    rows{p} = struct( ...
        'id', string(id), ...
        'green', sum(out == "GREEN"), ...
        'orange', sum(out == "ORANGE"), ...
        'red', sum(out == "RED"), ...
        'solver', sum(T.(id + "_solver")), ...
        'noContact', sum(~T.(id + "_touchdown") & ~T.(id + "_solver")), ...
        'depleted', sum(T.(id + "_depleted")), ...
        'pass', sum(T.(id + "_mission")));
end
summary.counts = struct2table([rows{:}]);
summary.OF45_vs_OF55 = transitions(T.OF55_mission, T.OF45_mission, T.OF55_fuel, T.OF45_fuel);
summary.SCHED_vs_OF55 = transitions(T.OF55_mission, T.SCHED_mission, T.OF55_fuel, T.SCHED_fuel);
summary.SCHED_vs_OF45 = transitions(T.OF45_mission, T.SCHED_mission, T.OF45_fuel, T.SCHED_fuel);

end

function s = transitions(passRef, passNew, fuelRef, fuelNew)

s.passToFail = sum(passRef & ~passNew);
s.failToPass = sum(~passRef & passNew);
s.bothPass = sum(passRef & passNew);
d = fuelRef - fuelNew;
both = passRef & passNew & isfinite(d);
s.nSavings = sum(both);
d = d(both);
if isempty(d)
    s.median_kg = NaN; s.mean_kg = NaN; s.std_kg = NaN;
    s.iqr_kg = NaN; s.min_kg = NaN; s.max_kg = NaN;
else
    s.median_kg = median(d);
    s.mean_kg = mean(d);
    s.std_kg = std(d);
    s.iqr_kg = iqr(d);
    s.min_kg = min(d);
    s.max_kg = max(d);
end

end

function writeSummary(path, summary, policies)

fid = fopen(path, 'w');
fprintf(fid, '# V3.4 paired Monte Carlo\n\n');
fprintf(fid, 'Seed 12500, 500 matched starts, propulsion healthy.\n\n');
fprintf(fid, 'Usable remaining propellant is the mass that can still be burned at the final active O/F before either tank empties: min(m_LOX*(1+r)/r, m_LH2*(1+r)). Usable margin is that quantity minus 360 kg. The mission reserve gate remains total remaining propellant >= 360 kg.\n\n');
fprintf(fid, 'Max component balance %.3e kg. Max flow-closure residual %.3e kg.\n\n', ...
    summary.maxBalance_kg, summary.maxClosure_kg);
fprintf(fid, '| Policy | Pass | Green | Orange | Red | Solver | No contact | Depleted |\n');
fprintf(fid, '|---|---:|---:|---:|---:|---:|---:|---:|\n');
for p = 1:numel(policies)
    fprintf(fid, '| %s | %d | %d | %d | %d | %d | %d | %d |\n', ...
        policies(p).label, summary.counts.pass(p), summary.counts.green(p), ...
        summary.counts.orange(p), summary.counts.red(p), summary.counts.solver(p), ...
        summary.counts.noContact(p), summary.counts.depleted(p));
end
writePair(fid, 'Constant 4.5 versus constant 5.5', summary.OF45_vs_OF55);
writePair(fid, '4.5 then 5.5 versus constant 5.5', summary.SCHED_vs_OF55);
writePair(fid, '4.5 then 5.5 versus constant 4.5', summary.SCHED_vs_OF45);
fclose(fid);

end

function writePair(fid, title, s)

fprintf(fid, '\n## %s\n\n', title);
fprintf(fid, 'Pass-to-fail %d. Fail-to-pass %d. Both pass %d.\n\n', ...
    s.passToFail, s.failToPass, s.bothPass);
fprintf(fid, 'Propellant savings (reference minus candidate) on both-pass trials: n=%d, median %.6f kg, mean %.6f kg, std %.6f kg, IQR %.6f kg, range %.6f to %.6f kg.\n', ...
    s.nSavings, s.median_kg, s.mean_kg, s.std_kg, s.iqr_kg, s.min_kg, s.max_kg);

end

function trial = chooseHighlight(T)

d = T.OF55_fuel - T.OF45_fuel;
both = T.OF55_mission & T.OF45_mission & isfinite(d);
if any(~(T.OF55_mission == T.OF45_mission) | ~(T.OF55_mission == T.SCHED_mission))
    disagree = find(~(T.OF55_mission == T.OF45_mission) | ~(T.OF55_mission == T.SCHED_mission), 1, 'first');
    trial = T.trial(disagree);
elseif any(both)
    target = median(d(both));
    idx = find(both);
    [~, pick] = min(abs(d(idx) - target));
    trial = T.trial(idx(pick));
else
    trial = T.trial(1);
end

end

function saveRepresentatives(input, policies, trial, repDir)

k = find(input.trial == trial, 1);
for p = 1:numel(policies)
    P = CAT_V34_Policy('build', input, k, policies(p), 0);
    R = CAT_V34_Simulate(P);
    id = sprintf('V34MC-%s-T%d', policies(p).id, trial);
    meta.id = id;
    meta.label = sprintf('Case 12 V3.4 | %s | trial %d', policies(p).label, trial);
    meta.note = 'Paired Monte Carlo highlight. Same seed-12500 start on every policy.';
    meta.verified = true;
    meta.trial = trial;
    file = fullfile(repDir, ['CAT_' id '.mat']);
    save(file, 'R', 'P', 'meta', '-v7');
end

end

function H = archiveHashes(root)

rels = { ...
    fullfile('Results', 'V33_Experimental', 'Case14', 'CAT_C14-TRACK.mat')
    fullfile('Results', 'V33_Experimental', 'Case14', 'CAT_C14-EARLY.mat')
    fullfile('Results', 'V33_Experimental', 'Case14', 'CAT_C14-LATE.mat')
    fullfile('Results', 'V33_Experimental', 'Case14', 'CAT_C14_RecoverySweep.csv')
    fullfile('Results', 'V33_Experimental', 'Case12', 'PresentationMC', 'CAT_C12_PRES_Progress.mat')
    fullfile('Results', 'V33_Experimental', 'Case12', 'PresentationMC', 'CAT_C12_PRES_Trials.csv')
    fullfile('Results', 'V33_Experimental', 'Case12', 'PresentationMC', 'ThrustLoss', 'CAT_C12_STRESS_Progress.mat')
    };
H = struct();
for k = 1:numel(rels)
    H.(matlab.lang.makeValidName(rels{k})) = hashFile(fullfile(root, rels{k}));
end

end

function hex = hashFile(path)

md = java.security.MessageDigest.getInstance('SHA-256');
fid = fopen(path, 'rb');
bytes = fread(fid, inf, 'uint8=>uint8');
fclose(fid);
md.update(bytes);
hex = lower(reshape(dec2hex(typecast(md.digest, 'uint8')).', 1, []));

end

function writeStruct(path, S)

fid = fopen(path, 'w');
f = fieldnames(S);
for k = 1:numel(f)
    fprintf(fid, '%s=%s\n', f{k}, S.(f{k}));
end
fclose(fid);

end
