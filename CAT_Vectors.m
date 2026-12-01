function V = CAT_Vectors(ax)
% CAT_VECTORS
% Body axes, stored moment, and commanded gimbal direction.
% Lengths are fixed display lengths, not physical magnitudes.

colors = [0.95 0.35 0.30; 0.30 0.90 0.45; 0.40 0.65 1.00];
names = {'body +x','body +y','body +z'};
axisLine = gobjects(3,1);
axisText = gobjects(3,1);
for k = 1:3
    axisLine(k) = plot3(ax,nan,nan,nan,'Color',colors(k,:), ...
        'LineWidth',1.6,'Clipping','off');
    axisText(k) = text(ax,nan,nan,nan,names{k}, ...
        'Color',colors(k,:),'FontSize',8,'Clipping','off');
end
momentLine = plot3(ax,nan,nan,nan,'Color',[1 0.85 0.25], ...
    'LineWidth',2,'Clipping','off');
momentText = text(ax,nan,nan,nan,'moment (illustrative)', ...
    'Color',[1 0.85 0.25],'FontSize',8,'Clipping','off');
commandLine = plot3(ax,nan,nan,nan,'--','Color',[1 0.55 0.85], ...
    'LineWidth',1.4,'Clipping','off');
commandText = text(ax,nan,nan,nan,'commanded gimbal (illustrative)', ...
    'Color',[1 0.55 0.85],'FontSize',8,'Clipping','off');

V.update = @update;

    function update(Q,showCommand)
        pose = CAT_Replay('pose',Q.x,Q.y,Q.altitude, ...
            Q.phi,Q.theta,Q.psi);
        body = pose(1:3,1:3);
        origin = [Q.x; Q.y; Q.altitude+2.2];
        for i = 1:3
            tip = origin+body(:,i)*6;
            set(axisLine(i),'XData',[origin(1) tip(1)], ...
                'YData',[origin(2) tip(2)], ...
                'ZData',[origin(3) tip(3)]);
            set(axisText(i),'Position',tip.');
        end
        if Q.hasMoment && all(isfinite(Q.moment)) && norm(Q.moment) > 1
            direction = body*Q.moment;
            direction = direction/norm(direction);
            tip = origin+direction*7;
            set(momentLine,'XData',[origin(1) tip(1)], ...
                'YData',[origin(2) tip(2)], ...
                'ZData',[origin(3) tip(3)],'Visible','on');
            set(momentText,'Position',tip.','Visible','on');
        else
            momentLine.Visible = 'off';
            momentText.Visible = 'off';
        end
        if showCommand && Q.hasPitchCommand && isfinite(Q.pitchCommand)
            rollCommand = 0;
            if Q.hasRollCommand && isfinite(Q.rollCommand)
                rollCommand = Q.rollCommand;
            end
            direction = body*CAT_Replay('thrustBody', ...
                Q.pitchCommand,rollCommand);
            tip = origin+direction*8;
            set(commandLine,'XData',[origin(1) tip(1)], ...
                'YData',[origin(2) tip(2)], ...
                'ZData',[origin(3) tip(3)],'Visible','on');
            set(commandText,'Position',tip.','Visible','on');
        else
            commandLine.Visible = 'off';
            commandText.Visible = 'off';
        end
    end

end
