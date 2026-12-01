function S = CAT_V32_Stage(ax,P,cfg)
% CAT_V32_STAGE
% One closed-figure lander view driven by stored samples.
% Does not integrate the vehicle.

if nargin < 3
    cfg = struct();
end
if ~isfield(cfg,'showExhaust'), cfg.showExhaust = true; end
if ~isfield(cfg,'showExhaustParticles'), cfg.showExhaustParticles = false; end
if ~isfield(cfg,'showThrustVector'), cfg.showThrustVector = true; end
if ~isfield(cfg,'showDust'), cfg.showDust = true; end
if ~isfield(cfg,'showShadow'), cfg.showShadow = true; end
if ~isfield(cfg,'showLandingZone'), cfg.showLandingZone = true; end
if ~isfield(cfg,'enableDetails'), cfg.enableDetails = false; end
if ~isfield(cfg,'showVectors'), cfg.showVectors = true; end
if ~isfield(cfg,'pathX'), cfg.pathX = 0; end
if ~isfield(cfg,'pathY'), cfg.pathY = 0; end

cfg.nominalThrust = P.engine.maxThrust;
cfg.nominalMassFlow = P.engine.maxThrust/(P.engine.Isp*P.env.g0);
cfg.exhaustIntensity = 1;
cfg.exhaustParticleCount = 20;
cfg.dustIntensity = 1;
cfg.dustParticleCount = 40;
cfg.dustActivationAltitude = 40;

hold(ax,'on');
axis(ax,'equal');
axis(ax,'vis3d');
axis(ax,'off');

terrain = CAT_Terrain(ax);
if ~cfg.showLandingZone
    set(terrain.markings,'Visible','off');
end
L = CAT_Geometry(ax);
labels = findall(L.root,'Type','text');
set(labels,'Visible','off');
if cfg.enableDetails
    CAT_Geometry_Details(L);
end
set(findall(L.root),'Clipping','off');
bodySurfaces = [findall(L.root,'Type','surface'); findall(L.root,'Type','patch')];
set(bodySurfaces,'AmbientStrength',0.55,'DiffuseStrength',0.7);
exhaust = CAT_Exhaust(ax,L,cfg);
thrust = CAT_ThrustVector(ax,L,cfg);
dust = CAT_Dust(ax,terrain,cfg);
shadow = CAT_Shadow(ax,terrain,cfg);
vectors = CAT_Vectors(ax);
light(ax,'Position',[-100 -60 80],'Style','infinite', ...
    'Color',[1 0.97 0.92]);
note = text(ax,0.02,0.03, ...
    'Vector lengths are illustrative. Nozzle angle is true scale.', ...
    'Units','normalized','Color',[0.85 0.9 0.95], ...
    'FontSize',9,'HorizontalAlignment','left');

state.Q = [];
S.apply = @apply;
S.camera = @setCamera;
S.points = @vehiclePoints;
S.terrain = terrain;
S.geometry = L;
S.note = note;

    function apply(Q)
        state.Q = Q;
        L.root.Matrix = CAT_Replay('pose',Q.x,Q.y,Q.altitude, ...
            Q.phi,Q.theta,Q.psi);
        L.nozzle.Matrix = CAT_Replay('nozzle', ...
            Q.dRoll,Q.dPitch,L.nozzlePivot);
        bodyExhaust = -CAT_Replay('thrustBody',Q.dPitch,Q.dRoll);
        engineOn = Q.thrust > 1 && Q.altitude > 0.05;
        exhaust.update(Q.time,Q.altitude,Q.thrust,Q.massFlow, ...
            engineOn && cfg.showExhaust,bodyExhaust);
        pose = CAT_Replay('pose',0,0,0,Q.phi,Q.theta,Q.psi);
        thrustWorld = pose(1:3,1:3)*CAT_Replay('thrustBody', ...
            Q.dPitch,Q.dRoll);
        exitWorld = CAT_Replay('pose',Q.x,Q.y,Q.altitude, ...
            Q.phi,Q.theta,Q.psi)* ...
            CAT_Replay('nozzle',Q.dRoll,Q.dPitch,L.nozzlePivot)* ...
            [0;0;0.58;1];
        thrust.update(Q.altitude,Q.thrust, ...
            engineOn && cfg.showThrustVector,exitWorld(1:3),thrustWorld);
        dust.update(Q.time,Q.altitude,Q.thrust/P.engine.maxThrust, ...
            engineOn,Q.x,Q.y);
        shadow.update(Q.altitude,Q.x,Q.y);
        if cfg.showVectors
            vectors.update(Q,true);
        end
    end

    function setCamera(mode)
        Q = state.Q;
        trail = struct('x',cfg.pathX,'y',cfg.pathY);
        CAT_Camera(ax,Q.altitude,mode,Q.x,Q.y,trail);
    end

    function points = vehiclePoints()
        Q = state.Q;
        pose = CAT_Replay('pose',Q.x,Q.y,Q.altitude, ...
            Q.phi,Q.theta,Q.psi);
        local = [ ...
            0 0 1.2 1
            0 0 6.0 1
            2.1 0 3.0 1
            -2.1 0 3.0 1
            0 2.1 3.0 1
            0 -2.1 3.0 1];
        world = (pose*local.').';
        nozzle = CAT_Replay('nozzle',Q.dRoll,Q.dPitch,L.nozzlePivot);
        exitLocal = (nozzle*[0;0;0.58;1]).';
        exitWorld = (pose*exitLocal.').';
        points = [world(:,1:3); exitWorld(1:3)];
    end

end
