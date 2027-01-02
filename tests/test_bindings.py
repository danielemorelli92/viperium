import re
import unittest
import xml.etree.ElementTree as ElementTree
from pathlib import Path

ADDON = Path(__file__).resolve().parent.parent / "Viperium"


class BindingsTest(unittest.TestCase):
    """What the client reports as an error while it reads Bindings.xml."""

    def setUp(self):
        self.bindings = list(ElementTree.parse(ADDON / "Bindings.xml").getroot())

    def test_a_header_opens_its_group_once(self):
        # The bindings after the first one join its group without naming it.
        headers = [row.get("header") for row in self.bindings if row.get("header")]
        self.assertEqual(headers, ["VIPERIUM"])
        self.assertEqual(self.bindings[0].get("header"), "VIPERIUM")

    def test_each_binding_has_its_own_name(self):
        names = [row.get("name") for row in self.bindings]
        self.assertEqual(len(names), len(set(names)))

    def test_the_client_alone_loads_the_file(self):
        # It reads Bindings.xml by itself: named in the TOC it would load twice.
        toc = (ADDON / "Viperium.toc").read_text(encoding="utf-8")
        self.assertIsNone(re.search(r"^\s*Bindings\.xml", toc, re.MULTILINE | re.IGNORECASE))


if __name__ == "__main__":
    unittest.main()
