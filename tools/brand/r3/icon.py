"""Right Behind You, the icon: the swimmer thrashing at us, the shark coming up behind.  WHO=him|her"""
import os, sys, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cast import *
import numpy as np

start(sky=("#6FD0FF", "#0A5FD8"), strength=1.5)
R = random.Random(4)
her = OPT.get("WHO") == "her"
s = shark(OPT.get("KIND", "tiger"), float(OPT.get("OPEN", 1)), float(OPT.get("SCOWL", .3)), (0, float(OPT.get("IN", .7))), float(OPT.get("LICK", .6)), float(OPT.get("TILT", 24)), float(OPT.get("JAW", 62)), look=float(OPT.get("EYE", 0)))
s.stretch("fin", (1, float(OPT.get("FIN", .72)), 1))
s.place((0, float(OPT.get("SY", 2.6)), float(OPT.get("SZ", 1.0))), (float(OPT.get("PITCH", 0)), float(OPT.get("ROLL", 0)), 180 + float(OPT.get("YAW", 0))), 2.15)
h = swimmer(her, float(OPT.get("YELL", 1.5)), (float(OPT.get("GX", 0)), float(OPT.get("GY", 0))), True, False, OPT.get("GOG", "1") == "1")
for side, q, up in (("L", 1, float(OPT.get("ARM", 118))), ("R", -1, float(OPT.get("ARM", 118)) - 18)):
    h.turn("arm" + side, (0, 0, q * up))
    h.turn("fore" + side, (0, 0, q * (18 if side == "L" else 48)))
    h.rig.pose.bones["arm" + side].scale = (1.35,) * 3
h.turn("head", (4, float(OPT.get("HEAD", 0)), 5))
h.place((float(OPT.get("HX", 0)), -2.35, float(OPT.get("HZ", -.98))), (-6, 0, 0), 1.0)


def wave(X, Y):
    z = .16 * np.sin(X * .9 + Y * .5) + .10 * np.sin(X * 1.7 - Y * 1.1 + 1)
    z += 3.0 * np.exp(-((Y - 11) / 4.2) ** 2) * (1 + .12 * np.sin(X * .5))    # the swell it came out of
    z += float(OPT.get("BUMP", .15)) * np.exp(-(X / 2.4) ** 2 - ((Y - 1.4) / 1.6) ** 2)                 # pushed up under its chin
    return z - .12


def white(X, Y, Z):
    d = np.hypot(X / 1.9, (Y - 1.2) / 1.6)
    e = np.hypot(X, Y + 2.35)
    return np.maximum(1.1 * np.exp(-((d - 1.0) / .28) ** 2), .95 * np.exp(-((e - .55) / .28) ** 2)) + .7 * (Z > 2.75)


sea(wave, foam=white)
sz = float(OPT.get("FOAM", .10))
pts = crown(R, (0, 1.1, sz), 1.75, 1.35, 15, .62, .62, .15, -200, 20)
bubbles(pts, voxel=.026)
pts = crown(R, (0, -2.35, -.06), .60, .40, 11, .20, .20, .052, 0, 360)
bubbles(pts, "froth", voxel=.013)
spray([((-1) ** i * (1.5 + R.random() * 1.5), -.5 + R.random() * 2, .9 + R.random() * 2.6, .025 + .06 * R.random() ** 2) for i in range(22)])
sun((52, -14, -38), 4.2, 3)
softbox((-5, -8, 6), (0, 0, 1), 5, 520)
softbox((6, -5, 1), (0, 0, 1), 4, 200, "#9FE8FF")
softbox((0, 9, 9), (0, 2, 2), 8, float(OPT.get("BACK", 380)), "#CFF6FF")
camera((float(OPT.get("CX", 0)), -10.2, float(OPT.get("CZ", 2.2))), (0, 0, float(OPT.get("LOOK", 1.35))), float(OPT.get("LENS", 78)))
shoot("r3_icon")
