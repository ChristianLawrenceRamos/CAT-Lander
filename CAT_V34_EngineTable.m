function out = CAT_V34_EngineTable(action, varargin)
% CAT_V34_ENGINETABLE
% Frozen V3.4 engine. Vacuum thrust and mass flow use direct CEA Ivac
% and c* at one geometry. The geometry scale is fixed by 44,500 N at
% O/F 5.5. The Me*ae workbook chain is not used.
%
% evaluate(of) uses the built-in table. evaluate(of, table) uses an
% imported table. Ratios outside the selected knots error. There is
% no clamp, snap, or extrapolation.

if nargin < 1 || isempty(action)
    action = 'table';
end

switch action
    case 'table'
        out = frozenTable();
    case 'evaluate'
        if numel(varargin) >= 2 && ~isempty(varargin{2})
            out = evaluate(varargin{1}, varargin{2});
        else
            out = evaluate(varargin{1});
        end
    case 'inventory'
        if isempty(varargin)
            out = inventory();
        else
            out = inventory(varargin{1});
        end
    case 'deplete'
        out = deplete(varargin{1});
    case 'import'
        out = importTable(varargin{1});
    case 'template'
        out = writeTemplate(varargin{1});
    otherwise
        error('Unknown engine-table action: %s', action);
end

end

function T = frozenTable()

T.source = 'CEARUN v2, 30 Nov 2026, direct Ivac and c*';
T.convention = 'mdot = Pc*At/cstar; Fvac = mdot*Ivac';
T.Pc_Pa = 2e6;
T.At_study_m2 = 0.01;
T.eps = 40;
T.pa_Pa = 0;
T.anchorOF = 5.5;
T.anchorThrust_N = 44500;
T.inventoryOF = 5.5;
T.OF = [4.5 5.0 5.5 6.0 6.5];
T.cstar_mps = [2387.3 2355.4 2318.8 2279.1 2237.9];
T.Ivac_mps = [4457.1 4453.6 4438.5 4413.1 4377.9];
T.IspVelocity_mps = [4288.1 4272.1 4244.7 4207.1 4159.7];
T.interpolation = 'linear in O/F between the five knots; no use outside [4.5, 6.5]';

i55 = find(T.OF == T.anchorOF, 1, 'first');
mdotStudy = T.Pc_Pa * T.At_study_m2 / T.cstar_mps(i55);
Fstudy = mdotStudy * T.Ivac_mps(i55);
T.mdotStudy55_kgps = mdotStudy;
T.Fstudy55_N = Fstudy;
T.scale = T.anchorThrust_N / Fstudy;
T.At_m2 = T.At_study_m2 * T.scale;
T.Ae_m2 = T.At_m2 * T.eps;

T.mdotFull_kgps = T.Pc_Pa * T.At_m2 ./ T.cstar_mps;
T.Ffull_N = T.mdotFull_kgps .* T.Ivac_mps;
T.chainScale_audit = 1.162423259670246;

if abs(T.Ffull_N(i55) - T.anchorThrust_N) > 1e-9
    error('O/F 5.5 vacuum thrust is not the 44500 N anchor.');
end

end

function E = evaluate(of, T)

builtin = false;
if nargin < 2 || isempty(T)
    T = frozenTable();
    builtin = true;
else
    T = normalizeImported(T);
end
of = double(of);
if ~isscalar(of) || ~isfinite(of) || of <= 0
    error(['O/F must be one finite positive number. ' ...
        'This lookup does not clamp, snap, or extrapolate.']);
end
lo = T.OF(1);
hi = T.OF(end);
if of < lo - 1e-12 || of > hi + 1e-12
    if builtin
        src = 'built-in CEA table';
    else
        src = char(string(T.source));
    end
    error(['O/F %g is outside the %s coverage [%g, %g]. ' ...
        'Import a performance table that includes this ratio, or choose a value inside the covered range. ' ...
        'This lookup does not clamp, snap, or extrapolate.'], of, src, lo, hi);
end

E.OF = of;
E.cstar_mps = interp1(T.OF, T.cstar_mps, of, 'linear');
E.Ivac_mps = interp1(T.OF, T.Ivac_mps, of, 'linear');
if isfield(T, 'IspVelocity_mps') && numel(T.IspVelocity_mps) == numel(T.OF)
    E.IspVelocity_mps = interp1(T.OF, T.IspVelocity_mps, of, 'linear');
else
    E.IspVelocity_mps = E.Ivac_mps;
end
if ~isfinite(E.cstar_mps) || ~isfinite(E.Ivac_mps) || E.cstar_mps <= 0 || E.Ivac_mps <= 0
    error(['O/F %g is not covered by linear interpolation on the selected table. ' ...
        'Add a knot on both sides of this ratio. Values are not extrapolated.'], of);
end
E.mdotFull_kgps = T.Pc_Pa * T.At_m2 / E.cstar_mps;
E.Ffull_N = E.mdotFull_kgps * E.Ivac_mps;
E.atKnot = any(abs(T.OF - of) <= 1e-12);
E.scale = T.scale;
E.At_m2 = T.At_m2;
E.Ae_m2 = T.Ae_m2;
E.source = T.source;
E.covered = [lo hi];

end

function Inv = inventory(propellant_kg)

if nargin < 1 || isempty(propellant_kg)
    propellant_kg = 2400;
end
propellant_kg = double(propellant_kg);
of = 5.5;
lh2 = propellant_kg / (1 + of);
lox = propellant_kg - lh2;
Inv.propellant_kg = propellant_kg;
Inv.OF = of;
Inv.LH2_kg = lh2;
Inv.LOX_kg = lox;
Inv.definition = 'Initial tanks split at O/F 5.5. LOX = Mp - LH2, LH2 = Mp/(1+5.5).';

end

function D = deplete(spec)

% spec.OF, spec.LOX_kg, spec.LH2_kg
E = evaluate(spec.OF);
of = E.OF;
mdot = E.mdotFull_kgps;
lh2Frac = 1 / (1 + of);
loxFrac = of / (1 + of);
mdotLh2 = mdot * lh2Frac;
mdotLox = mdot - mdotLh2;
tLh2 = spec.LH2_kg / mdotLh2;
tLox = spec.LOX_kg / mdotLox;
tEnd = min(tLh2, tLox);
usedLh2 = mdotLh2 * tEnd;
usedLox = mdotLox * tEnd;
D.OF = of;
D.mdotFull_kgps = mdot;
D.Ffull_N = E.Ffull_N;
D.Ivac_mps = E.Ivac_mps;
D.cstar_mps = E.cstar_mps;
D.tLH2_s = tLh2;
D.tLOX_s = tLox;
D.tEnd_s = tEnd;
D.used_kg = usedLox + usedLh2;
D.usedLOX_kg = usedLox;
D.usedLH2_kg = usedLh2;
D.residualLOX_kg = spec.LOX_kg - usedLox;
D.residualLH2_kg = spec.LH2_kg - usedLh2;
D.stranded_kg = D.residualLOX_kg + D.residualLH2_kg;
if abs(tLox - tLh2) <= 1e-9 * max(tEnd, 1)
    D.limiter = 'both';
elseif tLox < tLh2
    D.limiter = 'LOX';
else
    D.limiter = 'LH2';
end

end

function path = writeTemplate(path)

T = frozenTable();
fid = fopen(path, 'w');
if fid < 0
    error('Could not write the engine-table template: %s', path);
end
cleaner = onCleanup(@() fclose(fid));
fprintf(fid, '# CAT engine performance table\n');
fprintf(fid, '# convention=%s\n', T.convention);
fprintf(fid, '# units=OF dimensionless mass ratio, cstar_mps m/s, Ivac_mps m/s, Pc_Pa Pa, At_m2 m^2, eps dimensionless\n');
fprintf(fid, '# Pc_Pa=%.16g\n', T.Pc_Pa);
fprintf(fid, '# At_m2=%.16g\n', T.At_m2);
fprintf(fid, '# eps=%.16g\n', T.eps);
fprintf(fid, '# source=%s\n', T.source);
fprintf(fid, 'OF,cstar_mps,Ivac_mps\n');
for k = 1:numel(T.OF)
    fprintf(fid, '%.16g,%.16g,%.16g\n', T.OF(k), T.cstar_mps(k), T.Ivac_mps(k));
end
clear cleaner;

end

function T = importTable(src)

if isstruct(src)
    T = normalizeImported(src);
    return
end
path = char(string(src));
if ~isfile(path)
    error('Engine table file was not found: %s', path);
end
[~, ~, ext] = fileparts(path);
if strcmpi(ext, '.mat')
    S = load(path);
    if ~isfield(S, 'EngineTable') || ~isstruct(S.EngineTable)
        error('MAT engine tables must contain a struct named EngineTable.');
    end
    T = S.EngineTable;
    if ~isfield(T, 'file')
        T.file = path;
    end
    T = normalizeImported(T);
    return
end
T = readPerformanceCsv(path);

end

function T = readPerformanceCsv(path)

raw = splitlines(string(fileread(path)));
keys = struct();
rows = zeros(0, 3);
sawHeader = false;
for i = 1:numel(raw)
    line = strtrim(raw(i));
    if strlength(line) == 0
        continue
    end
    if startsWith(line, '#')
        body = strtrim(extractAfter(line, 1));
        eq = strfind(body, '=');
        if ~isempty(eq)
            keys.(matlab.lang.makeValidName(char(strtrim(extractBefore(body, eq(1)))))) = ...
                strtrim(extractAfter(body, eq(1)));
        end
        continue
    end
    if ~sawHeader
        head = lower(replace(line, ' ', ''));
        if head ~= "of,cstar_mps,ivac_mps"
            error(['CSV engine tables need the header OF,cstar_mps,Ivac_mps ' ...
                'and comment lines for convention, units, Pc_Pa, and throat area.']);
        end
        sawHeader = true;
        continue
    end
    parts = split(line, ',');
    if numel(parts) < 3
        error('Row %d does not have OF, cstar_mps, and Ivac_mps.', i);
    end
    nums = str2double(parts(1:3));
    if any(~isfinite(nums))
        error('Row %d has a non-numeric performance value.', i);
    end
    rows(end + 1, :) = nums(:).'; %#ok<AGROW>
end
if ~sawHeader || isempty(rows)
    error('The CSV has a header but no performance rows.');
end
T.OF = rows(:, 1).';
T.cstar_mps = rows(:, 2).';
T.Ivac_mps = rows(:, 3).';
T.file = path;
T.source = 'imported CSV';
if isfield(keys, 'source')
    T.source = char(keys.source);
end
T.convention = requiredKey(keys, 'convention');
T.units = requiredKey(keys, 'units');
T.Pc_Pa = numberKey(keys, 'Pc_Pa');
T.eps = numberKey(keys, 'eps');
if isfield(keys, 'At_m2')
    T.At_m2 = numberKey(keys, 'At_m2');
end
if isfield(keys, 'At_study_m2')
    T.At_study_m2 = numberKey(keys, 'At_study_m2');
end
if isfield(keys, 'scale')
    T.scale = numberKey(keys, 'scale');
end
if isfield(keys, 'anchorOF')
    T.anchorOF = numberKey(keys, 'anchorOF');
end
if isfield(keys, 'anchorThrust_N')
    T.anchorThrust_N = numberKey(keys, 'anchorThrust_N');
end
T = normalizeImported(T);

end

function T = normalizeImported(T)

if ~isfield(T, 'convention') || ~contains(char(string(T.convention)), 'mdot = Pc*At/cstar') || ...
        ~contains(char(string(T.convention)), 'Fvac = mdot*Ivac')
    error(['The engine table must declare convention ' ...
        '"mdot = Pc*At/cstar; Fvac = mdot*Ivac". Other geometry chains are rejected.']);
end
if ~isfield(T, 'units') || strlength(string(T.units)) == 0
    error(['Name the units. Expected OF dimensionless, cstar_mps in m/s, ' ...
        'Ivac_mps in m/s, Pc_Pa in Pa, and At_m2 in m^2.']);
end
need = {'OF', 'cstar_mps', 'Ivac_mps', 'Pc_Pa', 'eps'};
for k = 1:numel(need)
    if ~isfield(T, need{k}) || isempty(T.(need{k}))
        error('Imported engine table is missing %s.', need{k});
    end
end
T.OF = double(T.OF(:).');
T.cstar_mps = double(T.cstar_mps(:).');
T.Ivac_mps = double(T.Ivac_mps(:).');
if numel(T.cstar_mps) ~= numel(T.OF) || numel(T.Ivac_mps) ~= numel(T.OF)
    error('OF, cstar_mps, and Ivac_mps must be the same length.');
end
if numel(T.OF) < 2
    error('An engine table needs at least two O/F knots so intermediate ratios can be interpolated.');
end
if any(~isfinite(T.OF)) || any(T.OF <= 0) || any(~isfinite(T.cstar_mps)) || ...
        any(T.cstar_mps <= 0) || any(~isfinite(T.Ivac_mps)) || any(T.Ivac_mps <= 0)
    error('Every O/F, c*, and Ivac value must be finite and positive.');
end
if any(diff(T.OF) <= 0) || numel(unique(T.OF)) ~= numel(T.OF)
    error('O/F knots must be sorted and unique. They are not snapped to a grid.');
end
T.Pc_Pa = double(T.Pc_Pa);
T.eps = double(T.eps);
if ~isscalar(T.Pc_Pa) || ~isfinite(T.Pc_Pa) || T.Pc_Pa <= 0 || ...
        ~isscalar(T.eps) || ~isfinite(T.eps) || T.eps <= 0
    error('Pc_Pa and eps must be finite and positive. Pc is in Pa and eps is Ae/At.');
end
T = resolveThroat(T);
T.Ae_m2 = T.At_m2 * T.eps;
if ~isfield(T, 'source') || strlength(string(T.source)) == 0
    T.source = 'imported engine table';
end
T.interpolation = 'linear in O/F between declared knots; no use outside the declared ends';
T.imported = true;

end

function T = resolveThroat(T)

hasAt = isfield(T, 'At_m2') && isfinite(double(T.At_m2));
hasStudy = isfield(T, 'At_study_m2') && isfinite(double(T.At_study_m2));
hasScale = isfield(T, 'scale') && isfinite(double(T.scale));
hasAnchor = isfield(T, 'anchorOF') && isfield(T, 'anchorThrust_N') && ...
    isfinite(double(T.anchorOF)) && isfinite(double(T.anchorThrust_N));
if hasAt
    T.At_m2 = double(T.At_m2);
    if T.At_m2 <= 0
        error('At_m2 must be a positive throat area in square meters.');
    end
    T.scale = 1;
    if hasStudy && hasScale
        implied = double(T.At_study_m2) * double(T.scale);
        if abs(implied - T.At_m2) > 1e-9 * max(T.At_m2, 1)
            error(['At_m2 disagrees with At_study_m2 * scale. ' ...
                'Keep one geometry convention.']);
        end
    end
    return
end
if hasStudy && hasScale
    if double(T.At_study_m2) <= 0 || double(T.scale) <= 0
        error('At_study_m2 and scale must be positive when At_m2 is omitted.');
    end
    T.At_m2 = double(T.At_study_m2) * double(T.scale);
    T.scale = double(T.scale);
    return
end
if hasStudy && hasAnchor
    study = double(T.At_study_m2);
    anchorOF = double(T.anchorOF);
    anchorF = double(T.anchorThrust_N);
    if study <= 0 || anchorF <= 0 || anchorOF <= 0
        error('Study throat, anchor O/F, and anchor thrust must be positive.');
    end
    if anchorOF < min(T.OF) - 1e-12 || anchorOF > max(T.OF) + 1e-12
        error('anchorOF %g is outside the imported knots, so the scale cannot be fixed without extrapolation.', anchorOF);
    end
    cstar = interp1(T.OF, T.cstar_mps, anchorOF, 'linear');
    Ivac = interp1(T.OF, T.Ivac_mps, anchorOF, 'linear');
    Fstudy = (T.Pc_Pa * study / cstar) * Ivac;
    T.scale = anchorF / Fstudy;
    T.At_m2 = study * T.scale;
    T.anchorOF = anchorOF;
    T.anchorThrust_N = anchorF;
    return
end
error(['Declare the throat. Use At_m2, or At_study_m2 with scale, ' ...
    'or At_study_m2 with anchorOF and anchorThrust_N. ' ...
    'The mass-flow convention is mdot = Pc*At/cstar.']);

end

function text = requiredKey(keys, name)

if ~isfield(keys, name) || strlength(string(keys.(name))) == 0
    error('CSV comment "# %s=..." is required.', name);
end
text = char(keys.(name));

end

function value = numberKey(keys, name)

if ~isfield(keys, name)
    error('CSV comment "# %s=..." is required and must be numeric.', name);
end
value = str2double(keys.(name));
if ~isfinite(value)
    error('%s must be a finite number. Check the units comment.', name);
end

end
