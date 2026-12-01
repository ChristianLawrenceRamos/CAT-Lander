% CAT_CASE07B
% Stress Monte Carlo, separate from the seed-267
% Case 7A campaign. Seed 268 is fixed.
% Ranges are hypothetical uncertainty bounds, not
% measured failure probabilities.
%
% Altitude uniform 800-1200 m
% Vertical velocity uniform -65 to -40 m/s
% Thrust loss uniform 0-35 percent, applied at
% Failure altitude uniform 100-700 m
% Initial propellant uniform 150-2400 kg
% Dry mass 9600 kg. Reserve 360 kg. Coast enabled.
%
% mcLimit = 50 runs the pilot. mcLimit = 1000 continues
% on the saved inputs. Do not delete the progress file.

if ~exist('mcLimit','var') || isempty(mcLimit)
    mcLimit = 50;
end

outDir = fullfile('Results','Case07B_Stress');
if ~isfolder(outDir)
    mkdir(outDir);
end

progressFile = fullfile(outDir,'CAT_Case07B_Progress.mat');
targetCount = 1000;
seed = 268;

if isfile(progressFile)
    loaded = load(progressFile);
    assert(loaded.seed == seed, ...
        'Case 7B progress file is not seed 268.');
    assert(loaded.targetCount == targetCount);
    input = loaded.input;
    result = loaded.result;
    nDone = loaded.nDone;
    fprintf('Resuming Case 7B at trial %d.\n',nDone+1);
else
    rng(seed,'twister');
    input.altitude_m = 800+400*rand(targetCount,1);
    input.velocity_mps = -65+25*rand(targetCount,1);
    input.thrustLoss = 0.35*rand(targetCount,1);
    input.failureAltitude_m = 100+600*rand(targetCount,1);
    input.propellant_kg = 150+2250*rand(targetCount,1);
    result = emptyResult(targetCount);
    nDone = 0;
    save(progressFile,'input','result','nDone', ...
        'seed','targetCount');
    fprintf('Saved %d Case 7B inputs before trial 1.\n', ...
        targetCount);
end

assert(all(input.altitude_m >= 800 & input.altitude_m <= 1200));
assert(all(input.velocity_mps >= -65 & input.velocity_mps <= -40));
assert(all(input.thrustLoss >= 0 & input.thrustLoss <= 0.35));
assert(all(input.failureAltitude_m >= 100 & ...
    input.failureAltitude_m <= 700));
assert(all(input.propellant_kg >= 150 & ...
    input.propellant_kg <= 2400));
assert(all(input.failureAltitude_m < input.altitude_m));

nGoal = min(targetCount,max(0,round(mcLimit)));

for k = (nDone+1):nGoal
    P = configureTrial(input,k);
    R = CAT_Simulate(P);
    result.flightTime_s(k) = R.metrics.flightTime;
    result.touchdownSpeed_mps(k) = abs(R.metrics.finalVelocity);
    result.fuelUsed_kg(k) = R.metrics.fuelUsed;
    result.fuelRemaining_kg(k) = R.metrics.fuelRemaining;
    result.safeTouchdown(k) = R.metrics.safeTouchdown;
    result.reserveSatisfied(k) = R.metrics.reserveSatisfied;
    result.missionSuccess(k) = R.metrics.missionSuccess;
    result.saturationTime_s(k) = R.metrics.saturationTime;
    result.fuelDepleted(k) = R.fuelDepleted;
    result.coast(k) = R.ballisticCoast.active;
    result.failure(k) = R.failure.occurred;
    result.touchdown(k) = R.touchdown;
    nDone = k;
    if mod(k,10) == 0 || k == nGoal
        save(progressFile,'input','result','nDone', ...
            'seed','targetCount');
        fprintf('Case 7B progress: %d / %d\n',k,nGoal);
    end
end

report = makeReport(input,result,nDone);
save(fullfile(outDir,'CAT_Case07B_Report.mat'), ...
    'report','input','result','nDone','seed','targetCount');
writetable(report.trials,fullfile(outDir,'CAT_Case07B_Trials.csv'));
writetable(report.intervals,fullfile(outDir,'CAT_Case07B_Intervals.csv'));
writetable(report.classes,fullfile(outDir,'CAT_Case07B_Classes.csv'));
writetable(report.conditional, ...
    fullfile(outDir,'CAT_Case07B_Conditional.csv'));

fprintf('\nCASE 7B THROUGH TRIAL %d\n',nDone);
fprintf('Mission success: %.2f %%\n',100*report.missionRate);
fprintf('Safe touchdown: %.2f %%\n',100*report.safeRate);
fprintf('Depletion: %.2f %%\n',100*report.depletionRate);

function P = configureTrial(input,k)

propellant = input.propellant_kg(k);
P = CAT_Parameters();
P.failure.enabled = true;
P.failure.thrustLoss = input.thrustLoss(k);
P.failure.triggerAltitude = input.failureAltitude_m(k);
P.failure.healthAfter = 1-P.failure.thrustLoss;
P.failure.availableThrustAfter = ...
    P.failure.healthAfter*P.engine.maxThrust;
P.vehicle.dryMass = 9600;
P.vehicle.propellantMass = propellant;
P.vehicle.wetMass = 9600+propellant;
P.vehicle.reserveMass = 360;
P.initial.mass = P.vehicle.wetMass;
P.initial.altitude = input.altitude_m(k);
P.initial.velocity = input.velocity_mps(k);
P.requirements.minPropellant = 360;
P.sim.continueAfterDepletion = true;
P.derived.lunarWeight = P.vehicle.wetMass*P.env.gMoon;
P.derived.thrustToWeight = ...
    P.engine.maxThrust/P.derived.lunarWeight;
P.derived.hoverThrottle = ...
    P.derived.lunarWeight/P.engine.maxThrust;

end

function result = emptyResult(n)

result.flightTime_s = nan(n,1);
result.touchdownSpeed_mps = nan(n,1);
result.fuelUsed_kg = nan(n,1);
result.fuelRemaining_kg = nan(n,1);
result.safeTouchdown = false(n,1);
result.reserveSatisfied = false(n,1);
result.missionSuccess = false(n,1);
result.saturationTime_s = nan(n,1);
result.fuelDepleted = false(n,1);
result.coast = false(n,1);
result.failure = false(n,1);
result.touchdown = false(n,1);

end

function report = makeReport(input,result,nDone)

k = (1:nDone)';
z = 1.96;
safe = result.safeTouchdown(k);
reserve = result.reserveSatisfied(k);
mission = result.missionSuccess(k);
depleted = result.fuelDepleted(k);
sat = result.saturationTime_s(k) > 0;

trials = table(k,input.altitude_m(k),input.velocity_mps(k), ...
    input.thrustLoss(k),input.failureAltitude_m(k), ...
    input.propellant_kg(k),result.flightTime_s(k), ...
    result.touchdownSpeed_mps(k),result.fuelUsed_kg(k), ...
    result.fuelRemaining_kg(k),safe,reserve,mission, ...
    result.saturationTime_s(k),depleted,result.coast(k), ...
    result.failure(k),'VariableNames',{ ...
    'Trial','Altitude_m','Velocity_mps','ThrustLoss', ...
    'FailureAltitude_m','Propellant_kg','FlightTime_s', ...
    'TouchdownSpeed_mps','FuelUsed_kg','FuelRemaining_kg', ...
    'SafeTouchdown','ReserveSatisfied','MissionSuccess', ...
    'SaturationTime_s','FuelDepleted','Coast','FailureActivated'});

names = { ...
    'Safe touchdown'
    'Reserve compliance'
    'Mission success'
    'Propellant depletion'
    'Throttle saturation'
    'Failure activated'
    };
values = [mean(safe);mean(reserve);mean(mission); ...
    mean(depleted);mean(sat);mean(result.failure(k))];
low = zeros(6,1);
high = zeros(6,1);
for i = 1:6
    [low(i),high(i)] = wilson(values(i),nDone,z);
end
intervals = table(string(names),values,low,high, ...
    'VariableNames',{'Metric','Estimate','Lower95','Upper95'});

labels = { ...
    'Safe and reserve'
    'Unsafe touchdown only'
    'Reserve short only'
    'Unsafe and reserve short'
    'Depleted'
    'No surface contact'
    };
counts = [
    sum(safe & reserve)
    sum(~safe & reserve)
    sum(safe & ~reserve)
    sum(~safe & ~reserve & result.touchdown(k))
    sum(depleted)
    sum(~result.touchdown(k))
    ];
classes = table(string(labels),counts,counts/nDone, ...
    'VariableNames',{'Class','Count','Fraction'});

conditional = conditionTable(input,result,k);
report.trials = trials;
report.intervals = intervals;
report.classes = classes;
report.conditional = conditional;
report.missionRate = values(3);
report.safeRate = values(1);
report.depletionRate = values(4);
report.count = nDone;

end

function T = conditionTable(input,result,k)

names = { ...
    'Altitude','Velocity','Thrust loss', ...
    'Failure altitude','Propellant'};
cols = { ...
    input.altitude_m(k),input.velocity_mps(k), ...
    input.thrustLoss(k),input.failureAltitude_m(k), ...
    input.propellant_kg(k)};
fail = ~result.missionSuccess(k);
rows = cell(numel(names),1);
for i = 1:numel(names)
    med = median(cols{i});
    low = cols{i} <= med;
    rows{i} = {string(names{i}),med, ...
        mean(fail(low)),mean(fail(~low)),sum(low),sum(~low)};
end
T = cell2table(vertcat(rows{:}),'VariableNames',{ ...
    'Input','Median','FailureRateAtOrBelowMedian', ...
    'FailureRateAboveMedian','CountLow','CountHigh'});

end

function [low,high] = wilson(p,n,z)

p = min(max(p,0),1);
denom = 1+z^2/n;
center = (p+z^2/(2*n))/denom;
half = z*sqrt(p*(1-p)/n+z^2/(4*n^2))/denom;
low = max(0,center-half);
high = min(1,center+half);

end
