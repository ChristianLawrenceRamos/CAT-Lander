function H = CAT_Telemetry(parent)
% CAT_TELEMETRY V3.3 Phase 1
% Flight / propulsion panel with total + LOX/LH2 bars and durability.

bg = [0.045 0.065 0.090];
card = [0.075 0.100 0.135];
primary = [0.88 0.94 0.98];
secondary = [0.48 0.60 0.70];
cyan = [0.25 0.85 0.95];
green = [0.30 0.90 0.55];

ax = axes('Parent',parent, ...
    'Units','normalized', ...
    'Position',[0.03 0.01 0.94 0.98], ...
    'Color',bg, ...
    'XLim',[0 1], ...
    'YLim',[0 1], ...
    'Visible','off');
hold(ax,'on');
H.ax = ax;

label(0.02,0.985,'CAT-LANDER',primary,12);
H.scenario = label(0.02,0.958,'SCENARIO',secondary,7);
H.phase = label(0.02,0.934,'INITIALIZING',cyan,8);

H.time = metric(0.02,0.880,0.46,'MISSION TIME','s');
H.altitude = metric(0.52,0.880,0.46,'ALTITUDE','m');
H.velocity = metric(0.02,0.828,0.46,'VERTICAL VEL.','m/s');
H.horizontal = metric(0.52,0.828,0.46,'HORIZ. SPEED','m/s');
H.miss = metric(0.02,0.776,0.46,'TARGET MISS','m');
H.acceleration = metric(0.52,0.776,0.46,'NET ACCEL.','m/s2');
H.pitch = metric(0.02,0.724,0.30,'PITCH','deg');
H.roll = metric(0.34,0.724,0.30,'ROLL','deg');
H.yaw = metric(0.66,0.724,0.32,'YAW','deg');
H.rates = metric(0.02,0.672,0.96,'P / Q / R','deg/s');
H.gimbalActual = metric(0.02,0.620,0.46,'GIMBAL ACTUAL','deg');
H.gimbalCommand = metric(0.52,0.620,0.46,'GIMBAL CMD','deg');
H.gimbalMode = label(0.02,0.592,'GIMBAL MODE',secondary,7);
H.thrust = metric(0.02,0.540,0.46,'DELIVERED','kN');
H.available = metric(0.52,0.540,0.46,'AVAILABLE','kN');
H.nominal = metric(0.02,0.488,0.46,'O/F 5.5 BASE','kN');
H.health = metric(0.52,0.488,0.46,'ENG. HEALTH','%');
H.raw = metric(0.02,0.436,0.46,'RAW DEMAND','%');
H.utilization = metric(0.52,0.436,0.46,'THR/AVAIL','%');
H.fuel = metric(0.02,0.384,0.46,'PROPELLANT','kg');
H.reserve = metric(0.52,0.384,0.46,'RESERVE MARGIN','kg');
H.mass = metric(0.02,0.332,0.46,'VEHICLE MASS','kg');
H.flow = metric(0.52,0.332,0.46,'MASS FLOW','kg/s');

H.tw = label(0.02,0.312,'T/W',secondary,7);
H.used = label(0.28,0.312,'USED',secondary,7);
H.speciesFlow = label(0.52,0.312,'',secondary,6);
H.engine = label(0.02,0.292,'ENGINE',cyan,7);
H.saturation = label(0.02,0.274,'LIMITS',green,7);
H.event = label(0.02,0.256,'NO EVENT',secondary,7);
H.touchdown = label(0.02,0.238,'IN FLIGHT',cyan,7);
H.pathLabel = label(0.02,0.220,'PATH',secondary,6);
H.durability = label(0.02,0.202,'LANDER DURABILITY 10/10',cyan,7);

label(0.02,0.168,'ACTUAL THROTTLE',secondary,6);
H.throttleText = label(0.96,0.168,'0%',cyan,7);
H.throttleText.HorizontalAlignment = 'right';
rectangle(ax,'Position',[0.02 0.152 0.96 0.012], ...
    'FaceColor',[0.12 0.16 0.21],'EdgeColor','none');
H.throttleBar = rectangle(ax,'Position',[0.02 0.152 0.001 0.012], ...
    'FaceColor',cyan,'EdgeColor','none');

% Propellant bars moved to the main-viewport Propellant HUD.
H.fuelText = label(0.02,0.130,' ',secondary,6); H.fuelText.Visible = 'off';
H.fuelBar = rectangle(ax,'Position',[0 0 0.001 0.001],'FaceColor',green,'EdgeColor','none','Visible','off');
H.loxText = label(0.02,0.130,' ',secondary,6); H.loxText.Visible = 'off';
H.lh2Text = label(0.02,0.130,' ',secondary,6); H.lh2Text.Visible = 'off';
H.loxBar = rectangle(ax,'Position',[0 0 0.001 0.001],'FaceColor',[0.35 0.55 0.95],'EdgeColor','none','Visible','off');
H.lh2Bar = rectangle(ax,'Position',[0 0 0.001 0.001],'FaceColor',[0.95 0.55 0.40],'EdgeColor','none','Visible','off');

H.finalVertical = label(0.02,0.118,'VERTICAL: PENDING',secondary,6);
H.finalAccuracy = label(0.02,0.094,'MISS: PENDING',secondary,6);
H.finalAttitude = label(0.02,0.070,'ATTITUDE: PENDING',secondary,6);
H.finalReserve = label(0.52,0.118,'RESERVE: PENDING',secondary,6);
H.finalMission = label(0.52,0.094,'MISSION: PENDING',secondary,6);
H.status = label(0.02,0.030,'SYSTEM READY',green,6);

    function obj = label(x,y,str,c,fs)
        obj = text(ax,x,y,str, ...
            'Color',c, ...
            'FontSize',fs, ...
            'FontWeight','bold', ...
            'Interpreter','none', ...
            'Clipping','off');
    end

    function obj = metric(x,y,w,str,unit)
        rectangle(ax,'Position',[x y w 0.044], ...
            'FaceColor',card, ...
            'EdgeColor','none', ...
            'Curvature',0.08);
        label(x+0.012,y+0.028,str,secondary,6);
        obj = label(x+0.012,y+0.008,'N/A',primary,8);
        obj.FontName = 'Consolas';
        u = label(x+w-0.012,y+0.008,unit,secondary,6);
        u.HorizontalAlignment = 'right';
    end

end
