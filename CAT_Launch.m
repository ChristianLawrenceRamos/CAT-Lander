function CAT_Launch(scenarioId,cfg)
% CAT_LAUNCH V3.3
% Open the interactive simulator from stored results.
% Does not integrate. Does not overwrite numerical archives.
%
% Usage:
%   CAT_Launch
%   CAT_Launch('Case01')
%   CAT_Launch('S9-L30')
%   CAT_Launch('Case01',cfg)
%
% Prefer this over CAT_Main for interactive replay.
% CAT_Main remains the Case 1 numerical baseline launcher.

if nargin < 1 || isempty(scenarioId)
    scenarioId = 'Case01';
end
if nargin < 2
    cfg = struct;
end

root = fileparts(mfilename('fullpath'));
addpath(root);

fprintf('\n========================================\n');
fprintf(' CAT-LANDER V3.3 SIMULATOR LAUNCH\n');
fprintf('========================================\n');
fprintf('Scenario: %s\n',scenarioId);

try
    loaded = CAT_ScenarioRegistry('load',scenarioId);
catch ME
    error('CAT_Launch:MissingScenario', ...
        ['Cannot load scenario "%s".\n' ...
        'Original error: %s\n' ...
        'Check Results files and CAT_ScenarioRegistry.'], ...
        scenarioId,ME.message);
end

R = loaded.R;
P = loaded.P;
if ~isfield(cfg,'enableScenarioLibrary')
    cfg.enableScenarioLibrary = true;
end
if ~isfield(cfg,'exportFolder')
    cfg.exportFolder = fullfile(root,'Results','V33_Replay');
end

fprintf('Loaded: %s\n',loaded.file);
if isfield(loaded,'meta') && isfield(loaded.meta,'label')
    fprintf('Identity: %s\n',loaded.meta.label);
end
fprintf('Opening simulator (close the window to return)...\n');
fprintf('Phase 1 controls: RESULT, CUSTOM (Case 10 saves), TVC EVT, Paths.\n');
fprintf('Dismissed terminal popup stays closed until Restart/new run/RESULT.\n\n');

CAT_Animation(R,P,cfg);

end
