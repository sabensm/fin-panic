---
paths: ["art/**", "assets/**", "scenes/**"]
---
# Art guardrails

1. `docs/art/ART_BIBLE.md` is the authority (newer `ART_DECISIONS.md` entries win). Cite rule IDs for every art choice. In KICKOFF state, make no art: run `/art-direction-kickoff`.
2. Assets come from `art/source/scripts/build_<asset>.py`. Never hand-edit a GLB; change the script and re-export.
3. Colours only from the bible palette (CV-). No ad-hoc hex.
4. Budgets from the bible (BU-). No texture above 1024 px unless the bible says so.
5. Every third-party file gets a row in `assets/third_party/LICENSES.md` (CC0 preferred, CC-BY with credit, no trademarks).
6. Self-grade against the bible checklist (§14) before showing Mike anything.
