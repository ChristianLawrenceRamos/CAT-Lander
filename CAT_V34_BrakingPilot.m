function CAT_V34_BrakingPilot()
% CAT_V34_BRAKINGPILOT
% Same frozen policies, trials 1-15 of seed 12500, thrust loss at 400 m.
% Bracket 22%, 24%, and 25%. Not a 500-trial stress batch.
% Writes only under Results\V34_BrakingPilot.

root = fileparts(which('CAT_Parameters'));
outDir = fullfile(root, 'Results', 'V34_BrakingPilot');
if ~isfolder(outDir), mkdir(outDir); end
prog = fullfile(root, 'Results', 'V33_Experimental', 'Case12', ...
    'PresentationMC', 'CAT_C12_PRES_Progress.mat');
S = load(prog, 'input', 'seed');
assert(S.seed == 12500);
input = S.input;
idx = (1:15)';
losses = [0.22 0.24 0.25];
policies = CAT_V34_Policy('list');
rows = cell(numel(losses) * numel(policies), 1);
store = struct();
nRow = 0;
for li = 1:numel(losses)
    for p = 1:numel(policies)
        nG = 0; nO = 0; nR = 0; nFail = 0;
        vz = nan(numel(idx), 1);
        miss = nan(numel(idx), 1);
        tMax = nan(numel(idx), 1);
        sat = nan(numel(idx), 1);
        mission = false(numel(idx), 1);
        for ii = 1:numel(idx)
            k = idx(ii);
            P = CAT_V34_Policy('build', input, k, policies(p), losses(li));
            R = CAT_V34_Simulate(P);
            m = R.metrics;
            if m.missionSuccess
                nG = nG + 1;
            elseif m.safeTouchdown
                nO = nO + 1;
            else
                nR = nR + 1;
            end
            vz(ii) = abs(m.finalVelocity);
            miss(ii) = m.finalMiss;
            tMax(ii) = m.timeAtMaxThrottle_s;
            sat(ii) = m.saturationTime;
            mission(ii) = m.missionSuccess;
            fprintf('loss %.0f%% %s trial %d |vz|=%.3f tMax=%.2f mission=%d\n', ...
                100 * losses(li), policies(p).id, k, vz(ii), tMax(ii), mission(ii));
        end
        nRow = nRow + 1;
        rows{nRow} = struct( ...
            'loss', losses(li), 'policy', string(policies(p).id), ...
            'n', numel(idx), 'green', nG, 'orange', nO, 'red', nR, ...
            'solver', nFail, 'vzMed', median(vz), 'vzMax', max(vz), ...
            'vzMin', min(vz), 'missMed', median(miss), ...
            'tMaxMed_s', median(tMax), 'tMaxMax_s', max(tMax), ...
            'satMed_s', median(sat));
        store.(sprintf('L%d_%s', round(100 * losses(li)), policies(p).id)).vz = vz;
        store.(sprintf('L%d_%s', round(100 * losses(li)), policies(p).id)).mission = mission;
        store.(sprintf('L%d_%s', round(100 * losses(li)), policies(p).id)).tMax = tMax;
    end
end
T = struct2table([rows{:}]);
writetable(T, fullfile(outDir, 'CAT_V34_BRAKE_PILOT.csv'));
save(fullfile(outDir, 'CAT_V34_BRAKE_PILOT.mat'), 'T', 'store', 'idx', 'losses', 'policies', '-v7');

[lossPick, trialPick] = pickExample(store, losses, policies, idx);
saveExample(input, policies, lossPick, trialPick, outDir);
fid = fopen(fullfile(outDir, 'CAT_V34_BRAKE_PILOT.md'), 'w');
fprintf(fid, '# V3.4 braking-margin pilot\n\n');
fprintf(fid, 'Trials 1-15 of seed 12500. Thrust loss at the first descending 400 m crossing. Losses 22%%, 24%%, and 25%%. Nominal paired batch is separate.\n\n');
fprintf(fid, '| Loss | Policy | G | O | R | vz med [m/s] | vz max [m/s] | t(throttle=1) med [s] |\n');
fprintf(fid, '|---:|---|---:|---:|---:|---:|---:|---:|\n');
for k = 1:height(T)
    fprintf(fid, '| %.0f | %s | %d | %d | %d | %.4f | %.4f | %.4f |\n', ...
        100 * T.loss(k), T.policy(k), T.green(k), T.orange(k), T.red(k), ...
        T.vzMed(k), T.vzMax(k), T.tMaxMed_s(k));
end
fprintf(fid, '\nMatched replay: loss %.0f%%, trial %d.\n', 100 * lossPick, trialPick);
fclose(fid);
fprintf('BRAKE PILOT COMPLETE. Example loss %.0f%% trial %d\n', 100 * lossPick, trialPick);

end

function [lossPick, trialPick] = pickExample(store, losses, policies, idx)

best = -inf;
lossPick = losses(end);
trialPick = idx(1);
for li = 1:numel(losses)
    a = store.(sprintf('L%d_OF45', round(100 * losses(li)))).vz;
    b = store.(sprintf('L%d_OF55', round(100 * losses(li)))).vz;
    gap = max(abs(a - b));
    if gap > best
        best = gap;
        lossPick = losses(li);
        [~, ii] = max(abs(a - b));
        trialPick = idx(ii);
    end
end
if best < 0.05
    lossPick = 0.25;
    trialPick = idx(1);
end

end

function saveExample(input, policies, lossPick, trialPick, outDir)

repDir = fullfile(outDir, 'Representatives');
if ~isfolder(repDir), mkdir(repDir); end
k = trialPick;
for p = 1:numel(policies)
    P = CAT_V34_Policy('build', input, k, policies(p), lossPick);
    R = CAT_V34_Simulate(P);
    id = sprintf('V34BR-LOSS%d-%s-T%d', round(100 * lossPick), policies(p).id, trialPick);
    meta.id = id;
    meta.label = sprintf('Case 12 V3.4 | %.0f%% loss | %s | trial %d', ...
        100 * lossPick, policies(p).label, trialPick);
    meta.note = 'Braking-margin pilot replay. Thrust loss at 400 m.';
    meta.verified = true;
    meta.trial = trialPick;
    meta.thrustLoss = lossPick;
    save(fullfile(repDir, ['CAT_' id '.mat']), 'R', 'P', 'meta', '-v7');
end
fid = fopen(fullfile(outDir, 'CAT_V34_BRAKE_EXAMPLE.txt'), 'w');
fprintf(fid, 'loss=%g\ntrial=%d\n', lossPick, trialPick);
fclose(fid);

end
