# CAT-Lander MATLAB

Numerical lunar-descent simulator for a throttleable LOX/LH2 lander. This snapshot runs a Case 1 baseline, replays a small set of saved cases, and builds a new scenario in the Case 10 editor.

These checks reproduce stored MATLAB results. They are not a hardware validation of the engine table or the guidance law.

Tested with MATLAB R2026a Update 3. The checked workflows depend only on MATLAB. No additional toolbox is required.

Add the cloned repository root to the path and run commands from that folder.

```matlab
cd('C:\path\to\CAT-Lander')
addpath(pwd)
```

## Run a baseline

`CAT_Main` is the Case 1 numerical baseline. It checks the parameter file, integrates one nominal descent, prints the engineering summary, and writes a new file.

```matlab
CAT_Main
```

The new run is saved as `Results/CAT_Case01.mat`. The archived regression used by replay stays at `Results/CAT_V15_Case01_Regression.mat`. `Results/CAT_Case01.mat` and the files written by `CAT_V33_Verify` stay local. This snapshot's ignore rules keep them out of Git.

## Replay a saved case

`CAT_Launch` opens the interactive simulator on a stored trajectory. It does not integrate and it does not overwrite the archives.

```matlab
CAT_Launch('Case01', struct('enableScenarioLibrary', false))
CAT_Launch('S9-L30', struct('enableScenarioLibrary', false))
```

Close the window to return to the MATLAB prompt. These two calls were tested from a fresh clone. With no argument, `CAT_Launch` opens Case 1 and also builds the Cases 1–9 scenario menu. That menu asks for archives that are not in this snapshot, beginning with `Results/Case02_Batch/CAT_V15_Case02A.mat`, so the plain call stops before the window stays open. `enableScenarioLibrary` set to false replays one shipped file without that menu.

## Create a custom scenario

The editor is Case 10. Load a stored case, or start from the built-in defaults. New runs are written under `Results/V33_Custom` and do not replace Cases 1–9.

Open the editor:

```matlab
CAT_CustomForm
```

Use **Load from Case**, edit the fields, and run from the form. A headless 1-D example starts from the same defaults:

```matlab
cfg = CAT_CustomScenario('blank');
cfg.displayName = 'Portfolio example';
cfg.model = 'oned';
cfg.altitude0 = 1000;
report = CAT_CustomScenario('validate', cfg);
cfg = report.cfg;
```

`validate` returns a report with `ok`, `errors`, `warnings`, and `cfg`. Keep that result as `report` and use `report.cfg`. `CAT_CustomScenario('run', cfg)` integrates that configuration and writes under `Results/V33_Custom`. `CAT_CustomLab` remains the older Case 10 runner for saved custom files. The blank configuration and the form use only source and archives in this clone.

## Supported scenario inputs

The editor and `CAT_CustomScenario` accept:

- Model `oned`, `planar`, or `rigid`, and a display name
- Initial altitude, velocity, horizontal position and rate, and pitch, roll, and yaw with their rates
- Dry mass, propellant mass, and an optional explicit LOX/LH2 tank split
- Pad position, throttle limits, and the archived constant-Isp engine or the frozen mixture table
- Constant O/F, or a schedule of O/F values and switch altitudes
- An imported performance table, scaled so the anchor O/F matches the study thrust
- Thrust loss and gimbal lock or jam, armed on the first descending pass through an altitude
- Case 14 tracking, early braking-first, or a later braking switch, on a Case 14 configuration
- Mission gates for vertical speed, pad miss, peak pitch, peak roll, and reserve propellant
- One-input sweeps through `CAT_CustomScenario('sweep', ...)`

The frozen mixture table lives in `CAT_V34_EngineTable.m`. Its knots are O/F 4.5, 5.0, 5.5, 6.0, and 6.5. Values between the knots are linear. A ratio outside that coverage is rejected, with no clamp and no extrapolation. The archived Case 10 runner warns that an edited gimbal rate is not applied. A rigid configuration copied through `CAT_CustomScenario` stores the rate on the rigid parameter.

Timed triggers, hold-then-descend, and complete shutdown are not available. Those solvers arm on a first descending altitude, and complete shutdown stays disabled.

## Replay-only cases

A case is replay-only when the saved file can be viewed but the editor does not have enough inputs to integrate it again. `CAT_CustomScenario('coverage')` prints the current list. In the full project the replay-only families are:

| Cases | Why a new run is not offered |
|---|---|
| Case 3 brackets `Case03-247`, `Case03-248`, `Case03-618`, `Case03-619` | The bracket is a scalar result, with no trajectory |
| Case 4 `S4-H`, `S4-R3`, `S4-L0` | The mid-run pitch kick is not stored. Only `R.perturbTime` remains |
| Case 5 and Case 6 summaries `Case05`, `Case06` | The grid is a summary. Individual `S5-*` runs can be reproduced. `S6-*` runs keep the unsaved pitch kick |
| Case 7A | The Monte Carlo table has no single trajectory loaded for replay |
| Case 11 | Flight-path angle and ignition belong to the approach builder, not the Case 10 fields |

`CAT_Launch` can still open a replay-only file when its trajectory is on disk. This snapshot includes `S6-L30-G8` for that purpose. The other replay-only trajectories are not in this snapshot.

## Representative archives

These files are the inputs for the quick verification:

| File | Scenario |
|---|---|
| `Results/CAT_V15_Case01_Regression.mat` | Case 1 nominal descent |
| `Results/Case07B_Stress/Representatives/CAT_7B_Trial0768.mat` | Case 7B trial 768 |
| `Results/Case07B_Stress/Representatives/CAT_7B_Trial0312.mat` | Case 7B trial 312 |
| `Results/Rigid_Supplement/CAT_S8-R100.mat` | Case 8, 100 m divert |
| `Results/Rigid_Supplement/CAT_S9-L00.mat` | Case 9, matched offset, no thrust loss |
| `Results/Rigid_Supplement/CAT_S9-L30.mat` | Case 9, matched offset, 30% thrust loss |
| `Results/V33_Recovered/Trajectories/CAT_S5-A+010-W+000.mat` | Case 5, initial pitch +10 deg |
| `Results/V33_Recovered/Trajectories/CAT_S6-L30-G8.mat` | Case 6, 30% loss, stored replay |

The deterministic Case 12 baseline and the Case 16 scheduled replay shown in the tutorial are outside this GitHub snapshot. `CAT_Launch` cannot open them from this clone.

## Verification

From the repository root:

```matlab
addpath(pwd)
CAT_V33_Verify
```

`CAT_V33_Verify` checks scenario identity, the Case 9 event labels, and the stored Case 1 metrics. It also writes a short MPEG-4 probe under `Results/V33_Audit`. A failing check raises an error.

These commands are in the source and need archives that are not in this snapshot:

- `CAT_V33_Phase1_Verify` also checks `CAT_V33_Verify`, then compares SHA-256 values for the full Results tree
- `CAT_V34_ReplayOF_Verify` checks mixture-ratio replay
- `CAT_V34_ScenarioEditor_Verify` checks Case 10 round trips
- `CAT_Verification` is the earlier unit-test entry

## Verified examples

`CAT_V33_Verify` compares the Case 1 archive with these stored values.

| Example | Result |
|---|---|
| Case 1 flight time | 39.602 s |
| Case 1 touchdown velocity | -0.500 m/s |
| Case 1 fuel used | 303.579 kg |
| Case 1 mission | success |
| S9-L00 event text | no propulsion failure |
| S9-L30 event text | degradation or thrust loss |
| S9-L30 stored impact | 13.827 m/s vertical, from the Case 9 archive label |

![Telemetry-oriented simulator view](docs/dashboard.png)

## Google Slides

The course deck is kept outside this repository.

[AE 267 presentation deck](https://docs.google.com/presentation/d/1yxP6BYMAdrqs4oc1EtYup1E4v71Dgmtp2tHGJFer5WU/edit) (requires access to the shared deck).

## YouTube

[Watch the four-minute MATLAB tutorial rough cut](https://drive.google.com/file/d/1Od4kg9yY9k512s5_CaB5SZMVQOTl0Uvm/view) (unpublished preview; requires Drive access).

[Watch the full MATLAB lunar landing simulator walkthrough on YouTube](https://youtu.be/IMM8WQ_YuGE).

## Experimental high-energy recovery

[Watch the 16.6-second Lunar Trick Shot preview](https://drive.google.com/file/d/19__ETdKvtGoE0Co_AH2-oXvrcHEaZiTc/view) (requires Drive access). The illustrative opening transitions into a saved MATLAB replay. In the conceptual upgraded run, the lander starts at 1,000 m/s horizontal speed, touches down at about 0.50 m/s downward, and misses the original pad by 84.360 km. It meets the experimental contact limits and fails the original mission's pad gate.

[Watch the full Trick Shot dashboard replay](https://drive.google.com/file/d/1HOJ94yzWJ1WPPsBGyrji2WCSIcedk18N/view) (requires Drive access). The edited replay runs about 3:15 and covers all 291.32 seconds of simulated flight from release to touchdown.

The Trick Shot trajectory and its full dashboard recording belong to the full project archive, outside this source snapshot.

## Future Work

**Reinforcement learning for lunar landing** is a proposed follow-on project. Train a policy in a simplified simulation, then compare it with the existing CAT-Lander guidance under matched initial conditions and actuator limits. Use reward shaping during training and evaluate both controllers on held-out nominal and fault scenarios using mission pass rate, touchdown speed, pad miss, and propellant use. The goal is to measure where a learned policy improves recovery and where the existing guidance is more reliable.

## Layout

MATLAB entry points are `CAT_Main`, `CAT_Launch`, and `CAT_CustomForm`. Shared parameters are `CAT_Parameters.m`. The 1-D solver is `CAT_Simulate`, with `CAT_Dynamics` and `CAT_Guidance`. Planar and rigid solvers, the mixture-ratio model, and the Case 10 editor sit beside them. `CAT_ASSUMPTIONS.md` records the fixed vehicle and environment assumptions. `CAT_CHANGELOG.md` records the source history.
