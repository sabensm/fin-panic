"""Jellyfish, ropes and buoys, and the crabs on the beach (bible CV-6 to CV-8, SH-, BU-2, BU-3). Run:
  blender -b --factory-startup -P art/source/scripts/build_hazards.py [-- hazard_jelly ...]
Writes art/export/<name>.glb; z = 0 is the waterline (the sand, for the crab). All of them are drawn in batches, so each
is one mesh, kept light."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
from mathutils import Matrix  # noqa: E402

import lib_sculpt as C  # noqa: E402
import lib_style as S  # noqa: E402
from export_glb import export_glb  # noqa: E402
from lib_sculpt import Paint, ball, blend, both, carve, grow, limb, slab, smooth  # noqa: E402

P, WHITE, INK = S.PALETTE, "#FFFFFF", "#18202C"


def eyes(k, spots, r, look, pupil=.50, lid=None):
    look = np.array(look, float) / np.linalg.norm(look)
    for at in spots:
        at = np.array(at, float)
        k.dot(at, r, WHITE, None, seg=12, rings=7, wet=C.GLASS)
        k.dot(at + look * r * .84, (r * pupil, r * pupil, r * .22), INK, None, seg=10, rings=5, rot=C.look_at(look), wet=.3)
        g = look + [-.24, .14, .10]
        g /= np.linalg.norm(g)
        k.dot(at + g * r * 1.03, (r * .17, r * .17, r * .07), WHITE, None, seg=6, rings=3, rot=C.look_at(g), wet=0)


def jelly(k, high=.56, lobes=8, spots=True, arms=4):
    """A bell, not an octopus: a scalloped skirt all round, frilly arms spilling out from under it and thin stingers trailing."""
    body, pale = P["sting"], P["sting_light"]

    def bell(u, v):
        a, b = u * 2 * np.pi, np.clip(v / .70, 0, 1)
        wave = np.abs(np.cos(a * lobes / 2)) ** .8
        flare = np.clip((v - .70) / .30, 0, 1)  # the skirt: out, down and back in underneath
        r = np.sin(b * np.pi * .46) * .655 + np.sin(flare * np.pi * .74) * (.09 + .075 * wave)
        z = high * (np.cos(b * np.pi * .46) * .86 + .14) - (1 - np.cos(flare * np.pi * .74)) * .145
        return np.stack([np.cos(a) * r, np.sin(a) * r, z + .02 * wave * flare], 1)
    k.sheet(bell, lobes * 4, 10, lambda u, v: pale if v > .70 else body, None, wet=.92, loop=True, flip=True,
            tint=(pale, lambda v: .52 * (1 - smooth(0, .55, v))))  # paler at the crown, as if light came through
    if spots:
        for i, deg in enumerate((198, 232, 270, 308, 342)):
            u, v = deg / 360, .50 if i % 2 else .56
            q = bell(np.array([u, u + 1e-3, u]), np.array([v, v, v + 1e-3]))
            n = np.cross(q[1] - q[0], q[2] - q[0])
            r = .085 if i % 2 else .062
            k.dot(q[0], (r, r, .022), pale, None, seg=7, rings=3, rot=C.look_at(n if n[2] > 0 else -n), wet=.9)
    for i in range(arms):  # ruffled arms, behind
        x = (i - (arms - 1) / 2) * .30
        sway = .10 if i % 2 else -.10
        n = 11
        t = np.linspace(0, 1, n)
        pts = np.stack([x * (1 + .5 * t) + sway * np.sin(t * 5.2), -.50 - .86 * t * (1 if abs(x) < .3 else .82), -.05 - .03 * t], 1)
        wide = (.105 - .062 * t) * (1 + .20 * np.cos(t * 26)) * np.sqrt(np.clip((1.04 - t) * 9, 0, 1))
        k.band(pts, np.tile([0, 0, 1.0], (n, 1)), pale if i % 2 else "#D77BEA", None, wide, .05, sides=5, wet=.9)
    for s in (-1, 1):  # stingers at the sides, thin and curly
        k.pipe([((s * .60, -.30, -.05), .040), ((s * .84, -.58, -.06), .036), ((s * .74, -.86, -.06), .032), ((s * .92, -1.10, -.07), .022)], pale, None, sides=5, n=9, wet=.9)
    z = high - .06
    eyes(k, [(-.205, .20, z), (.205, .20, z)], .205, (0, .42, .90))


def jelly_b(k):
    """B, beret: flat, wide, plain, more arms."""
    jelly(k, .38, 12, False, 6)


def crab(k, big=1.0, only=(-1, 1), look=(0, -.72, .50)):
    """A small sleepy local, facing the camera, with one claw it is very proud of."""
    shell_, dark, pale = "#FF8F3A", "#E0702A", "#FFD9B0"
    body = blend(ball((0, .02, .20), (.37, .25, .165)), ball((0, -.10, .17), (.30, .19, .12)), k=.06)
    belly = lambda p: np.maximum(p[:, 2] - .155, p[:, 1] + .02)
    bumps = lambda p: np.min([np.linalg.norm(p - q[:3], axis=1) - q[3] for q in ((-.17, .10, .345, .045), (.02, .16, .355, .055), (.19, .08, .34, .040))], axis=0)
    k.add(body, .030, shell_, 420, [Paint(pale, belly, 0.0), Paint(dark, bumps, 0.0)], None, wet=.7)
    for s in (-1, 1):
        for i in range(3):  # knees up, toes in the sand
            y, fan_ = -.01 + i * .080, (i - 1.0) * .085
            k.pipe([((s * .28, y, .16), .048), ((s * .46, y + fan_, .235), .046), ((s * .585, y + fan_ * 1.7, .115), .036), ((s * .625, y + fan_ * 2.0, .012), .016)], dark, None, sides=5, n=5, wet=.6)
        k.pipe([((s * .10, -.13, .27), .036), ((s * .115, -.17, .40), .032)], shell_, None, sides=6, n=2, wet=.6, caps=False)
        if s not in only:
            continue
        q = big * (1.28 if s > 0 else .92)
        c = np.array([s * (.44 + .05 * q), -.27 - .06 * q, .24])
        k.pipe([((s * .27, -.10, .18), .058), ((s * .42, -.13, .25), .060), (tuple(c + [s * .0, .08 * q, 0]), .062)], dark, None, sides=6, n=5, wet=.6)
        R = Matrix.Rotation(s * -.35, 3, "Z") @ Matrix.Rotation(-.25, 3, "X")
        claw = ball(c, (.125 * q, .165 * q, .095 * q), R)
        nip = np.array(R) @ np.array([-s * .035 * q, -.17 * q, .02])
        claw = carve(claw, limb([(tuple(c + nip * .25), .012), (tuple(c + nip * 1.3), .052 * q)], n=2), k=.02)
        k.add(claw, .023, shell_, 190, [Paint(pale, lambda p, c=c, nip=nip, q=q: .085 * q - (p - c) @ nip / np.linalg.norm(nip), 0.0)], None, wet=.7)
    eyes(k, [(-.118, -.18, .465), (.118, -.18, .465)], .108, look, .52)
    k.pipe([((-.07, -.292, .175), .011), ((0, -.300, .155), .014), ((.07, -.292, .175), .011)], "#7A2E18", None, sides=5, n=4, wet=.2)


NIP = (.50, -.24, .66)  # where the raised claw's jaw hinges


def crab_raised(k):
    """The same crab with its big claw up and open, for the title's gag: the jaw is a part of its own (crab_nip)."""
    crab(k, 1.0, (-1,), (.80, -.62, .42))
    c = np.array(NIP)
    k.pipe([((.27, -.10, .18), .058), ((.47, -.13, .30), .064), (tuple(c - [0, 0, .06]), .070)], "#E0702A", None, sides=7, n=7, wet=.6)
    palm_ = blend(ball(c + [.03, 0, .04], (.17, .115, .15)), limb([(tuple(c + [.09, 0, .10]), .10), (tuple(c + [.14, 0, .27]), .075), (tuple(c + [.06, 0, .40]), .035)]), k=.06)
    k.add(palm_, .024, "#FF8F3A", 260, [Paint("#FFD9B0", lambda p: c[2] + .27 - p[:, 2], 0.0)], None, wet=.7, box_=((0, -.6, .4), (1, .2, 1.3)))


def crab_nip(k):
    """The jaw, hinged at its own origin, closing towards +X."""
    k.add(limb([((-.02, 0, .0), .085), ((-.10, 0, .16), .075), ((-.06, 0, .30), .052), ((.02, 0, .385), .026)]), .022, "#FF8F3A", 160, [Paint("#FFD9B0", lambda p: .22 - p[:, 2], 0.0)], None, wet=.7, box_=((-.4, -.3, -.2), (.3, .3, .6)))


def crab_b(k):
    """B: both claws small and equal."""
    crab(k, .8)


def rope_float(k):
    a, b = P["cream"], P["navy"]
    prof = [(.001, -.24), (.25, -.21), (.39, -.09), (.435, .06), (.42, .17), (.355, .28), (.25, .37), (.12, .425), (.001, .44)]
    k.turned(C.curve(prof, 11), [a if not .145 < z < .29 else b for z in [(p[1] + q[1]) / 2 for p, q in zip(C.curve(prof, 11), C.curve(prof, 11)[1:])]], None, seg=11, wet=.8)


def rope_cord(k):
    """One metre along X; the game stretches it."""
    v = [(x, math.cos(t) * .075, .04 + math.sin(t) * .06) for x in (-.5, .5) for t in [math.pi * i / 3 for i in range(6)]]
    n = [(0, math.cos(t), math.sin(t)) for _x in (0, 1) for t in [math.pi * i / 3 for i in range(6)]]
    t = [tri for i in range(6) for tri in ((i, (i + 1) % 6, (i + 1) % 6 + 6), (i, (i + 1) % 6 + 6, i + 6))]
    k.push(np.array(v), np.array(n), np.array(t), C.rgb(P["cream"]), .3, None)


def gap(k):
    """The way through: a fat green buoy with a flag you can see from across the bay."""
    g, s = P["way"], 1.25
    prof = [(.001, -.36), (.42, -.32), (.62, -.16), (.70, .06), (.69, .24), (.62, .40), (.48, .56), (.36, .74), (.27, .92), (.17, 1.05), (.001, 1.10)]
    c = C.curve(prof, 18)
    k.turned(c, [WHITE if .10 < (p[1] + q[1]) / 2 < .36 or .80 < (p[1] + q[1]) / 2 < .93 else g for p, q in zip(c, c[1:])], None, seg=14, wet=.85)
    k.pipe([((0, 0, 1.0), .080), ((0, 0, 2.62), .070)], WHITE, None, sides=7, n=6, wet=.5)
    k.dot((0, 0, 2.68), .13, g, None, seg=10, rings=6, wet=.85)
    def flag(u, v):  # a swallowtail, rippling
        x = u * 1.16 - (np.clip(u - .72, 0, 1) / .28) * .26 * (1 - np.abs(v * 2 - 1))
        y = (v - .5) * (.80 - .18 * u) + .05 * np.sin(u * 6)
        return np.stack([x + .04, y, 2.40 + .08 * np.sin(u * 7) * np.clip(u * 2, 0, 1) - .10 * u], 1)
    k.sheet(flag, 10, 4, lambda u, v: WHITE if .25 < u < .42 else g, None, wet=.2, back=True)


def lane(col):
    return lambda k: k.dot((0, 0, .04), (.26, .34, .22), P[col], None, seg=8, rings=5, wet=.8)


BUILD = {"hazard_jelly": jelly, "rope_float": rope_float, "rope_cord": rope_cord, "rope_gap": gap, "lane_coral": lane("coral"), "lane_cream": lane("cream"), "critter_crab": crab}
TRIED = {"hazard_jelly_b": jelly_b, "critter_crab_b": crab_b}  # directions not picked (docs/art/ART_DECISIONS.md)
if __name__ == "__main__":
    for name in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else BUILD:
        S.reset_scene()
        k = C.Clay()
        (BUILD | TRIED)[name](k)
        ob = k.finish(name, shade=0 if name == "rope_cord" else .5)
        ob.vertex_groups.clear()
        export_glb(name, [ob])
