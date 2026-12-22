"""B. UNDERTOW A-GO-GO: the swimmer's music. A garage surf band at full tilt: dripping tremolo guitar, combo organ, picked
bass, tom-tom drums. 172 bpm, E minor lifting to G major. Island = the same band's slow dance."""
from mix import *
NAME, BPM, BARS = "Undertow A-Go-Go", 172, 32
RIFF = [(0, 52, .5), (.5, 64, 1.0), (1.5, 62, .5), (2, 59, .5), (2.5, 57, .5), (3, 58, .5), (3.5, 57, .5)]
T1 = [(4, 55, .5), (4.5, 52, 1.4), (6, 55, .5), (6.5, 57, .5), (7, 59, .5), (7.5, 62, .5)]
T2 = [(4, 55, .5), (4.5, 59, .5), (5, 57, .5), (5.5, 55, .5), (6, 52, 1.9)]
TB7 = [(0, 59, .5), (.5, 66, 1.0), (1.5, 63, .5), (2, 59, .5), (2.5, 57, .5), (3, 54, .5), (3.5, 51, .5), (4, 47, .5), (4.5, 51, .5), (5, 54, .5), (5.5, 57, .5), (6, 59, 1.0), (7, 57, .5), (7.5, 54, .5)]
def sh(n, b, t=0): return [(x + b, m + t, d) for x, m, d in n]
SEC_A = sh(RIFF + T1, 0) + sh(RIFF + T2, 8) + sh(RIFF + T1[:2], 16, 5) + sh(TB7, 24)
SEC_A2 = sh(RIFF + T1, 0) + sh(RIFF + T2, 8) + sh(RIFF + T1, 16, 5) + sh(RIFF + T2, 24)
HI = [(0, 74, 3), (3, 71, 1), (4, 69, 4), (8, 67, 2), (10, 69, 1), (11, 71, 1), (12, 76, 4), (16, 74, 3), (19, 71, 1), (20, 69, 2), (22, 78, 2), (24, 76, 2), (26, 72, 1), (27, 69, 1), (28, 71, 2), (30, 75, 2)]
CH = ["Em"] * 4 + ["Am"] * 2 + ["B"] * 2 + ["Em"] * 4 + ["Am"] * 2 + ["Em"] * 2 + ["G", "D", "Em", "C", "G", "D", "C", "B"] + ["Em", "Em", "G", "A"] * 2
RT = {"Em": 40, "Am": 45, "B": 47, "G": 43, "D": 38, "C": 48, "A": 45}
OV = {"Em": [59, 64, 67], "Am": [60, 64, 69], "B": [59, 63, 69], "G": [59, 62, 67], "D": [57, 62, 66], "C": [60, 64, 67], "A": [61, 64, 69]}
ISLE = ["G", "G", "Em", "Em", "C", "C", "D", "D"] * 4

def build():
    s = Song(BPM, BARS); r = s.r; H = lambda v, j=.07: float(np.clip(v * r.uniform(1 - j, 1 + j), .05, 1)); TOT = BARS * 4
    # --- the island: half time, whammy bar, brushes -------------------------------------------------------------------
    for bar in range(BARS):
        b0 = bar * 4; c = ISLE[bar]; V = OV[c]; nxt = ISLE[(bar + 1) % BARS]
        for i, k in enumerate((0, .667, 1.333, 2, 2.667, 3.333)):
            m = [V[0], V[1], V[2], V[1] + 12 if bar % 2 else V[2] + 5 if c in ("G", "D") else V[2] + 4, V[2], V[1]][i]; s.put("isle_gtr", b0 + k, twang(m, 1.6 * s.beat, H(.42)), .30, -.35)
        s.put("isle_bass", b0, ebass(RT[c] if bar % 2 == 0 else RT[c] + (7 if RT[c] < 43 else -5), 3.4 * s.beat, H(.65)), .62)
        if bar % 2: s.put("isle_bass", b0 + 3.333, ebass(RT[nxt], .6 * s.beat, H(.45)), .5)
        if bar % 2 == 0: s.put("isle_perc", b0, kick(H(.45), 55, .3, .1), .5)
        s.put("isle_perc", b0 + 2 if bar % 2 == 0 else b0 + 2, rim(H(.5)) if bar % 2 else shaker(H(.5), .16), .38, .15)
        for k in (0, .667, 1.333, 2, 2.667, 3.333): s.put("isle_perc", b0 + k, shaker(H(.5 if k in (0, 2) else .3), .10, 7200), .28, .4)
        for m in V: s.put("isle_org", b0, organ(m, 3.95 * s.beat, .26, .16, 0, (1, .25, .05, .1)), .30, .35)
    SLOW = [(0, 71, 4), (4, 74, 2.6), (6.667, 72, 1.3), (8, 71, 5), (13.333, 67, 1.3), (14.667, 71, 1.3), (16, 76, 5.3), (21.333, 74, 1.3), (22.667, 72, 1.3), (24, 69, 6),
            (32, 71, 4), (36, 74, 2.6), (38.667, 79, 1.3), (40, 78, 5), (45.333, 74, 1.3), (46.667, 71, 1.3), (48, 72, 5.3), (53.333, 76, 1.3), (54.667, 72, 1.3), (56, 74, 3), (60, 69, 3)]
    for rep in (0, 64):
        for b, m, d in SLOW: s.put("isle_lead", b + rep, twang(m, d * s.beat, H(.62), slide=-2 if d > 3 else 0, vib=.35, bend=.6 if d > 4.5 else 0, t60=4.5), .52, .05)
    # --- the swim: drums and bass --------------------------------------------------------------------------------------
    for bar in range(BARS):
        b0 = bar * 4; c = CH[bar]; rt = RT[c]; nx = RT[CH[(bar + 1) % BARS]]; fill = bar % 8 == 7
        for k in range(8):
            m = rt if k < 4 else (rt + 7 if rt < 44 else rt - 5) if k in (4, 5) else rt
            if k == 7: m = nx - 1 if nx > rt else nx + 1 if nx < rt else rt
            s.put("swim_bass", b0 + k / 2, ebass(m, .42 * s.beat, H(.85 if k % 2 == 0 else .66)), .60)
        for k in (0, 2, 2.5): s.put("swim_kit", b0 + k, kick(H(.92 if k != 2.5 else .7), 58, .26, .7), .72)
        for k in ((1, 1.5, 3) if not fill else (1, 1.5)): s.put("swim_kit", b0 + k, snare(H(.88 if k != 1.5 else .62)), .62, .05)
        for k in range(8): s.put("swim_kit", b0 + k / 2, hat(H(.7 if k % 2 == 0 else .42), 0), .42, .35)
        if fill:
            for i in range(8): s.put("swim_kit", b0 + 2 + i / 4, tom([205, 205, 165, 165, 128, 128, 98, 98][i], H(.75 + .03 * i)), .52, .5 - i * .14)
        if bar % 8 == 0: s.put("swim_kit", b0, cymbal(.8, 1.7), .40, -.3)
    # --- the chase: lead guitar, organ, toms ---------------------------------------------------------------------------
    lead = SEC_A + sh(SEC_A2, 32)
    for side in (-.55, .55):  # played twice, left and right, like a record would
        for b, m, d in lead: s.put("chase_gtr", b, twang(m, d * s.beat * .94, H(.9), scoop=.9 if d >= 1 else 0, vib=.25 if d > 1.3 else 0, trem=0 if d < 1.8 else 11.467), .45, side, .006, .006 if side > 0 else 0)
    for b, m, d in HI: s.put("chase_gtr", 64 + b, twang(m, d * s.beat * .97, H(.85), slide=-1 if d >= 3 else 0, trem=11.467), .56, -.12); s.put("chase_gtr", 64 + b, twang(m - 12, d * s.beat * .97, H(.6), trem=11.467), .30, .1)
    for bar in range(24, 32):  # the go-go break: organ riff, guitar chops
        b0 = bar * 4; V = OV[CH[bar]]
        for k in (1, 3): [s.put("chase_gtr", b0 + k, twang(m, .16, H(.7), mute=False, t60=.7), .28, -.4, .001, i * .006) for i, m in enumerate(V)]
        OR = [(0, 71, .4), (.5, 71, .4), (1.5, 74, .4), (2, 71, .4), (2.5, 69, .4), (3, 67, .9)] if bar % 4 < 2 else [(0, 74, .4), (.5, 74, .4), (1.5, 79, .4), (2, 74, .4), (2.5, 71, .4), (3, 74, .9)] if bar % 4 == 2 else [(0, 76, .9), (1, 73, .4), (1.5, 76, .4), (2, 69, .9), (3, 71, .4), (3.5, 74, .4)]
        for b, m, d in OR: s.put("chase_org", b0 + b, organ(m, d * s.beat, H(.85)), .62, .28)
    for bar in range(24):
        b0 = bar * 4; V = OV[CH[bar]]; hits = (1.5, 3.5) if bar < 16 else (0, 1.5, 3)
        for k in hits: [s.put("chase_org", b0 + k, organ(m, .3 * s.beat if bar < 16 else .9 * s.beat, H(.6)), .34, .38, .001) for m in V]
    for bar in range(BARS):
        b0 = bar * 4; V = OV[CH[bar]]
        for k, f in ((0, 98), (.5, 98), (1.5, 128), (2.5, 98), (3.5, 128)): s.put("chase_tom", b0 + k, tom(f, H(.62)), .40, -.45 if f < 110 else .3)
        if bar < 24:
            for k in (1, 3): [s.put("chase_chop", b0 + k, twang(m + 12, .11, H(.7), t60=.7), .30, .6, .002, i * .005) for i, m in enumerate(V)]
        for k in range(4): s.put("chase_tom", b0 + k, bq(shaker(H(.8), .05, 8800), "hp", 5000), .30, -.5)
    # --- winding up: the band drops to a floor-tom roll ----------------------------------------------------------------
    for k in range(TOT * 4): s.put("tell_all", k / 4, tom(86 if k % 4 else 98, H(.62 if k % 4 else .85), .3), .52, -.2 if k % 2 else .2)
    for bar in range(BARS): s.put("tell_all", bar * 4, ebass(28 + 12, 3.9 * s.beat, .5), .35)
    sp, garage = spring(), room(.55, 6500, .005, 1.1, 9)
    s.wet("isle_lead", sp, .55, 300); s.wet("isle_gtr", sp, .42, 300); s.wet("isle_perc", garage, .35); s.wet("isle_org", garage, .3)
    s.wet("chase_gtr", sp, .34, 350); s.wet("chase_gtr", garage, .12); s.wet("chase_org", garage, .25); s.wet("chase_chop", sp, .3, 400); s.wet("swim_kit", garage, .30, 120); s.wet("chase_tom", garage, .30, 80); s.wet("swim_bass", garage, .05); s.wet("tell_all", garage, .35, 60)
    s.squash("swim_kit", -16, 3.5, .012, .10, 2); s.squash("swim_bass", -16, 3, .012, .1, 1); s.squash("chase_gtr", -16, 2.5, .01, .12, 1.5)
    return s
MIX = {"isle_gtr": -26, "isle_bass": -24, "isle_perc": -28, "isle_org": -29, "isle_lead": -20, "swim_bass": -23, "swim_kit": -19.5, "chase_gtr": -17.5, "chase_org": -23.5, "chase_chop": -26, "chase_tom": -26, "tell_all": -20}  # each part's loudness, LUFS before the final trim

MASTER = [("hp", 50, .7), ("ls", 120, .7, -3), ("hs", 4500, .7, 6), ("pk", 1568, 2.5, -5), ("pk", 2700, .8, -4.5)]  # the last two make room for the wind-up warning
LEVEL = -17.5  # LUFS; at -16 it sat louder than the others

def stings():
    sp, g, o = spring(), room(.55, 6500), {}
    s = Song(BPM, 3)  # caught: the strings go slack, then one hopeful chord left hanging
    n = secs(.95); t = T(n)
    x = string(hz(64 - 19 * (t / .95) ** 1.4), n, [(i / 22.9, .8) for i in range(20)], 3, .8, .18, .13); s.put("x", 0, bq(np.tanh(1.6 * x), "hp", 110) * ramp(n, .001, .05), .6)
    for i in range(5): s.put("x", i * .33, tom([200, 160, 128, 100, 80][i], .8), .5, .4 - .2 * i)
    for i, m in enumerate((47, 54, 57, 63, 66, 69)): s.put("x", 3.4, twang(m, 1.7, .6, vib=.2, bend=.4), .34, -.2 + .08 * i, 0, i * .028)
    s.wet("x", sp, .45, 300); o["caught"] = s.stems["x"][:, :int(3.6 * SR)]
    s = Song(BPM, 3); [s.put("x", 0, twang(m, 2.2, .65, vib=.25, bend=.5), .32, -.2 + .1 * i, 0, i * .04) for i, m in enumerate((43, 50, 55, 59, 64, 69))]; s.put("x", 0, cymbal(.45, 1.6), .3); s.wet("x", sp, .5, 300); o["land"] = s.stems["x"][:, :int(3 * SR)]
    s = Song(BPM, 2); s.put("x", 0, cymbal(.95, 1.4), .5); s.put("x", 0, kick(1), .7); s.put("x", 0, snare(.95), .6); [s.put("x", .5 * i, twang(m, .3, .9), .5) for i, m in enumerate((71, 74, 76))]; s.wet("x", sp, .35, 300); o["perfect"] = s.stems["x"][:, :int(1.6 * SR)]
    s = Song(BPM, 2); n = secs(1.75); t = T(n); x = string(hz(40 + 24 * (t / 1.75) ** 1.5), n, [(i / 22.9, .5 + .012 * i) for i in range(39)], 3, .8, .18, .13); s.put("x", 0, bq(np.tanh(1.7 * x), "hp", 110) * ramp(n, .001, .03), .55)
    for i in range(9): s.put("x", 2.75 + i * .25, snare(.35 + .06 * i), .5)
    s.wet("x", sp, .4, 300); o["pickup"] = s.stems["x"]
    return o

PLAN = {"land": [0, 16, 8], "tag": 3.1}
