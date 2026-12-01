% CAT_CASE03 V1.6
% Low-propellant lunar descent.
% Dry mass remains 9,600 kg.
% Reserve requirement remains 360 kg absolute.
% Results are written only under Results/Case03_Propellant.

clear;
clc;
close all;

outDir = fullfile('Results','Case03_Propellant');

if ~isfolder(outDir)
    mkdir(outDir);
end

cases = {
    '3A',600
    '3B',300
    '3C',150
    };

detailed = struct([]);

for k = 1:size(cases,1)

    id = cases{k,1};
    propellant = cases{k,2};

    fprintf('\nCase %s, %g kg, powered termination...\n', ...
        id,propellant);

    Pstop = configurePropellant(propellant,false,id);
    Rstop = CAT_Simulate(Pstop);

    fprintf('Case %s, coast enabled...\n',id);

    P = configurePropellant(propellant,true,id);
    R = CAT_Simulate(P);

    item.id = id;
    item.propellant_kg = propellant;
    item.P = P;
    item.R = R;
    item.poweredStop = metricsOf(Rstop);
    item.summary = metricsOf(R);
    item.summary.initialPropellant_kg = propellant;

    if isempty(detailed)
        detailed = item;
    else
        detailed(end+1) = item; %#ok<AGROW>
    end

end

% A separate light vehicle guarantees an in-air
% depletion so the coast solution can be checked
% even if Cases 3A-3C still land under power.

Pcoast = configurePropellant(40,true,'COAST');
Rcoast = CAT_Simulate(Pcoast);

coastError = NaN;
coastChecked = false;
candidates = detailed;

extra.id = 'COAST';
extra.propellant_kg = 40;
extra.P = Pcoast;
extra.R = Rcoast;
extra.poweredStop = metricsOf(Rcoast);
extra.summary = metricsOf(Rcoast);
candidates(end+1) = extra;

for k = 1:numel(candidates)

    coast = candidates(k).R.ballisticCoast;

    if coast.active && isfinite(coast.impactVelocity)

        g = candidates(k).P.env.gMoon;
        h = coast.startAltitude;
        v = coast.startVelocity;
        tImpact = (v+sqrt(v^2+2*g*h))/g;
        vAnalytic = v-g*tImpact;
        coastError = abs(coast.impactVelocity-vAnalytic);

        assert(coastError < 1e-3, ...
            'Ballistic impact speed missed the analytic solution.');

        coastChecked = true;
        fprintf('[PASS] Coast impact error: %.3e m/s (%s)\n', ...
            coastError,candidates(k).id);
        break

    end

end

assert(coastChecked, ...
    'No case produced an in-air propellant depletion.');

%% MINIMUM PROPELLANT SWEEP

grid = (100:50:1200)';
sweep = repmat(emptySweep(),numel(grid),1);

for k = 1:numel(grid)

    fprintf('Sweep %g kg (%d/%d)\n', ...
        grid(k),k,numel(grid));

    P = configurePropellant(grid(k),true,'SWEEP');
    R = CAT_Simulate(P);
    sweep(k) = metricsOf(R);
    sweep(k).initialPropellant_kg = grid(k);

end

safeMass = grid(arrayfun(@(s) s.safeTouchdown,sweep));
successMass = grid(arrayfun(@(s) s.missionSuccess,sweep));

if isempty(safeMass)
    minSafe = NaN;
else
    minSafe = min(safeMass);
end

if isempty(successMass)
    minSuccess = NaN;
else
    minSuccess = min(successMass);
end

summary = struct2table([detailed.summary]);
writetable(summary,fullfile(outDir,'CAT_Case03_Summary.csv'));
writetable(struct2table(sweep), ...
    fullfile(outDir,'CAT_Case03_Sensitivity.csv'));

save(fullfile(outDir,'CAT_V16_Case03.mat'), ...
    'detailed','sweep','coastError','minSafe','minSuccess', ...
    'Rcoast','Pcoast');

plotCase03(detailed,sweep,outDir);

fprintf('\nCASE 03 COMPLETE\n');
fprintf('Minimum propellant for safe touchdown: %g kg\n',minSafe);
fprintf('Minimum propellant for safe touchdown and reserve: %g kg\n', ...
    minSuccess);

function P = configurePropellant(propellant,coast,id)

P = CAT_Parameters();
P.failure.enabled = false;
P.vehicle.dryMass = 9600;
P.vehicle.propellantMass = propellant;
P.vehicle.wetMass = 9600+propellant;
P.vehicle.reserveMass = 360;
P.initial.mass = P.vehicle.wetMass;
P.requirements.minPropellant = 360;
P.sim.continueAfterDepletion = coast;
P.sim.caseID = 3;
P.sim.fileTag = "Case"+string(id);
P.sim.caseLabel = sprintf( ...
    'CASE %s | %g kg PROPELLANT',id,propellant);

P.derived.lunarWeight = ...
    P.vehicle.wetMass*P.env.gMoon;
P.derived.thrustToWeight = ...
    P.engine.maxThrust/P.derived.lunarWeight;
P.derived.hoverThrottle = ...
    P.derived.lunarWeight/P.engine.maxThrust;

end

function s = metricsOf(R)

s.initialPropellant_kg = NaN;
s.flightTime_s = R.metrics.flightTime;
s.touchdownSpeed_mps = abs(R.metrics.finalVelocity);
s.finalAltitude_m = R.metrics.finalAltitude;
s.fuelUsed_kg = R.metrics.fuelUsed;
s.fuelRemaining_kg = R.metrics.fuelRemaining;
s.safeTouchdown = R.metrics.safeTouchdown;
s.reserveSatisfied = R.metrics.reserveSatisfied;
s.missionSuccess = R.metrics.missionSuccess;
s.touchdown = R.touchdown;
s.fuelDepleted = R.fuelDepleted;
s.ballisticCoast = R.metrics.ballisticCoast;
s.coastStartAltitude_m = R.ballisticCoast.startAltitude;
s.coastImpactSpeed_mps = abs(R.ballisticCoast.impactVelocity);

end

function s = emptySweep()

R = struct( ...
    'metrics',struct( ...
        'flightTime',NaN,'finalVelocity',NaN, ...
        'finalAltitude',NaN,'fuelUsed',NaN, ...
        'fuelRemaining',NaN,'safeTouchdown',false, ...
        'reserveSatisfied',false,'missionSuccess',false, ...
        'ballisticCoast',false), ...
    'touchdown',false, ...
    'fuelDepleted',false, ...
    'ballisticCoast',struct( ...
        'startAltitude',NaN,'impactVelocity',NaN));

s = metricsOf(R);

end

function plotCase03(detailed,sweep,outDir)

fig = figure('Visible','off','Color','w', ...
    'Position',[60 60 1100 760]);
tiledlayout(2,2,'Padding','compact');

colors = lines(numel(detailed));

nexttile;
hold on;
for k = 1:numel(detailed)
    plot(detailed(k).R.time,detailed(k).R.altitude, ...
        'Color',colors(k,:),'LineWidth',1.2, ...
        'DisplayName',detailed(k).id);
end
grid on;
xlabel('Time [s]');
ylabel('Altitude [m]');
title('Altitude');
legend('Location','northeast');

nexttile;
hold on;
for k = 1:numel(detailed)
    plot(detailed(k).R.time,detailed(k).R.velocity, ...
        'Color',colors(k,:),'LineWidth',1.2);
end
yline(-1,'r--');
yline(1,'r--');
grid on;
xlabel('Time [s]');
ylabel('Vertical velocity [m/s]');
title('Vertical velocity');

nexttile;
hold on;
for k = 1:numel(detailed)
    plot(detailed(k).R.time,detailed(k).R.fuel, ...
        'Color',colors(k,:),'LineWidth',1.2);
end
yline(360,'k--','360 kg reserve');
grid on;
xlabel('Time [s]');
ylabel('Propellant [kg]');
title('Propellant remaining');

nexttile;
mass = [sweep.initialPropellant_kg]';
speed = [sweep.touchdownSpeed_mps]';
safe = [sweep.safeTouchdown]';
plot(mass,speed,'b-o','LineWidth',1.1);
hold on;
plot(mass(safe),speed(safe),'go','MarkerFaceColor','g');
yline(1,'r--','1 m/s');
grid on;
xlabel('Initial propellant [kg]');
ylabel('Touchdown speed [m/s]');
title('Propellant sensitivity');

exportgraphics(fig,fullfile(outDir,'CAT_Case03_Overview.png'), ...
    'Resolution',140);
close(fig);

end
