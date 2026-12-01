function V = CAT_ThrustVector(ax,L,cfg)
% CAT_THRUSTVECTOR V1.4
% Engineering force visualization
% CAT-Lander | AE 267
%
% Arrow direction represents upward thrust.
% Arrow length is illustrative.

%% CREATE FORCE VECTOR

a = quiver3(ax, ...
    5,0,0, ...
    0,0,0,0, ...
    'Color',[0.2 0.9 1], ...
    'LineWidth',2, ...
    'MaxHeadSize',0.35, ...
    'Visible','off');

%% CREATE FORCE LABEL

b = text(ax,5,0,0,'', ...
    'Color',[0.2 0.9 1], ...
    'FontWeight','bold', ...
    'FontSize',11, ...
    'Visible','off', ...
    'Clipping','on');

%% RETURN HANDLE

V.update = @update;

%% UPDATE FUNCTION

    function update(h,F,on,origin,direction)

        if ~on || F<=0

            a.Visible = 'off';

            b.Visible = 'off';

            return

        end

        % Length is scaled by the fixed O/F 5.5 baseline (cfg.nominalThrust).
        % The printed value is delivered thrust, the same quantity as the HUD.
        len = 10*F/cfg.nominalThrust;

        if nargin < 5 || isempty(direction)
            z = h+L.nozzlePosition(3);
            base = [5;0;z];
            direction = [0;0;1];
        else
            base = origin(:);
            direction = direction(:);
            direction = direction/max(norm(direction),eps);
        end

        tip = base+direction*len;

        set(a, ...
            'XData',base(1), ...
            'YData',base(2), ...
            'ZData',base(3), ...
            'UData',direction(1)*len, ...
            'VData',direction(2)*len, ...
            'WData',direction(3)*len, ...
            'Visible','on');

        set(b, ...
            'Position',(tip+0.5*direction).', ...
            'String',sprintf('%.2f kN',F/1000), ...
            'Visible','on');

    end

end