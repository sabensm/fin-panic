#!/bin/zsh
# Downloads the six CC0 instrument sets (0.8 GB, about a minute) into tools/out/music/samples, which git ignores.
# Only needed to re-render the songs (tools/music) or remake the sound effects (tools/sfx/final.py): the game ships
# the finished audio. Sources and licences: assets/third_party/LICENSES.md. samples.cfg lists the single files taken
# from Virtuosity Drums and VCSL, pinned to a commit. Tested 2026-12-22: 1,861 files, identical to the first download.
#   tools/music/get_samples.sh [another fin-panic checkout]
set -euo pipefail
HERE=${0:A:h}; ROOT=${1:-$HERE/../..}; S=${ROOT:A}/tools/out/music/samples
mkdir -p $S/{nylon,eguitar,pbass,meatbass}
touch $S/.gdignore   # or Godot imports every sample
cd $S
get() { curl -sfL -o "$1.part" "$2"; bsdtar -xf "$1.part" -C $1; rm "$1.part"; }
get nylon "https://freepats.zenvoid.org/Guitar/SpanishClassicalGuitar/SpanishClassicalGuitar-SFZ+FLAC-20190618.7z" &
get eguitar "https://github.com/freepats/electric-guitar-FSBS-clean/releases/download/2026-08-07/EGuitarFSBS-clean-SFZ+FLAC-20260807.7z" &
get pbass "https://github.com/freepats/electric-bass-YR/releases/download/2019-09-30/PickedBassYR-SFZ+FLAC-20190930.7z" &
get meatbass "https://github.com/sfzinstruments/karoryfer.meatbass/releases/download/v1.001/Karoryfer.Meatbass.v1.001.zip" &
curl -sfL -Z --parallel-max 24 --create-dirs -K $HERE/samples.cfg &
wait
N=$(find . -type f ! -name .gdignore ! -name .DS_Store | wc -l | tr -d ' ')
[[ $N == 1861 ]] && echo "OK: $N files in $S" || { echo "FAIL: $N files in $S, expected 1861: run it again"; exit 1; }
