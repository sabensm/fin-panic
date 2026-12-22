"""Is the warning heard over each song? Takes the known music out of the game's recording; what's left is effects.
python3 warn.py band surf shark   (positive = the effect is louder than the music in that range, loudest 50 ms)"""
import sys
songs = sys.argv[1:]; import io, contextlib
for s in songs:
    sys.argv = ["heard.py", s]
    with contextlib.redirect_stdout(io.StringIO()): exec(open("heard.py").read())
    out = []
    for n, a, b, m in legs:
        off, _ = find(a, min(b, a + 3), m)
        for t, k in ev:
            if k == "tell" and a < t < b - .6:
                i = np.arange(int(t * SR), int((t + .62) * SR)); mu = F * (L[1][(i + off) % N] + L[2][(i + off) % N]); fx = g[i] - mu; w = lambda x: np.array([np.mean(q ** 2) for q in np.array_split(x, 12)]); f = lambda x, lo, hi: bq(bq(bq(bq(x, "hp", lo), "hp", lo), "lp", hi), "lp", hi)
                out.append([10 * np.log10(np.max(w(f(fx, lo, hi)[600:])) / np.mean(w(f(mu, lo, hi)[600:]))) for lo, hi in ((1400, 1750), (2000, 4000))])
    print(s, "at each wind-up, 1568 Hz beep / 2-4 kHz ratchet over the music, dB:", [tuple(np.round(o, 0).astype(int).tolist()) for o in out])
