#!/usr/bin/env python3
"""Checks the store pack against Apple's specs before upload: screenshot sizes and count (RGB, no alpha),
listing art sizes, preview videos (H.264 High, 15-30 s, 30 fps, AAC 48 kHz stereo, exact pixel size).

usage: python3 tools/store/check_assets.py [root]     default root tools/store/out
Looks for <root>/studio/<slot>/*.png, <root>/studio/listing/*.png and <root>/preview/<dev>.mp4.
Needs Pillow (pip install pillow) and ffprobe. Prints ALL OK or one line per problem.
"""
import glob, json, os, subprocess, sys

SHOTS = {"iphone-6.9": (1320, 2868), "iphone-6.3": (1206, 2622), "ipad-13": (2064, 2752)}
LISTING = {"header": (3840, 1646), "search": (3840, 2560), "universal": (5244, 2950)}
VIDEOS = {"vid_iphone": (886, 1920), "vid_ipad": (1200, 1600)}


def video_problems(path, want, info):
    """Problems with one preview, from ffprobe's JSON. Pure, so it can be tested without a video."""
    bad = []
    vs = [s for s in info["streams"] if s["codec_type"] == "video"]
    aus = [s for s in info["streams"] if s["codec_type"] == "audio"]
    if not vs:
        return [f"{path}: no video stream"]
    v = vs[0]
    if (v["width"], v["height"]) != want:
        bad.append(f"{path}: {v['width']}x{v['height']} != {want[0]}x{want[1]}")
    if v["codec_name"] != "h264" or v.get("profile") != "High":
        bad.append(f"{path}: {v['codec_name']} {v.get('profile')} (want h264 High)")
    if v["r_frame_rate"] != "30/1":
        bad.append(f"{path}: {v['r_frame_rate']} fps (want 30)")
    dur = float(info["format"]["duration"])
    if not 15.0 <= dur <= 30.0:
        bad.append(f"{path}: {dur:.1f} s (want 15-30)")
    if not aus or aus[0]["codec_name"] != "aac" or str(aus[0]["sample_rate"]) != "48000" or aus[0]["channels"] != 2:
        bad.append(f"{path}: audio {aus[0]['codec_name'] if aus else 'missing'} (want AAC 48 kHz stereo)")
    return bad


def main(root):
    from PIL import Image
    root = os.path.expanduser(root)
    bad = []

    def png(path, want):
        im = Image.open(path)
        if im.size != want:
            bad.append(f"{path}: {im.size[0]}x{im.size[1]} != {want[0]}x{want[1]}")
        if im.mode != "RGB":
            bad.append(f"{path}: mode {im.mode} (want RGB, no alpha)")

    for slot, want in SHOTS.items():
        fs = sorted(glob.glob(f"{root}/studio/{slot}/*.png"))
        # Only the 6.9" iPhone set is required (Apple scales it down); the others are checked when made.
        if (fs or slot == "iphone-6.9") and not 3 <= len(fs) <= 10:
            bad.append(f"{slot}: {len(fs)} screenshots (Apple takes 3-10)")
        for f in fs:
            png(f, want)
    for kind, want in LISTING.items():
        for f in glob.glob(f"{root}/studio/listing/{kind}-*.png"):
            png(f, want)
    for dev, want in VIDEOS.items():
        p = f"{root}/preview/{dev}.mp4"
        if not os.path.exists(p):
            continue  # previews are optional
        info = json.loads(subprocess.run(["ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", p],
                                         capture_output=True, text=True).stdout)
        bad += video_problems(p, want, info)
    print("\n".join(bad) if bad else "ALL OK")
    return 1 if bad else 0


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "out")))
