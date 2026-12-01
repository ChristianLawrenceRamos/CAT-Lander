function CAT_V32_ExportClips(mode)
% CAT_V32_EXPORTCLIPS
% Short MPEG-4 replays of stored trajectories.
% Does not integrate. Does not open the interactive window.
%
% mode 'probe' writes 16 frames of Case 1 and stops.
% mode 'short' writes eight clips. Each clip is at most
% 8 seconds of 30 fps video. Playback is faster than
% real time when the flight is longer than that window.
% The log records the actual frame size returned by getframe.

fprintf('V32 clip export start\n');
if nargin < 1 || isempty(mode)
    mode = 'probe';
end

outDir = fullfile('Results','V32_Replay');
if ~isfolder(outDir)
    mkdir(outDir);
end

if strcmp(mode,'probe')
    jobs = {'Probe_Case01','Case01',1,'Nominal descent probe'};
else
    jobs = { ...
        'Nominal','Case01',1,'Nominal descent'
        'Recovery','Case02B',1,'20 percent loss at 400 m, recovered'
        'UnsafeTouchdown','Case02E',1,'30 percent loss at 400 m'
        'Depletion','7B-840',1,'Trial 840 propellant depletion'
        'CorrectiveTVC','S4-H',7,'Healthy TVC after the pitch state'
        'LockedGimbal','S4-L0',1,'Locked gimbal, large miss'
        'LateralDivert','S8-R100',1,'100 m lateral divert'
        'SevereLoss','S9-L30',1,'Lateral start, 30 percent loss'
        };
end

fps = 30;
maxVideoSeconds = 8;
rows = {};
for k = 1:size(jobs,1)
    fprintf('Clip %s\n',jobs{k,1});
    loaded = CAT_ScenarioRegistry('load',jobs{k,2});
    if strcmp(mode,'probe')
        frameBudget = 16;
    else
        frameBudget = fps*maxVideoSeconds;
    end
    stats = renderClip(outDir,jobs{k,1},jobs{k,4}, ...
        loaded,jobs{k,3},fps,frameBudget);
    rows(end+1,:) = {jobs{k,1},jobs{k,2},stats.file, ...
        stats.frames,stats.width,stats.height,stats.fps, ...
        stats.videoSpeed,stats.flightSpan,stats.bytes, ...
        stats.secondsPerFrame}; %#ok<AGROW>
    if strcmp(mode,'probe')
        break
    end
    if stats.secondsPerFrame > 1.5
        warning(['Stopping after %s. Frame time %.2f s is too ' ...
            'slow for the remaining clips.'],jobs{k,1}, ...
            stats.secondsPerFrame);
        break
    end
end

T = cell2table(rows,'VariableNames',{ ...
    'Clip','Scenario','File','Frames','Width','Height','FPS', ...
    'VideoSpeed','FlightSpan_s','Bytes','SecondsPerFrame'});
writetable(T,fullfile(outDir,'CAT_V32_ClipLog.csv'));
disp(T);

end

function stats = renderClip(outDir,name,caption,loaded,mode,fps,frameBudget)

R = loaded.R;
P = loaded.P;
A = CAT_Replay('build',R);
t0 = R.time(1);
t1 = R.time(end);
span = max(t1-t0,eps);
videoSpeed = max(span/(frameBudget/fps),1);
frameStep = videoSpeed/fps;
times = t0:frameStep:t1;
if numel(times) > frameBudget
    times = times(1:frameBudget);
end
if times(end) < t1 && numel(times) < frameBudget
    times(end+1) = t1; %#ok<AGROW>
end

fig = figure('Visible','off','Color','k','Position',[40 40 1280 720], ...
    'MenuBar','none','ToolBar','none','NumberTitle','off');
ax = axes(fig,'Position',[0 0 1 1],'Color','k');
cfg = struct();
if isfield(R,'x'), cfg.pathX = R.x(:); else, cfg.pathX = 0; end
if isfield(R,'y'), cfg.pathY = R.y(:); else, cfg.pathY = 0; end
stage = CAT_V32_Stage(ax,P,cfg);
drawnow;

file = fullfile(outDir,['CAT_V32_Clip_' name '.mp4']);
if isfile(file)
    delete(file);
end
writer = VideoWriter(file,'MPEG-4');
writer.FrameRate = fps;
writer.Quality = 90;
open(writer);
cleaner = onCleanup(@() close(writer)); %#ok<NASGU>

targetSize = [];
clock = tic;
for k = 1:numel(times)
    Q = CAT_Replay('sample',A,R,P,times(k));
    stage.apply(Q);
    stage.camera(mode);
    delete(findall(ax,'Tag','v32clip'));
    text(ax,0.03,0.97,sprintf('%s\nT+%05.2f s / %.2f s', ...
        caption,times(k),t1),'Units','normalized','Tag','v32clip', ...
        'Color','w','FontSize',12,'FontWeight','bold', ...
        'VerticalAlignment','top');
    drawnow;
    % getframe can stall a hidden batch figure. exportgraphics
    % already produced the stills, so the clip uses that path.
    snap = [tempname '.png'];
    exportgraphics(ax,snap,'Resolution',100);
    img = imread(snap);
    delete(snap);
    if isempty(targetSize)
        targetSize = [2*floor(size(img,1)/2), 2*floor(size(img,2)/2)];
    end
    img = img(1:targetSize(1),1:targetSize(2),:);
    writeVideo(writer,img);
end
elapsed = toc(clock);
clear cleaner
close(fig);
info = dir(file);
stats.file = file;
stats.frames = numel(times);
stats.width = targetSize(2);
stats.height = targetSize(1);
stats.fps = fps;
stats.videoSpeed = videoSpeed;
stats.flightSpan = times(end)-times(1);
stats.bytes = info.bytes;
stats.secondsPerFrame = elapsed/max(numel(times),1);
fprintf('Clip %s | %d x %d | %d frames | %.3f s/frame | %.2fx\n', ...
    name,stats.width,stats.height,stats.frames, ...
    stats.secondsPerFrame,stats.videoSpeed);

end
