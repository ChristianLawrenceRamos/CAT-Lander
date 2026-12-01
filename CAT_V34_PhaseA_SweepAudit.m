function CAT_V34_PhaseA_SweepAudit()
% CAT_V34_PHASEA_SWEEPAUDIT
% Reproduces the Case 14 switch sweep into Results\V34_Audit.
% Does not write into Results\V33_Experimental\Case14.

root = fileparts(mfilename('fullpath'));
cd(root);
outDir = fullfile(root,'Results','V34_Audit','Case14Sweep');
if ~isfolder(outDir)
    mkdir(outDir);
end
review = fullfile(root,'CAT_V34_ChatGPT_Review','tables');
if ~isfolder(review)
    mkdir(review);
end

P = baselineP();
fprintf('Reproducing shared disturbance history...\n');
Rtrack = CAT_Case14_Simulate(P,struct( ...
    'disturbAltitude_m',400,'dVcross_mps',2,'mode','track'));
prepack = Rtrack.case14.prepack;
xf = prepack.xfAfter(:);

bound = stoppingDistance(P,xf);
fid = fopen(fullfile(outDir,'CAT_V34_C14_STOPPING.txt'),'w');
fprintf(fid,'stopping_distance_m=%.16g\n',bound.stopping_m);
fprintf(fid,'altitude_at_disturbance_m=%.16g\n',bound.h_m);
fprintf(fid,'altitude_margin_m=%.16g\n',bound.margin_m);
fprintf(fid,'altitude_at_1mps_m=%.16g\n',bound.gateAltitude_m);
fprintf(fid,'legacy_h_plus_stopping_m=%.16g\n',bound.legacySum_m);
fprintf(fid,'vz_mps=%.16g\n',bound.vz_mps);
fprintf(fid,'mass_kg=%.16g\n',bound.mass_kg);
fprintf(fid,'a_net_mps2=%.16g\n',bound.aNet_mps2);
fprintf(fid,'thrust_N=%.16g\n',bound.thrust_N);
fprintf(fid,'g_mps2=%.16g\n',bound.g_mps2);
fprintf(fid,'v_target_mps=%.16g\n',bound.vTarget_mps);
fprintf(fid,['assumptions=constant mass; thrust vertical; throttle 1; ' ...
    'no lateral force; constant lunar g; target is the 1 m/s limit\n']);
fprintf(fid,['definition=stopping_distance=(vz^2-vTarget^2)/(2*a_net); ' ...
    'altitude_margin=h-stopping_distance; ' ...
    'legacy sum=h+stopping_distance was previously labeled h*\n']);
fclose(fid);

switchAlts = [350 300 275 250 225 200 175 150 125 100 75 50];
rows = cell(numel(switchAlts),1);
stored = readtable(fullfile(root,'Results','V33_Experimental','Case14', ...
    'CAT_C14_RecoverySweep.csv'));
for i = 1:numel(switchAlts)
    fprintf('Sweep switch %g m (%d/%d)\n',switchAlts(i),i,numel(switchAlts));
    opts = struct('disturbAltitude_m',400,'dVcross_mps',2, ...
        'mode','late','switchAltitude_m',switchAlts(i),'packFrom',prepack);
    R = CAT_Case14_Simulate(P,opts);
    S = scoreRun(R,P);
    S.switchAltitude_m = switchAlts(i);
    k = find(abs(stored.switchAltitude_m-switchAlts(i))<1e-9,1);
    S.stored_switchTime_s = stored.switchTime_s(k);
    S.stored_abs_vz_mps = stored.vz_mps(k);
    S.stored_hSpeed_mps = stored.hSpeed_mps(k);
    S.stored_miss_m = stored.miss_m(k);
    S.stored_peakPitch_deg = stored.peakPitch_deg(k);
    S.stored_peakRoll_deg = stored.peakRoll_deg(k);
    S.stored_mission = stored.missionSuccess(k);
    S.stored_altOK = stored.altModeledOK(k);
    S.d_switchTime_s = S.switchTime_s-stored.switchTime_s(k);
    S.d_abs_vz_mps = abs(S.vz_mps)-stored.vz_mps(k);
    S.d_hSpeed_mps = S.hSpeed_mps-stored.hSpeed_mps(k);
    S.d_miss_m = S.miss_m-stored.miss_m(k);
    S.d_peakPitch_deg = S.peakPitch_deg-stored.peakPitch_deg(k);
    S.d_peakRoll_deg = S.peakRoll_deg-stored.peakRoll_deg(k);
    S.mission_matches_stored = double(S.missionSuccess==stored.missionSuccess(k));
    S.alt_matches_stored = double(S.altModeledOK==stored.altModeledOK(k));
    rows{i} = S;
end

T = struct2table([rows{:}]);
writetable(T,fullfile(outDir,'CAT_V34_C14_SWEEP_CHECKABLE.csv'));
copyfile(fullfile(outDir,'CAT_V34_C14_SWEEP_CHECKABLE.csv'), ...
    fullfile(review,'CAT_V34_C14_SWEEP_CHECKABLE.csv'));
copyfile(fullfile(outDir,'CAT_V34_C14_STOPPING.txt'), ...
    fullfile(review,'CAT_V34_C14_STOPPING.txt'));

fprintf('Max |d switch time| %.3e s\n',max(abs(T.d_switchTime_s)));
fprintf('Max |d vz| %.3e  |d miss| %.3e  |d peak roll| %.3e\n', ...
    max(abs(T.d_abs_vz_mps)),max(abs(T.d_miss_m)),max(abs(T.d_peakRoll_deg)));
fprintf('Recomputed alternate fails: %d of %d\n',sum(~T.altModeledOK),height(T));
fprintf('Recomputed original-mission passes: %d of %d\n',sum(T.missionSuccess),height(T));
fprintf('Stopping distance %.16g m, margin %.16g m, legacy sum %.16g m\n', ...
    bound.stopping_m,bound.margin_m,bound.legacySum_m);

% Saved EARLY label correction from the archived trajectory, not a rerun.
early = load(fullfile(root,'Results','V33_Experimental','Case14','CAT_C14-EARLY.mat'));
Se = scoreRun(early.R,early.P);
fid = fopen(fullfile(outDir,'CAT_V34_C14_EARLY_SWITCH.txt'),'w');
fprintf(fid,'source=archived CAT_C14-EARLY.mat; trajectory not rewritten\n');
fprintf(fid,'switchTime_s=%.16g\n',early.R.case14.switchTime);
fprintf(fid,'stored_switchAltitude_field_is_nan=%d\n', ...
    double(~isfinite(early.R.case14.switchAltitude)));
fprintf(fid,'switchAltitude_m=%.16g\n',early.R.case14.disturbAltitude);
fprintf(fid,'disturbTime_s=%.16g\n',early.R.case14.disturbTime);
fprintf(fid,'missionSuccess=%d\n',Se.missionSuccess);
fprintf(fid,'altModeledOK=%d\n',Se.altModeledOK);
fprintf(fid,'contactPitch_deg=%.16g\n',Se.contactPitch_deg);
fprintf(fid,'contactRoll_deg=%.16g\n',Se.contactRoll_deg);
fprintf(fid,'fuelRemaining_kg=%.16g\n',Se.fuelRemaining_kg);
fclose(fid);
copyfile(fullfile(outDir,'CAT_V34_C14_EARLY_SWITCH.txt'), ...
    fullfile(review,'CAT_V34_C14_EARLY_SWITCH.txt'));
fprintf('EARLY switch t=%.16g s at %.16g m\n', ...
    early.R.case14.switchTime,early.R.case14.disturbAltitude);
end

function P = baselineP()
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

function S = scoreRun(R,P)
S.switchTime_s = R.case14.switchTime;
S.vz_mps = R.velocity(end);
S.abs_vz_mps = abs(S.vz_mps);
S.hSpeed_mps = hypot(R.vx(end),R.vy(end));
S.miss_m = hypot(R.x(end),R.y(end));
S.contactPitch_deg = R.theta(end)*180/pi;
S.contactRoll_deg = R.phi(end)*180/pi;
S.peakPitch_deg = max(abs(R.theta))*180/pi;
S.peakRoll_deg = max(abs(R.phi))*180/pi;
S.fuelRemaining_kg = R.mass(end)-P.vehicle.dryMass;
S.fuelUsed_kg = R.mass(1)-R.mass(end);
S.reserve_kg = P.requirements.minPropellant;
S.touchdown = double(R.touchdown);
S.verticalOK = double(R.touchdown && S.abs_vz_mps<=P.requirements.maxTouchdownSpeed);
S.reserveOK = double(S.fuelRemaining_kg>=S.reserve_kg);
S.missOK = double(S.miss_m<=P.rigid.maxMiss);
S.peakPitchOK = double(S.peakPitch_deg<=8);
S.peakRollOK = double(S.peakRoll_deg<=8);
S.missionSuccess = double(S.verticalOK && S.reserveOK && S.missOK && ...
    S.peakPitchOK && S.peakRollOK);
S.contactAttOK = double(abs(S.contactPitch_deg)<=15 && abs(S.contactRoll_deg)<=15);
S.altModeledOK = double(S.verticalOK && S.reserveOK && S.contactAttOK);
end

function b = stoppingDistance(P,xf)
b.mass_kg = xf(13);
b.vz_mps = xf(6);
b.h_m = xf(3);
b.thrust_N = P.engine.maxThrust;
b.g_mps2 = P.env.gMoon;
b.vTarget_mps = -P.requirements.maxTouchdownSpeed;
b.aNet_mps2 = b.thrust_N/b.mass_kg-b.g_mps2;
b.stopping_m = (b.vz_mps^2-b.vTarget_mps^2)/(2*b.aNet_mps2);
b.margin_m = b.h_m-b.stopping_m;
b.gateAltitude_m = b.margin_m;
b.legacySum_m = b.h_m+b.stopping_m;
end
