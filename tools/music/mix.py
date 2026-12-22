"""Places notes on a beat grid, rooms, bus treatment, seamless loops, and measuring."""
import subprocess, re, os
import numpy as np
from synth import *
from sampler import *

OUT = os.path.join(HERE, "../out/music")

def room(d=0.5, bright=5000, pre=0.006, size=1.0, seed=1):
    """A small stereo room: a few early bounces, then a tail whose top dies first."""
    r = np.random.default_rng(seed); n = secs(d * 1.3); t = T(n); out = []
    for ch in range(2):
        x = np.zeros(n)
        for lo, hi, k in ((120, 500, 0.9), (500, 2000, 1.0), (2000, bright, 0.7), (bright, 14000, 0.35)):
            x += bq(bq(r.standard_normal(n), "hp", lo), "lp", hi) * np.exp(-6.91 * t / (d * k))
        x *= np.minimum(1, t / 0.012); e = np.zeros(n)
        for i in range(9): e[secs(size * r.uniform(0.004, 0.045))] += r.choice([-1, 1]) * 0.85 ** i
        y = 0.35 * x / np.sqrt(np.sum(x ** 2)) + 0.5 * bq(e, "lp", 5500) / 2.2
        out.append(np.concatenate([np.zeros(secs(pre)), y]))
    return np.array(out)

def spring(d=1.9, fc=4300, seed=3):
    """A spring tank: every echo arrives as a chirp (the top lags), which is what makes surf guitar drip."""
    r = np.random.default_rng(seed); n = 1 << 17; f = np.fft.rfftfreq(n, 1 / SR); out = []
    for ch in range(2):
        H = np.zeros(len(f), complex)
        for td, g in ((0.0331, 1.0), (0.0373, 0.9), (0.0419, 0.8)):
            td *= 1 + (0.013 if ch else 0); x = np.clip(f / fc, 0, 0.985); tau = td * (0.5 / np.sqrt(1 - x ** 2) + 0.5); ph = 2 * np.pi * np.cumsum(tau) * (f[1] - f[0])
            loss = 10 ** (-3 * td / d) * np.exp(-(f / 5200) ** 2); jit = np.exp(1j * r.normal(0, 0.12, len(f))); E = np.exp(-1j * ph) * jit
            acc = E ** 0.5 * E * loss
            for k in range(46): H += g * acc * (1 - 2 * (k % 2)); acc = acc * E * loss
        H *= (f > 90) * np.exp(-(f / fc) ** 8); x = np.fft.irfft(H, n)[: secs(d * 1.1)]; x *= ramp(len(x), 0.0005, 0.3); out.append(x / np.sqrt(np.sum(x ** 2)))
    return np.array(out)

class Song:
    def __init__(s, bpm, bars, swing=0.0, seed=11):
        s.bpm, s.bars, s.beat = bpm, bars, 60.0 / bpm; s.len = int(round(bars * 4 * s.beat * SR)); s.swing = swing; s.r = np.random.default_rng(seed); s.stems = {}
    def at(s, b):
        k = b * 4; i = int(np.floor(k + 1e-6)); f = k - i
        return b * s.beat + (s.swing * s.beat / 4 if i % 2 else 0.0)
    def put(s, stem, b, x, gain=1.0, pan=0.0, loose=0.004, late=0.0):
        """Adds voice x at beat b of the loop. What rings past the end wraps round to the start, so the loop has no seam."""
        buf = s.stems.setdefault(stem, np.zeros((2, s.len))); i = int(round((s.at(b) + s.r.normal(0, loose) + late) * SR)) % s.len
        th = (pan + 1) * np.pi / 4; gl, gr = gain * np.cos(th) * 1.414, gain * np.sin(th) * 1.414
        x = np.asarray(x); L, R = (x, x) if x.ndim == 1 else (x[0], x[1]); p = 0  # stereo recordings keep their width, balanced by pan
        while p < len(L):
            m = min(len(L) - p, s.len - i); buf[0, i:i + m] += gl * L[p:p + m]; buf[1, i:i + m] += gr * R[p:p + m]; p += m; i = 0
    def wet(s, stem, ir, amount, hp=200):
        """Reverb, also wrapped round the loop."""
        b = s.stems[stem]; o = b.copy(); src = [bq(b[0], "hp", hp), bq(b[1], "hp", hp)]
        for c in range(2):
            y = conv(0.7 * src[c] + 0.3 * src[1 - c], ir[c]); w = np.zeros(s.len)
            for p in range(0, len(y), s.len): q = y[p:p + s.len]; w[: len(q)] += q
            o[c] += amount * w
        s.stems[stem] = o
    def fx(s, stem, fn):
        b = s.stems[stem]; s.stems[stem] = np.array([wrapfx(b[0], fn), wrapfx(b[1], fn)])
    def squash(s, stem, thr=-18, ratio=3, att=0.008, rel=0.12, makeup=0.0):
        b = s.stems[stem]; x = np.concatenate([b, b], 1); compress(x, thr, ratio, att, rel); s.stems[stem] = x[:, s.len:] * 10 ** (makeup / 20)

def wrapfx(x, fn):
    k = min(len(x), SR * 2); return fn(np.concatenate([x[-k:], x]))[k:]
def compress(x, thr, ratio, att, rel, key=None, knee=6.0):
    l, r = np.ascontiguousarray(x[0]).copy(), np.ascontiguousarray(x[1]).copy(); k = np.ascontiguousarray(np.max(np.abs(x), 0) if key is None else key).astype(float)
    C.comp(P(l), P(r), P(k), I(len(l)), D(thr), D(ratio), D(att), D(rel), D(knee)); x[0], x[1] = l, r; return x
def limit(x, ceil=0.89):
    """Look-ahead limiter: 4 ms ahead, smooth release."""
    n = x.shape[1]; pk = np.max(np.abs(x), 0); w = 176; need = np.minimum(1, ceil / np.maximum(pk, 1e-9))
    pad_ = np.concatenate([need, np.ones(w)]); m = np.lib.stride_tricks.sliding_window_view(pad_, w).min(1)[:n]
    g = np.empty(n); rel = 1 - np.exp(-1 / (0.09 * SR)); c = 1.0
    for i, v in enumerate(m.tolist()): c = v if v < c else c + (v - c) * rel; g[i] = c
    k = np.ones(w) / w; g = np.convolve(np.concatenate([np.full(w - 1, g[0]), g]), k, "valid"); return np.clip(x * g, -ceil, ceil)
def glue(x, drive=1.1, thr=-14, ratio=2.0):
    x = compress(np.array(x), thr, ratio, 0.02, 0.18); return np.tanh(drive * x) / np.tanh(drive) * 0.92

def save(path, x, sr=SR):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    p = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(sr), "-ac", "2", "-i", "-", "-c:a", "pcm_s24le", path], stdin=subprocess.PIPE)
    p.communicate(np.ascontiguousarray(x.T).astype("<f4").tobytes())
def load(path):
    b = subprocess.check_output(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ar", str(SR), "-ac", "2", "-"]); return np.frombuffer(b, "<f4").reshape(-1, 2).T.astype(float)
def lufs(x):
    p = subprocess.run(["ffmpeg", "-hide_banner", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-af", "ebur128=peak=true", "-f", "null", "-"], input=np.ascontiguousarray(x.T).astype("<f4").tobytes(), capture_output=True).stderr.decode()
    s = p[p.rindex("Summary"):]; g = lambda k: float(re.search(k + r":\s+(-?[\d.]+|-inf)", s).group(1)); return {"I": g("I"), "LRA": g("LRA"), "peak": g("Peak")}
