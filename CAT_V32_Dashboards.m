function CAT_V32_Dashboards()
% CAT_V32_DASHBOARDS
% Presentation figures from saved tables. Does not resimulate.

outDir = fullfile('Results','V32_Presentation');
if ~isfolder(outDir)
    mkdir(outDir);
end

propellantEnvelope(outDir);
tvcComparison(outDir);
recoveryEnvelope(outDir);
combinedFailure(outDir);
monteCarlo(outDir);
lateralDivert(outDir);
thrustRecovery(outDir);
fprintf('V32 DASHBOARDS WRITTEN\n');

end

function propellantEnvelope(outDir)

screen = readtable(fullfile('Results','Case03_Refined','CAT_Case03_Screen.csv'));
bisect = readtable(fullfile('Results','Case03_Refined','CAT_Case03_Bisection.csv'));
fig = darkFigure('Case 3 propellant brackets',1400,860);
tl = tiledlayout(fig,2,2,'Padding','compact','TileSpacing','compact');

ax = nexttile(tl);
plotGuide(ax,screen.initialPropellant_kg,screen.touchdownSpeed_mps);
hold(ax,'on');
scatter(ax,bisect.mass_kg,bisect.speed_mps,36,[1 0.85 0.35],'s','filled');
yline(ax,1,'--','Color',[0.95 0.35 0.30],'Label','1 m/s limit', ...
    'LabelHorizontalAlignment','left');
xline(ax,247,':','Color',[0.75 0.75 0.75]);
xline(ax,248,':','Color',[0.40 0.90 0.55]);
styleAxis(ax,'Initial propellant [kg]','Vertical touchdown speed [m/s]');
title(ax,'Tested screen and bisection samples','Color','w');
legend(ax,{'10 kg screen','Visual guide only','1 kg bisection'}, ...
    'TextColor','w','Color',[0.11 0.12 0.15],'Location','northeast');

ax = nexttile(tl);
plotGuide(ax,screen.initialPropellant_kg,screen.fuelRemaining_kg);
hold(ax,'on');
scatter(ax,bisect.mass_kg,bisect.fuelRemaining_kg,36,[1 0.85 0.35],'s','filled');
yline(ax,360,'--','Color',[0.95 0.35 0.30],'Label','360 kg reserve');
xline(ax,618,':','Color',[0.75 0.75 0.75]);
xline(ax,619,':','Color',[0.40 0.90 0.55]);
styleAxis(ax,'Initial propellant [kg]','Propellant remaining [kg]');
title(ax,'Reserve requirement, dry mass 9,600 kg','Color','w');

ax = nexttile(tl);
near = bisect.mass_kg >= 240 & bisect.mass_kg <= 252;
scatter(ax,bisect.mass_kg(near),bisect.speed_mps(near),64, ...
    [0.45 0.78 1],'filled');
yline(ax,1,'--','Color',[0.95 0.35 0.30]);
xline(ax,247,':','247 kg fails','Color',[0.9 0.9 0.9], ...
    'LabelVerticalAlignment','middle');
xline(ax,248,':','248 kg passes','Color',[0.4 0.9 0.6], ...
    'LabelVerticalAlignment','middle');
styleAxis(ax,'Initial propellant [kg]','Vertical speed [m/s]');
title(ax,'Safe-touchdown bracket, tested samples only','Color','w');
xlim(ax,[244 251]);

ax = nexttile(tl);
near = bisect.mass_kg >= 610 & bisect.mass_kg <= 625;
scatter(ax,bisect.mass_kg(near),bisect.fuelRemaining_kg(near),64, ...
    [0.45 0.78 1],'filled');
yline(ax,360,'--','Color',[0.95 0.35 0.30],'Label','360 kg');
xline(ax,618,':','618 kg fails','Color',[0.9 0.9 0.9]);
xline(ax,619,':','619 kg passes','Color',[0.4 0.9 0.6]);
styleAxis(ax,'Initial propellant [kg]','Propellant remaining [kg]');
title(ax,'Mission-compliance bracket, tested samples only','Color','w');
xlim(ax,[612 623]);
exportFigure(fig,outDir,'01_PropellantEnvelope');

end

function tvcComparison(outDir)

T = readtable(fullfile('Results','Planar_Supplement', ...
    'CAT_Planar_Supplement_Summary.csv'));
keep = ["S4-REF","S4-H","S4-R3","S4-L0"];
labels = ["Undisturbed","Healthy +/-8 deg", ...
    "Restricted +/-3 deg","Locked gimbal"];
T = T(ismember(string(T.id),keep),:);
[~,order] = ismember(keep,string(T.id));
T = T(order,:);
fig = darkFigure('Case 4 TVC comparison',1400,520);
tl = tiledlayout(fig,1,3,'Padding','compact','TileSpacing','compact');
names = categorical(labels,labels,'Ordinal',true);
ax = nexttile(tl);
bar(ax,names,T.downrange_m,'FaceColor',[0.45 0.75 0.95]);
yline(ax,10,'--','Color',[0.95 0.35 0.30],'Label','10 m corridor');
styleAxis(ax,'Same +10 deg pitch jump at 400 m','Landing miss [m]');
title(ax,'Landing miss','Color','w');
ax = nexttile(tl);
bar(ax,names,T.maxGimbal_deg,'FaceColor',[0.95 0.62 0.28]);
yline(ax,8,'--','Color',[0.95 0.35 0.30],'Label','8 deg stop');
yline(ax,3,':','Color',[0.95 0.85 0.40],'Label','3 deg stop');
styleAxis(ax,'Same +10 deg pitch jump at 400 m','Peak gimbal [deg]');
title(ax,'Peak actual gimbal','Color','w');
ax = nexttile(tl);
bar(ax,names,T.touchdownSpeed_mps,'FaceColor',[0.55 0.85 0.55]);
yline(ax,1,'--','Color',[0.95 0.35 0.30],'Label','1 m/s limit');
styleAxis(ax,'Same +10 deg pitch jump at 400 m', ...
    'Vertical touchdown speed [m/s]');
title(ax,'Vertical touchdown speed','Color','w');
exportFigure(fig,outDir,'02_TVCFailure');
writetable(T,fullfile(outDir,'02_TVCFailure.csv'));

end

function recoveryEnvelope(outDir)

T = readtable(fullfile('Results','Planar_Supplement', ...
    'CAT_Planar_Supplement_Summary.csv'));
T = T(startsWith(string(T.id),'S5-'),:);
pitch = nan(height(T),1);
rate = nan(height(T),1);
for k = 1:height(T)
    token = regexp(char(T.id(k)),'S5-A([+-]\d+)-W([+-]\d+)','tokens');
    pitch(k) = str2double(token{1}{1});
    rate(k) = str2double(token{1}{2});
end
angles = unique(pitch);
rates = unique(rate);
gimbal = nan(numel(rates),numel(angles));
peak = nan(numel(rates),numel(angles));
finalPitch = nan(numel(rates),numel(angles));
for k = 1:height(T)
    ii = find(rates == rate(k));
    jj = find(angles == pitch(k));
    gimbal(ii,jj) = T.maxGimbal_deg(k);
    peak(ii,jj) = T.maxPitch_deg(k);
    finalPitch(ii,jj) = T.finalPitch_deg(k);
end
fig = darkFigure('Case 5 attitude recovery',1400,860);
tl = tiledlayout(fig,2,2,'Padding','compact','TileSpacing','compact');
ax = nexttile(tl);
drawMap(ax,angles,rates,gimbal,'Peak gimbal [deg]');
title(ax,'Peak gimbal, untested cells are blank','Color','w');
ax = nexttile(tl);
drawMap(ax,angles,rates,peak,'Peak pitch [deg]');
title(ax,'Peak attitude during the recovery','Color','w');
ax = nexttile(tl);
drawMap(ax,angles,rates,finalPitch,'Final pitch [deg]');
title(ax,'Final pitch, the 5 deg contact test','Color','w');
ax = nexttile(tl);
scatter(ax,T.maxPitch_deg,abs(T.finalPitch_deg),36,[0.45 0.78 1],'filled');
hold(ax,'on');
yline(ax,5,'--','Color',[0.95 0.35 0.30],'Label','5 deg final corridor');
styleAxis(ax,'Peak pitch during flight [deg]','Absolute final pitch [deg]');
title(ax,'Final compliance is not the peak excursion','Color','w');
exportFigure(fig,outDir,'03_AttitudeRecovery');
out = T;
out.pitch_deg = pitch;
out.pitchRate_deg_s = rate;
writetable(out,fullfile(outDir,'03_AttitudeRecovery.csv'));

end

function combinedFailure(outDir)

T = readtable(fullfile('Results','Planar_Supplement', ...
    'CAT_Planar_Supplement_Summary.csv'));
T = T(startsWith(string(T.id),'S6-'),:);
losses = [0 20 30];
modes = ["G8","G3","G0"];
modeLabel = ["Healthy +/-8 deg","Restricted +/-3 deg","Locked"];
speed = nan(3,3);
miss = nan(3,3);
for i = 1:3
    for j = 1:3
        id = sprintf('S6-L%02d-%s',losses(i),modes(j));
        row = T(string(T.id) == id,:);
        speed(i,j) = row.touchdownSpeed_mps;
        miss(i,j) = row.downrange_m;
    end
end
fig = darkFigure('Case 6 combined failures',1200,560);
tl = tiledlayout(fig,1,2,'Padding','compact','TileSpacing','compact');
ax = nexttile(tl);
bar(ax,categorical(modeLabel,modeLabel,'Ordinal',true),speed.','grouped');
yline(ax,1,'--','Color',[0.95 0.35 0.30],'Label','1 m/s');
styleAxis(ax,'Gimbal mode','Vertical touchdown speed [m/s]');
title(ax,'Vertical touchdown speed','Color','w');
legend(ax,{'0% loss','20% loss','30% loss'},'TextColor','w', ...
    'Color',[0.11 0.12 0.15]);
ax = nexttile(tl);
bar(ax,categorical(modeLabel,modeLabel,'Ordinal',true),miss.','grouped');
yline(ax,10,'--','Color',[0.95 0.35 0.30],'Label','10 m corridor');
styleAxis(ax,'Gimbal mode','Landing miss [m]');
title(ax,'Landing miss','Color','w');
exportFigure(fig,outDir,'04_CombinedFailure');
writetable(T,fullfile(outDir,'04_CombinedFailure.csv'));

end

function monteCarlo(outDir)

A = readtable(fullfile('Results','Case07_MonteCarlo','CAT_Case07_Intervals.csv'));
B = readtable(fullfile('Results','Case07B_Stress','CAT_Case07B_Intervals.csv'));
classes = readtable(fullfile('Results','Case07B_Stress','CAT_Case07B_Classes.csv'));
cond = readtable(fullfile('Results','Case07B_Stress','CAT_Case07B_Conditional.csv'));
trials = readtable(fullfile('Results','Case07B_Stress','CAT_Case07B_Trials.csv'));
mission = B(contains(string(B.Metric),'Mission'),:);
if abs(mission.Estimate-0.629) > 1e-12
    error('Case 7B mission rate does not match the verified file.');
end

labels = ["Safe touchdown","Reserve","Mission","Saturation"];
aNames = ["Safe touchdown","Reserve compliance","Mission success", ...
    "Throttle saturation occurred"];
bNames = ["Safe touchdown","Reserve compliance","Mission success", ...
    "Throttle saturation"];
est = zeros(4,2);
lo = zeros(4,2);
hi = zeros(4,2);
for k = 1:4
    est(k,1) = A.Estimate(string(A.Metric) == aNames(k));
    lo(k,1) = A.Lower95(string(A.Metric) == aNames(k));
    hi(k,1) = A.Upper95(string(A.Metric) == aNames(k));
    est(k,2) = B.Estimate(contains(string(B.Metric),bNames(k)));
    lo(k,2) = B.Lower95(contains(string(B.Metric),bNames(k)));
    hi(k,2) = B.Upper95(contains(string(B.Metric),bNames(k)));
end

fig = darkFigure('Case 7 Monte Carlo',1500,980);
tl = tiledlayout(fig,2,3,'Padding','compact','TileSpacing','compact');
ax = nexttile(tl);
bars = bar(ax,est,'grouped');
bars(1).FaceColor = [0.45 0.75 0.95];
bars(2).FaceColor = [0.95 0.55 0.28];
hold(ax,'on');
for i = 1:2
    errorbar(ax,bars(i).XEndPoints,est(:,i),est(:,i)-lo(:,i), ...
        hi(:,i)-est(:,i),'LineStyle','none','Color','w','LineWidth',1);
    for k = 1:4
        text(ax,bars(i).XEndPoints(k),est(k,i)+0.045, ...
            sprintf('%.1f%%',100*est(k,i)),'Color','w', ...
            'HorizontalAlignment','center','FontSize',8);
    end
end
set(ax,'XTick',1:4,'XTickLabel',cellstr(labels));
ylim(ax,[0 1.18]);
styleAxis(ax,'','Rate, n = 1000 each');
title(ax,'Saved Wilson 95% intervals','Color','w');
legend(ax,{'7A seed 267','7B seed 268'},'TextColor','w', ...
    'Color',[0.11 0.12 0.15],'Location','southwest');

ax = nexttile(tl);
exclusive = classes(1:4,:);
bar(ax,categorical(string(exclusive.Class),string(exclusive.Class), ...
    'Ordinal',true),exclusive.Count,'FaceColor',[0.55 0.75 0.95]);
styleAxis(ax,'Mutually exclusive Case 7B outcome','Trials');
title(ax,'629 + 154 + 169 + 48 = 1000','Color','w');
text(ax,0.5,0.9,'Depletion, 50 trials, overlaps these classes', ...
    'Units','normalized','Color','w','FontSize',8);

ax = nexttile(tl);
bar(ax,categorical(string(cond.Input),string(cond.Input),'Ordinal',true), ...
    [cond.FailureRateAtOrBelowMedian, cond.FailureRateAboveMedian],'grouped');
styleAxis(ax,'Input split at its sample median','Mission-failure rate');
title(ax,'Case 7B sensitivity, n = 500 each side','Color','w');
legend(ax,{'At or below median','Above median'},'TextColor','w', ...
    'Color',[0.11 0.12 0.15]);

ax = nexttile(tl);
histogram(ax,trials.ThrustLoss,12,'FaceColor',[0.95 0.55 0.28]);
styleAxis(ax,'Case 7B thrust loss','Trials');
title(ax,'Hypothetical uniform loss, not a flight rate','Color','w');
ax = nexttile(tl);
histogram(ax,trials.Propellant_kg,12,'FaceColor',[0.45 0.75 0.95]);
styleAxis(ax,'Case 7B initial propellant [kg]','Trials');
title(ax,'Uniform 150 to 2,400 kg input','Color','w');
ax = nexttile(tl);
histogram(ax,trials.FailureAltitude_m,12,'FaceColor',[0.55 0.85 0.55]);
styleAxis(ax,'Case 7B failure altitude [m]','Trials');
title(ax,'Uniform 100 to 700 m trigger','Color','w');
exportFigure(fig,outDir,'05_MonteCarlo');
writetable(A,fullfile(outDir,'05_Case07A_Intervals.csv'));
writetable(B,fullfile(outDir,'05_Case07B_Intervals.csv'));

representativeTrajectories(outDir);

end

function representativeTrajectories(outDir)

files = { ...
    'CAT_7B_Trial0768.mat','Trial 768 success'
    'CAT_7B_Trial0312.mat','Trial 312 unsafe'
    'CAT_7B_Trial0840.mat','Trial 840 depleted'
    'CAT_7B_Trial0134.mat','Trial 134 reserve short'
    'CAT_7B_Trial0260.mat','Trial 260 depleted early'
    };
colors = lines(5);
fig = darkFigure('Case 7B representative trajectories',1200,560);
tl = tiledlayout(fig,1,2,'Padding','compact','TileSpacing','compact');
axA = nexttile(tl);
axV = nexttile(tl);
hold(axA,'on');
hold(axV,'on');
for k = 1:size(files,1)
    S = load(fullfile('Results','Case07B_Stress','Representatives', ...
        files{k,1}),'R');
    plot(axA,S.R.time,S.R.altitude,'Color',colors(k,:),'LineWidth',1.2);
    plot(axV,S.R.time,S.R.velocity,'Color',colors(k,:),'LineWidth',1.2);
    markEvents(axA,S.R,colors(k,:));
    markEvents(axV,S.R,colors(k,:));
end
styleAxis(axA,'Time [s]','Altitude [m]');
styleAxis(axV,'Time [s]','Vertical velocity [m/s]');
title(axA,'Stored altitude and event markers','Color','w');
title(axV,'Stored vertical velocity','Color','w');
legend(axA,files(:,2),'TextColor','w','Color',[0.11 0.12 0.15], ...
    'Location','northeast');
exportFigure(fig,outDir,'05b_RepresentativeTrajectories');

end

function lateralDivert(outDir)

T = readtable(fullfile('Results','Rigid_Supplement', ...
    'CAT_Rigid_Supplement_Summary.csv'));
names = string(T.Case);
lineRows = startsWith(names,'S8-R') & names ~= "S8-REF";
S = T(lineRows,:);
offset = hypot(S.OffsetX_m,S.OffsetY_m);
[offset,order] = sort(offset);
S = S(order,:);
ref = T(names == "S8-REF",:);
fig = darkFigure('Case 8 lateral divert',1200,560);
tl = tiledlayout(fig,1,2,'Padding','compact','TileSpacing','compact');
ax = nexttile(tl);
plot(ax,offset,S.Miss_m,'o-','Color',[0.45 0.78 1],'LineWidth',1.2);
hold(ax,'on');
scatter(ax,hypot(ref.OffsetX_m,ref.OffsetY_m),ref.Miss_m,80, ...
    [1 0.85 0.3],'p','filled');
yline(ax,15,'--','Color',[0.95 0.35 0.30],'Label','15 m miss gate');
styleAxis(ax,'Initial offset [m]','Landing miss [m]');
title(ax,'Position accuracy','Color','w');
legend(ax,{'Offset sweep','(20, 10) m reference'},'TextColor','w', ...
    'Color',[0.11 0.12 0.15]);
ax = nexttile(tl);
plot(ax,offset,S.PeakPitch_deg,'o-','Color',[1 0.55 0.30],'LineWidth',1.2);
hold(ax,'on');
scatter(ax,hypot(ref.OffsetX_m,ref.OffsetY_m),ref.PeakPitch_deg,80, ...
    [1 0.85 0.3],'p','filled');
yline(ax,8,'--','Color',[0.95 0.35 0.30], ...
    'Label','8 deg peak-pitch gate');
styleAxis(ax,'Initial offset [m]','Peak pitch [deg]');
title(ax,'Peak pitch fails the mission gate off center','Color','w');
exportFigure(fig,outDir,'06_LateralDivert');
writetable([S; ref],fullfile(outDir,'06_LateralDivert.csv'));

end

function thrustRecovery(outDir)

T = readtable(fullfile('Results','Rigid_Supplement', ...
    'CAT_Rigid_Supplement_Summary.csv'));
S = T(startsWith(string(T.Case),'S9-'),:);
[~,order] = sort(S.ThrustLoss);
S = S(order,:);
fig = darkFigure('Case 9 matched-offset thrust loss',1100,560);
tl = tiledlayout(fig,1,2,'Padding','compact','TileSpacing','compact');
ax = nexttile(tl);
scatter(ax,100*S.ThrustLoss,S.VerticalSpeed_mps,70,[1 0.45 0.35],'filled');
hold(ax,'on');
yline(ax,1,'--','Color',[0.95 0.35 0.30],'Label','1 m/s vertical limit');
styleAxis(ax,'Tested thrust loss at 400 m [%]', ...
    'Vertical touchdown speed [m/s]');
title(ax,'No measured boundary between 20% and 25%','Color','w');
ax = nexttile(tl);
safe = double(S.SafeTouchdown);
mission = double(S.MissionSuccess);
lossLabel = string(round(100*S.ThrustLoss))+"%";
bar(ax,categorical(lossLabel,lossLabel,'Ordinal',true),[safe mission],'grouped');
ylim(ax,[-0.05 1.15]);
styleAxis(ax,'Tested loss, matched (20, 10) m start','Flag');
title(ax,'Vertical safety is not mission compliance','Color','w');
legend(ax,{'Vertical touchdown safe','Full mission success'}, ...
    'TextColor','w','Color',[0.11 0.12 0.15]);
exportFigure(fig,outDir,'07_ThrustLoss');
writetable(S,fullfile(outDir,'07_ThrustLoss.csv'));

end

function plotGuide(ax,x,y)

[x,order] = sort(x);
y = y(order);
plot(ax,x,y,'o','Color',[0.45 0.78 1],'MarkerFaceColor',[0.45 0.78 1]);
hold(ax,'on');
plot(ax,x,y,':','Color',[0.45 0.78 1],'LineWidth',1);

end

function drawMap(ax,angles,rates,Z,labelText)

image = imagesc(ax,angles,rates,Z);
image.AlphaData = isfinite(Z);
set(ax,'YDir','normal','Color',[0.42 0.43 0.46]);
colormap(ax,parula);
cb = colorbar(ax);
cb.Color = 'w';
cb.Label.String = labelText;
cb.Label.Color = 'w';
styleAxis(ax,'Initial pitch [deg]','Initial pitch rate [deg/s]');

end

function markEvents(ax,R,color)

if ~isfield(R,'eventTime') || isempty(R.eventTime)
    return
end
for k = 1:numel(R.eventTime)
    xline(ax,R.eventTime(k),':','Color',color,'LineWidth',0.8);
end

end

function fig = darkFigure(name,w,h)

fig = figure('Visible','off','Color',[0.07 0.08 0.10], ...
    'Name',name,'Position',[40 40 w h]);

end

function styleAxis(ax,xLabel,yLabel)

set(ax,'Color',[0.11 0.12 0.15],'XColor','w','YColor','w', ...
    'GridColor',[0.4 0.4 0.45],'GridAlpha',0.35,'FontSize',10);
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
