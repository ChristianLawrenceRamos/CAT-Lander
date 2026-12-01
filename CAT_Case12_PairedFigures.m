function CAT_Case12_PairedFigures(nomDir,stressDir,rep)
% CAT_CASE12_PAIREDFIGURES
% Paired presentation figures for nominal vs thrust-loss Case 12 MC.
% Saves under Results\...\PresentationMC\PairedFigures\ (not HUD).
%
% CAT_Case12_PairedFigures
% CAT_Case12_PairedFigures(nomDir,stressDir,rep)

if nargin < 1 || isempty(nomDir)
    nomDir = fullfile('Results','V33_Experimental','Case12','PresentationMC');
end
if nargin < 2 || isempty(stressDir)
    stressDir = fullfile(nomDir,'ThrustLoss');
end
if nargin < 3
    rep = struct();
end

figDir = fullfile(nomDir,'PairedFigures');
if ~isfolder(figDir), mkdir(figDir); end

Nom = load(fullfile(nomDir,'CAT_C12_PRES_Report.mat'));
assert(isfile(fullfile(stressDir,'CAT_C12_STRESS_Report.mat')), ...
    'Stress report missing — run CAT_Case12_PresentationStress first.');
St = load(fullfile(stressDir,'CAT_C12_STRESS_Report.mat'));

Tn = Nom.T;
Ts = St.Ts;
assert(height(Tn)==500 && height(Ts)==500,'Expected 500 paired trials.');
assert(isequal(Tn.trial,Ts.trial),'Trial IDs must match.');

% Shared starting-condition coordinates (perturbations about baseline)
% Baseline nominal: v_down=50, v_cross=0, pitch=0
xd = Tn.v_down_mps - Nom.baseline.v_down_nominal_mps;
yc = Tn.v_cross_mps - Nom.baseline.vcross_nominal_mps;
zp = Tn.pitch0_deg - Nom.baseline.pitch_nominal_deg;
xd2 = Ts.v_down_mps - Nom.baseline.v_down_nominal_mps;
yc2 = Ts.v_cross_mps - Nom.baseline.vcross_nominal_mps;
zp2 = Ts.pitch0_deg - Nom.baseline.pitch_nominal_deg;
assert(max(abs(xd-xd2))<1e-12 && max(abs(yc-yc2))<1e-12 && max(abs(zp-zp2))<1e-12, ...
    'Starting-condition coordinates differ between panels.');

% Representative highlight
repTrial = [];
if isstruct(rep) && isfield(rep,'trial'), repTrial = rep.trial; end
if isempty(repTrial)
    f = fullfile(stressDir,'Representatives','CAT_C12_STRESS_Unsafe.mat');
    if isfile(f)
        M = load(f,'batchTrial');
        repTrial = M.batchTrial;
    end
end

colors = struct('green',[0.15 0.65 0.30],'orange',[0.92 0.55 0.10], ...
    'red',[0.85 0.18 0.16],'solver',[0.35 0.35 0.40]);
camAz = 42; camEl = 22;
xlims = [min(xd)-0.15, max(xd)+0.15];
ylims = [min(yc)-0.05, max(yc)+0.05];
zlims = [min(zp)-0.15, max(zp)+0.15];

%% --- Paired 3-D starting-condition scatter ---
figS = figure('Color','w','Position',[40 40 1500 700],'Visible','off');
tl = tiledlayout(figS,1,2,'Padding','compact','TileSpacing','compact');

ax1 = nexttile(tl);
n1 = plotScatterPanel(ax1,xd,yc,zp,Tn.outcome,Tn.solverFailed,colors, ...
    camAz,camEl,xlims,ylims,zlims,repTrial, ...
    sprintf('Nominal (seed 12500)  G=%d O=%d R=%d Fail=%d', ...
    sum(Tn.outcome=="GREEN"),sum(Tn.outcome=="ORANGE"), ...
    sum(Tn.outcome=="RED"),sum(Tn.solverFailed)));

ax2 = nexttile(tl);
n2 = plotScatterPanel(ax2,xd,yc,zp,Ts.outcome,Ts.solverFailed,colors, ...
    camAz,camEl,xlims,ylims,zlims,repTrial, ...
    sprintf('Thrust loss %.0f%% @ %.0f m  G=%d O=%d R=%d Fail=%d', ...
    100*St.thrustLoss,St.jamAlt, ...
    sum(Ts.outcome=="GREEN"),sum(Ts.outcome=="ORANGE"), ...
    sum(Ts.outcome=="RED"),sum(Ts.solverFailed))); % jamAlt saved on report

assert(n1==500 && n2==500,'Expected 500 dots per scatter panel (got %d / %d).',n1,n2);
sgtitle(tl,{ ...
    'Case 12 Presentation MC — paired starting conditions'; ...
    sprintf('Baseline (8,4) m | axes = perturbations from (v_{down},v_{cross},pitch)=(50,0,0)')}, ...
    'FontWeight','bold');

pathS_png = fullfile(figDir,'CAT_C12_PAIRED_FigA_StartScatter.png');
pathS_fig = fullfile(figDir,'CAT_C12_PAIRED_FigA_StartScatter.fig');
exportgraphics(figS,pathS_png,'Resolution',300);
savefig(figS,pathS_fig);
close(figS);

%% --- Paired top-down landing maps ---
figM = figure('Color','w','Position',[40 40 1500 700],'Visible','off');
tl2 = tiledlayout(figM,1,2,'Padding','compact','TileSpacing','compact');
circleR = Nom.criteria.maxMiss_m;

% Common map limits from both contact sets
xAll = [Tn.touchdownX_m(Tn.touchdown); Ts.touchdownX_m(Ts.touchdown)];
yAll = [Tn.touchdownY_m(Tn.touchdown); Ts.touchdownY_m(Ts.touchdown)];
if isempty(xAll)
    mlim = max(25,circleR*1.5);
else
    mlim = max([max(abs(xAll)),max(abs(yAll)),circleR])*1.15;
end

axm1 = nexttile(tl2);
plotMap(axm1,Tn,colors,circleR,mlim,repTrial, ...
    sprintf('Nominal landings  contacts=%d  noContact=%d  Fail=%d', ...
    sum(Tn.touchdown),sum(~Tn.touchdown & ~Tn.solverFailed),sum(Tn.solverFailed)));

axm2 = nexttile(tl2);
plotMap(axm2,Ts,colors,circleR,mlim,repTrial, ...
    sprintf('Stressed landings  contacts=%d  noContact=%d  Fail=%d', ...
    sum(Ts.touchdown),sum(~Ts.touchdown & ~Ts.solverFailed),sum(Ts.solverFailed)));

sgtitle(tl2,{ ...
    'Case 12 Presentation MC — paired top-down landing maps'; ...
    sprintf('%.0f m landing circle | contact points only | outlined = representative T%d', ...
    circleR,ternary(isempty(repTrial),-1,repTrial))},'FontWeight','bold');

pathM_png = fullfile(figDir,'CAT_C12_PAIRED_FigB_LandingMap.png');
pathM_fig = fullfile(figDir,'CAT_C12_PAIRED_FigB_LandingMap.fig');
exportgraphics(figM,pathM_png,'Resolution',300);
savefig(figM,pathM_fig);
close(figM);

% Also export stressed-only 3-D scatter (slide asset)
figX = figure('Color','w','Position',[40 40 900 750],'Visible','off');
ax = axes(figX);
plotScatterPanel(ax,xd,yc,zp,Ts.outcome,Ts.solverFailed,colors, ...
    camAz,camEl,xlims,ylims,zlims,repTrial, ...
    sprintf('Stressed start scatter  loss=%.0f%%  N=500',100*St.thrustLoss));
title(ax,sprintf('Thrust-loss starting conditions (seed 12500 ICs, loss %.0f%%)', ...
    100*St.thrustLoss));
pathX_png = fullfile(figDir,'CAT_C12_STRESS_FigA_StartScatter.png');
pathX_fig = fullfile(figDir,'CAT_C12_STRESS_FigA_StartScatter.fig');
exportgraphics(figX,pathX_png,'Resolution',300);
savefig(figX,pathX_fig);
close(figX);

fid = fopen(fullfile(figDir,'CAT_C12_PAIRED_PlotCommand.txt'),'w');
fprintf(fid,'%% Reproducible paired figures\n');
fprintf(fid,'CAT_Case12_PairedFigures;\n');
fprintf(fid,'%% Outputs:\n%%  %s\n%%  %s\n%%  %s\n',pathS_png,pathM_png,pathX_png);
fclose(fid);

fprintf('Paired figures written to %s\n',figDir);
fprintf('  Scatter dots verified: %d / %d\n',n1,n2);
fprintf('  %s\n  %s\n  %s\n',pathS_png,pathM_png,pathX_png);

end

function nPlot = plotScatterPanel(ax,xd,yc,zp,outcome,solverFailed,colors, ...
    camAz,camEl,xlims,ylims,zlims,repTrial,ttl)
hold(ax,'on'); grid(ax,'on');
isFail = logical(solverFailed) | outcome=="SOLVER_FAIL";
isOk = ~isFail;
rgb = zeros(numel(outcome),3);
for k = 1:numel(outcome)
    switch outcome(k)
        case "GREEN", rgb(k,:) = colors.green;
        case "ORANGE", rgb(k,:) = colors.orange;
        case "RED", rgb(k,:) = colors.red;
        otherwise, rgb(k,:) = colors.solver;
    end
end
scatter3(ax,xd(isOk),yc(isOk),zp(isOk),36,rgb(isOk,:), ...
    'filled','MarkerEdgeColor',[0.2 0.2 0.2],'LineWidth',0.25);
nPlot = sum(isOk);
if any(isFail)
    scatter3(ax,xd(isFail),yc(isFail),zp(isFail),70,'x', ...
        'MarkerEdgeColor',colors.solver,'LineWidth',1.8);
    nPlot = nPlot + sum(isFail);
end
% Baseline diamond at (0,0,0) in perturbation space
plot3(ax,0,0,0,'wd','MarkerSize',12,'MarkerFaceColor','w', ...
    'MarkerEdgeColor','k','LineWidth',1.2);
text(ax,0,0,0,'  Baseline','Color','k','FontSize',9,'FontWeight','bold');
if ~isempty(repTrial)
    plot3(ax,xd(repTrial),yc(repTrial),zp(repTrial),'o','MarkerSize',12, ...
        'MarkerEdgeColor','k','LineWidth',2.0);
    text(ax,xd(repTrial),yc(repTrial),zp(repTrial), ...
        sprintf('  Rep T%d',repTrial),'FontSize',9,'FontWeight','bold');
end
xlabel(ax,'\Delta downward speed [m/s]');
ylabel(ax,'\Delta cross-track vel. [m/s]');
zlabel(ax,'\Delta pitch [deg]');
title(ax,ttl,'Interpreter','none');
view(ax,camAz,camEl);
xlim(ax,xlims); ylim(ax,ylims); zlim(ax,zlims);
daspect(ax,[diff(xlims)/4, diff(ylims)/4, diff(zlims)/4]); % matched feel
set(ax,'XTickMode','auto','YTickMode','auto','ZTickMode','auto');
% Legend
h = gobjects(0);
h(end+1) = plot3(ax,nan,nan,nan,'o','MarkerFaceColor',colors.green,'MarkerEdgeColor','k'); %#ok<AGROW>
h(end+1) = plot3(ax,nan,nan,nan,'o','MarkerFaceColor',colors.orange,'MarkerEdgeColor','k'); %#ok<AGROW>
h(end+1) = plot3(ax,nan,nan,nan,'o','MarkerFaceColor',colors.red,'MarkerEdgeColor','k'); %#ok<AGROW>
h(end+1) = plot3(ax,nan,nan,nan,'x','Color',colors.solver,'LineWidth',1.5); %#ok<AGROW>
legend(ax,h,{'Green — full pass','Orange — vertical OK','Red — unsafe/no contact', ...
    'Solver failure'},'Location','northeast','Interpreter','none');
end

function plotMap(ax,T,colors,circleR,mlim,repTrial,ttl)
hold(ax,'on'); axis(ax,'equal'); grid(ax,'on');
has = logical(T.touchdown);
rgb = zeros(height(T),3);
for k = 1:height(T)
    switch T.outcome(k)
        case "GREEN", rgb(k,:) = colors.green;
        case "ORANGE", rgb(k,:) = colors.orange;
        case "RED", rgb(k,:) = colors.red;
        otherwise, rgb(k,:) = colors.solver;
    end
end
if any(has)
    scatter(ax,T.touchdownX_m(has),T.touchdownY_m(has),28,rgb(has,:), ...
        'filled','MarkerEdgeColor',[0.15 0.15 0.15],'LineWidth',0.25);
end
th = linspace(0,2*pi,181);
plot(ax,0,0,'kp','MarkerSize',14,'MarkerFaceColor',[0.95 0.85 0.2]);
plot(ax,circleR*cos(th),circleR*sin(th),'k-','LineWidth',1.3);
if ~isempty(repTrial) && T.touchdown(repTrial)
    plot(ax,T.touchdownX_m(repTrial),T.touchdownY_m(repTrial),'o', ...
        'MarkerSize',12,'MarkerEdgeColor','k','LineWidth',2);
    text(ax,T.touchdownX_m(repTrial),T.touchdownY_m(repTrial), ...
        sprintf('  Rep T%d',repTrial),'FontWeight','bold','FontSize',9);
end
xlim(ax,[-mlim mlim]); ylim(ax,[-mlim mlim]);
xlabel(ax,'Touchdown X [m]'); ylabel(ax,'Touchdown Y [m]');
title(ax,ttl,'Interpreter','none');
end

function y = ternary(cond,a,b)
if cond, y = a; else, y = b; end
end
