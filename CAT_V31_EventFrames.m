% CAT_V31_EVENTFRAMES
% Closed figures of stored or re-simulated flights.
% Does not open the interactive animation loop.
% The three planar cases are re-integrated from the
% same perturbation definition used in the supplement.

clear;
clc;

outDir = fullfile('Results','V31_Frames');
if ~isfolder(outDir)
    mkdir(outDir);
end
trajDir = fullfile('Results','Planar_Supplement','Trajectories');
if ~isfolder(trajDir)
    mkdir(trajDir);
end

P0 = CAT_PlanarConfigure(CAT_Parameters());
P0.failure.enabled = false;
rows = {};

Rh = CAT_PlanarRunV31(P0,makePerturb(10,false,NaN,1));
Rr = CAT_PlanarRunV31(P0,makePerturb(10,false,3,1));
Rl = CAT_PlanarRunV31(P0,makePerturb(10,true,NaN,1));
save(fullfile(trajDir,'CAT_S4-H.mat'),'Rh','P0','-v7.3');
save(fullfile(trajDir,'CAT_S4-R3.mat'),'Rr','P0','-v7.3');
save(fullfile(trajDir,'CAT_S4-L0.mat'),'Rl','P0','-v7.3');

peakH = max(abs(Rh.gimbal))*180/pi;
peakR = max(abs(Rr.gimbal))*180/pi;
peakL = max(abs(Rl.gimbal))*180/pi;
rows = add(rows,'S4-H peak gimbal','deg',peakH,6.75473497553181,0.02);
rows = add(rows,'S4-R3 peak gimbal','deg',peakR,3,0.02);
rows = add(rows,'S4-L0 peak gimbal','deg',peakL,0,1e-6);

kh = pickPeak(Rh.gimbal,Rh.time,Rh.perturbTime);
kr = pickPeak(Rr.gimbal,Rr.time,Rr.perturbTime);
kl = pickPeak(Rl.theta,Rl.time,Rl.perturbTime);
rows = add(rows,'S4-H frame gimbal demand','deg', ...
    abs(Rh.gimbal(kh))*180/pi,1,0);
rows = add(rows,'S4-R3 frame is on the stop','deg', ...
    abs(abs(Rr.gimbal(kr))*180/pi-3),0,0.05);
rows = add(rows,'S4-L0 frame gimbal stays zero','deg', ...
    abs(Rl.gimbal(kl))*180/pi,0,1e-6);
rows = add(rows,'S4-L0 frame still requests a gimbal','deg', ...
    abs(Rl.deltaRaw(kl))*180/pi,1,0);

drawCase(outDir,'CorrectiveTVC', ...
    'Corrective TVC, +10 deg pitch jump, +/-8 deg stop', ...
    planarSample(Rh,kh),7);
drawCase(outDir,'GimbalRestriction', ...
    'Restricted +/-3 deg stop under the same pitch jump', ...
    planarSample(Rr,kr),7);
drawCase(outDir,'LockedGimbal', ...
    'Locked gimbal. Pitch jump is a state change, not a torque.', ...
    planarSample(Rl,kl),7);

S8 = load(fullfile('Results','Rigid_Supplement','CAT_S8-R100.mat'));
[~,k8] = max(abs(S8.R.theta));
rows = add(rows,'S8-R100 frame is off the pad','m', ...
    hypot(S8.R.x(k8),S8.R.y(k8)),10,0);
drawCase(outDir,'LateralDescent', ...
    '100 m lateral offset, V3.1 rigid body', ...
    rigidSample(S8.R,k8),1);
drawCase(outDir,'LateralDescent_Top', ...
    '100 m lateral offset, top-down', ...
    rigidSample(S8.R,k8),8);

S9 = load(fullfile('Results','Rigid_Supplement','CAT_S9-L30.mat'));
k9 = find(S9.R.engineHealth < 0.75 & S9.R.altitude < 390,1,'first');
if isempty(k9)
    error('Case S9-L30 did not record the 30 percent loss.');
end
rows = add(rows,'S9-L30 frame health','fraction', ...
    S9.R.engineHealth(k9),0.70,0.001);
drawCase(outDir,'PropulsionFailure', ...
    '30 percent thrust loss at 400 m, matched lateral offset', ...
    rigidSample(S9.R,k9),7);

D = load(fullfile('Results','Case07B_Stress','Representatives', ...
    'CAT_7B_Trial0840.mat'));
kD = find(D.R.fuel <= 1e-6 & D.R.thrust < 1,1,'first');
if isempty(kD)
    error('Trial 840 has no zero-thrust coast sample.');
end
rows = add(rows,'Trial 840 coast frame thrust','N', ...
    D.R.thrust(kD),0,1);
sample = struct();
sample.x = 0; sample.y = 0;
sample.z = D.R.altitude(kD);
sample.phi = 0; sample.theta = 0; sample.psi = 0;
sample.dRoll = 0; sample.dPitch = 0;
sample.thrust = D.R.thrust(kD);
sample.flow = D.R.massFlow(kD);
sample.time = D.R.time(kD);
sample.pathX = zeros(kD,1);
sample.pathY = zeros(kD,1);
sample.pathZ = D.R.altitude(1:kD);
sample.moment = [0;0;0];
sample.P = D.P;
drawCase(outDir,'PropellantDepletion', ...
    'Trial 840 coast after depletion. No invented impact motion.', ...
    sample,1);

T = cell2table(rows,'VariableNames', ...
    {'Check','Unit','Measured','Reference','Error','Tolerance','Pass'});
writetable(T,fullfile(outDir,'CAT_V31_EventFrameChecks.csv'));
verFile = 'CAT_V31_VERIFICATION.csv';
existing = readtable(verFile,'TextType','string');
if ~any(startsWith(existing.Check,'S4-H peak gimbal'))
    writetable(T,verFile,'WriteMode','append');
end
fprintf('EVENT FRAMES %d / %d\n',sum(T.Pass),height(T));
if ~all(T.Pass)
    disp(T);
    error('Event-frame checks failed.');
end

function sample = planarSample(R,k)

sample.x = R.x(k);
sample.y = 0;
sample.z = R.altitude(k);
sample.phi = 0;
sample.theta = R.theta(k);
sample.psi = 0;
sample.dRoll = 0;
sample.dPitch = R.gimbal(k);
sample.thrust = R.thrust(k);
sample.flow = R.massFlow(k);
sample.time = R.time(k);
sample.pathX = R.x(1:k);
sample.pathY = zeros(k,1);
sample.pathZ = R.altitude(1:k);
sample.moment = [0;R.moment(k);0];
sample.P = CAT_Parameters();

end

function sample = rigidSample(R,k)

sample.x = R.x(k);
sample.y = R.y(k);
sample.z = R.altitude(k);
sample.phi = R.phi(k);
sample.theta = R.theta(k);
sample.psi = R.psi(k);
sample.dRoll = R.dRoll(k);
sample.dPitch = R.dPitch(k);
sample.thrust = R.thrust(k);
sample.flow = R.massFlow(k);
sample.time = R.time(k);
sample.pathX = R.x(1:k);
sample.pathY = R.y(1:k);
sample.pathZ = R.altitude(1:k);
sample.moment = R.moment(k,:).';
sample.P = CAT_Parameters();

end

function drawCase(outDir,name,label,sample,cameraMode)

P = sample.P;
cfg = struct();
cfg.showExhaust = true;
cfg.showExhaustParticles = false;
cfg.showThrustVector = true;
cfg.showDust = true;
cfg.showShadow = true;
cfg.showLandingZone = true;
cfg.exhaustIntensity = 1;
cfg.exhaustParticleCount = 20;
cfg.dustIntensity = 1;
cfg.dustParticleCount = 40;
cfg.dustActivationAltitude = 40;
cfg.nominalThrust = P.engine.maxThrust;
cfg.nominalMassFlow = P.engine.maxThrust/(P.engine.Isp*P.env.g0);
cfg.enableDetails = false;

fig = figure('Visible','off','Color','k','Position',[40 40 1100 760]);
ax = axes(fig,'Color','k','Position',[0 0 1 1]);
hold(ax,'on');
axis(ax,'equal');
axis(ax,'vis3d');
axis(ax,'off');
terrain = CAT_Terrain(ax);
L = CAT_Geometry(ax);
labels = findall(L.root,'Type','text');
set(labels,'Visible','off');
E = CAT_Exhaust(ax,L,cfg);
V = CAT_ThrustVector(ax,L,cfg);
D = CAT_Dust(ax,terrain,cfg);
ground = CAT_Shadow(ax,terrain,cfg);
light(ax,'Position',[-100 -60 80],'Style','infinite', ...
    'Color',[1 0.97 0.92]);

L.root.Matrix = CAT_Replay('pose',sample.x,sample.y,sample.z, ...
    sample.phi,sample.theta,sample.psi);
L.nozzle.Matrix = CAT_Replay('nozzle', ...
    sample.dRoll,sample.dPitch,L.nozzlePivot);
bodyExhaust = -CAT_Replay('thrustBody',sample.dPitch,sample.dRoll);
engineOn = sample.thrust > 1 && sample.z > 0.05;
E.update(sample.time,sample.z,sample.thrust,sample.flow, ...
    engineOn,bodyExhaust);
pose = CAT_Replay('pose',0,0,0,sample.phi,sample.theta,sample.psi);
thrustWorld = pose(1:3,1:3)*CAT_Replay('thrustBody', ...
    sample.dPitch,sample.dRoll);
exitWorld = CAT_Replay('pose',sample.x,sample.y,sample.z, ...
    sample.phi,sample.theta,sample.psi)* ...
    CAT_Replay('nozzle',sample.dRoll,sample.dPitch,L.nozzlePivot)* ...
    [0;0;0.58;1];
V.update(sample.z,sample.thrust,engineOn,exitWorld(1:3),thrustWorld);
D.update(sample.time,sample.z,sample.thrust/P.engine.maxThrust, ...
    engineOn,sample.x,sample.y);
ground.update(sample.z,sample.x,sample.y);

plot3(ax,sample.pathX,sample.pathY,sample.pathZ, ...
    'Color',[0.35 0.75 0.85],'LineWidth',1.2);
plot3(ax,0,0,0,'wo','MarkerSize',8);
plot3(ax,[sample.x sample.x],[sample.y sample.y], ...
    [0 sample.z],'w--','LineWidth',0.8);
Rb = pose(1:3,1:3);
origin = [sample.x;sample.y;sample.z+2];
axisColor = [0.9 0.25 0.25; 0.25 0.9 0.35; 0.35 0.55 1];
for i = 1:3
    tip = origin+Rb(:,i)*8;
    plot3(ax,[origin(1) tip(1)],[origin(2) tip(2)], ...
        [origin(3) tip(3)],'Color',axisColor(i,:),'LineWidth',1.6);
end
if norm(sample.moment) > 1
    dir = Rb*sample.moment;
    dir = dir/norm(dir);
    tip = origin+dir*10;
    plot3(ax,[origin(1) tip(1)],[origin(2) tip(2)], ...
        [origin(3) tip(3)],'Color',[1 0.85 0.2],'LineWidth',2);
end

title(ax,label,'Color','w','FontSize',12);
CAT_Camera(ax,sample.z,cameraMode,sample.x,sample.y);
exportgraphics(fig,fullfile(outDir,['CAT_V31_Frame_' name '.png']), ...
    'Resolution',140,'BackgroundColor','k');
close(fig);

end

function k = pickPeak(values,time,t0)

use = time >= t0;
if ~any(use)
    use = true(size(time));
end
idx = find(use);
[~,local] = max(abs(values(idx)));
k = idx(local);

end

function p = makePerturb(angleDeg,lock,limitDeg,health)

p.enabled = true;
p.altitude = 400;
p.dTheta = angleDeg*pi/180;
p.lock = lock;
p.gimbalLimit = limitDeg*pi/180;
p.health = health;

end

function rows = add(rows,name,unit,measured,reference,tolerance)

% A zero tolerance means the measured value must be
% at least the reference. Used for demand gates.
if tolerance == 0
    err = max(reference-measured,0);
    tol = 0;
else
    err = abs(measured-reference);
    tol = tolerance;
end
rows(end+1,:) = {string(name),string(unit),measured,reference, ...
    err,tol,err <= tol}; %#ok<AGROW>

end
