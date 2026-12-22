"""Rhythm and continuity: python3 groove.py a|b|c. Are the hits on the grid? How much of the chase does the tune survive?"""
import sys, json
from mix import *
from conduct import conduct
def onsets(x):
    h = bq(x.mean(0), "hp", 1500); n = 256; e = np.sqrt((h[: len(h) // n * n].reshape(-1, n) ** 2).mean(1)); d = np.maximum(0, np.diff(np.log(e + 1e-4))); return d, n / SR
def grid(d):
    i = json.load(open(f"{OUT}/{d}/info.json")); x = load(f"{OUT}/{d}/swim.wav"); o, hop = onsets(x); s = 15 / i["bpm"]; t = (np.arange(len(o)) + 1) * hop; k = o > np.percentile(o, 97)
    ph = ((t[k] / s + .5) % 1 - .5) * s * 1000; print(d, "swim-stem attacks from the nearest sixteenth, ms: median", round(float(np.median(ph)), 1), "middle 80%", np.round(np.percentile(ph, [10, 90]), 1), "sixteenth =", round(s * 1000))
def survives(d):
    log = json.load(open(f"{OUT}/take/music_log.json")); _, cue = conduct(d); T0 = log["record_from"]; ev = [((e["t"] - T0) / 60, e["kind"]) for e in log["events"]]
    tells = [t for t, k in ev if k == "tell"]; c = sorted([q for q in cue if q[1] == "chase"], key=lambda q: q[0]); gaps = []
    for t in tells:
        back = [q[0] for q in c if q[0] > t and q[2] >= .99]; end = [e for e, k in ev if e > t and k in ("caught", "island")]
        if back and (not end or back[0] < end[0]): gaps.append(back[0] - t)
    print(d, "tune out per wind-up, s:", np.round(gaps, 2), "| shortest unbroken tune between wind-ups:", round(min(b - (a + g) for a, b, g in zip(tells, tells[1:], gaps)), 2) if len(gaps) > 1 else None)
if __name__ == "__main__":
    for d in sys.argv[1:]: grid(d); survives(d)
