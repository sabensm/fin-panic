"""The logo's own alphabet: every letter is a run of fat tube along a drawn centre line, so the same drawing gives the
inflated 3D letters here and the flat vector marks (flat.py). Cap height H, tube radius r."""
import math
H, r = 2.0, .295
T, B, M = H - r, r, H / 2


def arc(cx, cy, rx, ry, a0, a1, n=28):
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


w = .84
GLYPHS = {  # strokes, advance width
    "H": ([[(r, B), (r, T)], [(r + w, B), (r + w, T)], [(r, M), (r + w, M)]], w + 2 * r),
    "M": ([[(r, B), (r + .04, T), (r + .56, B + .42), (r + 1.08, T), (r + 1.12, B)]], 1.12 + 2 * r),
    "P": ([[(r, B), (r, T), (r + .38, T)] + arc(r + .38, T - .43, .45, .43, 90, -90) + [(r, T - .86)]], .82 + 2 * r),
    "A": ([[(r, B), (r + .58, T), (r + 1.16, B)], [(r + .24, B + .26), (r + .92, B + .26)]], 1.16 + 2 * r),
    "S": ([arc(r + .42, (T + M) / 2, .42, (T - M) / 2, 38, 270, 30) + arc(r + .42, (B + M) / 2, .44, (M - B) / 2, 90, -142, 30)], .84 + 2 * r),
    "E": ([[(r + .68, T), (r, T), (r, B), (r + .68, B)], [(r, M), (r + .56, M)]], .68 + 2 * r),
}
RING = H / 2 + .03  # outside radius of the O and of the bitten C
