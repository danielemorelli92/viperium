#!/usr/bin/env python3
"""Pack the equipment found outside the dungeons of the loot catalogue.

Quest rewards, recipes, merchants, reputations, named creatures of the world,
random drops and player versus player rewards that a Horde character can get.
The input is not in the repository: clone https://github.com/wowsims/forever
(MIT, see REFERENCES.md, "World equipment") and run:

    python3 -I scripts/generate_world_gear.py DIR/assets/database/db.json

Only facts are read: IDs, levels, stats and where an item comes from.
"""

import collections
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "ViperiumDB" / "WorldGearData.lua"
ALLIANCE = 1
SLOTS = {
    1: "Head", 2: "Neck", 3: "Shoulder", 4: "Back", 5: "Chest", 6: "Wrist", 7: "Hands", 8: "Waist",
    9: "Legs", 10: "Feet", 11: "Finger", 12: "Trinket", 13: "Weapon", 14: "Ranged",
}
# Letter of each stat, as Viperium/WorldGear.lua reads them.
STATS = {
    0: "a", 1: "b", 2: "c", 3: "d", 4: "e", 5: "f", 13: "g", 14: "h", 15: "u", 17: "i", 18: "j", 19: "k",
    21: "l", 22: "m", 23: "n", 24: "o", 25: "p", 26: "q", 27: "r", 28: "r", 31: "s",
}
PROFESSIONS = {1: 171, 2: 164, 3: 333, 4: 202, 8: 165, 11: 197}
# Raids that are not open yet: Blackwing Lair, Zul'Gurub, Ruins and Temple of
# Ahn'Qiraj, Naxxramas.
CLOSED = {2677, 1977, 3429, 3428, 3456}
OFF_HAND = 3


def loot():
    """The items the dungeon catalogue already lists."""
    text = (ROOT / "ViperiumDB" / "DungeonData.lua").read_text(encoding="utf-8")
    found = set()
    for block in re.findall(r"equipment = \{(.*?)\}", text, re.S):
        found.update(int(value) for value in re.findall(r"\d+", block))
    return found


def number(value):
    return f"{round(value, 1):g}"


def main():
    data = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    known = loot()
    npcs = {row["id"]: row["name"] for row in data["npcs"]}
    names, quests = {}, {}
    slots = collections.defaultdict(list)
    for item in sorted(data["items"], key=lambda row: row["id"]):
        slot = SLOTS.get(item.get("type"))
        options = item["scalingOptions"]["0"]
        if (
            not slot
            or item["id"] in known
            or item.get("phase", 1) > 1
            or item["quality"] < 2
            or item.get("factionRestriction") == ALLIANCE
        ):
            continue
        stats = collections.Counter()
        for key, value in options.get("stats", {}).items():
            if int(key) in STATS and value > 0:
                stats[STATS[int(key)]] += value
        if stats.get("u") == stats.get("h"):
            stats.pop("u", None)
        if options.get("unroundedDps"):
            stats["t"] = options["unroundedDps"]
        if not stats and not item.get("itemEffects"):
            continue
        sources = []
        for row in item.get("sources") or []:
            kind = next(iter(row))
            value = row[kind]
            zone = value.get("zoneId") or 0
            if ALLIANCE in (value.get("faction"), value.get("factionId")) or zone in CLOSED:
                continue
            place = f"@{zone}" if zone > 0 else ""
            if kind == "quest":
                quests[value["id"]] = value["name"]
                sources.append(f"q{value['id']}{place}")
            elif kind == "crafted" and value["profession"] in PROFESSIONS:
                # Bound recipes only serve who makes them.
                sources.append(("b" if item.get("bindType") == 1 else "c") + str(PROFESSIONS[value["profession"]]))
            elif kind == "rep":
                sources.append(f"r{value['repFactionId']}:{value['repLevel']}")
            elif kind == "soldBy" and value.get("npcName"):
                names[value["npcId"]] = value["npcName"]
                sources.append(f"v{value['npcId']}{place}")
            elif kind == "pvp":
                sources.append("p")
            elif kind == "drop":
                name = value.get("npcId") and npcs.get(value["npcId"])
                if name:
                    names[value["npcId"]] = name
                    sources.append(f"d{value['npcId']}{place}")
                elif item.get("bindType") == 2 or place:
                    sources.append(f"w{place}")
        # A reputation already names its merchant.
        if any(row[0] == "r" for row in sources):
            sources = [row for row in sources if row[0] != "v"]
        sources = list(dict.fromkeys(sources))[:3]
        if not sources:
            continue
        level = options.get("ilvl") or 0
        # Quest rewards rarely name a level: theirs is about that of the quest,
        # which opens some levels earlier.
        needs = item.get("reqLvl") or 0
        if needs <= 1:
            needs = max(1, min(60, level - 5))
        classes = "".join(f"{value:x}" for value in item.get("classAllowlist") or [])
        slot = "OffHand" if item.get("handType") == OFF_HAND and slot == "Weapon" else slot
        packed = "".join(f"{key}{number(value)}" for key, value in sorted(stats.items()))
        flags = "x" if item.get("itemEffects") else ""
        slots[slot].append(f"{item['id']};{needs};{level};{classes};{packed};{flags};{','.join(sources)}")

    lines = [
        "local _, addon = ...",
        "",
        "-- Generated by scripts/generate_world_gear.py. See REFERENCES.md.",
        "-- One item per line: ID; level it takes; item level; classes (hexadecimal",
        "-- digits, all when empty); stats; x with an effect; sources.",
        "-- stylua: ignore",
        "addon.WorldGearData = {",
        "    items = {",
    ]
    for slot in list(dict.fromkeys([*SLOTS.values(), "OffHand"])):
        lines.append(f"        {slot} = [[")
        lines.extend(slots[slot])
        lines.append("]],")
    lines.append("    },")
    for title, table in (("creatures", names), ("quests", quests)):
        lines.append(f"    {title} = {{")
        for key, value in sorted(table.items()):
            lines.append(f"        [{key}] = {json.dumps(value, ensure_ascii=False)},")
        lines.append("    },")
    lines.append("}")
    OUTPUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print({slot: len(rows) for slot, rows in slots.items()}, sum(map(len, slots.values())))


if __name__ == "__main__":
    main()
