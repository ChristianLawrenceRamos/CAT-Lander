% CAT_CASE07B_CLOSEOUT
% Checks the finished seed-268 campaign and re-simulates
% a few stored-input trials. Does not redraw the inputs.

clear;
clc;

outDir = fullfile('Results','Case07B_Stress');
S = load(fullfile(outDir,'CAT_Case07B_Report.mat'));
input = S.input;
result = S.result;
n = S.nDone;

rows = {};
rows = add(rows,'Case 7B trial count','count',n,1000,0);
rows = add(rows,'Case 7B seed','count',S.seed,268,0);

massErr = abs(result.fuelUsed_kg + result.fuelRemaining_kg ...
    - input.propellant_kg);
rows = add(rows,'Case 7B propellant closure','kg', ...
    max(massErr),0,0.01);

missionMismatch = nnz(result.missionSuccess ~= ...
    (result.safeTouchdown & result.reserveSatisfied));
rows = add(rows,'Case 7B mission flag identity','count', ...
    missionMismatch,0,0);

safeFromSpeed = result.touchdown & ...
    (result.touchdownSpeed_mps <= 1);
rows = add(rows,'Case 7B safe flag identity','count', ...
    nnz(result.safeTouchdown ~= safeFromSpeed),0,0);

reserveFromFuel = result.fuelRemaining_kg >= 360;
rows = add(rows,'Case 7B reserve flag identity','count', ...
    nnz(result.reserveSatisfied ~= reserveFromFuel),0,0);

rows = add(rows,'Case 7B trials without touchdown','count', ...
    nnz(~result.touchdown),0,0);
rows = add(rows,'Case 7B coast without depletion','count', ...
    nnz(result.coast & ~result.fuelDepleted),0,0);

boundErr = nnz(~( ...
    input.altitude_m >= 800 & input.altitude_m <= 1200 & ...
    input.velocity_mps >= -65 & input.velocity_mps <= -40 & ...
    input.thrustLoss >= 0 & input.thrustLoss <= 0.35 & ...
    input.failureAltitude_m >= 100 & ...
    input.failureAltitude_m <= 700 & ...
    input.propellant_kg >= 150 & input.propellant_kg <= 2400 & ...
    input.failureAltitude_m < input.altitude_m));
rows = add(rows,'Case 7B input bound violations','count', ...
    boundErr,0,0);

success = find(result.missionSuccess);
[~,iMed] = min(abs(result.flightTime_s(success) - ...
    median(result.flightTime_s(success))));
unsafe = find(~result.safeTouchdown);
[~,iFast] = max(result.touchdownSpeed_mps(unsafe));
depleted = find(result.fuelDepleted);
[~,iDep] = max(result.touchdownSpeed_mps(depleted));
reserveOnly = find(result.safeTouchdown & ~result.reserveSatisfied);
[~,iRes] = min(abs(result.fuelRemaining_kg(reserveOnly)-360));
noFailure = find(~result.failure);

roles = { ...
    'Typical mission success', success(iMed)
    'Fastest unsafe touchdown', unsafe(iFast)
    'Fastest depleted coast', depleted(iDep)
    'Marginal reserve shortfall', reserveOnly(iRes)
    };
if ~isempty(noFailure)
    roles(end+1,:) = {'Failure altitude not reached', noFailure(1)}; %#ok<AGROW>
end

repDir = fullfile(outDir,'Representatives');
if ~isfolder(repDir)
    mkdir(repDir);
end

repRows = cell(size(roles,1),8);
fig = figure('Visible','off','Color',[0.07 0.08 0.10], ...
    'Position',[60 60 1100 640]);
tl = tiledlayout(fig,1,2,'Padding','compact');
axA = nexttile(tl);
axV = nexttile(tl);
hold(axA,'on');
hold(axV,'on');
colors = [ ...
    0.45 0.85 0.55
    0.95 0.40 0.30
    0.95 0.75 0.30
    0.45 0.70 0.95
    0.80 0.55 0.95];

maxReplay = 0;
for r = 1:size(roles,1)
    id = roles{r,2};
    P = configureTrial(input,id);
    R = CAT_Simulate(P);
    speedErr = abs(abs(R.metrics.finalVelocity) - ...
        result.touchdownSpeed_mps(id));
    fuelErr = abs(R.metrics.fuelUsed - result.fuelUsed_kg(id));
    timeErr = abs(R.metrics.flightTime - result.flightTime_s(id));
    maxReplay = max(maxReplay,max([speedErr,fuelErr,timeErr]));
    rows = add(rows, ...
        sprintf('Case 7B trial %d replay speed',id), ...
        'm/s',speedErr,0,1e-6);
    rows = add(rows, ...
        sprintf('Case 7B trial %d replay fuel',id), ...
        'kg',fuelErr,0,1e-4);
    rows = add(rows, ...
        sprintf('Case 7B trial %d replay time',id), ...
        's',timeErr,0,1e-6);
    tag = sprintf('CAT_7B_Trial%04d',id);
    role = string(roles{r,1});
    save(fullfile(repDir,[tag '.mat']),'R','P','id','role','-v7.3');
    plot(axA,R.time,R.altitude,'Color',colors(r,:),'LineWidth',1.3);
    plot(axV,R.time,R.velocity,'Color',colors(r,:),'LineWidth',1.3);
    repRows(r,:) = {role,id, ...
        input.altitude_m(id),input.velocity_mps(id), ...
        input.thrustLoss(id),input.failureAltitude_m(id), ...
        input.propellant_kg(id), ...
        sprintf('speed %.6g m/s, fuel left %.6g kg, coast %d', ...
        result.touchdownSpeed_mps(id), ...
        result.fuelRemaining_kg(id),result.coast(id))};
end

rows = add(rows,'Case 7B largest replay mismatch','mixed', ...
    maxReplay,0,1e-4);

set([axA axV],'Color',[0.11 0.12 0.15],'XColor','w','YColor','w', ...
    'GridColor',[0.4 0.4 0.45],'GridAlpha',0.35);
grid(axA,'on');
grid(axV,'on');
xlabel(axA,'Time [s]','Color','w');
ylabel(axA,'Altitude [m]','Color','w');
xlabel(axV,'Time [s]','Color','w');
ylabel(axV,'Vertical velocity [m/s]','Color','w');
title(axA,'Stored-input replays','Color','w');
title(axV,'Negative is downward','Color','w');
legend(axA,string(roles(:,1)),'TextColor','w', ...
    'Color',[0.11 0.12 0.15],'Location','northeast');
exportgraphics(fig,fullfile(outDir,'CAT_Case07B_Representatives.png'), ...
    'Resolution',160,'BackgroundColor',[0.07 0.08 0.10]);
savefig(fig,fullfile(outDir,'CAT_Case07B_Representatives.fig'));
pres = fullfile('Results','V31_Presentation');
if ~isfolder(pres)
    mkdir(pres);
end
exportgraphics(fig,fullfile(pres,'05b_RepresentativeTrajectories.png'), ...
    'Resolution',160,'BackgroundColor',[0.07 0.08 0.10]);
savefig(fig,fullfile(pres,'05b_RepresentativeTrajectories.fig'));
close(fig);

T = cell2table(rows,'VariableNames', ...
    {'Check','Unit','Measured','Reference','Error','Tolerance','Pass'});
writetable(T,fullfile(outDir,'CAT_Case07B_Integrity.csv'));
rep = cell2table(repRows,'VariableNames', ...
    {'Role','Trial','Altitude_m','Velocity_mps','ThrustLoss', ...
    'FailureAltitude_m','Propellant_kg','Outcome'});
writetable(rep,fullfile(outDir,'CAT_Case07B_Representatives.csv'));
writetable(rep,fullfile(pres,'05b_RepresentativeTrajectories.csv'));

verFile = 'CAT_V31_VERIFICATION.csv';
existing = readtable(verFile,'TextType','string');
if ~any(startsWith(existing.Check,'Case 7B trial count'))
    writetable(T,verFile,'WriteMode','append');
end

fprintf('CASE 7B CLOSEOUT %d / %d\n',sum(T.Pass),height(T));
fprintf('Depleted %d, coast %d, failure inactive %d.\n', ...
    nnz(result.fuelDepleted),nnz(result.coast),nnz(~result.failure));
fprintf('Success speed min %.6g median %.6g max %.6g m/s.\n', ...
    min(result.touchdownSpeed_mps(success)), ...
    median(result.touchdownSpeed_mps(success)), ...
    max(result.touchdownSpeed_mps(success)));
disp(rep);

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
P.initial.mass = P.vehicle.wetMass;
P.vehicle.reserveMass = 360;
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

function rows = add(rows,name,unit,measured,reference,tolerance)

err = abs(measured-reference);
rows(end+1,:) = {string(name),string(unit),measured,reference, ...
    err,tolerance,err <= tolerance};

end
