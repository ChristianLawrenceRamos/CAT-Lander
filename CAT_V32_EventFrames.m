function CAT_V32_EventFrames()
% CAT_V32_EVENTFRAMES
% Regenerate the seven event views from stored trajectories.
% Does not re-integrate. Writes cinematic and telemetry PNGs.

outDir = fullfile('Results','V32_Frames');
if ~isfolder(outDir)
    mkdir(outDir);
end

jobs = { ...
    'CorrectiveTVC','S4-H',7,'Healthy TVC, true-scale gimbal'
    'GimbalRestriction','S4-R3',7,'Restricted +/-3 deg stop'
    'LockedGimbal','S4-L0',7,'Locked gimbal, command is not the nozzle angle'
    'LateralDescent','S8-R100',1,'100 m lateral divert'
    'LateralDescent_Top','S8-R100',8,'100 m divert, top-down map'
    'PropulsionFailure','S9-L30',1,'30 percent thrust loss'
    'PropellantDepletion','7B-840',1,'Trial 840 coast after depletion'
    };

rows = {};
for k = 1:size(jobs,1)
    fprintf('Frame %s\n',jobs{k,1});
    loaded = CAT_ScenarioRegistry('load',jobs{k,2});
    [Q,R] = frameSample(loaded,jobs{k,2});
    report = renderPair(outDir,jobs{k,1},jobs{k,4}, ...
        R,loaded.P,loaded.meta,Q,jobs{k,3});
    rows(end+1,:) = {jobs{k,1},jobs{k,2},jobs{k,3}, ...
        report.cinematicGold,report.cinematicPlume, ...
        report.hudGold,report.inFrame,report.inLimits, ...
        report.visualPending,report.pass}; %#ok<AGROW>
end

T = cell2table(rows,'VariableNames',{ ...
    'Frame','Scenario','Camera','CinematicGold','CinematicPlume', ...
    'HudGold','InFrame','InLimits','VisualPending','Pass'});
writetable(T,fullfile(outDir,'CAT_V32_EventFrameChecks.csv'));
disp(T);
if ~all(T.Pass)
    error('V3.2 event-frame checks failed.');
end
fprintf('V32 EVENT FRAMES %d / %d\n',sum(T.Pass),height(T));

end

function [Q,R] = frameSample(loaded,id)

R = loaded.R;
P = loaded.P;
A = CAT_Replay('build',R);
switch id
    case 'S4-H'
        k = peakAfter(R.gimbal,R.time,R.perturbTime);
    case 'S4-R3'
        k = peakAfter(R.gimbal,R.time,R.perturbTime);
    case 'S4-L0'
        k = peakAfter(R.theta,R.time,R.perturbTime);
    case 'S8-R100'
        [~,k] = max(abs(R.theta));
    case 'S9-L30'
        k = find(R.engineHealth < 0.75 & R.altitude < 390,1,'first');
        if isempty(k)
            error('S9-L30 did not record the thrust-loss sample.');
        end
    case '7B-840'
        k = find(R.fuel <= 1e-6 & R.thrust < 1,1,'first');
        if isempty(k)
            error('Trial 840 has no stored coast sample.');
        end
    otherwise
        error('No frame rule for %s.',id);
end
Q = CAT_Replay('sample',A,R,P,R.time(k));

end

function k = peakAfter(values,time,t0)

use = time >= t0;
idx = find(use);
[~,local] = max(abs(values(idx)));
k = idx(local);

end

function report = renderPair(outDir,name,label,R,P,meta,Q,mode)

cfg = struct();
if isfield(R,'x'), cfg.pathX = R.x(:); else, cfg.pathX = zeros(size(R.time)); end
if isfield(R,'y'), cfg.pathY = R.y(:); else, cfg.pathY = zeros(size(R.time)); end

fig = figure('Visible','off','Color','k','Position',[40 40 1600 900], ...
    'MenuBar','none','ToolBar','none','NumberTitle','off');
panel = uipanel(fig,'Units','normalized','Position',[0.005 0.02 0.25 0.96], ...
    'BackgroundColor',[0.045 0.065 0.090],'BorderType','none');
ax = axes(fig,'Units','normalized','Position',[0.27 0.03 0.72 0.94], ...
    'Color','k');
stage = CAT_V32_Stage(ax,P,cfg);
H = CAT_Telemetry(panel);
stage.apply(Q);
CAT_TelemetryApply(H,Q,R,P,meta,Q.time,R.time(end));
kHist = find(R.time <= Q.time+1e-9,1,'last');
plot3(ax,cfg.pathX(1:kHist),cfg.pathY(1:kHist),R.altitude(1:kHist), ...
    'Color',[0.35 0.75 0.85],'LineWidth',1.4);
plot3(ax,0,0,0,'wo','MarkerSize',8);
title(ax,label,'Color','w','FontSize',12);
stage.camera(mode);
drawnow;
hudFile = fullfile(outDir,['CAT_V32_HUD_' name '.png']);
exportapp(fig,hudFile);
delete(panel);
ax.Position = [0 0 1 1];
stage.camera(mode);
drawnow;
check = CAT_ViewCheck(ax,stage.points());
cineFile = fullfile(outDir,['CAT_V32_Frame_' name '.png']);
exportgraphics(ax,cineFile,'Resolution',140,'BackgroundColor','k');
close(fig);

hud = CAT_ImageProbe(hudFile);
cine = CAT_ImageProbe(cineFile);
report.cinematicGold = cine.gold;
report.cinematicPlume = cine.plume;
report.hudGold = hud.gold;
report.inFrame = check.anyInFrame;
report.inLimits = check.allInLimits;
report.visualPending = false;
report.pass = check.anyInFrame && check.allInLimits && cine.vehicleLikely;

end
