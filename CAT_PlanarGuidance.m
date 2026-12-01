function [throttleCommand,G] = CAT_PlanarGuidance(~,x,P,health)
% CAT_PLANARGUIDANCE V2.0
% Vertical law reuses the verified 1-D guidance.
% Horizontal acceleration is commanded by attitude.

z = max(x(3),0);
vz = x(4);
m = max(x(7),P.vehicle.dryMass);
theta = x(5);
q = x(6);

[throttleCommand,G] = CAT_Guidance( ...
    0,[z;vz;m],P,health);

thrustEstimate = throttleCommand* ...
    health*P.engine.maxThrust;

ax = -P.planar.Kx*x(1)-P.planar.Kv*x(2);

gamma = atan2(m*ax,max( ...
    thrustEstimate,0.25*m*P.env.gMoon));

limit = P.planar.thetaCommandLimit;
gamma = min(max(gamma,-limit),limit);

deltaRaw = P.planar.Ktheta*(theta-gamma)+ ...
    P.planar.Kq*q;

if P.planar.lockGimbal
    deltaCommand = 0;
else
    dLimit = P.planar.gimbalLimit;
    deltaCommand = min(max( ...
        deltaRaw,-dLimit),dLimit);
end

rcs = -P.planar.inertia*0.40*q;
rcs = min(max(rcs,-P.planar.rcsTorque), ...
    P.planar.rcsTorque);

if ~P.planar.useRcs
    rcs = 0;
end

G.gamma = gamma;
G.deltaCommandRaw = deltaRaw;
G.deltaCommand = deltaCommand;
G.rcsTorque = rcs;
G.horizontalCommand = ax;

end
