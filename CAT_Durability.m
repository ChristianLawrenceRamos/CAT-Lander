function varargout = CAT_Durability(action,varargin)
% CAT_DURABILITY
% Illustrative lander durability — changes ONLY at surface contact.
% ILLUSTRATIVE IMPACT EFFECTS — NOT STRUCTURAL ANALYSIS

switch lower(string(action))
    case "score"
        varargout{1} = impactScore(varargin{:});
    case "fraction"
        S = impactScore(varargin{:});
        varargout{1} = S.fraction;
    case "rules"
        varargout{1} = ruleText();
    otherwise
        error('Unknown CAT_Durability action: %s',action);
end

end

function S = impactScore(R,P,meta,atContact)

% Durability starts full. Without contact it stays full even if
% the mission requirements are violated in flight.
S.fraction = 1;
S.segments = 10;
S.filled = 10;
S.label = 'LANDER DURABILITY 10/10';
S.note = 'Full — no surface contact yet';
S.illustrative = true;

% In-flight calls pass atContact=false and must stay full even if
% the archived run eventually touches down.
if nargin >= 4 && ~atContact
    return
end
if ~(isfield(R,'touchdown') && R.touchdown)
    return
end

vz = nan; vh = 0; att = 0;
if isfield(R,'metrics')
    if isfield(R.metrics,'finalVelocity'), vz = R.metrics.finalVelocity; end
    if isfield(R.metrics,'touchdownSpeed') && ~isfinite(vz)
        vz = -abs(R.metrics.touchdownSpeed);
    end
    if isfield(R.metrics,'finalHorizontalSpeed')
        vh = abs(R.metrics.finalHorizontalSpeed);
    elseif isfield(R.metrics,'finalHorizontal')
        vh = abs(R.metrics.finalHorizontal);
    end
    % Impact durability uses CONTACT attitude only (not peak in-flight
    % attitude). Peak attitude remains a mission-corridor gate elsewhere.
    if isfield(R.metrics,'finalPitchDeg')
        att = abs(R.metrics.finalPitchDeg);
    end
    if isfield(R.metrics,'finalRollDeg')
        att = max(att,abs(R.metrics.finalRollDeg));
    end
end
if ~isfinite(vz) && isfield(R,'velocity')
    vz = R.velocity(end);
end
if vh == 0 && isfield(R,'vx')
    vy = 0; if isfield(R,'vy'), vy = R.vy(end); end
    vh = hypot(R.vx(end),vy);
end

% Illustrative contact severity. Documented thresholds only.
% Mission failure alone does not reduce durability.
speed = abs(vz);
damage = 0;
if speed > 1.0, damage = damage + min(0.45,(speed-1)/20); end
if vh > 2.0, damage = damage + min(0.25,(vh-2)/30); end
if att > 15, damage = damage + min(0.25,(att-15)/60); end
S.fraction = max(0,1-damage);
S.filled = max(0,min(10,round(S.fraction*10)));
S.label = sprintf('LANDER DURABILITY %d/10',S.filled);
S.note = sprintf(['Illustrative contact score | |vz|=%.2f m/s ' ...
    'vh=%.2f m/s att=%.1f deg — NOT structural analysis'], ...
    speed,vh,att);

end

function text = ruleText()

text = [ ...
    "Durability starts full and changes only at surface contact. " ...
    "Contact attitude (final pitch/roll), not peak in-flight attitude, " ...
    "is used for the illustrative impact score. " ...
    "Gentle upright contact with |vz|<=1 m/s and small contact attitude " ...
    "remains 10/10. In-flight faults and mission-gate failures alone " ...
    "do not reduce it. No-contact terminations keep full durability. " ...
    "ILLUSTRATIVE — NOT STRUCTURAL ANALYSIS."];

end
