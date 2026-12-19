# Afterburn precision profile 2 · solver 4

This is the implementation record for [the driving blueprint](AFTERBURN_BLUEPRINT.md). The playable branch launches LEONIDA through `main.tscn`. The existing Afterburn session, three chassis, ten events, 25 rival levels and per-event bests are reused. The city still steps at 60 Hz. The arena uses its own world, input state and 120 Hz simulation. There is no dependency on another game, external simulator or network service.

## Reproduce a run

Open F10 and choose The Hangar with the Manta and Pulse ball. F6 starts at the marked grid. Accelerate, jump before the ball, tap jump again with the stick forward and release boost on landing. F6 saves the take. F7 restores the grid, active chassis, ball and input profile and runs that take through the solver. Playback pauses at the end. F8 advances one tick from pause. See [the controls](README.md#afterburn) for bindings.

F5 displays the chassis box, center of mass, supported wheel normals, velocity, gravity-only ball path and timing. W is a bit mask, with 15 indicating four contacts. The replay line gives the cursor, length, maximum positional divergence in reference metres and number of ticks with differing drive or ball state. Camera pose is recorded for inspection at the last displayed frame. It has no influence on the physics comparison. The camera may sample different presentation times at different frame rates.

The local tape in `user://afterburn-replay-v4.dat` holds up to 3,600 ticks. Recording another take replaces it. The data includes the profile revision, scale, fixed step, venue seed, spawn, input edges, analog samples, transforms, velocities, angular motion, boost, support, jump and flip state and both parts of the contact impulse. Tapes with an incompatible profile or solver are rejected. Solver 4 changes jumps, boost commitment, dodges, ball spin, nose impacts, field dimensions and default camera behaviour. Previous tapes and arena records stay in their old slots. Scored events completed with a manual recovery do not post new records.

## What was measured

Run the following from the project root using Godot 4.3.

```sh
godot --headless --path . --quit
godot --headless --path . -s tests/run.gd
godot --headless --path . -s tests/arcade.gd
```

The test reads [the SI fixture](tests/afterburn_reference.json) independently of the regression replay. Profile 2 uses 2.1 world units per reference metre from a 2.478 m Manta collision length divided by 1.18. Distances, speeds and accelerations in the table are converted back to reference units. The curve samples and their sources are in [profile.gd](simulation/afterburn/profile.gd) and the [blueprint](AFTERBURN_BLUEPRINT.md). The targets below are analytical or tabulated expectations. There is no independent corpus of recorded matches.

| Measurement | Target | Observed | Absolute relative error |
| --- | ---: | ---: | ---: |
| Throttle after 1 s, m/s | 10.010 | 10.019 | 0.09% |
| Throttle terminal, m/s | 14.10 | 14.10 | 0% |
| Speed ceiling, m/s | 23.00 | 23.00 | 0% |
| Tank after 1 s boost | 66.70 | 66.70 | 0% |
| Braking from 14 m/s, m | 2.800 | 2.742 | 2.08% |
| Coasting from 14 m/s, m | 18.667 | 18.608 | 0.31% |
| Full lock at 5 m/s, m | 2.513 | 2.557 | 1.75% |
| Full lock at 10 m/s, m | 4.255 | 4.274 | 0.43% |
| Full lock at 15 m/s, m | 7.273 | 7.268 | 0.06% |
| Tap apex above spawn, m | 0.784 | 0.772 | 1.55% |
| Tap airtime, s | 0.984 | 0.967 | 1.72% |
| Held apex above spawn, m | 2.255 | 2.243 | 0.54% |
| Held airtime, s | 1.718 | 1.708 | 0.56% |
| Pulse radius, m | 0.9125 | 0.9125 | 0% |

The radius check holds the forward speed fixed to isolate steering. Braking and coasting use continuous stopping distances as targets. The solver advances with the end-of-tick velocity, which shortens a 14 m/s stop by about 5.8 cm. Jump height and time targets integrate roof thrust, gravity and three ticks of stick force. No measurement exceeded the 5% gate.

## Regression and performance scope

The tests compare an identical input sequence grouped at 30, 60 and 120 updates per second and replay 256 serialized ticks at a different cadence. Checks include signed wheel rotation, drifting, jump duration, charge expiry, pitch cancellation, ceiling detachment, wheel resets, fast bank and nose impacts, contact latching, full-ball scoring, all ten objectives, remapping, disconnects, pause restoration and camera clearance. The replay checks repeatability within this build.

The live menu test in `tests/arena_response.gd` starts with legacy Shore preferences. The new arena preset measured a 2.243 m held jump, 1.717 s airtime and 10.019 m/s after one second on the trigger. A 0.18 right-stick offset produced no residual camera orbit at the default look dead zone. The 900-frame headless duel reports CPU timing for each run. Those measurements exclude GPU rendering, audio playback and display pacing.

Physical GameSir and Windows play, sustained Iris Xe frame pacing, memory over long restart sessions, and external measurements of wall launch, wavedash, air dribble, roof carry, flip displacement and impact spin remain unverified. Grip, aerial damping, dodge impulses and camera tuning are editable LEONIDA approximations.
