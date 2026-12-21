# Store tools: App Store screenshots, listing art and preview videos

Made from what Golf Gone Far and Sorry, Mayor each built, kept general: the game's own steps live in one hooks file
and two JSON files, so the tools themselves never change per game. Everything here stays out of the release build
(`exclude_filter` has `tools/*`). Output goes to `tools/store/out/` (git-ignored); copy the finished pack to
`~/App Resources/<Game>/`, never into the repo.

The method: the real game runs in a SubViewport at the device's exact pixel size, with the phone's safe-area insets
pinned (`Slip3SafeArea.pinned_insets`), so a screenshot is what that phone shows. `Slip3.tool_run()` is true here,
so the save is never written and analytics never sends.

## 1. Teach it your game (once)
Copy `hooks.example.gd` to `hooks.gd` and fill in what it needs: how to put the game in a shot's state
(`prepare`), when the scene is ready to capture (`is_ready`), what to do before each shot or at a take's start.
Every hook is optional. The scene it runs is `GameServices.BOOT_MAIN` unless `SCENE=` says otherwise.

## 2. Find the moments (survey)
```
JOB=survey DEV=iphone69 NAME=play EVERY=15 DUR=20 tools/store/run.sh
```
Small JPGs every 15 frames plus `survey.txt` in `out/surveys/<dev>/<name>/`. Pick the times worth keeping.

## 3. Screenshots (shots)
```
JOB=shot DEV=iphone69 NAME=play TIMES=2,6.5 tools/store/run.sh      # also DEV=iphone63, DEV=ipad13
```
PNG, RGB with no alpha, at Apple's size: `out/screens/<dev>/<name>_<n>.png`. Look them over with
`python3 tools/store/contact.py tools/store/out/screens/iphone69 sheet.png`.

## 4. Store frames (studio)
Copy `shots.example.json` to `shots.json`: a headline, a sub line, a background, an optional slanted band and tilt
per shot, and the listing art (header, search, universal). Then:
```
tools/store/run.sh res://tools/store/studio.tscn          # DEVS=iphone69 ONLY=01_play SAFE=1 (draws art's safe box)
```
Writes `out/studio/<slot>/<name>.png` and `out/studio/listing/<kind>-WxH.png`. `font` is a path to the game's own
font; empty uses Godot's default.

## 5. Preview video (takes, reel, encode)
A take records the game playing, frame by frame, with its sound (Movie Maker writes the .avi):
```
MOVIE=tools/store/out/takes/vid_iphone/play.avi JOB=take DEV=vid_iphone NAME=play DUR=12 tools/store/run.sh
```
Copy `reel.example.json` to `reel.json` (the segments: which take, from when, how long, the headline over it, a slow
zoom; then the end card), then:
```
tools/store/run.sh res://tools/store/reel.tscn
python3 tools/store/make_preview.py              # → out/preview/vid_iphone.mp4 + a poster PNG
```
The sound of each segment is cut from its take at the same moment as the picture, faded at the cuts, mixed with the
optional music bed and levelled to -16 LUFS. The video is H.264 High at 30 fps with AAC 48 kHz stereo, Apple's spec.
Keep it 15 to 30 seconds and show only real gameplay (App Review 2.3.10). Needs ffmpeg (`brew install ffmpeg`).

## 6. Check before upload
```
python3 tools/store/check_assets.py              # ALL OK, or one line per problem (needs Pillow and ffprobe)
```
Sizes, RGB with no alpha, 3 to 10 screenshots per set, art sizes, and the video spec.

## 7. Other languages
Put `LOCALE=de` (any language the game ships: `pt_BR`, `ja`...) in front of any step above. The game runs in that
language and everything goes under `tools/store/out/de/` instead of `out/`, so English is never overwritten:
```
LOCALE=de JOB=shot DEV=iphone69 NAME=play TIMES=2,6.5 tools/store/run.sh
LOCALE=de tools/store/run.sh res://tools/store/studio.tscn
python3 tools/store/check_assets.py tools/store/out/de
```
A take's sound goes to `MOVIE=tools/store/out/de/takes/<dev>/<take>.avi`. Headlines in `shots.json` and `reel.json`
take one string for every language or one per language: `"head": {"en": "ONE TAP", "de": "EIN TIPP"}` (a language
with none gets English). Without `LOCALE` the game runs in English even on a Mac set to another language.
These pictures are also the easiest way to check a translation nobody on the team reads: look for clipped words
and English left over (read `tools/i18n/README.md`). A game font without Japanese or Korean letters falls back to
the Mac's own font, so check those screens closely.

## Files
| File | What it does |
|---|---|
| `devices.gd` | Apple's sizes, insets and listing-art safe boxes; the shared maths (`tools/tests/store_test.gd` pins it) |
| `grab.gd` | Runs the game at a device size: `JOB=shot`, `survey` or `take` |
| `studio.gd` | Frames screenshots into store images and listing art |
| `reel.gd` | Cuts takes into the preview's frames with headlines and an end card |
| `make_preview.py` | Mixes the sound and encodes the preview |
| `check_assets.py` | Checks the pack against Apple's specs |
| `contact.py` | A contact sheet of a folder of images |
| `run.sh` | Runs a tool scene with a kill timer at 30 fps (`MOVIE=` records sound) |
