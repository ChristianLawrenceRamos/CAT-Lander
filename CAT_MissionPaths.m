function varargout = CAT_MissionPaths(action,varargin)
% CAT_MISSIONPATHS
% Reference path vs actual trail helpers for replay.
% Reference is geometric / mission-prescribed — never a
% fault run's own flown path. Fixed for the whole replay.

switch lower(string(action))
    case "build"
        varargout{1} = buildReference(varargin{:});
    case "actual"
        varargout{1} = actualTrail(varargin{:});
    otherwise
        error('Unknown CAT_MissionPaths action: %s',action);
end

end

function ref = buildReference(R,P,meta)

if nargin < 3 || isempty(meta)
    meta = struct('model','oned');
end

n = 80;
h0 = R.altitude(1);
x0 = 0; y0 = 0;
if isfield(R,'x'), x0 = R.x(1); end
if isfield(R,'y'), y0 = R.y(1); end

% Prefer configured ICs when present (Case 10 / custom).
if isfield(P,'sim') && isfield(P.sim,'missionX0'), x0 = P.sim.missionX0; end
if isfield(P,'sim') && isfield(P.sim,'missionY0'), y0 = P.sim.missionY0; end
if isfield(P,'planar') && isfield(P.planar,'x0')
    x0 = P.planar.x0(1);
    y0 = 0;
end
if isfield(P,'rigid') && isfield(P.rigid,'x0')
    x0 = P.rigid.x0(1);
    y0 = P.rigid.x0(2);
end

model = 'oned';
if isfield(meta,'model'), model = char(string(meta.model)); end
if isfield(P,'sim') && isfield(P.sim,'dynamicsModel')
    model = char(string(P.sim.dynamicsModel));
end

s = linspace(0,1,n).';
ref.n = n;
ref.fixed = true;

% --- Model-specific mission geometry ---
if strcmpi(model,'oned')
    % 1-D: vertical reference and approach axis documented as +X (unused for ref).
    ref.x = zeros(n,1);
    ref.y = zeros(n,1);
    ref.z = (1-s)*h0;
    ref.kind = 'vertical';
    ref.label = 'Nominal Reference';
    ref.approachUx = 1; ref.approachUy = 0;
    ref.approachSource = 'fixed_+X';
    ref.approachNote = '1-D mission: Side uses documented fixed +X for any lateral residual.';
elseif strcmpi(model,'planar')
    % Planar: downrange (x) vs altitude in the mission plane.
    ref.x = (1-s.^1.05)*x0;
    ref.y = zeros(n,1);
    ref.z = ((1-s).^1.15)*h0;
    ref.kind = 'planar';
    ref.approachUx = 1; ref.approachUy = 0;
    ref.approachSource = 'planar_downrange';
    ref.approachNote = 'Planar mission plane: approach = +X (downrange).';
    if guidanceTracksPad(P,meta)
        ref.label = 'Commanded Path';
    else
        ref.label = 'Nominal Reference';
    end
else
    % 3-D rigid: same logic as built-in lateral cases when offset exists.
    L0 = hypot(x0,y0);
    if L0 < 1e-3
        % Centered vertical 3-D mission may still use a vertical reference.
        ref.x = zeros(n,1);
        ref.y = zeros(n,1);
        ref.z = (1-s)*h0;
        ref.kind = 'vertical';
        ref.label = 'Nominal Reference';
        ref.approachUx = 1; ref.approachUy = 0;
        ref.approachSource = 'fixed_+X';
        ref.approachNote = [ ...
            'Centered 3-D mission: vertical Nominal Reference. ' ...
            'Side projects stored positions onto documented fixed +X; ' ...
            'cross-track appears in Isometric. A pure +Y miss looks ' ...
            'nearly vertical in Side — check Isometric.'];
    else
        altFrac = (1-s).^1.15;
        latFrac = 1 - s.^1.05;
        ref.x = latFrac*x0;
        ref.y = latFrac*y0;
        ref.z = altFrac*h0;
        ref.kind = 'lateral';
        ref.approachUx = x0/L0;
        ref.approachUy = y0/L0;
        ref.approachSource = 'ic_bearing';
        ref.approachNote = 'Lateral 3-D approach from configured IC offset toward pad.';
        if guidanceTracksPad(P,meta)
            ref.label = 'Commanded Path';
        else
            ref.label = 'Nominal Reference';
        end
    end
end

end

function trail = actualTrail(R,currentTime)

k = find(R.time <= currentTime+1e-9,1,'last');
if isempty(k), k = 1; end
trail.x = zeros(k,1);
trail.y = zeros(k,1);
trail.z = R.altitude(1:k);
if isfield(R,'x'), trail.x = R.x(1:k); end
if isfield(R,'y'), trail.y = R.y(1:k); end
% Planar archives may store downrange only in x / finalDownrange.
if (~isfield(R,'x') || all(trail.x==0)) && isfield(R,'metrics') && ...
        isfield(R.metrics,'finalDownrange') && isfield(R,'time')
    % No dense downrange series — leave zeros; Side still uses altitude.
end
trail.k = k;

end

function tf = guidanceTracksPad(P,meta)

tf = false;
if isfield(meta,'model') && (strcmp(meta.model,'planar') || ...
        strcmp(meta.model,'rigid'))
    tf = true;
end
if isfield(P,'planar') || isfield(P,'rigid')
    tf = true;
end

end
