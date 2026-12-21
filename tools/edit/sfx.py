"""Synthesised sound design for the marketing edits (owned, no third-party samples).

    python tools/edit/sfx.py <out_dir>

Writes 48 kHz stereo 16-bit WAVs: whoosh, hit, boom, riser, ding, tick, slam, sparkle, pop.
Deterministic (fixed seeds), so every render of a clip sounds the same.
"""
import sys
import wave
from pathlib import Path

import numpy as np

SR = 48000


def _t(secs):
    return np.arange(int(SR * secs)) / SR


def _noise(n, seed):
    return np.random.default_rng(seed).standard_normal(n)


def _lowpass(x, cutoff):
    """One-pole low-pass; cutoff may be an array (per-sample Hz)."""
    cutoff = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1.0 - np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def _bandish(x, lo, hi):
    return _lowpass(x, hi) - _lowpass(x, lo)


def _norm(x, peak=0.9):
    m = np.max(np.abs(x)) or 1.0
    return x / m * peak


def whoosh():
    t = _t(0.55)
    env = np.sin(np.pi * np.clip(t / 0.55, 0, 1)) ** 2
    sweep = 300 + 2600 * np.sin(np.pi * t / 0.55)
    x = _bandish(_noise(len(t), 1), sweep * 0.35, sweep) * env
    return _norm(x, 0.7)


def hit():
    """Bass impact: pitched-down sine thump + click + body noise."""
    t = _t(0.9)
    f = 40 + 110 * np.exp(-t * 18)
    ph = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(ph) * np.exp(-t * 5.5)
    click = _noise(len(t), 2) * np.exp(-t * 300) * 0.6
    thud = _lowpass(_noise(len(t), 3), 400) * np.exp(-t * 12) * 2.5
    x = np.tanh((body + click + thud) * 2.2)
    return _norm(x, 0.95)


def boom():
    """Bigger hit with a long tail, for the main payoff."""
    t = _t(1.6)
    f = 34 + 90 * np.exp(-t * 10)
    ph = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(ph) * np.exp(-t * 2.8)
    crack = _bandish(_noise(len(t), 4), 800, 6000) * np.exp(-t * 40) * 0.8
    rumble = _lowpass(_noise(len(t), 5), 180) * np.exp(-t * 2.2) * 4.0
    x = np.tanh((body + crack + rumble) * 1.8)
    return _norm(x, 0.95)


def riser(secs=1.6):
    t = _t(secs)
    k = t / secs
    f = 180 * (2 ** (3.0 * k))
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3.01 * ph))
    air = _bandish(_noise(len(t), 6), 600 + 4000 * k, 2000 + 9000 * k) * 2.0
    env = k ** 2.2
    x = (tone * 0.5 + air) * env
    x[-int(SR * 0.01):] *= np.linspace(1, 0, int(SR * 0.01))
    return _norm(x, 0.8)


def ding():
    t = _t(1.1)
    x = np.zeros_like(t)
    for mult, amp, dec in ((1.0, 1.0, 3.2), (2.76, 0.45, 5.0), (5.4, 0.25, 8.0), (2.0, 0.3, 4.0)):
        x += amp * np.sin(2 * np.pi * 1318.5 * mult * t) * np.exp(-t * dec)
    x *= 1 - np.exp(-t * 900)
    return _norm(x, 0.7)


def tick():
    t = _t(0.06)
    x = np.sin(2 * np.pi * 2300 * t) * np.exp(-t * 90)
    return _norm(x, 0.5)


def slam():
    """Stamp slam: hit + metallic clank."""
    h = hit()
    t = _t(len(h) / SR)
    clank = np.zeros_like(t)
    for f, d in ((523, 6), (1187, 9), (2011, 14), (3320, 20)):
        clank += np.sin(2 * np.pi * f * t) * np.exp(-t * d)
    x = h + 0.35 * _norm(clank) * (1 - np.exp(-t * 2000))
    return _norm(x, 0.95)


def sparkle():
    t = _t(1.0)
    rng = np.random.default_rng(7)
    x = np.zeros_like(t)
    for _ in range(14):
        at = rng.uniform(0, 0.6)
        f = rng.uniform(2500, 6000)
        tt = np.clip(t - at, 0, None)
        x += (t >= at) * np.sin(2 * np.pi * f * tt) * np.exp(-tt * 18) * rng.uniform(0.3, 1.0)
    return _norm(x, 0.45)


def pop():
    t = _t(0.09)
    f = 520 + 600 * (t / 0.09)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 40)
    return _norm(x, 0.45)


SOUNDS = {"whoosh": whoosh, "hit": hit, "boom": boom, "riser": riser, "ding": ding,
          "tick": tick, "slam": slam, "sparkle": sparkle, "pop": pop}


def write(path, mono):
    st = np.stack([mono, mono], axis=1)
    pcm = (np.clip(st, -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def build(out_dir):
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    for name, fn in SOUNDS.items():
        p = out / f"{name}.wav"
        if not p.exists():
            write(p, fn())
    return out


if __name__ == "__main__":
    print(build(sys.argv[1] if len(sys.argv) > 1 else "capture/work/sfx"))
