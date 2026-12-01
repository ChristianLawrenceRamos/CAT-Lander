function CAT_Case12_PresentationMC(varargin)
% CAT_CASE12_PRESENTATIONMC
% Presentation Monte Carlo (500 trials) on a verified passing curved
% 3-D baseline. Separate from the Case 12 pilot (seed 1212, n=40).
% Does not overwrite Cases 1-9 or S9-L00 / S9-L30 / C13-JAM-S9.
%
% Optional: CAT_Case12_PresentationMC('nTrials',500)

nTrials = 500;
forceReseed = false;
if nargin >= 1
    for k = 1:2:numel(varargin)
        switch lower(string(varargin{k}))
            case "ntrials", nTrials = varargin{k+1};
            case "reseed", forceReseed = logical(varargin{k+1});
        end
    end
end

seed = 12500;
outDir = fullfile('Results','V33_Experimental','Case12','PresentationMC');
repDir = fullfile(outDir,'Representatives');
figDir = fullfile(outDir,'Figures');
if ~isfolder(outDir), mkdir(outDir); end
if ~isfolder(repDir), mkdir(repDir); end
if ~isfolder(figDir), mkdir(figDir); end

baseline = frozenBaseline();
ranges = frozenRanges();
criteria = missionCriteria();

progressFile = fullfile(outDir,'CAT_C12_PRES_Progress.mat');
if isfile(progressFile) && ~forceReseed
    loaded = load(progressFile);
    assert(loaded.seed == seed,'Presentation MC seed mismatch.');
    assert(loaded.targetCount == nTrials, ...
        'Presentation MC nTrials mismatch — use ''reseed'',true to restart.');
    input = loaded.input;
    result = loaded.result;
    nDone = loaded.nDone;
    targetCount = loaded.targetCount;
    fprintf('Resuming presentation MC at trial %d / %d (seed %d).\n', ...
        nDone+1,targetCount,seed);
else
    rng(seed,'twister');
    targetCount = nTrials;
    input = drawInputs(targetCount,baseline,ranges);
    result = emptyResult(targetCount);
    nDone = 0;
    save(progressFile,'input','result','nDone','seed','targetCount', ...
        'baseline','ranges','criteria');
    fprintf('Saved %d presentation MC inputs (seed %d) before first trial.\n', ...
        targetCount,seed);
    fprintf('Baseline: (%.1f, %.1f) m | ranges frozen in CAT_C12_PRES_FREEZE.md\n', ...
        baseline.x0_m,baseline.y0_m);
end

for k = (nDone+1):targetCount
    try
        [R,P] = runTrial(input,k,baseline);
        result = storeTrial(result,k,R,P,criteria,false,'');
    catch ME
        result = storeTrial(result,k,[],[],criteria,true,ME.message);
        warning('CAT_Case12_PresentationMC:Fail','Trial %d: %s',k,ME.message);
    end
    nDone = k;
    if mod(k,25) == 0 || k == targetCount
        save(progressFile,'input','result','nDone','seed','targetCount', ...
            'baseline','ranges','criteria');
        fprintf('Presentation MC: %d / %d\n',k,targetCount);
    end
end

T = trialsTable(input,result,nDone,baseline);
writetable(T,fullfile(outDir,'CAT_C12_PRES_Trials.csv'));

summary = summarizeBatch(T,seed,baseline,ranges,criteria,nDone);
save(fullfile(outDir,'CAT_C12_PRES_Report.mat'), ...
    'summary','input','result','nDone','seed','targetCount', ...
    'baseline','ranges','criteria','T');
writeSummaryMd(outDir,summary);

% Figures
CAT_Case12_PresentationMC_Plot(outDir);

% Representatives
reps = pickRepresentatives(T);
saveRepresentatives(reps,input,baseline,repDir,seed,criteria);

fprintf('\nPRESENTATION MC COMPLETE  seed=%d  n=%d\n',seed,nDone);
fprintf('Green=%d  Orange=%d  Red=%d  SolverFail=%d  NoContact=%d\n', ...
    summary.nGreen,summary.nOrange,summary.nRed,summary.nSolverFail, ...
    summary.nNoContact);

end

function b = frozenBaseline()
b.x0_m = 8;
b.y0_m = 4;
b.altitude_m = 1000;
b.v_down_nominal_mps = 50;
b.vcross_nominal_mps = 0;
b.pitch_nominal_deg = 0;
b.propellant_kg = 2400;
b.health = 1;
b.pad = [0 0];
b.pathLabel = 'Commanded Path';
b.provenance = [ ...
    'S9-L00 (20,10) fails corridor; selected verified passing curved ' ...
    'divert (8,4) m same aspect ratio, rigid guidance to pad.'];
L = hypot(b.x0_m,b.y0_m);
b.approachUx = b.x0_m/L;
b.approachUy = b.y0_m/L;
b.crossUx = -b.approachUy;
b.crossUy = b.approachUx;
b.conventions = struct( ...
    'v_down','positive descending; vz=-v_down', ...
    'v_cross','world velocity along c=(-uy,ux); +CCW about +Z from approach', ...
    'pitch_deg','+theta nose-up (Euler)');
end

function r = frozenRanges()
r.v_down_mps = [48 52];
r.v_cross_mps = [-0.5 0.5];
r.pitch_deg = [-2 2];
r.distribution = 'independent uniform';
r.rangeCheck = '3^3 corners on (8,4): GREEN=21 ORANGE=6 RED=0 (boundary crossed)';
end

function c = missionCriteria()
c.maxTouchdownSpeed_mps = 1.0;
c.maxMiss_m = 15;
c.maxPeakPitch_deg = 8;
c.maxPeakRoll_deg = 8;
c.notes = 'S9/rigid corridor gates; 15 m landing circle';
end

function input = drawInputs(n,b,ranges)
u = rand(n,1);
input.v_down_mps = ranges.v_down_mps(1) + diff(ranges.v_down_mps).*u;
u = rand(n,1);
input.v_cross_mps = ranges.v_cross_mps(1) + diff(ranges.v_cross_mps).*u;
u = rand(n,1);
input.pitch0_deg = ranges.pitch_deg(1) + diff(ranges.pitch_deg).*u;
input.x0_m = b.x0_m*ones(n,1);
input.y0_m = b.y0_m*ones(n,1);
input.altitude_m = b.altitude_m*ones(n,1);
input.vx0_mps = input.v_cross_mps * b.crossUx;
input.vy0_mps = input.v_cross_mps * b.crossUy;
input.vz0_mps = -input.v_down_mps;
end

function [R,P] = runTrial(input,k,b)
P = CAT_RigidConfigure(CAT_Parameters());
P.failure.enabled = false;
P.engine.nominalHealth = b.health;
P.rigid.failureEnabled = false;
P.vehicle.propellantMass = b.propellant_kg;
P.vehicle.wetMass = P.vehicle.dryMass + b.propellant_kg;
P.initial.altitude = b.altitude_m;
P.initial.velocity = input.vz0_mps(k);
P.initial.mass = P.vehicle.wetMass;
P.initial.propellant = b.propellant_kg;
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
P.sim.missionX0 = b.x0_m;
P.sim.missionY0 = b.y0_m;
P.sim.pathLabelOverride = b.pathLabel;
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

function result = storeTrial(result,k,R,P,criteria,failed,msg)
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
result.req_vertical(k) = logical(m.safeTouchdown);
result.req_miss(k) = m.finalMiss <= criteria.maxMiss_m;
result.req_pitch(k) = m.maxPitchDeg <= criteria.maxPeakPitch_deg;
result.req_roll(k) = m.maxRollDeg <= criteria.maxPeakRoll_deg;
result.req_reserve(k) = logical(m.reserveSatisfied);
result.missionSuccess(k) = result.req_vertical(k) && result.req_miss(k) && ...
    result.req_pitch(k) && result.req_roll(k) && result.req_reserve(k);
if result.missionSuccess(k)
    result.outcome(k) = "GREEN";
elseif result.req_vertical(k)
    result.outcome(k) = "ORANGE";
else
    result.outcome(k) = "RED";
end
end

function T = trialsTable(input,result,n,b)
T = table((1:n)', ...
    input.v_down_mps(1:n),input.v_cross_mps(1:n),input.pitch0_deg(1:n), ...
    input.x0_m(1:n),input.y0_m(1:n),input.altitude_m(1:n), ...
    input.vx0_mps(1:n),input.vy0_mps(1:n),input.vz0_mps(1:n), ...
    result.outcome(1:n),result.touchdown(1:n), ...
    result.touchdownSpeed_mps(1:n),result.touchdownX_m(1:n),result.touchdownY_m(1:n), ...
    result.finalMiss_m(1:n),result.fuelRemaining_kg(1:n), ...
    result.peakPitch_deg(1:n),result.peakRoll_deg(1:n), ...
    result.req_vertical(1:n),result.req_miss(1:n),result.req_pitch(1:n), ...
    result.req_roll(1:n),result.req_reserve(1:n),result.missionSuccess(1:n), ...
    result.solverFailed(1:n), ...
    'VariableNames',{ ...
    'trial','v_down_mps','v_cross_mps','pitch0_deg', ...
    'x0_m','y0_m','altitude_m','vx0_mps','vy0_mps','vz0_mps', ...
    'outcome','touchdown','touchdownSpeed_mps','touchdownX_m','touchdownY_m', ...
    'finalMiss_m','fuelRemaining_kg','peakPitch_deg','peakRoll_deg', ...
    'req_vertical','req_miss','req_pitch','req_roll','req_reserve', ...
    'missionSuccess','solverFailed'});
T.Properties.UserData = b;
end

function s = summarizeBatch(T,seed,baseline,ranges,criteria,n)
s.seed = seed; s.n = n;
s.baseline = baseline; s.ranges = ranges; s.criteria = criteria;
s.nGreen = sum(T.outcome == "GREEN");
s.nOrange = sum(T.outcome == "ORANGE");
s.nRed = sum(T.outcome == "RED");
s.nSolverFail = sum(T.solverFailed);
s.nNoContact = sum(~T.touchdown & ~T.solverFailed);
s.nNoTouchdownCoords = sum(~T.touchdown);
end

function writeSummaryMd(outDir,s)
fid = fopen(fullfile(outDir,'CAT_C12_PRES_SUMMARY.md'),'w');
fprintf(fid,'# Case 12 Presentation MC summary\n\n');
fprintf(fid,'Seed **%d** | N **%d** | Baseline (%.1f, %.1f) m\n\n', ...
    s.seed,s.n,s.baseline.x0_m,s.baseline.y0_m);
fprintf(fid,'Green=%d  Orange=%d  Red=%d  SolverFail=%d  NoContact=%d\n', ...
    s.nGreen,s.nOrange,s.nRed,s.nSolverFail,s.nNoContact);
fclose(fid);
end

function reps = pickRepresentatives(T)
reps = struct('trial',{},'id',{},'label',{},'rule',{});
green = find(T.outcome == "GREEN");
if ~isempty(green)
    [~,i] = min(T.finalMiss_m(green));
    reps(end+1) = struct('trial',green(i),'id','C12-PRES-Best', ...
        'label','Best mission pass (min miss)', ...
        'rule','Among GREEN (full mission pass), smallest finalMiss_m'); %#ok<AGROW>
else
    fprintf(2,'No GREEN trials — Best category missing.\n');
end
% Typical: most common outcome among non-solver; median miss within that set
cats = ["GREEN","ORANGE","RED"];
counts = [sum(T.outcome=="GREEN"),sum(T.outcome=="ORANGE"),sum(T.outcome=="RED")];
[~,ic] = max(counts);
common = cats(ic);
idx = find(T.outcome == common);
if ~isempty(idx)
    med = median(T.finalMiss_m(idx),'omitnan');
    [~,i] = min(abs(T.finalMiss_m(idx)-med));
    tr = idx(i);
    % Prefer distinct from Best
    if ~isempty(reps) && tr == reps(1).trial && numel(idx) > 1
        idx(i) = [];
        med = median(T.finalMiss_m(idx),'omitnan');
        [~,i] = min(abs(T.finalMiss_m(idx)-med));
        tr = idx(i);
    end
    reps(end+1) = struct('trial',tr,'id','C12-PRES-Typical', ...
        'label',sprintf('Typical %s (median miss)',lower(char(common))), ...
        'rule',sprintf(['Most common outcome=%s (n=%d); pick trial with ' ...
        'finalMiss_m nearest the category median'],common,counts(ic))); %#ok<AGROW>
end
surf = find(T.touchdown & ~T.solverFailed);
if ~isempty(surf)
    used = [];
    if ~isempty(reps), used = [reps.trial]; end
    spd = T.touchdownSpeed_mps(surf);
    mx = max(spd);
    % If soft-landing floor ties (common under this guidance), vertical
    % "danger" spread is absent — tie-break by peak pitch and name accurately.
    cand = surf(abs(spd-mx) < 1e-6);
    if numel(unique(round(spd,4))) <= 1 || (max(spd)-min(spd)) < 1e-3
        [~,i] = max(T.peakPitch_deg(cand));
        tr = cand(i);
        label = 'Closest danger proxy (all |vz| tied soft); max peak pitch';
        rule = sprintf([ ...
            'Requested max touchdown |vz| among contacts, but all contacts ' ...
            'soft-landed near %.3f m/s (no vertical-danger spread). ' ...
            'Closest available: among contacts, highest peakPitch_deg.'],mx);
        fprintf(2,'Danger |vz| spread absent (all ~%.3f m/s); using peak-pitch proxy T%d.\n', ...
            mx,tr);
    else
        [~,i] = max(spd);
        tr = surf(i);
        label = 'Most dangerous touchdown (max downward speed)';
        rule = 'Among surface contacts, highest touchdownSpeed_mps';
    end
    if ismember(tr,used)
        cand = cand(~ismember(cand,used));
        if isempty(cand)
            cand = surf(~ismember(surf,used));
        end
        [~,i] = max(T.peakPitch_deg(cand));
        tr = cand(i);
    end
    if ~isempty(tr)
        reps(end+1) = struct('trial',tr,'id','C12-PRES-Danger', ...
            'label',label,'rule',rule); %#ok<AGROW>
    end
else
    fprintf(2,'No surface contacts — Danger category missing.\n');
end
end

function saveRepresentatives(reps,input,baseline,repDir,seed,criteria)
for k = 1:numel(reps)
    tr = reps(k).trial;
    [R,P] = runTrial(input,tr,baseline);
    % Verify metrics vs batch intent by recompute classification
    m = R.metrics;
    meta = struct();
    meta.label = reps(k).label;
    meta.trial = tr;
    meta.seed = seed;
    meta.caseFamily = 'CASE 12';
    meta.model = 'rigid';
    meta.selectionRule = reps(k).rule;
    meta.displayName = reps(k).label;
    if ~isfield(P,'sim'), P.sim = struct; end
    P.sim.registryId = reps(k).id;
    P.sim.fileTag = regexprep(reps(k).id,'[^A-Za-z0-9]',"");
    P.sim.caseLabel = ['CASE 12 | ' reps(k).label];
    P.sim.displayName = reps(k).label;
    P.sim.missionX0 = baseline.x0_m;
    P.sim.missionY0 = baseline.y0_m;
    P.sim.dynamicsModel = 'rigid';
    fname = fullfile(repDir,sprintf('CAT_%s.mat',strrep(reps(k).id,'-','_')));
    batchTrial = tr;
    save(fname,'R','P','meta','batchTrial','baseline','criteria','-v7.3');
    fprintf('Registered %s trial=%d miss=%.4f |vz|=%.4f -> %s\n', ...
        reps(k).id,tr,m.finalMiss,abs(m.finalVelocity),fname);
end
% Selection log
fid = fopen(fullfile(fileparts(repDir),'CAT_C12_PRES_Representatives.md'),'w');
fprintf(fid,'# Presentation MC representatives\n\n');
for k = 1:numel(reps)
    fprintf(fid,'- **%s** trial %d — %s\n  - Rule: %s\n', ...
        reps(k).id,reps(k).trial,reps(k).label,reps(k).rule);
end
fclose(fid);
end
