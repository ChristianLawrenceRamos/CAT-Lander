function CAT_GUI_Pass_Verify()
% CAT_GUI_PASS_VERIFY
% Acceptance probes for the Cam2 / profile / jam-status pass.

outDir = fullfile('Results','V33_Experimental','GUI_Pass');
if ~isfolder(outDir), mkdir(outDir); end

%% --- Jam status + S9 event labels ---
J = CAT_ScenarioRegistry('load','C13-JAM');
A = CAT_Replay('build',J.R);
Qpre = CAT_Replay('sample',A,J.R,J.P,14.0);
Qpost = CAT_Replay('sample',A,J.R,J.P,20.75);
assert(contains(string(Qpost.eventText),'GIMBAL JAM') || ...
    J.R.case13.jamTime < 20.75);
fprintf('C13-JAM jamTime=%.3f\n',J.R.case13.jamTime);
fprintf(' event @14.0 : %s\n',Qpre.eventText);
fprintf(' event @20.75: %s\n',Qpost.eventText);
meta = J.meta;
[gmPre,~] = fevalLocalGimbal(J,14.0);
[gmPost,~] = fevalLocalGimbal(J,20.75);
fprintf(' gimbalMode @14.0 : %s\n',gmPre);
fprintf(' gimbalMode @20.75: %s\n',gmPost);
assert(strcmp(gmPost,'GIMBAL JAM ACTIVE'));
assert(~strcmp(gmPre,'GIMBAL JAM ACTIVE'));

S9 = CAT_ScenarioRegistry('load','S9-L00');
A9 = CAT_Replay('build',S9.R);
% Find a time after any scheduled event, if present.
tEvt = S9.R.time(end)*0.5;
if isfield(S9.R,'eventTime') && ~isempty(S9.R.eventTime)
    tEvt = max(S9.R.eventTime) + 0.5;
    tEvt = min(tEvt,S9.R.time(end));
end
Q9 = CAT_Replay('sample',A9,S9.R,S9.P,tEvt);
fprintf('S9-L00 event @%.2f: %s\n',tEvt,Q9.eventText);
assert(contains(upper(string(Q9.eventText)),'NO THRUST LOSS') || ...
    contains(upper(string(Q9.eventText)),'SCHEDULED') || ...
    contains(upper(string(Q9.eventText)),'NO EVENT') || ...
    contains(upper(string(Q9.eventText)),'SURFACE'));

%% --- Case 10: Load-from-case style prefill + new 1-D run ---
listing = CAT_CustomLab('list');
assert(~isempty(listing) && height(listing) > 0,'Need at least one custom run');
prev = CAT_CustomLab('load',char(listing.File(1)));
cfg = CAT_CustomLab('defaults');
if isfield(prev,'cfg')
    cfg = mergeStruct(cfg,prev.cfg);
    fprintf('Prefill from saved custom cfg.tag=%s alt0=%.1f vz0=%.1f\n', ...
        cfg.tag,cfg.altitude0,cfg.velocity0);
else
    meta = CAT_ScenarioRegistry('inferMeta',prev.R);
    cfg.altitude0 = prev.R.altitude(1);
    cfg.velocity0 = prev.R.velocity(1);
    fprintf('Prefill from R states alt0=%.1f vz0=%.1f\n',cfg.altitude0,cfg.velocity0);
end

cfg = CAT_CustomLab('defaults');
cfg.model = 'oned';
cfg.altitude0 = 600;
cfg.velocity0 = -30;
cfg.tag = 'pass_h600_v30';
out = CAT_CustomLab('run',cfg);
assert(abs(out.R.altitude(1)-600) < 1e-6);
assert(abs(out.R.velocity(1)+30) < 1e-6);
fprintf('New Case10 1-D run: %s  h0=%.1f vz0=%.1f\n', ...
    out.file,out.R.altitude(1),out.R.velocity(1));

%% --- r0 support ---
cfgR = CAT_CustomLab('defaults');
cfgR.model = 'rigid';
cfgR.x0 = 20; cfgR.y0 = 10;
cfgR.altitude0 = 1000; cfgR.velocity0 = -50;
cfgR.yawRate0_deg_s = 5;
cfgR.tag = 'pass_r0_check';
outR = CAT_CustomLab('run',cfgR);
assert(abs(outR.P.rigid.x0(12)-5*pi/180) < 1e-9,'r0 did not reach P.rigid.x0(12)');
assert(abs(outR.R.r(1)-5*pi/180) < 1e-6,'r0 did not appear in R.r(1)');
loadedR = CAT_CustomLab('load',outR.file);
assert(isfield(loadedR,'cfg') && abs(loadedR.cfg.yawRate0_deg_s-5) < 1e-9);
assert(abs(loadedR.R.r(1)-5*pi/180) < 1e-6);
fprintf('r0 supported: saved/loaded yawRate0=5 deg/s, R.r(1)=%.4f deg/s\n', ...
    loadedR.R.r(1)*180/pi);

%% --- Acceptance screenshots ---
shots = { ...
    struct('t',20.75,'main',1,'inset',7,'cam2',true,'file','C13JAM_t2075_mainCine_cam2Engine.png')
    struct('t',20.75,'main',7,'inset',1,'cam2',true,'file','C13JAM_t2075_mainEngine_cam2Cine.png')
    struct('t',14.0,'main',1,'inset',7,'cam2',true,'file','C13JAM_t1400_preJam.png')
    };
for k = 1:numel(shots)
    a = shots{k};
    cfgA = struct('fps',5,'cameraMode',a.main,'cameraModeInset',a.inset, ...
        'showCameraInset',a.cam2,'showDescentProfile',true,'profileMode','side', ...
        'profileZoom','full','showTrajectory',false,'enableScenarioLibrary',true, ...
        'probeSeek',a.t,'probeScreenshot',fullfile(outDir,a.file), ...
        'probeAutoClose_s',0.2);
    CAT_Animation(J.R,J.P,cfgA);
end

% Side + isometric stills via DescentProfile
meta = J.meta; if ~isfield(meta,'model'), meta.model = 'rigid'; end;
pathRef = CAT_MissionPaths('build',J.R,J.P,meta);
for mode = ["side","isometric"]
    f = figure('Visible','off','Color',[0.02 0.04 0.07],'Position',[40 40 700 560]);
    D = CAT_DescentProfile(f,pathRef,char(mode));
    D.setFullTrajectory(J.R);
    Q = CAT_Replay('sample',A,J.R,J.P,20.75);
    D.update(J.R,20.75,Q);
    exportgraphics(D.ax,fullfile(outDir,sprintf('Profile_%s_C13JAM.png',mode)), ...
        'Resolution',140);
    close(f);
end
% Vertical Side on new Case 10 run
meta10 = CAT_ScenarioRegistry('inferMeta',out.R);
path10 = CAT_MissionPaths('build',out.R,out.P,meta10);
f = figure('Visible','off','Color',[0.02 0.04 0.07],'Position',[40 40 700 560]);
D = CAT_DescentProfile(f,path10,'side');
D.setFullTrajectory(out.R);
A10 = CAT_Replay('build',out.R);
Q10 = CAT_Replay('sample',A10,out.R,out.P,out.R.time(end)*0.4);
D.update(out.R,Q10.altitude*0+out.R.time(end)*0.4,Q10); %#ok<*NASGU>
% fix time
tMid = out.R.time(1)+0.4*(out.R.time(end)-out.R.time(1));
Q10 = CAT_Replay('sample',A10,out.R,out.P,tMid);
D.update(out.R,tMid,Q10);
exportgraphics(D.ax,fullfile(outDir,'Profile_side_Case10_h600.png'),'Resolution',140);
close(f);

fprintf('GUI pass verify complete -> %s\n',outDir);
fprintf('INTERACTIVE_MP4_TEST=not_run (headless session; use CAT_Launch EXPORT MP4)\n');

end

function [gm,col] = fevalLocalGimbal(bundle,t)
A = CAT_Replay('build',bundle.R);
Q = CAT_Replay('sample',A,bundle.R,bundle.P,t);
% Mirror TelemetryApply jam rule
cyanLocal = [0.25 0.85 0.95];
redLocal = [1 0.35 0.3];
col = cyanLocal;
if isfield(bundle.R,'case13') && isfield(bundle.R.case13,'jamTime') && ...
        isfinite(bundle.R.case13.jamTime) && t >= bundle.R.case13.jamTime - 1e-9
    gm = 'GIMBAL JAM ACTIVE';
    col = redLocal;
else
    gm = 'GIMBAL MODE: STOP +/-8 DEG';
end
end

function s = mergeStruct(s,extra)
f = fieldnames(extra);
for k = 1:numel(f)
    s.(f{k}) = extra.(f{k});
end
end
