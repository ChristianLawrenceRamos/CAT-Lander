function CAT_DescentProfile_Probe()
% CAT_DESCENTPROFILE_PROBE
% Headless screenshot of the Descent Profile inset at S8-REF ~21.51 s
% and a vertical Case 1 sample. Does not open CAT_Launch.

outDir = fullfile('Results','V33_Experimental','DescentProfile');
if ~isfolder(outDir), mkdir(outDir); end

root = fileparts(which('CAT_Parameters'));

% --- Lateral: S8-REF @ 21.51 s ---
s8 = fullfile(root,'Results','Rigid_Supplement','CAT_S8-REF.mat');
assert(isfile(s8),'S8-REF archive missing.');
S = load(s8,'R','P');
meta = CAT_ScenarioRegistry('inferMeta',S.R);
meta.model = 'rigid';
pathRef = CAT_MissionPaths('build',S.R,S.P,meta);
fig = figure('Visible','off','Color',[0.025 0.035 0.05], ...
    'Position',[80 80 900 700]);
D = CAT_DescentProfile(fig,pathRef,'side');
set(D.ax,'Position',[0.10 0.12 0.82 0.78]);
D.setFullTrajectory(S.R);
A = CAT_Replay('build',S.R);
tShot = min(21.51,S.R.time(end));
Q = CAT_Replay('sample',A,S.R,S.P,tShot);
D.update(S.R,tShot,Q);
exportgraphics(D.ax,fullfile(outDir,'CAT_DescentProfile_S8REF_21p51.png'), ...
    'Resolution',160);
close(fig);
fprintf('Saved S8-REF profile @ %.2f s\n',tShot);

% --- Vertical: Case 1 mid-flight ---
c1 = fullfile(root,'Results','CAT_V15_Case01_Regression.mat');
assert(isfile(c1),'Case 1 archive missing.');
S1 = load(c1,'R','P');
meta1 = CAT_ScenarioRegistry('inferMeta',S1.R);
pathRef1 = CAT_MissionPaths('build',S1.R,S1.P,meta1);
fig = figure('Visible','off','Color',[0.025 0.035 0.05], ...
    'Position',[80 80 900 700]);
D = CAT_DescentProfile(fig,pathRef1,'side');
set(D.ax,'Position',[0.10 0.12 0.82 0.78]);
D.setFullTrajectory(S1.R);
A = CAT_Replay('build',S1.R);
tMid = S1.R.time(1) + 0.45*(S1.R.time(end)-S1.R.time(1));
Q = CAT_Replay('sample',A,S1.R,S1.P,tMid);
D.update(S1.R,tMid,Q);
exportgraphics(D.ax,fullfile(outDir,'CAT_DescentProfile_Case01.png'), ...
    'Resolution',160);
close(fig);
fprintf('Saved Case 1 profile @ %.2f s (kind=%s, label=%s)\n', ...
    tMid,pathRef1.kind,pathRef1.label);

fprintf('Descent Profile probe complete.\n');

end
