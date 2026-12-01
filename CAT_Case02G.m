
% CAT-LANDER V1.5
% AE 267 - Space Propulsion Systems
%
% CASE 2G: PROPULSION FAILURE TOLERANCE ENVELOPE
%
% Objectives:
% 1. Determine maximum tolerable thrust loss
% 2. Identify onset of throttle saturation
% 3. Identify safe-touchdown boundary
% 4. Compare failure activation altitudes
% 5. Verify boundary sensitivity to solver step size
%
% Existing physics and guidance remain unchanged.

clear;
clc;
close all;

%% 1. MASTER CONFIGURATION

P0 = CAT_Parameters();

failureAltitudes = [800 400 100];

lossSweep = 0.20:0.01:0.30;

% 0.01 percentage point resolution
lossTolerance = 0.0001;

maxIterations = 20;

fineStep = 0.005;

nAltitudes = length(failureAltitudes);

outputFolder = fullfile( ...
    'Results','Case02G_Envelope');

if ~isfolder(outputFolder)
    mkdir(outputFolder);
end

fprintf('\n========================================\n');
fprintf(' CAT-LANDER V1.5 - CASE 2G\n');
fprintf(' FAILURE TOLERANCE ENVELOPE\n');
fprintf('========================================\n\n');

fprintf('Failure altitudes: 800, 400, 100 m\n');

fprintf('Thrust loss range: 20 - 30 %%\n');

fprintf('Coarse resolution: 1.00 percentage point\n');

fprintf('Boundary resolution: %.4f percentage point\n', ...
    100*lossTolerance);

fprintf('Maximum touchdown speed: %.2f m/s\n', ...
    P0.requirements.maxTouchdownSpeed);

%% 2. LOAD VERIFIED NOMINAL BASELINE

baselineFile = fullfile( ...
    'Results','CAT_V15_Case01_Regression.mat');

assert(isfile(baselineFile), ...
    'Verified Case 1 baseline not found.');

B = load(baselineFile,'P','R');

R0 = B.R;

assert(~B.P.failure.enabled);

assert(R0.metrics.missionSuccess);

assert(isequal(P0.initial,B.P.initial));

assert(isequal(P0.vehicle,B.P.vehicle));

assert(isequal(P0.engine,B.P.engine));

assert(isequal(P0.guidance,B.P.guidance));

assert(isequal(P0.env,B.P.env));

assert(isequal(P0.requirements,B.P.requirements));

%% 3. INITIALIZE RESULT STORAGE

Sweep = table();

Refinement = table();

Envelope = table();

BoundaryVerification = table();

CoarseRuns = cell( ...
    nAltitudes,length(lossSweep));

BoundaryRuns = cell(nAltitudes,2);

BoundaryParameters = cell(nAltitudes,2);

batchTimer = tic;

%% 4. COARSE PARAMETER SWEEP

for i = 1:nAltitudes

    hFailure = failureAltitudes(i);

    fprintf('\n========================================\n');
    fprintf(' FAILURE ALTITUDE: %.0f m\n',hFailure);
    fprintf('========================================\n\n');

    LocalSweep = table();

    for j = 1:length(lossSweep)

        loss = lossSweep(j);

        [R,P,S] = runExperiment( ...
            P0,hFailure,loss,"COARSE");

        CoarseRuns{i,j} = R;

        LocalSweep = [LocalSweep;S];

        Sweep = [Sweep;S];

        fprintf(['Loss: %5.2f %% | ' ...
            'Touchdown: %8.4f m/s | ' ...
            'Saturation: %7.3f s | %s\n'], ...
            100*loss, ...
            S.TouchdownSpeed_mps, ...
            S.SaturationTime_s, ...
            char(S.Outcome));

    end

    %% 5. IDENTIFY SAFE-UNSAFE BRACKET

    safe = LocalSweep.SafeTouchdown;

    % Ensure all simulations reached the surface.
    assert(all(LocalSweep.TouchdownDetected), ...
        'A coarse run did not reach the surface.');

    assert(all(LocalSweep.VerificationPassed), ...
        'A coarse run failed verification.');

    assert(safe(1), ...
        'Lower sweep boundary is not safe.');

    assert(~safe(end), ...
        'Upper sweep boundary is not unsafe.');

    % Bisection requires a single ordered transition.
    assert(~any(diff(double(safe)) > 0), ...
        'Nonmonotonic landing outcome detected.');

    lastSafe = find(safe,1,'last');

    firstUnsafe = lastSafe+1;

    lowerLoss = lossSweep(lastSafe);

    upperLoss = lossSweep(firstUnsafe);

    RLower = CoarseRuns{i,lastSafe};

    RUpper = CoarseRuns{i,firstUnsafe};

    PLower = configureFailure( ...
        P0,hFailure,lowerLoss);

    PUpper = configureFailure( ...
        P0,hFailure,upperLoss);

    fprintf('\nINITIAL BOUNDARY BRACKET\n');

    fprintf('Safe loss:   %.4f %%\n', ...
        100*lowerLoss);

    fprintf('Unsafe loss: %.4f %%\n', ...
        100*upperLoss);

    %% 6. BISECTION REFINEMENT

    fprintf('\nRefining safe-touchdown boundary...\n');

    iteration = 0;

    while (upperLoss-lowerLoss) > lossTolerance ...
            && iteration < maxIterations

        iteration = iteration+1;

        midLoss = (lowerLoss+upperLoss)/2;

        [Rmid,Pmid,S] = runExperiment( ...
            P0,hFailure,midLoss,"REFINEMENT");

        assert(S.TouchdownDetected);

        assert(S.VerificationPassed);

        S.Iteration = iteration;

        Refinement = [Refinement;S];

        if S.SafeTouchdown

            lowerLoss = midLoss;

            RLower = Rmid;

            PLower = Pmid;

        else

            upperLoss = midLoss;

            RUpper = Rmid;

            PUpper = Pmid;

        end

        fprintf(['Iteration %02d | ' ...
            'Loss: %.6f %% | ' ...
            'Speed: %.6f m/s | %s\n'], ...
            iteration, ...
            100*midLoss, ...
            S.TouchdownSpeed_mps, ...
            char(S.Outcome));

    end

    assert((upperLoss-lowerLoss) ...
        <= lossTolerance, ...
        'Boundary refinement did not converge.');

    %% 7. FINE-STEP BOUNDARY VERIFICATION

    QLower = PLower;

    QUpper = PUpper;

    QLower.sim.dt = fineStep;

    QUpper.sim.dt = fineStep;

    ZLower = CAT_Simulate(QLower);

    ZUpper = CAT_Simulate(QUpper);

    VLower = verifyRun(ZLower,QLower);

    VUpper = verifyRun(ZUpper,QUpper);

    lowerSpeedError = abs( ...
        ZLower.metrics.finalVelocity - ...
        RLower.metrics.finalVelocity);

    upperSpeedError = abs( ...
        ZUpper.metrics.finalVelocity - ...
        RUpper.metrics.finalVelocity);

    lowerTimeError = abs( ...
        ZLower.metrics.flightTime - ...
        RLower.metrics.flightTime);

    upperTimeError = abs( ...
        ZUpper.metrics.flightTime - ...
        RUpper.metrics.flightTime);

    lowerFuelError = abs( ...
        ZLower.metrics.fuelUsed - ...
        RLower.metrics.fuelUsed);

    upperFuelError = abs( ...
        ZUpper.metrics.fuelUsed - ...
        RUpper.metrics.fuelUsed);

    boundaryConsistent = ...
        ZLower.metrics.safeTouchdown && ...
        ~ZUpper.metrics.safeTouchdown;

    verificationPass = ...
        VLower && VUpper && ...
        boundaryConsistent && ...
        lowerSpeedError < 0.001 && ...
        upperSpeedError < 0.001 && ...
        lowerTimeError < 0.001 && ...
        upperTimeError < 0.001 && ...
        lowerFuelError < 0.01 && ...
        upperFuelError < 0.01;

    BV = table( ...
        hFailure, ...
        100*lowerLoss, ...
        100*upperLoss, ...
        lowerSpeedError, ...
        upperSpeedError, ...
        lowerTimeError, ...
        upperTimeError, ...
        lowerFuelError, ...
        upperFuelError, ...
        boundaryConsistent, ...
        verificationPass, ...
        'VariableNames',{ ...
        'FailureAltitude_m', ...
        'SafeLoss_pct', ...
        'UnsafeLoss_pct', ...
        'LowerSpeedError_mps', ...
        'UpperSpeedError_mps', ...
        'LowerTimeError_s', ...
        'UpperTimeError_s', ...
        'LowerFuelError_kg', ...
        'UpperFuelError_kg', ...
        'BoundaryConsistent', ...
        'VerificationPassed'});

    BoundaryVerification = ...
        [BoundaryVerification;BV];

    %% 8. CALCULATE SATURATION THRESHOLD

    xf = [
        RLower.failure.altitude;
        RLower.failure.velocity;
        RLower.failure.mass
    ];

    [~,GNominal] = CAT_Guidance( ...
        RLower.failure.time, ...
        xf,PLower,1.0);

    immediateSaturationLoss = ...
        1-GNominal.commandedThrust / ...
        (P0.engine.maxThrust * ...
         P0.engine.maxThrottle);

    boundaryEstimate = ...
        (lowerLoss+upperLoss)/2;

    boundaryWidth = upperLoss-lowerLoss;

    safeAvailableThrust = ...
        P0.engine.maxThrust*(1-lowerLoss);

    safeSpeed = abs( ...
        RLower.metrics.finalVelocity);

    unsafeSpeed = abs( ...
        RUpper.metrics.finalVelocity);

    recoveryMargin = ...
        100*(lowerLoss-immediateSaturationLoss);

    %% 9. RECORD ENVELOPE RESULTS

    E = table( ...
        hFailure, ...
        RLower.failure.time, ...
        100*immediateSaturationLoss, ...
        100*lowerLoss, ...
        100*upperLoss, ...
        100*boundaryEstimate, ...
        100*boundaryWidth, ...
        recoveryMargin, ...
        safeAvailableThrust/1000, ...
        safeSpeed, ...
        unsafeSpeed, ...
        RLower.metrics.saturationTime, ...
        RUpper.metrics.saturationTime, ...
        RLower.metrics.fuelRemaining, ...
        RLower.metrics.reserveSatisfied, ...
        RLower.metrics.missionSuccess, ...
        verificationPass, ...
        'VariableNames',{ ...
        'FailureAltitude_m', ...
        'FailureTime_s', ...
        'ImmediateSaturationLoss_pct', ...
        'MaxTestedSafeLoss_pct', ...
        'MinBracketUnsafeLoss_pct', ...
        'EstimatedBoundary_pct', ...
        'BoundaryWidth_pctPoints', ...
        'SafeMarginBeyondSaturation_pctPoints', ...
        'SafeAvailableThrust_kN', ...
        'SafeTouchdownSpeed_mps', ...
        'UnsafeTouchdownSpeed_mps', ...
        'SafeSaturationTime_s', ...
        'UnsafeSaturationTime_s', ...
        'SafeFuelRemaining_kg', ...
        'ReserveSatisfied', ...
        'MissionSuccess', ...
        'VerificationPassed'});

    Envelope = [Envelope;E];

    BoundaryRuns{i,1} = RLower;

    BoundaryRuns{i,2} = RUpper;

    BoundaryParameters{i,1} = PLower;

    BoundaryParameters{i,2} = PUpper;

    fprintf('\n========================================\n');
    fprintf(' BOUNDARY RESULTS - %.0f m\n',hFailure);
    fprintf('========================================\n\n');

    fprintf('Immediate saturation: %.6f %%\n', ...
        100*immediateSaturationLoss);

    fprintf('Maximum tested safe loss: %.6f %%\n', ...
        100*lowerLoss);

    fprintf('Minimum bracket unsafe loss: %.6f %%\n', ...
        100*upperLoss);

    fprintf('Estimated boundary: %.6f %%\n', ...
        100*boundaryEstimate);

    fprintf('Boundary width: %.6f percentage point\n', ...
        100*boundaryWidth);

    fprintf('Safe-side touchdown: %.6f m/s\n', ...
        safeSpeed);

    fprintf('Unsafe-side touchdown: %.6f m/s\n', ...
        unsafeSpeed);

    fprintf('Safe-side saturation: %.6f s\n', ...
        RLower.metrics.saturationTime);

    fprintf('Safe-side fuel remaining: %.6f kg\n', ...
        RLower.metrics.fuelRemaining);

    fprintf('Fine-step verification: %s\n', ...
        passText(verificationPass));

end

batchRuntime = toc(batchTimer);

%% 10. CONSOLIDATED RESULTS

fprintf('\n========================================\n');
fprintf(' FINAL FAILURE TOLERANCE ENVELOPE\n');
fprintf('========================================\n\n');

disp(Envelope(:,{ ...
    'FailureAltitude_m', ...
    'ImmediateSaturationLoss_pct', ...
    'MaxTestedSafeLoss_pct', ...
    'MinBracketUnsafeLoss_pct', ...
    'SafeTouchdownSpeed_mps', ...
    'SafeSaturationTime_s', ...
    'VerificationPassed'}));

fprintf('\nBOUNDARY VERIFICATION\n');

disp(BoundaryVerification);

fprintf('\nCoarse simulations: %d\n', ...
    height(Sweep));

fprintf('Refinement simulations: %d\n', ...
    height(Refinement));

fprintf('Fine-step verification runs: %d\n', ...
    2*nAltitudes);

fprintf('Total simulations: %d\n', ...
    height(Sweep)+height(Refinement) ...
    +2*nAltitudes);

fprintf('Verified boundaries: %d/%d\n', ...
    sum(Envelope.VerificationPassed), ...
    nAltitudes);

fprintf('Total simulation runtime: %.3f s\n', ...
    batchRuntime);

%% 11. EXPORT NUMERICAL RESULTS

writetable(Sweep,fullfile(outputFolder, ...
    'CAT_Case02G_CoarseSweep.csv'));

writetable(Refinement,fullfile(outputFolder, ...
    'CAT_Case02G_Refinement.csv'));

writetable(Envelope,fullfile(outputFolder, ...
    'CAT_Case02G_Envelope.csv'));

writetable(BoundaryVerification, ...
    fullfile(outputFolder, ...
    'CAT_Case02G_Verification.csv'));

save(fullfile(outputFolder, ...
    'CAT_V15_Case02G.mat'), ...
    'P0','R0','Sweep','Refinement', ...
    'Envelope','BoundaryVerification', ...
    'CoarseRuns','BoundaryRuns', ...
    'BoundaryParameters', ...
    'failureAltitudes','lossSweep', ...
    'lossTolerance');

%% 12. VISUALIZATION CONFIGURATION

colors = [
    0.25 0.80 1.00;
    1.00 0.65 0.20;
    0.80 0.40 1.00
];

cSafe = [0.25 0.85 0.50];

cUnsafe = [1.00 0.35 0.35];

cNom = [0.85 0.85 0.85];

AllResults = [
    Sweep;
    removevars(Refinement,'Iteration')
];

%% 13. DASHBOARD 1: SENSITIVITY STUDY

fig1 = newFigure('Failure Sensitivity');

tl = tiledlayout(fig1,2,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

title(tl, ...
    'CAT-LANDER | CASE 2G | FAILURE SENSITIVITY', ...
    'Color','w','FontSize',16);

% Plot 1: Touchdown speed

ax = nexttile;

hold on;

for i = 1:nAltitudes

    D = AllResults( ...
        AllResults.FailureAltitude_m == ...
        failureAltitudes(i),:);

    D = sortrows(D,'ThrustLoss_pct');

    plot(D.ThrustLoss_pct, ...
        D.TouchdownSpeed_mps, ...
        '-o','Color',colors(i,:), ...
        'LineWidth',1.6,'MarkerSize',3, ...
        'DisplayName',sprintf('%.0f m', ...
        failureAltitudes(i)));

end

yline(P0.requirements.maxTouchdownSpeed, ...
    '--','Safety Limit', ...
    'Color',cUnsafe,'LineWidth',1.5, ...
    'HandleVisibility','off');

xlabel('Thrust Loss [%]');

ylabel('Touchdown Speed [m/s]');

title('Touchdown Sensitivity');

legend('Location','northwest');

styleAxes(ax);

% Plot 2: Saturation duration

ax = nexttile;

hold on;

for i = 1:nAltitudes

    D = AllResults( ...
        AllResults.FailureAltitude_m == ...
        failureAltitudes(i),:);

    D = sortrows(D,'ThrustLoss_pct');

    plot(D.ThrustLoss_pct, ...
        D.SaturationTime_s, ...
        '-o','Color',colors(i,:), ...
        'LineWidth',1.6,'MarkerSize',3);

end

xlabel('Thrust Loss [%]');

ylabel('Saturation Duration [s]');

title('Guidance Saturation');

styleAxes(ax);

% Plot 3: Remaining propellant

ax = nexttile;

hold on;

for i = 1:nAltitudes

    D = AllResults( ...
        AllResults.FailureAltitude_m == ...
        failureAltitudes(i),:);

    D = sortrows(D,'ThrustLoss_pct');

    plot(D.ThrustLoss_pct, ...
        D.FuelRemaining_kg, ...
        '-o','Color',colors(i,:), ...
        'LineWidth',1.6,'MarkerSize',3);

end

yline(P0.requirements.minPropellant, ...
    '--','Required Reserve', ...
    'Color',cUnsafe);

xlabel('Thrust Loss [%]');

ylabel('Remaining Propellant [kg]');

title('Propellant Reserve');

styleAxes(ax);

% Plot 4: Terminal velocity detail

ax = nexttile;

hold on;

for i = 1:nAltitudes

    D = AllResults( ...
        AllResults.FailureAltitude_m == ...
        failureAltitudes(i),:);

    D = sortrows(D,'ThrustLoss_pct');

    plot(D.ThrustLoss_pct, ...
        D.TouchdownSpeed_mps, ...
        '-o','Color',colors(i,:), ...
        'LineWidth',1.6,'MarkerSize',3);

end

yline(P0.requirements.maxTouchdownSpeed, ...
    '--','Safety Limit', ...
    'Color',cUnsafe,'LineWidth',1.5);

yline(abs(R0.metrics.finalVelocity), ...
    ':','Nominal','Color',cNom);

xlabel('Thrust Loss [%]');

ylabel('Touchdown Speed [m/s]');

ylim([0 2]);

title('Safe-Touchdown Boundary Detail');

styleAxes(ax);

exportgraphics(fig1,fullfile(outputFolder, ...
    'CAT_Case02G_Sensitivity.png'), ...
    'Resolution',300);

%% 14. DASHBOARD 2: FAILURE ENVELOPE

fig2 = newFigure('Failure Tolerance Envelope');

tl = tiledlayout(fig2,1,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

title(tl, ...
    'CAT-LANDER | CASE 2G | FAILURE TOLERANCE ENVELOPE', ...
    'Color','w','FontSize',16);

% Plot 1: Tested outcomes and boundary

ax = nexttile;

hold on;

safe = AllResults.SafeTouchdown;

scatter(AllResults.ThrustLoss_pct(safe), ...
    AllResults.FailureAltitude_m(safe), ...
    30,cSafe,'filled', ...
    'DisplayName','Safe touchdown');

scatter(AllResults.ThrustLoss_pct(~safe), ...
    AllResults.FailureAltitude_m(~safe), ...
    30,cUnsafe,'filled', ...
    'DisplayName','Unsafe touchdown');

E = sortrows(Envelope,'FailureAltitude_m');

plot(E.ImmediateSaturationLoss_pct, ...
    E.FailureAltitude_m, ...
    '--d','Color',[1.00 0.75 0.20], ...
    'LineWidth',2, ...
    'DisplayName','Immediate saturation');

plot(E.EstimatedBoundary_pct, ...
    E.FailureAltitude_m, ...
    '-s','Color','w','LineWidth',2, ...
    'DisplayName','Estimated boundary');

xlabel('Thrust Capacity Loss [%]');

ylabel('Failure Altitude [m]');

xlim([19.5 30.5]);

ylim([0 900]);

yticks([100 400 800]);

title('Tested Failure Envelope');

legend('Location','best');

styleAxes(ax);

% Plot 2: Threshold comparison

ax = nexttile;

values = [
    Envelope.ImmediateSaturationLoss_pct, ...
    Envelope.MaxTestedSafeLoss_pct
];

b = bar(values,'grouped');

b(1).FaceColor = [1.00 0.75 0.20];

b(2).FaceColor = cSafe;

hold on;

for i = 1:nAltitudes

    text(b(1).XEndPoints(i), ...
        values(i,1)+0.2, ...
        sprintf('%.3f%%',values(i,1)), ...
        'Color','w', ...
        'FontSize',10, ...
        'HorizontalAlignment','center');

    text(b(2).XEndPoints(i), ...
        values(i,2)+0.2, ...
        sprintf('%.3f%%',values(i,2)), ...
        'Color','w', ...
        'FontSize',10, ...
        'HorizontalAlignment','center');

end

xticks(1:nAltitudes);

xticklabels(compose('%.0f m', ...
    failureAltitudes));

ylim([0 33]);

xlabel('Failure Altitude');

ylabel('Thrust Loss [%]');

title('Saturation vs. Safe Landing');

legend('Immediate Saturation', ...
    'Maximum Tested Safe Loss', ...
    'Location','southoutside');

styleAxes(ax);

exportgraphics(fig2,fullfile(outputFolder, ...
    'CAT_Case02G_Envelope.png'), ...
    'Resolution',300);

%% 15. DASHBOARD 3: BOUNDARY TRAJECTORIES

fig3 = newFigure('Boundary Trajectories');

tl = tiledlayout(fig3,3,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

title(tl, ...
    'CAT-LANDER | CASE 2G | BOUNDARY TRAJECTORIES', ...
    'Color','w','FontSize',16);

for i = 1:nAltitudes

    RS = BoundaryRuns{i,1};

    RU = BoundaryRuns{i,2};

    % Velocity comparison

    ax = nexttile;

    plot(R0.time,R0.velocity, ...
        '--','Color',cNom, ...
        'LineWidth',1.2);

    hold on;

    plot(RS.time,RS.velocity, ...
        'Color',cSafe,'LineWidth',2);

    plot(RU.time,RU.velocity, ...
        '--','Color',cUnsafe, ...
        'LineWidth',1.5);

    xline(RS.failure.time,':w');

    yline(-P0.requirements.maxTouchdownSpeed, ...
        ':','Color',cUnsafe);

    xlabel('Time [s]');

    ylabel('Velocity [m/s]');

    title(sprintf('%.0f m | Vertical Velocity', ...
        failureAltitudes(i)));

    if i == 1

        legend('Nominal','Safe Boundary', ...
            'Unsafe Boundary', ...
            'Location','best');

    end

    styleAxes(ax);

    % Terminal phase portrait

    ax = nexttile;

    plot(R0.altitude,R0.velocity, ...
        '--','Color',cNom, ...
        'LineWidth',1.2);

    hold on;

    plot(RS.altitude,RS.velocity, ...
        'Color',cSafe,'LineWidth',2);

    plot(RU.altitude,RU.velocity, ...
        '--','Color',cUnsafe, ...
        'LineWidth',1.5);

    yline(-P0.requirements.maxTouchdownSpeed, ...
        ':','Color',cUnsafe);

    set(ax,'XDir','reverse');

    xlim([0 5]);

    xlabel('Altitude [m]');

    ylabel('Velocity [m/s]');

    title(sprintf('%.0f m | Final 5 m', ...
        failureAltitudes(i)));

    styleAxes(ax);

end

exportgraphics(fig3,fullfile(outputFolder, ...
    'CAT_Case02G_BoundaryTrajectories.png'), ...
    'Resolution',300);

%% 16. FINAL EXPORT SUMMARY

fprintf('\n========================================\n');
fprintf(' CASE 2G STUDY COMPLETE\n');
fprintf('========================================\n\n');

fprintf('Results folder:\n%s\n',outputFolder);

if all(Envelope.VerificationPassed)

    fprintf('\nALL BOUNDARIES VERIFIED\n');

else

    fprintf('\nWARNING: REVIEW BOUNDARY VERIFICATION\n');

end

files = dir(outputFolder);

for i = 1:length(files)

    if ~files(i).isdir

        fprintf('%s\n',files(i).name);

    end

end

%% ========================================
% LOCAL FUNCTION: CONFIGURE FAILURE
% =========================================

function P = configureFailure(P0,hFailure,loss)

P = P0;

P.sim.caseID = 2;

P.failure.enabled = true;

P.failure.thrustLoss = loss;

P.failure.triggerAltitude = hFailure;

P.failure.permanent = true;

P.failure.healthAfter = 1-loss;

P.failure.availableThrustAfter = ...
    P.engine.maxThrust*(1-loss);

end

%% ========================================
% LOCAL FUNCTION: RUN EXPERIMENT
% =========================================

function [R,P,S] = runExperiment( ...
    P0,hFailure,loss,stage)

P = configureFailure(P0,hFailure,loss);

R = CAT_Simulate(P);

verificationPass = verifyRun(R,P);

speed = NaN;

if R.touchdown

    speed = abs(R.metrics.finalVelocity);

end

if R.metrics.missionSuccess

    outcome = "SUCCESS";

elseif R.touchdown && ...
        ~R.metrics.safeTouchdown

    outcome = "UNSAFE TOUCHDOWN";

elseif R.fuelDepleted

    outcome = "PROPELLANT DEPLETED";

elseif R.touchdown

    outcome = "RESERVE VIOLATION";

else

    outcome = "TIMEOUT";

end

S = table( ...
    stage, ...
    hFailure, ...
    100*loss, ...
    P.failure.availableThrustAfter/1000, ...
    R.failure.time, ...
    R.metrics.flightTime, ...
    speed, ...
    R.metrics.fuelUsed, ...
    R.metrics.fuelRemaining, ...
    100*R.metrics.peakThrottle, ...
    R.metrics.saturationTime, ...
    R.touchdown, ...
    R.metrics.safeTouchdown, ...
    R.metrics.reserveSatisfied, ...
    R.metrics.missionSuccess, ...
    verificationPass, ...
    outcome, ...
    'VariableNames',{ ...
    'Stage', ...
    'FailureAltitude_m', ...
    'ThrustLoss_pct', ...
    'AvailableThrust_kN', ...
    'FailureTime_s', ...
    'FlightTime_s', ...
    'TouchdownSpeed_mps', ...
    'FuelUsed_kg', ...
    'FuelRemaining_kg', ...
    'PeakThrottle_pct', ...
    'SaturationTime_s', ...
    'TouchdownDetected', ...
    'SafeTouchdown', ...
    'ReserveSatisfied', ...
    'MissionSuccess', ...
    'VerificationPassed', ...
    'Outcome'});

end

%% ========================================
% LOCAL FUNCTION: NUMERICAL VERIFICATION
% =========================================

function pass = verifyRun(R,P)

tol = 1e-8;

if ~R.failure.occurred

    pass = false;

    return;

end

tf = R.failure.time;

pre = R.time < tf;

post = R.time >= tf;

if ~any(pre) || ~any(post)

    pass = false;

    return;

end

xf = [
    R.failure.altitude;
    R.failure.velocity;
    R.failure.mass
];

[~,GPre] = CAT_Guidance(tf,xf,P,1.0);

% Segment-aware integration

tPre = [R.time(pre);tf];

flowPre = [
    R.massFlow(pre);
    GPre.massFlow
];

accelPre = [
    R.thrust(pre)./R.mass(pre);
    GPre.actualThrust/xf(3)
];

integratedFlow = ...
    trapz(tPre,flowPre) + ...
    trapz(R.time(post),R.massFlow(post));

integratedDeltaV = ...
    trapz(tPre,accelPre) + ...
    trapz(R.time(post), ...
    R.thrust(post)./R.mass(post));

massError = abs( ...
    integratedFlow - ...
    (R.mass(1)-R.mass(end)));

rocketDeltaV = ...
    P.engine.exhaustVelocity * ...
    log(R.mass(1)/R.mass(end));

deltaVError = abs( ...
    integratedDeltaV-rocketDeltaV);

gravityLoss = P.env.gMoon * ...
    (R.time(end)-R.time(1));

velocityError = abs( ...
    integratedDeltaV-gravityLoss - ...
    (R.velocity(end)-R.velocity(1)));

eventPass = ...
    sum(R.eventID == 3) == 1 && ...
    abs(R.failure.altitude - ...
    P.failure.triggerAltitude) < 1e-6 && ...
    tf > 0 && tf < R.time(end);

k = find(post,1,'first');

eventStatePass = ...
    abs(R.time(k)-tf) < tol && ...
    abs(R.altitude(k)-xf(1)) < 1e-6 && ...
    abs(R.velocity(k)-xf(2)) < 1e-6 && ...
    abs(R.mass(k)-xf(3)) < 1e-6;

healthPass = ...
    all(abs(R.engineHealth(pre)-1) < tol) && ...
    all(abs(R.engineHealth(post) - ...
    P.failure.healthAfter) < tol) && ...
    all(R.failureActive(post)) && ...
    ~any(R.failureActive(pre));

capacityPass = ...
    all(abs(R.availableThrust(pre) - ...
    P.engine.maxThrust) < tol) && ...
    all(abs(R.availableThrust(post) - ...
    P.failure.availableThrustAfter) < tol);

thrustPass = ...
    all(R.thrust >= -tol) && ...
    all(R.thrust <= ...
    P.engine.maxThrottle * ...
    R.availableThrust+tol);

throttlePass = ...
    all(R.throttle >= -tol) && ...
    all(R.throttle <= ...
    P.engine.maxThrottle+tol) && ...
    all(R.throttle <= tol | ...
    R.throttle >= P.engine.minThrottle-tol);

massPass = ...
    all(R.mass >= P.vehicle.dryMass-tol) && ...
    all(diff(R.mass) <= tol);

timePass = all(diff(R.time) > 0);

touchdownPass = ...
    R.touchdown && ...
    abs(R.altitude(end) - ...
    P.env.surfaceAltitude) < 1e-6;

conservationPass = ...
    massError < 0.01 && ...
    deltaVError < 0.001 && ...
    velocityError < 0.001;

pass = ...
    eventPass && ...
    eventStatePass && ...
    healthPass && ...
    capacityPass && ...
    thrustPass && ...
    throttlePass && ...
    massPass && ...
    timePass && ...
    touchdownPass && ...
    conservationPass;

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
% LOCAL FUNCTION: PASS/FAIL TEXT
% =========================================

function result = passText(condition)

if condition

    result = 'PASS';

else

    result = 'FAIL';

end

end
