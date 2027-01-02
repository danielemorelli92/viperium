"""Words the owner ruled out of the addon's Italian texts, and names of the
game left in Italian for players without QuestIT (Viperium/Terms.lua)."""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Names that are never an ordinary Italian word in our texts. The others
# ("forza", "difesa", "orso") need a reader.
NAMES = re.compile(
    r"\b(tempra|intelletto|agilità|perizia|precisione|celerità|rapidità|schivata|parata|monil[ei]"
    r"|forgiatura|conciatura|scuoiatura|erboristeria|sartoria|ingegneria"
    r"|guerrier[oi]|paladin[oi]|orda|alleanza)\b",
    re.IGNORECASE,
)
# What a player may type in Cerca, in either language: never shown.
TYPED = "SearchWords.lua"
TOKEN = re.compile(r"\{[^{}|]*\|[^{}|]*\}")


def lines():
    for folder in ("Viperium", "ViperiumDB"):
        for path in sorted((ROOT / folder).rglob("*.lua")):
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                yield path, number, line


class TermsTest(unittest.TestCase):
    def test_trinkets_are_called_monili(self):
        found = [
            f"{path.relative_to(ROOT)}:{number}"
            for path, number, line in lines()
            if re.search(r"ninnol[oi]", line, re.IGNORECASE)
        ]
        self.assertEqual(found, [], "a trinket is a monile")

    def test_names_of_the_game_are_written_in_both_languages(self):
        found = [
            f"{path.relative_to(ROOT)}:{number}: {line.strip()}"
            for path, number, line in lines()
            if path.name != TYPED
            and not line.lstrip().startswith("--")
            and any(NAMES.search(text) for text in re.findall(r'"((?:[^"\\]|\\.)*)"', TOKEN.sub("", line)))
        ]
        self.assertEqual(found, [], "write {Italian|English}")


if __name__ == "__main__":
    unittest.main()
