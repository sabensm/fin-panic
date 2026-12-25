#!/usr/bin/env python3
"""The flat marks, from the same drawing as the inflated logo:  python3 tools/brand/r2/flat.py -> art/source/brand/round2/flat/"""
import math, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from letters import GLYPHS, H, r, RING
ROOT = os.path.abspath(HERE + "/../../..")
OUT = ROOT + "/art/source/brand/round2/flat/"
S = 200
RED, YEL, WHITE, NAVY = "#F5291F", "#FFC400", "#FFFFFF", "#0E2A5C"
_n = [0]


def bite(cx, cy, R, a0=100.5, a1=259.5, n=10, depth=.12):
    p = []
    for k in range(n):
        for i in range(14):
            f = i / 14
            a = math.radians(a0 + (a1 - a0) * (k + f) / n)
            q = R * (1 - depth) + R * depth * math.sin(math.pi * f) ** .62
            p.append((cx + math.cos(a) * q, cy + math.sin(a) * q))
    return p


def ring(cx, cy, col, stripe=None, bitten=False, turn=0, R=RING, t=2 * r * 1.06):
    """cx, cy in drawing units, y up; returns SVG with y down."""
    f = lambda x, y: "%.1f %.1f" % (x * S, -y * S)
    o = '<path fill-rule="evenodd" fill="%s" d="%s"/>' % (col, " ".join("M" + " L".join(f(cx + q * math.cos(i * math.tau / 180), cy + q * math.sin(i * math.tau / 180)) for i in range(180)) + " Z" for q in (R, R - t)))
    if stripe:
        for k in range(4):
            a, b = [math.radians(turn + k * 90 + d) for d in (0, 45)]
            A, B = R + .004, R - t - .004
            o += '<path d="M%s A%.1f %.1f 0 0 0 %s L%s A%.1f %.1f 0 0 1 %s Z" fill="%s"/>' % (f(cx + A * math.cos(a), cy + A * math.sin(a)), A * S, A * S, f(cx + A * math.cos(b), cy + A * math.sin(b)), f(cx + B * math.cos(b), cy + B * math.sin(b)), B * S, B * S, f(cx + B * math.cos(a), cy + B * math.sin(a)), stripe)
    if bitten:
        _n[0] += 1
        p = bite(cx + 1.36 * R, cy, 1.16 * R) + [(cx + 4, cy - 3), (cx + 4, cy + 3)]
        o = '<mask id="m%d" maskUnits="userSpaceOnUse" x="-4000" y="-4000" width="12000" height="12000"><rect x="-4000" y="-4000" width="12000" height="12000" fill="#fff"/><path d="M%s Z" fill="#000"/></mask><g mask="url(#m%d)">%s</g>' % (_n[0], " L".join(f(*q) for q in p), _n[0], o)
    return o


def word(text, y, col, stripe, x=0.0, gap=.07, k=.94):
    o = ""
    for ch in text:
        if ch in "CO":
            o += ring(x + RING, y + H / 2, col, stripe, ch == "C", -22.5 if ch == "C" else 30)
            x += 2 * RING * (.90 if ch == "C" else 1) + gap
        else:
            for s in GLYPHS[ch][0]:
                o += '<path d="M%s" fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round"/>' % (" L".join("%.1f %.1f" % ((x + a) * S, -(y + b) * S) for a, b in s), col, 2 * r * k * S)
            x += GLYPHS[ch][1] + gap
    return o, x - gap


def svg(w, h, body, ox=0, oy=0):
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d"><g transform="translate(%.1f %.1f)">%s</g></svg>' % (w, h, w, h, ox, oy, body)


def stacked(c1, c2, s1, s2):
    a, wa = word("CHOMP", 0, c1, s1)
    b, wb = word("CHASE", -H - .12, c2, s2, (wa - word("CHASE", 0, c2, s2)[1]) / 2 + .1)
    return svg(wa * S + 40, (2 * H + .12) * S + 60, a + b, 20, H * S + 26)


def line(c1, c2, s1, s2):
    a, wa = word("CHOMP", 0, c1, s1)
    b, wb = word("CHASE", 0, c2, s2, wa + .55)
    return svg(wb * S + 40, H * S + 60, a + b, 20, H * S + 30)


def mark(c, s):
    return svg(480, 480, ring(0, 0, c, s, True, -22.5), 248, 240)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    jobs = []
    for n, f in {"stacked": stacked, "line": line}.items():
        for v, a in {"colour": (RED, YEL, WHITE, WHITE), "navy": (NAVY, NAVY, None, None), "white": (WHITE, WHITE, None, None)}.items():
            jobs.append((n + "_" + v, f(*a), 2400))
    for v, a in {"colour": (RED, WHITE), "navy": (NAVY, None), "white": (WHITE, None)}.items():
        jobs.append(("mark_" + v, mark(*a), 960))
    args = []
    for n, s, w in jobs:
        open(OUT + n + ".svg", "w").write(s)
        args += [OUT + n + ".svg", OUT + n + ".png", str(w)]
    subprocess.run(["godot", "--headless", "--path", ROOT, "--script", "res://tools/brand/glyphs.gd", "--"] + args, check=True, capture_output=True)
