
% CAT-LANDER V1.5
% AE 267 - Space Propulsion Systems
%
% CASE 2: PROPULSION FAILURE EXPERIMENTAL MATRIX
%
% 2A: 20% thrust loss at 800 m
% 2B: 20% thrust loss at 400 m
% 2C: 20% thrust loss at 100 m
% 2D: 30% thrust loss at 800 m
% 2E: 30% thrust loss at 400 m
% 2F: 30% thrust loss at 100 m
%
% Includes:
% - Automated failure simulations
% - Failure event verification
% - Segment-aware conservation checks
% - Numerical convergence study
% - Mission acceptance evaluation
% - Comparative engineering dashboards
% - MAT, CSV and PNG exports

clear;
clc;
close all;

%% 1. MASTER CONFIGURATION

P0 = CAT_Parameters();

testMatrix = P0.experiments.case2.matrix;

caseLabels = P0.experiments.case2.labels;

nCases = size(testMatrix,1);

runConvergence = true;

stepSizes = [0.1 0.05 0.01 0.005];

outputFolder = fullfile('Results','Case02_Batch');

if ~isfolder(outputFolder)
    mkdir(outputFolder);
end

fprintf('\n========================================\n');
fprintf(' CAT-LANDER V1.5 - CASE 2 BATCH STUDY\n');
fprintf('========================================\n\n');

fprintf('Number of experiments: %d\n',nCases);

fprintf('Convergence study enabled: %d\n', ...
    runConvergence);

%% 2. LOAD VERIFIED NOMINAL BASELINE

baselineFile = fullfile( ...
    'Results','CAT_V15_Case01_Regression.mat');

assert(isfile(baselineFile), ...
    'Verified nominal baseline not found.');

B = load(baselineFile,'P','R');

R0 = B.R;

assert(~B.P.failure.enabled, ...
    'Baseline must be nominal.');

assert(R0.metrics.missionSuccess, ...
    'Baseline did not satisfy mission requirements.');

assert(isequal(P0.initial,B.P.initial), ...
    'Initial conditions differ from baseline.');

assert(isequal(P0.engine,B.P.engine), ...
    'Engine parameters differ from baseline.');

assert(isequal(P0.guidance,B.P.guidance), ...
    'Guidance parameters differ from baseline.');

assert(isequal(P0.vehicle,B.P.vehicle), ...
    'Vehicle parameters differ from baseline.');

assert(isequal(P0.env,B.P.env), ...
    'Environment differs from baseline.');

assert(isequal(P0.requirements,B.P.requirements), ...
    'Requirements differ from baseline.');

%% 3. INITIALIZE RESULT STORAGE

Runs = cell(nCases,1);

Parameters = cell(nCases,1);

Summary = table();

Verification = table();

Convergence = table();

%% 4. EXECUTE EXPERIMENTAL MATRIX

batchTimer = tic;

for i = 1:nCases

    %% CONFIGURE EXPERIMENT

    P = P0;

    P.sim.caseID = 2;

    P.failure.enabled = true;

    P.failure.thrustLoss = testMatrix(i,1);

    P.failure.triggerAltitude = testMatrix(i,2);

    P.failure.permanent = true;

    P.failure.healthAfter = ...
        1-P.failure.thrustLoss;

    P.failure.availableThrustAfter = ...
        P.engine.maxThrust*P.failure.healthAfter;

    label = caseLabels(i);

    fprintf('\n========================================\n');
    fprintf(' RUNNING CASE %s\n',char(label));
    fprintf('========================================\n');

    fprintf('Thrust loss: %.1f %%\n', ...
        100*P.failure.thrustLoss);

    fprintf('Failure altitude: %.1f m\n', ...
        P.failure.triggerAltitude);

    fprintf('Available thrust: %.2f kN\n', ...
        P.failure.availableThrustAfter/1000);

    %% RUN SIMULATION

    caseTimer = tic;

    R = CAT_Simulate(P);

    runtime = toc(caseTimer);

    Runs{i} = R;

    Parameters{i} = P;

    %% VERIFY FAILURE EVENT

    V = verifyFailure(R,P,label);

    %% VERIFY NUMERICAL CONSERVATION

    C = conservationChecks(R,P);

    V.MassConservation = C.massPass;

    V.DeltaVConsistency = C.deltaVPass;

    V.VelocityBalance = C.velocityPass;

    V.MassError_kg = C.massError;

    V.DeltaVError_mps = C.deltaVError;

    V.VelocityError_mps = C.velocityError;

    %% NUMERICAL CONVERGENCE STUDY

    convergencePass = false;

    if runConvergence

        fprintf('Running convergence study...\n');

        [CT,convergencePass] = ...
            convergenceStudy(P,label,stepSizes);

        Convergence = [Convergence;CT];

    end

    V.ConvergencePerformed = runConvergence;

    V.ConvergencePass = convergencePass;

    V.AllChecksPassed = ...
        V.FailureDetected && ...
        V.SingleActivation && ...
        V.FailureAltitudeCorrect && ...
        V.FailureTimeValid && ...
        V.NominalHealthBefore && ...
        V.PermanentDegradation && ...
        V.CapacityCorrect && ...
        V.ThrustLimits && ...
        V.EventStateConsistent && ...
        V.TimeHistoryValid && ...
        V.ThrottleLimits && ...
        V.PropellantLimits && ...
        V.MassConservation && ...
        V.DeltaVConsistency && ...
        V.VelocityBalance && ...
        V.ConvergencePerformed && ...
        V.ConvergencePass;

    Verification = [Verification;V];

    %% RECORD FAILURE TRANSITION

    throttleBefore = NaN;
    throttleAfter = NaN;

    thrustBefore = NaN;
    thrustAfter = NaN;

    criticalLoss = NaN;

    if R.failure.occurred

        xf = [
            R.failure.altitude;
            R.failure.velocity;
            R.failure.mass
        ];

        [uBefore,GBefore] = CAT_Guidance( ...
            R.failure.time,xf,P, ...
            P.engine.nominalHealth);

        [uAfter,GAfter] = CAT_Guidance( ...
            R.failure.time,xf,P, ...
            P.failure.healthAfter);

        throttleBefore = 100*uBefore;

        throttleAfter = 100*uAfter;

        thrustBefore = GBefore.actualThrust;

        thrustAfter = GAfter.actualThrust;

        criticalLoss = 100*(1- ...
            GBefore.commandedThrust / ...
            (P.engine.maxThrust* ...
             P.engine.maxThrottle));

    end

    %% RECORD MISSION OUTCOME

    if R.metrics.missionSuccess

        outcome = "SUCCESS";

    elseif R.touchdown && ...
            ~R.metrics.safeTouchdown

        outcome = "UNSAFE TOUCHDOWN";

    elseif R.fuelDepleted

        outcome = "PROPELLANT DEPLETED";

    elseif R.touchdown && ...
            ~R.metrics.reserveSatisfied

        outcome = "RESERVE VIOLATION";

    else

        outcome = "TIMEOUT";

    end

    touchdownSpeed = NaN;

    if R.touchdown
        touchdownSpeed = abs(R.velocity(end));
    end

    %% CREATE SUMMARY ROW

    S = table( ...
        label, ...
        100*P.failure.thrustLoss, ...
        P.failure.triggerAltitude, ...
        R.failure.time, ...
        P.failure.availableThrustAfter/1000, ...
        R.metrics.flightTime, ...
        R.metrics.finalVelocity, ...
        touchdownSpeed, ...
        R.metrics.fuelUsed, ...
        R.metrics.fuelRemaining, ...
        R.metrics.reserveMargin, ...
        100*R.metrics.peakThrottle, ...
        100*R.metrics.peakRawThrottle, ...
        R.metrics.peakThrust/1000, ...
        R.metrics.peakThrustDeficit/1000, ...
        R.metrics.saturationTime, ...
        R.metrics.peakVelocityError, ...
        R.metrics.deliveredDeltaV, ...
        throttleBefore, ...
        throttleAfter, ...
        thrustBefore/1000, ...
        thrustAfter/1000, ...
        criticalLoss, ...
        R.touchdown, ...
        R.metrics.safeTouchdown, ...
        R.metrics.reserveSatisfied, ...
        R.metrics.missionSuccess, ...
        V.AllChecksPassed, ...
        outcome, ...
        runtime, ...
        'VariableNames',{ ...
        'Case', ...
        'ThrustLoss_pct', ...
        'FailureAltitude_m', ...
        'FailureTime_s', ...
        'AvailableThrust_kN', ...
        'FlightTime_s', ...
        'FinalVelocity_mps', ...
        'TouchdownSpeed_mps', ...
        'FuelUsed_kg', ...
        'FuelRemaining_kg', ...
        'ReserveMargin_kg', ...
        'PeakThrottle_pct', ...
        'PeakRawThrottle_pct', ...
        'PeakThrust_kN', ...
        'PeakThrustDeficit_kN', ...
        'SaturationTime_s', ...
        'PeakVelocityError_mps', ...
        'DeliveredDeltaV_mps', ...
        'ThrottleBefore_pct', ...
        'ThrottleAfter_pct', ...
        'ThrustBefore_kN', ...
        'ThrustAfter_kN', ...
        'CriticalLoss_pct', ...
        'TouchdownDetected', ...
        'SafeTouchdown', ...
        'ReserveSatisfied', ...
        'MissionSuccess', ...
        'VerificationPassed', ...
        'Outcome', ...
        'Runtime_s'});

    Summary = [Summary;S];

    %% PRINT INDIVIDUAL RESULTS

    fprintf('\nCASE %s RESULTS\n',char(label));

    fprintf('Failure time:       %.6f s\n', ...
        R.failure.time);

    fprintf('Final velocity:     %.6f m/s\n', ...
        R.metrics.finalVelocity);

    fprintf('Flight time:        %.6f s\n', ...
        R.metrics.flightTime);

    fprintf('Fuel remaining:     %.6f kg\n', ...
        R.metrics.fuelRemaining);

    fprintf('Peak throttle:      %.4f %%\n', ...
        100*R.metrics.peakThrottle);

    fprintf('Peak raw throttle:  %.4f %%\n', ...
        100*R.metrics.peakRawThrottle);

    fprintf('Saturation time:    %.6f s\n', ...
        R.metrics.saturationTime);

    fprintf('Peak thrust deficit: %.6f kN\n', ...
        R.metrics.peakThrustDeficit/1000);

    fprintf('Mass balance error: %.9e kg\n', ...
        C.massError);

    fprintf('Delta-V error:      %.9e m/s\n', ...
        C.deltaVError);

    fprintf('Velocity error:     %.9e m/s\n', ...
        C.velocityError);

    fprintf('Numerical verification: %s\n', ...
        passText(V.AllChecksPassed));

    fprintf('Mission outcome: %s\n',char(outcome));

    %% EXPORT INDIVIDUAL EXPERIMENT

    fileName = sprintf( ...
        'CAT_V15_Case0%s.mat',char(label));

    save(fullfile(outputFolder,fileName), ...
        'P','R','S','V');

end

batchRuntime = toc(batchTimer);

%% 5. COMPARE AGAINST NOMINAL CASE

Summary.DeltaFlightTime_s = ...
    Summary.FlightTime_s-R0.metrics.flightTime;

Summary.DeltaFuelUsed_kg = ...
    Summary.FuelUsed_kg-R0.metrics.fuelUsed;

Summary.DeltaFinalVelocity_mps = ...
    Summary.FinalVelocity_mps- ...
    R0.metrics.finalVelocity;

Summary.DeltaPeakThrottle_pctPoints = ...
    Summary.PeakThrottle_pct- ...
    100*R0.metrics.peakThrottle;

%% 6. PRINT CONSOLIDATED RESULTS

fprintf('\n========================================\n');
fprintf(' CONSOLIDATED CASE 2 RESULTS\n');
fprintf('========================================\n\n');

disp(Summary(:,{ ...
    'Case', ...
    'ThrustLoss_pct', ...
    'FailureAltitude_m', ...
    'FlightTime_s', ...
    'TouchdownSpeed_mps', ...
    'FuelRemaining_kg', ...
    'PeakThrottle_pct', ...
    'SaturationTime_s', ...
    'Outcome'}));

fprintf('\nPROPULSION RESPONSE\n');

disp(Summary(:,{ ...
    'Case', ...
    'ThrottleBefore_pct', ...
    'ThrottleAfter_pct', ...
    'ThrustBefore_kN', ...
    'ThrustAfter_kN', ...
    'CriticalLoss_pct', ...
    'PeakThrustDeficit_kN'}));

fprintf('\nNUMERICAL VERIFICATION\n');

disp(Verification(:,{ ...
    'Case', ...
    'MassError_kg', ...
    'DeltaVError_mps', ...
    'VelocityError_mps', ...
    'ConvergencePass', ...
    'AllChecksPassed'}));

fprintf('\nMISSION SUMMARY\n');

fprintf('Experiments completed: %d/%d\n', ...
    height(Summary),nCases);

fprintf('Safe touchdowns:       %d/%d\n', ...
    sum(Summary.SafeTouchdown),nCases);

fprintf('Reserve compliance:    %d/%d\n', ...
    sum(Summary.ReserveSatisfied),nCases);

fprintf('Successful missions:   %d/%d\n', ...
    sum(Summary.MissionSuccess),nCases);

fprintf('Verified experiments:  %d/%d\n', ...
    sum(Summary.VerificationPassed),nCases);

fprintf('Batch runtime:         %.3f s\n', ...
    batchRuntime);

%% 7. EXPORT NUMERICAL RESULTS

writetable(Summary,fullfile(outputFolder, ...
    'CAT_Case02_Summary.csv'));

writetable(Verification,fullfile(outputFolder, ...
    'CAT_Case02_Verification.csv'));

if runConvergence

    writetable(Convergence, ...
        fullfile(outputFolder, ...
        'CAT_Case02_Convergence.csv'));

end

save(fullfile(outputFolder, ...
    'CAT_V15_Case02_Batch.mat'), ...
    'P0','R0','Runs','Parameters', ...
    'Summary','Verification','Convergence');

%% 8. VISUALIZATION CONFIGURATION

colors = [
    0.25 0.80 1.00;
    0.25 0.90 0.65;
    0.65 0.85 0.25;
    1.00 0.35 0.25;
    1.00 0.65 0.15;
    0.85 0.45 1.00
];

cNom = [0.85 0.85 0.85];

cLimit = [1.00 0.40 0.40];

%% 9. DASHBOARD 1: TRAJECTORY COMPARISON

fig1 = newFigure('Case 2 Trajectories');

tl = tiledlayout(fig1,3,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

title(tl, ...
    'CAT-LANDER | CASE 2 | TRAJECTORY COMPARISON', ...
    'Color','w','FontSize',16);

% Altitude

ax = nexttile;

plot(R0.time,R0.altitude,'--', ...
    'Color',cNom,'LineWidth',2);

hold on;

for i = 1:nCases

    R = Runs{i};

    plot(R.time,R.altitude, ...
        'Color',colors(i,:), ...
        'LineWidth',1.5);

    if R.failure.occurred

        plot(R.failure.time,R.failure.altitude, ...
            'o','Color',colors(i,:), ...
            'MarkerFaceColor',colors(i,:), ...
            'HandleVisibility','off');

    end

end

title('Altitude vs. Time');

ylabel('Altitude [m]');

xlabel('Time [s]');

legend(["Nominal";caseLabels], ...
    'Location','best');

styleAxes(ax);

% Velocity

ax = nexttile;

plot(R0.time,R0.velocity,'--', ...
    'Color',cNom,'LineWidth',2);

hold on;

for i = 1:nCases

    R = Runs{i};

    plot(R.time,R.velocity, ...
        'Color',colors(i,:), ...
        'LineWidth',1.5);

end

yline(-P0.requirements.maxTouchdownSpeed, ...
    ':','Color',cLimit);

title('Vertical Velocity');

ylabel('Velocity [m/s]');

xlabel('Time [s]');

styleAxes(ax);

% Velocity error

ax = nexttile;

hold on;

for i = 1:nCases

    R = Runs{i};

    plot(R.time,R.velocityError, ...
        'Color',colors(i,:), ...
        'LineWidth',1.5);

end

yline(0,'--','Color',cNom);

title('Reference Velocity Tracking Error');

ylabel('Velocity Error [m/s]');

xlabel('Time [s]');

styleAxes(ax);

% Phase portrait

ax = nexttile;

plot(R0.altitude,R0.velocity,'--', ...
    'Color',cNom,'LineWidth',2);

hold on;

for i = 1:nCases

    R = Runs{i};

    plot(R.altitude,R.velocity, ...
        'Color',colors(i,:), ...
        'LineWidth',1.5);

end

set(ax,'XDir','reverse');

title('Descent Phase Portrait');

ylabel('Velocity [m/s]');

xlabel('Altitude [m]');

styleAxes(ax);

% Remaining propellant

ax = nexttile;

plot(R0.time,R0.fuel,'--', ...
    'Color',cNom,'LineWidth',2);

hold on;

for i = 1:nCases

    R = Runs{i};

    plot(R.time,R.fuel, ...
        'Color',colors(i,:), ...
        'LineWidth',1.5);

end

yline(P0.requirements.minPropellant, ...
    '--','Color',cLimit,'LineWidth',1.5);

title('Remaining Propellant');

ylabel('Propellant [kg]');

xlabel('Time [s]');

styleAxes(ax);

% Net acceleration

ax = nexttile;

plot(R0.time,R0.acceleration,'--', ...
    'Color',cNom,'LineWidth',2);

hold on;

for i = 1:nCases

    R = Runs{i};

    plot(R.time,R.acceleration, ...
        'Color',colors(i,:), ...
        'LineWidth',1.5);

end

title('Net Vertical Acceleration');

ylabel('Acceleration [m/s^2]');

xlabel('Time [s]');

styleAxes(ax);

exportgraphics(fig1,fullfile(outputFolder, ...
    'CAT_Case02_Trajectories.png'), ...
    'Resolution',300);

%% 10. DASHBOARD 2: PROPULSION RESPONSE

fig2 = newFigure('Case 2 Propulsion');

tl = tiledlayout(fig2,3,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

title(tl, ...
    'CAT-LANDER | CASE 2 | PROPULSION RESPONSE', ...
    'Color','w','FontSize',16);

for i = 1:nCases

    R = Runs{i};

    P = Parameters{i};

    ax = nexttile;

    plot(R.time,R.commandedThrust/1000, ...
        '--','Color',[0.35 0.75 1.00], ...
        'LineWidth',1.5);

    hold on;

    plot(R.time,R.thrust/1000, ...
        'Color',[1.00 0.65 0.20], ...
        'LineWidth',2);

    stairs(R.time,R.availableThrust/1000, ...
        'Color',cLimit,'LineWidth',1.8);

    if R.failure.occurred

        xline(R.failure.time,'--', ...
            'Failure','Color',[1 1 1], ...
            'LineWidth',1.2, ...
            'HandleVisibility','off');

    end

    title(sprintf( ...
        'Case %s | %.0f%% Loss at %.0f m', ...
        char(caseLabels(i)), ...
        100*P.failure.thrustLoss, ...
        P.failure.triggerAltitude));

    ylabel('Thrust [kN]');

    xlabel('Time [s]');

    if i == 1

        legend('Commanded','Delivered', ...
            'Available','Location','best');

    end

    styleAxes(ax);

end

exportgraphics(fig2,fullfile(outputFolder, ...
    'CAT_Case02_Propulsion.png'), ...
    'Resolution',300);

%% 11. DASHBOARD 3: THROTTLE AND SATURATION

fig3 = newFigure('Case 2 Throttle');

tl = tiledlayout(fig3,3,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

title(tl, ...
    'CAT-LANDER | CASE 2 | GUIDANCE SATURATION', ...
    'Color','w','FontSize',16);

for i = 1:nCases

    R = Runs{i};

    ax = nexttile;

    plot(R0.time,100*R0.throttle, ...
        '--','Color',cNom, ...
        'LineWidth',1.5);

    hold on;

    plot(R.time,100*R.rawThrottle, ...
        '--','Color',[0.35 0.75 1.00], ...
        'LineWidth',1.5);

    plot(R.time,100*R.throttle, ...
        'Color',[1.00 0.65 0.20], ...
        'LineWidth',2);

    yline(100,'--','Color',cLimit, ...
        'LineWidth',1.5);

    if R.failure.occurred

        xline(R.failure.time,':', ...
            'Color',[1 1 1], ...
            'LineWidth',1.2);

    end

    title(sprintf( ...
        'Case %s | Saturation: %.2f s', ...
        char(caseLabels(i)), ...
        R.metrics.saturationTime));

    ylabel('Throttle [%]');

    xlabel('Time [s]');

    if i == 1

        legend('Nominal','Requested', ...
            'Actual','Location','best');

    end

    styleAxes(ax);

end

exportgraphics(fig3,fullfile(outputFolder, ...
    'CAT_Case02_Throttle.png'), ...
    'Resolution',300);

%% 12. DASHBOARD 4: MISSION COMPLIANCE

fig4 = newFigure('Case 2 Mission Compliance');

tl = tiledlayout(fig4,2,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

title(tl, ...
    'CAT-LANDER | CASE 2 | MISSION COMPLIANCE', ...
    'Color','w','FontSize',16);

% Touchdown speed

ax = nexttile;

b = bar(Summary.TouchdownSpeed_mps, ...
    'FaceColor','flat');

hold on;

for i = 1:nCases

    if Summary.SafeTouchdown(i)

        b.CData(i,:) = [0.25 0.80 0.45];

    else

        b.CData(i,:) = [1.00 0.35 0.35];

    end

end

yline(P0.requirements.maxTouchdownSpeed, ...
    '--','Safety Limit', ...
    'Color',cLimit,'LineWidth',1.5);

yline(abs(R0.metrics.finalVelocity), ...
    ':','Nominal','Color',cNom);

title('Touchdown Speed');

ylabel('Speed [m/s]');

xticks(1:nCases);

xticklabels(caseLabels);

styleAxes(ax);

% Fuel reserve

ax = nexttile;

b = bar(Summary.FuelRemaining_kg, ...
    'FaceColor','flat');

b.CData = colors;

hold on;

yline(P0.requirements.minPropellant, ...
    '--','Required Reserve', ...
    'Color',cLimit,'LineWidth',1.5);

yline(R0.metrics.fuelRemaining, ...
    ':','Nominal','Color',cNom);

title('Remaining Propellant');

ylabel('Propellant [kg]');

xticks(1:nCases);

xticklabels(caseLabels);

styleAxes(ax);

% Saturation duration

ax = nexttile;

b = bar(Summary.SaturationTime_s, ...
    'FaceColor','flat');

b.CData = colors;

title('Throttle Saturation Duration');

ylabel('Duration [s]');

xticks(1:nCases);

xticklabels(caseLabels);

styleAxes(ax);

% Peak thrust deficit

ax = nexttile;

b = bar(Summary.PeakThrustDeficit_kN, ...
    'FaceColor','flat');

b.CData = colors;

title('Peak Unfulfilled Thrust Demand');

ylabel('Thrust Deficit [kN]');

xticks(1:nCases);

xticklabels(caseLabels);

styleAxes(ax);

exportgraphics(fig4,fullfile(outputFolder, ...
    'CAT_Case02_Compliance.png'), ...
    'Resolution',300);

%% 13. FINAL EXPORT SUMMARY

fprintf('\n========================================\n');
fprintf(' CASE 2 BATCH STUDY COMPLETE\n');
fprintf('========================================\n\n');

fprintf('Results folder:\n%s\n',outputFolder);

fprintf('\nExported files:\n');

files = dir(outputFolder);

for i = 1:length(files)

    if ~files(i).isdir
        fprintf('%s\n',files(i).name);
    end

end

%% ========================================
% LOCAL FUNCTION: FAILURE VERIFICATION
% =========================================

function V = verifyFailure(R,P,label)

tol = 1e-8;

tf = R.failure.time;

pre = R.time < tf;

post = R.time >= tf;

failureDetected = R.failure.occurred;

singleActivation = sum(R.eventID == 3) == 1;

altitudeCorrect = failureDetected && ...
    abs(R.failure.altitude - ...
    P.failure.triggerAltitude) < 1e-6;

failureTimeValid = failureDetected && ...
    tf > 0 && tf < R.time(end);

nominalHealthBefore = any(pre) && ...
    all(abs(R.engineHealth(pre) - ...
    P.engine.nominalHealth) < tol);

permanentDegradation = any(post) && ...
    all(abs(R.engineHealth(post) - ...
    P.failure.healthAfter) < tol) && ...
    all(R.failureActive(post)) && ...
    ~any(R.failureActive(pre));

capacityCorrect = any(pre) && any(post) && ...
    all(abs(R.availableThrust(pre) - ...
    P.engine.maxThrust* ...
    P.engine.nominalHealth) < tol) && ...
    all(abs(R.availableThrust(post) - ...
    P.failure.availableThrustAfter) < tol);

thrustLimits = all(R.thrust >= -tol) && ...
    all(R.thrust <= ...
    P.engine.maxThrottle* ...
    R.availableThrust+tol);

eventStateConsistent = false;

if failureDetected && any(post)

    k = find(post,1,'first');

    eventStateConsistent = ...
        abs(R.time(k)-tf) < tol && ...
        abs(R.altitude(k)- ...
        R.failure.altitude) < 1e-6 && ...
        abs(R.velocity(k)- ...
        R.failure.velocity) < 1e-6 && ...
        abs(R.mass(k)- ...
        R.failure.mass) < 1e-6;

end

timeHistoryValid = ...
    all(diff(R.time) > 0) && ...
    length(R.time) == length(R.mass) && ...
    length(R.time) == length(R.thrust) && ...
    length(R.time) == length(R.engineHealth);

throttleLimits = ...
    all(R.throttle >= -tol) && ...
    all(R.throttle <= ...
    P.engine.maxThrottle+tol) && ...
    all(R.throttle <= tol | ...
    R.throttle >= P.engine.minThrottle-tol);

propellantLimits = ...
    all(R.mass >= P.vehicle.dryMass-tol) && ...
    all(diff(R.mass) <= tol);

V = table( ...
    label, ...
    failureDetected, ...
    singleActivation, ...
    altitudeCorrect, ...
    failureTimeValid, ...
    nominalHealthBefore, ...
    permanentDegradation, ...
    capacityCorrect, ...
    thrustLimits, ...
    eventStateConsistent, ...
    timeHistoryValid, ...
    throttleLimits, ...
    propellantLimits, ...
    'VariableNames',{ ...
    'Case', ...
    'FailureDetected', ...
    'SingleActivation', ...
    'FailureAltitudeCorrect', ...
    'FailureTimeValid', ...
    'NominalHealthBefore', ...
    'PermanentDegradation', ...
    'CapacityCorrect', ...
    'ThrustLimits', ...
    'EventStateConsistent', ...
    'TimeHistoryValid', ...
    'ThrottleLimits', ...
    'PropellantLimits'});

end

%% ========================================
% LOCAL FUNCTION: CONSERVATION CHECKS
% =========================================

function C = conservationChecks(R,P)

% Integrate both sides of the failure separately.
% Reconstruct the nominal-side endpoint to avoid
% integrating across a discontinuous thrust jump.

if R.failure.occurred

    tf = R.failure.time;

    pre = R.time < tf;

    post = R.time >= tf;

    xf = [
        R.failure.altitude;
        R.failure.velocity;
        R.failure.mass
    ];

    [~,GPre] = CAT_Guidance( ...
        tf,xf,P,P.engine.nominalHealth);

    tPre = [R.time(pre);tf];

    flowPre = [
        R.massFlow(pre);
        GPre.massFlow
    ];

    thrustAccelPre = [
        R.thrust(pre)./R.mass(pre);
        GPre.actualThrust/xf(3)
    ];

    integratedMassFlow = ...
        trapz(tPre,flowPre) + ...
        trapz(R.time(post),R.massFlow(post));

    integratedDeltaV = ...
        trapz(tPre,thrustAccelPre) + ...
        trapz(R.time(post), ...
        R.thrust(post)./R.mass(post));

else

    integratedMassFlow = ...
        trapz(R.time,R.massFlow);

    integratedDeltaV = ...
        trapz(R.time,R.thrust./R.mass);

end

actualMassChange = R.mass(1)-R.mass(end);

rocketDeltaV = P.engine.exhaustVelocity* ...
    log(R.mass(1)/R.mass(end));

gravityLoss = P.env.gMoon* ...
    (R.time(end)-R.time(1));

predictedVelocityChange = ...
    integratedDeltaV-gravityLoss;

actualVelocityChange = ...
    R.velocity(end)-R.velocity(1);

C.massError = abs( ...
    integratedMassFlow-actualMassChange);

C.deltaVError = abs( ...
    integratedDeltaV-rocketDeltaV);

C.velocityError = abs( ...
    predictedVelocityChange-actualVelocityChange);

% Proposed numerical quadrature tolerances

C.massPass = C.massError < 0.01;

C.deltaVPass = C.deltaVError < 0.001;

C.velocityPass = C.velocityError < 0.001;

end

%% ========================================
% LOCAL FUNCTION: CONVERGENCE STUDY
% =========================================

function [CT,allPass] = ...
    convergenceStudy(P,label,stepSizes)

n = length(stepSizes);

flightTime = zeros(n,1);

finalVelocity = zeros(n,1);

fuelUsed = zeros(n,1);

failureTime = NaN(n,1);

touchdown = false(n,1);

fuelDepleted = false(n,1);

missionSuccess = false(n,1);

failureDetected = false(n,1);

for j = 1:n

    Q = P;

    Q.sim.dt = stepSizes(j);

    Z = CAT_Simulate(Q);

    flightTime(j) = Z.metrics.flightTime;

    finalVelocity(j) = Z.metrics.finalVelocity;

    fuelUsed(j) = Z.metrics.fuelUsed;

    failureTime(j) = Z.failure.time;

    touchdown(j) = Z.touchdown;

    fuelDepleted(j) = Z.fuelDepleted;

    missionSuccess(j) = Z.metrics.missionSuccess;

    failureDetected(j) = Z.failure.occurred;

end

% Finest solver step is the reference.

[~,ref] = min(stepSizes);

timeError = abs(flightTime-flightTime(ref));

velocityError = abs( ...
    finalVelocity-finalVelocity(ref));

fuelError = abs(fuelUsed-fuelUsed(ref));

failureTimeError = abs( ...
    failureTime-failureTime(ref));

terminationConsistent = ...
    touchdown == touchdown(ref) & ...
    fuelDepleted == fuelDepleted(ref);

outcomeConsistent = ...
    missionSuccess == missionSuccess(ref);

pass = ...
    timeError < 0.001 & ...
    velocityError < 0.001 & ...
    fuelError < 0.01 & ...
    failureTimeError < 0.001 & ...
    failureDetected & ...
    terminationConsistent & ...
    outcomeConsistent;

allPass = all(pass);

CT = table( ...
    repmat(label,n,1), ...
    stepSizes(:), ...
    flightTime, ...
    finalVelocity, ...
    fuelUsed, ...
    failureTime, ...
    timeError, ...
    velocityError, ...
    fuelError, ...
    failureTimeError, ...
    terminationConsistent, ...
    outcomeConsistent, ...
    pass, ...
    'VariableNames',{ ...
    'Case', ...
    'MaxStep_s', ...
    'FlightTime_s', ...
    'FinalVelocity_mps', ...
    'FuelUsed_kg', ...
    'FailureTime_s', ...
    'TimeError_s', ...
    'VelocityError_mps', ...
    'FuelError_kg', ...
    'FailureTimeError_s', ...
    'TerminationConsistent', ...
    'OutcomeConsistent', ...
    'Pass'});

end

%% ========================================
% LOCAL FUNCTION: FIGURE CONFIGURATION
% =========================================

function fig = newFigure(name)

fig = figure( ...
    'Name',name, ...
    'Color',[0.08 0.09 0.12], ...
    'Position',[80 80 1550 950]);

end

%% ========================================
% LOCAL FUNCTION: AXES STYLING
% =========================================

function styleAxes(ax)

set(ax, ...
    'Color',[0.12 0.14 0.18], ...
    'XColor',[0.90 0.90 0.90], ...
    'YColor',[0.90 0.90 0.90], ...
    'GridColor',[0.65 0.65 0.65], ...
    'GridAlpha',0.20, ...
    'FontSize',11, ...
    'LineWidth',1);

grid(ax,'on');

ax.Title.Color = [1 1 1];

lgd = ax.Legend;

if ~isempty(lgd)

    lgd.TextColor = [1 1 1];

    lgd.Color = [0.12 0.14 0.18];

    lgd.EdgeColor = [0.40 0.40 0.40];

end

end

%% ========================================
% LOCAL FUNCTION: VERIFICATION TEXT
% =========================================

function result = passText(condition)

if condition
    result = 'PASS';
else
    result = 'FAIL';
end

end
