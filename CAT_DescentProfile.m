function D = CAT_DescentProfile(parent,pathRef,varargin)
% CAT_DESCENTPROFILE
% Left-HUD descent profile.
%   side      — altitude vs signed approach (2-D). 1-D: vertical line.
%   isometric — true 3-D along-track / cross-track / altitude.
% Zoom: full (default) | approach. Limits stable while scrubbing.

mode = 'side';
if nargin >= 3 && ~isempty(varargin{1})
    mode = lower(char(string(varargin{1})));
end

bg = [0.02 0.04 0.07];
amber = [0.95 0.80 0.25];
cyan = [0.15 0.95 0.85];
red = [1.00 0.35 0.30];
gridC = [0.25 0.32 0.40];
txt = [0.85 0.90 0.95];

ax = axes('Parent',parent, ...
    'Units','normalized', ...
    'Position',[0.16 0.16 0.78 0.72], ...
    'Color',bg, ...
    'XColor',txt,'YColor',txt,'ZColor',txt, ...
    'GridColor',gridC,'GridAlpha',0.35, ...
    'FontSize',7,'Box','on','Layer','top');
hold(ax,'on'); grid(ax,'on');

D.ax = ax;
D.pathRef = pathRef;
D.mode = mode;
D.zoom = 'full';
D.visible = true;
D.fullActual = struct('x',[],'y',[],'z',[]);
D.fixedLim = struct();
D.is3d = false;

D.ref = plot(ax,nan,nan,'--','Color',amber,'LineWidth',1.5);
D.act = plot(ax,nan,nan,'-','Color',cyan,'LineWidth',1.4);
blank = [nan nan; nan nan];
blankC = repmat(reshape(cyan,1,1,3),2,2);
D.ofPath = surface(ax,blank,blank,blank,blankC, ...
    'FaceColor','none','EdgeColor','interp','LineWidth',1.6,'Visible','off');
D.dot = plot(ax,nan,nan,'o','MarkerSize',6, ...
    'MarkerFaceColor',red,'MarkerEdgeColor',[1 1 1],'LineWidth',0.8);
D.mark = plot(ax,nan,nan,'o','MarkerSize',7, ...
    'MarkerFaceColor',[1 1 1],'MarkerEdgeColor',[0.05 0.05 0.05],'LineWidth',1.0, ...
    'Visible','off');
D.markText = text(ax,nan,nan,'','Color',[0.96 0.97 0.98], ...
    'FontSize',7,'FontWeight','bold','Interpreter','none', ...
    'HorizontalAlignment','left','VerticalAlignment','bottom','Visible','off');
D.ref3 = plot3(ax,nan,nan,nan,'--','Color',amber,'LineWidth',1.5,'Visible','off');
D.act3 = plot3(ax,nan,nan,nan,'-','Color',cyan,'LineWidth',1.4,'Visible','off');
D.ofPath3 = surface(ax,blank,blank,blank,blankC, ...
    'FaceColor','none','EdgeColor','interp','LineWidth',1.6,'Visible','off');
D.dot3 = plot3(ax,nan,nan,nan,'o','MarkerSize',6, ...
    'MarkerFaceColor',red,'MarkerEdgeColor',[1 1 1],'LineWidth',0.8,'Visible','off');
D.mark3 = plot3(ax,nan,nan,nan,'o','MarkerSize',7, ...
    'MarkerFaceColor',[1 1 1],'MarkerEdgeColor',[0.05 0.05 0.05],'LineWidth',1.0, ...
    'Visible','off');
D.markText3 = text(ax,nan,nan,nan,'','Color',[0.96 0.97 0.98], ...
    'FontSize',7,'FontWeight','bold','Interpreter','none', ...
    'HorizontalAlignment','left','VerticalAlignment','bottom','Visible','off');
D.open2 = scatter(ax,nan,nan,48,[0.85 0.90 0.95],'o', ...
    'MarkerFaceColor','none','MarkerEdgeColor','flat','LineWidth',1.35,'Visible','off');
D.fill2 = scatter(ax,nan,nan,40,[0.85 0.90 0.95],'filled', ...
    'MarkerEdgeColor','w','LineWidth',0.7,'Visible','off');
D.open3 = scatter3(ax,nan,nan,nan,48,[0.85 0.90 0.95],'o', ...
    'MarkerFaceColor','none','MarkerEdgeColor','flat','LineWidth',1.35,'Visible','off');
D.fill3 = scatter3(ax,nan,nan,nan,40,[0.85 0.90 0.95],'filled', ...
    'MarkerEdgeColor','w','LineWidth',0.7,'Visible','off');
D.switchNote = gobjects(1,8);
D.switchNote3 = gobjects(1,8);
for k = 1:8
    D.switchNote(k) = text(ax,nan,nan,'','FontSize',7,'FontWeight','bold', ...
        'Interpreter','none','HorizontalAlignment','left', ...
        'VerticalAlignment','bottom','Visible','off');
    D.switchNote3(k) = text(ax,nan,nan,nan,'','FontSize',7,'FontWeight','bold', ...
        'Interpreter','none','HorizontalAlignment','left', ...
        'VerticalAlignment','bottom','Visible','off');
end
D.swatch = gobjects(1, 8);
D.legendCount = 0;
for k = 1:numel(D.swatch)
    D.swatch(k) = text(ax, 0.02 + (k-1)*0.12, 0.03, '', ...
        'Units','normalized','FontSize',7,'FontWeight','bold', ...
        'Color',[0.05 0.05 0.05],'BackgroundColor',[0.9 0.9 0.9], ...
        'Margin',2,'Interpreter','none','Visible','off', ...
        'HorizontalAlignment','left','VerticalAlignment','bottom');
end
D.hasOF = false;

% Path provenance only (no redundant "Profile |" chart heading).
D.pathLabel = text(ax,0.02,0.98,'','Units','normalized', ...
    'Color',txt,'FontSize',8,'FontWeight','bold','Interpreter','none', ...
    'HorizontalAlignment','left','VerticalAlignment','top');

D.update = @updateProfile;
D.setVisible = @setVis;
D.rebuild = @rebuild;
D.setMode = @setMode;
D.setZoom = @setZoom;
D.setFullTrajectory = @setFull;

applyStatic(pathRef,mode,struct('x',[],'y',[],'z',[]));

    function setFull(R)
        D.fullActual.x = zeros(numel(R.time),1);
        D.fullActual.y = D.fullActual.x;
        D.fullActual.z = R.altitude(:);
        if isfield(R,'x'), D.fullActual.x = R.x(:); end
        if isfield(R,'y'), D.fullActual.y = R.y(:); end
        applyStatic(D.pathRef,D.mode,D.fullActual);
    end

    function setMode(modeNew)
        D.mode = lower(char(string(modeNew)));
        applyStatic(D.pathRef,D.mode,D.fullActual);
        clearTrail();
    end

    function setZoom(zoomNew)
        D.zoom = lower(char(string(zoomNew)));
        applyLimits([],[],[]);
    end

    function updateProfile(R,currentTime,Q)
        trail = CAT_MissionPaths('actual',R,currentTime);
        M = CAT_Replay('mixture', R, [], trailTimes(R, trail.k));
        D.hasOF = M.hasOF;
        refreshLegend(R);
        [sN,cN,zN] = trackCoords(Q.x,Q.y,Q.altitude,D.pathRef);
        [uNow,vNow] = sideCoords(Q.x,Q.y,Q.altitude,D.pathRef);
        dotRgb = red;
        if isfield(Q,'hasOF') && Q.hasOF && isfinite(Q.OF)
            dotRgb = CAT_Replay('ofColor', Q.OF);
        elseif M.hasOF && ~isempty(M.of) && isfinite(M.of(end))
            dotRgb = CAT_Replay('ofColor', M.of(end));
        end
        if D.is3d
            [sA,cA,zA] = trackCoords(trail.x,trail.y,trail.z,D.pathRef);
            paintFlight(D.act3, D.ofPath3, sA, cA, zA, M, true);
            set(D.dot3,'XData',sN,'YData',cN,'ZData',zN,'MarkerFaceColor',dotRgb);
            placeAllSwitches(R, M, currentTime);
            applyLimits(sN,cN,zN);
            uistack(D.ref3,'top');
            uistack(D.mark3,'top');
            uistack(D.markText3,'top');
            uistack(D.dot3,'top');
        else
            [uAct,vAct] = sideCoords(trail.x,trail.y,trail.z,D.pathRef);
            paintFlight(D.act, D.ofPath, uAct, vAct, zeros(size(uAct)), M, false);
            set(D.dot,'XData',uNow,'YData',vNow,'MarkerFaceColor',dotRgb);
            placeAllSwitches(R, M, currentTime);
            applyLimits(uNow,vNow,[]);
            view(ax,2);
            uistack(D.ref,'top');
            uistack(D.mark,'top');
            uistack(D.markText,'top');
            uistack(D.dot,'top');
        end
        showPathGraphics();
    end

    function setVis(on)
        D.visible = logical(on);
        vis = onOff(D.visible);
        set(D.ax,'Visible',vis);
        set(D.pathLabel,'Visible',vis);
        if ~D.visible
            set([D.ref D.act D.ofPath D.dot D.mark D.markText ...
                D.ref3 D.act3 D.ofPath3 D.dot3 D.mark3 D.markText3 D.swatch ...
                D.open2 D.fill2 D.open3 D.fill3 D.switchNote D.switchNote3], ...
                'Visible','off');
            return
        end
        showPathGraphics();
    end

    function rebuild(pathRefNew)
        D.pathRef = pathRefNew;
        applyStatic(pathRefNew,D.mode,D.fullActual);
        clearTrail();
    end

    function clearTrail()
        set(D.act,'XData',nan,'YData',nan);
        set(D.dot,'XData',nan,'YData',nan);
        set(D.act3,'XData',nan,'YData',nan,'ZData',nan);
        set(D.dot3,'XData',nan,'YData',nan,'ZData',nan);
        clearSurface(D.ofPath);
        clearSurface(D.ofPath3);
        hideSwitch();
    end

    function showPathGraphics()
        if ~D.visible
            return
        end
        for sk = 1:numel(D.swatch)
            set(D.swatch(sk),'Visible',onOff(D.hasOF && sk <= D.legendCount));
        end
        if D.is3d
            set([D.ref D.act D.ofPath D.dot D.mark D.markText],'Visible','off');
            set(D.ref3,'Visible','on');
            set(D.dot3,'Visible','on');
            if D.hasOF
                set(D.act3,'Visible','off');
                set(D.ofPath3,'Visible','on');
            else
                set(D.act3,'Visible','on');
                set(D.ofPath3,'Visible','off');
                hideSwitch();
            end
        else
            set([D.ref3 D.act3 D.ofPath3 D.dot3 D.mark3 D.markText3],'Visible','off');
            set(D.ref,'Visible','on');
            set(D.dot,'Visible','on');
            if D.hasOF
                set(D.act,'Visible','off');
                set(D.ofPath,'Visible','on');
            else
                set(D.act,'Visible','on');
                set(D.ofPath,'Visible','off');
                hideSwitch();
            end
        end
    end

    function hideSwitch()
        set([D.mark D.markText D.mark3 D.markText3 ...
            D.open2 D.fill2 D.open3 D.fill3 D.switchNote D.switchNote3], ...
            'Visible','off');
    end

    function placeAllSwitches(R, M, currentTime)
        events = switchEvents(R, M);
        hideSwitch();
        if ~M.hasOF || isempty(events)
            return
        end
        fullMode = strcmpi(D.zoom, 'full');
        latestPoint = [nan nan nan];
        open = zeros(0, 3);
        openRgb = zeros(0, 3);
        filled = zeros(0, 3);
        fillRgb = zeros(0, 3);
        latest = 0;
        for i = 1:numel(events)
            reached = currentTime + 1e-9 >= events(i).time;
            if ~fullMode && ~reached
                continue
            end
            k = events(i).index;
            if D.is3d
                [px, py, pz] = trackCoords(R.x(k), R.y(k), R.altitude(k), D.pathRef);
                point = [px, py, pz];
            else
                [px, py] = sideCoords(R.x(k), R.y(k), R.altitude(k), D.pathRef);
                point = [px, py, 0];
            end
            if reached
                filled(end + 1, :) = point; %#ok<AGROW>
                fillRgb(end + 1, :) = events(i).color; %#ok<AGROW>
                latest = i;
                latestPoint = point;
            else
                open(end + 1, :) = point; %#ok<AGROW>
                openRgb(end + 1, :) = events(i).color; %#ok<AGROW>
            end
            if D.is3d
                note = D.switchNote3(min(i, numel(D.switchNote3)));
            else
                note = D.switchNote(min(i, numel(D.switchNote)));
            end
            if D.is3d
                set(note, 'Position', point + [0 0 28], 'String', events(i).label, ...
                    'Color', events(i).color, 'Visible', 'on');
            else
                set(note, 'Position', [point(1), point(2) + 28, 0], ...
                    'String', events(i).label, 'Color', events(i).color, 'Visible', 'on');
            end
        end
        if latest > 0
            if D.is3d
                set(D.switchNote3(min(latest, numel(D.switchNote3))), 'Visible', 'off');
                set(D.markText3, 'Position', latestPoint + [0 0 40], ...
                    'String', events(latest).label, 'Color', events(latest).color, ...
                    'Visible', 'on');
            else
                set(D.switchNote(min(latest, numel(D.switchNote))), 'Visible', 'off');
                set(D.markText, 'Position', [latestPoint(1), latestPoint(2) + 40, 0], ...
                    'String', events(latest).label, 'Color', events(latest).color, ...
                    'Visible', 'on');
            end
        end
        if D.is3d
            paintScatter(D.open3, open, openRgb, true);
            paintScatter(D.fill3, filled, fillRgb, true);
            uistack(D.open3, 'top');
            uistack(D.fill3, 'top');
        else
            paintScatter(D.open2, open, openRgb, false);
            paintScatter(D.fill2, filled, fillRgb, false);
            uistack(D.open2, 'top');
            uistack(D.fill2, 'top');
        end
    end

    function applyStatic(pathRefLocal,modeLocal,fullAct)
        D.is3d = strcmp(modeLocal,'isometric');
        D.pathLabel.String = char(string(pathRefLocal.label));
        if D.is3d
            set([D.ref D.act D.ofPath D.dot D.mark D.markText],'Visible','off');
            set([D.ref3 D.dot3],'Visible','on');
            [sR,cR,zR] = trackCoords(pathRefLocal.x,pathRefLocal.y, ...
                pathRefLocal.z,pathRefLocal);
            set(D.ref3,'XData',sR,'YData',cR,'ZData',zR);
            xlabel(ax,'Along-track [m]','Color',txt);
            ylabel(ax,'Cross-track [m]','Color',txt);
            zlabel(ax,'Altitude [m]','Color',txt);
            view(ax,135,22);
            axis(ax,'vis3d');
        else
            set([D.ref3 D.act3 D.ofPath3 D.dot3 D.mark3 D.markText3],'Visible','off');
            set([D.ref D.dot],'Visible','on');
            view(ax,2);
            [uR,vR] = sideCoords(pathRefLocal.x,pathRefLocal.y, ...
                pathRefLocal.z,pathRefLocal);
            set(D.ref,'XData',uR,'YData',vR);
            if strcmp(pathRefLocal.kind,'vertical')
                xlabel(ax,'Signed approach [m]','Color',txt);
            else
                xlabel(ax,'Signed approach [m]','Color',txt);
            end
            ylabel(ax,'Altitude [m]','Color',txt);
            zlabel(ax,'');
        end
        % Cache full-run padded limits from reference + full actual.
        D.fixedLim = computeFullLimits(pathRefLocal,modeLocal,fullAct);
        applyLimits([],[],[]);
    end

    function L = computeFullLimits(pathRefLocal,modeLocal,fullAct)
        if strcmp(modeLocal,'isometric')
            [s,c,z] = trackCoords(pathRefLocal.x,pathRefLocal.y, ...
                pathRefLocal.z,pathRefLocal);
            if ~isempty(fullAct.z)
                [s2,c2,z2] = trackCoords(fullAct.x,fullAct.y,fullAct.z,pathRefLocal);
                s = [s(:); s2(:)]; c = [c(:); c2(:)]; z = [z(:); z2(:)];
            end
            L.xlim = padRange(s,0.12);
            L.ylim = padRange(c,0.12);
            L.zlim = padRange(z,0.10);
        else
            [u,v] = sideCoords(pathRefLocal.x,pathRefLocal.y, ...
                pathRefLocal.z,pathRefLocal);
            if ~isempty(fullAct.z)
                [u2,v2] = sideCoords(fullAct.x,fullAct.y,fullAct.z,pathRefLocal);
                u = [u(:); u2(:)]; v = [v(:); v2(:)];
            end
            % Fit reference + actual. Vertical refs sit at u=0; if actual
            % acquires lateral offset along the approach axis, widen X.
            L.xlim = padRange(u,0.12);
            if strcmp(pathRefLocal.kind,'vertical') && max(abs(u)) < 1e-3
                L.xlim = [-1 1];
            end
            L.ylim = padRange(v,0.10);
            L.zlim = [];
        end
    end

    function applyLimits(aNow,bNow,cNow)
        if ~isfield(D.fixedLim,'xlim') || isempty(D.fixedLim.xlim)
            return
        end
        xL = D.fixedLim.xlim;
        yL = D.fixedLim.ylim;
        zL = [];
        if isfield(D.fixedLim,'zlim'), zL = D.fixedLim.zlim; end
        if strcmp(D.zoom,'approach') && ~isempty(aNow) && isfinite(aNow)
            if D.is3d
                xL = zoomWindow(aNow,D.fixedLim.xlim,0.28,10);
                yL = zoomWindow(bNow,D.fixedLim.ylim,0.28,10);
                zL = zoomWindow(cNow,D.fixedLim.zlim,0.28,40);
            else
                xL = zoomWindow(aNow,D.fixedLim.xlim,0.28,8);
                yL = zoomWindow(bNow,D.fixedLim.ylim,0.28,40);
            end
        end
        xlim(ax,xL);
        ylim(ax,yL);
        if D.is3d && ~isempty(zL)
            zlim(ax,zL);
        end
    end

    function refreshLegend(R)
        ratios = CAT_Replay('legendOF', R);
        D.legendCount = min(numel(ratios), numel(D.swatch));
        span = 0.90 / max(D.legendCount, 1);
        step = min(0.16, span);
        for sk = 1:numel(D.swatch)
            if sk <= D.legendCount
                set(D.swatch(sk), 'String', sprintf('%g', ratios(sk)), ...
                    'Position', [0.02 + (sk - 1) * step, 0.03], ...
                    'BackgroundColor', CAT_Replay('ofColor', ratios(sk)));
            else
                set(D.swatch(sk), 'String', '', 'Visible', 'off');
            end
        end
    end

end

function [s,c,z] = trackCoords(x,y,zIn,pathRef)
% Along-track / cross-track / altitude from stored coordinates.
x = x(:); y = y(:); z = zIn(:);
[s,c] = approachBasis(x,y,pathRef);
end

function [u,v] = sideCoords(x,y,z,pathRef)
% True 2-D: altitude vs signed projection onto the mission approach axis.
% Reference for vertical missions is drawn at u=0; actual still uses the
% approach basis (IC bearing or documented fixed +X) so acquired miss
% is not silently dropped.
x = x(:); y = y(:); z = z(:);
[s,~] = approachBasis(x,y,pathRef);
u = s;
v = z;
end

function [s,c] = approachBasis(x,y,pathRef)
x = x(:); y = y(:);
n = numel(x);
% Prefer the frozen approach axis stamped by CAT_MissionPaths.
if isfield(pathRef,'approachUx') && isfield(pathRef,'approachUy') && ...
        isfinite(pathRef.approachUx) && isfinite(pathRef.approachUy) && ...
        hypot(pathRef.approachUx,pathRef.approachUy) > 1e-9
    ux = pathRef.approachUx; uy = pathRef.approachUy;
    L = hypot(ux,uy); ux = ux/L; uy = uy/L;
elseif isfield(pathRef,'x') && ~isempty(pathRef.x)
    x0 = pathRef.x(1); y0 = pathRef.y(1);
    L0 = hypot(x0,y0);
    if L0 < 1e-9
        % Documented fallback: fixed world +X.
        ux = 1; uy = 0;
    else
        ux = x0/L0; uy = y0/L0;
    end
else
    ux = 1; uy = 0;
end
s = x*ux + y*uy;
c = x*(-uy) + y*ux;
end

function lim = padRange(v,frac)
v = v(isfinite(v));
if isempty(v)
    lim = [0 1];
    return
end
lo = min(v); hi = max(v);
span = max(hi-lo,1);
pad = frac*span;
lim = [lo-pad, hi+pad];
end

function lim = zoomWindow(now,fullLim,frac,minSpan)
span = max(minSpan,frac*(fullLim(2)-fullLim(1)));
lim = [now-span, now+span];
lim(1) = max(lim(1),fullLim(1));
lim(2) = min(lim(2),fullLim(2));
if lim(2) <= lim(1)
    lim = fullLim;
end
end

function s = onOff(on)
if on, s = 'on'; else, s = 'off'; end
end

function t = trailTimes(R, k)

k = min(max(k, 1), numel(R.time));
t = R.time(1:k);

end

function paintFlight(lineH, surfH, x, y, z, M, is3d)

x = x(:); y = y(:); z = z(:);
if ~M.hasOF
    if is3d
        set(lineH, 'XData', x, 'YData', y, 'ZData', z);
    else
        set(lineH, 'XData', x, 'YData', y);
    end
    return
end
n = min([numel(x), numel(y), numel(z), numel(M.of)]);
x = x(1:n); y = y(1:n); z = z(1:n);
[x, y, z, rgb] = stepVertices(x, y, z, M.of(1:n));
if numel(x) < 2
    x(2) = x(1); y(2) = y(1); z(2) = z(1); rgb(2, :) = rgb(1, :);
end
C = zeros(2, numel(x), 3);
C(1, :, :) = reshape(rgb, 1, [], 3);
C(2, :, :) = C(1, :, :);
set(surfH, 'XData', [x.'; x.'], 'YData', [y.'; y.'], ...
    'ZData', [z.'; z.'], 'CData', C);

end

function [x, y, z, rgb] = stepVertices(x, y, z, of)

rgb = CAT_Replay('ofColor', of);
if numel(x) < 2
    return
end
jump = find(abs(diff(of(:))) > 1e-6);
if isempty(jump)
    return
end
xo = zeros(numel(x) + numel(jump), 1);
yo = xo; zo = xo;
co = zeros(numel(xo), 3);
w = 1;
for i = 1:numel(x)
    xo(w) = x(i); yo(w) = y(i); zo(w) = z(i); co(w, :) = rgb(i, :);
    w = w + 1;
    if i < numel(x) && abs(of(i) - of(i + 1)) > 1e-6
        xo(w) = x(i + 1); yo(w) = y(i + 1); zo(w) = z(i + 1);
        co(w, :) = rgb(i, :);
        w = w + 1;
    end
end
x = xo; y = yo; z = zo; rgb = co;

end

function placeSwitch(mark, label, R, M, currentTime, x, y, z, is3d)

sws = [];
labels = {};
if isfield(M, 'switchTimes') && ~isempty(M.switchTimes)
    sws = M.switchTimes(:).';
end
if isfield(M, 'switchLabels') && ~isempty(M.switchLabels)
    labels = M.switchLabels;
end
if isempty(sws) && isfinite(M.switchTime)
    sws = M.switchTime;
    labels = {M.switchLabel};
end
reached = sws <= currentTime + 1e-9;
if ~M.hasOF || ~any(reached)
    set(mark, 'Visible', 'off');
    set(label, 'Visible', 'off');
    return
end
shown = labels(reached);
shown = shown(~cellfun(@(s) strlength(string(s)) == 0, shown));
labelText = strjoin(shown, newline);
k = find(R.time >= sws(find(reached, 1, 'last')) - 1e-9, 1, 'first');
if isempty(k)
    set(mark, 'Visible', 'off');
    set(label, 'Visible', 'off');
    return
end
k = min(k, numel(x));
if is3d
    set(mark, 'XData', x(k), 'YData', y(k), 'ZData', z(k), 'Visible', 'on');
    set(label, 'Position', [x(k), y(k), z(k) + 40], ...
        'String', labelText, 'Visible', 'on');
else
    set(mark, 'XData', x(k), 'YData', y(k), 'Visible', 'on');
    set(label, 'Position', [x(k), y(k) + 40, 0], ...
        'String', labelText, 'Visible', 'on');
end

end

function events = switchEvents(R, M)

events = struct('time', {}, 'label', {}, 'index', {}, 'color', {});
sws = [];
labels = {};
if isfield(M, 'switchTimes') && ~isempty(M.switchTimes)
    sws = M.switchTimes(:).';
end
if isfield(M, 'switchLabels') && ~isempty(M.switchLabels)
    labels = M.switchLabels;
end
if isempty(sws) && isfield(M, 'switchTime') && isfinite(M.switchTime)
    sws = M.switchTime;
    labels = {M.switchLabel};
end
if isempty(sws) || ~isfield(R, 'time')
    return
end
for i = 1:numel(sws)
    k = find(R.time >= sws(i) - 1e-9, 1, 'first');
    if isempty(k)
        continue
    end
    kPost = find(R.time > sws(i) + 1e-12, 1, 'first');
    if isempty(kPost)
        kPost = k;
    end
    if isfield(R, 'OF')
        color = CAT_Replay('ofColor', R.OF(kPost));
    else
        color = [0.95 0.95 0.95];
    end
    label = '';
    if i <= numel(labels)
        label = labels{i};
    end
    events(end + 1) = struct('time', sws(i), 'label', label, ...
        'index', k, 'color', color); %#ok<AGROW>
end

end

function paintScatter(h, points, rgb, is3d)

if isempty(points)
    if is3d
        set(h, 'XData', nan, 'YData', nan, 'ZData', nan, ...
            'CData', [0 0 0], 'Visible', 'off');
    else
        set(h, 'XData', nan, 'YData', nan, 'CData', [0 0 0], 'Visible', 'off');
    end
    return
end
if is3d
    set(h, 'XData', points(:, 1), 'YData', points(:, 2), 'ZData', points(:, 3), ...
        'CData', rgb, 'Visible', 'on');
else
    set(h, 'XData', points(:, 1), 'YData', points(:, 2), ...
        'CData', rgb, 'Visible', 'on');
end

end

function clearSurface(h)

blank = [nan nan; nan nan];
set(h, 'XData', blank, 'YData', blank, 'ZData', blank, ...
    'CData', zeros(2, 2, 3));

end
