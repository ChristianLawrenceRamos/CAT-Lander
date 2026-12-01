function CAT_CustomForm_EnableProbe()
% Probe 1-D / planar / rigid enable matrix on the live Custom form.

assignin('base','CFV_states',struct());
assignin('base','CFV_btnOK',false);
t = timer('StartDelay',0.8,'ExecutionMode','singleShot','TimerFcn',@probe);
start(t);
CAT_CustomForm();
st = evalin('base','CFV_states');
btnOK = evalin('base','CFV_btnOK');
disp(st);
assert(btnOK,'Action buttons missing');
assert(strcmp(st.oned.alt,'on') && strcmp(st.oned.vel,'on') && ...
    strcmp(st.oned.prop,'on') && strcmp(st.oned.thrust,'on'));
assert(strcmp(st.oned.x,'off') && strcmp(st.oned.y,'off'));
assert(strcmp(st.planar.x,'on') && strcmp(st.planar.y,'off') && strcmp(st.planar.vx,'on'));
assert(strcmp(st.rigid.x,'on') && strcmp(st.rigid.y,'on') && ...
    strcmp(st.rigid.yawRate,'on') && strcmp(st.rigid.jam,'on'));
fprintf('Enable matrix OK for 1-D / planar / rigid.\n');

cfg = CAT_CustomLab('defaults');
cfg.model = 'oned';
cfg.altitude0 = 600;
cfg.velocity0 = -30;
cfg.displayName = 'Disposable replay 600/-30';
cfg.tag = 'formfix_replay';
out = CAT_CustomLab('run',cfg);
A = CAT_Replay('build',out.R);
Q = CAT_Replay('sample',A,out.R,out.P,0);
assert(abs(Q.altitude-600) < 1e-6 && abs(Q.velocity+30) < 1e-6);
fprintf('Replay t=0 OK: h=%.1f vz=%.1f\n',Q.altitude,Q.velocity);
menu = CAT_ScenarioRegistry('menu',out.P,out.R,true);
assert(any(contains(string({menu.label}),'Disposable replay 600/-30')));
fprintf('Dropdown contains disposable run.\n');
CAT_CustomLab('delete',out.file);
fprintf('CAT_CustomForm_EnableProbe passed.\n');

    function probe(~,~)
        f = findall(0,'Type','figure','Name','Case 10 | Custom Mission Lab');
        f = f(1);
        pops = findall(f,'Style','popupmenu');
        modelMenu = [];
        for k = 1:numel(pops)
            s = pops(k).String;
            if iscell(s) && any(strcmp(s,'1-D vertical'))
                modelMenu = pops(k);
            end
        end
        cb = modelMenu.Callback;

        modelMenu.Value = 1; cb(modelMenu,[]); drawnow;
        st.oned = struct( ...
            'alt',editEnable(f,'Initial altitude [m]'), ...
            'vel',editEnable(f,'Initial vertical vel. [m/s]'), ...
            'prop',editEnable(f,'Starting propellant [kg]'), ...
            'thrust',editEnable(f,'Available thrust [N]'), ...
            'x',editEnable(f,'Initial X [m]'), ...
            'y',editEnable(f,'Initial Y [m]'));

        modelMenu.Value = 2; cb(modelMenu,[]); drawnow;
        st.planar = struct( ...
            'x',editEnable(f,'Initial X [m]'), ...
            'y',editEnable(f,'Initial Y [m]'), ...
            'vx',editEnable(f,'Initial vx [m/s]'), ...
            'jam',jamEnable(f));

        modelMenu.Value = 3; cb(modelMenu,[]); drawnow;
        st.rigid = struct( ...
            'x',editEnable(f,'Initial X [m]'), ...
            'y',editEnable(f,'Initial Y [m]'), ...
            'yawRate',editEnable(f,'r0 [deg/s]'), ...
            'jam',jamEnable(f));

        btns = string({findall(f,'Style','pushbutton').String});
        needed = ["Validate","Run & Save","Run & Replay","Manage runs"];
        assignin('base','CFV_btnOK',all(ismember(needed,btns)));
        assignin('base','CFV_states',st);
        uiresume(f);
        if isgraphics(f), close(f); end
    end
end

function en = editEnable(panel,label)
tl = findall(panel,'Style','text','String',label);
assert(~isempty(tl),'missing %s',label);
eds = findall(panel,'Style','edit');
% Pair label to nearest edit below it (same column x, smaller y).
best = inf; en = '';
for i = 1:numel(eds)
    if ~isequal(eds(i).Parent, tl(1).Parent)
        continue
    end
    dx = abs(eds(i).Position(1)-tl(1).Position(1));
    dy = tl(1).Position(2) - eds(i).Position(2);
    if dx < 1e-6 && dy >= -1e-6 && dy < best
        best = dy;
        en = eds(i).Enable;
    end
end
if strlength(string(en)) == 0
    error('No edit paired to label %s',label);
end
end

function jamEn = jamEnable(adv)
c = findall(adv,'Style','checkbox','String','Jam at actual (3-D)');
assert(~isempty(c),'jam checkbox missing');
jamEn = c.Enable;
end
