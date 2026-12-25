#!/bin/zsh
# tools/brand/r2/go.sh <script> [KEY=value ...] : one Blender picture, errors only.
f=$1; shift
blender -b --factory-startup -P ${0:A:h}/$f.py -- $@ 2>&1 | grep -E "Error|SAVED|File \"" 
