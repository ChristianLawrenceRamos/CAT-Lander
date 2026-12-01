function CAT_V34_PhaseA_Audit()
% CAT_V34_PHASEA_AUDIT
% Phase A numerical audit. Reads stored Case 14 runs and the CEA workbook.
% Re-integrates only the unsaved C12-PRES-baseline-(8,4) confirmation into
% Results\V34_Audit. Does not overwrite Cases 1-14 archives.

root = fileparts(mfilename('fullpath'));
cd(root);
outDir = fullfile(root,'Results','V34_Audit');
if ~isfolder(outDir)
    mkdir(outDir);
end
reviewTables = fullfile(root,'CAT_V34_ChatGPT_Review','tables');
if ~isfolder(reviewTables)
    mkdir(reviewTables);
end
logPath = fullfile(outDir,'CAT_V34_PhaseA_Console.txt');
fid = fopen(logPath,'w');
cleanup = onCleanup(@() fclose(fid)); %#ok<NASGU>
fprintf(fid,'CAT V3.4 Phase A audit\n');

checks = {};

% --- Baseline confirmation (not previously saved as its own trajectory) ---
Pbase = baselineP();
fprintf('Integrating C12-PRES-baseline-(8,4) once into V34_Audit...\n');
Rbase = CAT_RigidSimulateV31(Pbase);
baseFile = fullfile(outDir,'CAT_V34_C12_PRES_BASELINE.mat');
save(baseFile,'Rbase','Pbase','-v7.3');
Sb = scoreState(Rbase,Pbase);
writeBaseline(fullfile(outDir,'CAT_V34_BASELINE_RUN.csv'),Sb,Rbase,Pbase);
checks = addCheck(checks,'C12 baseline mission pass','1', ...
    double(Sb.mission),1,0,'re-integrated; no archived trajectory file existed');
checks = addCheck(checks,'C12 baseline |vz|','m/s',abs(Sb.vz),0.5,5e-4, ...
    'guidance floor, not the 1 m/s requirement');
checks = addCheck(checks,'C12 baseline reserve','1',double(Sb.reserveOK),1,0, ...
    sprintf('remaining %.16g kg; reserve %.16g kg',Sb.fuelRem,Sb.reserve));

% --- Stored Case 14 ---
ids = {'C14-TRACK','C14-EARLY','C14-LATE'};
runs = struct();
for k = 1:numel(ids)
    file = fullfile(root,'Results','V33_Experimental','Case14', ...
        sprintf('CAT_%s.mat',ids{k}));
    loaded = load(file);
    runs.(matlab.lang.makeValidName(ids{k})) = loaded;
    S = scoreState(loaded.R,loaded.P);
    runs.(matlab.lang.makeValidName(ids{k})).score = S;
    fprintf(fid,'%s recomputed msn=%d alt=%d |vz|=%.16g miss=%.16g peakPR=%.16g/%.16g fuelRem=%.16g\n', ...
        ids{k},S.mission,S.altOK,abs(S.vz),S.miss,S.peakPitch,S.peakRoll,S.fuelRem);
    checks = addCheck(checks,ids{k}+" mission vs stored",'1', ...
        double(S.mission),double(loaded.R.metrics.missionSuccess),0, ...
        'recomputed from stored state');
    checks = addCheck(checks,ids{k}+" alternate vs stored",'1', ...
        double(S.altOK),double(loaded.R.metrics.altModeledTouchdownOK),0, ...
        'vertical + reserve + contact |pitch|,|roll|<=15 deg');
    checks = addCheck(checks,ids{k}+" mass-closure residual",'kg', ...
        S.massClosureResidual,0,1e-2, ...
        'trapz(mdot)-(m0-mf); ODE RelTol 1e-7 AbsTol 1e-8');
    checks = addCheck(checks,ids{k}+" fuel used vs stored",'kg', ...
        S.fuelUsed,loaded.R.metrics.fuelUsed,1e-9,'state mass difference');
end

Rt = runs.C14_TRACK.R;
Re = runs.C14_EARLY.R;
Rl = runs.C14_LATE.R;
xfT = Rt.case14.sharedPostDisturbance(:);
xfE = Re.case14.sharedPostDisturbance(:);
xfL = Rl.case14.sharedPostDisturbance(:);
checks = addCheck(checks,'Shared post-disturb TRACK vs EARLY','1', ...
    max(abs(xfT-xfE)),0,1e-12,'15-state vector stored on each run');
checks = addCheck(checks,'Shared post-disturb TRACK vs LATE','1', ...
    max(abs(xfT-xfL)),0,1e-12,'15-state vector stored on each run');
checks = addCheck(checks,'Disturbance time shared','s', ...
    max(abs([Rt.case14.disturbTime,Re.case14.disturbTime]-Rl.case14.disturbTime)), ...
    0,1e-12,'first descending 400 m crossing');

pre = matchHist(Rt,Rl,Rl.case14.switchTime);
checks = addCheck(checks,'LATE vs TRACK pre-switch altitude','m', ...
    pre.altitude,0,0.05,'same test as Case 14 writer');
checks = addCheck(checks,'LATE vs TRACK pre-switch x','m',pre.x,0,0.05,'');
checks = addCheck(checks,'LATE vs TRACK pre-switch pitch','deg', ...
    pre.theta*180/pi,0,0.5,'');
earlyPre = matchHist(Rt,Re,Rt.case14.disturbTime);
checks = addCheck(checks,'EARLY vs TRACK through disturbance altitude','m', ...
    earlyPre.altitude,0,1e-9,'histories diverge after the velocity step');

opt = optimisticBound(runs.C14_TRACK.P,xfT);
fidB = fopen(fullfile(outDir,'CAT_V34_OptimisticBound.txt'),'w');
fprintf(fidB,'stored_note_hStar_m=635.269\n');
fprintf(fidB,'recomputed_h_plus_stopping_m=%.16g\n',opt.hPlusStopping);
fprintf(fidB,'stopping_distance_m=%.16g\n',opt.stoppingDistance);
fprintf(fidB,'altitude_at_1mps_m=%.16g\n',opt.altitudeAtGate);
fprintf(fidB,'h_m=%.16g\nvz_mps=%.16g\nm_kg=%.16g\naNet_mps2=%.16g\n', ...
    opt.h,opt.vz,opt.m,opt.aNet);
fprintf(fidB,'%s\n',opt.note);
fclose(fidB);
checks = addCheck(checks,'Optimistic helper h+stopping vs note 635.269','m', ...
    opt.hPlusStopping,635.269,0.05, ...
    'note rounds the helper output; helper is not the stopping distance');

writeReplay(fullfile(outDir,'CAT_V34_CASE14_REPLAY.csv'),ids,runs,pre,earlyPre);
writeSweep(fullfile(outDir,'CAT_V34_CASE14_SWEEP_SUMMARY.csv'), ...
    fullfile(root,'Results','V33_Experimental','Case14','CAT_C14_RecoverySweep.csv'));

T = cell2table(checks,'VariableNames',{ ...
    'Check','Unit','Expected','Computed','Residual','Tolerance','Pass','Note'});
writetable(T,fullfile(outDir,'CAT_V34_TRAJ_VERIFICATION.csv'));
copyfile(fullfile(outDir,'CAT_V34_TRAJ_VERIFICATION.csv'), ...
    fullfile(reviewTables,'CAT_V34_TRAJ_VERIFICATION.csv'));
copyfile(fullfile(outDir,'CAT_V34_CASE14_REPLAY.csv'), ...
    fullfile(reviewTables,'CAT_V34_CASE14_REPLAY.csv'));
copyfile(fullfile(outDir,'CAT_V34_CASE14_REPLAY_MATCH.txt'), ...
    fullfile(reviewTables,'CAT_V34_CASE14_REPLAY_MATCH.txt'));
copyfile(fullfile(outDir,'CAT_V34_CASE14_SWEEP_SUMMARY.csv'), ...
    fullfile(reviewTables,'CAT_V34_CASE14_SWEEP_SUMMARY.csv'));
copyfile(fullfile(outDir,'CAT_V34_BASELINE_RUN.csv'), ...
    fullfile(reviewTables,'CAT_V34_BASELINE_RUN.csv'));
copyfile(fullfile(outDir,'CAT_V34_OptimisticBound.txt'), ...
    fullfile(reviewTables,'CAT_V34_OptimisticBound.txt'));

fprintf(fid,'TRAJ CHECKS %d / %d\n',sum(T.Pass),height(T));
disp(T(~T.Pass,:));
fprintf('V34 PHASE A TRAJ %d / %d\n',sum(T.Pass),height(T));
fprintf('Baseline miss=%.16g m  peak pitch=%.16g deg  peak roll=%.16g deg  fuel=%.16g kg\n', ...
    Sb.miss,Sb.peakPitch,Sb.peakRoll,Sb.fuelUsed);
fprintf('Optimistic stopping distance=%.16g m; h+stopping=%.16g m; gate altitude=%.16g m\n', ...
    opt.stoppingDistance,opt.hPlusStopping,opt.altitudeAtGate);

end

function P = baselineP()
% Same assignments as CAT_Case14_PointOfNoReturn buildBaselineP.
P = CAT_RigidConfigure(CAT_Parameters());
P.failure.enabled = false;
P.engine.nominalHealth = 1;
P.rigid.failureEnabled = false;
P.rigid.gimbalLimit = 8*pi/180;
P.rigid.x0(1) = 8;
P.rigid.x0(2) = 4;
P.rigid.x0(3) = 1000;
P.rigid.x0(6) = -50;
P.rigid.x0(13) = P.vehicle.wetMass;
P.sim.dynamicsModel = 'rigid';
P.sim.missionX0 = 8;
P.sim.missionY0 = 4;
P.sim.pathLabelOverride = 'Commanded Path';
L = hypot(8,4);
P.case14.crossUx = -(4/L);
P.case14.crossUy = (8/L);
P.case14.brakeFirst = false;
end

function S = scoreState(R,P)
m0 = R.mass(1);
mf = R.mass(end);
S.m0 = m0;
S.mf = mf;
S.dry = P.vehicle.dryMass;
S.fuelUsed = m0-mf;
S.fuelRem = mf-P.vehicle.dryMass;
S.reserve = P.requirements.minPropellant;
S.vz = R.velocity(end);
S.hSpeed = hypot(R.vx(end),R.vy(end));
S.miss = hypot(R.x(end),R.y(end));
S.pitch = R.theta(end)*180/pi;
S.roll = R.phi(end)*180/pi;
S.peakPitch = max(abs(R.theta))*180/pi;
S.peakRoll = max(abs(R.phi))*180/pi;
S.touchdown = R.touchdown;
S.safeVertical = R.touchdown && abs(S.vz) <= P.requirements.maxTouchdownSpeed;
S.reserveOK = S.fuelRem >= S.reserve;
S.missOK = S.miss <= P.rigid.maxMiss;
S.peakOK = S.peakPitch <= 8 && S.peakRoll <= 8;
S.mission = S.safeVertical && S.reserveOK && S.missOK && S.peakOK;
S.contactAttOK = abs(S.pitch) <= 15 && abs(S.roll) <= 15;
S.altOK = S.safeVertical && S.reserveOK && S.contactAttOK;
S.mdotIntegral = trapz(R.time,R.massFlow);
S.massClosureResidual = S.mdotIntegral-S.fuelUsed;
S.dvThrustScalar = trapz(R.time,R.thrust./R.mass);
v0 = [R.vx(1),R.vy(1),R.velocity(1)];
vf = [R.vx(end),R.vy(end),R.velocity(end)];
S.dvNet = vf-v0;
S.dvzThrust = (vf(3)-v0(3))+P.env.gMoon*(R.time(end)-R.time(1));
S.flight = R.time(end)-R.time(1);
S.throttleMin = min(R.throttle);
S.throttleMax = max(R.throttle);
on = R.throttle > 1e-6;
if any(on)
    S.throttleMinOn = min(R.throttle(on));
else
    S.throttleMinOn = 0;
end
S.timeAtMin = trapz(R.time,double(abs(R.throttle-P.engine.minThrottle)<1e-6));
S.timeAtMax = trapz(R.time,double(abs(R.throttle-P.engine.maxThrottle)<1e-6));
S.timeOff = trapz(R.time,double(R.throttle<=1e-6));
end

function pre = matchHist(A,B,tEnd)
mask = B.time <= tEnd+1e-6;
fields = {'altitude','x','y','velocity','vx','vy','theta','phi'};
for k = 1:numel(fields)
    f = fields{k};
    vB = B.(f)(mask);
    vA = interp1(A.time,A.(f),B.time(mask),'linear','extrap');
    pre.(f) = max(abs(vB-vA));
end
end

function b = optimisticBound(P,xf)
b.m = xf(13);
b.vz = xf(6);
b.h = xf(3);
b.aNet = P.engine.maxThrust/b.m-P.env.gMoon;
vSafe = -P.requirements.maxTouchdownSpeed;
b.stoppingDistance = (b.vz^2-vSafe^2)/(2*b.aNet);
b.hPlusStopping = b.h+b.stoppingDistance;
b.altitudeAtGate = b.h-b.stoppingDistance;
b.note = ['h+stopping reproduces the stored helper. stoppingDistance is the altitude used to reach 1 m/s. ' ...
    'altitudeAtGate is the geometric altitude where that gate is met. Constant mass, upright, throttle 1, no lateral force.'];
end

function writeBaseline(path,S,R,P)
fid = fopen(path,'w');
fprintf(fid,'field,value,unit\n');
pairs = { ...
    'missionSuccess',double(S.mission),'1'; ...
    'vz',S.vz,'m/s'; ...
    'hSpeed',S.hSpeed,'m/s'; ...
    'miss',S.miss,'m'; ...
    'contactPitch',S.pitch,'deg'; ...
    'contactRoll',S.roll,'deg'; ...
    'peakPitch',S.peakPitch,'deg'; ...
    'peakRoll',S.peakRoll,'deg'; ...
    'fuelUsed',S.fuelUsed,'kg'; ...
    'fuelRemaining',S.fuelRem,'kg'; ...
    'flightTime',S.flight,'s'; ...
    'dvThrustScalar',S.dvThrustScalar,'m/s'; ...
    'dvzNet',S.dvNet(3),'m/s'; ...
    'dvzThrust',S.dvzThrust,'m/s'; ...
    'massClosureResidual',S.massClosureResidual,'kg'; ...
    'x0',P.rigid.x0(1),'m'; ...
    'y0',P.rigid.x0(2),'m'; ...
    'z0',P.rigid.x0(3),'m'; ...
    'vz0',P.rigid.x0(6),'m/s'; ...
    'wetMass',P.vehicle.wetMass,'kg'; ...
    'dryMass',P.vehicle.dryMass,'kg'};
for k = 1:size(pairs,1)
    fprintf(fid,'%s,%.16g,%s\n',pairs{k,1},pairs{k,2},pairs{k,3});
end
fprintf(fid,'touchdownEvent,%d,1\n',R.touchdown);
fclose(fid);
end

function writeReplay(path,ids,runs,pre,earlyPre)
fid = fopen(path,'w');
fprintf(fid,['id,mission,altOK,safeVertical,reserveOK,missOK,peakOK,contactAttOK,' ...
    'vz_mps,hSpeed_mps,miss_m,contactPitch_deg,contactRoll_deg,peakPitch_deg,peakRoll_deg,' ...
    'fuelUsed_kg,fuelRemaining_kg,reserve_kg,mdotIntegral_kg,massClosureResidual_kg,' ...
    'dvThrustScalar_mps,dvxNet_mps,dvyNet_mps,dvzNet_mps,dvzThrust_mps,flight_s,' ...
    'throttleMin,throttleMinOn,throttleMax,timeAtMin_s,timeAtMax_s,timeOff_s,' ...
    'disturbTime_s,switchTime_s,mode\n']);
for k = 1:numel(ids)
    key = matlab.lang.makeValidName(ids{k});
    R = runs.(key).R;
    S = runs.(key).score;
    sw = R.case14.switchTime;
    if ~isfinite(sw), sw = NaN; end
    fprintf(fid,['%s,%d,%d,%d,%d,%d,%d,%d,' ...
        '%.16g,%.16g,%.16g,%.16g,%.16g,%.16g,%.16g,' ...
        '%.16g,%.16g,%.16g,%.16g,%.16g,' ...
        '%.16g,%.16g,%.16g,%.16g,%.16g,%.16g,' ...
        '%.16g,%.16g,%.16g,%.16g,%.16g,%.16g,' ...
        '%.16g,%.16g,%s\n'], ...
        ids{k},S.mission,S.altOK,S.safeVertical,S.reserveOK,S.missOK,S.peakOK,S.contactAttOK, ...
        S.vz,S.hSpeed,S.miss,S.pitch,S.roll,S.peakPitch,S.peakRoll, ...
        S.fuelUsed,S.fuelRem,S.reserve,S.mdotIntegral,S.massClosureResidual, ...
        S.dvThrustScalar,S.dvNet(1),S.dvNet(2),S.dvNet(3),S.dvzThrust,S.flight, ...
        S.throttleMin,S.throttleMinOn,S.throttleMax,S.timeAtMin,S.timeAtMax,S.timeOff, ...
        R.case14.disturbTime,sw,R.case14.mode);
end
fclose(fid);
fid2 = fopen(strrep(path,'.csv','_MATCH.txt'),'w');
fprintf(fid2,'LATE_TRACK_pre_dalt_m=%.16g\n',pre.altitude);
fprintf(fid2,'LATE_TRACK_pre_dx_m=%.16g\n',pre.x);
fprintf(fid2,'LATE_TRACK_pre_dy_m=%.16g\n',pre.y);
fprintf(fid2,'LATE_TRACK_pre_dth_deg=%.16g\n',pre.theta*180/pi);
fprintf(fid2,'LATE_TRACK_pre_dphi_deg=%.16g\n',pre.phi*180/pi);
fprintf(fid2,'EARLY_TRACK_through_disturb_dalt_m=%.16g\n',earlyPre.altitude);
fprintf(fid2,'EARLY_TRACK_through_disturb_dx_m=%.16g\n',earlyPre.x);
fclose(fid2);
end

function writeSweep(path,csvPath)
T = readtable(csvPath);
fid = fopen(path,'w');
fprintf(fid,['switchAltitude_m,switchTime_s,abs_vz_mps,hSpeed_mps,miss_m,' ...
    'peakPitch_deg,peakRoll_deg,verticalPass,missPass,peakPitchPass,peakRollPass,' ...
    'originalMission_from_stored_flag,originalMission_explained_by_roll,' ...
    'altModeledOK_stored,safeVertical_stored\n']);
for i = 1:height(T)
    vPass = T.safeVertical(i) && T.vz_mps(i) <= 1;
    mPass = T.miss_m(i) <= 15;
    pPass = T.peakPitch_deg(i) <= 8;
    rPass = T.peakRoll_deg(i) <= 8;
    rollExplains = vPass && mPass && pPass && ~rPass && T.missionSuccess(i)==0;
    fprintf(fid,'%.16g,%.16g,%.16g,%.16g,%.16g,%.16g,%.16g,%d,%d,%d,%d,%d,%d,%d,%d\n', ...
        T.switchAltitude_m(i),T.switchTime_s(i),T.vz_mps(i),T.hSpeed_mps(i), ...
        T.miss_m(i),T.peakPitch_deg(i),T.peakRoll_deg(i), ...
        vPass,mPass,pPass,rPass,T.missionSuccess(i),rollExplains, ...
        T.altModeledOK(i),T.safeVertical(i));
end
fclose(fid);
end

function rows = addCheck(rows,name,unit,computed,expected,tol,note)
resid = computed-expected;
if tol == 0 && (expected == 0 || expected == 1)
    pass = abs(resid) <= 1e-15;
else
    pass = abs(resid) <= tol;
end
rows(end+1,:) = {string(name),string(unit),expected,computed,resid,tol,pass,string(note)}; %#ok<AGROW>
end
