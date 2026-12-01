
function CAT_Analysis(R,P)
% CAT-LANDER V1.0
% Engineering analysis and visualization

M = R.metrics;

%% 1. COMMAND WINDOW RESULTS

fprintf('\n');
fprintf('========================================\n');
fprintf('       CASE 1: NOMINAL LUNAR DESCENT\n');
fprintf('========================================\n');

fprintf('\nFLIGHT RESULTS\n');

fprintf('Termination:       %s\n', R.status);
fprintf('Flight time:       %.3f s\n', M.flightTime);
fprintf('Final altitude:    %.4f m\n', M.finalAltitude);
fprintf('Final velocity:    %.4f m/s\n', M.finalVelocity);
fprintf('Final mass:        %.2f kg\n', M.finalMass);

fprintf('\nPROPELLANT PERFORMANCE\n');

fprintf('Initial fuel:      %.2f kg\n', ...
    P.vehicle.propellantMass);

fprintf('Fuel consumed:     %.2f kg\n', M.fuelUsed);
fprintf('Fuel remaining:    %.2f kg\n', M.fuelRemaining);

fprintf('Fuel remaining:    %.2f %%\n', ...
    M.fuelRemainingPercent);

fprintf('Required reserve:  %.2f kg\n', ...
    P.requirements.minPropellant);

fprintf('Reserve margin:    %.2f kg\n', ...
    M.fuelRemaining - P.requirements.minPropellant);

fprintf('Delivered delta-V: %.2f m/s\n', ...
    M.deliveredDeltaV);

fprintf('\nPROPULSION AND CONTROL\n');

fprintf('Peak thrust:       %.2f kN\n', ...
    M.peakThrust/1000);

fprintf('Peak throttle:     %.2f %%\n', ...
    M.peakThrottle*100);

fprintf('Peak net accel:    %.4f m/s^2\n', ...
    M.peakAcceleration);

fprintf('Peak load factor:  %.4f g0\n', ...
    M.peakLoadFactor);

fprintf('Peak velocity err: %.4f m/s\n', ...
    M.peakVelocityError);

fprintf('Saturation time:   %.4f s\n', ...
    M.saturationTime);

%% 2. MISSION ACCEPTANCE CRITERIA

fprintf('\n========================================\n');
fprintf('MISSION ACCEPTANCE CRITERIA\n');
fprintf('========================================\n');

if M.safeTouchdown
    fprintf('Safe touchdown:    PASS\n');
else
    fprintf('Safe touchdown:    FAIL\n');
end

if M.reserveSatisfied
    fprintf('Propellant reserve: PASS\n');
else
    fprintf('Propellant reserve: FAIL\n');
end

if M.missionSuccess
    fprintf('\nCASE 1 RESULT: SUCCESS\n');
else
    fprintf('\nCASE 1 RESULT: FAILURE\n');
end

fprintf('========================================\n');

%% 3. ENGINEERING PLOT SETTINGS

bg = [0.07 0.09 0.13];
panel = [0.10 0.13 0.18];

cyan = [0.20 0.80 1.00];
green = [0.25 0.90 0.55];
orange = [1.00 0.65 0.20];
red = [1.00 0.30 0.35];
white = [0.90 0.93 0.97];

figure( ...
    'Name','CAT-Lander | Case 1 Engineering Analysis', ...
    'Color',bg, ...
    'Position',[80 80 1400 850]);

L = tiledlayout(3,2, ...
    'TileSpacing','compact', ...
    'Padding','compact');

title(L, ...
    'CAT-LANDER | CASE 1 - NOMINAL LUNAR DESCENT', ...
    'Color',white, ...
    'FontSize',18, ...
    'FontWeight','bold');

%% 4. ALTITUDE HISTORY

nexttile;

plot(R.time,R.altitude, ...
    'Color',cyan,'LineWidth',2);

title('Altitude History');
xlabel('Time [s]');
ylabel('Altitude [m]');

%% 5. VELOCITY TRACKING

nexttile;

plot(R.time,R.velocity, ...
    'Color',cyan,'LineWidth',2);

hold on;

plot(R.time,R.referenceVelocity,'--', ...
    'Color',orange,'LineWidth',1.5);

yline(-P.requirements.maxTouchdownSpeed, ...
    ':','Touchdown limit','Color',red);

title('Vertical Velocity Tracking');
xlabel('Time [s]');
ylabel('Velocity [m/s]');

legend('Actual','Reference', ...
    'TextColor',white, ...
    'Color',panel, ...
    'Location','best');

%% 6. ENGINE THRUST

nexttile;

plot(R.time,R.thrust/1000, ...
    'Color',orange,'LineWidth',2);

hold on;

yline(P.engine.maxThrust/1000, ...
    '--','Maximum thrust','Color',red);

title('Engine Thrust');
xlabel('Time [s]');
ylabel('Thrust [kN]');

%% 7. PROPELLANT HISTORY

nexttile;

plot(R.time,R.fuel, ...
    'Color',green,'LineWidth',2);

hold on;

yline(P.requirements.minPropellant, ...
    '--','Required reserve','Color',red);

title('Remaining Propellant');
xlabel('Time [s]');
ylabel('Propellant [kg]');

%% 8. THROTTLE HISTORY

nexttile;

plot(R.time,100*R.throttle, ...
    'Color',cyan,'LineWidth',2);

hold on;

yline(100*P.engine.minThrottle, ...
    '--','Minimum operating throttle','Color',orange);

yline(100*P.engine.maxThrottle, ...
    '--','Maximum throttle','Color',red);

ylim([0 110]);

title('Engine Throttle');
xlabel('Time [s]');
ylabel('Throttle [%]');

%% 9. DESCENT PHASE PORTRAIT

nexttile;

plot(R.altitude,R.velocity, ...
    'Color',cyan,'LineWidth',2);

hold on;

plot(R.altitude,R.referenceVelocity,'--', ...
    'Color',orange,'LineWidth',1.5);

plot(R.altitude(1),R.velocity(1),'o', ...
    'MarkerFaceColor',orange, ...
    'MarkerEdgeColor',orange, ...
    'MarkerSize',8);

plot(R.altitude(end),R.velocity(end),'o', ...
    'MarkerFaceColor',green, ...
    'MarkerEdgeColor',green, ...
    'MarkerSize',8);

set(gca,'XDir','reverse');

title('Descent Phase Portrait');
xlabel('Altitude [m]');
ylabel('Vertical velocity [m/s]');

%% 10. APPLY COMMON PLOT FORMATTING

ax = findall(gcf,'Type','axes');

for k = 1:length(ax)

    set(ax(k), ...
        'Color',panel, ...
        'XColor',white, ...
        'YColor',white, ...
        'GridColor',white, ...
        'GridAlpha',0.12, ...
        'FontSize',11, ...
        'LineWidth',1);

    grid(ax(k),'on');

    ax(k).Title.Color = white;
    ax(k).XLabel.Color = white;
    ax(k).YLabel.Color = white;

end

end
