function out = CAT_Case14_PointOfNoReturn()
% CAT_CASE14_POINTOFNORETURN
% Matched 3-D Point of No Return experiment on the verified Case 12
% curved baseline (8,4) m. No Monte Carlo. Isolated under
% Results\V33_Experimental\Case14. Does not overwrite Cases 1-13.

outDir = fullfile('Results','V33_Experimental','Case14');
if ~isfolder(outDir), mkdir(outDir); end

% --- Baseline config (Case 12 presentation curved divert) ---
P = buildBaselineP();
fprintf('Case 14 baseline (8,4) confirming mission pass...\n');
Rbase = CAT_RigidSimulateV31(P);
assert(Rbase.metrics.missionSuccess == 1, ...
    'Case14 baseline must pass full mission before disturbance.');
baselineId = 'C12-PRES-baseline-(8,4)';

disturbAltitude = 400;
dVcross = 2.0; % exploratory +cross-track m/s
[cx,cy] = deal(P.case14.crossUx,P.case14.crossUy); %#ok<ASGLU>

% Shared history through disturbance via TRACK first segment
fprintf('Building shared post-disturbance state (+%.1f m/s cross-track at %.0f m)...\n', ...
    dVcross,disturbAltitude);
opts0 = struct('disturbAltitude_m',disturbAltitude,'dVcross_mps',dVcross, ...
    'mode','track');
Rtrack = CAT_Case14_Simulate(P,opts0);
prepack = Rtrack.case14.prepack;
disturbTime = Rtrack.case14.disturbTime;
fprintf('Disturbance at t=%.4f s  h=%.3f m  dVcross=%+.2f along c=(%.4f,%.4f)\n', ...
    disturbTime,disturbAltitude,dVcross,Rtrack.case14.crossUx,Rtrack.case14.crossUy);

% Strip bulky prepack from saved TRACK copy
Rtrack.case14 = rmfieldSafe(Rtrack.case14,'prepack');

% --- Three matched variants ---
fprintf('C14-EARLY...\n');
optsE = opts0; optsE.mode = 'early'; optsE.packFrom = prepack;
Rearly = CAT_Case14_Simulate(P,optsE);
Rearly.case14 = rmfieldSafe(Rearly.case14,'prepack');

% LATE switch: start near mid post-disturbance altitude; refine in sweep
lateSwitch0 = 250;
fprintf('C14-LATE (initial switch %.0f m)...\n',lateSwitch0);
optsL = opts0; optsL.mode = 'late'; optsL.switchAltitude_m = lateSwitch0;
optsL.packFrom = prepack;
Rlate = CAT_Case14_Simulate(P,optsL);
Rlate.case14 = rmfieldSafe(Rlate.case14,'prepack');

% Verify LATE matches TRACK until switch
matchTol = struct('pos',0.05,'vel',0.05,'att',0.5*pi/180,'gim',0.5*pi/180);
matchReport = matchUntilSwitch(Rtrack,Rlate,Rlate.case14.switchTime,matchTol);
assert(matchReport.ok, 'C14-LATE diverged from C14-TRACK before switch: %s',matchReport.msg);
fprintf('LATE↔TRACK pre-switch match OK (%s)\n',matchReport.msg);

% Stamp and save variants
spec = { ...
    'C14-TRACK', Rtrack, 'Continue to original pad (nominal guidance)'; ...
    'C14-EARLY', Rearly, 'Early braking-first at disturbance'; ...
    'C14-LATE',  Rlate,  sprintf('Late braking-first switch at %.0f m',lateSwitch0)};
for k = 1:size(spec,1)
    id = spec{k,1}; R = attachAssessment(spec{k,2}); lab = spec{k,3};
    Pk = stampP(P,id,lab,baselineId,disturbTime,dVcross);
    meta = metaFor(id,lab,R);
    file = fullfile(outDir,sprintf('CAT_%s.mat',id));
    save(file,'R','Pk','meta','-v7.3');
    % Registry expects variable name P
    Psave = Pk; Rsave = R; %#ok<NASGU>
    P = Psave; %#ok<NASGU>
    save(file,'R','P','meta','-v7.3');
    fprintf('Saved %s  msn=%d altOK=%d |vz|=%.3f miss=%.2f\n', ...
        id,R.metrics.missionSuccess,R.metrics.altModeledTouchdownOK, ...
        abs(R.metrics.finalVelocity),R.metrics.finalMiss);
end
% Restore working baseline P for sweep
P = buildBaselineP();

% --- Recovery boundary sweep (same disturbance + fallback) ---
switchAlts = [350 300 275 250 225 200 175 150 125 100 75 50];
sweep = table('Size',[numel(switchAlts) 10], ...
    'VariableTypes',{'double','double','double','double','double','double', ...
    'double','logical','logical','logical'}, ...
    'VariableNames',{'switchAltitude_m','switchTime_s','vz_mps','hSpeed_mps', ...
    'miss_m','peakPitch_deg','peakRoll_deg','missionSuccess', ...
    'altModeledOK','safeVertical'});
for i = 1:numel(switchAlts)
    opts = opts0; opts.mode = 'late'; opts.switchAltitude_m = switchAlts(i);
    opts.packFrom = prepack;
    Ri = CAT_Case14_Simulate(P,opts);
    Ri = attachAssessment(Ri);
    sweep.switchAltitude_m(i) = switchAlts(i);
    sweep.switchTime_s(i) = Ri.case14.switchTime;
    sweep.vz_mps(i) = abs(Ri.metrics.finalVelocity);
    sweep.hSpeed_mps(i) = Ri.metrics.finalHorizontalSpeed;
    sweep.miss_m(i) = Ri.metrics.finalMiss;
    sweep.peakPitch_deg(i) = Ri.metrics.maxPitchDeg;
    sweep.peakRoll_deg(i) = Ri.metrics.maxRollDeg;
    sweep.missionSuccess(i) = logical(Ri.metrics.missionSuccess);
    sweep.altModeledOK(i) = logical(Ri.metrics.altModeledTouchdownOK);
    sweep.safeVertical(i) = logical(Ri.metrics.safeTouchdown);
    fprintf(' sweep h_sw=%.0f  |vz|=%.3f altOK=%d msn=%d miss=%.2f\n', ...
        switchAlts(i),sweep.vz_mps(i),sweep.altModeledOK(i), ...
        sweep.missionSuccess(i),sweep.miss_m(i));
end
writetable(sweep,fullfile(outDir,'CAT_C14_RecoverySweep.csv'));

bracket = findBracket(sweep);
plotSweep(outDir,sweep,bracket,P.requirements.maxTouchdownSpeed);

% Optimistic vertical-only braking bound (separate, assumptions stated)
optBound = optimisticVerticalBound(P,prepack.xfAfter,disturbAltitude);
fidB = fopen(fullfile(outDir,'CAT_C14_OptimisticVerticalBound.txt'),'w');
fprintf(fidB,'hStar_m=%.6g\nhDisturb_m=%.6g\n%s\n%s\n', ...
    optBound.hStar_m,optBound.hDisturb_m,optBound.note,optBound.assumptions);
fclose(fidB);

writeNotes(outDir,baselineId,disturbTime,dVcross,Rtrack,Rearly,Rlate, ...
    matchReport,sweep,bracket,optBound);

out.dir = outDir;
out.disturbTime = disturbTime;
out.dVcross = dVcross;
out.sweep = sweep;
out.bracket = bracket;
out.ids = {'C14-TRACK','C14-EARLY','C14-LATE'};
fprintf('\nCASE 14 COMPLETE\n');
disp(bracket);

end

function P = buildBaselineP()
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
if ~isfield(P,'sim'), P.sim = struct; end
P.sim.dynamicsModel = 'rigid';
P.sim.missionX0 = 8;
P.sim.missionY0 = 4;
P.sim.pathLabelOverride = 'Commanded Path';
L = hypot(8,4);
P.case14.crossUx = -(4/L);
P.case14.crossUy = (8/L);
P.case14.brakeFirst = false;
end

function P = stampP(P,id,lab,baselineId,disturbTime,dVcross)
if ~isfield(P,'sim'), P.sim = struct; end
P.sim.registryId = id;
P.sim.fileTag = regexprep(id,'[^A-Za-z0-9]','');
P.sim.caseLabel = ['CASE 14 | POINT OF NO RETURN | ' lab];
P.sim.displayName = lab;
P.sim.missionX0 = 8;
P.sim.missionY0 = 4;
P.sim.dynamicsModel = 'rigid';
P.sim.matchedBaseline = baselineId;
P.sim.case14DisturbTime = disturbTime;
P.sim.case14DVcross = dVcross;
end

function meta = metaFor(id,lab,R)
meta.id = id;
meta.label = lab;
meta.model = 'rigid';
meta.caseFamily = 'CASE 14';
meta.displayHeader = ['CASE 14 | ' upper(lab)];
meta.header = meta.displayHeader;
meta.missLimit_m = 15;
meta.attitudeLimit_deg = 8;
meta.attitudeUsesPeak = true;
meta.gimbalLimitDeg = 8;
meta.outcomeMission = logical(R.metrics.missionSuccess);
meta.outcomeAlternate = logical(R.metrics.altModeledTouchdownOK);
end

function R = attachAssessment(R)
% Ensure alternate fields exist even if older pack.
if ~isfield(R.metrics,'altModeledTouchdownOK')
    R.metrics.altContactPitchLimit_deg = 15;
    R.metrics.altContactRollLimit_deg = 15;
    R.metrics.altVerticalOK = R.metrics.safeTouchdown;
    R.metrics.altAttitudeOK = abs(R.metrics.finalPitchDeg) <= 15 && ...
        abs(R.metrics.finalRollDeg) <= 15;
    R.metrics.altModeledTouchdownOK = R.metrics.altVerticalOK && ...
        R.metrics.reserveSatisfied && R.metrics.altAttitudeOK;
end
end

function report = matchUntilSwitch(Rtrack,Rlate,tSwitch,tol)
report.ok = false; report.msg = '';
if ~isfinite(tSwitch)
    report.msg = 'no switch time';
    return
end
pre = Rlate.time <= tSwitch + 1e-6;
fields = {'altitude','x','y','velocity','vx','vy','theta','phi','dPitch','dRoll'};
mx = struct();
for k = 1:numel(fields)
    f = fields{k};
    vL = Rlate.(f)(pre);
    vT = interp1(Rtrack.time,Rtrack.(f),Rlate.time(pre),'linear','extrap');
    mx.(f) = max(abs(vL-vT));
end
ok = mx.altitude < tol.pos && mx.x < tol.pos && mx.y < tol.pos && ...
    mx.velocity < tol.vel && mx.vx < tol.vel && mx.vy < tol.vel && ...
    mx.theta < tol.att && mx.phi < tol.att && ...
    mx.dPitch < tol.gim && mx.dRoll < tol.gim;
report.ok = ok;
report.max = mx;
report.msg = sprintf('max|dalt|=%.3e |dx|=%.3e |dth|=%.3e deg', ...
    mx.altitude,mx.x,mx.theta*180/pi);
end

function bracket = findBracket(sweep)
% Recovery boundary on alternate modeled touchdown OK.
bracket.metric = 'altModeledOK';
bracket.passAlt_m = nan;
bracket.failAlt_m = nan;
bracket.note = '';
ok = sweep.altModeledOK;
if all(ok)
    bracket.note = sprintf('No fail in tested range [%.0f, %.0f] m — all alternate OK.', ...
        min(sweep.switchAltitude_m),max(sweep.switchAltitude_m));
    return
end
if all(~ok)
    bracket.note = sprintf('No pass in tested range [%.0f, %.0f] m — all alternate fail.', ...
        min(sweep.switchAltitude_m),max(sweep.switchAltitude_m));
    return
end
% Higher switch altitude = earlier switch. Sort descending altitude.
[alts,ord] = sort(sweep.switchAltitude_m,'descend');
ok = ok(ord);
for i = 1:numel(ok)-1
    if ok(i) && ~ok(i+1)
        bracket.passAlt_m = alts(i);
        bracket.failAlt_m = alts(i+1);
        bracket.note = sprintf(['Recovery boundary (alternate modeled): pass at switch ' ...
            '%.0f m, fail at %.0f m.'],bracket.passAlt_m,bracket.failAlt_m);
        return
    end
end
% Also check ascending early-fail then pass (unlikely)
for i = 1:numel(ok)-1
    if ~ok(i) && ok(i+1)
        bracket.failAlt_m = alts(i);
        bracket.passAlt_m = alts(i+1);
        bracket.note = sprintf('Boundary (unexpected order): fail %.0f / pass %.0f m.', ...
            bracket.failAlt_m,bracket.passAlt_m);
        return
    end
end
bracket.note = 'Mixed results without a clean adjacent pass/fail pair.';
end

function plotSweep(outDir,sweep,bracket,vzLimit)
fig = figure('Color','w','Position',[40 40 900 560],'Visible','off');
ax = axes(fig); hold(ax,'on'); grid(ax,'on');
ok = sweep.altModeledOK;
scatter(ax,sweep.switchAltitude_m(ok),sweep.vz_mps(ok),60, ...
    [0.15 0.65 0.30],'filled','DisplayName','Alternate modeled OK');
scatter(ax,sweep.switchAltitude_m(~ok),sweep.vz_mps(~ok),60, ...
    [0.85 0.18 0.16],'filled','DisplayName','Alternate modeled fail');
yline(ax,vzLimit,'k--','LineWidth',1.2,'DisplayName',sprintf('|v_z| limit %.1f m/s',vzLimit));
if isfinite(bracket.passAlt_m)
    xline(ax,bracket.passAlt_m,'g-','LineWidth',1.0,'DisplayName','Pass switch alt');
end
if isfinite(bracket.failAlt_m)
    xline(ax,bracket.failAlt_m,'r-','LineWidth',1.0,'DisplayName','Fail switch alt');
end
xlabel(ax,'Braking-first switch altitude [m]');
ylabel(ax,'Touchdown |v_z| [m/s]');
title(ax,{'Case 14 recovery sweep — switch altitude vs touchdown speed'; ...
    'Same +2 m/s cross-track disturbance; fallback fixed'});
legend(ax,'Location','best');
exportgraphics(fig,fullfile(outDir,'CAT_C14_RecoverySweep.png'),'Resolution',300);
savefig(fig,fullfile(outDir,'CAT_C14_RecoverySweep.fig'));
close(fig);
end

function b = optimisticVerticalBound(P,xf,hDisturb)
% Separate 1-D energy-style bound: constant max available thrust vertical
% braking from disturbance altitude/state, ignoring lateral. Not a claim
% of closed-loop authority under the 3-D disturbance.
m = xf(13); vz = xf(6); h = xf(3);
T = P.engine.maxThrust;
aNet = T/m - P.env.gMoon; % upward accel if throttle=1, upright
% Distance to stop vertical speed to 1 m/s soft target
vSafe = -P.requirements.maxTouchdownSpeed;
if aNet <= 0
    b.hStar_m = inf;
else
    % v^2 = v0^2 + 2 a ds; need |v|->vSafe
    ds = (vSafe^2 - vz^2) / (2*(-aNet)); % vz negative descending
    b.hStar_m = max(0,h + ds); % remaining altitude needed if braking now
end
b.assumptions = [ ...
    'Upright, throttle=1, no lateral, no mass depletion, instantaneous; ' ...
    sprintf('from post-disturb state h=%.1f vz=%.2f m=%.0f',h,vz,m)];
b.hDisturb_m = hDisturb;
b.note = 'Optimistic vertical-only bound — report separately from recovery bracket.';
end

function writeNotes(outDir,baselineId,disturbTime,dVcross,Rt,Re,Rl,match,sweep,bracket,optBound)
fid = fopen(fullfile(outDir,'CAT_C14_NOTES.md'),'w');
fprintf(fid,'# Case 14 | Point of No Return\n\n');
fprintf(fid,'Baseline ID: **%s** (verified mission pass).\n',baselineId);
fprintf(fid,'Disturbance: first descending crossing of **400 m** at t=**%.4f s**, ',disturbTime);
fprintf(fid,'dV_cross = **%+.2f m/s** along c=(-u_y,u_x) (CCW about +Z from pad→IC).\n',dVcross);
fprintf(fid,'Propulsion healthy; gimbal ±8 deg. Shared post-disturbance state for all variants.\n\n');
fprintf(fid,'## Alternate contact limits (modeled)\n');
fprintf(fid,'No terrain model. Alternate OK means: vertical |vz|≤1 m/s, reserve met, ');
fprintf(fid,'contact |pitch|≤15 deg and |roll|≤15 deg. Original-pad miss is reported separately ');
fprintf(fid,'and is NOT required for alternate OK.\n\n');
fprintf(fid,'## Variants\n');
printVar(fid,'C14-TRACK',Rt);
printVar(fid,'C14-EARLY',Re);
printVar(fid,'C14-LATE',Rl);
fprintf(fid,'\nLATE↔TRACK pre-switch: %s\n',match.msg);
fprintf(fid,'\n## Recovery bracket\n%s\n',bracket.note);
fprintf(fid,'\n## Optimistic vertical bound (separate)\n');
fprintf(fid,'h* ≈ %.1f m. %s\n%s\n',optBound.hStar_m,optBound.note,optBound.assumptions);
fclose(fid);
end

function printVar(fid,id,R)
fprintf(fid,'### %s (%s)\n',id,R.case14.mode);
fprintf(fid,'- |vz|=%.3f m/s  hSpeed=%.3f  miss=%.2f m  reserve=%d\n', ...
    abs(R.metrics.finalVelocity),R.metrics.finalHorizontalSpeed, ...
    R.metrics.finalMiss,R.metrics.reserveSatisfied);
fprintf(fid,'- contact pitch/roll=%.2f / %.2f deg  peak=%.2f / %.2f\n', ...
    R.metrics.finalPitchDeg,R.metrics.finalRollDeg, ...
    R.metrics.maxPitchDeg,R.metrics.maxRollDeg);
fprintf(fid,'- original missionSuccess=%d  alternate modeled OK=%d\n', ...
    R.metrics.missionSuccess,R.metrics.altModeledTouchdownOK);
if isfinite(R.case14.switchTime)
    fprintf(fid,'- switch t=%.3f s at ~%.0f m\n',R.case14.switchTime,R.case14.switchAltitude);
end
end

function s = rmfieldSafe(s,f)
if isfield(s,f), s = rmfield(s,f); end
end
