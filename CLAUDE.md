# Chomp Chase (called Fin Panic until 2026-12-24)

**The name:** players see Chomp Chase everywhere (`config/name`, title logo, icon). Code, repo, Xcode scheme and bundle id keep "finpanic" on purpose (Mike: "We don't need to update everything in code").
**Icon and logo (Mike picked them 2026-12-25):** `icon.png` (App Store, not in the pack), `assets/ui/brand/logo.png` (title: the letters alone), `splash.png` (loading screen: the full logo with shark and splash; the same picture is in `ios/launch/` for the iOS launch screen, change both), `app_icon.png` (small copy). Made in Blender by `tools/brand/r3/` (its README has the commands), full size in `art/source/brand/round3/`.
Rules he set: the title screen gets the plain letters, no shark, foam or drops ("something more basic"); friendly, never scary (no open throat, nobody in a mouth, round teeth), no pool or floats, and no letter drawn as a shark's mouth.

Godot 4.7.2 game for the iOS App Store, made from `sabensm/godot-ios-template` on 2026-12-21. One-thumb endless swim:
get as far as you can while goofy sharks hunt you one at a time; rest on islands to refill stamina. Score = metres.
Design brief: the "Fin Panic: design brief" Claude Doc (https://claude.ai/artifact/NQJYtc5HtHyGqaSmEk3ToR).
Mike's calls: endless, score is distance; a chain of sharks, one at a time; islands refill stamina and you may stay
as long as you like; five shark types, each with one special move and a clear tell, no shark moods; top-down camera;
goofy not scary, arcade, simple with room to grow; not made for or marketed to kids (no Kids category).

## Code map (game)
- `scripts/sim/tune.gd` — **every tuning number** (swimmer, stamina, islands, each shark's move, pickups, hazards,
  difficulty by distance). Numbers marked (brief) come from the brief; the rest are first guesses.
- `scripts/sim/run_sim.gd` — one run as pure rules (no nodes): swimmer, islands generated ahead (seeded), pickups and
  hazards per gap, the shark chain (breather -> fin rises -> chase -> special move -> recover; gives up at an island),
  the Megalodon wave event, events for sound/FX. Sim space x = sideways, y = distance; the view maps y to -Z.
  **The one bite rule:** a shark bites only with its special move, or once you're too tired to keep ahead (stalk
  distance shrinks while stamina is 0).
- Sharks: Great White (fin sinks + bulge, then a straight lunge), Hammerhead (zigzag sweeps; head pauses and wiggles
  at each edge, pointing where it goes next), Tiger (stripes flash, swings wide, gets ahead, turns, charges back),
  Bull (a barrel/log wobbles in front of it, then flies at you: a hit stuns), Megalodon (first one for certain at 1,200-1,300 m, then rare: the sea
  dips and a shadow crosses, then a wave rolls up from behind: sprint as it reaches you to ride it, else swamped).
- Pickups: coconut (+25% stamina), inner tube (blocks one bite or bonk), squid ink (shark loses you 3 s),
  surfboard (5 s fast, no drain). Hazards: jellyfish (sting: slowed, -10%), seaweed (slows you or the shark),
  currents (push forward or back), floating junk (the Bull's ammo).
- Water set pieces (Mike, 2026-12-21: "boats going across, nets and buoys force you to take a certain path, currents
  and whirlpools"; he passed on a shadow-from-below and a splash meter): `Tune.SET_PIECES` brings them in by distance
  and mixes them later (`RunSim._set_pieces`, placed first in each gap). Boat: honks when you're `BOAT_SEE` m short of
  its row, times its run to meet you (steer toward where it came from to slip behind, or sprint past), a hit knocks you out
  (next bullet), its wake shoves you and the shark sideways, it rams sharks aside. Buoy line: a rope you can only cross at a
  gap (green flag buoys); zigzag pairs, a gap hiding a net, a channel (`wall` ropes along the swim), rope + boat.
  Pressed against a rope or caught in a net, the shark closes faster (`ROPE_STUCK_CLOSE`). Net: catches you until you
  sprint (tears it) or wriggle out; catches sharks too. Whirlpool: pulls and swirls, the middle spins you out; a shark
  through the middle gets dizzy. Rip: a band that sweeps you sideways toward waiting jellies. Look:
  `-- --autoplay --far=600` fast-forwards a shark-free bot that far first. Per-run event counts:
  `tools/run_headless.sh 200 --path . --script res://tools/water_probe.gd`.
- **Boat hits (Mike, 2026-12-22: "a lot more" than a jellyfish, but not the end of the run):** `RunSim._knock_out`: thrown 8 m, 1.6 s without control
  (`daze_t`), 0.9 s groggy, -45% stamina (never below 15%), the shark comes to 4.5 m. Rule to keep: it can't bite or wind up until you can swim again.
- **Islands are solid to sharks (Mike, 2026-12-22):** `_round_land` steers round them inside `_swim_to`, `_run_out` ends a strike before the shore (none starts
  with land in the way), `_off_land` has the last word each frame. A new shark move must go through these. Both rules: `tools/tests/hits_test.gd`;
  overlaps per state: `tools/island_probe.gd`. The arms are short and the head is big: `wave_test.gd` checks the island wave stays clear of it.
- `scripts/sim/bot.gd` — autopilot (balance test, `-- --autoplay`, `--lazy` = no dodging).
- `scripts/view/ocean_view.gd` — draws the world and places the characters. **Finished to the bible (Mike OK'd the test island 2026-12-21: "Felt really
  good, keep building!"):** everything on the water, the five islands and the sea floor. Real-time shadows are off (LT-12): every shadow is painted.
  `_warm_up()` draws whatever turns up later once at a speck's size in the first frames, so nothing uploads mid-chase: add new models there.
  Flat water effects (current and rip, whirlpool, wake, net) are one quad each: `SHEETS`, `_overlay()`.
  Things that repeat have no node: `_draw_item` places them each frame with `_put` (one MultiMesh per model, `BATCHES` = most at once). Finished models load through `OceanView.model()`.
  `assets/shaders/light.gdshaderinc` is the one light (bible §5) for characters, props and islands. `water.gdshader` draws all shallows and
  foam from the shore list `_sync_shores` sends; an island's outline (`PHASES`, `WOBBLE`) must match in `build_islands.py` and `OceanView.SHORES`.
  Build scripts: `build_islands.py`, `build_pickups.py`, `build_hazards.py` (jelly, ropes), `build_props.py` (boats, junk, seaweed, best line, sea floor), `build_water_noise.py`; `build_world_frames.py` = kickoff sketches of the other props.
- Characters are soft low-poly models (Mike, 2026-12-21: "similar to Sneaky Sasquatch", but "low poly shouldn't mean you
  see triangles"; "lovable, goofy, and fun"): simple shapes, rounded and smooth, never faceted. `scripts/view/character.gd`
  (loads a GLB; `turn("armL", degrees)`, `shift`, `stretch` pose a bone about the model's own axes; foam and spray),
  `swimmer_view.gd` (crawl, doggy paddle, surf, wave ride, stunned, island idle; `_face` = blinks, eyes, yelling),
  `shark_view.gd` (all five types: swim wave, banking, bite, tells; `_gape` = the bite, `_expression` = eyes, lids, tongue).
  All motion is code, there are no animation clips. Models: `art/source/scripts/build_swimmer.py` and `build_sharks.py`
  (one recipe, a `SPECS` entry per shark) on `lib_character.py`; rebuild with `blender -b --factory-startup -P <script>`,
  then `godot --headless --path . --import` (new GLBs: `generate_lods`, `ensure_tangents` and `create_shadow_meshes` off in the
  `.import`). One shader (`assets/shaders/character.gdshader`: vertex colours, its own light, recolouring, prints), no
  textures, sharks up to 19k triangles, a dressed swimmer 19-30k, 40k with every slot filled (iPhone 17 Pro: 60 fps, `--perf` also logs every frame over 30 ms and its cause; older phones untested).
- **Sharks (Mike, 2026-12-22): proper sharks designed for the top-down view.** Natural proportions, no underbite, big eyes that bulge from the sides and look ahead at the prey, never up at the camera:
  outline, fins and back pattern tell them apart. A full rebuild takes about 4 minutes. Poses: `ONLY=tiger VIEW=game|low|side|three OPEN=1 LICK=1 ROLL=1` with characters.tscn.
  The jaw is a hinge (`_gape`); to bite, the shark rolls on its side (`_roll`, from `ROLL_FROM` m) so the camera sees the jaws. The Megalodon doesn't roll.
- **Art kit (2026-12-22):** `lib_sculpt.py` (`Clay`: blended soft forms, plus exact surfaces `sheet`, `turned`, `pipe`,
  `band`, `dot`: use those for anything thin or small) and `lib_props.py` (palms, rocks, eyes, gulls...). Replaces `lib_character.py` for everything but the island ground. `finish()` bakes real
  shadow and bounce colour in Cycles into the vertex colours; vertex alpha = how wet (`wetness()` in `light.gdshaderinc`). `LIGHT=A|B` before a build gives
  the two lighting-test losers. Thin or off-centre clay needs `box_=near(...)`. `build_lookdev.py` = the game's light and cameras inside Blender.
  Any models side by side: `MODELS=a,b GAP=3 godot --path . res://tools/shots/models.tscn`. `HEAVY=130000` with shots.tscn lists what fills a heavy frame.
  Crabs are their own model (`CRABS`, `_crab` in `ocean_view.gd`).
- Cosmetics: `scripts/cosmetics.gd` is the catalogue and the API (`outfit`, `equip`, `take_off`, `unlock`, `owned`);
  saved as `wardrobe` (owned) and `outfit` (worn). A recolour or new print = one line there. A new shape = one function in
  `build_swimmer.py`'s `ITEMS` (paint it in zones A, B, C) plus that line. Swimmer slots: who, body, skin, hair, suit, hat, eyes, face,
  arms, feet, tube, board, plus the beach. Prices live in `scripts/shop.gd`; item names are marked `# i18n`.
  Try on in the game: `-- --wear=hat_duck,suit_palm,no_face`.
  Line-ups: `VIEW=row godot --path . res://tools/shots/characters.tscn --resolution 2600x700` (sharks), with `OUTFITS=1
  VIEW=island` (outfits), or `ONLY=swimmer WEAR=... VIEW=island` (one).
- **Two swimmers, three bodies, starter beaches (Mike, 2026-12-23: "1 - yes, 2 - A, 3 - yes"):** slots `who` (him / her), `body` (Swift, Classic, Mighty = the
  original; free), `hair` (either swimmer; hers can't come off) and `beach`. Each swimmer keeps an outfit (`outfit`, `outfit_her` in the save; `who` and `beach` are shared, in `outfit`);
  bought once, owned by both, unless the item says `for`: trunks, Optimist and beards are his, racer, bikini and swim dress hers. She must never be offered bare-chested wear.
  `Cosmetics.mesh_for` picks the cut: `<suit>__<m|f>_<body>.glb`, `<hair>_hat.glb` under a hat that `COVERS`; other hats are lifted by the hair (`LIFT`). A new suit: also add it to
  `SUITS` in `build_bodies.py` and build its body cuts. A new hair: also its `_hat` version. Bodies are one reshaping (`Shape.move`) of the Mighty one, so bones and poses are shared.
  Scripts: `build_her.py`, `build_bodies.py` (one Blender per part, 5-6 at once). `beach` items name a title screen (`place` = its line in `scripts/beaches.gd`). Tiki Bar and Snow Day: `build_starters.py` (sand only);
  they borrow a backdrop, light and joke (`vista`: home, cape) until they get their own. New beaches (Mike, 2026-12-23, from his photos): grand resorts, not nature coves. He picked `cabana` first, then "build the rest of the beaches": all ten are built (2026-12-23). The kit for resorts is `lib_resort.py` (daybed, villa, wing, palms, parasols, slides).
  A suit with its own hood (`Cosmetics.HOODS`, so far `suit_shark` "Open Wide", 900 shells, Mike's pick of three): the hood is its own mesh in the hat slot, up while they wear no hat, hair hidden; a hat puts it down; the shark burps up the hood in the ending.
  Wardrobe rooms sit top left (swimmer, beaches); Seas will be the third. Look: `SHOP=beach TRY=beach_tiki SHELLS=1000 DO=1 DONE=1` with shots.tscn; `-- --wear=who_her,body_swift,beach_snow`.
- `scripts/ui/hud.gd` — the HUD, title, pause/settings card and results (Mike picked these from mockups, 2026-12-22). Rules to keep: one message at a
  time, in one slot under the stats (`say(head, sub, seconds, rank, ...)`: danger beats news beats praise); nothing below the swimmer mid-swim;
  edge markers stay clear of the slot; shark how-tos live on the island's "Next up" card; low stamina also shows as an arc by the swimmer.
  A new size of big text goes in `_warm_type()`. Results: a fresh touch skips the ending (`SKIP_FROM`, `CAUGHT_WAIT` in main.gd), the buttons
  ignore the first `TAP_GUARD` s, `finale.gd` frames the shark above the sheet. Shared buttons, colours and fitting: `ui_bits.gd` (`fit` shrinks
  long languages, never under 22). The tuning sliders are in pause > More settings (debug builds). Sounds and haptics: see **Sound effects** below.
- Item pictures: `assets/ui/items/<id>.png` through `UiPics.pic(id)`, rendered from the real models by `tools/shots/items.tscn` (command in `items.gd`).
  After adding or recolouring an item: run it, import, set `mipmaps/generate=true` in new `.import` files, import again.
- Words: all UI text goes through `tr()` / `# i18n` and is translated in `locale/*.po` (de es fr ja ko pt_BR; no native speaker has checked them).
  Fonts (Mike, 2026-12-25; bible UI-1): `scripts/ui/faces.gd`: `shout()` Shrikhand, `head()` Caprasimo, `text()` Nunito Black. `Faces.install()` maps them onto the kit's weights (900, 800, 700);
  a label under 44 gets the small text face unless `Faces.set_on` says otherwise. None has Japanese or Korean: `assets/fonts/fallback_*.tres` (iOS system fonts) are set as fallbacks in each `.import`.
- **Shells, goals, wardrobe (2026-12-21, Mike OK'd):** the reason to swim again. Shells are earned by swimming; Mike wants
  Seas (whole-world themes, very expensive) and paid shell packs later (bible TH-5), neither built yet. `RunSim._add_shells` puts them on the risky line (buoy gaps, the net, whirlpools, boat rows, trails away from the
  island) with their own seeded rng, so they never change a seed's course; a perfect dodge pays `PERFECT_SHELLS`.
  `scripts/goals.gd` (pure): three goals at a time, `POOL` = kinds, steps, pay; at least one always adds up across runs; a run goal
  not done in `GIVE_UP` runs (or one that adds up and hasn't moved for as long) is swapped and comes back a step easier: goals should keep paying about 5 a run for good. `scripts/shop.gd`: `PRICES`; every item that isn't free needs one (tested).
  `scripts/ui/wardrobe.gd`: try on for free, buy, wear. main.gd pays goals at once and banks shells at the end, on quit and when the
  app goes away (`_bank`). Bots earn about 10 (casual) to 20 (decent) a run, plus goals. Beaches cost what clothes do (Mike, 2026-12-23: "just introductions"): the ladder is in `shop.gd`. Look: `SHOP=hat TRY=hat_duck SHELLS=230` with shots.tscn; also `PAUSE=1`, `BEST=640`, `NOHUD=1`.
  Kept free for later: Seas as the third button at the wardrobe's top left (and the title's left side).
- **Purchases and ads (2026-12-26):** `scripts/deals.gd` = the rules (doubler, starter pack and its one 48 h window, what is never sold: anything that changes distance);
  products, amounts, placements and pacing in `game_services.gd`; screens in `scripts/ui/shell_shop.gd` (the shop, `pitch()` = the starter offer). Shell amounts shown anywhere go through
  `Deals.mult()`. `main.gd` "Shop and ads": the tracking question after the title is up, `_double_shells` (rewarded), `_between_swims` (offer or interstitial, only on "Swim again": none in the first 10 runs, none after a new best).
  App Store Connect app 6852534602 "Chomp Chase: Shark Swim" (SKU chompchase); its 8 purchases are priced and Ready to Submit, sold everywhere except mainland China, South Korea and Vietnam (copied from Sorry, Mayor).
  RevenueCat project proj121937b8, app app1b2fc27465, entitlements `no_ads` and `doubler`. AdMob app "Chomp Chase" ca-app-pub-8021562128267909~7682384471 (Slip3 account), two units in `AD_UNITS`; debug builds load Google's test ads. `./build.sh archive` refuses empty or sample ids. PostHog project "Chomp Chase" 847829 (IPs discarded); the game's own events: `run_end`, `goal_done`, `item_bought`, `song_picked`, `shells_bought`, `starter_offer_opened`; a new kind also needs a line in the privacy policy (slip3-site). Desktop debug fakes the store and ads.
  Look: `MONEY=shop|starter|both` or `WHEN=caught DOUBLED=1` with shots.tscn. Test: `tools/tests/deals_test.gd`.
- **Controls (2026-12-21, Mike rejected fixed-distance flick darts: "I don't like the swipes that go a set amount of space";
  he compared hold with a drag scheme and picked **hold**: "Hold feels better", with "full range of motion"; drag is gone):**
  thumb down swims, it points any way round (even back), further = faster for more stamina (he likes this), lifted =
  glide then float (stamina back, shark closes). Sharks go by your course (`RunSim._way`, follows your heading slowly): they
  keep to your tail, strike along it, and swing round when you turn. The tide stops you `BACK_MAX` m behind your furthest.
  `scripts/thumb.gd` (pure) reads the thumb.
  Rules to keep: **no gesture moves the swimmer a preset distance**, and the body swims the way it faces (`RunSim.heading`,
  no strafing). Tuning sliders in pause > More settings (debug builds): `feel_turn`, `feel_sens`, `feel_glide`, multipliers on Tune.
- **Perfect dodge:** a strike aims where you're going and locks its line `COMMIT` s before it goes (Tiger: `TG_COMMIT` m away);
  turn out of it late enough that it misses by `PERFECT_MARGIN` and it pays stamina and gap (`perfect`, slow motion).
  Rule to keep: watching the shark must beat sprinting or weaving blindly, and swimming straight (onward or back) or floating never saves you
  (`tools/tests/controls_test.gd` checks both).
- **Title screens = postcards (Mike, 2026-12-23: "a postcard from the world's most beautiful beaches", each unlockable):** a low camera in the
  shallows looks back at the swimmer and a landmark; the first touch sets off a wordless joke that makes them run and dive (1.8 s) while the camera swings round into the swim's.
  One line per beach in `scripts/beaches.gd` (light, sky, seat, idle life), one joke in `scripts/view/gags.gd` (`CAST`), staged by `scripts/view/postcard.gd`. The five resorts `cats`, `lagoon`, `riviera`, `harbour`, `grand`: `build_resorts.py` (run through `build_beaches.py -- cats`), animals in `lib_actors.py`; cats and flamingos are `life` (`Postcard.ON_SAND`), moved by `Gags.cat` / `Gags.flamingo`; places in `gags.gd` (TABLE, CHUTE, HEEL) must match the models. Finished: `home` (Lazy Crab Bay), `cape` (Waddle Cove), `cabana` (Cabana Cove: an iguana slips off the thatch onto their head, then takes the daybed; `SwimmerView.crown()` = the top of whatever they wear);
  `-- --beach=cape` shows one. Models: `build_beaches.py` + `lib_vista.py` -> `art/export/beaches/<id>_near.glb` (the sand, stays for the start of a swim; same outline as `OceanView.SHORES`) and `<id>_vista.glb`
  (behind it, gone after the turn; keep it within 190 m, the sky dome is at 200). Only the beach in use is loaded. Each beach's own light goes back to the swim's by the end of the turn: `Postcard.SWIM` must match
  `[shader_globals]` (`tools/tests/postcard_test.gd`). Swimmer timing: `SwimmerView.opening()`; `State.OPENING` in main.gd. A second touch hurries it; "Swim again" skips it.
  Look: `BUILD=1 tools/shots/title.sh cape` (still), `tools/shots/opening.sh cape` (film with sound and a frame sheet). Screen right is -X.
  Rough versions of eight older ideas: `tools/shots/blockouts.gd`, `build_blockouts.py` (never shipped); ladder sheet and picker mockup: `tools/shots/ladder.tscn`.
- **The ending, "Popcorn" (Mike, 2026-12-23: "a more exciting and cinematic ending", "not gore or horror", "make your call"):** `scripts/view/finale.gd`, view only, 2.7 s from bite
  to results: bopped out of the sea, paddling in thin air, the shark leaps up under them, CHOMP, slurps, a gulp you see go down (`swell` in `character.gdshader`), belly flop, then it burps
  up their hat and wears it on the results (no hat: moustache, then goggles, then their hair; `PERCH`, `SNOUT` = where each shark wears it). Timing constants on top, `CUES` = sounds. A touch skips to the
  flop. It hides props in the shot (`hides`) and stands clear of islands (`stand`, `tools/tests/finale_test.gd`). The painted sky is only seen here.
  Look: `WHEN=caught EVERY=0.1 COUNT=40` with shots.tscn and `--autoplay --lazy --shark=...`; `BITE=0,-5.5` = beside the first island, `SKIP=0.7` = touched.
- **Music (Mike, 2026-12-22: all three songs, "letting people pick, or set to random"):** `scripts/songs.gd` (list, picker order, random), `scripts/tunes.gd` (plays
  them: layers `isle`, `swim`, `chase` of one tune, faded by the run). Rule to keep: the music never stops or dips for a wind-up, strike or dodge; the
  warning is an effect on top. Brief and rulings: `docs/audio/`. Songs are written in code: `tools/music/song_*.py`, `render.py`, then `export_game.sh`;
  `SONG=surf tools/music/record_take.sh` records the real game, `heard.py` / `warn.py` measure it. Debug: `-- --song=band|surf|shark|off`.
- **Sound effects (Mike, 2026-12-22: "Beachcomber is the best"):** coconuts, planks, bottles, shells and water. `scripts/sounds.gd` = data (takes, which event plays what, haptics),
  `scripts/feel.gd` = plays them and follows the shark's state (`Feel.play(&"goal")` from anywhere). Rules to keep: creaking wood is only ever a shark winding up; a wind-up's file lasts
  exactly as long as that shark's (`Tune`: change one, change the other in `final.py`; tested) and climbs until the line locks; other effects step back for it, the music never does.
  Made in code by `tools/sfx/final.py` (needs numpy, clang and the CC0 samples: `tools/music/get_samples.sh` downloads them), then import. New sound = one line there and in `Sounds.TAKES`; levels are baked in, play at 0 dB.
  Brief: `docs/audio/SOUND_BRIEF.md`. Prove it: `tools/sfx/record_game.sh`, then `check_game.py`; `feel_probe.tscn` fires every sound headless. Don't symlink samples: Godot's import writes into the target.
- `scripts/main.gd` — flow and input: touches go to `Thumb`; touching the water leaves an island. Keys: arrows steer, space
  sprints, up leaves an island. Debug: `--autoplay`, `--lazy`, `--shark=great_white|hammerhead|tiger|bull`, `--meg` (wave at 60 m).

## Checks (game)
- `tools/run_headless.sh 300 --path . --script res://tools/tests/sim_test.gd` -> FAILS: 0 (idle swimmer caught early,
  dodging bot ~380 m median, shark types met). `controls_test.gd` the same way: thumb, swimming, dodges per shark, watching beats blind.
  `shells_test.gd`: shells, goals, shop, and what a run earns. `sounds_test.gd`: files, wind-up lengths, events, size.
- Screenshots: `COUNT=8 EVERY=2 xvfb-run -a godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility
  res://tools/shots/shots.tscn --resolution 720x1560 -- --autoplay [--shark=tiger] [--meg]` -> `tools/out/shot_NN.png`. `ISLAND=palm|sandbar|lighthouse|raft` picks the first island (with `WHEN=rest`, or `POSE=behind` too).
  `SHOW=boat|net|whirl|rip|current|seaweed|junk|ink|tube|surfboard|best` with `--autoplay --noshark --far=1000` puts the first one just ahead.
  On the Mac drop `xvfb-run` and the rendering flags. `POSE=surf|tube|tired|ride|stun|behind|meg` and `WHEN=caught|rest` pick a moment.
- Web build (for trying it in a browser): `godot --headless --path . --export-release "Web" build/web/index.html`,
  then `python3 tools/web/pack_web.py build/web` -> `build/web_packed/` (engine and data as gzip+base64 scripts, for
  hosts that serve only web file types under 32 MiB, like claude.ai artifacts).
- Known (from the template, 2026-12-21): `addons/slip3/tests/ui_test.gd`, `boot_test.gd` and `tools/tests/capture_test.gd`
  fail to compile under `--script` ("Identifier not found: Save": autoload names aren't known in that mode). The game
  itself runs fine. Fix in the template, then `addons/slip3/sync.sh`.
- Shark wind-ups (Mike: "a clear indication it's starting its move", no big words): the sim sets `warn` 0..1,
  `warn_from`, `warn_dir` per shark (`RunSim._warn`); the view draws a pulsing red ring under the shark and a chevron
  strike lane on the water (`LANE_SHADER`, `_sync_warning`); the HUD puts a red "!" over it and flashes the edge marker.
- `icon.png` and `art/export/placeholder_cube.glb` are plain git, not LFS (`.gitattributes` exceptions): the cloud
  session that first pushed this repo couldn't reach GitHub's LFS host. Other art still goes through LFS.
- Shark unlocks (2026-12-21): Hammerhead 250 m, Tiger 500, Bull 800, Megalodon 1,200 (brief: 300 / 700 / 1,200 / 2,000).
- Tuning changed from the brief: stamina bar 40 s (brief 30), jelly sting 10%, swim 6 m/s (brief 4; Mike: too slow), island gaps 80 -> 200 m, attacks every 0.5-1.1 s with a creeping gap (Mike: more pressure).

# Template notes (from godot-ios-template)

Godot 4.7 game, **Mobile renderer**, iOS-first, portrait, **60 fps target on device**. Made from `sabensm/godot-ios-template`.
Bundle id `com.slip3studios.chompchase` · Xcode scheme `FinPanic` · team `668BC3L62G` · GitHub `sabensm/finpanic` (private).

## Folder map
- `scenes/main.tscn` main scene · `scenes/test/art_test.tscn` art test bed (game camera, default env) · `scripts/` GDScript
- `art/source/` .blend files + `scripts/` (build_<asset>.py, export_glb.py, lib_style.py), `refs/ renders/ style_frames/ incoming/`. Godot ignores it (`.gdignore`).
- `art/export/` GLBs Godot imports · `assets/{materials,textures,env,audio}` · `assets/third_party/` + `LICENSES.md`
- `docs/TOOLING.md` versions + MCP · `docs/PIPELINE.md` art pipeline · `docs/art/` bible, decisions, style library
- `tools/` test.sh, run_headless.sh, parse_all.gd, pull_device_file.sh, smoke_test.sh, fetch_cc0.sh, make_icon.gd · `build.sh` build loop
- `addons/slip3/` shared services kit (autoloads Save, Analytics, Sound, Store, Ads, Review; screens in `ui/`: Slip3Settings, Slip3StoreSheet, Slip3ShareCard, Slip3Sheet, Slip3SafeArea; read its README). Never edit it in a game: fix it in the template and run `addons/slip3/sync.sh`. This game's keys, products, ad units and save fields: `scripts/game_services.gd`
- Start-up: the main scene is `addons/slip3/boot/boot.tscn` (loading screen; it loads `GameServices.BOOT_MAIN`, default `scenes/main.tscn`, on a thread). Main can `Slip3Boot.current.hold()` / `progress()` / `finish()` while it builds a step per frame; time steps with `BootClock.mark()` (`Documents/boot.txt`). After adding a material made in code, rerun `godot --path . res://tools/startup/bake_materials.tscn --resolution 360x780` and commit `assets/shader_bake/materials.tscn`. Phone timing: `./build.sh device-release <UDID>` + `tools/startup/measure.sh`.
- `locale/` the game's own words per language (`messages.pot` + one `.po` each); the kit's are in `addons/slip3/locale/`. `tools/i18n/i18n.py` extracts, checks and makes back-translation sheets (read its README). Build joined text with `tr("Best %d") % n`, never by gluing translated fragments; numbers through `Slip3UI.fmt_int`. After adding UI text: `python3 tools/i18n/i18n.py extract` then translate.
- `tools/capture/` + `tools/edit/` social clips: a scripted play-through recorded at 1080×1920 60 fps, then cut into a short with captions and sound (read both READMEs; the game-specific part is `tools/capture/adapter.gd`; output in `~/App Resources/<Game>/marketing/`)
- `tools/store/` App Store screenshots, store frames, listing art and preview videos (read its README; output in git-ignored `tools/store/out/`, finished packs to `~/App Resources/<Game>/`)
- `ios/plugins/` Slip3Native (on), Slip3Ads and RevenueCat (opt-in in `export_presets.cfg`); read its README

## Build loop (always build.sh)
- `./build.sh device [UDID]` (default iPhone 17 Pro, phone unlocked) · `./build.sh device-release [UDID]` (Release, for start-up timing) · `./build.sh device-review [UDID]` (fresh install, review demo on: what App Review sees) · `./build.sh sim` · `./build.sh xcode` · `./build.sh archive` (stamps a build number into `export_presets.cfg` and syncs `config/version`; commit it) · `./build.sh release-check` (no `debug/` or `tools/` in the release pack).
- After script edits: `tools/test.sh` must say ALL PASS (parses every script, runs `addons/slip3/tests/` and `tools/tests/*.gd`; each check prints `FAILS: N`). Add game checks as `tools/tests/<name>.gd`. Machine check: `tools/smoke_test.sh`.
- Debug flags (debug builds, after `--`): `--debug-save[=…]` (never writes the save), `--lang=xx` / `--lang=pseudo`, `--perf` (fps log to `user://perf.txt`; `tools/pull_device_file.sh` copies it off the phone), `--analytics-log`. Read your own with `Slip3.flag()` / `Slip3.arg()`.
- Before submitting: `RELEASE.md`.
- Never hand-edit `build/ios/`; signing, version, icon, privacy strings live in `export_presets.cfg`. Native features via Godot iOS plugins.

## Art: read the bible first
- **Before any art work, read `docs/art/ART_BIBLE.md`.** If its first line contains `STATUS: KICKOFF`, it is still the unfilled template: stop and run `/art-direction-kickoff` with Mike before making any art.
- `docs/art/ART_DECISIONS.md` holds Mike's rulings. Where an entry is newer than the bible, it wins.
- Cite bible rule IDs (`CV-3`, `BU-1`…) in briefs, reviews and commits.
- Build assets from scripts in `art/source/scripts/`; never hand-edit a GLB. Export GLB to `art/export/`: +Y up, metres, transforms applied, origin at bottom-centre.
- Render from the game camera (`art_test.tscn`). Self-grade with the bible's checklist (§14) before showing.
- Show Mike style frames before any mass production.
- When Mike gives art direction: log it in ART_DECISIONS.md (his words quoted) and propose the bible edit; apply it only after his OK.
- Skills: `/art-direction-kickoff`, `/art-asset`, `/art-review`. Guardrails: `.claude/rules/art.md`.
- Don't `@import` the bible while it is in KICKOFF state. The kickoff skill adds the imports under "Art direction" below.

## Third-party assets
- CC0 preferred; CC-BY only with credit text. No trademarked names or logos.
- Every asset gets a row in `assets/third_party/LICENSES.md` when it is added. `tools/fetch_cc0.sh <manifest>` does this for downloads.
- Style-library reference games are for ideas only; never copy their assets.

## Blender MCP safety
- The Blender MCP add-on runs arbitrary Python inside Blender. Its socket stays on **localhost** (port 9876); never change the host/bind address.
- **Commit before every Blender/MCP art session**, so any damage is one `git restore` away.

## Engine notes
- Engine defaults (AgX, physics 60 Hz, art_test lighting) are tagged `UNTESTED default, profile on device`. Measured in Golf Gone Far and kept (`docs/TOOLING.md`): 60 Hz display (`window/ios/allow_high_refresh_rate=false`; `Engine.max_fps` does not change the iOS display link), MSAA 3D off, glow off. Turn any back on only after a device check. Godot config files use `;` comments (`#` breaks parsing). The editor strips them on save; `docs/TOOLING.md` keeps the list.
- Simulator has no Metal for Godot (software GL, single-digit FPS): layout checks only; judge feel and performance on a phone.
- Avoid `clip_children` on many nodes (extra pass each); mask with a shader.
- 720×1280 base viewport, `canvas_items` + `expand`: lay out UI with anchors, never hardcode the size. Touch via `InputEventScreenTouch/Drag`.
- `application/short_version` is the marketing version; bump it per App Store release.
- iOS Simulator arm64 template patch: after a Godot upgrade, rebuild (`scons platform=ios target=template_debug simulator=yes arch=arm64` in `~/Development/godot-src`) and lipo into `export_templates/<ver>/ios.zip`.
- `icon.png` (1024², no alpha) is the real icon, from `tools/brand/r3/`; don't run `tools/make_icon.gd`, it overwrites it with the placeholder. First App Store submission needs the bundle id registered + an ASC app record.

## Art direction
@docs/art/ART_BIBLE.md
@docs/art/ART_DECISIONS.md
