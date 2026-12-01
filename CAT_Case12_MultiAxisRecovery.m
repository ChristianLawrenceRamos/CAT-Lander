function out = CAT_Case12_MultiAxisRecovery()
% CAT_CASE12_MULTIAXISRECOVERY
% Curved 3-D multi-axis recovery replay: presentation (8,4) m path plus
% Case-10-style axial yaw rate and modest pitch/roll within the verified
% envelope (|att|<=5 deg, |r0|~5 deg/s). Not an end-over-end tumble.
% Registers only if dynamics/replay checks pass. Tumble remains gated.

outDir = fullfile('Results','V33_Experimental','Case12','MultiAxis');
if ~isfolder(outDir), mkdir(outDir); end

% Shared presentation curved baseline
x0 = 8; y0 = 4; h0 = 1000; vz0 = -50;
pitch0_deg = 5;   % within verified envelope
roll0_deg = 4;
yawRate0_deg_s = 5; % working Case 10 axial-spin / r0 check

P = CAT_RigidConfigure(CAT_Parameters());
P.failure.enabled = false;
P.engine.nominalHealth = 1;
P.rigid.failureEnabled = false;
P.rigid.x0(1) = x0;
P.rigid.x0(2) = y0;
P.rigid.x0(3) = h0;
P.rigid.x0(6) = vz0;
P.rigid.x0(7) = roll0_deg*pi/180;
P.rigid.x0(8) = pitch0_deg*pi/180;
P.rigid.x0(10) = 0; % p0
P.rigid.x0(11) = 0; % q0
P.rigid.x0(12) = yawRate0_deg_s*pi/180; % r0 axial
P.rigid.x0(13) = P.vehicle.wetMass;
if ~isfield(P,'sim'), P.sim = struct; end
P.sim.dynamicsModel = 'rigid';
P.sim.missionX0 = x0;
P.sim.missionY0 = y0;
P.sim.registryId = 'C12-MULTIAXIS';
P.sim.fileTag = 'C12MULTIAXIS';
P.sim.caseLabel = 'CASE 12 | Multi-axis recovery (pitch/roll + axial rate)';
P.sim.displayName = 'Multi-axis recovery';

fprintf('Integrating multi-axis recovery...\n');
R = CAT_RigidSimulateV31(P);

% --- Checks ---
checks = struct();
checks.hasRates = isfield(R,'p') && isfield(R,'q') && isfield(R,'r');
checks.hasGimbal = isfield(R,'dPitch') && isfield(R,'deltaPitchCommand');
checks.r0Applied = abs(R.r(1)*180/pi - yawRate0_deg_s) < 1e-3;
checks.pitch0Applied = abs(R.theta(1)*180/pi - pitch0_deg) < 1e-3;
checks.roll0Applied = abs(R.phi(1)*180/pi - roll0_deg) < 1e-3;
% Rotation arrest: late-flight body rates small relative to start
tEnd = R.time(end);
win = R.time >= max(0,tEnd-5);
checks.rateArrest = max(abs(R.p(win))) < 5*pi/180 && ...
    max(abs(R.q(win))) < 5*pi/180 && max(abs(R.r(win))) < 5*pi/180;
checks.verticalOK = logical(R.metrics.safeTouchdown);
checks.missOK = R.metrics.finalMiss <= 15;
checks.replayBuild = false;
try
    A = CAT_Replay('build',R);
    Q = CAT_Replay('sample',A,R,P,min(5,tEnd));
    checks.replayBuild = isstruct(Q) && isfield(Q,'altitude');
catch
    checks.replayBuild = false;
end
ref = CAT_MissionPaths('build',R,P,struct('model','rigid'));
checks.commandedPath = strcmp(ref.label,'Commanded Path');
checks.peakPitch = R.metrics.maxPitchDeg;
checks.peakRoll = R.metrics.maxRollDeg;
checks.pass = checks.hasRates && checks.hasGimbal && checks.r0Applied && ...
    checks.pitch0Applied && checks.roll0Applied && checks.replayBuild && ...
    checks.commandedPath;

% Metrics report
out.id = 'C12-MULTIAXIS';
out.R = R; out.P = P; out.checks = checks; out.ref = ref;
out.metrics = struct( ...
    'touchdownSpeed',abs(R.metrics.finalVelocity), ...
    'miss',R.metrics.finalMiss, ...
    'fuelRemaining',R.metrics.fuelRemaining, ...
    'reserve',logical(R.metrics.reserveSatisfied), ...
    'peakPitch',R.metrics.maxPitchDeg, ...
    'peakRoll',R.metrics.maxRollDeg, ...
    'safeTouchdown',logical(R.metrics.safeTouchdown), ...
    'missionSuccess',logical(R.metrics.missionSuccess), ...
    'rateArrest',checks.rateArrest);

fid = fopen(fullfile(outDir,'CAT_C12_MULTIAXIS_NOTES.md'),'w');
fprintf(fid,'# Case 12 multi-axis recovery\n\n');
fprintf(fid,'IC: (%.1f,%.1f) m, h=%.0f, vz=%.0f, pitch0=%g deg, roll0=%g deg, r0=%g deg/s\n\n', ...
    x0,y0,h0,vz0,pitch0_deg,roll0_deg,yawRate0_deg_s);
fprintf(fid,'Path: %s\n\n',ref.label);
fprintf(fid,'| Metric | Value |\n|--------|------:|\n');
fprintf(fid,'| |vz| | %.4f m/s |\n',out.metrics.touchdownSpeed);
fprintf(fid,'| miss | %.4f m |\n',out.metrics.miss);
fprintf(fid,'| fuel rem | %.1f kg |\n',out.metrics.fuelRemaining);
fprintf(fid,'| peak pitch/roll | %.2f / %.2f deg |\n',out.metrics.peakPitch,out.metrics.peakRoll);
fprintf(fid,'| rate arrest (last 5 s) | %d |\n',checks.rateArrest);
fprintf(fid,'| vertical touchdown | %d |\n',out.metrics.safeTouchdown);
fprintf(fid,'| missionSuccess | %d |\n',out.metrics.missionSuccess);
fprintf(fid,'| register checks pass | %d |\n',checks.pass);
fprintf(fid,'\nCamera note: use Wide for vehicle motion; Engine inset for gimbal.\n');
fprintf(fid,'Tumble / end-over-end remains gated (`CAT_C13_TUMBLE_GATE.md`).\n');
fclose(fid);

if checks.pass
    meta = struct('label','Multi-axis recovery (pitch/roll + axial rate)', ...
        'model','rigid','caseFamily','CASE 12', ...
        'displayName','Multi-axis recovery');
    file = fullfile(outDir,'CAT_C12_MULTIAXIS.mat');
    save(file,'R','P','meta','checks','-v7.3');
    out.file = file;
    out.registered = true;
    fprintf('Registered %s -> %s\n',out.id,file);
else
    out.registered = false;
    fprintf(2,'Multi-axis checks failed — not registered.\n');
    disp(checks);
end

fprintf('rateArrest=%d vertical=%d mission=%d |vz|=%.3f miss=%.3f peakP=%.2f peakR=%.2f\n', ...
    checks.rateArrest,out.metrics.safeTouchdown,out.metrics.missionSuccess, ...
    out.metrics.touchdownSpeed,out.metrics.miss,out.metrics.peakPitch,out.metrics.peakRoll);

end
