function CAT_Case13_Pair()
% CAT_CASE13_PAIR
% First Case 13 matched 3-D pair:
%   recoverable initial pitch disturbance
%   vs same IC with gimbal jam during recovery
% Isolated under Results\V33_Experimental\Case13.
% Does not overwrite Cases 1-9 archives.

outDir = fullfile('Results','V33_Experimental','Case13');
if ~isfolder(outDir), mkdir(outDir); end

% Disturbance inside the verified planar/rigid envelope (~10 deg).
pitch0 = 10*pi/180;
offsetX = 20;
offsetY = 10;
jamAltitude = 400;

fprintf('Case 13 recovery baseline...\n');
[Rrec,Prec] = runRigid(pitch0,offsetX,offsetY,false,jamAltitude);
R = Rrec;
P = Prec;
if ~isfield(P,'sim'), P.sim = struct; end
P.sim.registryId = 'C13-REC';
P.sim.fileTag = 'C13REC';
P.sim.caseLabel = 'CASE 13 | SEVERE FAILURES | Recovery baseline';
save(fullfile(outDir,'CAT_C13-REC.mat'),'R','P','-v7.3');

fprintf('Case 13 gimbal jam during recovery...\n');
[Rjam,Pjam] = runRigid(pitch0,offsetX,offsetY,true,jamAltitude);
R = Rjam;
P = Pjam;
if ~isfield(P,'sim'), P.sim = struct; end
P.sim.registryId = 'C13-JAM';
P.sim.fileTag = 'C13JAM';
P.sim.caseLabel = 'CASE 13 | SEVERE FAILURES | Gimbal jam during recovery';
save(fullfile(outDir,'CAT_C13-JAM.mat'),'R','P','-v7.3');

% Jam hold verification
jamOk = verifyJam(Rjam);
writeCompare(outDir,Rrec,Rjam,jamOk,pitch0,jamAltitude);
writeNotes(outDir,Rrec,Rjam,jamOk,pitch0,offsetX,offsetY,jamAltitude);

fprintf('\nCASE 13 PAIR COMPLETE\n');
fprintf('REC mission=%d  peakPitch=%.2f  miss=%.3f  vz=%+.3f\n', ...
    Rrec.metrics.missionSuccess,Rrec.metrics.maxPitchDeg, ...
    Rrec.metrics.finalMiss,Rrec.metrics.finalVelocity);
fprintf('JAM mission=%d  peakPitch=%.2f  miss=%.3f  vz=%+.3f  jamHold=%d\n', ...
    Rjam.metrics.missionSuccess,Rjam.metrics.maxPitchDeg, ...
    Rjam.metrics.finalMiss,Rjam.metrics.finalVelocity,jamOk);

end

function [R,P] = runRigid(pitch0,x0,y0,jam,jamAltitude)

P = CAT_RigidConfigure(CAT_Parameters());
P.failure.enabled = false;
P.rigid.x0(1) = x0;
P.rigid.x0(2) = y0;
P.rigid.x0(8) = pitch0; % initial pitch disturbance
P.rigid.failureEnabled = false;
P.case13.jam = jam;
P.case13.jamAltitude = jamAltitude;

if ~jam
    R = CAT_RigidSimulateV31(P);
    R.case13.jamTime = nan;
    R.case13.jamRoll = nan;
    R.case13.jamPitch = nan;
    R.case13.jamAltitude = jamAltitude;
    return
end

R = simulateWithJam(P,jamAltitude);

end

function R = simulateWithJam(P,jamAltitude)
% Two-segment rigid integration. After the altitude trigger,
% freeze actual gimbal angles while guidance may still command.

x0 = P.rigid.x0(:);
health = P.engine.nominalHealth;
detect = true;
options = odeset('RelTol',1e-7,'AbsTol',1e-8, ...
    'MaxStep',P.sim.dt, ...
    'Events',@(t,x) jamEvents(t,x,P,detect,jamAltitude));

[t,X,te,Xe,ie] = ode45( ...
    @(t,x) CAT_RigidDynamicsV31(t,x,P,health), ...
    [0 P.sim.maxTime],x0,options);

jamTime = nan; jamRoll = nan; jamPitch = nan;
hit = find(ie == 3,1,'first');
if ~isempty(hit) && ~any(ie == 1) && ~any(ie == 2)
    jamTime = te(hit);
    xf = Xe(hit,:)';
    jamRoll = xf(14);
    jamPitch = xf(15);
    P2 = P;
    P2.case13.holdGimbal = true;
    P2.case13.heldRoll = jamRoll;
    P2.case13.heldPitch = jamPitch;
    options2 = odeset('RelTol',1e-7,'AbsTol',1e-8, ...
        'MaxStep',P.sim.dt, ...
        'Events',@(t,x) jamEvents(t,x,P2,false,jamAltitude));
    [t2,X2,te2,Xe2,ie2] = ode45( ...
        @(t,x) jammedDynamics(t,x,P2,health), ...
        [jamTime P.sim.maxTime],xf,options2);
    t = [t; t2(2:end)];
    X = [X; X2(2:end,:)];
    te = [te; te2];
    ie = [ie; ie2];
end

R = packRigid(t,X,te,ie,P,health,jamTime,jamRoll,jamPitch);
R.case13.jamTime = jamTime;
R.case13.jamRoll = jamRoll;
R.case13.jamPitch = jamPitch;
R.case13.jamAltitude = jamAltitude;

end

function [dx,info] = jammedDynamics(t,x,P,health)
% Hold actual gimbal; still evaluate guidance for command logs.

x = x(:);
x(14) = P.case13.heldRoll;
x(15) = P.case13.heldPitch;
[dx,info] = CAT_RigidDynamicsV31(t,x,P,health);
dx(14) = 0;
dx(15) = 0;
info.deltaRollCommand = info.deltaRollCommand;
info.deltaPitchCommand = info.deltaPitchCommand;
info.heldGimbal = true;

end

function [value,isterminal,direction] = jamEvents(~,x,P,detect,jamAltitude)

value = [
    x(3)-P.env.surfaceAltitude
    x(13)-P.vehicle.dryMass
];
isterminal = [1;1];
direction = [-1;-1];
if detect
    value(3,1) = x(3)-jamAltitude;
    isterminal(3,1) = 1;
    direction(3,1) = -1;
end

end

function R = packRigid(t,X,te,ie,P,health,jamTime,jamRoll,jamPitch)

if nargin < 7, jamTime = nan; end
if nargin < 8, jamRoll = nan; end
if nargin < 9, jamPitch = nan; end

N = numel(t);
thrust = zeros(N,1); throttle = zeros(N,1); massFlow = zeros(N,1);
saturated = false(N,1);
dRollCmd = zeros(N,1); dPitchCmd = zeros(N,1);
dRollRaw = zeros(N,1); dPitchRaw = zeros(N,1);
dRollRate = zeros(N,1); dPitchRate = zeros(N,1);
rateSat = false(N,2); moment = zeros(N,3); forceBody = zeros(N,3);
healthHistory = health*ones(N,1);

for k = 1:N
    xk = X(k,:)';
    if isfinite(jamTime) && t(k) >= jamTime - 1e-9
        xk(14) = jamRoll;
        xk(15) = jamPitch;
    end
    [~,info] = CAT_RigidDynamicsV31(t(k),xk,P,health);
    thrust(k) = info.thrust;
    throttle(k) = info.throttle;
    massFlow(k) = info.massFlow;
    saturated(k) = info.saturated;
    dRollCmd(k) = info.deltaRollCommand;
    dPitchCmd(k) = info.deltaPitchCommand;
    dRollRaw(k) = info.deltaRollRaw;
    dPitchRaw(k) = info.deltaPitchRaw;
    dRollRate(k) = info.gimbalRate(1);
    dPitchRate(k) = info.gimbalRate(2);
    rateSat(k,:) = info.gimbalRateSaturated.';
    moment(k,:) = info.moment.';
    forceBody(k,:) = info.forceBody.';
end

R.time = t;
R.state = X;
R.x = X(:,1); R.y = X(:,2); R.altitude = X(:,3);
R.vx = X(:,4); R.vy = X(:,5); R.velocity = X(:,6);
R.phi = X(:,7); R.theta = X(:,8); R.psi = X(:,9);
R.p = X(:,10); R.q = X(:,11); R.r = X(:,12);
R.mass = X(:,13);
R.dRoll = X(:,14); R.dPitch = X(:,15);
if isfinite(jamTime)
    freeze = t >= jamTime - 1e-9;
    R.dRoll(freeze) = jamRoll;
    R.dPitch(freeze) = jamPitch;
end
R.fuel = max(R.mass-P.vehicle.dryMass,0);
R.thrust = thrust; R.throttle = throttle; R.massFlow = massFlow;
R.saturated = saturated;
R.deltaRollCommand = dRollCmd; R.deltaPitchCommand = dPitchCmd;
R.deltaRollRaw = dRollRaw; R.deltaPitchRaw = dPitchRaw;
R.dRollRate = dRollRate; R.dPitchRate = dPitchRate;
R.gimbalRateSaturated = rateSat;
R.moment = moment; R.forceBody = forceBody;
R.engineHealth = healthHistory;
R.eventTime = te; R.eventID = ie;
R.touchdown = ~isempty(ie) && any(ie == 1);
R.fuelDepleted = ~isempty(ie) && any(ie == 2);
R.failure.occurred = false; R.failure.time = nan;

horizontal = hypot(R.vx(end),R.vy(end));
R.metrics.flightTime = t(end);
R.metrics.finalVelocity = R.velocity(end);
R.metrics.finalHorizontalSpeed = horizontal;
R.metrics.finalX = R.x(end); R.metrics.finalY = R.y(end);
R.metrics.finalMiss = hypot(R.x(end),R.y(end));
R.metrics.finalPitchDeg = R.theta(end)*180/pi;
R.metrics.finalRollDeg = R.phi(end)*180/pi;
R.metrics.finalYawDeg = R.psi(end)*180/pi;
R.metrics.maxPitchDeg = max(abs(R.theta))*180/pi;
R.metrics.maxRollDeg = max(abs(R.phi))*180/pi;
R.metrics.finalPitchRate = R.q(end);
R.metrics.finalRollRate = R.p(end);
R.metrics.finalYawRate = R.r(end);
R.metrics.fuelUsed = x0mass(P)-R.mass(end);
R.metrics.fuelRemaining = R.fuel(end);
R.metrics.saturationTime = trapz(t,double(saturated));
R.metrics.safeTouchdown = R.touchdown && ...
    abs(R.velocity(end)) <= P.requirements.maxTouchdownSpeed;
R.metrics.reserveSatisfied = R.fuel(end) >= P.requirements.minPropellant;
R.metrics.insideCorridor = ...
    R.metrics.finalMiss <= P.rigid.maxMiss && ...
    R.metrics.maxPitchDeg <= 8 && R.metrics.maxRollDeg <= 8;
R.metrics.missionSuccess = R.metrics.safeTouchdown && ...
    R.metrics.reserveSatisfied && R.metrics.insideCorridor;

end

function m0 = x0mass(P)
m0 = P.rigid.x0(13);
end

function ok = verifyJam(R)

ok = false;
if ~isfield(R,'case13') || ~isfinite(R.case13.jamTime)
    return
end
after = R.time >= R.case13.jamTime - 1e-9;
if ~any(after), return; end
dRoll = R.dRoll(after); dPitch = R.dPitch(after);
holdOk = max(abs(dRoll-R.case13.jamRoll)) < 1e-6 && ...
    max(abs(dPitch-R.case13.jamPitch)) < 1e-6;
% Guidance may continue to command a different angle than the held nozzle.
cmdDiffers = any(abs(R.deltaPitchCommand(after)-R.case13.jamPitch) > 1e-4) || ...
    any(abs(R.deltaRollCommand(after)-R.case13.jamRoll) > 1e-4);
ok = holdOk && cmdDiffers;

end

function writeCompare(outDir,Rrec,Rjam,jamOk,pitch0,jamAltitude)

fig = figure('Visible','off','Color',[0.05 0.07 0.1],'Position',[40 40 1400 900]);
tl = tiledlayout(fig,2,2,'Padding','compact','TileSpacing','compact');

ax = nexttile(tl);
plot(ax,Rrec.time,Rrec.theta*180/pi,'Color',[0.3 0.9 0.55],'LineWidth',1.2); hold(ax,'on');
plot(ax,Rjam.time,Rjam.theta*180/pi,'Color',[1 0.45 0.35],'LineWidth',1.2);
if isfinite(Rjam.case13.jamTime)
    xline(ax,Rjam.case13.jamTime,'--','Color',[0.95 0.8 0.25],'Label','jam');
end
grid(ax,'on'); title(ax,'Pitch [deg]','Color','w');
xlabel(ax,'t [s]'); ylabel(ax,'deg');
legend(ax,{'Recovery','Jam'},'TextColor','w','Color',[0.1 0.12 0.15]);
style(ax);

ax = nexttile(tl);
plot(ax,Rrec.time,Rrec.dPitch*180/pi,'Color',[0.3 0.9 0.55],'LineWidth',1.2); hold(ax,'on');
plot(ax,Rjam.time,Rjam.dPitch*180/pi,'Color',[1 0.45 0.35],'LineWidth',1.2);
plot(ax,Rjam.time,Rjam.deltaPitchCommand*180/pi,':','Color',[0.95 0.8 0.25],'LineWidth',1.0);
if isfinite(Rjam.case13.jamTime)
    xline(ax,Rjam.case13.jamTime,'--','Color',[0.95 0.8 0.25]);
end
grid(ax,'on'); title(ax,'Actual vs commanded pitch gimbal [deg]','Color','w');
legend(ax,{'REC actual','JAM actual','JAM command'},'TextColor','w', ...
    'Color',[0.1 0.12 0.15],'Location','best');
style(ax);

ax = nexttile(tl);
plot(ax,Rrec.time,Rrec.q*180/pi,'Color',[0.3 0.9 0.55],'LineWidth',1.2); hold(ax,'on');
plot(ax,Rjam.time,Rjam.q*180/pi,'Color',[1 0.45 0.35],'LineWidth',1.2);
grid(ax,'on'); title(ax,'Pitch rate q [deg/s]','Color','w'); style(ax);

ax = nexttile(tl);
plot(ax,Rrec.time,Rrec.thrust/1000,'Color',[0.3 0.9 0.55],'LineWidth',1.2); hold(ax,'on');
plot(ax,Rjam.time,Rjam.thrust/1000,'Color',[1 0.45 0.35],'LineWidth',1.2);
if isfield(Rjam,'forceBody')
    plot(ax,Rjam.time,Rjam.forceBody(:,3)/1000,':','Color',[0.95 0.8 0.25],'LineWidth',1.0);
end
grid(ax,'on'); title(ax,'Thrust / body-Fz [kN]','Color','w'); style(ax);
if isfield(Rjam,'forceBody')
    legend(ax,{'REC thrust','JAM thrust','JAM body Fz'},'TextColor','w', ...
        'Color',[0.1 0.12 0.15],'Location','best');
end

% Second page: rates, saturation, pitch moment
fig2 = figure('Visible','off','Color',[0.05 0.07 0.1],'Position',[40 40 1400 700]);
tl2 = tiledlayout(fig2,1,3,'Padding','compact','TileSpacing','compact');
ax = nexttile(tl2);
plot(ax,Rrec.time,Rrec.q*180/pi,'Color',[0.3 0.9 0.55],'LineWidth',1.2); hold(ax,'on');
plot(ax,Rjam.time,Rjam.q*180/pi,'Color',[1 0.45 0.35],'LineWidth',1.2);
if isfinite(Rjam.case13.jamTime), xline(ax,Rjam.case13.jamTime,'--','Color',[0.95 0.8 0.25]); end
grid(ax,'on'); title(ax,'Pitch rate q [deg/s]','Color','w'); style(ax);
ax = nexttile(tl2);
plot(ax,Rrec.time,double(Rrec.saturated),'Color',[0.3 0.9 0.55],'LineWidth',1.2); hold(ax,'on');
plot(ax,Rjam.time,double(Rjam.saturated),'Color',[1 0.45 0.35],'LineWidth',1.2);
grid(ax,'on'); title(ax,'Throttle saturation','Color','w'); style(ax); ylim(ax,[-0.05 1.05]);
ax = nexttile(tl2);
if isfield(Rrec,'moment')
    plot(ax,Rrec.time,Rrec.moment(:,2),'Color',[0.3 0.9 0.55],'LineWidth',1.2); hold(ax,'on');
    plot(ax,Rjam.time,Rjam.moment(:,2),'Color',[1 0.45 0.35],'LineWidth',1.2);
    if isfinite(Rjam.case13.jamTime), xline(ax,Rjam.case13.jamTime,'--','Color',[0.95 0.8 0.25]); end
    grid(ax,'on'); title(ax,'Pitch moment My [N·m]','Color','w'); style(ax);
end
title(tl2,'Case 13 | rates, saturation, pitch moment','Color','w','FontWeight','bold');
exportgraphics(fig,fullfile(outDir,'CAT_C13_Compare.png'),'Resolution',180);
exportgraphics(fig2,fullfile(outDir,'CAT_C13_Compare_Moments.png'),'Resolution',180);
close(fig); close(fig2);

end

function style(ax)
ax.Color = [0.07 0.09 0.12];
ax.XColor = [0.85 0.9 0.95];
ax.YColor = [0.85 0.9 0.95];
ax.GridColor = [0.3 0.35 0.4];
end

function writeNotes(outDir,Rrec,Rjam,jamOk,pitch0,x0,y0,jamAltitude)

fid = fopen(fullfile(outDir,'CAT_C13_NOTES.md'),'w');
fprintf(fid,'# Case 13 — first matched pair\n\n');
fprintf(fid,'Initial pitch %.1f deg, offset (%.1f, %.1f) m, jam altitude %.0f m.\n\n', ...
    pitch0*180/pi,x0,y0,jamAltitude);
fprintf(fid,'## Recovery baseline (C13-REC)\n');
fprintf(fid,'- missionSuccess=%d safeTouchdown=%d miss=%.3f m peakPitch=%.2f deg vz=%+.3f\n\n', ...
    Rrec.metrics.missionSuccess,Rrec.metrics.safeTouchdown, ...
    Rrec.metrics.finalMiss,Rrec.metrics.maxPitchDeg,Rrec.metrics.finalVelocity);
fprintf(fid,'## Gimbal jam (C13-JAM)\n');
fprintf(fid,'- jamHoldVerified=%d jamTime=%.3f s heldPitch=%.3f deg heldRoll=%.3f deg\n', ...
    jamOk,Rjam.case13.jamTime,Rjam.case13.jamPitch*180/pi,Rjam.case13.jamRoll*180/pi);
fprintf(fid,'- missionSuccess=%d safeTouchdown=%d miss=%.3f m peakPitch=%.2f deg vz=%+.3f\n\n', ...
    Rjam.metrics.missionSuccess,Rjam.metrics.safeTouchdown, ...
    Rjam.metrics.finalMiss,Rjam.metrics.maxPitchDeg,Rjam.metrics.finalVelocity);
fprintf(fid,'## Limits before extreme attitudes\n');
fprintf(fid,'- Rigid guidance uses 3-2-1 Euler with pitch in atan2 lateral laws.\n');
fprintf(fid,'- Near +/-90 deg pitch the cosine floor and Euler singularity risk require a dedicated validation path before axial rolls, inverted, or end-over-end runs.\n');
fprintf(fid,'- TVC moment arm and +/-8 deg stop limit authority; do not claim arrest of arbitrary axial roll without checking actuator authority.\n');
fclose(fid);

end
