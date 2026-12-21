---
name: art-asset
description: Brief, build (from a Blender script), export, place in Godot and self-grade one art asset against the art bible.
argument-hint: "<asset name and what it is, e.g. 'prop_crate: wooden supply crate the player smashes'>"
disable-model-invocation: true
---

# Art asset: $ARGUMENTS

## Gate (check before anything else)
1. Read `docs/art/ART_BIBLE.md` and `docs/art/ART_DECISIONS.md` (newer decisions win).
2. If line 1 of the bible contains `STATUS: KICKOFF`: **refuse**. Tell Mike to run `/art-direction-kickoff` first.
3. If §15 "Locked style frames" has no locked frame and this request is not itself a style frame: **refuse**. Style frames come before production.
4. Commit (or confirm the tree is clean) before opening a Blender/MCP session. The MCP socket stays on localhost; never change its host.

## 1. Brief (show Mike, then continue unless something in ASK ME needs an answer)
- **WHAT**: the asset and its gameplay job.
- **FEEL**: which pillars (PL-) it serves.
- **REFERENCES**: RF- rows that apply; borrow/ignore.
- **SHAPE**: SH- rules, big-medium-small breakdown.
- **SIZE + BUDGET**: metres, tris, materials, texture (BU-).
- **MUST READ AT**: the game-camera size on a 390×844 screen (CM-3).
- **DELIVER**: `art/source/scripts/build_<asset>.py`, `art/export/<asset>.glb`, renders.
- **ASK ME**: open questions only.

## 2. Build
- Blockout render first (primitives, correct size, at the game camera). Commit before the Blender session.
- Write `art/source/scripts/build_<asset>.py` using `lib_style.py` (palette, bevels, origin) and `export_glb.py`. Run it headless: `blender -b --factory-startup -P art/source/scripts/build_<asset>.py`, or through the Blender MCP when interactive work helps. The script is the source of truth; never hand-edit the GLB.
- Review renders to `art/source/renders/<asset>/`: game camera, a 390×844 copy, grayscale, 3/4 view, wireframe.

## 3. Export and place
- GLB to `art/export/<asset>.glb` (EX-1: +Y up, metres, transforms applied, origin bottom-centre).
- Instance it in `scenes/test/art_test.tscn` (or a copy for the asset), then grab a Godot screenshot: `godot --path . --write-movie art/source/renders/<asset>/godot.png --quit-after 5 --fixed-fps 30 scenes/test/art_test.tscn` (or the Godot MCP run + screenshot).

## 4. Report
A checklist table: each bible §14 item with PASS/FAIL and the rule IDs, then the actual numbers vs budget (tris, materials, texture px), then any **decisions proposed** (bible edits for Mike to OK; log them in ART_DECISIONS.md as Proposed). Show the renders.
