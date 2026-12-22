"""Ear substitutes for the effects (the designer can't hear):  python3 tools/sfx/measure.py a b c
1 each sound: length, time to its loudest moment, loudness, peak, what a phone speaker loses, brightness, main pitch
2 over each song: in the third-octave band where it stands out most, how many dB above the music (worst time it plays)
3 how unlike the other sounds the wind-up is   4 pile-ups   5 how much loudness sits in the tiring 2.5-5 kHz range"""
import sys, importlib
from show import *
TH = [315 * 2 ** (i / 3) for i in range(15)]  # 315 Hz .. 8 kHz
def spec(x, n=2048, hop=512):
    x = np.pad(x, (0, max(0, n - len(x)))); f = np.lib.stride_tricks.sliding_window_view(x, n)[::hop] * np.hanning(n); return np.abs(np.fft.rfft(f, axis=1)) ** 2
FR = np.fft.rfftfreq(2048, 1 / SR); BAND = np.array([(FR >= f / 2 ** (1 / 6)) & (FR < f * 2 ** (1 / 6)) for f in TH], float)
def bands(x): return spec(x) @ BAND.T + 1e-9
def phone(x): return bq(bq(x, "hp", 420), "hp", 420)
def pitch(x):
    a = int(np.argmax(np.convolve(x ** 2, np.ones(2048), "same"))); y = x[max(0, a - 2048):a + 2048]; s = np.abs(np.fft.rfft(y * np.hanning(len(y)), 1 << 16)); f = np.fft.rfftfreq(1 << 16, 1 / SR); s[f < 90] = 0; return f[int(np.argmax(s))]
def note(f): m = 69 + 12 * np.log2(f / 440); return ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"][int(round(m)) % 12] + str(int(round(m)) // 12 - 1)
def shape(x):  # what a sound is like, loudness taken out: 15 bands x 8 slices of time
    b = 10 * np.log10(bands(x)); b = np.array([q.mean(0) for q in np.array_split(b, 8)]) if len(b) >= 8 else np.array([b[min(len(b) - 1, int(i * len(b) / 8))] for i in range(8)]); b = np.maximum(b, b.max() - 40); return (b - b.mean()).ravel()
CORE = ["splash", "stroke", "sprint", "arrive", "windup", "strike", "perfect", "shell", "coconut", "island", "caught"]
if __name__ == "__main__":
    beds = {s: load(f"{BED}/{s}.wav").mean(0) for s in SONGS}
    for d in sys.argv[1:]:
        M = importlib.import_module("dir_" + d); seed(3); arg = lambda k: {"dur": .65} if k in ("windup", "circle") else {}; X = {k: make(M, k, 0, **arg(k)) for k in LEVEL}; fx, by, starts, spans = lay(M)
        print(f"\n=== {d.upper()} {M.TITLE}\n{'':9}   len  peak@  LUFS  peak  phone  2.5-5k  bright  pitch | dB over " + " / ".join(SONGS) + " (worst, then median)")
        for k in LEVEL:
            x = X[k]; b = bands(x).sum(0); q = np.array([1 if 2400 < f < 5200 else 0 for f in TH]); c = np.exp(np.sum(np.log(TH) * b) / b.sum()); ov = []
            for s in SONGS:
                v = []
                for t, l in by.get(k, []):
                    a = int(t * SR); n = int(min(max(l, .06), .8) * SR); f_, m_ = bands(fx[a:a + n]), bands(beds[s][a:a + n]); j = min(len(f_), len(m_)); v.append(np.max(10 * np.log10(np.partition(f_[:j], -max(1, j // 4), 0)[-max(1, j // 4)] / m_[:j].mean(0))))
                ov.append(f"{min(v):3.0f} {np.median(v):3.0f}" if v else "  -")
            print(f"{k:9} {len(x) / SR:5.2f} {np.argmax(np.convolve(x ** 2, np.ones(441), 'same')) / SR:5.2f} {loud(x):6.1f} {20 * np.log10(np.abs(x).max()):5.1f} {loud(phone(x)) - loud(x):6.1f} {(b * q).sum() / b.sum():6.0%} {c:7.0f} {pitch(x):6.0f} {note(pitch(x)):4}|", "  ".join(ov))
        S_ = {k: shape(X[k]) for k in LEVEL}; D = lambda a, b: np.sqrt(np.mean((S_[a] - S_[b]) ** 2)); w = sorted((round(float(D("windup", k)), 1), k) for k in LEVEL if k != "windup"); ps = sorted((round(float(D(a, b)), 1), a, b) for i, a in enumerate(CORE) for b in CORE[i + 1:])
        print("wind-up is nearest to", w[:3], "| most alike pairs", ps[:4]); n_ = [sum(1 for s, l, _ in starts if s <= t < s + l) for t in np.arange(0, 46, .02)]; print("most at once", max(n_), "| peaks over 0 dB with music:", {s: int(((np.abs(beds[s][:len(fx)] + fx[:len(beds[s])]) > 1).sum())) for s in SONGS})
