"""Parts the sound-effect directions are built from: water, rubber, wood, lips and voice. Mono, 44.1 kHz, all made in code
(tools/music/synth.py for the basics). Bubbles follow Minnaert: a bubble rings at about 3 / radius(m) Hz and rises in
pitch as it nears the surface, which is most of what makes water sound like water."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../music"))
import numpy as np
import synth as S
from synth import SR, bq, svf, osc, T, secs, ramp, hz, noise, modal

def seed(k): S.rng = np.random.default_rng(k); return S.rng
def R(): return S.rng
def zeros(s): return np.zeros(secs(s))
def add(o, at, x, g=1.0):
    """Lays x into o at a time (s), growing o if it has to."""
    a = max(0, int(at * SR)); n = a + len(x)
    if n > len(o): o = np.concatenate([o, np.zeros(n - len(o))])
    o[a:n] += g * x; return o
def mix(*parts):
    o = np.zeros(1)
    for p in parts: o = add(o, *p)
    return o
def curve(n, *pts):
    """Values through (time s, value) points, one per sample."""
    return np.interp(T(n), [p[0] for p in pts], [p[1] for p in pts])
def env(n, a, d, hold=0.0): t = T(n); return np.minimum(1, t / max(a, 1e-4)) * np.where(t < a + hold, 1, np.exp(-(t - a - hold) / d))
def sweep(f, ph=0.0): return np.sin(2 * np.pi * np.cumsum(f) / SR + ph)
def band(x, lo, hi): return bq(bq(x, "hp", lo), "lp", hi)
def swell(x, *pts):
    """Evens a sound out, then gives it the loudness curve asked for: (time, 0..1) points."""
    w = secs(0.03); r = np.sqrt(np.convolve(x ** 2, np.ones(w) / w, "same")) + 0.05 * np.sqrt(np.mean(x ** 2)); return x / r * curve(len(x), *pts)
def tidy(x, lo=70, hi=9500, tail=0.02):
    """No rumble a phone can't play, no fizz, no click at either end; silence cut off the back."""
    x = bq(bq(np.asarray(x, float), "hp", lo), "lp", hi); k = np.nonzero(np.abs(x) > 0.0012 * np.abs(x).max())[0]; x = x[: min(len(x), k[-1] + secs(0.01))]
    return x * ramp(len(x), 0.0008, min(tail, len(x) / SR / 3))

# --- water ---------------------------------------------------------------------------------------------------------
def bubble(f, rise=0.1, ring=1.0):
    r = 3.0 / f; d = (0.13 / r + 0.0072 * r ** -1.5) / ring; n = secs(min(0.35, 6.5 / d)); t = T(n)
    return sweep(f * (1 + rise * d * t)) * np.exp(-d * t) * np.minimum(1, t / 0.0006)
def drops(n, over, lo, hi, tail=2.0, rise=0.1, ring=1.0):
    """n small bubbles, thick at the start and thinning out."""
    o = zeros(over); r = R()
    for _ in range(n): o = add(o, over * r.random() ** tail * 0.95, bubble(lo * (hi / lo) ** r.random(), rise * r.uniform(0.5, 1.6), ring), r.uniform(0.15, 1.0) ** 1.5)
    return o
def spray(d, lo=900, hi=7000, grain=0.5):
    """Hiss of water in the air: noise broken into specks, its top fading first."""
    n = secs(d * 4); t = T(n); x = noise(n); g = np.abs(bq(noise(n), "lp", 90)); g = g / g.max(); x = x * (1 - grain + grain * 2.2 * g)
    c = lo + (hi - lo) * np.exp(-t / (d * 0.8)); return bq(svf(x, c, 0.7, 0), "hp", lo * 0.5) * np.minimum(1, t / 0.006) * np.exp(-t / d) * 0.5
def plunge(f=190, d=0.12, up=1.9): n = secs(d * 4); t = T(n); return sweep(f * (0.8 + (up - 0.8) * (t / (d * 4)) ** 0.7)) * np.exp(-t / d) * np.minimum(1, t / 0.012)
def slap(d=0.02, lo=350, hi=3500): n = secs(d * 6); return band(noise(n), lo, hi) * np.exp(-T(n) / d) * np.minimum(1, T(n) / 0.0012)
def splash(size=1.0, wet=1.0, hiss=1.0, n=46):
    return mix((0, slap(0.016 + 0.012 * size), 0.9), (0.004, spray(0.10 + 0.09 * size, 800, 6500), 0.75 * hiss), (0.012, plunge(230 / size, 0.10 * size), 0.75), (0.03, drops(int(n * size), 0.55 * size, 420, 2600, 1.8), 0.34 * wet), (0.09, spray(0.16 * size, 500, 2600, 0.9), 0.28 * hiss))
def scoop(k=1.0):
    """One arm going in: a little water, no hiss."""
    r = R(); return mix((0, slap(0.010, 300, 1800), 0.35), (0.0, spray(0.045 * k, 500, 2600, 0.8), 0.5), (0.02, drops(int(r.integers(5, 9)), 0.14, 380, 1300, 1.2), 0.5))
def swish(d, f0, f1, q=1.1, peak=0.6):
    n = secs(d); u = T(n) / d; c = f0 * (f1 / f0) ** u; e = np.where(u < peak, (u / peak) ** 1.8, ((1 - u) / (1 - peak)).clip(0) ** 1.4); return svf(noise(n), c, q, 1) * e

# --- rubber and air ------------------------------------------------------------------------------------------------
def squeak(f, e, rough=0.25, body=(820, 1650, 2700), breath=0.06):
    """Rubber catching and slipping: f = pitch per sample, e = loudness per sample. Resonates in a hollow toy."""
    n = len(f); j = bq(noise(n), "lp", 60); j = j / (np.abs(j).max() + 1e-9); f = f * (1 + 0.035 * rough * j); x = osc(f, 0.35, 0.3) * (1 - rough * 0.6 * np.abs(bq(noise(n), "lp", 140)) * 6 % 1.0 * rough)
    y = 0.25 * bq(x, "lp", 2500) + sum(g * bq(x, "bp", b, 3.2) for b, g in zip(body, (0.9, 0.8, 0.45))) + breath * band(noise(n), 1500, 6000)
    return np.tanh(1.4 * y * e) * np.minimum(1, T(n) / 0.003)
def thup(f=170, d=0.09, bend=0.45, skin=0.3):
    """A palm on an inner tube: a hollow, soft thump with a little rubber ring."""
    n = secs(d * 6); t = T(n); p = f * (1 + bend * np.exp(-t / 0.018)); x = sweep(p) + 0.45 * sweep(p * 2.02) * np.exp(-t / (d * 0.5)) + 0.25 * sweep(p * 3.1) * np.exp(-t / (d * 0.3))
    return np.tanh(1.3 * (x * np.exp(-t / d) + skin * bq(noise(n), "bp", 900, 1) * np.exp(-t / 0.007))) * np.minimum(1, t / 0.0015)
def pop(f, d=0.03, up=0.7, snap=0.25):
    """A cork, a cheek, a bubble: a very short note that jumps up."""
    n = secs(d * 7); t = T(n); x = sweep(f * (1 + up * (1 - np.exp(-t / 0.012)) - up)) * np.exp(-t / d) * np.minimum(1, t / 0.001); return x + snap * bq(noise(n), "bp", min(9000, 3.2 * f), 1.2) * np.exp(-t / 0.0025)
def flutter(f, e, wet=0.35, lo=250, hi=2600):
    """Air through a loose neck (a let-go balloon, lips): puffs f times a second."""
    n = len(f); r = R(); jit = bq(noise(n), "lp", 25); f = f * (1 + 0.10 * jit / (np.abs(jit).max() + 1e-9)); p = np.cumsum(f) / SR % 1; g = np.exp(-p * 4.2) * np.minimum(1, p / 0.05)
    x = osc(f, 0.8, 0.25) * 0.5 + noise(n) * g * wet; return np.tanh(1.5 * (bq(bq(x, "hp", lo), "lp", hi) + 0.6 * bq(x * g, "bp", 1100, 1.2)) * e)
def boing(m, d=0.5, wob=11.0, depth=1.1, bright=1.0):
    """Stretched rubber or a spring let go: a twang whose mouth opens and shuts."""
    n = secs(d); t = T(n); f = hz(m + depth * np.sin(2 * np.pi * wob * t * (1 - 0.25 * t / d)) * np.exp(-t / (d * 0.45)) + 2.0 * np.exp(-t / 0.02)); x = osc(f, 0.2, 0.4)
    c = 500 + 1900 * bright * (0.5 + 0.5 * np.cos(2 * np.pi * wob * t)) * np.exp(-t / (d * 0.5)); return (0.55 * svf(x, c, 4, 1) + 0.5 * sweep(f)) * np.exp(-t / (d * 0.28)) * np.minimum(1, t / 0.002)

# --- wood, shell, glass --------------------------------------------------------------------------------------------
def knock(f, d=0.05, hard=1.0, hollow=0.7):
    n = secs(d * 6 + 0.02); t = T(n); r = R(); x = modal(f, [1, 2.57 + r.uniform(-.05, .05), 4.4, 6.9], [1, 0.5 * hard, 0.3 * hard, 0.15 * hard], [d * 5, d * 2.6, d * 1.6, d], n)
    return x + hollow * bq(noise(n), "bp", f * 1.1, 5) * np.exp(-t / (d * 0.6)) * 0.8 + 0.4 * hard * bq(noise(n), "bp", 3200, 0.9) * np.exp(-t / 0.002)
def clop(k=1.0): return knock(620 * k, 0.026, 0.8, 1.4) + 0.5 * np.pad(knock(980 * k, 0.018, 0.4, 0.8), (0, 10000))[: len(knock(620 * k, 0.026))]
def body(x, res=((330, 7, 1.0), (610, 9, 0.9), (1150, 10, 0.8), (1900, 9, 0.7), (3100, 7, 0.5))): return sum(g * bq(x, "bp", f, q) for f, q, g in res)
def ticks(f, e, jitter=0.0):
    """A click every cycle of f (per sample): wood creaking, a ratchet, a ruler against a table."""
    n = len(f); o = np.zeros(n); p = 0.0; r = R(); i = 0; ph = np.cumsum(f) / SR; k = 1
    while k < ph[-1]:
        i = int(np.searchsorted(ph, k)); m = min(n - i, 60); o[i:i + m] += e[i] * r.uniform(1 - 0.35, 1) * np.exp(-np.arange(m) / 9.0) * (1 if m else 0) * np.cos(np.arange(m) * 0.5); k += max(0.2, 1 + jitter * r.normal())
    return o
def glass(m, d=0.35, hard=1.0):
    """A bottle or a shell tapped: high, clear, a bit chalky."""
    f = float(hz(m)); n = secs(d * 1.6); return modal(f, [1, 2.32, 4.25, 6.63], [1, 0.42 * hard, 0.25 * hard, 0.10 * hard], [d, d * 0.55, d * 0.28, d * 0.12], n) + 0.35 * bq(noise(n), "bp", 5200, 0.9) * np.exp(-T(n) / 0.0022)
def jug(m, d, breath=0.5, scoop_=0.7, vib=0.0):
    """Someone blowing across a bottle."""
    n = secs(d + 0.08); t = T(n); f = hz(m - scoop_ * np.exp(-t / 0.035) + vib * np.sin(2 * np.pi * 6 * t)); e = np.minimum(1, t / 0.03) * np.where(t < d, 1, np.exp(-(t - d) / 0.022))
    ff = float(hz(m)); x = np.sin(2 * np.pi * np.cumsum(f) / SR); return (x + 0.22 * np.sin(6 * np.pi * np.cumsum(f) / SR) + 0.10 * np.sin(4 * np.pi * np.cumsum(f) / SR) + breath * (bq(noise(n), "bp", ff, 5) * 1.6 + 0.12 * band(noise(n), 900, 5000)) * (0.5 + 1.2 * np.exp(-t / 0.03))) * e
def slide(pts, breath=0.12, vib=0.25, d=None):
    """A slide whistle through (time, midi) points."""
    d = d or pts[-1][0]; n = secs(d); t = T(n); m = curve(n, *pts) + vib * np.sin(2 * np.pi * 7.5 * t); f = hz(m); x = sweep(f); e = np.minimum(1, t / 0.012) * np.minimum(1, (d - t).clip(0) / 0.03)
    return (x + 0.10 * np.sin(4 * np.pi * np.cumsum(f) / SR) + 0.13 * np.sin(6 * np.pi * np.cumsum(f) / SR) + breath * svf(noise(n), f, 4, 1) * 2) * e
def crunch(n_=26, over=0.10, lo=900, hi=4200):
    r = R(); o = zeros(over + 0.05)
    for _ in range(n_): f = lo * (hi / lo) ** r.random(); o = add(o, over * r.random() ** 1.5, bq(noise(secs(0.012)), "bp", f, 2.5) * np.exp(-T(secs(0.012)) / 0.003), r.uniform(0.3, 1.2))
    return o

# --- mouth ---------------------------------------------------------------------------------------------------------
V = {"a": (850, 1350, 2700, 3700), "o": (520, 900, 2600, 3500), "u": (370, 800, 2450, 3400), "i": (320, 2500, 3200, 3900), "e": (560, 2050, 2800, 3800), "y": (300, 2350, 3000, 3800), "w": (330, 680, 2400, 3300), "m": (270, 1100, 2300, 3300), "h": (600, 1500, 2700, 3700), "A": (720, 1100, 2600, 3500)}
def voice(d, pitch, vow, loud, breath=0.10, size=1.12, press=0.5, growl=0.0, vib=0.0, bw=1.0):
    """A cartoon throat. pitch: [(t, midi)], vow: [(t, vowel letter)], loud: [(t, 0..1)]. size > 1 = a smaller head."""
    n = secs(d); t = T(n); r = R(); jit = bq(noise(n), "lp", 12); jit = jit / (np.abs(jit).max() + 1e-9); sh = bq(noise(n), "lp", 45); sh = sh / (np.abs(sh).max() + 1e-9)
    m = curve(n, *pitch) + 0.22 * jit + vib * np.sin(2 * np.pi * 6.1 * t); f = hz(m); ph = np.cumsum(f) / SR % 1; oq = 0.62 - 0.18 * press
    g = np.where(ph < oq * 0.72, 0.5 - 0.5 * np.cos(np.pi * ph / (oq * 0.72)), np.where(ph < oq, np.cos(0.5 * np.pi * (ph - oq * 0.72) / (oq * 0.28)), 0.0))
    src = np.diff(g, prepend=g[0]) * SR / f / 6.0; src = bq(src, "lp", 5200) * (1 + 0.10 * sh); src += breath * noise(n) * (0.35 + 0.65 * g)
    if growl: src *= 1 - growl * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(f * 0.5) / SR))
    vt, vl = [p[0] for p in vow], [p[1] for p in vow]; o = np.zeros(n)
    for k, (g_, q) in enumerate(((1.0, 6.5), (0.75, 9.0), (0.42, 11.0), (0.25, 12.0))):
        c = np.interp(t, vt, [V[v][k] * size for v in vl]); k_ = np.ones(260) / 260; c = np.convolve(np.pad(c, 130, "edge"), k_, "same")[130:-130][:n]; o += (1 if k % 2 == 0 else -1) * g_ * svf(src, c, q / bw, 1)
    return np.tanh(1.2 * o * curve(n, *loud)) * ramp(n, 0.004, 0.012)
def lips(d, f, loud, tone=None, open_=1.0):
    """A raspberry: lips flapping f times a second; tone = a hummed pitch under it."""
    n = secs(d); f = curve(n, *f); e = curve(n, *loud); x = flutter(f, e, 0.8, 180, 2200 * open_)
    if tone: p = hz(curve(n, *tone)); q = np.cumsum(f) / SR % 1; x += 0.7 * bq(osc(p, 0.2), "lp", 1300) * e * np.exp(-q * 2.2)
    return x * ramp(n, 0.004, 0.02)
def hiss(d, lo, hi, a=0.01): n = secs(d * 4); return band(noise(n), lo, hi) * env(n, a, d)
