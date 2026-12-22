"""Proves the recorded game plays its sounds when things happen (after record_game.sh):  python3 tools/sfx/check_game.py
For each wind-up: finds the exact file in the recording and says how late it started, whether it ran to the strike, and
how far it stands over the song. Then what else was heard, clipping, and whether the music kept its level."""
import json, glob, wave
from show import *
G = OUT + "/game"; A = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio/sfx")
SONG = dict(demo="band", tiger="shark", bull="surf", meg="band")
WIND = dict(gw_tell="windup_great_white", bl_tell="windup_great_white", hh_pause="windup_hammerhead", tg_face="windup_tiger", bl_lineup="windup_bull")
FIXED = dict(island="island", caught="caught", perfect="perfect", tube_pop="tubepop", sting="sting", boat_horn="horn", tired="tired", shark_gives_up="goodbye", meg_tell="megtell", meg_wave="megwave", ride="ride", swamped="swamped", boat_hit="boathit", new_best="best", close_call="close")
def wav(p):
    with wave.open(p) as w: return np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768
def takes(k): return [wav(p) for p in sorted(glob.glob(f"{A}/{k}_[0-9].wav"))]
def find(x, t, k, back=.03, on=.12):
    """Best match of any take of k starting near t: (how alike 0..1, delay in s)."""
    best = (0, 0)
    for y in takes(k):
        a = max(0, secs(t - back)); z = x[a:a + secs(back + on) + len(y)]
        if len(z) < len(y): z = np.pad(z, (0, len(y) - len(z)))
        N = 1 << int(np.ceil(np.log2(len(z) + len(y)))); c = np.fft.irfft(np.fft.rfft(z, N) * np.conj(np.fft.rfft(y, N)), N)[: len(z) - len(y) + 1]
        e = np.concatenate([[0], np.cumsum(z ** 2)]); e = e[len(y):] - e[:-len(y)]; r = c / np.sqrt(np.maximum(e, 1e-9) * np.sum(y ** 2)); i = int(np.argmax(r))
        if r[i] > best[0]: best = (float(r[i]), a / SR + i / SR - t)
    return best
for n, song in SONG.items():
    log = json.load(open(f"{G}/{n}_log.json")); f = log["record_from"]; x = load(f"{G}/{n}_off.wav").mean(0); m = load(f"{G}/{n}_{song}.wav"); tk = log["ticks"]; print(f"\n=== {n}: {len(x) / SR:.0f} s, peak alone {np.abs(x).max():.2f}, with {song} {np.abs(m).max():.2f}, samples over 0 dB {int((np.abs(m) > 1).sum())}")
    w = []; st = tk[0]
    for a, b in zip(tk, tk[1:]):
        if a[6] == b[6]: continue
        if st[6] in WIND:
            t = (st[0] - f) / 60; r, d = find(x, t, WIND[st[6]]); w.append((round(t, 2), st[6], "slow-mo" if min(q[8] for q in tk if st[0] <= q[0] <= b[0]) < 1 else "", round((b[0] - st[0]) / 60, 2), b[6], f"match {r:.2f} {d * 1000:+.0f} ms"))
        st = b
    for q in w: print("  wind-up", *q)
    got = {}
    for e in log["events"]:
        k = FIXED.get(e["kind"]); t = (e["t"] - f) / 60
        if e["kind"] == "pickup": k = {"coconut": "coconut", "tube": "tube", "ink": "ink", "surfboard": "surfboard"}.get(e["item"])
        if k and t > 0: r, d = find(x, t, k); got.setdefault(k, []).append(f"{r:.2f} {d * 1000:+.0f}ms")
    print("  heard:", got)
from measure import bands
b = load(BED + "/band.wav"); m = load(G + "/demo_band.wav"); tk = json.load(open(G + "/demo_log.json")); f = tk["record_from"]; g = []
for q in tk["ticks"]:
    if q[6] in WIND and (q[0] - f) % 6 == 0: a = secs((q[0] - f) / 60); u, v = m[:, a:a + secs(.1)].ravel(), b[:, a:a + secs(.1)].ravel(); g.append(u @ v / (v @ v))
print(f"\nmusic's level inside the recording during wind-ups, against the music alone: {np.median(g):.2f} (1 = untouched), {len(g)} spots")
print("wind-up over the music, best third-octave band, dB (worst moment of the song):")
for s in SONGS:
    z = bands(load(f"{BED}/{s}.wav").mean(0)); print(f"  {s:6}", {k: round(float(np.max(10 * np.log10(np.mean([bands(y).mean(0) for y in takes(k)], 0) / np.quantile(np.array([z[i:i + 40].mean(0) for i in range(0, len(z) - 40, 20)]), .95, 0)))), 1) for k in ("windup_great_white", "windup_hammerhead", "windup_tiger", "windup_bull", "megnow")})
x = load(G + "/demo_off.wav").mean(0); up = [q for q, r in zip(tk["ticks"], tk["ticks"][1:]) if int(q[10] / np.pi) != int(r[10] / np.pi) and q[2] == 1 and q[14] and not q[12] and not q[13] and not q[9]]
r = [10 * np.log10((np.mean(x[secs(t):secs(t + .08)] ** 2) + 1e-12) / (np.mean(x[secs(t - .08):secs(t - .005)] ** 2) + 1e-12)) for t in ((q[0] - f) / 60 for q in up) if t > .1 and secs(t + .08) < len(x)]
print(f"swim strokes: {len(r)}, rise as each arm goes in, median {np.median(r):.0f} dB")
