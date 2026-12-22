"""Lays a direction's effects over the filmed demo run, the way the game would play them.
python3 tools/sfx/show.py a b c d    ->  tools/out/sfx/show/: <x>_{band,surf,shark,off}.wav and a reel of single sounds
Needs tools/sfx/record_beds.sh first."""
import sys, json, subprocess, importlib
from kit import *
from mix import load, save, lufs, limit
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../out/sfx"); BED = OUT + "/bed"; SHOW = OUT + "/show"
SONGS = ("band", "surf", "shark")
# How loud each effect is: the loudest 0.1 s, K-weighted (LUFS). Same for every direction, so only the sound differs.
# Who matters most is loudest: warning and strike, then what happened to you, then rewards, then your own noises.
LEVEL = dict(windup=-12, strike=-11.5, arrive=-12, caught=-9, perfect=-11.5, tubepop=-10.5, sting=-13, horn=-13, island=-13.5, splash=-12.5, coconut=-14, tube=-14, shell=-17, sprint=-18.5,
             circle=-17, motor=-19, leap=-18, hop=-17, tap=-20, stroke=-27)
CAP = 0.55  # -5 dBFS: room for the music and one more effect on top
STEP_BACK = 5.0  # dB: other effects drop this much while a wind-up is on. The music never does.
def kw(x): return bq(bq(x, "hs", 1682, .707, 4.0), "hp", 38, 0.5)
def loud(x, w=0.1): y = np.concatenate([kw(x), np.zeros(secs(w))]) ** 2; c = np.cumsum(y); k = secs(w); return -0.691 + 10 * np.log10(max((c[k:] - c[:-k]).max() / k, 1e-12)) + 3.01  # +3: the same sound in both ears
def events():
    log = json.load(open(BED + "/music_log.json")); f = log["record_from"]; tk = log["ticks"]; sec = lambda t: (t - f) / 60; ev = [(sec(e["t"]), e["kind"], e["item"]) for e in log["events"]]; end = min(sec(tk[-1][0]), 46.5); o = []
    chain = 0; last = -9; typ = {round(sec(t[0]), 3): t[5] for t in tk}; at = lambda s: tk[min(len(tk) - 1, max(0, int(round(s * 60 + f)) - tk[0][0]))]
    for t, k, item in ev:
        if k == "start": o += [(t + .42, "hop", {}), (t + .90, "leap", {})]
        elif k == "push_off": o.append((t, "splash", {}))
        elif k == "shark_appear": o.append((t, "arrive", {"kind": at(t + .05)[5]}))
        elif k == "pickup" and item in ("shell", "nut"): chain = min(chain + 1, 9) if t - last < .9 else 0; last = t; o.append((t, "shell", {"step": chain}))
        elif k == "pickup": o.append((t, "tube" if item == "tube" else "coconut", {}))
        elif k == "tube_pop": o.append((t, "tubepop", {}))
        elif k in ("perfect", "island", "caught", "sting", "sprint"): o.append((t, k, {}))
        elif k == "boat_horn": o.append((t, "horn", {}))
        elif k == "boat_go": o.append((t, "motor", {}))
    spans = []; s0 = None  # wind-ups and strikes come from the shark's state: the hammerhead warns before every sweep
    for a, b in zip(tk, tk[1:] + [[tk[-1][0] + 1] + [None] * 20]):
        if a[6] != b[6] or b[1] is None:
            if s0 and a[6] in ("gw_tell", "bl_tell", "hh_pause", "tg_face", "bl_lineup"): spans.append((sec(s0), sec(b[0]) if b[0] else end)); o.append((sec(s0), "windup", {"dur": sec(b[0]) - sec(s0)}))
            if s0 and a[6] == "tg_wide": o.append((sec(s0), "circle", {"dur": sec(b[0]) - sec(s0)}))
            if b[6] in ("gw_lunge", "hh_leg", "tg_charge", "bl_charge", "bl_ram"): o.append((sec(b[0]), "strike", {}))
            s0 = b[0]
        elif s0 is None: s0 = a[0]
        if b[1] is not None and a[2] == b[2] == 1 and b[14] and not b[13] and int(a[10] / np.pi) != int(b[10] / np.pi): o.append((sec(b[0]), "stroke", {}))
    return sorted(o, key=lambda e: (e[0], e[1])), spans, end
def make(M, k, i=0, **a):
    if k == "windup": d = a["dur"]; x = M.windup(d, max(.12, d - .25), i); x = bq(bq(x, "hp", 110), "lp", 9500)
    elif k == "circle": x = tidy(M.circle(a["dur"], i))
    elif k == "shell": x = tidy(M.shell(a.get("step", 0)))
    elif k == "arrive": x = tidy(M.arrive(a.get("kind") or "great_white", i))
    else: x = tidy(getattr(M, k + "_" if k == "splash" else k)(i))
    for _ in range(3):  # to its level, with no spike over CAP: a phone would only clip it
        x = x * 10 ** ((LEVEL[k] - loud(x)) / 20); pk = np.abs(x).max()
        if pk <= CAP: break
        x = limit(np.array([x, x]), CAP)[0]
    return x
def lay(M):
    ev, spans, end = events(); n = secs(end); o = np.zeros(n); by = {}; cnt = {}; seed(5); starts = []
    for t, k, a in ev:
        if t < 0 or t >= end: continue
        i = cnt[k] = cnt.get(k, 0) + 1; x = make(M, k, i, **a); g = 1.0
        if k not in ("windup", "strike", "caught", "perfect", "tubepop") and any(s - .02 <= t < e for s, e in spans): g = 10 ** (-STEP_BACK / 20)
        s = secs(t) - 1 if t > 0 else 0; m = min(len(x), n - s); o[s:s + m] += g * x[:m]; by.setdefault(k, []).append((t, m / SR)); starts.append((t, len(x) / SR, k))
    return o, by, starts, spans
def reel(M):
    """Every sound of the core set alone, twice (two takes), a shell run of eight, and wind-ups into strikes."""
    o = np.zeros(secs(.3)); t = .3; marks = []; seed(9)
    def put(x, gap): nonlocal o, t; o = add(o, t, x); t += len(x) / SR + gap
    for k, how in (("splash", 2), ("stroke", 6), ("sprint", 2), ("arrive", "types"), ("windup", 2), ("perfect", 2), ("shell", "run"), ("coconut", 2), ("island", 2), ("caught", 2)):
        marks.append((round(t, 2), k))
        if k == "windup":
            for d in (.65, .45): put(make(M, k, 0, dur=d), 0); put(make(M, "strike", 1), .45)
        elif how == "types":
            for q in ("great_white", "hammerhead", "tiger"): put(make(M, k, 0, kind=q), .4)
        elif how == "run":
            for s in range(8): x = make(M, k, 0, step=s); o = add(o, t, x); t += .16
            t += .5
        else:
            for i in range(how): put(make(M, k, i), .13 if k == "stroke" else .4)
        t += .35
    return o, marks
if __name__ == "__main__":
    os.makedirs(SHOW, exist_ok=True); beds = {s: load(f"{BED}/{s}.wav") for s in SONGS}
    for d in sys.argv[1:]:
        M = importlib.import_module("dir_" + d); fx, by, _, _ = lay(M); save(f"{SHOW}/{d}_off.wav", np.array([fx, fx])); print(d, M.TITLE, "effects alone", lufs(np.array([fx, fx])), {k: len(v) for k, v in by.items()})
        for s, b in beds.items():
            n = min(len(fx), b.shape[1]); m = b[:, :n] + fx[:n]; print("  over", s, "music", lufs(b)["I"], "peak before any limiter", round(20 * np.log10(np.abs(m).max()), 1), "dB"); save(f"{SHOW}/{d}_{s}.wav", limit(m, .97))
        r, marks = reel(M); save(f"{SHOW}/{d}_reel.wav", limit(np.array([r, r]), .97)); json.dump(marks, open(f"{SHOW}/{d}_reel.json", "w"))
