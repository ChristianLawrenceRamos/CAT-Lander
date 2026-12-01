function varargout = CAT_ScenarioRegistry(action,varargin)
% CAT_SCENARIOREGISTRY
% Saved-trajectory index for interactive replay.
% Does not integrate and does not load Monte Carlo campaigns.

switch action
    case 'index'
        varargout{1} = catalog();
    case 'load'
        varargout{1} = loadEntry(varargin{1});
    case 'menu'
        enabled = true;
        if numel(varargin) >= 3
            enabled = varargin{3};
        end
        varargout{1} = buildMenu(varargin{1},varargin{2},enabled);
    case 'missing'
        varargout{1} = missingTable();
    case 'inferMeta'
        varargout{1} = inferMeta(varargin{1});
    otherwise
        error('Unknown registry action: %s',action);
end

end

function menu = buildMenu(P,R,enabled)

rows = catalog();
matchedMeta = inferMeta(R);
matchedId = 'ACTIVE';
matchedTag = '';
if isfield(P,'sim') && isfield(P.sim,'registryId') && ...
        strlength(string(P.sim.registryId)) > 0
    hit = strcmp({rows.id},char(string(P.sim.registryId)));
    if any(hit)
        row = rows(find(hit,1,'first'));
        matchedMeta = row.meta;
        matchedId = row.id;
        matchedTag = row.fileTag;
    end
elseif isfield(P,'sim') && isfield(P.sim,'fileTag') && ...
        strlength(string(P.sim.fileTag)) > 0
    hit = strcmp({rows.fileTag},char(string(P.sim.fileTag)));
    if any(hit)
        row = rows(find(hit,1,'first'));
        matchedMeta = row.meta;
        matchedId = row.id;
        matchedTag = row.fileTag;
    end
end

active = CAT_Replay('describe',P,R,matchedMeta);
first = blankEntry();
first.id = matchedId;
first.label = ['Active | ' active.header];
if strlength(string(matchedTag)) > 0
    first.fileTag = matchedTag;
else
    first.fileTag = active.fileTag;
end
first.R = R;
first.P = P;
first.loaded = true;
first.meta = matchedMeta;
first.meta.id = matchedId;
first.playable = true;
first.kind = 'active';
if ~isfield(first.meta,'label') || strlength(string(first.meta.label)) == 0
    first.meta.label = active.header;
end
menu = first;

if ~enabled
    return
end

% Group stored Cases 1-9 by case number (includes 2A..2F, 7A/7B).
for caseNum = 1:9
    title = sprintf('Case %d',caseNum);
    hits = false(size(rows));
    for k = 1:numel(rows)
        hits(k) = strcmp(rows(k).trajectory,'stored') && ...
            caseNumberOf(rows(k).meta.caseFamily) == caseNum;
    end
    idx = find(hits);
    if isempty(idx), continue; end
    menu(end+1) = separatorEntry(sprintf('── %s ──',title)); %#ok<AGROW>
    for k = idx(:)'
        row = rows(k);
        if strcmp(row.id,matchedId) || ...
                (strlength(string(matchedTag)) > 0 && ...
                strcmp(row.fileTag,matchedTag))
            menu(1).meta = row.meta;
            menu(1).id = row.id;
            menu(1).fileTag = row.fileTag;
            menu(1).label = ['Active | ' row.meta.header];
            continue
        end
        menu(end+1) = storedEntry(row); %#ok<AGROW>
    end
end

% Case 10 — verified custom runs (refreshed from disk each menu build).
menu(end+1) = separatorEntry('── Case 10 | Custom Lab ──'); %#ok<AGROW>
customs = listCustomMenuEntries();
if isempty(customs)
    menu(end+1) = statusEntry('Case10-EMPTY', ...
        'Case 10 | (no saved custom runs — use CUSTOM)', ...
        'No verified custom runs saved yet.'); %#ok<AGROW>
else
    for k = 1:numel(customs)
        menu(end+1) = customs(k); %#ok<AGROW>
    end
end

% Case 11 — inclined approach (file-gated).
menu(end+1) = separatorEntry('── Case 11 | Inclined Approach ──'); %#ok<AGROW>
c11 = find(strcmp({rows.id},'Case11'),1,'first');
if ~isempty(c11) && strcmp(rows(c11).trajectory,'stored')
    menu(end+1) = storedEntry(rows(c11)); %#ok<AGROW>
else
    menu(end+1) = statusEntry('Case11-UNAVAIL', ...
        'Case 11 | Replay unavailable', ...
        'Inclined-approach trajectory missing or failed verification.'); %#ok<AGROW>
end

% Case 12 — 3-D Monte Carlo (file-gated representatives).
menu(end+1) = separatorEntry('── Case 12 | 3-D Monte Carlo ──'); %#ok<AGROW>
c12 = find(startsWith({rows.id},'C12-'));
if isempty(c12)
    menu(end+1) = statusEntry('Case12-PENDING', ...
        'Case 12 | Pilot pending', ...
        '3-D Monte Carlo pilot not yet registered.'); %#ok<AGROW>
else
    for k = c12(:)'
        menu(end+1) = storedEntry(rows(k)); %#ok<AGROW>
    end
end

% Case 13 — severe failures (file-gated).
menu(end+1) = separatorEntry('── Case 13 | Severe Failures ──'); %#ok<AGROW>
c13 = find(startsWith({rows.id},'C13-'));
if isempty(c13)
    menu(end+1) = statusEntry('Case13-UNAVAIL', ...
        'Case 13 | Replay unavailable', ...
        'No verified Case 13 trajectories on disk.'); %#ok<AGROW>
else
    for k = c13(:)'
        menu(end+1) = storedEntry(rows(k)); %#ok<AGROW>
    end
end

% Case 14 — point of no return (file-gated).
menu(end+1) = separatorEntry('── Case 14 | Point of No Return ──'); %#ok<AGROW>
c14 = find(startsWith({rows.id},'C14-'));
if isempty(c14)
    menu(end+1) = statusEntry('Case14-UNAVAIL', ...
        'Case 14 | Replay unavailable', ...
        'No verified Case 14 trajectories on disk.'); %#ok<AGROW>
else
    for k = c14(:)'
        menu(end+1) = storedEntry(rows(k)); %#ok<AGROW>
    end
end

% Case 15 — constant mixture ratio (file-gated).
menu(end+1) = separatorEntry('── Case 15 | Constant Mixture ──'); %#ok<AGROW>
c15 = find(startsWith({rows.id},'C15-'));
if isempty(c15)
    menu(end+1) = statusEntry('Case15-UNAVAIL', ...
        'Case 15 | Replay unavailable', ...
        'No verified Case 15 trajectories on disk.'); %#ok<AGROW>
else
    for k = c15(:)'
        menu(end+1) = storedEntry(rows(k)); %#ok<AGROW>
    end
end

% Case 16 — variable mixture ratio (file-gated).
menu(end+1) = separatorEntry('── Case 16 | Variable Mixture ──'); %#ok<AGROW>
c16 = find(startsWith({rows.id},'C16-'));
if isempty(c16)
    menu(end+1) = statusEntry('Case16-UNAVAIL', ...
        'Case 16 | Replay unavailable', ...
        'No verified Case 16 trajectories on disk.'); %#ok<AGROW>
else
    for k = c16(:)'
        menu(end+1) = storedEntry(rows(k)); %#ok<AGROW>
    end
end

menu(end+1) = separatorEntry('── V3.4 propellant depletion ──'); %#ok<AGROW>
dep = find(startsWith({rows.id},'V34DEP-'));
if isempty(dep)
    menu(end+1) = statusEntry('V34DEP-UNAVAIL', ...
        'V3.4 depletion replays unavailable', ...
        'Matched depletion replays have not been saved.'); %#ok<AGROW>
else
    for k = dep(:)'
        menu(end+1) = storedEntry(rows(k)); %#ok<AGROW>
    end
end

menu(end+1) = separatorEntry('── V3.4 paired policies ──'); %#ok<AGROW>
v34 = find(startsWith({rows.id},'V34MC-') | startsWith({rows.id},'V34BR-'));
if isempty(v34)
    menu(end+1) = statusEntry('V34MC-UNAVAIL', ...
        'V3.4 paired replays unavailable', ...
        'Paired Monte Carlo representatives have not been saved.'); %#ok<AGROW>
else
    for k = v34(:)'
        menu(end+1) = storedEntry(rows(k)); %#ok<AGROW>
    end
end

end

function item = storedEntry(row)

item = blankEntry();
item.id = row.id;
item.label = row.label;
item.fileTag = row.fileTag;
item.file = row.file;
item.meta = row.meta;
item.loaded = false;
item.playable = true;
item.kind = 'stored';
if row.preload
    loaded = loadEntry(row.id);
    item.R = loaded.R;
    item.P = loaded.P;
    item.loaded = true;
end

end

function item = separatorEntry(label)

item = blankEntry();
item.id = ['SEP-' regexprep(label,'[^A-Za-z0-9]','_')];
item.label = label;
item.playable = false;
item.kind = 'separator';
item.loaded = true;
item.meta = struct('header',label,'label',label,'caseFamily','');

end

function item = statusEntry(id,label,note)

item = blankEntry();
item.id = id;
item.label = label;
item.playable = false;
item.kind = 'status';
item.loaded = true;
item.note = note;
item.meta = struct('header',label,'label',label,'caseFamily','');

end

function items = listCustomMenuEntries()

items = blankEntry();
items(1) = [];
listing = CAT_CustomLab('list');
if isempty(listing) || height(listing) == 0
    return
end
% Newest first so a just-saved run is easy to find.
[~,ord] = sort(listing.File,'descend');
listing = listing(ord,:);
for k = 1:height(listing)
    name = char(listing.File(k));
    dispName = char(listing.DisplayName(k));
    item = blankEntry();
    item.id = ['CUSTOM-' name];
    item.label = ['Case 10 | ' dispName];
    item.fileTag = regexprep(name,'[^A-Za-z0-9_]','_');
    item.file = fullfile('Results','V33_Custom',name);
    item.loaded = false;
    item.playable = true;
    item.kind = 'custom';
    item.meta = struct( ...
        'header',['CASE 10 | CUSTOM ' upper(dispName)], ...
        'label',['CASE 10 | CUSTOM ' upper(dispName)], ...
        'caseFamily','CASE 10', ...
        'model','oned', ...
        'displayHeader','CASE 10 | CUSTOM LAB');
    items(end+1) = item; %#ok<AGROW>
end

end

function loaded = loadEntry(id)

id = char(string(id));
if startsWith(id,'CUSTOM-')
    name = erase(id,'CUSTOM-');
    bundle = CAT_CustomLab('load',name);
    loaded.R = bundle.R;
    loaded.P = bundle.P;
    if ~isfield(loaded.P,'sim'), loaded.P.sim = struct; end
    loaded.P.sim.registryId = id;
    loaded.P.sim.fileTag = regexprep(name,'[^A-Za-z0-9_]','_');
    dispName = name;
    if isfield(bundle,'cfg') && isfield(bundle.cfg,'displayName') && ...
            strlength(string(bundle.cfg.displayName)) > 0
        dispName = char(string(bundle.cfg.displayName));
    elseif isfield(bundle,'cfg') && isfield(bundle.cfg,'tag')
        dispName = char(string(bundle.cfg.tag));
    end
    loaded.P.sim.caseLabel = ['CASE 10 | CUSTOM ' upper(dispName)];
    loaded.P.sim.displayName = dispName;
    loaded.meta = inferMeta(loaded.R);
    loaded.meta.caseFamily = 'CASE 10';
    loaded.meta.header = loaded.P.sim.caseLabel;
    loaded.meta.label = loaded.P.sim.caseLabel;
    loaded.meta.displayHeader = 'CASE 10 | CUSTOM LAB';
    if isfield(bundle,'cfg')
        loaded.cfg = bundle.cfg;
        if isfield(bundle.cfg,'model')
            loaded.meta.model = bundle.cfg.model;
        end
    end
    % Stamp mission ICs for fixed MissionPaths reference when present.
    if isfield(bundle,'cfg')
        if isfield(bundle.cfg,'x0'), loaded.P.sim.missionX0 = bundle.cfg.x0; end
        if isfield(bundle.cfg,'y0'), loaded.P.sim.missionY0 = bundle.cfg.y0; end
        if isfield(bundle.cfg,'model')
            loaded.P.sim.dynamicsModel = bundle.cfg.model;
        end
    end
    loaded.file = bundle.file;
    loaded.id = id;
    return
end

rows = catalog();
match = strcmp({rows.id},id);
if ~any(match)
    error('Scenario %s is not in the registry.',id);
end
row = rows(find(match,1,'first'));
if ~strcmp(row.trajectory,'stored')
    error('Scenario %s has no stored trajectory. %s',id,row.note);
end
file = fullfile(fileparts(which('CAT_Parameters')),row.file);
if ~isfile(file)
    error('Scenario file is missing: %s',file);
end

if strlength(string(row.subId)) > 0
    bundle = load(file,'detailed');
    ids = string({bundle.detailed.id});
    pick = find(ids == string(row.subId),1,'first');
    if isempty(pick)
        error('Case 3 item %s was not in the saved file.',row.subId);
    end
    loaded.R = bundle.detailed(pick).R;
    loaded.P = bundle.detailed(pick).P;
else
    bundle = load(file,row.resultVar,row.paramVar);
    loaded.R = bundle.(row.resultVar);
    loaded.P = bundle.(row.paramVar);
end
% Stamp registry identity onto P for menu/header/export without
% rewriting the archived MAT file on disk.
if ~isfield(loaded.P,'sim')
    loaded.P.sim = struct;
end
loaded.P.sim.registryId = row.id;
loaded.P.sim.fileTag = row.fileTag;
loaded.P.sim.caseLabel = row.meta.header;
loaded.meta = row.meta;
loaded.file = file;
loaded.id = row.id;

end

function T = missingTable()

rows = catalog();
keep = ~strcmp({rows.trajectory},'stored');
rows = rows(keep);
if isempty(rows)
    T = table();
    return
end
T = table(string({rows.id})',string({rows.label})', ...
    string({rows.file})',string({rows.note})', ...
    'VariableNames',{'ID','Label','File','Note'});

end

function rows = catalog()

spec = { ...
    'Case01','Case 1 | Nominal descent', ...
    fullfile('Results','CAT_V15_Case01_Regression.mat'), ...
    'R','P','',true,'CAT_Simulate', ...
    'Stored Case 1 regression trajectory.'
    'Case02A','Case 2A | 20% loss at 800 m', ...
    fullfile('Results','Case02_Batch','CAT_V15_Case02A.mat'), ...
    'R','P','',true,'CAT_Simulate', ...
    'Stored Case 2A trajectory.'
    'Case02B','Case 2B | 20% loss at 400 m', ...
    fullfile('Results','Case02_Batch','CAT_V15_Case02B.mat'), ...
    'R','P','',true,'CAT_Simulate', ...
    'Stored Case 2B trajectory.'
    'Case02C','Case 2C | 20% loss at 100 m', ...
    fullfile('Results','Case02_Batch','CAT_V15_Case02C.mat'), ...
    'R','P','',true,'CAT_Simulate', ...
    'Stored Case 2C trajectory.'
    'Case02D','Case 2D | 30% loss at 800 m', ...
    fullfile('Results','Case02_Batch','CAT_V15_Case02D.mat'), ...
    'R','P','',true,'CAT_Simulate', ...
    'Stored Case 2D trajectory.'
    'Case02E','Case 2E | 30% loss at 400 m', ...
    fullfile('Results','Case02_Batch','CAT_V15_Case02E.mat'), ...
    'R','P','',true,'CAT_Simulate', ...
    'Stored Case 2E trajectory. Unsafe vertical touchdown.'
    'Case02F','Case 2F | 30% loss at 100 m', ...
    fullfile('Results','Case02_Batch','CAT_V15_Case02F.mat'), ...
    'R','P','',true,'CAT_Simulate', ...
    'Stored Case 2F trajectory.'
    'Case03A','Case 3A | 600 kg, safe, reserve short', ...
    fullfile('Results','Case03_Propellant','CAT_V16_Case03.mat'), ...
    'R','P','3A',false,'CAT_Simulate', ...
    'Stored 600 kg coast-enabled run. Safe touchdown, 341.958 kg left.'
    'Case03B','Case 3B | 300 kg, safe, reserve short', ...
    fullfile('Results','Case03_Propellant','CAT_V16_Case03.mat'), ...
    'R','P','3B',false,'CAT_Simulate', ...
    'Stored 300 kg run. Safe touchdown, 49.548 kg left.'
    'Case03C','Case 3C | 150 kg, propellant depletion', ...
    fullfile('Results','Case03_Propellant','CAT_V16_Case03.mat'), ...
    'R','P','3C',false,'CAT_Simulate', ...
    'Stored 150 kg run. Coast impact 30.375 m/s.'
    'Case03-247','Case 3 | 247 kg safe-touchdown bracket', ...
    fullfile('Results','Case03_Refined','CAT_Case03_Refined.mat'), ...
    '','','',false,'CAT_Case03_Refine', ...
    'MISSING HISTORY. The 247 kg failure is stored as a scalar result only.'
    'Case03-248','Case 3 | 248 kg safe-touchdown bracket', ...
    fullfile('Results','Case03_Refined','CAT_Case03_Refined.mat'), ...
    '','','',false,'CAT_Case03_Refine', ...
    'MISSING HISTORY. The 248 kg pass is stored as a scalar result only.'
    'Case03-618','Case 3 | 618 kg mission bracket', ...
    fullfile('Results','Case03_Refined','CAT_Case03_Refined.mat'), ...
    '','','',false,'CAT_Case03_Refine', ...
    'MISSING HISTORY. 618 kg leaves 359.503 kg and fails the reserve.'
    'Case03-619','Case 3 | 619 kg mission bracket', ...
    fullfile('Results','Case03_Refined','CAT_Case03_Refined.mat'), ...
    '','','',false,'CAT_Case03_Refine', ...
    'MISSING HISTORY. 619 kg leaves 360.477 kg and meets the reserve.'
    'S4-H','Case 4 | Healthy TVC after +10 deg', ...
    fullfile('Results','Planar_Supplement','Trajectories','CAT_S4-H.mat'), ...
    'Rh','P0','',false,'CAT_PlanarRunV31', ...
    'Stored healthy +/-8 deg response. Peak gimbal 6.755 deg.'
    'S4-R3','Case 4 | Gimbal restricted to +/-3 deg', ...
    fullfile('Results','Planar_Supplement','Trajectories','CAT_S4-R3.mat'), ...
    'Rr','P0','',false,'CAT_PlanarRunV31', ...
    'Stored restricted-stop response. Actual gimbal reaches 3 deg.'
    'S4-L0','Case 4 | Locked gimbal', ...
    fullfile('Results','Planar_Supplement','Trajectories','CAT_S4-L0.mat'), ...
    'Rl','P0','',false,'CAT_PlanarRunV31', ...
    'Stored locked nozzle. Actual gimbal stays 0. Miss 155.677 m.'
    'S5-A+010-W+000','Case 5 | Initial pitch +10 deg', ...
    fullfile('Results','V33_Recovered','Trajectories','CAT_S5-A+010-W+000.mat'), ...
    'R','P','',false,'CAT_PlanarRunV31', ...
    'V3.3 recovered history. Metrics matched Planar_Supplement summary.'
    'S5-A-010-W+000','Case 5 | Initial pitch -10 deg', ...
    fullfile('Results','V33_Recovered','Trajectories','CAT_S5-A-010-W+000.mat'), ...
    'R','P','',false,'CAT_PlanarRunV31', ...
    'V3.3 recovered history. Metrics matched Planar_Supplement summary.'
    'S5-A+000-W+010','Case 5 | Initial rate +10 deg/s', ...
    fullfile('Results','V33_Recovered','Trajectories','CAT_S5-A+000-W+010.mat'), ...
    'R','P','',false,'CAT_PlanarRunV31', ...
    'V3.3 recovered history. Metrics matched Planar_Supplement summary.'
    'S5-A+000-W-010','Case 5 | Initial rate -10 deg/s', ...
    fullfile('Results','V33_Recovered','Trajectories','CAT_S5-A+000-W-010.mat'), ...
    'R','P','',false,'CAT_PlanarRunV31', ...
    'V3.3 recovered history. Metrics matched Planar_Supplement summary.'
    'S5-A+030-W+020','Case 5 | High attitude excursion', ...
    fullfile('Results','V33_Recovered','Trajectories','CAT_S5-A+030-W+020.mat'), ...
    'R','P','',false,'CAT_PlanarRunV31', ...
    'V3.3 recovered history. Peak pitch ~49.4 deg.'
    'S5-A+020-W+020','Case 5 | Actuator saturation', ...
    fullfile('Results','V33_Recovered','Trajectories','CAT_S5-A+020-W+020.mat'), ...
    'R','P','',false,'CAT_PlanarRunV31', ...
    'V3.3 recovered history. Gimbal saturates at +/-8 deg.'
    'S6-L20-G8','Case 6 | 20% loss healthy gimbal', ...
    fullfile('Results','V33_Recovered','Trajectories','CAT_S6-L20-G8.mat'), ...
    'R','P','',false,'CAT_PlanarRunV31', ...
    'V3.3 recovered history. Successful recovery under 20% loss.'
    'S6-L20-G3','Case 6 | 20% loss restricted gimbal', ...
    fullfile('Results','V33_Recovered','Trajectories','CAT_S6-L20-G3.mat'), ...
    'R','P','',false,'CAT_PlanarRunV31', ...
    'V3.3 recovered history. Restricted to +/-3 deg.'
    'S6-L30-G8','Case 6 | 30% loss unsafe touchdown', ...
    fullfile('Results','V33_Recovered','Trajectories','CAT_S6-L30-G8.mat'), ...
    'R','P','',false,'CAT_PlanarRunV31', ...
    'V3.3 recovered history. Unsafe vertical touchdown.'
    'S6-L30-G0','Case 6 | 30% loss locked gimbal', ...
    fullfile('Results','V33_Recovered','Trajectories','CAT_S6-L30-G0.mat'), ...
    'R','P','',false,'CAT_PlanarRunV31', ...
    'V3.3 recovered history. Locked gimbal with 30% loss.'
    'Case05','Case 5 | Attitude and rate recovery (summary)', ...
    fullfile('Results','Planar_Supplement','CAT_Planar_RecoveryMap.csv'), ...
    '','','',false,'CAT_PlanarRunV31', ...
    'MISSING FULL GRID HISTORIES. Representatives recovered under S5-* IDs.'
    'Case06','Case 6 | Combined loss and gimbal mode (summary)', ...
    fullfile('Results','Planar_Supplement','CAT_Planar_Supplement_Summary.csv'), ...
    '','','',false,'CAT_PlanarRunV31', ...
    'MISSING FULL SET HISTORIES. Representatives recovered under S6-* IDs.'
    'Case07A','Case 7A | Seed 267 Monte Carlo', ...
    fullfile('Results','Case07_MonteCarlo','CAT_Case07_Trials.csv'), ...
    '','','',false,'CAT_Case07', ...
    'MISSING SINGLE TRAJECTORY. Trial table is saved. The 1000-trial file is not loaded for replay.'
    '7B-768','Case 7B | Trial 768 typical success', ...
    fullfile('Results','Case07B_Stress','Representatives','CAT_7B_Trial0768.mat'), ...
    'R','P','',false,'CAT_Simulate', ...
    'Stored seed-268 trial 768. Safe touchdown and reserve met.'
    '7B-312','Case 7B | Trial 312 unsafe touchdown', ...
    fullfile('Results','Case07B_Stress','Representatives','CAT_7B_Trial0312.mat'), ...
    'R','P','',false,'CAT_Simulate', ...
    'Stored trial 312. Fastest unsafe touchdown, 38.756 m/s.'
    '7B-840','Case 7B | Trial 840 propellant depletion', ...
    fullfile('Results','Case07B_Stress','Representatives','CAT_7B_Trial0840.mat'), ...
    'R','P','',false,'CAT_Simulate', ...
    'Stored trial 840. Depleted coast, impact 37.849 m/s.'
    '7B-134','Case 7B | Trial 134 reserve shortfall', ...
    fullfile('Results','Case07B_Stress','Representatives','CAT_7B_Trial0134.mat'), ...
    'R','P','',false,'CAT_Simulate', ...
    'Stored trial 134. Touchdown 0.500 m/s with 359.682 kg left.'
    '7B-260','Case 7B | Trial 260 depleted before failure', ...
    fullfile('Results','Case07B_Stress','Representatives','CAT_7B_Trial0260.mat'), ...
    'R','P','',false,'CAT_Simulate', ...
    'Stored trial 260. Propellant was gone before the trigger altitude.'
    'S8-REF','Case 8 | (20, 10) m lateral reference', ...
    fullfile('Results','Rigid_Supplement','CAT_S8-REF.mat'), ...
    'R','P','',false,'CAT_RigidSimulateV31', ...
    'Stored V3.1 reference. Miss 0.025 m. Peak pitch 16.379 deg.'
    'S8-R100','Case 8 | 100 m lateral divert', ...
    fullfile('Results','Rigid_Supplement','CAT_S8-R100.mat'), ...
    'R','P','',false,'CAT_RigidSimulateV31', ...
    'Stored 100 m offset. Vertical speed 0.501 m/s. Peak pitch 29.628 deg.'
    'S9-L00','Case 9 | Matched offset, no thrust loss', ...
    fullfile('Results','Rigid_Supplement','CAT_S9-L00.mat'), ...
    'R','P','',false,'CAT_RigidSimulateV31', ...
    'Stored matched (20, 10) m run at 0% loss.'
    'S9-L30','Case 9 | Matched offset, 30% thrust loss', ...
    fullfile('Results','Rigid_Supplement','CAT_S9-L30.mat'), ...
    'R','P','',false,'CAT_RigidSimulateV31', ...
    'Stored 30% loss. Vertical impact 13.827 m/s.'
    };

rows = repmat(blankRow(),size(spec,1),1);
for k = 1:size(spec,1)
    rows(k) = makeRow(spec{k,:});
end

% Experimental Case 11 / 12 / 13 — only when verified trajectories exist.
rows = appendExperimentalCase11(rows);
rows = appendExperimentalCase12(rows);
rows = appendExperimentalCase13(rows);
rows = appendExperimentalCase14(rows);
rows = appendExperimentalCase15(rows);
rows = appendExperimentalCase16(rows);
rows = appendV34Paired(rows);
rows = appendV34Depletion(rows);

end

function rows = appendExperimentalCase11(rows)

root = fileparts(which('CAT_Parameters'));
file = fullfile(root,'Results','V33_Experimental','Case11', ...
    'CAT_Case11_Approach.mat');
if ~isfile(file)
    return
end
% Light verification: require time history + touchdown metrics.
try
    S = load(file,'R','P');
    ok = isfield(S,'R') && isfield(S,'P') && isfield(S.R,'time') && ...
        numel(S.R.time) > 10 && isfield(S.R,'metrics');
catch
    ok = false;
end
if ~ok
    return
end
rows(end+1) = makeRow( ...
    'Case11','Case 11 | Inclined powered approach (experimental)', ...
    fullfile('Results','V33_Experimental','Case11','CAT_Case11_Approach.mat'), ...
    'R','P','',false,'CAT_Case11_Approach', ...
    'Verified experimental inclined planar approach. Not orbit-to-surface.'); %#ok<AGROW>

end

function rows = appendExperimentalCase12(rows)

root = fileparts(which('CAT_Parameters'));
dirs = { ...
    fullfile(root,'Results','V33_Experimental','Case12','Representatives'), ...
    fullfile(root,'Results','V33_Experimental','Case12','PresentationMC','Representatives'), ...
    fullfile(root,'Results','V33_Experimental','Case12','PresentationMC','ThrustLoss','Representatives'), ...
    fullfile(root,'Results','V33_Experimental','Case12','MultiAxis')};
relRoots = { ...
    fullfile('Results','V33_Experimental','Case12','Representatives'), ...
    fullfile('Results','V33_Experimental','Case12','PresentationMC','Representatives'), ...
    fullfile('Results','V33_Experimental','Case12','PresentationMC','ThrustLoss','Representatives'), ...
    fullfile('Results','V33_Experimental','Case12','MultiAxis')};
for di = 1:numel(dirs)
    c12Dir = dirs{di};
    if ~isfolder(c12Dir), continue; end
    d = dir(fullfile(c12Dir,'CAT_C12_*.mat'));
    for k = 1:numel(d)
        file = fullfile(d(k).folder,d(k).name);
        try
            S = load(file,'R','P','meta');
            ok = isfield(S,'R') && isfield(S,'P') && isfield(S.R,'time') && ...
                numel(S.R.time) > 10;
        catch
            ok = false;
        end
        if ~ok, continue; end
        id = erase(erase(d(k).name,'CAT_'),'.mat');
        id = regexprep(id,'_','-');
        lab = id;
        solver = 'CAT_Case12_Pilot';
        note = 'Seeded 3-D Monte Carlo pilot representative.';
        if contains(id,'PRES')
            solver = 'CAT_Case12_PresentationMC';
            note = 'Presentation MC representative (seed 12500 batch).';
        elseif contains(id,'STRESS')
            solver = 'CAT_Case12_PresentationStress';
            note = 'Matched thrust-loss presentation MC representative.';
        elseif contains(id,'MULTIAXIS')
            solver = 'CAT_Case12_MultiAxisRecovery';
            note = 'Multi-axis recovery (pitch/roll + axial rate); not tumble.';
        end
        if isfield(S,'meta') && isfield(S.meta,'label')
            lab = char(string(S.meta.label));
        end
        rows(end+1) = makeRow( ...
            id,['Case 12 | ' lab], ...
            fullfile(relRoots{di},d(k).name), ...
            'R','P','',false,solver,note); %#ok<AGROW>
    end
end

end

function rows = appendExperimentalCase13(rows)

root = fileparts(which('CAT_Parameters'));
c13 = { ...
    'C13-REC','CASE 13 | SEVERE FAILURES | Recovery baseline', ...
    fullfile('Results','V33_Experimental','Case13','CAT_C13-REC.mat'), ...
    'R','P','',false,'CAT_Case13_Pair', ...
    'Experimental matched recovery baseline (10 deg pitch, 20/10 m offset).'
    'C13-JAM','CASE 13 | SEVERE FAILURES | Gimbal jam during recovery', ...
    fullfile('Results','V33_Experimental','Case13','CAT_C13-JAM.mat'), ...
    'R','P','',false,'CAT_Case13_Pair', ...
    'Experimental gimbal jam during recovery; actual nozzle held at fault-time angle.'
    'C13-JAM-S9','CASE 13 | SEVERE FAILURES | Gimbal jam (S9-matched)', ...
    fullfile('Results','V33_Experimental','Case13','CAT_C13-JAM-S9.mat'), ...
    'R','P','',false,'CAT_Case13_MatchedS9Jam', ...
    'Presentation jam matched to S9-L00 IC/pad/health; nozzle held at 400 m event.'
    };
for k = 1:size(c13,1)
    file = fullfile(root,c13{k,3});
    if isfile(file)
        rows(end+1) = makeRow(c13{k,:}); %#ok<AGROW>
    end
end

end

function rows = appendExperimentalCase14(rows)

root = fileparts(which('CAT_Parameters'));
c14 = { ...
    'C14-TRACK','Case 14 | Continue to original pad after cross-track step', ...
    fullfile('Results','V33_Experimental','Case14','CAT_C14-TRACK.mat'), ...
    'R','P','',false,'CAT_Case14_PointOfNoReturn', ...
    'Point of No Return: +2 m/s cross-track at 400 m; pad-tracking guidance.'
    'C14-EARLY','Case 14 | Early braking-first after disturbance', ...
    fullfile('Results','V33_Experimental','Case14','CAT_C14-EARLY.mat'), ...
    'R','P','',false,'CAT_Case14_PointOfNoReturn', ...
    'Point of No Return: braking-first immediately at disturbance.'
    'C14-LATE','Case 14 | Late braking-first switch', ...
    fullfile('Results','V33_Experimental','Case14','CAT_C14-LATE.mat'), ...
    'R','P','',false,'CAT_Case14_PointOfNoReturn', ...
    'Point of No Return: pad-track until switch altitude, then braking-first.'
    };
for k = 1:size(c14,1)
    file = fullfile(root,c14{k,3});
    if isfile(file)
        rows(end+1) = makeRow(c14{k,:}); %#ok<AGROW>
    end
end

end

function rows = appendV34Paired(rows)

rows = appendV34Folder(rows, fullfile('V34_PairedMC', 'Representatives'), 'V34MC-');
rows = appendV34Folder(rows, fullfile('V34_BrakingPilot', 'Representatives'), 'V34BR-');

end

function rows = appendV34Depletion(rows)

rows = appendV34Folder(rows, 'Depletion', 'V34DEP-');

end

function rows = appendExperimentalCase15(rows)

rows = appendV34Folder(rows, 'Case15', 'C15-');

end

function rows = appendExperimentalCase16(rows)

rows = appendV34Folder(rows, 'Case16', 'C16-');

end

function rows = appendV34Folder(rows, folderName, idPrefix)

root = fileparts(which('CAT_Parameters'));
folder = fullfile(root, 'Results', 'V34_Cases', folderName);
if contains(folderName, 'V34_')
    folder = fullfile(root, 'Results', folderName);
end
if ~isfolder(folder)
    return
end
d = dir(fullfile(folder, 'CAT_*.mat'));
[~, order] = sort({d.name});
d = d(order);
for k = 1:numel(d)
    file = fullfile(d(k).folder, d(k).name);
    try
        S = load(file, 'R', 'P', 'meta');
        ok = isfield(S, 'R') && isfield(S, 'P') && isfield(S, 'meta') && ...
            isfield(S.R, 'time') && numel(S.R.time) > 10 && ...
            isfield(S.meta, 'verified') && logical(S.meta.verified);
    catch
        ok = false;
    end
    if ~ok
        continue
    end
    id = char(string(S.meta.id));
    if ~startsWith(id, idPrefix)
        continue
    end
    rel = strrep(fullfile(folder, d(k).name), [root filesep], '');
    rows(end+1) = makeRow(id, char(string(S.meta.label)), rel, ...
        'R', 'P', '', false, 'CAT_V34_Cases', char(string(S.meta.note))); %#ok<AGROW>
    rows(end).meta.model = 'rigid';
    rows(end).meta.missLimit_m = 15;
    rows(end).meta.attitudeLimit_deg = 8;
    rows(end).meta.attitudeUsesPeak = true;
end

end

function row = makeRow(id,label,file,resultVar,paramVar,subId,preload,solver,note)

row = blankRow();
row.id = id;
row.label = label;
row.file = file;
row.fileTag = regexprep(id,'[^A-Za-z0-9_]','');
row.resultVar = resultVar;
row.paramVar = paramVar;
row.subId = subId;
row.preload = preload;
row.solver = solver;
row.note = note;
row.meta = metaFor(id,label,solver);
row.trajectory = 'stored';
if startsWith(note,'MISSING')
    row.trajectory = 'missing';
    row.preload = false;
end

end

function meta = metaFor(id,label,solver)

meta.id = id;
meta.label = label;
meta.solver = solver;
meta.model = 'oned';
meta.locked = false;
meta.gimbalLimitDeg = nan;
meta.missLimit_m = nan;
meta.attitudeLimit_deg = nan;
meta.attitudeUsesPeak = false;
meta.caseFamily = '';
meta.trial = '';
meta.failureDescription = 'none';
meta.displayHeader = label;
meta.header = label;

parts = split(string(label),'|');
family = char(strtrim(parts(1)));
meta.caseFamily = family;
if numel(parts) > 1
    meta.failureDescription = char(strtrim(parts(2)));
end

if startsWith(id,'Case0') && ~startsWith(id,'Case04')
    meta.model = 'oned';
end
if startsWith(id,'7B-') || strcmp(id,'Case07A')
    meta.model = 'oned';
    if startsWith(id,'7B-')
        meta.caseFamily = 'CASE 7B';
        meta.trial = erase(id,'7B-');
        meta.displayHeader = sprintf('CASE 7B | TRIAL %s',meta.trial);
        meta.header = sprintf('%s — %s',meta.displayHeader, ...
            upper(meta.failureDescription));
        meta.label = meta.header;
    elseif strcmp(id,'Case07A')
        meta.caseFamily = 'CASE 7A';
        meta.displayHeader = 'CASE 7A | MONTE CARLO';
        meta.header = meta.displayHeader;
    end
end
if startsWith(id,'S4-') || startsWith(id,'S5-') || startsWith(id,'S6-') || ...
        strcmp(id,'Case05') || strcmp(id,'Case06')
    meta.model = 'planar';
    meta.missLimit_m = 10;
    meta.attitudeLimit_deg = 5;
    meta.attitudeUsesPeak = false;
    meta.gimbalLimitDeg = 8;
    if startsWith(id,'S4-')
        meta.caseFamily = 'CASE 4';
        meta.displayHeader = sprintf('CASE 4 | %s',upper(meta.failureDescription));
        meta.header = meta.displayHeader;
        meta.label = [label ' | PLANAR'];
    elseif startsWith(id,'S5-') || strcmp(id,'Case05')
        meta.caseFamily = 'CASE 5';
        meta.displayHeader = sprintf('CASE 5 | %s',upper(meta.failureDescription));
        meta.header = meta.displayHeader;
        meta.label = meta.header;
    elseif startsWith(id,'S6-') || strcmp(id,'Case06')
        meta.caseFamily = 'CASE 6';
        meta.displayHeader = sprintf('CASE 6 | %s',upper(meta.failureDescription));
        meta.header = meta.displayHeader;
        meta.label = meta.header;
        if contains(id,'-G3')
            meta.gimbalLimitDeg = 3;
        end
        if contains(id,'-G0')
            meta.locked = true;
            meta.gimbalLimitDeg = 0;
        end
    end
end
if strcmp(id,'S4-R3')
    meta.gimbalLimitDeg = 3;
end
if strcmp(id,'S4-L0')
    meta.locked = true;
    meta.gimbalLimitDeg = 0;
end
if startsWith(id,'S8-') || startsWith(id,'S9-')
    meta.model = 'rigid';
    meta.missLimit_m = 15;
    meta.attitudeLimit_deg = 8;
    meta.attitudeUsesPeak = true;
    meta.gimbalLimitDeg = 8;
    if startsWith(id,'S8-')
        meta.caseFamily = 'CASE 8';
        meta.displayHeader = sprintf('CASE 8 | %s',upper(meta.failureDescription));
        meta.header = [meta.displayHeader ' | 3D LATERAL DESCENT'];
        meta.label = meta.header;
    else
        meta.caseFamily = 'CASE 9';
        meta.displayHeader = sprintf('CASE 9 | %s',upper(meta.failureDescription));
        meta.header = [meta.displayHeader ' | 3D LATERAL DESCENT'];
        meta.label = meta.header;
    end
end
if startsWith(id,'C13-')
    meta.model = 'rigid';
    meta.missLimit_m = 15;
    meta.attitudeLimit_deg = 8;
    meta.attitudeUsesPeak = true;
    meta.gimbalLimitDeg = 8;
    meta.caseFamily = 'CASE 13';
    parts = split(string(label),'|');
    if numel(parts) >= 3
        meta.failureDescription = char(strtrim(parts(3)));
        meta.displayHeader = sprintf('CASE 13 | SEVERE FAILURES | %s', ...
            upper(meta.failureDescription));
    else
        meta.displayHeader = char(strtrim(string(label)));
    end
    meta.header = [meta.displayHeader ' | 3D LATERAL DESCENT'];
    meta.label = meta.header;
end
if startsWith(id,'C14-')
    meta.model = 'rigid';
    meta.missLimit_m = 15;
    meta.attitudeLimit_deg = 8;
    meta.attitudeUsesPeak = true;
    meta.gimbalLimitDeg = 8;
    meta.caseFamily = 'CASE 14';
    parts = split(string(label),'|');
    if numel(parts) >= 2
        meta.failureDescription = char(strtrim(parts(end)));
    end
    meta.displayHeader = sprintf('CASE 14 | POINT OF NO RETURN | %s', ...
        upper(meta.failureDescription));
    meta.header = meta.displayHeader;
    meta.label = meta.header;
end
if strcmp(id,'Case11')
    meta.model = 'planar';
    meta.missLimit_m = 10;
    meta.attitudeLimit_deg = 5;
    meta.attitudeUsesPeak = false;
    meta.gimbalLimitDeg = 8;
    meta.caseFamily = 'CASE 11';
    meta.displayHeader = 'CASE 11 | INCLINED POWERED APPROACH';
    meta.header = [meta.displayHeader ' | EXPERIMENTAL'];
    meta.label = meta.header;
    meta.failureDescription = 'inclined approach';
end
if startsWith(id,'C12-') || strcmp(id,'Case12')
    meta.model = 'rigid';
    meta.missLimit_m = 15;
    meta.attitudeLimit_deg = 8;
    meta.attitudeUsesPeak = true;
    meta.gimbalLimitDeg = 8;
    meta.caseFamily = 'CASE 12';
    meta.displayHeader = sprintf('CASE 12 | %s',upper(meta.failureDescription));
    meta.header = [meta.displayHeader ' | 3D MONTE CARLO'];
    meta.label = meta.header;
end
if startsWith(id,'Case01')
    meta.caseFamily = 'CASE 1';
    meta.displayHeader = 'CASE 1 | NOMINAL DESCENT';
    meta.header = meta.displayHeader;
end
if startsWith(id,'Case02')
    tag = erase(id,'Case0');
    meta.caseFamily = ['CASE ' tag];
    meta.displayHeader = sprintf('%s | %s',meta.caseFamily, ...
        upper(meta.failureDescription));
    meta.header = meta.displayHeader;
end
if startsWith(id,'Case03')
    meta.caseFamily = 'CASE 3';
    meta.displayHeader = sprintf('CASE 3 | %s',upper(meta.failureDescription));
    meta.header = meta.displayHeader;
end

end

function meta = inferMeta(R)

meta = metaFor('ACTIVE','Active','stored-result');
if isempty(fieldnames(R))
    return
end
if isfield(R,'phi')
    meta.model = 'rigid';
    meta.missLimit_m = 15;
    meta.attitudeLimit_deg = 8;
    meta.attitudeUsesPeak = true;
    meta.gimbalLimitDeg = 8;
elseif isfield(R,'theta') || isfield(R,'gimbal')
    meta.model = 'planar';
    meta.missLimit_m = 10;
    meta.attitudeLimit_deg = 5;
    meta.attitudeUsesPeak = false;
    meta.gimbalLimitDeg = 8;
else
    meta.model = 'oned';
    meta.missLimit_m = nan;
    meta.attitudeLimit_deg = nan;
    meta.gimbalLimitDeg = nan;
end

end

function row = blankRow()

row.id = '';
row.label = '';
row.file = '';
row.fileTag = '';
row.resultVar = 'R';
row.paramVar = 'P';
row.subId = '';
row.preload = false;
row.solver = '';
row.note = '';
row.trajectory = 'missing';
row.meta = struct();

end

function item = blankEntry()

item.id = '';
item.label = '';
item.fileTag = '';
item.file = '';
item.R = [];
item.P = [];
item.loaded = false;
item.playable = true;
item.kind = 'stored';
item.note = '';
item.meta = struct();

end

function n = caseNumberOf(family)

tok = regexp(char(string(family)),'CASE\s*(\d+)','tokens','once');
if isempty(tok)
    n = nan;
else
    n = str2double(tok{1});
end

end
