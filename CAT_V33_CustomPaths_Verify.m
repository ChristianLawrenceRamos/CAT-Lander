function CAT_V33_CustomPaths_Verify()
% CAT_V33_CUSTOMPATHS_VERIFY
% Case 10 path projections, custom rename/delete, propellant OF split.

outDir = fullfile('Results','V33_Experimental','CustomPaths_Verify');
if ~isfolder(outDir), mkdir(outDir); end
rows = {};

%% --- Propellant common capacity scale + OF sum ---
of = 5.5;
for fuel = [2400 619 248]
    lox = fuel*of/(1+of);
    lh2 = fuel - lox;
    rows = check(rows,sprintf('OF split sums @ %.0f kg',fuel),'1', ...
        double(abs((lox+lh2)-fuel) < 1e-12),1,0);
    % Bar fractions on common 2400 scale
    fTot = fuel/2400; fLox = lox/2400; fLh2 = lh2/2400;
    rows = check(rows,sprintf('LOX+LH2 bars = total @ %.0f',fuel),'1', ...
        double(abs((fLox+fLh2)-fTot) < 1e-12),1,0);
end

%% --- 1-D vertical Side ---
cfg = CAT_CustomLab('defaults');
cfg.model = 'oned';
cfg.altitude0 = 500;
cfg.velocity0 = -25;
cfg.tag = 'verify_1d';
cfg.displayName = 'Verify 1-D vertical';
out1 = CAT_CustomLab('run',cfg);
meta1 = CAT_ScenarioRegistry('inferMeta',out1.R);
ref1 = CAT_MissionPaths('build',out1.R,out1.P,meta1);
rows = check(rows,'1-D ref kind vertical','1',double(strcmp(ref1.kind,'vertical')),1,0);
rows = check(rows,'1-D approach fixed +X','1', ...
    double(strcmp(ref1.approachSource,'fixed_+X') && abs(ref1.approachUx-1)<1e-12),1,0);
rows = check(rows,'1-D ref label Nominal','1', ...
    double(contains(ref1.label,'Nominal')),1,0);

%% --- Planar downrange ---
cfg = CAT_CustomLab('defaults');
cfg.model = 'planar';
cfg.missionPreset = 'lateralApproach';
cfg.lateralOffset_m = 30;
cfg.x0 = 30; cfg.altitude0 = 800; cfg.velocity0 = -40;
cfg.tag = 'verify_planar';
cfg.displayName = 'Verify planar approach';
outP = CAT_CustomLab('run',cfg);
metaP = struct('model','planar');
refP = CAT_MissionPaths('build',outP.R,outP.P,metaP);
rows = check(rows,'Planar ref kind','1',double(strcmp(refP.kind,'planar')),1,0);
rows = check(rows,'Planar approach +X','1',double(abs(refP.approachUx-1)<1e-12),1,0);

%% --- Lateral 3-D ---
cfg = CAT_CustomLab('defaults');
cfg.model = 'rigid';
cfg.missionPreset = 'lateralApproach';
cfg.lateralOffset_m = 25;
cfg.x0 = 25; cfg.y0 = 0;
cfg.tag = 'verify_lat3d';
cfg.displayName = 'Verify lateral 3-D';
outR = CAT_CustomLab('run',cfg);
metaR = struct('model','rigid');
refR = CAT_MissionPaths('build',outR.R,outR.P,metaR);
rows = check(rows,'3-D lateral kind','1',double(strcmp(refR.kind,'lateral')),1,0);
rows = check(rows,'3-D approach from IC','1', ...
    double(strcmp(refR.approachSource,'ic_bearing') && abs(refR.approachUx-1)<1e-9),1,0);

% Centered 3-D +Y miss: Side projects onto documented +X (cross-track only).
Ptmp = outR.P;
Ptmp.sim.missionX0 = 0; Ptmp.sim.missionY0 = 0;
Ptmp.rigid.x0(1) = 0; Ptmp.rigid.x0(2) = 0;
Rtmp = outR.R;
Rtmp.x = zeros(size(Rtmp.altitude));
Rtmp.y = 4*ones(size(Rtmp.altitude));
refC = CAT_MissionPaths('build',Rtmp,Ptmp,metaR);
rows = check(rows,'Centered 3-D vertical ref','1',double(strcmp(refC.kind,'vertical')),1,0);
rows = check(rows,'Centered Side projects +X (Y miss invisible)','1', ...
    double(strcmp(refC.approachSource,'fixed_+X')),1,0);
s = 0*refC.approachUx + 4*refC.approachUy;
c = 0*(-refC.approachUy) + 4*refC.approachUx;
rows = check(rows,'+Y miss is cross-track not Side along-track','m',abs(s),0,1e-9);
rows = check(rows,'+Y miss cross-track magnitude','m',abs(c-4),0,1e-9);

%% --- Display name + rename + delete (disposable) ---
cfg = CAT_CustomLab('defaults');
cfg.model = 'oned';
cfg.altitude0 = 400; cfg.velocity0 = -20;
cfg.tag = 'disposable_manage';
cfg.displayName = 'Disposable manage test';
outD = CAT_CustomLab('run',cfg);
listing = CAT_CustomLab('list');
hit = find(listing.File == string(sprintf('CAT_Custom_%s.mat',outD.cfg.runId)) | ...
    contains(listing.File,outD.cfg.runId),1,'first');
rows = check(rows,'Disposable listed with display name','1', ...
    double(~isempty(hit) && listing.DisplayName(hit) == "Disposable manage test"),1,0);
CAT_CustomLab('rename',outD.file,'Disposable RENAMED');
loaded = CAT_CustomLab('load',outD.file);
rows = check(rows,'Rename persisted','1', ...
    double(strcmp(loaded.cfg.displayName,'Disposable RENAMED')),1,0);
listing2 = CAT_CustomLab('list');
rows = check(rows,'List shows rename','1', ...
    double(any(listing2.DisplayName == "Disposable RENAMED")),1,0);
% Menu uses display name
menu = CAT_ScenarioRegistry('menu',loaded.P,loaded.R,true);
labs = string({menu.label});
rows = check(rows,'Dropdown shows renamed display','1', ...
    double(any(contains(labs,"Disposable RENAMED"))),1,0);
CAT_CustomLab('delete',outD.file);
listing3 = CAT_CustomLab('list');
rows = check(rows,'Delete removed from list','1', ...
    double(~any(contains(listing3.File,outD.cfg.runId))),1,0);
trash = fullfile('Results','V33_Custom','Trash');
rows = check(rows,'Delete moved to Trash','1', ...
    double(isfolder(trash) && ~isempty(dir(fullfile(trash,['*' outD.cfg.runId '*'])))),1,0);

%% --- Presentation lineup IC match (no archive writes) ---
s9a = CAT_ScenarioRegistry('load','S9-L00');
s9b = CAT_ScenarioRegistry('load','S9-L30');
c13 = CAT_ScenarioRegistry('load','C13-JAM');
dx = norm(s9a.P.rigid.x0(1:6)-s9b.P.rigid.x0(1:6));
datt = abs(s9a.P.rigid.x0(8)-c13.P.rigid.x0(8))*180/pi;
rows = check(rows,'S9-L00/L30 same translational IC','m',dx,0,1e-9);
rows = check(rows,'C13-JAM pitch0 differs from S9 (queued jam)','deg',datt,10,0.05);

%% Report
T = cell2table(rows,'VariableNames',{'Check','Unit','Value','Expected','Tol','Pass'});
writetable(T,fullfile(outDir,'CAT_CustomPaths_Verify.csv'));
fprintf('\nCustom/paths verify: %d / %d passed\n',sum(T.Pass),height(T));
disp(T(:,{'Check','Value','Expected','Pass'}));

end

function rows = check(rows,name,unit,value,expected,tol)
pass = abs(value-expected) <= tol;
rows(end+1,:) = {name,unit,value,expected,tol,pass}; %#ok<AGROW>
end
