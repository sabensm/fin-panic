"""Plays a direction over the recorded run the way the game would: listens to the run's log, fades stems, jumps to
section starts, fires stings.   python3 conduct.py a [--audio-only]  ->  tools/out/music/show/<x>.mp4 and mix_<x>.wav"""
import sys, json, subprocess, importlib
from mix import *
TAKE = f"{OUT}/take"; SFX_DB = 0.0
def seconds(log, *kinds): return [(e["t"] - log["record_from"]) / 60 for e in log["events"] if e["kind"] in kinds]

def conduct(d, music_db=-4.0):
    log = json.load(open(f"{TAKE}/music_log.json")); info = json.load(open(f"{OUT}/{d}/info.json")); song = importlib.import_module("song_" + d)
    st = {n: load(f"{OUT}/{d}/{n}.wav") for n in ("isle", "swim", "chase", "tell")}; sting = {n: load(f"{OUT}/{d}/sting_{n}.wav") for n in ("caught", "land", "perfect", "pickup")}
    N = int((log["ticks"][-1][0] - log["record_from"]) / 60 * SR); beat = 60 / info["bpm"]; L = st["isle"].shape[1]
    plan = getattr(song, "PLAN", {}); isle_db = plan.get("isle_db", 0.0)
    # What's wanted of each stem, as (time, stem, level, fade seconds), and where the song is, as (time, bar).
    cue, pos, one = [], [], []
    A = lambda t, f, **k: [cue.append((t, n, v, f)) for n, v in k.items()]
    pos.append((0, 0)); A(0, .01, isle=1, swim=0, chase=0, tell=0); section = [0]; land = list(plan.get("land", [0]))
    def next_beat(t, g=1.0): p = [x for x in pos if x[0] <= t][-1]; k = np.ceil((t - p[0]) / (beat * g) - .15); return p[0] + max(k, 0) * beat * g
    state = "title"; busy = False; first = True
    ev = sorted([((e["t"] - log["record_from"]) / 60, i, e["kind"]) for i, e in enumerate(log["events"])])
    for t, _, k in ev:
        if k == "start": A(t, .06, isle=0); one.append((t, "pickup", 1.0)); state = "opening"
        elif k in ("push_off",) and state in ("opening", "retry"): pos.append((t, section[0])); A(t, .004, swim=1, chase=1, isle=0, tell=0); state = "swim"; busy = True
        elif k == "push_off": b = next_beat(t); A(b, .05, swim=1); A(b, .25, isle=0); state = "swim"; busy = False
        elif k == "shark_appear" and state == "swim" and not busy: A(next_beat(t), .03, chase=1); busy = True
        # Wind-ups and dodges never touch the music (Mike, 2026-12-22): their sounds go on top, see effects().
        elif k == "perfect": one.append((t, "perfect", 1.0))
        elif k == "island": A(t, .10, swim=0, chase=0, tell=0); b = t + .35; pos.append((b, land[0])); land.append(land.pop(0)); A(b, .02, isle=1); one.append((t + .02, "land", .8)); state = "rest"
        elif k == "caught": A(t, .02, swim=0, chase=0, tell=0, isle=0); one.append((t + .5, "caught", 1.0)); state = "over"; b = t + .5 + plan.get("tag", 3.4); pos.append((b, plan.get("results_bar", 0))); A(b, .6, isle=.6)
        elif k == "retry": A(t, .03, isle=0); section[0] = (section[0] + 8) % 32; state = "retry"
    out = np.zeros((2, N)); idx = np.zeros(N, int); pos.sort()
    for i, (t, bar) in enumerate(pos): a = int(t * SR); b = int(pos[i + 1][0] * SR) if i + 1 < len(pos) else N; idx[a:b] = (np.arange(b - a) + int(bar * 4 * beat * SR)) % L
    marks = [int(t * SR) for t, _ in pos[1:]]
    for n, x in st.items():
        g = np.zeros(N); cs = sorted([c for c in cue if c[1] == n], key=lambda c: c[0]); v = 0.0
        for i, (t, _, to, f) in enumerate(cs):
            a = int(t * SR); b = int(cs[i + 1][0] * SR) if i + 1 < len(cs) else N; b = min(b, N)
            if b <= a: v = to; continue
            r = np.minimum(1, np.arange(b - a) / max(1, f * SR)); g[a:b] = v + (to - v) * r; v = g[b - 1]
        out += x[:, idx] * g * (10 ** (isle_db / 20) if n == "isle" else 1)
    for t, n, v in one:
        a = int(t * SR); x = sting[n]; m = min(x.shape[1], N - a)
        if n == "caught": rt = [int(q * SR) for q in seconds(log, "retry") if q > t]; m = min(m, rt[0] - a) if rt else m
        out[:, a:a + m] += x[:, :m] * v
    return out * 10 ** (music_db / 20), cue

def windup(sec=.65):
    """The wind-up as an effect: a wooden ratchet that speeds up and climbs until the strike. Sits at 2-4 kHz, over the tune."""
    o = np.zeros((2, secs(sec + .12))); t, i = 0.0, 0
    while t < sec - .01:
        u = t / sec; x = hit(CV, .55 + .45 * u, .8, .05, -3 + 9 * u); a = secs(t); m = min(x.shape[1], o.shape[1] - a); o[:, a:a + m] += x[:, :m] * (.55 + .45 * u); t += .105 - .068 * u; i += 1
    return eqs(o, ("hp", 1500, .7), ("pk", 2800, .8, 4))
def effects(sfx, gain=.8):
    """The game's own effects plus the wind-up sound at every tell, cut off at the strike."""
    log = json.load(open(f"{TAKE}/music_log.json")); s = sfx.copy(); hits = seconds(log, "lunge", "ram", "caught")
    for t in seconds(log, "tell"):
        e = min([h - t for h in hits if h > t] + [.65]); x = windup(e); a = int(t * SR); m = min(x.shape[1], s.shape[1] - a); s[:, a:a + m] += gain * x[:, :m]
    return s
def finish(music, sfx):
    """The Music bus as the game would run it: barely ducked by the effects (Mike: the music must not drop; Godot: a compressor with sidechain "Sfx")."""
    n = min(music.shape[1], sfx.shape[1]); m, s = music[:, :n].copy(), sfx[:, :n]
    m = compress(m, -20, 1.15, .02, .25, key=np.max(np.abs(s), 0)); m = compress(m, -12, 2.5, .01, .15); return m, s
def piece(d):
    """The direction on its own, about 50 s: island, push off, chase, the bridge, caught."""
    i = json.load(open(f"{OUT}/{d}/info.json")); bar = 240 / i["bpm"]; st = {n: load(f"{OUT}/{d}/{n}.wav") for n in ("isle", "swim", "chase", "tell")}; full = st["swim"] + st["chase"]
    order = {"a": [("isle", 0, 6), ("swim", 6, 2), ("full", 0, 8), ("full", 16, 8)], "b": [("isle", 0, 8), ("swim", 8, 2), ("full", 0, 8), ("full", 16, 8), ("full", 24, 8)], "c": [("isle", 0, 4), ("swim", 6, 2), ("full", 0, 4), ("full", 8, 4), ("full", 16, 8)]}[d]; o = []
    for n, a, l in order:
        x = full if n == "full" else st[n]; p = int(a * bar * SR); q = (np.arange(int(l * bar * SR) + 441) + p) % x.shape[1]; y = x[:, q].copy(); y[:, :220] *= np.linspace(0, 1, 220); y[:, -441:] *= np.linspace(1, 0, 441)
        if o: m = o[-1]; m[:, -441:] += y[:, :441]; y = y[:, 441:]
        o.append(y)
    return limit(compress(np.concatenate(o + [load(f"{OUT}/{d}/sting_caught.wav")], 1), -12, 2.0, .015, .15) * 1.12)
if __name__ == "__main__":
    sfx = effects(load(f"{TAKE}/sfx.wav")); save(f"{OUT}/show/sfx_windup.wav", sfx)
    for d in [a for a in sys.argv[1:] if not a.startswith("-")]:
        mu, _ = conduct(d); mu, s = finish(mu, sfx); mu *= 10 ** ((-21.5 - lufs(mu)['I']) / 20); save(f"{OUT}/show/music_{d}.wav", mu); full = limit(mu + s * 10 ** (SFX_DB / 20)); save(f"{OUT}/show/mix_{d}.wav", full); p = piece(d); p = limit(p * 10 ** ((-16 - lufs(p)["I"]) / 20)); save(f"{OUT}/show/piece_{d}.wav", p); print(d, "music", lufs(mu), "mix", lufs(full), "piece", lufs(p), round(p.shape[1] / SR, 1), "s")
        if "--audio-only" not in sys.argv: subprocess.check_call(["ffmpeg", "-y", "-v", "error", "-i", f"{TAKE}/take.mp4", "-i", f"{OUT}/show/mix_{d}.wav", "-map", "0:v", "-map", "1:a", "-c:v", "copy", "-c:a", "aac", "-b:a", "256k", "-shortest", "-movflags", "+faststart", f"{OUT}/show/{d}.mp4"])
