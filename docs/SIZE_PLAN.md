# App size plan

Measured 2026-12-15 from the builds already on disk (archives for Golf Gone
Far, Plonk and Sorry, Mayor; packs only for Bonkaroo and Tailgate Toss).
Read a pack with `python3 tools/pck_report.py build/ios/<Game>.pck`.

## Where the bytes are

| Game | IPA | Engine binary | Pack | Asset catalog | RevenueCat |
|---|---|---|---|---|---|
| Golf Gone Far | 93 MB | 63.5 MB | 56.5 MB | 12.7 MB | 14.6 MB |
| Sorry, Mayor | 87 MB | 63.5 MB | 79.2 MB | 10.6 MB | 14.6 MB |
| Plonk | 68 MB | 63.5 MB | 35.6 MB | 3.5 MB | 14.6 MB |
| Bonkaroo | — | (63.5 MB) | 43.6 MB | — | — |
| Tailgate Toss | — | (63.5 MB) | 6.5 MB | — | — |

The engine binary is the same 63.5 MB in every game: the stock 4.7.2 template
with every module built in. The App Store encrypts it, so it barely
compresses in the download either.

What fills each pack:

- **Golf Gone Far:** 41.1 MB baked shaders, 12 MB imported assets.
- **Sorry, Mayor:** 36.4 MB broken-building scenes, 32.8 MB baked shaders.
- **Plonk:** 18.3 MB lossless textures, 15.8 MB audio.
- **Bonkaroo:** 31.6 MB lossless textures, 9.2 MB VRAM textures.
- **Tailgate Toss:** 5.3 MB baked shaders.

## Wins, biggest first

### 1. Bake only the FP16 shaders (3D games): GGF −19.5 MB, SM −15.4 MB, TT −1.7 MB

**Done in the template (2026-12-15):** `build.sh` runs `tools/strip_fp32_shaders.py`
after each export. It removes the FP32 group from the pack, keyed on its hash per
engine version (`tools/shader_groups.sh` prints the hashes after an upgrade).
Every remaining file's checksum was verified on the GGF, SM and TT packs, and the
GGF pack went from 56.5 MB to 37.1 MB. The phone check (fresh install, `--verbose`,
no "Shader cache miss") is recorded below once it has been run.

The shader baker always compiles both the FP16 and FP32 sets of the 3D
scene shader:

- `editor/export/shader_baker_export_plugin.cpp:137-139`: the comment says
  "Both FP16 and FP32 variants should be included".
- On a phone, the Metal driver always reports half-float support
  (`drivers/metal/rendering_device_driver_metal.cpp:2676`).
- The mobile renderer then picks FP16
  (`scene_shader_forward_mobile.cpp:583`).

So on iOS the FP32 half is never read. In each pack it is one of the two
equal `SceneForwardMobileShaderRD/<group>` folders.

How to fix it:

- **Engine patch.** In the editor, when the export platform is iOS, set only
  `FEATURE_FP16_BIT`. This means building our own editor from
  `~/Development/godot-src` (we already build iOS templates there).
- **No engine patch.** Have `build.sh` rewrite the pack without the FP32
  folder after export.
- **Check either fix on a phone:** first-launch time and a verbose log show
  no "Shader cache miss".

Also worth reporting upstream.

### 2. Slimmer engine binary: all games, size unmeasured until one is built

Build our own iOS release template with these options:

- `optimize=size lto=full`.
- `build_profile=` a profile made by the editor's *Engine Compilation
  Configuration* tool from the project's used classes.
- Unused modules off (XR, navigation, CSG/GridMap, video, multiplayer,
  networking, etc.).
- `disable_3d=yes` for the 2D games (Plonk, Bonkaroo).

Every option above exists in 4.7.2's `SConstruct`. How much this saves is not
known until one template is built and compared against the 63.5 MB.

- **Cost:** one template per game type, rebuilt on each engine upgrade
  (as the simulator patch already is).
- **Before we start:** read Godot's "Optimizing a build for size" page.

### 3. Sorry, Mayor broken buildings: −36 MB pack, probably to about a third

There are 102 `*_broken.tscn` files from `tools/build_fracture.gd:521-539`.
Each one holds `ArrayMesh` surfaces that are **unindexed** (every triangle
has its own 3 vertices) and **uncompressed**:

- The format is `34359738383`, with no compress flag.
- Town Hall alone is 72k vertices.

To fix it, build each surface through `SurfaceTool` and call `index()`, then
commit with `Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES`. Debris pieces may also
take a decimate. This needs a visual check that flat shading and vertex
colours still look right.

### 4. Lossy textures for big 2D art: Bonkaroo −20 MB or so, Plonk −10 MB or so

- Bonkaroo imports 400 textures as lossless (`compress/mode=0`), Plonk 16.
- Painted backgrounds and portraits usually come out 3-5× smaller as lossy
  WebP (`compress/mode=1`, quality about 0.85).
- **Disk only:** this doesn't reduce GPU memory (it still unpacks to RGBA).
  For the three 2.64 MB `c1_window_*` VRAM layers, keep VRAM mode if memory
  matters more than download size.
- Judge it per folder, by eye, on the phone.

### 5. Plonk music: −5 to −8 MB

- Music is imported as QOA (`compress/mode=2`). `menu.wav`, for example, is
  96 s mono at 32 kHz and comes out at 1.19 MB, about 99 kbps.
- Ogg Vorbis mono at 48-64 kbps would be 0.6-0.8 MB per track.
- Keep QOA for short sound effects, which are cheaper to decode.
- Needs a listening check.

### 6. Asset catalog (launch splash and icon): GGF about −3 MB download

- GGF's `SplashImage` is a 1864×2796 PNG at 4 MB, stored at both @2x and @3x.
  App thinning ships one copy to each phone.
- The 1024² `AppIcon` is 1.9 MB.
- Quantizing them (pngquant/oxipng), or making the splash a smaller image
  scaled to fit, should cut most of that.
- Sorry, Mayor is the same at 10.6 MB.

### 7. Things shipped by mistake: 1-3 MB per game

- **Bonkaroo:** ships `art/review/CONTACT_SHEET.png` (1.2 MB). Its
  `exclude_filter` lacks `art/review/*`.
- **GGF:** ships `icon.png` raw (1.15 MB) plus its import (0.8 MB). The iOS
  icon comes from the asset catalog, so `config/icon` can point at a small
  image.
- **Sorry, Mayor:** ships `assets/ui/launch.png` twice: raw (1.6 MB) and
  imported (1.2 MB).
- **RevenueCat:** the framework carries `Modules/…/arm64-apple-ios.abi.json`
  (7.6 MB on the phone, compresses well in the download). Strip `Modules/`
  from embedded frameworks in the build step.

## Template changes that follow

- Add `tools/pck_report.py` (added with this plan).
- `release-check` prints the 15 largest files and fails on any file under
  `art/review/`, `docs/` or `marketing/`.
- Default `exclude_filter` covers `art/*` except `art/export/*`, plus `docs/*`,
  `marketing/*` and `tools/*`.
- Write import guidance in `docs/PIPELINE.md`:
  - lossy WebP for large 2D art;
  - Ogg for music, QOA for SFX;
  - compress generated meshes.
- If #1 and #2 are measured on a phone, add the patched editor and the slim
  templates to the engine-upgrade steps beside the simulator patch.

## Rough totals if everything lands

These are estimates, apart from #1, which is exact pack bytes:

- **Golf Gone Far:** 93 MB IPA, about −25 MB before the engine template.
- **Sorry, Mayor:** about −45 MB before the engine template.
- **Plonk:** about −15 MB before the engine template.

The engine template (#2) comes on top of these for every game.
