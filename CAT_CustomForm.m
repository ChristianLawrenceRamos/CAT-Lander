function out = CAT_CustomForm(varargin)
% CAT_CUSTOMFORM
% Case 10 scenario editor. Load from Case is the primary path.
% CLI callers keep using CAT_CustomLab. A struct argument still merges
% onto the editor defaults.

cfg = CAT_CustomScenario('blank');
if nargin >= 1 && isstruct(varargin{1})
    cfg = mergeOnto(cfg, varargin{1});
end

bg = [0.045 0.065 0.090];
primary = [0.88 0.94 0.98];
cyan = [0.25 0.85 0.95];
panelC = [0.06 0.09 0.12];

fig = figure('Name','Case 10 | Custom Mission Lab', ...
    'Color',bg,'NumberTitle','off','MenuBar','none','ToolBar','none', ...
    'Units','normalized','Position',[0.08 0.04 0.84 0.92]);
setappdata(fig,'cfg',cfg);

out = [];
result = struct('ok',false,'menuRefresh',false);

uicontrol(fig,'Style','pushbutton','Units','normalized', ...
    'Position',[0.02 0.945 0.18 0.04],'String','Load from Case', ...
    'FontWeight','bold','Callback',@loadFromCase);
uicontrol(fig,'Style','text','Units','normalized','Position',[0.21 0.95 0.06 0.025], ...
    'String','Model','BackgroundColor',bg,'ForegroundColor',cyan, ...
    'FontWeight','bold','HorizontalAlignment','left');
modelMenu = uicontrol(fig,'Style','popupmenu','Units','normalized', ...
    'Position',[0.27 0.945 0.14 0.035], ...
    'String',{'1-D vertical','Planar','3-D rigid'},'Value',modelIndex(cfg.model), ...
    'Callback',@onModel);
uicontrol(fig,'Style','pushbutton','Units','normalized', ...
    'Position',[0.42 0.945 0.1 0.04],'String','Defaults','Callback',@resetDefaults);
uicontrol(fig,'Style','pushbutton','Units','normalized', ...
    'Position',[0.53 0.945 0.12 0.04],'String','Manage runs','Callback',@manageRuns);
nameEdit = uicontrol(fig,'Style','edit','Units','normalized', ...
    'Position',[0.74 0.955 0.24 0.028],'String',cfg.displayName, ...
    'BackgroundColor',[0.02 0.04 0.06],'ForegroundColor',[0.9 0.95 1]);
tagEdit = uicontrol(fig,'Style','edit','Units','normalized', ...
    'Position',[0.74 0.922 0.24 0.028],'String',cfg.tag, ...
    'BackgroundColor',[0.02 0.04 0.06],'ForegroundColor',[0.9 0.95 1]);
uicontrol(fig,'Style','text','Units','normalized','Position',[0.66 0.955 0.08 0.025], ...
    'String','Display name','BackgroundColor',bg,'ForegroundColor',cyan, ...
    'HorizontalAlignment','left');
uicontrol(fig,'Style','text','Units','normalized','Position',[0.66 0.922 0.08 0.025], ...
    'String','Internal tag','BackgroundColor',bg,'ForegroundColor',cyan, ...
    'HorizontalAlignment','left');

sourceText = uicontrol(fig,'Style','text','Units','normalized', ...
    'Position',[0.02 0.905 0.63 0.03],'String',cfg.provenance, ...
    'BackgroundColor',bg,'ForegroundColor',[0.95 0.85 0.45], ...
    'HorizontalAlignment','left');

tabs = uitabgroup(fig,'Units','normalized','Position',[0.015 0.12 0.97 0.78]);
tabBasic = uitab(tabs,'Title','Basic');
tabState = uitab(tabs,'Title','Initial State');
tabProp = uitab(tabs,'Title','Propulsion & O/F');
tabEvents = uitab(tabs,'Title','Events');
tabGuide = uitab(tabs,'Title','Guidance & Criteria');
tabTrial = uitab(tabs,'Title','Trial & Sweep');
set([tabBasic tabState tabProp tabEvents tabGuide tabTrial], ...
    'BackgroundColor',panelC);

uicontrol(tabBasic,'Style','text','Units','normalized','Position',[0.02 0.9 0.16 0.06], ...
    'String','Mission preset','BackgroundColor',panelC,'ForegroundColor',cyan, ...
    'HorizontalAlignment','left','FontWeight','bold');
presetMenu = uicontrol(tabBasic,'Style','popupmenu','Units','normalized', ...
    'Position',[0.18 0.9 0.28 0.07], ...
    'String',{'Vertical (centered)','Lateral Approach'}, ...
    'Value',presetIndex(cfg.missionPreset),'Callback',@onPreset);
e.lateralOffset_m = field(tabBasic,[0.5 0.86 0.22 0.12],'Lateral start offset [m]',cfg.lateralOffset_m);

e.altitude0 = field(tabBasic,[0.02 0.68 0.3 0.14],'Initial altitude [m]',cfg.altitude0);
e.x0 = field(tabBasic,[0.34 0.68 0.3 0.14],'Initial X [m]',cfg.x0);
e.y0 = field(tabBasic,[0.66 0.68 0.3 0.14],'Initial Y [m]',cfg.y0);
e.velocity0 = field(tabBasic,[0.02 0.5 0.3 0.14],'Initial vertical vel. [m/s]',cfg.velocity0);
e.vx0 = field(tabBasic,[0.34 0.5 0.3 0.14],'Initial vx [m/s]',cfg.vx0);
e.vy0 = field(tabBasic,[0.66 0.5 0.3 0.14],'Initial vy [m/s]',cfg.vy0);
e.propellant0 = field(tabBasic,[0.02 0.32 0.3 0.14],'Starting propellant [kg]',cfg.propellant0);
wetText = uicontrol(tabBasic,'Style','text','Units','normalized', ...
    'Position',[0.34 0.32 0.62 0.14], ...
    'String','','BackgroundColor',panelC,'ForegroundColor',primary, ...
    'HorizontalAlignment','left');
uicontrol(tabBasic,'Style','text','Units','normalized','Position',[0.02 0.04 0.94 0.22], ...
    'String',['Altitude is positive up. Vertical velocity is negative downward. ' ...
    'X and Y are horizontal meters from the pad. Wet mass = dry mass + propellant. ' ...
    'Commanded engine O/F is edited under Propulsion and is separate from the tank split.'], ...
    'BackgroundColor',panelC,'ForegroundColor',[0.75 0.82 0.88],'HorizontalAlignment','left');

e.dryMass = field(tabState,[0.02 0.8 0.3 0.14],'Dry mass [kg]',cfg.dryMass);
e.lox0 = field(tabState,[0.34 0.8 0.3 0.14],'LOX mass [kg]',cfg.lox0);
e.lh20 = field(tabState,[0.66 0.8 0.3 0.14],'LH2 mass [kg]',cfg.lh20);
e.useExplicitTanks = uicontrol(tabState,'Style','checkbox','Units','normalized', ...
    'Position',[0.02 0.7 0.45 0.08],'String','Explicit LOX/LH2 masses', ...
    'Value',cfg.useExplicitTanks,'BackgroundColor',panelC,'ForegroundColor',primary, ...
    'Callback',@onModel);
e.tankSplitOF = field(tabState,[0.5 0.66 0.22 0.14],'Tank split O/F',cfg.tankSplitOF);
e.padX = field(tabState,[0.02 0.5 0.3 0.14],'Pad / reference X [m]',cfg.padX);
e.padY = field(tabState,[0.34 0.5 0.3 0.14],'Pad / reference Y [m]',cfg.padY);
e.roll0_deg = field(tabState,[0.02 0.32 0.22 0.14],'Roll0 [deg]',cfg.roll0_deg);
e.pitch0_deg = field(tabState,[0.26 0.32 0.22 0.14],'Pitch0 [deg]',cfg.pitch0_deg);
e.yaw0_deg = field(tabState,[0.5 0.32 0.22 0.14],'Yaw0 [deg]',cfg.yaw0_deg);
e.rollRate0_deg_s = field(tabState,[0.02 0.14 0.22 0.14],'p0 [deg/s]',cfg.rollRate0_deg_s);
e.pitchRate0_deg_s = field(tabState,[0.26 0.14 0.22 0.14],'q0 [deg/s]',cfg.pitchRate0_deg_s);
e.yawRate0_deg_s = field(tabState,[0.5 0.14 0.22 0.14],'r0 [deg/s]',cfg.yawRate0_deg_s);
uicontrol(tabState,'Style','text','Units','normalized','Position',[0.74 0.14 0.24 0.32], ...
    'String',['Euler 3-2-1: roll, pitch, yaw in degrees. ' ...
    'p, q, r are body roll, pitch, and yaw rates. ' ...
    'A 1-D model uses altitude and vertical velocity only.'], ...
    'BackgroundColor',panelC,'ForegroundColor',[0.75 0.82 0.88],'HorizontalAlignment','left');

engineMenu = uicontrol(tabProp,'Style','popupmenu','Units','normalized', ...
    'Position',[0.02 0.9 0.28 0.07], ...
    'String',{'Archived MATLAB','Built-in CEA','Imported table'}, ...
    'Value',engineIndex(cfg.engineModel),'Callback',@onEngine);
uicontrol(tabProp,'Style','pushbutton','Units','normalized', ...
    'Position',[0.32 0.9 0.16 0.07],'String','Import table','Callback',@importTable);
ofMenu = uicontrol(tabProp,'Style','popupmenu','Units','normalized', ...
    'Position',[0.5 0.9 0.22 0.07], ...
    'String',{'Constant O/F','Multi-step schedule'}, ...
    'Value',ofIndex(cfg.ofMode),'Callback',@onEngine);
e.ofConstant = field(tabProp,[0.74 0.86 0.22 0.12],'Constant O/F',cfg.ofConstant);
e.maxThrust = field(tabProp,[0.02 0.72 0.3 0.12],'Available thrust [N]',cfg.maxThrust);
e.minThrottle = field(tabProp,[0.34 0.72 0.2 0.12],'Min throttle [0-1]',cfg.minThrottle);
e.maxThrottle = field(tabProp,[0.56 0.72 0.2 0.12],'Max throttle [0-1]',cfg.maxThrottle);
e.gimbalLimit_deg = field(tabProp,[0.02 0.56 0.3 0.12],'Gimbal limit [deg]',cfg.gimbalLimit_deg);
e.gimbalRateLimit_deg_s = field(tabProp,[0.34 0.56 0.3 0.12], ...
    'Gimbal rate [deg/s]',cfg.gimbalRateLimit_deg_s);
for k = 1:5
    e.scheduleOF(k) = field(tabProp,[0.02+(k-1)*0.19 0.38 0.18 0.14], ...
        sprintf('Step %d O/F',k),cfg.scheduleOF(k)); %#ok<AGROW>
end
for k = 1:4
    e.scheduleAlt(k) = field(tabProp,[0.02+(k-1)*0.24 0.2 0.22 0.14], ...
        sprintf('Switch %d alt [m]',k),cfg.scheduleAlt(k)); %#ok<AGROW>
end
ceilingText = uicontrol(tabProp,'Style','text','Units','normalized', ...
    'Position',[0.02 0.02 0.96 0.16],'String','', ...
    'BackgroundColor',panelC,'ForegroundColor',[0.8 0.92 0.85],'HorizontalAlignment','left');

e.failureEnabled = uicontrol(tabEvents,'Style','checkbox','Units','normalized', ...
    'Position',[0.02 0.88 0.28 0.08],'String','Enable fault', ...
    'Value',cfg.failureEnabled,'BackgroundColor',panelC,'ForegroundColor',primary);
e.thrustLoss = field(tabEvents,[0.32 0.82 0.28 0.14],'Thrust loss [0-1)',cfg.thrustLoss);
e.triggerAltitude = field(tabEvents,[0.64 0.82 0.3 0.14],'Fault trigger alt [m]',cfg.triggerAltitude);
e.lockGimbal = uicontrol(tabEvents,'Style','checkbox','Units','normalized', ...
    'Position',[0.02 0.72 0.4 0.08],'String','Lock gimbal (0°)', ...
    'Value',cfg.lockGimbal,'BackgroundColor',panelC,'ForegroundColor',primary);
e.jamGimbal = uicontrol(tabEvents,'Style','checkbox','Units','normalized', ...
    'Position',[0.44 0.72 0.28 0.08],'String','Jam at actual (3-D)', ...
    'Value',cfg.jamGimbal,'BackgroundColor',panelC,'ForegroundColor',primary);
e.jamAltitude = field(tabEvents,[0.74 0.66 0.22 0.14],'Jam altitude [m]',cfg.jamAltitude);
e.disturbAltitude = field(tabEvents,[0.02 0.5 0.3 0.14],'Disturb altitude [m]',cfg.disturbAltitude);
e.crossTrack_mps = field(tabEvents,[0.34 0.5 0.3 0.14],'Cross-track [m/s]',cfg.crossTrack_mps);
e.switchAltitude = field(tabEvents,[0.66 0.5 0.3 0.14],'Brake switch alt [m]',cfg.switchAltitude);
e.completeShutdown = uicontrol(tabEvents,'Style','checkbox','Units','normalized', ...
    'Position',[0.02 0.4 0.7 0.08], ...
    'String','Complete shutdown (disabled — not verified)', ...
    'Value',0,'Enable','off','BackgroundColor',panelC,'ForegroundColor',[0.55 0.55 0.55]);
uicontrol(tabEvents,'Style','text','Units','normalized','Position',[0.02 0.32 0.9 0.06], ...
    'String','Timed triggers and hold-then-descend are not available on these solvers.', ...
    'BackgroundColor',panelC,'ForegroundColor',[0.55 0.55 0.55],'HorizontalAlignment','left');
eventText = uicontrol(tabEvents,'Style','text','Units','normalized', ...
    'Position',[0.02 0.02 0.96 0.28],'String','','BackgroundColor',panelC, ...
    'ForegroundColor',primary,'HorizontalAlignment','left');

guidanceMenu = uicontrol(tabGuide,'Style','popupmenu','Units','normalized', ...
    'Position',[0.02 0.88 0.4 0.08], ...
    'String',{'Continued tracking','Braking-first at disturbance','Late braking-first'}, ...
    'Value',guidanceIndex(cfg.guidanceMode),'Callback',@onEngine);
guideNote = uicontrol(tabGuide,'Style','text','Units','normalized', ...
    'Position',[0.44 0.78 0.52 0.18],'String',cfg.guidanceNote, ...
    'BackgroundColor',panelC,'ForegroundColor',primary,'HorizontalAlignment','left');
e.vzLimit = field(tabGuide,[0.02 0.58 0.3 0.14],'Touchdown speed limit [m/s]',cfg.vzLimit);
e.missLimit = field(tabGuide,[0.34 0.58 0.3 0.14],'Pad miss limit [m]',cfg.missLimit);
e.reserveKg = field(tabGuide,[0.66 0.58 0.3 0.14],'Total reserve [kg]',cfg.reserveKg);
e.pitchLimit = field(tabGuide,[0.02 0.4 0.3 0.14],'Pitch gate [deg]',cfg.pitchLimit);
e.rollLimit = field(tabGuide,[0.34 0.4 0.3 0.14],'Roll gate [deg]',cfg.rollLimit);
e.gateOverride = uicontrol(tabGuide,'Style','checkbox','Units','normalized', ...
    'Position',[0.66 0.42 0.3 0.1],'String','Experimental gate override', ...
    'Value',cfg.gateOverride,'BackgroundColor',panelC,'ForegroundColor',[0.95 0.75 0.35]);
gateNote = uicontrol(tabGuide,'Style','text','Units','normalized', ...
    'Position',[0.02 0.08 0.96 0.28],'String',cfg.gateNote, ...
    'BackgroundColor',panelC,'ForegroundColor',[0.8 0.86 0.92],'HorizontalAlignment','left');

seedText = uicontrol(tabTrial,'Style','text','Units','normalized', ...
    'Position',[0.02 0.82 0.96 0.12],'String','No trial loaded.', ...
    'BackgroundColor',panelC,'ForegroundColor',primary,'HorizontalAlignment','left');
sweepMenu = uicontrol(tabTrial,'Style','popupmenu','Units','normalized', ...
    'Position',[0.02 0.7 0.28 0.08], ...
    'String',{'propellant0','altitude0','ofConstant','thrustLoss','triggerAltitude','maxThrust'});
sweepEdit = uicontrol(tabTrial,'Style','edit','Units','normalized', ...
    'Position',[0.32 0.7 0.4 0.08],'String','', ...
    'BackgroundColor',[0.02 0.04 0.06],'ForegroundColor',[0.9 0.95 1]);
uicontrol(tabTrial,'Style','pushbutton','Units','normalized', ...
    'Position',[0.74 0.7 0.22 0.08],'String','Run 2–5 sweep','Callback',@doSweep);
uicontrol(tabTrial,'Style','text','Units','normalized','Position',[0.02 0.48 0.96 0.18], ...
    'String',['Load one saved trial with Load from Case. A sweep reruns that configuration ' ...
    'at 2 to 5 values of one input and writes a CSV under Results/V33_Custom/Sweeps. ' ...
    'The seeded 500-run study is not started here. Command: CAT_V34_PairedMC'], ...
    'BackgroundColor',panelC,'ForegroundColor',[0.75 0.82 0.88],'HorizontalAlignment','left');

status = uicontrol(fig,'Style','text','Units','normalized', ...
    'Position',[0.02 0.075 0.96 0.04],'String','Load a case, name the clone, then Run & Save or Run & Replay.', ...
    'BackgroundColor',bg,'ForegroundColor',cyan,'HorizontalAlignment','left');
uicontrol(fig,'Style','pushbutton','Units','normalized', ...
    'Position',[0.02 0.015 0.22 0.05],'String','Validate','Callback',@doValidate);
uicontrol(fig,'Style','pushbutton','Units','normalized', ...
    'Position',[0.26 0.015 0.22 0.05],'String','Run & Save','Callback',@doRun);
uicontrol(fig,'Style','pushbutton','Units','normalized', ...
    'Position',[0.5 0.015 0.22 0.05],'String','Run & Replay','Callback',@doRunReplay);
uicontrol(fig,'Style','pushbutton','Units','normalized', ...
    'Position',[0.74 0.015 0.22 0.05],'String','Close','Callback',@(~,~) close(fig));

onModel();
if evalin('base','exist(''CAT_FORM_PREFILL'',''var'')')
    prefillId = evalin('base','CAT_FORM_PREFILL');
    evalin('base','clear CAT_FORM_PREFILL');
    applyId(char(string(prefillId)));
end
uiwait(fig);
if isstruct(result) && isfield(result,'ok') && result.ok
    out = result;
elseif isstruct(result) && isfield(result,'menuRefresh') && result.menuRefresh
    out = result;
else
    out = [];
end

    function onModel(~,~)
        c = current();
        m = modelFromIndex(modelMenu.Value);
        c.model = m;
        planar = strcmp(m,'planar');
        rigid = strcmp(m,'rigid');
        setEnable(e.x0, planar || rigid);
        setEnable(e.y0, rigid);
        setEnable(e.vx0, planar || rigid);
        setEnable(e.vy0, rigid);
        setEnable(e.gimbalLimit_deg, planar || rigid);
        setEnable(e.roll0_deg, rigid);
        setEnable(e.yaw0_deg, rigid);
        setEnable(e.rollRate0_deg_s, rigid);
        setEnable(e.yawRate0_deg_s, rigid);
        setEnable(e.pitch0_deg, planar || rigid);
        setEnable(e.pitchRate0_deg_s, planar || rigid);
        setEnable(e.padX, planar || rigid);
        setEnable(e.padY, rigid);
        setEnable(e.lockGimbal, planar || rigid);
        jamOk = rigid && ~strcmp(c.solverKind,'v34');
        setEnable(e.jamGimbal, jamOk);
        setEnable(e.jamAltitude, jamOk);
        rateOk = rigid && any(strcmp(c.solverKind,{'rigid','v34','jam','case14'}));
        setEnable(e.gimbalRateLimit_deg_s, rateOk);
        case14 = strcmp(c.solverKind,'case14');
        setEnable(e.disturbAltitude, case14);
        setEnable(e.crossTrack_mps, case14);
        setEnable(e.switchAltitude, case14 && strcmp(c.guidanceMode,'late'));
        set(guidanceMenu,'Enable',onOff(case14));
        tankEdit = logical(e.useExplicitTanks.Value);
        setEnable(e.lox0, tankEdit);
        setEnable(e.lh20, tankEdit);
        setEnable(e.tankSplitOF, ~tankEdit);
        ofOn = ~strcmp(c.engineModel,'archived');
        setEnable(e.ofConstant, ofOn && strcmp(c.ofMode,'constant'));
        for n = 1:5
            setEnable(e.scheduleOF(n), ofOn && strcmp(c.ofMode,'schedule'));
        end
        for n = 1:4
            setEnable(e.scheduleAlt(n), ofOn && strcmp(c.ofMode,'schedule'));
        end
        set(ofMenu,'Enable',onOff(ofOn));
        if ~rigid
            e.jamGimbal.Value = 0;
        end
        if ~(planar || rigid)
            e.lockGimbal.Value = 0;
        end
        setappdata(fig,'cfg',c);
        refreshReadouts(c);
        onPreset();
    end

    function onEngine(~,~)
        c = readFields();
        c.engineModel = engineFromIndex(engineMenu.Value);
        c.ofMode = ofFromIndex(ofMenu.Value);
        c.guidanceMode = guidanceFromIndex(guidanceMenu.Value);
        if strcmp(c.engineModel,'archived')
            c.engineIdentity = 'Archived MATLAB engine: one rated thrust and one specific impulse.';
            if c.legacyRunner
                c.solverKind = 'archived';
            end
        else
            c.legacyRunner = false;
            if ~strcmp(c.solverKind,'v34')
                c.solverKind = 'v34';
                c.reproducibility = 'fresh';
                c.hasResolved = false;
            end
            c.model = 'rigid';
            modelMenu.Value = 3;
            if strcmp(c.engineModel,'cea')
                c.engineIdentity = 'Built-in CEA table. Ratios outside 4.5 to 6.5 are rejected.';
            end
        end
        setappdata(fig,'cfg',c);
        onModel();
    end

    function onPreset(~,~)
        lat = strcmp(presetFromIndex(presetMenu.Value),'lateralApproach');
        m = modelFromIndex(modelMenu.Value);
        setEnable(e.lateralOffset_m, lat && ~strcmp(m,'oned'));
        if lat && strcmp(m,'rigid')
            e.x0.edit.String = e.lateralOffset_m.edit.String;
            e.y0.edit.String = '0';
        elseif lat && strcmp(m,'planar')
            e.x0.edit.String = e.lateralOffset_m.edit.String;
        end
    end

    function resetDefaults(~,~)
        c = CAT_CustomScenario('blank');
        setappdata(fig,'cfg',c);
        writeFields(c);
        status.String = 'Defaults restored. This is a new archived-engine mission.';
        status.ForegroundColor = cyan;
    end

    function manageRuns(~,~)
        mgr = CAT_CustomLab('manage');
        if isstruct(mgr) && isfield(mgr,'changed') && mgr.changed
            result.menuRefresh = true;
            status.String = sprintf('Managed run (%s). Dropdown will refresh.',mgr.action);
            status.ForegroundColor = [0.3 0.9 0.55];
        end
    end

    function loadFromCase(~,~)
        index = CAT_ScenarioRegistry('index');
        labs = cell(1,numel(index));
        ids = cell(1,numel(index));
        for k = 1:numel(index)
            prefix = 'stored';
            if ~strcmp(index(k).trajectory,'stored')
                prefix = 'no trajectory';
            end
            labs{k} = sprintf('[%s] %s',prefix,index(k).label);
            ids{k} = index(k).id;
        end
        listing = CAT_CustomLab('list');
        if ~isempty(listing) && height(listing) > 0
            for k = 1:height(listing)
                labs{end+1} = ['[Case 10 save] ' char(listing.DisplayName(k))]; %#ok<AGROW>
                ids{end+1} = ['CUSTOM-' char(listing.File(k))]; %#ok<AGROW>
            end
        end
        [sel,ok] = listdlg('PromptString','Load a case into the editor:', ...
            'SelectionMode','single','ListString',labs,'ListSize',[560 360], ...
            'Name','Load from Case');
        if ~ok, return; end
        applyId(ids{sel});
    end

    function applyId(id)
        try
            report = CAT_CustomScenario('extract',id);
        catch ME
            warndlg(ME.message,'Load from Case');
            return
        end
        if ~isgraphics(fig)
            return
        end
        setappdata(fig,'cfg',report.cfg);
        writeFields(report.cfg);
        if strcmp(report.cfg.reproducibility,'replay-only')
            status.String = ['Replay only. Missing: ' char(strjoin(report.cfg.missing,'; '))];
            status.ForegroundColor = [0.95 0.75 0.35];
        else
            status.String = sprintf('Loaded %s. Run & Save writes a new custom name.',id);
            status.ForegroundColor = [0.3 0.9 0.55];
        end
    end

    function importTable(~,~)
        [file,path] = uigetfile({'*.csv;*.mat','Engine table'},'Import engine table');
        if isequal(file,0), return; end
        try
            table = CAT_V34_EngineTable('import',fullfile(path,file));
        catch ME
            warndlg(ME.message,'Import table');
            return
        end
        c = readFields();
        c.engineModel = 'imported';
        c.engineTable = table;
        c.engineFile = fullfile(path,file);
        c.engineIdentity = sprintf('Imported %s. Coverage %g to %g. %s', ...
            table.source, table.OF(1), table.OF(end), table.convention);
        c.legacyRunner = false;
        c.solverKind = 'v34';
        c.model = 'rigid';
        c.hasResolved = false;
        c.reproducibility = 'fresh';
        setappdata(fig,'cfg',c);
        engineMenu.Value = 3;
        modelMenu.Value = 3;
        onModel();
        status.String = ['Imported ' file];
        status.ForegroundColor = [0.3 0.9 0.55];
    end

    function doValidate(~,~)
        c = readFields();
        v = CAT_CustomScenario('validate',c);
        setappdata(fig,'cfg',c);
        if v.ok
            status.String = 'Validation OK.';
            status.ForegroundColor = [0.3 0.9 0.55];
        else
            status.String = ['Validation failed: ' char(strjoin(v.errors,'; '))];
            status.ForegroundColor = [1 0.35 0.3];
        end
    end

    function doRun(~,~)
        runInternal(false);
    end

    function doRunReplay(~,~)
        runInternal(true);
    end

    function runInternal(wantReplay)
        c = readFields();
        setappdata(fig,'cfg',c);
        v = CAT_CustomScenario('validate',c);
        if ~v.ok
            status.String = ['Validation failed: ' char(strjoin(v.errors,'; '))];
            status.ForegroundColor = [1 0.35 0.3];
            return
        end
        status.String = 'Running…';
        status.ForegroundColor = cyan;
        drawnow;
        try
            outRun = CAT_CustomScenario('run',c);
        catch ME
            status.String = ['Run failed: ' ME.message];
            status.ForegroundColor = [1 0.35 0.3];
            return
        end
        result.ok = true;
        result.out = outRun;
        result.replay = wantReplay;
        result.menuRefresh = true;
        status.String = sprintf('Saved "%s" → %s',outRun.cfg.displayName,outRun.file);
        status.ForegroundColor = [0.3 0.9 0.55];
        if wantReplay
            uiresume(fig);
            if isgraphics(fig), close(fig); end
        end
    end

    function doSweep(~,~)
        c = readFields();
        raw = str2double(split(string(sweepEdit.String),{',',' '}));
        raw = raw(isfinite(raw));
        fieldName = sweepMenu.String{sweepMenu.Value};
        status.String = 'Sweep running…';
        drawnow;
        try
            swept = CAT_CustomScenario('sweep',c,fieldName,raw);
        catch ME
            status.String = ['Sweep failed: ' ME.message];
            status.ForegroundColor = [1 0.35 0.3];
            return
        end
        result.menuRefresh = true;
        status.String = ['Sweep CSV ' swept.file];
        status.ForegroundColor = [0.3 0.9 0.55];
    end

    function c = current()
        c = getappdata(fig,'cfg');
        if ~isstruct(c)
            c = CAT_CustomScenario('blank');
        end
    end

    function c = readFields()
        c = current();
        c.model = modelFromIndex(modelMenu.Value);
        c.missionPreset = presetFromIndex(presetMenu.Value);
        c.engineModel = engineFromIndex(engineMenu.Value);
        c.ofMode = ofFromIndex(ofMenu.Value);
        c.guidanceMode = guidanceFromIndex(guidanceMenu.Value);
        c.lateralOffset_m = numOf(e.lateralOffset_m);
        c.altitude0 = numOf(e.altitude0);
        c.x0 = numOf(e.x0);
        c.y0 = numOf(e.y0);
        c.velocity0 = numOf(e.velocity0);
        c.vx0 = numOf(e.vx0);
        c.vy0 = numOf(e.vy0);
        c.propellant0 = numOf(e.propellant0);
        c.dryMass = numOf(e.dryMass);
        c.lox0 = numOrNan(e.lox0);
        c.lh20 = numOrNan(e.lh20);
        c.useExplicitTanks = logical(e.useExplicitTanks.Value);
        c.tankSplitOF = numOf(e.tankSplitOF);
        c.padX = numOf(e.padX);
        c.padY = numOf(e.padY);
        c.maxThrust = numOf(e.maxThrust);
        c.minThrottle = numOf(e.minThrottle);
        c.maxThrottle = numOf(e.maxThrottle);
        c.gimbalLimit_deg = numOf(e.gimbalLimit_deg);
        c.gimbalRateLimit_deg_s = numOf(e.gimbalRateLimit_deg_s);
        c.ofConstant = numOrNan(e.ofConstant);
        for n = 1:5
            c.scheduleOF(n) = numOrNan(e.scheduleOF(n));
        end
        for n = 1:4
            c.scheduleAlt(n) = numOrNan(e.scheduleAlt(n));
        end
        c.roll0_deg = numOf(e.roll0_deg);
        c.pitch0_deg = numOf(e.pitch0_deg);
        c.yaw0_deg = numOf(e.yaw0_deg);
        c.rollRate0_deg_s = numOf(e.rollRate0_deg_s);
        c.pitchRate0_deg_s = numOf(e.pitchRate0_deg_s);
        c.yawRate0_deg_s = numOf(e.yawRate0_deg_s);
        c.triggerAltitude = numOf(e.triggerAltitude);
        c.thrustLoss = numOf(e.thrustLoss);
        c.failureEnabled = logical(e.failureEnabled.Value);
        c.lockGimbal = logical(e.lockGimbal.Value);
        c.jamGimbal = logical(e.jamGimbal.Value);
        c.jamAltitude = numOf(e.jamAltitude);
        c.disturbAltitude = numOrNan(e.disturbAltitude);
        c.crossTrack_mps = numOf(e.crossTrack_mps);
        c.switchAltitude = numOrNan(e.switchAltitude);
        c.completeShutdown = false;
        c.vzLimit = numOf(e.vzLimit);
        c.missLimit = numOf(e.missLimit);
        c.reserveKg = numOf(e.reserveKg);
        c.pitchLimit = numOf(e.pitchLimit);
        c.rollLimit = numOf(e.rollLimit);
        c.gateOverride = logical(e.gateOverride.Value);
        c.displayName = strtrim(nameEdit.String);
        c.tag = regexprep(strtrim(tagEdit.String),'[^A-Za-z0-9_\-]','');
        if strlength(string(c.tag)) == 0, c.tag = 'custom'; end
        if strlength(string(c.displayName)) == 0, c.displayName = c.tag; end
        setappdata(fig,'cfg',c);
    end

    function writeFields(c)
        modelMenu.Value = modelIndex(c.model);
        presetMenu.Value = presetIndex(c.missionPreset);
        engineMenu.Value = engineIndex(c.engineModel);
        ofMenu.Value = ofIndex(c.ofMode);
        guidanceMenu.Value = guidanceIndex(c.guidanceMode);
        putNum(e.lateralOffset_m,c.lateralOffset_m);
        putNum(e.altitude0,c.altitude0);
        putNum(e.x0,c.x0);
        putNum(e.y0,c.y0);
        putNum(e.velocity0,c.velocity0);
        putNum(e.vx0,c.vx0);
        putNum(e.vy0,c.vy0);
        putNum(e.propellant0,c.propellant0);
        putNum(e.dryMass,c.dryMass);
        putNum(e.lox0,c.lox0);
        putNum(e.lh20,c.lh20);
        e.useExplicitTanks.Value = logical(c.useExplicitTanks);
        putNum(e.tankSplitOF,c.tankSplitOF);
        putNum(e.padX,c.padX);
        putNum(e.padY,c.padY);
        putNum(e.maxThrust,c.maxThrust);
        putNum(e.minThrottle,c.minThrottle);
        putNum(e.maxThrottle,c.maxThrottle);
        putNum(e.gimbalLimit_deg,c.gimbalLimit_deg);
        putNum(e.gimbalRateLimit_deg_s,c.gimbalRateLimit_deg_s);
        putNum(e.ofConstant,c.ofConstant);
        for n = 1:5
            putNum(e.scheduleOF(n),c.scheduleOF(n));
        end
        for n = 1:4
            putNum(e.scheduleAlt(n),c.scheduleAlt(n));
        end
        putNum(e.roll0_deg,c.roll0_deg);
        putNum(e.pitch0_deg,c.pitch0_deg);
        putNum(e.yaw0_deg,c.yaw0_deg);
        putNum(e.rollRate0_deg_s,c.rollRate0_deg_s);
        putNum(e.pitchRate0_deg_s,c.pitchRate0_deg_s);
        putNum(e.yawRate0_deg_s,c.yawRate0_deg_s);
        putNum(e.triggerAltitude,c.triggerAltitude);
        putNum(e.thrustLoss,c.thrustLoss);
        e.failureEnabled.Value = logical(c.failureEnabled);
        e.lockGimbal.Value = logical(c.lockGimbal);
        e.jamGimbal.Value = logical(c.jamGimbal);
        putNum(e.jamAltitude,c.jamAltitude);
        putNum(e.disturbAltitude,c.disturbAltitude);
        putNum(e.crossTrack_mps,c.crossTrack_mps);
        putNum(e.switchAltitude,c.switchAltitude);
        putNum(e.vzLimit,c.vzLimit);
        putNum(e.missLimit,c.missLimit);
        putNum(e.reserveKg,c.reserveKg);
        putNum(e.pitchLimit,c.pitchLimit);
        putNum(e.rollLimit,c.rollLimit);
        e.gateOverride.Value = logical(c.gateOverride);
        nameEdit.String = char(string(c.displayName));
        tagEdit.String = char(string(c.tag));
        onModel();
    end

    function refreshReadouts(c)
        [~,~,prop] = tanksFrom(c);
        wetText.String = sprintf('Resolved wet mass %.6g kg  |  propellant %.6g kg  |  dry %.6g kg', ...
            c.dryMass+prop, prop, c.dryMass);
        sourceText.String = c.provenance;
        if strcmp(c.reproducibility,'replay-only')
            sourceText.ForegroundColor = [0.95 0.55 0.3];
        elseif strcmp(c.reproducibility,'reproduce')
            sourceText.ForegroundColor = [0.45 0.95 0.65];
        else
            sourceText.ForegroundColor = [0.95 0.85 0.45];
        end
        ceilingText.String = CAT_CustomScenario('ceilings',c);
        eventText.String = CAT_CustomScenario('preview',c);
        guideNote.String = c.guidanceNote;
        gateNote.String = c.gateNote;
        if c.gateOverride
            gateNote.String = ['EXPERIMENTAL OVERRIDE. ' c.gateNote];
        end
        seedBits = 'No trial loaded.';
        if strlength(string(c.trial)) > 0 || isfinite(c.seed)
            seedBits = sprintf('Trial %s   seed %s. %s', ...
                char(string(c.trial)), numStr(c.seed), c.seedNote);
        end
        seedText.String = seedBits;
    end

    function [lox,lh2,prop] = tanksFrom(c)
        if c.useExplicitTanks && isfinite(c.lox0) && isfinite(c.lh20)
            lox = c.lox0; lh2 = c.lh20; prop = lox+lh2;
        else
            prop = c.propellant0;
            split = c.tankSplitOF;
            if ~isfinite(split) || split <= 0, split = 5.5; end
            lh2 = prop/(1+split);
            lox = prop-lh2;
        end
    end
end

function h = field(parent,pos,labelStr,value)
if isprop(parent,'BackgroundColor')
    labelBg = parent.BackgroundColor;
else
    labelBg = [0.06 0.09 0.12];
end
h.label = uicontrol(parent,'Style','text','Units','normalized', ...
    'Position',[pos(1) pos(2)+pos(4)*0.48 pos(3) pos(4)*0.48], ...
    'String',labelStr,'BackgroundColor',labelBg, ...
    'ForegroundColor',[0.7 0.78 0.85],'HorizontalAlignment','left','FontSize',8);
h.edit = uicontrol(parent,'Style','edit','Units','normalized', ...
    'Position',[pos(1) pos(2) pos(3) pos(4)*0.46], ...
    'String',numStr(value),'BackgroundColor',[0.02 0.04 0.06], ...
    'ForegroundColor',[0.9 0.95 1],'HorizontalAlignment','left');
end

function putNum(h,value)
h.edit.String = numStr(value);
end

function s = numStr(value)
if isempty(value) || ~isscalar(value) || ~isfinite(value)
    s = '';
else
    s = sprintf('%.16g',value);
end
end

function setEnable(h,on)
if isstruct(h) && isfield(h,'edit')
    set(h.edit,'Enable',onOff(on));
    set(h.label,'Enable',onOff(on));
else
    set(h,'Enable',onOff(on));
end
end

function s = onOff(on)
if on, s = 'on'; else, s = 'off'; end
end

function v = numOf(h)
v = str2double(strtrim(h.edit.String));
if ~isscalar(v) || ~isfinite(v), v = 0; end
end

function v = numOrNan(h)
v = str2double(strtrim(h.edit.String));
if ~isscalar(v) || ~isfinite(v), v = NaN; end
end

function idx = modelIndex(model)
switch model
    case 'planar', idx = 2;
    case 'rigid', idx = 3;
    otherwise, idx = 1;
end
end

function model = modelFromIndex(idx)
switch idx
    case 2, model = 'planar';
    case 3, model = 'rigid';
    otherwise, model = 'oned';
end
end

function idx = presetIndex(p)
if strcmp(p,'lateralApproach'), idx = 2; else, idx = 1; end
end

function p = presetFromIndex(idx)
if idx == 2, p = 'lateralApproach'; else, p = 'vertical'; end
end

function idx = engineIndex(model)
switch model
    case 'cea', idx = 2;
    case 'imported', idx = 3;
    otherwise, idx = 1;
end
end

function model = engineFromIndex(idx)
switch idx
    case 2, model = 'cea';
    case 3, model = 'imported';
    otherwise, model = 'archived';
end
end

function idx = ofIndex(mode)
if strcmp(mode,'schedule'), idx = 2; else, idx = 1; end
end

function mode = ofFromIndex(idx)
if idx == 2, mode = 'schedule'; else, mode = 'constant'; end
end

function idx = guidanceIndex(mode)
switch mode
    case 'early', idx = 2;
    case 'late', idx = 3;
    otherwise, idx = 1;
end
end

function mode = guidanceFromIndex(idx)
switch idx
    case 2, mode = 'early';
    case 3, mode = 'late';
    otherwise, mode = 'track';
end
end

function cfg = mergeOnto(cfg, extra)
names = fieldnames(extra);
for k = 1:numel(names)
    cfg.(names{k}) = extra.(names{k});
end
end
