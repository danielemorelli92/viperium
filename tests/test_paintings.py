"""The paintings are textures that the client reads: DXT1 with all its smaller copies, listed in the TOC."""

import ast
import struct
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def painted():
    tree = ast.parse((ROOT / "scripts/pictures/painted.py").read_text(encoding="utf-8"))
    return next(ast.literal_eval(node.value) for node in tree.body if isinstance(node, ast.Assign))


class PaintingsTest(unittest.TestCase):
    def test_every_painting_ships_once(self):
        files = {path.stem for path in (ROOT / "Viperium").glob("*.blp")}
        self.assertLessEqual(set(painted()), files)
        toc = (ROOT / "Viperium/Viperium.toc").read_text(encoding="utf-8").splitlines()
        listed = [line.rsplit("\\", 1)[1][:-4] for line in toc if line.endswith(".blp")]
        self.assertEqual(sorted(listed), sorted(files))
        self.assertEqual([name for name in files if (ROOT / f"Viperium/{name}.tga").exists()], [])

    def test_the_layout_is_the_one_of_the_client(self):
        for path in (ROOT / "Viperium").glob("*.blp"):
            with self.subTest(painting=path.stem):
                data = path.read_bytes()
                kind, content, *form, wide, tall = struct.unpack("<4sI4BII", data[:20])
                # DXT, no opacity, DXT1, with smaller copies.
                self.assertEqual((kind, content, form), (b"BLP2", 1, [2, 0, 0, 1]))
                places, sizes = struct.unpack("<16I", data[20:84]), struct.unpack("<16I", data[84:148])
                self.assertEqual((wide.bit_count(), tall.bit_count()), (1, 1))
                place = 1172
                for step in range(16):
                    across, down = wide >> step, tall >> step
                    size = 0 if not across | down else 8 * -(-max(1, across) // 4) * -(-max(1, down) // 4)
                    self.assertEqual((places[step], sizes[step]), (place if size else 0, size))
                    place += size
                self.assertEqual(place, len(data))


if __name__ == "__main__":
    unittest.main()
