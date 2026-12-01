function report = CAT_Case13_TumbleVerify()
% CAT_CASE13_TUMBLEVERIFY
% Gate for end-over-end tumble / large-angle Case 13 runs.
% Does NOT register a playable menu entry unless verification passes.
% Leaves the archived rigid solver intact.

outDir = fullfile('Results','V33_Experimental','Case13');
if ~isfolder(outDir), mkdir(outDir); end

report.ok = false;
report.blocker = strings(0,1);
report.notes = strings(0,1);

% --- 1) Euler pitch-cosine floor near +/-90 deg ---
% CAT_RigidDynamicsV31 floors cos(theta) at 0.2 in eulerRates.
thetaDeg = 0:5:120;
cth = max(cosd(thetaDeg),0.2);
active = abs(cosd(thetaDeg)) < 0.2 - 1e-12;
report.notes(end+1) = sprintf( ...
    'Pitch-cosine floor 0.2 engages for |theta| >~ %.0f deg (%.0f samples in 0..120).', ...
    min(thetaDeg(active)),nnz(active));
if any(active)
    report.blocker(end+1) = "Euler pitch-cosine floor is active in the high-pitch region; 3-2-1 kinematics are not trusted for end-over-end tumble without a dedicated large-angle (e.g. quaternion) path.";
end

% --- 2) Actuator authority for axial roll ---
P = CAT_RigidConfigure(CAT_Parameters());
L = P.rigid.momentArm;
F = P.engine.maxThrust;
dMax = P.rigid.gimbalLimit;
% Approximate peak TVC moment about body y from max pitch gimbal.
MyApprox = L * F * sin(dMax);
Ix = P.rigid.Ixx;
% Axial roll is about body x; TVC pitch/roll gimbals produce My/Mx, not a pure Ix spin torque from thrust swirl.
report.notes(end+1) = sprintf( ...
    'Approx peak TVC |My|~%.0f N*m at full stop (L=%.2f m, F=%.0f N, dMax=%.1f deg). Ixx=%.0f.', ...
    MyApprox,L,F,dMax*180/pi,Ix);
report.blocker(end+1) = "True axial roll about the thrust axis is a separate preset; TVC stop authority is not claimed to arrest arbitrary axial roll without a dedicated moment check.";

% --- 3) Soft high-pitch probe (not a full tumble) ---
% Integrate a large initial pitch rate briefly and check for NaNs / floor engagement.
P.rigid.x0(8) = 70*pi/180;   % start near high pitch
P.rigid.x0(11) = 40*pi/180;  % large q
P.failure.enabled = false;
P.rigid.failureEnabled = false;
try
    R = CAT_RigidSimulateV31(P);
    peak = max(abs(R.theta))*180/pi;
    report.notes(end+1) = sprintf( ...
        'High-pitch probe completed: peak |theta|=%.1f deg, samples=%d, touchdown=%d.', ...
        peak,numel(R.time),R.touchdown);
    if peak > 85
        report.blocker(end+1) = "Probe trajectory entered the deep high-pitch region where the cosine floor / Euler singularity risk applies; tumble result not trusted for the playable menu.";
    end
catch ME
    report.blocker(end+1) = "High-pitch probe failed: " + string(ME.message);
end

report.ok = isempty(report.blocker);
fid = fopen(fullfile(outDir,'CAT_C13_TUMBLE_GATE.md'),'w');
fprintf(fid,'# Case 13 tumble gate\n\n');
fprintf(fid,'Playable tumble registered: %d\n\n',report.ok);
fprintf(fid,'## Notes\n');
for k = 1:numel(report.notes)
    fprintf(fid,'- %s\n',report.notes(k));
end
fprintf(fid,'\n## Blockers\n');
if isempty(report.blocker)
    fprintf(fid,'- none\n');
else
    for k = 1:numel(report.blocker)
        fprintf(fid,'- %s\n',report.blocker(k));
    end
end
fprintf(fid,'\nQueued later: axial roll preset, dedicated sideways/inverted, full shutdown, late upright recovery, combined divert faults.\n');
fclose(fid);

fprintf('Case 13 tumble gate ok=%d blockers=%d\n',report.ok,numel(report.blocker));
disp(report.blocker);

end
