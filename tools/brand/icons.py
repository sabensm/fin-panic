#!/usr/bin/env python3
"""Chomp Chase app icon concepts, 1024 px, square and opaque as App Store Connect wants them (iOS rounds the corners).
  SIZE=2048 godot --path . res://tools/brand/poses.tscn --resolution 320x240     the characters
  python3 tools/brand/marks.py && python3 tools/brand/icons.py                   -> art/source/brand/icons/"""
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
POSE, OUT = ROOT + "/tools/out/brand/", ROOT + "/art/source/brand/"
N = 1024
rgb = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


def pose(name):
    """A render with the see-through parts put right: Godot stores them multiplied by their alpha, in linear light."""
    a = np.asarray(Image.open(POSE + name + ".png").convert("RGBA")).astype(float) / 255
    al = np.maximum(a[..., 3:], 1e-3)
    lin = np.where(a[..., :3] <= .04045, a[..., :3] / 12.92, ((a[..., :3] + .055) / 1.055) ** 2.4)
    lin = np.where(a[..., 3:] < .995, np.minimum(lin / al, 1), lin)
    s = np.where(lin <= .0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - .055)
    return Image.fromarray((np.concatenate([s, a[..., 3:]], 2) * 255 + .5).astype("uint8"))


def glow(mid, edge, at=(.5, .42), n=N, reach=.78):
    y, x = np.mgrid[0:n, 0:n] / n
    k = np.clip(np.hypot(x - at[0], y - at[1]) / reach, 0, 1)[..., None]
    k = k * k * (3 - 2 * k)
    return Image.fromarray((rgb(mid) * (1 - k) + rgb(edge) * k).astype("uint8")).convert("RGBA")


def rays(im, col, at, count=14, turn=.1, alpha=90):
    n = im.width * 2
    lay = Image.new("RGBA", (n, n), rgb_a(col, 0))
    d = ImageDraw.Draw(lay)
    c = (at[0] * n, at[1] * n)
    for i in range(count):
        a, b = turn + i * math.tau / count, turn + (i + .5) * math.tau / count
        d.polygon([c, (c[0] + 2 * n * math.cos(a), c[1] + 2 * n * math.sin(a)), (c[0] + 2 * n * math.cos(b), c[1] + 2 * n * math.sin(b))], fill=rgb_a(col, alpha))
    im.alpha_composite(lay.resize(im.size, Image.LANCZOS))
    return im


def rgb_a(h, a):
    return tuple(int(v) for v in rgb(h)) + (a,)


def water(n=N, seed=4):
    """Lagoon from above: broad pale and deep patches (CV-1), a few fat curved glints (MT-6)."""
    im = Image.new("RGBA", (n, n), "#42C4F5")
    rng = np.random.default_rng(seed)
    for col, count, size in (("#2EB3F0", 6, .24), ("#7AE3F2", 6, .20)):
        lay = Image.new("L", (n, n), 0)
        d = ImageDraw.Draw(lay)
        for _ in range(count):
            x, y, r = rng.random() * n, rng.random() * n, size * n * (.6 + rng.random() * .6)
            d.ellipse([x - r, y - r * .6, x + r, y + r * .6], fill=190)
        lay = lay.filter(ImageFilter.GaussianBlur(n * .035))
        im.paste(Image.new("RGBA", (n, n), col), (0, 0), lay)
    return im


def put(im, fg, zoom, cx=.5, cy=.5, shadow=None, turn=0):
    """fg scaled to zoom x the icon, its middle at cx, cy; shadow = (dx, dy, blur, alpha), tinted blue (LT-5)."""
    n = im.width
    w = int(n * zoom)
    if turn:
        fg = fg.rotate(turn, Image.BICUBIC)
    f = fg.resize((w, int(w * fg.height / fg.width)), Image.LANCZOS)
    x, y = int(cx * n - f.width / 2), int(cy * im.height - f.height / 2)
    lay = Image.new("RGBA", im.size, (0, 0, 0, 0))
    if shadow:
        s = Image.new("RGBA", im.size, (0, 0, 0, 0))
        m = Image.new("L", im.size, 0)
        m.paste(f.getchannel("A"), (int(x + shadow[0] * n), int(y + shadow[1] * n)))
        m = m.filter(ImageFilter.GaussianBlur(shadow[2] * n)).point(lambda v: int(v * shadow[3]))
        s.paste(Image.new("RGBA", im.size, "#08296B"), (0, 0), m)
        im.alpha_composite(s)
    lay.paste(f, (x, y))
    im.alpha_composite(lay)
    return im


def tooth(d, x, y, w, h, up, col="#FFFFFF"):
    pts = []
    for i in range(41):
        t = i / 40
        u = abs(2 * t - 1)
        pts.append((x + (t - .5) * w, y + (-1 if up else 1) * h * (1 - u ** 1.7)))
    d.polygon(pts, fill=col)


def hatch(who="snack_megalodon"):
    a, only = pose(who), pose("hole_megalodon")  # nothing of them hangs out below the jaw
    a.putalpha(Image.fromarray(np.minimum(np.asarray(a.getchannel("A")), np.asarray(only.getchannel("A")))))
    return put(rays(glow("#7AE3F2", "#1E9BE0"), "#FFFFFF", (.5, .5), 14, .1, 46), a, 1.06, .5, .528)


def cap():
    return put(rays(glow("#FFE07A", "#FFB31F"), "#FFF0B0", (.45, .5), 14, .05, 110), pose("smug"), 1.55, .50, .47, (.012, .03, .02, .35))


def behind():
    return put(rays(glow("#8BE8F4", "#25A5EA"), "#FFFFFF", (.5, .4), 14, .1, 46), pose("behind_tiger"), 1.28, .5, .53)


def big_c():
    c = Image.open(OUT + "png/monogram.png").convert("RGBA")
    c = c.crop(c.getbbox())
    return put(glow("#FF8462", "#FB5A3A"), c, .72, .49, .49, (0, .028, .001, .32))


def above():
    return put(water(), pose("chase_tiger"), 1.16, .53, .50, (.03, .05, .018, .28))


def inside():
    s = 2
    n = N * s
    im = Image.new("RGBA", (n, n), "#5C1028")
    hole = Image.new("L", (n, n), 0)
    ImageDraw.Draw(hole).ellipse([n * .02, n * .10, n * .98, n * .93], fill=255)
    sky = glow("#CDF3FB", "#4CB7F1", (.5, .5), n)
    d = ImageDraw.Draw(sky)
    d.rectangle([0, n * .60, n, n], fill="#42C4F5")
    him = pose("scream")
    him = him.crop((0, 0, him.width, int(him.height * .70)))
    put(sky, him, 1.12, .53, .435)
    foam = ImageDraw.Draw(sky)
    foam.rectangle([0, n * .735, n, n], fill="#42C4F5")
    for col, dy, k in (("#FFFFFF", 0, 1), ("#42C4F5", .040, .86)):
        for i in range(9):
            x, r = n * (.5 + (i - 4) * .062 * k), n * (.050 - .006 * abs(i - 4)) * (1 + .12 * (i % 2))
            foam.ellipse([x - r, n * (.735 + dy) - r * .8, x + r, n * (.735 + dy) + r * .8], fill=col)
    im.paste(sky, (0, 0), hole)
    d = ImageDraw.Draw(im)
    for i in range(7):
        k = (i - 3) / 3
        y = n * (.515 - .415 * math.sqrt(1 - (k * .84) ** 2))
        tooth(d, n * (.5 + k * .403), y - n * .055, n * .160, n * (.255 - .02 * abs(k)), False)
    for i in range(6):
        k = (i - 2.5) / 2.5
        y = n * (.515 + .415 * math.sqrt(1 - (k * .76) ** 2))
        tooth(d, n * (.5 + k * .365), y + n * .055, n * .155, n * (.205 - .01 * abs(k)), True)
    out = Image.new("L", (n, n), 255)
    ImageDraw.Draw(out).ellipse([n * .02, n * .10, n * .98, n * .93], fill=0)
    im.paste(Image.new("RGBA", (n, n), "#5C1028"), (0, 0), out)
    gum = Image.new("L", (n, n), 0)
    g = ImageDraw.Draw(gum)
    g.ellipse([-n * .06, n * .02, n * 1.06, n * 1.01], fill=255)
    g.ellipse([n * .02, n * .10, n * .98, n * .93], fill=0)
    im.paste(Image.new("RGBA", (n, n), "#E0607F"), (0, 0), gum)
    return im.resize((N, N), Image.LANCZOS)


def alternate(kind, mid, edge):
    return put(rays(glow(mid, edge), "#FFFFFF", (.5, .45), 14, .1, 50), pose("front_" + kind), {"megalodon": 1.22, "hammerhead": 1.05, "bull": 1.50, "tiger": 1.55, "great_white": 1.62}[kind], .5, {"megalodon": .56, "great_white": .57, "hammerhead": .56}.get(kind, .56))


ICONS = {"a_down_the_hatch": hatch, "b_stolen_cap": cap, "c_right_behind_you": behind, "d_big_c": big_c, "e_from_above": above, "f_last_view": inside, "a2_down_the_hatch_her": lambda: hatch("snack_her")}
ALTS = {"great_white": ("#FFE07A", "#FFB31F"), "hammerhead": ("#FF9A7A", "#FB5A3A"), "tiger": ("#8BE8F4", "#25A5EA"), "bull": ("#FFF6E6", "#F3D58F"), "megalodon": ("#8BE8F4", "#2A9FD8")}

if __name__ == "__main__":
    os.makedirs(OUT + "icons", exist_ok=True)
    for k, f in ICONS.items():
        f().convert("RGB").save(OUT + "icons/%s.png" % k)
    for k, c in ALTS.items():
        alternate(k, *c).convert("RGB").save(OUT + "icons/alt_%s.png" % k)
