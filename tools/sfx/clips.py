"""The clips to listen to:  python3 tools/sfx/clips.py a b c   (after show.py)  ->  tools/out/sfx/listen/
Each direction over the run with music, without, and its sounds alone; plus every sound side by side, A then B then C."""
import subprocess
from show import *
from PIL import Image, ImageDraw, ImageFont
L = OUT + "/listen"; os.makedirs(L, exist_ok=True); C_ = OUT + "/cards"; os.makedirs(C_, exist_ok=True)
SAY = dict(splash="Splash", stroke="Swimming", sprint="Sprint", arrive="Shark arrives", windup="Wind-up, then strike", perfect="Perfect dodge", shell="A run of shells", coconut="Coconut", island="Island", caught="Caught")
def font(px):
    for f in (HERE_ + "/../../assets/fonts/fredoka-700.woff2", "/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf", "/System/Library/Fonts/Helvetica.ttc"):
        try: return ImageFont.truetype(f, px)
        except OSError: pass
HERE_ = os.path.dirname(os.path.abspath(__file__))
def card(name, top, big, small=""):
    im = Image.new("RGB", (720, 720), "#42C4F5"); d = ImageDraw.Draw(im); d.rounded_rectangle((50, 190, 670, 530), 44, "#FFF6E6")
    for txt, px, y, c in ((top, 40, 250, "#FF6B4A"), (big, 58, 350, "#13324A"), (small, 34, 450, "#13324A")): d.text((360, y), txt, font=font(px), fill=c, anchor="mm")
    p = f"{C_}/{name}.png"; im.save(p); return p
def movie(cards, wav, out):
    """cards: [(start s, png)]; each stays up until the next."""
    end = float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", wav])); t = [c[0] for c in cards] + [end]; t[0] = 0
    open(C_ + "/list.txt", "w").write("".join(f"file '{p}'\nduration {t[i + 1] - t[i]:.3f}\n" for i, (_, p) in enumerate(cards)) + f"file '{cards[-1][1]}'\n")
    subprocess.check_call(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", C_ + "/list.txt", "-i", wav, "-r", "30", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "256k", "-shortest", "-movflags", "+faststart", out])
def over(wav, out): subprocess.check_call(["ffmpeg", "-y", "-v", "error", "-i", BED + "/take.mp4", "-i", wav, "-map", "0:v", "-map", "1:a", "-c:v", "libx264", "-preset", "medium", "-crf", "23", "-t", "46.5", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", out])
def compare(ds):
    o = np.zeros(secs(.4)); t = .4; cards = []; seed(4); Ms = [(d, importlib.import_module("dir_" + d)) for d in ds]
    for k in SAY:
        for d, M in Ms:
            cards.append((t - .3, card(f"cmp_{k}_{d}", SAY[k], f"{d.upper()}. {M.TITLE}")))
            if k == "shell":
                for s in range(7): o = add(o, t, make(M, k, 0, step=s)); t += .16
                t += .4
            elif k == "stroke":
                for s in range(6): o = add(o, t, make(M, k, s) * 2.5); t += .38
            else:
                for i in range(2):
                    x = np.concatenate([make(M, k, i, dur=.65), make(M, "strike", i)]) if k == "windup" else make(M, k, i); o = add(o, t, x); t += len(x) / SR + .35
            t += .55
    w = SHOW + "/compare.wav"; save(w, limit(np.array([o, o]), .97)); movie(cards, w, L + "/0_Every_sound_side_by_side.mp4"); print("compare", round(t, 1), "s")
if __name__ == "__main__":
    ds = sys.argv[1:]; (compare(ds) if len(ds) > 1 else None)
    for d in ds:
        M = importlib.import_module("dir_" + d); n = f"{L}/{d.upper()}_{M.TITLE.replace(' ', '_')}"; marks = json.load(open(f"{SHOW}/{d}_reel.json"))
        over(f"{SHOW}/{d}_band.wav", n + "_1_with_music.mp4"); over(f"{SHOW}/{d}_off.wav", n + "_2_music_off.mp4"); movie([(t - .2, card(f"{d}_{k}", f"{d.upper()}. {M.TITLE}", SAY[k])) for t, k in marks], f"{SHOW}/{d}_reel.wav", n + "_3_sounds_alone.mp4")
        for s, nm in (("surf", "Undertow"), ("shark", "Rubber_Shark")): subprocess.check_call(["ffmpeg", "-y", "-v", "error", "-i", f"{SHOW}/{d}_{s}.wav", "-c:a", "aac", "-b:a", "256k", f"{n}_4_over_{nm}.m4a"])
    if os.path.exists(BED + "/today.wav"): over(BED + "/today.wav", L + "/Today_the_game_as_it_is.mp4")
