"""B. BEACHCOMBER. One foley artist, a bucket of water and whatever washed up: coconuts, planks, bottles, shells, a spring."""
from kit import *
NAME, TITLE = "b", "Beachcomber"
PENT = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21]
try:  # recorded CC0 hand percussion (assets/third_party/LICENSES.md) where a real one beats a made one
    import sampler as P
    rec = lambda h, vel=.8, sec=.3, pitch=0.0: P.hit(h, vel, 1.0, sec, pitch).mean(0)
except Exception: P = None
def wood(pitch=0.0, vel=0.8): return rec(P.CV, vel, 0.12, pitch) if P else knock(1900 * 2 ** (pitch / 12), 0.02)
def splash_(i=0): return mix((0, splash(1.1, 1.0, 0.9)), (0.0, rec(P.TU, 0.9, 0.35, -4) if P else thup(90), 0.45), (0.14, drops(10, 0.4, 700, 2200, 1.0), 0.35))
def stroke(i=0): return scoop(1.1)
def sprint(i=0):  # a gallop on coconut halves, in water
    return mix(*[(t, clop(k * (1 + 0.03 * (i % 3))), g) for t, k, g in ((0, 0.92, 0.75), (0.085, 1.12, 0.6), (0.17, 0.92, 0.85), (0.255, 1.24, 1.0))], (0, swish(0.36, 500, 2200), 0.7), (0.17, drops(8, 0.2, 500, 1600), 0.3))
def arrive(kind="great_white", i=0):
    tk = lambda t, m, d, g=1.0: [(t, jug(m, d, 0.6, 0.9), 0.8 * g), (t, glass(m + 12, 0.16, 0.7), 0.22 * g)]
    if kind == "hammerhead": return mix(*tk(0, 79, 0.08), *tk(0.12, 74, 0.08), *tk(0.24, 79, 0.17))
    if kind == "tiger": n = secs(0.36); return mix((0, jug(74, 0.12, 0.9, 3.0)), (0.14, jug(81, 0.24, 0.9, 7.0, 0.5)), (0, body(ticks(np.linspace(30, 60, n), np.linspace(.4, .1, n), .2)), 0.5))
    return mix(*tk(0, 74, 0.11), *tk(0.17, 79, 0.24, 1.1))
def windup(dur, lock, i=0):
    """A plank being bent: it creaks faster and higher, then strains and rattles, about to let go."""
    n = secs(dur); t = T(n); u = np.minimum(1, t / lock); e = 0.45 + 0.55 * u; x = ticks(15 + 40 * u ** 1.6, e, 0.10)
    y = np.zeros(n)
    for k, (f, q, g) in enumerate(((820, 7, 1.0), (1400, 9, 1.1), (2300, 9, 0.7))): y += g * svf(x, f * (0.72 + 0.42 * u), q, 1)
    o = 3.4 * y; r = R(); s = 0.0
    while s < dur - 0.02:
        v = min(1, s / lock); c = bq(wood(-10 + 10 * v + r.uniform(-.4, .4), 0.6 + 0.4 * v), 'lp', 3400); o = add(o, s, c[: secs(0.05)] * ramp(min(len(c), secs(0.05)), .0003, .01), 0.30 + 0.35 * v); s += 0.098 - 0.058 * v
    return swell(np.tanh(1.6 * o[:n]), (0, .35), (lock, 1), (dur, .85)) * ramp(n, .001, .005)
def circle(dur, i=0):
    n = secs(dur); u = T(n) / dur; x = ticks(11 + 9 * np.sin(np.pi * 2 * u * dur / .42) ** 2, 0.5 + 0 * u, 0.25); return 2.5 * sum(g * bq(x, "bp", f, 9) for f, g in ((520, 1.0), (950, 1.0), (1600, .5))) * ramp(n, .03, .05)
def strike(i=0):
    """The ruler on the edge of the table, let go: brrrrrip, faster and faster, as it flies past."""
    d = 0.42; n = secs(d); t = T(n); f = 52 + 190 * (t / d) ** 1.5; x = ticks(f, np.exp(-t / 0.16), 0.02); y = body(x) * 1.9 + 0.55 * sweep(f * 2) * np.exp(-t / 0.13)
    return mix((0, wood(-9, 1.0), 0.9), (0, y), (0, swish(d, 700, 3200, 0.9, 0.3), 0.75))
def perfect(i=0): return mix((0, boing(62, 0.34, 15, 1.6, 1.2), 0.75), *[(0.05 + 0.055 * k, glass(m, 0.40 + 0.35 * (k == 3), 0.8), 0.42 + 0.06 * k) for k, m in enumerate((79, 83, 86, 91))])
def shell(step=0): m = 79 + PENT[step]; return mix((0, glass(m, 0.26, 1.1), 0.8), (0.028, glass(m + 12, 0.14, 0.6), 0.28))
def coconut(i=0): return mix((0, clop(0.9)), (0.09, clop(1.2), 0.9), (0.15, bubble(260, 1.4, 1.8), 0.7), (0.21, bubble(340, 1.4, 1.8), 0.7), (0.27, bubble(450, 1.4, 1.8), 0.7), (0.15, glass(86 if i % 2 else 83, 0.4, 0.5), 0.3))
def tube(i=0): return mix((0, clop(0.7)), (0.09, clop(0.85)), (0.18, clop(1.05)), (0.18, glass(86, .35, .5), .25))
def tubepop(i=0): return mix((0, slap(0.012, 300, 7000), 1.6), (0, rec(P.TU, 1.0, .4, 0) if P else thup(110), 0.9), (0.03, slide([(0, 91), (0.42, 67)], .5, .8), 0.45), (0.05, hiss(0.15, 1500, 6000), 0.5))
def island(i=0):  # two steps on the boards, then the bottles hum: safe
    return mix((0, knock(300, 0.05, 0.6, 1.0), 0.9), (0.13, knock(360, 0.05, 0.6, 1.0), 0.8), (0.0, spray(0.35, 350, 1800, 0.6), 0.4), *[(0.22 + 0.05 * k, jug(m, 0.62 - 0.05 * k, 0.55, 0.8), 0.42) for k, m in enumerate((67, 74, 79, 83))])
def caught(i=0): return mix((0, clop(0.7), 1.0), (0.0, crunch(24, 0.08), 0.55), (0.0, knock(150, 0.05), 0.7), (0.06, slide([(0, 86), (0.24, 62)], .15, .5), 0.55), (0.31, bubble(240, 1.8, 1.8), 1.0), (0.40, bubble(180, 2.4, 1.6), 1.0))
def sting(i=0): return mix((0, boing(79, 0.26, 38, 2.5, 1.5), 0.8), (0, glass(97, 0.12, 1.0), 0.35), (0.0, wood(5, .9), 0.4))
def horn(i=0): return mix((0, np.tanh(2 * jug(67, 0.15, 0.7, 1.5))), (0, np.tanh(2 * jug(71, 0.15, 0.5, 1.5)), .8), (0.2, np.tanh(2 * jug(67, 0.28, 0.7, 1.5))), (0.2, np.tanh(2 * jug(71, 0.28, 0.5, 1.5)), .8))
def motor(i=0): n = secs(0.9); u = T(n) / .9; return body(ticks(44 + 40 * u, np.sin(np.pi * u) ** 1.2, 0.06)) * 1.5 + 0.6 * swish(0.9, 300, 1100)
def hop(i=0): return mix((0, clop(1.0)), (0.07, clop(1.3)))
def leap(i=0): return mix((0, slide([(0, 67), (0.36, 84)], .3, .3), 0.6), (0, swish(0.4, 500, 1800), 0.5))
def tap(i=0): return clop(1.5)
