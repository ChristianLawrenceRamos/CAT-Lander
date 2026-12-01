% CAT_CASE456_SUPPLEMENT
% Disturbed-descent campaign. Original Cases 4-6 are
% not overwritten. Gains and mission flags are unchanged.
% The +10 deg pitch change at 400 m is a state
% perturbation, not a modeled torque.

clear;
clc;

outDir = fullfile('Results','Planar_Supplement');
if ~isfolder(outDir)
    mkdir(outDir);
end

P0 = CAT_PlanarConfigure(CAT_Parameters());
P0.failure.enabled = false;
runs = struct([]);

fprintf('Case 4 supplementary...\n');
runs = addRun(runs,'S4-REF','Undisturbed +/-8 deg', ...
    P0,emptyPerturb());
runs = addRun(runs,'S4-H','+10 deg at 400 m, +/-8 deg', ...
    P0,makePerturb(10,false,NaN,1));
runs = addRun(runs,'S4-R3','+10 deg at 400 m, +/-3 deg', ...
    P0,makePerturb(10,false,3,1));
runs = addRun(runs,'S4-L0','+10 deg at 400 m, gimbal locked', ...
    P0,makePerturb(10,true,NaN,1));

demand = metricOf(runs,'S4-H','maxGimbal_deg');
restricted = metricOf(runs,'S4-R3','commandSaturation_s');
locked = metricOf(runs,'S4-L0','maxCommand_deg');
fprintf('Healthy peak gimbal %.3f deg\n',demand);
fprintf('Restricted command saturation %.3f s\n',restricted);
fprintf('Locked peak command %.3f deg\n',locked);
if demand < 1 || restricted <= 0 || locked > 0.05
    save(fullfile(outDir,'CAT_Planar_Supplement_Partial.mat'),'runs');
    error(['Disturbed Cases S4 did not exercise the gimbal ' ...
        'constraint. The rest of the campaign was not run.']);
end

fprintf('Case 5 screening...\n');
screenAngles = [0 10 20 30];
screenRates = [0 10 20];
for a = screenAngles
    for w = screenRates
        runs = addInitial(runs,a,w,P0);
    end
end
runs = addInitial(runs,-10,0,P0);
runs = addInitial(runs,0,-10,P0);

if ~symmetryHolds(runs,10,0) || ~symmetryHolds(runs,0,10)
    save(fullfile(outDir,'CAT_Planar_Supplement_Partial.mat'),'runs');
    error('Pitch symmetry failed. Full grid was not run.');
end
if any([runs.massError_kg] > 0.01)
    save(fullfile(outDir,'CAT_Planar_Supplement_Partial.mat'),'runs');
    error('Mass conservation failed. Full grid was not run.');
end

fprintf('Case 5 full positive grid...\n');
for a = 0:5:30
    for w = 0:5:20
        runs = addInitial(runs,a,w,P0);
    end
end
for a = 5:5:30
    runs = addInitial(runs,-a,0,P0);
end
for w = 5:5:20
    runs = addInitial(runs,0,-w,P0);
end

fprintf('Case 6 supplementary...\n');
for loss = [0 20 30]
    for mode = 1:3
        if mode == 1
            id = sprintf('S6-L%02d-G8',loss);
            text = sprintf('%d%% loss, +/-8 deg',loss);
            pert = makePerturb(10,false,NaN,1-loss/100);
        elseif mode == 2
            id = sprintf('S6-L%02d-G3',loss);
            text = sprintf('%d%% loss, +/-3 deg',loss);
            pert = makePerturb(10,false,3,1-loss/100);
        else
            id = sprintf('S6-L%02d-G0',loss);
            text = sprintf('%d%% loss, locked',loss);
            pert = makePerturb(10,true,NaN,1-loss/100);
        end
        runs = addRun(runs,id,text,P0,pert);
    end
end

summary = runsSummary(runs);
writetable(summary,fullfile(outDir,'CAT_Planar_Supplement_Summary.csv'));
map = recoveryMap(summary);
writetable(map,fullfile(outDir,'CAT_Planar_RecoveryMap.csv'));
keep = ["S4-REF","S4-H","S4-R3","S4-L0", ...
    "S6-L00-G8","S6-L20-G3","S6-L30-G0"];
ids = strings(1,numel(runs));
for k = 1:numel(runs)
    ids(k) = string(runs(k).id);
end
representative = runs(ismember(ids,keep));
save(fullfile(outDir,'CAT_Planar_Supplement.mat'), ...
    'summary','map','representative','-v7.3');

fprintf('\nPLANAR SUPPLEMENT COMPLETE\n');
fprintf('Runs: %d\n',numel(runs));
fprintf('Mission successes: %d\n',sum([runs.missionSuccess]));

function runs = addInitial(runs,angleDeg,rateDeg,P)

id = sprintf('S5-A%+04d-W%+04d',angleDeg,rateDeg);
if any(arrayfun(@(r) strcmp(char(r.id),id),runs))
    return;
end
P.planar.x0(5) = angleDeg*pi/180;
P.planar.x0(6) = rateDeg*pi/180;
label = sprintf('Initial pitch %g deg, rate %g deg/s', ...
    angleDeg,rateDeg);
runs = addRun(runs,id,label,P,emptyPerturb());

end

function runs = addRun(runs,id,label,P,perturb)

fprintf('  %s\n',id);
R = CAT_PlanarRunV31(P,perturb);
s.id = string(id);
s.label = string(label);
s.flightTime_s = R.metrics.flightTime;
s.touchdownSpeed_mps = R.metrics.touchdownSpeed;
s.horizontalSpeed_mps = R.metrics.finalHorizontal;
s.downrange_m = R.metrics.finalDownrange;
s.finalPitch_deg = R.metrics.finalPitchDeg;
s.maxPitch_deg = R.metrics.maxPitchDeg;
s.maxGimbal_deg = R.metrics.maxGimbalDeg;
s.maxRaw_deg = R.metrics.maxRawDeg;
s.maxCommand_deg = max(abs(R.deltaCommand))*180/pi;
s.fuelUsed_kg = R.metrics.fuelUsed;
s.fuelRemaining_kg = R.metrics.fuelRemaining;
s.safeTouchdown = R.metrics.safeTouchdown;
s.reserveSatisfied = R.metrics.reserveSatisfied;
s.insideCorridor = R.metrics.insideCorridor;
s.missionSuccess = R.metrics.missionSuccess;
s.massError_kg = R.metrics.massError;
s.commandSaturation_s = R.metrics.commandSaturationTime;
s.rateSaturation_s = R.metrics.rateSaturationTime;
s.recoveryTime_s = R.metrics.recoveryTime;
s.perturbTime_s = R.perturbTime;
s.maxCommandDeg = s.maxCommand_deg;
if isempty(runs)
    runs = s;
else
    runs(end+1) = s; %#ok<AGROW>
end

end

function p = emptyPerturb

p.enabled = false;
p.altitude = NaN;
p.dTheta = 0;
p.lock = false;
p.gimbalLimit = NaN;
p.health = 1;

end

function p = makePerturb(angleDeg,lock,limitDeg,health)

p.enabled = true;
p.altitude = 400;
p.dTheta = angleDeg*pi/180;
p.lock = lock;
p.gimbalLimit = limitDeg*pi/180;
p.health = health;

end

function ok = symmetryHolds(runs,angleDeg,rateDeg)

p = findRun(runs,angleDeg,rateDeg);
n = findRun(runs,-angleDeg,-rateDeg);
ok = abs(p.fuelUsed_kg-n.fuelUsed_kg) < 0.05 && ...
    abs(p.downrange_m+n.downrange_m) < 0.01 && ...
    abs(p.finalPitch_deg+n.finalPitch_deg) < 0.05 && ...
    abs(p.touchdownSpeed_mps-n.touchdownSpeed_mps) < 0.001;

end

function value = metricOf(runs,id,fieldName)

value = [];
for k = 1:numel(runs)
    if strcmp(char(runs(k).id),id)
        value = runs(k).(fieldName);
        return;
    end
end
error('Run %s was not stored.',id);

end

function s = findRun(runs,angleDeg,rateDeg)

id = sprintf('S5-A%+04d-W%+04d',angleDeg,rateDeg);
for k = 1:numel(runs)
    if strcmp(char(runs(k).id),id)
        s = runs(k);
        return;
    end
end
error('Run %s was not stored.',id);

end

function T = runsSummary(runs)

T = struct2table(runs);
T.maxCommandDeg = [];

end

function map = recoveryMap(summary)

keep = startsWith(summary.id,'S5-');
S = summary(keep,:);
angle = nan(height(S),1);
rate = nan(height(S),1);
for k = 1:height(S)
    token = sscanf(char(S.id(k)),'S5-A%d-W%d');
    angle(k) = token(1);
    rate(k) = token(2);
end
map = table(angle,rate,S.missionSuccess,S.safeTouchdown, ...
    S.finalPitch_deg,S.downrange_m,S.maxGimbal_deg, ...
    S.recoveryTime_s,S.fuelUsed_kg,'VariableNames',{ ...
    'pitch_deg','pitchRate_deg_s','missionSuccess', ...
    'safeTouchdown','finalPitch_deg','downrange_m', ...
    'maxGimbal_deg','recoveryTime_s','fuelUsed_kg'});

end
