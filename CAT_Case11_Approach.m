function CAT_Case11_Approach()
% CAT_CASE11_APPROACH — experimental inclined terminal approach
% Planar model with nonzero initial horizontal velocity.
% NOT an orbit-to-surface simulation.
% Saves only under Results\V33_Experimental.

outDir = fullfile('Results','V33_Experimental','Case11');
if ~isfolder(outDir), mkdir(outDir); end

P = CAT_PlanarConfigure(CAT_Parameters());
P.failure.enabled = false;
% Feasible terminal-approach-like IC (engineering experiment)
P.planar.x0(1) = -400;          % m downrange
P.planar.x0(2) = 40;            % m/s toward target
P.planar.x0(3) = 1000;          % m altitude
P.planar.x0(4) = -50;           % m/s vertical
P.sim.fileTag = 'Case11_Approach';
P.sim.caseLabel = 'CASE 11 | INCLINED POWERED APPROACH (EXPERIMENTAL)';
P.sim.registryId = 'Case11';

fprintf('Integrating Case 11 planar approach experiment...\n');
R = CAT_PlanarRunV31(P,struct('enabled',false));
save(fullfile(outDir,'CAT_Case11_Approach.mat'),'R','P','-v7.3');

fid = fopen(fullfile(outDir,'CAT_Case11_NOTES.md'),'w');
fprintf(fid,'# Case 11 notes\n\n');
fprintf(fid,'Initial x=%.1f m, vx=%.1f m/s, h=%.1f m, vz=%.1f m/s\n', ...
    P.planar.x0(1),P.planar.x0(2),P.planar.x0(3),P.planar.x0(4));
vz = R.metrics.touchdownSpeed;
if isfield(R.metrics,'finalVelocity'), vz = R.metrics.finalVelocity; end
miss = abs(R.metrics.finalDownrange);
fprintf(fid,'Final miss=%.3f m, |vz|=%.3f m/s, missionSuccess=%d\n', ...
    miss,vz,R.metrics.missionSuccess);
fprintf(fid,'Uses existing planar guidance; not a new optimal planner.\n');
fprintf(fid,'Not orbit-to-surface. Separate from academic Cases 1-9.\n');
fclose(fid);

fprintf('Case 11 saved to %s\n',outDir);
disp(R.metrics);

end
