# RetroDrive · Key Lento

A single-player isometric sandbox on a sunlit coastal island. Start outside Dot's Diner with $500, a pickup in the lot and a rent job from Brian. Both jobs lead into free roam. This build uses session-only progress.

Open `project.godot` in Godot 4.3 or later and press **F5**, or run `godot --path .` from the project root. No asset import or external packs are needed. The Compatibility renderer draws a 640 × 360 scene and HUD. Fullscreen at 1920 × 1080 gives exact 3× scaling. Other display sizes may show black borders.

## Controls

| Input | Action |
| --- | --- |
| WASD | Move relative to the screen. In a vehicle, W accelerates, S brakes or reverses and A/D steer. |
| Shift | Run on foot. In the seaplane, gain speed with W first, then hold Shift to climb. |
| Ctrl | Descend in the seaplane. Slow flight also loses altitude. |
| E | Talk, collect cargo or enter/exit the nearest vehicle. A gold objective takes priority when in reach. |
| E or Enter | Advance dialogue. Enter returns after BOOKED or WASTED. |
| Space | Handbrake on the road or release a crate in flight. |
| Tab + mouse | Hold to open the wheel, point at a sector, then release. Keys 1–8 select directly. |
| Right / left mouse | Aim / perform the selected action on foot. |
| M | Toggle the north-up island map. Gold is the objective. Red marks pursuing units. |
| F3 / F11 | Toggle the frame-rate and draw-call display / fullscreen. |
| R | Recover at the diner, clear heat and retry the current job segment. |

## Island jobs

**Past Due**. Press E beside Brian. Take a car to Dale at the gas station, press E and chase his ice cream van. Make four separate impacts with the van. Each must have closing speed. The reward is $500.

**Special Delivery**. Meet the contact at the trailer park, then board the floatplane beside the middle north pier. Fly toward the gold marker. The ring predicts the landing point with your current height and velocity. It turns green over the beach X. Press Space for each of two deliveries. Misses can be retried. The reward is $1,000.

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

- The gameplay suite covers damage, palettes, road curves, AI, escalating heat, controls and both mission state machines. The mission checks stage positions and velocities for repeatable contacts and drops.
- The headless benchmark samples CPU simulation time over 600 ticks per scenario after warmup. It excludes rendering. Dummy display runs still build the image sheets but skip attaching GPU sprite textures and playing audio.
- The rendering pass needs a display. It checks 12 views, including a grayscale freeze, and writes disposable PNGs under `.godot/captures/`. CI uses software OpenGL for shader and scene checks.
- The fullscreen benchmark measures three 15-second intervals on the actual display. Leave the window focused. It prints adapter, resolution, VSync mode, FPS, p95/p99 frame times, frames over 20 ms and peak draw calls to `.godot/display-benchmark.json`.
- The hardware target is a 12th-generation i5, Iris Xe and 16 GB RAM at 60 FPS with VSync. Check the adapter name and frame intervals on that machine. Software rendering and CPU timings cannot establish frame pacing or absence of tearing.

## Implementation

The orthographic camera snaps its right and up coordinates to the 15-pixels-per-metre grid. The outline pass works at native resolution with four adjacent depth samples and a depth-derived normal change. Materials use three lighting bands. Fixed camera-facing foliage is batched by species and block, with cutout shadows. Static architecture uses chunked meshes with vertex colors. Cars share cached meshes by model, paint and missing panels. Sleeping cars skip integration, and a sweep along the highway limits collision pairs. Street lighting uses a pool of ten local lights plus six headlight beams.

All game assets are generated in GDScript. The source tree contains no imported image, model, sound or font files.
