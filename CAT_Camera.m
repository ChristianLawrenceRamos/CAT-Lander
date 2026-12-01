function [cameraName, info] = CAT_Camera(ax,h,mode,x,y,trail,framing,att)
% CAT_CAMERA V3.3
% Tracking and map cameras for stored-state replay.
% CAT-Lander | AE 267
%
% Modes 1-3 and 5-6,8: world-framed as before.
% Mode 7 Engine close-up: when attitude att = struct(phi,theta,psi)
% is provided, the camera is body-mounted. Position, aim, and up are
% defined in the lander body frame so the fixed engine mount stays
% steady while the gimbaled nozzle pivots in view.

h = max(h,0);
if nargin < 4 || isempty(x), x = 0; end
if nargin < 5 || isempty(y), y = 0; end
if nargin < 7 || isempty(framing), framing = 'default'; end
if nargin < 8, att = []; end

trailX = zeros(0,1);
trailY = zeros(0,1);
if nargin >= 6 && ~isempty(trail)
    if isstruct(trail)
        trailX = trail.x(:);
        trailY = trail.y(:);
    else
        trailX = trail(:,1);
        trailY = trail(:,2);
    end
end

projection = 'perspective';
if mode ~= 6 && isappdata(ax, 'catFixedWorld')
    rmappdata(ax, 'catFixedWorld');
end

switch mode

    case 1

        cameraName = 'ADAPTIVE CINEMATIC';
        altitudeKeys = [0 10 100 500 1000];
        distanceKeys = [23 27 32 38 42];
        elevationKeys = [10 15 25 38 48];
        targetKeys = [2.5 2.0 1.0 0.5 0];
        fovKeys = [32 33 34 35 36];
        hc = min(h,1000);
        distance = interp1(altitudeKeys,distanceKeys,hc,'pchip');
        elevation = interp1(altitudeKeys,elevationKeys,hc,'pchip');
        targetOffset = interp1(altitudeKeys,targetKeys,hc,'pchip');
        fov = interp1(altitudeKeys,fovKeys,hc,'pchip');
        azimuth = -55*pi/180;
        position = [ ...
            x+distance*cos(azimuth), ...
            y+distance*sin(azimuth), ...
            h+elevation];
        target = [x y h+targetOffset];
        upVector = [0 0 1];

    case 2

        cameraName = 'CLOSE TRACKING';
        position = [x+22 y-30 h+13];
        target = [x y h+2.5];
        fov = 30;
        upVector = [0 0 1];

    case 3

        cameraName = 'SIDE PROFILE';
        position = [x+42 y h+5];
        target = [x y h+2.5];
        fov = 34;
        upVector = [0 0 1];

    case 4

        cameraName = 'GROUND OBSERVER';
        position = [x+35 y-45 3];
        target = [x y h+2.5];
        fov = 38;
        upVector = [0 0 1];

    case 5

        cameraName = 'DOWNWARD CAMERA';
        position = [x y h+25];
        target = [x y h];
        fov = 45;
        upVector = [0 1 0];

    case 6

        cameraName = 'FIXED WORLD OVERVIEW';
        pts = [0, 0, 0; x, y, h];
        if isstruct(trail) && isfield(trail, 'x') && isfield(trail, 'z')
            n = min([numel(trail.x), numel(trail.y), numel(trail.z)]);
            fx = trail.x(1:n);
            fy = trail.y(1:n);
            fz = trail.z(1:n);
            pts = [pts; fx(:), fy(:), fz(:)]; %#ok<AGROW>
        elseif ~isempty(trailX)
            pts = [pts; trailX(:), trailY(:), h * ones(numel(trailX), 1)]; %#ok<AGROW>
        end
        if isstruct(trail) && isfield(trail, 'refX') && ~isempty(trail.refX)
            n = min([numel(trail.refX), numel(trail.refY), numel(trail.refZ)]);
            rx = trail.refX(1:n);
            ry = trail.refY(1:n);
            rz = trail.refZ(1:n);
            pts = [pts; rx(:), ry(:), rz(:)]; %#ok<AGROW>
        end
        finite = all(isfinite(pts), 2);
        pts = pts(finite, :);
        xs = pts(:, 1);
        ys = pts(:, 2);
        zs = pts(:, 3);
        padXY = max(12, 0.08 * max(1, max(xs) - min(xs)));
        xLim = [min(xs) - padXY, max(xs) + padXY];
        yLim = [min(ys) - padXY, max(ys) + padXY];
        zLim = [-30, max(zs) + 40];
        center = [0, 0, 0.42 * max(zs)];
        span = max([diff(xLim), diff(yLim), diff(zLim), 80]);
        dist = 1.15 * span;
        position = [0.20 * dist, -0.92 * dist, center(3) + 0.18 * dist];
        target = center;
        fov = 32;
        upVector = [0 0 1];
        setappdata(ax, 'catFixedWorld', struct('xlim', xLim, 'ylim', yLim, 'zlim', zLim));

    case 7

        cameraName = 'ENGINE CLOSE-UP';
        fov = 34;
        if hasAttitude(att)
            % Body-mounted: aim at the fixed engine-mount / nozzle pivot.
            % Mount stays fixed on screen; gimbaled nozzle pivots in view.
            mountBody = [0; 0; 1.65];
            camBody = [5.2; -3.8; 0.35];
            upBody = [0; 0; 1];
            Rb = bodyRotation(att.phi,att.theta,att.psi);
            origin = [x; y; h];
            position = (origin + Rb*camBody).';
            target = (origin + Rb*mountBody).';
            upVector = (Rb*upBody).';
            fov = 36;
        elseif strcmpi(char(string(framing)),'nozzle')
            position = [x+5.8 y-4.2 h+0.55];
            target = [x+0.2 y h+0.50];
            fov = 38;
            upVector = [0 0 1];
        else
            position = [x+11 y-2.5 h+0.35];
            target = [x y h+0.85];
            fov = 26;
            upVector = [0 0 1];
        end

    case 8

        cameraName = 'TOP-DOWN TRAJECTORY';
        xs = [0; x; trailX];
        ys = [0; y; trailY];
        finite = isfinite(xs) & isfinite(ys);
        xs = xs(finite);
        ys = ys(finite);
        cx = 0.5*(min(xs)+max(xs));
        cy = 0.5*(min(ys)+max(ys));
        half = max([22, ...
            1.28*max(abs(xs-cx)), ...
            1.28*max(abs(ys-cy))]);
        camZ = max(h+60, 80);
        position = [cx cy camZ];
        target = [cx cy 0];
        fov = 2*atand(half/max(camZ,1));
        fov = min(max(fov,1),70);
        upVector = [0 1 0];
        projection = 'orthographic';

    otherwise

        error('Camera mode must be between 1 and 8.');

end

info = applyCamera(ax,position,target,upVector,fov,projection, ...
    [x y h],mode);
info.name = cameraName;
info.mode = mode;

end

function tf = hasAttitude(att)
tf = ~isempty(att) && isstruct(att) && ...
    isfield(att,'phi') && isfield(att,'theta') && isfield(att,'psi') && ...
    all(isfinite([att.phi,att.theta,att.psi]));
end

function Rb = bodyRotation(phi,theta,psi)
% Same 3-2-1 convention as CAT_Replay pose (world from body).
Rz = [cos(psi) -sin(psi) 0; sin(psi) cos(psi) 0; 0 0 1];
Ry = [cos(theta) 0 sin(theta); 0 1 0; -sin(theta) 0 cos(theta)];
Rx = [1 0 0; 0 cos(phi) -sin(phi); 0 sin(phi) cos(phi)];
Rb = Rz*Ry*Rx;
end

function info = applyCamera(ax,position,target,upVector,fov,projection,vehicle,mode)

focusLimits(ax,position,target,vehicle,mode);

camproj(ax,projection);
campos(ax,position);
camtarget(ax,target);
camup(ax,upVector);
camva(ax,fov);

ax.CameraPositionMode = 'manual';
ax.CameraTargetMode = 'manual';
ax.CameraUpVectorMode = 'manual';
ax.CameraViewAngleMode = 'manual';
ax.Projection = projection;

info.position = position;
info.target = target;
info.up = upVector;
info.fov = fov;
info.projection = projection;

end

function focusLimits(ax,position,target,vehicle,mode)

ground = [vehicle(1) vehicle(2) 0];
pad = [0 0 0];
pts = [position; target; vehicle; ground; pad];
if mode == 8
    half = max(30,1.45*max(max(abs(pts(:,1)-target(1))), ...
        max(abs(pts(:,2)-target(2)))));
    xlim(ax,target(1)+[-half half]);
    ylim(ax,target(2)+[-half half]);
    zlim(ax,[-40 max([position(3) vehicle(3)])+40]);
    return
end
if mode == 6 && isappdata(ax, 'catFixedWorld')
    box = getappdata(ax, 'catFixedWorld');
    xlim(ax, box.xlim);
    ylim(ax, box.ylim);
    zlim(ax, box.zlim);
    return
end
if mode == 7
    % Tight box around body-mounted engine view.
    reach = max(norm(position(:)-target(:))*2.4,12);
    mid = 0.5*(position(:)+target(:));
    xlim(ax,mid(1)+[-reach reach]);
    ylim(ax,mid(2)+[-reach reach]);
    zlim(ax,mid(3)+[-reach reach]);
    return
end
reach = max(norm(position(:)-target(:))*3.2,60);
mid = 0.5*(position(:)+target(:));
xlim(ax,mid(1)+[-reach reach]);
ylim(ax,mid(2)+[-reach reach]);
low = min([0; pts(:,3)])-30;
high = max(pts(:,3))+50;
zlim(ax,[low high]);

end
