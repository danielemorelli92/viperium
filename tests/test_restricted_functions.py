import importlib.util
from pathlib import Path
import unittest

PROJECT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("restricted", PROJECT / "scripts" / "check_restricted_functions.py")
CHECK = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CHECK)

KNOWN = {"TargetUnit", "C_Map.OpenWorldMap", "ChatFrameUtil.SendTell", ":SetPropagateKeyboardInput", "SendMail"}


class RestrictedFunctionsTests(unittest.TestCase):
    def found(self, text):
        return set(CHECK.scan({"Page.lua": text}, KNOWN))

    def test_every_way_of_naming_a_function_is_found(self):
        self.assertEqual({"TargetUnit"}, self.found("TargetUnit('player')"))
        self.assertEqual({"TargetUnit"}, self.found("local f = platform.api.TargetUnit"))
        self.assertEqual({"C_Map.OpenWorldMap"}, self.found("local maps = api.C_Map\nmaps.OpenWorldMap(1)"))
        self.assertEqual({"ChatFrameUtil.SendTell"}, self.found("read(api.ChatFrameUtil.SendTell, name)"))
        self.assertEqual({":SetPropagateKeyboardInput"}, self.found("frame:SetPropagateKeyboardInput(true)"))
        self.assertEqual({"SendMail"}, self.found('hook("SendMail", run)'))

    def test_comments_and_functions_of_ours_are_not_calls(self):
        self.assertEqual(set(), self.found("-- TargetUnit('player')\nlocal function TargetUnit() end\nTargetUnit()"))
        self.assertEqual(set(), self.found("self.TargetUnit = 1\nview:SendMail()"))

    def test_a_new_use_a_stale_line_and_a_menu_are_problems(self):
        reviewed = {"TargetUnit": {"files": ["Old.lua"], "why": "a click"}}
        sources = {"Page.lua": 'TargetUnit("player")\nCreateFrame("DropdownButton")', "Old.lua": ""}
        self.assertEqual(3, len(CHECK.problems(sources, KNOWN, reviewed)))
        self.assertEqual([], CHECK.problems({"Old.lua": "TargetUnit()"}, KNOWN, reviewed))

    def test_the_lists_of_escape_and_of_the_commands_are_only_in_one_file(self):
        sources = {"Page.lua": "local special = _G.UISpecialFrames", "Main.lua": "SlashCmdList.X = run"}
        self.assertEqual(2, len(CHECK.problems(sources, KNOWN, {})))
        self.assertEqual([], CHECK.problems({"GameWindows.lua": "api.UISpecialFrames = 1"}, KNOWN, {}))


if __name__ == "__main__":
    unittest.main()
