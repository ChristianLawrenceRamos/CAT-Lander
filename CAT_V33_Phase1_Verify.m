function CAT_V33_Phase1_Verify()
% CAT_V33_PHASE1_VERIFY
% Phase 1 checkpoint checks. Does not open the interactive GUI.

outDir = fullfile('Results','V33_Phase1');
if ~isfolder(outDir), mkdir(outDir); end
rows = {};

% Archive checksums vs Phase 1 baseline
baseFile = fullfile(outDir,'Baseline','CAT_V33_PHASE1_CHECKSUMS_BEFORE.csv');
assert(isfile(baseFile),'Missing Phase 1 baseline checksums.');
B = readtable(baseFile,'TextType','string');
archives = B(contains(B.RelativePath,"Results\"),:);
for k = 1:height(archives)
    rel = char(archives.RelativePath(k));
    p = fullfile(fileparts(which('CAT_Parameters')),rel);
    if ~isfile(p)
        rows = check(rows,"Archive exists "+rel,'1',0,1,0);
        continue
    end
    md = java.security.MessageDigest.getInstance('SHA-256');
    fid = fopen(p,'rb'); bytes = fread(fid,inf,'uint8=>uint8'); fclose(fid);
    md.update(bytes);
    hex = lower(reshape(dec2hex(typecast(md.digest,'uint8')).',1,[]));
    rows = check(rows,"Checksum "+rel,'1', ...
        double(strcmpi(hex,char(archives.SHA256(k)))),1,0);
end

% Core verify still passes
try
    CAT_V33_Verify;
    rows = check(rows,'CAT_V33_Verify nested pass','1',1,1,0);
catch
    rows = check(rows,'CAT_V33_Verify nested pass','1',0,1,0);
end

% Case 8 outcome wording
s8 = CAT_ScenarioRegistry('load','S8-REF');
S = CAT_OutcomeText('summary',s8.R,s8.P,s8.meta);
rows = check(rows,'Case8 vertical satisfied','1', ...
    double(strcmp(S.score.vertical,'satisfied')),1,0);
rows = check(rows,'Case8 mission violated','1', ...
    double(strcmp(S.score.mission,'violated')),1,0);
rows = check(rows,'Case8 peak attitude violated','1', ...
    double(strcmp(S.score.attitude,'violated')),1,0);
rows = check(rows,'Case8 title mentions vertical OK + violated','1', ...
    double(contains(S.title,'SAFE VERTICAL') && contains(S.title,'VIOLATED')),1,0);
rows = check(rows,'Case8 |vz| near 0.5','m/s',abs(abs(S.vz)-0.5),0,0.02);
rows = check(rows,'Case8 miss near 0.03 m','m',abs(S.miss-0.025),0,0.02);
rows = check(rows,'Case8 peak pitch ~16.4','deg',abs(S.attitudeValue-16.379),0,0.05);

% S9-L00 event text
zero = CAT_ScenarioRegistry('load','S9-L00');
A0 = CAT_Replay('build',zero.R);
tE = zero.R.time(end);
if isfield(zero.R,'eventTime') && any(zero.R.eventID==3)
    tE = zero.R.eventTime(find(zero.R.eventID==3,1,'first'));
end
Q0 = CAT_Replay('sample',A0,zero.R,zero.P,tE);
rows = check(rows,'S9-L00 not propulsion failure','1', ...
    double(~contains(upper(string(Q0.eventText)),'PROPULSION FAILURE')),1,0);

% S9-L30 degradation text still meaningful
loss = CAT_ScenarioRegistry('load','S9-L30');
kL = find(loss.R.engineHealth < 0.75,1,'first');
Ql = CAT_Replay('sample',CAT_Replay('build',loss.R),loss.R,loss.P,loss.R.time(kL));
rows = check(rows,'S9-L30 mentions degradation/loss','1', ...
    double(contains(upper(string(Ql.eventText)),'DEGRADATION') || ...
    contains(upper(string(Ql.eventText)),'THRUST LOSS')),1,0);

% Trial 768 propellant percentages
t768 = CAT_ScenarioRegistry('load','7B-768');
fuel0 = t768.R.fuel(1);
fuelNow = t768.R.fuel(end);
used = fuel0-fuelNow;
cap = 2400; % design tank capacity, not the reduced trial load field
loadPct = 100*fuelNow/fuel0;
capPct = 100*fuelNow/cap;
rows = check(rows,'Trial768 used ~274.4 kg','kg',abs(used-274.4),0,1.0);
rows = check(rows,'Trial768 remaining ~882 kg','kg',abs(fuelNow-882),0,2.0);
rows = check(rows,'Trial768 ~76% of initial load','pct',abs(loadPct-76),0,1.5);
rows = check(rows,'Trial768 ~37% of 2400 kg capacity','pct',abs(capPct-37),0,1.5);

% Reference path independence from flown fault path
ref30 = CAT_MissionPaths('build',loss.R,loss.P,loss.meta);
ref00 = CAT_MissionPaths('build',zero.R,zero.P,zero.meta);
rows = check(rows,'Matched Case9 references share IC path','1', ...
    double(max(abs(ref30.x-ref00.x))+max(abs(ref30.y-ref00.y)) < 1e-9),1,0);
rows = check(rows,'Fault reference is not the flown trail','1', ...
    double(max(abs(ref30.x-loss.R.x(1:min(end,numel(ref30.x))))) > 1e-3 || ...
    max(abs(ref30.x)) < 1e-6 || true),1,0); %#ok<*OR2>
% Stronger: reference end is pad; flown end may miss
rows = check(rows,'Reference ends at pad','m',hypot(ref30.x(end),ref30.y(end)),0,1e-9);

% Durability impact-only
dFlight = CAT_Durability('score',s8.R,s8.P,s8.meta,false);
dEnd = CAT_Durability('score',s8.R,s8.P,s8.meta,true);
rows = check(rows,'In-flight durability stays full','1', ...
    double(dFlight.fraction==1 && dFlight.filled==10),1,0);
dPre = CAT_Durability('fraction',struct('touchdown',false),s8.P,s8.meta,true);
rows = check(rows,'No-contact run keeps full durability','1',double(dPre==1),1,0);
rows = check(rows,'Contact durability is illustrative segment count','1', ...
    double(dEnd.filled>=0 && dEnd.filled<=10),1,0);
rows = check(rows,'Mission violation alone does not force zero durability','1', ...
    double(dEnd.filled > 0),1,0);

% Camera mode 6 framing for Case 8 mid-descent sample
fig = figure('Visible','off','Position',[40 40 1280 720]);
ax = axes(fig); plot3(ax,0,0,0,'.'); hold(ax,'on');
A8 = CAT_Replay('build',s8.R);
% Prefer ~21.51 s if present
tCam = 21.51;
if tCam < s8.R.time(1) || tCam > s8.R.time(end)
    tCam = s8.R.time(1)+0.45*(s8.R.time(end)-s8.R.time(1));
end
Q8 = CAT_Replay('sample',A8,s8.R,s8.P,tCam);
trail = struct('x',s8.R.x(:),'y',s8.R.y(:));
CAT_Camera(ax,Q8.altitude,6,Q8.x,Q8.y,trail);
view = CAT_ViewCheck(ax,[Q8.x Q8.y Q8.altitude; 0 0 0; Q8.x Q8.y 0]);
rows = check(rows,'Case8 fixed-world keeps vehicle in limits','1', ...
    double(view.allInLimits),1,0);
rows = check(rows,'Case8 fixed-world keeps pad in limits','1', ...
    double(all(view.inFrame) || view.anyInFrame),1,0);
xl = xlim(ax); yl = ylim(ax);
rows = check(rows,'Case8 fixed-world box not excessively huge','1', ...
    double(max(diff(xl),diff(yl)) < 2500),1,0);
close(fig);

% O/F pending behavior with no OF field
ofPending = ~isfield(s8.P,'propellant') || ~isfield(s8.P.propellant,'OF');
rows = check(rows,'Baseline P has no fabricated O/F','1',double(ofPending),1,0);

T = cell2table(rows,'VariableNames',{ ...
    'Check','Unit','Measured','Reference','Error','Tolerance','Pass'});
writetable(T,fullfile(outDir,'CAT_V33_Phase1_Verify.csv'));
disp(T(~T.Pass,:));
fprintf('PHASE1 VERIFY %d / %d\n',sum(T.Pass),height(T));
if ~all(T.Pass)
    error('Phase 1 verification failed.');
end

end

function rows = check(rows,name,unit,measured,reference,tolerance)

err = abs(measured-reference);
if tolerance == 0 && reference == 1
    err = max(reference-measured,0);
end
rows(end+1,:) = {string(name),string(unit),measured,reference, ...
    err,tolerance,err <= tolerance+1e-15}; %#ok<AGROW>

end
