#!/usr/bin/env python3
"""Put our pictures of abilities, items and bosses in the guides of the app for PC.

Each picture is a square PNG with the name of what it shows; punctuation may be missing, because Windows does not
allow all of it in a file name. Then run scripts/generate_app_guides.py. Usage:

    python3 scripts/cut_guide_pictures.py FOLDER

The names are in catalogues/guide_pictures.tsv (name, file). For another name with the same picture add a row by hand.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
GUIDES = ROOT / "desktop/ui/guides.json"
NAMES = ROOT / "catalogues/guide_pictures.tsv"
TARGET = ROOT / "desktop/ui/img/pictures"
SIDE = 96  # Twice the largest size in a page, 46.


def key(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", re.sub(r"['’]", "", name.lower())).strip("-")


def names(value: object) -> set[str]:
    """Every name that a page can show with a picture."""
    if isinstance(value, list):
        return set().union(*map(names, value), {item for item in value if isinstance(item, str)})
    if isinstance(value, dict):
        own = {re.sub(r"^\d+ × ", "", value[field]) for field in ("name", "head", "text") if isinstance(value.get(field), str)}
        return own.union(*map(names, value.values()))
    return set()


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    guides = json.loads(GUIDES.read_text(encoding="utf-8"))
    guides.pop("pictures", None)
    known: dict[str, list[str]] = {}  # The guides write some names in two ways, with ' and with ’.
    for name in names(guides):
        known.setdefault(key(name), []).append(name)
    rows = dict(line.split("\t") for line in NAMES.read_text(encoding="utf-8").splitlines()) if NAMES.exists() else {}
    paths = sorted(Path(sys.argv[1]).glob("*.png"))
    strange = [path.name for path in paths if key(path.stem) not in known]
    if strange or not paths:
        print(f"no such name in the guides: {', '.join(strange)}" if strange else "no picture", file=sys.stderr)
        return 1
    TARGET.mkdir(parents=True, exist_ok=True)
    for path in paths:
        with Image.open(path) as image:
            if image.width != image.height or image.width < SIDE:
                print(f"{path.name} is not a square of {SIDE} or more", file=sys.stderr)
                return 1
            name = f"{key(path.stem)}.webp"
            image.convert("RGB").resize((SIDE, SIDE), Image.LANCZOS).save(TARGET / name, quality=82, method=6)
            rows.update(dict.fromkeys(known[key(path.stem)], name))
    NAMES.write_text("".join(f"{name}\t{file}\n" for name, file in sorted(rows.items())), encoding="utf-8")
    print(f"{len(paths)} pictures")
    return 0


if __name__ == "__main__":
    sys.exit(main())
