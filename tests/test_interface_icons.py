"""The textures match what the addon reads in them: the cells of the icons and the relief of the grounds."""

import ast
import re
import struct
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def drawn(script, name):
    tree = ast.parse((ROOT / "scripts" / script).read_text(encoding="utf-8"))
    for node in tree.body:
        if isinstance(node, ast.Assign) and node.targets[0].id == name:
            return ast.literal_eval(node.value)
    raise AssertionError(name)


def named(table):
    source = (ROOT / "Viperium/Theme.lua").read_text(encoding="utf-8")
    body = re.search(r"^local %s = \{\n(.*?)^\}" % table, source, re.MULTILINE | re.DOTALL).group(1)
    return {key: int(cell) for key, cell in re.findall(r"^    (\w+) = (\d+),$", body, re.MULTILINE)}


class InterfaceIconsTest(unittest.TestCase):
    def test_cells_match_the_drawing_order(self):
        for table, script, order in (
            ("icons", "generate_interface_icons.py", "TINTED"),
            ("painted", "pictures/painted_icons.py", "PAINTED"),
        ):
            self.assertEqual(named(table), {name: cell for cell, name in enumerate(drawn(script, order))})

    def test_every_icon_is_painted_once(self):
        sheets = [name for _, names in drawn("pictures/painted_icons.py", "SHEETS").values() for name in names]
        self.assertEqual(len(sheets), len(set(sheets)))
        used = drawn("pictures/painted_icons.py", "PAINTED") + drawn("pictures/painted_icons.py", "APP")
        self.assertEqual(set(sheets), set(used))
        for name in drawn("pictures/painted_icons.py", "APP"):
            self.assertTrue((ROOT / f"desktop/ui/img/{name}.png").exists(), name)

    def test_every_painted_icon_has_a_plain_sign(self):
        self.assertLessEqual(set(named("painted")), set(named("icons")))

    def test_atlas_sizes(self):
        for name, size in (("InterfaceIcons", (512, 512)), ("SectionIcons", (1024, 512))):
            header = (ROOT / f"Viperium/{name}.tga").read_bytes()[:18]
            self.assertEqual(struct.unpack("<HH", header[12:16]), size)

    def test_the_drawings_make_up_for_the_relief(self):
        source = (ROOT / "Viperium/DungeonGuideDiagram.lua").read_text(encoding="utf-8")
        taken = float(re.search(r"^local relief = ([\d.]+)$", source, re.MULTILINE).group(1))
        texture = (ROOT / "Viperium/GuideFloor.tga").read_bytes()
        self.assertEqual(texture[16], 32)
        opacity = texture[18 + 3 :: 4]
        half = len(opacity) // 2
        for ground in (opacity[:half], opacity[half:]):
            self.assertAlmostEqual(sum(ground) / half / 255, taken, delta=0.02)


if __name__ == "__main__":
    unittest.main()
