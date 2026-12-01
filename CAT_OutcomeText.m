function varargout = CAT_OutcomeText(action,varargin)
% CAT_OUTCOMETEXT
% Shared mission-outcome wording for header, popup, and telemetry.

switch lower(string(action))
    case "summary"
        varargout{1} = outcomeSummary(varargin{:});
    case "banner"
        varargout{1} = bannerLine(varargin{:});
    case "lines"
        varargout{1} = detailLines(varargin{:});
    otherwise
        error('Unknown CAT_OutcomeText action: %s',action);
end

end

function S = outcomeSummary(R,P,meta)

if nargin < 3 || isempty(meta)
    meta = struct('model','oned','attitudeUsesPeak',false, ...
        'attitudeLimit_deg',nan,'missLimit_m',nan);
end
score = CAT_Replay('assess',R,P,meta);
S.score = score;
S.verticalPass = strcmp(score.vertical,'satisfied');
S.missionPass = strcmp(score.mission,'satisfied');
S.hasContact = isfield(R,'touchdown') && logical(R.touchdown);

S.vz = nan;
S.miss = nan;
S.fuel = nan;
S.attitudeValue = nan;
S.attitudeName = 'ATTITUDE';
S.attitudeLimit = nan;

if isfield(R,'metrics')
    M = R.metrics;
    if isfield(M,'finalVelocity'), S.vz = M.finalVelocity; end
    if isfield(M,'touchdownSpeed') && ~isfinite(S.vz)
        S.vz = -abs(M.touchdownSpeed);
    end
    if isfield(M,'finalMiss'), S.miss = M.finalMiss; end
    if ~isfinite(S.miss) && isfield(M,'finalDownrange')
        S.miss = abs(M.finalDownrange);
    end
    if isfield(M,'fuelRemaining'), S.fuel = M.fuelRemaining; end
    if isfield(meta,'attitudeUsesPeak') && meta.attitudeUsesPeak
        S.attitudeName = 'PEAK ATTITUDE';
        if isfield(M,'maxPitchDeg'), S.attitudeValue = M.maxPitchDeg; end
        if isfield(M,'maxRollDeg') && isfinite(M.maxRollDeg)
            S.attitudeValue = max(S.attitudeValue,M.maxRollDeg);
        end
    else
        S.attitudeName = 'FINAL ATTITUDE';
        if isfield(M,'finalPitchDeg'), S.attitudeValue = M.finalPitchDeg; end
    end
end
if isfield(meta,'attitudeLimit_deg')
    S.attitudeLimit = meta.attitudeLimit_deg;
end
if ~isfinite(S.fuel) && isfield(R,'fuel')
    S.fuel = R.fuel(end);
end

if ~S.hasContact
    if isfield(R,'fuelDepleted') && R.fuelDepleted
        S.title = 'TERMINATED BEFORE SURFACE CONTACT';
        S.short = 'NO CONTACT | DEPLETED';
    else
        S.title = 'TERMINATED BEFORE SURFACE CONTACT';
        S.short = 'NO CONTACT';
    end
    S.color = 'neutral';
elseif S.verticalPass && S.missionPass
    S.title = 'SAFE VERTICAL TOUCHDOWN — MISSION SUCCESS';
    S.short = 'MISSION SUCCESS';
    S.color = 'green';
elseif S.verticalPass
    S.title = 'SAFE VERTICAL TOUCHDOWN — MISSION REQUIREMENTS VIOLATED';
    S.short = 'VERTICAL OK | MISSION VIOLATED';
    S.color = 'amber';
else
    S.title = 'UNSAFE VERTICAL TOUCHDOWN';
    S.short = 'UNSAFE VERTICAL TOUCHDOWN';
    S.color = 'red';
end

end

function text = bannerLine(R,P,meta,atEnd)

D = CAT_Replay('describe',P,R,meta);
if ~atEnd
    text = D.header;
    return
end
S = outcomeSummary(R,P,meta);
text = [D.identity ' | ' S.short];

end

function lines = detailLines(S)

vz = fmt(S.vz,'%+.3f');
miss = fmt(S.miss,'%.3f');
fuel = fmt(S.fuel,'%.2f');
if isfinite(S.attitudeValue) && isfinite(S.attitudeLimit)
    att = sprintf('%s %.1f deg (limit %.0f)', ...
        S.attitudeName,S.attitudeValue,S.attitudeLimit);
elseif isfinite(S.attitudeValue)
    att = sprintf('%s %.1f deg',S.attitudeName,S.attitudeValue);
else
    att = [S.attitudeName ' N/A'];
end
lines = sprintf([ ...
    'Vertical touchdown: %s m/s  |  %s\n' ...
    'Landing miss: %s m  |  %s\n' ...
    'Propellant remaining: %s kg  |  reserve %s\n' ...
    '%s  |  %s\n' ...
    'Overall mission: %s'], ...
    vz, upper(S.score.vertical), ...
    miss, upper(S.score.accuracy), ...
    fuel, upper(S.score.reserve), ...
    att, upper(S.score.attitude), ...
    upper(S.score.mission));

end

function text = fmt(value,pattern)

if isfinite(value)
    text = sprintf(pattern,value);
else
    text = 'N/A';
end

end
