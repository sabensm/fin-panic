"""Key art, straight down on the pool: the logo, and somebody drifting to the wrong place.  SHAPE=wide|tall"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio import *
from icons3d import *
import logo3d

if __name__ == "__main__":
    tall = OPT.get("SHAPE") == "tall"
    start(sky=("#8EDCF7", "#EAFBFF"), strength=.75)
    pool(120, col=("#22C9F2", "#0A82E4"), scale=.62 if tall else .55, net=.5, seed=4.0)
    group(made(logo3d.logo), (0, 4.9, 0) if tall else (-3.75, .75, 0), (0, 0, 0 if tall else 4), .90 if tall else 1.13)
    group(made(maw), (0, -4.0, 0) if tall else (5.7, -.35, 0), (0, 0, 0 if tall else 14), 1.72 if tall else 1.95)
    if not OPT.get("PLAIN"):  # pieces it spat out, and a duck that has seen things
        g = made(ring, .55, .22, striped("#FF4FA0", WHITE, 4, .3, "pk"), (.72, 0, .42, 100, 260, 3), "#8A1450")
        group(g, (-3.0, 1.0, .16) if tall else (1.5, -4.3, .16), (0, 0, 60))
        yel = Mat("duck", "#FFCB00", rough=.2, coat=1.0, sss=.15, scale=.1)
        org = Mat("bill", "#FF6A13", rough=.25, coat=1.0)
        blk = Mat("dot", "#07142E", rough=.05)
        def duck():
            ball("b", .42, yel, (0, 0, .15), (1, 1.25, .75))
            ball("t", .16, yel, (0, .52, .28), (.9, 1.2, .7))
            ball("h", .29, yel, (0, -.34, .55))
            ball("k", .13, org, (0, -.62, .55), (1.1, 1.0, .45))
            for s in (-1, 1):
                ball("w", .20, yel, (s * .36, .08, .25), (.5, 1.2, .7))
                ball("e", .085, Mat("w", "#FFFFFF", rough=.1), (s * .15, -.50, .74))
                ball("p", .045, blk, (s * .15, -.55, .80))
        group(made(duck), (3.0, .9, .1) if tall else (-8.0, -3.9, .1), (0, 0, 205 if tall else 145), 1.45)
    sun((32, -30, 0), 3.7, 4)
    softbox((-7, 8, 12), (0, 0, 0), 8, 1700)
    if tall:
        camera((0, -3.4, 30), (0, -.1, 0), 58)
        shoot("key_tall", .4615, 1.0)
    else:
        camera((0, -3.4, 26), (.15, -.1, 0), 48)
        shoot("key_wide", 1.0, .5625)
