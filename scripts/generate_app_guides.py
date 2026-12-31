#!/usr/bin/env python3
"""Write desktop/ui/guides.json: the guides of dungeons, raids and classes for the app for PC.

The texts come from the addon (scripts/generate_app_guides.lua). The game gives the names of the items, so
those are in catalogues/guide_item_names.tsv; `--names FILE` adds the missing ones from the package of ForeverDB
(REFERENCES.md, "Names of the items in the guides of the app"). Usage:

    python3 scripts/generate_app_guides.py [--check] [--names FILE]
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TARGET = ROOT / "desktop/ui/guides.json"
NAMES = ROOT / "catalogues/guide_item_names.tsv"
ITEM = re.compile(r'\[(\d+)\]=\{"((?:[^"\\]|\\.)*)",\d+,\d+,\d+,')


def generate(tools: Path) -> subprocess.CompletedProcess:
    return subprocess.run(
        [tools / "bin/lua", "scripts/generate_app_guides.lua"], cwd=ROOT, capture_output=True, text=True,
        encoding="utf-8", env={**os.environ, "LUA_CPATH": f"{tools}/lib/?.so"},
    )


def add_names(package: Path, wanted: set[int]) -> None:
    known = dict(line.split("\t") for line in NAMES.read_text(encoding="utf-8").splitlines())
    with zipfile.ZipFile(package) as archive:
        for name in archive.namelist():
            if re.search(r"/ForeverDB(_Full)?(_\d+)?\.lua$", name):
                for item, text in ITEM.findall(archive.read(name).decode("utf-8")):
                    if int(item) in wanted:
                        known.setdefault(item, re.sub(r"\\(.)", r"\1", text))
    rows = sorted(known.items(), key=lambda row: int(row[0]))
    NAMES.write_text("".join(f"{item}\t{text}\n" for item, text in rows), encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="only say whether the file is the one of the addon")
    parser.add_argument("--names", type=Path, metavar="FILE", help="the package with the names that are missing")
    options = parser.parse_args()
    tools = Path(subprocess.check_output(["bash", "scripts/bootstrap.sh"], cwd=ROOT, text=True).strip())
    result = generate(tools)
    lacking = re.search(r"no name for the items ([\d ]+)", result.stderr)
    if lacking and options.names:
        add_names(options.names, {int(item) for item in lacking[1].split()})
        result = generate(tools)
    if result.returncode:
        print(result.stderr, file=sys.stderr)
        return 1
    if options.check:
        if not TARGET.exists() or TARGET.read_text(encoding="utf-8") != result.stdout:
            print(f"{TARGET.relative_to(ROOT)} is old: run scripts/generate_app_guides.py", file=sys.stderr)
            return 1
        return 0
    TARGET.write_text(result.stdout, encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
