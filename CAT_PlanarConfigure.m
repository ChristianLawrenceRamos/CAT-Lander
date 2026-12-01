function P = CAT_PlanarConfigure(P)
% CAT_PLANARCONFIGURE V2.0
% Provisional planar-vehicle data.
% Does not change the one-dimensional vehicle.

if nargin < 1
    P = CAT_Parameters();
end

% Cylinder approximation: radius 2 m, length 7 m,
% mass 12,000 kg, transverse axis through the
% center of mass.
% I = m*(3*r^2+h^2)/12 = 61,000 kg*m^2.
% Rounded to 65,000 kg*m^2 to allow for tanks
% and landing gear away from the axis.

P.planar.inertia = 65000;
P.planar.momentArm = 2.5;
P.planar.gimbalLimit = 8*pi/180;
P.planar.gimbalLimitAfter = 8*pi/180;
P.planar.gimbalRate = 20*pi/180;
P.planar.gimbalTau = 0.08;
P.planar.rcsTorque = 400;
P.planar.useRcs = true;
P.planar.Ktheta = 0.8;
P.planar.Kq = 1.2;
P.planar.Kx = 0.05;
P.planar.Kv = 0.30;
P.planar.thetaCommandLimit = 30*pi/180;
P.planar.failureEnabled = false;
P.planar.failureAltitude = 400;
P.planar.healthAfter = 1;
P.planar.lockGimbal = false;
P.planar.lockAfter = false;

P.planar.x0 = [
    0
    0
    P.initial.altitude
    P.initial.velocity
    0
    0
    P.initial.mass
    0
];

% Provisional touchdown corridor, chosen before
% the failure runs and not revised afterward.
P.planar.maxMiss = 10;
P.planar.maxPitchDeg = 5;

end
