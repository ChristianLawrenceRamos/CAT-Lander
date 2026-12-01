function R = CAT_RigidSimulate(P)
% CAT_RIGIDSIMULATE V3.0
% Event-driven six-degree-of-freedom landing.
% Separate from the planar and 1-D solvers.

x0 = P.rigid.x0(:);
health = P.engine.nominalHealth;
detect = P.rigid.failureEnabled;

options = odeset( ...
    'RelTol',1e-7, ...
    'AbsTol',1e-8, ...
    'MaxStep',P.sim.dt, ...
    'Events',@(t,x) rigidEvents(t,x,P,detect));

[t,X,te,Xe,ie] = ode45( ...
    @(t,x) CAT_RigidDynamics(t,x,P,health), ...
    [0 P.sim.maxTime],x0,options);

healthHistory = health*ones(numel(t),1);
failure = false;
failTime = NaN;

if ~isempty(ie)
    fail = find(ie == 3,1,'first');
else
    fail = [];
end

if detect && ~isempty(fail)

    failure = true;
    failTime = te(fail);
    xf = Xe(fail,:)';
    terminal = any(ie == 1) || any(ie == 2);

    if failTime < P.sim.maxTime && ~terminal

        health2 = P.rigid.healthAfter;

        options2 = odeset( ...
            'RelTol',1e-7, ...
            'AbsTol',1e-8, ...
            'MaxStep',P.sim.dt, ...
            'Events',@(t,x) rigidEvents(t,x,P,false));

        [t2,X2,te2,Xe2,ie2] = ode45( ...
            @(t,x) CAT_RigidDynamics(t,x,P,health2), ...
            [failTime P.sim.maxTime],xf,options2);

        t = [t;t2(2:end)];
        X = [X;X2(2:end,:)];
        healthHistory = [healthHistory; health2*ones(numel(t2)-1,1)];
        te = [te;te2];
        Xe = [Xe;Xe2];
        ie = [ie;ie2];

    end

end

R.time = t;
R.x = X(:,1);
R.y = X(:,2);
R.altitude = X(:,3);
R.vx = X(:,4);
R.vy = X(:,5);
R.velocity = X(:,6);
R.phi = X(:,7);
R.theta = X(:,8);
R.psi = X(:,9);
R.mass = X(:,13);
R.fuel = max(R.mass-P.vehicle.dryMass,0);
R.engineHealth = healthHistory;
R.eventID = ie;
R.touchdown = ~isempty(ie) && any(ie == 1);
R.fuelDepleted = ~isempty(ie) && any(ie == 2);
R.failure.occurred = failure;
R.failure.time = failTime;

R.metrics.flightTime = t(end);
R.metrics.finalVelocity = R.velocity(end);
R.metrics.finalX = R.x(end);
R.metrics.finalY = R.y(end);
R.metrics.finalMiss = hypot(R.x(end),R.y(end));
R.metrics.finalPitchDeg = R.theta(end)*180/pi;
R.metrics.finalRollDeg = R.phi(end)*180/pi;
R.metrics.maxPitchDeg = max(abs(R.theta))*180/pi;
R.metrics.maxRollDeg = max(abs(R.phi))*180/pi;
R.metrics.fuelUsed = x0(13)-R.mass(end);
R.metrics.fuelRemaining = R.fuel(end);
R.metrics.safeTouchdown = R.touchdown && ...
    abs(R.velocity(end)) <= P.requirements.maxTouchdownSpeed;
R.metrics.reserveSatisfied = R.fuel(end) >= ...
    P.requirements.minPropellant;
R.metrics.insideCorridor = ...
    R.metrics.finalMiss <= P.rigid.maxMiss && ...
    R.metrics.maxPitchDeg <= 8 && ...
    R.metrics.maxRollDeg <= 8;
R.metrics.missionSuccess = R.metrics.safeTouchdown && ...
    R.metrics.reserveSatisfied && R.metrics.insideCorridor;

end

function [value,isterminal,direction] = ...
    rigidEvents(~,x,P,detect)

value = [
    x(3)-P.env.surfaceAltitude
    x(13)-P.vehicle.dryMass
];
isterminal = [1;1];
direction = [-1;-1];

if detect
    value(3,1) = x(3)-P.rigid.failureAltitude;
    isterminal(3,1) = 1;
    direction(3,1) = -1;
end

end
