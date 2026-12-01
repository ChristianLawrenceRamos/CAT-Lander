function varargout = CAT_CustomScenario(action, varargin)
% CAT_CUSTOMSCENARIO
% Case 10 scenario editor. Loads a registry case into an editable
% configuration and re-runs the existing solver when the saved inputs
% are sufficient. Replay-only cases name the missing inputs and are
% not integrated. Older Case 10 saves still go through CAT_CustomLab.

if nargin < 1 || isempty(action)
    action = 'help';
end

switch lower(string(action))
    case "help"
        fprintf(['CAT_CustomScenario actions:\n' ...
            '  blank / coverage / extract / validate / preview / run / sweep / compare\n']);
        if nargout > 0, varargout{1} = []; end
    case "blank"
        varargout{1} = blankConfig();
    case "coverage"
        varargout{1} = coverage();
    case "extract"
        varargout{1} = extractId(varargin{1});
    case "validate"
        varargout{1} = validateConfig(varargin{1});
    case "preview"
        varargout{1} = previewText(varargin{1});
    case "run"
        varargout{1} = runConfig(varargin{1});
    case "sweep"
        varargout{1} = runSweep(varargin{1}, varargin{2}, varargin{3});
    case "compare"
        varargout{1} = compareRuns(varargin{1}, varargin{2});
    case "ceilings"
        varargout{1} = ceilingText(varargin{1});
    otherwise
        error('Unknown CAT_CustomScenario action: %s', action);
end

end

function cfg = blankConfig()

cfg = CAT_CustomLab('defaults');
cfg.schema = 2;
cfg.legacyRunner = true;
cfg.hasResolved = false;
cfg.resolvedP = struct();
cfg.sourceId = '';
cfg.sourceFile = '';
cfg.sourceLabel = '';
cfg.solverKind = 'archived';
cfg.reproducibility = 'fresh';
cfg.missing = strings(0, 1);
cfg.provenance = 'New custom mission. Archived engine, no source case.';
cfg.engineModel = 'archived';
cfg.engineFile = '';
cfg.engineTable = struct();
cfg.engineIdentity = 'Archived MATLAB engine: one rated thrust and one specific impulse.';
cfg.ofMode = 'constant';
cfg.ofConstant = 5.5;
cfg.scheduleOF = nan(1, 5);
cfg.scheduleAlt = nan(1, 4);
cfg.dryMass = 9600;
cfg.lox0 = nan;
cfg.lh20 = nan;
cfg.useExplicitTanks = false;
cfg.tankSplitOF = 5.5;
cfg.padX = 0;
cfg.padY = 0;
cfg.minThrottle = 0.20;
cfg.maxThrottle = 1;
cfg.guidanceMode = 'track';
cfg.guidanceNote = ['Continued pad tracking. Braking-first and late switch ' ...
    'are available on a Case 14 clone.'];
cfg.gateOverride = false;
cfg.vzLimit = 1;
cfg.missLimit = 15;
cfg.pitchLimit = 8;
cfg.rollLimit = 8;
cfg.reserveKg = 360;
cfg.gateNote = ['Source gates: vertical speed 1 m/s, pad miss 15 m, ' ...
    'peak pitch and roll 8 deg, total reserve 360 kg.'];
cfg.jamAltitude = 400;
cfg.switchAltitude = nan;
cfg.crossTrack_mps = 0;
cfg.disturbAltitude = nan;
cfg.seed = nan;
cfg.trial = '';
cfg.seedNote = '';
cfg.perturb = struct('enabled', false);
cfg.case14opts = struct();
cfg.eventPreview = '';
cfg.baseline = struct();
cfg.loadedReplay = struct();

end

function rows = coverage()

index = CAT_ScenarioRegistry('index');
rows = repmat(emptyCoverage(), numel(index), 1);
for k = 1:numel(index)
    rows(k) = classifyIndex(index(k));
end

end

function row = classifyIndex(indexRow)

row = emptyCoverage();
row.id = char(string(indexRow.id));
row.label = char(string(indexRow.label));
row.solver = char(string(indexRow.solver));
row.family = familyOf(row.id, row.label);
row.note = char(string(indexRow.note));
if ~strcmp(indexRow.trajectory, 'stored')
    row.mode = 'replay-only';
    row.solverKind = 'replay-only';
    row.missing = string(row.note);
    return
end
try
    loaded = CAT_ScenarioRegistry('load', row.id);
    report = classifyLoaded(row.id, indexRow, loaded);
    row.mode = report.cfg.reproducibility;
    row.solverKind = report.cfg.solverKind;
    row.missing = report.cfg.missing;
catch ME
    row.mode = 'replay-only';
    row.solverKind = 'replay-only';
    row.missing = string(ME.message);
end

end

function report = extractId(id)

id = char(string(id));
report = struct();
report.id = id;
if startsWith(id, 'CUSTOM-')
    report = extractCustom(id);
    return
end
index = CAT_ScenarioRegistry('index');
match = strcmp({index.id}, id);
if ~any(match)
    error('Scenario %s is not in the registry.', id);
end
indexRow = index(find(match, 1, 'first'));
if ~strcmp(indexRow.trajectory, 'stored')
    cfg = blankConfig();
    cfg.legacyRunner = false;
    cfg.sourceId = id;
    cfg.sourceLabel = char(string(indexRow.label));
    cfg.reproducibility = 'replay-only';
    cfg.solverKind = 'replay-only';
    cfg.missing = string(indexRow.note);
    cfg.provenance = sprintf('Replay only. %s', indexRow.note);
    cfg.baseline = snapshotOf(cfg);
    report.cfg = cfg;
    report.loaded = struct();
    return
end
loaded = CAT_ScenarioRegistry('load', id);
report = classifyLoaded(id, indexRow, loaded);
report.loaded = loaded;

end

function report = extractCustom(id)

name = erase(id, 'CUSTOM-');
loaded = CAT_CustomLab('load', name);
cfg = blankConfig();
if isfield(loaded, 'cfg') && isstruct(loaded.cfg)
    cfg = mergeOnto(cfg, loaded.cfg);
end
cfg.schema = 1;
cfg.legacyRunner = true;
cfg.hasResolved = false;
cfg.sourceId = id;
cfg.sourceFile = loaded.file;
cfg.sourceLabel = cfg.displayName;
cfg.solverKind = 'archived';
cfg.reproducibility = 'reproduce';
cfg.engineModel = 'archived';
cfg.missing = strings(0, 1);
cfg.provenance = sprintf(['Legacy Case 10 save. Reproduce with the archived runner. ' ...
    'Source %s.'], id);
cfg.model = char(string(cfg.model));
cfg = fillGatesFromP(cfg, loaded.P);
cfg.baseline = snapshotOf(cfg);
cfg.eventPreview = char(previewText(cfg));
report.id = id;
report.cfg = cfg;
report.loaded = loaded;

end

function report = classifyLoaded(id, indexRow, loaded)

cfg = blankConfig();
cfg.legacyRunner = false;
cfg.hasResolved = true;
cfg.resolvedP = loaded.P;
cfg.sourceId = id;
cfg.sourceFile = loaded.file;
cfg.sourceLabel = char(string(indexRow.label));
cfg.displayName = ['Clone ' id];
cfg.tag = ['clone_' regexprep(id, '[^A-Za-z0-9_\-]', '')];
fileMeta = readFileMeta(loaded.file);
cfg = fillFromLoaded(cfg, loaded, fileMeta, indexRow);
cfg.baseline = snapshotOf(cfg);
cfg.eventPreview = char(previewText(cfg));
if strcmp(cfg.reproducibility, 'reproduce')
    cfg.provenance = sprintf(['Reproduce from saved inputs. Source %s. Solver %s. ' ...
        '%s'], id, cfg.solverKind, cfg.engineIdentity);
else
    cfg.provenance = sprintf('Replay only. Source %s. Missing: %s', ...
        id, strjoin(cfg.missing, '; '));
end
report.id = id;
report.cfg = cfg;

end

function cfg = fillFromLoaded(cfg, loaded, fileMeta, indexRow)

P = loaded.P;
R = loaded.R;
cfg.seedNote = '';
cfg.trial = trialOf(cfg.sourceId, fileMeta);
if isfield(fileMeta, 'seed') && isfinite(double(fileMeta.seed))
    cfg.seed = double(fileMeta.seed);
end
if (startsWith(cfg.sourceId, 'V34MC-') || startsWith(cfg.sourceId, 'V34BR-')) && ~isfinite(cfg.seed)
    cfg.seed = 12500;
    cfg.seedNote = 'Campaign seed 12500. The trial state is the saved initial condition.';
elseif startsWith(cfg.sourceId, '7B-')
    cfg.seedNote = 'The representative stores this trial. The Case 7B campaign seed is not in the file.';
end
cfg = readCommon(cfg, P, R);
solver = '';
if isstruct(indexRow) && isfield(indexRow, 'solver')
    solver = char(string(indexRow.solver));
end

if hasV34(P) || startsWith(cfg.sourceId, 'C15-') || startsWith(cfg.sourceId, 'C16-') || ...
        startsWith(cfg.sourceId, 'V34MC-') || startsWith(cfg.sourceId, 'V34BR-') || ...
        startsWith(cfg.sourceId, 'V34DEP-')
    cfg.solverKind = 'v34';
    cfg.model = 'rigid';
    cfg.engineModel = 'cea';
    cfg.engineIdentity = ceaIdentity();
    cfg = readV34(cfg, P);
    if ~isfield(P, 'rigid') || numel(P.rigid.x0) ~= 17 || ~isfinite(cfg.ofConstant)
        cfg.reproducibility = 'replay-only';
        cfg.missing = "V3.4 initial state (17 states) and commanded O/F";
    else
        cfg.reproducibility = 'reproduce';
    end
    cfg.guidanceMode = 'track';
    cfg.guidanceNote = 'This solver tracks the pad. Braking-first is not part of the V3.4 integrator.';
    return
end

if strcmp(solver, 'CAT_Case11_Approach') || strcmp(cfg.sourceId, 'Case11')
    cfg.model = 'planar';
    cfg.solverKind = 'replay-only';
    cfg.reproducibility = 'replay-only';
    cfg.missing = "Case 11 inclined-approach builder (flight-path angle and ignition are not Case 10 fields)";
    cfg.guidanceNote = 'Case 11 uses its own approach builder.';
    return
end

if startsWith(cfg.sourceId, 'C14-') || (isfield(R, 'case14') && isfield(R.case14, 'mode'))
    cfg.model = 'rigid';
    cfg.solverKind = 'case14';
    cfg.engineModel = 'archived';
    cfg = readCase14(cfg, P, R);
    return
end

if isJamCase(cfg.sourceId, P, R)
    cfg.model = 'rigid';
    cfg.solverKind = 'jam';
    cfg.engineModel = 'archived';
    cfg.jamGimbal = true;
    cfg = readJam(cfg, P, R);
    return
end

if strcmp(solver, 'CAT_Simulate') || startsWith(cfg.sourceId, 'Case0') || startsWith(cfg.sourceId, '7B-')
    cfg.model = 'oned';
    cfg.solverKind = 'oned';
    cfg.engineModel = 'archived';
    if isfield(P, 'initial') && isfield(P, 'engine') && isfield(P, 'vehicle')
        cfg.reproducibility = 'reproduce';
        cfg.guidanceNote = '1-D vertical guidance. Gimbal, O/F schedule, and braking-first are not in this solver.';
    else
        cfg.reproducibility = 'replay-only';
        cfg.missing = "1-D initial state, engine, and vehicle mass";
    end
    return
end

if isfield(P, 'planar') && isfield(P.planar, 'x0') && ...
        (strcmp(solver, 'CAT_PlanarRunV31') || startsWith(cfg.sourceId, 'S4-') || ...
        startsWith(cfg.sourceId, 'S5-') || startsWith(cfg.sourceId, 'S6-'))
    cfg.model = 'planar';
    cfg.solverKind = 'planar';
    cfg.engineModel = 'archived';
    cfg = readPlanar(cfg, P, R);
    return
end

if isfield(P, 'rigid') && isfield(P.rigid, 'x0') && numel(P.rigid.x0) >= 15
    cfg.model = 'rigid';
    cfg.solverKind = 'rigid';
    cfg.engineModel = 'archived';
    cfg.reproducibility = 'reproduce';
    cfg.guidanceNote = 'Rigid pad tracking. A gimbal jam can be armed as an edit; braking-first stays on Case 14.';
    cfg = readRigidFailure(cfg, P);
    return
end

cfg.solverKind = 'replay-only';
cfg.reproducibility = 'replay-only';
cfg.missing = "solver inputs for " + string(solver);

end

function cfg = readCommon(cfg, P, R)

if isfield(P, 'vehicle')
    if isfield(P.vehicle, 'dryMass'), cfg.dryMass = P.vehicle.dryMass; end
    if isfield(P.vehicle, 'propellantMass'), cfg.propellant0 = P.vehicle.propellantMass; end
end
if isfield(P, 'engine')
    if isfield(P.engine, 'maxThrust'), cfg.maxThrust = P.engine.maxThrust; end
    if isfield(P.engine, 'Isp'), cfg.Isp = P.engine.Isp; end
    if isfield(P.engine, 'minThrottle'), cfg.minThrottle = P.engine.minThrottle; end
    if isfield(P.engine, 'maxThrottle'), cfg.maxThrottle = P.engine.maxThrottle; end
end
if isfield(P, 'initial')
    if isfield(P.initial, 'altitude'), cfg.altitude0 = P.initial.altitude; end
    if isfield(P.initial, 'velocity'), cfg.velocity0 = P.initial.velocity; end
end
if isfield(P, 'failure')
    cfg.failureEnabled = logical(P.failure.enabled);
    if isfield(P.failure, 'thrustLoss'), cfg.thrustLoss = P.failure.thrustLoss; end
    if isfield(P.failure, 'triggerAltitude'), cfg.triggerAltitude = P.failure.triggerAltitude; end
end
if isfield(P, 'sim')
    if isfield(P.sim, 'missionX0'), cfg.padX = P.sim.missionX0; end
    if isfield(P.sim, 'missionY0'), cfg.padY = P.sim.missionY0; end
end
if isfield(P, 'rigid') && isfield(P.rigid, 'x0')
    x = P.rigid.x0(:);
    cfg.x0 = x(1);
    cfg.y0 = x(2);
    cfg.altitude0 = x(3);
    cfg.vx0 = x(4);
    cfg.vy0 = x(5);
    cfg.velocity0 = x(6);
    cfg.roll0_deg = x(7) * 180 / pi;
    cfg.pitch0_deg = x(8) * 180 / pi;
    cfg.yaw0_deg = x(9) * 180 / pi;
    cfg.rollRate0_deg_s = x(10) * 180 / pi;
    cfg.pitchRate0_deg_s = x(11) * 180 / pi;
    cfg.yawRate0_deg_s = x(12) * 180 / pi;
    cfg.propellant0 = x(13) - cfg.dryMass;
    if isfield(P.rigid, 'gimbalLimit'), cfg.gimbalLimit_deg = P.rigid.gimbalLimit * 180 / pi; end
    if isfield(P.rigid, 'gimbalRate'), cfg.gimbalRateLimit_deg_s = P.rigid.gimbalRate * 180 / pi; end
    if numel(x) >= 17
        cfg.lox0 = x(16);
        cfg.lh20 = x(17);
        cfg.useExplicitTanks = true;
        cfg.propellant0 = cfg.lox0 + cfg.lh20;
    end
elseif isfield(P, 'planar') && isfield(P.planar, 'x0')
    x = P.planar.x0(:);
    cfg.x0 = x(1);
    cfg.vx0 = x(2);
    cfg.altitude0 = x(3);
    cfg.velocity0 = x(4);
    cfg.pitch0_deg = x(5) * 180 / pi;
    cfg.pitchRate0_deg_s = x(6) * 180 / pi;
    cfg.propellant0 = x(7) - cfg.dryMass;
    if isfield(P.planar, 'gimbalLimit'), cfg.gimbalLimit_deg = P.planar.gimbalLimit * 180 / pi; end
end
if isfield(R, 'altitude') && ~isempty(R.altitude)
    cfg.loadedReplay = struct('eventTime', [], 'eventID', []);
    if isfield(R, 'eventTime'), cfg.loadedReplay.eventTime = R.eventTime; end
    if isfield(R, 'eventID'), cfg.loadedReplay.eventID = R.eventID; end
    if isfield(R, 'failure'), cfg.loadedReplay.failure = R.failure; end
    if isfield(R, 'case13'), cfg.loadedReplay.case13 = R.case13; end
    if isfield(R, 'case14'), cfg.loadedReplay.case14 = R.case14; end
end
cfg = fillGatesFromP(cfg, P);
cfg.engineIdentity = sprintf('Archived MATLAB engine: %.2f kN, Isp %.1f s.', ...
    cfg.maxThrust / 1000, cfg.Isp);

end

function cfg = readV34(cfg, P)

cfg.ofConstant = P.v34.of1;
cfg.ofMode = 'constant';
cfg.scheduleOF = nan(1, 5);
cfg.scheduleAlt = nan(1, 4);
if isfield(P.v34, 'scheduleOF') && numel(P.v34.scheduleOF) >= 2
    cfg.ofMode = 'schedule';
    cfg.scheduleOF(1:numel(P.v34.scheduleOF)) = P.v34.scheduleOF(:).';
    if isfield(P.v34, 'scheduleAlt_m')
        nAlt = numel(P.v34.scheduleAlt_m);
        cfg.scheduleAlt(1:nAlt) = P.v34.scheduleAlt_m(:).';
    end
    cfg.ofConstant = P.v34.scheduleOF(1);
elseif isfield(P.v34, 'of2') && isfinite(P.v34.switchAltitude_m) && ...
        abs(P.v34.of2 - P.v34.of1) > 1e-12
    cfg.ofMode = 'schedule';
    cfg.scheduleOF(1:2) = [P.v34.of1 P.v34.of2];
    cfg.scheduleAlt(1) = P.v34.switchAltitude_m;
end
if isfield(P.v34, 'inventoryOF') && isfinite(P.v34.inventoryOF)
    cfg.tankSplitOF = P.v34.inventoryOF;
end
cfg = readRigidFailure(cfg, P);
if isfield(P.v34, 'thrustLoss') && isfinite(P.v34.thrustLoss)
    cfg.thrustLoss = P.v34.thrustLoss;
end
cfg.guidanceMode = 'track';

end

function cfg = readRigidFailure(cfg, P)

if ~isfield(P, 'rigid')
    return
end
cfg.failureEnabled = logical(P.rigid.failureEnabled);
if isfield(P.rigid, 'failureAltitude'), cfg.triggerAltitude = P.rigid.failureAltitude; end
if isfield(P.rigid, 'healthAfter') && isfinite(P.rigid.healthAfter)
    cfg.thrustLoss = max(0, 1 - P.rigid.healthAfter);
end
cfg.failureEnabled = cfg.failureEnabled && cfg.thrustLoss > 0;

end

function cfg = readPlanar(cfg, P, R)

cfg.guidanceNote = ['Planar pitch guidance. A timed trigger and hold-then-descend ' ...
    'are not in this solver. A stored mid-run pitch kick is replay-only unless the perturb was saved.'];
lostPerturb = isfield(R, 'perturbTime') && isfinite(R.perturbTime);
stored = isfield(P.planar, 'failureEnabled') && logical(P.planar.failureEnabled);
if lostPerturb && ~stored
    cfg.reproducibility = 'replay-only';
    cfg.solverKind = 'replay-only';
    cfg.missing = "planar perturb (trigger altitude, pitch kick dTheta, post-event health, lock, gimbal limit). Only R.perturbTime is saved";
    return
end
cfg.reproducibility = 'reproduce';
cfg.perturb = struct('enabled', false, 'altitude', cfg.triggerAltitude, ...
    'dTheta', 0, 'lock', false, 'health', 1, 'gimbalLimit', cfg.gimbalLimit_deg * pi / 180);
if stored
    cfg.failureEnabled = true;
    cfg.triggerAltitude = P.planar.failureAltitude;
    cfg.thrustLoss = max(0, 1 - P.planar.healthAfter);
    cfg.lockGimbal = logical(P.planar.lockGimbal) || logical(P.planar.lockAfter);
    cfg.perturb.enabled = true;
    cfg.perturb.altitude = cfg.triggerAltitude;
    cfg.perturb.health = P.planar.healthAfter;
    cfg.perturb.lock = cfg.lockGimbal;
    cfg.perturb.dTheta = 0;
    if isfield(P.planar, 'gimbalLimitAfter') && isfinite(P.planar.gimbalLimitAfter)
        cfg.perturb.gimbalLimit = P.planar.gimbalLimitAfter;
    end
end

end

function cfg = readCase14(cfg, P, R)

cfg.guidanceNote = 'Case 14 can continue tracking, brake at the disturbance, or brake at a later altitude.';
if ~isfield(R, 'case14') || ~isfield(R.case14, 'mode') || ...
        ~isfield(R.case14, 'disturbAltitude') || ~isfield(R.case14, 'dVcross_mps')
    cfg.reproducibility = 'replay-only';
    cfg.solverKind = 'replay-only';
    cfg.missing = "Case 14 mode, disturbance altitude, and cross-track delta-v";
    return
end
cfg.reproducibility = 'reproduce';
cfg.guidanceMode = char(string(R.case14.mode));
cfg.disturbAltitude = R.case14.disturbAltitude;
cfg.crossTrack_mps = R.case14.dVcross_mps;
if isfield(R.case14, 'switchAltitude')
    cfg.switchAltitude = R.case14.switchAltitude;
end
cfg.case14opts = struct( ...
    'mode', cfg.guidanceMode, ...
    'disturbAltitude_m', cfg.disturbAltitude, ...
    'dVcross_mps', cfg.crossTrack_mps, ...
    'switchAltitude_m', cfg.switchAltitude);
if isfield(P, 'case14') && isfield(P.case14, 'brakeFirst')
    cfg.guidanceNote = sprintf(['Case 14 mode %s. Cross-track %.3g m/s at %.6g m. ' ...
        'Saved brakeFirst flag on P is the baseline value; the mode above is the flown schedule.'], ...
        cfg.guidanceMode, cfg.crossTrack_mps, cfg.disturbAltitude);
end

end

function cfg = readJam(cfg, P, R)

alt = nan;
if isfield(P, 'case13') && isfield(P.case13, 'jamAltitude')
    alt = P.case13.jamAltitude;
elseif isfield(R, 'case13') && isfield(R.case13, 'jamAltitude')
    alt = R.case13.jamAltitude;
elseif isfield(P, 'rigid') && isfield(P.rigid, 'failureAltitude')
    alt = P.rigid.failureAltitude;
end
cfg.jamAltitude = alt;
cfg.jamGimbal = true;
cfg.guidanceNote = 'Gimbal jam holds the nozzle at the angle it had when altitude first descended through the trigger.';
if ~isfinite(alt)
    cfg.reproducibility = 'replay-only';
    cfg.solverKind = 'replay-only';
    cfg.missing = "gimbal-jam trigger altitude";
else
    cfg.reproducibility = 'reproduce';
end
cfg = readRigidFailure(cfg, P);
cfg.failureEnabled = false;

end

function cfg = fillGatesFromP(cfg, P)

if isfield(P, 'requirements')
    if isfield(P.requirements, 'maxTouchdownSpeed')
        cfg.vzLimit = P.requirements.maxTouchdownSpeed;
    end
    if isfield(P.requirements, 'minPropellant')
        cfg.reserveKg = P.requirements.minPropellant;
    end
end
if isfield(P, 'rigid') && isfield(P.rigid, 'maxMiss')
    cfg.missLimit = P.rigid.maxMiss;
elseif isfield(P, 'planar') && isfield(P.planar, 'maxMiss')
    cfg.missLimit = P.planar.maxMiss;
end
cfg.pitchLimit = 8;
cfg.rollLimit = 8;
cfg.gateOverride = false;
cfg.gateNote = sprintf(['Source gates: vertical speed %.3g m/s, pad miss %.3g m, ' ...
    'peak pitch/roll %.3g deg (hardcoded in the rigid and V3.4 scorers), total reserve %.3g kg. ' ...
    'An experimental override is labeled and does not replace the 8 deg scorer.'], ...
    cfg.vzLimit, cfg.missLimit, cfg.pitchLimit, cfg.reserveKg);

end

function report = validateConfig(cfg)

cfg = mergeOnto(blankConfig(), cfg);
report.ok = true;
report.errors = strings(0, 1);
report.warnings = strings(0, 1);
if strcmp(cfg.reproducibility, 'replay-only')
    report.ok = false;
    report.errors(end + 1) = "Replay only. Missing inputs: " + strjoin(cfg.missing, '; ');
end
if cfg.legacyRunner && strcmp(cfg.engineModel, 'archived') && ~cfg.gateOverride
    legacy = CAT_CustomLab('validate', cfg);
    report.ok = report.ok && legacy.ok;
    report.errors = [report.errors; legacy.errors(:)];
    report.warnings = [report.warnings; legacy.warnings(:)];
    report.cfg = cfg;
    return
end
if strcmp(cfg.engineModel, 'archived')
    if ~strcmp(cfg.ofMode, 'constant')
        report.ok = false;
        report.errors(end + 1) = "An O/F schedule needs the built-in CEA table or an imported table.";
    end
else
    if ~strcmp(cfg.model, 'rigid') && ~strcmp(cfg.solverKind, 'v34')
        report.ok = false;
        report.errors(end + 1) = "The CEA and imported tables run on the 3-D V3.4 solver. Use 3-D rigid, or switch back to the archived engine.";
    end
    ratios = activeRatios(cfg);
    if isempty(ratios)
        report.ok = false;
        report.errors(end + 1) = "Enter a positive O/F. Blank ratios are not snapped to a knot.";
    end
    for k = 1:numel(ratios)
        try
            evaluateRatio(ratios(k), cfg);
        catch ME
            report.ok = false;
            report.errors(end + 1) = string(ME.message);
        end
    end
    if strcmp(cfg.ofMode, 'schedule')
        ratios = finitePositive(cfg.scheduleOF);
        alts = cfg.scheduleAlt(isfinite(cfg.scheduleAlt));
        if numel(ratios) < 2
            report.ok = false;
            report.errors(end + 1) = "A schedule needs at least two positive O/F values.";
        end
        if numel(alts) ~= numel(ratios) - 1
            report.ok = false;
            report.errors(end + 1) = "Each step after the first needs one descending altitude.";
        elseif any(diff(alts) >= -1e-9)
            report.ok = false;
            report.errors(end + 1) = "Schedule altitudes must be strictly descending.";
        end
    end
    if strcmp(cfg.engineModel, 'imported') && ...
            (~isstruct(cfg.engineTable) || ~isfield(cfg.engineTable, 'OF'))
        report.ok = false;
        report.errors(end + 1) = "Import an engine table before running an imported-engine case.";
    end
end
if strcmp(cfg.solverKind, 'jam') && ~strcmp(cfg.model, 'rigid')
    report.ok = false;
    report.errors(end + 1) = "Gimbal jam is available on the 3-D rigid solver.";
end
if cfg.jamGimbal && strcmp(cfg.solverKind, 'v34')
    report.ok = false;
    report.errors(end + 1) = "The V3.4 mixture solver does not jam the gimbal. Load a rigid jam case to edit that event.";
end
if ~strcmp(cfg.guidanceMode, 'track') && ~strcmp(cfg.solverKind, 'case14')
    report.ok = false;
    report.errors(end + 1) = "Braking-first is available on a Case 14 clone. This solver keeps continued tracking.";
end
if cfg.completeShutdown
    report.ok = false;
    report.errors(end + 1) = "Complete shutdown stays disabled until a zero-thrust action is verified.";
end
if cfg.propellant0 < 0 || cfg.dryMass <= 0
    report.ok = false;
    report.errors(end + 1) = "Dry mass must be positive and propellant cannot be negative.";
end
if cfg.useExplicitTanks && (~isfinite(cfg.lox0) || ~isfinite(cfg.lh20) || cfg.lox0 < 0 || cfg.lh20 < 0)
    report.ok = false;
    report.errors(end + 1) = "Explicit LOX and LH2 masses must be finite and nonnegative.";
end
report.cfg = cfg;

end

function text = previewText(cfg)

cfg = mergeOnto(blankConfig(), cfg);
lines = strings(0, 1);
lines(end + 1) = "Configured triggers, in the order the selected solver arms them:";
if strcmp(cfg.solverKind, 'case14')
    lines(end + 1) = sprintf('  1. First descending %.6g m → cross-track %+.3g m/s, then mode %s.', ...
        cfg.disturbAltitude, cfg.crossTrack_mps, cfg.guidanceMode);
    if strcmp(cfg.guidanceMode, 'late') && isfinite(cfg.switchAltitude)
        lines(end + 1) = sprintf('  2. First descending %.6g m → braking-first.', cfg.switchAltitude);
    elseif strcmp(cfg.guidanceMode, 'early')
        lines(end + 1) = "  2. Braking-first starts at the disturbance.";
    else
        lines(end + 1) = "  2. Continued pad tracking after the disturbance.";
    end
end
if cfg.failureEnabled
    lines(end + 1) = sprintf('  Thrust loss %.1f%% at first descending %.6g m (health %.3f).', ...
        100 * cfg.thrustLoss, cfg.triggerAltitude, 1 - cfg.thrustLoss);
else
    lines(end + 1) = "  Thrust loss: off.";
end
if cfg.lockGimbal
    lines(end + 1) = "  Lock gimbal at 0 deg when the fault arms.";
end
if cfg.jamGimbal || strcmp(cfg.solverKind, 'jam')
    lines(end + 1) = sprintf('  Jam at the actual nozzle angle at first descending %.6g m.', cfg.jamAltitude);
end
if strcmp(cfg.ofMode, 'schedule')
    ratios = finitePositive(cfg.scheduleOF);
    alts = cfg.scheduleAlt(isfinite(cfg.scheduleAlt));
    lines(end + 1) = "  Mixture steps: " + strjoin(string(compose('%g', ratios)), ' → ');
    if ~isempty(alts)
        lines(end + 1) = "  Switch altitudes [m]: " + strjoin(string(compose('%g', alts)), ', ');
    end
elseif ~strcmp(cfg.engineModel, 'archived')
    lines(end + 1) = sprintf('  Constant commanded O/F %g. Tank split O/F %g.', ...
        cfg.ofConstant, cfg.tankSplitOF);
end
lines(end + 1) = "Timed triggers and hold-then-descend: not offered. These solvers arm on a first descending altitude.";
lines(end + 1) = "Complete shutdown: disabled.";
lines(end + 1) = replayStatus(cfg);
text = char(strjoin(lines, newline));

end

function line = replayStatus(cfg)

line = "Saved replay events: none loaded.";
if ~isfield(cfg, 'loadedReplay') || ~isstruct(cfg.loadedReplay) || ~isfield(cfg.loadedReplay, 'eventTime')
    return
end
R = cfg.loadedReplay;
bits = strings(0, 1);
if isfield(R, 'eventTime') && ~isempty(R.eventTime)
    bits(end + 1) = sprintf('%d stored event times', numel(R.eventTime));
end
if isfield(R, 'failure') && isfield(R.failure, 'time') && isfinite(R.failure.time)
    bits(end + 1) = sprintf('thrust-loss reached at %.6f s', R.failure.time);
elseif cfg.failureEnabled
    bits(end + 1) = "configured thrust loss was not reached in the saved replay";
end
if isfield(R, 'case13') && isfield(R.case13, 'jamTime') && isfinite(R.case13.jamTime)
    bits(end + 1) = sprintf('jam reached at %.6f s', R.case13.jamTime);
end
if isfield(R, 'case14') && isfield(R.case14, 'disturbTime') && isfinite(R.case14.disturbTime)
    bits(end + 1) = sprintf('cross-track reached at %.6f s', R.case14.disturbTime);
    if isfield(R.case14, 'switchTime') && isfinite(R.case14.switchTime)
        bits(end + 1) = sprintf('braking switch reached at %.6f s', R.case14.switchTime);
    elseif strcmp(cfg.guidanceMode, 'late')
        bits(end + 1) = "late braking switch was not reached";
    end
end
if isempty(bits)
    return
end
line = "Saved replay: " + strjoin(bits, '; ') + ".";

end

function out = runConfig(cfg)

v = validateConfig(cfg);
if ~v.ok
    error('CAT_CustomScenario:Invalid', strjoin(v.errors, '; '));
end
cfg = v.cfg;
if (cfg.legacyRunner || strcmp(cfg.solverKind, 'archived')) && ...
        strcmp(cfg.engineModel, 'archived') && ~cfg.gateOverride
    out = CAT_CustomLab('run', cfg);
    return
end
if strcmp(cfg.solverKind, 'archived')
    cfg.solverKind = cfg.model;
    if cfg.jamGimbal
        cfg.solverKind = 'jam';
    end
end
if strcmp(cfg.reproducibility, 'replay-only')
    error('CAT_CustomScenario:ReplayOnly', ...
        'Replay only. Missing inputs: %s', strjoin(cfg.missing, '; '));
end
[P, cfg] = materialize(cfg);
R = dispatch(P, cfg);
cfg = attachReport(cfg, R);
cfg.schema = 2;
cfg.legacyRunner = false;
out = saveCustom(R, P, cfg);

end

function [P, cfg] = materialize(cfg)

dirty = isDirty(cfg);
if cfg.hasResolved && ~dirty
    P = cfg.resolvedP;
else
    if cfg.hasResolved
        [P, cfg] = applyAll(cfg.resolvedP, cfg);
    else
        P = freshShell(cfg);
        [P, cfg] = applyAll(P, cfg);
    end
end
P = resetRuntime(P, cfg);

end

function P = freshShell(cfg)

P = CAT_Parameters();
if strcmp(cfg.solverKind, 'planar')
    P = CAT_PlanarConfigure(P);
elseif any(strcmp(cfg.solverKind, {'rigid', 'jam', 'case14', 'v34'}))
    P = CAT_RigidConfigure(P);
end
if strcmp(cfg.solverKind, 'v34')
    P.failure.enabled = false;
    P.engine.nominalHealth = 1;
    P.case14.brakeFirst = false;
    P.sim.dynamicsModel = 'rigid-v34';
    P.v34.active = true;
    P.v34.anchorThrust_N = 44500;
    P.v34.phase = 1;
end

end

function [P, cfg] = applyAll(P, cfg)

[lox, lh2, prop] = tanksOf(cfg);
if strcmp(cfg.solverKind, 'oned')
    P.initial.altitude = cfg.altitude0;
    P.initial.velocity = cfg.velocity0;
    P.vehicle.dryMass = cfg.dryMass;
    P.vehicle.propellantMass = prop;
    P.vehicle.wetMass = cfg.dryMass + prop;
    P.initial.mass = P.vehicle.wetMass;
    P.initial.propellant = prop;
    P.engine.maxThrust = cfg.maxThrust;
    P.engine.Isp = cfg.Isp;
    P.engine.exhaustVelocity = cfg.Isp * P.env.g0;
    P.engine.maxMassFlow = cfg.maxThrust / max(P.engine.exhaustVelocity, eps);
    P.engine.minThrottle = cfg.minThrottle;
    P.engine.maxThrottle = cfg.maxThrottle;
    P.failure.enabled = logical(cfg.failureEnabled);
    P.failure.thrustLoss = cfg.thrustLoss;
    P.failure.triggerAltitude = cfg.triggerAltitude;
    P.failure.healthAfter = 1 - cfg.thrustLoss;
    P = applyGates(P, cfg);
    return
end

if ~isfield(P, 'rigid')
    P = CAT_RigidConfigure(P);
end
x = P.rigid.x0(:);
if numel(x) < 15
    x(15, 1) = 0;
end
x(1) = cfg.x0;
x(2) = cfg.y0;
x(3) = cfg.altitude0;
x(4) = cfg.vx0;
x(5) = cfg.vy0;
x(6) = cfg.velocity0;
x(7) = cfg.roll0_deg * pi / 180;
x(8) = cfg.pitch0_deg * pi / 180;
x(9) = cfg.yaw0_deg * pi / 180;
x(10) = cfg.rollRate0_deg_s * pi / 180;
x(11) = cfg.pitchRate0_deg_s * pi / 180;
x(12) = cfg.yawRate0_deg_s * pi / 180;
x(13) = cfg.dryMass + prop;
if strcmp(cfg.solverKind, 'v34') || numel(P.rigid.x0) >= 17
    x(16, 1) = lox;
    x(17, 1) = lh2;
end
P.rigid.x0 = x;
P.vehicle.dryMass = cfg.dryMass;
P.vehicle.propellantMass = prop;
P.vehicle.wetMass = cfg.dryMass + prop;
P.initial.mass = P.vehicle.wetMass;
P.initial.altitude = cfg.altitude0;
P.initial.velocity = cfg.velocity0;
P.initial.propellant = prop;
P.rigid.gimbalLimit = cfg.gimbalLimit_deg * pi / 180;
P.rigid.gimbalRate = cfg.gimbalRateLimit_deg_s * pi / 180;
P.engine.minThrottle = cfg.minThrottle;
P.engine.maxThrottle = cfg.maxThrottle;
if ~isfield(P, 'sim'), P.sim = struct(); end
P.sim.missionX0 = cfg.padX;
P.sim.missionY0 = cfg.padY;
P.rigid.failureEnabled = logical(cfg.failureEnabled);
P.rigid.failureAltitude = cfg.triggerAltitude;
P.rigid.healthAfter = 1 - cfg.thrustLoss;

if strcmp(cfg.solverKind, 'planar')
    P.planar.x0(1) = cfg.x0;
    P.planar.x0(2) = cfg.vx0;
    P.planar.x0(3) = cfg.altitude0;
    P.planar.x0(4) = cfg.velocity0;
    P.planar.x0(5) = cfg.pitch0_deg * pi / 180;
    P.planar.x0(6) = cfg.pitchRate0_deg_s * pi / 180;
    P.planar.x0(7) = cfg.dryMass + prop;
    P.planar.gimbalLimit = cfg.gimbalLimit_deg * pi / 180;
    P.planar.lockGimbal = logical(cfg.lockGimbal);
    cfg.perturb.enabled = logical(cfg.failureEnabled);
    cfg.perturb.altitude = cfg.triggerAltitude;
    cfg.perturb.dTheta = 0;
    cfg.perturb.lock = logical(cfg.lockGimbal);
    cfg.perturb.health = 1 - cfg.thrustLoss;
    cfg.perturb.gimbalLimit = cfg.gimbalLimit_deg * pi / 180;
end

if strcmp(cfg.solverKind, 'v34')
    if ~isfield(P, 'v34'), P.v34 = struct(); end
    P.v34.active = true;
    P.v34.of1 = cfg.ofConstant;
    P.v34.of2 = cfg.ofConstant;
    P.v34.switchAltitude_m = NaN;
    if isfield(P.v34, 'scheduleOF'), P.v34 = rmfield(P.v34, 'scheduleOF'); end
    if isfield(P.v34, 'scheduleAlt_m'), P.v34 = rmfield(P.v34, 'scheduleAlt_m'); end
    if strcmp(cfg.ofMode, 'schedule')
        ratios = finitePositive(cfg.scheduleOF);
        alts = cfg.scheduleAlt(isfinite(cfg.scheduleAlt));
        if numel(ratios) == 2 && numel(alts) == 1
            P.v34.of1 = ratios(1);
            P.v34.of2 = ratios(2);
            P.v34.switchAltitude_m = alts(1);
        else
            P.v34.scheduleOF = ratios(:).';
            P.v34.scheduleAlt_m = alts(:).';
            P.v34.of1 = ratios(1);
            P.v34.of2 = ratios(end);
        end
    end
    P.v34.LOX0_kg = lox;
    P.v34.LH20_kg = lh2;
    P.v34.inventoryOF = cfg.tankSplitOF;
    P.v34.thrustLoss = cfg.thrustLoss;
    P.failure.enabled = false;
    if strcmp(cfg.engineModel, 'imported')
        P.v34.engineTable = cfg.engineTable;
    elseif isfield(P.v34, 'engineTable')
        P.v34 = rmfield(P.v34, 'engineTable');
    end
    anchor = 44500;
    if isfield(cfg, 'baseline') && isfield(cfg.baseline, 'maxThrust') && ...
            abs(cfg.maxThrust - cfg.baseline.maxThrust) <= 1e-6
        if isfield(P.v34, 'thrustScale')
            P.v34 = rmfield(P.v34, 'thrustScale');
        end
    elseif abs(cfg.maxThrust - anchor) > 1e-6
        P.v34.thrustScale = cfg.maxThrust / anchor;
    end
end

if strcmp(cfg.solverKind, 'case14')
    cfg.case14opts.mode = cfg.guidanceMode;
    cfg.case14opts.disturbAltitude_m = cfg.disturbAltitude;
    cfg.case14opts.dVcross_mps = cfg.crossTrack_mps;
    cfg.case14opts.switchAltitude_m = cfg.switchAltitude;
end

if strcmp(cfg.solverKind, 'jam')
    if ~isfield(P, 'case13'), P.case13 = struct(); end
    P.case13.jam = true;
    P.case13.jamAltitude = cfg.jamAltitude;
    P.case13.holdGimbal = false;
end

P = applyGates(P, cfg);

end

function P = applyGates(P, cfg)

if ~cfg.gateOverride
    return
end
if ~isfield(P, 'requirements'), P.requirements = struct(); end
P.requirements.maxTouchdownSpeed = cfg.vzLimit;
P.requirements.minPropellant = cfg.reserveKg;
if isfield(P, 'rigid')
    P.rigid.maxMiss = cfg.missLimit;
end
if isfield(P, 'planar')
    P.planar.maxMiss = cfg.missLimit;
end

end

function P = resetRuntime(P, cfg)

if ~strcmp(cfg.solverKind, 'v34') || ~isfield(P, 'v34')
    if strcmp(cfg.solverKind, 'jam') && isfield(P, 'case13')
        P.case13.holdGimbal = false;
        if isfield(P.case13, 'heldRoll'), P.case13 = rmfield(P.case13, 'heldRoll'); end
        if isfield(P.case13, 'heldPitch'), P.case13 = rmfield(P.case13, 'heldPitch'); end
    end
    return
end
P.v34.phase = 1;
P.v34.depleted = false;
P.v34.switchTime_s = NaN;
P.v34.switchTimes_s = [];
P.v34.failureTime_s = NaN;
if isfield(P, 'engine') && isfield(P.engine, 'nominalHealth')
    P.v34.segmentHealth = P.engine.nominalHealth;
end

end

function R = dispatch(P, cfg)

switch cfg.solverKind
    case 'oned'
        R = CAT_Simulate(P);
    case 'planar'
        R = CAT_PlanarRunV31(P, cfg.perturb);
    case 'rigid'
        R = CAT_RigidSimulateV31(P);
    case 'v34'
        R = CAT_V34_Simulate(P);
    case 'case14'
        R = CAT_Case14_Simulate(P, cfg.case14opts);
    case 'jam'
        R = CAT_CustomLab_JamRigid(P, cfg.jamAltitude);
    otherwise
        error('Solver %s cannot be run from the scenario editor.', cfg.solverKind);
end

end

function cfg = attachReport(cfg, R)

rep = struct();
rep.gateSet = 'source';
if cfg.gateOverride
    rep.gateSet = 'experimental override';
end
rep.touchdownSpeed_mps = nan;
rep.padMiss_m = nan;
rep.peakPitch_deg = nan;
rep.peakRoll_deg = nan;
rep.totalRemaining_kg = nan;
rep.reservePass = false;
rep.mission = false;
if isfield(R, 'metrics')
    m = R.metrics;
    if isfield(m, 'finalVelocity'), rep.touchdownSpeed_mps = abs(m.finalVelocity); end
    if isfield(m, 'finalMiss'), rep.padMiss_m = m.finalMiss; end
    if isfield(m, 'maxPitchDeg'), rep.peakPitch_deg = m.maxPitchDeg; end
    if isfield(m, 'maxRollDeg'), rep.peakRoll_deg = m.maxRollDeg; end
    if isfield(m, 'fuelRemaining'), rep.totalRemaining_kg = m.fuelRemaining; end
    if isfield(m, 'reserveSatisfied'), rep.reservePass = logical(m.reserveSatisfied); end
    if isfield(m, 'missionSuccess'), rep.mission = logical(m.missionSuccess); end
end
rep.loxRemaining_kg = nan;
rep.lh2Remaining_kg = nan;
rep.usable_kg = nan;
rep.stranded_kg = nan;
rep.bothTanksEmpty = false;
if isfield(R, 'LOX') && isfield(R, 'LH2')
    rep.loxRemaining_kg = R.LOX(end);
    rep.lh2Remaining_kg = R.LH2(end);
    ofEnd = cfg.ofConstant;
    if isfield(R, 'OF') && ~isempty(R.OF) && isfinite(R.OF(end))
        ofEnd = R.OF(end);
    end
    rep.usable_kg = usableMass(rep.loxRemaining_kg, rep.lh2Remaining_kg, ofEnd);
    rep.stranded_kg = max(rep.loxRemaining_kg + rep.lh2Remaining_kg - rep.usable_kg, 0);
    rep.bothTanksEmpty = rep.loxRemaining_kg <= 0.001 && rep.lh2Remaining_kg <= 0.001;
end
rep.attitudeLimitNote = ['Peak pitch and roll use the solver 8 deg gate. ' ...
    'Form limits are experimental and reported separately.'];
rep.experimentalAttitudeOK = rep.peakPitch_deg <= cfg.pitchLimit && ...
    rep.peakRoll_deg <= cfg.rollLimit;
rep.experimentalSpeedOK = rep.touchdownSpeed_mps <= cfg.vzLimit;
rep.experimentalMissOK = rep.padMiss_m <= cfg.missLimit;
rep.experimentalReserveOK = rep.totalRemaining_kg >= cfg.reserveKg;
cfg.report = rep;

end

function out = saveCustom(R, P, cfg)

outDir = fullfile('Results', 'V33_Custom');
if ~isfolder(outDir), mkdir(outDir); end
cfg.tag = regexprep(char(string(cfg.tag)), '[^A-Za-z0-9_\-]', '');
if strlength(string(cfg.tag)) == 0, cfg.tag = 'custom'; end
if strlength(string(cfg.displayName)) == 0, cfg.displayName = cfg.tag; end
stamp = datestr(now, 'yyyymmdd_HHMMSS'); %#ok<DATST>
cfg.runId = sprintf('%s_%s', cfg.tag, stamp);
if ~isfield(P, 'sim'), P.sim = struct(); end
P.sim.fileTag = ['Custom_' cfg.tag];
P.sim.caseLabel = ['CASE 10 | CUSTOM ' char(string(cfg.displayName))];
P.sim.registryId = ['CUSTOM-' cfg.tag];
P.sim.displayName = cfg.displayName;
P.sim.dynamicsModel = cfg.model;
file = fullfile(outDir, sprintf('CAT_Custom_%s.mat', cfg.runId));
if ~contains(file, fullfile('Results', 'V33_Custom'))
    error('Custom runs must stay under Results/V33_Custom.');
end
save(file, 'R', 'P', 'cfg', '-v7.3');
out.file = file;
out.R = R;
out.P = P;
out.cfg = cfg;
if isfield(cfg, 'report')
    out.report = cfg.report;
end
out.metrics = R.metrics;
fprintf('Scenario run saved: %s  (%s)\n', cfg.displayName, file);

end

function out = runSweep(cfg, fieldName, values)

fieldName = char(string(fieldName));
allowed = {'propellant0', 'altitude0', 'ofConstant', 'thrustLoss', 'triggerAltitude', 'maxThrust'};
if ~ismember(fieldName, allowed)
    error('Sweep field %s is not a single editable input.', fieldName);
end
values = double(values(:).');
if numel(values) < 2 || numel(values) > 5
    error('A scenario sweep takes 2 to 5 values. The 500-run Monte Carlo stays on CAT_V34_PairedMC.');
end
v = validateConfig(cfg);
if ~v.ok
    error('CAT_CustomScenario:Invalid', strjoin(v.errors, '; '));
end
n = numel(values);
speed = nan(1, n);
miss = nan(1, n);
fuel = nan(1, n);
mission = false(1, n);
for k = 1:n
    one = cfg;
    one.(fieldName) = values(k);
    one.displayName = sprintf('%s %s=%g', cfg.displayName, fieldName, values(k));
    one.tag = sprintf('sweep%d', k);
    one.legacyRunner = false;
    if strcmp(fieldName, 'propellant0')
        one.useExplicitTanks = false;
    end
    outRun = runConfig(one);
    speed(k) = abs(outRun.R.metrics.finalVelocity);
    if isfield(outRun.R.metrics, 'finalMiss')
        miss(k) = outRun.R.metrics.finalMiss;
    end
    fuel(k) = outRun.R.metrics.fuelUsed;
    mission(k) = logical(outRun.R.metrics.missionSuccess);
end
T = table(values(:), speed(:), miss(:), fuel(:), mission(:), ...
    'VariableNames', {fieldName, 'touchdownSpeed_mps', 'padMiss_m', 'fuelUsed_kg', 'missionSuccess'});
outDir = fullfile('Results', 'V33_Custom', 'Sweeps');
if ~isfolder(outDir), mkdir(outDir); end
file = fullfile(outDir, sprintf('CAT_Sweep_%s_%s.csv', fieldName, datestr(now, 'yyyymmdd_HHMMSS'))); %#ok<DATST>
writetable(T, file);
out.file = file;
out.table = T;

end

function cmp = compareRuns(A, B)

cmp.tolerances = struct( ...
    'event_s', 1e-4, ...
    'altitude_m', 1e-3, ...
    'position_m', 1e-3, ...
    'fuel_kg', 1e-3, ...
    'speed_mps', 1e-4, ...
    'miss_m', 1e-3);
cmp.dTime_s = abs(A.time(end) - B.time(end));
cmp.dFuel_kg = abs((A.mass(1) - A.mass(end)) - (B.mass(1) - B.mass(end)));
cmp.dSpeed_mps = abs(A.velocity(end) - B.velocity(end));
zB = interp1(B.time, B.altitude, A.time, 'linear', 'extrap');
cmp.dAltitude_m = max(abs(zB - A.altitude));
cmp.dPosition_m = 0;
if isfield(A, 'x') && isfield(B, 'x')
    xB = interp1(B.time, B.x, A.time, 'linear', 'extrap');
    cmp.dPosition_m = max(abs(xB - A.x));
end
if isfield(A, 'y') && isfield(B, 'y')
    yB = interp1(B.time, B.y, A.time, 'linear', 'extrap');
    cmp.dPosition_m = max(cmp.dPosition_m, max(abs(yB - A.y)));
end
cmp.dMiss_m = 0;
if isfield(A, 'metrics') && isfield(B, 'metrics') && ...
        isfield(A.metrics, 'finalMiss') && isfield(B.metrics, 'finalMiss')
    cmp.dMiss_m = abs(A.metrics.finalMiss - B.metrics.finalMiss);
end
cmp.missionMatch = true;
if isfield(A, 'metrics') && isfield(B, 'metrics') && ...
        isfield(A.metrics, 'missionSuccess') && isfield(B.metrics, 'missionSuccess')
    cmp.missionMatch = logical(A.metrics.missionSuccess) == logical(B.metrics.missionSuccess);
end
[cmp.dEvent_s, cmp.eventCountMatch] = eventGap(A, B);
tol = cmp.tolerances;
cmp.ok = cmp.dTime_s <= 1e-3 && cmp.dFuel_kg <= tol.fuel_kg && ...
    cmp.dSpeed_mps <= tol.speed_mps && cmp.dAltitude_m <= tol.altitude_m && ...
    cmp.dPosition_m <= tol.position_m && cmp.dMiss_m <= tol.miss_m && ...
    cmp.missionMatch && cmp.eventCountMatch && cmp.dEvent_s <= tol.event_s;

end

function text = ceilingText(cfg)

cfg = mergeOnto(blankConfig(), cfg);
if strcmp(cfg.engineModel, 'archived')
    text = sprintf(['Archived engine: rated %.2f kN, Isp %.1f s. ' ...
        'Commanded O/F is not used. Tank split, when estimated, stays at O/F %.3g.'], ...
        cfg.maxThrust / 1000, cfg.Isp, cfg.tankSplitOF);
    return
end
if strcmp(cfg.engineModel, 'imported') && (~isstruct(cfg.engineTable) || ~isfield(cfg.engineTable, 'OF'))
    text = 'Import a table before selecting ratios. Uncovered ratios are rejected, not extrapolated.';
    return
end
ratios = activeRatios(cfg);
if isempty(ratios)
    text = 'Enter a positive O/F. The table will not snap it to a knot.';
    return
end
lines = strings(0, 1);
lines(end + 1) = string(cfg.engineIdentity);
for k = 1:numel(ratios)
    try
        E = evaluateRatio(ratios(k), cfg);
        lines(end + 1) = sprintf('O/F %g: healthy ceiling %.2f kN, Ivac %.1f s (%.0f m/s).', ...
            ratios(k), E.Ffull_N / 1000, E.Ivac_mps / 9.80665, E.Ivac_mps); %#ok<AGROW>
    catch ME
        lines(end + 1) = string(ME.message); %#ok<AGROW>
    end
end
lines(end + 1) = sprintf('Starting tank split O/F %g is not the commanded engine O/F.', cfg.tankSplitOF);
text = char(strjoin(lines, newline));

end

function E = evaluateRatio(of, cfg)

if strcmp(cfg.engineModel, 'imported')
    E = CAT_V34_EngineTable('evaluate', of, cfg.engineTable);
else
    E = CAT_V34_EngineTable('evaluate', of);
end

end

function ratios = activeRatios(cfg)

if strcmp(cfg.ofMode, 'schedule')
    ratios = finitePositive(cfg.scheduleOF);
else
    ratios = cfg.ofConstant;
    if ~isfinite(ratios) || ratios <= 0
        ratios = zeros(1, 0);
    end
end

end

function values = finitePositive(values)

values = double(values(:).');
values = values(isfinite(values) & values > 0);

end

function [lox, lh2, prop] = tanksOf(cfg)

if cfg.useExplicitTanks && isfinite(cfg.lox0) && isfinite(cfg.lh20)
    lox = cfg.lox0;
    lh2 = cfg.lh20;
    prop = lox + lh2;
    return
end
prop = cfg.propellant0;
split = cfg.tankSplitOF;
if ~isfinite(split) || split <= 0
    split = 5.5;
end
lh2 = prop / (1 + split);
lox = prop - lh2;

end

function mass = usableMass(lox, lh2, of)

lox = max(lox, 0);
lh2 = max(lh2, 0);
if ~isfinite(of) || of <= 0
    mass = 0;
    return
end
mass = min(lox * (1 + of) / of, lh2 * (1 + of));

end

function dirty = isDirty(cfg)

dirty = true;
if ~isfield(cfg, 'baseline') || ~isstruct(cfg.baseline) || isempty(fieldnames(cfg.baseline))
    return
end
names = baselineNames();
dirty = false;
for k = 1:numel(names)
    name = names{k};
    if ~isfield(cfg, name) || ~isfield(cfg.baseline, name) || ~sameValue(cfg.(name), cfg.baseline.(name))
        dirty = true;
        return
    end
end

end

function names = baselineNames()

names = {'model', 'altitude0', 'x0', 'y0', 'velocity0', 'vx0', 'vy0', ...
    'propellant0', 'dryMass', 'lox0', 'lh20', 'useExplicitTanks', 'tankSplitOF', ...
    'maxThrust', 'Isp', 'ofMode', 'ofConstant', 'scheduleOF', 'scheduleAlt', ...
    'engineModel', 'gimbalLimit_deg', 'gimbalRateLimit_deg_s', 'triggerAltitude', ...
    'thrustLoss', 'failureEnabled', 'lockGimbal', 'jamGimbal', 'jamAltitude', ...
    'minThrottle', 'maxThrottle', 'guidanceMode', 'gateOverride', 'vzLimit', ...
    'missLimit', 'pitchLimit', 'rollLimit', 'reserveKg', 'padX', 'padY', ...
    'switchAltitude', 'crossTrack_mps', 'disturbAltitude'};

end

function snap = snapshotOf(cfg)

names = baselineNames();
snap = struct();
for k = 1:numel(names)
    snap.(names{k}) = cfg.(names{k});
end

end

function ok = sameValue(a, b)

if islogical(a) || islogical(b)
    ok = isequal(logical(a), logical(b));
    return
end
if isnumeric(a) && isnumeric(b)
    if ~isequal(size(a), size(b))
        a = a(:).';
        b = b(:).';
    end
    if ~isequal(size(a), size(b))
        ok = false;
        return
    end
    scale = max(1, max(abs(b(:))));
    bothNan = isnan(a) & isnan(b);
    ok = all(bothNan(:) | abs(a(:) - b(:)) <= 1e-8 * scale);
    return
end
ok = strcmp(char(string(a)), char(string(b)));

end

function [gap, sameCount] = eventGap(A, B)

ta = finiteEventTimes(A);
tb = finiteEventTimes(B);
sameCount = numel(ta) == numel(tb);
if isempty(ta) && isempty(tb)
    gap = 0;
    return
end
n = min(numel(ta), numel(tb));
if n == 0
    gap = inf;
    return
end
gap = max(abs(ta(1:n) - tb(1:n)));

end

function times = finiteEventTimes(R)

times = zeros(0, 1);
if isfield(R, 'eventTime') && ~isempty(R.eventTime)
    times = double(R.eventTime(:));
    times = times(isfinite(times));
    times = sort(times);
end

end

function cfg = mergeOnto(cfg, extra)

names = fieldnames(extra);
for k = 1:numel(names)
    cfg.(names{k}) = extra.(names{k});
end

end

function meta = readFileMeta(file)

meta = struct();
try
    info = whos('-file', file);
    names = {info.name};
    if ~any(strcmp(names, 'meta'))
        return
    end
    S = load(file, 'meta');
    if isfield(S, 'meta') && isstruct(S.meta)
        meta = S.meta;
    end
catch
end

end

function trial = trialOf(id, meta)

trial = '';
if isfield(meta, 'trial') && strlength(string(meta.trial)) > 0
    trial = char(string(meta.trial));
    return
end
token = regexp(id, 'T(\d+)$', 'tokens', 'once');
if isempty(token)
    token = regexp(id, '^7B-(\d+)$', 'tokens', 'once');
end
if ~isempty(token)
    trial = token{1};
end

end

function family = familyOf(id, label)

if startsWith(id, 'CUSTOM-')
    family = 'Case 10 custom';
elseif startsWith(id, 'V34DEP-')
    family = 'V3.4 depletion';
elseif startsWith(id, 'V34MC-')
    family = 'V3.4 paired Monte Carlo';
elseif startsWith(id, 'V34BR-')
    family = 'V3.4 braking pilot';
elseif startsWith(id, 'C16-')
    family = 'Case 16 mixture';
elseif startsWith(id, 'C15-')
    family = 'Case 15 mixture';
elseif startsWith(id, 'C14-')
    family = 'Case 14 guidance';
elseif startsWith(id, 'C13-') || startsWith(id, 'S9-') || startsWith(id, 'S8-') || startsWith(id, 'C12')
    family = 'Curved 3-D';
elseif startsWith(id, 'C12-')
    family = 'Curved 3-D';
elseif startsWith(id, 'S4-') || startsWith(id, 'S5-') || startsWith(id, 'S6-') || strcmp(id, 'Case11')
    family = 'Planar';
elseif startsWith(id, 'Case0') || startsWith(id, '7B-') || strcmp(id, 'Case07A')
    family = '1-D';
else
    family = char(string(label));
end

end

function yes = hasV34(P)

yes = isfield(P, 'v34') && isfield(P.v34, 'of1') && isfinite(P.v34.of1);

end

function yes = isJamCase(id, P, R)

yes = strcmp(id, 'C13-JAM') || strcmp(id, 'C13-JAM-S9') || ...
    (isfield(P, 'case13') && isfield(P.case13, 'jam') && logical(P.case13.jam)) || ...
    (isfield(R, 'case13') && isfield(R.case13, 'jamTime') && isfinite(R.case13.jamTime) && ...
    contains(id, 'JAM'));

end

function idText = ceaIdentity()

T = CAT_V34_EngineTable('table');
idText = sprintf('Built-in CEA %g to %g. Anchor %.2f kN at O/F %.1f. %s', ...
    T.OF(1), T.OF(end), T.anchorThrust_N / 1000, T.anchorOF, T.convention);

end

function row = emptyCoverage()

row = struct('id', '', 'label', '', 'family', '', 'solver', '', ...
    'solverKind', '', 'mode', '', 'missing', "", 'note', '');

end
