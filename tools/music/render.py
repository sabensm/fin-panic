"""Renders one direction: python3 render.py a|b|c  ->  tools/out/music/<x>/{stem}.wav, sting_*.wav, info.json"""
import sys, json, importlib, time
from mix import *
def master(x, bands):
    return np.array([wrapfx(c, lambda y: __import__("sampler")._chain(y, bands)) for c in x])
def groups(stems, mix):
    out = {}
    for k, v in stems.items():
        g = k.split("_")[0]; out[g] = out.get(g, 0) + v * mix[k]
    return out
if __name__ == "__main__":
    for d in sys.argv[1:]:
        t = time.time(); m = importlib.import_module("song_" + d); s = m.build(); m.MIX = {p: 10 ** ((v - lufs(s.stems[p])['I']) / 20) for p, v in m.MIX.items()}; g = {k: master(v, m.MASTER) for k, v in groups(s.stems, m.MIX).items()}; full = g["swim"] + g["chase"]; k = 10 ** ((getattr(m, "LEVEL", -16) - lufs(full)["I"]) / 20)
        for n, x in g.items(): save(f"{OUT}/{d}/{n}.wav", x * k)
        for n, x in s.stems.items(): save(f"{OUT}/{d}/parts/{n}.wav", x * m.MIX[n] * k)
        for n, x in m.stings().items(): save(f"{OUT}/{d}/sting_{n}.wav", master(x, m.MASTER) * k)
        L = {n: lufs(x * k)["I"] for n, x in {**g, "swim+chase": full, **{p: s.stems[p] * m.MIX[p] for p in s.stems}}.items()}
        json.dump({"name": m.NAME, "bpm": m.BPM, "bars": m.BARS, "lufs": L}, open(f"{OUT}/{d}/info.json", "w"), indent=1); print(d, round(time.time() - t, 1), "s", L)
