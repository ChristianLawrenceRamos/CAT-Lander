function R = CAT_PlanarSimulate(P)
% CAT_PLANARSIMULATE V2.0
% Event-driven planar landing simulation.
% The one-dimensional solver is not called.

x0 = P.planar.x0(:);
health = P.engine.nominalHealth;
detect = P.planar.failureEnabled;

options = odeset( ...
    'RelTol',1e-8, ...
    'AbsTol',1e-9, ...
    'MaxStep',P.sim.dt, ...
    'Events',@(t,x) planarEvents(t,x,P,detect));

[t,X,te,Xe,ie] = ode45( ...
    @(t,x) CAT_PlanarDynamics(t,x,P,health), ...
    [0 P.sim.maxTime],x0,options);

healthHistory = health*ones(size(t));
failure = false;
failTime = NaN;
failState = nan(8,1);

fail = [];

if ~isempty(ie)
    fail = find(ie == 3,1,'first');
end

if detect && ~isempty(fail)

    failure = true;
    failTime = te(fail);
    failState = Xe(fail,:)';

    terminal = any(ie == 1) || any(ie == 2);

    if failTime < P.sim.maxTime && ~terminal

        P2 = P;
        P2.planar.gimbalLimit = P.planar.gimbalLimitAfter;
        P2.planar.lockGimbal = P.planar.lockAfter;
        health2 = P.planar.healthAfter;

        options2 = odeset( ...
            'RelTol',1e-8, ...
            'AbsTol',1e-9, ...
            'MaxStep',P.sim.dt, ...
            'Events',@(t,x) planarEvents(t,x,P2,false));

        [t2,X2,te2,Xe2,ie2] = ode45( ...
            @(t,x) CAT_PlanarDynamics(t,x,P2,health2), ...
            [failTime P.sim.maxTime],failState,options2);

        t = [t;t2(2:end)];
        X = [X;X2(2:end,:)];
        healthHistory = [
            healthHistory
            health2*ones(numel(t2)-1,1)
        ];

        te = [te;te2];
        Xe = [Xe;Xe2];
        ie = [ie;ie2];

    end

end

N = numel(t);
thrust = zeros(N,1);
throttle = zeros(N,1);
massFlow = zeros(N,1);
saturated = false(N,1);
deltaCommand = zeros(N,1);
gamma = zeros(N,1);
available = zeros(N,1);

for k = 1:N

    [~,info] = CAT_PlanarDynamics( ...
        t(k),X(k,:)',Pmode(P,t(k),failure,failTime), ...
        healthHistory(k));

    thrust(k) = info.thrust;
    throttle(k) = info.throttle;
    massFlow(k) = info.massFlow;
    saturated(k) = info.saturated;
    deltaCommand(k) = info.deltaCommand;
    gamma(k) = info.gamma;
    available(k) = info.availableThrust;

end

R.time = t;
R.x = X(:,1);
R.vx = X(:,2);
R.altitude = X(:,3);
R.velocity = X(:,4);
R.theta = X(:,5);
R.pitchRate = X(:,6);
R.mass = X(:,7);
R.gimbal = X(:,8);
R.fuel = max(R.mass-P.vehicle.dryMass,0);
R.thrust = thrust;
R.throttle = throttle;
R.massFlow = massFlow;
R.saturated = saturated;
R.deltaCommand = deltaCommand;
R.gamma = gamma;
R.availableThrust = available;
R.engineHealth = healthHistory;
R.eventTime = te;
R.eventState = Xe;
R.eventID = ie;

R.touchdown = ~isempty(ie) && any(ie == 1);
R.fuelDepleted = ~isempty(ie) && any(ie == 2);

R.failure.occurred = failure;
R.failure.time = failTime;
R.failure.state = failState;

R.metrics.flightTime = t(end);
R.metrics.finalAltitude = R.altitude(end);
R.metrics.finalVelocity = R.velocity(end);
R.metrics.finalDownrange = R.x(end);
R.metrics.finalPitchDeg = R.theta(end)*180/pi;
R.metrics.maxPitchDeg = max(abs(R.theta))*180/pi;
R.metrics.maxGimbalDeg = max(abs(R.gimbal))*180/pi;
R.metrics.maxMiss = max(abs(R.x));
R.metrics.fuelUsed = x0(7)-R.mass(end);
R.metrics.fuelRemaining = R.fuel(end);
R.metrics.peakThrottle = max(throttle);
R.metrics.saturationTime = trapz(t,double(saturated));
R.metrics.safeTouchdown = R.touchdown && ...
    abs(R.velocity(end)) <= P.requirements.maxTouchdownSpeed;
R.metrics.reserveSatisfied = R.fuel(end) >= ...
    P.requirements.minPropellant;
R.metrics.insideCorridor = ...
    abs(R.x(end)) <= P.planar.maxMiss && ...
    abs(R.theta(end))*180/pi <= P.planar.maxPitchDeg;
R.metrics.missionSuccess = ...
    R.metrics.safeTouchdown && ...
    R.metrics.reserveSatisfied && ...
    R.metrics.insideCorridor;

end

function Pnow = Pmode(P,time,failure,failTime)

Pnow = P;

if failure && time > failTime
    Pnow.planar.gimbalLimit = P.planar.gimbalLimitAfter;
    Pnow.planar.lockGimbal = P.planar.lockAfter;
end

end

function [value,isterminal,direction] = ...
    planarEvents(~,x,P,detect)

value = [
    x(3)-P.env.surfaceAltitude
    x(7)-P.vehicle.dryMass
];

isterminal = [1;1];
direction = [-1;-1];

if detect

    value(3,1) = x(3)-P.planar.failureAltitude;
    isterminal(3,1) = 1;
    direction(3,1) = -1;

end

end
