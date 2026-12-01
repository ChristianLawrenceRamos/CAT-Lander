% CAT_V31_REGRESSION
% Checks the V3.1 thrust correction and the actuator
% response. Does not overwrite V3.0 result files.

clear;
clc;

outDir = fullfile('Results','V31_Audit');
if ~isfolder(outDir)
    mkdir(outDir);
end

P = CAT_RigidConfigure(CAT_Parameters());
P.failure.enabled = false;
rows = {};

dp = 10*pi/180;
dr = 10*pi/180;
n30 = [sin(dp); -sin(dr); cos(dp)*cos(dr)];
n31 = [sin(dp); -cos(dp)*sin(dr); cos(dp)*cos(dr)];
mag30 = norm(n30);
mag31 = norm(n31);
expected30 = sqrt(1+sin(dp)^2*sin(dr)^2);

rows = addRow(rows,'V30 thrust magnitude at 10 deg, 10 deg', ...
    'unit',mag30,expected30,abs(mag30-expected30),1e-12);
rows = addRow(rows,'V31 thrust magnitude at 10 deg, 10 deg', ...
    'unit',mag31,1,abs(mag31-1),1e-12);

x = P.rigid.x0;
x(14) = dr;
x(15) = dp;
[~,i30] = CAT_RigidDynamics(0,x,P,1);
[~,i31] = CAT_RigidDynamicsV31(0,x,P,1);
rows = addRow(rows,'Dynamics magnitude ratio V30', ...
    'unit',norm(i30.forceBody)/i30.thrust,expected30, ...
    abs(norm(i30.forceBody)/i30.thrust-expected30),1e-12);
rows = addRow(rows,'Dynamics magnitude ratio V31', ...
    'unit',norm(i31.forceBody)/i31.thrust,1, ...
    abs(norm(i31.forceBody)/i31.thrust-1),1e-12);

x1 = P.rigid.x0;
x1(15) = dp;
[~,a30] = CAT_RigidDynamics(0,x1,P,1);
[~,a31] = CAT_RigidDynamicsV31(0,x1,P,1);
rows = addRow(rows,'Single-axis pitch force agrees', ...
    'N',norm(a31.forceBody-a30.forceBody),0, ...
    norm(a31.forceBody-a30.forceBody),1e-8);

x2 = P.rigid.x0;
x2(14) = dr;
[~,b30] = CAT_RigidDynamics(0,x2,P,1);
[~,b31] = CAT_RigidDynamicsV31(0,x2,P,1);
rows = addRow(rows,'Single-axis roll force agrees', ...
    'N',norm(b31.forceBody-b30.forceBody),0, ...
    norm(b31.forceBody-b30.forceBody),1e-8);

r = [0;0;-P.rigid.momentArm];
momentCross = cross(r,i31.forceBody)+i31.rcs;
rows = addRow(rows,'Moment matches r cross F plus RCS', ...
    'N*m',norm(i31.moment-momentCross),0, ...
    norm(i31.moment-momentCross),1e-8);

xRoll = P.rigid.x0;
xRoll(7) = 10*pi/180;
[~,gRoll] = CAT_RigidGuidance(0,xRoll,P,1);
xHeld = xRoll;
xHeld(14) = gRoll.deltaRollCommand;
dxHeld = CAT_RigidDynamicsV31(0,xHeld,P,1);
rows = addRow(rows,'Restoring roll acceleration', ...
    'rad/s^2',dxHeld(10),-1,max(dxHeld(10),0),0);

th = 20*pi/180;
xAtt = P.rigid.x0;
xAtt(8) = th;
[dxAtt,iAtt] = CAT_RigidDynamicsV31(0,xAtt,P,1);
m = xAtt(13);
expectedAccel = iAtt.thrust*[sin(th);0;cos(th)]/m - [0;0;P.env.gMoon];
rows = addRow(rows,'Pitch attitude rotates thrust toward +x', ...
    'm/s^2',norm(dxAtt(4:6)-expectedAccel),0, ...
    norm(dxAtt(4:6)-expectedAccel),1e-8);

phi = 20*pi/180;
theta = 10*pi/180;
omega = [0.1;0.2;0.3];
xKin = P.rigid.x0;
xKin(7) = phi;
xKin(8) = theta;
xKin(10:12) = omega;
dxKin = CAT_RigidDynamicsV31(0,xKin,P,1);
sphi = sin(phi); cphi = cos(phi);
expectedEuler = [
    omega(1)+(omega(2)*sphi+omega(3)*cphi)*tan(theta)
    omega(2)*cphi-omega(3)*sphi
    (omega(2)*sphi+omega(3)*cphi)/cos(theta)
];
rows = addRow(rows,'3-2-1 Euler kinematics', ...
    'rad/s',norm(dxKin(7:9)-expectedEuler),0, ...
    norm(dxKin(7:9)-expectedEuler),1e-10);

xDry = P.rigid.x0;
xDry(13) = P.vehicle.dryMass;
[dxDry,iDry] = CAT_RigidDynamicsV31(0,xDry,P,1);
rows = addRow(rows,'Dry engine thrust and mass rate', ...
    'mixed',abs(iDry.thrust)+abs(dxDry(13)),0, ...
    abs(iDry.thrust)+abs(dxDry(13)),1e-12);

[act,actRows] = actuatorResponse();
rows = [rows; actRows]; %#ok<AGROW>

fprintf('Integrating centered V3.1 reference...\n');
Rc = CAT_RigidSimulateV31(P);
Pp = CAT_PlanarConfigure(CAT_Parameters());
Pp.failure.enabled = false;
Rp = CAT_PlanarSimulate(Pp);
dtErr = abs(Rc.metrics.flightTime-Rp.metrics.flightTime);
dfErr = abs(Rc.metrics.fuelUsed-Rp.metrics.fuelUsed);
rows = addRow(rows,'Centered flight-time agreement', ...
    's',dtErr,0,dtErr,0.5);
rows = addRow(rows,'Centered fuel agreement', ...
    'kg',dfErr,0,dfErr,3);
rows = addRow(rows,'Centered miss', ...
    'm',Rc.metrics.finalMiss,0,Rc.metrics.finalMiss,1);
rows = addRow(rows,'Centered mission flag', ...
    'flag',Rc.metrics.missionSuccess,1, ...
    abs(Rc.metrics.missionSuccess-1),0);

massErr = abs(trapz(Rc.time,Rc.massFlow) - ...
    (Rc.mass(1)-Rc.mass(end)));
rows = addRow(rows,'Centered mass conservation', ...
    'kg',massErr,0,massErr,0.01);

T = cell2table(rows,'VariableNames',{ ...
    'Check','Unit','Measured','Reference','Error','Tolerance','Pass'});
writetable(T,fullfile(outDir,'CAT_V31_AuditChecks.csv'));
writetable(T,'CAT_V31_VERIFICATION.csv');
save(fullfile(outDir,'CAT_V31_Centered.mat'), ...
    'Rc','Rp','act','mag30','mag31');

fprintf('\nV31 REGRESSION %d / %d PASS\n', ...
    sum(T.Pass),height(T));
disp(T(:,{'Check','Error','Tolerance','Pass'}));

if ~all(T.Pass)
    error('V31 regression failed. Dependent studies were not started.');
end

function rows = addRow(rows,name,unit,measured,reference,err,tol)
rows(end+1,:) = { ...
    string(name),string(unit),measured,reference,err,tol,err<=tol}; %#ok<AGROW>
end

function [act,rows] = actuatorResponse

P = CAT_PlanarConfigure(CAT_Parameters());
x0 = P.planar.x0;
x0(5) = 10*pi/180;
[dx0,info0] = CAT_PlanarDynamics(0,x0,P,1);

cmd = info0.deltaCommand;
rate = P.planar.gimbalRate;
tau = P.planar.gimbalTau;
rows = {};
rows = addRow(rows,'Actuator initial command is positive', ...
    'rad',cmd,1,max(-cmd,0),0);
rows = addRow(rows,'Actuator initial moment is zero', ...
    'N*m',info0.moment,0,abs(info0.moment),1e-6);
rows = addRow(rows,'Actuator initial rate is limited', ...
    'rad/s',dx0(8),rate,abs(dx0(8)-rate),1e-8);

odeOpts = odeset('RelTol',1e-10,'AbsTol',1e-12);
[t,delta] = ode45(@(~,d) actuatorRate(d,x0,P,cmd), ...
    [0 1],0,odeOpts);

switchTime = (cmd-rate*tau)/rate;
predict = zeros(size(t));
for k = 1:numel(t)
    if t(k) <= switchTime
        predict(k) = rate*t(k);
    else
        dSwitch = rate*switchTime;
        predict(k) = cmd-(cmd-dSwitch)*exp(-(t(k)-switchTime)/tau);
    end
end
actError = max(abs(delta-predict));
rows = addRow(rows,'Actuator matches rate-limited lag', ...
    'rad',actError,0,actError,1e-6);

kMove = find(t>=0.05,1,'first');
xMove = x0;
xMove(8) = delta(kMove);
[~,infoMove] = CAT_PlanarDynamics(0,xMove,P,1);
rows = addRow(rows,'Moment is restoring after 0.05 s of slew', ...
    'N*m',infoMove.moment,-1,max(infoMove.moment,0),0);
rows = addRow(rows,'Gimbal has left zero by 0.05 s', ...
    'rad',delta(kMove),rate*t(kMove), ...
    abs(delta(kMove)-rate*t(kMove)),1e-6);

act.time = t;
act.delta = delta;
act.command = cmd;
act.switchTime = switchTime;
act.error = actError;

end

function d = actuatorRate(delta,x0,P,cmd)
x = x0;
x(8) = delta;
dx = CAT_PlanarDynamics(0,x,P,1);
d = dx(8);
[~,Gnow] = CAT_PlanarGuidance(0,x,P,1);
if abs(Gnow.deltaCommand-cmd) > 1e-9
    d = NaN;
end
end
