
function S = CAT_Shadow(ax,T,cfg)
% CAT_SHADOW V1.3
% Approximate spacecraft ground shadow
% CAT-Lander | AE 267
%
% Graphical approximation, not ray tracing.

%% CONFIGURATION

if nargin<3
    cfg = struct;
end

if ~isfield(cfg,'showShadow')
    cfg.showShadow = true;
end

%% SHADOW GEOMETRY

theta = linspace(0,2*pi,81);
r = linspace(0,1,25)';

[TH,R] = meshgrid(theta,r);

empty = zeros(size(R));

shadow = surf(ax,empty,empty,empty, ...
    'FaceColor',[0.015 0.015 0.015], ...
    'EdgeColor','none', ...
    'FaceLighting','none', ...
    'FaceAlpha','interp', ...
    'AlphaData',empty, ...
    'AlphaDataMapping','none', ...
    'Visible','off');

S.surface = shadow;
S.update = @updateShadow;

%% UPDATE FUNCTION

    function updateShadow(h,x,y)

        if ~cfg.showShadow || h>120

            shadow.Visible = 'off';
            return

        end

        h = max(h,0);

        % Approximate projected shadow direction
        % Opposite the primary scene light.

        if nargin < 3 || isempty(x)
            x = 0;
            y = 0;
        end

        cx = x+2.5+0.65*h;
        cy = y+1.5+0.40*h;

        radiusX = 4.2+0.025*h;
        radiusY = 2.8+0.020*h;

        X = cx+radiusX*R.*cos(TH);
        Y = cy+radiusY*R.*sin(TH);

        Z = interp2( ...
            T.X,T.Y,T.Z,X,Y,'linear',0);

        Z = Z+0.025;

        strength = 0.60*exp(-h/35);

        alpha = strength.*(1-R.^3).^2;

        set(shadow, ...
            'XData',X, ...
            'YData',Y, ...
            'ZData',Z, ...
            'AlphaData',alpha, ...
            'Visible','on');

    end

end
