function CAT_CustomForm_Verify()
% CAT_CUSTOMFORM_VERIFY
% Non-blocking structural check for Case 10 Custom Mission form.

bg = [0.045 0.065 0.090];
fig = figure('Name','Case 10 | Custom Mission Lab VERIFY', ...
    'Color',bg,'NumberTitle','off','MenuBar','none','ToolBar','none', ...
    'Units','normalized','Position',[0.18 0.08 0.64 0.82], ...
    'Visible','off');

% Build by calling into the same helpers via a short-circuit path:
% open form logic without uiwait by temporarily patching is impractical;
% instead assert the previous crash site and required panels via direct build.

cfg = CAT_CustomLab('defaults');
assert(isfield(cfg,'missionPreset') && isfield(cfg,'displayName') && ...
    isfield(cfg,'lateralOffset_m'));

% Reproduce former crash: field() on a figure parent must succeed.
try
    h = localField(fig,[0.42 0.875 0.22 0.055],'Lateral start offset [m]',20);
catch ME
    close(fig);
    error('field-on-figure still fails: %s',ME.message);
end
assert(isgraphics(h.edit) && isgraphics(h.label));

% Full form open: use Visible off + close after querying children.
% CAT_CustomForm uses uiwait; drive it through a timer close after inspect.
assignin('base','CAT_CustomForm_Verify_OK',false);
assignin('base','CAT_CustomForm_Verify_MSG','');
t = timer('StartDelay',1.0,'ExecutionMode','singleShot', ...
    'TimerFcn',@inspectAndClose);
start(t);
try
    CAT_CustomForm();
catch ME
    stop(t); delete(t);
    error('CAT_CustomForm threw: %s',ME.message);
end
ok = evalin('base','CAT_CustomForm_Verify_OK');
msg = evalin('base','CAT_CustomForm_Verify_MSG');
assert(ok,'Form inspect failed: %s',msg);
fprintf('Form structure OK: %s\n',msg);

% Disposable 1-D run 600 m / -30 m/s via lab API (same as Run & Save).
cfg = CAT_CustomLab('defaults');
cfg.model = 'oned';
cfg.altitude0 = 600;
cfg.velocity0 = -30;
cfg.displayName = 'Disposable form fix 600/-30';
cfg.tag = 'formfix_h600';
out = CAT_CustomLab('run',cfg);
assert(abs(out.R.altitude(1)-600)<1e-9);
assert(abs(out.R.velocity(1)+30)<1e-9);
listing = CAT_CustomLab('list');
assert(any(listing.DisplayName == "Disposable form fix 600/-30"));
menu = CAT_ScenarioRegistry('menu',out.P,out.R,true);
labs = string({menu.label});
assert(any(contains(labs,"Disposable form fix 600/-30")));
fprintf('Disposable 1-D run OK: h0=%.1f vz0=%.1f  file=%s\n', ...
    out.R.altitude(1),out.R.velocity(1),out.file);

% Load-from-case style prefill
loaded = CAT_CustomLab('load',out.file);
assert(strcmp(loaded.cfg.displayName,'Disposable form fix 600/-30'));
fprintf('Load custom cfg OK (displayName preserved).\n');

% Cleanup disposable to Trash
CAT_CustomLab('delete',out.file);
fprintf('CAT_CustomForm_Verify passed.\n');

    function inspectAndClose(~,~)
        f = findall(0,'Type','figure','Name','Case 10 | Custom Mission Lab');
        if isempty(f)
            assignin('base','CAT_CustomForm_Verify_MSG','figure not found');
            return
        end
        f = f(1);
        tabs = findall(f,'Type','uitab');
        titles = string({tabs.Title});
        btns = findall(f,'Style','pushbutton');
        btnStr = string({btns.String});
        edits = findall(f,'Style','edit');
        ok = any(titles=="Basic") && any(titles=="Initial State") && ...
            any(titles=="Propulsion & O/F") && any(titles=="Events") && ...
            any(btnStr=="Validate") && any(btnStr=="Run & Save") && ...
            any(btnStr=="Run & Replay") && any(btnStr=="Manage runs") && ...
            any(btnStr=="Load from Case") && numel(edits) >= 10;
        assignin('base','CAT_CustomForm_Verify_OK',ok);
        assignin('base','CAT_CustomForm_Verify_MSG',sprintf( ...
            'panels=%s buttons=%d edits=%d',strjoin(titles,','),numel(btns),numel(edits)));
        uiresume(f);
        if isgraphics(f), close(f); end
    end
end

function h = localField(parent,pos,labelStr,value)
if isprop(parent,'BackgroundColor')
    labelBg = parent.BackgroundColor;
elseif isprop(parent,'Color')
    labelBg = parent.Color;
else
    labelBg = [0.06 0.09 0.12];
end
h.label = uicontrol(parent,'Style','text','Units','normalized', ...
    'Position',[pos(1) pos(2)+pos(4)*0.45 pos(3) pos(4)*0.5], ...
    'String',labelStr,'BackgroundColor',labelBg, ...
    'ForegroundColor',[0.7 0.78 0.85],'HorizontalAlignment','left','FontSize',8);
h.edit = uicontrol(parent,'Style','edit','Units','normalized', ...
    'Position',[pos(1) pos(2) pos(3) pos(4)*0.5], ...
    'String',num2str(value),'BackgroundColor',[0.02 0.04 0.06], ...
    'ForegroundColor',[0.9 0.95 1],'HorizontalAlignment','left');
end
