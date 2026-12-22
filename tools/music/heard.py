"""What the game really played: finds each layer of a song in a recording of the game (record_take.sh with SONG=) and works out
its volume every 0.1 s.   python3 heard.py band|surf|shark"""
import sys, json
from mix import *
s = sys.argv[1]; D = f"{OUT}/game_{s}"; A = f"{HERE}/../../assets/audio/music/{s}"; log = json.load(open(f"{D}/music_log.json")); g = load(f"{D}/sfx.wav").mean(0); L = [load(f"{A}/{n}.ogg").mean(0) for n in ("isle", "swim", "chase")]; N = len(L[0])
ev = [((e["t"] - log["record_from"]) / 60, e["kind"]) for e in log["events"]]; T0 = lambda k, i=0: [t for t, q in ev if q == k][i]
def find(a, b, mix):  # where in the loop the recording was between a and b seconds
    x = g[int(a * SR):int(b * SR)]; n = N; X = np.fft.rfft(np.pad(x, (0, n - len(x)))); c = np.fft.irfft(np.fft.rfft(mix) * np.conj(X), n); i = int(np.argmax(c)); return (i - int(a * SR)) % N, c.max() / (np.linalg.norm(x) * np.linalg.norm(np.take(mix, range(i, i + len(x)), mode="wrap")))
def levels(a, b, off):
    out = []
    for t in np.arange(a, b, .1):
        i = np.arange(int(t * SR), int((t + .1) * SR)); i = i[i < len(g)]
        if len(i) < 3000: break
        M = np.array([l[(i + off) % N] for l in L]).T; w = np.linalg.lstsq(M, g[i], rcond=None)[0]; out.append((t, *w))
    return np.array(out)
legs = [("chase 1", T0("push_off") + .1, T0("island") - .05, L[1] + L[2]), ("island", T0("island") + .5, T0("push_off", 1), L[0]), ("swim + chase 2", T0("push_off", 1) + .3, T0("caught") - .05, L[1]), ("again", T0("push_off", 2) + .1, 52.9, L[1] + L[2])]
F = 10 ** (-5.5 / 20)
for n, a, b, m in legs:
    off, c = find(a, min(b, a + 3), m); v = levels(a, b, off); db = lambda x: np.round(20 * np.log10(np.maximum(x, 1e-3) / F), 1)
    print(f"{s} {n:15} match {c:.2f} starts at bar {((off + a * SR) % N) / SR / (json.load(open(f'{OUT}/' + dict(band='a', surf='b', shark='c')[s] + '/info.json'))['bpm'] and 240 / json.load(open(f'{OUT}/' + dict(band='a', surf='b', shark='c')[s] + '/info.json'))['bpm']):5.2f}  layers isle/swim/chase dB: median", db(np.median(v[:, 1:], 0)))
    for t, k in ev:
        if k == "tell" and a < t < b - .6: w = v[(v[:, 0] > t - .05) & (v[:, 0] < t + 1.0)]; print(f"    wind-up {t:5.2f}s: swim lowest {db(w[:, 2].min())}, chase lowest {db(w[:, 3].min())}")
if len(sys.argv) > 2:  # python3 heard.py shark 36.15: that second, window by window, with how loud each layer is written there
    t = float(sys.argv[2]); n, a, b, m = [l for l in legs if l[1] < t < l[2]][0]; off, _ = find(a, min(b, a + 3), m)
    for v in levels(t - .1, t + 1.1, off):
        i = (np.arange(int(v[0] * SR), int((v[0] + .1) * SR)) + off) % N; r = lambda x: round(float(10 * np.log10(np.mean(x ** 2) + 1e-12)), 1); j = i - off if False else np.arange(int(v[0] * SR), int((v[0] + .1) * SR))
        fit = sum(w * l[i] for w, l in zip(v[1:], L)); print(f"  {v[0]:.2f}s gains", np.round(v[1:] / F, 2), "written swim/chase", r(L[1][i]), r(L[2][i]), "recorded", r(g[j]), "left over (effects)", r(g[j] - fit), "kept", round(float(np.dot(g[j], F * (L[1][i] + L[2][i])) / np.dot(F * (L[1][i] + L[2][i]), F * (L[1][i] + L[2][i]))), 2))
