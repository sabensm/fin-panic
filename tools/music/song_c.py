"""C. RUBBER SHARK: the shark's music. It thinks it's the coolest thing in the sea: a rubber-bass strut with a talk box
for a mouth, clav, claps and disco strings. 112 bpm, E dorian lifting to G major. Island = the after-hours mix."""
from mix import *
NAME, BPM, BARS = "Rubber Shark", 112, 32
BASS = [(0, 40, .5, 0, -0), (.75, 40, .22, 0, 0), (1, 43, .22, 0, 0), (1.5, 45, .55, 0, 1.6), (2.25, 47, .22, 0, 0), (2.5, 50, .5, -2, 0), (3.25, 47, .22, 0, 0), (3.5, 45, .22, 0, 0), (3.75, 43, .22, 0, 0),
        (4, 40, .7, 0, 0), (5.5, 52, .22, 0, 0), (5.75, 50, .22, 0, 0), (6, 52, .4, -2, 0), (6.75, 47, .3, 0, 0), (7.25, 45, .22, 0, 0), (7.5, 38, .22, 0, 0), (7.75, 39, .22, 0, 0)]
HOOK = [(0, 64, .7, "wa"), (.75, 67, .22, "a"), (1, 69, .45, "ow"), (1.5, 70, .22, "a"), (1.75, 71, 1.4, "wao"), (4.5, 74, .24, "ya"), (4.75, 71, .6, "ao"), (5.5, 69, .22, "a"), (5.75, 67, .22, "e"), (6, 64, 1.2, "wao"),
        (8, 64, .7, "wa"), (8.75, 67, .22, "a"), (9, 69, .45, "ow"), (9.5, 70, .22, "a"), (9.75, 71, 1.4, "wao"), (12.5, 74, .24, "ya"), (12.75, 76, 1.1, "yao"), (14, 74, .22, "a"), (14.25, 71, .22, "e"), (14.5, 69, .22, "a"), (14.75, 67, .22, "e"), (15, 64, .8, "wo")]
LIFT = [(0, 76, 1.4, "ya"), (1.5, 74, .45, "a"), (2, 71, 1.8, "ow"), (4, 69, 1.4, "wa"), (5.5, 71, .45, "a"), (6, 66, 1.8, "ow"), (8, 74, 1.4, "ya"), (9.5, 73, .45, "a"), (10, 69, 1.8, "ow"), (12, 67, 1.0, "wa"), (13, 69, .45, "a"), (13.5, 71, .45, "e"), (14, 74, 1.7, "yao"),
        (16, 76, 1.4, "ya"), (17.5, 74, .45, "a"), (18, 71, 1.8, "ow"), (20, 69, 1.4, "wa"), (21.5, 71, .45, "a"), (22, 78, 1.8, "ya"), (24, 79, 1.4, "yi"), (25.5, 78, .45, "e"), (26, 74, 1.8, "ao"), (28, 75, 1.5, "wa"), (30, 71, 1.6, "wow")]
LCH = [("C", 48), ("D", 50), ("Bm", 47), ("Em", 40), ("C", 48), ("D", 50), ("G", 43), ("B", 47)]
VS = {"C": [64, 67, 71, 74], "D": [62, 66, 69, 71], "Bm": [62, 66, 69, 74], "Em": [62, 64, 67, 71], "G": [62, 67, 71, 74], "B": [63, 66, 69, 75], "A": [61, 64, 67, 71]}

def build():
    s = Song(BPM, BARS, swing=0.13); r = s.r; H = lambda v, j=.07: float(np.clip(v * r.uniform(1 - j, 1 + j), .05, 1)); TOT = BARS * 4
    lift = lambda bar: 16 <= bar < 24
    # --- the island: after hours ---------------------------------------------------------------------------------------
    IC = [("Em", 40), ("A", 45), ("Em", 40), ("A", 45), ("C", 48), ("D", 50), ("Em", 40), ("B", 47)]
    for bar in range(BARS):
        b0 = bar * 4; c, rt = IC[bar % 8]; V = VS[c]
        for h, d in ((0, 2.3), (2.75, 1.0)): [s.put("isle_keys", b0 + h, rhodes(m - (12 if m > 72 else 0), d * s.beat, H(.55)), .40, -.2 + .12 * i, .003, i * .006) for i, m in enumerate(V)]
        for h, m, d in ((0, rt, 1.2), (1.5, rt, .4), (2.75, rt + (7 if rt < 45 else -5), .8), (3.75, IC[(bar + 1) % 8][1] - 1, .2)): s.put("isle_bass", b0 + h, rubber(m, d * s.beat, H(.6), wow=.28), .52)
        for k in (1, 3): s.put("isle_perc", b0 + k, snap(H(.6)), .42, .25)
        for k in range(8): s.put("isle_perc", b0 + k / 2, shaker(H(.5 if k % 2 else .3), .08), .26, -.4)
        s.put("isle_perc", b0, kick(H(.5), 50, .3, .05), .5); s.put("isle_perc", b0 + 2.5, kick(H(.38), 50, .25, .05), .5)
        for k in (.75, 2.25, 3.5): s.put("isle_perc", b0 + k, conga("tip" if k < 1 else "hi", H(.4)), .30, .5)
    for rep in range(0, TOT, 32):
        for b, m, d, v in HOOK[:10] + [(16 + x[0], x[1], x[2], x[3]) for x in LIFT[:4]]: s.put("isle_lead", rep + b, talk(m, d * s.beat, "u" if d < .5 else "uo", H(.5), slide=-1, vib=.18), .34, .1)
        for b, m in ((3, 83), (3.25, 86), (3.5, 88), (11, 86), (11.25, 83), (11.5, 81), (23, 86), (23.25, 88), (23.5, 91), (30, 87), (30.5, 83)): s.put("isle_keys", rep + b, rhodes(m - 12, .8, H(.5)), .4, .4)
    # --- the swim: bass, four on the floor --------------------------------------------------------------------------------
    for bar in range(BARS):
        b0 = bar * 4
        for k in range(4): s.put("swim_kit", b0 + k, kick(H(.95, .03), 50, .27, .55), .78, 0, .001)
        for k in (1, 3): s.put("swim_kit", b0 + k, snare(H(.7), 205, .13), .36, 0, .001); s.put("swim_kit", b0 + k, clap(H(.8)), .40, .1, .002)
        for k in range(16): s.put("swim_kit", b0 + k / 4, hat(H((.45, .28, .85, .34)[k % 4]), .22 if k % 4 == 2 else 0), .36, .3, .002)
        if bar % 8 == 0: s.put("swim_kit", b0, cymbal(.6, 1.5), .28, -.35)
        if bar % 8 == 7: [s.put("swim_kit", b0 + 3 + i / 4, clap(.7 + .08 * i), .4, -.3 + .2 * i) for i in range(4)]
    for p in range(0, BARS, 2):
        if not lift(p):
            for b, m, d, sl, en in BASS: s.put("swim_bass", p * 4 + b, rubber(m, d * s.beat, H(.9 if b % 1 == 0 else .75), sl, .07, 1, en), .66, 0, .002)
    for i, (c, rt) in enumerate(LCH):
        for k in range(8): s.put("swim_bass", 64 + i * 4 + k / 2, rubber(rt + (12 if k % 2 and rt < 46 else 0) - (12 if rt > 47 and not k % 2 else 0), .4 * s.beat, H(.85 if k % 2 == 0 else .7), 0, .07, .8), .62, 0, .002)
    # --- the chase: the mouth, clav, strings ----------------------------------------------------------------------------
    for p, tr in ((0, 0), (4, 0), (24, 0), (28, 0)):
        for b, m, d, v in HOOK: s.put("chase_lead", p * 4 + b, talk(m, d * s.beat, v, H(.85), slide=-1.5 if d > .6 else -.4, end=-2.5 if (b in (6, 15)) else 0), .56, .05, .003)
    for b, m, d, v in LIFT: s.put("chase_lead", 64 + b, talk(m, d * s.beat, v, H(.8), slide=-1.2), .50, .05, .003)
    CL = [0, 3, 4, 6, 9, 10, 12, 15]
    for bar in range(BARS):
        b0 = bar * 4; c = LCH[bar - 16][0] if lift(bar) else ("Em" if bar % 2 == 0 else "A")
        for k in range(16):
            on = k in CL; busy = 8 <= bar < 16
            if on or (busy and r.random() < .7): [s.put("chase_clav", b0 + k / 4, clav(m - 12, (.2 if on else .06) * s.beat, H(.8 if on else .35), .5 + .5 * np.sin(bar * 1.3 + k * .4)), .24 if on else .13, -.45, .002) for m in VS[c][:3]]
        if lift(bar):
            s.put("chase_str", b0, strings(VS[c], 3.2 * s.beat, H(.55)), .34, .35)
            [s.put("chase_str", b0 + 3 + i / 4, strings([VS[c][3] + 12 + i * 0], .2 * s.beat, .5), .22, .35) for i in (0, 2)]
        elif bar % 4 == 3:
            s.put("chase_str", b0 + 2, strings([71, 76, 83], .22 * s.beat, .7), .34, .35); s.put("chase_str", b0 + 2.75, strings([71, 76, 83], .9 * s.beat, .7, 12), .34, .35)
        if 8 <= bar < 16:
            for h, m in ((1.5, 76), (1.75, 74), (2.5, 71)) if bar % 2 == 0 else ((.5, 74), (.75, 71), (1.5, 69), (3, 67)): s.put("chase_clav", b0 + h, clav(m - 12, .3 * s.beat, H(.9), .9), .34, -.1)
        for k in (0, 1, 2, 3): s.put("chase_perc", b0 + k + .5 * (k % 2), cowbell(H(.5)), .13, .5)
        for k in (3, 6, 7, 11, 14): s.put("chase_perc", b0 + k / 4, conga("hi" if k % 2 else "lo", H(.6)), .30, -.5)
        for k in range(16): s.put("chase_perc", b0 + k / 4, shaker(H((.6, .3, .7, .3)[k % 4]), .05, 7600), .22, .6)
    # --- winding up: everything stops but a growl and handclaps ----------------------------------------------------------
    for b in range(TOT): 
        s.put("tell_all", b, rubber(40, .22 * s.beat, .9, wow=.5), .5); s.put("tell_all", b + .25, rubber(40, .2 * s.beat, .7, wow=.6), .5); s.put("tell_all", b + .5, rubber(40, .22 * s.beat, .85, wow=.8), .5); s.put("tell_all", b + .75, rubber(40, .2 * s.beat, .7, wow=1), .5)
        for k in (0, .5): s.put("tell_all", b + k, clap(.75), .32, .2)
    small, plate = room(.35, 6000, .004, .7, 12), room(1.0, 7000, .02, 1.3, 14)
    for k, a, ir in (("isle_keys", .35, plate), ("isle_lead", .6, plate), ("isle_perc", .3, small), ("swim_kit", .14, small), ("chase_lead", .24, plate), ("chase_clav", .2, small), ("chase_str", .35, plate), ("chase_perc", .25, small), ("tell_all", .2, small)): s.wet(k, ir, a)
    # the kick ducks the bass a little, as a desk would
    k = s.stems["swim_kit"]; b = s.stems["swim_bass"]; key = np.abs(bq(k[0], "lp", 110)); s.stems["swim_bass"] = compress(b, -14, 3, .002, .08, key=key)
    s.fx("isle_keys", lambda y: bq(bq(y, "pk", 330, .8, -6), "hs", 1800, .7, 6)); s.squash("swim_kit", -14, 3, .015, .09, 1.5); s.squash("chase_lead", -18, 3, .006, .12, 2)
    return s
MIX = {"isle_keys": -22, "isle_bass": -24.5, "isle_perc": -28, "isle_lead": -20.5, "swim_kit": -20, "swim_bass": -20.5, "chase_lead": -19.5, "chase_clav": -25, "chase_str": -24, "chase_perc": -27, "tell_all": -21}  # each part's loudness, LUFS before the final trim

MASTER = [("hp", 40, .7), ("ls", 105, .7, -4), ("pk", 1600, .6, 2), ("hs", 5000, .7, 3)]

def stings():
    o = {}; pl = room(1.0, 7000)
    s = Song(BPM, 2); s.put("x", 0, rubber(52, .9, .9, 0, .07, 1, -24), .7); s.put("x", 0, talk(71, .85, "wao", .9, end=-14), .6)  # caught: a satisfied slide down, a burp, then "...well?"
    s.put("x", 1.85, talk(45, .28, "uo", 1, vib=0, end=-3), .7); [s.put("x", 2.75, rhodes(m, 2.0, .6), .42, -.2 + .12 * i, 0, i * .012) for i, m in enumerate((47, 57, 63, 66, 74))]; s.put("x", 2.75, talk(69, .2, "u", .6), .4); s.put("x", 3.1, talk(75, .55, "ui", .6, slide=-3, slide_t=.15), .4)
    s.wet("x", pl, .3); o["caught"] = s.stems["x"][:, :int(3.6 * SR)]
    s = Song(BPM, 2); [s.put("x", i * .08, rhodes(m, 2.0, .65), .45, -.3 + .14 * i) for i, m in enumerate((52, 59, 62, 66, 71, 76))]; s.put("x", 0, snap(.8), .5); s.wet("x", pl, .45); o["land"] = s.stems["x"][:, :int(2.6 * SR)]
    s = Song(BPM, 2); s.put("x", 0, cymbal(.8, 1.2), .4); s.put("x", 0, clap(1), .6); s.put("x", 0, strings([71, 76, 83], .7, .8, 0), .5, .2); s.put("x", 0, talk(76, .5, "wow", .9, slide=-5), .5); s.wet("x", pl, .3); o["perfect"] = s.stems["x"][:, :int(1.5 * SR)]
    s = Song(BPM, 1); s.put("x", 0, rubber(28, 1.75, .9, 0, .07, 1.6, 24), .7); [s.put("x", .86 + i * .25, clap(.4 + .05 * i), .5) for i in range(10)]; s.wet("x", pl, .25); o["pickup"] = s.stems["x"]
    return o

PLAN = {"land": [0, 8, 16], "tag": 3.1}
