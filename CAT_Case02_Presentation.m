
% CAT-LANDER V1.5
% AE 267 - Space Propulsion Systems
%
% CASE 2: PRESENTATION-QUALITY ENGINEERING DASHBOARDS
%
% Post-processing only.
% No modification to verified dynamics or guidance.
% No numerical simulation is executed.

clear;
clc;
close all;

%% 1. LOCATE SAVED RESULTS

batchFile = findResult('CAT_V15_Case02_Batch.mat');

summaryFile = findResult('CAT_Case02_Summary.csv');

envelopeFile = findResult('CAT_Case02G_Envelope.csv');

coarseFile = findResult('CAT_Case02G_CoarseSweep.csv');

refinementFile = findResult('CAT_Case02G_Refinement.csv');

B = load(batchFile,'P0','R0','Runs','Parameters');

P = B.P0;
R0 = B.R0;
Runs = B.Runs;

S = readtable(summaryFile);
E = readtable(envelopeFile);
C = readtable(coarseFile);
Q = readtable(refinementFile);

A = [C;removevars(Q,'Iteration')];

assert(numel(Runs)==6);
assert(height(S)==6);
assert(height(E)==3);

assert(all(S.VerificationPassed));
assert(all(E.VerificationPassed));
assert(all(A.VerificationPassed));

outputFolder = fullfile( ...
    'Results','Case02_Presentation');

if ~isfolder(outputFolder)
    mkdir(outputFolder);
end

%% 2. VISUAL CONFIGURATION

colors = [
    0.25 0.80 1.00
    0.25 0.90 0.65
    0.65 0.90 0.25
    1.00 0.32 0.25
    1.00 0.65 0.15
    0.80 0.40 1.00
];

cSafe = [0.25 0.85 0.50];
cUnsafe = [1.00 0.32 0.32];
cNom = [0.85 0.85 0.85];
cGold = [1.00 0.75 0.20];
cBlue = [0.25 0.80 1.00];

labels = ["2A","2B","2C","2D","2E","2F"];

speedLimit = P.requirements.maxTouchdownSpeed;
reserve = P.requirements.minPropellant;

%% 3. INITIAL THRUST DEFICIT

initialDeficit = max( ...
    S.ThrustBefore_kN-S.ThrustAfter_kN,0);

fprintf('\n========================================\n');
fprintf(' CAT-LANDER | PRESENTATION DASHBOARDS\n');
fprintf('========================================\n\n');

disp(table(labels', ...
    initialDeficit, ...
    S.TouchdownSpeed_mps, ...
    S.SaturationTime_s, ...
    'VariableNames',{ ...
    'Case','InitialDeficit_kN', ...
    'TouchdownSpeed_mps','SaturationTime_s'}));

%% 4. FIGURE 1: MISSION PERFORMANCE

f1 = newFigure('Mission Performance');

tl = tiledlayout(f1,2,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

title(tl, ...
    'CAT-LANDER | PROPULSION FAILURE PERFORMANCE', ...
    'Color','w','FontSize',18);

% Touchdown speed

ax = nexttile;

b = bar(S.TouchdownSpeed_mps, ...
    'FaceColor','flat');

for i = 1:6
    if S.SafeTouchdown(i)
        b.CData(i,:) = cSafe;
    else
        b.CData(i,:) = cUnsafe;
    end
end

hold on;

yline(speedLimit,'--','Safety limit', ...
    'Color',cUnsafe,'LineWidth',1.5);

for i = 1:6
    text(i,S.TouchdownSpeed_mps(i)+0.6, ...
        sprintf('%.2f',S.TouchdownSpeed_mps(i)), ...
        'Color','w', ...
        'HorizontalAlignment','center');
end

ylim([0 25]);

xticks(1:6);
xticklabels(labels);

ylabel('Touchdown Speed [m/s]');
title('Landing Safety');

styleAxes(ax);

% Propellant reserve

ax = nexttile;

b = bar(S.FuelRemaining_kg, ...
    'FaceColor','flat');

b.CData = colors;

hold on;

yline(reserve,'--','Required reserve', ...
    'Color',cUnsafe,'LineWidth',1.5);

yline(R0.metrics.fuelRemaining, ...
    ':','Nominal','Color',cNom);

ylim([0 2500]);

xticks(1:6);
xticklabels(labels);

ylabel('Remaining Propellant [kg]');
title('Propellant Availability');

styleAxes(ax);

% Saturation duration

ax = nexttile;

b = bar(S.SaturationTime_s, ...
    'FaceColor','flat');

b.CData = colors;

for i = 1:6
    text(i,S.SaturationTime_s(i)+0.6, ...
        sprintf('%.2f',S.SaturationTime_s(i)), ...
        'Color','w', ...
        'HorizontalAlignment','center');
end

ylim([0 30]);

xticks(1:6);
xticklabels(labels);

ylabel('Duration [s]');
title('Throttle Saturation');

styleAxes(ax);

% Initial thrust deficit

ax = nexttile;

b = bar(initialDeficit,'FaceColor','flat');

b.CData = colors;

for i = 1:6
    text(i,initialDeficit(i)+0.10, ...
        sprintf('%.2f',initialDeficit(i)), ...
        'Color','w', ...
        'HorizontalAlignment','center');
end

ylim([0 max(1,max(initialDeficit)*1.25)]);

xticks(1:6);
xticklabels(labels);

ylabel('Thrust Deficit [kN]');
title('Initial Deficit at Failure Activation');

styleAxes(ax);

saveFigure(f1,outputFolder, ...
    'CAT_Presentation_01_MissionPerformance');

%% 5. FIGURE 2: PROPULSION RESPONSE

f2 = newFigure('Propulsion Response');

tl = tiledlayout(f2,3,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

title(tl, ...
    'CAT-LANDER | AVAILABLE THRUST AND THROTTLE', ...
    'Color','w','FontSize',18);

% Select three representative experiments:
% 2A: full compensation
% 2D: early severe degradation
% 2F: late severe degradation

selected = [1 4 6];

for j = 1:numel(selected)

    i = selected(j);

    R = Runs{i};

    % Actual thrust and capacity

    ax = nexttile;

    plot(R0.time,R0.thrust/1000, ...
        '--','Color',cNom, ...
        'LineWidth',1.4);

    hold on;

    plot(R.time,R.thrust/1000, ...
        'Color',colors(i,:), ...
        'LineWidth',2);

    stairs(R.time,R.availableThrust/1000, ...
        'Color',cUnsafe, ...
        'LineWidth',1.8);

    xline(R.failure.time,':w','Failure');

    xlim([0 40]);
    ylim([28 46]);

    xlabel('Time [s]');
    ylabel('Thrust [kN]');

    title(sprintf( ...
        '%s | %.0f%% Loss at %.0f m', ...
        char(labels(i)), ...
        S.ThrustLoss_pct(i), ...
        S.FailureAltitude_m(i)));

    if j==1
        legend('Nominal','Delivered', ...
            'Available','Location','best');
    end

    styleAxes(ax);

    % Actual throttle only

    ax = nexttile;

    plot(R0.time,100*R0.throttle, ...
        '--','Color',cNom, ...
        'LineWidth',1.4);

    hold on;

    plot(R.time,100*R.throttle, ...
        'Color',colors(i,:), ...
        'LineWidth',2);

    yline(100,'--','Maximum throttle', ...
        'Color',cUnsafe);

    xline(R.failure.time,':w');

    xlim([0 40]);
    ylim([0 110]);

    xlabel('Time [s]');
    ylabel('Actual Throttle [%]');

    title(sprintf( ...
        '%s | Saturation: %.2f s', ...
        char(labels(i)), ...
        R.metrics.saturationTime));

    if j==1
        legend('Nominal','Actual', ...
            'Location','southwest');
    end

    styleAxes(ax);

end

saveFigure(f2,outputFolder, ...
    'CAT_Presentation_02_PropulsionResponse');

%% 6. FIGURE 3: FAILURE TOLERANCE

f3 = newFigure('Failure Tolerance');

tl = tiledlayout(f3,1,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

title(tl, ...
    'CAT-LANDER | PROPULSION FAILURE TOLERANCE', ...
    'Color','w','FontSize',18);

% Failure envelope

ax = nexttile;

hold on;

safe = logical(A.SafeTouchdown);

scatter(A.ThrustLoss_pct(safe), ...
    A.FailureAltitude_m(safe), ...
    35,cSafe,'filled', ...
    'DisplayName','Tested safe');

scatter(A.ThrustLoss_pct(~safe), ...
    A.FailureAltitude_m(~safe), ...
    35,cUnsafe,'filled', ...
    'DisplayName','Tested unsafe');

Es = sortrows(E,'FailureAltitude_m');

plot(Es.ImmediateSaturationLoss_pct, ...
    Es.FailureAltitude_m, ...
    '--d','Color',cGold, ...
    'LineWidth',2, ...
    'DisplayName','Immediate saturation');

plot(Es.EstimatedBoundary_pct, ...
    Es.FailureAltitude_m, ...
    '-s','Color','w', ...
    'LineWidth',2, ...
    'DisplayName','Estimated boundary');

for i = 1:height(E)

    text(E.MaxTestedSafeLoss_pct(i)+0.20, ...
        E.FailureAltitude_m(i)+35, ...
        sprintf('%.3f%%', ...
        E.MaxTestedSafeLoss_pct(i)), ...
        'Color','w','FontSize',12);

end

xlim([20 30.5]);
ylim([0 900]);

xticks(20:1:30);
yticks([100 400 800]);

xlabel('Thrust Capacity Loss [%]');
ylabel('Failure Altitude [m]');

title('Verified Failure Envelope');

legend('Location','best');

styleAxes(ax);

% Boundary sensitivity detail

ax = nexttile;

hold on;

altitudes = [800 400 100];

envelopeColors = [
    cBlue
    cGold
    colors(6,:)
];

for i = 1:3

    D = A(A.FailureAltitude_m==altitudes(i),:);

    D = sortrows(D,'ThrustLoss_pct');

    plot(D.ThrustLoss_pct, ...
        D.TouchdownSpeed_mps, ...
        '-o','Color',envelopeColors(i,:), ...
        'LineWidth',1.8, ...
        'MarkerSize',4, ...
        'DisplayName',sprintf('%.0f m', ...
        altitudes(i)));

end

yline(speedLimit,'--','Safety limit', ...
    'Color',cUnsafe, ...
    'HandleVisibility','off');

yline(abs(R0.metrics.finalVelocity), ...
    ':','Nominal','Color',cNom, ...
    'HandleVisibility','off');

xlim([23 24.5]);
ylim([0 2]);

xticks(23:0.25:24.5);

xticklabels({
    '23.00','23.25','23.50', ...
    '23.75','24.00','24.25','24.50'
});

xlabel('Thrust Capacity Loss [%]');
ylabel('Touchdown Speed [m/s]');

title('Safe-Touchdown Boundary Detail');

legend('Location','northwest');

styleAxes(ax);

saveFigure(f3,outputFolder, ...
    'CAT_Presentation_03_FailureTolerance');

%% 7. FIGURE 4: TERMINAL DESCENT

f4 = newFigure('Terminal Descent');

tl = tiledlayout(f4,2,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

title(tl, ...
    'CAT-LANDER | TERMINAL DESCENT COMPARISON', ...
    'Color','w','FontSize',18);

% Altitude trajectory

ax = nexttile;

plot(R0.time,R0.altitude, ...
    '--','Color',cNom, ...
    'LineWidth',2, ...
    'DisplayName','Nominal');

hold on;

for i = 1:6

    R = Runs{i};

    plot(R.time,R.altitude, ...
        'Color',colors(i,:), ...
        'LineWidth',1.5, ...
        'DisplayName',char(labels(i)));

end

xlim([0 40]);
ylim([0 1000]);

xlabel('Time [s]');
ylabel('Altitude [m]');

title('Descent Trajectories');

legend('Location','northeast');

styleAxes(ax);

% Vertical velocity

ax = nexttile;

plot(R0.time,R0.velocity, ...
    '--','Color',cNom, ...
    'LineWidth',2);

hold on;

for i = 1:6

    R = Runs{i};

    plot(R.time,R.velocity, ...
        'Color',colors(i,:), ...
        'LineWidth',1.5);

end

yline(-speedLimit,'--', ...
    'Color',cUnsafe);

xlim([0 40]);
ylim([-50 0]);

xlabel('Time [s]');
ylabel('Vertical Velocity [m/s]');

title('Braking Performance');

styleAxes(ax);

% Final 100 m phase portrait

ax = nexttile;

plot(R0.altitude,R0.velocity, ...
    '--','Color',cNom, ...
    'LineWidth',2);

hold on;

for i = 1:6

    R = Runs{i};

    plot(R.altitude,R.velocity, ...
        'Color',colors(i,:), ...
        'LineWidth',1.8);

    scatter(0,R.velocity(end), ...
        45,colors(i,:),'filled');

end

yline(-speedLimit,'--','Safety limit', ...
    'Color',cUnsafe);

set(ax,'XDir','reverse');

xlim([0 100]);
ylim([-30 0]);

xlabel('Altitude [m]');
ylabel('Vertical Velocity [m/s]');

title('Final 100 m');

styleAxes(ax);

% Final 5 m: safe trajectories

ax = nexttile;

plot(R0.altitude,R0.velocity, ...
    '--','Color',cNom, ...
    'LineWidth',2, ...
    'DisplayName','Nominal');

hold on;

for i = 1:3

    R = Runs{i};

    plot(R.altitude,R.velocity, ...
        'Color',colors(i,:), ...
        'LineWidth',1.8, ...
        'DisplayName',char(labels(i)));

end

yline(-speedLimit,'--','Safety limit', ...
    'Color',cUnsafe, ...
    'HandleVisibility','off');

set(ax,'XDir','reverse');

xlim([0 5]);
ylim([-4 0]);

xlabel('Altitude [m]');
ylabel('Vertical Velocity [m/s]');

title('Final 5 m | Successful Cases');

legend('Location','best');

styleAxes(ax);

saveFigure(f4,outputFolder, ...
    'CAT_Presentation_04_TerminalDescent');

%% 8. EXPORT PRESENTATION SUMMARY

PresentationSummary = table( ...
    labels', ...
    S.ThrustLoss_pct, ...
    S.FailureAltitude_m, ...
    S.TouchdownSpeed_mps, ...
    S.FuelRemaining_kg, ...
    S.PeakThrottle_pct, ...
    initialDeficit, ...
    S.SaturationTime_s, ...
    S.MissionSuccess, ...
    'VariableNames',{ ...
    'Case','ThrustLoss_pct', ...
    'FailureAltitude_m', ...
    'TouchdownSpeed_mps', ...
    'FuelRemaining_kg', ...
    'PeakThrottle_pct', ...
    'InitialThrustDeficit_kN', ...
    'SaturationTime_s', ...
    'MissionSuccess'});

writetable(PresentationSummary, ...
    fullfile(outputFolder, ...
    'CAT_Presentation_Summary.csv'));

fprintf('\n========================================\n');
fprintf(' PRESENTATION EXPORT COMPLETE\n');
fprintf('========================================\n\n');

fprintf('Four engineering dashboards exported.\n');
fprintf('PNG and editable FIG formats saved.\n');
fprintf('Presentation summary CSV saved.\n');
fprintf('Physics simulations executed: 0\n');
fprintf('Original results modified: NO\n\n');

fprintf('Output folder:\n%s\n',outputFolder);

%% LOCAL FUNCTIONS

function path = findResult(filename)

    files = dir(fullfile( ...
        pwd,'Results','**',filename));

    assert(~isempty(files), ...
        'Missing result file: %s',filename);

    assert(numel(files)==1, ...
        'Multiple copies found: %s',filename);

    path = fullfile(files(1).folder, ...
        files(1).name);

end

function fig = newFigure(name)

    fig = figure( ...
        'Name',name, ...
        'Color',[0.08 0.09 0.12], ...
        'Position',[60 60 1600 900]);

end

function styleAxes(ax)

    set(ax, ...
        'Color',[0.12 0.14 0.18], ...
        'XColor',[0.90 0.90 0.90], ...
        'YColor',[0.90 0.90 0.90], ...
        'GridColor',[0.65 0.65 0.65], ...
        'GridAlpha',0.20, ...
        'FontSize',12, ...
        'LineWidth',1);

    grid(ax,'on');

    ax.Title.Color = [1 1 1];

    lgd = ax.Legend;

    if ~isempty(lgd)

        lgd.TextColor = [1 1 1];

        lgd.Color = [0.12 0.14 0.18];

        lgd.EdgeColor = [0.4 0.4 0.4];

    end

end

function saveFigure(fig,folder,name)

    drawnow;

    exportgraphics(fig, ...
        fullfile(folder,[name '.png']), ...
        'Resolution',300);

    savefig(fig, ...
        fullfile(folder,[name '.fig']));

    fprintf('[EXPORTED] %s\n',name);

end
