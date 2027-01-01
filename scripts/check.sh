#!/usr/bin/env bash
# Every check of the repository. The parts run side by side, one for each
# processor; the output of a part is shown when it fails.
#   bash scripts/check.sh            everything
#   bash scripts/check.sh tests      only the parts with this text in their name
#   bash scripts/check.sh --format   applies the format of the Lua files
# JOBS=2 limits how many parts run together.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
tools=$(bash scripts/bootstrap.sh)
if [[ ${1:-} == --format ]]; then
  "$tools/bin/stylua" Viperium ViperiumDB tests
  exit
fi
out=$(mktemp -d)
trap 'rm -rf -- "$out"' EXIT
export tools out LUA_CPATH="$tools/lib/?.so"

# One line for each part: its name and its command, the long ones first.
list_parts() {
  local i file name mode lua="$tools/bin/lua"
  # Offline preview layout lint; accepted findings are in tests/preview_allowlist.txt.
  for i in {1..8}; do echo "preview-$i $lua tests/preview.lua --lint --quiet --part $i/8"; done
  # The same pages with the wide menu, as who installs the addon sees them.
  for i in {1..4}; do echo "preview-wide-$i $lua tests/preview.lua --lint --quiet --wide --part $i/4"; done
  for i in {1..12}; do echo "tests-$i $lua tests/run.lua --part $i/12"; done
  # Scenarios that need an addon of their own, from the login on.
  for name in page_loading login_preload upgrade_loading rehearsals suspended attunement_barrow; do
    echo "scenario-$name $lua tests/$name.lua"
  done
  echo "python python3 -m unittest discover -s tests -p test_*.py"
  echo "format $tools/bin/stylua --check Viperium ViperiumDB tests"
  echo "lint $tools/bin/luacheck -q Viperium ViperiumDB tests"
  echo "compile $tools/bin/luac -p Viperium/*.lua ViperiumDB/*.lua tests/*.lua"
  # The catalogues of ViperiumDB are the ones their generators write.
  for name in dungeon_catalogue quest_catalogue zone_quest_catalogue training_catalogue quest_places \
    class_quest_places; do
    echo "catalogue-$name python3 scripts/generate_$name.py --check"
  done
  echo "restricted-functions python3 scripts/check_restricted_functions.py"
  echo "catalogue-app_guides python3 scripts/generate_app_guides.py --check"
  # Handoff fixtures (written for Lua 5.3, run under 5.1 through a compat runner).
  for file in checks/*.lua; do
    [[ $file == checks/farm-inventory-gate.lua ]] && continue
    echo "fixture-$(basename "$file" .lua) $lua scripts/run_checks.lua $file Viperium"
  done
  for mode in "" guidami-supply-stop guidami-current-batch guidami-route-scroll "guidami-vendor zone-change" \
    guidami-vendor diagnostics objective reserve guidami-preference guidami-minimap guidami-overlay guidami-world-map; do
    echo "fixture-farm-${mode// /-} $lua scripts/run_checks.lua checks/farm-inventory-gate.lua Viperium $mode"
  done
}

run_part() {
  local name=${1%% *} command=${1#* } begun=$SECONDS
  # shellcheck disable=SC2086
  if $command >"$out/$name.log" 2>&1; then
    printf 'ok    %-32s %3d s\n' "$name" $((SECONDS - begun))
    return
  fi
  {
    flock 9
    printf 'FAIL  %s: %s\n' "$name" "$command"
    grep -v '^PASS ' "$out/$name.log" || true
  } 9>"$out/lock"
  return 1
}
export -f run_part

if ! list_parts | { grep -e "${1:-}" || true; } | xargs -d '\n' -P "${JOBS:-$(nproc)}" -I{} bash -c 'run_part "$1"' _ {}; then
  echo "check.sh: some parts failed, see FAIL above" >&2
  exit 1
fi
awk '/ Lua passed, / { passed += $1 } END { printf "check.sh: all parts passed, %d Lua tests, %d s\n", passed, seconds }' \
  seconds=$SECONDS "$out"/*.log /dev/null
