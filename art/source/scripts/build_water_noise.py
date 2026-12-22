"""The water's one picture (bible MT-3): 256 px, tiles both ways. Run: python3 art/source/scripts/build_water_noise.py
R = big soft patches, G = sun net (bright at the borders between cells), B = finer soft noise. All seeded."""
import os

import numpy as np
from PIL import Image

N = 256
rng = np.random.default_rng(7)
y, x = np.mgrid[0:N, 0:N] / N


def soft(cells):
    """Smooth value noise that tiles."""
    g = rng.random((cells, cells))
    fx, fy = x * cells, y * cells
    ix, iy = fx.astype(int), fy.astype(int)
    tx, ty = fx - ix, fy - iy
    tx, ty = tx ** 3 * (tx * (6 * tx - 15) + 10), ty ** 3 * (ty * (6 * ty - 15) + 10)
    a, b = g[iy % cells, ix % cells], g[iy % cells, (ix + 1) % cells]
    c, d = g[(iy + 1) % cells, ix % cells], g[(iy + 1) % cells, (ix + 1) % cells]
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


def level(a):
    lo, hi = np.percentile(a, [0.5, 99.5])
    return np.clip((a - lo) / (hi - lo), 0, 1)


patches = level(soft(5) * .62 + soft(10) * .28 + soft(20) * .10)
fine = level(soft(9) * .65 + soft(18) * .35)
cells = 7
pts = (np.stack(np.meshgrid(np.arange(cells), np.arange(cells)), -1).reshape(-1, 2) + .5 + rng.uniform(-.36, .36, (cells * cells, 2))) / cells
wx, wy = x + (soft(6) - .5) * .05, y + (soft(6) - .5) * .05
near = []
for px, py in pts:
    dx, dy = np.abs(wx - px) % 1, np.abs(wy - py) % 1
    near.append(np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy)))
near = np.sort(np.array(near), axis=0)
edge = (near[1] - near[0]) * cells
net = np.clip(1 - edge / .42, 0, 1) ** 1.5
out = os.path.join(os.path.dirname(__file__), "..", "..", "..", "assets", "textures", "water_noise.png")
Image.fromarray((np.stack([patches, net, fine], -1) * 255 + .5).astype(np.uint8)).save(out, optimize=True)
print("SAVED", os.path.abspath(out))
