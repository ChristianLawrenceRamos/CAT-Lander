function CAT_TelemetryApply(H,Q,R,P,meta,currentTime,tEnd)
% CAT_TELEMETRYAPPLY V3.3 Phase 1

if nargin < 5 || isempty(meta)
    meta = struct('model','oned','label','ACTIVE', ...
        'gimbalLimitDeg',nan,'locked',false, ...
        'missLimit_m',nan,'attitudeLimit_deg',nan, ...
        'attitudeUsesPeak',false);
end

primary = [0.88 0.94 0.98];
secondary = [0.48 0.60 0.70];
cyan = [0.25 0.85 0.95];
green = [0.30 0.90 0.55];
red = [1.00 0.35 0.30];
amber = [0.95 0.75 0.25];

atEnd = currentTime >= tEnd - 1e-9;

H.scenario.String = metaLabel(meta);
H.time.String = sprintf('%.2f',currentTime);
H.altitude.String = sprintf('%.2f',Q.altitude);
H.velocity.String = sprintf('%+.2f',Q.velocity);

if Q.hasLateral
    H.horizontal.String = sprintf('%.2f',hypot(Q.vx,Q.vy));
    H.miss.String = sprintf('%.2f',hypot(Q.x,Q.y));
else
    H.horizontal.String = 'N/A';
    H.miss.String = 'N/A';
end

if Q.hasAcceleration && isfinite(Q.acceleration)
    H.acceleration.String = sprintf('%+.3f',Q.acceleration);
else
    H.acceleration.String = 'N/A';
end

if Q.hasAttitude
    H.pitch.String = sprintf('%+.1f',Q.theta*180/pi);
    H.roll.String = sprintf('%+.1f',Q.phi*180/pi);
    H.yaw.String = sprintf('%+.1f',Q.psi*180/pi);
else
    H.pitch.String = 'N/A';
    H.roll.String = 'N/A';
    H.yaw.String = 'N/A';
end
H.rates.String = sprintf('%s  %s  %s', ...
    rateText(Q.rollRate,Q.hasRollRate), ...
    rateText(Q.pitchRate,Q.hasPitchRate), ...
    rateText(Q.yawRate,Q.hasYawRate));

if Q.hasGimbal
    H.gimbalActual.String = sprintf('%+.2f / %+.2f', ...
        Q.dPitch*180/pi,Q.dRoll*180/pi);
else
    H.gimbalActual.String = 'N/A';
end
if Q.hasPitchCommand
    rollCmd = nan;
    if Q.hasRollCommand
        rollCmd = Q.rollCommand*180/pi;
    end
    H.gimbalCommand.String = sprintf('%+.2f / %s', ...
        Q.pitchCommand*180/pi,numOrNa(rollCmd));
else
    H.gimbalCommand.String = 'N/A';
end
[gm,gmc] = gimbalModeText(Q,meta,R,currentTime);
H.gimbalMode.String = gm;
H.gimbalMode.Color = gmc;

H.thrust.String = sprintf('%.2f',Q.thrust/1000);
H.available.String = sprintf('%.2f',Q.availableThrust/1000);
H.nominal.String = sprintf('%.2f',P.engine.maxThrust/1000);
H.health.String = sprintf('%.1f',100*Q.health);

if Q.hasRawThrottle && isfinite(Q.rawThrottle)
    rawPct = 100*Q.rawThrottle;
    if abs(Q.rawThrottle) > 1.001
        H.raw.String = sprintf('%.1f*',rawPct);
    else
        H.raw.String = sprintf('%.1f',rawPct);
    end
else
    H.raw.String = 'N/A';
end
H.utilization.String = sprintf('%.1f',100*min(max(Q.throttle,0),1));

reserveMass = P.vehicle.reserveMass;
if isfield(P,'requirements') && isfield(P.requirements,'minPropellant')
    reserveMass = P.requirements.minPropellant;
end
% Nominal tank capacity remains the design 2,400 kg even when a
% scenario starts with a reduced propellant load (e.g. Case 7B).
nominalCapacity = 2400;
if isfield(P,'vehicle') && isfield(P.vehicle,'designPropellantMass') && ...
        isfinite(P.vehicle.designPropellantMass)
    nominalCapacity = P.vehicle.designPropellantMass;
elseif isfield(P,'vehicle') && isfield(P.vehicle,'wetMass') && ...
        isfield(P.vehicle,'dryMass')
    design = P.vehicle.wetMass - P.vehicle.dryMass;
    % Only trust wet-dry when it still looks like the design tankage.
    if abs(design-2400) < 1e-6
        nominalCapacity = design;
    end
end
initialFuel = R.fuel(1);
H.fuel.String = sprintf('%.1f',Q.fuel);
H.reserve.String = sprintf('%+.1f',Q.fuel-reserveMass);
H.mass.String = sprintf('%.1f',Q.mass);
H.flow.String = sprintf('%.2f',Q.massFlow);
if isfield(H, 'speciesFlow')
    if isfield(Q, 'hasSpeciesFlow') && Q.hasSpeciesFlow && ...
            isfinite(Q.massFlowLOX) && isfinite(Q.massFlowLH2)
        H.speciesFlow.String = sprintf('LOX %.3f  LH2 %.3f kg/s', ...
            Q.massFlowLOX, Q.massFlowLH2);
    else
        H.speciesFlow.String = '';
    end
end
H.tw.String = sprintf('T/W %.2f',Q.thrust/max(Q.mass*P.env.gMoon,eps));
H.used.String = sprintf('USED %.1f kg',initialFuel-Q.fuel);

engineOn = Q.thrust > 0.001 && Q.fuel > 0 && ...
    ~(isfield(R,'touchdown') && R.touchdown && atEnd);
if engineOn && Q.health < 0.999
    engineStatus = sprintf('DEGRADED | HEALTH %.1f%%',100*Q.health);
    H.engine.Color = red;
elseif engineOn
    engineStatus = 'ENGINE ACTIVE';
    H.engine.Color = cyan;
elseif isfield(R,'touchdown') && R.touchdown && atEnd
    engineStatus = 'CONTACT | STORED TERMINAL STATE';
    H.engine.Color = cyan;
else
    engineStatus = 'ENGINE OFF';
    H.engine.Color = secondary;
end
if isfield(Q, 'hasFfull') && Q.hasFfull && isfinite(Q.Ffull)
    H.engine.String = sprintf('OF CEILING %.2f kN | %s', Q.Ffull/1000, engineStatus);
else
    H.engine.String = engineStatus;
end

if Q.saturated
    H.saturation.String = 'THROTTLE SATURATED';
    H.saturation.Color = red;
    H.throttleBar.FaceColor = red;
elseif Q.hasRawThrottle && isfinite(Q.rawThrottle) && abs(Q.rawThrottle) > 1.001
    H.saturation.String = 'RAW DEMAND > 100% | DELIVERED LIMITED';
    H.saturation.Color = amber;
    H.throttleBar.FaceColor = cyan;
else
    H.saturation.String = 'THROTTLE WITHIN LIMITS';
    H.saturation.Color = green;
    H.throttleBar.FaceColor = cyan;
end
if Q.hasGimbal && isfinite(meta.gimbalLimitDeg) && ~(isfield(meta,'locked') && meta.locked)
    actual = max(abs(Q.dPitch),abs(Q.dRoll))*180/pi;
    if actual >= meta.gimbalLimitDeg-0.05
        H.saturation.String = [H.saturation.String ' | GIMBAL ON STOP'];
        H.saturation.Color = red;
    end
end
if isfield(meta,'locked') && meta.locked
    H.saturation.String = [H.saturation.String ' | GIMBAL LOCKED'];
end

H.event.String = Q.eventText;
H.phase.String = Q.phase;
H.phase.Color = cyan;

if isfield(H,'pathLabel')
    if isfield(meta,'pathLabel') && strlength(string(meta.pathLabel)) > 0
        H.pathLabel.String = ['PATH ' char(string(meta.pathLabel))];
    else
        H.pathLabel.String = 'PATH OVERLAY';
    end
end

% Durability: impact-only
dur = CAT_Durability('score',R,P,meta,atEnd && isfield(R,'touchdown') && R.touchdown);
if isfield(H,'durability')
    H.durability.String = dur.label;
    if dur.filled >= 8
        H.durability.Color = green;
    elseif dur.filled >= 4
        H.durability.Color = amber;
    else
        H.durability.Color = red;
    end
end

score = CAT_Replay('assess',R,P,meta);
liveAttitude = livePeakAttitude(R,meta,currentTime);

if atEnd
    S = CAT_OutcomeText('summary',R,P,meta);
    H.finalVertical.String = sprintf('VERTICAL %s',upper(score.vertical));
    H.finalAccuracy.String = sprintf('MISS %s',upper(score.accuracy));
    if isfield(meta,'attitudeUsesPeak') && meta.attitudeUsesPeak
        H.finalAttitude.String = sprintf('PEAK ATT %s',upper(score.attitude));
    else
        H.finalAttitude.String = sprintf('FINAL ATT %s',upper(score.attitude));
    end
    H.finalReserve.String = sprintf('RESERVE %s',upper(score.reserve));
    H.finalMission.String = sprintf('MISSION %s',upper(score.mission));
    paint(H.finalVertical,score.vertical,green,red,secondary);
    paint(H.finalAccuracy,score.accuracy,green,red,secondary);
    paint(H.finalAttitude,score.attitude,green,red,secondary);
    paint(H.finalReserve,score.reserve,green,red,secondary);
    paint(H.finalMission,score.mission,green,red,secondary);
    H.touchdown.String = S.short;
    switch S.color
        case 'green', H.touchdown.Color = green;
        case 'amber', H.touchdown.Color = amber;
        case 'red', H.touchdown.Color = red;
        otherwise, H.touchdown.Color = primary;
    end
    H.status.String = S.title;
    H.status.Color = H.touchdown.Color;
else
    H.finalVertical.String = 'VERTICAL PENDING TOUCHDOWN';
    H.finalVertical.Color = cyan;
    H.finalAccuracy.String = liveMissText(Q,meta);
    H.finalAccuracy.Color = cyan;
    if strcmp(liveAttitude,'violated')
        H.finalAttitude.String = 'PEAK ATTITUDE VIOLATED (LIVE)';
        H.finalAttitude.Color = red;
    elseif strcmp(liveAttitude,'satisfied')
        H.finalAttitude.String = 'PEAK ATTITUDE WITHIN LIMIT (LIVE)';
        H.finalAttitude.Color = green;
    elseif strcmp(liveAttitude,'tracking')
        H.finalAttitude.String = 'ATTITUDE LIVE | FINAL AT END';
        H.finalAttitude.Color = cyan;
    else
        H.finalAttitude.String = 'ATTITUDE N/A';
        H.finalAttitude.Color = secondary;
    end
    if Q.fuel < reserveMass
        H.finalReserve.String = 'RESERVE BELOW GATE (LIVE)';
        H.finalReserve.Color = amber;
    else
        H.finalReserve.String = sprintf('RESERVE MARGIN %+.0f kg (LIVE)', ...
            Q.fuel-reserveMass);
        H.finalReserve.Color = green;
    end
    H.finalMission.String = 'MISSION OUTCOME AT TERMINAL STATE';
    H.finalMission.Color = secondary;
    H.touchdown.String = 'IN FLIGHT | NOT YET TOUCHDOWN';
    H.touchdown.Color = cyan;
    H.status.String = 'FLIGHT IN PROGRESS | VECTORS ILLUSTRATIVE';
    H.status.Color = green;
end

throttleFraction = min(max(Q.throttle,0),1);
capacityFraction = min(max(Q.fuel/max(nominalCapacity,eps),0),1);
loadFraction = min(max(Q.fuel/max(initialFuel,eps),0),1);
H.throttleText.String = sprintf('%.1f%% of avail',100*throttleFraction);
H.throttleBar.Position = [0.02 0.152 max(0.001,0.96*throttleFraction) 0.012];
% Propellant bars live on CAT_PropellantHUD in the main viewport.
% Keep legacy H.fuel* handles inert when hidden in CAT_Telemetry.
if isfield(H,'propellantHUD') && ~isempty(H.propellantHUD)
    H.propellantHUD.update(Q,P,initialFuel,capacityFraction,loadFraction, ...
        nominalCapacity);
end

end

function of = mixtureRatio(P)

of = nan;
if isfield(P,'propellant') && isfield(P.propellant,'OF') && isfinite(P.propellant.OF)
    of = P.propellant.OF;
elseif isfield(P,'engine') && isfield(P.engine,'OF') && isfinite(P.engine.OF)
    of = P.engine.OF;
elseif isfield(P,'cea') && isfield(P.cea,'OF') && isfinite(P.cea.OF)
    of = P.cea.OF;
end

end

function text = metaLabel(meta)

if isfield(meta,'header') && strlength(string(meta.header)) > 0
    text = char(string(meta.header));
elseif isfield(meta,'label')
    text = char(string(meta.label));
else
    text = 'ACTIVE';
end

end

function text = liveMissText(Q,meta)

if ~Q.hasLateral || ~isfinite(meta.missLimit_m)
    text = 'MISS N/A';
    return
end
miss = hypot(Q.x,Q.y);
text = sprintf('MISS LIVE %.1f / %.0f m',miss,meta.missLimit_m);

end

function status = livePeakAttitude(R,meta,currentTime)

status = 'not applicable';
if ~isfield(meta,'attitudeUsesPeak') || ~meta.attitudeUsesPeak
    if isfield(R,'theta')
        status = 'tracking';
    end
    return
end
if ~isfinite(meta.attitudeLimit_deg) || ~isfield(R,'time')
    return
end
idx = R.time <= currentTime + 1e-9;
if ~any(idx), return; end
peak = 0;
if isfield(R,'theta'), peak = max(peak,max(abs(R.theta(idx)))*180/pi); end
if isfield(R,'phi'), peak = max(peak,max(abs(R.phi(idx)))*180/pi); end
if peak > meta.attitudeLimit_deg + 1e-6
    status = 'violated';
else
    status = 'satisfied';
end

end

function text = rateText(value,present)

if ~present || ~isfinite(value)
    text = 'N/A';
else
    text = sprintf('%+.1f',value*180/pi);
end

end

function text = numOrNa(value)

if isfinite(value)
    text = sprintf('%+.2f',value);
else
    text = 'N/A';
end

end

function [text,col] = gimbalModeText(Q,meta,R,currentTime)

cyanLocal = [0.25 0.85 0.95];
redLocal = [1.00 0.35 0.30];
col = cyanLocal;
if ~Q.hasGimbal
    text = 'GIMBAL N/A FOR THIS MODEL';
    return
end
% Persistent jam banner from recorded Case 13 jam time onward.
if nargin >= 4 && isfield(R,'case13') && isfield(R.case13,'jamTime') && ...
        isfinite(R.case13.jamTime) && currentTime >= R.case13.jamTime - 1e-9
    text = 'GIMBAL JAM ACTIVE';
    col = redLocal;
    return
end
if isfield(meta,'locked') && meta.locked
    text = 'GIMBAL MODE: LOCKED AT 0 DEG';
    return
end
if isfinite(meta.gimbalLimitDeg)
    text = sprintf('GIMBAL MODE: STOP +/-%.0f DEG',meta.gimbalLimitDeg);
else
    text = 'GIMBAL MODE: N/A';
end

end

function paint(obj,status,good,bad,idle)

switch status
    case 'satisfied'
        obj.Color = good;
    case 'violated'
        obj.Color = bad;
    otherwise
        obj.Color = idle;
end

end
