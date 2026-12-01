# CAT-Lander changelog

## 2026-11-30 V3.3 academic checkpoint

- Fixed MP4 export dust-handle collision (`dustFX`), hardened export, registry scenario identity, health-aware event ID 3 labels, `CAT_Launch`, Cases 5–6 recovered histories.
- Mission-status logic separates in-flight margins from terminal outcomes; terminal outcome banner added.
- Requirements matrix, reconciliation table, slide assets A01–A13, Case 10 custom lab, Case 11 experimental approach (isolated folder).
- Solvers and archived Case 1–9 numerical campaigns were not overwritten.
- Interactive GUI acceptance remains a manual user checklist item.

## 2026-11-28 V3.2

- Visualization and documentation only. Solver physics, gains, acceptance criteria, and saved numerical campaigns were not rerun and were not edited.
- The empty V3.1 event frames were caused by a 10 km axes box clipping the lander. Tracking cameras now set a local box before the camera, and the top-down view frames the pad and the stored path.
- The plume mesh is parented to the nozzle and drawn along the nozzle axis. Replay assessment labels distinguish a final planar attitude test from a peak rigid attitude test, and a locked nozzle from a nozzle that never reached the stop.
- Added a scenario registry for the saved Cases 1–9 trajectories, a presentation checkbox in `CAT_Animation`, corrected dashboards in `Results\V32_Presentation`, and synchronized comparison stills in `Results\V32_Compare`.
- Event frames 7/7 and replay checks 48/48. The lander is visible in the reviewed cinematic frames. The interactive window was not operated. SHA-256 of the pre-edit manifest still matches for every solver and result file. Six graphics sources differ, as intended.

## 2026-11-28 V3.1

- Preserved the V3.0 rigid solver. `CAT_RigidDynamicsV31` uses a unit thrust direction, `Rx(roll)*Ry(pitch)*ez`.
- Refined the propellant brackets to 1 kg and added the disturbed planar and rigid supplementary cases in new folders.
- Corrected the coast failure-mask class in `CAT_Simulate` after Case 7B indexed a numeric zero. Case 1 regression still passed 10/10 off-tree.
- Case 7B, seed 268, finished 1,000 trials in `Results\Case07B_Stress\`. Mission success 0.629 (Wilson 95% 0.598618 to 0.658394), safe touchdown 0.798, reserve compliance 0.783, depletion 0.050, throttle saturation 0.915. The ranges are a hypothetical uniform box, not measured flight probabilities. A 50-trial pilot preceded the continuation and is not the reported rate. Inputs were not redrawn and the ranges were not changed after the pilot.
- Event-frame screenshots passed 10/10. The tilted plume mesh is built elementwise. The interactive `CAT_Animation` window was not opened.

## 2026-11-28 overnight

### V1.5 replay

- `CAT_Animation.m` was byte-identical to `CAT_Animation_V14.bak` at the start of the night. Failure-aware replay was not present.
- Added `CAT_Replay.m` for case labels, previous-neighbor propulsion interpolation, event text, export names, and the plume-fraction check.
- `CAT_Telemetry.m` now shows delivered thrust, available thrust, health, raw throttle, saturation, the latest event, and safe or unsafe touchdown.
- Scenario menu reads the verified Case 1 regression and Cases 2A–2F without resimulating them.
- Screenshots and MP4 names are case-specific and are written under `Results\Replay\`, not over the verified figures.
- `CAT_Exhaust.m` was not rewritten. The batch check confirms it still scales on delivered thrust.

### V1.6 propellant

- `P.sim.continueAfterDepletion` defaults to false in `CAT_Parameters.m`.
- `CAT_Simulate.m` can append a zero-thrust coast after in-air depletion.
- `CAT_Engine.m` no longer marks a dry engine as throttle-saturated. Case 1 never reaches dry mass, and the Case 1 regression still passes.
- Added `CAT_Case03.m` for 600, 300, and 150 kg loads, plus a 100–1,200 kg sweep.

### V2.0 planar

- Added `CAT_PlanarConfigure.m`, `CAT_PlanarGuidance.m`, `CAT_PlanarDynamics.m`, `CAT_PlanarSimulate.m`, and `CAT_Case_Planar.m`.
- The one-dimensional functions are called for the vertical channel. `CAT_Simulate` itself is not modified by the planar run.
- Nominal planar fuel use matches Case 1 to the recorded 303.578782 kg.

### V3.0 rigid body

- Added `CAT_RigidConfigure.m`, `CAT_RigidGuidance.m`, `CAT_RigidDynamics.m`, `CAT_RigidSimulate.m`, and `CAT_Case_Rigid.m`.
- Corrected the roll moment from `-L F_y` to `+L F_y` so a positive roll error produces a restoring acceleration. Pitch moment was already restoring and was left alone.

### Monte Carlo

- Added `CAT_Case07.m`. Seed 267. Inputs for all 1,000 trials are saved before trial 1. Progress is saved every 20 trials.
- A 25-trial pilot finished first: all successful, saturation fraction 0.64, mean fuel 304.18 kg. The full continuation then ran trials 26–1,000 on those same inputs. The finished study is 1,000/1,000 safe and reserve-compliant, saturation 0.810, mean fuel 303.119 kg. Intervals are in `Results\Case07_MonteCarlo\CAT_Case07_Intervals.csv`.

### Documentation

- Added this set: master project, handoff, roadmap, changelog, verification matrix, assumptions, and the overnight report.

## Not changed

- Case 1 and Case 2 result files.
- The setup backup.
- Windows power settings.
- `CAT_Geometry.m`, `CAT_Terrain.m`, `CAT_Camera.m`, `CAT_Dust.m`, `CAT_Shadow.m`, `CAT_ThrustVector.m`, `CAT_Exhaust.m`, and `CAT_Export.m`.
