function CAT_V33_Verify()
% CAT_V33_VERIFY
% Critical V3.3 regression: identity, events, export probe helpers.
% Does not open the interactive animation window.

outDir = fullfile('Results','V33_Audit');
if ~isfolder(outDir)
    mkdir(outDir);
end
rows = {};

% --- Scenario identity ---
ids = {'7B-768','7B-312','S8-R100','S9-L30','S9-L00','Case01', ...
    'S5-A+010-W+000','S6-L30-G8'};
expectFamily = {'CASE 7B','CASE 7B','CASE 8','CASE 9','CASE 9','CASE 1', ...
    'CASE 5','CASE 6'};
for k = 1:numel(ids)
    loaded = CAT_ScenarioRegistry('load',ids{k});
    D = CAT_Replay('describe',loaded.P,loaded.R,loaded.meta);
    banner = CAT_Replay('banner',loaded.P,loaded.R,false,loaded.meta);
    okId = contains(string(D.identity),expectFamily{k}) || ...
        contains(string(D.header),expectFamily{k});
    okBan = contains(string(banner),expectFamily{k});
    notLegacy02 = ~contains(upper(string(banner)),'CASE 02') || ...
        startsWith(ids{k},'Case02');
    notLegacy01 = ~(strcmp(ids{k},'S8-R100') || startsWith(ids{k},'S9-')) || ...
        ~contains(upper(string(banner)),'CASE 01 |');
    rows = check(rows,ids{k}+" identity uses registry family",'1', ...
        double(okId && okBan && notLegacy02 && notLegacy01),1,0);
end

% --- Event labeling: S9-L00 must not claim propulsion failure ---
zero = CAT_ScenarioRegistry('load','S9-L00');
A = CAT_Replay('build',zero.R);
if isfield(zero.R,'eventTime') && ~isempty(zero.R.eventTime)
    tEvent = zero.R.eventTime(find(zero.R.eventID==3,1,'first'));
    if isempty(tEvent)
        tEvent = zero.R.time(end);
    end
    Q = CAT_Replay('sample',A,zero.R,zero.P,tEvent);
    bad = contains(upper(string(Q.eventText)),'PROPULSION FAILURE');
    good = contains(upper(string(Q.eventText)),'NO THRUST LOSS') || ...
        contains(upper(string(Q.eventText)),'SCHEDULED');
    rows = check(rows,'S9-L00 event is not propulsion failure','1', ...
        double(~bad && (good || Q.health>=0.999)),1,0);
else
    rows = check(rows,'S9-L00 has event timeline','1',0,1,0);
end

loss = CAT_ScenarioRegistry('load','S9-L30');
A2 = CAT_Replay('build',loss.R);
kLoss = find(loss.R.engineHealth < 0.75,1,'first');
Qloss = CAT_Replay('sample',A2,loss.R,loss.P,loss.R.time(kLoss));
rows = check(rows,'S9-L30 event mentions degradation or loss','1', ...
    double(contains(upper(string(Qloss.eventText)),'DEGRADATION') || ...
    contains(upper(string(Qloss.eventText)),'THRUST LOSS') || ...
    contains(upper(string(Qloss.eventText)),'PROPULSION')),1,0);

% --- Dust / export naming collision unit check ---
txt = fileread('CAT_Animation.m');
rows = check(rows,'Animation uses dustFX handle','1', ...
    double(contains(txt,'dustFX = CAT_Dust') && ...
    contains(txt,'dustFX.update') && ...
    ~contains(txt,newline+"D = CAT_Dust")),1,0);
rows = check(rows,'Export uses desc not D overwrite','1', ...
    double(contains(txt,'desc = CAT_Replay(''describe''') && ...
    ~contains(txt,"D = CAT_Replay('describe'")),1,0);

% --- Minimal MPEG-4 probe (no animation window) ---
probeDir = fullfile(outDir,'ExportProbe');
if ~isfolder(probeDir)
    mkdir(probeDir);
end
probeFile = fullfile(probeDir,'CAT_V33_MP4_Probe.mp4');
if isfile(probeFile)
    delete(probeFile);
end
fig = figure('Visible','off','Position',[50 50 640 360], ...
    'Color',[0 0 0],'MenuBar','none','ToolBar','none');
ax = axes(fig,'Position',[0 0 1 1],'Color',[0 0 0]);
h = plot(ax,0,0,'wo','MarkerFaceColor','w');
xlim(ax,[-1 1]); ylim(ax,[-1 1]); axis(ax,'off');
frames = 0;
    function updateProbe(t)
        set(h,'XData',0.5*sin(2*pi*t),'YData',0.5*cos(2*pi*t));
        title(ax,sprintf('t=%.2f',t),'Color','w');
        frames = frames + 1; %#ok<NASGU>
    end
try
    info = CAT_Export(fig,@updateProbe,0,0.5,probeFile,10,1);
    close(fig);
    okProbe = isfield(info,'ok') && info.ok && isfile(probeFile) && ...
        dir(probeFile).bytes > 1000;
    rows = check(rows,'Minimal MP4 probe writes frames','1',double(okProbe),1,0);
catch ME
    if isgraphics(fig)
        close(fig);
    end
    rows = check(rows,'Minimal MP4 probe writes frames','1',0,1,0);
    warning('MP4 probe failed: %s',ME.message);
end

% --- Preserve Case 1 stored metrics ---
one = CAT_ScenarioRegistry('load','Case01');
M = one.R.metrics;
rows = check(rows,'Case1 flight time','s',M.flightTime,39.602034,5e-4);
rows = check(rows,'Case1 touchdown velocity','m/s',M.finalVelocity,-0.5,5e-4);
rows = check(rows,'Case1 fuel used','kg',M.fuelUsed,303.578782,5e-3);
rows = check(rows,'Case1 mission success','1',double(M.missionSuccess),1,0);

T = cell2table(rows,'VariableNames',{ ...
    'Check','Unit','Measured','Reference','Error','Tolerance','Pass'});
writetable(T,fullfile(outDir,'CAT_V33_Verify.csv'));
disp(T(~T.Pass,:));
fprintf('V33 VERIFY %d / %d\n',sum(T.Pass),height(T));
if ~all(T.Pass)
    error('V3.3 verification failed.');
end

end

function rows = check(rows,name,unit,measured,reference,tolerance)

if isstring(measured) || ischar(measured)
    measured = double(strcmpi(string(measured),string(reference)));
    reference = 1;
    tolerance = 0;
end
err = abs(measured-reference);
if tolerance == 0 && reference == 1
    err = max(reference-measured,0);
end
rows(end+1,:) = {string(name),string(unit),measured,reference, ...
    err,tolerance,err <= tolerance+1e-15}; %#ok<AGROW>

end
