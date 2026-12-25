#!/usr/bin/env python3
"""Chomp Chase: the logo with the shark, and the logo in use (title screen, key art). Needs marks.py, icons.py's poses and
clean shots of the game (NOHUD=1 tools/shots/title.sh home; see README.md) -> art/source/brand/comps/"""
import os, sys
from PIL import Image, ImageFilter
from icons import pose, OUT, ROOT, glow, rays, put
os.makedirs(OUT + "comps", exist_ok=True)
T = ROOT + "/tools/out/"
mark = lambda n: Image.open(OUT + "png/%s.png" % n).convert("RGBA")


def fit(im, w):
    return im.resize((int(w), int(w * im.height / im.width)), Image.LANCZOS)


def logo():
    """Big Bite, and who did it."""
    im = Image.new("RGBA", (2700, 1100), (0, 0, 0, 0))
    m = fit(mark("1_big_bite"), 1900)
    s = pose("bite_left")
    s = fit(s.crop(s.getbbox()), 1010)
    im.alpha_composite(m, (20, 60))
    im.alpha_composite(s, (1660, 330))
    im = im.crop(im.getbbox())
    im.save(OUT + "png/logo_full.png")
    return im


def title(beach, name, m, w, y, cx=.5):
    clean, hud = (Image.open(T + "title/%s_%s.png" % (beach, k)).convert("RGBA") for k in ("clean", "hud"))
    W, H = clean.size
    im = hud.copy()
    top = clean.crop((0, 0, W, int(H * .37)))
    for box in ((int(W * .16), 0, int(W * .80), int(H * .08)), (0, int(H * .08), W, int(H * .37))):
        im.paste(top.crop(box), box[:2])
    m = fit(m, W * w)
    im.alpha_composite(m, (int(W * cx - m.width / 2), int(H * y)))
    im.convert("RGB").save(OUT + "comps/title_%s.png" % name)


def key_art(L):
    bg = Image.open(T + "fin/shot_10.png").convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT).crop((90, 0, 1400, 749)).resize((1920, 1098), Image.LANCZOS)
    W, H = bg.size
    m = fit(mark("1_big_bite"), W * .385)
    im = bg.copy()
    im.alpha_composite(m, (int(W * .035), int(H * .17)))
    im.convert("RGB").save(OUT + "comps/key_art.png")


def banner():
    """Wide header: the real chase, from above."""
    n = 1920
    im = Image.new("RGBA", (n, 1080), "#42C4F5")
    import icons
    w = icons.water(n, 9).crop((0, 300, n, 1380))
    im.paste(w, (0, 0))
    put(im, pose("chase_tiger"), .55, .765, .50, (.02, .03, .010, .28))
    m = fit(mark("3_shared_c"), 1010)
    im.alpha_composite(m, (80, 540 - m.height // 2))
    im.convert("RGB").save(OUT + "comps/banner.png")


if __name__ == "__main__":
    L = logo()
    title("home", "big_bite", mark("1_big_bite"), .80, .075)
    title("home", "jaws", mark("2_jaws"), .72, .068)
    title("home", "shared_c", mark("3_shared_c"), .88, .10)
    key_art(L)
    banner()
