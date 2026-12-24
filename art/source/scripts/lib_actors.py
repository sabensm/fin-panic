"""Who plays the jokes on the title screens (scripts/view/gags.gd): the pig, the cats, the octopus, the dog, the flamingo.
Each stands at the origin on z = 0 and faces -Y (towards the camera once the game turns it round). Bible SH-1, SH-6."""
import math
import random

import numpy as np
from mathutils import Matrix, Vector

import lib_props as K
import lib_sculpt as C
import lib_style as S
import lib_vista as V
from lib_props import eyes, near
from lib_sculpt import Paint, ball, blend, limb

P, WHITE, INK = S.PALETTE, "#FFFFFF", "#18202C"


def small_eyes(k, spots, r, look, pupil=.55):
    """K.eyes for somebody small, at a third of the triangles."""
    look = np.array(look, float) / np.linalg.norm(look)
    for at in spots:
        at = np.array(at, float)
        k.dot(at, r, WHITE, None, seg=9, rings=5, wet=C.GLASS)
        k.dot(at + look * r * .84, (r * pupil, r * pupil, r * .22), INK, None, seg=8, rings=3, rot=C.look_at(look), wet=.3)
        g = look + [-.24, .14, .10]
        k.dot(at + g / np.linalg.norm(g) * r * 1.03, (r * .17, r * .17, r * .07), WHITE, None, seg=4, rings=2, wet=0)


def smile(k, y, z, w, col=INK, r=.013):
    k.pipe([((-w, y + .035, z + .035), r), ((-w * .5, y, z - .005), r), ((0, y + .012, z + .015), r), ((w * .5, y, z - .005), r), ((w, y + .035, z + .035), r)], col, None, sides=5, n=11, wet=.4)


def pig(k):
    """A pig that fills its swim ring completely. 1.5 m across; the ring rests on z = 0."""
    skin, deep, nose = "#FFB3B5", "#F58C98", "#FF98A4"
    for i in range(12):  # the ring: fat segments, striped
        a0, a1 = 6.2832 * i / 12, 6.2832 * (i + 1) / 12
        k.pipe([((math.cos(a) * .53, math.sin(a) * .55, .24), .235) for a in np.linspace(a0, a1, 4)], WHITE if i % 2 else P["boat_teal"], None, sides=10, n=3, wet=.75, caps=False)
    body = blend(ball((0, .03, .52), (.43, .44, .42)), ball((0, -.14, .98), (.335, .32, .30)), ball((0, -.36, .93), (.17, .13, .13)), k=.10)
    k.add(body, .040, skin, 520, [Paint("#FFD3CF", lambda p: ball((0, -.42, .52), (.27, .25, .30))(p), 0.0)], None, wet=.5, box_=near((0, 0, .7), .85))
    k.dot((0, -.485, .935), (.140, .045, .105), nose, None, seg=14, rings=6, wet=.7)
    for s in (-1, 1):
        k.dot((s * .048, -.530, .94), (.022, .012, .036), "#B8485C", None, seg=7, rings=4, wet=.4)
        k.pipe([((s * .20, -.08, 1.20), .085), ((s * .29, -.14, 1.31), .070), ((s * .34, -.27, 1.27), .018)], deep, None, sides=8, n=7, wet=.4, flat=.45, up=(0, 1, 0))
        k.pipe([((s * .34, -.05, .76), .115), ((s * .56, -.14, .98), .100), ((s * .66, -.20, 1.20), .085)], skin, None, sides=9, n=7, wet=.5)  # both arms up
        k.dot((s * .672, -.205, 1.235), (.090, .090, .065), "#B8596A", None, seg=9, rings=5, wet=.5)
        k.pipe([((s * .20, -.42, .42), .13), ((s * .25, -.72, .47), .115), ((s * .26, -.86, .52), .10)], skin, None, sides=9, n=6, wet=.5)
        k.dot((s * .26, -.90, .53), (.095, .055, .095), "#B8596A", None, seg=9, rings=5, wet=.5)
    k.pipe([((-.10, -.445, .800), .012), ((0, -.455, .765), .040), ((.10, -.445, .800), .012)], "#A83E52", None, sides=7, n=7, wet=.5)  # wheee
    eyes(k, [(-.125, -.385, 1.105), (.125, -.385, 1.105)], .092, (0, -.8, -.12), .46)


CATS = {"cat_a": ("#F59B45", "#D9742B", "#FFF1DC"), "cat_b": ("#8E98AC", "#6A7489", "#FFFDF6"), "cat_c": ("#3A3D4C", "#3A3D4C", "#FFFDF6")}


def cat(coat, stripe, bib, run=False):
    """A cat, .85 m: sitting bolt upright with its tail round it, or at full stretch."""
    def make(k):
        head = Vector((0, -.42, .60)) if run else Vector((0, -.10, .70))
        if run:
            f = [limb([((0, .34, .42), .165), ((0, 0, .45), .150), ((0, -.26, .50), .150)], n=12)]
        else:
            f = [limb([((0, .10, .19), .225), ((0, .04, .38), .175), ((0, -.04, .56), .125)], n=12)]
        f.append(ball(tuple(head), (.205, .175, .165)))
        bars = lambda p: np.maximum(np.abs(np.mod(p[:, 1] if run else p[:, 2] + .3 * np.abs(p[:, 0]), .26) - .13) - .040, (.50 - p[:, 2]) if run else (.02 - p[:, 1]))
        front = (lambda p: ball((0, -.34, .34), (.13, .20, .16))(p)) if run else (lambda p: ball((0, -.20, .36), (.125, .16, .22))(p))
        muzzle = lambda p: ball(tuple(head + Vector((0, -.17, -.065))), (.105, .075, .065))(p)
        k.add(blend(*f, k=.05), .036, coat, 170, [Paint(stripe, bars, 0.0), Paint(bib, front, 0.0), Paint(bib, muzzle, 0.0)], None, wet=.2, box_=near((0, 0, .45), .8))
        for s in (-1, 1):
            e = head + Vector((s * .115, .01, .115))
            k.pipe([(tuple(e), .075), (tuple(e + Vector((s * .035, -.01, .135))), .012)], coat, None, sides=7, n=3, wet=.2, flat=.55, up=(0, 1, 0))
            k.pipe([(tuple(e + Vector((0, -.035, .005))), .045), (tuple(e + Vector((s * .030, -.037, .100))), .008)], "#FFA8B0", None, sides=5, n=2, wet=.2, flat=.4, up=(0, 1, 0))
            if run:
                k.pipe([((s * .09, -.24, .42), .062), ((s * .11, -.50, .30), .052), ((s * .11, -.70, .30), .058)], coat, None, sides=6, n=4, wet=.2)
                k.dot((s * .11, -.72, .30), .066, bib, None, seg=6, rings=4, wet=.2)
                k.pipe([((s * .10, .36, .38), .085), ((s * .12, .58, .24), .060), ((s * .12, .80, .22), .055)], coat, None, sides=6, n=4, wet=.2)
                k.dot((s * .12, .83, .22), .062, bib, None, seg=6, rings=4, wet=.2)
            else:
                k.pipe([((s * .075, -.10, .40), .062), ((s * .085, -.17, .20), .052), ((s * .085, -.19, .05), .050)], coat, None, sides=6, n=4, wet=.2)
                k.dot((s * .085, -.215, .042), (.058, .080, .042), bib, None, seg=6, rings=4, wet=.2)
                k.dot((s * .17, -.02, .11), (.085, .17, .11), coat, None, seg=7, rings=4, wet=.2)
        tail = [((0, .46, .46), .055), ((.04, .70, .62), .050), ((.02, .86, .86), .046), ((.0, .84, 1.0), .024)] if run else [((0, .28, .10), .060), ((.24, .22, .07), .055), ((.33, .0, .06), .050), ((.24, -.20, .06), .030)]
        k.pipe(tail, lambda t: bib if t > .86 else stripe if int(t * 9) % 2 else coat, None, sides=6, n=10, wet=.2)
        k.dot(tuple(head + Vector((0, -.236, -.030))), (.026, .016, .019), "#FF7F92", None, seg=7, rings=4, wet=.7)
        k.pipe([((-.05, head.y - .20, head.z - .065), .010), ((0, head.y - .226, head.z - .082), .010), ((.05, head.y - .20, head.z - .065), .010)], INK, None, sides=4, n=4, wet=.3)
        small_eyes(k, [tuple(head + Vector((s * .080, -.135, .035))) for s in (-1, 1)], .068, (0, -.8, .10 if run else .34), .60)
    return make


def octopus(k):
    """A small octopus on tiptoe, .85 m tall."""
    skin, spot_, pale = P["boat_orange"], "#E56F2B", "#FFD7A8"
    head = blend(ball((0, .06, .62), (.285, .27, .275)), ball((0, -.02, .36), (.20, .19, .16)), k=.10)
    dots = lambda p: np.min([np.linalg.norm(p - np.array(q), axis=1) - r for q, r in (((.20, .05, .86), .07), ((-.12, .20, .87), .055), ((-.25, .00, .76), .045), ((.28, .10, .66), .04), ((.02, -.08, .90), .035))], axis=0)
    k.add(head, .030, skin, 700, [Paint(spot_, dots, 0.0)], None, wet=.75, box_=near((0, 0, .5), .6))
    for i in range(8):
        a = 6.2832 * (i + .5) / 8
        c, s = math.cos(a), math.sin(a)
        w = .10 * (-1) ** i
        k.pipe([((c * .10, s * .10, .34), .095), ((c * .27, s * .27, .25), .080), ((c * .36 - s * w, s * .36 + c * w, .06), .060), ((c * .50 - s * w, s * .50 + c * w, .045), .042), ((c * .56, s * .56, .13), .018)],
               lambda t: pale if t > .93 else skin, None, sides=8, n=12, wet=.75)
    k.pipe([((-.02, -.20, .44), .030), ((0, -.27, .435), .036)], spot_, None, sides=8, n=2, wet=.6)  # sipping
    eyes(k, [(-.115, -.165, .62), (.115, -.165, .62)], .098, (.35, -.8, .12), .50)


DOG = "#7A5038", "#FFF6E8", "#57372A"


def dog(k):
    """An enormous wet dog in its captain's cap, 1.15 m at the shoulder, all wool and hope. Its tail is a part of its own."""
    coat, white, dark = DOG

    def shag(f, amount=.022):
        return lambda p: f(p) + amount * np.sin(p[:, 0] * 23 + 2 * np.sin(p[:, 2] * 9)) * np.sin(p[:, 1] * 19 + p[:, 2] * 15)
    body = blend(limb([((0, .52, .72), .275), ((0, .10, .74), .30), ((0, -.30, .82), .305), ((0, -.46, 1.02), .22)], n=16), ball((0, -.62, 1.23), (.265, .245, .235)), ball((0, -.86, 1.14), (.150, .165, .120)), k=.10)
    chest = lambda p: ball((0, -.62, .74), (.23, .34, .34))(p)
    blaze = lambda p: np.maximum(np.abs(p[:, 0]) - .060 - .10 * C.smooth(1.26, 1.08, p[:, 2]), p[:, 1] + .60)
    k.add(shag(body), .042, coat, 850, [Paint(white, chest, 0.0), Paint(white, blaze, 0.0)], None, wet=.62, box_=near((0, -.1, .85), 1.15))
    for s in (-1, 1):
        for y, r in ((-.36, .125), (.50, .135)):
            k.pipe([((s * .17, y, .62), r * 1.25), ((s * .19, y - .02, .30), r), ((s * .19, y - .03, .09), r * 1.02)], lambda t: white if t > .66 else coat, None, sides=10, n=8, wet=.5)
            k.dot((s * .19, y - .085, .075), (.135, .175, .078), white, None, seg=11, rings=6, wet=.5)
        k.pipe([((s * .20, -.56, 1.36), .075), ((s * .33, -.60, 1.24), .115), ((s * .345, -.64, 1.04), .095), ((s * .33, -.66, .95), .03)], dark, None, sides=9, n=9, wet=.6, flat=.45, up=(1, 0, .2))
    k.dot((0, -1.015, 1.195), (.075, .050, .055), INK, None, seg=12, rings=6, wet=.95)
    smile(k, -.985, 1.075, .10, r=.014)
    k.pipe([((0, -.965, 1.055), .060), ((.01, -1.02, .97), .064), ((.02, -1.02, .88), .045)], "#FF7F92", None, sides=9, n=7, wet=.8, flat=.4, up=(0, 1, 0))
    eyes(k, [(-.112, -.815, 1.315), (.112, -.815, 1.315)], .078, (0, -.8, .22), .58)
    # The cap
    with k.at((0, -.55, 1.435), 0, 1.0, Matrix.Rotation(-.16, 3, "X") @ Matrix.Rotation(.14, 3, "Y")):
        k.turned([(.185, -.02), (.195, .055), (.19, .07)], P["navy"], None, seg=20, wet=.4)
        k.turned([(.19, .065), (.275, .135), (.265, .180), (.14, .215), (0, .22)], WHITE, None, seg=20, wet=.2)
        k.pipe([((-.17, -.10, .01), .022), ((-.10, -.235, -.012), .034), ((0, -.275, -.018), .036), ((.10, -.235, -.012), .034), ((.17, -.10, .01), .022)], INK, None, sides=7, n=11, wet=.9, flat=.4)
        k.dot((0, -.200, .085), (.050, .022, .050), P["shell_light"], None, seg=9, rings=5, wet=.8)


def dog_tail(k):
    """Hinged at its own origin, along +Y and up."""
    coat, white, _d = DOG
    k.pipe([((0, -.05, 0), .085), ((0, .20, .16), .115), ((0, .38, .40), .105), ((0, .36, .62), .03)], lambda t: white if t > .72 else coat, None, sides=9, n=12, wet=.5)


def drops(k):
    """What comes off a wet dog, at the moment it leaves: a crown of fat drops round the origin, 1 m out."""
    r = random.Random(5)
    for i in range(28):
        a, up = 6.2832 * i / 28 * 5 + r.uniform(-.2, .2), r.uniform(-.25, 1.25)
        d = Vector((math.cos(a) * math.cos(up), math.sin(a) * math.cos(up) * .8, math.sin(up)))
        s, q = r.uniform(.026, .058), r.uniform(.75, 1.15)
        k.pipe([(tuple(d * q), s), (tuple(d * (q - s * 2.4)), s * .25)], "#CFF3FC" if i % 3 else WHITE, None, sides=5, n=3, wet=.9)


def flamingo(k):
    """A flamingo asleep on one leg, 1.75 m tall."""
    pink, deep, tip = "#FF8FA3", "#F26A86", "#33303C"
    body = blend(ball((0, .06, 1.05), (.225, .36, .225)), ball((0, .40, 1.03), (.09, .16, .08)), k=.12)
    k.add(body, .040, pink, 240, [Paint(deep, lambda p: ball((0, .32, 1.10), (.30, .30, .17))(p), 0.0)], None, wet=.3, box_=near((0, .1, 1.05), .75))
    k.pipe([((0, -.18, 1.08), .105), ((0, -.40, 1.12), .072), ((0, -.44, 1.34), .062), ((0, -.27, 1.52), .060), ((0, -.24, 1.66), .066)], pink, None, sides=8, n=12, wet=.3)
    k.dot((0, -.29, 1.71), (.108, .135, .100), pink, None, seg=10, rings=6, wet=.35)
    k.pipe([((0, -.38, 1.71), .064), ((0, -.51, 1.69), .054), ((0, -.585, 1.61), .042), ((0, -.585, 1.53), .014)], lambda t: tip if t > .58 else P["cream"], None, sides=7, n=7, wet=.7)
    k.pipe([((.03, .04, .88), .042), ((.03, .05, .47), .030), ((.03, .04, .04), .034)], deep, None, sides=7, n=5, wet=.4)
    k.dot((.03, .05, .47), .047, deep, None, seg=8, rings=5, wet=.4)
    k.dot((.03, -.05, .025), (.090, .125, .026), deep, None, seg=9, rings=4, wet=.4)
    k.pipe([((-.06, .02, .90), .040), ((-.07, -.17, .72), .030), ((-.07, .10, .60), .028), ((-.07, .16, .57), .016)], deep, None, sides=7, n=9, wet=.4)
    for s in (-1, 1):
        k.dot((s * .080, -.335, 1.755), .048, WHITE, None, seg=7, rings=4, wet=.9)
        k.dot((s * .084, -.340, 1.763), .052, deep, None, seg=8, rings=5, wet=.4, keep=lambda d: d[:, 2] > -.35)  # nearly shut


def hover_gull(k):
    """A fat gull with its wings out, 1.6 m across, seen from below and in front."""
    k.add(blend(ball((0, .08, 0), (.19, .32, .18)), ball((0, -.27, .10), (.145, .15, .14)), k=.10), .034, WHITE, 380, [], None, wet=.25, box_=near((0, 0, 0), .6))
    for s in (-1, 1):
        k.pipe([((s * .13, .02, .08), .115), ((s * .42, -.02, .24), .125), ((s * .72, .10, .20), .080), ((s * .92, .22, .10), .02)], lambda t: P["navy"] if t > .80 else P["rock"] if t > .5 else WHITE, None, sides=8, n=12, wet=.2, flat=.28)
        k.pipe([((s * .07, .10, -.14), .026), ((s * .075, .02, -.26), .022)], P["boat_orange"], None, sides=6, n=2, wet=.4)
    k.pipe([((0, -.38, .075), .055), ((0, -.52, .055), .045), ((0, -.60, .01), .018)], P["boat_orange"], None, sides=8, n=6, wet=.5)
    k.pipe([((0, .34, 0), .10), ((0, .54, .02), .10)], WHITE, None, sides=7, n=2, wet=.2, flat=.25)
    eyes(k, [(-.075, -.345, .185), (.075, -.345, .185)], .066, (0, -.66, -.45))


def fish(k):
    """A fat silver fish, .85 m, lying along X with its belly on z = 0 and a very surprised eye."""
    blue, silver = "#5E9BD0", "#EAF6FB"
    body = blend(ball((0, 0, .15), (.33, .105, .155)), ball((.22, 0, .14), (.15, .085, .10)), k=.06)
    k.add(body, .028, silver, 260, [Paint(blue, lambda p: .185 - p[:, 2] + .02 * np.sin(p[:, 0] * 25), 0.0)], None, wet=.9, box_=near((0, 0, .15), .55))
    for s in (-1, 1):
        k.pipe([((-.28, 0, .15), .05), ((-.44, 0, .15 + s * .11), .055), ((-.52, 0, .15 + s * .19), .012)], blue, None, sides=7, n=6, wet=.7, flat=.35, up=(0, 1, 0))
        k.dot((.235, s * .085, .185), .048, WHITE, None, seg=10, rings=6, wet=.95)
        k.dot((.240, s * .125, .188), (.026, .014, .026), INK, None, seg=8, rings=4, wet=.5)
    k.pipe([((-.08, 0, .28), .05), ((-.16, 0, .37), .012)], blue, None, sides=6, n=3, wet=.7, flat=.4, up=(0, 1, 0))
    k.dot((.365, 0, .13), (.022, .040, .034), "#C9576A", None, seg=8, rings=5, wet=.6)
