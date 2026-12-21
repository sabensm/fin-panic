# Art pipeline

```
ART_BIBLE.md ──► build_<asset>.py (Blender, art/source/scripts) ──► art/export/<asset>.glb ──► Godot import ──► scene
      ▲                    │ renders: game cam, 390×844, grayscale, 3/4, wire          │
      └── ART_DECISIONS ◄──┴────────────── /art-review (Mike's feedback) ◄───────────────┘
```

## Order for a new game
1. `/art-direction-kickoff`: interview, pick a style family, fill the bible (DRAFT v0.1).
2. Session 1: 2 style frames × 3 variants. Mike picks; bible becomes v1, frames go in `art/source/style_frames/`.
3. `/art-asset <name>` per asset; `/art-review` on feedback.

## Rules
- **Scripts are the source.** `.blend` files are optional working files; the GLB must be reproducible with `blender -b --factory-startup -P art/source/scripts/build_<asset>.py`.
- `lib_style.py`: palette (copied from bible CV-), materials, bevelled boxes, bottom-centre origin, triangle counts. `export_glb.py`: the one GLB exporter (+Y up, metres, transforms applied).
- `art/source/` has a `.gdignore`, so Godot never imports `.blend` or reference files. `art/export/` is imported.
- Materials/shaders shared across assets go in `assets/materials/`; textures in `assets/textures/` (≤1024 unless the bible says otherwise); HDRIs/sky in `assets/env/`.
- Binary files go through Git LFS (`.gitattributes`). `*.import` files are tracked.
- Commit before every Blender/MCP session. The Blender MCP socket is localhost-only.

## Third-party assets
- Per game, list packs in a manifest (copy `tools/cc0_manifest.example.json`) and run `tools/fetch_cc0.sh <manifest>`. It downloads to `assets/third_party/<pack>/`, keeps only the listed files and appends a ledger row to `assets/third_party/LICENSES.md`.
- Sites that need a browser: download the zip by hand into `art/source/incoming/` (git-ignored) and re-run the script; it picks it up from there.
- CC0 only, unless the manifest entry says `CC-BY` and gives `credit` text.

## Checks
- `tools/smoke_test.sh`: tool versions, headless import, art_test render, MCP checks, LFS.
- Grade renders with the bible's §14 checklist before showing Mike.
