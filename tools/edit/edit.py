"""Social clip edit (from Golf Gone Far, made general): raw capture + clip config -> 1080x1920 60 fps short.

    tools/edit/.venv/bin/python tools/edit/edit.py tools/edit/clips/example.json [--preview] [--sheet-only]

Pipeline (numpy + Pillow + ffmpeg, no Node/Chrome): frames are streamed out of the raw capture
per segment, retimed (speed ramps, freezes), run through the effects stack, piped into libx264;
the soundtrack is assembled in one ffmpeg filtergraph (retimed game audio, synthesised SFX,
the game's own music bed, if the clip names one, ducked under hits) and loudness-normalised to -14 LUFS in two passes.

A clip config (JSON) is the only per-clip work. Times:
  * "src" times are raw-capture seconds: a number, or "<anchor>+/-secs" where the anchor is a
    PAYOFF / STEP name printed by the capture run (capture/raw/<shot>/log.txt).
  * effects with "at" (src time) land where that source moment plays in the edit (tease
    segments are skipped when mapping); "out" pins an effect to an output second instead.
  * "dur" is always output seconds.
See tools/edit/README.md for every key.
"""
import json
import math
import os
import shutil
import tempfile
import time
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clipcfg  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
# Outputs and raw takes live outside the repo (clipcfg.media(): ~/App Resources/<game>/marketing, or SLIP3_MEDIA).
# "capture/…" paths in clip configs resolve here.
MEDIA = clipcfg.media()
W, H, FPS = 1080, 1920, 60
SAFE = (120, 270, 960, 840)
# Framing limits (2026-11-24: earlier cuts read as over-zoomed and soft). Every digital zoom is a crop + upscale,
# so punch-ins stay small and short, and slow zooms never pass ZOOM_MAX. Configs can ask for more; they get these.
PUNCH_MAX = 1.12      # peak scale of a punch-in
PUNCH_HOLD = 0.6      # seconds a punch-in may last before it eases back out
ZOOM_MAX = 1.25       # slow push-ins (and tease close-ups)          # captions stay inside this box (platform UI covers the rest)
# Caption face: the clip's "font" (or CLIP_FONT), else a system face. Use the game's own UI font for its look.
FONT_PATH, FONT_HEAVY, FONT_BOLD = clipcfg.font()
INK = (20, 24, 58)
GOLD = (255, 196, 40)
COLORS = {"white": (255, 255, 255), "gold": GOLD, "green": (70, 220, 110), "blue": (90, 170, 255),
          "purple": (190, 120, 255), "red": (255, 80, 70), "ink": INK, "legendary": (255, 178, 38)}
MUSIC = None      # set per clip: "music": {"file": "assets/audio/theme.ogg"} or CLIP_MUSIC; none = no music bed
WORDMARK = None   # set per clip: "wordmark": "path/to/wordmark.png" or CLIP_WORDMARK; none = the game's name as text


def col(c):
    if isinstance(c, str):
        if c.startswith("#"):
            return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))
        return COLORS[c]
    return tuple(c)


def ease_out(k):
    k = min(max(k, 0.0), 1.0)
    return 1 - (1 - k) ** 3


def ease_back(k, s=1.9):
    k = min(max(k, 0.0), 1.0) - 1
    return 1 + (s + 1) * k ** 3 + s * k ** 2


_fonts = {}


def font(size, weight=FONT_HEAVY):
    key = (size, weight)
    if key not in _fonts:
        if FONT_PATH is None:
            _fonts[key] = ImageFont.load_default(size)
        else:
            _fonts[key] = ImageFont.truetype(FONT_PATH, size, index=weight if FONT_PATH.endswith(".ttc") else 0)
    return _fonts[key]


# ---------------------------------------------------------------------------------- config / time

class Clip:
    """A clip config. Segments and effects may name their own "raw" take (a path under the repo, or
    relative to the config's "raw_root"); otherwise they use the config's "raw"."""

    def __init__(self, path):
        self.path = Path(path)
        self.cfg = json.loads(self.path.read_text())
        c = self.cfg
        self.raw = self.resolve(c.get("raw"))
        self.video = self.raw / "clip.mp4" if self.raw else None
        self._raws = {}
        self.anchors = self.anchors_of(self.raw) if self.raw else {}
        self.frames = []          # per output frame: (seg_index, src_time)
        self.seg_beats = []
        self.seg_raw = []
        self._timeline()
        self.n = len(self.frames)
        self.dur = self.n / FPS

    def resolve(self, r):
        if not r:
            return None
        root = self.cfg.get("raw_root", "")
        r = str(r)
        if not r.startswith("capture/") and root:
            r = str(Path(root) / r)
        return MEDIA / r[len("capture/"):] if r.startswith("capture/") else ROOT / r

    def anchors_of(self, raw):
        key = str(raw)
        if key in self._raws:
            return self._raws[key]
        a = {}
        log = raw / "log.txt"
        for line in log.read_text(errors="replace").splitlines():
            p = line.split()
            if len(p) >= 3 and p[0] == "PAYOFF":
                a.setdefault(p[2], int(p[1]) / FPS)
            elif len(p) >= 4 and p[0] == "STEP":
                a.setdefault("step%s" % p[2], int(p[1]) / FPS)
        if raw == self.raw:
            a.update({k: float(v) for k, v in self.cfg.get("anchors", {}).items()})
        self._raws[key] = a
        return a

    def src(self, v, raw=None):
        if isinstance(v, (int, float)):
            return float(v)
        raw = raw or self.raw
        anchors = self.anchors_of(raw)
        m = re.fullmatch(r"\s*([A-Za-z_][\w]*)\s*(?:([+-])\s*([\d.]+))?\s*", v)
        if not m:
            raise ValueError("bad time %r" % v)
        if m.group(1) not in anchors:
            raise KeyError("no anchor %r in %s (have %s)" % (m.group(1), raw, sorted(anchors)))
        t = anchors[m.group(1)]
        if m.group(2):
            t += float(m.group(3)) * (1 if m.group(2) == "+" else -1)
        return t

    def video_of(self, si):
        return self.seg_raw[si] / "clip.mp4"

    def fx_raw(self, fx):
        return self.resolve(fx["raw"]) if "raw" in fx else self.raw

    def _timeline(self):
        for i, sg in enumerate(self.cfg["segments"]):
            self.seg_beats.append(sg.get("beat", ""))
            raw = self.resolve(sg["raw"]) if "raw" in sg else self.raw
            self.seg_raw.append(raw)
            if "freeze" in sg:
                t = self.src(sg["freeze"], raw)
                for _ in range(int(round(sg["dur"] * FPS))):
                    self.frames.append((i, t))
                continue
            a, b = self.src(sg["src"][0], raw), self.src(sg["src"][1], raw)
            sp = sg.get("speed", 1.0)
            s0, s1 = (sp, sp) if not isinstance(sp, list) else sp
            t = a
            while t < b - 1e-6:
                self.frames.append((i, t))
                k = (t - a) / max(b - a, 1e-6)
                t += (s0 + (s1 - s0) * k) / FPS

    def seg_bounds(self, si):
        sg = self.cfg["segments"][si]
        raw = self.seg_raw[si]
        if "freeze" in sg:
            a = self.src(sg["freeze"], raw)
            return a, a
        return self.src(sg["src"][0], raw), self.src(sg["src"][1], raw)

    def out_time(self, fx):
        """Output second for an effect: "out" wins (negative = from the end); else the first non-tease
        frame at/after "at" in the effect's raw (and in segment "seg" when given)."""
        if "out" in fx:
            v = fx["out"]
            return self.dur + v if v < 0 else v
        raw = self.fx_raw(fx)
        t = self.src(fx["at"], raw)
        segs = self.cfg["segments"]
        only = fx.get("seg")
        for j, (si, st) in enumerate(self.frames):
            if segs[si].get("tease") or self.seg_raw[si] != raw or (only is not None and si != only):
                continue
            if st >= t - 0.5 / FPS:
                return j / FPS
        raise ValueError("effect time %r is not in the edit" % fx["at"])

    def beat_at(self, ot):
        j = min(int(ot * FPS), self.n - 1)
        return self.seg_beats[self.frames[j][0]]


# ---------------------------------------------------------------------------------- frames

class Reader:
    """Streams one segment's source frames out of the raw MP4."""

    def __init__(self, video, a, b):
        self.a = a
        self.p = subprocess.Popen(
            ["ffmpeg", "-v", "error", "-ss", "%.4f" % a, "-i", str(video), "-t", "%.4f" % (b - a + 0.2),
             "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        self.i = -1
        self.cur = None

    def get(self, t):
        want = max(0, int(round((t - self.a) * FPS)))
        while self.i < want:
            buf = self.p.stdout.read(W * H * 3)
            if len(buf) < W * H * 3:
                break
            self.cur = np.frombuffer(buf, np.uint8).reshape(H, W, 3)
            self.i += 1
        return self.cur

    def close(self):
        self.p.stdout.close()
        self.p.kill()
        self.p.wait()


_still_cache = {}


def still(video, t):
    key = (str(video), round(t, 3))
    if key not in _still_cache:
        r = Reader(video, t, t + 0.05)
        _still_cache[key] = r.get(t).copy()
        r.close()
    return _still_cache[key]


# ---------------------------------------------------------------------------------- text layers

def text_layer(text, size, fill, stroke=None, stroke_w=None, shadow=True, weight=FONT_HEAVY, spacing=0.92,
               max_w=SAFE[2] - SAFE[0]):
    """RGBA image of (multi-line) centred text with a thick ink stroke and a drop shadow.
    Shrinks the size until the widest line fits max_w."""
    lines = text.split("\n")
    while True:
        f = font(size, weight)
        sw = stroke_w if stroke_w is not None else max(4, size // 9)
        widths = [f.getbbox(l, stroke_width=sw)[2] - f.getbbox(l, stroke_width=sw)[0] for l in lines]
        if max(widths) <= max_w or size <= 30:
            break
        size = int(size * 0.94)
    lh = int(size * spacing) + sw
    pad = sw + 18
    w = max(widths) + pad * 2
    h = lh * len(lines) + pad * 2 + int(size * 0.2)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    stroke = col(stroke or "ink")
    if shadow:
        sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        sd = ImageDraw.Draw(sh)
        for i, l in enumerate(lines):
            x = (w - widths[i]) / 2
            sd.text((x + size * 0.04, pad + i * lh + size * 0.07), l, font=f, fill=(0, 0, 0, 150),
                    stroke_width=sw, stroke_fill=(0, 0, 0, 150))
        img = Image.alpha_composite(img, sh.filter(ImageFilter.GaussianBlur(size * 0.05)))
        d = ImageDraw.Draw(img)
    for i, l in enumerate(lines):
        x = (w - widths[i]) / 2
        d.text((x, pad + i * lh), l, font=f, fill=col(fill) + (255,), stroke_width=sw, stroke_fill=stroke + (255,))
    return img


def scaled(layer, k, alpha=1.0, rot=0.0):
    if k <= 0.01 or alpha <= 0.01:
        return None
    im = layer
    if abs(k - 1.0) > 0.005:
        im = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.BILINEAR)
    if rot:
        im = im.rotate(rot, Image.BICUBIC, expand=True)
    if alpha < 0.999:
        a = im.getchannel("A").point(lambda v: int(v * alpha))
        im = im.copy()
        im.putalpha(a)
    return im


def paste_center(base, im, cx, cy):
    if im is None:
        return
    base.paste(im, (int(cx - im.width / 2), int(cy - im.height / 2)), im)


# ---------------------------------------------------------------------------------- effects

class FX:
    """One effect instance, resolved to output time [t0, t0+dur)."""

    def __init__(self, clip, d, idx):
        self.d = d
        self.kind = d["type"]
        self.t0 = clip.out_time(d)
        self.dur = float(d.get("dur", 0.5))
        self.idx = idx
        self.clip = clip
        self.cache = {}

    def k(self, ot):
        return (ot - self.t0) / self.dur if self.dur > 0 else 1.0

    def live(self, ot):
        return self.t0 <= ot < self.t0 + self.dur


def _pop_scale(e, inn=0.22, out=0.16):
    """Scale + alpha for a caption that pops in (overshoot) and fades out. e = secs since start."""
    return e, inn, out


def caption_anim(fx, ot):
    e = ot - fx.t0
    rest = fx.dur - e
    style = fx.d.get("anim", "pop")
    inn = 0.24
    if style == "slam":
        k = min(e / 0.14, 1.0)
        s = 2.3 - 1.3 * (k ** 2) if k < 1 else 1.0 + 0.06 * math.exp(-(e - 0.14) * 14) * math.cos((e - 0.14) * 40)
    elif style == "none":
        s = 1.0
    else:
        s = ease_back(e / inn) if e < inn else 1.0
        s = 0.55 + 0.45 * s
    a = 1.0 if style != "fade" else min(1.0, e / 0.2)
    if rest < 0.16 and not fx.d.get("hold_end"):
        a *= max(0.0, rest / 0.16)
    return s, a


class Renderer:
    def __init__(self, clip):
        self.clip = clip
        self.fx = [FX(clip, d, i) for i, d in enumerate(clip.cfg.get("fx", []))]
        lt = clip.cfg.get("lower_third", True)
        if lt:
            lt = lt if isinstance(lt, dict) else {}
            ltd = float(lt.get("dur", clip.cfg.get("lower_third_dur", 1.5)))
            self.fx.append(FX(clip, dict({"type": "lower_third", "out": -ltd, "dur": ltd}, **lt), len(self.fx)))
        self._rays = None
        self._glow = {}
        self._vig = None
        self._wordmark = None

    # -- camera: punch-in zoom + shake in one affine resample
    def camera(self, img, ot):
        zoom, cx, cy, sx, sy = 1.0, W / 2, H / 2, 0.0, 0.0
        for fx in self.fx:
            if not fx.live(ot):
                continue
            e = ot - fx.t0
            if fx.kind == "punch":
                s = min(fx.d.get("scale", 1.2), PUNCH_MAX)
                inn = min(fx.d.get("in", 0.1), 0.15)
                out = fx.d.get("out_ease", 0.25)
                d = min(fx.dur, PUNCH_HOLD + out)
                if e >= d:
                    continue
                if e < inn:
                    z = 1 + (s - 1) * ease_out(e / inn)
                elif d - e < out:
                    z = 1 + (s - 1) * ease_out((d - e) / out)
                else:
                    z = s
                if z > zoom:
                    zoom = z
                    cx, cy = fx.d.get("cx", W / 2), fx.d.get("cy", H / 2)
            elif fx.kind == "zoom":       # slow push-in over the whole duration (ken burns)
                s = min(fx.d.get("scale", 1.08), ZOOM_MAX)
                s0 = min(fx.d.get("from", 1.0), ZOOM_MAX)
                kk = fx.k(ot) if fx.d.get("linear") else ease_out(fx.k(ot))
                z = s0 + (s - s0) * kk
                if z > zoom:
                    zoom, cx, cy = z, fx.d.get("cx", W / 2), fx.d.get("cy", H / 2)
            elif fx.kind == "shake":
                amp = fx.d.get("amp", 22) * (1 - fx.k(ot)) ** 1.5
                ph = (ot - fx.t0) * 60
                sx += amp * math.sin(ph * 2.1 + fx.idx)
                sy += amp * math.cos(ph * 2.7 + fx.idx * 3)
        if zoom == 1.0 and sx == 0 and sy == 0:
            return img
        if sx or sy:
            zoom = max(zoom, 1.0 + (abs(sx) + abs(sy)) * 2.2 / W + 0.01)
        # input window: width W/zoom centred at (cx,cy) clamped inside the frame, then shake
        ww, hh = W / zoom, H / zoom
        x0 = min(max(cx - ww / 2, 0), W - ww) + sx / zoom
        y0 = min(max(cy - hh / 2, 0), H - hh) + sy / zoom
        x0 = min(max(x0, 0), W - ww)
        y0 = min(max(y0, 0), H - hh)
        return img.transform((W, H), Image.AFFINE, (1 / zoom, 0, x0, 0, 1 / zoom, y0), Image.BILINEAR)

    def rays(self):
        if self._rays is None:
            S = 2400
            im = Image.new("L", (S, S), 0)
            d = ImageDraw.Draw(im)
            c = S / 2
            for i in range(18):
                a0 = i * 2 * math.pi / 18
                a1 = a0 + 2 * math.pi / 18 * 0.42
                d.polygon([(c, c), (c + math.cos(a0) * S, c + math.sin(a0) * S),
                           (c + math.cos(a1) * S, c + math.sin(a1) * S)], fill=255)
            # fade toward the edges
            yy, xx = np.mgrid[0:S, 0:S]
            r = np.hypot(xx - c, yy - c) / (S / 2)
            fall = np.clip(1.15 - r, 0, 1) ** 1.3
            self._rays = Image.fromarray((np.asarray(im) * fall).astype(np.uint8))
        return self._rays

    def glow(self, radius):
        if radius not in self._glow:
            S = radius * 2
            yy, xx = np.mgrid[0:S, 0:S]
            r = np.hypot(xx - radius, yy - radius) / radius
            self._glow[radius] = np.clip(1 - r, 0, 1) ** 2
        return self._glow[radius]

    def vignette(self):
        if self._vig is None:
            yy, xx = np.mgrid[0:H, 0:W]
            r = np.hypot((xx - W / 2) / (W * 0.62), (yy - H / 2) / (H * 0.62))
            self._vig = np.clip(1.0 - 0.55 * np.clip(r - 0.55, 0, 1) ** 1.4, 0, 1)[..., None].astype(np.float32)
        return self._vig

    def frame(self, src, ot):
        arr = src
        fl = [fx for fx in self.fx if fx.live(ot)]
        kinds = {fx.kind for fx in fl}
        # pixel-level effects before the camera (they belong to the footage)
        if kinds & {"dim", "chroma", "zoomblur", "glow", "tint", "vignette", "stack", "split", "rays", "flash"}:
            a = arr.astype(np.float32)
            for fx in fl:
                e = ot - fx.t0
                if fx.kind == "dim":
                    amt = fx.d.get("amount", 0.45)
                    fade = min(1.0, e / 0.12) * min(1.0, (fx.dur - e) / 0.12)
                    a *= 1 - amt * fade
                elif fx.kind == "vignette":
                    a *= self.vignette()
                elif fx.kind == "tint":
                    c = np.array(col(fx.d.get("color", "gold")), np.float32)
                    amt = fx.d.get("amount", 0.18) * (1 - fx.k(ot)) if fx.d.get("decay", True) else fx.d.get("amount", 0.18)
                    a = a * (1 - amt) + c * amt
                elif fx.kind == "glow":
                    rad = int(fx.d.get("r", 520))
                    g = self.glow(rad)
                    gx, gy = int(fx.d.get("cx", W / 2)), int(fx.d.get("cy", H / 2))
                    pulse = fx.d.get("amount", 0.55) * (0.85 + 0.15 * math.sin(e * 9)) * min(1.0, e / 0.25)
                    if not fx.d.get("hold_end"):
                        pulse *= min(1.0, (fx.dur - e) / 0.25)
                    c = np.array(col(fx.d.get("color", "gold")), np.float32)
                    x0, y0 = gx - rad, gy - rad
                    xs, ys = max(0, x0), max(0, y0)
                    xe, ye = min(W, x0 + 2 * rad), min(H, y0 + 2 * rad)
                    sub = g[ys - y0:ye - y0, xs - x0:xe - x0][..., None]
                    a[ys:ye, xs:xe] += sub * c * pulse
                elif fx.kind == "rays":
                    rimg = self.rays()
                    ang = (e * fx.d.get("spin", 14)) % 360
                    rr = rimg.rotate(ang, Image.BILINEAR)
                    sz = rr.width
                    gx, gy = int(fx.d.get("cx", W / 2)), int(fx.d.get("cy", H / 2))
                    x0, y0 = gx - sz // 2, gy - sz // 2
                    m = np.asarray(rr, np.float32)[max(0, -y0):max(0, -y0) + H, max(0, -x0):max(0, -x0) + W] / 255
                    ys, xs = max(0, y0), max(0, x0)
                    hh, ww = min(H - ys, m.shape[0]), min(W - xs, m.shape[1])
                    amt = fx.d.get("amount", 0.32) * min(1.0, e / 0.3)
                    if not fx.d.get("hold_end"):
                        amt *= min(1.0, (fx.dur - e) / 0.3)
                    c = np.array(col(fx.d.get("color", "gold")), np.float32)
                    a[ys:ys + hh, xs:xs + ww] += m[:hh, :ww, None] * c * amt
                elif fx.kind == "chroma":
                    dpx = int(round(fx.d.get("px", 14) * (1 - fx.k(ot)) ** 1.2))
                    if dpx:
                        a[..., 0] = np.roll(a[..., 0], dpx, axis=1)
                        a[..., 2] = np.roll(a[..., 2], -dpx, axis=1)
                        a[..., 0] = np.roll(a[..., 0], dpx // 2, axis=0)
                elif fx.kind == "zoomblur":
                    amt = fx.d.get("amount", 0.06) * (1 - fx.k(ot))
                    if amt > 0.004:
                        base = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
                        cx, cy = fx.d.get("cx", W / 2), fx.d.get("cy", H / 2)
                        acc = a.copy()
                        for z in (1 + amt * 0.5, 1 + amt):
                            ww, hh = W / z, H / z
                            x0, y0 = cx - ww / 2 * (cx / (W / 2)), cy - hh / 2 * (cy / (H / 2))
                            acc += np.asarray(base.transform((W, H), Image.AFFINE, (1 / z, 0, x0, 0, 1 / z, y0),
                                                             Image.BILINEAR), np.float32)
                        a = acc / 3
                elif fx.kind == "stack":
                    # before/after: top half = a frozen source moment, bottom = live footage
                    rw = self.clip.fx_raw(fx.d)
                    top = still(rw / "clip.mp4", self.clip.src(fx.d["top"], rw)).astype(np.float32)
                    ty, by = int(fx.d.get("top_y", 480)), int(fx.d.get("bottom_y", 480))
                    ins = ease_out(e / 0.3)
                    live = a.copy()
                    hh = H // 2
                    a[:hh] = top[ty:ty + hh]
                    a[hh:] = live[by:by + hh]
                    # slide-in from the left on entry
                    if ins < 1:
                        off = int((1 - ins) * W)
                        a[:hh] = np.roll(a[:hh], -off, axis=1) * ins + live[:hh] * (1 - ins)
                    a[hh - 5:hh + 5] = np.array(col(fx.d.get("bar", "gold")), np.float32)
                elif fx.kind == "flash":
                    c = np.array(col(fx.d.get("color", "white")), np.float32)
                    amt = fx.d.get("amount", 0.85) * (1 - fx.k(ot)) ** 2
                    a = a * (1 - amt) + c * amt
            arr = np.clip(a, 0, 255).astype(np.uint8)
        img = Image.fromarray(arr)
        img = self.camera(img, ot)
        # overlays (screen space, never zoomed)
        for fx in fl:
            e = ot - fx.t0
            if fx.kind in ("caption", "stamp"):
                if "layer" not in fx.cache:
                    size = fx.d.get("size", 104 if fx.kind == "caption" else 150)
                    fx.cache["layer"] = text_layer(fx.d["text"], size, fx.d.get("color", "white"),
                                                   fx.d.get("stroke", "ink"), max_w=fx.d.get("max_w", SAFE[2] - SAFE[0]))
                    if fx.kind == "stamp":
                        fx.d.setdefault("anim", "slam")
                s, al = caption_anim(fx, ot)
                im = scaled(fx.cache["layer"], s, al, fx.d.get("rot", -6 if fx.kind == "stamp" else 0))
                paste_center(img, im, fx.d.get("x", W / 2), fx.d.get("y", 420))
            elif fx.kind == "counter":
                k = ease_out(min(1.0, e / fx.d.get("count", fx.dur * 0.7)))
                v = fx.d["from"] + (fx.d["to"] - fx.d["from"]) * k
                txt = fx.d.get("fmt", "{:,}").format(int(round(v)))
                lay = text_layer(txt, fx.d.get("size", 120), fx.d.get("color", "gold"), fx.d.get("stroke", "ink"))
                pop = 1.0 + 0.08 * math.exp(-max(0, e - fx.d.get("count", fx.dur * 0.7)) * 10) if k >= 1 else 1.0
                s, al = caption_anim(fx, ot)
                paste_center(img, scaled(lay, s * pop, al), fx.d.get("x", W / 2), fx.d.get("y", 560))
            elif fx.kind == "bar":
                # a stat bar filling (upgrade): label + track + fill from a to b
                k = min(1.0, max(0.0, e - fx.d.get("delay", 0.15)) / fx.d.get("fill", 0.7))
                k = k if fx.d.get("linear") else ease_out(k)
                v = fx.d["from"] + (fx.d["to"] - fx.d["from"]) * k
                x0, y0 = fx.d.get("x", 170), fx.d.get("y", 700)
                bw, bh = fx.d.get("w", 740), 46
                s, al = caption_anim(fx, ot)
                lay = Image.new("RGBA", (bw + 40, bh + 130), (0, 0, 0, 0))
                d = ImageDraw.Draw(lay)
                lab = text_layer(fx.d.get("label", "POWER"), 60, "white")
                lay.paste(lab, (0, 0), lab)
                ty = 86
                d.rounded_rectangle((10, ty, 10 + bw, ty + bh), bh // 2, fill=INK + (235,), outline=(255, 255, 255, 255), width=5)
                fw = int((bw - 16) * v / fx.d.get("max", 1.0))
                if fw > bh:
                    d.rounded_rectangle((18, ty + 8, 18 + fw, ty + bh - 8), (bh - 16) // 2, fill=col(fx.d.get("color", "gold")) + (255,))
                txt = fx.d.get("fmt", "LV {}").format(int(round(fx.d["lv_from"] + (fx.d["lv_to"] - fx.d["lv_from"]) * k)))
                tl = text_layer(txt, 54, "gold")
                lay.paste(tl, (bw + 40 - tl.width, 0), tl)
                im = scaled(lay, s, al)
                if im:
                    img.paste(im, (int(x0 + (lay.width - im.width) / 2), int(y0 + (lay.height - im.height) / 2)), im)
            elif fx.kind == "sparkles":
                d = ImageDraw.Draw(img, "RGBA")
                rng = np.random.default_rng(fx.idx + 11)
                n = fx.d.get("n", 46)
                cx, cy = fx.d.get("cx", W / 2), fx.d.get("cy", H / 2)
                for i in range(n):
                    ang = rng.uniform(0, 2 * math.pi)
                    sp = rng.uniform(300, 1100) * fx.d.get("speed", 1.0)
                    life = rng.uniform(0.5, 1.0) * fx.dur
                    delay = rng.uniform(0, 0.12)
                    tt = e - delay
                    if tt < 0 or tt > life:
                        continue
                    kk = tt / life
                    dist = sp * (1 - (1 - kk) ** 2) * 0.6
                    px, py = cx + math.cos(ang) * dist, cy + math.sin(ang) * dist + 220 * kk * kk
                    r = rng.uniform(8, 20) * (1 - kk)
                    c = col(fx.d.get("color", "gold")) if i % 3 else (255, 255, 255)
                    al = int(255 * (1 - kk))
                    d.polygon([(px, py - r * 2), (px + r * 0.45, py - r * 0.45), (px + r * 2, py), (px + r * 0.45, py + r * 0.45),
                               (px, py + r * 2), (px - r * 0.45, py + r * 0.45), (px - r * 2, py), (px - r * 0.45, py - r * 0.45)],
                              fill=c + (al,))
            elif fx.kind == "split":
                # before/after: two crops of the source side by side, inside the safe band
                ins = ease_out(e / 0.3)
                outk = min(1.0, (fx.dur - e) / 0.2) if not fx.d.get("hold_end") else 1.0
                dim = Image.new("RGBA", (W, H), INK + (int(150 * ins * outk),))
                img.paste(dim, (0, 0), dim)
                cx0, cy0, cx1, cy1 = fx.d.get("crop", [60, 400, 1020, 1360])
                pw = fx.d.get("panel", 500)
                ph = int(pw * (cy1 - cy0) / (cx1 - cx0))
                py = fx.d.get("y", 590) - ph // 2
                for side, key, label, lc in ((0, "left", fx.d.get("labels", ["BEFORE", "AFTER"])[0], "white"),
                                             (1, "right", fx.d.get("labels", ["BEFORE", "AFTER"])[1], "gold")):
                    v = fx.d.get(key, "live")
                    rw = self.clip.resolve(fx.d["%s_raw" % key]) if ("%s_raw" % key) in fx.d else self.clip.fx_raw(fx.d)
                    fr = src if v == "live" else still(rw / "clip.mp4", self.clip.src(v, rw))
                    pan = Image.fromarray(fr[cy0:cy1, cx0:cx1]).resize((pw, ph), Image.BILINEAR)
                    m = Image.new("L", (pw, ph), 0)
                    ImageDraw.Draw(m).rounded_rectangle((0, 0, pw - 1, ph - 1), 28, fill=255)
                    frame_l = Image.new("RGBA", (pw + 16, ph + 16), (0, 0, 0, 0))
                    ImageDraw.Draw(frame_l).rounded_rectangle((0, 0, pw + 15, ph + 15), 34, fill=col(lc) + (255,))
                    k2 = ease_back(min(1.0, max(0.0, e - 0.12 * side) / 0.32))
                    px = (W / 2 - pw - 12) if side == 0 else (W / 2 + 12)
                    px += (1 - k2) * (-700 if side == 0 else 700)
                    if outk < 1:
                        px += (1 - outk) * (-700 if side == 0 else 700)
                    img.paste(frame_l, (int(px - 8), int(py - 8)), frame_l)
                    img.paste(pan, (int(px), int(py)), m)
                    lab = text_layer(label, 58, lc)
                    img.paste(lab, (int(px + pw / 2 - lab.width / 2), int(py - lab.height + 14)), lab)
            elif fx.kind == "band":
                # dark band behind a caption so it reads over busy footage
                y0, y1 = fx.d.get("y0", 280), fx.d.get("y1", 620)
                fade = min(1.0, e / 0.12) * min(1.0, (fx.dur - e) / 0.12)
                ov = Image.new("RGBA", (W, y1 - y0), INK + (int(170 * fade * fx.d.get("amount", 1.0)),))
                img.paste(ov, (0, y0), ov)
            elif fx.kind == "label":
                lay = fx.cache.get("layer") or text_layer(fx.d["text"], fx.d.get("size", 58), fx.d.get("color", "white"))
                fx.cache["layer"] = lay
                s, al = caption_anim(fx, ot)
                paste_center(img, scaled(lay, s, al), fx.d.get("x", W / 2), fx.d.get("y", 420))
            elif fx.kind == "lower_third":
                if self._wordmark is None:
                    if WORDMARK is not None:
                        wm = Image.open(WORDMARK).convert("RGBA")
                        wm = wm.crop(wm.getbbox())
                        tw = 400
                        self._wordmark = wm.resize((tw, int(wm.height * tw / wm.width)), Image.LANCZOS)
                    else:
                        self._wordmark = text_layer(clipcfg.title().upper(), 64, "white")
                k = ease_out(e / 0.3)
                im = scaled(self._wordmark, 1.0, k)
                if im:
                    if "y" in fx.d:   # centred at y
                        img.paste(im, (int(W / 2 - im.width / 2), int(fx.d["y"] - im.height / 2 + 30 * (1 - k))), im)
                    else:
                        img.paste(im, (int(SAFE[0] - 40 * (1 - k)), int(SAFE[3] - im.height)), im)
        return img


# ---------------------------------------------------------------------------------- audio

def atempo_chain(s):
    s = max(0.05, s)
    parts = []
    while s < 0.5:
        parts.append(0.5)
        s /= 0.5
    while s > 2.0:
        parts.append(2.0)
        s /= 2.0
    parts.append(s)
    return ",".join("atempo=%.5f" % p for p in parts)


def build_audio(clip, rend, work, sfx_dir):
    segs = clip.cfg["segments"]
    total = clip.dur
    # output span per segment
    spans = {}
    for j, (si, _) in enumerate(clip.frames):
        spans.setdefault(si, [j, j])[1] = j
    # input 0 = the music loop, then one input per raw take the segments use
    if MUSIC is not None:
        inputs = ["-stream_loop", "-1", "-i", str(MUSIC)]
    else:
        inputs = ["-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo"]
    vid_in = {}
    for si in sorted(spans):
        v = str(clip.video_of(si))
        if v not in vid_in:
            vid_in[v] = 1 + len(vid_in)
            inputs += ["-i", v]
    fc = []
    labels = []
    ga = clip.cfg.get("game_audio", {})
    for si, (j0, j1) in sorted(spans.items()):
        sg = segs[si]
        out_d = (j1 - j0 + 1) / FPS
        lab = "g%d" % si
        gain = sg.get("gain", ga.get("gain", 1.0))
        if "freeze" in sg or sg.get("mute"):
            fc.append("aevalsrc=0|0:s=48000:d=%.4f[%s]" % (out_d, lab))
        else:
            a, b = clip.seg_bounds(si)
            sp = sg.get("speed", 1.0)
            sp = sum(sp) / 2 if isinstance(sp, list) else sp
            g = gain * (sg.get("slow_gain", 0.55) if sp < 0.8 else (0.8 if sp > 1.3 else 1.0))
            fc.append("[%d:a]atrim=" % vid_in[str(clip.video_of(si))] + "%.4f:%.4f,asetpts=PTS-STARTPTS,aresample=48000,%s,volume=%.3f,apad,atrim=0:%.4f[%s]"
                      % (a, b, atempo_chain(sp), g, out_d, lab))
        labels.append("[%s]" % lab)
    fc.append("%sconcat=n=%d:v=0:a=1[game]" % ("".join(labels), len(labels)))
    # SFX
    mix = ["[game]"]
    n_in = 1 + len(vid_in)
    for i, s in enumerate(clip.cfg.get("sfx", [])):
        t = clip.out_time(s)
        inputs += ["-i", str(sfx_dir / ("%s.wav" % s["name"]))]
        ms = int(max(0.0, t + s.get("lead", 0.0)) * 1000)
        db = s.get("db", 0.0)
        fc.append("[%d:a]adelay=%d|%d,volume=%.2fdB[s%d]" % (n_in, ms, ms, db - 3.0, i))
        mix.append("[s%d]" % i)
        n_in += 1
    # music bed: the game's own loop, ducked under hits
    mu = clip.cfg.get("music", {})
    duck = []
    for w in mu.get("duck", []):
        t0 = clip.out_time({"at": w[0]} if isinstance(w[0], str) else {"out": w[0]})
        duck.append((t0, t0 + float(w[1])))
    expr = "1"
    for (a, b) in duck:
        expr = "if(between(t,%.3f,%.3f),%.2f,%s)" % (a, b, mu.get("duck_to", 0.3), expr)
    start = mu.get("start", 0.0)
    fc.append("[0:a]atrim=%.3f:%.3f,asetpts=PTS-STARTPTS,aresample=48000,volume=%.2fdB,volume='%s':eval=frame,"
              "afade=t=in:d=0.4,afade=t=out:st=%.3f:d=0.6[mus]" % (start, start + total, mu.get("db", -11.0), expr, max(0, total - 0.6)))
    mix.append("[mus]")
    fc.append("%samix=inputs=%d:normalize=0:duration=first,atrim=0:%.4f,afade=t=in:d=0.03,afade=t=out:st=%.3f:d=0.08[mix]"
              % ("".join(mix), len(mix), total, max(0, total - 0.08)))
    pre = work / "audio_pre.wav"
    subprocess.run(["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex", ";".join(fc), "-map", "[mix]",
                    "-ac", "2", "-ar", "48000", str(pre)], check=True)
    # two-pass loudnorm to -14 LUFS
    m = subprocess.run(["ffmpeg", "-hide_banner", "-i", str(pre), "-af", "loudnorm=I=-14:TP=-1.5:LRA=11:print_format=json",
                        "-f", "null", "-"], capture_output=True, text=True).stderr
    js = json.loads(m[m.rindex("{"):m.rindex("}") + 1])
    out = work / "audio.wav"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(pre), "-af",
                    "loudnorm=I=-14:TP=-1.5:LRA=11:measured_I=%s:measured_TP=%s:measured_LRA=%s:measured_thresh=%s:offset=%s:linear=true,aresample=48000"
                    % (js["input_i"], js["input_tp"], js["input_lra"], js["input_thresh"], js["target_offset"]),
                    "-ar", "48000", str(out)], check=True)
    return out


# ---------------------------------------------------------------------------------- render

def render(cfg_path, preview=False, sheet_only=False):
    global MUSIC, WORDMARK, FONT_PATH, FONT_HEAVY, FONT_BOLD
    clip = Clip(cfg_path)
    c = clip.cfg
    MUSIC = clipcfg.optional_path("CLIP_MUSIC", c.get("music", {}).get("file"))
    WORDMARK = clipcfg.optional_path("CLIP_WORDMARK", c.get("wordmark"))
    if os.environ.get("CLIP_FONT") or c.get("font"):
        FONT_PATH, FONT_HEAVY, FONT_BOLD = clipcfg.font(c)
        _fonts.clear()
    prefix = clipcfg.prefix(c)
    shot, slug = c["shot"], c["slug"]
    work = Path(tempfile.mkdtemp(prefix="clip_edit_"))
    work.mkdir(parents=True, exist_ok=True)
    rend = Renderer(clip)
    secs = int(round(clip.dur))
    date = c.get("date") or time.strftime("%Y%m%d")
    name = "%s_%s_%s_%s_%ds_%s.mp4" % (prefix, date, shot, slug, secs, c.get("dest", "shorts"))
    masters = MEDIA / "masters"
    masters.mkdir(parents=True, exist_ok=True)
    out = masters / name
    review_t = sorted(set([0.0, 0.5, 1.0] + [float(s) for s in range(2, int(clip.dur) + 1)] + [round(clip.dur - 1 / FPS, 3)]))
    review_f = {min(int(round(t * FPS)), clip.n - 1): t for t in review_t}
    still_f = {}
    for s in c.get("stills", []):
        still_f[min(int(round(clip.out_time(s) * FPS)), clip.n - 1)] = s["name"]
    review = {}
    if sheet_only and out.exists():
        pass
    sfx_dir = work / "sfx"
    sys.path.insert(0, str(Path(__file__).parent))
    import sfx as sfxmod
    sfxmod.build(sfx_dir)
    vid_tmp = work / "video.mp4"
    enc = None
    if not sheet_only:
        enc = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, H),
                                "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-preset", "veryfast" if preview else "slow",
                                "-crf", "17", "-profile:v", "high", "-pix_fmt", "yuv420p", "-r", str(FPS), str(vid_tmp)],
                               stdin=subprocess.PIPE)
    reader, cur_seg = None, -1
    segs = c["segments"]
    for j, (si, st) in enumerate(clip.frames):
        if sheet_only and j not in review_f and j not in still_f:
            continue
        if si != cur_seg or reader is None:
            if reader:
                reader.close()
            sg = segs[si]
            a, b = clip.seg_bounds(si)
            reader = Reader(clip.video_of(si), a, b)
            cur_seg = si
            if sheet_only:
                pass
        src = reader.get(st) if not sheet_only else still(clip.video_of(si), st)
        img = rend.frame(src, j / FPS)
        if enc:
            enc.stdin.write(img.tobytes())
        if j in review_f:
            review[review_f[j]] = img.copy()
        if j == 0 and not sheet_only:
            cd = MEDIA / "covers"
            cd.mkdir(parents=True, exist_ok=True)
            img.save(cd / name.replace(".mp4", "_cover.png"))
        if j in still_f:
            sd = MEDIA / "stills"
            sd.mkdir(parents=True, exist_ok=True)
            img.save(sd / ("%s_%s_%s_%s.png" % (prefix, date, shot, still_f[j])))
        if j % 120 == 0:
            print("  %s %d/%d" % (shot, j, clip.n), flush=True)
    if reader:
        reader.close()
    if enc:
        enc.stdin.close()
        enc.wait()
        aud = build_audio(clip, rend, work, sfx_dir)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(vid_tmp), "-i", str(aud), "-map", "0:v", "-map", "1:a",
                        "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", "-shortest", str(out)], check=True)
        for old in masters.glob("%s_*_%s_%s_*s_*.mp4" % (prefix, shot, slug)):
            if old != out:
                old.unlink()
        print("MASTER", out, "%.2fs" % clip.dur)
        # 4:5 feed/iPad variant: a 1080x1350 window from y 200 keeps every caption (safe box y 270-840)
        for v in c.get("variants", []):
            if v == "4x5":
                vo = masters / name.replace("_%s.mp4" % c.get("dest", "shorts"), "_feed45.mp4")
                subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(out), "-vf", "crop=1080:1350:0:200",
                                "-c:v", "libx264", "-preset", "slow", "-crf", "17", "-pix_fmt", "yuv420p", "-c:a", "copy",
                                "-movflags", "+faststart", str(vo)], check=True)
                for old in masters.glob("%s_*_%s_%s_*s_feed45.mp4" % (prefix, shot, slug)):
                    if old != vo:
                        old.unlink()
                print("VARIANT", vo)
    contact_sheet(clip, review)
    shutil.rmtree(work, ignore_errors=True)   # intermediates never outlive the render
    return out


def contact_sheet(clip, review):
    sd = MEDIA / "contact-sheets"
    sd.mkdir(parents=True, exist_ok=True)
    tw, th = 270, 480
    ts = sorted(review)
    cols = 6
    rows = (len(ts) + cols - 1) // cols
    head = 54
    sheet = Image.new("RGB", (tw * cols, head + (th + 30) * rows), (16, 18, 30))
    d = ImageDraw.Draw(sheet)
    c = clip.cfg
    d.text((10, 10), "%s %s  %.1fs  tease: %s" % (c["shot"], c["slug"], clip.dur, c.get("tease", "")),
           font=font(28, FONT_BOLD), fill=(255, 255, 255))
    beat_cols = {"tease": (255, 90, 90), "setup": (90, 170, 255), "turn": (255, 200, 60), "payoff": (255, 140, 0), "tag": (120, 220, 120)}
    for i, t in enumerate(ts):
        im = review[t].resize((tw, th), Image.BILINEAR)
        dd = ImageDraw.Draw(im)
        sx, sy = tw / W, th / H
        dd.rectangle((SAFE[0] * sx, SAFE[1] * sy, SAFE[2] * sx, SAFE[3] * sy), outline=(0, 255, 255), width=1)
        x, y = (i % cols) * tw, head + (i // cols) * (th + 30)
        sheet.paste(im, (x, y + 30))
        beat = clip.beat_at(t)
        d.rectangle((x, y, x + tw - 2, y + 28), fill=beat_cols.get(beat, (80, 80, 80)))
        d.text((x + 6, y + 3), "%.1fs  %s" % (t, beat.upper()), font=font(20, FONT_BOLD), fill=(0, 0, 0))
    p = sd / ("%s_%s.png" % (c["shot"], c["slug"]))
    sheet.save(p)
    print("SHEET", p)


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    for a in args:
        render(a, preview="--preview" in sys.argv, sheet_only="--sheet-only" in sys.argv)
