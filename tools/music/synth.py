"""Fin Panic's instruments, all made in code: no samples, nothing to license. numpy + clang, nothing else.
Every voice returns a mono float array at 44.1 kHz that starts on the note; mix.py places, pans and mixes them."""
import ctypes, os, subprocess
import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
_lib = os.path.join(HERE, "../out/music/core.dylib")
_src = os.path.join(HERE, "core.c")
if not os.path.exists(_lib) or os.path.getmtime(_lib) < os.path.getmtime(_src):
    os.makedirs(os.path.dirname(_lib), exist_ok=True)
    subprocess.check_call(["clang", "-O3", "-ffast-math", "-shared", "-o", _lib, _src])
C = ctypes.CDLL(_lib)
D, I, U = ctypes.c_double, ctypes.c_int, ctypes.c_uint32
def P(a): return a.ctypes.data_as(ctypes.POINTER(D))
def PI(a): return a.ctypes.data_as(ctypes.POINTER(I))
rng = np.random.default_rng(7)

def hz(m): return 440.0 * 2 ** ((np.asarray(m, float) - 69) / 12)
def T(n): return np.arange(n) / SR
def secs(s): return max(1, int(s * SR))
def ramp(n, a=0.002, r=0.01):
    e = np.ones(n); k = min(n, secs(a)); e[:k] *= np.linspace(0, 1, k); k = min(n, secs(r)); e[-k:] *= np.linspace(1, 0, k); return e

# --- filters -------------------------------------------------------------------------------------------------------
def bq(x, kind, f, q=0.707, db=0.0):
    x = np.array(x, float, order="C"); w = 2 * np.pi * f / SR; c, s = np.cos(w), np.sin(w); al = s / (2 * q); A = 10 ** (db / 40)
    if kind == "lp": b = ((1 - c) / 2, 1 - c, (1 - c) / 2); a = (1 + al, -2 * c, 1 - al)
    elif kind == "hp": b = ((1 + c) / 2, -(1 + c), (1 + c) / 2); a = (1 + al, -2 * c, 1 - al)
    elif kind == "bp": b = (al, 0, -al); a = (1 + al, -2 * c, 1 - al)
    elif kind == "pk": b = (1 + al * A, -2 * c, 1 - al * A); a = (1 + al / A, -2 * c, 1 - al / A)
    else:
        k = 2 * np.sqrt(A) * al; g = 1 if kind == "ls" else -1
        b = (A * ((A + 1) - g * (A - 1) * c + k), g * 2 * A * ((A - 1) - g * (A + 1) * c), A * ((A + 1) - g * (A - 1) * c - k))
        a = ((A + 1) + g * (A - 1) * c + k, -g * 2 * ((A - 1) + g * (A + 1) * c), (A + 1) + g * (A - 1) * c - k)
    C.biquad(P(x), I(len(x)), D(b[0] / a[0]), D(b[1] / a[0]), D(b[2] / a[0]), D(a[1] / a[0]), D(a[2] / a[0]))
    return x
def svf(x, cut, q, mode):
    x = np.array(x, float); cut = np.broadcast_to(np.asarray(cut, float), x.shape).copy(); C.svf(P(x), I(len(x)), P(cut), D(q), I(mode)); return x
def ladder(x, cut, res=1.0, drive=1.0):
    x = np.array(x, float); cut = np.broadcast_to(np.asarray(cut, float), x.shape).copy(); C.ladder(P(x), I(len(x)), P(cut), D(res), D(drive)); return x
def osc(f, shape=0.0, pw=0.5, ph=None):
    f = np.array(f, float); o = np.zeros(len(f)); C.osc(P(o), I(len(f)), P(f), D(shape), D(pw), D(rng.random() if ph is None else ph)); return o
def noise(n): return rng.standard_normal(n)
def conv(x, ir):
    n = len(x) + len(ir) - 1; m = 1 << (n - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)[:n]

# --- strings -------------------------------------------------------------------------------------------------------
def string(f, n, evs=((0.0, 1.0),), t60=3.0, bright=0.6, soft=0.5, pos=0.2, damp=None, damp_t60=0.12):
    f = np.broadcast_to(np.asarray(f, float), (n,)).copy(); o = np.zeros(n)
    et = np.array([secs(e[0]) - 1 for e in evs], dtype=np.int32); ev = np.array([e[1] for e in evs], float)
    C.pluck(P(o), I(n), P(f), PI(et), P(ev), I(len(et)), D(t60), D(bright), D(soft), D(pos), I(n if damp is None else secs(damp)), D(damp_t60), U(int(rng.integers(1, 2**31))))
    return o

def _body(f0s, gains, q=6):
    def go(x):
        y = x.copy()
        for f, g in zip(f0s, gains): y = y + g * bq(x, "bp", f, q)
        return y
    return go
_nylon_body = _body([102, 205, 268, 420, 640], [1.6, 1.8, 0.8, 0.8, 0.4], 5)
_bass_body = _body([62, 105, 190, 390], [0.9, 1.0, 0.7, 0.6], 3)

def nylon(m, dur, vel=0.8, t60=2.6):
    n = secs(dur + 0.25); x = string(hz(m), n, ((0, vel),), t60 * (60 / m) ** 0.7, 0.62, 0.62, 0.24 + 0.04 * rng.random(), dur, 0.09)
    x = bq(_nylon_body(x), "lp", 6500); k = secs(0.012)
    x[:k] += 0.05 * vel * bq(noise(k), "bp", 2400, 1.0) * np.linspace(1, 0, k)  # nail
    return x * ramp(n, 0.0005, 0.03) * 0.8

def upright(m, dur, vel=0.8, slide=0.0):
    n = secs(dur + 0.3); f = np.full(n, hz(m)); k = secs(0.07)
    if slide: f[:k] *= 2 ** (np.linspace(slide, 0, k) / 12)
    f *= 1 + 0.004 * np.exp(-T(n) / 0.05)  # the string pulled sharp at the pluck
    x = string(f, n, ((0, vel),), 2.2, 0.52, 0.66, 0.17, dur, 0.10)
    x = _bass_body(x); x = np.tanh(1.5 * x) / 1.5
    x = bq(bq(x, "lp", 3200), "pk", 850, 1.0, 4)
    return x * ramp(n, 0.001, 0.04) * 1.25

def ebass(m, dur, vel=0.8, slide=0.0, mute=False):
    """A picked electric bass with flat-wound strings."""
    n = secs(dur + 0.2); f = np.full(n, hz(m)); k = secs(0.08)
    if slide: f[:k] *= 2 ** (np.linspace(slide, 0, k) / 12)
    x = string(f, n, ((0, vel),), 0.35 if mute else 3.5, 0.6, 0.45, 0.12, dur, 0.06)
    x = np.tanh(2.2 * x) / 1.8
    return bq(bq(x, "lp", 3000), "pk", 750, 0.9, 5) * ramp(n, 0.001, 0.03)

def twang(m, dur, vel=0.85, slide=0.0, bend=0.0, vib=0.0, trem=0.0, mute=False, t60=3.2, scoop=0.0):
    """A single-coil surf guitar, straight into a clean amp. trem = pick strokes a second (0 = one pluck);
    slide: comes from that many semitones away; bend: whammy dip depth in semitones."""
    n = secs(dur + 0.5); t = T(n); s = np.zeros(n)
    if slide: s += slide * np.clip(1 - t / 0.11, 0, 1)
    if vib: s += vib * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.18) / 0.3, 0, 1)
    if bend: s -= bend * np.sin(np.pi * np.clip((t - dur * 0.25) / (dur * 0.6), 0, 1)) ** 2
    if scoop: s -= scoop * np.exp(-t / 0.05)
    f = hz(m) * 2 ** (s / 12); evs = [(0.0, vel)]
    if trem:
        k, i = 1.0 / trem, 1
        while i * k < dur - 0.02:
            evs.append((i * k + rng.normal(0, 0.002), vel * (0.92 if i % 2 else 0.74) * rng.uniform(0.9, 1.05) * min(1.0, 0.7 + 0.12 * i))); i += 1
    x = string(f, n, evs, 0.16 if mute else t60, 0.8 if not mute else 0.45, 0.18, 0.13, dur, 0.08)
    x = x - 0.55 * np.roll(x, int(SR / hz(m) * 0.21))  # bridge pickup position
    x = np.tanh(1.6 * x) / 1.4
    x = bq(bq(bq(x, "hp", 110), "pk", 2700, 0.9, 6), "lp", 6800)
    return x * ramp(n, 0.0005, 0.06) * 0.9

def uke(m, dur, vel=0.8): 
    n = secs(dur + 0.15); x = string(hz(m), n, ((0, vel),), 1.1, 0.6, 0.5, 0.3, dur, 0.06)
    return bq(_body([280, 470, 760], [1.5, 1.0, 0.5], 4)(x), "hp", 180) * ramp(n, 0.0005, 0.03) * 0.8

# --- mallets, metal and wood ---------------------------------------------------------------------------------------
def modal(f, ratios, amps, t60s, n, hard=1.0):
    t = T(n); o = np.zeros(n)
    for r, a, d in zip(ratios, amps, t60s):
        if f * r < 17000: o += a * np.exp(-6.91 * t / d) * np.sin(2 * np.pi * f * r * t + rng.uniform(0, 0.3))
    return o
def marimba(m, vel=0.8, ring=1.0):
    f = hz(m); d = 0.9 * (262 / f) ** 0.75 * ring; n = secs(min(2.0, d * 1.1 + 0.1))
    x = modal(f, [1, 3.93, 9.24], [1, 0.28 * vel, 0.10 * vel ** 2], [d, d * 0.28, d * 0.1], n)
    k = secs(0.018); x[:k] += 0.20 * vel * bq(noise(k), "bp", min(2200, 3 * f), 1.2) * np.linspace(1, 0, k) ** 2
    return x * vel * ramp(n, 0.0008, 0.05) * 0.8
def vibes(m, dur, vel=0.8, rate=5.6):
    f = hz(m); n = secs(dur + 0.5); t = T(n)
    x = modal(f, [1, 4.0, 10.1], [1, 0.16 * vel, 0.05 * vel ** 2], [4.5, 1.6, 0.35], n) * (1 - 0.32 * (0.5 + 0.5 * np.sin(2 * np.pi * rate * t + 1)))
    x *= np.where(t < dur, 1, np.exp(-(t - dur) / 0.09)); return x * vel * ramp(n, 0.0012, 0.05) * 0.62
def bell(m, vel=0.8, d=0.7):  # agogo / cowbell family
    f = hz(m); n = secs(d); return modal(f, [1, 1.483, 2.546, 3.71, 5.2], [1, 0.65, 0.4, 0.22, 0.12], [d * 0.5, d * 0.35, d * 0.2, d * 0.13, d * 0.08], n) * vel * ramp(n, 0.0005, 0.02) * 0.45
def cowbell(vel=0.8, f=562):
    n = secs(0.35); x = osc(np.full(n, f), 1, 0.5) + 0.8 * osc(np.full(n, f * 1.48), 1, 0.5)
    e = np.exp(-T(n) / 0.055) * 0.7 + 0.3 * np.exp(-T(n) / 0.012); return bq(bq(x, "bp", 1900, 1.1), "hp", 500) * e * vel * ramp(n, 0.0005, 0.02)
def clave(vel=0.8, f=2350): n = secs(0.12); return modal(f, [1, 2.7], [1, 0.2], [0.07, 0.02], n) * vel * ramp(n, 0.0004, 0.01) * 0.5
def triangle(vel=0.8, d=1.4, closed=False):
    d = 0.09 if closed else d; n = secs(d + 0.05); return modal(4100, [1, 1.62, 2.23, 2.9, 3.6], [0.5, 1, 0.8, 0.5, 0.3], [d, d * 0.9, d * 0.7, d * 0.5, d * 0.4], n) * vel * 0.16 * ramp(n, 0.0005, 0.02)

# --- hand percussion -----------------------------------------------------------------------------------------------
def skin(f, vel, d=0.22, bend=0.25, slap=0.0, tone=1.0):
    n = secs(d * 2.2 + 0.05); t = T(n); o = np.zeros(n)
    for r, a, k in ((1, 1.0, 1), (1.59, 0.45 * tone, 0.6), (2.14, 0.3 * tone, 0.45), (2.65, 0.16 * tone, 0.35), (3.16, 0.1 * tone, 0.3)):
        o += a * np.exp(-t / (d * k * 0.45)) * np.sin(2 * np.pi * np.cumsum(f * r * (1 + bend * np.exp(-t / 0.018))) / SR)
    m = secs(0.02 + 0.03 * slap); o[:m] += (0.25 + 0.9 * slap) * bq(noise(m), "bp", 1500 + 1700 * slap, 0.8) * np.exp(-T(m) / (0.004 + 0.007 * slap))
    return o * vel * ramp(n, 0.0006, 0.03) * 0.7
def bongo(hi, vel=0.8, slap=0.2): return skin(440 if hi else 300, vel, 0.13, 0.12, slap)
def conga(kind, vel=0.8):
    return {"lo": lambda: skin(168, vel, 0.34, 0.10, 0.05), "hi": lambda: skin(236, vel, 0.27, 0.10, 0.08), "slap": lambda: skin(270, vel, 0.08, 0.1, 1.0), "tip": lambda: skin(230, vel * 0.5, 0.05, 0.1, 0.35, 0.4)}[kind]()
def surdo(vel=0.8, f=66, mute=False): 
    x = skin(f, vel, 0.16 if mute else 0.6, 0.18, 0.0, 0.8); return np.tanh(1.7 * x) / 1.2
def tamborim(vel=0.8): return skin(520, vel, 0.07, 0.05, 0.75, 0.8)
def shaker(vel=0.8, d=0.07, f=6200, late=0.35):
    n = secs(d + 0.03); t = T(n); e = np.where(t < d * late, (t / (d * late)) ** 2, np.exp(-(t - d * late) / (d * 0.28)))
    return bq(bq(noise(n), "bp", f, 0.9), "hp", 2800) * e * vel * 0.5
def guiro(vel=0.8, d=0.22, up=True):
    n = secs(d + 0.05); t = T(n); f = np.linspace(70, 130, n) if up else np.linspace(130, 80, n); g = np.maximum(0, np.sin(2 * np.pi * np.cumsum(f) / SR)) ** 6
    return bq(noise(n), "bp", 3300, 1.4) * g * np.minimum(1, (d + 0.02 - t).clip(0) / 0.05) * vel * 1.3
def cuica(pts, vel=0.8):
    """The laughing friction drum. pts: [(time, midi), ...] glided through, silent where midi is None."""
    d = pts[-1][0] + 0.12; n = secs(d); t = T(n); tt = [p[0] for p in pts if p[1]]; mm = [p[1] for p in pts if p[1]]
    f = hz(np.interp(t, tt, mm) + 0.25 * np.sin(2 * np.pi * 27 * t)); x = osc(f, 0.55, 0.32) + 0.15 * noise(n)
    x = sum(g * bq(x, "bp", fc, 3) for fc, g in ((640, 1.0), (1150, 0.8), (2300, 0.25))); e = np.zeros(n)
    for i in range(len(pts) - 1):
        if pts[i][1]:
            a, b = secs(pts[i][0]) - 1, secs(pts[i + 1][0]); w = b - a; e[a:b] = np.sin(np.pi * np.linspace(0, 1, w) ** 0.6)[: len(e[a:b])]
    return x * e * vel * 0.7
def clap(vel=0.8, d=0.13):
    n = secs(0.35); t = T(n); e = np.zeros(n)
    for o in (0, 0.009, 0.019, 0.028): k = secs(o + rng.uniform(0, 0.002)); e[k:] = np.maximum(e[k:], np.exp(-T(n - k) / (0.005 if o < 0.028 else d * 0.35)))
    return (bq(noise(n), "bp", 1250, 1.1) + 0.45 * bq(noise(n), "bp", 2600, 1.0)) * e * vel * 1.1
def snap(vel=0.8): n = secs(0.12); return (bq(noise(n), "bp", 2300, 2.5) * np.exp(-T(n) / 0.011) * 1.6 + 0.3 * modal(1750, [1], [1], [0.05], n)) * vel * ramp(n, 0.0005, 0.01)

# --- drum kit ------------------------------------------------------------------------------------------------------
def kick(vel=0.9, f=52, d=0.32, click=0.5, punch=3.2):
    n = secs(d * 2); t = T(n); x = np.sin(2 * np.pi * np.cumsum(f * (1 + punch * np.exp(-t / 0.016) + 0.35 * np.exp(-t / 0.07))) / SR) * np.exp(-t / (d * 0.42))
    k = secs(0.012); x[:k] += click * bq(noise(k), "bp", 3000, 0.8) * np.linspace(1, 0, k) ** 2
    return np.tanh(1.8 * x * vel) / 1.25 * ramp(n, 0.0008, 0.04)
def snare(vel=0.8, f=192, d=0.17, wires=1.0, bright=1.0):
    n = secs(0.5); t = T(n); x = 0.75 * np.sin(2 * np.pi * np.cumsum(f * (1 + 0.5 * np.exp(-t / 0.012))) / SR) * np.exp(-t / 0.055) + 0.4 * np.sin(2 * np.pi * f * 1.72 * t) * np.exp(-t / 0.038) + 0.2 * np.sin(2 * np.pi * f * 2.6 * t) * np.exp(-t / 0.02)
    w = bq(bq(noise(n), "hp", 1300), "lp", 7000 + 3500 * bright * vel) * (0.65 * np.exp(-t / (d * 0.42)) + 0.35 * np.exp(-t / 0.018))
    k = secs(0.006); x[:k] += 0.5 * noise(k) * np.linspace(1, 0, k)
    return np.tanh(1.5 * (x + 0.62 * wires * w) * vel) * ramp(n, 0.0004, 0.06) * 0.85
def rim(vel=0.8): n = secs(0.12); return (modal(1680, [1, 0.32, 1.53], [1, 0.8, 0.4], [0.05, 0.06, 0.03], n) + 0.3 * bq(noise(n), "bp", 3500, 1) * np.exp(-T(n) / 0.003)) * vel * 0.6 * ramp(n, 0.0004, 0.02)
def tom(f, vel=0.8, d=0.42): return np.tanh(1.5 * skin(f, vel * 1.25, d, 0.28, 0.12, 0.7))
_cr = rng.random((3, 260))
def cymbal(vel=0.8, d=1.6, lo=420, hi=15000, stick=0.3, seed=0):
    n = secs(d * 1.25); t = T(n); fs = lo * (hi / lo) ** np.sort(_cr[seed]); o = np.zeros(n)
    for i, f in enumerate(fs[::2]): o += np.exp(-t / (d * 0.36 * (1.5 - f / hi))) * np.sin(2 * np.pi * f * t + i * 2.4) * (0.5 + 0.5 * _cr[(seed + 1) % 3][i])
    o = o / 11 * np.minimum(1, t / 0.004 + 0.3) + 0.5 * bq(noise(n), "hp", 5000) * np.exp(-t / (d * 0.2))
    k = secs(0.01); o[:k] += stick * bq(noise(k), "hp", 3000) * np.linspace(1, 0, k)
    return bq(o, "hp", 380) * vel * 0.42 * ramp(n, 0.0005, 0.1)
def hat(vel=0.8, open_=0.0):
    d = 0.035 + 0.3 * open_; n = secs(d * 5 + 0.02); t = T(n); x = sum(osc(np.full(n, f), 1, 0.5) for f in (4130, 5210, 6290, 7450, 8620, 3370)) / 6
    return bq(0.7 * bq(x, "hp", 7000) + 0.55 * noise(n), "hp", 7200, 0.9) * np.exp(-t / d) * vel * 0.36 * ramp(n, 0.0005, 0.01)
def ride(vel=0.8, bell_=False): 
    x = cymbal(vel * 0.45, 1.3, 600, 13000, 0.8, 1); y = modal(2900 if not bell_ else 1450, [1, 1.41, 2.07], [1, 0.7, 0.4], [0.35, 0.25, 0.2], len(x)) * vel * (0.10 if not bell_ else 0.3); return x + y
def splash_cym(vel=0.8): return cymbal(vel, 0.6, 700, 15000, 0.4, 2)

# --- keys, wind and voices -----------------------------------------------------------------------------------------
def organ(m, dur, vel=0.7, vib=0.10, click=0.25, reeds=(1.0, 0.7, 0.45, 0.3)):
    """A transistor combo organ: buzzy reed tabs at 8', 4', 2' and a fifth."""
    n = secs(dur + 0.03); t = T(n); f = hz(m + vib * np.sin(2 * np.pi * 6.3 * t + 0.5)); x = np.zeros(n)
    for k, (r, g) in enumerate(zip((1, 2, 4, 3), reeds)): x += g * osc(f * r, 0.8, 0.28 + 0.06 * k, 0.1 * k)
    x = bq(bq(bq(x, "hp", 220), "pk", 1700, 1.0, 5), "lp", 5200); k = secs(0.006); x[:k] += click * noise(k) * np.linspace(1, 0, k)
    return x * vel * ramp(n, 0.004, 0.022) * 0.22
def rhodes(m, dur, vel=0.7):
    n = secs(dur + 0.25); t = T(n); f = hz(m); c = 2 * np.pi * f * t
    x = np.sin(c + (1.1 * vel) * np.exp(-t / 0.35) * np.sin(c) + 0.35 * vel * np.exp(-t / 0.05) * np.sin(14 * c)) * np.exp(-t / (1.7 * (60 / m) ** 1.2))
    return x * np.where(t < dur, 1, np.exp(-(t - dur) / 0.05)) * vel * ramp(n, 0.002, 0.03) * 0.55
def clav(m, dur, vel=0.8, wah=None):
    n = secs(dur + 0.06); x = string(hz(m), n, ((0, vel),), 1.6, 0.85, 0.12, 0.10, dur, 0.03); x = x - 0.7 * np.roll(x, int(SR / hz(m) * 0.35)); x = np.tanh(2 * x)
    x = bq(x, "hp", 220)
    if wah is not None: x = 0.35 * x + 1.4 * svf(x, 420 + 2100 * wah * (0.4 + 0.6 * np.exp(-T(n) / 0.09)), 3.2, 1)
    return x * ramp(n, 0.0005, 0.02) * 0.6
def rubber(m, dur, vel=0.85, slide=0.0, slide_t=0.07, wow=1.0, end=0.0):
    """The rubber bass: saw and square through a ladder that opens and shuts on each note."""
    n = secs(dur + 0.05); t = T(n); s = slide * np.clip(1 - t / slide_t, 0, 1) + end * np.clip((t - dur * 0.55) / (dur * 0.45), 0, 1); f = hz(m + s)
    x = 0.6 * osc(f, 0, ph=0) + 0.5 * osc(f * 1.003, 1, 0.42, 0.2) + 0.55 * np.sin(2 * np.pi * np.cumsum(f) / SR)
    c = 130 + (1500 * wow * vel) * (np.exp(-t / 0.11) * (1 - np.exp(-t / 0.010))) * 1.25 + 170 * vel
    x = ladder(x, c, 2.5, 1.3); g = bq(bq(np.tanh(6 * x), "hp", 480), "lp", 3500); return (np.tanh(1.8 * x) + 0.45 * wow * g) * vel * ramp(n, 0.003, 0.03) * 0.8
def pad(ms, dur, vel=0.5, cut=1400, a=0.25, r=0.5):
    n = secs(dur + r); t = T(n); L = np.zeros(n)
    for m in ms:
        for d in (-0.07, 0.0, 0.08): L += osc(np.full(n, hz(m + d)), 0)
    L = ladder(L / (3 * len(ms)), cut * (1 + 0.15 * np.sin(2 * np.pi * 0.3 * t)), 0.5, 1.0); return L * np.minimum(1, t / a) * np.where(t < dur, 1, np.exp(-(t - dur) / (r * 0.25))) * vel * ramp(n, 0.001, 0.05)
def strings(ms, dur, vel=0.6, fall=0.0, bright=1.0):
    """A disco string section: many slightly late, slightly out saws."""
    n = secs(dur + 0.22); t = T(n); o = np.zeros(n)
    for m in ms:
        for k in range(5):
            s = rng.normal(0, 0.06) + 0.10 * np.sin(2 * np.pi * rng.uniform(5.2, 6.4) * t + rng.uniform(0, 6)) * np.minimum(1, t / 0.2) - fall * np.clip((t - dur * 0.6) / (dur * 0.4), 0, 1.2) - 0.5 * np.exp(-t / 0.03)
            o += osc(hz(m + s), 0)
    o = bq(bq(bq(o / (5 * len(ms)), "hp", 300), "pk", 2600, 0.8, 3), "lp", 7500 * bright); return o * np.minimum(1, t / 0.03) * np.where(t < dur, 1, np.exp(-(t - dur) / 0.06)) * vel * ramp(n, 0.001, 0.03) * 1.1
VOW = {"o": (450, 800, 2450), "a": (760, 1180, 2550), "e": (480, 1850, 2550), "i": (300, 2250, 2950), "u": (320, 720, 2300), "w": (290, 610, 2200), "y": (270, 2300, 3000), "m": (250, 1000, 2100)}
def talk(m, dur, vow="wa", vel=0.8, slide=0.0, vib=0.25, slide_t=0.08, end=0.0):
    """A talk box: a synth line played through a mouth that moves from vowel to vowel."""
    n = secs(dur + 0.06); t = T(n); s = slide * np.clip(1 - t / slide_t, 0, 1) + vib * np.sin(2 * np.pi * 5.6 * t) * np.clip((t - 0.2) / 0.25, 0, 1) + end * np.clip((t - dur * 0.6) / (dur * 0.4), 0, 1)
    x = osc(hz(m + s), 0.35, 0.3) + 0.12 * noise(n); x = np.tanh(1.5 * x); k = len(vow); o = np.zeros(n)
    at = [0.0] if k == 1 else [0.0] + [0.07 + (dur - 0.07) * (i / (k - 1)) ** 0.8 * 0.75 for i in range(1, k)]
    for j, (q, g) in enumerate(((6, 1.0), (9, 0.85), (10, 0.4))): o += g * svf(x, np.interp(t, at, [VOW[v][j] for v in vow]), q, 1)
    return bq(o + 0.06 * x, "hp", 160) * vel * ramp(n, 0.012, 0.045) * 1.15
def whistle(notes, vel=0.7):
    """Someone whistling a tune: notes = [(time, midi, length), ...] joined with little slides, breath and vibrato."""
    d = notes[-1][0] + notes[-1][2] + 0.15; n = secs(d); t = T(n); m = np.zeros(n); e = np.zeros(n); prev = None
    for i, (a, p, l) in enumerate(notes):
        i0, i1 = secs(a) - 1, min(n, secs(a + l)); w = i1 - i0; x = T(w)
        join = prev is not None and a - prev[1] < 0.03
        g = (prev[0] - p) * np.exp(-x / 0.022) if join else -1.1 * np.exp(-x / 0.03)
        m[i0:] = p; m[i0:i1] = p + g + 0.28 * np.sin(2 * np.pi * 5.4 * x) * np.clip((x - 0.22) / 0.3, 0, 1) + rng.normal(0, 0.04)
        env = np.minimum(1, x / (0.012 if join else 0.035)) * (0.82 + 0.18 * np.exp(-x / 0.25)); env *= np.minimum(1, (x[-1] - x) / 0.04 + (0.55 if i + 1 < len(notes) and notes[i + 1][0] - (a + l) < 0.03 else 0)); e[i0:i1] = env; prev = (p, a + l)
    k = np.ones(260) / 260; e = np.convolve(e, k, "same"); f = hz(m); ph = 2 * np.pi * np.cumsum(f * (1 + 0.0012 * bq(noise(n), "lp", 30) * 8)) / SR
    x = np.sin(ph) + 0.045 * np.sin(2 * ph) + 0.012 * np.sin(3 * ph); br = svf(noise(n), np.maximum(f, 300), 9, 1) * 0.22 + 0.02 * bq(noise(n), "hp", 2500)
    return (x + br) * e * vel * 0.5
