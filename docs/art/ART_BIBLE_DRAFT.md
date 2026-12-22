<!-- STATUS: DRAFT v0.1, waiting for Mike's OK. Not in force: ART_BIBLE.md is replaced by this file once he agrees. -->
# Art Bible: Fin Panic

> This bible defines the look, not the game design. Every rule has an ID so briefs, reviews and commits can cite it.
> `docs/art/ART_DECISIONS.md` entries newer than this file win until they are folded in here.
> Values marked (sv) are starting values: confirm them on the first finished test piece or on a phone.
> Marked **[OPEN]**: Mike hasn't ruled on it yet; the text is the recommendation.

## 0. Game & scope
- Game: one-thumb endless swim. Goofy sharks hunt you one at a time; islands let you rest. The art's first job is to be read at a glance on a phone.
- Device floor: 60 fps on iPhone 17 Pro (measured with today's characters, not yet with this world); iPhone 12 as the target for older phones (sv, untested).
- Style family: 01 low-poly shapes, but rounded and smooth-shaded with no visible triangles (Mike, 2026-12-21). Finish: flat clean colour, soft painted crease shadow, light rim, small wet glint. No textures on models.
- Base look: **Lagoon**. Bath Toys and Postcard are kept as themes (§16).
- Asset count for Lagoon (sv): 5 islands (beach, sandbar, palm, lighthouse, raft), 6 pickups, 9 hazards and set pieces, 4 sea-floor pieces.

## 1. Pillars (PL-)
- PL-1 **Read it in a blink.** Shrunk to 200 px wide, a mid-swim frame still shows where the shark, the danger and the reward are.
- PL-2 **A holiday that went wrong.** Everything belongs to a sunny beach day; the panic comes from the characters. Nothing is scary, gory or grim.
- PL-3 **Soft and squeezable.** Every object looks as if it would squash if you pressed it. No hard corner, no visible triangle.
- PL-4 **The sea is the stage, not the show.** If the eye goes to the water first, the water is wrong.

## 2. Reference board (RF-)
| ID | Reference | Borrow | Ignore |
|---|---|---|---|
| RF-1 | Sneaky Sasquatch (Mike's reference) | Simple chunky shapes, friendly humour, flat colour | Visible facets, muted forest palette |
| RF-2 | Our own swimmer and sharks | The standard to match: shader, roundness, painted creases, ping-pong eyes | Nothing |
| RF-3 | Real shallow lagoons from the air | Pale sand to azure steps, soft sun net, shadows on the sea floor | Realistic waves, reflections, murk |

## 3. Shape language (SH-)
- SH-1 Primary shapes: pebbles, pillows and fat tubes, laid out as a coarse cage and rounded by subdivision (`lib_character.py`).
- SH-2 Exaggeration: props are 1.25-1.5x life size next to the swimmer; thin things (poles, ropes, stems) at least 0.12 m thick.
- SH-3 Roundness: edge radius at least 0.05 m, or 15% of the object's smallest side if that is larger. No boxes, plain cylinders or cones.
- SH-4 Silhouette from above: each prop is recognisable as a flat black shape seen from the game camera. If the top view is only a circle, change the pose or cut it open (the coconut is halved to show white).
- SH-5 Big, medium, small: one big form, one or two medium, few small. Details under 0.15 m are left out.
- SH-6 Faces: living things get ping-pong eyes on top. Objects never get faces.

## 4. Palette & value (CV-), Lagoon
**On the water, each of these colours has one job.** UI buttons and the swimmer's outfit are exempt.

| ID | Role | Hex | Notes |
|---|---|---|---|
| CV-1 | Water | `#42C4F5` base, `#7AE3F2` pale patches, `#2EB3F0` deep patches | Azure, never teal: the Hammerhead is teal |
| CV-2 | Shallows | `#75E0D1` to `#EDEDBD` | Only around islands |
| CV-3 | Swimmer (default) | cap `#F2412E`, suit `#FFC21F` and `#FFF6E0` | Warm on cool; foam trail always white |
| CV-4 | **Gold: take it** | shell `#FFB81F` / `#FFDF7A`, pickup ring `#FFC52E`, best line `#FFD23F` | Every full pickup sits in a gold ring; nothing else does |
| CV-5 | **Strike red: about to hit you** | `#FF2A1F`, starting at `#FF7514`, rails `#FFF2D9` | Shark ring, strike lane, boat lane. No red props on the water |
| CV-6 | **Purple: it stings** | `#C65BE0` / `#F0B8FA` | Jellyfish only |
| CV-7 | **Buoy green: the way through** | `#1FB86A` + white | Gap buoys and flags only |
| CV-8 | Rope and net | cream `#FFF6E6`, navy `#1F3F66`, net `#8A5A35` | Barriers read as a solid line |
| CV-9 | Sand | `#FFE0A0`, top `#FFECC2`, wet `#E9BE7C`, shadow `#E2B878` | |
| CV-10 | Plants | leaf `#3FA845` / `#5CC252`, rib `#9BE06A`, grass `#7CCB4E` | On land only, warmer than CV-7. Seaweed: dark teal `#1F7A6B` |
| CV-11 | Wood and stone | `#B97B48`, `#9A6238`, rock `#A9B4C4` | |
| CV-12 | Sea floor pieces | `#5DBFC6`, `#7CCDC2`, `#55AFC8`, `#90D6E0` | Within 16 ΔE of a water colour: never mistaken for a pickup |
| CV-13 | Ink pickup | `#3B3F8F` | Moved off purple, which means sting |
| CV-14 | Boats | white hull; stripes navy, `#FF8F3A` or `#2BA6A4` | No red boats |

- CV-15 Contrast rule: every shark's back is at least 20 ΔE (CIE76) from the open water, in every theme. Lagoon measured 2026-12-21: Great White 24, Hammerhead 27 (11 in the old water), Megalodon 42, Bull 80, Tiger 111.
- CV-16 Value rule: water is light-to-middle (L 69-85). Rewards and foam are the lightest things, sharks the darkest.

## 5. Lighting, Godot Mobile recipe (LT-)
- LT-1 One soft sun, worked out in `character.gdshader`: direction (-0.396, 0.788, 0.472), sun `(0.92, 0.84, 0.72)`, sky `(0.50, 0.62, 0.74)`, sea bounce `(0.30, 0.52, 0.58)`. Characters and props use this same shader.
- LT-2 Scene light for anything not yet on that shader: `DirectionalLight3D` rotation (-52, -40, 0), `#FFF1D6`, energy 0.85; ambient `#CFEFFF`, energy 0.42. Remove both once the world is converted.
- LT-3 Tonemap Linear, exposure 1.0, glow off, so palette colours reach the screen as written.
- LT-4 No fog and no sky; background `#7FD6EA`.
- LT-5 No lightmaps or probes. Crease shadow is painted into vertices at build time (`ao` 0.50-0.55).
- LT-6 Shadows are drawn, not rendered: floating things drop a soft blob on the **sea floor**, offset away from the sun; palms and huts lay a flat `CV-9 shadow` shape on their own sand. Real-time shadows go off once every prop has one.

## 6. Materials (MT-)
- MT-1 Models: `character.gdshader`, unshaded with built-in light. No StandardMaterial3D in finished art.
- MT-2 Finish: `rim` 0.24, `gloss` 0.22 for everything; sand, rock and leaves `gloss` 0.05 (sv).
- MT-3 No textures on models: vertex colour only. The water may use one tiling noise texture, 256 px (sv), to replace costly shader maths.
- MT-4 Water is two layers: an opaque painted sea floor 2.6 m down, and a see-through surface (alpha 0.20) carrying foam and glints. Sunk sharks must stay visible through it (the Great White's tell).
- MT-5 Sun net: wide, soft, broken up, 15% strength at most, and only over pale patches.
- MT-6 Glints: a few short curved strokes. Never dots.
- MT-7 Foam: one fat scalloped line at the sand and one thin broken line breathing out from it.

## 7. Line / outline (LN-)
- LN-1 No outlines on models. White foam is the outline: every swimmer and shark at the surface sits on it.

## 8. Motion & juice (MO-)
- MO-1 All motion is code. Idle bob 0.10 m at about 0.5 Hz; pickups turn slowly. UI pops 0.25-0.35 s, back ease-out.
- MO-2 Squash and stretch: 8% idle (jelly), 13% on a gulp, 20% at most.
- MO-3 Perfect dodge: slow motion at 25% speed, held 0.16 s, eased out over 0.22 s. Camera shake only on hits, perfect dodges and the Megalodon.
- MO-4 Particles: 12 fat drops per splash, 60 on screen at most (sv).
- MO-5 The world moves slower than the danger: palms sway under 4 degrees over 3 s or more (sv). Only strike warnings may flash.

## 9. UI & type (UI-)
- UI-1 Font: Fredoka Bold (SIL OFL 1.1), ink `#13324A`.
- UI-2 Sizes on the 720-wide base: distance 76, headings 44-84, buttons 28-48, body 24-32, never under 22.
- UI-3 Cards: cream `#FFF6E6`, corner radius 44. Buttons: rounded with a darker lower lip; coral `#FF6B4A` for swim, green `#2FC97E` for yes, purple `#7B4FD6` for the wardrobe. Taps at least 44 pt.
- UI-4 **[OPEN]** Light tidy-up only: round stamina bar to match the cards, gold shell icon (CV-4), and pictures of the real item in the wardrobe instead of coloured circles.
- UI-5 Text over water always has the ink outline, and never fades to grey.

## 10. Camera & framing (CM-)
- CM-1 Perspective, fov 40, keep width; 26 m up, 11 m behind, looking 3.5 m ahead. Rest: 9.5 m up, 6.5 m behind.
- CM-2 About 20 m of sea across the screen: roughly 18 pt per metre on a 390 pt wide phone.
- CM-3 Smallest thing that matters in play: 18 pt across. Shells are therefore about 1.2 m wide in the model.
- CM-4 Nothing on an island may hide the swimmer: tall things stand behind or beside the landing side.

## 11. Per-asset budgets (BU-), all (sv) except BU-1
| ID | Asset class | Tris | Materials | Texture | Notes |
|---|---|---|---|---|---|
| BU-1 | Character | 10-19k | 1 shader | none | As built |
| BU-2 | Pickup, shell, buoy | 300-1,500 | 1 | none | Repeated ones drawn as MultiMesh |
| BU-3 | Jelly, junk, boat | 1-4k | 1 | none | |
| BU-4 | Island | 12k at most | 1 | none | The style-frame island is 35k and must come down |
| BU-5 | Sea floor piece | 1k at most | 1 | none | |
| BU-6 | Whole screen | 150k at most | 120 draw calls at most | 1 x 256 px | Two full-screen water layers, no more |

## 12. Naming & export (NM-, EX-)
- NM-1 Files: `snake_case`, `<class>_<name>` (`island_palm`, `pickup_coconut`, `hazard_jelly`, `floor_reef`), built by `build_<asset>.py`.
- NM-2 Materials: `character` for every model; water shaders in `assets/shaders/`.
- EX-1 GLB to `art/export/`, +Y up, metres, transforms applied. Origin bottom-centre on land, at the waterline for anything that floats.
- EX-2 Built only by `art/source/scripts/build_<asset>.py`; never hand-edit a GLB.
- EX-3 In the `.import`: `generate_lods` and `ensure_tangents` off.
- EX-4 Theme colours live in one palette per theme, never inside a prop's own code.

## 13. Do / Don't
| Do | Don't |
|---|---|
| Judge every prop from the game camera at phone size | Approve a prop from a close-up |
| Let big calm areas of water stay empty | Fill gaps with sparkle, dots or fish |
| Get humour from pose and proportion | Get humour from text or signs on props |
| Use white foam to separate a shark from the sea | Add dark outlines or glows |

## 14. Self-grading checklist
1. Silhouette reads from the game camera at 390 pt wide (SH-4, CM-3)
2. No visible triangle, box or plain cylinder at rest-camera distance (PL-3, SH-3)
3. At 200 px wide: shark, danger and reward found in a blink (PL-1)
4. Gold, strike red, purple and buoy green appear only in their own jobs (CV-4 to CV-7)
5. All five sharks at least 20 ΔE from the open water (CV-15)
6. Greyscale: rewards and foam lightest, sharks darkest (CV-16)
7. Only palette colours used (CV-, EX-4)
8. Same light and finish as the swimmer standing next to it (LT-1, MT-1)
9. Grounded: painted crease shadow, plus a sand or sea-floor shadow (LT-5, LT-6)
10. Within budget; 60 fps with `--perf` on the phone (BU-)
11. Swimmer not hidden while resting (CM-4)
12. Export rules (EX-1 to EX-3)

## 15. Locked style frames
| Frame | File | Locked on | Locks |
|---|---|---|---|
| A. Lagoon | `art/source/style_frames/kickoff_a_lagoon.png` | 2026-12-21 (picked; locks when this draft is agreed) | Base look: water, palette, prop shapes |
| B. Bath Toys | `art/source/style_frames/kickoff_b_bath_toys.png` | theme, later | Mood and colours only |
| C. Postcard | `art/source/style_frames/kickoff_c_postcard.png` | theme, later | Mood and colours only |

## 16. Themes and distance (TH-)
- TH-1 Lagoon is finished first. No theme work starts until it has shipped-quality art and passes on a phone.
- TH-2 A theme swaps the palette, the water shader and the foam. Prop shapes stay the same, so a theme costs days of colour work, not a second set of models. (The frames show different palm shapes per look; those are dropped.)
- TH-3 The job colours (CV-4 to CV-7) keep their meaning in every theme and may only shift in shade.
- TH-4 Bath Toys: water `#165ED9` / `#2175ED`, shallows `#29B3F5`, glints `#6BB8FF`, thick bubbly foam. Postcard: water `#A7E0D1` / `#97D7CC`, wave marks `#6BC2BD`, foam `#FFF9E6`, long shadows; its foam and swimmer need more contrast before it can ship.
- TH-5 **[OPEN]** How players get themes: a "Seas" tab in the wardrobe, bought with shells.
- TH-6 **[OPEN]** Distance changes the furniture, not the colours: reef and sandbars near the beach, a sunken boat and buoys further out, big dim shapes below from about 1,000 m. Replaces the earlier noon-to-dusk idea, because every time of day would have to be tuned and tested again in every theme.
