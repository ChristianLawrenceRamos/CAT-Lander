
function D = CAT_Dust(ax,T,cfg)
% CAT_DUST V1.3
% Illustrative lunar surface dust interaction
% CAT-Lander | AE 267
%
% Not a physical regolith transport model.

%% CONFIGURATION

if nargin<3
    cfg = struct;
end

if ~isfield(cfg,'showDust')
    cfg.showDust = true;
end

if ~isfield(cfg,'dustParticleCount')
    cfg.dustParticleCount = 250;
end

if ~isfield(cfg,'dustActivationAltitude')
    cfg.dustActivationAltitude = 18;
end

if ~isfield(cfg,'dustIntensity')
    cfg.dustIntensity = 1;
end

N = cfg.dustParticleCount;

%% PARTICLE DATABASE

previousRNG = rng;
rng(2672,'twister');

angles = 2*pi*rand(N,1);
phases = rand(N,1);
speeds = 0.6+0.8*rand(N,1);
heights = 0.3+0.7*rand(N,1);
sizes = 8+35*rand(N,1);

rng(previousRNG);

%% CREATE PARTICLES

dust = scatter3(ax, ...
    zeros(N,1), ...
    zeros(N,1), ...
    zeros(N,1), ...
    sizes,[0.62 0.59 0.53], ...
    'filled', ...
    'MarkerEdgeAlpha',0, ...
    'MarkerFaceAlpha',0.12, ...
    'Visible','off');

%% RETURN HANDLES

D.particles = dust;
D.update = @updateDust;

%% UPDATE FUNCTION

    function updateDust(t,h,throttle,engineOn,x,y)

        if ~cfg.showDust || ~engineOn

            dust.Visible = 'off';
            return

        end

        u = min(max(throttle,0),1);

        proximity = 1-h/ ...
            cfg.dustActivationAltitude;

        proximity = min(max(proximity,0),1);

        strength = proximity^1.5*u;

        if strength<0.005

            dust.Visible = 'off';
            return

        end

        %% RADIAL DUST MOTION

        q = mod( ...
            phases+t.*speeds.*(0.3+u),1);

        radius = 0.6 + ...
            q.*(4+18*strength);

        theta = angles + ...
            0.08*sin(2*t+phases*2*pi);

        if nargin < 6 || isempty(x)
            x = 0;
            y = 0;
        end

        X = x+radius.*cos(theta);
        Y = y+radius.*sin(theta);

        %% SURFACE ELEVATION

        ground = interp2( ...
            T.X,T.Y,T.Z,X,Y,'linear',0);

        % Low ballistic-looking dust arcs.

        Z = ground + 0.04 + ...
            heights.*4.*q.*(1-q).* ...
            (0.12+0.65*strength);

        alpha = min( ...
            0.45, ...
            0.32*strength*cfg.dustIntensity);

        set(dust, ...
            'XData',X, ...
            'YData',Y, ...
            'ZData',Z, ...
            'SizeData',sizes.*(0.4+strength), ...
            'MarkerFaceAlpha',alpha, ...
            'Visible','on');

    end

end
