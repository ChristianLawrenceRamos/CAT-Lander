function P = CAT_RigidConfigure(P)
% CAT_RIGIDCONFIGURE V3.0
% Provisional three-dimensional inertia and gains.
% Pitch-plane numbers match the planar model.

if nargin < 1
    P = CAT_Parameters();
end

if ~isfield(P,'planar')
    P = CAT_PlanarConfigure(P);
end

P.rigid.Ixx = P.planar.inertia;
P.rigid.Iyy = P.planar.inertia;
P.rigid.Izz = 24000;
P.rigid.momentArm = P.planar.momentArm;
P.rigid.gimbalLimit = P.planar.gimbalLimit;
P.rigid.gimbalRate = P.planar.gimbalRate;
P.rigid.gimbalTau = P.planar.gimbalTau;
P.rigid.rcsTorque = P.planar.rcsTorque;
P.rigid.useRcs = true;
P.rigid.Ktheta = P.planar.Ktheta;
P.rigid.Kq = P.planar.Kq;
P.rigid.Kx = P.planar.Kx;
P.rigid.Kv = P.planar.Kv;
P.rigid.angleCommandLimit = P.planar.thetaCommandLimit;
P.rigid.failureEnabled = false;
P.rigid.failureAltitude = 400;
P.rigid.healthAfter = 1;
P.rigid.maxMiss = 15;

% x y z vx vy vz phi theta psi p q r m dRoll dPitch
P.rigid.x0 = zeros(15,1);
P.rigid.x0(3) = P.initial.altitude;
P.rigid.x0(6) = P.initial.velocity;
P.rigid.x0(13) = P.initial.mass;

end
