================================================================================
PSX MIAMI STREETS & BEACH PACK — FREE TASTER (20 HERO ASSETS)
================================================================================

Welcome to the FREE 20-Asset Taster of the PSX Miami Streets & Beach Pack!
Test the authentic late-90s PlayStation 1 (PSX) modular scale, crisp Closest-
filtered palette pipeline, and glowing `_NightOn` neon materials right inside
your own game engine before grabbing the full Mega-Pack.

--------------------------------------------------------------------------------
UNLOCK THE FULL 225-PROP MEGA-PACK!
--------------------------------------------------------------------------------
Love how these 20 assets drop into your scene? Upgrade to the complete
PSX Miami Streets & Beach Mega-Pack (225+ Props, 53 Unique Base Meshes):

  >>> GET THE FULL 225-PROP MEGA-PACK ON ITCH.IO:
      [INSERT_FULL_MEGAPACK_ITCH_URL]

  Full Mega-Pack Additions:
    * 5 Hero Assets: Lifeguard Tower, Tall Royal Palm, 80s Convertible Car,
      Neon Flamingo Sign, and Retro Surfboard (in 5 variants including _Sunset!)
    * 25+ Extra Street & Alley Props: Bus Stop Shelter, Payphone Booth,
      80s Boombox, Parking Meter, Fire Hydrant, US Mailbox, Wheelie Bins,
      Neon Palm Window Sign, Rooftop AC, Security Shutters, Zebra Crossings
    * Tropical Beach Foliage & Pre-Assembled Block Clusters for rapid level art!

--------------------------------------------------------------------------------
WHAT'S INCLUDED IN THIS FREE TASTER (20 ASSETS)
--------------------------------------------------------------------------------
  - glb/               (20 Binary glTF 2.0 hero assets with embedded palette)
  - fbx/               (20 Binary FBX hero assets with embedded palette)
  - miami_palette.png  (128x128 64-color PSX Miami pastel/neon swatch atlas)
  - LICENSE.txt        (unlimited commercial game & video license!)

--------------------------------------------------------------------------------
GAME ENGINE IMPORT SPECS (KEEPING CRISP PSX PIXELS)
--------------------------------------------------------------------------------
All 20 assets share the single 128x128 texture `miami_palette.png`, have clean
bottom-center (Z = 0) origins, and snap to a 4m / 0.25m modular grid.

[GODOT 4 — Recommended: GLB]
  1. Drag `glb/` directly into your Godot project.
  2. Nearest-neighbor (`Closest`) texture filtering and `_NightOn` emissive
     strength are embedded automatically in every `.glb` file.
  3. Enable Glow in `WorldEnvironment` to make `_NightOn` neon signs shine.

[UNITY (Built-in / URP / HDRP) — GLB or FBX]
  1. Import `fbx/` and `miami_palette.png` into `Assets/`.
  2. Set `miami_palette.png` -> Filter Mode: Point (no filter),
     Compression: None, Generate Mip Maps: Off.
  3. Enable Emission on `PSX_Miami_Emissive_*` materials (HDR Intensity ~3.0)
     and add a Bloom post-processing volume for neon glow.

[UNREAL ENGINE 5 — GLB or FBX]
  1. Import `.glb` or `.fbx` via Content Drawer (scale is metric, 1 unit = 1m).
  2. Open `miami_palette` texture -> Filter: Nearest, Mip Gen: NoMipmaps,
     Compression: UserInterface2D (keeps crisp palette swatches artifact-free).
  3. Multiply `miami_palette` by ~3.5 into Emissive Color on `_NightOn` slots.

--------------------------------------------------------------------------------
ENJOYING THIS FREE TASTER? LEAVE A 5-STAR RATING!
--------------------------------------------------------------------------------
If this Free Taster saved you time or sparked an idea for your retro game or
video, a quick 5-star rating on itch.io means the world and helps support more
free PSX asset releases!

Full 225-Prop Mega-Pack: [INSERT_FULL_MEGAPACK_ITCH_URL]
================================================================================
