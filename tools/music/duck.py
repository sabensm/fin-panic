"""Does the music keep going at each wind-up, and does the warning still cut through?   python3 duck.py a"""
from conduct import *
r = lambda x: 10 * np.log10(np.mean(x ** 2) + 1e-12); d = sys.argv[1]
log = json.load(open(f"{TAKE}/music_log.json")); raw, _ = conduct(d); m = load(f"{OUT}/show/music_{d}.wav"); s = load(f"{OUT}/show/sfx_windup.wav"); n = min(raw.shape[1], m.shape[1])
off = np.median([r(m[:, i:i + 4410]) - r(raw[:, i:i + 4410]) for i in range(SR * 30, SR * 32, 4410)])
for t in seconds(log, "tell"):
    a = int(t * SR)
    if a + int(.65 * SR) > n: continue  # the clip ends mid wind-up
    g = [r(m[:, i:i + 2205]) - r(raw[:, i:i + 2205]) - off for i in range(a, a + int(.6 * SR), 2205)]; b = lambda x: r(bq(bq(x[:, a:a + int(.6 * SR)].mean(0), "hp", 2000), "lp", 4000))
    print(f"{t:5.2f}s  music dips {min(g):.1f} dB at most | warning over music at 2-4 kHz {b(s) - b(m):.1f} dB | whole warning vs music {r(s[:, a:a+int(.6*SR)]) - r(m[:, a:a+int(.6*SR)]):.1f} dB")
