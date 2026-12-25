#!/usr/bin/env python3
"""Chomp Chase: every wordmark concept as an SVG made of real outlines (no font needed to open them).
  python3 tools/brand/marks.py            -> art/source/brand/svg/*.svg, then PNGs beside them through Godot
Letters: Fredoka Bold (OFL), from glyphs.json (glyphs.gd writes it). Colours: bible CV- and UI- rows."""
import json, math, os, subprocess
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "art/source/brand")
G = json.load(open(os.path.join(HERE, "glyphs.json")))
INK, NAVY, WHITE, CREAM, FOAM = "#13324A", "#1F3F66", "#FFFFFF", "#FFF6E6", "#CFF1FB"
GOLD, GOLDLIT, GOLDLOW, CORAL, RED = "#FFC52E", "#FFDF7A", "#F29A1F", "#FF6B4A", "#F2412E"
MOUTH, GUM, SHARK, SHARKLOW, WATER = "#5C1028", "#F0718A", "#5E86B8", "#40659A", "#42C4F5"
_n = 0


def uid():
    global _n
    _n += 1
    return "i%d" % _n


def L(ch, x, y, s=1.0, r=0.0, skew=0.0, sx=1.0):
    """A letter: x, y = the middle of its foot; s = size (1 = caps 700 tall)."""
    return dict(d=G[ch]["d"], t="translate(%.1f %.1f) rotate(%.2f) skewX(%.1f) scale(%.4f %.4f) translate(%.1f 0)" % (x, y, r, skew, s * sx, s, -G[ch]["w"] / 2), s=s * (sx + 1) / 2)


def row(word, x0, y, s, gap=-20, bounce=(), rot=(), skew=0.0, size=()):
    out, x = [], x0
    for i, ch in enumerate(word):
        k = s * (size[i] if size else 1)
        w = G[ch]["w"] * k
        out.append(L(ch, x + w / 2, y + (bounce[i] if bounce else 0), k, rot[i] if rot else 0, skew))
        x += w + gap * k
    return out, x - gap * s


def fat(ls, w, col, dx=0, dy=0):
    """The letters grown by w all round, in one colour."""
    return '<g transform="translate(%.1f %.1f)">' % (dx, dy) + "".join('<path d="%s" transform="%s" fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round" stroke-linecap="round"/>' % (l["d"], l["t"], col, col, 2 * w / l["s"]) for l in ls) + "</g>"


def face(ls, top, low, lit=None, lip=34):
    """Soft and squeezable: a darker lip along the bottom of each letter and a short glint at the top left."""
    o = ""
    for l in ls:
        i = uid()
        o += '<g transform="%s"><clipPath id="%s"><path d="%s"/></clipPath><path d="%s" fill="%s"/><g clip-path="url(#%s)"><path d="%s" transform="translate(0 %d)" fill="%s"/></g></g>' % (l["t"], i, l["d"], l["d"], low, i, l["d"], -lip, top)
    return o


def masked(body, holes, W, H):
    i = uid()
    return '<mask id="%s" maskUnits="userSpaceOnUse" x="0" y="0" width="%d" height="%d"><rect width="%d" height="%d" fill="#fff"/>%s</mask><g mask="url(#%s)">%s</g>' % (i, W, H, W, H, holes, i, body)


def dots(cs, grow=0, col="#000"):
    return "".join('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % (x, y, r + grow, col) for x, y, r in cs)


def tooth(x, y, w, h, r=0.0, col=WHITE, up=False):
    """A fat round-tipped tooth, root at x, y, pointing down (or up)."""
    k = -1 if up else 1
    d = "M%.1f 0 C%.1f %.1f %.1f %.1f %.1f %.1f Q0 %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f 0 Z" % (-w / 2, -w * .5, h * .45 * k, -w * .26, h * .8 * k, -w * .12, h * .93 * k, h * 1.07 * k, w * .12, h * .93 * k, w * .26, h * .8 * k, w * .5, h * .45 * k, w / 2)
    return '<path d="%s" transform="translate(%.1f %.1f) rotate(%.1f)" fill="%s"/>' % (d, x, y, r, col)


def eye(x, y, r, look=(0, 0), ink=INK, lid=None):
    o = '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="#fff"/><circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/><circle cx="%.1f" cy="%.1f" r="%.1f" fill="#fff"/>' % (x, y, r, x + look[0] * r, y + look[1] * r, r * .52, ink, x + look[0] * r - r * .18, y + look[1] * r - r * .2, r * .16)
    return o


def svg(W, H, body):
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d">%s</svg>' % (W, H, W, H, body)


# ---- 1. Big Bite: two fat lines with a mouthful missing ----------------------------------------------------------
def big_bite(mono=None):
    W, H = 3200, 1500
    a, _ = row("CHOMP", 130, 630, .80, -12, (6, -8, 4, -10, 6), (-5, -2, 1, -2, 4))
    b, _ = row("CHASE", 170, 1235, .84, -2, (8, 0, -4, 2, 6), (-4, 2, -2, 3, -3), skew=0)
    # the bite: a mouth-sized scoop with tooth scallops round its edge
    cx, cy, R = 2960, 800, 360
    cs = [(cx, cy, R)]
    for k in range(8):
        t = math.radians(96 + k * 24)
        cs.append((cx + math.cos(t) * (R - 34), cy + math.sin(t) * (R - 34), 92))
    if mono:
        return svg(W, H, masked(fat(a + b, 0, mono), dots(cs), W, H))
    o = masked(fat(a + b, 46, INK, 0, 34) + fat(a + b, 46, INK), dots(cs, -30), W, H)
    o += masked(face(a, WHITE, "#A9DDF0") + face(b, GOLD, GOLDLOW), dots(cs), W, H)
    return svg(W, H, o)


# ---- 2. Jaws: the two words are the two halves of a mouth ----------------------------------------------------------
def jaws(mono=None):
    W, H = 3000, 2100
    mid, half = 1500, 1290
    up = lambda x: 1010 - 300 * (1 - ((x - mid) / half) ** 2)
    dn = lambda x: 1040 + 300 * (1 - ((x - mid) / half) ** 2)
    def on(word, f, s, foot):
        ws = [G[c]["w"] * s - 26 for c in word]
        x, ls = mid - sum(ws) / 2, []
        for c, w in zip(word, ws):
            m = x + w / 2
            a = math.degrees(math.atan((f(m + 5) - f(m - 5)) / 10))
            h = 0 if foot else 700 * s
            ls.append(L(c, m - math.sin(math.radians(a)) * h, f(m) + math.cos(math.radians(a)) * h, s, a))
            x += w
        return ls
    a, b = on("CHOMP", up, .74, True), on("CHASE", dn, .74, False)
    xs = [mid - half + 2 * half * i / 40 for i in range(41)]
    lips = "M" + " L".join("%.1f %.1f" % (x, up(x) - 14) for x in xs) + " L" + " L".join("%.1f %.1f" % (x, dn(x) + 14) for x in reversed(xs)) + " Z"
    teeth = ""
    n = 13
    for i in range(n):
        x = mid - half * .90 + 2 * half * .90 * (i + .5) / n
        k = 1 - .62 * (abs(i - (n - 1) / 2) / (n / 2)) ** 1.5
        ang = math.degrees(math.atan((up(x + 5) - up(x - 5)) / 10))
        teeth += tooth(x, up(x) - 6, 178, 215 * k, ang, mono and "#000" or WHITE)
        if i < n - 1:
            x2 = x + half * .90 / n
            teeth += tooth(x2, dn(x2) + 6, 165, 180 * k, -ang * .9, mono and "#000" or WHITE, up=True)
    if mono:
        i = '<path d="%s" fill="%s"/>' % (lips, mono)
        return svg(W, H, fat(a + b, 0, mono) + masked(i, teeth, W, H))
    line = '<path d="%s" fill="%%s" stroke="%%s" stroke-width="%%d" stroke-linejoin="round"/>' % lips
    o = '<g transform="translate(0 34)">' + fat(a + b, 44, INK) + line % (INK, INK, 88) + "</g>" + fat(a + b, 44, INK) + line % (INK, INK, 88)
    o += line % (MOUTH, MOUTH, 6)
    o += '<path d="M1010 1270 Q1500 1410 1990 1270 Q1790 1020 1500 1100 Q1210 1020 1010 1270 Z" fill="%s"/>' % GUM + teeth
    o += face(a, WHITE, "#A9DDF0") + face(b, CORAL, "#D9432B")
    return svg(W, H, o)


# ---- 3. One Big C: both words share the C, and it is hungry ----------------------------------------------------------
def big_c(x, y, s, mono=None, col=SHARK, low=SHARKLOW, outline=0, mouth=True):
    """The C drawn as a shark's head seen from the side: x, y = its middle, s = its radius."""
    a = math.radians(38)
    ro, ri = s, s * .47
    pt = lambda r, t: "%.1f %.1f" % (x + math.cos(t) * r, y + math.sin(t) * r)
    d = "M%s A%.1f %.1f 0 1 0 %s Q%s %s A%.1f %.1f 0 1 1 %s Q%s %s Z" % (pt(ro, -a), ro, ro, pt(ro, a), pt((ro + ri) / 2 * 1.02, a * .72), pt(ri, a * 1.05), ri, ri, pt(ri, -a * 1.05), pt((ro + ri) / 2 * 1.02, -a * .72), pt(ro, -a))
    fin = "M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f Z" % (x - s * .86, y - s * .42, x - s * .98, y - s * .95, x - s * 1.02, y - s * 1.15, x - s * 1.12, y - s * 1.36, x - s * .72, y - s * 1.36, x - s * .3, y - s * 1.2, x - s * .12, y - s * .9)
    teeth = ""
    for i in range(5):  # along the inside of the C, from the lips in
        t = -math.radians(52 + i * 25)
        for k in (1, -1):
            tt = t * k
            teeth += tooth(x + math.cos(tt) * ri * 1.12, y + math.sin(tt) * ri * 1.12, s * .235, s * (.30 - i * .024), math.degrees(tt) + 90, mono or WHITE)
    e = (x + s * .16, y - s * .70, s * .185)
    if mono:
        return '<path d="%s" fill="%s"/><path d="%s" fill="%s"/>' % (fin, mono, d, mono), teeth, e
    o = ""
    if outline:
        both = "".join('<path d="%s" fill="%s" stroke="%s" stroke-width="%d" stroke-linejoin="round"/>' % (q, INK, INK, outline * 2) for q in (fin, d))
        o += '<g transform="translate(0 %d)">%s</g>%s' % (outline * .75, both, both)
        o += '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % (x, y, ri * 1.1, MOUTH if mouth else INK)
    i = uid()
    o += teeth
    teeth = ""
    o += '<path d="%s" fill="%s"/><clipPath id="%s"><path d="%s"/></clipPath><path d="%s" fill="%s"/>' % (fin, low, i, d, d, col)
    o += '<g clip-path="url(#%s)"><ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="#EAF3FA"/></g>' % (i, x + s * .2, y + s * 1.05, s * 1.05, s * .62)
    return o + teeth + eye(e[0], e[1], e[2], (.28, .12)), "", e


def shared_c(mono=None):
    W, H = 3000, 1300
    a, _ = row("HOMP", 950, 595, .56, -30)
    b, e1 = row("HASE", 950, 1055, .56, -14)
    k = (_ - 950) / (e1 - 950)
    b, _2 = row("HASE", 950, 1055, .56, -14 + (_ - e1) / 3 / .56)
    if mono:
        c, teeth, e = big_c(560, 660, 400, mono)
        body = masked(c + teeth, '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="#000"/>' % e, W, H)
        return svg(W, H, body + '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % (e[0] + 18, e[1] + 6, e[2] * .5, mono) + fat(a + b, 0, mono))
    o = fat(a + b, 34, INK, 0, 26) + fat(a + b, 34, INK) + big_c(560, 660, 400, outline=34)[0]
    return svg(W, H, o + face(a, WHITE, "#A9DDF0") + face(b, GOLD, GOLDLOW))


# ---- 4. Fin Line: flat, two colours, half under water, the A is a fin --------------------------------------------------
def fin_line(mono=None):
    W, H = 3000, 1500
    a, _ = row("CHOMP", 190, 560, .715, -4)
    y, s = 1190, .60
    x = 190
    ls = []
    pos = 0
    for ch in "CHASE":
        w = G[ch]["w"] * s
        if ch == "A":
            w *= 1.32
            pos = x + w / 2
        else:
            ls.append(L(ch, x + w / 2, y, s))
        x += w + 4
    k = (_ - 190) / (x - 194)
    X = lambda q: 190 + (q - 190) * k
    s2 = s * k
    ls = []
    x = 190
    for ch in "CHASE":
        w = G[ch]["w"] * s2 * (1.32 if ch == "A" else 1)
        if ch == "A":
            f = (x + 6, w - 12)
        else:
            ls.append(L(ch, x + w / 2, y, s2))
        x += w + 4 * k
    h = 700 * s2 * 1.06
    fx, fw = f
    fin = "M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f Z" % (
        fx, y, fx + fw * .22, y - h * .42, fx + fw * .42, y - h * .82, fx + fw * .93, y - h,
        fx + fw * .985, y - h * 1.01, fx + fw * 1.0, y - h * .975, fx + fw * .975, y - h * .935,
        fx + fw * .80, y - h * .60, fx + fw * .82, y - h * .25, fx + fw, y)
    # the waterline: letters stand in it
    n, amp = 12, 26
    pts = "M60 %d " % (y - 40)
    step = (_ - 60) / n
    for i in range(n):
        x0 = 60 + i * step
        pts += "Q%.1f %.1f %.1f %.1f " % (x0 + step / 2, y - 40 + (amp * 2.4), x0 + step, y - 40)
    sea = pts + "L3000 %d L3000 1500 L60 1500 Z" % (y - 40)
    wave = '<path d="%s" fill="none" stroke="%s" stroke-width="30" stroke-linecap="round" stroke-linejoin="round" transform="translate(0 52)"/>'
    c1, c2, c3 = (mono,) * 3 if mono else (NAVY, NAVY, "#2EB3F0")
    body = fat(a, 6, c1) + masked(fat(ls, 6, c2) + '<path d="%s" fill="%s"/>' % (fin, mono or CORAL), '<path d="%s" fill="#000"/>' % sea, W, H)
    return svg(W, H, body + wave % (pts, c3))


# ---- 5. The O bites: one line, quiet, for small places -------------------------------------------------------------
def o_mouth(cx, cy, r, mono=None):
    i = uid()
    t = ""
    for k in range(-2, 3):
        q = math.sqrt(max(0, 1 - (k * .34) ** 2)) * r * .74
        t += tooth(cx + k * r * .33, cy - q - 6, r * .36, r * .52, 0, WHITE)
        if abs(k) < 2:
            t += tooth(cx + (k + .0) * r * .33, cy + q + 6, r * .34, r * .42, 0, WHITE, up=True)
    clip = '<clipPath id="%s"><circle cx="%.1f" cy="%.1f" r="%.1f"/></clipPath>' % (i, cx, cy, r * .74)
    if mono:
        W, H = 4000, 1200
        ring = '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % (cx, cy, r, mono)
        return masked(ring, clip + '<g clip-path="url(#%s)">%s</g>' % (i, t.replace(WHITE, "#000")), W, H)
    return '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % (cx, cy, r, SHARK) + clip + '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % (cx, cy, r * .74, MOUTH) + '<g clip-path="url(#%s)"><ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s"/>%s</g>' % (i, cx, cy + r * .62, r * .42, r * .42, GUM, t)


def the_o(mono=None):
    W, H = 3600, 860
    x, y, s = 90, 740, .70
    ls, spot = [], None
    for ch in "CHOMP CHASE":
        if ch == " ":
            x += 130
            continue
        if ch == "O":
            r = 262
            spot = (x + r, y - 245, r)
            x += 2 * r + 4
            continue
        w = G[ch]["w"] * s
        ls.append(L(ch, x + w / 2, y, s))
        x += w - 6
    W = int(x + 90)
    col = mono or NAVY
    return svg(W, H, fat(ls, 5, col) + o_mouth(*spot, mono) + (dots([(spot[0] - 120, spot[1] - 262, 86), (spot[0] + 120, spot[1] - 262, 86)], 0, SHARK) + eye(spot[0] - 120, spot[1] - 266, 70, (.2, .22)) + eye(spot[0] + 120, spot[1] - 266, 70, (.2, .22)) if not mono else ""))


ALL = {"1_big_bite": big_bite, "2_jaws": jaws, "3_shared_c": shared_c, "4_fin_line": fin_line, "5_the_o": the_o}


def monogram():
    c = big_c(560, 590, 400, outline=0)[0]
    return svg(1024, 1024, c)


def draw(jobs):
    subprocess.run(["godot", "--headless", "--path", ROOT, "--script", "res://tools/brand/glyphs.gd", "--"] + jobs, check=True, capture_output=True)


def main():
    os.makedirs(OUT + "/svg", exist_ok=True)
    os.makedirs(OUT + "/png", exist_ok=True)
    jobs = []
    def save(p, s):
        open(p, "w").write(s)
    for name, f in ALL.items():
        for tag, m in (("", None), ("_navy", NAVY), ("_white", WHITE)):
            p = OUT + "/svg/%s%s.svg" % (name, tag)
            open(p, "w").write(f(m) if m else f())
            jobs += [p, OUT + "/png/%s%s.png" % (name, tag), "2000"]
    p = OUT + "/svg/monogram.svg"
    open(p, "w").write(monogram())
    jobs += [p, OUT + "/png/monogram.png", "1024"]
    draw(jobs)
    from PIL import Image
    for i in range(0, len(jobs), 3):  # trim each to its ink, with a small margin
        src, png = jobs[i], jobs[i + 1]
        if "monogram" in src:
            continue
        s = open(src).read()
        w = float(s.split('viewBox="0 0 ')[1].split()[0])
        im = Image.open(png)
        k = w / im.width
        x0, y0, x1, y1 = (v * k for v in im.getchannel("A").getbbox())
        body = s[s.index(">") + 1:-6]
        open(src, "w").write(svg(x1 - x0 + 40, y1 - y0 + 40, '<g transform="translate(%.1f %.1f)">%s</g>' % (20 - x0, 20 - y0, body)))
    draw(jobs)


if __name__ == "__main__":
    main()
