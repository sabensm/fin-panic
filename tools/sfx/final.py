"""The game's sound effects: Beachcomber (Mike's pick, 2026-12-22), the whole set.
python3 tools/sfx/final.py [names]  ->  assets/audio/sfx/<name>_<take>.wav, mono, already at their level (play them at 0 dB)
Then `godot --headless --path . --import`. scripts/feel.gd lists how many takes each has; feel_test.gd checks they agree.
RULE: creaking wood belongs to the wind-ups and the Tiger's circling. Nothing else may creak (brief: "own their job")."""
import glob, wave
import dir_b as B
from dir_b import *
from show import loud, limit, LEVEL, CAP
DEST = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio/sfx")
bottles = lambda notes, gap, d=0.12, br=0.6, at=0.0: [(at + gap * k, jug(m, d, br, 0.8), 0.6) for k, m in enumerate(notes)]
taps = lambda notes, gap, d=0.35, at=0.0, g=0.5: [(at + gap * k, glass(m, d, 0.8), g) for k, m in enumerate(notes)]
var = lambda i: 1 + 0.05 * ((i * 2) % 5 - 2)  # -10% .. +10%, a different one for each take

def windup(dur, i):  # as in the demo, less of its shrill top (it was the spikiest sound of the four directions)
    x = B.windup(dur, dur - 0.25, i); x = bq(bq(x, "hs", 2300, .707, -5.0), "hp", 110); return np.tanh(1.5 * x / np.abs(x).max())
def loop(make, d, over):
    """d seconds that join up: the end is faded across the start."""
    x = make(d + over); n, k = secs(d), secs(over); u = np.linspace(0, 1, k); o = x[:n].copy(); o[:k] = o[:k] * np.sqrt(u) + x[n:n + k] * np.sqrt(1 - u); return o
def circle(d):
    """The Tiger swinging wide: a loose plank rocking, clack-clack, quicker then slower, twice a second."""
    o = zeros(d); t = 0.0; r = R()
    while t < d - 0.03: u = np.sin(np.pi * t / 0.42) ** 2; k = bq(wood(-12 + 4 * u + r.uniform(-.3, .3), 0.6), "lp", 3000)[: secs(.07)]; o = add(o, t, k * ramp(len(k), .0003, .02), (0.5 + 0.5 * u) * r.uniform(.8, 1)); o = add(o, t, knock(360 + 140 * u, .02, .3, 1.0)[: secs(.07)], .25 + .2 * u); t += 0.105 - 0.045 * u
    return np.tanh(1.5 * o[: secs(d)])
def waves(d):
    """Small waves on sand: three swells, each a slow hush in and a fizz out."""
    n = secs(d); t = T(n); o = 0.10 * band(noise(n), 300, 1500)
    for at, g in ((0.2, 1.0), (2.5, .7), (4.4, .9)):
        e = np.where(t < at, 0, np.where(t < at + 0.9, ((t - at) / 0.9) ** 1.6, np.exp(-(t - at - 0.9) / 0.55))); o += g * e * svf(noise(n), 500 + 900 * e, 0.6, 0)
        o = add(o, at + 0.8, drops(14, 1.0, 600, 2000, 1.3), 0.10 * g)[:n]
    return o
def arrive_bull(): return mix(*[(t, jug(m, d, 0.9, 1.6), 0.8) for t, m, d in ((0, 67, .07), (.11, 67, .07), (.22, 67, .07), (.33, 71, .2))], *[(t, clop(.7), .5) for t in (0, .11, .22, .33)])
def miss(i): return mix((0, swish(0.22, 1800, 500, 0.9, 0.2), 0.7), (0.05, splash(0.55 * var(i), 1.1, 0.7), 0.7))
def slurp(i): n = secs(0.13); u = T(n) / .13; return mix((0, svf(noise(n), 500 * 5.0 ** u, 5, 1) * np.sin(np.pi * u) ** .6, 0.8), (0.0, slide([(0, 62 + 3 * i), (0.12, 80 + 3 * i)], .3, .5), 0.35), (0.11, bubble(420 + 90 * i, 1.6, 1.4), 0.9))
def burp(i):  # a big bottle emptying: glugs that slow down, and one last small one
    d = 0.46 + .06 * i; n = secs(d); u = T(n) / d
    return mix((0, flutter(np.interp(u, [0, .25, 1], [62, 88, 40]) * var(i), np.sin(np.pi * u ** .6) ** .5, 0.45, 110, 1500), 1.0), (0.0, jug(50, d, .8, 1.0, .1), 0.4), (d + .03, bubble(260, 1.4, 1.6), .7), (d + .11, bubble(380, 1.4, 1.6), .5))
def nut(i): return mix((0, clop(1.15 * var(i)), 0.8), (0.06, bubble(420 * var(i), 1.2, 1.6), 0.7))
def ink(): return mix((0, clop(0.8)), (0.05, bubble(520, .5, 1.5), 0.8), (0.07, spray(0.22, 300, 1500, 0.9), 0.9), (0.14, bubble(330, .5, 1.5), .9), (0.24, bubble(230, .5, 1.6), 1.0))  # goes down: glug
def surfboard(): return mix((0, knock(330, .05, .6, 1.0), 0.9), (0.08, swish(0.5, 500, 3200, 0.9, 0.7), 0.9), *taps((79, 83, 86, 91), 0.07, 0.4, 0.12, 0.45))
def close(i): return mix((0, boing(67 + 4 * (i % 2), 0.28, 13, 1.8, 0.9), 0.8), (0.0, drops(6, .2, 600, 1800), .3))
def goodbye(): return mix(*bottles((79, 74, 67), 0.13, 0.10, 0.7))
def bonk(i): return mix((0, clop(0.62 * var(i)), 1.0), (0, knock(260, 0.05, 0.6, 1.0), 0.8), (0.04, boing(62, 0.3, 17, 2.2, 1.0), 0.45), (0.02, splash(.4), .3))
def boathit(): return mix((0, knock(210, 0.07, 0.8, 1.2), 1.0), (0, clop(.55), .9), (0.03, splash(1.0), 0.8), (0.08, boing(59, 0.42, 14, 2.2, 1.0), 0.5))
def motor():  # putt-putt: bubbles and a hollow can, no wood
    o = zeros(1.0); t = 0.0; k = 0
    while t < 0.95: u = t / 0.95; o = add(o, t, thup(150 + 70 * u, 0.022, 0.3, 0.5), np.sin(np.pi * min(1, u + .08)) ** 1.1); t += 0.070 - 0.028 * u; k += 1
    return mix((0, o), (0, swish(1.0, 350, 1000), 0.45))
def haha(i): return mix((0, clop(0.75 * var(i)), 0.9), *bottles(((74, 79, 74, 79), (79, 74, 79, 83))[i % 2], 0.085, 0.05, 0.5, 0.1), (0.05, drops(8, .3, 500, 1600), .3))
def rope(i): return mix((0, thup(210 * var(i), 0.05, 0.5, 0.5), 0.9), (0.02, boing(55 + i, 0.24, 20, 1.0, 0.6), 0.5), (0.03, drops(5, .15, 500, 1500), .3))
def net(): return mix(*[(0.045 * k, thup(240 + 45 * k, 0.03, 0.4, 0.8), 0.7) for k in range(4)], (0.18, boing(57, 0.34, 12, 2.0, 0.7), 0.7), (0, swish(.3, 900, 2200), .4))
def netfree(): return mix((0, slap(0.02, 500, 5000), 0.9), (0.02, crunch(12, 0.12, 700, 2600), 0.5), (0.05, splash(.5), .5), (0.10, glass(86, .3), .35), (0.17, glass(91, .35), .4))
def whirl(): n = secs(1.05); t = T(n); return mix((0, slide([(0, 67), (0.18, 79), (0.36, 68), (0.52, 80), (0.67, 69), (0.80, 81), (1.0, 72)], .5, .2), 0.5), (0, svf(noise(n), 700 + 450 * np.sin(2 * np.pi * 3.2 * t), 1.4, 1) * ramp(n, .05, .25), 0.8), (0.1, drops(18, .9, 350, 1500, 1.0), .4))
def low(): return mix((0, jug(74, 0.13, 1.6, 2.0), 0.7), (0.2, jug(71, 0.22, 1.8, 2.5), 0.7))            # two tired breaths across a bottle
def tired(): return mix((0, slide([(0, 79), (0.12, 78), (0.62, 62)], 0.9, 0.5), 0.7), (0.5, bubble(300, .4, 1.4), .8), (0.6, bubble(220, .4, 1.4), .8))
def puff(i): return mix((0, hiss(0.05, 500, 2600, 0.012), 0.9), (0, jug(62 + 2 * i, 0.09, 2.0, 3.0), 0.5))
def megtell():  # the sea draws back: water running away downwards, big jugs under it
    n = secs(1.9); t = T(n); u = t / 1.9; e = np.minimum(1, t / .25) * (1 - u) ** .6
    return mix((0, svf(noise(n), 2200 * (0.16 ** u), 0.8, 0) * e, 0.8), (0.0, jug(55, 0.75, 0.9, 1.0, .1), 0.8), (0.0, jug(62, 0.75, 0.9, 1.0, .1), 0.6), (0.9, jug(50, 0.8, 0.9, 1.0, .1), 0.8), (0.9, jug(57, 0.8, 0.9, 1.0, .1), 0.6), (0.2, drops(30, 1.5, 260, 900, .8), .5))
def megwave(): n = secs(2.5); t = T(n); u = t / 2.5; return mix((0, svf(noise(n), 350 * (7.0 ** u), 0.7, 0) * (0.15 + 0.85 * u ** 1.5) * ramp(n, .08, .15)), (0.3, drops(60, 2.1, 350, 1600, .6), .5))
def megnow(): return mix(*[(0.15 * k, mix((0, jug(m, 0.09 + .1 * (k == 2), .6, 1.0), .7), (0, glass(m + 12, .2), .35), (0, clop(1.0 + .15 * k), .6)), .8 + .1 * k) for k, m in enumerate((79, 83, 86))])
def ride(): return mix((0, swish(0.9, 500, 3000, 0.8, 0.5), 0.8), *taps((79, 83, 86, 91, 95), 0.075, 0.45, 0.05), (0.05, slide([(0, 67), (0.5, 86)], .3, .3), 0.35))
def swamped(): return mix((0, splash(1.7, 1.2, 1.0, 60)), (0.1, plunge(150, 0.25, 1.4), 0.6), *[(0.55 + .1 * k, bubble(f, .6, 1.6), .7) for k, f in enumerate((330, 260, 200))])
def best(): return mix(*bottles((67, 71, 74), 0.11, 0.09, 0.5), (0.33, jug(79, 0.42, 0.4, 0.8, .15), .6), (0.33, jug(83, 0.42, 0.4, 0.8, .15), .45), *taps((91, 95, 98, 103), 0.06, 0.5, 0.36, 0.35), *[(0.11 * k, clop(.9 + .1 * k), .5) for k in range(4)])
def goal(): return mix((0, clop(.95), .6), *taps((79, 86, 91), 0.09, 0.5, 0.0, 0.6), (0.18, jug(79, 0.22, 0.4), .35))
def pour(n_, over, lo=0): r = R(); return [(over * (k / n_) ** 0.8, glass(79 + PENT[int(r.integers(lo, 10))], 0.16, 1.2), r.uniform(.2, .5)) for k in range(n_)]
def bank(): return mix(*pour(16, 0.6), (0.6, clop(.8), .7), (0.66, glass(91, .45), .5))
def buy(): return mix(*pour(8, 0.28), (0.30, clop(0.8), 0.8), *taps((79, 83, 86, 91), 0.06, 0.45, 0.36, 0.5), (0.36, jug(67, .3, .4), .4))
def wear(): return mix((0, swish(0.16, 900, 2600, 0.8, 0.4), 0.8), (0.10, thup(280, 0.03, 0.4, 0.4), 0.7), (0.12, clop(1.25), .5))
def tap(i): return clop(1.4 * var(i))
def wake(): return mix((0, slide([(0, 74), (0.13, 86), (0.2, 85)], .3, .6), 0.6), (0.02, clop(1.3), .7), (0.22, knock(420, .03, .5, 1.0), .6))
def snip(): return mix((0, clop(1.7), 0.9), (0.055, clop(2.0), 0.8), (0.0, knock(900, .02, .4, 1.0), .5))
def bray(): return mix((0, swish(0.20, 900, 3400, 0.9, 0.5), 0.9), (0.16, slide([(0, 67), (0.09, 75)], .5, .4), .55), (0.29, slide([(0, 71), (0.05, 72), (0.26, 58)], .5, .5), .7))  # whisk, and a penguin's hee-haw
def flop(): return mix((0, thup(150, .07, .6, .8), 1.0), (0, slap(0.03, 300, 2600), .7), (0.03, boing(57, .30, 14, 2.0, .8), .55), (0.09, slide([(0, 74), (0.05, 79), (0.17, 69)], .4, .5), .4))  # a belly full of iguana, and its squeak
def meow(): return mix((0, thup(170, .05, .5, .7), .8), (0, slap(0.03, 400, 3000), .7), (0.10, slide([(0, 71), (0.07, 79), (0.16, 80), (0.34, 72)], .5, .6), .55), (0.24, slide([(0, 76), (0.06, 83), (0.22, 75)], .4, .5), .35))  # a wet fish, and two of the nine
def slurpoff(): return mix((0, slurp(0), 1.0), (0.30, thup(190, .05, .5, .7), .7), (0.38, clop(1.2), .5), (0.46, clop(1.4), .5), (0.54, clop(1.6), .45))  # the last of the coconut, then tiptoe
def whee(): return mix((0, swish(0.36, 700, 3800, 0.9, 0.6), .8), (0.02, slide([(0, 72), (0.16, 84), (0.34, 86)], .5, .5), .5), (0.36, thup(120, .08, .7, .8), 1.0), (0.38, boing(55, .30, 14, 2.0, .8), .6))  # down the slide; a very full rubber ring
def shake(): return mix(*[(0.055 * i, swish(0.05, 900 + 260 * (i % 2), 3600, 0.9, 0.5), .9 - .05 * i) for i in range(9)], (0.0, slap(0.03, 300, 2600), .5), (0.50, slide([(0, 55), (0.04, 60), (0.10, 52)], .5, .7), .8))  # a wet coat, and one happy woof
def topple(): return mix(*[(0.052 * i, clop(.8 + .16 * i), .8) for i in range(5)], (0.27, thup(150, .07, .6, .8), .9), (0.33, slide([(0, 74), (0.05, 70), (0.12, 77), (0.2, 69)], .4, .5), .45))  # five flamingos, one after the other
def junkup(): return mix((0, bubble(200, 1.0, 1.4), 1.0), (0.07, bubble(290, 1.0, 1.5), .8), (0.12, clop(.7), .8), (0.12, splash(.45), .5))

# name: (takes, level in LUFS for its loudest 0.1 s, maker(take)). Levels follow the brief's who-wins order.
ALL = dict(
    splash=(3, LEVEL["splash"], B.splash_), stroke=(8, LEVEL["stroke"], B.stroke), sprint=(4, LEVEL["sprint"], B.sprint),
    arrive_great_white=(1, -12, lambda i: B.arrive()), arrive_hammerhead=(1, -12, lambda i: B.arrive("hammerhead")), arrive_tiger=(1, -12, lambda i: B.arrive("tiger")), arrive_bull=(1, -12, lambda i: arrive_bull()),
    windup_great_white=(4, -12, lambda i: windup(.65, i)), windup_hammerhead=(4, -12, lambda i: windup(.45, i)), windup_tiger=(2, -12, lambda i: windup(.55, i)), windup_bull=(2, -12, lambda i: windup(.90, i)),
    circle=(1, LEVEL["circle"], lambda i: loop(circle, 1.68, .03)), strike=(4, LEVEL["strike"], B.strike), miss=(4, -18, miss), junkup=(1, -17, lambda i: junkup()),
    nut=(3, -17, nut), coconut=(2, LEVEL["coconut"], B.coconut), tube=(1, LEVEL["tube"], B.tube), ink=(1, -14, lambda i: ink()), surfboard=(1, -14, lambda i: surfboard()),
    perfect=(2, LEVEL["perfect"], B.perfect), close=(2, -15, close), island=(1, LEVEL["island"], B.island), goodbye=(1, -18, lambda i: goodbye()),
    slurp=(2, -14, slurp), burp=(2, -11, burp), caught=(3, LEVEL["caught"], B.caught), sting=(2, LEVEL["sting"], B.sting), bonk=(2, -12.5, bonk), tubepop=(1, LEVEL["tubepop"], B.tubepop), horn=(1, LEVEL["horn"], B.horn), motor=(1, LEVEL["motor"], lambda i: motor()), boathit=(1, -11, lambda i: boathit()),
    haha=(2, -15, haha), rope=(2, -16, rope), net=(1, -13, lambda i: net()), netfree=(1, -14, lambda i: netfree()), whirl=(1, -13.5, lambda i: whirl()),
    low=(1, -14, lambda i: low()), tired=(1, -13, lambda i: tired()), puff=(2, -18, puff),
    megtell=(1, -12, lambda i: megtell()), megwave=(1, -13, lambda i: megwave()), megnow=(1, -11, lambda i: megnow()), ride=(1, -12.5, lambda i: ride()), swamped=(1, -11, lambda i: swamped()),
    best=(1, -13, lambda i: best()), goal=(1, -14, lambda i: goal()), bank=(1, -16, lambda i: bank()), buy=(1, -14, lambda i: buy()), wear=(1, -17, lambda i: wear()), tap=(3, LEVEL["tap"], tap),
    bray=(1, -14, lambda i: bray()), flop=(1, -14, lambda i: flop()), meow=(1, -14, lambda i: meow()), slurpoff=(1, -14, lambda i: slurpoff()), whee=(1, -14, lambda i: whee()), shake=(1, -14, lambda i: shake()), topple=(1, -14, lambda i: topple()), snip=(1, -14, lambda i: snip()), wake=(1, -15, lambda i: wake()), hop=(1, LEVEL["hop"], B.hop), leap=(1, LEVEL["leap"], B.leap), waves=(1, -30, lambda i: loop(waves, 6.4, .5)),
    **{f"shell_{s}": (1, LEVEL["shell"], (lambda s: lambda i: B.shell(s))(s)) for s in range(10)})
LOOPS = ("circle", "waves"); FIXED = ("windup",) + LOOPS  # fixed length: never trimmed
def build(k, i):
    seed(1000 + 37 * i + sum(map(ord, k))); _, lv, f = ALL[k]; x = np.asarray(f(i), float)
    if not k.startswith(FIXED): x = tidy(x)
    elif k in LOOPS: x = x - x.mean()
    else: x = bq(x, "lp", 9500) * ramp(len(x), .001, .005)
    for _ in range(3):
        x = x * 10 ** ((lv - loud(x)) / 20)
        if np.abs(x).max() <= CAP: break
        x = limit(np.array([x, x]), CAP)[0]
    return x
if __name__ == "__main__":
    os.makedirs(DEST, exist_ok=True); keep = set(); total = 0
    only = sys.argv[1:]  # some names: makes just those and leaves the rest alone (the ones with recorded wood need the samples)
    for k, (n, lv, _) in ALL.items():
        for i in range(n):
            p = f"{DEST}/{k}_{i}.wav"; keep.add(os.path.abspath(p))
            if only and k not in only: continue
            x = build(k, i); total += len(x) / SR
            assert np.isfinite(x).all() and np.abs(x).max() < .6, k
            with wave.open(p, "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).round().astype("<i2").tobytes())
            if i == 0: print(f"{k:20} x{n} {len(x) / SR:5.2f} s  {loud(x):6.1f} (wanted {lv})  peak {20 * np.log10(np.abs(x).max()):5.1f}")
            q = p + ".import"
            if not os.path.exists(q): open(q, "w").write('[remap]\n\nimporter="wav"\ntype="AudioStreamWAV"\n\n[params]\n\nforce/8_bit=false\nforce/mono=false\nforce/max_rate=false\nforce/max_rate_hz=44100\nedit/trim=false\nedit/normalize=false\nedit/loop_mode=%d\nedit/loop_begin=0\nedit/loop_end=-1\ncompress/mode=2\n' % (2 if k in LOOPS else 1))
    for p in glob.glob(DEST + "/*.wav"):
        if os.path.abspath(p) not in keep: os.remove(p); os.path.exists(p + ".import") and os.remove(p + ".import")
    print(len(keep), "files,", round(total, 1), "s")
