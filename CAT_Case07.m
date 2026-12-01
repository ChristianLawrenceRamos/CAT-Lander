% CAT_CASE07 V1.6
% Reproducible Monte Carlo, seed 267.
% Generates all 1,000 input rows first and saves
% them before the first trial, so an interrupted
% run resumes on the same inputs.
%
% Set mcLimit before running to stop early.
% Example: mcLimit = 25; CAT_Case07

if ~exist('mcLimit','var') || isempty(mcLimit)
    mcLimit = 1000;
end

clc;

outDir = fullfile('Results','Case07_MonteCarlo');

if ~isfolder(outDir)
    mkdir(outDir);
end

progressFile = fullfile(outDir,'CAT_Case07_Progress.mat');
targetCount = 1000;
seed = 267;

if isfile(progressFile)

    loaded = load(progressFile);

    assert(loaded.seed == seed, ...
        'Progress file was not created with seed 267.');
    assert(loaded.targetCount == targetCount, ...
        'Progress file trial count does not match.');

    input = loaded.input;
    result = loaded.result;
    nDone = loaded.nDone;

    fprintf('Resuming Monte Carlo at trial %d.\n',nDone+1);

else

    rng(seed,'twister');

    input.altitude_m = 900+200*rand(targetCount,1);
    input.velocity_mps = -55+10*rand(targetCount,1);
    input.thrustCapacity = 0.90+0.10*rand(targetCount,1);

    result = emptyResult(targetCount);
    nDone = 0;
    save(progressFile,'input','result','nDone', ...
        'seed','targetCount');

    fprintf('Saved %d random inputs before the first trial.\n', ...
        targetCount);

end

nGoal = min(targetCount,max(0,round(mcLimit)));

for k = (nDone+1):nGoal

    P = CAT_Parameters();
    P.failure.enabled = false;
    P.sim.continueAfterDepletion = false;
    P.initial.altitude = input.altitude_m(k);
    P.initial.velocity = input.velocity_mps(k);
    P.initial.mass = P.vehicle.wetMass;
    P.engine.nominalHealth = input.thrustCapacity(k);

    R = CAT_Simulate(P);

    result.flightTime_s(k) = R.metrics.flightTime;
    result.touchdownSpeed_mps(k) = abs(R.metrics.finalVelocity);
    result.fuelUsed_kg(k) = R.metrics.fuelUsed;
    result.fuelRemaining_kg(k) = R.metrics.fuelRemaining;
    result.safeTouchdown(k) = R.metrics.safeTouchdown;
    result.reserveSatisfied(k) = R.metrics.reserveSatisfied;
    result.missionSuccess(k) = R.metrics.missionSuccess;
    result.saturationTime_s(k) = R.metrics.saturationTime;
    result.peakThrottle(k) = R.metrics.peakThrottle;
    result.touchdown(k) = R.touchdown;
    result.runtime_s(k) = NaN;

    nDone = k;

    if mod(k,20) == 0 || k == nGoal
        save(progressFile,'input','result','nDone', ...
            'seed','targetCount');
        fprintf('Monte Carlo progress: %d / %d\n',k,nGoal);
    end

end

report = monteCarloReport(input,result,nDone);
save(fullfile(outDir,'CAT_Case07_Report.mat'), ...
    'report','input','result','nDone','seed','targetCount');

writetable(report.trials, ...
    fullfile(outDir,'CAT_Case07_Trials.csv'));
writetable(report.intervals, ...
    fullfile(outDir,'CAT_Case07_Intervals.csv'));

plotMonteCarlo(result,nDone,outDir);

fprintf('\nMONTE CARLO COMPLETE THROUGH TRIAL %d\n',nDone);
fprintf('Mission success: %.2f %%\n', ...
    100*report.missionRate);

function result = emptyResult(n)

result.flightTime_s = nan(n,1);
result.touchdownSpeed_mps = nan(n,1);
result.fuelUsed_kg = nan(n,1);
result.fuelRemaining_kg = nan(n,1);
result.safeTouchdown = false(n,1);
result.reserveSatisfied = false(n,1);
result.missionSuccess = false(n,1);
result.saturationTime_s = nan(n,1);
result.peakThrottle = nan(n,1);
result.touchdown = false(n,1);
result.runtime_s = nan(n,1);

end

function report = monteCarloReport(input,result,nDone)

k = (1:nDone)';
z = 1.96;

trials = table(k, ...
    input.altitude_m(k), ...
    input.velocity_mps(k), ...
    input.thrustCapacity(k), ...
    result.flightTime_s(k), ...
    result.touchdownSpeed_mps(k), ...
    result.fuelUsed_kg(k), ...
    result.fuelRemaining_kg(k), ...
    result.safeTouchdown(k), ...
    result.reserveSatisfied(k), ...
    result.missionSuccess(k), ...
    result.saturationTime_s(k), ...
    result.peakThrottle(k), ...
    'VariableNames',{ ...
        'Trial','Altitude_m','Velocity_mps','ThrustCapacity', ...
        'FlightTime_s','TouchdownSpeed_mps','FuelUsed_kg', ...
        'FuelRemaining_kg','SafeTouchdown','ReserveSatisfied', ...
        'MissionSuccess','SaturationTime_s','PeakThrottle'});

names = { ...
    'Safe touchdown'
    'Reserve compliance'
    'Mission success'
    'Throttle saturation occurred'
    };

values = [ ...
    mean(result.safeTouchdown(k))
    mean(result.reserveSatisfied(k))
    mean(result.missionSuccess(k))
    mean(result.saturationTime_s(k) > 0)
    ];

low = zeros(4,1);
high = zeros(4,1);

for i = 1:4
    [low(i),high(i)] = wilson(values(i),nDone,z);
end

fuelMean = mean(result.fuelUsed_kg(k));
fuelStd = std(result.fuelUsed_kg(k));
fuelHalf = z*fuelStd/sqrt(nDone);

intervals = table(string(names),values,low,high, ...
    'VariableNames',{ ...
        'Metric','Estimate','Lower95','Upper95'});

fuelRow = table("Fuel used [kg]",fuelMean, ...
    fuelMean-fuelHalf,fuelMean+fuelHalf, ...
    'VariableNames',intervals.Properties.VariableNames);

intervals = [intervals;fuelRow];

report.trials = trials;
report.intervals = intervals;
report.missionRate = values(3);
report.count = nDone;

end

function [low,high] = wilson(p,n,z)

if n == 0
    low = NaN;
    high = NaN;
    return
end

p = min(max(p,0),1);
denom = 1+z^2/n;
center = (p+z^2/(2*n))/denom;
half = z*sqrt(p*(1-p)/n+z^2/(4*n^2))/denom;
low = max(0,center-half);
high = min(1,center+half);

end

function plotMonteCarlo(result,nDone,outDir)

k = 1:nDone;

fig = figure('Visible','off','Color','w', ...
    'Position',[80 80 1000 420]);
tiledlayout(1,2,'Padding','compact');

nexttile;
histogram(result.touchdownSpeed_mps(k),30);
xline(1,'r--','1 m/s');
xlabel('Touchdown speed [m/s]');
ylabel('Trials');
title('Touchdown speed');
grid on;

nexttile;
histogram(result.fuelUsed_kg(k),30);
xlabel('Fuel used [kg]');
ylabel('Trials');
title('Fuel consumption');
grid on;

exportgraphics(fig,fullfile(outDir,'CAT_Case07_Distributions.png'), ...
    'Resolution',140);
close(fig);

end
