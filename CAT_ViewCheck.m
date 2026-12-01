function V = CAT_ViewCheck(ax,points)
% CAT_VIEWCHECK
% Project world points into the current camera frustum.
% points is N-by-3. This does not save a figure.

if size(points,2) ~= 3
    error('View check expects N-by-3 points.');
end

camera = ax.CameraPosition(:);
target = ax.CameraTarget(:);
up = ax.CameraUpVector(:);
fov = ax.CameraViewAngle*pi/180;
forward = target-camera;
distance = norm(forward);
forward = forward/max(distance,eps);
right = cross(forward,up);
right = right/max(norm(right),eps);
up = cross(right,forward);

oldUnits = ax.Units;
ax.Units = 'pixels';
box = ax.Position;
ax.Units = oldUnits;
aspect = box(3)/max(box(4),1);

relative = points-camera.';
zc = relative*forward;
xc = relative*right;
yc = relative*up;
half = tan(fov/2);

if strcmpi(ax.Projection,'orthographic')
    span = max(distance*half,eps);
    if aspect >= 1
        xNorm = xc/max(span*aspect,eps);
        yNorm = yc/span;
    else
        xNorm = xc/span;
        yNorm = yc/max(span/aspect,eps);
    end
    inFront = true(size(zc));
else
    safeZ = max(zc,eps);
    if aspect >= 1
        xNorm = (xc./safeZ)/(half*aspect);
        yNorm = (yc./safeZ)/half;
    else
        xNorm = (xc./safeZ)/half;
        yNorm = (yc./safeZ)/(half/max(aspect,eps));
    end
    inFront = zc > 0.02*distance;
end

xl = xlim(ax);
yl = ylim(ax);
zl = zlim(ax);
inLimits = points(:,1) >= xl(1) & points(:,1) <= xl(2) & ...
    points(:,2) >= yl(1) & points(:,2) <= yl(2) & ...
    points(:,3) >= zl(1) & points(:,3) <= zl(2);
inFrame = inFront & abs(xNorm) <= 1 & abs(yNorm) <= 1;

V.inLimits = inLimits;
V.inFrame = inFrame;
V.xNorm = xNorm;
V.yNorm = yNorm;
V.depth = zc;
V.anyInFrame = any(inFrame & inLimits);
V.allInLimits = all(inLimits);
V.position = camera.';
V.target = target.';
V.fov = ax.CameraViewAngle;
V.projection = ax.Projection;

end
