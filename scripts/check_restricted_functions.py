#!/usr/bin/env python3
"""Find the calls of the addon that the client may refuse or that run its own code.

Every function of catalogues/restricted_functions.json and interface_functions.txt
that Viperium names must be in catalogues/restricted_uses.json, with its files and
the reason it is safe there. A new one fails, and so does a line no longer used.
See docs/ADDON-RULES.md."""
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
CATALOGUES = ROOT / "catalogues"


def code(text: str) -> str:
    """The source without its comments."""
    text = re.sub(r"--\[\[.*?\]\]", "", text, flags=re.S)
    return re.sub(r"--[^\n]*", "", text)


def load() -> tuple[set[str], set[str]]:
    listed = json.loads((CATALOGUES / "restricted_functions.json").read_text(encoding="utf-8"))
    lines = (CATALOGUES / "interface_functions.txt").read_text(encoding="utf-8").splitlines()
    return set(listed["restricted"]) | set(listed["wikiOnly"]), {line for line in lines if not line.startswith("#")}


def names_used(text: str, known: set[str], tables: dict[str, set[str]]) -> set[str]:
    """Which known functions a file names: globals, members of a table of the client
    (also through a local of it) and methods."""
    text = code(text)
    found = set()
    for name in re.findall(r"(?:\bapi|\b_G)\.([A-Za-z_]\w*)", text):
        found.add(name)
    # A bare call, unless the file makes a function of its own with that name.
    own = set(re.findall(r"(?:\blocal(?: function)?|\bfunction) ([A-Za-z_]\w*)", text))
    found.update(name for name in re.findall(r"(?<![\w.:])([A-Z]\w*)\s*\(", text) if name not in own)
    # A name in quotes reaches the client through hook("SendMail") or api[name].
    found.update(re.findall(r"""["']([A-Z]\w+)["']""", text))
    found.update(":" + name for name in re.findall(r":([A-Za-z_]\w*)\s*\(", text))
    members = set(re.findall(r"[.]([A-Za-z_]\w*)", text)) | set(re.findall(r"""["']([A-Za-z]\w*)["']""", text))
    for table in set(re.findall(r"\b([A-Z]\w*)\b", text)) & set(tables):
        found.update(f"{table}.{member}" for member in tables[table] & members)
    return found & known


def scan(sources: dict[str, str], known: set[str]) -> dict[str, set[str]]:
    """{ function: files } over { file: text }."""
    tables = {}
    for name in known:
        table, _, member = name.partition(".")
        if member:
            tables.setdefault(table, set()).add(member)
    uses = {}
    for file, text in sources.items():
        for name in names_used(text, known, tables):
            uses.setdefault(name, set()).add(file)
    return uses


def problems(sources: dict[str, str], known: set[str], reviewed: dict[str, dict]) -> list[str]:
    uses, result = scan(sources, known), []
    for name in sorted(set(uses) | set(reviewed)):
        files, entry = uses.get(name, set()), reviewed.get(name, {"files": [], "why": "-"})
        for file in sorted(files - set(entry["files"])):
            result.append(f"{file} names {name}: read docs/ADDON-RULES.md, then say why it is safe in restricted_uses.json")
        for file in sorted(set(entry["files"]) - files):
            result.append(f"restricted_uses.json: {file} no longer names {name}")
        if not entry["why"].strip():
            result.append(f"restricted_uses.json: {name} has no reason")
    for file, text in sources.items():
        text = code(text)
        if re.search(r"""["'][^"']*Secure\w*Template""", text):
            result.append(f"{file} uses a secure template: its frames cannot move, show or hide in combat")
        if "DropdownButton" in text and file != "ChoiceList.lua" and re.search(r"CreateFrame\(\s*\"DropdownButton\"", text):
            result.append(f"{file} makes a menu of the client: use addon.ChoiceList.dropdown")
        if ":SetFocus(" in text and file != "ThemeControls.lua":
            result.append(f"{file} takes the keyboard by itself: use Theme.focus")
        if re.search(r"\b(?:UISpecialFrames|SlashCmdList|SLASH_\w+)\b", text) and file != "GameWindows.lua":
            result.append(f"{file} adds to a list that the client reads: use GameWindows.closeOnEscape or .commands")
    return result


def main() -> int:
    restricted, interface = load()
    sources = {path.name: path.read_text(encoding="utf-8") for path in sorted((ROOT / "Viperium").glob("*.lua"))}
    reviewed = json.loads((CATALOGUES / "restricted_uses.json").read_text(encoding="utf-8"))
    found = problems(sources, restricted | interface, reviewed)
    print("\n".join(found) or f"{len(reviewed)} functions of the client reviewed, no other one used")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
