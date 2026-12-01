function varargout = CAT_CustomLab(action,varargin)
% CAT_CUSTOMLAB V3.3 — Case 10 Custom Mission Laboratory
% Configurable experiments stored under Results\V33_Custom.
% Never overwrites archived Cases 1-9.
%
% Actions: help | defaults | validate | run | list | load |
%          rename | delete | manage | coverage | extract
% Scenario editor actions coverage and extract forward to CAT_CustomScenario.
% defaults / validate / run / list / load / rename / delete / manage are unchanged.

if nargin < 1 || isempty(action)
    action = 'help';
end

switch lower(string(action))
    case "help"
        fprintf(['CAT_CustomLab actions:\n' ...
            '  defaults / validate / run / list / load / rename / delete / manage\n' ...
            '  coverage / extract   (scenario editor; see CAT_CustomScenario)\n']);
        if nargout > 0, varargout{1} = []; end
    case "defaults"
        varargout{1} = defaultConfig();
    case "validate"
        varargout{1} = validateConfig(varargin{1});
    case "run"
        varargout{1} = runCustom(varargin{1});
    case "list"
        varargout{1} = listCustom();
    case "load"
        varargout{1} = loadCustom(varargin{1});
    case "rename"
        varargout{1} = renameCustom(varargin{1},varargin{2});
    case "delete"
        varargout{1} = deleteCustom(varargin{1});
    case "manage"
        varargout{1} = manageDialog();
    case "coverage"
        varargout{1} = CAT_CustomScenario('coverage');
    case "extract"
        varargout{1} = CAT_CustomScenario('extract', varargin{1});
    otherwise
        error('Unknown CAT_CustomLab action: %s',action);
end

end

function cfg = defaultConfig()

P = CAT_Parameters();
cfg.model = 'oned'; % oned | planar | rigid
cfg.missionPreset = 'vertical'; % vertical | lateralApproach
cfg.lateralOffset_m = 20; % used by Lateral Approach preset (along +X)
cfg.altitude0 = P.initial.altitude;
cfg.velocity0 = P.initial.velocity;
cfg.x0 = 0; cfg.y0 = 0;
cfg.vx0 = 0; cfg.vy0 = 0;
cfg.propellant0 = P.vehicle.propellantMass;
cfg.pitch0_deg = 0; cfg.roll0_deg = 0; cfg.yaw0_deg = 0;
cfg.pitchRate0_deg_s = 0; cfg.rollRate0_deg_s = 0;
cfg.yawRate0_deg_s = 0;
cfg.maxThrust = P.engine.maxThrust;
cfg.Isp = P.engine.Isp;
cfg.thrustLoss = 0;
cfg.triggerAltitude = 400;
cfg.failureEnabled = false;
cfg.gimbalLimit_deg = 8;
cfg.gimbalRateLimit_deg_s = 20;
cfg.lockGimbal = false;
cfg.jamGimbal = false;
cfg.completeShutdown = false;
cfg.tag = 'custom';           % stable internal token (sanitized)
cfg.displayName = 'Custom run'; % user-visible name
cfg.notes = '';

end

function report = validateConfig(cfg)

report.ok = true;
report.errors = strings(0,1);
d = defaultConfig();
f = fieldnames(d);
for k = 1:numel(f)
    if ~isfield(cfg,f{k})
        cfg.(f{k}) = d.(f{k});
    end
end
cfg.tag = sanitizeTag(cfg.tag);
if strlength(string(cfg.displayName)) == 0
    cfg.displayName = cfg.tag;
end
if ~ismember(cfg.model,{'oned','planar','rigid'})
    report.ok = false;
    report.errors(end+1) = "model must be oned|planar|rigid";
end
if ~ismember(cfg.missionPreset,{'vertical','lateralApproach'})
    report.ok = false;
    report.errors(end+1) = "missionPreset must be vertical|lateralApproach";
end
if cfg.propellant0 < 0 || cfg.propellant0 > 2400 + 1e-9
    report.ok = false;
    report.errors(end+1) = "propellant0 must be in [0, 2400] kg for this lab";
end
dry = 9600;
wet = dry + cfg.propellant0;
if wet <= dry
    report.ok = false;
    report.errors(end+1) = "wet mass must exceed dry mass";
end
if cfg.maxThrust <= 0 || cfg.Isp <= 0
    report.ok = false;
    report.errors(end+1) = "thrust and Isp must be positive";
end
if cfg.thrustLoss < 0 || cfg.thrustLoss >= 1
    report.ok = false;
    report.errors(end+1) = "thrustLoss must be in [0,1)";
end
if cfg.altitude0 <= 0
    report.ok = false;
    report.errors(end+1) = "altitude0 must be positive";
end
if cfg.completeShutdown
    report.ok = false;
    report.errors(end+1) = "completeShutdown is not enabled until zero delivered thrust is verified";
end
if cfg.jamGimbal && ~strcmp(cfg.model,'rigid')
    report.ok = false;
    report.errors(end+1) = "jamGimbal requires model=rigid";
end
report.warnings = strings(0,1);
if abs(cfg.gimbalRateLimit_deg_s-20) > 1e-9
    report.warnings(end+1) = "gimbalRateLimit_deg_s is not applied by the archived solvers";
end
report.cfg = cfg;

end

function out = runCustom(cfg)

v = validateConfig(cfg);
if ~v.ok
    error('CAT_CustomLab:Invalid',strjoin(v.errors,'; '));
end
cfg = v.cfg;

% Apply Lateral Approach preset before building ICs.
if strcmp(cfg.missionPreset,'lateralApproach') && strcmp(cfg.model,'rigid')
    if abs(cfg.x0) < 1e-9 && abs(cfg.y0) < 1e-9
        cfg.x0 = cfg.lateralOffset_m;
        cfg.y0 = 0;
    end
elseif strcmp(cfg.missionPreset,'lateralApproach') && strcmp(cfg.model,'planar')
    if abs(cfg.x0) < 1e-9
        cfg.x0 = cfg.lateralOffset_m;
    end
end

P = CAT_Parameters();
P.engine.maxThrust = cfg.maxThrust;
P.engine.Isp = cfg.Isp;
P.engine.exhaustVelocity = cfg.Isp * P.env.g0;
P.engine.maxMassFlow = cfg.maxThrust / P.engine.exhaustVelocity;
P.vehicle.propellantMass = cfg.propellant0;
P.vehicle.wetMass = P.vehicle.dryMass + cfg.propellant0;
P.initial.altitude = cfg.altitude0;
P.initial.velocity = cfg.velocity0;
P.initial.mass = P.vehicle.wetMass;
P.initial.propellant = cfg.propellant0;
P.failure.enabled = cfg.failureEnabled || cfg.thrustLoss > 0;
P.failure.thrustLoss = cfg.thrustLoss;
P.failure.triggerAltitude = cfg.triggerAltitude;
P.sim.fileTag = ['Custom_' cfg.tag];
P.sim.caseLabel = ['CASE 10 | CUSTOM ' char(string(cfg.displayName))];
P.sim.registryId = ['CUSTOM-' cfg.tag];
P.sim.dynamicsModel = cfg.model;
P.sim.displayName = cfg.displayName;
P.sim.missionX0 = cfg.x0;
P.sim.missionY0 = cfg.y0;

switch cfg.model
    case 'oned'
        R = CAT_Simulate(P);
    case 'planar'
        P = CAT_PlanarConfigure(P);
        P.planar.x0(1) = cfg.x0;
        P.planar.x0(2) = cfg.vx0;
        P.planar.x0(3) = cfg.altitude0;
        P.planar.x0(4) = cfg.velocity0;
        P.planar.x0(5) = cfg.pitch0_deg*pi/180;
        P.planar.x0(6) = cfg.pitchRate0_deg_s*pi/180;
        P.planar.x0(7) = P.initial.mass;
        P.planar.gimbalLimit = cfg.gimbalLimit_deg*pi/180;
        P.planar.lockGimbal = cfg.lockGimbal;
        if cfg.failureEnabled || cfg.thrustLoss > 0
            perturb = struct('enabled',true,'altitude',cfg.triggerAltitude, ...
                'dTheta',0,'lock',cfg.lockGimbal, ...
                'gimbalLimit',cfg.gimbalLimit_deg*pi/180, ...
                'health',1-cfg.thrustLoss);
            R = CAT_PlanarRunV31(P,perturb);
        else
            R = CAT_PlanarRunV31(P,struct('enabled',false));
        end
    case 'rigid'
        P = CAT_RigidConfigure(P);
        P.rigid.x0(1) = cfg.x0;
        P.rigid.x0(2) = cfg.y0;
        P.rigid.x0(3) = cfg.altitude0;
        P.rigid.x0(4) = cfg.vx0;
        P.rigid.x0(5) = cfg.vy0;
        P.rigid.x0(6) = cfg.velocity0;
        P.rigid.x0(7) = cfg.roll0_deg*pi/180;
        P.rigid.x0(8) = cfg.pitch0_deg*pi/180;
        P.rigid.x0(9) = cfg.yaw0_deg*pi/180;
        P.rigid.x0(10) = cfg.rollRate0_deg_s*pi/180;
        P.rigid.x0(11) = cfg.pitchRate0_deg_s*pi/180;
        P.rigid.x0(12) = cfg.yawRate0_deg_s*pi/180;
        P.rigid.x0(13) = P.initial.mass;
        P.rigid.gimbalLimit = cfg.gimbalLimit_deg*pi/180;
        P.rigid.failureEnabled = cfg.failureEnabled || cfg.thrustLoss > 0;
        P.rigid.failureAltitude = cfg.triggerAltitude;
        P.rigid.healthAfter = 1-cfg.thrustLoss;
        if cfg.jamGimbal
            R = CAT_CustomLab_JamRigid(P,cfg.triggerAltitude);
        else
            R = CAT_RigidSimulateV31(P);
        end
end

outDir = customDir();
if ~isfolder(outDir), mkdir(outDir); end
stamp = datestr(now,'yyyymmdd_HHMMSS');
cfg.runId = sprintf('%s_%s',cfg.tag,stamp); % stable internal ID
file = fullfile(outDir,sprintf('CAT_Custom_%s.mat',cfg.runId));
save(file,'R','P','cfg','-v7.3');
out.file = file;
out.R = R;
out.P = P;
out.cfg = cfg;
out.metrics = R.metrics;
fprintf('Custom run saved: %s  (%s)\n',cfg.displayName,file);

end

function T = listCustom()

outDir = customDir();
if ~isfolder(outDir)
    T = table();
    return
end
d = dir(fullfile(outDir,'CAT_Custom_*.mat'));
if isempty(d)
    T = table();
    return
end
n = numel(d);
File = strings(n,1); Folder = strings(n,1); DisplayName = strings(n,1);
RunId = strings(n,1); Bytes = zeros(n,1);
for k = 1:n
    File(k) = string(d(k).name);
    Folder(k) = string(d(k).folder);
    Bytes(k) = d(k).bytes;
    RunId(k) = erase(erase(string(d(k).name),'CAT_Custom_'),'.mat');
    DisplayName(k) = RunId(k); % fallback for legacy timestamp names
    try
        S = load(fullfile(d(k).folder,d(k).name),'cfg');
        if isfield(S,'cfg')
            if isfield(S.cfg,'displayName') && strlength(string(S.cfg.displayName)) > 0
                DisplayName(k) = string(S.cfg.displayName);
            elseif isfield(S.cfg,'tag')
                DisplayName(k) = string(S.cfg.tag);
            end
            if isfield(S.cfg,'runId')
                RunId(k) = string(S.cfg.runId);
            end
        end
    catch
    end
end
T = table(File,Folder,DisplayName,RunId,Bytes);

end

function loaded = loadCustom(file)

if ~contains(file,filesep)
    file = fullfile(customDir(),file);
end
S = load(file);
loaded.R = S.R;
loaded.P = S.P;
if isfield(S,'cfg')
    loaded.cfg = S.cfg;
    if ~isfield(loaded.cfg,'displayName')
        loaded.cfg.displayName = loaded.cfg.tag;
    end
else
    loaded.cfg = defaultConfig();
end
loaded.file = file;

end

function ok = renameCustom(fileOrName,newDisplayName)

loaded = loadCustom(fileOrName);
cfg = loaded.cfg;
cfg.displayName = char(string(newDisplayName));
if strlength(string(cfg.displayName)) == 0
    error('Display name cannot be empty.');
end
R = loaded.R; P = loaded.P; %#ok<NASGU>
if isfield(P,'sim')
    P.sim.caseLabel = ['CASE 10 | CUSTOM ' cfg.displayName];
    P.sim.displayName = cfg.displayName;
end
save(loaded.file,'R','P','cfg','-v7.3');
ok = true;
fprintf('Renamed custom run to "%s"\n',cfg.displayName);

end

function ok = deleteCustom(fileOrName)

loaded = loadCustom(fileOrName);
src = loaded.file;
trash = fullfile(customDir(),'Trash');
if ~isfolder(trash), mkdir(trash); end
[~,base,ext] = fileparts(src);
dst = fullfile(trash,sprintf('%s_%s%s',base,datestr(now,'yyyymmdd_HHMMSS'),ext));
movefile(src,dst);
ok = true;
fprintf('Moved custom run to trash: %s\n',dst);

end

function result = manageDialog()
% Simple rename/delete UI for Case 10 user runs only.

T = listCustom();
result = struct('changed',false);
if isempty(T) || height(T) == 0
    warndlg('No Case 10 custom runs to manage.','Manage runs');
    return
end
labs = cellstr(T.DisplayName + "  [" + T.File + "]");
[sel,ok] = listdlg('PromptString','Select a Case 10 custom run:', ...
    'SelectionMode','single','ListString',labs,'ListSize',[520 260], ...
    'Name','Manage Custom Runs');
if ~ok, return; end
file = char(T.File(sel));
choice = questdlg(sprintf('Run: %s',T.DisplayName(sel)), ...
    'Manage Custom Run','Rename','Delete','Cancel','Cancel');
switch choice
    case 'Rename'
        newName = inputdlg({'New display name:'},'Rename custom run', ...
            [1 50],{char(T.DisplayName(sel))});
        if isempty(newName), return; end
        renameCustom(file,newName{1});
        result.changed = true;
        result.action = 'rename';
        result.file = file;
    case 'Delete'
        conf = questdlg(sprintf( ...
            'Delete Case 10 run "%s"?\nIt will be moved to Trash (recoverable).', ...
            T.DisplayName(sel)),'Confirm delete','Delete','Cancel','Cancel');
        if strcmp(conf,'Delete')
            deleteCustom(file);
            result.changed = true;
            result.action = 'delete';
            result.file = file;
        end
end

end

function outDir = customDir()
outDir = fullfile('Results','V33_Custom');
end

function tag = sanitizeTag(tag)
tag = regexprep(char(string(tag)),'[^A-Za-z0-9_\-]','');
if strlength(string(tag)) == 0
    tag = 'custom';
end
end
