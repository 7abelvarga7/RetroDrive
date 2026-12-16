# LEONIDA | Afterburn driving blueprint · Godot and GDScript only

**Proposed design only · No implementation authorized by this document**

**No new tools or downloads.** Use the project's existing Godot installation, typed GDScript and built-in engine features for development, testing and play. Keep the current renderer, physics backend and build workflow. All new source and fixtures stay in plain text. No external simulators, native extensions, plugins, asset packs or separate analysis programs are required or planned. Research links identify the sources of measurements only. The finished controller and its tests must work offline.

The player should be able to predict where the front bumper will meet a ball, repeat that touch on a wall, then recover on all four wheels without fighting the camera. Start with one original buggy, one ball and one practice surface. Use Rocket League as a movement reference. Keep LEONIDA's identity, art, sound, courses and objectives.

## 1. Integration boundary

Reviewed RetroDrive main at bde6afd. The root project.godot currently selects the PSX character gallery. Verify the intended playable branch and launch scene before integration. Do not silently replace that configuration. Inventory any newer Afterburn work first and reuse existing challenge entry points and records.

| Existing owner | Proposed boundary |
|---|---|
| main.gd and main.tscn | Own mode transitions. Keep the orthographic, pixel-snapped street view intact. |
| simulation/car.gd and art/fleet.gd | Preserve Vector2 road movement, damage, cached meshes and sleeping traffic. Spawn a separate 3D challenge body. |
| simulation/gamepad.gd | Reuse device detection. Route raw axes and button edges to the active mode before street deadzones and shortcuts. |
| ui/pause.gd, ui/hud.gd and ui/language.gd | Expose bindings, camera and accessibility settings with English and Hungarian labels. |
| simulation/progress.gd | Store optional versioned preferences and course bests with safe defaults for old saves. Never serialize temporary arena bodies into the street fleet. |

**Entry** — Validate a safe challenge start. Retain the street session, player seat, vehicle, velocity, camera, input context and pause state. Suspend street simulation, clocks, ambient audio and autosaves while playing. Create an isolated arena world and transfer input once all spawns are valid.

**Exit or failed entry** — Destroy transient objects, restore the session and camera, clear held inputs until released and resume prior clocks. Commit a completed result once. Quitting practice or restarting cannot duplicate rewards or damage the parked car.

## 2. Simulation design

Use the existing Godot version with typed GDScript, tabs and snake_case. Keep the existing renderer, VSync and nearest-neighbor 640 × 360 output. Target 60 FPS on an i5 12th Gen with Iris Xe and 16 GB. Keep the street simulation at its existing tick rate.

Use a standalone fixed-step arena solver with swept collision queries against static geometry and explicit car–ball contacts. Advance at 120 Hz, normally two steps per 60 Hz update. Sample controls once per event, queue edges by tick and consume each edge once. Retain fractional time, cap catch-up work and log overruns. Pause clears accumulated time. Interpolate previous and current poses once for rendering. Snap both poses on teleport.

The arena solver owns all moving poses. Each 1/120 s substep must advance contacts and motion together. Query static geometry through Godot's PhysicsDirectSpaceState3D during the physics callback. Use the current substep poses for moving bodies, independent of the scene tree's last rendered transforms. Never rely on two force calls to produce two engine steps.

For each tick, consume the input for that tick, sample support, resolve jump and dodge eligibility, integrate forces and torques, sweep motion, resolve impacts, then publish the new state. Record any exhausted collision or catch-up budget. Keep the previous pose for interpolation. Use Godot's built-in vector, basis and quaternion operations and normalize orientation after integration.

### Proposed responsibilities under simulation/afterburn/

| Planned module | Owns |
|---|---|
| session.gd | Mode lifetime, clock, objectives, resets and results |
| profile.gd | Immutable tuning data, units, version and scale |
| controls.gd | Timestamped throttle, reverse, steer, slide, boost, jump, pitch, yaw, roll and camera actions |
| car.gd | Pose, linear/angular velocity, boost reserve, support and jump state |
| wheels.gd and ground.gd | Contacts, suspension, drive, grip and wheel travel |
| aerial.gd and dodge.gd | Local torque, jump hold, flip timing, cancellation and reset eligibility |
| surface.gd and ball.gd | Sweeps, normals, restitution, ball spin and impacts |
| camera.gd | Independent perspective rig, occlusion and mode blending |
| training.gd | Reproducible spawns, input traces, telemetry and replay comparison |

Keep runtime mesh generation in art/, presentation in ui/ and regression fixtures in tests/. The solver emits contact, landing, boost, goal and reset events. Presentation must never feed visual transforms back into physics.

## 3. Reference profile

Community measurements from [RLBot](https://wiki.rlbot.org/v5/botmaking/useful-game-values/) and [jump research](https://wiki.rlbot.org/v5/botmaking/jumping-physics/). Values are calibration targets, subject to measurement. Use metres, seconds and radians. Godot local forward is −Z, right +X and roof +Y. Convert reference centimetres to metres once.

| Quantity | At scale 1 |
|---|---:|
| Downward gravity | 6.50 m/s² |
| Throttle-only terminal speed / speed ceiling | 14.10 / 23.00 m/s |
| High-speed effect threshold | 22.00 m/s |
| Extra boost acceleration on ground / in air | 9.917 / 10.583 m/s² |
| Braking / free coasting magnitude | 35.00 / 5.25 m/s² |
| Air throttle acceleration | 0.667 m/s² |
| Proposed tank / consumption | 100 / 33.3 per second |
| Car / ball relative masses | 180 / 30 |
| Ball radius / speed ceiling | 0.9125 m / 60 m/s |
| Jump velocity increment | 2.917 m/s along roof |
| Held jump acceleration / maximum duration | 14.583 m/s² / 0.20 s |
| Pitch / yaw / roll acceleration | 12.46 / 9.11 / 38.34 rad/s² |
| Combined angular speed ceiling | 5.5 rad/s |

Choose scale S from the intended collision length divided by the reference collision length. Multiply all lengths, linear speeds, accelerations and velocity increments by S, including camera offsets and ball size. Keep timers, angles, angular rates and mass ratio unchanged. Recompute inertia for the scaled shape. Verify that a scaled replay covers the same number of car lengths per second.

## 4. Ground feel and visible wheels

1. Probe each wheel along local suspension travel. Store hit point, distance, surface velocity, normal and compression rate. Apply bounded spring and damper forces at the contact points. Separate chassis impacts from wheel support.
2. Project heading onto the support plane and resolve signed longitudinal and lateral velocity there. Use [measured ground curves](https://www.smish.dev/rocket_league/ground_control/) for throttle acceleration and curvature versus speed. Convert to reference units before lookup. Target yaw rate equals signed forward speed times curvature times steering input in consistent units.
3. Opposite throttle brakes to zero before reversing. Releasing throttle coasts without crossing zero. Above throttle terminal speed retain momentum and stop adding engine drive. Boost drains only while active and adds forward acceleration. Clamp total speed after collision resolution.
4. Limit sideways correction by available grip. Powerslide reduces rear grip and increases yaw authority. Restore grip progressively on release. Tune entry, sustained drift and exit independently. Never force velocity to match heading instantly.
5. Give each wheel a suspension carrier, steering pivot and rolling mesh. Integrate signed travel divided by tire radius using point velocity relative to the surface. Steer front pivots independently, preserve reverse rotation and let airborne spin decay. Keep cached body meshes shared and wheel transforms per instance.

**Visual gate** — Use the in-game replay to inspect a slow turn, straight reverse, drift and landing. A marked tire rolls one revolution per circumference without slip. Neither front steering nor compression may erase accumulated spin.

## 5. Air control, surface transitions and recovery

| Event | Intended response |
|---|---|
| First jump press on supported wheels | Apply roof impulse, detach and suppress immediate reattachment. Hold adds upward acceleration for up to 24 ticks. |
| Release then press again | Start with a 1.25 s second-action window after jump hold ends. Neutral input adds a second impulse. Directional input spends the same charge on a dodge. |
| Directional dodge | Capture local stick direction at press. Combine a directional velocity change with a timed rotation about the perpendicular axis. Tune forward, reverse, side and diagonal responses separately. |
| Counter-pitch during flip | Cancel controllable pitch rotation while preserving momentum. Allow air roll for half-flip recoveries. |
| Ordinary flight | Apply local pitch, yaw and roll torques with separate damping curves. Boost follows the nose. Avoid forced auto-leveling. |
| Drive off an edge or release from a ceiling | Preserve world velocity and unused aerial action. Track this separately from a timed first jump. |
| Valid wheel landing | Resolve impact before restoring grip. Refresh jump eligibility once per new support event. A chassis scrape cannot reset it. |
| Four wheels contact the ball | Grant one fresh dodge on simultaneous valid wheel support. Require separation before another reset. |

Blend contact normals across rounded floor–wall and wall–ceiling joins. Limit adhesion by speed and surface continuity. Release when the required inward force exceeds the limit. Keep gravity world-down. Never rotate velocity across a disconnected edge.

Validate wavedashes through landing timing, half-flips through pitch cancellation and roll, and air dribbles through repeated light impacts. Avoid canned trick animations or automatic ball attachment.

## 6. Ball and arena

Use a swept sphere against rounded walls, ramps and the moving oriented car hitbox. Resolve the earliest impact, advance remaining tick time and bound repeated contacts. Compute relative contact velocity including angular motion. Apply a normal impulse only for approaching contacts, bounded tangential friction for spin, and separate penetration correction. Tune restitution by surface, air drag and angular damping using drop and bank tests.

If measured shots remain weak, add a bounded impact correction based on approach speed, bumper orientation and contact offset. Apply once per impact, never to resting contact. Log base and extra impulses separately. Preserve slow roof carries. Detect a score only when the full sphere crosses the goal plane inside the opening. Latch once until restart.

Practice layout needs a flat runway, distance marks, a curved corner, a wall-to-ceiling section, goal, elevated targets and reset markers. Use smooth collision geometry independent of visible seams. Provide repeatable car-only, ball-only and full resets. Reset clears stale contacts, timers and camera history consistently.

## 7. Camera and controls

Proposed settings are starting preferences, not measured physics constants.

| Camera setting | Initial value |
|---|---|
| Horizontal field of view | 110° with Camera3D KEEP_WIDTH |
| Distance / height / pitch | 2.70 × S m / 1.00 × S m / −4° |
| Stiffness / swivel / transition | 0.45 / 5.0 / 1.3, independently tunable |
| Shake / speed-based FOV / horizon stabilization | Off / off / on |

Use a world-space rig following interpolated poses. Chase blends horizontal heading with travel direction, retaining the last reliable heading near zero speed and during vertical flight. Prevent sudden reversal while backing up. Ball view frames both targets, limits pitch near overhead crossings and retains the previous bearing when separation approaches zero. Blend modes from the current pose. Stabilize the horizon during rolls and progressively bank on supported walls. Apply frame-rate-independent damping. Sphere-cast toward the desired camera, retract quickly and extend smoothly. Ignore the player's own body and ball. Restore chase or ball view after releasing rear look or manual orbit.

| Action | Xbox / GameSir | Proposed keyboard |
|---|---|---|
| Accelerate / brake and reverse | RT / LT | W / S |
| Steer and aerial yaw | Left stick horizontal | A / D |
| Aerial pitch | Left stick vertical | W / S in flight |
| Jump or dodge / boost | A / B | Space / Shift |
| Powerslide or free air roll | X | Ctrl |
| Roll left / right | LB / RB | Q / E |
| Ball view toggle | Y | Tab |
| Orbit / hold rear view | Right stick / click | Mouse / C |
| Practice car / ball reset | D-pad up / down | R / F |

Start steering and air sensitivities at 1.40, radial deadzone at 0.07 and dodge threshold at 0.70. Measure dodge magnitude after radial correction and before sensitivity amplification. Apply deadzone once. Free roll routes lateral input from yaw to roll. Opposed directional roll buttons cancel. Expose rebinding, inversion, vibration and calibration. No extra input smoothing by default. Menus consume actions first. Clear held actions on device loss, focus change and restart. Disable practice resets in scored runs or mark the attempt invalid.

## 8. Procedural assets and built-in diagnostics

Design a short, wide buggy with a high cabin, exposed tires, readable bumper, twin exhausts, customizable paint and brake lights. Use a simple offset box hitbox and independent wheel probes. Preview hitbox, center of mass and contact points in a debug view. Keep the nose unmistakable at 640 × 360. Use a patterned ball so spin is visible.

Follow repository rules for plain text and runtime generation. Generate meshes, materials, boost trails, engine pitch, tire scrub, landing sounds and impact audio from local parameters. Pool effects, cap simultaneous sounds and vary intensity by load or impulse. Keep art separate from collision data.

| Task | Existing Godot workflow |
|---|---|
| Buggy and arena | Use ArrayMesh or SurfaceTool for reusable parts, MultiMesh for repeated scenery and primitive collision shapes for probes and bounds. |
| Sound and feedback | Extend the existing procedural audio routines. Drive pitch, volume and particle emission from physics events. |
| Movement inspection | Draw contact normals, velocity, body bounds and the predicted path in a toggleable debug overlay. Provide pause, single-tick advance and replay from a saved spawn. |
| Calibration | Use a typed GDScript SceneTree test runner following tests/run.gd. Load local JSON fixtures with FileAccess, run fixed input sequences and print expected values, measured values and errors. |
| Performance | Use the built-in profiler, Time.get_ticks_usec() and Godot performance monitors. Measure solver, collision queries and presentation separately. |

Keep a small local table of reference curves with units, source and valid speed range. Interpolate between samples and clamp outside the measured range. Store independently measured targets separately from regression traces captured in LEONIDA. A repeatable replay verifies consistency. Only a comparison against independent data can establish accuracy. Mark unmeasured maneuvers as pending calibration.

If the solver exceeds budget, profile first. Reuse query objects and buffers, filter static geometry by collision layer, reject distant pairs before expensive sweeps and cache surface samples where valid. Repeat the same trace after each change. Keep the 120 Hz step and stay within the existing toolset.

## 9. Delivery sequence and acceptance

Each stage is future work. Keep ordinary driving available throughout.

| Stage | Deliverable | Exit check |
|---|---|---|
| 1 | Isolated test lane, controller traces and scale profile | Identical input edges at 30, 60 and 120 render FPS produce the same tick sequence. |
| 2 | Drive, brake, drift and wheel visuals | Measure acceleration, coast, stop distance, full-lock circles at three speeds and drift recovery. Verify wheel travel. |
| 3 | Jump, dodge, flight and roll | Compare tap and hold apex, airtime, second-action boundary, flip distance, cancellation and rotation time. |
| 4 | Chase, ball view and remapping | Test reversing, vertical flight, overhead ball, tunnels, wall recovery and device reconnect without a view snap or duplicated action. |
| 5 | Ball contacts and curved surfaces | Repeat drop, bank, bumper, roof carry, high-speed corner, wall launch, ceiling release and reset tests without tunneling or duplicate events. |
| 6 | Practice and challenge integration | Verify timed gates, target shots, aerial rings and free play. Retry restores the same spawn. Exit restores street controls, camera, missions and saves. |
| 7 | Performance and regression review | Profile a sustained busy run with effects. Check frame pacing, memory across restarts, existing tests and Windows controller play. |

Record profile revision, scale, fixed tick, initial poses, random seed, raw input edges, position, orientation, linear/angular velocity, boost, support mask, jump state, ball trajectory and camera pose. Compare traces against measured reference runs on equivalent layouts. Aim for 2–5% error on nonzero timing, speed, distance and radius measurements. Use absolute tolerances near zero and one tick for discrete transitions. Report outliers per maneuver and tune one subsystem at a time. These are goals, not achieved results.

At 60 FPS the frame budget is 16.67 ms. Record median, 95th and 99th percentile frame times, physics cost and missed steps on target hardware. Reduce effects and inactive scene work before sacrificing contact precision. Verify no regressions in the ordinary isometric game.

**Completion criterion** — A player can repeat a ground shot, recover from a missed aerial, carry the ball onto a wall and return to the street session without unexpected camera motion, lost controls or changed progress.
