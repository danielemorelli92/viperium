"""Addon text must use characters the game fonts can draw.

The client fonts (Friz Quadrata, Arial Narrow, Morpheus) cover Latin-1 and
the Windows-1252 punctuation; other characters render as an empty box.
"""

import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
STRING = re.compile(r'"(?:[^"\\\n]|\\.)*"|\'(?:[^\'\\\n]|\\.)*\'|\[\[.*?\]\]', re.S)


def drawable(character):
    try:
        character.encode("cp1252")
        return True
    except UnicodeEncodeError:
        return False


class FontGlyphs(unittest.TestCase):
    def test_strings_use_drawable_characters(self):
        problems = []
        for path in sorted([*ROOT.glob("Viperium/*.lua"), *ROOT.glob("ViperiumDB/*.lua")]):
            text = path.read_text(encoding="utf-8")
            for match in STRING.finditer(text):
                bad = sorted({c for c in match.group(0) if ord(c) > 0x7F and not drawable(c)})
                if bad:
                    line = text.count("\n", 0, match.start()) + 1
                    problems.append(f"{path.name}:{line}: {' '.join(bad)}")
        self.assertEqual(problems, [], "\n".join(problems))


if __name__ == "__main__":
    unittest.main()
