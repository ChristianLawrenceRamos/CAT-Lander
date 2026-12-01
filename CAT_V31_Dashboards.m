% CAT_V31_DASHBOARDS
% Dark presentation figures from saved supplementary tables.
% Does not rerun the trajectory studies.

clear;
clc;

outDir = fullfile('Results','V31_Presentation');
if ~isfolder(outDir)
    mkdir(outDir);
end

propellantEnvelope(outDir);
tvcComparison(outDir);
recoveryEnvelope(outDir);
combinedFailure(outDir);
monteCarloComparison(outDir);
lateralDivert(outDir);
thrustRecovery(outDir);
fprintf('V31 DASHBOARDS WRITTEN\n');

function propellantEnvelope(outDir)

screen = readtable(fullfile('Results','Case03_Refined', ...
    'CAT_Case03_Screen.csv'));
fig = darkFigure('Refined propellant operating envelope');
tl = tiledlayout(fig,1,2,'Padding','compact');
ax = nexttile(tl);
plot(ax,screen.initialPropellant_kg,screen.touchdownSpeed_mps, ...
    'o-','Color',[0.95 0.55 0.25],'LineWidth',1.3);
yline(ax,1,'--','Color',[0.9 0.3 0.3]);
xline(ax,247,':','Color',[0.8 0.8 0.8]);
xline(ax,248,':','Color',[0.4 0.9 0.6]);
styleAxis(ax,'Initial propellant [kg]','Touchdown speed [m/s]');
title(ax,'Safe-touchdown bracket 247-248 kg','Color','w');
ax = nexttile(tl);
plot(ax,screen.initialPropellant_kg,screen.fuelRemaining_kg, ...
    'o-','Color',[0.45 0.75 1],'LineWidth',1.3);
yline(ax,360,'--','Color',[0.9 0.3 0.3]);
xline(ax,618,':','Color',[0.8 0.8 0.8]);
xline(ax,619,':','Color',[0.4 0.9 0.6]);
styleAxis(ax,'Initial propellant [kg]','Propellant remaining [kg]');
title(ax,'Mission bracket 618-619 kg','Color','w');
exportFigure(fig,outDir,'01_PropellantEnvelope');

end

function tvcComparison(outDir)

T = readtable(fullfile('Results','Planar_Supplement', ...
    'CAT_Planar_Supplement_Summary.csv'));
keep = ["S4-REF","S4-H","S4-R3","S4-L0"];
T = T(ismember(string(T.id),keep),:);
fig = darkFigure('TVC failure comparison');
ax = axes(fig);
names = categorical(string(T.id),keep,'Ordinal',true);
bar(ax,names,[T.downrange_m,T.maxGimbal_deg,T.touchdownSpeed_mps]);
styleAxis(ax,'Case','Mixed units: m, deg, m/s');
legend(ax,{'Miss [m]','Peak gimbal [deg]','Touchdown speed [m/s]'}, ...
    'TextColor','w','Location','northwest');
title(ax,'Same +10 deg pitch perturbation at 400 m','Color','w');
exportFigure(fig,outDir,'02_TVCFailure');
writetable(T,fullfile(outDir,'02_TVCFailure.csv'));

end

function recoveryEnvelope(outDir)

M = readtable(fullfile('Results','Planar_Supplement', ...
    'CAT_Planar_RecoveryMap.csv'));
angles = unique(M.pitch_deg);
rates = unique(M.pitchRate_deg_s);
Z = nan(numel(rates),numel(angles));
for i = 1:height(M)
    ii = find(rates == M.pitchRate_deg_s(i));
    jj = find(angles == M.pitch_deg(i));
    Z(ii,jj) = M.maxGimbal_deg(i);
end
fig = darkFigure('Attitude recovery envelope');
ax = axes(fig);
imagesc(ax,angles,rates,Z);
set(ax,'YDir','normal','Color','k');
colormap(ax,parula);
cb = colorbar(ax);
cb.Color = 'w';
cb.Label.String = 'Peak gimbal [deg]';
cb.Label.Color = 'w';
styleAxis(ax,'Initial pitch [deg]','Initial pitch rate [deg/s]');
title(ax,'All screened cases met the contact corridor','Color','w');
exportFigure(fig,outDir,'03_AttitudeRecovery');
writetable(M,fullfile(outDir,'03_AttitudeRecovery.csv'));

end

function combinedFailure(outDir)

T = readtable(fullfile('Results','Planar_Supplement', ...
    'CAT_Planar_Supplement_Summary.csv'));
T = T(startsWith(string(T.id),'S6-'),:);
fig = darkFigure('Combined propulsion and TVC failure');
ax = axes(fig);
scatter(ax,T.touchdownSpeed_mps,T.downrange_m,80, ...
    categorical(string(T.id)),'filled');
styleAxis(ax,'Touchdown speed [m/s]','Downrange [m]');
title(ax,'0, 20, and 30 percent loss at three gimbal modes','Color','w');
exportFigure(fig,outDir,'04_CombinedFailure');
writetable(T,fullfile(outDir,'04_CombinedFailure.csv'));

end

function monteCarloComparison(outDir)

aFile = fullfile('Results','Case07_MonteCarlo','CAT_Case07_Intervals.csv');
bFile = fullfile('Results','Case07B_Stress','CAT_Case07B_Intervals.csv');
if ~isfile(bFile)
    fid = fopen(fullfile(outDir,'05_MonteCarlo_PENDING.txt'),'w');
    fprintf(fid,'Case 7B intervals were not available yet.\n');
    fclose(fid);
    return;
end
pending = fullfile(outDir,'05_MonteCarlo_PENDING.txt');
if isfile(pending)
    delete(pending);
end
A = readtable(aFile);
B = readtable(bFile);
labels = { ...
    'Safe touchdown','Reserve compliance', ...
    'Mission success','Throttle saturation'};
aNames = string(A.Metric);
bNames = string(B.Metric);
aPick = [findMetric(aNames,'Safe touchdown')
    findMetric(aNames,'Reserve compliance')
    findMetric(aNames,'Mission success')
    findMetric(aNames,'Throttle saturation')];
bPick = [findMetric(bNames,'Safe touchdown')
    findMetric(bNames,'Reserve compliance')
    findMetric(bNames,'Mission success')
    findMetric(bNames,'Throttle saturation')];
est = [A.Estimate(aPick), B.Estimate(bPick)];
lo = [A.Lower95(aPick), B.Lower95(bPick)];
hi = [A.Upper95(aPick), B.Upper95(bPick)];
fig = darkFigure('Case 7A and Case 7B');
ax = axes(fig);
bars = bar(ax,est,'grouped');
bars(1).FaceColor = [0.45 0.75 0.95];
bars(2).FaceColor = [0.95 0.55 0.28];
hold(ax,'on');
for i = 1:2
    errorbar(ax,bars(i).XEndPoints,est(:,i), ...
        est(:,i)-lo(:,i),hi(:,i)-est(:,i), ...
        'LineStyle','none','Color','w','LineWidth',1);
end
set(ax,'XTick',1:4,'XTickLabel',labels);
ylim(ax,[0 1.08]);
legend(ax,{'Case 7A, seed 267','Case 7B, seed 268'}, ...
    'TextColor','w','Color',[0.11 0.12 0.15],'Location','southwest');
styleAxis(ax,'','Rate');
title(ax,['Hypothetical uniform boxes. ', ...
    'Not measured flight probabilities.'],'Color','w');
exportFigure(fig,outDir,'05_MonteCarlo');
writetable(A,fullfile(outDir,'05_Case07A_Intervals.csv'));
writetable(B,fullfile(outDir,'05_Case07B_Intervals.csv'));

end

function lateralDivert(outDir)

T = readtable(fullfile('Results','Rigid_Supplement', ...
    'CAT_Rigid_Supplement_Summary.csv'));
S = T(startsWith(string(T.Case),'S8-R'),:);
fig = darkFigure('Three-dimensional lateral divert');
tl = tiledlayout(fig,1,2,'Padding','compact');
ax = nexttile(tl);
plot(ax,hypot(S.OffsetX_m,S.OffsetY_m),S.Miss_m,'o-','Color',[0.5 0.85 1]);
styleAxis(ax,'Initial offset [m]','Miss [m]');
title(ax,'Position error','Color','w');
ax = nexttile(tl);
plot(ax,hypot(S.OffsetX_m,S.OffsetY_m),S.PeakPitch_deg,'o-','Color',[1 0.6 0.35]);
yline(ax,8,'--','Color',[0.9 0.3 0.3]);
styleAxis(ax,'Initial offset [m]','Peak pitch [deg]');
title(ax,'8 deg gate is unchanged','Color','w');
exportFigure(fig,outDir,'06_LateralDivert');
writetable(S,fullfile(outDir,'06_LateralDivert.csv'));

end

function thrustRecovery(outDir)

T = readtable(fullfile('Results','Rigid_Supplement', ...
    'CAT_Rigid_Supplement_Summary.csv'));
S = T(startsWith(string(T.Case),'S9-'),:);
fig = darkFigure('Three-dimensional thrust-loss comparison');
ax = axes(fig);
plot(ax,100*S.ThrustLoss,S.VerticalSpeed_mps,'o-','Color',[1 0.45 0.35], ...
    'LineWidth',1.3);
yline(ax,1,'--','Color',[0.9 0.3 0.3]);
styleAxis(ax,'Thrust loss at 400 m [%]','Vertical touchdown speed [m/s]');
title(ax,'Matched (20, 10) m offset. Mission flag was not redefined.','Color','w');
exportFigure(fig,outDir,'07_ThrustLoss');
writetable(S,fullfile(outDir,'07_ThrustLoss.csv'));

end

function k = findMetric(names,fragment)

k = find(contains(names,fragment),1,'first');
if isempty(k)
    error('Dashboard metric was not found: %s',fragment);
end

end

function fig = darkFigure(name)

fig = figure('Visible','off','Color',[0.07 0.08 0.10], ...
    'Name',name,'Position',[60 60 1100 640]);

end

function styleAxis(ax,xLabel,yLabel)

set(ax,'Color',[0.11 0.12 0.15],'XColor','w','YColor','w', ...
    'GridColor',[0.4 0.4 0.45],'GridAlpha',0.35);
grid(ax,'on');
xlabel(ax,xLabel,'Color','w');
ylabel(ax,yLabel,'Color','w');

end

function exportFigure(fig,outDir,name)

exportgraphics(fig,fullfile(outDir,[name '.png']),'Resolution',160, ...
    'BackgroundColor',[0.07 0.08 0.10]);
savefig(fig,fullfile(outDir,[name '.fig']));
close(fig);

end
