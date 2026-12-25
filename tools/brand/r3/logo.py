"""The logo: CHOMP is the shark (its skin), CHASE is the swimmer (the striped suit), both on one wave."""
import os, sys, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cast import *
import numpy as np
from letters import GLYPHS, H, r, arc
from shark import tooth, eye
from icons3d import group, made

RO = H / 2
STROKES = {k: v for k, v in GLYPHS.items()}
STROKES["C"] = ([arc(RO, RO, RO - r, RO - r, 46, 314, 40)], 2 * RO - .22)
STROKES["O"] = ([arc(RO, RO, RO - r, RO - r, 0, 360, 60)], 2 * RO)


_rim = None


def letter(ch, mat, fat=1.10, deep=.95):
    strokes, wide = STROKES[ch]
    out = []
    for s in strokes:
        pts = [s[0]]
        for a, b in zip(s, s[1:]):
            n = max(1, int(math.dist(a, b) / .06))
            pts += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(1, n + 1)]
        out.append(tube("s", [(x, y, 0) for x, y in pts], r * fat, None, res=10))
        for p in (pts[0], pts[-1]) + tuple(s[1:-1] if len(s) < 8 else ()):
            b = ball("cap", r * fat, None, n=40)
            b.data.transform(Matrix.Translation((p[0], p[1], 0)))
            out.append(b)
    o = melt(out, .024, 16, "letter " + ch, mat)
    o.data.transform(Matrix.Diagonal((1, 1, deep, 1)))
    o.data.transform(Matrix.Translation((-wide / 2, -H / 2, 0)))
    return o, wide


def rim():
    global _rim
    _rim = _rim or Mat("rim", "#0C2350", rough=.3, coat=.8)
    return _rim


def hide(top="#2E8CF0", low="#1463D2"):  # shark skin: back, a soft wavy edge, belly
    m = Mat("hide", BLUE, rough=.26, coat=.9, sss=.12, scale=.12, radius=(.4, .6, 1))
    x, y, z = m.xyz()
    e = m.math("ADD", -.36, m.math("MULTIPLY", m.math("SINE", m.math("MULTIPLY", x, 5.0)), .045))
    m.color(m.mix(m.step(-.012, .012, m.math("SUBTRACT", y, e)), "#FFFBEF", m.mix(m.step(-.4, 1.0, y), top, low)))
    return m


def suit():
    m = Mat("suit", "#FFC21F", rough=.34, coat=.6, sss=.12, scale=.1)
    y = m.xyz()[1]
    m.color(m.mix(m.step(-.72, -.66, m.math("SINE", m.math("ADD", m.math("MULTIPLY", y, math.tau / .98), 1.1))), "#FFF6DA", "#FFC400"))
    return m


def word(text, mat, x0, y0, bow, k=1.0, lean=0.0, tight=-.02):
    wide = [STROKES[c][1] * k for c in text]
    total, x, out = sum(wide) - tight * (len(text) - 1), x0, {}
    x = x0 - total / 2
    for c, w in zip(text, wide):
        o, _ = letter(c, mat)
        q, _ = letter(c, rim(), 1.62, .62)
        q.data.transform(Matrix.Translation((0, 0, -.30)))
        if lean:
            q.data.transform(Matrix(((1, lean, 0, 0), (0, 1, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1))))
        if lean:
            o.data.transform(Matrix(((1, lean, 0, 0), (0, 1, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1))))
        if text == "CHASE" and c == "E":
            for z in (o, q):
                k2 = 1.0 if z is o else .80
                cut(z, prism("b", bite_shape(1.0, 1.05, float(OPT.get("BITE", .92)) * k2, 120, 330, 6, .17) + [(3, 0), (3, 3), (.6, 3)], -2, 2, Mat("crumb", "#FFE9A8", rough=.6, coat=0) if z is o else rim()))
        cx = x + w / 2
        y, y2 = bow(cx), bow(cx + .01)
        g = group([o, q], (cx, 0, y0 + y), (90, 0, 0), k)
        g.rotation_euler = (math.radians(90), 0, 0)
        g.rotation_euler = (Matrix.Rotation(-math.atan2(y2 - y, .01), 3, "Y") @ Matrix.Rotation(math.radians(90), 3, "X")).to_euler()
        out[c] = g
        x += w - tight
    return out


if __name__ == "__main__":
    clear = OPT.get("PIC") in ("clear", "plain")
    start(sky=("#6FD0FF", "#0A5FD8"), strength=1.4)
    bow = lambda x: .34 * math.sin((x + 1.2) * .62)
    a = word("CHOMP", hide(*(("#FF7A12", "#FF9A2E") if OPT.get("SKIN") == "tiger" else ("#2E8CF0", "#1463D2"))), -.1, 3.42, bow, 1.12)
    b = word("CHASE", suit(), .25, 1.05, bow, 1.0, .10)
    plain = OPT.get("PIC") == "plain"  # the letters alone, for the title screen
    if not plain:
        # the real shark, chin on the top of the word, very pleased with itself
        s = shark(OPT.get("KIND", "tiger"), float(OPT.get("OPEN", 0)), 0, (0, float(OPT.get("IN", .7))), float(OPT.get("LICK", 0)), 44, 38, float(OPT.get("FINS", -24)), look=float(OPT.get("EYE", -45)))
        s.stretch("fin", (1, float(OPT.get("FIN", .72)), 1))
        s.place((float(OPT.get("SX", 0)), 1.5, float(OPT.get("SZ", 5.25))), (float(OPT.get("PITCH", -14)), 0, 180), float(OPT.get("SK", 2.8)))
        def wave(X, Y):
            return .12 * np.sin(X * .9 + Y * .5) + .08 * np.sin(X * 2.1 - Y) + .34 * np.sin((X + 1.2) * .62) * np.exp(-(Y / 2.5) ** 2) + 2.6 * np.exp(-((Y - 12) / 4.0) ** 2) - .05
        water = sea(wave, y=(-30, 40), foam=lambda X, Y, Z: 1.05 * np.exp(-((np.abs(Y) - .25) / .55) ** 2) * (np.abs(X) < 5.0))
        water.visible_camera = not clear  # see-through, but still lighting the letters from below
        R = random.Random(2)
        # the splash it all bursts out of: one flat white cloud behind both words
        pts = []
        for y0, half in ((3.42, 5.15), (1.05, 4.75), (2.2, 4.9)):
            for i in range(60):
                x = -half + 2 * half * i / 59
                e = 1.32 if y0 != 2.2 else .4
                for s in (-1, 1):
                    pts.append((x + (R.random() - .5) * .3, 1.0 + R.random() * .2, y0 + bow(x) + s * e * (.72 + .36 * R.random()), .30 + .26 * R.random()))
                pts.append((x, 1.05, y0 + bow(x), .62))
        for i in range(30):  # arms of the splash, each ending in a bead
            a = math.radians(-14 + 208 * (i + R.random() * .6) / 29)
            x0, z0 = math.cos(a) * 5.05, 2.5 + math.sin(a) * 2.35
            if abs(x0) < 2.4:
                continue
            z0 += bow(x0)
            long, w, bend = .55 + .65 * R.random(), .16 + .08 * R.random(), (R.random() - .3) * .35
            for k in range(22):
                f = k / 21
                pts.append((x0 + math.cos(a) * long * f, 1.05, z0 + (math.sin(a) * .8 + .25) * long * f + bend * f * f, w * (.40 + .60 * (1 - f) ** 1.6 + .30 * math.exp(-((f - 1) / .13) ** 2))))
            pts.append((x0 + math.cos(a) * long * 1.32, 1.05, z0 + (math.sin(a) * .8 + .25) * long * 1.32 + bend * 1.5, w * .55))
        o = bubbles(pts, "splash", .05)
        pts = []
        for i in range(210):
            x = (R.random() - .5) * 10.4
            q = .07 + .15 * R.random() ** 2
            pts.append((x, -.5 - R.random() * .75, .02 + bow(x) * .8 + q * .2, q))
        for i in range(13):
            x = -5.0 + 10.0 * (i + R.random() * .7) / 13
            h, lean, w = .22 + .26 * R.random() + .3 * (abs(x) > 4.2), (R.random() - .5) * .5 + x * .10, .085 + .05 * R.random()
            for q in range(24):
                f = q / 23
                pts.append((x + lean * f, -.62 - .30 * f, bow(x) * .8 + h * (1.75 * f - .8 * f * f), w * (.42 + .58 * (1 - f) ** 1.6 + .30 * math.exp(-((f - 1) / .13) ** 2))))
            pts.append((x + lean * 1.2, -.95, bow(x) * .8 + h * 1.12, w * .6))
        bubbles(pts, "foot", voxel=.026)
        drops = [((R.random() - .5) * 14, .4 + R.random(), 1.5 + R.random() * 5.4, .03 + .08 * R.random() ** 2) for _ in range(90)]
        spray([d for d in drops if abs(d[0]) > 5.9 or (d[2] > 5.4 and abs(d[0]) > 2.6)])  # never over the letters or the face
    sun((50, -16, -34), 4.0, 3)
    softbox((-6, -9, 8), (0, 0, 2), 6, 900)
    softbox((0, 6, 9), (0, 0, 3), 9, 180, "#CFF6FF")
    if OPT.get("PIC") == "tall":  # the loading screen: cropped to 0.46 wide on phones and 0.75 on iPads, so the logo keeps to the middle
        camera((0, -26, 4.6), (0, 0, 3.0), float(OPT.get("LENS", 50)))
        shoot("r3_splash", .6, 1.0)
    else:
        camera((0, -17, 3.6), (0, 0, 2.3 if plain else 3.82), float(OPT.get("LENS", 45)))
        shoot("r3_logo", 1.0, .8, clear)
