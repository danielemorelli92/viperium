#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
tools=$(bash scripts/bootstrap.sh)
if [[ ${1:-} == --format ]]; then
  "$tools/bin/stylua" Viperium ViperiumDB tests
  exit
fi
"$tools/bin/stylua" --check Viperium ViperiumDB tests
python3 scripts/generate_dungeon_catalogue.py --check
python3 scripts/generate_quest_catalogue.py --check
python3 scripts/generate_zone_quest_catalogue.py --check
python3 scripts/generate_training_catalogue.py --check
python3 scripts/generate_quest_places.py --check
python3 scripts/generate_class_quest_places.py --check
"$tools/bin/luacheck" Viperium ViperiumDB tests
for file in Viperium/*.lua ViperiumDB/*.lua tests/*.lua; do
  "$tools/bin/luac" -p "$file"
done
LUA_CPATH="$tools/lib/?.so" "$tools/bin/lua" tests/run.lua
# Offline preview layout lint; accepted findings are in tests/preview_allowlist.txt.
LUA_CPATH="$tools/lib/?.so" "$tools/bin/lua" tests/preview.lua --lint --quiet
# Standalone view fixtures that stub their own globals.
for file in tests/attunement_barrow.lua tests/members_layout_regression.lua tests/upgrade_loading.lua tests/login_preload.lua \
  tests/page_loading.lua tests/suspended.lua tests/rehearsals.lua; do
  LUA_CPATH="$tools/lib/?.so" "$tools/bin/lua" "$file"
done
# Handoff fixtures (written for Lua 5.3, run under 5.1 through a compat runner).
fixtures=0
for file in checks/*.lua; do
  [[ $file == checks/farm-inventory-gate.lua ]] && continue
  LUA_CPATH="$tools/lib/?.so" "$tools/bin/lua" scripts/run_checks.lua "$file" Viperium >/dev/null
  fixtures=$((fixtures + 1))
done
for mode in "" guidami-supply-stop guidami-current-batch guidami-route-scroll "guidami-vendor zone-change" \
  guidami-vendor diagnostics objective reserve guidami-preference guidami-minimap guidami-overlay guidami-world-map; do
  # shellcheck disable=SC2086
  LUA_CPATH="$tools/lib/?.so" "$tools/bin/lua" scripts/run_checks.lua checks/farm-inventory-gate.lua Viperium $mode >/dev/null
  fixtures=$((fixtures + 1))
done
echo "checks/: $fixtures handoff fixture runs passed"
python3 -m unittest discover -s tests -p 'test_*.py' -v
