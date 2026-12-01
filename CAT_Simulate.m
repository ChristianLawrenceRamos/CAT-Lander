
function R = CAT_Simulate(P)
% CAT-LANDER V1.5
% AE 267 - Space Propulsion Systems
% Event-driven numerical trajectory integration
%
% Case 1: Nominal lunar descent
% Case 2: Permanent partial thrust failure
%
% Event IDs:
% 1 = Lunar surface contact
% 2 = Propellant depletion
% 3 = Propulsion failure activation

%% 1. INITIAL STATE

x0 = [
    P.initial.altitude;
    P.initial.velocity;
    P.initial.mass
];

nominalHealth = P.engine.nominalHealth;

failureEnabled = P.failure.enabled;

%% 2. VALIDATE FAILURE CONFIGURATION

if failureEnabled

    validateattributes(P.failure.thrustLoss, ...
        {'numeric'}, ...
        {'scalar','real','finite','>=',0,'<=',1});

    validateattributes(P.failure.triggerAltitude, ...
        {'numeric'}, ...
        {'scalar','real','finite', ...
        '>',P.env.surfaceAltitude, ...
        '<',P.initial.altitude});

    assert(P.failure.permanent, ...
        'V1.5 requires permanent degradation.');

end

% Recalculate derived failure values at runtime.
% This prevents stale values during batch experiments.

healthAfter = 1-P.failure.thrustLoss;

%% 3. INITIALIZE FAILURE RECORD

R.failure.enabled = failureEnabled;
R.failure.occurred = false;
R.failure.time = NaN;
R.failure.altitude = NaN;
R.failure.velocity = NaN;
R.failure.mass = NaN;

R.failure.triggerAltitude = ...
    P.failure.triggerAltitude;

R.failure.configuredThrustLoss = ...
    P.failure.thrustLoss;

R.failure.healthBefore = nominalHealth;
R.failure.healthAfter = healthAfter;

R.failure.availableThrustBefore = ...
    nominalHealth*P.engine.maxThrust;

R.failure.availableThrustAfter = ...
    healthAfter*P.engine.maxThrust;

%% 4. SOLVER SETTINGS

options1 = odeset( ...
    'RelTol',1e-8, ...
    'AbsTol',1e-9, ...
    'MaxStep',P.sim.dt, ...
    'Events',@(t,x) ...
    flightEvents(t,x,P,failureEnabled));

%% 5. SEGMENT 1: NOMINAL DESCENT

[t1,X1,te1,Xe1,ie1] = ode45( ...
    @(t,x) closedLoopDynamics( ...
    t,x,P,nominalHealth), ...
    [0 P.sim.maxTime], ...
    x0,options1);

t = t1;
X = X1;

te = te1;
Xe = Xe1;
ie = ie1;

healthHistory = ...
    nominalHealth*ones(length(t1),1);

failureHistory = false(length(t1),1);

segmentHistory = ones(length(t1),1);

%% 6. DETECT PROPULSION FAILURE

failureIndex = find(ie1 == 3,1,'first');

if failureEnabled && ~isempty(failureIndex)

    R.failure.occurred = true;

    tf = te1(failureIndex);

    xf = Xe1(failureIndex,:)';

    R.failure.time = tf;
    R.failure.altitude = xf(1);
    R.failure.velocity = xf(2);
    R.failure.mass = xf(3);

    %% 7. SEGMENT 2: DEGRADED DESCENT

    % Disable the failure event after activation.
    % Engine health remains permanently degraded.

    options2 = odeset( ...
        'RelTol',1e-8, ...
        'AbsTol',1e-9, ...
        'MaxStep',P.sim.dt, ...
        'Events',@(t,x) ...
        flightEvents(t,x,P,false));

    terminalAtFailure = ...
        any(ie1 == 1) || any(ie1 == 2);

    if tf < P.sim.maxTime && ~terminalAtFailure

        [t2,X2,te2,Xe2,ie2] = ode45( ...
            @(t,x) closedLoopDynamics( ...
            t,x,P,healthAfter), ...
            [tf P.sim.maxTime], ...
            xf,options2);

        %% 8. COMBINE INTEGRATION SEGMENTS

        % Retain both sides of the failure event
        % temporarily for numerical integration.

        tFull = [t1;t2];
        XFull = [X1;X2];

        healthFull = [
            nominalHealth*ones(length(t1),1);
            healthAfter*ones(length(t2),1)
        ];

        failureFull = [
            false(length(t1),1);
            true(length(t2),1)
        ];

        segmentFull = [
            ones(length(t1),1);
            2*ones(length(t2),1)
        ];

        % Remove the pre-failure duplicate time.
        % Keep the post-failure state at the event.
        % This provides strictly increasing time
        % for animation and interpolation.

        keep = true(length(tFull),1);
        keep(length(t1)) = false;

        t = tFull(keep);
        X = XFull(keep,:);

        healthHistory = healthFull(keep);
        failureHistory = failureFull(keep);
        segmentHistory = segmentFull(keep);

        te = [te1;te2];
        Xe = [Xe1;Xe2];
        ie = [ie1;ie2];

    else

        healthHistory(end) = healthAfter;
        failureHistory(end) = true;
        segmentHistory(end) = 2;

    end

end

%% 8B. OPTIONAL BALLISTIC COAST

% The powered solver stops at propellant depletion.
% Coast continues that state under lunar gravity
% with zero thrust and frozen mass. It is inactive
% unless P.sim.continueAfterDepletion is true.

R.ballisticCoast.active = false;
R.ballisticCoast.startTime = NaN;
R.ballisticCoast.startAltitude = NaN;
R.ballisticCoast.startVelocity = NaN;
R.ballisticCoast.impactVelocity = NaN;

coastEnabled = isfield(P.sim, ...
    'continueAfterDepletion') && ...
    P.sim.continueAfterDepletion;

depletionIndex = find(ie == 2,1,'first');

if coastEnabled && ~isempty(depletionIndex) && ...
        ~any(ie == 1)

    td = te(depletionIndex);
    xd = Xe(depletionIndex,:)';
    xd(3) = P.vehicle.dryMass;

    R.ballisticCoast.startTime = td;
    R.ballisticCoast.startAltitude = xd(1);
    R.ballisticCoast.startVelocity = xd(2);

    if xd(1) > P.env.surfaceAltitude && ...
            td < P.sim.maxTime

        optionsCoast = odeset( ...
            'RelTol',1e-8, ...
            'AbsTol',1e-9, ...
            'MaxStep',P.sim.dt, ...
            'Events',@(t,x) surfaceEvent(t,x,P));

        [tc,Xc,tec,Xec,iec] = ode45( ...
            @(t,x) coastDynamics(t,x,P), ...
            [td P.sim.maxTime], ...
            xd,optionsCoast);

        if numel(tc) >= 2

            t = [t;tc(2:end)];
            X = [X;Xc(2:end,:)];

            nCoast = numel(tc)-1;

            healthHistory = [
                healthHistory
                healthHistory(end)*ones(nCoast,1)
            ];

            failureHistory = [
                failureHistory
                repmat(logical(failureHistory(end)),nCoast,1)
            ];

            segmentHistory = [
                segmentHistory
                3*ones(nCoast,1)
            ];

            te = [te;tec];
            Xe = [Xe;Xec];
            ie = [ie;iec];

            R.ballisticCoast.active = true;

            if any(iec == 1)
                R.ballisticCoast.impactVelocity = ...
                    Xec(find(iec == 1,1,'first'),2);
            end

        end

    end

end

%% 9. STORE STATE HISTORY

R.time = t;
R.altitude = X(:,1);
R.velocity = X(:,2);
R.mass = X(:,3);

R.fuel = max( ...
    R.mass-P.vehicle.dryMass,0);

R.eventTime = te;
R.eventState = Xe;
R.eventID = ie;

R.engineHealth = healthHistory;
R.failureActive = failureHistory;
R.segment = segmentHistory;

%% 10. INITIALIZE TELEMETRY

N = length(t);

R.throttle = zeros(N,1);
R.thrust = zeros(N,1);
R.acceleration = zeros(N,1);
R.referenceVelocity = zeros(N,1);
R.velocityError = zeros(N,1);
R.massFlow = zeros(N,1);
R.thrustToWeight = zeros(N,1);
R.loadFactor = zeros(N,1);
R.saturated = false(N,1);
R.phase = strings(N,1);

% New V1.5 telemetry

R.availableThrust = zeros(N,1);
R.nominalThrust = zeros(N,1);
R.commandedThrust = zeros(N,1);
R.rawThrottle = zeros(N,1);
R.thrustDeficit = zeros(N,1);
R.thrustLoss = zeros(N,1);
R.engineOn = false(N,1);
R.engineStatus = strings(N,1);
R.thrustDemandSatisfied = false(N,1);

%% 11. RECONSTRUCT GUIDANCE TELEMETRY

for k = 1:N

    x = X(k,:)';

    health = healthHistory(k);

    [throttle,G] = CAT_Guidance( ...
        t(k),x,P,health);

    [dx,E] = CAT_Dynamics( ...
        t(k),x,P,throttle,health);

    R.throttle(k) = throttle;
    R.thrust(k) = E.actualThrust;
    R.acceleration(k) = dx(2);

    R.referenceVelocity(k) = ...
        G.referenceVelocity;

    R.velocityError(k) = ...
        G.velocityError;

    R.massFlow(k) = E.massFlow;

    R.thrustToWeight(k) = ...
        E.thrustToWeight;

    R.loadFactor(k) = ...
        R.thrust(k)/(R.mass(k)*P.env.g0);

    R.saturated(k) = G.saturated;

    R.phase(k) = string(G.phase);

    % New V1.5 telemetry

    R.availableThrust(k) = ...
        E.availableThrust;

    R.nominalThrust(k) = ...
        E.nominalThrust;

    R.commandedThrust(k) = ...
        G.commandedThrust;

    R.rawThrottle(k) = ...
        G.rawThrottle;

    R.thrustDeficit(k) = ...
        G.thrustDeficit;

    R.thrustLoss(k) = E.thrustLoss;

    R.engineOn(k) = E.engineOn;

    R.engineStatus(k) = string(E.status);

    R.thrustDemandSatisfied(k) = ...
        G.thrustDemandSatisfied;

end

%% 12. FLIGHT TERMINATION STATUS

R.touchdown = any(ie == 1);

R.fuelDepleted = any(ie == 2);

if R.touchdown

    R.status = 'TOUCHDOWN';

elseif R.fuelDepleted

    R.status = 'PROPELLANT DEPLETED';

else

    R.status = 'SIMULATION TIMEOUT';

end

%% 13. PERFORMANCE METRICS

R.metrics.flightTime = t(end);

R.metrics.finalAltitude = R.altitude(end);

R.metrics.finalVelocity = R.velocity(end);

R.metrics.finalMass = R.mass(end);

R.metrics.fuelUsed = ...
    x0(3)-R.mass(end);

R.metrics.fuelRemaining = R.fuel(end);

R.metrics.fuelRemainingPercent = ...
    100*R.fuel(end)/P.vehicle.propellantMass;

R.metrics.peakThrust = max(R.thrust);

R.metrics.peakThrottle = max(R.throttle);

R.metrics.peakAcceleration = ...
    max(abs(R.acceleration));

R.metrics.peakLoadFactor = ...
    max(R.loadFactor);

R.metrics.peakVelocityError = ...
    max(abs(R.velocityError));

R.metrics.saturationTime = ...
    trapz(t,double(R.saturated));

R.metrics.deliveredDeltaV = ...
    P.engine.exhaustVelocity* ...
    log(x0(3)/R.mass(end));

%% 14. FAILURE PERFORMANCE METRICS

R.metrics.failureOccurred = ...
    R.failure.occurred;

R.metrics.failureTime = R.failure.time;

R.metrics.failureAltitude = ...
    R.failure.altitude;

R.metrics.minimumEngineHealth = ...
    min(R.engineHealth);

R.metrics.minimumAvailableThrust = ...
    min(R.availableThrust);

R.metrics.peakThrustDeficit = ...
    max(R.thrustDeficit);

R.metrics.peakRawThrottle = ...
    max(R.rawThrottle);

R.metrics.reserveMargin = ...
    R.fuel(end)-P.requirements.minPropellant;

R.metrics.postFailureDuration = 0;

R.metrics.postFailureSaturationTime = 0;

R.metrics.postFailureFuelUsed = 0;

if R.failure.occurred

    idx = logical(R.failureActive);

    R.metrics.postFailureDuration = ...
        t(end)-R.failure.time;

    if any(idx)
        R.metrics.postFailureSaturationTime = ...
            trapz(t(idx),double(R.saturated(idx)));
    end

    R.metrics.postFailureFuelUsed = ...
        R.failure.mass-R.mass(end);

    % Correct total saturation integration
    % across the discontinuous failure event.

    pre = t < R.failure.time;

    tPre = [t(pre);R.failure.time];

    [~,GPre] = CAT_Guidance( ...
        R.failure.time, ...
        [R.failure.altitude; ...
         R.failure.velocity; ...
         R.failure.mass], ...
        P,nominalHealth);

    satPre = [
        double(R.saturated(pre));
        double(GPre.saturated)
    ];

    R.metrics.saturationTime = ...
        trapz(tPre,satPre) + ...
        R.metrics.postFailureSaturationTime;

end

%% 15. ACCEPTANCE CRITERIA

R.metrics.safeTouchdown = ...
    R.touchdown && ...
    abs(R.velocity(end)) <= ...
    P.requirements.maxTouchdownSpeed;

R.metrics.reserveSatisfied = ...
    R.fuel(end) >= ...
    P.requirements.minPropellant;

R.metrics.missionSuccess = ...
    R.metrics.safeTouchdown && ...
    R.metrics.reserveSatisfied;

R.metrics.ballisticCoast = ...
    R.ballisticCoast.active;

end

%% LOCAL FUNCTION: CLOSED-LOOP DYNAMICS

function dx = closedLoopDynamics(t,x,P,health)

throttle = CAT_Guidance(t,x,P,health);

dx = CAT_Dynamics(t,x,P,throttle,health);

end

%% LOCAL FUNCTION: FLIGHT EVENTS

function dx = coastDynamics(~,x,P)

dx = [
    x(2)
    -P.env.gMoon
    0
];

end

function [value,isterminal,direction] = ...
    surfaceEvent(~,x,P)

value = x(1)-P.env.surfaceAltitude;
isterminal = 1;
direction = -1;

end

function [value,isterminal,direction] = ...
    flightEvents(~,x,P,detectFailure)

% Event 1: Lunar surface contact
% Event 2: Propellant depletion
% Event 3: Propulsion failure activation

value = [
    x(1)-P.env.surfaceAltitude;
    x(3)-P.vehicle.dryMass
];

isterminal = [1;1];

direction = [-1;-1];

if detectFailure

    value(end+1,1) = ...
        x(1)-P.failure.triggerAltitude;

    isterminal(end+1,1) = 1;

    direction(end+1,1) = -1;

end

end
