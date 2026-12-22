"""Recorded instruments (all CC0, see assets/third_party/LICENSES.md), in place of the made-in-code ones where a real
player is better. The recordings live in tools/out/music/samples (git-ignored, about 0.8 GB; get_samples.sh downloads them): only rendered music ships.
Each sample's start and tuning are measured, not taken from its name."""
import glob, os, re, subprocess, hashlib
import numpy as np
from synth import *
import synth as _s

SMP = os.path.join(HERE, "../out/music/samples"); CACHE = os.path.join(HERE, "../out/music/cache"); os.makedirs(CACHE, exist_ok=True)
NOTE = {n: i for i, n in enumerate(["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"])}
_mem = {}
def wav(path, start=True):
    """A file as (2, n) floats at 44.1 kHz, cut to where the sound begins."""
    if path in _mem: return _mem[path]
    c = os.path.join(CACHE, hashlib.md5(os.path.relpath(path, SMP).encode()).hexdigest() + ".npy")
    if not os.path.exists(c):
        b = subprocess.check_output(["ffmpeg", "-v", "error", "-i", path, "-t", "7", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-"]); np.save(c, np.frombuffer(b, "<f4").reshape(-1, 2).T.astype(np.float32))
    x = np.load(c).astype(float); m = np.abs(x).max(0); i = int(np.argmax(m > 0.06 * m.max())); i = max(0, i - 40)
    x = x[:, i:].copy(); x[:, :20] *= np.linspace(0, 1, 20); _mem[path] = x; return x
def f0(x, guess):
    """Tuning near a guess (MIDI), from the first partials: returns cents off."""
    y = x.mean(0)[2500:2500 + 32768]; n = 1 << 18; s = np.abs(np.fft.rfft(y * np.hanning(len(y)), n)); f = np.fft.rfftfreq(n, 1 / SR); t = float(hz(guess)); best = []
    for h in (1, 2, 3):
        k = (f > t * h * .965) & (f < t * h * 1.035); i = np.argmax(s[k]); best.append((s[k][i], 1200 * np.log2(f[k][i] / (t * h))))
    w = np.array([b[0] for b in best]); return float(np.sum(w * np.array([b[1] for b in best])) / w.sum()), float(w.max())
def play(x, ratio, n):
    """Reads x at a (moving) speed, 4-point Hermite."""
    p = np.concatenate([[0], np.cumsum(np.broadcast_to(ratio, (n,)))])[:n]; L = x.shape[1]; k = int(np.searchsorted(p, L - 4)); o = np.zeros((2, n)); p = p[:k]; i = p.astype(int); f = p - i
    for c in range(2):
        y = np.concatenate([[0], x[c]]); a, b, d, e = y[i], y[i + 1], y[i + 2], y[i + 3]
        o[c, :k] = b + 0.5 * f * (d - a + f * (2 * a - 5 * b + 4 * d - e + f * (3 * (b - d) + e - a)))
    return o
def env(n, dur, rel): t = T(n); return np.where(t < dur, 1, np.exp(-(t - dur) / rel)) * ramp(n, 0.0003, min(0.03, n / SR / 3))
def eqs(x, *bands): return np.array([_chain(c, bands) for c in x])
def _chain(c, bands):
    for b in bands: c = bq(c, *b)
    return c

class Keys:
    """note -> loudness layer -> takes. Picks the nearest recorded note, and never the same take twice running."""
    def __init__(s, files, layers, name=""):  # files: [(midi, layer, path)]
        s.z = {}; s.last = {}; s.layers = layers; s.cents = {}; s.gain = {}
        for m, l, p in files: s.z.setdefault((m, l), []).append(p)
        s.notes = sorted({m for m, l in s.z})
    def get(s, m, vel):
        l = min(int(vel * s.layers), s.layers - 1); c = sorted(s.z, key=lambda k: (abs(k[0] - m) > 4, abs(k[1] - l) * 3 + abs(k[0] - m)))[0]; ps = s.z[c]
        i = int(rng.integers(len(ps))); i = (i + 1) % len(ps) if len(ps) > 1 and i == s.last.get(c) else i; s.last[c] = i; p = ps[i]; x = wav(p)
        if p not in s.cents: s.cents[p] = f0(x, c[0])[0]; e = np.sqrt(np.mean(x[:, :secs(.25)] ** 2)); s.gain[p] = 0.12 / max(e, 1e-5)
        return x, 2 ** ((m - c[0] - s.cents[p] / 100) / 12), s.gain[p]

def _named(pat, rx, octave):
    out = []
    for p in sorted(glob.glob(os.path.join(SMP, pat), recursive=True)):
        g = re.search(rx, os.path.basename(p))
        if g: out.append((NOTE[g["n"].upper()] + 12 * (int(g["o"]) + octave), g, p))
    return out
NY = Keys([(m, 0, p) for m, g, p in _named("nylon/*/samples/*.flac", r"^(?P<n>[A-G]#?)(?P<o>\d)\.", 1)], 1)
UB = Keys([(m, int(g["v"]) - 1, p) for m, g, p in _named("meatbass/Meatbass/Samples/pizz/*.wav", r"^(?P<n>[a-g]#?)(?P<o>\d)_vl(?P<v>\d)", 1)], 4)
EG = Keys([(m, 0 if g["s"] else 1, p) for m, g, p in _named("eguitar/*/samples/bridge/*.flac", r"^(?P<n>[A-G]#?)(?P<o>\d)_s\d(?P<s>_soft)?", 1)], 2)
PB = Keys([(NOTE[n[:-5].rstrip("2")] + (28 - 4 if NOTE[n[:-5].rstrip("2")] >= 4 else 36) + (12 if n.startswith("E2") else 0), 0, p) for p in sorted(glob.glob(SMP + "/pbass/*/samples/pick/*.flac")) for n in [os.path.basename(p)]], 1)
MB = Keys([(m, {"soft": 0, "med": 1, "loud": 2}[g["v"]], p) for m, g, p in _named("vcsl/**/Marimba/*.wav", r"_(?P<n>[A-G]#?)(?P<o>\d)_(?P<v>loud|med|soft)", 2)], 3)
VB = Keys([(m, {"soft": 0, "hard": 2}[g["k"]] + int(g["v"]) - (1 if g["k"] == "soft" else 2), p) for m, g, p in _named("vcsl/**/Vibes_*.wav", r"_(?P<k>hard|soft)_(?P<n>[A-G]#?)(?P<o>\d)_v(?P<v>\d)", 2)], 4)

def nylon(m, dur, vel=0.8, t60=2.6):
    n = secs(dur + 0.25); x, r, g = NY.get(m, vel); x = play(x, r, n) * g * env(n, dur, 0.05)
    return eqs(x, ("lp", 2600 + 9000 * vel, 0.6), ("hp", 90, 0.7)) * vel * 1.5
def upright(m, dur, vel=0.8, slide=0.0):
    n = secs(dur + 0.25); x, r, g = UB.get(m, vel); e = np.convolve(np.abs(x).max(0)[:4000], np.ones(88) / 88, "same"); x = x[:, max(0, int(np.argmax(e > 0.5 * e.max())) - 300):]; s = slide * np.clip(1 - T(n) / 0.07, 0, 1); x = play(x, r * 2 ** (s / 12), n) * g * env(n, dur, 0.05)
    x = np.tanh(1.3 * x * vel * 2.2) / 1.3; return eqs(x, ("pk", 800, 0.9, 4), ("pk", 180, 0.8, 1.5), ("hp", 38, 0.7))
def ebass(m, dur, vel=0.8, slide=0.0, mute=False):
    n = secs(dur + 0.15); x, r, g = PB.get(m, vel); s = slide * np.clip(1 - T(n) / 0.08, 0, 1); x = play(x, r * 2 ** (s / 12), n) * g * env(n, 0.09 if mute else dur, 0.03)
    x = np.tanh(2.0 * x * vel * 2.2) / 1.6; return eqs(x, ("pk", 900, 0.8, 4), ("hp", 38, 0.7), ("lp", 4200, 0.7))
def twang(m, dur, vel=0.85, slide=0.0, bend=0.0, vib=0.0, trem=0.0, mute=False, t60=3.2, scoop=0.0):
    n = secs(dur + 0.4); t = T(n); s = np.zeros(n)
    if slide: s += slide * np.clip(1 - t / 0.11, 0, 1)
    if vib: s += vib * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.18) / 0.3, 0, 1)
    if bend: s -= bend * np.sin(np.pi * np.clip((t - dur * 0.25) / (dur * 0.6), 0, 1)) ** 2
    if scoop: s -= scoop * np.exp(-t / 0.05)
    o = np.zeros((2, n)); at = [0.0] if not trem else [i / trem for i in range(int((dur - 0.03) * trem) + 1)]
    for i, a in enumerate(at):
        j = max(0, int((a + (rng.normal(0, 0.0022) if i else 0)) * SR)); k = n - j if i == len(at) - 1 else min(n - j, secs(1 / trem + 0.006)); v = vel * (1 if not trem else (1.0 if i % 2 == 0 else 0.82) * rng.uniform(0.92, 1.05))
        x, r, g = EG.get(m, v); y = play(x, r * 2 ** (s[j:j + k] / 12), k) * g * v; y *= ramp(k, 0.0006, 0.005 if i < len(at) - 1 else 0.02); o[:, j:j + k] += y
    if mute: o *= np.exp(-t / 0.05)
    o *= env(n, dur, 0.05); o = np.tanh(2.6 * o) / 1.5
    return eqs(o, ("hp", 110, 0.7), ("pk", 2500, 0.8, 4.5), ("pk", 420, 0.8, -2), ("lp", 7500, 0.7))
def marimba(m, vel=0.8, ring=1.0):
    n = secs(1.7); x, r, g = MB.get(m, vel); return play(x, r, n) * g * vel * ramp(n, 0.0003, 0.2) * 1.05
def vibes(m, dur, vel=0.8, rate=5.6):
    n = secs(dur + 0.5); x, r, g = VB.get(m, vel); t = T(n); return play(x, r, n) * g * vel * env(n, dur, 0.09) * (1 - 0.28 * (0.5 + 0.5 * np.sin(2 * np.pi * rate * t + 1))) * 0.95

class Hits:
    def __init__(s, pats, sort=None): 
        s.p = [sorted(sum((glob.glob(os.path.join(SMP, q), recursive=True) for q in ([p] if isinstance(p, str) else p)), []), key=lambda f: int((re.search(r"vl(\d+)", f) or [0, 0])[1])) for p in pats]; s.last = {}
        assert all(s.p), pats
    def get(s, vel, sec=2.0):
        l = s.p[min(int(vel * len(s.p)), len(s.p) - 1)]; i = int(rng.integers(len(l))); i = (i + 1) % len(l) if len(l) > 1 and s.last.get(id(l)) == i else i; s.last[id(l)] = i; return wav(l[i])[:, :secs(sec)]
def hit(h, vel, gain=1.0, sec=1.0, pitch=0.0):
    x = h.get(vel, sec * 1.3 + 0.12); e = np.convolve(np.abs(x).max(0), np.ones(88) / 88, "same"); x = x[:, max(0, int(np.argmax(e > 0.5 * e.max())) - 400):].copy(); x[:, :60] *= np.linspace(0, 1, 60)  # lands on the beat even if the take swells in
    n = min(secs(sec), int(x.shape[1] / 2 ** (pitch / 12)) - 8); y = play(x, 2 ** (pitch / 12), n) if pitch else x[:, :n].copy()
    return y / np.abs(y).max() * vel * gain * ramp(n, 0.0002, min(0.05, sec / 4))
_v = "vcsl/**/"
BH = Hits([_v + "BongoH_Hit1_v%d*" % i for i in (1, 2, 3)]); BL = Hits([_v + "BongoL_Hit1_v%d*" % i for i in (1, 2, 3)]); BM = Hits([_v + "BongoH_HitMuted1_v%d*" % i for i in (1, 2, 3)])
CO = Hits([_v + "Conga_HitN_v%d*" % i for i in (1, 2, 3)]); QU = Hits([_v + "Quinto_HitN_v%d*" % i for i in (1, 2, 3)]); QM = Hits([_v + "Quinto_HitFM1_v%d*" % i for i in (1, 2)]); TU = Hits([_v + "Tumba_HitN_v%d*" % i for i in (1, 2, 3, 4)])
SD = Hits([_v + "Mid_ShakerHighFaster_Down*"]); SU = Hits([_v + "Mid_ShakerHighFaster_Up*"]); CV = Hits([_v + "Claves1_Hit_v%d*" % i for i in (1, 2, 3)]); CB = Hits([_v + "Cowbell1_Muted_v%d*" % i for i in (2, 3)])
AH = Hits([_v + "Agogo_High_v%d*" % i for i in (1, 2, 3)]); AL = Hits([_v + "Agogo_Low_v%d*" % i for i in (1, 2)]); GU = Hits([_v + "guiro_short*.wav"])
def bongo(hi, vel=0.8, slap=0.2): return hit(BH if hi else BL, vel, 0.9, 0.5)
def conga(kind, vel=0.8): return {"lo": lambda: hit(TU, vel, 0.95, 0.7), "hi": lambda: hit(CO, vel, 0.95, 0.6), "slap": lambda: hit(QM, vel, 0.9, 0.35), "tip": lambda: hit(QM, vel * 0.5, 0.7, 0.25)}[kind]()
def shaker(vel=0.8, d=0.07, f=6200, late=0.35): return eqs(hit(SD if vel > 0.45 else SU, vel, 0.6, max(0.09, d * 1.7)), ("hp", 1800, 0.7))
def clave(vel=0.8, f=0): return hit(CV, vel, 0.6, 0.25)
def cowbell(vel=0.8, f=0): return hit(CB, vel, 0.75, 0.3)
def bell(m, vel=0.8, d=0.7): return hit(AH if m >= 78 else AL, vel, 0.55, 0.45, 0)
def guiro(vel=0.8, d=0.22, up=True): return hit(GU, vel, 0.7, 0.4)
_k = "virtuosity/Samples/"
def _vl(base, groups): return [[_k + base % v for v in g] for g in groups]
KC = Hits(_vl("kickmic/kick/*snoff_vl%d_*", [(1,), (2,), (3,), (4,)])); KO = Hits(_vl("oh/kick/*snoff_vl%d_*", [(1,), (2,), (3,), (4,)]))
def _snare_groups(n, k): return [range(1 + n * i // k, 1 + n * (i + 1) // k) for i in range(k)]
SN = Hits(_vl("snaremic/snare/*snare_center_vl%d.flac", _snare_groups(36, 6))); SO = Hits(_vl("oh/snare/*snare_center_vl%d.flac", _snare_groups(36, 6))); SX = Hits(_vl("snaremic/snare/*crossstick_vl%d.flac", _snare_groups(16, 4)))
HT = Hits(_vl("mid/htom/*center_vl%d.flac", _snare_groups(16, 5))); LT = Hits(_vl("mid/ltom/*center_vl%d.flac", _snare_groups(16, 5)))
HC = Hits(_vl("oh/hh/*closed_vl%d_*", [(1,), (2,), (3,), (4,)])); HO = Hits(_vl("oh/hh/*half_vl%d_*", [(1,), (2,), (3,), (4,)])); CR = Hits(_vl("oh/crash/*crash_crash_vl%d_*", [(1,), (2,), (3,)])); RD = Hits(_vl("oh/ride/*ride_ride_vl%d_*", [(1,), (2,), (3,)]))
def _sum(*xs): n = max(x.shape[1] for x in xs); o = np.zeros((2, n)); [o.__setitem__((slice(None), slice(0, x.shape[1])), o[:, :x.shape[1]] + x) for x in xs]; return o
def kick(vel=0.9, f=52, d=0.32, click=0.5, punch=3.2):
    """The recorded kick with a little of the made one under it, for weight and for a phone speaker's click."""
    y = _s.kick(vel, f, d * 0.8, click * 0.8, punch); x = _sum(hit(KC, vel, 0.85, 0.45), hit(KO, vel, 0.22, 0.5), np.array([y, y]) * 0.42); return eqs(np.tanh(1.3 * x) / 1.15, ("pk", 320, 0.9, -4), ("pk", 3200, 0.8, 3))
def snare(vel=0.8, f=192, d=0.17, wires=1.0, bright=1.0):
    p = float(np.clip(12 * np.log2(f / 192), -3, 5)); x = _sum(hit(SN, vel, 0.75, 0.45, p), hit(SO, vel, 0.4, 0.5, p)); x = np.tanh(1.5 * x) / 1.3
    if d < 0.1: x *= np.exp(-T(x.shape[1]) / 0.05)
    return eqs(x, ("pk", 200, 0.9, 2), ("pk", 5200, 0.7, 2.5), ("hp", 90, 0.7))
def rim(vel=0.8): return hit(SX, vel, 0.7, 0.25)
def tom(f, vel=0.8, d=0.42):
    h, base = (HT, 150) if f > 140 else (LT, 92); return np.tanh(1.5 * hit(h, vel, 0.9, d * 1.8, float(np.clip(12 * np.log2(f / base), -5, 6)))) / 1.2
def cymbal(vel=0.8, d=1.6, *a): return eqs(hit(CR, vel, 0.75, min(3.5, d * 1.6)), ("hp", 320, 0.7))
def splash_cym(vel=0.8): return eqs(hit(CR, vel, 0.6, 0.7, 5), ("hp", 500, 0.7))
def hat(vel=0.8, open_=0.0): return eqs(hit(HO if open_ else HC, vel, 0.45, 0.12 + open_ if open_ else 0.14), ("hp", 1200, 0.7), ("hs", 7000, 0.7, 3))
def ride(vel=0.8, bell_=False): return hit(RD, vel, 0.5, 1.2)
