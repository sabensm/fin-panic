# Social clips: edit

Turns a raw take from `tools/capture/` into a finished short: cuts, speed ramps, captions, punch-ins, flashes,
sparkles, sound effects, an optional music bed and the game's name at the end, as a 1080×1920 60 fps H.264 master (and
a 4:5 feed cut). Built from Golf Gone Far's edit, made general. numpy + Pillow + ffmpeg; nothing here runs in Godot.

```sh
tools/edit/setup.sh                                         # once: Python venv with numpy + Pillow (ffmpeg from Homebrew)
tools/edit/.venv/bin/python tools/edit/edit.py tools/edit/clips/example.json [--sheet-only] [--preview]
```
Writes, under `~/App Resources/<game>/marketing/` (`SLIP3_MEDIA` overrides):
- `masters/<prefix>_<date>_<shot>_<slug>_<secs>s_shorts.mp4` (+ `_feed45.mp4` for `"variants": ["4x5"]`)
- `contact-sheets/<shot>_<slug>.png`: a frame a second with the beat names and the caption safe box. `--sheet-only`
  renders just these (seconds, not minutes): look at it before rendering the master.
- `stills/`, `covers/`

`<prefix>` is the game's initials (from `config/name`), or `"prefix"` in the clip / `CLIP_PREFIX`.

## Per game
- **Font:** `"font": "assets/fonts/YourFont.ttf"` in a clip (or `CLIP_FONT`) to caption in the game's own face;
  otherwise a system face.
- **Music:** `"music": {"file": "assets/audio/theme.ogg", "db": -10}`, or `CLIP_MUSIC`. With none the clip has only the
  game's sound and the effects.
- **Wordmark:** `"wordmark": "path/to/wordmark.png"` (or `CLIP_WORDMARK`) for the end card; otherwise the game's name
  in the caption face. `"lower_third": false` drops it.
- Paths are relative to the repo, or `capture/…` for files in the marketing folder.

## Clip config (`clips/<shot>.json`)
- Times in `src`/`at`/`freeze` are raw seconds or `"<anchor>±s"`, where anchors are the take's `PAYOFF` names (and
  `step<n>` from `STEP` lines). `out` is an output second (negative = from the end); `dur` is output seconds.
- `segments`: `{beat, src:[a,b], speed}` (speed may be `[from,to]` for a ramp) or `{beat, freeze:t, dur}`.
  Beats are `tease`, `setup`, `turn`, `payoff`, `tag`. `tease: true` marks a glimpse reused out of order.
- `fx` types: `caption` / `label` / `stamp` (text, size, color, y, anim pop|slam|fade|none, rot), `counter`, `bar`,
  `punch` (scale, cx, cy, in), `zoom`, `shake`, `flash`, `chroma`, `zoomblur`, `glow`, `rays`, `sparkles`, `dim`,
  `band`, `tint`, `vignette`, `split` (before/after panels, `left_raw`/`right_raw`), `stack`.
- `sfx`: `{name, at|out, db}`; the sounds are made by `sfx.py` (whoosh, hit, boom, riser, ding, tick, slam, sparkle,
  pop). `music`: `db`, `duck` windows. `stills`: `{at, name}` saves that frame.
- Any segment, effect or sfx can name its own take with `"raw": "capture/raw/<scene>/<skin>"`.

Captions stay in the safe box x 120–960, y 270–840 (outlined on the contact sheets); the platforms' buttons and the
post text cover the rest. A good short: the payoff in the first second as a tease, the setup, the payoff slowed, and
a question to end on.
