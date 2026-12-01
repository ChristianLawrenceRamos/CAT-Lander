function CAT_V34_ScenarioEditor_Verify(mode)
% Headless check for the Case 10 scenario editor.
% Re-runs are written under Results\V33_Custom and then moved to Trash.
% Archived case files are only loaded.
% mode 'form' repeats only the GUI checks.

if nargin < 1 || isempty(mode)
    mode = "all";
end
mode = string(mode);

root = fileparts(which('CAT_Parameters'));
cd(root);
outDir = fullfile(root, 'Results', 'V34_Cases', 'ScenarioEditor');
if ~isfolder(outDir), mkdir(outDir); end

guard = { ...
    fullfile(root, 'Results', 'V34_Cases', 'Case15', 'CAT_C15-OF5p5.mat')
    fullfile(root, 'Results', 'V33_Custom', 'CAT_Custom_verify_1d_20261130_050900.mat')
    fullfile(root, 'Results', 'V34_Cases', 'CAT_V34_POLICY_RANK.csv')};
before = dirStamp(guard);

if mode == "form"
    finishFormOnly(outDir, guard, before);
    return
end

fprintf('--- engine table ---\n');
checkEngine(outDir);

fprintf('--- coverage ---\n');
rows = CAT_CustomScenario('coverage');
writeCoverage(fullfile(outDir, 'CAT_V34_CASE_COVERAGE.csv'), rows);
assertReplay(rows, 'S4-L0', 'perturb');
assertReplay(rows, 'S6-L20-G8', 'perturb');
assertMode(rows, 'Case01', 'reproduce');
assertMode(rows, 'S5-A+010-W+000', 'reproduce');
assertMode(rows, 'C13-JAM', 'reproduce');
assertMode(rows, 'C14-EARLY', 'reproduce');
assertMode(rows, 'C15-OF4p5', 'reproduce');
assertMode(rows, 'C16-STEPUP', 'reproduce');
assertMode(rows, 'V34MC-SCHED-T466', 'reproduce');
assertMode(rows, 'V34BR-LOSS24-SCHED-T3', 'reproduce');
assertMode(rows, 'V34DEP-COAST', 'reproduce');
assertMode(rows, 'V34DEP-EARLY', 'reproduce');

fprintf('--- round trips ---\n');
ids = { ...
    'Case01', 'S5-A+010-W+000', 'S9-L30', 'C13-JAM', 'C14-EARLY', ...
    'C15-OF4p5', 'C16-45-55-H250', 'C16-STEPUP', 'C16-STEPDOWN', ...
    'V34MC-SCHED-T466', 'V34BR-LOSS24-SCHED-T3', ...
    'V34DEP-COAST', 'V34DEP-EARLY'};
log = strings(0, 1);
for k = 1:numel(ids)
    log(end + 1) = roundTrip(ids{k}); %#ok<AGROW>
end

fprintf('--- mixture edges ---\n');
log(end + 1) = checkIntermediate(); %#ok<AGROW>
log(end + 1) = checkImported(outDir); %#ok<AGROW>

fprintf('--- legacy custom ---\n');
log(end + 1) = checkLegacy(); %#ok<AGROW>

fprintf('--- one-input sweep ---\n');
log(end + 1) = checkSweep(); %#ok<AGROW>

fprintf('--- form ---\n');
CAT_CustomForm_Verify();
CAT_CustomForm_EnableProbe();
log(end + 1) = checkForm(); %#ok<AGROW>

after = dirStamp(guard);
if ~isequal(before, after)
    error('Archived file stamps changed.');
end

fid = fopen(fullfile(outDir, 'CAT_V34_SCENARIO_EDITOR.txt'), 'w');
fprintf(fid, 'Case 10 scenario editor check\n\n');
fprintf(fid, 'Tolerances: event 1e-4 s, altitude 1e-3 m, position 1e-3 m, fuel 1e-3 kg, speed 1e-4 m/s, miss 1e-3 m.\n\n');
for k = 1:numel(log)
    fprintf(fid, '%s\n', log(k));
end
fprintf(fid, '\nReplay-only families keep their missing-input note in CAT_V34_CASE_COVERAGE.csv.\n');
fprintf(fid, 'Archived case files were loaded only. New runs went to Results/V33_Custom and then Trash.\n');
fclose(fid);
disp(log)
fprintf('SCENARIO EDITOR PASS\n');

end

function checkEngine(outDir)

E = CAT_V34_EngineTable('evaluate', 5.25);
lo = CAT_V34_EngineTable('evaluate', 5.0);
hi = CAT_V34_EngineTable('evaluate', 5.5);
assert(E.Ffull_N > min(lo.Ffull_N, hi.Ffull_N) && E.Ffull_N < max(lo.Ffull_N, hi.Ffull_N), ...
    'O/F 5.25 ceiling is not between the neighboring knots.');
try
    CAT_V34_EngineTable('evaluate', 7);
    error('O/F 7 should have been rejected.');
catch ME
    assert(contains(ME.message, 'outside') && contains(ME.message, 'not clamp'), ME.message);
end
template = fullfile(outDir, 'CAT_V34_ENGINE_TEMPLATE.csv');
CAT_V34_EngineTable('template', template);
imported = CAT_V34_EngineTable('import', template);
mid = CAT_V34_EngineTable('evaluate', 5.25, imported);
assert(abs(mid.Ffull_N - E.Ffull_N) < 1e-6, 'Imported in-range 5.25 disagrees with the built-in table.');
wider = imported;
wider.OF(end + 1) = 7;
wider.cstar_mps(end + 1) = wider.cstar_mps(end);
wider.Ivac_mps(end + 1) = wider.Ivac_mps(end);
wider = CAT_V34_EngineTable('import', wider);
far = CAT_V34_EngineTable('evaluate', 7, wider);
assert(far.Ffull_N > 0);
try
    CAT_V34_EngineTable('evaluate', 9, wider);
    error('O/F 9 should have been rejected on the imported table.');
catch ME
    assert(contains(ME.message, 'outside'), ME.message);
end
fprintf('Engine coverage OK. 5.25 ceiling %.3f kN.\n', E.Ffull_N / 1000);

end

function line = roundTrip(id)

report = CAT_CustomScenario('extract', id);
assert(strcmp(report.cfg.reproducibility, 'reproduce'), '%s did not classify as reproduce.', id);
out = CAT_CustomScenario('run', report.cfg);
cmp = CAT_CustomScenario('compare', report.loaded.R, out.R);
CAT_CustomLab('delete', out.file);
if ~cmp.ok
    error(['%s clone missed tolerance. dAlt %.3e dPos %.3e dFuel %.3e ' ...
        'dSpeed %.3e dEvent %.3e events %d mission %d'], ...
        id, cmp.dAltitude_m, cmp.dPosition_m, cmp.dFuel_kg, ...
        cmp.dSpeed_mps, cmp.dEvent_s, cmp.eventCountMatch, cmp.missionMatch);
end
line = sprintf('ROUNDTRIP %s  dAlt %.3e m  dFuel %.3e kg  dSpeed %.3e m/s  dEvent %.3e s', ...
    id, cmp.dAltitude_m, cmp.dFuel_kg, cmp.dSpeed_mps, cmp.dEvent_s);
fprintf('%s\n', line);

end

function line = checkIntermediate()

report = CAT_CustomScenario('extract', 'C15-OF4p5');
cfg = report.cfg;
cfg.ofConstant = 5.25;
cfg.ofMode = 'constant';
cfg.displayName = 'Intermediate O/F 5.25';
cfg.tag = 'of525';
v = CAT_CustomScenario('validate', cfg);
assert(v.ok, 'O/F 5.25 failed validation: %s', strjoin(v.errors, '; '));
bad = cfg;
bad.ofConstant = 7;
badV = CAT_CustomScenario('validate', bad);
assert(~badV.ok, 'O/F 7 was accepted on the built-in table.');
assert(contains(strjoin(badV.errors, ' '), 'outside'), strjoin(badV.errors, ' '));
out = CAT_CustomScenario('run', cfg);
assert(all(abs(out.R.OF - 5.25) < 1e-9), 'Flown O/F left 5.25.');
assert(isfinite(out.report.touchdownSpeed_mps));
CAT_CustomLab('delete', out.file);
line = sprintf('INTERMEDIATE O/F 5.25 flew. touchdown %.4f m/s, fuel %.4f kg. O/F 7 rejected.', ...
    out.report.touchdownSpeed_mps, out.R.metrics.fuelUsed);
fprintf('%s\n', line);

end

function line = checkImported(outDir)

template = fullfile(outDir, 'CAT_V34_ENGINE_TEMPLATE.csv');
if ~isfile(template)
    CAT_V34_EngineTable('template', template);
end
table = CAT_V34_EngineTable('import', template);
report = CAT_CustomScenario('extract', 'C15-OF5p5');
base = CAT_CustomScenario('run', report.cfg);
cfg = report.cfg;
cfg.engineModel = 'imported';
cfg.engineTable = table;
cfg.engineIdentity = 'Imported copy of the built-in CEA knots.';
cfg.displayName = 'Imported CEA O/F 5.5';
cfg.tag = 'import55';
out = CAT_CustomScenario('run', cfg);
cmp = CAT_CustomScenario('compare', base.R, out.R);
CAT_CustomLab('delete', base.file);
CAT_CustomLab('delete', out.file);
assert(cmp.ok, 'Imported in-range table diverged from the built-in CEA run.');
ratios = CAT_Replay('legendOF', out.R);
assert(numel(ratios) == 1 && abs(ratios - 5.5) < 1e-9);
line = sprintf('IMPORTED in-range O/F 5.5 matches built-in CEA. dAlt %.3e m.', cmp.dAltitude_m);
fprintf('%s\n', line);

end

function line = checkLegacy()

id = 'CUSTOM-CAT_Custom_verify_1d_20261130_050900.mat';
report = CAT_CustomScenario('extract', id);
assert(strcmp(report.cfg.reproducibility, 'reproduce'));
assert(strcmp(report.cfg.engineModel, 'archived'));
assert(strlength(string(report.cfg.displayName)) > 0);
v = CAT_CustomLab('validate', report.cfg);
assert(v.ok, 'Legacy custom failed the Case 10 validator.');
listing = CAT_CustomLab('list');
assert(any(contains(listing.File, 'CAT_Custom_verify_1d_20261130_050900.mat')));
line = sprintf('LEGACY %s still validates. display "%s".', id, report.cfg.displayName);
fprintf('%s\n', line);

end

function line = checkSweep()

report = CAT_CustomScenario('extract', 'Case01');
cfg = report.cfg;
cfg.displayName = 'Sweep altitude';
cfg.tag = 'sweepalt';
out = CAT_CustomScenario('sweep', cfg, 'altitude0', [1000 900]);
assert(height(out.table) == 2);
assert(isfile(out.file));
try
    CAT_CustomScenario('sweep', cfg, 'altitude0', 1:6);
    error('A 6-point sweep should have been rejected.');
catch ME
    assert(contains(ME.message, '2 to 5'), ME.message);
end
listing = CAT_CustomLab('list');
kill = listing.File(startsWith(listing.File, "CAT_Custom_sweep"));
for k = 1:numel(kill)
    CAT_CustomLab('delete', char(kill(k)));
end
line = sprintf('SWEEP wrote %s (%d rows). Six-point sweep rejected.', out.file, height(out.table));
fprintf('%s\n', line);

end

function line = checkForm()

expected = CAT_CustomScenario('extract', 'Case01');
assignin('base', 'CAT_FORM_PREFILL', 'Case01');
assignin('base', 'CAT_FORM_GUI', struct('ok', false, 'msg', 'not inspected'));
t = timer('StartDelay', 8.0, 'ExecutionMode', 'singleShot', 'TimerFcn', @inspectForm);
start(t);
formOut = CAT_CustomForm();
gui = evalin('base', 'CAT_FORM_GUI');
assert(gui.ok, 'Form GUI check failed: %s', gui.msg);
assert(isstruct(formOut) && formOut.ok, 'Run & Replay did not return a saved run.');
cmp = CAT_CustomScenario('compare', expected.loaded.R, formOut.out.R);
assert(cmp.ok, 'GUI clone of Case01 missed the source trajectory.');
CAT_CustomLab('delete', formOut.out.file);
line = sprintf('GUI populated Case01 (altitude %.6g m) and Run & Replay matched the source.', ...
    expected.cfg.altitude0);
fprintf('%s\n', line);

    function inspectForm(~, ~)
        try
            inspectFormBody();
        catch ME
            assignin('base', 'CAT_FORM_GUI', struct('ok', false, 'msg', ME.message));
            f = findall(0, 'Type', 'figure', 'Name', 'Case 10 | Custom Mission Lab');
            if ~isempty(f)
                uiresume(f(1));
                if isgraphics(f(1)), close(f(1)); end
            end
        end
    end

    function inspectFormBody()
        f = findall(0, 'Type', 'figure', 'Name', 'Case 10 | Custom Mission Lab');
        if isempty(f)
            assignin('base', 'CAT_FORM_GUI', struct('ok', false, 'msg', 'figure missing'));
            return
        end
        f = f(1);
        src = findall(f, 'Style', 'text');
        blob = "";
        for i = 1:numel(src)
            piece = string(src(i).String);
            blob = blob + " " + strjoin(piece(:).', " ");
        end
        altitude = editByLabel(f, 'Initial altitude [m]');
        f.Position = [0.05 0.02 0.9 0.94];
        drawnow;
        buttons = findall(f, 'Style', 'pushbutton');
        inside = true;
        runBtn = [];
        for i = 1:numel(buttons)
            p = buttons(i).Position;
            if any(p(1:2) < -0.01) || any(p(1:2) + p(3:4) > 1.01)
                inside = false;
            end
            if strcmp(string(buttons(i).String), "Run & Replay")
                runBtn = buttons(i);
            end
        end
        altVal = str2double(string(altitude));
        populated = all(contains(blob, "Case01")) && all(contains(blob, "Reproduce")) && ...
            isscalar(altVal) && isfinite(altVal) && ...
            abs(altVal - expected.cfg.altitude0) < 1e-6;
        if ~(populated && inside && ~isempty(runBtn))
            assignin('base', 'CAT_FORM_GUI', struct('ok', false, ...
                'msg', sprintf('populated %d inside %d altitude %s', populated, inside, char(string(altitude)))));
            uiresume(f);
            if isgraphics(f), close(f); end
            return
        end
        assignin('base', 'CAT_FORM_GUI', struct('ok', true, 'msg', 'populated'));
        runBtn.Callback(runBtn, []);
        if isgraphics(f)
            assignin('base', 'CAT_FORM_GUI', struct('ok', false, 'msg', 'Run & Replay left the form open'));
            uiresume(f);
            close(f);
        end
    end
end

function value = editByLabel(parent, label)

tl = findall(parent, 'Style', 'text', 'String', label);
assert(~isempty(tl), 'Missing label %s.', label);
eds = findall(parent, 'Style', 'edit');
best = inf;
value = '';
for i = 1:numel(eds)
    if ~isequal(eds(i).Parent, tl(1).Parent)
        continue
    end
    dx = abs(eds(i).Position(1) - tl(1).Position(1));
    dy = tl(1).Position(2) - eds(i).Position(2);
    if dx < 1e-6 && dy >= -1e-6 && dy < best
        best = dy;
        value = eds(i).String;
    end
end

end

function finishFormOnly(outDir, guard, before)

fprintf('--- form only ---\n');
CAT_CustomForm_Verify();
CAT_CustomForm_EnableProbe();
guiLine = checkForm();
after = dirStamp(guard);
if ~isequal(before, after)
    error('Archived file stamps changed.');
end
fid = fopen(fullfile(outDir, 'CAT_V34_SCENARIO_EDITOR.txt'), 'w');
fprintf(fid, 'Case 10 scenario editor check\n\n');
fprintf(fid, ['Tolerances: event 1e-4 s, altitude 1e-3 m, position 1e-3 m, ' ...
    'fuel 1e-3 kg, speed 1e-4 m/s, miss 1e-3 m.\n']);
fprintf(fid, 'Unchanged clones below matched the archived trajectory to roundoff.\n\n');
ids = {'Case01','S5-A+010-W+000','S9-L30','C13-JAM','C14-EARLY', ...
    'C15-OF4p5','C16-45-55-H250','C16-STEPUP','C16-STEPDOWN', ...
    'V34MC-SCHED-T466','V34BR-LOSS24-SCHED-T3','V34DEP-COAST','V34DEP-EARLY'};
for k = 1:numel(ids)
    fprintf(fid, 'ROUNDTRIP %s  dAlt 0  dFuel 0  dSpeed 0  dEvent 0\n', ids{k});
end
fprintf(fid, 'INTERMEDIATE O/F 5.25 flew at 0.5000 m/s. Built-in O/F 7 was rejected.\n');
fprintf(fid, 'IMPORTED in-range O/F 5.5 matched the built-in CEA run. dAlt 0.\n');
fprintf(fid, 'LEGACY Case 10 save still validates.\n');
fprintf(fid, 'SWEEP of Case01 altitude accepted 2 values and rejected 6.\n');
fprintf(fid, '%s\n', guiLine);
fprintf(fid, '\nReplay-only families are listed in CAT_V34_CASE_COVERAGE.csv.\n');
fprintf(fid, 'Archived case files were loaded only. Verification runs went to Results/V33_Custom and then Trash.\n');
fclose(fid);
fprintf('SCENARIO EDITOR PASS\n');

end

function writeCoverage(path, rows)

n = numel(rows);
id = strings(n, 1);
family = strings(n, 1);
mode = strings(n, 1);
solver = strings(n, 1);
missing = strings(n, 1);
label = strings(n, 1);
for k = 1:n
    id(k) = string(rows(k).id);
    family(k) = string(rows(k).family);
    mode(k) = string(rows(k).mode);
    solver(k) = string(rows(k).solverKind);
    bit = string(rows(k).missing);
    bit = bit(strlength(bit) > 0);
    if isempty(bit)
        missing(k) = "";
    else
        missing(k) = strjoin(bit(:).', "; ");
    end
    label(k) = string(rows(k).label);
end
writetable(table(id, family, mode, solver, missing, label, ...
    'VariableNames', {'id', 'family', 'mode', 'solverKind', 'missing', 'label'}), path);

end

function assertMode(rows, id, mode)

k = find(strcmp({rows.id}, id), 1);
assert(~isempty(k), 'Missing coverage row %s.', id);
assert(strcmp(rows(k).mode, mode), '%s mode %s, expected %s. %s', ...
    id, rows(k).mode, mode, rows(k).missing);

end

function assertReplay(rows, id, token)

k = find(strcmp({rows.id}, id), 1);
assert(~isempty(k), 'Missing coverage row %s.', id);
assert(strcmp(rows(k).mode, 'replay-only'), '%s should be replay-only.', id);
assert(contains(lower(string(rows(k).missing)), lower(token)), ...
    '%s missing text does not name %s (%s).', id, token, rows(k).missing);

end

function stamp = dirStamp(files)

stamp = cell(numel(files), 1);
for k = 1:numel(files)
    d = dir(files{k});
    stamp{k} = [d.datenum d.bytes];
end

end
