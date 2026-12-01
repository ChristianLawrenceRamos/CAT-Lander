function CAT_V32_Verify()
% CAT_V32_VERIFY
% Replay, transform, camera, and registry checks.
% Does not integrate a trajectory and does not rebuild terrain.

outDir = fullfile('Results','V32_Audit');
if ~isfolder(outDir)
    mkdir(outDir);
end
rows = {};

rows = check(rows,'Thrust direction is unit length','1', ...
    norm(CAT_Replay('thrustBody',0.2,-0.15)),1,1e-12);
n = CAT_Replay('thrustBody',0.3,0);
rows = check(rows,'Positive pitch gimbal has +x thrust','1', ...
    n(1),sin(0.3),1e-12);
rows = check(rows,'Zero roll keeps thrust in the x-z plane','1', ...
    n(2),0,1e-12);

pivot = [0 0 1.65];
M = CAT_Replay('nozzle',0.1,-0.2,pivot);
nozzleAxis = M(1:3,1:3)*[0;0;-1];
exhaust = -CAT_Replay('thrustBody',-0.2,0.1);
rows = check(rows,'Nozzle axis matches exhaust direction','1', ...
    norm(nozzleAxis-exhaust),0,1e-10);
rows = check(rows,'Zero gimbal nozzle matrix is rigid','1', ...
    norm(CAT_Replay('nozzle',0,0,pivot)-eye(4)),0,1e-12);

pose = CAT_Replay('pose',0,0,0,0,0.2,0);
bodyZ = pose(1:3,1:3)*[0;0;1];
rows = check(rows,'Positive pitch maps body +z toward +x','1', ...
    bodyZ(1),sin(0.2),1e-12);

rows = registryChecks(rows);
rows = replayChecks(rows);
rows = cameraChecks(rows);

T = cell2table(rows,'VariableNames',{ ...
    'Check','Unit','Measured','Reference','Error','Tolerance','Pass'});
writetable(T,fullfile(outDir,'CAT_V32_Verify.csv'));
missing = CAT_ScenarioRegistry('missing');
writetable(missing,fullfile(outDir,'CAT_V32_MissingTrajectories.csv'));
disp(T(~T.Pass,:));
fprintf('V32 VERIFY %d / %d\n',sum(T.Pass),height(T));
if ~all(T.Pass)
    error('V3.2 replay verification failed.');
end

end

function rows = registryChecks(rows)

index = CAT_ScenarioRegistry('index');
ids = string({index.id});
required = ["Case01","Case02A","Case02B","Case02C","Case02D", ...
    "Case02E","Case02F","S4-H","S4-L0","7B-840","S8-REF","S9-L30"];
for k = 1:numel(required)
    hit = index(ids == required(k));
    ok = ~isempty(hit) && strcmp(hit.trajectory,'stored');
    rows = check(rows,required(k)+" is registered",'1',double(ok),1,0);
    if ok
        file = fullfile(fileparts(which('CAT_Parameters')),hit.file);
        rows = check(rows,required(k)+" file exists",'1', ...
            double(isfile(file)),1,0);
    end
end
legacy = CAT_Replay('library');
tags = string({legacy.fileTag});
rows = check(rows,'Legacy library keeps Case 1 and 2A-2F','1', ...
    double(numel(legacy) >= 7 && any(tags == "Case01") && ...
    any(tags == "Case02F")),1,0);
missing = CAT_ScenarioRegistry('missing');
rows = check(rows,'Missing histories are documented','1', ...
    double(any(missing.ID == "Case05") && any(missing.ID == "Case06") && ...
    any(missing.ID == "Case07A") && any(missing.ID == "Case03-247")),1,0);

end

function rows = replayChecks(rows)

one = CAT_ScenarioRegistry('load','Case01');
A = CAT_Replay('build',one.R);
t0 = one.R.time(40);
Q = CAT_Replay('sample',A,one.R,one.P,t0);
rows = check(rows,'Case 1 sample matches stored altitude','m', ...
    Q.altitude,one.R.altitude(40),1e-6);
Q5 = CAT_Replay('sample',A,one.R,one.P,5);
Q15 = CAT_Replay('sample',A,one.R,one.P,15);
Q5b = CAT_Replay('sample',A,one.R,one.P,5);
rows = check(rows,'Seek returns the same thrust','N', ...
    Q5b.thrust,Q5.thrust,0);
rows = check(rows,'Seek does not keep the later sample','N', ...
    abs(Q5.thrust-Q15.thrust) > 0,1,0);

locked = CAT_ScenarioRegistry('load','S4-L0');
rows = check(rows,'Locked nozzle stays at zero','deg', ...
    max(abs(locked.R.gimbal))*180/pi,0,1e-6);
rows = check(rows,'Locked run still records a gimbal request','1', ...
    double(max(abs(locked.R.deltaRaw))*180/pi > 1),1,0);
score = CAT_Replay('assess',locked.R,locked.P,locked.meta);
rows = check(rows,'Locked gimbal constraint is satisfied','text', ...
    double(strcmp(score.gimbal,'satisfied')),1,0);
rows = check(rows,'Locked landing accuracy is violated','text', ...
    double(strcmp(score.accuracy,'violated')),1,0);

held = CAT_ScenarioRegistry('load','S4-R3');
rows = check(rows,'Restricted gimbal peaks at the 3 deg stop','deg', ...
    max(abs(held.R.gimbal))*180/pi,3,0.02);
score = CAT_Replay('assess',held.R,held.P,held.meta);
rows = check(rows,'Restricted stop is satisfied','text', ...
    double(strcmp(score.gimbal,'satisfied')),1,0);

loss = CAT_ScenarioRegistry('load','S9-L30');
k = find(loss.R.engineHealth < 0.75,1,'first');
before = CAT_Replay('sample',CAT_Replay('build',loss.R), ...
    loss.R,loss.P,max(loss.R.time(k)-0.05,loss.R.time(1)));
after = CAT_Replay('sample',CAT_Replay('build',loss.R), ...
    loss.R,loss.P,loss.R.time(k));
rows = check(rows,'Health before the loss sample is nominal','1', ...
    before.health,1,1e-6);
rows = check(rows,'Health at the stored loss sample is 0.70','1', ...
    after.health,0.70,1e-3);

nominal = CAT_Replay('assess',one.R,one.P,one.meta);
rows = check(rows,'One-dimensional attitude criterion is not applicable','text', ...
    double(strcmp(nominal.attitude,'not applicable')),1,0);
rows = check(rows,'Case 1 mission flag is satisfied','text', ...
    double(strcmp(nominal.mission,'satisfied')),1,0);

end

function rows = cameraChecks(rows)

fig = figure('Visible','off','Position',[40 40 800 600]);
ax = axes(fig);
plot3(ax,0,0,0,'.');
hold(ax,'on');
xlim(ax,[-50 50]);
ylim(ax,[-50 50]);
zlim(ax,[-5 5]);
CAT_Camera(ax,400,7,12,-6);
view = CAT_ViewCheck(ax,[12 -6 400; 12 -6 406]);
rows = check(rows,'Close camera keeps the vehicle inside the axes','1', ...
    double(view.allInLimits),1,0);
rows = check(rows,'Close camera puts the vehicle in the frustum','1', ...
    double(view.anyInFrame),1,0);
trail = struct('x',[0;80],'y',[0;40]);
CAT_Camera(ax,40,8,80,40,trail);
mapView = CAT_ViewCheck(ax,[0 0 0; 80 40 40]);
rows = check(rows,'Top-down map contains the pad and the vehicle','1', ...
    double(all(mapView.inFrame)),1,0);
close(fig);

end

function rows = check(rows,name,unit,measured,reference,tolerance)

if isstring(measured) || ischar(measured)
    measured = double(measured);
end
err = abs(measured-reference);
if tolerance == 0 && reference == 1
    err = max(reference-measured,0);
end
rows(end+1,:) = {string(name),string(unit),measured,reference, ...
    err,tolerance,err <= tolerance+1e-15}; %#ok<AGROW>

end
