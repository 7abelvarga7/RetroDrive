# RetroDrive · Key Lento

A single-player isometric driving sandbox on a coastal island. **The Weight of No Chains** begins at the trailer park. Jason has $500, a yellow pickup and a meeting at Low Tide. Press **E** to get in. Use **M** to find Low Tide, approach the gold marker on the highway side of the bar and press **E** from the driver's seat to talk to Brian.

Open `project.godot` in Godot 4.3 or later and press **F5**, or run `godot --path .` from the project root. The Windows export is a standalone x64 executable with the game data embedded. The Compatibility renderer draws a 640 × 360 scene and HUD. Fullscreen at 1920 × 1080 gives exact 3× scaling. Other display sizes may show black borders.

## Controls

| Input | Action |
| --- | --- |
| WASD | Move relative to the screen. In a vehicle, W accelerates, S brakes or reverses and A/D steer. |
| Shift | Run on foot. In the seaplane, gain speed with W first, then hold Shift to climb. |
| Ctrl | Descend in the seaplane. Slow flight also loses altitude. |
| E | Enter or exit a vehicle, interact at an objective, or repair at Mari's unlocked garage. |
| E or Enter | Advance dialogue. Enter returns after BOOKED or WASTED. |
| 1 / 2 and A / B | Choose at the pier and at the bridge respectively. |
| Space | Handbrake on the road or release a crate in flight. |
| Tab + mouse | Hold to open the wheel, point at a sector and release. Keys 1–9 select directly. |
| Right / left mouse | Aim / use the selected item on foot. |
| M | Toggle the north-up island map. Gold marks the objective, red marks threats and turquoise marks shortcuts. |
| Esc | Pause. Use arrows to adjust VSync, preview lighting, hold or accelerate the day, toggle the profiler or switch between English and Magyar. The language choice is saved separately from the story checkpoint. |
| F3 / F11 | Toggle the frame-rate and draw-call display / fullscreen. |
| R | Recover at the current checkpoint. Chases restart at their staging areas. |

## The Weight of No Chains

1. **Brian's Ledger & Zero-Friction Highway** — Follow Dale's ice cream van to the north pier. Choose **1** for a $400 collection and two stars, or **2** to push the junk sedan off the pier and gain access to Mari's garage.
2. **Off the Spline** — Use the marked alleys to lose the patrols. At impound, get out, select **9** for a Diner Bagel and click the red lens. Walk to the key and press **E**. Deacon is on the houseboat at the north pier.
3. **Sunset Seaplane & Gate Smash** — Board the seaplane from the pier, accelerate and climb above the patrol boats. Drop when the predicted landing ring turns green. Supply all three different beach X marks. Land, take the tow truck or a garbage truck and hit both beach fences and both median gates at over 33 km/h.
4. **The Twilight Reckoning** — Board Jason's pickup at the west junction. Stay close to Vic through the north turn. Reach him at the bridge, then choose **A** or **B**. The Anchor route continues through the handoff, the beach barrel, a quiet coastal drive and breakfast at Dot's. Both endings unlock permanent free roam.

The campaign automatically checkpoints choices, cash, the impound alarm, deliveries, barriers and the ending in `user://weight_of_no_chains.json`. Reloading restores the mission stage. Traffic and vehicle positions are rebuilt. The original **Past Due** and **Special Delivery** jobs remain available in a separate session with `godot --path . -- --classic`.

## Island

The island includes 15 road vehicle types, a floatplane, two causeways, residential blocks, shops, gas stations, a marina and a beach. Traffic follows sampled curves. Pedestrians use a connected sidewalk and crossing graph. A full day lasts 20 minutes. Crime escalates from patrols and arrest to armed pursuit, SWAT vehicles and a persistent six-star manhunt.

## Checks and performance

Run these commands from the repository root.

```sh
godot --headless --path . --quit
godot --headless --path . -s tests/run.gd
godot --headless --path . -s tests/benchmark.gd
godot --path . -s tests/render.gd
godot --path . -s tests/display_benchmark.gd
```

- The gameplay suite covers the viewport, camera, damage, palettes, road curves, AI, escalating heat, the wheel, the two legacy jobs and both branches of the campaign. The mission checks stage positions and velocities for repeatable contacts and drops.
- The headless benchmark samples CPU simulation time over 600 ticks per scenario after warmup. It excludes rendering. Dummy display runs still build the image sheets but skip attaching GPU sprite textures and playing audio.
- The rendering pass needs a display. It checks 28 views, including the selected bagel, a grayscale freeze and both endings, rejects frames with 500 or more draw calls, and writes disposable PNGs under `.godot/captures/`. CI uses software OpenGL for shader and scene checks.
- The fullscreen benchmark measures three 15-second intervals on the actual display. Leave the window focused. It prints adapter, resolution, VSync mode, FPS, p95/p99 frame times, frames over 20 ms and peak draw calls to `.godot/display-benchmark.json`.
- The hardware target is a 12th-generation i5, Iris Xe and 16 GB RAM at 60 FPS with VSync. Check the adapter name and frame intervals on that machine. Software rendering and CPU timings cannot establish frame pacing or absence of tearing.

## Implementation

The orthographic camera snaps its right and up coordinates to the 15-pixels-per-metre grid. The outline pass works at native resolution with four adjacent depth samples and a depth-derived normal change. Materials use three lighting bands. Fixed camera-facing foliage is batched by species and block, with cutout shadows. Static architecture uses chunked meshes with vertex colors. Cars share cached meshes by model, paint and missing panels. Sleeping cars skip integration, and a sweep along the highway limits collision pairs. Street lighting uses a pool of ten local lights plus six headlight beams.

The mission script and color palettes are JSON. All meshes, sprite sheets, portraits, lettering and audio are generated in GDScript. The source tree contains no imported image, model, sound or font files.
