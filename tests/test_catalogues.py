import importlib.util
import json
from pathlib import Path
import unittest

PROJECT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    "viperium_dungeons", PROJECT / "scripts" / "generate_dungeon_catalogue.py"
)
DUNGEONS = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(DUNGEONS)


class HordeCatalogueTests(unittest.TestCase):
    def test_alliance_quests_and_their_dependants_are_omitted(self):
        quests = [
            {"id": 1, "faction": "Alliance"},
            {"id": 2, "races": [1, 33]},
            {"id": 3, "races": [6, 34]},
            {"id": 4, "races": [33, 34]},
            {"id": 5},
            {"id": 6, "all": [1]},
            {"id": 7, "any": [1, 2]},
            {"id": 8, "any": [1, 5], "excluded": [2, 3], "next": 1},
        ]
        removed = DUNGEONS.alliance_quests(quests)
        self.assertEqual(removed, {1, 2, 6, 7})
        kept = {quest["id"]: quest for quest in DUNGEONS.horde_quests(quests, removed)}
        self.assertEqual(sorted(kept), [3, 4, 5, 8])
        self.assertEqual(kept[8], {"id": 8, "any": [5], "excluded": [3]})
        self.assertEqual(quests[7]["any"], [1, 5])

    def test_switch_keeps_every_quest_when_disabled(self):
        previous = DUNGEONS.HORDE_ONLY
        DUNGEONS.HORDE_ONLY = False
        try:
            self.assertEqual(DUNGEONS.alliance_quests([{"id": 1, "faction": "Alliance"}]), set())
        finally:
            DUNGEONS.HORDE_ONLY = previous

    def test_shipped_lua_has_no_alliance_quest(self):
        for name in ("DungeonData.lua", "QuestData.lua"):
            text = (PROJECT / "ViperiumDB" / name).read_text(encoding="utf-8")
            self.assertNotIn('faction = "Alliance"', text)
        reviewed = json.loads((PROJECT / "catalogues" / "dungeons.json").read_text(encoding="utf-8"))
        self.assertTrue(any(quest.get("faction") == "Alliance" for quest in reviewed["quests"]))


if __name__ == "__main__":
    unittest.main()
