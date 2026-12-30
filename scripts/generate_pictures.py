#!/usr/bin/env python3
"""Draw the wide pictures of the addon: Viperium/Cover*, Rep*, Prof*, Event*, Banner* and GuildFire.

Those that are paintings by now (scripts/pictures/painted.py) come from scripts/crop_paintings.py
and are left out here, unless named. Every other scene is modelled in scripts/pictures and
drawn with Blender as a Python module (`pip install bpy numpy scipy pillow`): nothing comes
from the game. All of them take about two hours on four cores. Usage:

    python3 scripts/generate_pictures.py [NAME ...]             all the others, or some
    python3 scripts/generate_pictures.py --draft FOLDER NAME    a quick PNG, to look at a scene
    python3 scripts/generate_pictures.py --light FOLDER [NAME]  keep the light of the render there,
                                                                and start from it when it is there

The left of a picture stays calm for the title over it; what it is about stands at 66 %
of its width (`Art.focus`): thumbnails show only that.
"""

from __future__ import annotations

import argparse
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent / "pictures"))

import numpy as np  # noqa: E402

import blp  # noqa: E402
import dungeons  # noqa: E402
import finish  # noqa: E402
import kit  # noqa: E402
import painted  # noqa: E402
import professions  # noqa: E402
import reputations  # noqa: E402

PICTURES = dungeons.PICTURES | reputations.PICTURES | professions.PICTURES
# The frame is six times as wide as tall; the texture holds it on sides that are powers of two.
TEXTURE = (1024, 256)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*", metavar="NAME", help="the pictures to draw")
    parser.add_argument("--draft", type=Path, metavar="FOLDER", help="write small and quick pictures there")
    parser.add_argument("--light", type=Path, metavar="FOLDER", help="where the light of the renders is kept")
    options = parser.parse_args()
    unknown = sorted(set(options.names) - set(PICTURES))
    if unknown:
        parser.error(f"unknown: {', '.join(unknown)}; there are {', '.join(PICTURES)}")
    wide, tall, samples = (1290, 215, 20) if options.draft else (2304, 384, 48)
    with tempfile.TemporaryDirectory() as folder:
        for name in options.names or [name for name in PICTURES if name not in painted.PAINTED]:
            kept = options.light and options.light / f"{name}.npy"
            kit.new_scene()
            look = PICTURES[name]() or {}
            if kept and kept.exists():
                light = np.load(kept).astype(np.float32)
            else:
                light = kit.render(Path(folder) / f"{name}.exr", wide, tall, samples)
                if kept:
                    kept.parent.mkdir(parents=True, exist_ok=True)
                    np.save(kept, light.astype(np.float16))
            picture = finish.paint(light, **look)
            if options.draft:
                options.draft.mkdir(parents=True, exist_ok=True)
                finish.fit(picture, wide, tall).save(options.draft / f"{name}.png")
            else:
                blp.write(ROOT / "Viperium" / f"{name}.blp", finish.fit(picture, *TEXTURE))
            print(name, flush=True)


if __name__ == "__main__":
    main()
