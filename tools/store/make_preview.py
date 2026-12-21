#!/usr/bin/env python3
"""Encodes an App Store preview from the reel frames (reel.gd) with sound: each segment's real game sound cut
from its take's Movie Maker recording at the moment the footage was cut, plus an optional music bed.

usage: python3 tools/store/make_preview.py [tools/store/reel.json] [out.mp4]
Default out: tools/store/out/preview/<dev>.mp4 (copy it to ~/App Resources/<Game>/, not the repo).
LOCALE=de reads and writes under tools/store/out/de/ instead (the German reel and takes).
Takes record sound only when run with MOVIE=tools/store/out/takes/<dev>/<take>.avi; a take with no .avi is silent.
Output: H.264 High@4.0, 30 fps CFR, ~11 Mbps, BT.709, AAC-LC 256 kbps 48 kHz stereo at -16 LUFS (Apple's spec).
Needs ffmpeg.
"""
import json, os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LOCALE = "" if os.environ.get("LOCALE", "en") == "en" else os.environ["LOCALE"]
FPS = 30.0
FADE = 0.12


def res(p):
    return p if os.path.isabs(p) else os.path.join(ROOT, p.replace("res://", ""))


def audio_filters(cuts, length, music, music_gain, lufs, avi_for):
    """The ffmpeg inputs and filter graph for the mix. Pure, so a test can read it."""
    inputs, filters, mix = [], [], []
    for i, c in enumerate(cuts):
        avi = avi_for(c["take"])
        if not avi:
            continue
        idx = len(inputs) // 2
        inputs += ["-i", avi]
        src = c["first_movie_frame"] / FPS + c["in"]
        d = c["dur"]
        ms = int(round(c["t"] * 1000))
        filters.append(f"[{idx}:a]atrim=start={src:.4f}:duration={d:.4f},asetpts=PTS-STARTPTS,"
                       f"afade=t=in:d={FADE},afade=t=out:st={max(d - FADE, 0):.4f}:d={FADE},"
                       f"volume={c.get('gain', 1.0)},adelay={ms}|{ms}[s{i}]")
        mix.append(f"[s{i}]")
    if music:
        idx = len(inputs) // 2
        inputs += ["-stream_loop", "-1", "-i", music]
        filters.append(f"[{idx}:a]atrim=duration={length:.4f},asetpts=PTS-STARTPTS,volume={music_gain}[m]")
        mix.append("[m]")
    if not mix:  # a silent preview still needs a stereo track
        idx = len(inputs) // 2
        inputs += ["-f", "lavfi", "-t", f"{length:.4f}", "-i", "anullsrc=r=48000:cl=stereo"]
        filters.append(f"[{idx}:a]anull[z]")
        mix.append("[z]")
    filters.append(f"{''.join(mix)}amix=inputs={len(mix)}:normalize=0:duration=longest,apad,"
                   f"atrim=duration={length:.4f},afade=t=out:st={max(length - 0.8, 0):.3f}:d=0.8,"
                   f"loudnorm=I={lufs}:TP=-1.5:LRA=11,aresample=48000,aformat=channel_layouts=stereo[aout]")
    return inputs, filters


def main(cfg_path="res://tools/store/reel.json", out_path=None):
    cfg = json.load(open(res(cfg_path)))
    dev = cfg.get("dev", "vid_iphone")
    out = "res://tools/store/out" + (f"/{LOCALE}" if LOCALE else "")
    reel_dir = res(f"{out}/reel/{dev}")
    reel = json.load(open(os.path.join(reel_dir, "reel.json")))
    length = reel["frames"] / FPS
    out_path = out_path or res(f"{out}/preview/{dev}.mp4")
    os.makedirs(os.path.dirname(out_path), exist_ok=True)

    def avi_for(take):
        p = res(f"{out}/takes/{dev}/{take}.avi")
        return p if os.path.exists(p) else None

    music = res(cfg["music"]) if cfg.get("music") else None
    inputs, filters = audio_filters(reel["cuts"], length, music, cfg.get("music_gain", 0.5), cfg.get("lufs", -16), avi_for)
    wav = out_path.rsplit(".", 1)[0] + ".wav"
    subprocess.run(["ffmpeg", "-y", "-v", "error", *inputs, "-filter_complex", ";".join(filters), "-map", "[aout]",
                    "-t", f"{length:.4f}", wav], check=True)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-framerate", "30", "-i", os.path.join(reel_dir, "%04d.jpg"), "-i", wav,
                    "-c:v", "libx264", "-profile:v", "high", "-level:v", "4.0", "-pix_fmt", "yuv420p", "-preset", "slow",
                    "-b:v", "11M", "-maxrate", "12M", "-bufsize", "24M", "-r", "30", "-g", "30",
                    "-color_primaries", "bt709", "-color_trc", "bt709", "-colorspace", "bt709",
                    "-c:a", "aac", "-b:a", "256k", "-ar", "48000", "-ac", "2",
                    "-movflags", "+faststart", "-shortest", out_path], check=True)
    os.remove(wav)
    # The poster frame Apple shows before play: the end card's last frame.
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", os.path.join(reel_dir, f"{reel['frames'] - 1:04d}.jpg"),
                    out_path.rsplit(".", 1)[0] + "-poster.png"], check=True)
    print("wrote", out_path)


if __name__ == "__main__":
    main(*sys.argv[1:3])
