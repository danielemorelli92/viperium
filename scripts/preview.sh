#!/usr/bin/env bash
# Offline preview of the addon window: boots the addon on the simulated client
# of tests/preview_client.lua, dumps every view to build/preview/<view>.json,
# prints the layout lint and renders build/preview/<view>.png.
#   bash scripts/preview.sh [view ...]          all views, or the named ones
#   PREVIEW_SCALE=1.25 bash scripts/preview.sh  render at the owner's UI scale
#   bash scripts/preview.sh --update-allowlist  accept the current lint findings
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
tools=$(bash scripts/bootstrap.sh)
export LUA_CPATH="$tools/lib/?.so"
if [[ ${1:-} == --update-allowlist ]]; then
  exec "$tools/bin/lua" tests/preview.lua --update-allowlist --quiet
fi
out=build/preview
mkdir -p "$out"
if [[ $# -eq 0 ]]; then
  rm -f "$out"/*.json "$out"/*.html "$out"/*.png
fi
"$tools/bin/lua" tests/preview.lua --out "$out" "$@"
python3 scripts/render_preview.py --dir "$out" --scale "${PREVIEW_SCALE:-1}" "$@"
