# CAT-Lander assumptions

Every number below was fixed before the corresponding failure runs. Gains were not changed after looking at Cases 4–9.

## Vehicle and environment

- Gravity is constant at 1.62 m/s^2. There is no lunar rotation, terrain slope, or atmosphere.
- The engine is one equivalent thruster. Specific impulse is constant, so exhaust speed is `Isp * g0 = 452.3 * 9.80665 m/s`.
- Throttle cannot sit between 0 and 20 percent. Shutdown to zero is allowed.
- A thrust loss is permanent. Health does not recover.
- Safe touchdown is only a vertical-speed test, at most 1.0 m/s, plus surface contact.
- The reserve is 360 kg, including when the loaded propellant is smaller than 2,400 kg. It is not 15 percent of the reduced load.
- Dry mass stays 9,600 kg in the low-propellant cases. Wet mass is dry mass plus the stated propellant.

## Coast

- After depletion the mass is frozen at dry mass and thrust is identically zero.
- The coast is opt-in. Leaving it off preserves the verified Case 1 and Case 2 termination at propellant exhaustion.
- No landing-gear stroke, crushable structure, or tip-over model is included. An impact faster than 1 m/s is reported as unsafe and is not animated as destruction.

## Planar and rigid-body hardware

These are provisional and are not from a measured vehicle.

| Quantity | Value | Reason |
|---|---|---|
| Transverse inertia | 65,000 kg·m^2 | Cylinder, radius 2 m and length 7 m, is about 61,000 kg·m^2. The extra allows for gear and tanks. |
| Yaw inertia | 24,000 kg·m^2 | `0.5 m r^2` at 12,000 kg and 2 m |
| Nozzle moment arm | 2.5 m | Nozzle below the mass center |
| Nominal gimbal stop | ±8° | Wider than the ±3° failure, so the restriction can bind |
| Gimbal rate | 20°/s | First-order lag, time constant 0.08 s |
| RCS limit | 400 N·m per axis | Rate damping only. It cannot by itself remove a large attitude error on the descent timescale |
| Attitude gains | `K_theta = 0.8`, `K_q = 1.2` | Restoring gimbal per radian of error, with damping |
| Position gains | `K_x = 0.05 1/s^2`, `K_v = 0.30 1/s` | Modest divert acceleration |
| Attitude command limit | ±30° | Prevents a commanded inversion |
| Planar corridor | 10 m miss and 5° pitch at contact | Stated before Cases 4–6 |
| Rigid corridor | 15 m miss and 8° peak roll and pitch | Stated before Cases 8–9 |

Products of inertia are zero. The inertia tensor is diagonal and constant; it does not change as propellant is burned.

## Monte Carlo

- Seed 267, MATLAB `twister`, all 1,000 input rows drawn before trial 1. The run finished with `nDone` = 1,000 on 28 Nov 2026.
- Altitude is uniform on (900, 1,100) m.
- Vertical velocity is uniform on (-55, -45) m/s.
- Thrust capacity is a constant health on (0.90, 1.00) for the whole flight, not a mid-course failure.
- The one-dimensional solver is used. Coast is off.
- Confidence intervals are computed in base MATLAB. Proportions use the Wilson interval with z = 1.96. Fuel use uses a normal interval on the sample mean.

## Graphics

- The plume scale is delivered thrust divided by 44,500 N, the same expression already in `CAT_Exhaust`. Throttle and health are not plume inputs.
- Dust, shadow, and the thrust arrow also use delivered thrust. They were not rewritten.
- Interpolation of thrust, throttle, health, and saturation is previous-neighbor. Altitude, velocity, and mass stay linear.
- Exhaust, dust, and shadow geometry are illustrative. They are not a plume or regolith calculation.
