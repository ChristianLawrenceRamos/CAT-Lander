% CAT_CASE03_REFINE
% 1 kg brackets for the Case 3 boundaries.
% Does not overwrite Results\Case03_Propellant.

clear;
clc;

outDir = fullfile('Results','Case03_Refined');
if ~isfolder(outDir)
    mkdir(outDir);
end

safeGrid = (200:10:250)';
reserveGrid = (600:10:650)';

fprintf('Safe-boundary monotonicity screen...\n');
safeScreen = runGrid(safeGrid);
fprintf('Reserve-boundary monotonicity screen...\n');
reserveScreen = runGrid(reserveGrid);

safeMono = ismonotonic(safeScreen.safeTouchdown);
reserveMono = ismonotonic(reserveScreen.missionSuccess);

if ~safeMono || ~reserveMono
    save(fullfile(outDir,'CAT_Case03_Refined.mat'), ...
        'safeScreen','reserveScreen','safeMono','reserveMono');
    error(['Propellant response is not locally monotonic. ' ...
        'Bisection was not used.']);
end

fprintf('Bisecting safe touchdown...\n');
safeBracket = bisectFlag(200,250,'safeTouchdown');
fprintf('Bisecting mission compliance...\n');
missionBracket = bisectFlag(600,650,'missionSuccess');

boundaryMass = unique([
    safeBracket.low
    safeBracket.high
    missionBracket.low
    missionBracket.high
]);

fprintf('Convergence and conservation on the bracket edges...\n');
checks = convergeEdges(boundaryMass);

summary = [safeScreen; reserveScreen];
writetable(summary,fullfile(outDir,'CAT_Case03_Screen.csv'));
writetable(struct2table([safeBracket.trace missionBracket.trace]), ...
    fullfile(outDir,'CAT_Case03_Bisection.csv'));
writetable(checks,fullfile(outDir,'CAT_Case03_RefinedChecks.csv'));

fid = fopen(fullfile(outDir,'CAT_Case03_Boundaries.txt'),'w');
fprintf(fid,'Safe touchdown bracket: %g kg fails, %g kg passes.\n', ...
    safeBracket.low,safeBracket.high);
fprintf(fid,'Mission compliance bracket: %g kg fails, %g kg passes.\n', ...
    missionBracket.low,missionBracket.high);
fprintf(fid,'Dry mass 9600 kg. Reserve 360 kg. Coast enabled.\n');
fclose(fid);

plotBoundaries(summary,safeBracket,missionBracket,outDir);
save(fullfile(outDir,'CAT_Case03_Refined.mat'), ...
    'summary','safeBracket','missionBracket','checks', ...
    'safeMono','reserveMono');

fprintf('\nREFINED PROPPLANT BOUNDARIES\n');
fprintf('Safe: %g kg unsafe, %g kg safe.\n', ...
    safeBracket.low,safeBracket.high);
fprintf('Mission: %g kg fails, %g kg passes.\n', ...
    missionBracket.low,missionBracket.high);
fprintf('Checks passed: %d / %d\n',sum(checks.Pass),height(checks));

if ~all(checks.Pass)
    error('Refined propellant verification failed.');
end

function T = runGrid(masses)

n = numel(masses);
flightTime = nan(n,1);
speed = nan(n,1);
fuelLeft = nan(n,1);
safe = false(n,1);
reserve = false(n,1);
mission = false(n,1);
depleted = false(n,1);
coast = false(n,1);
impact = nan(n,1);

for k = 1:n
    R = fly(masses(k),0.01);
    flightTime(k) = R.metrics.flightTime;
    speed(k) = abs(R.metrics.finalVelocity);
    fuelLeft(k) = R.metrics.fuelRemaining;
    safe(k) = R.metrics.safeTouchdown;
    reserve(k) = R.metrics.reserveSatisfied;
    mission(k) = R.metrics.missionSuccess;
    depleted(k) = R.fuelDepleted;
    coast(k) = R.ballisticCoast.active;
    impact(k) = abs(R.ballisticCoast.impactVelocity);
    fprintf('  %g kg  speed %.3f  left %.3f  safe %d  mission %d\n', ...
        masses(k),speed(k),fuelLeft(k),safe(k),mission(k));
end

T = table(masses,flightTime,speed,fuelLeft,safe,reserve, ...
    mission,depleted,coast,impact,'VariableNames',{ ...
    'initialPropellant_kg','flightTime_s','touchdownSpeed_mps', ...
    'fuelRemaining_kg','safeTouchdown','reserveSatisfied', ...
    'missionSuccess','fuelDepleted','ballisticCoast', ...
    'coastImpactSpeed_mps'});

end

function out = bisectFlag(low,high,fieldName)

trace = struct('mass_kg',{},'value',{},'speed_mps',{}, ...
    'fuelRemaining_kg',{});
[lowR,trace] = remember(low,fieldName,trace);
[highR,trace] = remember(high,fieldName,trace);

if lowR.(fieldName) || ~highR.(fieldName)
    error('Bracket %g to %g does not change %s.', ...
        low,high,fieldName);
end

while high-low > 1
    mid = round((low+high)/2);
    if mid == low || mid == high
        break;
    end
    [midR,trace] = remember(mid,fieldName,trace);
    if midR.(fieldName)
        high = mid;
        highR = midR;
    else
        low = mid;
        lowR = midR;
    end
end

out.low = low;
out.high = high;
out.lowResult = lowR;
out.highResult = highR;
out.trace = trace;

end

function [M,trace] = remember(mass,fieldName,trace)

R = fly(mass,0.01);
M = R.metrics;
item.mass_kg = mass;
item.value = logical(M.(fieldName));
item.speed_mps = abs(M.finalVelocity);
item.fuelRemaining_kg = M.fuelRemaining;
if isempty(trace)
    trace = item;
else
    trace(end+1) = item; %#ok<AGROW>
end
fprintf('  probe %g kg  %s = %d\n',mass,fieldName,item.value);

end

function checks = convergeEdges(masses)

rows = {};
for i = 1:numel(masses)
    mass = masses(i);
    steps = [0.1 0.05 0.01 0.005];
    run = cell(1,numel(steps));
    for j = 1:numel(steps)
        run{j} = fly(mass,steps(j));
    end
    ref = run{end};
    for j = 1:numel(steps)
        R = run{j};
        timeError = abs(R.metrics.flightTime-ref.metrics.flightTime);
        speedError = abs(abs(R.metrics.finalVelocity) - ...
            abs(ref.metrics.finalVelocity));
        fuelError = abs(R.metrics.fuelUsed-ref.metrics.fuelUsed);
        sameSafe = R.metrics.safeTouchdown == ref.metrics.safeTouchdown;
        sameMission = R.metrics.missionSuccess == ref.metrics.missionSuccess;
        rows = addCheck(rows,mass,sprintf('step %.3f s',steps(j)), ...
            max([timeError/0.001,speedError/0.001,fuelError/0.01]), ...
            sameSafe && sameMission && timeError < 0.001 && ...
            speedError < 0.001 && fuelError < 0.01);
    end

    massError = abs(trapz(ref.time,ref.massFlow) - ...
        (ref.mass(1)-ref.mass(end)));
    integrated = trapz(ref.time,ref.thrust./ref.mass);
    rocket = ref.P.engine.exhaustVelocity * ...
        log(ref.mass(1)/ref.mass(end));
    deltaVError = abs(integrated-rocket);
    gravity = ref.P.env.gMoon*(ref.time(end)-ref.time(1));
    velocityError = abs((integrated-gravity) - ...
        (ref.velocity(end)-ref.velocity(1)));
    rows = addCheck(rows,mass,'mass conservation',massError, ...
        massError < 0.01);
    rows = addCheck(rows,mass,'delta-V consistency',deltaVError, ...
        deltaVError < 0.001);
    rows = addCheck(rows,mass,'velocity balance',velocityError, ...
        velocityError < 0.001);

    if ref.ballisticCoast.active
        g = ref.P.env.gMoon;
        h = ref.ballisticCoast.startAltitude;
        v = ref.ballisticCoast.startVelocity;
        tImpact = (v+sqrt(v^2+2*g*h))/g;
        vAnalytic = v-g*tImpact;
        coastError = abs(ref.ballisticCoast.impactVelocity-vAnalytic);
        rows = addCheck(rows,mass,'coast analytic impact', ...
            coastError,coastError < 1e-3);
        rows = addCheck(rows,mass,'depletion event before coast', ...
            double(ref.fuelDepleted),ref.fuelDepleted);
    end
end

checks = cell2table(rows,'VariableNames',{ ...
    'Propellant_kg','Check','Measured','Pass'});

end

function rows = addCheck(rows,mass,name,measured,pass)
rows(end+1,:) = {mass,string(name),measured,logical(pass)}; %#ok<AGROW>
end

function ok = ismonotonic(flag)
flag = logical(flag(:));
ok = all(diff(double(flag)) >= 0);
end

function R = fly(propellant,maxStep)

P = CAT_Parameters();
P.failure.enabled = false;
P.vehicle.dryMass = 9600;
P.vehicle.propellantMass = propellant;
P.vehicle.wetMass = 9600+propellant;
P.vehicle.reserveMass = 360;
P.initial.mass = P.vehicle.wetMass;
P.requirements.minPropellant = 360;
P.sim.continueAfterDepletion = true;
P.sim.dt = maxStep;
P.derived.lunarWeight = P.vehicle.wetMass*P.env.gMoon;
P.derived.thrustToWeight = P.engine.maxThrust/P.derived.lunarWeight;
P.derived.hoverThrottle = P.derived.lunarWeight/P.engine.maxThrust;
R = CAT_Simulate(P);
R.P = P;

end

function plotBoundaries(summary,safeBracket,missionBracket,outDir)

fig = figure('Visible','off','Color','w','Position',[80 80 980 420]);
tiledlayout(1,2,'Padding','compact');
nexttile;
hold on;
plot(summary.initialPropellant_kg,summary.touchdownSpeed_mps,'o-');
yline(1,'r--','1 m/s');
xline(safeBracket.low,':');
xline(safeBracket.high,':');
grid on;
xlabel('Initial propellant [kg]');
ylabel('Touchdown speed [m/s]');
title('Safe-touchdown screen');
nexttile;
hold on;
plot(summary.initialPropellant_kg,summary.fuelRemaining_kg,'o-');
yline(360,'r--','360 kg reserve');
xline(missionBracket.low,':');
xline(missionBracket.high,':');
grid on;
xlabel('Initial propellant [kg]');
ylabel('Propellant remaining [kg]');
title('Reserve screen');
exportgraphics(fig,fullfile(outDir,'CAT_Case03_Refined.png'), ...
    'Resolution',140);
savefig(fig,fullfile(outDir,'CAT_Case03_Refined.fig'));
close(fig);

end
