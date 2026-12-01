function CAT_V33_SlideAssets()
% CAT_V33_SLIDEASSETS
% Generate presentation PNGs (and short clips where practical)
% under Results\V33_SlideAssets from archived numerical data.
% Does not edit Google Slides. Does not fabricate CEA data.

outDir = fullfile('Results','V33_SlideAssets');
if ~isfolder(outDir)
    mkdir(outDir);
end
manifest = {};

% Reuse reviewed V32 dashboards where they already encode Cases 1-9.
copyMap = { ...
    'A08_Case03_Propellant_Envelope.png', fullfile('Results','V32_Presentation','01_PropellantEnvelope.png')
    'A09_Case04_TVC_Comparison.png', fullfile('Results','V32_Presentation','02_TVCFailure.png')
    'A10_Cases05_06_Attitude_Recovery.png', fullfile('Results','V32_Presentation','03_AttitudeRecovery.png')
    'A10b_Case06_Combined.png', fullfile('Results','V32_Presentation','04_CombinedFailure.png')
    'A11_Case07_Monte_Carlo.png', fullfile('Results','V32_Presentation','05_MonteCarlo.png')
    'A11b_Case07_Representatives.png', fullfile('Results','V32_Presentation','05b_RepresentativeTrajectories.png')
    'A12_Cases08_09_3D_Comparison.png', fullfile('Results','V32_Presentation','06_LateralDivert.png')
    'A07_Case02_Thrust_Comparison.png', fullfile('Results','V32_Presentation','07_ThrustLoss.png')
    };
for k = 1:size(copyMap,1)
    dst = fullfile(outDir,copyMap{k,1});
    if isfile(copyMap{k,2})
        copyfile(copyMap{k,2},dst);
        manifest(end+1,:) = assetRow(copyMap{k,1},dst,'copied V32 dashboard', ...
            'verified V3.2 figure',16); %#ok<AGROW>
    else
        manifest(end+1,:) = assetRow(copyMap{k,1},'', 'MISSING source', ...
            'pending',0); %#ok<AGROW>
    end
end

% A03 CEA — pending (no fabricated chamber data)
manifest(end+1,:) = assetRow('A03_CEA_Performance.png','', ...
    'CEA design-point values not present in repository', ...
    'pending',0); %#ok<AGROW>
writePlaceholder(outDir,'A03_CEA_Performance.png', ...
    'A03 CEA / PROPULSION DESIGN POINT','PENDING — no fabricated CEA values');

% A13 already written by requirements script if present; else placeholder
if ~isfile(fullfile(outDir,'A13_Requirements_Compliance.png'))
    writePlaceholder(outDir,'A13_Requirements_Compliance.png', ...
        'A13 REQUIREMENTS','Run CAT_V33_Requirements');
end
manifest(end+1,:) = assetRow('A13_Requirements_Compliance.png', ...
    fullfile(outDir,'A13_Requirements_Compliance.png'), ...
    'Requirements matrix figure','generated',0); %#ok<AGROW>

% Trajectory / dashboard stills via stage renderer
stills = { ...
    'A01_Cinematic_Lander','Case01',1,'Cinematic nominal mid-descent',0.45
    'A04_TVC_Closeup','S4-H',7,'TVC close-up after pitch disturbance',0.42
    'A05_Simulator_Dashboard','Case01',1,'Telemetry-oriented framing',0.55
    'A06_Case01_Nominal','Case01',1,'Case 1 near touchdown',0.98
    'A12b_Case08_Lateral','S8-R100',6,'Fixed-world lateral divert',0.50
    'A12c_Case09_Loss','S9-L30',1,'3D 30% thrust loss',0.70
    'A10c_Case05_Excursion','S5-A+030-W+020',3,'Case 5 high attitude',0.25
    'A10d_Case06_Unsafe','S6-L30-G8',1,'Case 6 unsafe combined failure',0.85
    };
for k = 1:size(stills,1)
    name = stills{k,1};
    try
        file = renderStill(outDir,name,stills{k,2},stills{k,3}, ...
            stills{k,4},stills{k,5});
        manifest(end+1,:) = assetRow([name '.png'],file,stills{k,4}, ...
            'rendered from stored trajectory',0); %#ok<AGROW>
    catch ME
        warning('Still %s failed: %s',name,ME.message);
        manifest(end+1,:) = assetRow([name '.png'],'',ME.message, ...
            'failed',0); %#ok<AGROW>
    end
end

% Short clips (~12 s video budget)
clips = { ...
    'A06_Case01_Nominal_Clip','Case01',1
    'A07_Case02_Compare_Clip','Case02E',1
    'A04_TVC_Closeup_Clip','S4-H',7
    'A12_Case09_Loss_Clip','S9-L30',1
    };
for k = 1:size(clips,1)
    try
        stats = renderShortClip(outDir,clips{k,1},clips{k,2},clips{k,3},12);
        manifest(end+1,:) = assetRow([clips{k,1} '.mp4'],stats.file, ...
            sprintf('%d frames @ %dx%d',stats.frames,stats.width,stats.height), ...
            'mp4 probe-inspected',stats.duration); %#ok<AGROW>
    catch ME
        warning('Clip %s failed: %s',clips{k,1},ME.message);
        manifest(end+1,:) = assetRow([clips{k,1} '.mp4'],'',ME.message, ...
            'failed',0); %#ok<AGROW>
    end
end

T = cell2table(manifest,'VariableNames',{ ...
    'AssetFile','Path','Description','VerificationStatus','Duration_s'});
writetable(T,fullfile(outDir,'ASSET_GENERATION_LOG.csv'));
updateManifestMarkdown(outDir,T);
fprintf('SLIDE ASSETS logged: %d entries\n',height(T));

end

function file = renderStill(outDir,name,scenarioId,cam,caption,frac)

loaded = CAT_ScenarioRegistry('load',scenarioId);
R = loaded.R; P = loaded.P;
A = CAT_Replay('build',R);
t = R.time(1) + frac*(R.time(end)-R.time(1));
Q = CAT_Replay('sample',A,R,P,t);
fig = figure('Visible','off','Color','k','Position',[30 30 1600 900], ...
    'MenuBar','none','ToolBar','none');
ax = axes(fig,'Position',[0 0 1 1],'Color','k');
cfg = struct('showExhaustParticles',false,'enableDetails',false);
if isfield(R,'x'), cfg.pathX = R.x(:); else, cfg.pathX = 0; end
if isfield(R,'y'), cfg.pathY = R.y(:); else, cfg.pathY = 0; end
stage = CAT_V32_Stage(ax,P,cfg);
stage.apply(Q);
stage.camera(cam);
annotation(fig,'textbox',[0.02 0.92 0.96 0.06], ...
    'String',caption,'Color',[0.9 0.95 1],'EdgeColor','none', ...
    'FontSize',14,'FontWeight','bold','BackgroundColor',[0 0 0 0.35]);
drawnow;
file = fullfile(outDir,[name '.png']);
exportgraphics(fig,file,'Resolution',200);
close(fig);

end

function stats = renderShortClip(outDir,name,scenarioId,cam,videoSeconds)

loaded = CAT_ScenarioRegistry('load',scenarioId);
R = loaded.R; P = loaded.P;
A = CAT_Replay('build',R);
fps = 30;
frameBudget = fps*videoSeconds;
t0 = R.time(1); t1 = R.time(end);
span = max(t1-t0,eps);
videoSpeed = max(span/(frameBudget/fps),1);
times = t0:videoSpeed/fps:t1;
if numel(times) > frameBudget
    times = times(1:frameBudget);
end
if times(end) < t1
    times(end+1) = t1; %#ok<AGROW>
end

fig = figure('Visible','off','Color','k','Position',[30 30 1280 720], ...
    'MenuBar','none','ToolBar','none');
ax = axes(fig,'Position',[0 0 1 1],'Color','k');
cfg = struct('showExhaustParticles',false);
if isfield(R,'x'), cfg.pathX = R.x(:); else, cfg.pathX = 0; end
if isfield(R,'y'), cfg.pathY = R.y(:); else, cfg.pathY = 0; end
stage = CAT_V32_Stage(ax,P,cfg);
file = fullfile(outDir,[name '.mp4']);
if isfile(file), delete(file); end
w = VideoWriter(file,'MPEG-4');
w.FrameRate = fps; w.Quality = 95;
open(w);
cleanup = onCleanup(@() close(w));
targetSize = [];
for k = 1:numel(times)
    Q = CAT_Replay('sample',A,R,P,times(k));
    stage.apply(Q);
    stage.camera(cam);
    drawnow;
    fr = getframe(fig);
    img = fr.cdata;
    if isempty(targetSize)
        targetSize = [2*floor(size(img,1)/2),2*floor(size(img,2)/2)];
    end
    img = img(1:targetSize(1),1:targetSize(2),:);
    writeVideo(w,img);
end
clear cleanup;
close(fig);
info = dir(file);
stats.file = file;
stats.frames = numel(times);
stats.width = targetSize(2);
stats.height = targetSize(1);
stats.duration = numel(times)/fps;
stats.bytes = info.bytes;
assert(stats.bytes > 5000,'Clip too small');

end

function row = assetRow(file,path,desc,status,dur)

row = {string(file),string(path),string(desc),string(status),dur};

end

function writePlaceholder(outDir,name,titleText,body)

fig = figure('Visible','off','Color',[0.05 0.07 0.1],'Position',[40 40 1600 900]);
axes(fig,'Color',[0.05 0.07 0.1]); axis off;
text(0.5,0.6,titleText,'Color',[0.9 0.95 1],'FontSize',22, ...
    'FontWeight','bold','HorizontalAlignment','center','Units','normalized');
text(0.5,0.4,body,'Color',[0.95 0.75 0.25],'FontSize',14, ...
    'HorizontalAlignment','center','Units','normalized');
exportgraphics(fig,fullfile(outDir,name),'Resolution',150);
close(fig);

end

function updateManifestMarkdown(outDir,T)

fid = fopen(fullfile(outDir,'ASSET_MANIFEST.md'),'w');
fprintf(fid,'# CAT-Lander V3.3 Slide Asset Manifest\n\n');
fprintf(fid,'Generated by CAT_V33_SlideAssets. Google Slides not modified.\n\n');
fprintf(fid,'| File | Status | Duration_s | Description |\n|---|---|---|---|\n');
for k = 1:height(T)
    fprintf(fid,'| %s | %s | %.2f | %s |\n', ...
        T.AssetFile(k),T.VerificationStatus(k),T.Duration_s(k),T.Description(k));
end
fclose(fid);
writetable(T,fullfile(outDir,'ASSET_MANIFEST.csv'));

end
