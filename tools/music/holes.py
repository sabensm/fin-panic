"""Gaps written into the songs: places where the whole band falls away for 0.2 s or more.   python3 holes.py a b c"""
import sys, json
from mix import *
for d in sys.argv[1:]:
    bpm = json.load(open(f"{OUT}/{d}/info.json"))["bpm"]
    for name, parts in (("chase", ("swim", "chase")), ("swim alone", ("swim",)), ("island", ("isle",))):
        x = sum(load(f"{OUT}/{d}/{p}.wav") for p in parts); n = int(.2 * SR); h = n // 4; e = np.array([10 * np.log10(np.mean(x[:, i:i + n] ** 2) + 1e-12) for i in range(0, x.shape[1] - n, h)]); m = np.median(e); bad = [(round(i * h / SR * bpm / 240 + 1, 2), round(float(e[i] - m), 1)) for i in range(len(e)) if e[i] < m - 9]
        print(d, name, "quietest 0.2 s", round(float(e.min() - m), 1), "dB; holes (bar, dB):", bad[:12], len(bad))
