"""Words the owner ruled out of the addon's Italian texts."""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


class TermsTest(unittest.TestCase):
    def test_trinkets_are_called_monili(self):
        found = [
            f"{path.relative_to(ROOT)}:{number}"
            for folder in ("Viperium", "ViperiumDB")
            for path in sorted((ROOT / folder).rglob("*.lua"))
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1)
            if re.search(r"ninnol[oi]", line, re.IGNORECASE)
        ]
        self.assertEqual(found, [], "a trinket is a monile")


if __name__ == "__main__":
    unittest.main()
