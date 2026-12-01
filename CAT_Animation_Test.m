
%% CAT-LANDER FLIGHT SIMULATOR V1.3
% AE 267 - Space Propulsion Systems
%
% Nominal lunar descent with propulsion effects.

clear;
clc;
close all;

%% 1. PLAYBACK SETTINGS

cfg.fps = 30;

cfg.playbackSpeed = 2.0;

%% 2. CAMERA SETTINGS

% 1 = Adaptive cinematic
% 2 = Close tracking
% 3 = Side profile
% 4 = Ground observer
% 5 = Downward camera
% 6 = Mission overview

cfg.cameraMode = 1;

%% 3. SPACECRAFT AND ENVIRONMENT

cfg.enableDetails = true;

cfg.showTrajectory = false;

cfg.showLandingZone = true;

cfg.showIdentification = false;

%% 4. PROPULSION VISUAL EFFECTS

cfg.showExhaust = true;

cfg.showExhaustParticles = true;

cfg.exhaustIntensity = 1.0;

cfg.exhaustParticleCount = 150;

%% 5. LUNAR SURFACE INTERACTION

cfg.showDust = true;

cfg.dustIntensity = 1.0;

cfg.dustParticleCount = 250;

cfg.dustActivationAltitude = 18;

cfg.showShadow = true;

%% 6. VIDEO EXPORT SETTINGS

cfg.exportFPS = 30;

% 0.5 = Slow motion
% 1.0 = Real time
% 2.0 = Double speed
% 5.0 = Five times speed

cfg.exportSpeed = 1.0;

%% 7. LOAD NUMERICAL RESULTS

resultsFile = fullfile( ...
    'Results','CAT_Case01.mat');

if ~isfile(resultsFile)

    error([ ...
        'Case 1 results not found. ' ...
        'Run CAT_Main first.']);

end

load(resultsFile,'R','P');

%% 8. VERIFY REQUIRED FILES

requiredFiles = {
    'CAT_Animation.m'
    'CAT_Camera.m'
    'CAT_Telemetry.m'
    'CAT_Terrain.m'
    'CAT_Geometry.m'
    'CAT_Exhaust.m'
    'CAT_Dust.m'
    'CAT_Shadow.m'
    'CAT_Export.m'
};

if cfg.enableDetails

    requiredFiles{end+1} = ...
        'CAT_Geometry_Details.m';

end

for k = 1:numel(requiredFiles)

    assert(exist(requiredFiles{k},'file')==2, ...
        'Missing required file: %s', ...
        requiredFiles{k});

end

%% 9. PRINT SIMULATION SUMMARY

fprintf('\n');
fprintf('========================================\n');
fprintf(' CAT-LANDER FLIGHT SIMULATOR V1.3\n');
fprintf('========================================\n');

fprintf('Case:               01 - Nominal\n');

fprintf('Initial altitude:   %.2f m\n', ...
    R.altitude(1));

fprintf('Initial velocity:   %.2f m/s\n', ...
    R.velocity(1));

fprintf('Initial mass:       %.2f kg\n', ...
    R.mass(1));

fprintf('Flight duration:    %.3f s\n', ...
    R.metrics.flightTime);

fprintf('Touchdown velocity: %.3f m/s\n', ...
    R.metrics.finalVelocity);

fprintf('Fuel remaining:     %.2f kg\n', ...
    R.metrics.fuelRemaining);

fprintf('\nVISUAL EFFECTS\n');

fprintf('Exhaust enabled:    %d\n', ...
    cfg.showExhaust);

fprintf('Exhaust particles:  %d\n', ...
    cfg.exhaustParticleCount);

fprintf('Dust enabled:       %d\n', ...
    cfg.showDust);

fprintf('Dust particles:     %d\n', ...
    cfg.dustParticleCount);

fprintf('Shadow enabled:     %d\n', ...
    cfg.showShadow);

fprintf('\nVIDEO EXPORT\n');

fprintf('Frame rate:         %.0f FPS\n', ...
    cfg.exportFPS);

fprintf('Playback speed:     %.2fx\n', ...
    cfg.exportSpeed);

fprintf('========================================\n\n');

%% 10. LAUNCH FLIGHT SIMULATOR

CAT_Animation(R,P,cfg);
