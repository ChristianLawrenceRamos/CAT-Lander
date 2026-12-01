function CAT_V34_Cases()
% CAT_V34_CASES
% Deterministic Case 15 and Case 16. Does not write Case 14 archives
% and does not start the 500-trial batch.

root = fileparts(which('CAT_Parameters'));
out = fullfile(root, 'Results', 'V34_Cases');
review = fullfile(root, 'CAT_V34_ChatGPT_Review', 'tables');
if ~isfolder(out), mkdir(out); end
if ~isfolder(fullfile(out, 'Case15')), mkdir(fullfile(out, 'Case15')); end
if ~isfolder(fullfile(out, 'Case16')), mkdir(fullfile(out, 'Case16')); end
if ~isfolder(review), mkdir(review); end

c14before = case14Hashes(root);
T = CAT_V34_EngineTable('table');
writeFreeze(fullfile(out, 'CAT_V34_ENGINE_FREEZE.csv'), T);
copyfile(fullfile(out, 'CAT_V34_ENGINE_FREEZE.csv'), ...
    fullfile(review, 'CAT_V34_ENGINE_FREEZE.csv'));

closure = depletionAudit(T);
writetable(closure, fullfile(out, 'CAT_V34_MASS_CLOSURE.csv'));
writetable(closure, fullfile(review, 'CAT_V34_MASS_CLOSURE.csv'));
if any(~closure.Pass)
    error('Component depletion audit failed.');
end

baseFile = fullfile(root, 'Results', 'V34_Audit', 'CAT_V34_C12_PRES_BASELINE.mat');
Sbase = load(baseFile, 'Rbase', 'Pbase');
Pmatlab = matlabBaseline();
fprintf('Re-integrating archived MATLAB baseline...\n');
Rmatlab = CAT_RigidSimulateV31(Pmatlab);
baseMatch = endpointDiff(Sbase.Rbase, Rmatlab);
writeStruct(fullfile(out, 'CAT_V34_BASELINE_RERUN.txt'), baseMatch);
if abs(baseMatch.dMiss) > 1e-4 || abs(baseMatch.dFuel) > 1e-4
    error('Fresh MATLAB baseline does not match the re-integrated audit file.');
end

ofs = [4.5 5.0 5.5 6.0 6.5];
runs = cell(1, numel(ofs));
for k = 1:numel(ofs)
    fprintf('Case 15 O/F %.1f (%d/%d)\n', ofs(k), k, numel(ofs));
    P = missionP(ofs(k), ofs(k), NaN);
    R = CAT_V34_Simulate(P);
    runs{k} = saveRun(fullfile(out, 'Case15'), P, R, ...
        sprintf('C15-OF%s', tagOf(ofs(k))), ...
        sprintf('Case 15 | Constant O/F %s', numstr(ofs(k))), ...
        'Constant mixture. Case 15.');
end

fprintf('Comparing scaled CEA O/F 5.5 with the re-integrated Case 12 baseline...\n');
k55 = find(abs(ofs - 5.5) < 1e-12, 1);
cmp = compareToBaseline(Sbase.Rbase, runs{k55}.R, T);
writetable(cmp, fullfile(out, 'CAT_V34_CEA55_VS_BASELINE.csv'));
writetable(cmp, fullfile(review, 'CAT_V34_CEA55_VS_BASELINE.csv'));

holds = cell(1, numel(ofs));
holdRows = {};
for k = 1:numel(ofs)
    fprintf('Case 16 hold O/F %.1f (%d/%d)\n', ofs(k), k, numel(ofs));
    P = missionP(ofs(k), ofs(k), 500);
    R = CAT_V34_Simulate(P);
    holds{k} = saveRun(fullfile(out, 'Case16'), P, R, ...
        sprintf('C16-HOLD-%s', tagOf(ofs(k))), ...
        sprintf('Case 16 | Constant O/F %s, inert 500 m switch', numstr(ofs(k))), ...
        'Validation: both phases use the same ratio.');
    holdRows(end + 1, :) = holdCheck(runs{k}, holds{k}); %#ok<AGROW>
end
holdTable = cell2table(holdRows, 'VariableNames', { ...
    'id', 'dMiss_m', 'dVz_mps', 'dFuel_kg', 'dLOX_kg', 'dLH2_kg', ...
    'dPeakPitch_deg', 'dPeakRoll_deg', 'dPath_m', 'flagsMatch', 'Pass'});
writetable(holdTable, fullfile(out, 'CAT_V34_C16_HOLD_MATCH.csv'));
writetable(holdTable, fullfile(review, 'CAT_V34_C16_HOLD_MATCH.csv'));
if any(~holdTable.Pass)
    error('A constant Case 16 schedule missed the Case 15 tolerance.');
end

phases = {
    4.5, 6.5, 500, 'C16-45-65-H500', 'Case 16 | O/F 4.5 then 6.5 at 500 m'
    6.5, 4.5, 500, 'C16-65-45-H500', 'Case 16 | O/F 6.5 then 4.5 at 500 m'
    5.0, 6.0, 500, 'C16-50-60-H500', 'Case 16 | O/F 5.0 then 6.0 at 500 m'
    6.0, 5.0, 500, 'C16-60-50-H500', 'Case 16 | O/F 6.0 then 5.0 at 500 m'
    4.5, 5.5, 250, 'C16-45-55-H250', 'Case 16 | O/F 4.5 then 5.5 at 250 m'
    5.75, 4.75, 500, 'C16-575-475-H500', 'Case 16 | O/F 5.75 then 4.75 at 500 m'
    };
two = cell(1, size(phases, 1));
for k = 1:size(phases, 1)
    fprintf('Case 16 %s\n', phases{k, 4});
    P = missionP(phases{k, 1}, phases{k, 2}, phases{k, 3});
    R = CAT_V34_Simulate(P);
    two{k} = saveRun(fullfile(out, 'Case16'), P, R, phases{k, 4}, phases{k, 5}, ...
        'Two-phase mixture. Switch is the first descending altitude crossing.');
end

ranked = rankRuns([runs, two]);
writetable(ranked, fullfile(out, 'CAT_V34_POLICY_RANK.csv'));
writetable(ranked, fullfile(review, 'CAT_V34_POLICY_RANK.csv'));
fprintf('Max |mass closure| %.3e kg, max |component balance| %.3e kg\n', ...
    max(abs(ranked.massClosure_kg)), max(abs(ranked.componentBalanceMax_kg)));
if any(abs(ranked.massClosure_kg) > 1e-3) || ...
        any(abs(ranked.loxClosure_kg) > 1e-3) || ...
        any(abs(ranked.lh2Closure_kg) > 1e-3) || ...
        any(ranked.componentBalanceMax_kg > 1e-4)
    error('Flight component mass closure missed its tolerance.');
end

c14after = case14Hashes(root);
if ~isequal(c14before, c14after)
    error('Case 14 archive hashes changed.');
end
writeStruct(fullfile(out, 'CAT_V34_CASE14_HASHES.txt'), c14after);
fprintf('V34 CASES complete. Passing policies: %d of %d\n', ...
    sum(ranked.missionSuccess), height(ranked));
disp(ranked(:, {'rank', 'id', 'fuelUsed_kg', 'reserveMargin_kg', ...
    'vzMargin_mps', 'missMargin_m', 'pitchMargin_deg', 'rollMargin_deg', ...
    'missionSuccess'}));

end

function P = matlabBaseline()

P = CAT_RigidConfigure(CAT_Parameters());
P.failure.enabled = false;
P.engine.nominalHealth = 1;
P.rigid.failureEnabled = false;
P.rigid.gimbalLimit = 8 * pi / 180;
P.rigid.x0(1) = 8;
P.rigid.x0(2) = 4;
P.rigid.x0(3) = 1000;
P.rigid.x0(6) = -50;
P.rigid.x0(13) = P.vehicle.wetMass;
P.sim.dynamicsModel = 'rigid';
P.sim.missionX0 = 8;
P.sim.missionY0 = 4;
P.case14.brakeFirst = false;

end

function P = missionP(of1, of2, switchAlt)

P = matlabBaseline();
prop = P.vehicle.wetMass - P.vehicle.dryMass;
Inv = CAT_V34_EngineTable('inventory', prop);
P.rigid.x0(16) = Inv.LOX_kg;
P.rigid.x0(17) = Inv.LH2_kg;
P.sim.dynamicsModel = 'rigid-v34';
P.v34.active = true;
P.v34.of1 = of1;
P.v34.of2 = of2;
P.v34.switchAltitude_m = switchAlt;
P.v34.anchorThrust_N = 44500;
P.v34.inventoryOF = 5.5;
P.v34.LOX0_kg = Inv.LOX_kg;
P.v34.LH20_kg = Inv.LH2_kg;

end

function bundle = saveRun(folder, P, R, id, label, note)

P.v34.switchTime_s = R.metrics.switchTime_s;
P.sim.registryId = id;
meta.id = id;
meta.label = label;
meta.note = note;
meta.solver = 'CAT_V34_Cases';
meta.verified = true;
meta.missionSuccess = R.metrics.missionSuccess;
file = fullfile(folder, ['CAT_' id '.mat']);
save(file, 'R', 'P', 'meta', '-v7');
bundle.id = id;
bundle.label = label;
bundle.file = file;
bundle.R = R;
bundle.P = P;
bundle.meta = meta;

end

function T = depletionAudit(engine)

Inv = CAT_V34_EngineTable('inventory', 2400);
ofs = [engine.OF, 5.75];
rows = cell(numel(ofs), 1);
for k = 1:numel(ofs)
    spec.OF = ofs(k);
    spec.LOX_kg = Inv.LOX_kg;
    spec.LH2_kg = Inv.LH2_kg;
    D = CAT_V34_EngineTable('deplete', spec);
    num = numericalDepletion(D, Inv);
    residual = num.used_kg - D.used_kg;
    strandedResidual = num.stranded_kg - D.stranded_kg;
    sumResidual = (D.used_kg + D.stranded_kg) - Inv.propellant_kg;
    limiterEmpty = min(abs(D.residualLOX_kg), abs(D.residualLH2_kg)) < 1e-6;
    expectBoth = abs(ofs(k) - 5.5) < 1e-12;
    pass = abs(residual) < 1e-6 && abs(strandedResidual) < 1e-6 && ...
        abs(sumResidual) < 1e-9 && limiterEmpty;
    if expectBoth
        pass = pass && abs(D.tLOX_s - D.tLH2_s) < 1e-6 && ...
            D.stranded_kg < 1e-6 && strcmp(D.limiter, 'both');
    end
    rows{k} = struct( ...
        'OF', ofs(k), ...
        'limiter', string(D.limiter), ...
        'tEnd_s', D.tEnd_s, ...
        'used_kg', D.used_kg, ...
        'stranded_kg', D.stranded_kg, ...
        'residualLOX_kg', D.residualLOX_kg, ...
        'residualLH2_kg', D.residualLH2_kg, ...
        'numericUsedResidual_kg', residual, ...
        'massSumResidual_kg', sumResidual, ...
        'Pass', pass);
end
T = struct2table([rows{:}]);

end

function N = numericalDepletion(D, Inv)

of = D.OF;
mdotLox = D.mdotFull_kgps * of / (1 + of);
mdotLh2 = D.mdotFull_kgps - mdotLox;
options = odeset('RelTol', 1e-10, 'AbsTol', 1e-10, 'Events', @emptyTank);
[~, X] = ode45(@(~, x) [-mdotLox; -mdotLh2], [0 D.tEnd_s + 1], ...
    [Inv.LOX_kg; Inv.LH2_kg], options);
N.used_kg = Inv.propellant_kg - max(X(end, 1), 0) - max(X(end, 2), 0);
N.stranded_kg = max(X(end, 1), 0) + max(X(end, 2), 0);

end

function [value, isterminal, direction] = emptyTank(~, x)

value = [x(1); x(2)];
isterminal = [1; 1];
direction = [-1; -1];

end

function cmp = compareToBaseline(Rbase, Rcea, engine)

names = { ...
    'flightTime_s', 'finalVz_mps', 'horizontal_mps', 'miss_m', ...
    'peakPitch_deg', 'peakRoll_deg', 'contactPitch_deg', 'contactRoll_deg', ...
    'fuelUsed_kg', 'fuelRemaining_kg'};
baseVals = [ ...
    Rbase.time(end), Rbase.velocity(end), ...
    hypot(Rbase.vx(end), Rbase.vy(end)), hypot(Rbase.x(end), Rbase.y(end)), ...
    max(abs(Rbase.theta)) * 180 / pi, max(abs(Rbase.phi)) * 180 / pi, ...
    Rbase.theta(end) * 180 / pi, Rbase.phi(end) * 180 / pi, ...
    Rbase.mass(1) - Rbase.mass(end), Rbase.mass(end) - 9600];
ceaVals = [ ...
    Rcea.time(end), Rcea.velocity(end), ...
    Rcea.metrics.finalHorizontalSpeed, Rcea.metrics.finalMiss, ...
    Rcea.metrics.maxPitchDeg, Rcea.metrics.maxRollDeg, ...
    Rcea.metrics.finalPitchDeg, Rcea.metrics.finalRollDeg, ...
    Rcea.metrics.fuelUsed, Rcea.metrics.fuelRemaining];
path = pathDiff(Rbase, Rcea);
rows = cell(numel(names) + 4, 1);
for k = 1:numel(names)
    rows{k} = metricRow(names{k}, baseVals(k), ceaVals(k));
end
rows{end - 3} = metricRow('maxPathPosition_m', 0, path.position);
rows{end - 2} = metricRow('maxPathVelocity_mps', 0, path.velocity);
rows{end - 1} = metricRow('maxPathMass_kg', 0, path.mass);
rows{end} = metricRow('Ivac_minus_MATLAB_ve_mps', 0, ...
    engine.Ivac_mps(engine.OF == 5.5) - 452.3 * 9.80665);
cmp = struct2table([rows{:}]);

end

function row = metricRow(name, baseline, cea)

row = struct('quantity', string(name), 'MATLAB_baseline', baseline, ...
    'CEA_OF55', cea, 'CEA_minus_baseline', cea - baseline);

end

function d = pathDiff(A, B)

tEnd = min(A.time(end), B.time(end));
mask = A.time <= tEnd;
t = A.time(mask);
q = @(v) interp1(B.time, v, t, 'linear');
d.position = max(sqrt((q(B.x) - A.x(mask)).^2 + (q(B.y) - A.y(mask)).^2 + ...
    (q(B.altitude) - A.altitude(mask)).^2));
d.velocity = max(sqrt((q(B.vx) - A.vx(mask)).^2 + (q(B.vy) - A.vy(mask)).^2 + ...
    (q(B.velocity) - A.velocity(mask)).^2));
d.mass = max(abs(q(B.mass) - A.mass(mask)));

end

function row = holdCheck(c15, c16)

tolMiss = 1e-3;
tolVz = 1e-4;
tolFuel = 1e-3;
tolAtt = 1e-3;
tolPath = 1e-2;
A = c15.R;
B = c16.R;
path = pathDiff(A, B);
dMiss = B.metrics.finalMiss - A.metrics.finalMiss;
dVz = B.metrics.finalVelocity - A.metrics.finalVelocity;
dFuel = B.metrics.fuelUsed - A.metrics.fuelUsed;
dLox = B.metrics.LOXUsed - A.metrics.LOXUsed;
dLh2 = B.metrics.LH2Used - A.metrics.LH2Used;
dPitch = B.metrics.maxPitchDeg - A.metrics.maxPitchDeg;
dRoll = B.metrics.maxRollDeg - A.metrics.maxRollDeg;
flags = B.metrics.missionSuccess == A.metrics.missionSuccess && ...
    B.metrics.safeTouchdown == A.metrics.safeTouchdown && ...
    B.metrics.reserveSatisfied == A.metrics.reserveSatisfied;
pass = abs(dMiss) <= tolMiss && abs(dVz) <= tolVz && ...
    abs(dFuel) <= tolFuel && abs(dLox) <= tolFuel && abs(dLh2) <= tolFuel && ...
    abs(dPitch) <= tolAtt && abs(dRoll) <= tolAtt && path.position <= tolPath && flags;
row = {c16.id, dMiss, dVz, dFuel, dLox, dLh2, dPitch, dRoll, ...
    path.position, flags, pass};

end

function T = rankRuns(bundles)

n = numel(bundles);
rows = cell(1, n);
for k = 1:n
    R = bundles{k}.R.metrics;
    P = bundles{k}.P.v34;
    rows{k} = struct( ...
        'id', string(bundles{k}.id), ...
        'of1', P.of1, ...
        'of2', P.of2, ...
        'switchAltitude_m', P.switchAltitude_m, ...
        'switchTime_s', R.switchTime_s, ...
        'fuelUsed_kg', R.fuelUsed, ...
        'LOXUsed_kg', R.LOXUsed, ...
        'LH2Used_kg', R.LH2Used, ...
        'fuelRemaining_kg', R.fuelRemaining, ...
        'reserveMargin_kg', R.fuelRemaining - 360, ...
        'usableRemaining_kg', R.usableRemaining_kg, ...
        'stranded_kg', R.stranded_kg, ...
        'limiter', string(R.limiter), ...
        'initialStranded_kg', R.initialStranded_kg, ...
        'vz_mps', R.finalVelocity, ...
        'vzMargin_mps', 1 - abs(R.finalVelocity), ...
        'horizontal_mps', R.finalHorizontalSpeed, ...
        'miss_m', R.finalMiss, ...
        'missMargin_m', 15 - R.finalMiss, ...
        'peakPitch_deg', R.maxPitchDeg, ...
        'pitchMargin_deg', 8 - R.maxPitchDeg, ...
        'peakRoll_deg', R.maxRollDeg, ...
        'rollMargin_deg', 8 - R.maxRollDeg, ...
        'contactPitch_deg', R.finalPitchDeg, ...
        'contactRoll_deg', R.finalRollDeg, ...
        'flightTime_s', R.flightTime, ...
        'massClosure_kg', R.massClosure_kg, ...
        'loxClosure_kg', R.loxClosure_kg, ...
        'lh2Closure_kg', R.lh2Closure_kg, ...
        'componentBalanceMax_kg', R.componentBalanceMax_kg, ...
        'missionSuccess', R.missionSuccess, ...
        'safeTouchdown', R.safeTouchdown, ...
        'reserveSatisfied', R.reserveSatisfied);
end
T = struct2table([rows{:}]);
T.rank = nan(height(T), 1);
pass = find(T.missionSuccess);
[~, order] = sort(T.fuelUsed_kg(pass), 'ascend');
T.rank(pass(order)) = (1:numel(pass))';
T = sortrows(T, {'missionSuccess', 'fuelUsed_kg'}, {'descend', 'ascend'});

end

function d = endpointDiff(A, B)

d.dMiss = hypot(B.x(end), B.y(end)) - hypot(A.x(end), A.y(end));
d.dVz = B.velocity(end) - A.velocity(end);
d.dFuel = (B.mass(1) - B.mass(end)) - (A.mass(1) - A.mass(end));
d.dPitch = (max(abs(B.theta)) - max(abs(A.theta))) * 180 / pi;
d.dRoll = (max(abs(B.phi)) - max(abs(A.phi))) * 180 / pi;

end

function writeFreeze(path, T)

fid = fopen(path, 'w');
fprintf(fid, 'quantity,value\n');
fprintf(fid, 'scale,%.16g\n', T.scale);
fprintf(fid, 'At_m2,%.16g\n', T.At_m2);
fprintf(fid, 'Ae_m2,%.16g\n', T.Ae_m2);
fprintf(fid, 'Fstudy55_N,%.16g\n', T.Fstudy55_N);
fprintf(fid, 'mdotStudy55_kgps,%.16g\n', T.mdotStudy55_kgps);
fprintf(fid, 'Ffull55_N,%.16g\n', T.Ffull_N(T.OF == 5.5));
fprintf(fid, 'mdotFull55_kgps,%.16g\n', T.mdotFull_kgps(T.OF == 5.5));
fprintf(fid, 'chainScale_audit,%.16g\n', T.chainScale_audit);
fclose(fid);

end

function writeStruct(path, S)

fid = fopen(path, 'w');
f = fieldnames(S);
for k = 1:numel(f)
    v = S.(f{k});
    if isnumeric(v)
        fprintf(fid, '%s=%.16g\n', f{k}, v);
    else
        fprintf(fid, '%s=%s\n', f{k}, char(string(v)));
    end
end
fclose(fid);

end

function H = case14Hashes(root)

files = { ...
    fullfile('Results', 'V33_Experimental', 'Case14', 'CAT_C14-TRACK.mat')
    fullfile('Results', 'V33_Experimental', 'Case14', 'CAT_C14-EARLY.mat')
    fullfile('Results', 'V33_Experimental', 'Case14', 'CAT_C14-LATE.mat')
    fullfile('Results', 'V33_Experimental', 'Case14', 'CAT_C14_RecoverySweep.csv')
    };
H = struct();
for k = 1:numel(files)
    H.(regexprep(files{k}, '[^A-Za-z0-9]', '_')) = hashFile(fullfile(root, files{k}));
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

function s = tagOf(of)

s = strrep(sprintf('%.1f', of), '.', 'p');

end

function s = numstr(of)

s = sprintf('%.1f', of);

end
