#!/usr/bin/env python3
"""A contact sheet: images side by side at one height, to look over a set at a glance.
usage: python3 tools/store/contact.py <dir> <out.png> [height=600] [files...]   (default: every PNG/JPG in dir)
Needs Pillow."""
import glob, os, sys
from PIL import Image

d, out = sys.argv[1], sys.argv[2]
h = int(sys.argv[3]) if len(sys.argv) > 3 else 600
files = [os.path.join(d, f) for f in sys.argv[4:]] or sorted(glob.glob(f"{d}/*.png") + glob.glob(f"{d}/*.jpg"))
ims = [Image.open(f).convert("RGB") for f in files]
ims = [im.resize((max(1, im.width * h // im.height), h)) for im in ims]
gap = 16
sheet = Image.new("RGB", (sum(i.width for i in ims) + gap * (len(ims) + 1), h + 2 * gap), "white")
x = gap
for im in ims:
    sheet.paste(im, (x, gap))
    x += im.width + gap
sheet.save(out)
print("wrote", out)
