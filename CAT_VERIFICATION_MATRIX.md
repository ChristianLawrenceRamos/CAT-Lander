# CAT-Lander verification matrix

Passes below were produced by MATLAB R2026a in batch mode during this session. A failed assert stops the script, so a listed pass was not entered by hand.

## V3.3 academic gate (2026-11-30)

| Check | Result |
|---|---|
| `CAT_V33_Verify` | 17/17 Pass |
| Cases 5–6 recovery compare | 10/10 Pass |
| Requirements matrix generation | Pass (81 rows) |
| Reconciliation (abs vz) Cases 1–3,8–9 | Match within tolerance |
| Batch slide PNG/MP4 generation | Pass (clips have frames) |
| Case 10 custom lab smoke | Pass (isolated `V33_Custom`) |
| Interactive GUI / MP4 button | Not manually verified |

## Preserved baseline

| Check | Result | Where it was run |
|---|---|---|
| Engine unit tests, 10/10 | Pass | Project, before and with the source tree |
| Dynamics unit tests, 10/10 | Pass | Same |
| Guidance unit tests, 10/10 | Pass | Same |
| Case 1 solver regression, 10/10 | Pass after the coast flag was added | `CAT_Lander_Work\Regression_V16`, not the project `Results` folder |
| Case 1 flight time | 39.602034 s | Same regression |
| Case 1 touchdown velocity | -0.500000 m/s | Same |
| Case 1 fuel | 303.578782 kg | Same |
| Original Case 1 and Case 2 files vs the setup backup | Unchanged SHA-256 | 67 of 72 backup files identical. The five differences are edited source files |

## V1.5 replay

`CAT_Animation_Verify` wrote `Results\Replay\CAT_Replay_Verification.csv`. All 9 checks passed.

| Check | Result |
|---|---|
| `CAT_Exhaust` still normalizes `F/cfg.nominalThrust` | Pass |
| Animation still passes delivered thrust into the exhaust | Pass |
| Equal delivered thrust gives equal plume fraction | Pass |
| A throttle increase is not used as plume intensity | Pass |
| Case 2A health jump is held, not linearly smeared | Pass |
| Case 2A post-failure available thrust is 35.6 kN | Pass |
| Export names `Case02A_T0004.22_Cam2.png` and `Case02A_Camera2.mp4` | Pass |
| Case 2A end banner is a successful touchdown | Pass |
| Case 2D end banner is an unsafe touchdown | Pass |

`CAT_Animation.m` and `CAT_Animation_V14.bak` had identical SHA-256 hashes at the start of the night: `19ED5A6922FAACEA7B87E8A8FDBC6F7450747829713AE198EB183BEB5DDC77BC`. The V1.5 failure display was not in that file. It is in the edited animation now.

Interactive window, camera, screenshot, and MP4 checks were not run. Batch mode has no operator for those controls.

## V1.6 propellant

`Results\Case03_Propellant\CAT_Case03_Summary.csv`

| Case | Propellant | Touchdown speed | Fuel left | Safe | Reserve | Coast |
|---|---:|---:|---:|---|---|---|
| 3A | 600 kg | 0.500 m/s | 341.96 kg | Yes | No | No |
| 3B | 300 kg | 0.500 m/s | 49.55 kg | Yes | No | No |
| 3C | 150 kg | 30.375 m/s | 0 kg | No | No | Yes, from 160.69 m |

Coast analytic error on Case 3C: 2.70e-13 m/s.

On the 50 kg grid from 100 to 1,200 kg, the lightest safe touchdown is 250 kg (0.81 kg left, 0.500 m/s). At 200 kg the coast impact is 15.40 m/s. The lightest case that is both safe and above the 360 kg reserve is 650 kg (390.69 kg left). The grid does not locate the reserve boundary more tightly than the 600 kg fail and the 650 kg pass.

## V2.0 planar

Derivative error against `CAT_Dynamics`: 0.

| Case | Touchdown speed | Miss | Peak pitch | Peak gimbal | Fuel used | Success |
|---|---:|---:|---:|---:|---:|---|
| Nominal | 0.500 m/s | 0 m | 0° | 0° | 303.579 kg | Yes |
| 4A, ±3° at 400 m | 0.500 m/s | 0 | 0 | 0 | 303.579 kg | Yes |
| 4B, locked at 0° at 400 m | 0.500 m/s | 0 | 0 | 0 | 303.579 kg | Yes |
| 5A, +10° | 0.500 m/s | 0.004 m | 10.00° | 6.74° | 304.044 kg | Yes |
| 5B, -10° | 0.500 m/s | -0.004 m | 10.00° | 6.74° | 304.044 kg | Yes |
| 5C, +5°/s | 0.500 m/s | 0.0004 m | 2.90° | 5.54° | 303.687 kg | Yes |
| 5D, -5°/s | 0.500 m/s | -0.0004 m | 2.90° | 5.54° | 303.687 kg | Yes |
| 6, 20% loss and ±3° at 400 m | 0.500 m/s | 0 | 0 | 0 | 303.579 kg | Yes |

Cases 4A, 4B, and 6 never leave zero pitch on a centered start, so the gimbal stop does not bind. That is the computed outcome. The gains were not increased to create a miss, and they were not reduced after Case 5 recovered.

Case 5A uses 6.74° of gimbal, inside the nominal ±8° stop and outside a ±3° stop. A combined 10° initial pitch and ±3° limit was not one of the requested cases.

## V3.0 rigid body

Planar-slice acceleration error: 0. Centered flight time 39.6020 s and fuel 303.579 kg.

| Case | Speed | Miss | Safe | Reserve | Peak pitch | Peak roll | Mission flag |
|---|---:|---:|---|---|---:|---:|---|
| Centered | 0.500 m/s | 0 | Yes | Yes | 0 | 0 | Yes |
| 8, offset (20, 10) m | 0.500 m/s | 0.025 m | Yes | Yes | 16.38° | 8.67° | No |
| 9, offset plus 30% loss at 400 m | 13.827 m/s | 0.146 m | No | Yes | 16.38° | 8.67° | No |

Case 8 fails only the provisional peak-attitude gate. Final pitch and roll are about -0.11° and 0.09°. Case 9 is a real unsafe touchdown. Its 13.83 m/s impact is the same class of result as one-dimensional Case 2E, which was 13.79 m/s for a 30% loss at 400 m.

The first Case 8 integration, before the roll-moment sign correction, reached about 1,806° of roll and 72 m/s. That file was replaced by the corrected run. It is not a retained failure case.

## Monte Carlo

Completed run, trials 1–1,000, seed 267. Counted from `CAT_Case07_Trials.csv` and matched to `CAT_Case07_Intervals.csv`. Zero safe-touchdown failures and zero reserve failures. Saturation occurred in 810 trials.

| Metric | Estimate | 95% interval |
|---|---:|---|
| Safe touchdown | 1.000 | 0.996173 to 1 |
| Reserve compliance | 1.000 | 0.996173 to 1 |
| Mission success | 1.000 | 0.996173 to 1 |
| Any throttle saturation | 0.810 | 0.784516 to 0.833111 |
| Fuel used | 303.119 kg | 302.572 to 303.665 kg |

The 25-trial pilot is not the reported study. The overnight report and the changelog keep its wider interval as the intermediate result.

## V3.2 replay and figures

These checks do not replace the numerical campaigns above. No solver was rerun.

| Check | Result |
|---|---|
| `CAT_V32_Verify` | 48/48. Thrust direction, nozzle axis, registry, seek determinism, locked and restricted gimbal, health step, criterion labels, camera frustum. |
| `CAT_V32_EventFrames` | 7/7. Each cinematic PNG has lander-colored pixels, and the vehicle corners are inside the axes box and the frustum. Images were reviewed. The lander is visible. |
| `CAT_V32_Dashboards` | Wrote `Results\V32_Presentation`. Reviewed plots match the stored brackets, Case 4 bars, Case 5 blank cells, Case 7A/7B rates, and the Case 8/9 markers. |
| Pre-edit SHA-256, 88 files | 82 unchanged after the graphics edits. The six differences are `CAT_Camera.m`, `CAT_Animation.m`, `CAT_Replay.m`, `CAT_Telemetry.m`, `CAT_Terrain.m`, `CAT_Exhaust.m`. |
| Interactive `CAT_Animation` | Not run. Checklist only. |

The first side-by-side `print` of two 3D axes left the first camera on the automatic view at low altitude. `CAT_V32_Compare` now exports each panel alone and composes them. Termination is an in-panel label, and the shared clock is the figure title.
