# Social clips: capture

Records a scripted play-through of the real game as a 1080×1920, 60 fps take, ready for `tools/edit/` to cut into a
short (TikTok, Reels, Shorts). Built from Golf Gone Far's recorder, made general. Debug builds only: `tools/` never
ships (`./build.sh release-check`).

Outputs and raw takes live outside the repo, in `~/App Resources/<game>/marketing/` (`SLIP3_MEDIA` overrides it;
`python3 tools/edit/clipcfg.py media` prints it). Only the code is in git.

## How it works
- `scene.tscn` runs `runner.gd`: it builds the game in a 1080×1920 SubViewport (UI laid out at 720×1280, as on a
  phone), plays a **scene** (a JSON list of timed inputs) tick by tick at a fixed 60 fps, and Godot's Movie Maker
  writes every frame and the game's sound. `capture.sh` then encodes the take (H.264 + AAC, loudness -14 LUFS).
- The **adapter** is the only game-specific part: how to build the game, how to get it to the right screen, and what
  each input does. Copy `adapter.example.gd` to `adapter.gd` and change it; without one the example runs. The
  example boots `GameServices.BOOT_MAIN`, reuses `tools/store/hooks.gd` (the store tools' `prepare` / `is_ready`) to
  reach a screen, and knows `tap`, `drag`, `key`, `call` (a method on main) and `payoff`.
- Every run is a tool run (`Slip3.tool_run()`): the save never writes, analytics and ads stay off. Seed your game's
  randomness from `rng.gd` (the scene's `seed`) so a take is the same every time.
- The game's music plays in the take unless the scene says `"music": false` (or an input `{"do": "music", "on": false}`).
  Mute it when the edit adds its own bed (`tools/edit/`, `"music": {"file": …}`), so cuts don't make the song jump.

## A scene (`scenes/<id>.json`)
```json
{"id": "example", "skin": "default", "screen": "start", "seed": 1, "music": true, "hud": true,
 "record_from": 30, "stop_tick": 600, "covers": {"cover": 300},
 "inputs": [{"t": 120, "do": "tap", "x": 360, "y": 900},
            {"t": 240, "do": "payoff", "name": "tap"}],
 "expect": {}}
```
- `t` is a tick (60 a second) from the start; `x`/`y` are in the 720×1280 layout.
- `payoff` (or any input with a `"payoff": "<name>"` key) prints `PAYOFF <tick> <name>` to the take's `log.txt`.
  These are the anchors the edit cuts on (`"tap+0.5"`), so mark every moment you'll want to find.
- `record_from` drops the boot frames; `stop_tick` ends the take; `covers` saves frames as PNGs (cover images).
- `expect` holds checks your adapter's `state()` must meet at the end (`SCENE_CHECK` lines; a failed one fails the take).
- `sets` (instead of `skin`) records the same scene once per skin; what a skin means is up to the adapter.
- `SAFE=1` draws the platforms' UI zones (`safe_zones.json`) over the take, to check nothing important sits under
  the caption or the buttons.

## Run it (on the Mac)
```sh
tools/capture/capture.sh example            # → <marketing>/raw/example/default/clip.mp4 + log.txt + scene.json
SAFE=1 tools/capture/capture.sh example     # with the safe zones drawn
tools/capture/master.sh "$(python3 tools/edit/clipcfg.py media)/raw/example/default" A1 first_tap 6 15 9 tap 1.5
                                             # a quick master straight from a take, no edit
```
Then cut it: `tools/edit/README.md`.

## Not yet seen running
Written from Golf Gone Far's recorder, which runs; the general runner, the example adapter and its pushed touches
(in a SubViewport with a 2D size override) have not been run in this template. Check the first take's frames.
