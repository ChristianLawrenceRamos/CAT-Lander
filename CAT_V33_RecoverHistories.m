function CAT_V33_RecoverHistories()
% CAT_V33_RECOVERHISTORIES
% Targeted regeneration of missing Case 5/6 representative
% trajectories using the original planar supplement solver.
% Does not rerun the full Monte Carlo or full grids.
% Saves under Results\V33_Recovered and compares to the
% stored Planar_Supplement summary CSV.

outDir = fullfile('Results','V33_Recovered');
trajDir = fullfile(outDir,'Trajectories');
if ~isfolder(trajDir)
    mkdir(trajDir);
end

summaryFile = fullfile('Results','Planar_Supplement', ...
    'CAT_Planar_Supplement_Summary.csv');
assert(isfile(summaryFile), ...
    'Missing planar supplement summary: %s',summaryFile);
S = readtable(summaryFile);

P0 = CAT_PlanarConfigure(CAT_Parameters());
P0.failure.enabled = false;

specs = recoverySpecs();
rows = {};

for k = 1:numel(specs)
    spec = specs(k);
    fprintf('Recovering %s...\n',spec.id);
    P = P0;
    if isfield(spec,'pitch0') && isfinite(spec.pitch0)
        P.planar.x0(5) = spec.pitch0*pi/180;
        P.planar.x0(6) = spec.rate0*pi/180;
    end
    R = CAT_PlanarRunV31(P,spec.perturb);
    P.sim.registryId = spec.id;
    P.sim.fileTag = regexprep(spec.id,'[^A-Za-z0-9_]','');
    P.sim.caseLabel = spec.label;

    file = fullfile(trajDir,sprintf('CAT_%s.mat',spec.id));
    save(file,'R','P','-v7.3');

    cmp = compareToSummary(S,spec.id,R);
    rows(end+1,:) = {string(spec.id),string(spec.family), ...
        string(spec.label),string(file), ...
        cmp.flightTime_s,cmp.fuelUsed_kg,cmp.touchdownSpeed_mps, ...
        cmp.downrange_m,cmp.maxPitch_deg,cmp.missionSuccess, ...
        cmp.maxAbsRelError,cmp.pass}; %#ok<AGROW>
    fprintf('  max abs/rel metric error: %.3e  pass=%d\n', ...
        cmp.maxAbsRelError,cmp.pass);
end

T = cell2table(rows,'VariableNames',{ ...
    'ID','Family','Label','File', ...
    'FlightTimeErr','FuelUsedErr','TouchdownErr', ...
    'DownrangeErr','MaxPitchErr','MissionSuccessMatch', ...
    'MaxAbsRelError','Pass'});
writetable(T,fullfile(outDir,'CAT_V33_Recovery_Compare.csv'));
disp(T);
fprintf('RECOVERY %d / %d matched stored summaries\n', ...
    sum(T.Pass),height(T));
if ~all(T.Pass)
    warning('One or more recovered trajectories diverge from the CSV.');
end

end

function specs = recoverySpecs()

% Case 5 representatives from recovery map / summary
list = {
    {'S5-A+010-W+000','Case05','CASE 5 | INITIAL PITCH +10 DEG',10,0,emptyPerturb()}
    {'S5-A-010-W+000','Case05','CASE 5 | INITIAL PITCH -10 DEG',-10,0,emptyPerturb()}
    {'S5-A+000-W+010','Case05','CASE 5 | INITIAL RATE +10 DEG/S',0,10,emptyPerturb()}
    {'S5-A+000-W-010','Case05','CASE 5 | INITIAL RATE -10 DEG/S',0,-10,emptyPerturb()}
    {'S5-A+030-W+020','Case05','CASE 5 | HIGH ATTITUDE EXCURSION',30,20,emptyPerturb()}
    {'S5-A+020-W+020','Case05','CASE 5 | ACTUATOR SATURATION',20,20,emptyPerturb()}
    {'S6-L20-G8','Case06','CASE 6 | 20% LOSS HEALTHY GIMBAL',NaN,NaN,makePerturb(10,false,NaN,0.80)}
    {'S6-L20-G3','Case06','CASE 6 | 20% LOSS RESTRICTED GIMBAL',NaN,NaN,makePerturb(10,false,3,0.80)}
    {'S6-L30-G8','Case06','CASE 6 | 30% LOSS UNSAFE TOUCHDOWN',NaN,NaN,makePerturb(10,false,NaN,0.70)}
    {'S6-L30-G0','Case06','CASE 6 | 30% LOSS LOCKED GIMBAL',NaN,NaN,makePerturb(10,true,NaN,0.70)}
    };
specs = repmat(spec('','','',NaN,NaN,emptyPerturb()),numel(list),1);
for k = 1:numel(list)
    a = list{k};
    specs(k) = spec(a{1},a{2},a{3},a{4},a{5},a{6});
end

end

function s = spec(id,family,label,pitch0,rate0,perturb)

s.id = id;
s.family = family;
s.label = label;
s.pitch0 = pitch0;
s.rate0 = rate0;
s.perturb = perturb;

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

function cmp = compareToSummary(S,id,R)

row = S(strcmp(string(S.id),string(id)),:);
if isempty(row)
    error('Summary does not contain %s',id);
end
M = R.metrics;
cmp.flightTime_s = abs(M.flightTime - row.flightTime_s(1));
cmp.fuelUsed_kg = abs(M.fuelUsed - row.fuelUsed_kg(1));
cmp.touchdownSpeed_mps = abs(M.touchdownSpeed - row.touchdownSpeed_mps(1));
cmp.downrange_m = abs(M.finalDownrange - row.downrange_m(1));
cmp.maxPitch_deg = abs(M.maxPitchDeg - row.maxPitch_deg(1));
cmp.missionSuccess = double(logical(M.missionSuccess) == logical(row.missionSuccess(1)));
errs = [cmp.flightTime_s/max(abs(row.flightTime_s(1)),1), ...
    cmp.fuelUsed_kg/max(abs(row.fuelUsed_kg(1)),1), ...
    cmp.touchdownSpeed_mps/max(abs(row.touchdownSpeed_mps(1)),1), ...
    cmp.downrange_m/max(abs(row.downrange_m(1)),1), ...
    cmp.maxPitch_deg/max(abs(row.maxPitch_deg(1)),1)];
cmp.maxAbsRelError = max(errs);
% Tight absolute floors for near-zero downrange cases
cmp.pass = cmp.flightTime_s < 1e-4 && ...
    cmp.fuelUsed_kg < 1e-4 && ...
    cmp.touchdownSpeed_mps < 1e-4 && ...
    cmp.downrange_m < 1e-3 && ...
    cmp.maxPitch_deg < 1e-4 && ...
    cmp.missionSuccess == 1;

end
