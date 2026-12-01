function CAT_V33_Reconcile()
% CAT_V33_RECONCILE
% Compare live registry metrics to the authoritative FINAL results matrix.
% Archives are not overwritten.

outDir = fullfile('Results','V33_Audit');
if ~isfolder(outDir)
    mkdir(outDir);
end

matrixFile = 'CAT_FINAL_RESULTS_MATRIX.csv';
assert(isfile(matrixFile),'Missing %s',matrixFile);
M = readtable(matrixFile,'TextType','string');

pairs = { ...
    'Case01','Case01','Case 1'
    'Case02B','2B','Case 2'
    'Case02E','2E','Case 2'
    'Case03A','3A','Case 3'
    'Case03C','3C','Case 3'
    'S4-H','S4-H','Case 4'
    'S4-L0','S4-L0','Case 4'
    'S5-A+010-W+000','S5-A+010-W+000','Case 5'
    'S6-L30-G8','S6-L30-G8','Case 6'
    '7B-768','768','Case 7B'
    '7B-312','312','Case 7B'
    'S8-REF','S8-REF','Case 8'
    'S9-L30','S9-L30','Case 9'
    };

rows = {};
for k = 1:size(pairs,1)
    sid = pairs{k,1};
    mid = pairs{k,2};
    family = pairs{k,3};
    loaded = CAT_ScenarioRegistry('load',sid);
    R = loaded.R;
    curV = nan; curFuel = nan; curMiss = nan; curMission = nan; curTime = nan;
    if isfield(R,'metrics')
        curV = getf(R.metrics,'finalVelocity',nan);
        curFuel = getf(R.metrics,'fuelRemaining',nan);
        curMiss = getf(R.metrics,'finalMiss',getf(R.metrics,'finalDownrange',nan));
        curMission = double(getf(R.metrics,'missionSuccess',nan));
        curTime = getf(R.metrics,'flightTime',nan);
    end
    if ~isfinite(curFuel) && isfield(R,'fuel')
        curFuel = R.fuel(end);
    end

    hit = M(M.ID == string(mid) | M.ID == string(sid),:);
    if isempty(hit)
        origV = "NOT_IN_FINAL_MATRIX";
        origFuel = "NOT_IN_FINAL_MATRIX";
        origMission = "NOT_IN_FINAL_MATRIX";
        dV = "N/A"; dFuel = "N/A";
        explain = "Live registry only; not listed in FINAL matrix ID column";
    else
        origV = string(hit.TouchdownVelocity_mps(1));
        origFuel = string(hit.PropellantRemaining_kg(1));
        origMission = string(hit.MissionSuccess(1));
        % FINAL matrix often stores speed magnitude; solvers store signed vz.
        dVnum = abs(abs(str2double(origV)) - abs(curV));
        dFuelnum = abs(str2double(origFuel) - curFuel);
        dV = string(dVnum);
        dFuel = string(dFuelnum);
        explain = "Archived trajectory metrics vs FINAL matrix";
        if isfinite(dVnum) && isfinite(dFuelnum) && ...
                dVnum < 1e-3 && dFuelnum < 1e-2
            explain = "Match within tolerance — no physics change";
        end
    end

    rows(end+1,:) = {string(family),string(sid),string(mid), ...
        string(origV),string(curV),string(dV), ...
        string(origFuel),string(curFuel),string(dFuel), ...
        string(origMission),string(curMission),string(curTime), ...
        string(explain)}; %#ok<AGROW>
end

% Case 1 expected baseline from project brief
one = CAT_ScenarioRegistry('load','Case01');
M1 = one.R.metrics;
rows(end+1,:) = {"Case 1 baseline","Case01","expected", ...
    string(-0.5),string(M1.finalVelocity),string(abs(M1.finalVelocity+0.5)), ...
    string(2096.421218),string(M1.fuelRemaining), ...
    string(abs(M1.fuelRemaining-2096.421218)), ...
    "yes",string(double(M1.missionSuccess)),string(M1.flightTime), ...
    "User-stated Case 1 expected values"}; %#ok<AGROW>

T = cell2table(rows,'VariableNames',{ ...
    'Family','ScenarioID','MatrixID', ...
    'OriginalTouchdown_mps','CurrentTouchdown_mps','DeltaTouchdown', ...
    'OriginalFuelRemain_kg','CurrentFuelRemain_kg','DeltaFuel', ...
    'OriginalMission','CurrentMission','CurrentFlightTime_s','Explanation'});
writetable(T,fullfile(outDir,'CAT_V33_RECONCILIATION.csv'));
disp(T(:,{'Family','ScenarioID','DeltaTouchdown','DeltaFuel','Explanation'}));
fprintf('RECONCILIATION rows: %d\n',height(T));

end

function v = getf(S,name,default)

if isfield(S,name), v = S.(name); else, v = default; end

end
