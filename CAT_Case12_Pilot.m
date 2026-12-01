function CAT_Case12_Pilot(varargin)
% CAT_CASE12_PILOT
% Seeded 3-D Monte Carlo pilot (Case 12).
% Inputs stay inside the verified rigid envelope used by Cases 8/9
% (lateral divert up to ~100 m, altitude ~1 km, |vz0|~50 m/s).
% Does not overwrite Cases 1-9. Tumble work remains separate (Case 13).
%
% Optional: CAT_Case12_Pilot('nTrials',40)

nTrials = 40;
if nargin >= 2
    for k = 1:2:numel(varargin)
        if strcmpi(varargin{k},'nTrials')
            nTrials = varargin{k+1};
        end
    end
end
nTrials = max(30,min(50,round(nTrials)));

seed = 1212;
outDir = fullfile('Results','V33_Experimental','Case12');
repDir = fullfile(outDir,'Representatives');
if ~isfolder(outDir), mkdir(outDir); end
if ~isfolder(repDir), mkdir(repDir); end

% --- Documented input ranges (uniform, verified-model envelope) ---
ranges = struct();
ranges.altitude_m = [900 1100];
ranges.velocity_mps = [-55 -45];
ranges.offsetR_m = [0 100];          % polar radius in pad plane
ranges.offsetAz_deg = [0 360];       % azimuth of lateral offset
ranges.pitch0_deg = [-5 5];
ranges.roll0_deg = [-5 5];
ranges.thrustCapacity = [0.90 1.00];
ranges.notes = [ ...
    'Envelope bounded by S8-REF (20,10), S8-R100 (~100 m divert), ' ...
    'S9 matched (20,10). Attitude starts kept small (|≤5 deg|); ' ...
    'large-angle tumble is Case 13 only.'];

progressFile = fullfile(outDir,'CAT_Case12_Progress.mat');
if isfile(progressFile)
    loaded = load(progressFile);
    assert(loaded.seed == seed,'Case 12 progress seed mismatch.');
    assert(loaded.targetCount == nTrials || loaded.nDone >= nTrials, ...
        'Case 12 progress nTrials mismatch — delete progress to reseed.');
    input = loaded.input;
    result = loaded.result;
    nDone = loaded.nDone;
    targetCount = loaded.targetCount;
    fprintf('Resuming Case 12 pilot at trial %d / %d (seed %d).\n', ...
        nDone+1,targetCount,seed);
else
    rng(seed,'twister');
    targetCount = nTrials;
    u = rand(targetCount,1);
    input.altitude_m = ranges.altitude_m(1) + diff(ranges.altitude_m)*u;
    u = rand(targetCount,1);
    input.velocity_mps = ranges.velocity_mps(1) + diff(ranges.velocity_mps)*u;
    u = rand(targetCount,1);
    input.offsetR_m = ranges.offsetR_m(1) + diff(ranges.offsetR_m)*u;
    u = rand(targetCount,1);
    input.offsetAz_deg = ranges.offsetAz_deg(1) + diff(ranges.offsetAz_deg)*u;
    u = rand(targetCount,1);
    input.pitch0_deg = ranges.pitch0_deg(1) + diff(ranges.pitch0_deg)*u;
    u = rand(targetCount,1);
    input.roll0_deg = ranges.roll0_deg(1) + diff(ranges.roll0_deg)*u;
    u = rand(targetCount,1);
    input.thrustCapacity = ranges.thrustCapacity(1) + ...
        diff(ranges.thrustCapacity)*u;
    input.x0_m = input.offsetR_m .* cosd(input.offsetAz_deg);
    input.y0_m = input.offsetR_m .* sind(input.offsetAz_deg);
    result = emptyResult(targetCount);
    nDone = 0;
    save(progressFile,'input','result','nDone','seed','targetCount','ranges');
    fprintf('Saved %d Case 12 inputs (seed %d) before first trial.\n', ...
        targetCount,seed);
end

for k = (nDone+1):targetCount
    try
        [R,P] = runTrial(input,k);
        result = storeTrial(result,k,R,false,'');
    catch ME
        result.solverFailed(k) = true;
        result.solverMessage{k} = ME.message;
        result.touchdownSpeed_mps(k) = nan;
        result.finalMiss_m(k) = nan;
        result.fuelRemaining_kg(k) = nan;
        result.peakPitch_deg(k) = nan;
        result.peakRoll_deg(k) = nan;
        result.safeTouchdown(k) = false;
        result.reserveSatisfied(k) = false;
        result.missionSuccess(k) = false;
        warning('CAT_Case12_Pilot:TrialFailed','Trial %d failed: %s',k,ME.message);
    end
    nDone = k;
    if mod(k,5) == 0 || k == targetCount
        save(progressFile,'input','result','nDone','seed','targetCount','ranges');
        fprintf('Case 12 progress: %d / %d\n',k,targetCount);
    end
end

% Tables
T = trialsTable(input,result,nDone);
writetable(T,fullfile(outDir,'CAT_Case12_Trials.csv'));
summary = summarizePilot(T,seed,ranges,nDone);
save(fullfile(outDir,'CAT_Case12_Report.mat'), ...
    'summary','input','result','nDone','seed','targetCount','ranges','T');
writeDoc(outDir,summary,ranges,seed,nDone);

% Register a few representative saved replays (do not touch Cases 1-9).
reps = pickRepresentatives(T);
for k = 1:numel(reps)
    idx = reps(k).trial;
    [R,P] = runTrial(input,idx); %#ok<ASGLU>
    meta = struct('label',reps(k).label,'trial',idx,'seed',seed, ...
        'caseFamily','CASE 12','model','rigid');
    if ~isfield(P,'sim'), P.sim = struct; end
    P.sim.registryId = sprintf('C12-T%04d',idx);
    P.sim.fileTag = sprintf('C12T%04d',idx);
    P.sim.caseLabel = ['CASE 12 | ' reps(k).label];
    P.sim.missionX0 = input.x0_m(idx);
    P.sim.missionY0 = input.y0_m(idx);
    P.sim.dynamicsModel = 'rigid';
    fname = fullfile(repDir,sprintf('CAT_C12_Trial%04d.mat',idx));
    save(fname,'R','P','meta','-v7.3');
    fprintf('Registered representative: %s (%s)\n',fname,reps(k).label);
end

fprintf('\nCASE 12 PILOT COMPLETE  seed=%d  n=%d\n',seed,nDone);
fprintf('Safe TD: %d  Reserve OK: %d  Mission: %d  Solver fail: %d\n', ...
    sum(result.safeTouchdown(1:nDone)),sum(result.reserveSatisfied(1:nDone)), ...
    sum(result.missionSuccess(1:nDone)),sum(result.solverFailed(1:nDone)));

end

function [R,P] = runTrial(input,k)

P = CAT_RigidConfigure(CAT_Parameters());
P.failure.enabled = false;
P.engine.nominalHealth = input.thrustCapacity(k);
P.initial.altitude = input.altitude_m(k);
P.initial.velocity = input.velocity_mps(k);
P.initial.mass = P.vehicle.wetMass;
P.rigid.x0(1) = input.x0_m(k);
P.rigid.x0(2) = input.y0_m(k);
P.rigid.x0(3) = input.altitude_m(k);
P.rigid.x0(6) = input.velocity_mps(k);
P.rigid.x0(7) = input.roll0_deg(k)*pi/180;
P.rigid.x0(8) = input.pitch0_deg(k)*pi/180;
P.rigid.x0(13) = P.initial.mass;
P.rigid.failureEnabled = false;
if ~isfield(P,'sim'), P.sim = struct; end
P.sim.dynamicsModel = 'rigid';
P.sim.missionX0 = input.x0_m(k);
P.sim.missionY0 = input.y0_m(k);
R = CAT_RigidSimulateV31(P);

end

function result = emptyResult(n)

result.touchdownSpeed_mps = nan(n,1);
result.finalMiss_m = nan(n,1);
result.fuelRemaining_kg = nan(n,1);
result.peakPitch_deg = nan(n,1);
result.peakRoll_deg = nan(n,1);
result.peakAttitude_deg = nan(n,1);
result.safeTouchdown = false(n,1);
result.reserveSatisfied = false(n,1);
result.missionSuccess = false(n,1);
result.solverFailed = false(n,1);
result.solverMessage = repmat({''},n,1);

end

function result = storeTrial(result,k,R,failed,msg)

result.solverFailed(k) = failed;
result.solverMessage{k} = msg;
if failed, return; end
result.touchdownSpeed_mps(k) = abs(R.metrics.finalVelocity);
result.finalMiss_m(k) = R.metrics.finalMiss;
result.fuelRemaining_kg(k) = R.metrics.fuelRemaining;
result.peakPitch_deg(k) = R.metrics.maxPitchDeg;
result.peakRoll_deg(k) = R.metrics.maxRollDeg;
result.peakAttitude_deg(k) = max(R.metrics.maxPitchDeg,R.metrics.maxRollDeg);
result.safeTouchdown(k) = logical(R.metrics.safeTouchdown);
result.reserveSatisfied(k) = logical(R.metrics.reserveSatisfied);
result.missionSuccess(k) = logical(R.metrics.missionSuccess);

end

function T = trialsTable(input,result,n)

T = table((1:n)', ...
    input.altitude_m(1:n),input.velocity_mps(1:n), ...
    input.x0_m(1:n),input.y0_m(1:n),input.offsetR_m(1:n), ...
    input.pitch0_deg(1:n),input.roll0_deg(1:n),input.thrustCapacity(1:n), ...
    result.touchdownSpeed_mps(1:n),result.finalMiss_m(1:n), ...
    result.fuelRemaining_kg(1:n),result.peakAttitude_deg(1:n), ...
    result.peakPitch_deg(1:n),result.peakRoll_deg(1:n), ...
    result.safeTouchdown(1:n),result.reserveSatisfied(1:n), ...
    result.missionSuccess(1:n),result.solverFailed(1:n), ...
    'VariableNames',{'trial','altitude_m','velocity_mps','x0_m','y0_m', ...
    'offsetR_m','pitch0_deg','roll0_deg','thrustCapacity', ...
    'touchdownSpeed_mps','finalMiss_m','fuelRemaining_kg', ...
    'peakAttitude_deg','peakPitch_deg','peakRoll_deg', ...
    'safeTouchdown','reserveSatisfied','missionSuccess','solverFailed'});

end

function s = summarizePilot(T,seed,ranges,n)

s.seed = seed;
s.n = n;
s.ranges = ranges;
s.nSafe = sum(T.safeTouchdown);
s.nReserve = sum(T.reserveSatisfied);
s.nMission = sum(T.missionSuccess);
s.nSolverFail = sum(T.solverFailed);
ok = ~T.solverFailed;
s.meanMiss = mean(T.finalMiss_m(ok),'omitnan');
s.meanVz = mean(T.touchdownSpeed_mps(ok),'omitnan');
s.meanPeakAtt = mean(T.peakAttitude_deg(ok),'omitnan');

end

function reps = pickRepresentatives(T)

ok = find(~T.solverFailed);
reps = struct('trial',{},'label',{});
if isempty(ok), return; end
% Typical-ish: median miss among safe touchdowns
safe = ok(T.safeTouchdown(ok));
if ~isempty(safe)
    [~,i] = min(abs(T.finalMiss_m(safe)-median(T.finalMiss_m(safe))));
    reps(end+1) = struct('trial',safe(i),'label','Typical safe divert'); %#ok<AGROW>
end
% Largest miss
[~,i] = max(T.finalMiss_m(ok));
reps(end+1) = struct('trial',ok(i),'label','Largest miss'); %#ok<AGROW>
% Highest peak attitude
[~,i] = max(T.peakAttitude_deg(ok));
reps(end+1) = struct('trial',ok(i),'label','Highest peak attitude'); %#ok<AGROW>
% Lowest thrust capacity among completed
[~,i] = min(T.thrustCapacity(ok));
reps(end+1) = struct('trial',ok(i),'label','Lowest thrust capacity'); %#ok<AGROW>
% Unique trials only
seen = [];
keep = false(size(reps));
for k = 1:numel(reps)
    if ~ismember(reps(k).trial,seen)
        keep(k) = true;
        seen(end+1) = reps(k).trial; %#ok<AGROW>
    end
end
reps = reps(keep);

end

function writeDoc(outDir,summary,ranges,seed,n)

fid = fopen(fullfile(outDir,'CAT_Case12_PILOT.md'),'w');
fprintf(fid,'# Case 12 — 3-D Monte Carlo pilot\n\n');
fprintf(fid,'Seed: **%d**  |  Trials: **%d**\n\n',seed,n);
fprintf(fid,'## Input ranges (uniform)\n');
fprintf(fid,'- altitude_m: [%.0f, %.0f]\n',ranges.altitude_m);
fprintf(fid,'- velocity_mps: [%.0f, %.0f]\n',ranges.velocity_mps);
fprintf(fid,'- offsetR_m: [%.0f, %.0f] (pad-plane polar)\n',ranges.offsetR_m);
fprintf(fid,'- offsetAz_deg: [%.0f, %.0f]\n',ranges.offsetAz_deg);
fprintf(fid,'- pitch0_deg / roll0_deg: [%.0f, %.0f]\n',ranges.pitch0_deg);
fprintf(fid,'- thrustCapacity: [%.2f, %.2f]\n\n',ranges.thrustCapacity);
fprintf(fid,'%s\n\n',ranges.notes);
fprintf(fid,'## Outcomes\n');
fprintf(fid,'- Safe touchdown: %d / %d\n',summary.nSafe,n);
fprintf(fid,'- Reserve satisfied: %d / %d\n',summary.nReserve,n);
fprintf(fid,'- Mission success: %d / %d\n',summary.nMission,n);
fprintf(fid,'- Solver failures: %d / %d (logged separately)\n',summary.nSolverFail,n);
fprintf(fid,'- Mean |vz| (ok): %.3f m/s\n',summary.meanVz);
fprintf(fid,'- Mean miss (ok): %.3f m\n',summary.meanMiss);
fprintf(fid,'- Mean peak attitude (ok): %.2f deg\n',summary.meanPeakAtt);
fprintf(fid,'\nTrial log: `CAT_Case12_Trials.csv`\n');
fclose(fid);

end
