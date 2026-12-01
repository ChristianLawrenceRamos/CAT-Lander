
function T = CAT_Terrain(ax)
% CAT_TERRAIN V1.2
% Multiresolution procedural lunar environment
% CAT-Lander | AE 267
%
% Illustrative terrain, not measured lunar topography.
% All dimensions in meters.

%% 1. CONFIGURATION

cfg.seed = 267;

cfg.terrainSize = 10000;
cfg.resolution = 0.5;

cfg.nearSize = 200;
cfg.midSize = 2000;
cfg.farSize = 10000;

cfg.nearResolution = 0.5;
cfg.midResolution = 5;
cfg.farResolution = 25;

cfg.landingRadius = 12;
cfg.transitionWidth = 8;

cfg.rockCount = 180;
cfg.showLandingZone = true;

previousRNG = rng;
cleanupRNG = onCleanup(@() rng(previousRNG));

rng(cfg.seed,'twister');

hold(ax,'on');

%% 2. GENERATE CRATER DATABASE

% Crater data:
% [centerX centerY radius depth]

nearCraters = generateCraters( ...
    35,100,2,14,20,0);

midCraters = generateCraters( ...
    70,1000,15,90,100,100);

farCraters = generateCraters( ...
    100,5000,60,400,1000,1000);

craters = [ ...
    nearCraters;
    midCraters;
    farCraters];

%% 3. CREATE TERRAIN REGIONS

fprintf('Creating far lunar terrain...\n');

[Xfar,Yfar] = meshgrid( ...
    -5000:25:5000);

Zfar = terrainHeight( ...
    Xfar,Yfar,craters,cfg);

Cfar = terrainColor(Xfar,Yfar);

% Remove interior occupied by intermediate terrain.

farMask = abs(Xfar)<1000 & ...
          abs(Yfar)<1000;

Zfar(farMask) = NaN;

T.farSurface = surf(ax, ...
    Xfar,Yfar,Zfar,Cfar, ...
    'EdgeColor','none', ...
    'FaceColor','interp', ...
    'FaceLighting','gouraud', ...
    'AmbientStrength',0.35, ...
    'DiffuseStrength',0.85, ...
    'SpecularStrength',0.01);

fprintf('Creating intermediate lunar terrain...\n');

[Xmid,Ymid] = meshgrid( ...
    -1000:5:1000);

Zmid = terrainHeight( ...
    Xmid,Ymid,craters,cfg);

Cmid = terrainColor(Xmid,Ymid);

% Match outer boundary to far terrain samples.

Zmid = matchBoundary( ...
    Xmid,Ymid,Zmid,1000,25,craters,cfg);

% Leave a band of the coarser mesh under the outer
% edge of the detailed mesh so the two surfaces can blend.
midMask = abs(Xmid)<145 & ...
          abs(Ymid)<145;

Zmid(midMask) = NaN;

T.midSurface = surf(ax, ...
    Xmid,Ymid,Zmid,Cmid, ...
    'EdgeColor','none', ...
    'FaceColor','interp', ...
    'FaceLighting','gouraud', ...
    'AmbientStrength',0.35, ...
    'DiffuseStrength',0.85, ...
    'SpecularStrength',0.01);

fprintf('Creating detailed landing environment...\n');

[X,Y] = meshgrid(-160:0.5:160);

Z = terrainHeight(X,Y,craters,cfg);

% Match outer boundary to intermediate mesh.

Z = matchBoundary( ...
    X,Y,Z,160,5,craters,cfg);

C = terrainColor(X,Y);

T.surface = surf(ax,X,Y,Z,C, ...
    'EdgeColor','none', ...
    'FaceColor','interp', ...
    'FaceLighting','gouraud', ...
    'AmbientStrength',0.35, ...
    'DiffuseStrength',0.85, ...
    'SpecularStrength',0.02);

% Blend the coarse-mesh inner edge onto the detailed
% surface, then fade the detailed mesh across that band.
% This is a graphics seam only. Terrain height inside
% the landing pad is unchanged.
band = max(abs(Xmid),abs(Ymid));
use = ~isnan(Zmid) & band >= 145 & band <= 175;
if any(use(:))
    sampled = interp2(X,Y,Z,Xmid(use),Ymid(use),'linear',nan);
    weight = (175-band(use))/30;
    weight = min(max(weight,0),1);
    keep = isfinite(sampled);
    blended = Zmid(use);
    blended(keep) = weight(keep).*sampled(keep) + ...
        (1-weight(keep)).*blended(keep);
    Zmid(use) = blended;
    T.midSurface.ZData = Zmid;
end
fade = max(abs(X),abs(Y));
alpha = ones(size(fade));
soft = fade > 145;
alpha(soft) = max(160-fade(soft),0)/15;
T.surface.FaceAlpha = 'interp';
T.surface.AlphaData = alpha;
T.surface.AlphaDataMapping = 'none';

%% 4. CREATE SURFACE ROCKS

T.rocks = gobjects(cfg.rockCount,1);

[SX,SY,SZ] = sphere(7);

rockCount = 0;

while rockCount < cfg.rockCount

    rx = 196*rand-98;
    ry = 196*rand-98;

    if hypot(rx,ry)<cfg.landingRadius+3
        continue
    end

    rz = interp2(X,Y,Z,rx,ry,'linear');

    rockSize = 0.12+1.2*rand^3;

    sx = rockSize*(0.8+0.6*rand);
    sy = rockSize*(0.7+0.6*rand);
    sz = rockSize*(0.4+0.5*rand);

    irregularity = ...
        0.80+0.35*rand(size(SX));

    XX = rx+sx*SX.*irregularity;
    YY = ry+sy*SY.*irregularity;
    ZZ = rz+0.25*sz+sz*SZ.*irregularity;

    gray = 0.27+0.20*rand;

    rockCount = rockCount+1;

    T.rocks(rockCount) = surf(ax, ...
        XX,YY,ZZ, ...
        'FaceColor',[gray gray gray*0.97], ...
        'EdgeColor','none', ...
        'FaceLighting','flat', ...
        'SpecularStrength',0.02);

end

%% 5. LANDING ZONE

T.markings = gobjects(0);

if cfg.showLandingZone

    theta = linspace(0,2*pi,361);

    r = cfg.landingRadius;

    T.markings(end+1) = plot3(ax, ...
        r*cos(theta), ...
        r*sin(theta), ...
        0.035*ones(size(theta)), ...
        '--', ...
        'Color',[0.20 0.75 0.85], ...
        'LineWidth',1.1);

    T.markings(end+1) = plot3(ax, ...
        [-2 2],[0 0],[0.04 0.04], ...
        'Color',[0.20 0.75 0.85], ...
        'LineWidth',1.1);

    T.markings(end+1) = plot3(ax, ...
        [0 0],[-2 2],[0.04 0.04], ...
        'Color',[0.20 0.75 0.85], ...
        'LineWidth',1.1);

end

%% 6. RETURN TERRAIN DATA

T.X = X;
T.Y = Y;
T.Z = Z;

T.config = cfg;
T.craters = craters;

T.craterCount = size(craters,1);
T.rockCount = rockCount;

T.landingCenter = [0 0 0];
T.landingRadius = cfg.landingRadius;

T.heightFunction = @(xq,yq) ...
    terrainHeight(xq,yq,craters,cfg);

%% 7. VERIFY LANDING SURFACE

mask = hypot(X,Y)<=cfg.landingRadius;

assert(max(abs(Z(mask)))<1e-10, ...
    'Landing zone is not flat.');

fprintf('Terrain generation complete.\n');

fprintf('Crater count: %d\n',T.craterCount);

fprintf('Rock count: %d\n',T.rockCount);

fprintf('Environment: %.1f x %.1f km\n', ...
    cfg.terrainSize/1000, ...
    cfg.terrainSize/1000);

end

%% LOCAL FUNCTION: GENERATE CRATERS

function C = generateCraters( ...
    count,halfSize,rMin,rMax,exclusion,innerSize)

C = zeros(count,4);

n = 0;
attempts = 0;

while n<count && attempts<10000

    attempts = attempts+1;

    cx = (2*rand-1)*halfSize;
    cy = (2*rand-1)*halfSize;

    radius = rMin+(rMax-rMin)*rand^1.5;

    depth = radius*(0.10+0.10*rand);

    if hypot(cx,cy)<exclusion+1.5*radius
        continue
    end

    if innerSize>0 && ...
       max(abs(cx),abs(cy))< ...
       innerSize+1.5*radius

        continue
    end

    if abs(cx)+1.5*radius>halfSize || ...
       abs(cy)+1.5*radius>halfSize

        continue
    end

    n = n+1;

    C(n,:) = [cx cy radius depth];

end

C = C(1:n,:);

end

%% LOCAL FUNCTION: TERRAIN ELEVATION

function Z = terrainHeight(X,Y,C,cfg)

R = hypot(X,Y);

% Large-scale lunar topography.

Z = ...
    18*sin(0.0018*X).*cos(0.0014*Y) + ...
    8*sin(0.004*X+0.002*Y) + ...
    2.5*cos(0.012*X-0.009*Y);

% Suppress broad terrain variations near landing zone.

regionalBlend = min(max((R-40)/160,0),1);

regionalBlend = regionalBlend.^2.* ...
    (3-2*regionalBlend);

Z = Z.*regionalBlend;

% Local terrain variation.

Z = Z + ...
    0.45*sin(0.065*X).*cos(0.075*Y) + ...
    0.20*sin(0.17*X+0.12*Y) + ...
    0.08*cos(0.32*X-0.21*Y);

% Procedural crater bowls and rims.

for k = 1:size(C,1)

    cx = C(k,1);
    cy = C(k,2);
    radius = C(k,3);
    depth = C(k,4);

    mask = abs(X-cx)<=1.5*radius & ...
           abs(Y-cy)<=1.5*radius;

    if ~any(mask(:))
        continue
    end

    D = hypot(X(mask)-cx, ...
              Y(mask)-cy)/radius;

    bowl = zeros(size(D));

    inside = D<=1;

    bowl(inside) = ...
        -depth*(1-D(inside).^2).^2;

    rim = 0.18*depth.* ...
        exp(-((D-1)/0.13).^2);

    Z(mask) = Z(mask)+bowl+rim;

end

% Flatten landing zone.

blend = (R-cfg.landingRadius)/ ...
    cfg.transitionWidth;

blend = min(max(blend,0),1);

blend = blend.^2.*(3-2*blend);

Z = Z.*blend;

end

%% LOCAL FUNCTION: TERRAIN COLOR

function C = terrainColor(X,Y)

brightness = ...
    0.43 + ...
    0.035*sin(0.27*X).*cos(0.23*Y) + ...
    0.018*sin(1.7*X+2.3*Y);

brightness = min(max(brightness,0.25),0.65);

C = cat(3, ...
    brightness*1.02, ...
    brightness, ...
    brightness*0.96);

end

%% LOCAL FUNCTION: MATCH MESH BOUNDARIES

function Z = matchBoundary( ...
    X,Y,Z,halfSize,spacing,C,cfg)

coarse = -halfSize:spacing:halfSize;

bottom = terrainHeight( ...
    coarse,-halfSize*ones(size(coarse)),C,cfg);

top = terrainHeight( ...
    coarse,halfSize*ones(size(coarse)),C,cfg);

left = terrainHeight( ...
    -halfSize*ones(size(coarse)),coarse,C,cfg);

right = terrainHeight( ...
    halfSize*ones(size(coarse)),coarse,C,cfg);

Z(1,:) = interp1( ...
    coarse,bottom,X(1,:),'linear');

Z(end,:) = interp1( ...
    coarse,top,X(end,:),'linear');

Z(:,1) = interp1( ...
    coarse,left,Y(:,1),'linear');

Z(:,end) = interp1( ...
    coarse,right,Y(:,end),'linear');

end
