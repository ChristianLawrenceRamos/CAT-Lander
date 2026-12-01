function [throttle,G] = CAT_RigidGuidance(~,x,P,health)
% CAT_RIGIDGUIDANCE V3.0
% Vertical channel reuses the verified 1-D law.
% Lateral channels command roll and pitch.

z = max(x(3),0);
vz = x(6);
m = max(x(13),P.vehicle.dryMass);
phi = x(7);
theta = x(8);
p = x(10);
q = x(11);

[throttle,G] = CAT_Guidance(0,[z;vz;m],P,health);

thrustEstimate = throttle*health*P.engine.maxThrust;
floorForce = max(thrustEstimate,0.25*m*P.env.gMoon);

brakeFirst = isfield(P,'case14') && isfield(P.case14,'brakeFirst') && ...
    logical(P.case14.brakeFirst);

if brakeFirst
    % Case 14 fallback: upright + vertical braking first, then damp
    % horizontal velocity (not pad tracking) when attitude allows.
    attOk = abs(phi) < 5*pi/180 && abs(theta) < 5*pi/180 && ...
        abs(p) < 8*pi/180 && abs(q) < 8*pi/180;
    if attOk
        ax = -P.rigid.Kv*x(4);
        ay = -P.rigid.Kv*x(5);
        pitchCommand = atan2(m*ax,floorForce);
        rollCommand = atan2(-m*ay,floorForce);
        limit = 0.5*P.rigid.angleCommandLimit;
    else
        pitchCommand = 0;
        rollCommand = 0;
        limit = P.rigid.angleCommandLimit;
    end
else
    ax = -P.rigid.Kx*x(1)-P.rigid.Kv*x(4);
    ay = -P.rigid.Kx*x(2)-P.rigid.Kv*x(5);
    pitchCommand = atan2(m*ax,floorForce);
    % Positive roll produces negative lateral force.
    rollCommand = atan2(-m*ay,floorForce);
    limit = P.rigid.angleCommandLimit;
end

pitchCommand = min(max(pitchCommand,-limit),limit);
rollCommand = min(max(rollCommand,-limit),limit);

dPitchRaw = P.rigid.Ktheta*(theta-pitchCommand)+P.rigid.Kq*q;
dRollRaw = P.rigid.Ktheta*(phi-rollCommand)+P.rigid.Kq*p;
dLimit = P.rigid.gimbalLimit;
dPitch = min(max(dPitchRaw,-dLimit),dLimit);
dRoll = min(max(dRollRaw,-dLimit),dLimit);

rcsRoll = min(max(-P.rigid.Ixx*0.40*p, ...
    -P.rigid.rcsTorque),P.rigid.rcsTorque);
rcsPitch = min(max(-P.rigid.Iyy*0.40*q, ...
    -P.rigid.rcsTorque),P.rigid.rcsTorque);
rcsYaw = min(max(-P.rigid.Izz*0.40*x(12), ...
    -P.rigid.rcsTorque),P.rigid.rcsTorque);

if ~P.rigid.useRcs
    rcsRoll = 0;
    rcsPitch = 0;
    rcsYaw = 0;
end

G.pitchCommand = pitchCommand;
G.rollCommand = rollCommand;
G.deltaPitchRaw = dPitchRaw;
G.deltaRollRaw = dRollRaw;
G.deltaPitchCommand = dPitch;
G.deltaRollCommand = dRoll;
G.rcs = [rcsRoll;rcsPitch;rcsYaw];

end
