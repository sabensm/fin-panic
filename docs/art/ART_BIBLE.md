<!-- STATUS: KICKOFF (unfilled template) -->
# Art Bible: Fin Panic

> This bible defines the look, not the game design; named game objects are examples.
> Filled by `/art-direction-kickoff`. Every rule has an ID (`PL-1`, `CV-3`…) so briefs, reviews and commits can cite it.
> `docs/art/ART_DECISIONS.md` entries newer than this file win until they are folded in here.
> Version history: KICKOFF → DRAFT v0.1 (sections filled) → v1 (style frames locked).

## 0. Game & scope
_Hint: one line on the game, platform floor and what the art must do for play (readability, appeal, speed)._
- Game: `<fill>`
- Device floor: `<fill>` (e.g. iPhone 12, 60 fps)
- Art style family (from style-library): `<fill>` · finish recipe: `<fill>`
- Asset count estimate: `<fill>`

## 1. Pillars (PL-)
_Hint: 3 words/phrases that every asset must serve. Each a testable sentence._
- PL-1 `<fill>`
- PL-2 `<fill>`
- PL-3 `<fill>`

## 2. Reference board, borrow / ignore (RF-)
_Hint: per reference, what exactly we borrow and what we deliberately ignore. Ideas only, never assets. Images in `art/source/refs/`._
| ID | Reference | Borrow | Ignore |
|---|---|---|---|
| RF-1 | `<fill>` | `<fill>` | `<fill>` |
| RF-2 | `<fill>` | `<fill>` | `<fill>` |
| RF-3 | `<fill>` | `<fill>` | `<fill>` |

## 3. Shape language (SH-)
_Hint: base shapes, big-medium-small ratio, bevel width (m), proportions, silhouette rules._
- SH-1 Primary shapes: `<fill>`
- SH-2 Proportions / exaggeration: `<fill>`
- SH-3 Bevels: `<fill>` m, `<fill>` segments
- SH-4 Silhouette: `<fill>`

## 4. Palette & value (CV-)
_Hint: exact hex only. Value structure (where darkest/lightest live). Reserve accents for gameplay meaning._
| ID | Role | Hex | Notes |
|---|---|---|---|
| CV-1 | Background / world base | `#<fill>` | |
| CV-2 | Mid / props | `#<fill>` | |
| CV-3 | Hero / player | `#<fill>` | |
| CV-4 | Accent: reserved for `<fill>` | `#<fill>` | used nowhere else |
| CV-5 | Danger / negative | `#<fill>` | |
| CV-6 | Value rule | | `<fill>` (e.g. play area mid-value, hero brightest) |

## 5. Lighting, Godot Mobile recipe (LT-)
_Hint: concrete numbers for `default_env.tres` and the sun. Mobile renderer limits: few shadowed lights, no SDFGI/SSR._
- LT-1 Sun: colour `#<fill>`, energy `<fill>`, angle `<fill>`, shadows `<fill>`
- LT-2 Ambient: source `<fill>`, colour `#<fill>`, energy `<fill>`
- LT-3 Tonemap `<fill>` (default AgX), exposure `<fill>`, glow threshold `<fill>`
- LT-4 Fog / sky: `<fill>`
- LT-5 Baked: LightmapGI / ReflectionProbe `<fill>`

## 6. Materials (MT-)
_Hint: shading model, roughness/metal ranges, texture use, colour variation method._
- MT-1 Shading: `<fill>` (StandardMaterial3D / toon shader / unshaded)
- MT-2 Roughness `<fill>`–`<fill>`, metallic `<fill>`
- MT-3 Textures: `<fill>` (palette atlas / vertex colour / none)
- MT-4 Variation: `<fill>`

## 7. Line / outline (LN-)
_Hint: none, inverted hull, screen-space? Width in px at the game camera, colour rule._
- LN-1 `<fill>`

## 8. Motion & juice (MO-)
_Hint: timing (fps / easing), squash & stretch amounts, hit-stop ms, particles budget._
- MO-1 Timing / easing: `<fill>`
- MO-2 Squash & stretch: `<fill>`
- MO-3 Hit-stop / shake: `<fill>`
- MO-4 Particles: `<fill>`

## 9. UI & type (UI-)
_Hint: font(s) + licence, sizes at 390×844 points, button shape, safe areas, minimum tap 44 pt._
- UI-1 Fonts: `<fill>`
- UI-2 Sizes: `<fill>`
- UI-3 Panels / buttons: `<fill>`

## 10. Camera & framing (CM-)
_Hint: projection, fov/size, height/pitch, what must read at the smallest size on screen._
- CM-1 Camera: `<fill>` (perspective fov `<fill>` / orthographic size `<fill>`), keep_aspect width
- CM-2 Framing: `<fill>`
- CM-3 Minimum readable size: `<fill>` px on a 390×844 screen

## 11. Per-asset budgets (BU-)
_Hint: triangles, materials, texture size (≤1024 unless stated), draw calls per screen._
| ID | Asset class | Tris | Materials | Texture | Notes |
|---|---|---|---|---|---|
| BU-1 | Hero | `<fill>` | `<fill>` | `<fill>` | |
| BU-2 | Prop | `<fill>` | `<fill>` | `<fill>` | |
| BU-3 | Environment chunk | `<fill>` | `<fill>` | `<fill>` | |
| BU-4 | Whole screen | `<fill>` | draw calls `<fill>` | | |

## 12. Naming & export (NM-, EX-)
_Hint: file names, object names, material names. Export rules are fixed below; add any per-game rules._
- NM-1 Files: `snake_case`, `<class>_<name>[_vN]` (e.g. `prop_crate`), build script `build_<asset>.py`.
- NM-2 Materials: `<fill>`
- EX-1 GLB to `art/export/`, +Y up, metres, transforms applied, origin bottom-centre.
- EX-2 Built only by `art/source/scripts/build_<asset>.py`; never hand-edit a GLB.
- EX-3 `<fill>`

## 13. Do / Don't
| Do | Don't |
|---|---|
| `<fill>` | `<fill>` |
| `<fill>` | `<fill>` |

## 14. Self-grading checklist
_Hint: numbered PASS/FAIL checks run on every render before Mike sees it. Cite the rule each one tests._
1. Silhouette reads at the game camera at 390×844 (SH-4, CM-3) — PASS/FAIL
2. Grayscale: value structure matches CV-6 — PASS/FAIL
3. Only palette hex used (CV-) — PASS/FAIL
4. Within budget (BU-) — PASS/FAIL
5. Grounded: contact shadow/AO present (LT-) — PASS/FAIL
6. Export rules (EX-1, EX-2) — PASS/FAIL
7. `<fill>` — PASS/FAIL

## 15. Locked style frames
_Hint: filled when Mike picks. Path in `art/source/style_frames/`, date, what each frame locks._
| Frame | File | Locked on | Locks |
|---|---|---|---|
| `<fill>` | `<fill>` | `<fill>` | `<fill>` |
