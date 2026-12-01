function out = CAT_Case13_MatchedS9Jam()
% CAT_CASE13_MATCHEDS9JAM
% Presentation gimbal-jam replay matched to verified S9-L00.
% Same IC, pad, controller, engine health=1. Only adds a gimbal jam
% that holds the actual nozzle at the S9 scheduled-event altitude (400 m).
% Does not overwrite S9 archives or C13-REC/JAM. Tumble remains separate.

outDir = fullfile('Results','V33_Experimental','Case13');
if ~isfolder(outDir), mkdir(outDir); end

base = CAT_ScenarioRegistry('load','S9-L00');
R0 = base.R;
P0 = base.P;

% --- Rebuild P from the archived S9-L00 state (do not mutate archive). ---
P = CAT_RigidConfigure(CAT_Parameters());
P.rigid.x0 = P0.rigid.x0(:);
P.rigid.gimbalLimit = P0.rigid.gimbalLimit;
P.rigid.maxMiss = P0.rigid.maxMiss;
P.rigid.failureEnabled = true;          % same schedule flag as S9-L00
P.rigid.failureAltitude = P0.rigid.failureAltitude; % 400 m
P.rigid.healthAfter = 1.0;              % no thrust loss — match S9-L00
P.engine.nominalHealth = 1.0;
P.failure.enabled = false;
if isfield(P0,'engine')
    P.engine.maxThrust = P0.engine.maxThrust;
    P.engine.Isp = P0.engine.Isp;
end

jamAltitude = P0.rigid.failureAltitude; % reuse S9 event trigger altitude
assert(abs(jamAltitude-400) < 1e-9,'Expected S9 trigger altitude 400 m.');

fprintf('Generating matched S9 jam at altitude %.0f m...\n',jamAltitude);
R = CAT_CustomLab_JamRigid(P,jamAltitude);

% Stamp presentation identity
if ~isfield(P,'sim'), P.sim = struct; end
P.sim.registryId = 'C13-JAM-S9';
P.sim.fileTag = 'C13JAMS9';
P.sim.caseLabel = 'CASE 13 | SEVERE FAILURES | Gimbal jam (S9-matched)';
P.sim.missionX0 = P.rigid.x0(1);
P.sim.missionY0 = P.rigid.x0(2);
P.sim.dynamicsModel = 'rigid';
P.sim.matchedBaseline = 'S9-L00';
P.sim.jamTrigger = sprintf('S9 scheduled event altitude = %.0f m',jamAltitude);

% Ensure case13 jam metadata present for Replay event labeling
if ~isfield(R,'case13')
    R.case13 = struct();
end
R.case13.jamAltitude = jamAltitude;
R.case13.matchedBaseline = 'S9-L00';

% --- Pre-jam match vs S9-L00 ---
assert(isfinite(R.case13.jamTime),'Jam did not trigger.');
tJam = R.case13.jamTime;
pre = R.time <= tJam + 1e-6;
% Interpolate S9 onto jam timeline up to jam
fields = {'altitude','x','y','velocity','theta','phi','dPitch','dRoll'};
match = struct();
for k = 1:numel(fields)
    f = fields{k};
    vJam = R.(f)(pre);
    vRef = interp1(R0.time,R0.(f),R.time(pre),'linear','extrap');
    match.(f) = max(abs(vJam-vRef));
end
% Attitude/position should track closely before the hold engages.
posTol = 0.05;      % m
velTol = 0.05;      % m/s
attTol = 0.5*pi/180; % rad
gimTol = 0.5*pi/180;
assert(match.altitude < posTol && match.x < posTol && match.y < posTol, ...
    'Pre-jam position diverged from S9-L00.');
assert(match.velocity < velTol,'Pre-jam vertical velocity diverged from S9-L00.');
assert(match.theta < attTol && match.phi < attTol, ...
    'Pre-jam attitude diverged from S9-L00.');
assert(match.dPitch < gimTol && match.dRoll < gimTol, ...
    'Pre-jam gimbal diverged from S9-L00.');

% Jam hold verification
after = R.time >= tJam - 1e-9;
holdOk = max(abs(R.dPitch(after)-R.case13.jamPitch)) < 1e-6 && ...
    max(abs(R.dRoll(after)-R.case13.jamRoll)) < 1e-6;
cmdMoves = any(abs(R.deltaPitchCommand(after)-R.case13.jamPitch) > 1e-4) || ...
    any(abs(R.deltaRollCommand(after)-R.case13.jamRoll) > 1e-4);
assert(holdOk,'Actual gimbal did not hold after jam.');
assert(cmdMoves,'Commanded gimbal never departed held angle (weak jam demo).');

file = fullfile(outDir,'CAT_C13-JAM-S9.mat');
save(file,'R','P','match','-v7.3');

% Short notes (additive; does not rewrite C13 pair notes body beyond append)
notes = fullfile(outDir,'CAT_C13_JAM_S9_NOTES.md');
fid = fopen(notes,'w');
fprintf(fid,'# C13-JAM-S9 — presentation gimbal jam matched to S9-L00\n\n');
fprintf(fid,'Trigger: S9 scheduled event altitude **%.0f m** (event ID 3 on S9-L00 at t≈%.3f s).\n', ...
    jamAltitude,R0.eventTime(find(R0.eventID==3,1,'first')));
fprintf(fid,'Jam time: **%.4f s** | held dPitch=%.4f deg | held dRoll=%.4f deg\n\n', ...
    tJam,R.case13.jamPitch*180/pi,R.case13.jamRoll*180/pi);
fprintf(fid,'Pre-jam max |Δ| vs S9-L00: alt=%.4e m, x=%.4e m, y=%.4e m, vz=%.4e, θ=%.4e deg, gimbal=%.4e deg\n\n', ...
    match.altitude,match.x,match.y,match.velocity,match.theta*180/pi, ...
    max(match.dPitch,match.dRoll)*180/pi);
fprintf(fid,'## Outcome (as simulated)\n');
fprintf(fid,'- touchdown |vz| = %.4f m/s\n',abs(R.metrics.finalVelocity));
fprintf(fid,'- miss = %.4f m\n',R.metrics.finalMiss);
fprintf(fid,'- fuel remaining = %.2f kg | reserveSatisfied = %d\n', ...
    R.metrics.fuelRemaining,R.metrics.reserveSatisfied);
fprintf(fid,'- peak pitch = %.2f deg | peak roll = %.2f deg\n', ...
    R.metrics.maxPitchDeg,R.metrics.maxRollDeg);
fprintf(fid,'- safeTouchdown = %d | missionSuccess = %d\n', ...
    R.metrics.safeTouchdown,R.metrics.missionSuccess);
fprintf(fid,'\nEnd-of-run commanded gimbal: pitch %.3f deg / roll %.3f deg\n', ...
    R.deltaPitchCommand(end)*180/pi,R.deltaRollCommand(end)*180/pi);
fclose(fid);

out.file = file;
out.R = R;
out.P = P;
out.match = match;
out.id = 'C13-JAM-S9';

fprintf('\nC13-JAM-S9 saved: %s\n',file);
fprintf('jamTime=%.4f s  heldPitch=%+.4f deg  heldRoll=%+.4f deg\n', ...
    tJam,R.case13.jamPitch*180/pi,R.case13.jamRoll*180/pi);
fprintf('end cmd pitch/roll = %+.3f / %+.3f deg\n', ...
    R.deltaPitchCommand(end)*180/pi,R.deltaRollCommand(end)*180/pi);
fprintf('|vz|=%.4f  miss=%.4f  fuelRem=%.1f  peakPitch=%.2f  peakRoll=%.2f\n', ...
    abs(R.metrics.finalVelocity),R.metrics.finalMiss,R.metrics.fuelRemaining, ...
    R.metrics.maxPitchDeg,R.metrics.maxRollDeg);
fprintf('safeTD=%d reserve=%d mission=%d\n', ...
    R.metrics.safeTouchdown,R.metrics.reserveSatisfied,R.metrics.missionSuccess);

end
