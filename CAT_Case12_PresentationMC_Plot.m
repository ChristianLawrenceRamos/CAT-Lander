function CAT_Case12_PresentationMC_Plot(outDir)
% CAT_CASE12_PRESENTATIONMC_PLOT
% Reproducible presentation figures for the Case 12 presentation MC.
% Usage: CAT_Case12_PresentationMC_Plot
%    or: CAT_Case12_PresentationMC_Plot(outDir)

if nargin < 1 || isempty(outDir)
    outDir = fullfile('Results','V33_Experimental','Case12','PresentationMC');
end
figDir = fullfile(outDir,'Figures');
if ~isfolder(figDir), mkdir(figDir); end

csvFile = fullfile(outDir,'CAT_C12_PRES_Trials.csv');
assert(isfile(csvFile),'Missing trials CSV — run CAT_Case12_PresentationMC first.');
T = readtable(csvFile,'TextType','string');
repFile = fullfile(outDir,'CAT_C12_PRES_Report.mat');
baseline = struct('x0_m',8,'y0_m',4,'pathLabel','Commanded Path');
criteria = struct('maxMiss_m',15);
seed = 12500;
if isfile(repFile)
    S = load(repFile,'baseline','criteria','seed','summary');
    if isfield(S,'baseline'), baseline = S.baseline; end
    if isfield(S,'criteria'), criteria = S.criteria; end
    if isfield(S,'seed'), seed = S.seed; end
end

% Representative trial IDs from saved mats if present
repIds = strings(0,1); repTrials = [];
repDir = fullfile(outDir,'Representatives');
if isfolder(repDir)
    d = dir(fullfile(repDir,'CAT_C12_PRES_*.mat'));
    for k = 1:numel(d)
        M = load(fullfile(d(k).folder,d(k).name),'meta','batchTrial');
        if isfield(M,'batchTrial')
            repTrials(end+1) = M.batchTrial; %#ok<AGROW>
            if isfield(M,'meta') && isfield(M.meta,'label')
                repIds(end+1) = string(M.meta.label); %#ok<AGROW>
            else
                repIds(end+1) = string(d(k).name); %#ok<AGROW>
            end
        end
    end
end

colors = outcomeColors();
[cRGB,legNames] = colorize(T.outcome,colors);

%% A — 3-D starting-condition scatter
figA = figure('Color','w','Position',[40 40 1100 850],'Visible','off');
ax = axes(figA); hold(ax,'on'); grid(ax,'on');
% Plot solver fails with distinct marker if any
isFail = T.solverFailed == true | T.outcome == "SOLVER_FAIL";
isOk = ~isFail;
scatter3(ax,T.v_down_mps(isOk),T.v_cross_mps(isOk),T.pitch0_deg(isOk),36, ...
    cRGB(isOk,:), 'filled','MarkerEdgeColor',[0.2 0.2 0.2],'LineWidth',0.3);
if any(isFail)
    scatter3(ax,T.v_down_mps(isFail),T.v_cross_mps(isFail),T.pitch0_deg(isFail),70, ...
        'x','MarkerEdgeColor',colors.solver,'LineWidth',1.8);
end
% Label representatives
for k = 1:numel(repTrials)
    tr = repTrials(k);
    row = T.trial == tr;
    if ~any(row), continue; end
    text(ax,T.v_down_mps(row),T.v_cross_mps(row),T.pitch0_deg(row), ...
        sprintf('  %s (T%d)',shortId(repIds(k),tr),tr), ...
        'FontSize',9,'FontWeight','bold','Interpreter','none');
end
xlabel(ax,'Initial downward speed [m/s]');
ylabel(ax,'Initial cross-track velocity [m/s]');
zlabel(ax,'Initial pitch [deg]');
title(ax,{sprintf('Case 12 Presentation MC — starting conditions (seed %d, N=%d)', ...
    seed,height(T)); ...
    sprintf('Baseline (%.1f, %.1f) m | %s | pad (0,0)', ...
    baseline.x0_m,baseline.y0_m,baseline.pathLabel)});
view(ax,42,22);
legendPatches(ax,legNames,colors,any(isFail));
pathA = fullfile(figDir,'CAT_C12_PRES_FigA_StartScatter.png');
exportgraphics(figA,pathA,'Resolution',300);
savefig(figA,fullfile(figDir,'CAT_C12_PRES_FigA_StartScatter.fig'));
close(figA);

%% B — Top-down landing map (overview + zoom)
figB = figure('Color','w','Position',[40 40 1400 700],'Visible','off');
tl = tiledlayout(figB,1,2,'Padding','compact','TileSpacing','compact');

ax1 = nexttile(tl); hold(ax1,'on'); axis(ax1,'equal'); grid(ax1,'on');
plotLanding(ax1,T,cRGB,isFail,criteria,baseline,repTrials,repIds,false);
title(ax1,'Landing map — overview');

ax2 = nexttile(tl); hold(ax2,'on'); axis(ax2,'equal'); grid(ax2,'on');
plotLanding(ax2,T,cRGB,isFail,criteria,baseline,repTrials,repIds,true);
title(ax2,sprintf('Zoom near %.0f m circle',criteria.maxMiss_m));

nNoXY = sum(~T.touchdown);
sgtitle(tl,{sprintf('Case 12 Presentation MC — touchdown map (seed %d)',seed); ...
    sprintf('No touchdown coordinates: %d  |  Solver fails: %d  |  Circle radius %.0f m', ...
    nNoXY,sum(isFail),criteria.maxMiss_m)},'FontWeight','bold');
legendPatches(ax1,legNames,colors,any(isFail));

pathB = fullfile(figDir,'CAT_C12_PRES_FigB_LandingMap.png');
exportgraphics(figB,pathB,'Resolution',300);
savefig(figB,fullfile(figDir,'CAT_C12_PRES_FigB_LandingMap.fig'));
close(figB);

% Reproducible command stub
fid = fopen(fullfile(figDir,'CAT_C12_PRES_PlotCommand.txt'),'w');
fprintf(fid,'%% Reproducible plotting (after batch CSV exists)\n');
fprintf(fid,'CAT_Case12_PresentationMC_Plot(''%s'');\n',strrep(outDir,'\','/'));
fclose(fid);

fprintf('Wrote figures:\n  %s\n  %s\n',pathA,pathB);
fprintf('No-touchdown coordinate count: %d\n',nNoXY);

end

function plotLanding(ax,T,cRGB,isFail,criteria,baseline,repTrials,repIds,zoom)
hasXY = T.touchdown;
scatter(ax,T.touchdownX_m(hasXY & ~isFail),T.touchdownY_m(hasXY & ~isFail),28, ...
    cRGB(hasXY & ~isFail,:), 'filled','MarkerEdgeColor',[0.15 0.15 0.15],'LineWidth',0.25);
% Target + circle
th = linspace(0,2*pi,181);
plot(ax,0,0,'kp','MarkerSize',14,'MarkerFaceColor',[0.95 0.85 0.2],'LineWidth',1);
plot(ax,criteria.maxMiss_m*cos(th),criteria.maxMiss_m*sin(th),'k-','LineWidth',1.2);
plot(ax,baseline.x0_m,baseline.y0_m,'ks','MarkerSize',8,'MarkerFaceColor',[0.6 0.6 0.6]);
text(ax,baseline.x0_m,baseline.y0_m,'  IC','FontSize',8);
xlabel(ax,'Touchdown X [m]'); ylabel(ax,'Touchdown Y [m]');
for k = 1:numel(repTrials)
    tr = repTrials(k);
    row = find(T.trial == tr,1);
    if isempty(row) || ~T.touchdown(row), continue; end
    plot(ax,T.touchdownX_m(row),T.touchdownY_m(row),'o','MarkerSize',10, ...
        'MarkerEdgeColor','k','LineWidth',1.5);
    text(ax,T.touchdownX_m(row),T.touchdownY_m(row), ...
        sprintf('  %s',shortId(repIds(k),tr)),'FontSize',9,'FontWeight','bold');
end
if zoom
    lim = max(25,criteria.maxMiss_m*1.8);
    xlim(ax,[-lim lim]); ylim(ax,[-lim lim]);
else
    % Fit all contacts with pad
    xs = T.touchdownX_m(hasXY); ys = T.touchdownY_m(hasXY);
    if isempty(xs)
        xlim(ax,[-20 20]); ylim(ax,[-20 20]);
    else
        mx = max(max(abs(xs)),criteria.maxMiss_m)*1.15;
        my = max(max(abs(ys)),criteria.maxMiss_m)*1.15;
        m = max(mx,my);
        xlim(ax,[-m m]); ylim(ax,[-m m]);
    end
end
end

function colors = outcomeColors()
colors.green = [0.15 0.65 0.30];
colors.orange = [0.92 0.55 0.10];
colors.red = [0.85 0.18 0.16];
colors.solver = [0.35 0.35 0.40];
end

function [rgb,leg] = colorize(outcome,colors)
n = numel(outcome);
rgb = zeros(n,3);
for k = 1:n
    switch outcome(k)
        case "GREEN", rgb(k,:) = colors.green;
        case "ORANGE", rgb(k,:) = colors.orange;
        case "RED", rgb(k,:) = colors.red;
        otherwise, rgb(k,:) = colors.solver;
    end
end
leg = ["Green — all requirements","Orange — vertical OK, other fail", ...
    "Red — vertical fail / no contact"];
end

function legendPatches(ax,legNames,colors,showSolver)
h = gobjects(0);
h(end+1) = plot(ax,nan,nan,'o','MarkerFaceColor',colors.green,'MarkerEdgeColor','k'); %#ok<AGROW>
h(end+1) = plot(ax,nan,nan,'o','MarkerFaceColor',colors.orange,'MarkerEdgeColor','k'); %#ok<AGROW>
h(end+1) = plot(ax,nan,nan,'o','MarkerFaceColor',colors.red,'MarkerEdgeColor','k'); %#ok<AGROW>
names = cellstr(legNames);
if showSolver
    h(end+1) = plot(ax,nan,nan,'x','Color',colors.solver,'LineWidth',1.5); %#ok<AGROW>
    names{end+1} = 'Solver failure';
end
legend(ax,h,names,'Location','best','Interpreter','none');
end

function s = shortId(label,tr)
label = char(string(label));
if contains(label,'Best','IgnoreCase',true)
    s = 'C12-PRES-Best';
elseif contains(label,'Typical','IgnoreCase',true)
    s = 'C12-PRES-Typical';
elseif contains(label,'dangerous','IgnoreCase',true) || contains(label,'Danger','IgnoreCase',true)
    s = 'C12-PRES-Danger';
else
    s = sprintf('T%d',tr);
end
end
