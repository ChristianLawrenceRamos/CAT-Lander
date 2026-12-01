function CAT_V33_Phase1_ExportProbe()
% Short Phase 1 media probe: Case 8 fixed-world + paths.
% Does not open interactive CAT_Animation.

outDir = fullfile('Results','V33_Phase1');
if ~isfolder(outDir), mkdir(outDir); end

loaded = CAT_ScenarioRegistry('load','S8-REF');
R = loaded.R; P = loaded.P; meta = loaded.meta;
A = CAT_Replay('build',R);
ref = CAT_MissionPaths('build',R,P,meta);

fps = 30;
videoSeconds = 8;
frameBudget = fps*videoSeconds;
t0 = R.time(1); t1 = R.time(end);
span = max(t1-t0,eps);
videoSpeed = max(span/(frameBudget/fps),1);
times = t0:videoSpeed/fps:t1;
if numel(times) > frameBudget, times = times(1:frameBudget); end
if times(end) < t1, times(end+1) = t1; end %#ok<AGROW>

fig = figure('Visible','off','Color','k','Position',[30 30 1280 720], ...
    'MenuBar','none','ToolBar','none');
ax = axes(fig,'Position',[0 0 1 1],'Color','k');
cfg = struct('showExhaustParticles',false,'showTrajectory',true);
if isfield(R,'x'), cfg.pathX = R.x(:); else, cfg.pathX = 0; end
if isfield(R,'y'), cfg.pathY = R.y(:); else, cfg.pathY = 0; end
stage = CAT_V32_Stage(ax,P,cfg);
refPlot = plot3(ax,ref.x,ref.y,ref.z,':','Color',[0.95 0.8 0.25],'LineWidth',1.6);
actPlot = plot3(ax,nan,nan,nan,'-','Color',[0.15 0.95 0.85],'LineWidth',2.2);
dotPlot = plot3(ax,nan,nan,nan,'o','MarkerSize',8, ...
    'MarkerFaceColor',[1 0.95 0.2],'MarkerEdgeColor','w');

file = fullfile(outDir,'CAT_V33_Phase1_Case8_FixedWorld_Paths.mp4');
if isfile(file), delete(file); end
w = VideoWriter(file,'MPEG-4');
w.FrameRate = fps; w.Quality = 95;
open(w); cleanup = onCleanup(@() close(w));
targetSize = [];
for k = 1:numel(times)
    Q = CAT_Replay('sample',A,R,P,times(k));
    stage.apply(Q);
    stage.camera(6);
    trail = CAT_MissionPaths('actual',R,times(k));
    set(refPlot,'XData',ref.x,'YData',ref.y,'ZData',ref.z);
    set(actPlot,'XData',trail.x,'YData',trail.y,'ZData',trail.z);
    set(dotPlot,'XData',Q.x,'YData',Q.y,'ZData',Q.altitude);
    title(ax,sprintf('CASE 8 | FIXED WORLD | t=%.2f s | %s', ...
        times(k),ref.label),'Color','w','FontSize',12);
    drawnow;
    fr = getframe(fig);
    img = fr.cdata;
    if isempty(targetSize)
        targetSize = [2*floor(size(img,1)/2),2*floor(size(img,2)/2)];
    end
    img = img(1:targetSize(1),1:targetSize(2),:);
    writeVideo(w,img);
end
clear cleanup; close(fig);

% Still near 21.51 s
tStill = min(max(21.51,t0),t1);
Q = CAT_Replay('sample',A,R,P,tStill);
fig = figure('Visible','off','Color','k','Position',[30 30 1600 900], ...
    'MenuBar','none','ToolBar','none');
ax = axes(fig,'Position',[0 0 1 1],'Color','k');
stage = CAT_V32_Stage(ax,P,cfg);
stage.apply(Q); stage.camera(6);
plot3(ax,ref.x,ref.y,ref.z,':','Color',[0.95 0.8 0.25],'LineWidth',1.6);
trail = CAT_MissionPaths('actual',R,tStill);
plot3(ax,trail.x,trail.y,trail.z,'-','Color',[0.15 0.95 0.85],'LineWidth',2.2);
plot3(ax,Q.x,Q.y,Q.altitude,'o','MarkerSize',10, ...
    'MarkerFaceColor',[1 0.95 0.2],'MarkerEdgeColor','w');
annotation(fig,'textbox',[0.02 0.90 0.96 0.08], ...
    'String',sprintf(['Case 8 Fixed world @ t=%.2f s, h=%.2f m | ' ...
    'SAFE VERTICAL / MISSION VIOLATED (peak attitude)'],tStill,Q.altitude), ...
    'Color','w','EdgeColor','none','FontSize',13,'FontWeight','bold', ...
    'BackgroundColor',[0 0 0 0.35]);
still = fullfile(outDir,'CAT_V33_Phase1_Case8_FixedWorld_T2151.png');
exportgraphics(fig,still,'Resolution',200); close(fig);

info = dir(file);
assert(info.bytes > 5000,'Phase 1 MP4 too small');
fprintf('Wrote %s (%d bytes, %d frames)\n',file,info.bytes,numel(times));
fprintf('Wrote %s\n',still);

% Update slide asset manifest only for these generated files
assetDir = fullfile('Results','V33_SlideAssets');
if isfolder(assetDir)
    copyfile(still,fullfile(assetDir,'A12b_Case08_Phase1_FixedWorld.png'));
    fid = fopen(fullfile(assetDir,'ASSET_MANIFEST_PHASE1_APPEND.md'),'w');
    fprintf(fid,'# Phase 1 generated assets\n\n');
    fprintf(fid,'- `%s` — Case 8 fixed-world paths still\n',still);
    fprintf(fid,'- `%s` — Case 8 fixed-world short MP4\n',file);
    fprintf(fid,'- Copied still to V33_SlideAssets/A12b_Case08_Phase1_FixedWorld.png\n');
    fclose(fid);
end

end
