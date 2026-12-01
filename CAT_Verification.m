
function CAT_Verification(P,R)
% CAT-LANDER V1.1
% AE 267 - Space Propulsion Systems
% Numerical verification and conservation checks

fprintf('\n========================================\n');
fprintf('       NUMERICAL VERIFICATION\n');
fprintf('========================================\n');

%% 1. NUMERICAL CONVERGENCE STUDY

stepSizes = [0.10; 0.05; 0.01; 0.005];

N = length(stepSizes);

flightTime = zeros(N,1);
touchdownVelocity = zeros(N,1);
fuelConsumed = zeros(N,1);
touchdownDetected = false(N,1);

fprintf('\nRunning convergence study...\n');

for k = 1:N

    Ptest = P;
    Ptest.sim.dt = stepSizes(k);

    Rtest = CAT_Simulate(Ptest);

    flightTime(k) = Rtest.metrics.flightTime;

    touchdownVelocity(k) = ...
        Rtest.metrics.finalVelocity;

    fuelConsumed(k) = ...
        Rtest.metrics.fuelUsed;

    touchdownDetected(k) = Rtest.touchdown;

end

%% 2. CONVERGENCE ERRORS

timeError = abs(flightTime-flightTime(end));

velocityError = abs( ...
    touchdownVelocity-touchdownVelocity(end));

fuelError = abs(fuelConsumed-fuelConsumed(end));

T = table( ...
    stepSizes, ...
    flightTime, ...
    touchdownVelocity, ...
    fuelConsumed, ...
    timeError, ...
    velocityError, ...
    fuelError, ...
    touchdownDetected);

fprintf('\nCONVERGENCE STUDY RESULTS\n');
disp(T);

% Proposed numerical acceptance tolerances
timeTolerance = 0.001;       % [s]
velocityTolerance = 0.001;   % [m/s]
fuelTolerance = 0.01;        % [kg]

convergencePass = ...
    all(touchdownDetected) && ...
    all(timeError < timeTolerance) && ...
    all(velocityError < velocityTolerance) && ...
    all(fuelError < fuelTolerance);

%% 3. MASS CONSERVATION

integratedFuel = trapz(R.time,R.massFlow);

actualFuel = R.mass(1)-R.mass(end);

massError = abs(integratedFuel-actualFuel);

massPass = massError < 0.01;

fprintf('\nMASS CONSERVATION\n');

fprintf('Integrated mass flow: %.6f kg\n', ...
    integratedFuel);

fprintf('Vehicle mass change:  %.6f kg\n', ...
    actualFuel);

fprintf('Mass balance error:   %.9f kg\n', ...
    massError);

%% 4. DELTA-V CROSS-CHECK

deltaVRocket = ...
    P.engine.exhaustVelocity * ...
    log(R.mass(1)/R.mass(end));

deltaVIntegrated = trapz( ...
    R.time,R.thrust./R.mass);

deltaVError = abs( ...
    deltaVRocket-deltaVIntegrated);

deltaVPass = deltaVError < 0.001;

fprintf('\nDELTA-V VERIFICATION\n');

fprintf('Rocket equation:      %.6f m/s\n', ...
    deltaVRocket);

fprintf('Integrated thrust:    %.6f m/s\n', ...
    deltaVIntegrated);

fprintf('Delta-V error:        %.9f m/s\n', ...
    deltaVError);

%% 5. VELOCITY BALANCE

gravityLoss = P.env.gMoon*R.time(end);

predictedVelocityChange = ...
    deltaVIntegrated-gravityLoss;

actualVelocityChange = ...
    R.velocity(end)-R.velocity(1);

velocityBalanceError = abs( ...
    predictedVelocityChange-actualVelocityChange);

velocityPass = velocityBalanceError < 0.001;

fprintf('\nVELOCITY BALANCE\n');

fprintf('Delivered delta-V:    %.6f m/s\n', ...
    deltaVIntegrated);

fprintf('Gravity loss:         %.6f m/s\n', ...
    gravityLoss);

fprintf('Predicted change:     %.6f m/s\n', ...
    predictedVelocityChange);

fprintf('Actual change:        %.6f m/s\n', ...
    actualVelocityChange);

fprintf('Velocity error:       %.9f m/s\n', ...
    velocityBalanceError);

%% 6. ENGINE OPERATING LIMITS

tol = 1e-8;

validThrottle = ...
    abs(R.throttle) <= tol | ...
    (R.throttle >= P.engine.minThrottle-tol & ...
     R.throttle <= P.engine.maxThrottle+tol);

throttlePass = all(validThrottle);

thrustPass = ...
    all(R.thrust >= -tol) && ...
    all(R.thrust <= P.engine.maxThrust+tol);

fuelPass = ...
    all(R.mass >= P.vehicle.dryMass-tol) && ...
    all(diff(R.mass) <= tol);

%% 7. FINAL VERIFICATION SUMMARY

testNames = [
    "Numerical convergence"
    "Mass conservation"
    "Delta-V consistency"
    "Velocity balance"
    "Throttle operating limits"
    "Thrust operating limits"
    "Propellant mass limits"
];

testResults = [
    convergencePass
    massPass
    deltaVPass
    velocityPass
    throttlePass
    thrustPass
    fuelPass
];

fprintf('\n========================================\n');
fprintf('VERIFICATION SUMMARY\n');
fprintf('========================================\n');

for k = 1:length(testNames)

    if testResults(k)
        status = 'PASS';
    else
        status = 'FAIL';
    end

    fprintf('%-30s %s\n', ...
        char(testNames(k)),status);

end

fprintf('========================================\n');

if all(testResults)

    fprintf('ALL NUMERICAL CHECKS PASSED\n');

else

    fprintf('NUMERICAL VERIFICATION INCOMPLETE\n');

end

fprintf('========================================\n');

%% 8. SAVE VERIFICATION RESULTS

if ~exist('Results','dir')
    mkdir('Results');
end

writetable(T, ...
    fullfile('Results','CAT_Case01_Convergence.csv'));

summary = table(testNames,testResults);

writetable(summary, ...
    fullfile('Results','CAT_Case01_Verification.csv'));

end
