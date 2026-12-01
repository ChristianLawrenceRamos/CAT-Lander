function E = CAT_Exhaust(ax,L,cfg)
% CAT_EXHAUST V1.4
% Delivered thrust and mass flow visualization
% CAT-Lander | AE 267
%
% Illustrative graphics, not CFD.

%% EXHAUST GEOMETRY

nozzle = L.nozzlePosition;

[TH,S] = meshgrid( ...
    linspace(0,2*pi,49), ...
    linspace(0,1,45));

colors = [
    0.28 0.48 1.00
    0.48 0.72 1.00
    0.80 0.91 1.00
    1.00 0.98 0.88
];

plume = gobjects(4,1);

for j = 1:4

    plume(j) = surface( ...
        'Parent',L.nozzle, ...
        'XData',zeros(size(S)), ...
        'YData',zeros(size(S)), ...
        'ZData',zeros(size(S)), ...
        'FaceColor',colors(j,:), ...
        'EdgeColor','none', ...
        'FaceLighting','none', ...
        'FaceAlpha','interp', ...
        'AlphaData',zeros(size(S)), ...
        'AlphaDataMapping','none', ...
        'Visible','off');

end

%% PARTICLE DATABASE

N = cfg.exhaustParticleCount;

rs = RandStream( ...
    'mt19937ar','Seed',2671);

phase = rand(rs,N,1);

angle = 2*pi*rand(rs,N,1);

rad = sqrt(rand(rs,N,1));

speed = 0.8+0.4*rand(rs,N,1);

particles = scatter3(ax, ...
    nan(N,1), ...
    nan(N,1), ...
    nan(N,1), ...
    8,[0.65 0.82 1], ...
    'filled', ...
    'MarkerFaceAlpha',0.4, ...
    'MarkerEdgeAlpha',0, ...
    'Visible','off');

%% RETURN HANDLES

E.plume = plume;

E.particles = particles;

E.update = @update;

%% UPDATE FUNCTION

    function update(t,h,F,flow,on,exhaustDir)

        % Normalize actual delivered thrust.
        % A missing direction keeps the original vertical plume.

        if nargin < 6 || isempty(exhaustDir)
            exhaustDir = [0;0;-1];
        end
        exhaustDir = exhaustDir(:)/max(norm(exhaustDir),eps);

        % The plume mesh is a child of the nozzle transform.
        % Local -z is the bell axis after the gimbal rotation,
        % so the mesh itself stays on the nozzle axis.
        % Particles still use the body-frame exhaust direction.
        requestedDir = exhaustDir;
        exhaustDir = [0;0;-1];

        u = min(max( ...
            F/cfg.nominalThrust,0),1);

        % Normalize actual propellant mass flow.

        qflow = min(max( ...
            flow/cfg.nominalMassFlow,0),1);

        clearance = max( ...
            h+nozzle(3)-0.04,0);

        %% ENGINE SHUTDOWN

        if ~cfg.showExhaust || ...
           ~on || ...
           u<1e-5 || ...
           clearance<0.02

            set(plume,'Visible','off');

            particles.Visible = 'off';

            return

        end

        %% THRUST-DEPENDENT PLUME

        flicker = 1 + ...
            0.025*sin(2*pi*13*t);

        len = 22*u^0.7*flicker;

        widths = [1 0.7 0.42 0.2];

        lengths = [1 0.88 0.68 0.36];

        opacity = [0.16 0.25 0.45 0.9];

        for k = 1:4

            d = S*min( ...
                len*lengths(k),clearance);

            r = (0.12+0.36*widths(k)) + ...
                widths(k)*0.23*d.^0.9;

            r = r.*(1+0.025*sin( ...
                6*TH+12*S-20*t));

            alpha = min(1, ...
                opacity(k)*u^0.55* ...
                cfg.exhaustIntensity* ...
                (1-S).^1.7);

            if norm(exhaustDir-[0;0;-1]) < 1e-12
                plumeX = nozzle(1)+r.*cos(TH);
                plumeY = nozzle(2)+r.*sin(TH);
                plumeZ = nozzle(3)-d;
            else
                side = cross(exhaustDir,[0;0;1]);
                if norm(side) < 1e-8
                    side = cross(exhaustDir,[1;0;0]);
                end
                side = side/norm(side);
                binormal = cross(exhaustDir,side);
                radial = r.*cos(TH);
                tangential = r.*sin(TH);
                plumeX = nozzle(1)+exhaustDir(1)*d ...
                    +side(1)*radial+binormal(1)*tangential;
                plumeY = nozzle(2)+exhaustDir(2)*d ...
                    +side(2)*radial+binormal(2)*tangential;
                plumeZ = nozzle(3)+exhaustDir(3)*d ...
                    +side(3)*radial+binormal(3)*tangential;
            end

            set(plume(k), ...
                'XData',plumeX, ...
                'YData',plumeY, ...
                'ZData',plumeZ, ...
                'AlphaData',alpha, ...
                'Visible','on');

        end

        %% MASS-FLOW-DEPENDENT PARTICLES

        n = round(N*qflow);

        if cfg.showExhaustParticles && n>0 && ...
                norm(requestedDir-[0;0;-1]) < 1e-12

            i = 1:n;

            q = mod( ...
                phase(i)+ ...
                t*speed(i)*(1.2+2*u),1);

            d = q*min(len,clearance);

            spread = ...
                (0.35+0.17*d).*rad(i);

            set(particles, ...
                'XData',nozzle(1)+ ...
                    spread.*cos(angle(i)), ...
                'YData',nozzle(2)+ ...
                    spread.*sin(angle(i)), ...
                'ZData',h+nozzle(3)-d, ...
                'SizeData',3+12*(1-q)*u, ...
                'Visible','on');

        else

            particles.Visible = 'off';

        end

    end

end