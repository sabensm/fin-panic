# Performance plan (all Slip3 Godot games)

Written 2026-12-14. Tier 1 is applied in the template (kit 1.4.0); no game has it yet.

Evidence it builds on:
- Golf Gone Far `docs/ios-perf.md`: settings measured on the iPhone 17 Pro, kept only if they beat the spread between two baseline runs.
- Golf Gone Far `docs/startup-perf.md` and Sorry, Mayor `docs/STARTUP.md`: start-up timing on the iPhone 11.
- Godot 4.7.2 source in `~/Development/godot-src/godot-4.7.2-stable`, cited by file and line below.

Device floor: iPhone 11 (A13) for Bonkaroo (art bible) and Sorry, Mayor. Both the iPhone 11 and the iPhone 17 Pro are paired with this Mac.

## Tier 1: template defaults (one-line settings, already measured in Golf Gone Far)

| # | Change | Why | Measured result | Who lacks it |
|---|---|---|---|---|
| 1 | `display/window/ios/allow_high_refresh_rate=false` | `platform/ios/godot_view_ios.mm:89-93` sets the display link to 120 Hz when this is true (the default), else 60. `Engine.max_fps` does not change the display link: it sleeps the main thread each frame (`core/os/os.cpp:708`, `add_frame_delay`). | Golf Gone Far: 119.6 → 60.0 presents per second, spikes stayed 0, meter timing unchanged. | Template, Bonkaroo, Plonk. Bonkaroo and Plonk set `max_fps=60`, so the link still runs at 120 Hz and the engine sleeps through every other tick. Plonk keeps `max_fps` because of its Smooth motion option, which needs 120 Hz available. |
| 2 | `anti_aliasing/quality/msaa_3d=0` | Tile GPUs pay for every MSAA sample in memory bandwidth. | Golf Gone Far: video memory 451 → 412 MB. | Template (2×), Sorry, Mayor, Tailgate Toss. Bonkaroo has it too but is pure 2D, so it does nothing there. |
| 3 | Glow off in `default_env.tres` | Extra full-screen passes. | Golf Gone Far: video memory 412 → 359 MB. | Template (glow on at threshold 1.0). |
| 4 | Idle frame rate | Plonk drops to 30 fps on an untouched menu and wakes on touch (`main.gd` `MENU_IDLE_FPS`, `_wake`). | Not measured in isolation. | Every other game. Move it into `addons/slip3` so every game gets it. |

Status: #1-#3 are template defaults now; #4 is `Slip3Idle` in `addons/slip3/idle.gd` (opt-in per screen). The iPhone 11 has a 60 Hz screen, so #1 only changes anything on ProMotion phones (iPhone 13 Pro and newer Pro models): measure it on the iPhone 17 Pro.

Rule: each change goes in only if a device run beats the baseline spread (Golf Gone Far's `tools/perf_compare.py`, which belongs in the template's test tools).

## Tier 2: first launch on the floor device

- **The shader baker only bakes for Apple GPU family 7 (A14 / iPhone 12 and newer).** `editor/shader/shader_baker/shader_baker_export_plugin_platform_metal.cpp:46`. On the iPhone 11, a fresh install of Sorry, Mayor took 20.3 s from tap to playable, 6.3 s of it before any script ran. Warm launches take about 1.5 s.
- Options, in order:
  1. Keep every shader compile under the loading screen. The template's boot scene and `bake_materials.tscn` do this now, so the screen moves instead of freezing.
  2. Check whether Godot 4.8's baker covers older GPU families. Not verified; part of the 4.8 move.
  3. For pure 2D games (Bonkaroo, Plonk), try the Compatibility renderer as an experiment: it avoids the Metal pipeline compile. Only time on the iPhone 11 can say whether it's faster to start and as fast to run.
- **Plonk and Bonkaroo have no boot scene, no `BootClock` timing and no shader bake.** Golf Gone Far, Sorry, Mayor and Tailgate Toss do. Adopting `addons/slip3/boot` comes first for those two.

## Tier 3: per game

- **Bonkaroo** (the active game). There is no device performance baseline at all. `game.gd` `_process` redraws `board` and `overlay` every frame, even when nothing moves (`game.gd:1752`), and there are 31 `_draw` functions. Measure first with its built-in fps overlay plus the template's `--perf` log on the iPhone 11, then decide. Possible trims: skip the redraw when the sim is at rest, and bake static level art into textures (already partly done by the `import_*.py` scripts).
- **Plonk:** needs the boot scene and shader bake (tier 2). It is 2D, so MSAA and glow don't apply. It already has idle fps and a desktop `tools/bench.sh`.
- **Golf Gone Far:** frame-rate work is done. Left over from start-up: the golfer (~130 ms) and locker (~170 ms) still build on the main thread during loading.
- **Sorry, Mayor:** start-up work is done. Left: MSAA 2× (tier 1 #2, which needs a look check because it's a 3D game with fine edges), and the iPhone 11 cold launch.
- **Tailgate Toss:** has the shader bake and a pack-size report. Needs MSAA checked as in tier 1 #2 and a device baseline.

## Tier 4: how we measure

- One standard device workload per game: `--autoplay` plus a fixed seed, written to `perf.txt` (the template now has `--perf` and `tools/pull_device_file.sh`).
- Two baseline runs, then two runs per change. A gain smaller than the baseline spread is not a win. Higher fps is not a win once the target is met: fewer presents, less CPU and less video memory are.
- Time on the iPhone 11 (floor) for start-up and frame time. Use the iPhone 17 Pro for ProMotion behaviour.
- Never judge performance in the Simulator (software GL).

## Dev loop

- Fixed 2026-12-14: `tools/run_headless.sh` left its timer's `sleep` holding stdout, so every check `tools/test.sh` reads through `$(...)` waited the full 120 s after Godot quit. The suite went from over 10 minutes to about 5 s.
- Open: `ui_test`, `boot_test` and `capture_test` fail because `--script` tests compile before the autoload names (`Save`, `Analytics`) exist. They need to run as scenes, or load kit scripts at run time.

## Suggested order

1. Tier 1 in the template, then `sync.sh` into games once each has a baseline.
2. Take a Bonkaroo baseline on the iPhone 11, apply tier 1, then the boot scene.
3. Plonk: boot scene and shader bake.
4. Tier 2 #2 and #3 as part of the Godot 4.8 move.
