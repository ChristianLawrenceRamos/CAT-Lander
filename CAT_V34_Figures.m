function CAT_V34_Figures()
% CAT_V34_FIGURES
% Slide-ready figures from saved results. White background, dark labels.
% Does not modify Google Slides, the HUD, or archived Case 12 files.

root = fileparts(which('CAT_Parameters'));
out = fullfile(root, 'Results', 'V34_Presentation');
if ~isfolder(out), mkdir(out); end
exportCase12(root, fullfile(out, 'Case12StyleCheck'));
exportCase15(root, fullfile(out, 'Case15'));
exportCase16(root, fullfile(out, 'Case16'));
exportCase7(root, fullfile(out, 'Case7Backup'));
exportPolicies(root, fullfile(out, 'PairedMC'));
exportThrust(root, fullfile(out, 'BrakingPilot'));
fid = fopen(fullfile(out, 'CAT_V34_PLOT_COMMANDS.txt'), 'w');
fprintf(fid, 'cd(''%s'');\nCAT_V34_Figures;\n', root);
fclose(fid);
fprintf('V34 figures written under %s\n', out);

end

function exportCase12(root, out)
if ~isfolder(out), mkdir(out); end
nom = load(fullfile(root, 'Results', 'V33_Experimental', 'Case12', ...
    'PresentationMC', 'CAT_C12_PRES_Report.mat'));
st = load(fullfile(root, 'Results', 'V33_Experimental', 'Case12', ...
    'PresentationMC', 'ThrustLoss', 'CAT_C12_STRESS_Report.mat'));
Tn = nom.T; Ts = st.Ts;
repFile = fullfile(root, 'Results', 'V33_Experimental', 'Case12', ...
    'PresentationMC', 'ThrustLoss', 'Representatives', 'CAT_C12_STRESS_Unsafe.mat');
repTrial = 193;
if isfile(repFile)
    M = load(repFile, 'batchTrial');
    if isfield(M, 'batchTrial'), repTrial = M.batchTrial; end
end
loss = st.thrustLoss;
if isfield(st, 'jamAlt'), jam = st.jamAlt; else, jam = st.jamAltitude; end
labels = { ...
    sprintf('Nominal    G=%d  O=%d  R=%d  Fail=%d', ...
        countOut(Tn.outcome, "GREEN"), countOut(Tn.outcome, "ORANGE"), ...
        countOut(Tn.outcome, "RED"), sum(Tn.solverFailed)), ...
    sprintf('%.0f%% thrust loss at %.0f m    G=%d  O=%d  R=%d  Fail=%d', ...
        100 * loss, jam, countOut(Ts.outcome, "GREEN"), countOut(Ts.outcome, "ORANGE"), ...
        countOut(Ts.outcome, "RED"), sum(Ts.solverFailed))};
panels = {Tn, Ts};
xd = Tn.v_down_mps - 50;
yc = Tn.v_cross_mps;
zp = Tn.pitch0_deg;
saveScatter(out, 'CAT_V34_C12_StartScatter', ...
    'Case 12 — same starts, nominal and thrust loss', ...
    {'\Delta down speed [m/s]', 'Cross-track [m/s]', 'Pitch [deg]'}, ...
    {xd, xd}, {yc, yc}, {zp, zp}, ...
    {Tn.outcome, Ts.outcome}, {Tn.solverFailed, Ts.solverFailed}, labels, repTrial);
saveDartboard(out, 'CAT_V34_C12_LandingMap', ...
    'Case 12 — where the same starts touch down', panels, labels, 15, repTrial);
end

function exportCase15(root, out)
if ~isfolder(out), mkdir(out); end
eng = CAT_V34_EngineTable('table');
rank = readtable(fullfile(root, 'CAT_V34_ChatGPT_Review', 'tables', 'CAT_V34_POLICY_RANK.csv'));
keep = startsWith(string(rank.id), "C15-");
rank = rank(keep, :);
[~, order] = sort(rank.of1);
rank = rank(order, :);
fig = newFig();
tl = tiledlayout(fig, 1, 2, 'Padding', 'compact', 'TileSpacing', 'compact');
ax = nexttile(tl);
yyaxis(ax, 'left');
plot(ax, eng.OF, eng.Ffull_N / 1000, 'o-', 'Color', [0.10 0.25 0.55], ...
    'LineWidth', 1.8, 'MarkerFaceColor', [0.10 0.25 0.55], 'MarkerSize', 8);
ylabel(ax, 'Full-throttle vacuum thrust [kN]');
yyaxis(ax, 'right');
plot(ax, eng.OF, eng.Ivac_mps / 9.80665, 's-', 'Color', [0.55 0.20 0.15], ...
    'LineWidth', 1.8, 'MarkerFaceColor', [0.55 0.20 0.15], 'MarkerSize', 8);
ylabel(ax, 'Specific impulse Ivac/9.80665 [s]');
xlabel(ax, 'Mixture ratio O/F');
styleAx(ax);
title(ax, 'Frozen CEA engine at the 44,500 N scale');
ax.YAxis(1).Color = [0.10 0.25 0.55];
ax.YAxis(2).Color = [0.55 0.20 0.15];
ax2 = nexttile(tl);
bar(ax2, rank.of1, rank.fuelUsed_kg, 0.55, 'FaceColor', [0.15 0.45 0.30]);
xlabel(ax2, 'Mixture ratio O/F');
ylabel(ax2, 'Propellant used on the curved run [kg]');
ylim(ax2, [300 310]);
title(ax2, 'All five pass; O/F 4.5 uses the least');
styleAx(ax2);
title(tl, 'Case 15 — higher Isp uses less propellant; thrust falls as O/F falls');
savePair(fig, out, 'CAT_V34_C15_Sweep');
end

function exportCase16(root, out)
if ~isfolder(out), mkdir(out); end
file = fullfile(root, 'Results', 'V34_Cases', 'Case16', 'CAT_C16-45-55-H250.mat');
S = load(file, 'R');
rank = readtable(fullfile(root, 'CAT_V34_ChatGPT_Review', 'tables', 'CAT_V34_POLICY_RANK.csv'));
ids = ["C15-OF5p5", "C15-OF4p5", "C16-45-55-H250"];
labels = {'O/F 5.5', 'O/F 4.5', '4.5 then 5.5'};
fuel = nan(1, 3);
for k = 1:3
    hit = strcmp(string(rank.id), ids(k));
    fuel(k) = rank.fuelUsed_kg(hit);
end
fig = newFig();
tl = tiledlayout(fig, 1, 2, 'Padding', 'compact', 'TileSpacing', 'compact');
ax = nexttile(tl);
yyaxis(ax, 'left');
plot(ax, S.R.time, S.R.altitude, 'Color', [0.10 0.25 0.55], 'LineWidth', 1.8);
hold(ax, 'on');
yline(ax, 250, '--', '250 m switch', 'Color', [0.45 0.15 0.15], 'LineWidth', 1.3, ...
    'LabelHorizontalAlignment', 'left');
ylabel(ax, 'Altitude [m]');
yyaxis(ax, 'right');
plot(ax, S.R.time, S.R.OF, 'Color', [0.55 0.28 0.10], 'LineWidth', 1.8);
ylim(ax, [4 7]);
ylabel(ax, 'Commanded O/F');
xlabel(ax, 'Time [s]');
if isfinite(S.R.metrics.switchTime_s)
    xline(ax, S.R.metrics.switchTime_s, '-', 'Switch', 'Color', [0.25 0.25 0.25], ...
        'LabelVerticalAlignment', 'middle');
end
styleAx(ax);
ax.YAxis(1).Color = [0.10 0.25 0.55];
ax.YAxis(2).Color = [0.55 0.28 0.10];
title(ax, 'Schedule switches at the first descending 250 m');
ax2 = nexttile(tl);
bar(ax2, fuel, 0.6, 'FaceColor', [0.15 0.45 0.30]);
set(ax2, 'XTickLabel', labels);
ylabel(ax2, 'Propellant used [kg]');
ylim(ax2, [min(fuel) - 1, max(fuel) + 1]);
title(ax2, 'The two-phase run does not beat O/F 4.5');
styleAx(ax2);
title(tl, 'Case 16 — two-phase schedule on the nominal curved descent');
savePair(fig, out, 'CAT_V34_C16_Schedule');
end

function exportCase7(root, out)
file = fullfile(root, 'Results', 'Case07_MonteCarlo', 'CAT_Case07_Trials.csv');
if ~isfile(file), return; end
if ~isfolder(out), mkdir(out); end
T = readtable(file);
outcome = strings(height(T), 1);
outcome(T.MissionSuccess == 1) = "GREEN";
outcome(T.MissionSuccess == 0 & T.SafeTouchdown == 1) = "ORANGE";
outcome(T.SafeTouchdown == 0) = "RED";
solver = false(height(T), 1);
fig = newFig();
ax = axes(fig);
n = plotCloud(ax, T.Altitude_m, T.Velocity_mps, T.ThrustCapacity, outcome, solver, []);
styleAx(ax);
xlabel(ax, 'Altitude [m]');
ylabel(ax, 'Vertical speed [m/s]');
zlabel(ax, 'Thrust capacity');
title(ax, sprintf('Case 7 backup — 1-D Monte Carlo inputs, no landing map   G=%d O=%d R=%d', ...
    countOut(outcome, "GREEN"), countOut(outcome, "ORANGE"), countOut(outcome, "RED")));
view(ax, 42, 22);
addSharedLegend(fig, ax);
assert(n == height(T));
savePair(fig, out, 'CAT_V34_C7_StartScatter');
end

function exportPolicies(root, out)
file = fullfile(root, 'Results', 'V34_PairedMC', 'CAT_V34_PAIRED_Report.mat');
if ~isfile(file), return; end
if ~isfolder(out), mkdir(out); end
S = load(file, 'T', 'summary');
T = S.T;
ids = {'OF55', 'OF45', 'SCHED'};
names = {'O/F 5.5', 'O/F 4.5', '4.5 then 5.5 at 250 m'};
sameOutcome = isequal(T.OF55_outcome, T.OF45_outcome) && ...
    isequal(T.OF55_outcome, T.SCHED_outcome);
landGap = max([ ...
    max(abs(T.OF55_x - T.OF45_x)), max(abs(T.OF55_y - T.OF45_y)), ...
    max(abs(T.OF45_x - T.SCHED_x)), max(abs(T.OF45_y - T.SCHED_y))]);
nearLanding = landGap < 0.05;
xd = T.v_down_mps - 50; yc = T.v_cross_mps; zp = T.pitch0_deg;
rep = S.summary.highlightTrial;
if sameOutcome || nearLanding
    labels = {sprintf('O/F 5.5 coloring    G=%d  O=%d  R=%d  Fail=%d', ...
        countOut(T.OF55_outcome, "GREEN"), countOut(T.OF55_outcome, "ORANGE"), ...
        countOut(T.OF55_outcome, "RED"), sum(T.OF55_solver))};
    heading = 'Paired Monte Carlo — one start cloud; landing locations agree';
    if ~sameOutcome
        heading = sprintf(['Paired Monte Carlo — one start cloud. ' ...
            'T%d is the only outcome that changes'], rep);
    end
    saveScatter(fullfile(out, 'Main'), 'CAT_V34_MC_StartScatter', heading, ...
        {'\Delta down speed [m/s]', 'Cross-track [m/s]', 'Pitch [deg]'}, ...
        {xd}, {yc}, {zp}, {T.OF55_outcome}, {T.OF55_solver}, labels, rep);
    saveCompact(fullfile(out, 'Main'), T, S.summary);
else
    labels = cell(1, 3);
    outs = cell(1, 3); fails = cell(1, 3); xs = cell(1, 3); ys = cell(1, 3); zs = cell(1, 3);
    for k = 1:3
        outs{k} = T.(ids{k} + "_outcome");
        fails{k} = T.(ids{k} + "_solver");
        xs{k} = xd; ys{k} = yc; zs{k} = zp;
        labels{k} = sprintf('%s    G=%d  O=%d  R=%d  Fail=%d', names{k}, ...
            countOut(outs{k}, "GREEN"), countOut(outs{k}, "ORANGE"), ...
            countOut(outs{k}, "RED"), sum(fails{k}));
    end
    saveScatter(fullfile(out, 'Main'), 'CAT_V34_MC_StartScatter', ...
        'Paired Monte Carlo — same starts, three policies', ...
        {'\Delta down speed [m/s]', 'Cross-track [m/s]', 'Pitch [deg]'}, ...
        xs, ys, zs, outs, fails, labels, rep);
end
% Full panels always kept as backup.
labels = cell(1, 3); outs = cell(1, 3); fails = cell(1, 3);
panels = cell(1, 3); xs = cell(1, 3); ys = cell(1, 3); zs = cell(1, 3);
for k = 1:3
    outs{k} = T.(ids{k} + "_outcome");
    fails{k} = T.(ids{k} + "_solver");
    xs{k} = xd; ys{k} = yc; zs{k} = zp;
    labels{k} = sprintf('%s    G=%d  O=%d  R=%d  Fail=%d', names{k}, ...
        countOut(outs{k}, "GREEN"), countOut(outs{k}, "ORANGE"), ...
        countOut(outs{k}, "RED"), sum(fails{k}));
    P = table(T.(ids{k} + "_touchdown"), T.(ids{k} + "_x"), T.(ids{k} + "_y"), outs{k}, ...
        'VariableNames', {'touchdown', 'touchdownX_m', 'touchdownY_m', 'outcome'});
    panels{k} = P;
end
saveScatter(fullfile(out, 'Backup'), 'CAT_V34_MC_StartScatter_ThreePanels', ...
    'Backup — three-policy starting-condition panels', ...
    {'\Delta down speed [m/s]', 'Cross-track [m/s]', 'Pitch [deg]'}, ...
    xs, ys, zs, outs, fails, labels, rep);
saveDartboard(fullfile(out, 'Backup'), 'CAT_V34_MC_LandingMap', ...
    'Backup — three-policy landing maps', panels, labels, 15, rep);
end

function saveCompact(out, T, summary)
if ~isfolder(out), mkdir(out); end
fig = newFig();
tl = tiledlayout(fig, 1, 2, 'Padding', 'compact', 'TileSpacing', 'compact');
ax = nexttile(tl);
pass = [summary.counts.pass];
bar(ax, pass, 0.6, 'FaceColor', [0.15 0.45 0.30]);
set(ax, 'XTickLabel', {'O/F 5.5', 'O/F 4.5', '4.5 then 5.5'});
ylabel(ax, 'Mission passes out of 500');
ylim(ax, [0 560]);
text(ax, 1:numel(pass), pass + 12, compose('%d', pass(:)), ...
    'HorizontalAlignment', 'center', 'FontSize', 12, 'FontWeight', 'bold');
title(ax, 'Pass count');
styleAx(ax);
ax2 = nexttile(tl);
d45 = T.OF55_fuel(T.OF55_mission & T.OF45_mission) - T.OF45_fuel(T.OF55_mission & T.OF45_mission);
dS = T.OF45_fuel(T.OF45_mission & T.SCHED_mission) - T.SCHED_fuel(T.OF45_mission & T.SCHED_mission);
hold(ax2, 'on');
boxchart(ax2, ones(numel(d45), 1), d45, 'BoxFaceColor', [0.15 0.45 0.30]);
boxchart(ax2, 2 * ones(numel(dS), 1), dS, 'BoxFaceColor', [0.20 0.35 0.60]);
yline(ax2, 0, 'k-');
set(ax2, 'XTick', [1 2], 'XTickLabel', {'5.5 minus 4.5', '4.5 minus schedule'});
ylabel(ax2, 'Propellant difference on shared passes [kg]');
title(ax2, 'Positive means the second policy uses less');
styleAx(ax2);
title(tl, 'Paired Monte Carlo — passes and propellant differences');
savePair(fig, out, 'CAT_V34_MC_Results');
end

function exportThrust(root, out)
note = fullfile(root, 'Results', 'V34_BrakingPilot', 'CAT_V34_BRAKE_EXAMPLE.txt');
if ~isfile(note), return; end
if ~isfolder(out), mkdir(out); end
txt = fileread(note);
loss = sscanf(extractAfter(txt, 'loss='), '%f', 1);
trial = sscanf(extractAfter(txt, 'trial='), '%f', 1);
ids = { ...
    sprintf('V34BR-LOSS%d-OF55-T%d', round(loss * 100), trial), ...
    sprintf('V34BR-LOSS%d-OF45-T%d', round(loss * 100), trial)};
names = {'O/F 5.5', 'O/F 4.5'};
fig = newFig();
tl = tiledlayout(fig, 1, 2, 'Padding', 'compact', 'TileSpacing', 'compact');
for k = 1:2
    file = fullfile(root, 'Results', 'V34_BrakingPilot', 'Representatives', ['CAT_' ids{k} '.mat']);
    if ~isfile(file), return; end
    S = load(file, 'R');
    ax = nexttile(tl);
    plotThrustPanel(ax, S.R, names{k});
end
title(tl, sprintf('Braking pilot — trial %d, %.0f%% thrust loss at 400 m', trial, 100 * loss));
savePair(fig, out, 'CAT_V34_Brake_Thrust');
end

function plotThrustPanel(ax, R, name)
hold(ax, 'on');
atMax = abs(R.throttle - 1) < 1e-6;
yl = [0, 55];
if any(atMax)
    d = diff([false; atMax(:); false]);
    starts = find(d == 1);
    stops = find(d == -1) - 1;
    for k = 1:numel(starts)
        x1 = R.time(starts(k));
        x2 = R.time(stops(k));
        patch(ax, [x1 x2 x2 x1], [yl(1) yl(1) yl(2) yl(2)], [0.85 0.85 0.85], ...
            'EdgeColor', 'none', 'FaceAlpha', 0.8);
    end
end
hCmd = plot(ax, R.time, R.commandedThrust / 1000, 'Color', [0.15 0.15 0.15], 'LineWidth', 1.2);
hAvail = plot(ax, R.time, R.availableThrust / 1000, '--', 'Color', [0.70 0.15 0.15], 'LineWidth', 1.4);
hDel = plot(ax, R.time, R.thrust / 1000, 'Color', [0.10 0.25 0.55], 'LineWidth', 1.6);
if isfinite(R.failure.time)
    xline(ax, R.failure.time, ':', '400 m loss', 'Color', [0.45 0.15 0.15], ...
        'LabelHorizontalAlignment', 'left');
end
if isfield(R, 'metrics') && isfield(R.metrics, 'switchTime_s') && isfinite(R.metrics.switchTime_s)
    xline(ax, R.metrics.switchTime_s, '--', 'O/F switch', 'Color', [0.15 0.35 0.15]);
end
ylim(ax, yl);
styleAx(ax);
xlabel(ax, 'Time [s]');
ylabel(ax, 'Thrust [kN]');
title(ax, name);
hSat = patch(ax, nan, nan, [0.85 0.85 0.85], 'EdgeColor', 'none', 'FaceAlpha', 0.8);
lg = legend(ax, [hSat, hCmd, hAvail, hDel], ...
    {'At maximum throttle', 'Commanded', 'Available ceiling', 'Delivered'}, ...
    'Location', 'southwest');
set(lg, 'Color', 'w', 'TextColor', 'k', 'EdgeColor', 'k');
end

function saveScatter(out, name, heading, axisLabels, xs, ys, zs, outcomes, fails, titles, repTrial)
if ~isfolder(out), mkdir(out); end
n = numel(xs);
fig = newFig();
tl = tiledlayout(fig, 1, n, 'Padding', 'compact', 'TileSpacing', 'compact');
allX = cat(1, xs{:}); allY = cat(1, ys{:}); allZ = cat(1, zs{:});
lims = {padLim(allX), padLim(allY), padLim(allZ)};
axLast = gobjects(1, n);
for k = 1:n
    ax = nexttile(tl);
    plotCloud(ax, xs{k}, ys{k}, zs{k}, outcomes{k}, fails{k}, repTrial);
    styleAx(ax);
    xlabel(ax, axisLabels{1}); ylabel(ax, axisLabels{2}); zlabel(ax, axisLabels{3});
    title(ax, titles{k});
    view(ax, 42, 22);
    xlim(ax, lims{1}); ylim(ax, lims{2}); zlim(ax, lims{3});
    axLast(k) = ax;
end
addSharedLegend(tl, axLast(1));
title(tl, heading);
savePair(fig, out, name);
end

function saveDartboard(out, name, heading, panels, titles, circleR, repTrial)
if ~isfolder(out), mkdir(out); end
n = numel(panels);
xy = [];
nMiss = zeros(1, n);
for k = 1:n
    has = logical(panels{k}.touchdown);
    nMiss(k) = sum(~has);
    xy = [xy; panels{k}.touchdownX_m(has), panels{k}.touchdownY_m(has)]; %#ok<AGROW>
end
span = max(abs(xy), [], 'all');
if isempty(span) || ~isfinite(span), span = 1; end
tight = span < 0.35 * circleR;
if tight
    half = max(span * 1.35, 0.05);
    unit = 100;
    unitName = 'cm';
else
    half = max(span * 1.15, circleR);
    unit = 1;
    unitName = 'm';
end
fig = newFig();
tl = tiledlayout(fig, 2, n, 'Padding', 'compact', 'TileSpacing', 'compact');
for k = 1:n
    ax = nexttile(tl);
    drawContacts(ax, panels{k}, repTrial, half * unit, unit);
    styleAx(ax);
    axis(ax, 'equal');
    xlim(ax, [-half half] * unit); ylim(ax, [-half half] * unit);
    xlabel(ax, ['Touchdown X [' unitName ']']);
    ylabel(ax, ['Touchdown Y [' unitName ']']);
    title(ax, sprintf('%s\nOff map (no contact): %d', titles{k}, nMiss(k)));
end
for k = 1:n
    ax = nexttile(tl);
    drawContacts(ax, panels{k}, repTrial, circleR, 1);
    th = linspace(0, 2 * pi, 181);
    plot(ax, circleR * cos(th), circleR * sin(th), 'k-', 'LineWidth', 1.1);
    styleAx(ax);
    axis(ax, 'equal');
    xlim(ax, [-circleR circleR] * 1.08); ylim(ax, [-circleR circleR] * 1.08);
    xlabel(ax, 'X [m]'); ylabel(ax, 'Y [m]');
    title(ax, '15 m circle');
end
title(tl, heading);
savePair(fig, out, name);
end

function n = plotCloud(ax, x, y, z, outcome, solverFailed, repTrial)
hold(ax, 'on');
c = colors();
rgb = colorRows(outcome);
isFail = logical(solverFailed) | outcome == "SOLVER_FAIL";
scatter3(ax, x(~isFail), y(~isFail), z(~isFail), 28, rgb(~isFail, :), ...
    'filled', 'MarkerEdgeColor', [0.15 0.15 0.15], 'LineWidth', 0.2);
if any(isFail)
    scatter3(ax, x(isFail), y(isFail), z(isFail), 48, 'x', ...
        'MarkerEdgeColor', c.solver, 'LineWidth', 1.4);
end
if ~isempty(repTrial)
    plot3(ax, x(repTrial), y(repTrial), z(repTrial), 'o', ...
        'MarkerSize', 13, 'MarkerEdgeColor', 'k', 'LineWidth', 1.8);
    text(ax, x(repTrial), y(repTrial), z(repTrial), sprintf('  T%d', repTrial), ...
        'FontWeight', 'bold', 'Color', 'k', 'FontSize', 11);
end
n = numel(x);
end

function drawContacts(ax, T, repTrial, ~, unit)
hold(ax, 'on');
c = colors();
has = logical(T.touchdown);
rgb = colorRows(T.outcome);
if any(has)
    scatter(ax, T.touchdownX_m(has) * unit, T.touchdownY_m(has) * unit, 28, rgb(has, :), ...
        'filled', 'MarkerEdgeColor', [0.15 0.15 0.15], 'LineWidth', 0.2);
end
plot(ax, 0, 0, 'p', 'MarkerSize', 14, 'MarkerFaceColor', c.pad, 'MarkerEdgeColor', 'k');
if ~isempty(repTrial) && repTrial <= height(T) && T.touchdown(repTrial)
    plot(ax, T.touchdownX_m(repTrial) * unit, T.touchdownY_m(repTrial) * unit, 'o', ...
        'MarkerSize', 13, 'MarkerEdgeColor', 'k', 'LineWidth', 1.8);
    text(ax, T.touchdownX_m(repTrial) * unit, T.touchdownY_m(repTrial) * unit, ...
        sprintf('  T%d', repTrial), 'FontWeight', 'bold', 'Color', 'k', 'FontSize', 11);
end
end

function addSharedLegend(parent, ax)
c = colors();
hold(ax, 'on');
h(1) = plot3(ax, nan, nan, nan, 'o', 'MarkerFaceColor', c.green, 'MarkerEdgeColor', 'k');
h(2) = plot3(ax, nan, nan, nan, 'o', 'MarkerFaceColor', c.orange, 'MarkerEdgeColor', 'k');
h(3) = plot3(ax, nan, nan, nan, 'o', 'MarkerFaceColor', c.red, 'MarkerEdgeColor', 'k');
h(4) = plot3(ax, nan, nan, nan, 'x', 'Color', c.solver, 'LineWidth', 1.4);
lg = legend(ax, h, {'Full mission pass', 'Vertical pass, other miss', ...
    'Unsafe contact or no contact', 'Solver failure'}, 'Orientation', 'horizontal');
if isa(parent, 'matlab.graphics.layout.TiledChartLayout')
    lg.Layout.Tile = 'south';
end
end

function rgb = colorRows(outcome)
c = colors();
rgb = repmat(c.solver, numel(outcome), 1);
rgb(outcome == "GREEN", :) = repmat(c.green, sum(outcome == "GREEN"), 1);
rgb(outcome == "ORANGE", :) = repmat(c.orange, sum(outcome == "ORANGE"), 1);
rgb(outcome == "RED", :) = repmat(c.red, sum(outcome == "RED"), 1);
end

function c = colors()
c.green = [0.13 0.55 0.24];
c.orange = [0.90 0.46 0.05];
c.red = [0.78 0.14 0.12];
c.solver = [0.25 0.25 0.28];
c.pad = [0.92 0.72 0.08];
end

function lim = padLim(v)
lim = [min(v) max(v)];
pad = 0.08 * max(diff(lim), 1e-6);
lim = lim + [-pad pad];
end

function n = countOut(outcome, name)
n = sum(outcome == name);
end

function fig = newFig()
fig = figure('Color', 'w', 'Units', 'inches', 'Position', [0.4 0.4 13.33 7.5], ...
    'Visible', 'off', 'MenuBar', 'none', 'ToolBar', 'none');
end

function styleAx(ax)
set(ax, 'Color', 'w', 'XColor', 'k', 'YColor', 'k', 'ZColor', 'k', ...
    'GridColor', [0.78 0.78 0.78], 'FontSize', 12, 'LineWidth', 0.9, ...
    'TickDir', 'out', 'Box', 'on');
grid(ax, 'on');
end

function savePair(fig, out, name)
if ~isfolder(out), mkdir(out); end
exportgraphics(fig, fullfile(out, [name '.png']), 'Resolution', 180, 'BackgroundColor', 'w');
savefig(fig, fullfile(out, [name '.fig']));
close(fig);
end
