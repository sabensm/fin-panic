"""Ear substitutes: python3 check.py a|b|c.  Lead over backing, warnings over music, clashes with the chords, cut clicks."""
import sys, json, importlib
from look import *
LEADS = {"a": {"isle": "isle_lead", "chase": "chase_lead"}, "b": {"isle": "isle_lead", "chase": "chase_gtr"}, "c": {"isle": "isle_lead", "chase": "chase_lead"}}
SFX = {"shark_appear": (784, 1175), "tell": (1568, 2800), "wake": (1254,), "boat_horn": (392, 1176), "perfect": (1175, 1568, 2349), "island": (659, 784, 988, 1319), "sting": (2000,), "caught": (300,)}
def third(x, f): return bq(bq(x.mean(0), "bp", f, 4.3), "bp", f, 4.3)
def rms(x): return 10 * np.log10(np.mean(x ** 2) + 1e-12)
def lead_over(d):
    for state, lead in LEADS[d].items():
        l = load(f"{OUT}/{d}/parts/{lead}.wav"); others = [p for p in os.listdir(f"{OUT}/{d}/parts") if p.endswith(".wav") and p.startswith((state + "_",) if state == "isle" else ("swim_", "chase_")) and p != lead + ".wav"]
        o = sum(load(f"{OUT}/{d}/parts/{p}") for p in others); a, f, _ = spec(l); b, _, _ = spec(o); k = (f > 350) & (f < 4000); on = a[:, k].sum(1) > a[:, k].sum(1).max() * .01
        r = 10 * np.log10(a[on][:, k].sum(1) / (b[on][:, k].sum(1) + 1e-9)); print(d, state, f"lead over backing 350-4000 Hz: median {np.median(r):.1f} dB, worst tenth {np.percentile(r, 10):.1f}, playing {on.mean():.0%} of the time")
def warnings(d):
    log = json.load(open(f"{OUT}/take/music_log.json")); m = load(f"{OUT}/show/music_{d}.wav"); s = load(f"{OUT}/show/sfx_windup.wav"); out = {}
    for e in log["events"]:
        if e["kind"] in SFX:
            a = int((e["t"] - log["record_from"]) / 60 * SR); n = int(.2 * SR)
            if a < 0 or a + n > m.shape[1]: continue
            out.setdefault(e["kind"], []).append(max(rms(third(s[:, max(0, a - 2000):a + n], f)[-n:]) - rms(third(m[:, max(0, a - 2000):a + n], f)[-n:]) for f in SFX[e["kind"]]))
    print(d, "effect over music in its own band (dB, worst case):", {k: round(min(v), 1) for k, v in out.items()})
def clicks(d):
    m = load(f"{OUT}/show/music_{d}.wav").mean(0); h = np.abs(bq(bq(m, "hp", 9000), "hp", 9000)); b = h[: len(h) // 64 * 64].reshape(-1, 64).max(1); med = np.array([np.median(b[max(0, i - 40):i + 40]) for i in range(0, len(b))]); r = b / (med + 1e-4); log = json.load(open(f"{OUT}/take/music_log.json"))
    print(d, "sharpest edges at cuts:", {e["kind"]: round(float(r[max(0, int((e["t"] - log["record_from"]) / 60 * SR / 64) - 3):][:14].max()), 1) for e in log["events"] if e["kind"] in ("island", "caught", "tell", "retry", "push_off") and e["t"] > log["record_from"]}, "p99.9 anywhere", round(float(np.percentile(r, 99.9)), 1))
def clash(d):
    s = importlib.import_module("song_" + d); bad = []
    if d == "a": tune = [(b, m, l, s.V[s.chord_at(b)] + [s.R[s.chord_at(b)]], s.chord_at(b)) for b, m, l in s.TUNE]
    elif d == "b": tune = [(b, m, l, s.OV[c] + [s.RT[c]], c) for b, m, l in s.SEC_A + s.sh(s.SEC_A2, 32) + s.sh(s.HI, 64) for c in [s.CH[int(b // 4)]]]
    else: tune = [(b, m, l, (s.VS["Em" if int(b // 4) % 2 == 0 else "A"]), "vamp") for b, m, l, v in s.HOOK] + [(64 + b, m, l, s.VS[s.LCH[int(b // 4)][0]] + [s.LCH[int(b // 4)][1]], s.LCH[int(b // 4)][0]) for b, m, l, v in s.LIFT]
    for b, m, l, ch, c in tune:
        if l >= .75 and any((m - x) % 12 == 1 for x in ch) and not any((m - x) % 12 == 0 for x in ch): bad.append((f"bar {int(b // 4) + 1} beat {b % 4 + 1}", m, c))
    print(d, "held notes a semitone above a chord note:", bad)
if __name__ == "__main__":
    for d in sys.argv[1:]: lead_over(d); warnings(d); clicks(d); clash(d)
