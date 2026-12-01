function CAT_V33_AcademicGate()
% CAT_V33_ACADEMICGATE
% Batch academic-release checks and asset generation.
% Does not open interactive CAT_Animation.

fprintf('\n=== CAT V3.3 ACADEMIC GATE ===\n');
CAT_V33_Verify;
CAT_V33_Requirements;
CAT_V33_Reconcile;
CAT_V33_SlideAssets;

% Custom lab smoke test (Case 10) — isolated output folder
cfg = CAT_CustomLab('defaults');
cfg.tag = 'gate_smoke';
cfg.model = 'oned';
cfg.failureEnabled = true;
cfg.thrustLoss = 0.2;
cfg.triggerAltitude = 400;
out = CAT_CustomLab('run',cfg);
assert(isfield(out.R,'metrics'),'Custom lab produced no metrics');
fprintf('Custom lab smoke saved: %s\n',out.file);

solvers = { ...
    'CAT_Parameters.m','CAT_Engine.m','CAT_Simulate.m', ...
    'CAT_PlanarDynamics.m','CAT_RigidDynamicsV31.m'};
writeHashes(solvers,fullfile('Results','V33_Audit','CAT_V33_CHECKSUMS_GATE.csv'));

fprintf('\nACADEMIC GATE BATCH COMPLETE\n');
fprintf('Review: Results\\V33_Audit and Results\\V33_SlideAssets\n');

end

function writeHashes(files,outCsv)

root = fileparts(mfilename('fullpath'));
rows = {};
for k = 1:numel(files)
    p = fullfile(root,files{k});
    if ~isfile(p)
        rows(end+1,:) = {string(files{k}),"MISSING"}; %#ok<AGROW>
        continue
    end
    md = java.security.MessageDigest.getInstance('SHA-256');
    fid = fopen(p,'rb');
    bytes = fread(fid,inf,'uint8=>uint8');
    fclose(fid);
    md.update(bytes);
    dig = typecast(md.digest,'uint8');
    hex = lower(reshape(dec2hex(dig).',1,[]));
    rows(end+1,:) = {string(files{k}),string(hex)}; %#ok<AGROW>
end
T = cell2table(rows,'VariableNames',{'RelativePath','SHA256'});
writetable(T,outCsv);

end
