"""The icon cells named in Theme.lua match the order the generator draws them in."""

import ast
import re
import struct
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def drawn(name):
    tree = ast.parse((ROOT / "scripts/generate_interface_icons.py").read_text(encoding="utf-8"))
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
        for table, order in (("icons", "TINTED"), ("painted", "PAINTED")):
            self.assertEqual(named(table), {name: cell for cell, name in enumerate(drawn(order))})

    def test_every_painted_icon_has_a_plain_sign(self):
        self.assertLessEqual(set(named("painted")), set(named("icons")))

    def test_atlas_sizes(self):
        for name, size in (("InterfaceIcons", (512, 512)), ("SectionIcons", (1024, 512))):
            header = (ROOT / f"Viperium/{name}.tga").read_bytes()[:18]
            self.assertEqual(struct.unpack("<HH", header[12:16]), size)


if __name__ == "__main__":
    unittest.main()
