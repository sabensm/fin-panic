<!-- STATUS: v1 (locked by Mike 2026-12-21) -->
# Art Bible: Fin Panic

> This bible defines the look, not the game design. Every rule has an ID so briefs, reviews and commits can cite it.
> `docs/art/ART_DECISIONS.md` entries newer than this file win until they are folded in here.
> Values marked (sv) are starting values: confirm them on the first finished test piece or on a phone.

## 0. Game & scope
- Game: one-thumb endless swim. Goofy sharks hunt you one at a time; islands let you rest. The art's first job is to be read at a glance on a phone.
- Device floor: 60 fps on iPhone 17 Pro (measured with today's characters, not yet with this world); iPhone 12 as the target for older phones (sv, untested).
- Style family: 01 low-poly shapes, but rounded and smooth-shaded with no visible triangles (Mike, 2026-12-21). Finish: flat clean colour, soft painted crease shadow, light rim, small wet glint. No textures on models.
- Base look: **Lagoon**. Bath Toys and Postcard are kept as themes (§16).
- Asset count for Lagoon (sv): two swimmers with three body types each (Swift, Classic, Mighty), ten title beaches (three of them starters: home, Tiki Bar, Snow Day), 5 islands (beach, sandbar, palm, lighthouse, raft), 6 pickups, 9 hazards and set pieces, 4 sea-floor pieces.

## 1. Pillars (PL-)
- PL-1 **Read it in a blink.** Shrunk to 200 px wide, a mid-swim frame still shows where the shark, the danger and the reward are.
- PL-2 **A holiday that went wrong.** Everything belongs to a sunny beach day; the panic comes from the characters. Nothing is scary, gory or grim.
- PL-3 **Soft and squeezable.** Every object looks as if it would squash if you pressed it. No hard corner, no visible triangle.
- PL-4 **The sea is the stage, not the show.** If the eye goes to the water first, the water is wrong.

## 2. Reference board (RF-)
| ID | Reference | Borrow | Ignore |
|---|---|---|---|
| RF-1 | Sneaky Sasquatch (Mike's reference) | Simple chunky shapes, friendly humour, flat colour | Visible facets, muted forest palette |
| RF-2 | Our own swimmer and sharks, as rebuilt 2026-12-22 | The standard to match: shader, roundness, baked shadow and bounce, crisp colour borders | Nothing |
| RF-3 | Real shallow lagoons from the air | Pale sand to azure steps, soft sun net, shadows on the sea floor | Realistic waves, reflections, murk |

## 3. Shape language (SH-)
- SH-1 Primary shapes: pebbles, pillows and fat tubes, laid out as a coarse cage and rounded by subdivision (`lib_character.py`).
- SH-2 Exaggeration: props are 1.25-1.5x life size next to the swimmer; thin things (poles, ropes, stems) at least 0.12 m thick.
- SH-3 Roundness: edge radius at least 0.05 m, or 15% of the object's smallest side if that is larger. No boxes, plain cylinders or cones.
- SH-4 Silhouette from above: each prop is recognisable as a flat black shape seen from the game camera. If the top view is only a circle, change the pose or cut it open (the coconut is halved to show white).
- SH-5 Big, medium, small: one big form, one or two medium, few small. Details under 0.15 m are left out.
- SH-6 Faces: living things get ping-pong eyes on top; a shark's sit on the sides of its head and look where it is going, never at the camera. Objects never get faces.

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
| CV-9 | Sand | `#F7DCA0`, top `#FBE9C2`, wet `#E9BE7C`, shadow `#C4AEB4` | |
| CV-10 | Plants | leaf `#3FA845` / `#5CC252`, rib `#9BE06A`, grass `#7CCB4E` | On land only, warmer than CV-7. Seaweed: dark teal `#1F7A6B` |
| CV-11 | Wood and stone | `#B97B48`, `#9A6238`, rock `#A9B4C4` | |
| CV-12 | Sea floor pieces | `#5DBFC6`, `#7CCDC2`, `#55AFC8`, `#90D6E0` | Within 16 ΔE of a water colour: never mistaken for a pickup |
| CV-13 | Ink pickup | `#3B3F8F` | Moved off purple, which means sting |
| CV-14 | Boats | white hull; stripes navy, `#FF8F3A` or `#2BA6A4` | No red boats |
| CV-17 | Snow Day beach only | snow `#F1F6FA` / `#E4EEF6`, wet `#BFD9EA`, ice `#A9DDF0`, pine `#2F8F6B` / `#247558` | Never on the water |

- CV-15 Contrast rule: every shark's back is at least 20 ΔE (CIE76) from the open water, in every theme. Lagoon with the final light, measured 2026-12-21: Great White 28, Hammerhead 29 (11 in the old water), Megalodon 45, Bull 80, Tiger 106.
- CV-16 Value rule: water is light-to-middle (L 69-85). Rewards and foam are the lightest things, sharks the darkest.

## 5. Lighting, Godot Mobile recipe (LT-)
Three lights, all worked out inside the model shader, so they cost no light passes and look the same on phone and Mac. Numbers are linear RGB; shader code: `assets/shaders/light.gdshaderinc`.

| ID | Light | Value | Job |
|---|---|---|---|
| LT-1 | **Key**: warm sun, front left | direction `(-0.396, 0.788, 0.472)`, colour `(0.64, 0.55, 0.35)`, wrap `smoothstep(-0.40, 0.82)` | Gives every form a light side and a turned side |
| LT-2 | **Fill**: cool sky above, sea bounce below | sky `(0.38, 0.47, 0.68)`, sea `(0.24, 0.40, 0.62)` | Shadows go blue, never black or grey |
| LT-3 | **Rim**: pale light from behind | direction `(0.35, 0.30, -0.89)`, colour `(0.80, 0.95, 1.00)`, strength 1.0, power 1.6 | Lifts the far edge of a shape off the sea. Far edges only, never an all-round glow |

- LT-4 No blow-outs: key plus sky stays at or under 1.03 per channel, and no large surface has a channel above `#FB` in its palette colour.
- LT-5 **Shadow tint:** painted shadows are blue or violet. Sand shadow `#C4AEB4`, on-water contact `#08296B`, feet on sand `#33296B`. No black, grey or brown shadow anywhere.
- LT-6 **Contact (AO) and bounce:** crease shadow and the colour neighbouring surfaces throw into it are baked in Cycles into vertex colour at build time (`lib_sculpt.py`). Skin keeps warm shadows. Island ground: 0.66, 1.1 m, so rocks, trunks and grass sit in the sand.
- LT-7 **Everything touches something.** Floating things: a tight soft dark blob at the waterline (42% strength) plus a shadow on the sea floor. Things on sand: a contact blob, plus a longer soft shadow away from the sun. Swimmers and sharks at the surface sit in their foam.
- LT-8 **Air:** things pale toward `(0.60, 0.88, 0.98)` from 31 m to 47 m from the camera, 34% at most, on props, water and sea floor alike. Done in the shaders, not Godot fog. In play it only reaches the top third of the screen. Strike lanes, the HUD and its markers are never hazed.
- LT-9 **Tonemap: Linear**, exposure 1.0. ACES and AgX were rendered on this frame (2026-12-21): ACES bleached the water and foam together, AgX greyed the colours. Both suit realistic light; ours is painted.
- LT-10 **Glow: off.** It is a daytime world and glow costs full-screen passes. The one lamp we have, in the lighthouse, gets a soft painted halo instead.
- LT-11 **Baked light:** the vertex shadow and bounce in LT-6 are our bake; sun, sky and rim are never baked. No lightmaps: the course is generated as you swim.
- LT-12 Real-time shadows go off once every prop has its painted one.
- LT-13 A theme or a title beach may change light colours and shadow tint, but keeps all three lights, contact and air. A title beach's own light is gone by the end of the turn into the swim.

## 6. Materials (MT-)
- MT-1 Models: `character.gdshader`, unshaded with the three lights of §5 built in. No StandardMaterial3D in finished art.
- MT-2 Finish: rim as LT-3, `gloss` 0.22; how much shows follows the wetness in each vertex's alpha (cloth and sand about 0.1, skin and rubber 0.5, eyes and glass 0.98).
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
- UI-1 Fonts (all SIL OFL 1.1), ink `#13324A`: **Shrikhand** shouts (CHOMP!, Perfect!, buttons from size 40), **Caprasimo** informs (distance, headings, shell count), **Nunito Black** is all small text. Slanted = something just happened or press me; upright = information. Set in `scripts/ui/faces.gd`.
- UI-2 Sizes on the 720-wide base: distance 76, headings 44-84, buttons 28-48, body 24-32, never under 22.
- UI-3 Cards: cream `#FFF6E6`, corner radius 44; bottom sheets the same cream, radius 56 at the top only. Panels inside a card: sand `#F0E4D0`. Buttons: rounded with a darker lower lip; coral `#FF6B4A` for swim, green `#2FC97E` for yes, navy `#1F3F66` for the wardrobe (purple means sting, CV-6). Taps at least 44 pt.
- UI-4 Layout (Mike's picks, 2026-12-22): **HUD** one floating cream bar with the stamina bar under it, one message at a time below that, nothing below the swimmer mid-swim. **Title** logo on top, goals low, wardrobe as a picture button. **Results** the bite stays in view above a sheet with a big low "Swim again". **Wardrobe** one swiped row of real item pictures. Shells are always the gold shell (CV-4).
- UI-5 Text over water always has the ink outline, and never fades to grey. Text on cream or sand is ink with no outline.

## 10. Camera & framing (CM-)
- CM-1 Perspective, fov 40, keep width; 26 m up, 11 m behind, looking 3.5 m ahead. Rest: 9.5 m up, 6.5 m behind.
- CM-2 About 20 m of sea across the screen: roughly 18 pt per metre on a 390 pt wide phone.
- CM-3 Smallest thing that matters in play: 18 pt across. Shells are therefore about 1.2 m wide in the model.
- CM-4 Nothing on an island may hide the swimmer: tall things stand behind or beside the landing side.
- CM-5 Title: low in the shallows, 1.7 m up, facing the swimmer with a landmark behind. The opening swings round into the swim camera, lasts 2.5 s at most, and never plays on a retry.
- CM-6 The ending: the camera drops to the waterline about 9 m off, on the sunny side, and never stands on an island. Bite to results takes 3 s at most and a touch skips it. Goofy, never gory. The sky shows only on the title and in the ending; the ending's: horizon `#CDF3FB`, top `#4CB7F1`, fat flat-bottomed clouds.

## 11. Per-asset budgets (BU-), all (sv) except BU-1
| ID | Asset class | Tris | Materials | Texture | Notes |
|---|---|---|---|---|---|
| BU-1 | Character | shark 19k; dressed swimmer 30k, 40k with every slot filled | 1 shader | none | 60 fps on iPhone 17 Pro (2026-12-23); older phones untested |
| BU-2 | Pickup, shell, buoy | 300-1,500 | 1 | none | Repeated ones drawn as MultiMesh. Ink may use 2,400, the full coconut 1,600 |
| BU-3 | Jelly, junk, boat | 1-4k | 1 | none | Boats 4,100 |
| BU-4 | Island | 12,200 at most | 1 | none | |
| BU-5 | Sea floor piece | 1k at most | 1 | none | The anchor may use 1,300 |
| BU-7 | Title scene | sand 19k, backdrop 33k, 42k with its actors, 110k on screen | 100 draw calls at most | none | Replaces BU-4 for title beaches. Cabana Cove: 86k, 85 draws, 60 fps on iPhone 17 Pro (2026-12-23) |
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
8. Three lights visible: light side, cool shadow side, pale far edge; same as the swimmer next to it (LT-1 to LT-3)
9. Grounded: soft contact shadow, tinted blue or violet, never black; no blown-out patches (LT-4 to LT-7)
10. Far things paler than near things, and shells, hazards and gaps still stand out there (LT-8)
11. Within budget; 60 fps with `--perf` on the phone (BU-)
12. Swimmer not hidden while resting (CM-4)
13. Export rules (EX-1 to EX-3)

## 15. Locked style frames
| Frame | File | Locked on | Locks |
|---|---|---|---|
| A. Lagoon | `art/source/style_frames/lagoon_lit_swim.png`, `lagoon_lit_rest.png` | 2026-12-21 | Base look: water, palette, prop shapes, lighting |
| B. Bath Toys | `art/source/style_frames/kickoff_b_bath_toys.png` | theme, later | Mood and colours only |
| C. Postcard | `art/source/style_frames/kickoff_c_postcard.png` | theme, later | Mood and colours only |

## 16. Seas: themes (TH-)
- TH-1 Lagoon is finished first. No theme work starts until it has shipped-quality art and passes on a phone.
- TH-2 A theme swaps the palette, the water shader and the foam. Prop shapes stay the same, so a theme costs days of colour work, not a second set of models. (The frames show different palm shapes per look; those are dropped.)
- TH-3 The job colours (CV-4 to CV-7) keep their meaning in every theme and may only shift in shade.
- TH-4 Bath Toys: water `#165ED9` / `#2175ED`, shallows `#29B3F5`, glints `#6BB8FF`, thick bubbly foam. Postcard: water `#A7E0D1` / `#97D7CC`, wave marks `#6BC2BD`, foam `#FFF9E6`, long shadows; its foam and swimmer need more contrast before it can ship.
- TH-5 Themes are sold as **Seas**: very expensive in shells, the big thing to save for, with shell packs for money as the other way (Mike, 2026-12-21). Prices, packs and the shop itself are a later job.
- TH-6 **The world does not change with distance** (Mike, 2026-12-21). One sea looks the same from the first metre to the last; only the hazards and sharks the rules bring in differ.
- TH-7 Seas are looks only: same course, same tells, same contrast (CV-15), so a paid one is never easier.
