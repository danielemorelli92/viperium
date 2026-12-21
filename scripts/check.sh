#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
tools=$(bash scripts/bootstrap.sh)
if [[ ${1:-} == --format ]]; then
  "$tools/bin/stylua" Viperium tests
  exit
fi
"$tools/bin/stylua" --check Viperium tests
python3 scripts/generate_dungeon_catalogue.py --check
python3 scripts/generate_quest_catalogue.py --check
python3 scripts/generate_zone_quest_catalogue.py --check
python3 scripts/generate_training_catalogue.py --check
"$tools/bin/luacheck" Viperium tests
for file in Viperium/*.lua tests/*.lua; do
  "$tools/bin/luac" -p "$file"
done
LUA_CPATH="$tools/lib/?.so" "$tools/bin/lua" tests/run.lua
# Standalone view fixtures that stub their own globals.
for file in tests/attunement_barrow.lua tests/members_layout_regression.lua; do
  LUA_CPATH="$tools/lib/?.so" "$tools/bin/lua" "$file"
done
python3 -m unittest discover -s tests -p 'test_*.py' -v
