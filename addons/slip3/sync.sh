#!/bin/zsh
# Copies the shared kit from this template into a game, so one fix reaches every game (no git submodule).
#
#   addons/slip3/sync.sh ~/Development/sorrymayor          copy, then print what changed
#   addons/slip3/sync.sh ~/Development/sorrymayor --check  only say whether the game is behind
#
# Copied: addons/slip3/ (the kit, replaced whole: games never edit it) and the plugin sources in ios/plugins/
# (each wrapper's src, .gdip, build.sh and licences, plus build_all.sh, fetch_sdks.sh, README.md).
# Never touched: the game's scripts/game_services.gd (its keys, products, ad units, save rules; copied once from
# the template if the game has none), built *.xcframework wrappers, the vendor SDKs, export_presets.cfg.
# After a sync: review `git diff`, rebuild changed plugins (it says which), run the game's checks, commit.
set -euo pipefail
TEMPLATE=${0:A:h:h:h}
GAME=${1:?usage: sync.sh <path to a game repo> [--check]}
GAME=${GAME:A}
CHECK=0; [[ ${2:-} == --check ]] && CHECK=1
[[ -f $GAME/project.godot ]] || { echo "no project.godot in $GAME"; exit 1; }
[[ $GAME == $TEMPLATE ]] && { echo "that is the template itself"; exit 1; }

new=$(cat $TEMPLATE/addons/slip3/VERSION)
old=$(cat $GAME/addons/slip3/VERSION 2>/dev/null || echo none)
if (( CHECK )); then
  [[ $old == $new ]] && echo "$GAME: kit $old (current)" || echo "$GAME: kit $old, template has $new"
  exit 0
fi

# The kit, whole (rsync --delete drops files the template removed).
mkdir -p $GAME/addons/slip3
rsync -a --delete --exclude '.DS_Store' $TEMPLATE/addons/slip3/ $GAME/addons/slip3/

# Plugin sources. A wrapper whose sources changed needs rebuilding: list them.
rebuild=()
mkdir -p $GAME/ios/plugins
for f in build_all.sh fetch_sdks.sh README.md; do cp $TEMPLATE/ios/plugins/$f $GAME/ios/plugins/$f; done
for dir in $TEMPLATE/ios/plugins/*(/); do
  name=${dir:t}
  mkdir -p $GAME/ios/plugins/$name
  before=$(cd $GAME/ios/plugins/$name 2>/dev/null && find src *.gdip build.sh -type f 2>/dev/null | sort | xargs cat 2>/dev/null | shasum | cut -c1-12 || true)
  rsync -a --delete --exclude '*.xcframework' --exclude '*.bundle' --exclude '.DS_Store' --exclude 'build/' \
    $dir/ $GAME/ios/plugins/$name/
  after=$(cd $GAME/ios/plugins/$name && find src *.gdip build.sh -type f 2>/dev/null | sort | xargs cat 2>/dev/null | shasum | cut -c1-12)
  [[ $before != $after ]] && rebuild+=($name)
done

# The game's own settings file: copied once, never overwritten.
if [[ ! -f $GAME/scripts/game_services.gd ]]; then
  mkdir -p $GAME/scripts
  cp $TEMPLATE/scripts/game_services.gd $GAME/scripts/game_services.gd
  echo "copied scripts/game_services.gd: fill in this game's keys, products and ad units"
fi

# Autoloads the kit needs, in this order.
missing=()
for a in Save Analytics Sound Store Ads Review; do
  grep -q "^$a=\"\*res://addons/slip3/" $GAME/project.godot || missing+=($a)
done

echo "kit $old -> $new in $GAME"
(cd $GAME && git status --short addons/slip3 ios/plugins 2>/dev/null | head -40) || true
(( ${#rebuild} )) && echo "plugin sources changed: ${rebuild[*]} -> ios/plugins/build_all.sh --force (or each build.sh)"
(( ${#missing} )) && echo "project.godot lacks autoloads: ${missing[*]} (copy the [autoload] block from the template's project.godot)"
echo "next: review git diff, ./build.sh device, run the game's checks, commit"
