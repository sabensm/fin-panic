"""A. POOL TOYS. Everything is a cheap inflatable: the shark, the swimmer, the sea."""
from kit import *
NAME, TITLE = "a", "Pool Toys"
PENT = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21]
def toy(m0, m1, d, vel=1.0, arc=3.0, rough=0.2):
    """One squeeze of a bath toy: the pitch jumps up with the squeeze and sags as it lets go."""
    n = secs(d); u = T(n) / d; m = m0 + (m1 - m0) * u + arc * np.sin(np.pi * np.minimum(1, u * 1.25)) ** 0.8; return squeak(hz(m), vel * np.minimum(1, u / 0.06) * (1 - u) ** 0.45, rough)
def honk(m, d, rasp=1.0):
    """The big toy: a bulb horn with a reed in it. Low and round, so only the wind-up ever squeals."""
    n = secs(d); u = T(n) / d; f = hz(m + 1.2 * np.sin(np.pi * np.minimum(1, u * 1.6)) - 1.5 * u ** 3); x = osc(f, 0.9, 0.22); return np.tanh(1.5 * sum(g * bq(x, "bp", b, 3) for b, g in ((560, 1.0), (1050, 0.9), (1900, 0.35 * rasp)))) * np.minimum(1, u / 0.05) * (1 - u) ** 0.35
def splash_(i=0): return mix((0, thup(250 + 18 * (i % 3), 0.07, 0.8, 0.8), 0.6), (0.004, splash(0.9, 1.5, 0.8), 0.95), (0.10, bubble(430, 0.5, 1.6), 0.45), (0.17, bubble(610, 0.5, 1.6), 0.35), (0.24, bubble(820, 0.5, 1.6), 0.25))
def stroke(i=0): return mix((0, scoop(0.9), 1.0), (0.008, thup(260 + R().uniform(-25, 25), 0.022, 0.3, 0.1), 0.22))
def sprint(i=0):
    n = secs(0.34); u = T(n) / 0.34; return mix((0, flutter(16 + 16 * u, np.sin(np.pi * u ** 0.7), 0.3, 200, 1500), 0.7), (0, swish(0.34, 500, 2400), 0.8), *[(0.02 + 0.085 * k - 0.006 * k * k, thup(200 + 34 * k + 6 * (i % 3), 0.03, 0.5, 0.2), 0.5) for k in range(4)])
def arrive(kind="great_white", i=0):
    if kind == "hammerhead": return mix((0, honk(74, 0.10)), (0.13, honk(67, 0.10)), (0.26, honk(74, 0.18)))
    if kind == "tiger": return mix((0, honk(62, 0.20, 1.6)), (0.17, honk(69, 0.26, 1.6)))
    return mix((0, honk(67, 0.14)), (0.19, honk(74, 0.26)))
def windup(dur, lock, i=0):
    """A balloon being twisted: squeaks that climb and crowd together, then one held, trembling, about to go."""
    o = np.zeros(1); t = 0.0; r = R()
    while t < lock - 0.012:
        u = t / lock; d = 0.082 - 0.040 * u; m = 81 + 12 * u + r.uniform(-.5, .5); o = add(o, t, toy(m, m + 2.5, d, 0.65 + 0.4 * u, 1.5, 0.35)); t += d + 0.012 - 0.008 * u
    d = max(dur - t, 0.05); n = secs(d); x = squeak(hz(94.5 + 0.55 * np.sin(2 * np.pi * 24 * T(n)) + 1.0 * T(n) / d), (0.62 + 0.30 * np.sin(2 * np.pi * 24 * T(n))), 0.15); return add(o, t, x * ramp(n, .004, .006))[: secs(dur)] * ramp(min(len(add(o, t, x)), secs(dur)), .001, .006)
def circle(dur, i=0):  # the tiger going round: slow rubs
    o = np.zeros(1)
    for k in range(int(dur / 0.21)): o = add(o, k * 0.21, toy(76 + 1.2 * k, 78 + 1.2 * k, 0.09, 0.6, 1.0, 0.7))
    return o
def strike(i=0):
    """Let go: the neck of the balloon flaps as it shoots past."""
    d = 0.46; n = secs(d); t = T(n); f = 210 * np.exp(-t / 0.33) + 38; return mix((0, pop(520, 0.02, 0.8, 0.6), 0.7), (0.004, flutter(f, np.minimum(1, t / 0.008) * (1 - t / d) ** 0.7, 0.55, 260, 3400), 1.0), (0, swish(d, 2600, 500, 1.0, 0.18), 0.9))
def perfect(i=0): return mix((0, boing(67, 0.22, 26, 2.0, 1.3), 0.7), (0.0, pop(1900, 0.006, 0.2, 0.8), 0.5), *[(0.07 + 0.062 * k, pop(float(hz(m)), 0.045 + 0.05 * (k == 3), 0.55, 0.12), 0.75 + 0.1 * k) for k, m in enumerate((86, 91, 95, 98))])
def shell(step=0): f = float(hz(79 + PENT[step])); return mix((0, pop(f, 0.045, 0.5, 0.15)), (0.0, pop(f * 2, 0.022, 0.5, 0.0), 0.35), (0.045, bubble(f * 1.5, 0.25, 2.0), 0.22))
def coconut(i=0): return mix((0, thup(190, 0.06, 0.9)), (0.03, bubble(300, 1.6, 1.8), 0.8), (0.11, pop(988, 0.05, 0.6), 0.75), (0.185, pop(1319 if i % 2 else 1175, 0.065, 0.6), 0.85))
def tube(i=0): return mix((0, thup(300, 0.05, 0.4)), (0.10, thup(400, 0.05, 0.4)), (0.20, thup(600, 0.07, 0.4)), (0.0, hiss(0.07, 1000, 4000, .03), 0.4), (0.20, pop(1175, .06, .5), .5))
def tubepop(i=0): n = secs(0.55); u = T(n) / .55; return mix((0, slap(0.012, 300, 7000), 1.6), (0, thup(260, 0.06, 1.4), 0.9), (0.05, flutter(170 - 105 * u, (1 - u) ** 0.8, 0.5, 260, 3000), 0.75))
def island(i=0): return mix((0, thup(230, 0.08, 0.5), 0.7), (0.02, hiss(0.16, 900, 4200, 0.03), 0.45), (0.05, boing(62, 0.42, 9, 1.0, 0.8), 0.8), (0.29, boing(67, 0.40, 10, 0.8, 0.9), 0.6), *[(0.10 + 0.085 * k, pop(float(hz(m)), 0.07, 0.35, 0.08), 0.5) for k, m in enumerate((79, 83, 86, 91))])
def caught(i=0): return mix((0, clop(0.8), 0.7), (0.0, thup(210, 0.08, 1.2), 0.9), (0.02, honk(74, 0.10), 0.7), (0.05, flutter(np.linspace(190, 60, secs(.28)), np.linspace(1, 0, secs(.28)) ** .6, .5), 1.0), (0.36, bubble(300, 2.2, 1.5), 0.9), (0.46, pop(420, 0.04, 1.1, 0.2), 0.5))
def sting(i=0): return mix((0, pop(1500, 0.008, 0.3, 0.9), 0.8), (0.0, boing(74, 0.30, 34, 3.0, 1.4), 1.0))
def horn(i=0): return mix((0, honk(59, 0.14, 2)), (0.0, honk(62, 0.14, 2)), (0.19, honk(59, 0.28, 2)), (0.19, honk(62, 0.28, 2)))
def motor(i=0): n = secs(0.9); u = T(n) / .9; return flutter(46 + 40 * u, np.sin(np.pi * u) ** 1.2, 0.5, 300, 2200)
def hop(i=0): return mix((0, thup(330, .04, .4)), (0.07, thup(480, .05, .4)))
def leap(i=0): return mix((0, boing(60, 0.35, 12, 1.0, 0.8), 0.8), (0, swish(0.4, 500, 1800), 0.6))
def tap(i=0): return pop(900, 0.02, 0.4, 0.2)
