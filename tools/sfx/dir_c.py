"""C. BIG MOUTH. One person making every noise with their mouth, like a kid playing sharks in the bath."""
from kit import *
NAME, TITLE = "c", "Big Mouth"
PENT = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21]
def say(d, pitch, vow, loud=None, **k): return voice(d, pitch, vow, loud or [(0, 0), (0.02, 1), (d * 0.75, 0.9), (d, 0)], **k)
def psh(d, lo=600, hi=2500): n = secs(d * 3.2); t = T(n); return svf(noise(n), lo + (hi - lo) * np.exp(-t / (d * 0.9)), 1.1, 1) * np.minimum(1, t / 0.008) * np.exp(-t / d) * 1.4 + 0.4 * bq(noise(n), "bp", 1500, 1.5) * np.exp(-t / d) * np.minimum(1, t / .008)
def pah(f=420): return mix((0, pop(f, 0.018, 0.5, 0.5)), (0, slap(0.008, 300, 2500), 0.6))
def cheek(f, g=1.0): return mix((0, pop(f, 0.030, 0.9, 0.10), g), (0, pop(f * 2.7, 0.009, 0.4, 0.3), 0.35 * g))
def tock(f=1150): n = secs(0.07); t = T(n); return (sweep(f * (1 + .25 * np.exp(-t / .004))) * np.exp(-t / 0.010) + 0.6 * sweep(np.full(n, f * 2.15)) * np.exp(-t / 0.006)) * np.minimum(1, t / 0.0006)
def splash_(i=0): return mix((0, pah(330), 1.0), (0.012, psh(0.13), 0.8), (0.02, say(0.20, [(0, 57), (.2, 48)], [(0, "u"), (.2, "o")], [(0, 0), (.02, .7), (.2, 0)], breath=.4), 0.45), (0.24, cheek(380), 0.5), (0.33, cheek(520), 0.35))
def stroke(i=0): r = R(); return mix((0, psh(0.032, 500 + r.uniform(-60, 60), 2200), 0.7), (0.0, pop(260 + r.uniform(-30, 40), 0.014, 0.6, 0.1), 0.45))
def sprint(i=0): k = 1.5 * (i % 3); return mix((0, lips(0.36, [(0, 22), (0.36, 34)], [(0, 0), (0.03, 1), (0.25, 1), (0.36, 0)], [(0, 50 + k), (0.36, 62 + k)]), 1.0), (0, psh(0.09, 700, 3000), 0.35))
def arrive(kind="great_white", i=0):
    uh = lambda m: say(0.12, [(0, m), (.12, m - 1)], [(0, "a")], [(0, 0), (.006, 1), (.09, .9), (.12, 0)], press=.8); oh = lambda m, d=.30: say(d, [(0, m + 2), (.05, m), (d, m - 2.5)], [(0, "o"), (d, "u")], [(0, 0), (.006, 1), (d * .5, .85), (d, 0)], press=.7)
    if kind == "hammerhead": return mix((0, uh(74)), (0.15, uh(74)), (0.30, oh(71)))
    if kind == "tiger": return mix((0, say(0.42, [(0, 60), (.3, 67), (.42, 64)], [(0, "o"), (.2, "a"), (.42, "o")], growl=.75, press=.9)))
    return mix((0, uh(74)), (0.19, oh(71)))
def windup(dur, lock, i=0):
    """'ooooooWEHHH': up and up, then held, shaking."""
    x = voice(dur, [(0, 62), (lock * .5, 69), (lock, 79), (dur, 79.5)], [(0, "u"), (lock * .45, "u"), (lock, "e"), (dur, "e")], [(0, 0), (.02, .55), (lock, 1), (dur - .01, 1), (dur, .6)], breath=.10, press=.8, bw=1.0); n = len(x); t = T(n); u = np.minimum(1, t / lock)
    return swell(x, (0, .3), (lock, 1), (dur, .9)) * (1 - (0.10 + 0.40 * u) * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(9 + 11 * u) / SR))) * ramp(n, .004, .008)
def circle(dur, i=0): 
    k = np.arange(0, dur, .21); return say(dur, [(float(a) + b, m) for a in k for b, m in ((0, 57 + 3 * a), (.1, 61 + 3 * a))], [(0, "m"), (dur, "u")], growl=.5, breath=.2)
def strike(i=0):
    """'NYEEEOOOWW': a toy plane going past the ear."""
    return mix((0, pah(520), 0.6), (0.0, voice(0.44, [(0, 79), (.08, 77), (.44, 53)], [(0, "i"), (.09, "e"), (.20, "a"), (.44, "u")], [(0, .5), (.02, 1), (.2, .9), (.44, 0)], growl=.35, press=.9, breath=.16)), (0, psh(0.10, 900, 5000), 0.4))
def perfect(i=0): return mix((0, say(0.13, [(0, 69), (.1, 74), (.13, 74)], [(0, "w"), (.06, "u")], press=.6), .9), (0.14, say(0.32, [(0, 74), (.07, 83), (.16, 82), (.32, 76)], [(0, "h"), (.04, "u"), (.32, "u")], [(0, 0), (.03, 1), (.18, .9), (.32, 0)], breath=.2, press=.6)), (0.14, cheek(1175), .35))
def shell(step=0): f = float(hz(79 + PENT[step])); return mix((0, cheek(f)), (0, pop(f * 0.5, 0.022, 0.5, 0.1), 0.15), (0.004, pop(f * 2, 0.012, 0.2, 0), 0.3))
def coconut(i=0): return mix((0, say(0.30, [(0, 65), (.08, 72), (.18, 74), (.30, 69)], [(0, "y"), (.07, "a"), (.17, "a"), (.23, "m"), (.30, "m")], [(0, 0), (.02, .7), (.08, 1), (.2, .8), (.30, 0)])), (0.0, tock(900), 0.4))
def tube(i=0): return mix((0, psh(.05, 1500, 4000), .6), (0.10, psh(.05, 1800, 4500), .7), (.20, cheek(620)), (.20, cheek(930), .5))
def tubepop(i=0): return mix((0, pah(300), 1.4), (0, slap(.014, 300, 6000), 1.2), (.05, lips(.5, [(0, 55), (.5, 24)], [(0, 1), (.3, .8), (.5, 0)], [(0, 69), (.5, 50)]), .8))
def island(i=0): return mix((0, cheek(420), .5), (0.05, say(0.80, [(0, 71), (.12, 74), (.8, 62)], [(0, "h"), (.06, "a"), (.6, "A"), (.8, "h")], [(0, 0), (.08, .9), (.35, .8), (.8, 0)], breath=.28, press=.25, vib=.15)), (0.55, psh(.16, 700, 2500), .25))
def caught(i=0): return mix((0, tock(760), 1.0), (0.0, pah(380), 0.9), (0.05, say(0.17, [(0, 67), (.17, 50)], [(0, "o"), (.17, "u")], press=.6), .9), (0.20, bubble(330, 2.2, 1.6), .7), (0.33, say(0.26, [(0, 41), (.1, 45), (.26, 40)], [(0, "o"), (.12, "a"), (.26, "o")], growl=.85, press=.9, breath=.2), .8))
def sting(i=0): return say(0.26, [(0, 72), (.05, 81), (.26, 70)], [(0, "a"), (.12, "a"), (.26, "u")], press=.9)
def horn(i=0): h = lambda d: say(d, [(0, 64), (d, 64)], [(0, "m"), (.03, "e"), (d, "e")], press=1.0); return mix((0, h(.15)), (.2, h(.26)))
def motor(i=0): return lips(0.9, [(0, 20), (.9, 34)], [(0, 0), (.3, 1), (.7, .8), (.9, 0)], [(0, 43), (.9, 52)])
def hop(i=0): return say(.13, [(0, 74), (.13, 81)], [(0, "u"), (.13, "u")])
def leap(i=0): return say(.42, [(0, 67), (.3, 79), (.42, 81)], [(0, "w"), (.15, "i"), (.42, "i")])
def tap(i=0): return tock(1000)
