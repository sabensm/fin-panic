"""Where this game's clips go and what they are called. Shared by tools/capture/*.sh and tools/edit/edit.py.

  python3 tools/edit/clipcfg.py media    -> the marketing folder (raw takes, masters, covers, stills)
  python3 tools/edit/clipcfg.py prefix   -> the file name prefix (GGF for Golf Gone Far)
  python3 tools/edit/clipcfg.py title    -> the game's name from project.godot

Env overrides: SLIP3_MEDIA (folder), CLIP_PREFIX, CLIP_FONT, CLIP_MUSIC, CLIP_WORDMARK.
Default folder: ~/App Resources/<game name>/marketing, never the repo (finished media stays out of git).
"""
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def title() -> str:
    try:
        text = (ROOT / "project.godot").read_text(encoding="utf-8")
    except OSError:
        return "Game"
    m = re.search(r'^config/name="(.*)"', text, re.M)
    name = m.group(1) if m else ""
    return name if name and "{{" not in name else "Game"


def media() -> Path:
    env = os.environ.get("SLIP3_MEDIA")
    if env:
        return Path(env).expanduser()
    return Path.home() / "App Resources" / title() / "marketing"


def prefix(cfg: dict | None = None) -> str:
    p = os.environ.get("CLIP_PREFIX") or (cfg or {}).get("prefix")
    if p:
        return str(p)
    words = re.findall(r"[A-Za-z0-9]+", title())
    return "".join(w[0].upper() for w in words) or "CLIP"


def font(cfg: dict | None = None) -> tuple[str | None, int, int]:
    """(path, heavy index, bold index). The indexes only mean something for a .ttc collection."""
    want = os.environ.get("CLIP_FONT") or (cfg or {}).get("font")
    if want:
        p = Path(want)
        if not p.is_absolute():
            p = ROOT / p
        if p.exists():
            return str(p), 0, 0
        print(f"clipcfg: font {want} not found, using a system font", file=sys.stderr)
    for path, heavy, bold in [
        ("/System/Library/Fonts/Avenir Next.ttc", 8, 0),
        ("/System/Library/Fonts/Supplemental/Arial Black.ttf", 0, 0),
        ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 0, 0),
    ]:
        if Path(path).exists():
            return path, heavy, bold
    return None, 0, 0


def optional_path(env_key: str, cfg_value) -> Path | None:
    v = os.environ.get(env_key) or cfg_value
    if not v:
        return None
    p = Path(str(v)).expanduser()
    if not p.is_absolute():
        p = ROOT / p
    return p if p.exists() else None


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "media"
    print({"media": lambda: str(media()), "prefix": prefix, "title": title}[what]())
