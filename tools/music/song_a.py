"""A. THE BAND PLAYS ON: the island's music. A tropical lounge act (nylon guitar, vibraphone, marimba, upright bass, hand
percussion, someone whistling) that refuses to notice the sharks. 108 bpm, G major. Island = bossa, chase = the same
tune as a samba. The hook is "the shrug": up a sixth, then a chromatic slide back down."""
from mix import *
NAME, BPM, BARS = "The Band Plays On", 108, 32
V = {"G": [54, 57, 59, 62], "Em": [55, 59, 62, 66], "A": [55, 61, 66, 71], "Am": [55, 60, 64, 71], "D": [54, 60, 64, 71], "Bm": [57, 62, 66, 69], "E": [56, 62, 65, 71], "C": [52, 59, 62, 67], "F": [51, 57, 62, 67], "G6": [55, 59, 64, 69], "Db": [56, 59, 65, 68]}
R = {"G": 43, "Em": 40, "A": 45, "Am": 45, "D": 38, "Bm": 47, "E": 40, "C": 48, "F": 41, "G6": 43, "Db": 38}
A1 = [["G"], ["G"], ["Em"], ["A"], ["Am"], ["D"], ["Bm", "E"], ["Am", "D"]]
A2 = A1[:6] + [["G6"], ["Am", "D"]]
B1 = [["C"], ["F"], ["Bm"], ["E"], ["Am"], ["D"], ["G6", "E"], ["Am", "D"]]
CH = A1 + A2 + B1 + A2
MA = [(0, 74, .5), (.5, 83, 1.5), (2, 82, .5), (2.5, 81, .75), (3.25, 76, 1.5), (5, 74, .5), (5.5, 76, .5), (6, 79, .5), (6.5, 76, 1.25),
      (8, 74, .5), (8.5, 81, 1.5), (10, 80, .5), (10.5, 79, .75), (11.25, 76, 1.5), (13, 73, .5), (13.5, 76, .5), (14, 79, .5), (14.5, 78, 1.25),
      (16, 72, .5), (16.5, 79, 1), (17.5, 78, .5), (18, 76, .5), (18.5, 72, .75), (19.25, 69, .6), (20, 71, .5), (20.5, 72, .5), (21, 76, .5), (21.5, 78, .5), (22, 81, 1), (23, 78, .9)]
END1 = [(24, 78, .75), (24.75, 74, .75), (25.5, 71, .5), (26, 68, .75), (26.75, 71, .5), (27.25, 74, .25), (27.5, 77, .5), (28, 76, 1.5), (30, 74, .5), (30.5, 72, .5), (31, 71, .5), (31.5, 69, .5)]
END2 = [(24, 83, 1), (25, 82, .5), (25.5, 81, .5), (26, 79, 1.75), (28.5, 74, .5), (29, 76, .5), (29.5, 79, 1.0), (31, 78, .5), (31.5, 76, .5)]
MB = [(0, 76, 1.5), (1.5, 79, .5), (2, 83, 1.9), (4, 81, 1.5), (5.5, 79, .5), (6, 75, 1.9), (8, 74, 1.5), (9.5, 78, .5), (10, 81, 1.9), (12, 80, 1.5), (13.5, 77, .5), (14, 74, 1.9),
      (16, 72, .5), (16.5, 76, .5), (17, 79, 1), (18, 76, .5), (18.5, 79, .5), (19, 83, 1), (20, 81, 1.5), (21.5, 78, .5), (22, 76, 1), (23, 72, 1), (24, 71, .5), (24.5, 74, .5), (25, 76, .5), (25.5, 83, 1), (26.5, 82, .5), (27, 80, .9), (28, 79, 1.5), (30, 78, .5), (30.5, 76, .5), (31, 74, .5), (31.5, 72, .5)]
TUNE = MA + END1 + [(b + 32, m, d) for b, m, d in MA + END2] + [(b + 64, m, d) for b, m, d in MB] + [(b + 96, m, d) for b, m, d in MA + END2]

def chord_at(b):
    c = CH[int(b // 4) % BARS]; return c[0] if len(c) == 1 or b % 4 < 2 else c[1]

def build():
    s = Song(BPM, BARS, swing=0.10); r = s.r; H = lambda v, j=.08: float(np.clip(v * r.uniform(1 - j, 1 + j), .05, 1))
    TOT = BARS * 4
    # --- the island: bossa, whistled --------------------------------------------------------------------------------
    for bar in range(BARS):
        b0 = bar * 4
        for h in ([0, 1, 2.5] if bar % 2 == 0 else [.5, 2, 3]):
            for i, m in enumerate(V[chord_at(b0 + h)]): s.put("isle_gtr", b0 + h, nylon(m, .8 * s.beat, H(.5 + .06 * i)), .42, -.25, .002, i * .009)
        for h, d, five in ((0, 1.4, 0), (1.5, .45, 1), (2, 1.4, 1 if len(CH[bar]) == 1 else 0), (3.5, .45, 0)):
            c = chord_at(b0 + h); m = R[c] + (0 if not five else (7 if R[c] < 41 else -5))
            if h == 3.5: m = R[chord_at((b0 + 4) % TOT)]
            s.put("isle_bass", b0 + h, upright(m, d * s.beat, H(.7 if h in (0, 2) else .5)), .62)
        for h in ([0, 1.5, 3] if bar % 2 == 0 else [1, 2.5]): s.put("isle_perc", b0 + h, rim(H(.45)), .32, .3)
        for k in range(8): s.put("isle_perc", b0 + k / 2, shaker(H(.55 if k % 2 else .32), .09), .30, -.45)
        for h, hi, v in ((.5, 1, .3), (1.75, 1, .28), (2, 0, .42), (3, 1, .3), (3.5, 0, .5), (3.75, 0, .3)):
            if r.random() < .8: s.put("isle_perc", b0 + h, bongo(hi, H(v), .05), .38, .5)
        if bar % 8 == 7: s.put("isle_perc", b0 + 2, triangle(.5), .5, .6)
    sec = lambda notes: [(b * s.beat, m, d * s.beat) for b, m, d in notes]
    def phrase(notes, voice):  # a whistler breathes: split where there's a gap
        out, cur = [], [notes[0]]
        for n in notes[1:]:
            if n[0] - (cur[-1][0] + cur[-1][2]) > .2: out.append(cur); cur = []
            cur.append(n)
        for p in out + [cur]: voice(p)
    whist = [n for n in TUNE if n[0] < 32 or 96 <= n[0]]; vib = [n for n in TUNE if 32 <= n[0] < 96]
    phrase(whist, lambda p: s.put("isle_lead", p[0][0], whistle([((b - p[0][0]) * s.beat, m, d * s.beat) for b, m, d in p], .8), .55, .05, .003))
    for b, m, d in vib: s.put("isle_lead", b, vibes(m - 12, d * s.beat + .25, H(.75)), .55, .2)
    for b in range(0, TOT, 8):  # the vibes answer in the gaps
        if b < 32 or b >= 96:
            c = V[chord_at(b + 7)]
            for i, m in enumerate((c[1] + 12, c[2] + 12, c[3] + 12)): s.put("isle_lead", b + 6.75 + i * .25, vibes(m, .8, H(.4)), .4, .45)
    # --- the swim: guitar and bass move to samba ---------------------------------------------------------------------
    for bar in range(BARS):
        b0 = bar * 4
        for h in ([0, .75, 1.5, 2.25, 2.75, 3.5] if bar % 2 == 0 else [.25, 1, 1.5, 2.25, 3, 3.5]):
            for i, m in enumerate(V[chord_at(b0 + h)]): s.put("swim_gtr", b0 + h, nylon(m, .28 * s.beat, H(.62 + .05 * i), 1.8), .40, -.3, .002, i * .004)
        for h, d in ((0, .7), (.75, .25), (1, .7), (1.75, .25), (2, .7), (2.75, .25), (3, .7), (3.75, .25)):
            c = chord_at(b0 + h); m = R[c]; on = h % 1 == 0
            if h % 2 >= 1: m += 7 if m < 41 else -5
            if h == 3.75: m = R[chord_at((b0 + 4) % TOT)]
            s.put("swim_bass", b0 + h, upright(m, d * s.beat * .9, H(.85 if on else .55)), .64)
        CQ = [1, 0, .4, .9, 0, .5, 1, 0, .8, .4, 0, 1, .4, 0, .9, .4] if bar % 2 == 0 else [.8, .4, 0, 1, .4, 0, .9, .4, 0, 1, .5, 0, 1, 0, .8, .4]
        for k, v in enumerate(CQ):
            if v:
                c = V[chord_at(b0 + k / 4)]; notes = [c[1] + 12, c[2] + 12, c[3] + 12]
                for i, m in enumerate(notes if k % 4 != 3 else notes[::-1]): s.put("swim_cav", b0 + k / 4, eqs(nylon(m, (.2 if v > .7 else .07) * s.beat, H(v), 1), ("hp", 350, .7), ("hs", 3000, .7, 8)), .4, .5, .002, i * .006)
        for k in range(16): s.put("swim_perc", b0 + k / 4, shaker(H((.8, .35, .5, .42)[k % 4]), .055), .34, .4)
        for h, op in ((0, 0), (1, 1), (2, 0), (3, 1)): s.put("swim_perc", b0 + h, surdo(H(.85 if op else .5), 72 if op else 88, not op), .62)
    # --- the chase: a bateria turns up, the marimba panics ------------------------------------------------------------
    TB = [1, 0, 1, 0, 1, 1, 0, 1, 0, 1, 0, 1, 1, 0, 1, 0]
    for bar in range(BARS):
        b0 = bar * 4
        for k in range(16):
            if TB[k]: s.put("chase_perc", b0 + k / 4, tamborim(H(.75 if k % 4 else .9)), .22, .55)
            s.put("chase_perc", b0 + k / 4, snare(H((.42, .16, .2, .5)[k % 4]), 230, .07, 1.1), .30, -.15)
            if k in (3, 6, 11, 14): s.put("chase_perc", b0 + k / 4, conga("slap" if k % 8 == 3 else "hi", H(.55)), .32, -.55)
        for h, m in (((0, 79), (.5, 79), (1.25, 74), (2, 79), (2.75, 74), (3.25, 74)) if bar % 2 == 0 else ((.5, 74), (1, 74), (1.75, 79), (2.5, 79), (3, 74))): s.put("chase_perc", b0 + h, bell(m, H(.6)), .20, .7)
        if bar % 4 == 3: s.put("chase_perc", b0 + 2, cuica([(0, 60), (.09, 67), (.17, None), (.2, 62), (.29, 70), (.38, None), (.42, 60), (.52, 66), (.66, 57)], H(.8)), .40, -.4)
        if bar % 8 == 7:
            for i, k in enumerate((2, 2.25, 2.5, 2.75, 3, 3.25, 3.5, 3.75)): s.put("chase_perc", b0 + k, skin([260, 260, 215, 215, 180, 180, 150, 150][i], H(.6 + .04 * i), .2, .1, .3), .42, -.5 + i * .13)
        if bar % 8 == 0: s.put("chase_perc", b0, splash_cym(.6), .28, .3)
    # The same tune at the same speed, with chattering teeth: long notes shiver in sixteenths, gaps fill with a scurry.
    for i, (b, m, d) in enumerate(TUNE):
        k = max(1, int(round(d * 4)))
        for j in range(k):
            if j and (b + j / 4) % 1 == .75 and r.random() < .35: continue  # not a machine
            v = .95 if j == 0 else (.62 if j % 3 == 0 else .42); s.put("chase_lead", b + j / 4, marimba(m, H(v)), .60, .12)
            if j == 0: s.put("chase_lead", b, marimba(m - 12, H(.6)), .45, .12)
        nx = TUNE[(i + 1) % len(TUNE)][0] + (TOT if i + 1 == len(TUNE) else 0); g0 = b + k / 4
        if nx - g0 >= .75:
            c = V[chord_at(g0 % TOT)]; n = int((nx - g0) * 4)
            for j in range(n - 1): s.put("chase_lead", g0 + (j + 1) / 4, marimba(c[(3 - j) % 4] + (12 if j < 1 else 0), H(.55)), .40, .5)
    # --- the breque: samba's old trick of stopping dead. Only this is left while a shark winds up ----------------------
    for k in range(TOT * 4):
        s.put("tell_all", k / 4, eqs(marimba(38 if k % 2 else 50, H(.8 if k % 4 == 0 else .6)), ("lp", 620, .7), ("lp", 700, .7)), .42, -.1); s.put("tell_all", k / 4, shaker(H(.6), .05), .22, .3)
    small, plate = room(.45, 5200, .004, .8, 2), room(1.1, 6000, .016, 1.4, 5)
    for k, a, ir in (("isle_gtr", .30, small), ("isle_lead", .55, plate), ("isle_perc", .30, small), ("isle_bass", .08, small), ("swim_gtr", .22, small), ("swim_perc", .22, small), ("swim_cav", .25, small), ("chase_perc", .28, small), ("chase_lead", .30, small), ("tell_all", .35, small)): s.wet(k, ir, a)
    s.squash("chase_perc", -20, 3, .006, .09, 2.5); s.squash("swim_bass", -16, 3, .01, .12, 1.5); s.squash("isle_bass", -18, 2.5, .01, .15, 1)
    return s
MIX = {"isle_gtr": -24, "isle_bass": -25.5, "isle_perc": -28.5, "isle_lead": -22.5, "swim_gtr": -24, "swim_bass": -24, "swim_perc": -23, "swim_cav": -26, "chase_perc": -24.5, "chase_lead": -19, "tell_all": -21}  # each part's loudness, LUFS before the final trim

MASTER = [("hp", 50, .7), ("ls", 140, .7, -3.5), ("pk", 3000, .6, 3), ("hs", 6000, .7, 6)]

def stings():
    o = {}
    s = Song(BPM, 2)  # caught: the band trips over, then looks up, on the chord that wants to go home
    for i, m in enumerate((71, 70, 69, 68)): s.put("x", .0 + i * .25, marimba(m, .8), .6, .15); s.put("x", i * .25, marimba(m - 12, .7), .5, -.1)
    for i, m in enumerate([38] + V["D"]): s.put("x", 1.75, nylon(m, 1.9, .7) if m > 40 else upright(m, 1.8, .8), .5, -.2, 0, i * .03)
    s.put("x", 1.5, cuica([(0, 66), (.12, 72), (.3, 60)], .7), .35, .4); s.put("x", 2.75, vibes(76, 1.2, .6), .5, .3); s.put("x", 3.0, vibes(78, 1.6, .6), .5, .3)
    s.wet("x", room(.8), .35); o["caught"] = s.stems["x"][:, :int(3.6 * SR)]
    s = Song(BPM, 2); [s.put("x", i * .11, vibes(m, 1.6, .7), .5, .1 * i) for i, m in enumerate((67, 71, 74, 76, 81))]; s.put("x", 0, triangle(.6), .5, .5); s.wet("x", room(1.0), .4); o["land"] = s.stems["x"][:, :int(2.5 * SR)]
    s = Song(BPM, 2); s.put("x", 0, splash_cym(.9), .5); s.put("x", 0, conga("slap", .9), .7, -.4); [s.put("x", .25 * i, bell(m, .7), .3, .5) for i, m in enumerate((79, 83, 86))]; s.wet("x", room(.5), .3); o["perfect"] = s.stems["x"][:, :int(1.5 * SR)]
    s = Song(BPM, 1)  # the opening: a surprised pick-up into the first bar (it lasts exactly as long as the dive)
    for i in range(12): s.put("x", 1 + i * .25 * 3 / 4, skin(150 + 14 * i, .5 + .03 * i, .18, .1, .3), .6, -.4 + .07 * i)
    s.put("x", 0, cuica([(0, 60), (.13, 74), (.4, 55)], 1), .6); s.wet("x", room(.5), .3); o["pickup"] = s.stems["x"]
    return o

PLAN = {"land": [24, 8, 0], "tag": 3.1}
