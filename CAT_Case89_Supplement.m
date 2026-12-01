% CAT_CASE89_SUPPLEMENT
% Lateral-offset and thrust-loss sweeps on the V3.1
% rigid-body model. Original Case 8 and Case 9 files
% are not overwritten. Mission flags are unchanged.
% Extra rates and horizontal speed are reported only.

clear;
clc;

outDir = fullfile('Results','Rigid_Supplement');
if ~isfolder(outDir)
    mkdir(outDir);
end

direction = [20;10];
direction = direction/norm(direction);
magnitudes = [0 25 50 75 100];
rows = {};

for m = magnitudes
    offset = m*direction;
    rows(end+1,:) = runOffset(sprintf('S8-R%03d',m), ... %#ok<AGROW>
        offset(1),offset(2),false,1);
end

rows(end+1,:) = runOffset('S8-REF',20,10,false,1); %#ok<AGROW>

for loss = [0 10 20 25 30]
    rows(end+1,:) = runOffset( ... %#ok<AGROW>
        sprintf('S9-L%02d',loss),20,10,true,1-loss/100);
end

T = cell2table(rows,'VariableNames',{ ...
    'Case','OffsetX_m','OffsetY_m','ThrustLoss', ...
    'FlightTime_s','VerticalSpeed_mps','HorizontalSpeed_mps', ...
    'Miss_m','FinalX_m','FinalY_m', ...
    'PeakPitch_deg','PeakRoll_deg','FinalPitch_deg','FinalRoll_deg', ...
    'FinalPitchRate_rad_s','FinalRollRate_rad_s','FinalYawRate_rad_s', ...
    'FuelUsed_kg','SafeTouchdown','ReserveSatisfied', ...
    'InsideCorridor','MissionSuccess'});
writetable(T,fullfile(outDir,'CAT_Rigid_Supplement_Summary.csv'));
save(fullfile(outDir,'CAT_Rigid_Supplement.mat'),'T','direction');

fprintf('\nRIGID SUPPLEMENT COMPLETE\n');
disp(T(:,{'Case','VerticalSpeed_mps','HorizontalSpeed_mps', ...
    'Miss_m','PeakPitch_deg','MissionSuccess'}));

function row = runOffset(id,x0,y0,failed,health)

fprintf('Integrating %s...\n',id);
P = CAT_RigidConfigure(CAT_Parameters());
P.failure.enabled = false;
P.rigid.x0(1) = x0;
P.rigid.x0(2) = y0;
P.rigid.failureEnabled = failed;
P.rigid.healthAfter = health;
P.rigid.failureAltitude = 400;
R = CAT_RigidSimulateV31(P);
M = R.metrics;
loss = 0;
if failed
    loss = 1-health;
end
row = {string(id),x0,y0,loss, ...
    M.flightTime,abs(M.finalVelocity),M.finalHorizontalSpeed, ...
    M.finalMiss,M.finalX,M.finalY, ...
    M.maxPitchDeg,M.maxRollDeg,M.finalPitchDeg,M.finalRollDeg, ...
    M.finalPitchRate,M.finalRollRate,M.finalYawRate, ...
    M.fuelUsed,M.safeTouchdown,M.reserveSatisfied, ...
    M.insideCorridor,M.missionSuccess};
save(fullfile('Results','Rigid_Supplement', ...
    sprintf('CAT_%s.mat',char(id))),'R','P','-v7.3');

end
