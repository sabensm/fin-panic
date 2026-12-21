#!/bin/zsh
# One-time: Python venv for the clip edit (numpy + Pillow). ffmpeg comes from Homebrew.
cd "${0:A:h}"
python3 -m venv .venv && .venv/bin/pip -q install numpy pillow
