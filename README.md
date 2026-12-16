# Sci-Fi Corridor Kit

A stylized low-poly modular sci-fi corridor pack for space-station and spaceship interiors: shooters, survival and horror, sims, tabletop maps and prototypes.
Works with Unity, Unreal, Godot, and any engine that loads FBX, GLB/glTF, or OBJ.

## Contents

- **98** unique models in 13 categories (see `contents.txt` for the full list with vertex/triangle counts and sizes)
  - **Walls (14):** 2 m modular wall panels: plain, blue stripe, ribbed, vent grille, pipes, cables, porthole, wide viewport, screen panel, hazard, damaged, doorway, wide doorway, plus a corner post
  - **Floors & Ceilings (11):** 2 m floor tiles (diamond plate, grate, lit strips, hazard zone, hatch, damaged) and 2 m ceiling tiles (plain, light panel, vent, pipes, hatch with ladder)
  - **Corridor Modules (10):** 2 x 2 m corridor cells with floor, ceiling lights and walls: straight, pipes, window, corner, T junction, X junction, end cap, bulkhead door, airlock, plus steel stairs
  - **Doors (6):** sliding single, sliding double, blast door, round hatch, laser security gate, pressure hatch
  - **Lighting (5):** wall sconce, emergency beacon, floodlight stand, pendant dome lamp, neon column
  - **Pipes & Cables (9):** pipe pair, 90 degree elbow, tee with valve wheel, vertical pipe bundle, straight duct, fan unit, cable swag, cable tray, cable reel
  - **Signs & Markings (6):** exit arrow, hazard triangle, radiation, biohazard, medical, deck number
  - **Consoles & Terminals (9):** bridge console, engineering console, wall terminal, standing terminal, hologram table, monitor bank, desk workstation, pilot chair, comms station
  - **Cargo & Storage (8):** small crate, large crate, crate stack, cargo container, fuel barrel, hazmat barrel, gas canister rack, loaded pallet
  - **Habitation (7):** locker, locker row, bunk bed, mess table with benches, vending machine, shelf unit, hydroponic planter
  - **Cryo & Lab (4):** cryo pod (closed and open), upright cryo tube, medbay scanner bed
  - **Machinery (5):** reactor core, generator, power cell rack, coolant tank, server rack
  - **Robots & Security (4):** hover drone, cleaning bot, sentry turret, security camera
- Formats per model: **FBX** (texture embedded), **GLB** (texture embedded), **OBJ + MTL** (+ palette PNGs next to the OBJs)
- Combined Blender source: `scifi_corridor.blend` (textures packed; one collection per category)
- Preview grid, hero renders, screenshots and per-model thumbnails in `renders/`

## Texture / material

Every model uses **one shared material** and **one 128×128 palette texture** (`textures/sc_palette.png`):
flat colour swatches, so a whole station can share a single material and batch well.
Recolour everything (e.g. rusty freighter or clean white lab) by editing the palette PNG.

`textures/sc_palette_emission.png` is an optional emission mask (ceiling and strip lights, screens, LEDs, beacons, holograms,
the reactor core and cryo glow). Use it as the emissive map if you want glowing lights and displays; ignore it otherwise.

Tip: set the texture filter to **Point / Nearest** (bilinear also works, the swatches are 16 px) and keep
compression off for the 128 px palette.

## Modular grid

- Grid cell = **2 m**. Floor tiles and ceiling tiles are 2 × 2 m; floor top surface at **0.1 m**; walls are **2 m long, about 0.35 m thick (trim included), 3 m tall**.
- Wall panels, doorways and doors sit on cell edges (origin = wall centre line at the base). Their detailed (interior) face looks toward **−Y**;
  rotate 90° steps to face the corridor. The back (+Y) side is a plain bolted-panel exterior.
- Corridor modules (`corridor_*`) are complete 2 × 2 m cells (floor, walls, corner posts, ceiling with lights). Origin = cell centre on the floor.
  Straight runs along X; the corner is open to +X/+Y; the T is open to −X/+X/+Y; the end cap is open to +X.
- Ceiling tiles (`ceiling_*`) keep their 3 m height (origin at the cell centre on the floor plane) so they snap straight onto 3 m walls.
- `wall_doorway` (1.24 × 2.3 m) takes `door_sliding_single`, `door_pressure_hatch` and `door_security_laser`; `wall_doorway_wide` (1.7 × 2.35 m) takes
  `door_sliding_double` and `door_blast`. Doors share the wall origin, so drop them at the same position.
- `stairs_steel` climbs 1.5 m over one 2 m cell.

## Scale & conventions

- Units: **meters**
- Origin: **base center** (every prop sits on the ground plane at 0,0,0; modular pieces use the grid-cell pivots described above)
- Transforms applied; flat-shaded low-poly geometry; clean names (`wall_doorway`, `crate_large`, `door_blast`, ...)
- Polycounts: 80–6548 tris per model (props mostly under 1,000; full corridor cells up to a few thousand)

## Engine tips

- **Godot 4:** drag the `.glb` files in. Materials and texture come along. Use GridMap with a 2 m cell size.
- **Unity:** use FBX or GLB (glTFast). Material uses the palette as Albedo; set grid snapping to 2.
- **Unreal:** import FBX; create one material with `sc_palette.png` as Base Color and reuse it.

## License

**Royalty-free for use in commercial and non-commercial games and media.**

You **may**: use the assets in games, apps, films, streams and other projects (including paid ones); modify meshes and textures for your project.

You **may not**: resell, redistribute or share the assets (original or modified) as stand-alone assets or as part of another asset pack; claim authorship of the original assets.

© LensReady Assets: https://lensreadyassets.itch.io
