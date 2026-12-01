function CAT_V32_Compare()
% CAT_V32_COMPARE
% Side-by-side replays synchronized by stored simulation time.
% Each panel freezes at its own terminal sample.

outDir = fullfile('Results','V32_Compare');
if ~isfolder(outDir)
    mkdir(outDir);
end

pairs = { ...
    'Case01','Case02E',1,'Nominal descent versus 30% loss at 400 m'
    'S4-H','S4-L0',7,'Healthy TVC versus locked gimbal'
    'Case01','7B-840',1,'Case 1 propellant load versus trial 840 depletion'
    'S8-REF','S9-L30',1,'Lateral reference versus 30% thrust loss'
    };

for p = 1:size(pairs,1)
    fprintf('Compare %s | %s\n',pairs{p,1},pairs{p,2});
    left = CAT_ScenarioRegistry('load',pairs{p,1});
    right = CAT_ScenarioRegistry('load',pairs{p,2});
    renderPair(outDir,left,right,pairs{p,3},pairs{p,4},p);
end
fprintf('V32 COMPARE STILLS WRITTEN\n');

end

function renderPair(outDir,left,right,mode,caption,index)

% Each side is its own figure. Printing two 3D axes from one
% figure left the first camera on the automatic view, so the
% earlier lander disappeared once the vehicles were near the
% surface. The panels are composed after each export.
figL = figure('Visible','off','Color','k','Position',[40 40 900 760], ...
    'MenuBar','none','ToolBar','none','NumberTitle','off');
figR = figure('Visible','off','Color','k','Position',[40 40 900 760], ...
    'MenuBar','none','ToolBar','none','NumberTitle','off');
axL = axes(figL,'Position',[0 0 1 1],'Color','k');
axR = axes(figR,'Position',[0 0 1 1],'Color','k');
stageL = CAT_V32_Stage(axL,left.P,pathCfg(left.R));
stageR = CAT_V32_Stage(axR,right.P,pathCfg(right.R));
AL = CAT_Replay('build',left.R);
AR = CAT_Replay('build',right.R);
times = [12, 28, max(left.R.time(end),right.R.time(end))];
for k = 1:numel(times)
    showSide(axL,stageL,AL,left,times(k),mode);
    showSide(axR,stageR,AR,right,times(k),mode);
    drawnow;
    fileL = [tempname '.png'];
    fileR = [tempname '.png'];
    exportgraphics(axL,fileL,'Resolution',110);
    exportgraphics(axR,fileR,'Resolution',110);
    composePair(outDir,index,times(k),caption,fileL,fileR);
    delete(fileL);
    delete(fileR);
end
close(figL);
close(figR);

end

function composePair(outDir,index,time,caption,fileL,fileR)

IL = imread(fileL);
IR = imread(fileR);
rows = max(size(IL,1),size(IR,1));
IL = padImage(IL,rows);
IR = padImage(IR,rows);
fig = figure('Visible','off','Color','k','Position',[40 40 1680 860], ...
    'MenuBar','none','ToolBar','none','NumberTitle','off');
ax = axes(fig,'Position',[0.01 0.02 0.98 0.88]);
image(ax,[IL IR]);
axis(ax,'image');
axis(ax,'off');
annotation(fig,'textbox',[0.08 0.90 0.84 0.08], ...
    'String',sprintf('%s | shared clock T+%05.1f s',caption,time), ...
    'Color','w','EdgeColor','none','HorizontalAlignment','center', ...
    'FontSize',13,'FontWeight','bold','FitBoxToText','off');
drawnow;
print(fig,fullfile(outDir,sprintf( ...
    'CAT_V32_Compare_%02d_T%05.1f.png',index,time)), ...
    '-dpng','-r110');
close(fig);

end

function img = padImage(img,rows)

if size(img,1) < rows
    pad = zeros(rows-size(img,1),size(img,2),size(img,3),'like',img);
    img = [img; pad];
end

end

function showSide(ax,stage,A,loaded,time,mode)

ended = time > loaded.R.time(end)+1e-9;
sampleTime = min(time,loaded.R.time(end));
Q = CAT_Replay('sample',A,loaded.R,loaded.P,sampleTime);
stage.apply(Q);
stage.camera(mode);
delete(findall(ax,'Tag','v32status'));
if ended
    msg = sprintf('%s\nTERMINATED at %.2f s | frozen', ...
        loaded.meta.label,loaded.R.time(end));
    color = [1 0.55 0.35];
else
    msg = sprintf('%s\nT+%.2f s | alt %.1f m | Vz %+.2f m/s', ...
        loaded.meta.label,sampleTime,Q.altitude,Q.velocity);
    color = [0.92 0.95 1];
end
text(ax,0.03,0.97,msg,'Units','normalized','Tag','v32status', ...
    'Color',color,'FontSize',11,'FontWeight','bold', ...
    'VerticalAlignment','top','HorizontalAlignment','left');

end

function cfg = pathCfg(R)

cfg = struct();
if isfield(R,'x')
    cfg.pathX = R.x(:);
else
    cfg.pathX = zeros(numel(R.time),1);
end
if isfield(R,'y')
    cfg.pathY = R.y(:);
else
    cfg.pathY = zeros(numel(R.time),1);
end

end
