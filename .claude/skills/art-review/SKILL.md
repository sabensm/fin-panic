---
name: art-review
description: Grade art against the bible checklist, translate Mike's feedback into concrete fixes, log his direction, fix in the build scripts and show before/after. Use when Mike reviews or critiques an asset, render or screen.
argument-hint: "<asset or screen> [Mike's feedback in his words]"
---

# Art review: $ARGUMENTS

1. **Read** `docs/art/ART_BIBLE.md` and `docs/art/ART_DECISIONS.md`. If the bible is in KICKOFF state, stop and point to `/art-direction-kickoff`.
2. **Grade** the current render (game camera + 390×844 + grayscale) against the bible §14 checklist: a PASS/FAIL table citing rule IDs.
3. **Translate** Mike's words into fixes using his vocabulary:
   | Mike says | Fix |
   |---|---|
   | busy | regroup big-medium-small; remove small detail |
   | flat | more value contrast + rim light |
   | floating | contact shadow / AO |
   | cheap / plastic | roughness up + colour variation |
   | off-model | recheck palette, bevels, proportions against the bible |
   | weak | anticipation, squash, hit-stop |
   | hard to read | squint test, simpler silhouette |
   | too dark | environment / ambient energy up |
   Words not in the table: propose your best reading and ask.
4. **Log** his direction in `ART_DECISIONS.md` (date, his words quoted, decision, bible IDs, status Proposed) and **propose the bible diff**. Apply the bible edit only after his OK, then mark the row Applied.
5. **Fix** in the build scripts (`art/source/scripts/`), never in the GLB. Commit before any Blender/MCP session.
6. **Show before/after** renders from the same camera, plus the re-graded checklist.
