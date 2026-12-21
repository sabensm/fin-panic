#!/bin/zsh
# Every headless check in one go. Each check prints "FAILS: N"; this prints ALL PASS or the ones that failed.
#   tools/test.sh            parse every script, the services kit tests, the translation check, then every tools/tests/*.gd
# A game adds its own checks as tools/tests/<name>.gd (extends SceneTree, prints FAILS: N, quits).
cd "${0:A:h:h}"
godot --headless --path . --import >/dev/null 2>&1
failed=()
run() {  # $1 label, $2 script
  local out; out=$(tools/run_headless.sh ${SECS:-120} --path . --script "$2" 2>&1)
  local line=$(print -r -- "$out" | grep -E "^FAILS: [0-9]+" | tail -1)
  if [[ $line == "FAILS: 0" ]] && ! print -r -- "$out" | grep -qE "^(SCRIPT )?ERROR"; then
    echo "PASS  $1"
  else
    echo "FAIL  $1  ${line:-no FAILS line}"
    print -r -- "$out" | grep -E "^(FAIL|BAD|TIMEOUT|SCRIPT ERROR|ERROR)" | head -20 | sed 's/^/      /'
    failed+=$1
  fi
}
# Godot 4.7's export writes a script's default over the .tres value when a Packed*Array export defaults to a
# plain [...] literal (Sorry, Mayor shipped daytime light all run): defaults must be PackedXArray([...]).
bad=$(grep -rnE "@export.*: *Packed[A-Za-z0-9]+Array *= *\[" --include='*.gd' scripts addons 2>/dev/null)
if [[ -n $bad ]]; then echo "FAIL  Packed*Array export defaults"; print -r -- "$bad" | sed 's/^/      /'; failed+="packed-defaults"
else echo "PASS  Packed*Array export defaults"; fi
run "parse all scripts" res://tools/parse_all.gd
run "services kit" res://addons/slip3/tests/kit_test.gd
run "screen kit" res://addons/slip3/tests/ui_test.gd
run "loading screen" res://addons/slip3/tests/boot_test.gd
run "kit translations" res://addons/slip3/tests/locale_test.gd
# Every listed language: broken placeholders, missing files (errors); untranslated or long lines (warnings only here,
# errors with `check --release` before submitting).
if (( $+commands[python3] )); then
  out=$(python3 tools/i18n/i18n.py check 2>&1)
  if (( $? == 0 )); then echo "PASS  translations ($(print -r -- "$out" | tail -1))"
  else echo "FAIL  translations"; print -r -- "$out" | grep "^ERROR" | head -20 | sed 's/^/      /'; failed+="translations"; fi
fi
for t in tools/tests/*.gd(N); do run "${t:t:r}" "res://$t"; done
echo
(( ${#failed} )) && { echo "${#failed} check(s) FAILED: ${failed[*]}"; exit 1; } || echo "ALL PASS"
