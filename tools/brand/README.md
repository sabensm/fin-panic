# Chomp Chase: name, logo and icon concepts (2026-12-24, waiting for Mike's pick)

Everything is made from the game's own models and Fredoka's outlines. Output: `art/source/brand/` (`svg/`, `png/`, `icons/`, `comps/`). Those were the first-round marks (not used); Fredoka left the game on 2026-12-25, so to rerun `glyphs.gd` first restore `assets/fonts/fredoka-700.woff2` from commit c7ea164.

1. `SIZE=2048 godot --path . res://tools/brand/poses.tscn --resolution 320x240` : posed characters, transparent (`tools/out/brand/`; `SHOT=smug` for one)
2. `godot --headless --path . --script res://tools/brand/glyphs.gd` : letter outlines -> `glyphs.json` (only if the font changes)
3. `python3 tools/brand/marks.py` : wordmarks, colour, navy and white (needs Pillow)
4. `python3 tools/brand/icons.py` : icons, 1024 px, no alpha (needs Pillow, numpy)
5. `python3 tools/brand/comps.py` : full logo, title screens, key art. First: `NAME=home_hud tools/shots/title.sh home`,
   `NOHUD=1 NAME=home_clean tools/shots/title.sh home`, and `NOHUD=1 WHEN=caught EVERY=0.1 COUNT=14 OUT_DIR=$PWD/tools/out/fin`
   with shots.tscn at 1400x800 and `-- --debug-save=fresh --autoplay --lazy --shark=tiger`

## Round two: Pool Floats (`r2/`)
Brand-only 3D art, made in code and rendered in Blender's Cycles (nothing from the game, no outside files or fonts).
- `studio.py` materials, water, light, camera · `ring.py` the bitten swim ring · `shark.py` the hero shark · `letters.py` the logo's own alphabet.
- `go.sh icons3d PIC=mark|bullseye|owner [NIGHT=1]`, `go.sh logo3d [SHARK=1] [PIC=clear]`, `go.sh keyart SHAPE=wide|tall`; add `RES=1024 SPP=64 OUT=name`. Pictures land in `tools/out/r2/`; the picked ones are copied to `art/source/brand/round2/`.
- `python3 tools/brand/r2/flat.py` draws the flat SVG and PNG marks from the same letters.
