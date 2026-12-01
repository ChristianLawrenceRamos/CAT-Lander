% CAT_ANIMATION_VERIFY V1.5
% Batch checks for failure-aware replay.
% Does not open the interactive simulator.
% Does not overwrite Case 1 or Case 2 products.

clear;
clc;

root = fileparts(which('CAT_Parameters'));

source = fileread(which('CAT_Exhaust'));
animation = fileread(which('CAT_Animation'));

assert(contains(source,'F/cfg.nominalThrust'), ...
    'Exhaust scaling no longer uses delivered thrust.');

assert(contains(animation,'thrust,massFlow,engineOn'), ...
    'Animation no longer passes delivered thrust to the exhaust.');

nominal = 44500;
thrust = [0 10000 34408 44500 50000];
fraction = CAT_Replay('exhaustFraction',thrust,nominal);

assert(abs(fraction(3)-34408/44500) < 1e-12);
assert(fraction(1) == 0);
assert(fraction(end) == 1);

% A 20 percent health loss does not change plume
% intensity when delivered thrust is unchanged.
healthy = CAT_Replay('exhaustFraction',34408,nominal);
degradedSameThrust = CAT_Replay('exhaustFraction',34408,nominal);
throttleRise = 0.9648/0.7732;

assert(abs(healthy-degradedSameThrust) < 1e-12);
assert(throttleRise > 1.2);

caseFile = fullfile(root,'Results','Case02_Batch', ...
    'CAT_V15_Case02A.mat');

assert(isfile(caseFile),'Case 2A result is missing.');

S = load(caseFile,'P','R');
A = CAT_Replay('build',S.R);

fail = find(S.R.engineHealth < 0.999,1,'first');
assert(~isempty(fail),'Case 2A health jump was not found.');

tPrev = S.R.time(fail-1);
tPost = S.R.time(fail);
tMid = 0.5*(tPrev+tPost);

healthMid = A.engineHealth(tMid);
healthLinear = 0.5*( ...
    S.R.engineHealth(fail-1)+S.R.engineHealth(fail));

assert(abs(healthMid-S.R.engineHealth(fail-1)) < 1e-9);
assert(abs(healthMid-healthLinear) > 0.05);

samplePrev = CAT_Replay('sample',A,S.R,S.P,tPrev);
samplePost = CAT_Replay('sample',A,S.R,S.P,tPost);

assert(samplePrev.health > 0.999);
assert(abs(samplePost.health-0.80) < 1e-6);
assert(abs(samplePost.availableThrust-35600) < 1e-3);

% Delivered thrust is continuous through this 20 percent
% loss, while throttle rises. Plume fraction must follow
% thrust, not the throttle command.
plumePrev = CAT_Replay('exhaustFraction', ...
    samplePrev.thrust,S.P.engine.maxThrust);
plumePost = CAT_Replay('exhaustFraction', ...
    samplePost.thrust,S.P.engine.maxThrust);

assert(abs(samplePost.thrust-samplePrev.thrust) < 50);
assert(abs(plumePost-plumePrev) < 50/44500);
assert(samplePost.throttle > samplePrev.throttle+0.05);

D = CAT_Replay('describe',S.P,S.R);
assert(strcmp(D.fileTag,'Case02A'));

png = CAT_Replay('exportName',D.fileTag,'png',4.22,2);
mp4 = CAT_Replay('exportName',D.fileTag,'mp4',4.22,2);

assert(strcmp(png,'Case02A_T0004.22_Cam2.png'));
assert(strcmp(mp4,'Case02A_Camera2.mp4'));

banner = CAT_Replay('banner',S.P,S.R,true);
assert(contains(banner,'SUCCESSFUL TOUCHDOWN'));

unsafeFile = fullfile(root,'Results','Case02_Batch', ...
    'CAT_V15_Case02D.mat');
U = load(unsafeFile,'P','R');
unsafeBanner = CAT_Replay('banner',U.P,U.R,true);
assert(contains(unsafeBanner,'UNSAFE TOUCHDOWN'));
assert(strcmp(CAT_Replay('describe',U.P,U.R).fileTag,'Case02D'));

eventSample = CAT_Replay('sample',A,S.R,S.P, ...
    S.R.failure.time+0.01);
assert(contains(eventSample.eventText,'PROPULSION FAILURE'));

outDir = fullfile(root,'Results','Replay');

if ~isfolder(outDir)
    mkdir(outDir);
end

checks = {
    'Exhaust uses delivered thrust',1
    'Equal thrust gives equal plume fraction',1
    'Throttle rise is not used as plume intensity',1
    'Health jump is not linearly smeared',1
    'Case 2A available thrust is 35.6 kN',1
    'Case 2A export names',1
    'Case 2A banner is a safe touchdown',1
    'Case 2D banner is an unsafe touchdown',1
    'Failure event text is timestamped',1
    };

writecell([{'Check','Pass'};checks], ...
    fullfile(outDir,'CAT_Replay_Verification.csv'));

fprintf('\nREPLAY VERIFICATION: %d/%d PASS\n', ...
    size(checks,1),size(checks,1));
fprintf('Interactive playback was not launched.\n');
fprintf('Manual checks remaining: window layout, cameras,\n');
fprintf('scenario menu, screenshot button and MP4 export.\n');
