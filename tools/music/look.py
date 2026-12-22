"""Measurements, because the composer can't hear: python3 look.py a b c -> prints numbers, writes tools/out/music/look/*.png"""
import sys, json, subprocess
from mix import *
BANDS = [(30, 60), (60, 120), (120, 250), (250, 500), (500, 1000), (1000, 2000), (2000, 4000), (4000, 8000), (8000, 16000)]
def spec(x, n=4096, hop=1024):
    m = x.mean(0) if x.ndim == 2 else x; f = np.lib.stride_tricks.sliding_window_view(m, n)[::hop] * np.hanning(n); return np.abs(np.fft.rfft(f, axis=1)) ** 2, np.fft.rfftfreq(n, 1 / SR), np.arange(len(f)) * hop / SR
def bands(x):
    S, f, _ = spec(x); p = np.array([S[:, (f >= a) & (f < b)].sum(1).mean() for a, b in BANDS]); return np.round(10 * np.log10(p / p.sum()), 1)
def phone(x): m = x.mean(0); m = bq(bq(m, "hp", 420, .7), "hp", 420, .7); return np.array([m, m])
def mono_loss(x): return round(10 * np.log10(np.mean(x.mean(0) ** 2) / np.mean((x ** 2).mean(0))), 1)
def png(path, wav_, w=1500, h=420): os.makedirs(os.path.dirname(path), exist_ok=True); subprocess.check_call(["ffmpeg", "-y", "-v", "error", "-i", wav_, "-lavfi", f"showspectrumpic=s={w}x{h}:mode=combined:color=viridis:scale=log:fscale=log:start=40:stop=16000:legend=0:drange=80", path])
if __name__ == "__main__":
    print("bands dB of total ", [f"{a}" for a, b in BANDS])
    for d in sys.argv[1:]:
        st = {n: load(f"{OUT}/{d}/{n}.wav") for n in ("isle", "swim", "chase", "tell")}; full = st["swim"] + st["chase"]
        for n, x in (("isle", st["isle"]), ("swim", st["swim"]), ("chase mix", full), ("tell", st["tell"])):
            j = np.concatenate([x[:, -2205:], x[:, :2205]], 1).mean(0); dj = np.abs(np.diff(j)); seam = dj[2200:2210].max() / (np.percentile(dj, 99) + 1e-9)
            print(d, f"{n:10}", bands(x), "LUFS", lufs(x)["I"], "peak", round(20 * np.log10(np.abs(x).max()), 1), "phone LUFS", lufs(phone(x))["I"], "mono", mono_loss(x), "seam", round(float(seam), 2))
        png(f"{OUT}/look/{d}_mix.png", f"{OUT}/show/mix_{d}.wav") if os.path.exists(f"{OUT}/show/mix_{d}.wav") else None
