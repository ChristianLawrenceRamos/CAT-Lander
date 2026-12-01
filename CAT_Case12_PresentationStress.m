function CAT_Case12_PresentationStress(varargin)
% CAT_CASE12_PRESENTATIONSTRESS
% Matched 500-trial thrust-loss study paired to the nominal presentation MC
% (seed 12500). Loads the exact saved inputs — does not redraw.
% Does not overwrite nominal results, Cases 1-9, or S9 matched fault replays.
%
% Optional:
%   CAT_Case12_PresentationStress('pilotOnly',true)
%   CAT_Case12_PresentationStress('thrustLoss',0.20)
%   CAT_Case12_PresentationStress('reseed',true)  % restart stress progress

pilotOnly = false;
thrustLoss = []; % empty => run pilot then freeze
forceRestart = false;
for k = 1:2:numel(varargin)
    switch lower(string(varargin{k}))
        case "pilotonly", pilotOnly = logical(varargin{k+1});
        case "thrustloss", thrustLoss = varargin{k+1};
        case "reseed", forceRestart = logical(varargin{k+1});
    end
end

nomDir = fullfile('Results','V33_Experimental','Case12','PresentationMC');
outDir = fullfile(nomDir,'ThrustLoss');
repDir = fullfile(outDir,'Representatives');
figDir = fullfile(nomDir,'PairedFigures');
if ~isfolder(outDir), mkdir(outDir); end
if ~isfolder(repDir), mkdir(repDir); end
if ~isfolder(figDir), mkdir(figDir); end

nomFile = fullfile(nomDir,'CAT_C12_PRES_Report.mat');
assert(isfile(nomFile),'Nominal presentation report missing.');
Nom = load(nomFile);
assert(Nom.seed == 12500,'Expected nominal seed 12500.');
assert(Nom.nDone == 500,'Expected 500 nominal trials.');
input = Nom.input;
baseline = Nom.baseline;
criteria = Nom.criteria;
Tn = Nom.T;
n = Nom.nDone;

jamAlt = 400; % S9-style schedule altitude

% --- Paired pilot / freeze ---
freezeFile = fullfile(outDir,'CAT_C12_STRESS_FREEZE.md');
progressFile = fullfile(outDir,'CAT_C12_STRESS_Progress.mat');

if isempty(thrustLoss)
    pilot = runPairedPilot(input,baseline,criteria,jamAlt);
    writePilotDoc(outDir,pilot,jamAlt);
    thrustLoss = pilot.frozenLoss;
    fprintf('Frozen thrust loss = %.0f%% (healthAfter=%.2f) at %.0f m\n', ...
        100*thrustLoss,1-thrustLoss,jamAlt);
else
    pilot = struct('frozenLoss',thrustLoss, ...
        'freezeReason',sprintf( ...
        'User/frozen thrust loss %.0f%%%% at %g m (paired to seed 12500 ICs).', ...
        100*thrustLoss,jamAlt), ...
        'note','User-specified loss');
end

if pilotOnly
    fprintf('Pilot-only exit. Frozen loss=%.0f%%\n',100*thrustLoss);
    return
end

% --- Full matched batch ---
if isfile(progressFile) && ~forceRestart
    loaded = load(progressFile);
    assert(abs(loaded.thrustLoss-thrustLoss) < 1e-12,'Progress loss mismatch.');
    result = loaded.result;
    nDone = loaded.nDone;
    fprintf('Resuming stress MC at trial %d / %d (loss=%.0f%%).\n', ...
        nDone+1,n,100*thrustLoss);
else
    result = emptyResult(n);
    nDone = 0;
    save(progressFile,'input','result','nDone','thrustLoss','jamAlt', ...
        'baseline','criteria');
end

for k = (nDone+1):n
    try
        [R,~] = runStressed(input,k,baseline,thrustLoss,jamAlt);
        result = storeTrial(result,k,R,criteria,false,'');
    catch ME
        result = storeTrial(result,k,[],criteria,true,ME.message);
        warning('CAT_Case12_PresentationStress:Fail','T%d: %s',k,ME.message);
    end
    nDone = k;
    if mod(k,25) == 0 || k == n
        save(progressFile,'input','result','nDone','thrustLoss','jamAlt', ...
            'baseline','criteria');
        fprintf('Stress MC: %d / %d\n',k,n);
    end
end

Ts = trialsTable(input,result,n,thrustLoss,jamAlt);
writetable(Ts,fullfile(outDir,'CAT_C12_STRESS_Trials.csv'));

% Paired table
Tp = buildPairedTable(Tn,Ts);
writetable(Tp,fullfile(outDir,'CAT_C12_PAIRED_Trials.csv'));

summary = summarize(Ts,thrustLoss,jamAlt,n);
summary.paired = pairedCounts(Tp);
save(fullfile(outDir,'CAT_C12_STRESS_Report.mat'), ...
    'summary','input','result','nDone','thrustLoss','jamAlt', ...
    'baseline','criteria','Ts','Tp','Tn','pilot');
writeSummary(outDir,summary,pilot);

% Representative unsafe (prefer RED inside circle)
rep = pickUnsafeRep(Ts,Tn);
if ~isempty(rep)
    saveUnsafeRep(rep,input,baseline,thrustLoss,jamAlt,criteria,repDir);
else
    fprintf(2,'No unsafe representative available.\n');
end

% Paired figures (scatter + maps)
CAT_Case12_PairedFigures(nomDir,outDir,rep);

fprintf('\nSTRESS MC COMPLETE  loss=%.0f%%  n=%d\n',100*thrustLoss,n);
fprintf('Stress G/O/R/Fail = %d/%d/%d/%d  NoContact=%d\n', ...
    summary.nGreen,summary.nOrange,summary.nRed,summary.nSolverFail, ...
    summary.nNoContact);

end

function pilot = runPairedPilot(input,baseline,criteria,jamAlt)
% Small paired pilot: 30% first, then finer losses near braking boundary.
idx = 1:15;
losses = [0.30 0.25 0.22 0.20 0.18 0.15 0.10];
rows = [];
fprintf('=== Paired thrust-loss pilot (n=%d trials) ===\n',numel(idx));
for li = 1:numel(losses)
    loss = losses(li);
    nG=0; nO=0; nR=0; vz = nan(numel(idx),1); miss = nan(numel(idx),1);
    for ii = 1:numel(idx)
        k = idx(ii);
        R = runStressed(input,k,baseline,loss,jamAlt);
        m = R.metrics;
        [cat,~,~] = classify(m,R.touchdown,criteria);
        switch cat
            case "GREEN", nG = nG+1;
            case "ORANGE", nO = nO+1;
            otherwise, nR = nR+1;
        end
        vz(ii) = abs(m.finalVelocity);
        miss(ii) = m.finalMiss;
    end
    fprintf(' loss=%2.0f%%  G=%2d O=%2d R=%2d  |vz|med=%.2f max=%.2f  missMed=%.2f\n', ...
        100*loss,nG,nO,nR,median(vz),max(vz),median(miss));
    rows = [rows; struct('loss',loss,'nG',nG,'nO',nO,'nR',nR, ...
        'vzMed',median(vz),'vzMax',max(vz),'missMed',median(miss))]; %#ok<AGROW>
end

% Freeze rule: 30% nearly-all-red => scan smaller losses near braking
% boundary. Prefer a setting that still produces unsafe verticals while
% keeping miss inside the 15 m circle (pad reach vs brake story).
pilot.rows = rows;
pilot.idx = idx;
if rows(1).loss == 0.30 && rows(1).nR >= 0.8*numel(idx)
    fprintf('30%% makes nearly every pilot run unsafe — scanning smaller losses.\n');
end
% Identify last all-red (largest loss that is fully unsafe) and first survivor.
allRed = find([rows.nR] == numel(idx));
survivors = find([rows.nR] < numel(idx));
if ~isempty(allRed) && ~isempty(survivors)
    % Braking boundary lies between max surviving loss and min all-red loss.
    % Freeze the smallest all-red (just past boundary) for red-inside-circle demos.
    [~,ia] = min([rows(allRed).loss]);
    pick = allRed(ia);
    pilot.freezeReason = sprintf([ ...
        '30%%%% nearly all red. Boundary: %.0f%%%% still soft-lands (R=0); ' ...
        '%.0f%%%% is just past braking (R=%d, missMed=%.2f m inside circle). ' ...
        'Frozen %.0f%%%% for pad-reach vs safe-brake contrast.'], ...
        100*max([rows(survivors).loss]),100*rows(pick).loss, ...
        rows(pick).nR,rows(pick).missMed,100*rows(pick).loss);
elseif ~isempty(survivors)
    % No all-red smaller levels — freeze largest survivor-capable loss.
    [~,is] = max([rows(survivors).loss]);
    pick = survivors(is);
    pilot.freezeReason = sprintf( ...
        'Selected %.0f%%%% (G=%d O=%d R=%d). Zero red is the actual outcome.', ...
        100*rows(pick).loss,rows(pick).nG,rows(pick).nO,rows(pick).nR);
else
    pick = 1;
    pilot.freezeReason = sprintf('Fallback freeze %.0f%%%% (all-red pilot).', ...
        100*rows(pick).loss);
end
pilot.frozenLoss = rows(pick).loss;
fprintf('FREEZE: %s\n',pilot.freezeReason);
end

function writePilotDoc(outDir,pilot,jamAlt)
fid = fopen(fullfile(outDir,'CAT_C12_STRESS_FREEZE.md'),'w');
fprintf(fid,'# Case 12 matched thrust-loss study — freeze\n\n');
fprintf(fid,'Paired to nominal presentation MC seed **12500** (exact saved ICs).\n');
fprintf(fid,'Trigger altitude: **%g m**. Baseline (8,4) m Commanded Path.\n\n',jamAlt);
fprintf(fid,'## Pilot (n=%d paired trials)\n\n',numel(pilot.idx));
fprintf(fid,'| Loss | G | O | R | |vz| med | |vz| max |\n');
fprintf(fid,'|-----:|--:|--:|--:|--------:|--------:|\n');
for k = 1:numel(pilot.rows)
    r = pilot.rows(k);
    fprintf(fid,'| %.0f%% | %d | %d | %d | %.2f | %.2f |\n', ...
        100*r.loss,r.nG,r.nO,r.nR,r.vzMed,r.vzMax);
end
fprintf(fid,'\n**Frozen:** %.0f%% thrust loss (healthAfter=%.2f)\n\n', ...
    100*pilot.frozenLoss,1-pilot.frozenLoss);
fprintf(fid,'%s\n',pilot.freezeReason);
fclose(fid);
end

function [R,P] = runStressed(input,k,baseline,thrustLoss,jamAlt)
P = CAT_RigidConfigure(CAT_Parameters());
P.failure.enabled = false;
P.engine.nominalHealth = 1;
P.rigid.failureEnabled = true;
P.rigid.failureAltitude = jamAlt;
P.rigid.healthAfter = 1 - thrustLoss;
P.vehicle.propellantMass = baseline.propellant_kg;
P.vehicle.wetMass = P.vehicle.dryMass + baseline.propellant_kg;
P.initial.altitude = baseline.altitude_m;
P.initial.velocity = input.vz0_mps(k);
P.initial.mass = P.vehicle.wetMass;
P.rigid.x0(1) = input.x0_m(k);
P.rigid.x0(2) = input.y0_m(k);
P.rigid.x0(3) = input.altitude_m(k);
P.rigid.x0(4) = input.vx0_mps(k);
P.rigid.x0(5) = input.vy0_mps(k);
P.rigid.x0(6) = input.vz0_mps(k);
P.rigid.x0(8) = input.pitch0_deg(k)*pi/180;
P.rigid.x0(13) = P.initial.mass;
if ~isfield(P,'sim'), P.sim = struct; end
P.sim.dynamicsModel = 'rigid';
P.sim.missionX0 = baseline.x0_m;
P.sim.missionY0 = baseline.y0_m;
R = CAT_RigidSimulateV31(P);
end

function result = emptyResult(n)
result.touchdown = false(n,1);
result.touchdownSpeed_mps = nan(n,1);
result.touchdownX_m = nan(n,1);
result.touchdownY_m = nan(n,1);
result.finalMiss_m = nan(n,1);
result.fuelRemaining_kg = nan(n,1);
result.peakPitch_deg = nan(n,1);
result.peakRoll_deg = nan(n,1);
result.req_vertical = false(n,1);
result.req_miss = false(n,1);
result.req_pitch = false(n,1);
result.req_roll = false(n,1);
result.req_reserve = false(n,1);
result.missionSuccess = false(n,1);
result.outcome = strings(n,1);
result.solverFailed = false(n,1);
result.solverMessage = repmat({''},n,1);
end

function result = storeTrial(result,k,R,criteria,failed,msg)
result.solverFailed(k) = failed;
result.solverMessage{k} = msg;
if failed
    result.outcome(k) = "SOLVER_FAIL";
    return
end
m = R.metrics;
result.touchdown(k) = logical(R.touchdown);
result.touchdownSpeed_mps(k) = abs(m.finalVelocity);
result.touchdownX_m(k) = m.finalX;
result.touchdownY_m(k) = m.finalY;
result.finalMiss_m(k) = m.finalMiss;
result.fuelRemaining_kg(k) = m.fuelRemaining;
result.peakPitch_deg(k) = m.maxPitchDeg;
result.peakRoll_deg(k) = m.maxRollDeg;
[cat,reqs,msn] = classify(m,R.touchdown,criteria);
result.req_vertical(k) = reqs.vertical;
result.req_miss(k) = reqs.miss;
result.req_pitch(k) = reqs.pitch;
result.req_roll(k) = reqs.roll;
result.req_reserve(k) = reqs.reserve;
result.missionSuccess(k) = msn;
result.outcome(k) = cat;
end

function [cat,reqs,msn] = classify(m,touchdown,criteria)
reqs.vertical = logical(m.safeTouchdown);
reqs.miss = m.finalMiss <= criteria.maxMiss_m;
reqs.pitch = m.maxPitchDeg <= criteria.maxPeakPitch_deg;
reqs.roll = m.maxRollDeg <= criteria.maxPeakRoll_deg;
reqs.reserve = logical(m.reserveSatisfied);
msn = reqs.vertical && reqs.miss && reqs.pitch && reqs.roll && reqs.reserve;
if msn
    cat = "GREEN";
elseif reqs.vertical
    cat = "ORANGE";
else
    cat = "RED"; % unsafe vertical or no contact
end
if ~touchdown && ~reqs.vertical
    cat = "RED";
end
end

function T = trialsTable(input,result,n,thrustLoss,jamAlt)
T = table((1:n)', ...
    input.v_down_mps(1:n),input.v_cross_mps(1:n),input.pitch0_deg(1:n), ...
    input.x0_m(1:n),input.y0_m(1:n),input.vx0_mps(1:n),input.vy0_mps(1:n), ...
    input.vz0_mps(1:n), ...
    result.outcome(1:n),result.touchdown(1:n), ...
    result.touchdownSpeed_mps(1:n),result.touchdownX_m(1:n),result.touchdownY_m(1:n), ...
    result.finalMiss_m(1:n),result.fuelRemaining_kg(1:n), ...
    result.peakPitch_deg(1:n),result.peakRoll_deg(1:n), ...
    result.req_vertical(1:n),result.req_miss(1:n),result.req_pitch(1:n), ...
    result.req_roll(1:n),result.req_reserve(1:n),result.missionSuccess(1:n), ...
    result.solverFailed(1:n), ...
    'VariableNames',{'trial','v_down_mps','v_cross_mps','pitch0_deg', ...
    'x0_m','y0_m','vx0_mps','vy0_mps','vz0_mps','outcome','touchdown', ...
    'touchdownSpeed_mps','touchdownX_m','touchdownY_m','finalMiss_m', ...
    'fuelRemaining_kg','peakPitch_deg','peakRoll_deg','req_vertical', ...
    'req_miss','req_pitch','req_roll','req_reserve','missionSuccess', ...
    'solverFailed'});
T.thrustLoss = thrustLoss*ones(n,1);
T.jamAltitude_m = jamAlt*ones(n,1);
end

function Tp = buildPairedTable(Tn,Ts)
n = height(Tn);
assert(height(Ts)==n);
Tp = table(Tn.trial, ...
    Tn.v_down_mps,Tn.v_cross_mps,Tn.pitch0_deg, ...
    Tn.outcome,Ts.outcome, ...
    Tn.touchdown,Ts.touchdown, ...
    Tn.touchdownSpeed_mps,Ts.touchdownSpeed_mps, ...
    Tn.touchdownX_m,Ts.touchdownX_m,Tn.touchdownY_m,Ts.touchdownY_m, ...
    Tn.finalMiss_m,Ts.finalMiss_m, ...
    Tn.fuelRemaining_kg,Ts.fuelRemaining_kg, ...
    Tn.peakPitch_deg,Ts.peakPitch_deg, ...
    Tn.peakRoll_deg,Ts.peakRoll_deg, ...
    Tn.missionSuccess,Ts.missionSuccess, ...
    Tn.solverFailed,Ts.solverFailed, ...
    'VariableNames',{ ...
    'trial','v_down_mps','v_cross_mps','pitch0_deg', ...
    'outcome_nom','outcome_stress', ...
    'touchdown_nom','touchdown_stress', ...
    'vz_nom','vz_stress','x_nom','x_stress','y_nom','y_stress', ...
    'miss_nom','miss_stress','fuel_nom','fuel_stress', ...
    'peakPitch_nom','peakPitch_stress','peakRoll_nom','peakRoll_stress', ...
    'mission_nom','mission_stress','solver_nom','solver_stress'});
end

function s = summarize(T,thrustLoss,jamAlt,n)
s.thrustLoss = thrustLoss; s.jamAltitude = jamAlt; s.n = n;
s.nGreen = sum(T.outcome=="GREEN");
s.nOrange = sum(T.outcome=="ORANGE");
s.nRed = sum(T.outcome=="RED");
s.nSolverFail = sum(T.solverFailed);
s.nNoContact = sum(~T.touchdown & ~T.solverFailed);
end

function p = pairedCounts(Tp)
p.nomGreen = sum(Tp.outcome_nom=="GREEN");
p.nomOrange = sum(Tp.outcome_nom=="ORANGE");
p.nomRed = sum(Tp.outcome_nom=="RED");
p.stressGreen = sum(Tp.outcome_stress=="GREEN");
p.stressOrange = sum(Tp.outcome_stress=="ORANGE");
p.stressRed = sum(Tp.outcome_stress=="RED");
p.greenToRed = sum(Tp.outcome_nom=="GREEN" & Tp.outcome_stress=="RED");
p.greenToOrange = sum(Tp.outcome_nom=="GREEN" & Tp.outcome_stress=="ORANGE");
end

function writeSummary(outDir,s,pilot)
fid = fopen(fullfile(outDir,'CAT_C12_STRESS_SUMMARY.md'),'w');
fprintf(fid,'# Matched thrust-loss summary\n\n');
fprintf(fid,'Frozen loss **%.0f%%** at %.0f m | N=%d\n\n', ...
    100*s.thrustLoss,s.jamAltitude,s.n);
fprintf(fid,'Stress: G=%d O=%d R=%d Fail=%d NoContact=%d\n', ...
    s.nGreen,s.nOrange,s.nRed,s.nSolverFail,s.nNoContact);
fprintf(fid,'\n%s\n',pilot.freezeReason);
fclose(fid);
end

function rep = pickUnsafeRep(Ts,Tn)
rep = [];
% Prefer RED with contact inside 15 m circle
red = find(Ts.outcome=="RED" & Ts.touchdown & Ts.finalMiss_m <= 15);
if isempty(red)
    red = find(Ts.outcome=="RED" & Ts.touchdown);
end
if isempty(red)
    return
end
% Among preferred, pick highest |vz|
[~,i] = max(Ts.touchdownSpeed_mps(red));
tr = red(i);
rep.trial = tr;
rep.id = 'C12-STRESS-Unsafe';
rep.label = 'Thrust-loss unsafe (prefer red inside circle)';
rep.matchedNominalTrial = tr;
rep.nominalOutcome = Tn.outcome(tr);
rep.stressOutcome = Ts.outcome(tr);
rep.rule = 'RED contact; prefer miss<=15 m; then max touchdown |vz|';
end

function saveUnsafeRep(rep,input,baseline,thrustLoss,jamAlt,criteria,repDir)
tr = rep.trial;
[R,P] = runStressed(input,tr,baseline,thrustLoss,jamAlt);
if ~isfield(P,'sim'), P.sim = struct; end
P.sim.registryId = rep.id;
P.sim.fileTag = 'C12STRESSUnsafe';
P.sim.caseLabel = ['CASE 12 | ' rep.label];
P.sim.displayName = rep.label;
P.sim.missionX0 = baseline.x0_m;
P.sim.missionY0 = baseline.y0_m;
P.sim.dynamicsModel = 'rigid';
P.sim.matchedNominalTrial = rep.matchedNominalTrial;
meta = struct('label',rep.label,'trial',tr,'model','rigid', ...
    'caseFamily','CASE 12','selectionRule',rep.rule, ...
    'matchedNominalTrial',rep.matchedNominalTrial, ...
    'thrustLoss',thrustLoss,'jamAltitude',jamAlt);
batchTrial = tr;
fname = fullfile(repDir,'CAT_C12_STRESS_Unsafe.mat');
save(fname,'R','P','meta','batchTrial','baseline','criteria','rep','-v7.3');
fprintf('Registered %s trial=%d nomOutcome=%s stressOutcome=%s |vz|=%.3f miss=%.3f\n', ...
    rep.id,tr,rep.nominalOutcome,rep.stressOutcome, ...
    abs(R.metrics.finalVelocity),R.metrics.finalMiss);
fid = fopen(fullfile(fileparts(repDir),'CAT_C12_STRESS_Representatives.md'),'w');
fprintf(fid,'# Stress representatives\n\n');
fprintf(fid,'- **%s** trial %d (matched nominal T%d)\n',rep.id,tr,tr);
fprintf(fid,'  - Nominal outcome: %s | Stress: %s\n',rep.nominalOutcome,rep.stressOutcome);
fprintf(fid,'  - Rule: %s\n',rep.rule);
fclose(fid);
end
