---
name: art-direction-kickoff
description: Interview Mike, shortlist style families, fill docs/art/ART_BIBLE.md from its KICKOFF template, and plan the first style-frame session. Run once per game before any art.
argument-hint: "[optional notes on the game, e.g. 'cozy puzzle, top-down 3D']"
disable-model-invocation: true
---

# Art direction kickoff

Mike's opening notes: $ARGUMENTS

Read first: `docs/art/ART_BIBLE.md`, `docs/art/ART_DECISIONS.md`, `docs/art/style-library/INDEX.md` (and any `docs/art/style-library/NN-*.md` that exist), `CLAUDE.md`, `project.godot`, `scenes/test/art_test.tscn`.
If line 1 of the bible does not contain `STATUS: KICKOFF`, stop and ask Mike whether he really wants to redo the bible (it would replace an existing direction).

Work through these steps in order. Stop for Mike's answer wherever a step asks for it; never invent his answers.

## 1. Interview (5 questions, one message)
Skip any question already answered in the notes above; confirm instead.
1. Genre and core loop in one sentence.
2. Camera and dimension: 2D or 3D? Top-down, side, 3/4, first/third person, orthographic or perspective?
3. Mood in exactly 3 words.
4. 3 reference games (or films/illustrators) and what he likes in each.
5. Budget and device floor: oldest iPhone that must hold 60 fps, how many unique assets, how much time for art.

## 2. Shortlist 3 families
From `style-library/INDEX.md`, pick the 3 families that fit best. For each: number + name, **why it fits** (tie to his answers), **cost** (asset-time per prop, shader work, Mobile-renderer risk on the device floor), **risk** (what tends to go wrong, e.g. outlines shimmer on small screens, LightmapGI bake time). Recommend one. Wait for his pick.

## 3. Optional finish recipe
Offer a base + finish recipe on a palette: **Shape** + **Surface** + **Light** + **Line** + **Motion** (e.g. Shape 03 chunky toy + Surface 15 candy gloss on rewards + Light 05 bright AgX + Line none + Motion squash/stretch, on a 31 cozy pastel palette). Mike may skip this.

## 4. Fill the bible
Fill **every** section of `ART_BIBLE.md` with concrete values: exact hex, metres, triangle counts, texture sizes, fov, energies, ms. Give every rule an ID (`PL-1`, `CV-3`…). No `<fill>` may remain; if a value is unknown, choose a sensible starting value and mark it `(starting value, confirm in style frames)`.
- §5 Lighting must be a working Godot Mobile recipe (properties of `default_env.tres` and the sun).
- §11 budgets: textures ≤1024 unless Mike asks for more.
- §14 checklist: 7-12 numbered PASS/FAIL checks, each citing the rules it tests.
- Replace line 1 with `<!-- STATUS: DRAFT v0.1 -->`.
- Copy the palette into `art/source/scripts/lib_style.py` `PALETTE` (names = CV IDs/roles).
Show Mike the filled bible summary (pillars, palette swatches as hex, lighting, budgets) and apply his corrections.

## 5. Log and import
- Add the first `ART_DECISIONS.md` row: today's date, his key words quoted, "Bible v0.1 from kickoff: family NN + recipe", IDs = all, status Applied.
- In `CLAUDE.md`, replace the `<!-- ART-IMPORTS: ... -->` comment with two lines: `@docs/art/ART_BIBLE.md` and `@docs/art/ART_DECISIONS.md`.
- Commit: `Art bible v0.1 (kickoff)`.

## 6. Propose Session 1 (then stop)
Propose: **2 style frames × 3 deliberate variants each**:
- Frame A: the hero object/area on its base, at the game camera.
- Frame B: a wider in-game view (a real play moment) at 390×844.
- Variants differ on one deliberate axis each (e.g. value contrast, bevel size, saturation), named and tied to rule IDs.
Say which build scripts you will write and the budgets you will hold to. **Stop and wait for Mike's go.** After he picks a variant: save the frames to `art/source/style_frames/`, fill §15, fold the pick into the bible, set line 1 to `<!-- STATUS: v1 -->`, log the decision, commit.

Remember the Blender safety rule: commit before any Blender/MCP session; the MCP socket stays on localhost.
