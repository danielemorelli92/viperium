#!/usr/bin/env python3
"""Compile Viperium's reviewed dungeon facts into a deterministic Lua table."""

import argparse
import json
from pathlib import Path
import re
import sys


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "catalogues" / "dungeons.json"
# Prerequisites outside every dungeon, read from the pinned QuestieDB archive.
STEPS = ROOT / "catalogues" / "dungeon_quest_steps.json"
OUTPUT = ROOT / "ViperiumDB" / "DungeonData.lua"


# The guild plays Horde only, so the shipped Lua catalogues omit quests that
# only Alliance characters can take. The reviewed JSON keeps every record; set
# HORDE_ONLY to False to ship the full catalogues again.
HORDE_ONLY = True
# Human, Dwarf, Night Elf, Gnome and Forever's High Order Skyborne (33).
ALLIANCE_RACES = {1, 3, 4, 7, 33}
HORDE_RACES = [2, 5, 6, 8, 34]
# The nine classes, as a quest writes them.
PLAYABLE = sum(1 << (number - 1) for number in (1, 2, 3, 4, 5, 7, 8, 9, 11))


def alliance_only(quest):
    races = quest.get("races")
    return quest.get("faction") == "Alliance" or bool(races) and set(races) <= ALLIANCE_RACES


def alliance_quests(*catalogues):
    """Return the IDs to omit: Alliance-only quests and quests that need one."""
    rows = [quest for quests in catalogues for quest in quests]
    removed = {quest["id"] for quest in rows if alliance_only(quest)} if HORDE_ONLY else set()
    changed = bool(removed)
    while changed:
        changed = False
        for quest in rows:
            if quest["id"] in removed:
                continue
            required = set(quest.get("all", []))
            alternatives = set(quest.get("any", []))
            if required & removed or (alternatives and alternatives <= removed):
                removed.add(quest["id"])
                changed = True
    return removed


def horde_quests(quests, removed):
    """Drop omitted quests and remove references to them from the others."""
    kept = []
    for quest in quests:
        if quest["id"] in removed:
            continue
        quest = dict(quest)
        for field in ("any", "excluded"):
            if field in quest:
                quest[field] = [value for value in quest[field] if value not in removed]
                if not quest[field]:
                    del quest[field]
        if quest.get("next") in removed:
            del quest["next"]
        kept.append(quest)
    return kept


def horde_catalogue(data, removed):
    return {**data, "quests": horde_quests(data["quests"], removed)}


def mark_within(reference, instances, rows):
    """Set `within` on the quests that can only be taken inside a dungeon: the giver or the item is there."""
    from generate_quest_places import at, items

    by_area = {}
    for key, instance in instances.items():
        by_area.setdefault(instance.get("area"), []).append(key)

    def areas(kind, entity):
        spawns = reference.record(kind, entity).get("7" if kind == "Npc" else "4") or {}
        if isinstance(spawns, list):
            spawns = {index: value for index, value in enumerate(spawns, 1) if value}
        zone = reference.scalar(kind, entity, 9) if kind == "Npc" else None
        return set(spawns) or ({zone} if zone else set())

    for quest in rows:
        starters, found = reference.record("Quest", quest["id"]).get("2"), set()
        for index, kind in ((1, "Npc"), (2, "Object")):
            for entity in items(at(starters, index)):
                found |= areas(kind, entity)
        for entity in items(at(starters, 3)):
            for field, kind in (("2", "Npc"), ("3", "Object")):
                for source in items(reference.record("Item", entity).get(field)):
                    found |= areas(kind, source)
        quest.pop("within", None)
        if found and all(area in reference.entrances for area in found):
            keys = {key for area in found for key in by_area.get(area, [])}
            own = quest.get("dungeons", [])
            choice = sorted(keys)[0] if len(keys) == 1 else own[0] if own else None
            if choice:
                quest["within"] = choice


def missing_steps(reference, quests):
    """Read from the pinned QuestieDB archive the prerequisites that no dungeon row holds, back to their first."""
    from generate_quest_places import HORDE, at, items

    known = {quest["id"] for quest in quests}
    dropped = {quest["id"] for quest in quests if alliance_only(quest)}

    def numbers(value):
        return sorted({abs(entry) for entry in items(value)})

    def giver(record):
        starters = record.get("2")
        for index, kind in ((1, "Npc"), (2, "Object"), (3, "Item")):
            for entity in items(at(starters, index)):
                zones = reference.item(entity) if kind == "Item" else reference.entity(kind, entity)
                if zones and (kind != "Npc" or reference.friendly(entity)):
                    return reference.name(kind, entity), max(zones, key=lambda zone: (len(zones[zone]), -zone))

    steps, seen = {}, set()
    todo = [value for quest in quests if quest["id"] not in dropped
            for value in quest.get("all", []) + quest.get("any", [])]
    while todo:
        quest_id = todo.pop()
        record = reference.record("Quest", quest_id)
        if quest_id in seen or quest_id in known or not record:
            continue
        seen.add(quest_id)
        fields = record["S"]
        races, classes, found = at(fields, 6) or 0, at(fields, 7) or 0, giver(record)
        if (races and not races & HORDE) or not found:
            continue
        step = {"id": quest_id, "name": at(fields, 1).decode(), "npc": found[0], "map": found[1],
                "minimum": max(1, at(fields, 4) or 1)}
        allowed = [race for race in HORDE_RACES if races >> (race - 1) & 1]
        if allowed and len(allowed) < len(HORDE_RACES):
            step["races"] = allowed
        if classes and not classes & (classes - 1):
            step["class"] = classes.bit_length()
        elif classes and classes & PLAYABLE != PLAYABLE:
            step["classes"] = [number for number in range(1, 12) if classes >> (number - 1) & 1]
        if record.get("18"):
            step["profession"] = at(record["18"], 1)
        for number, field in (("12", "all"), ("13", "any"), ("16", "excluded")):
            values = [value for value in numbers(record.get(number)) if value != quest_id]
            if values:
                step[field] = values
        todo += step.get("all", []) + step.get("any", [])
        steps[quest_id] = step
    return [steps[quest_id] for quest_id in sorted(steps)]


def horde_steps(steps, quests):
    """The steps whose references all exist, without the Alliance alternatives."""
    rows = {step["id"]: dict(step) for step in steps}
    known = {quest["id"] for quest in quests}
    changed = True
    while changed:
        changed = False
        for quest_id, step in list(rows.items()):
            held = {field: [value for value in step.get(field, []) if value in rows or value in known]
                    for field in ("all", "any", "excluded")}
            if held["all"] != step.get("all", []) or (step.get("any") and not held["any"]):
                del rows[quest_id]
                changed = True
                continue
            for field, values in held.items():
                if field in step and values != step[field]:
                    changed = True
                    step[field] = values
                    if not values:
                        del step[field]
    return [rows[quest_id] for quest_id in sorted(rows)]


def validate_steps(steps, quests):
    rows = {quest["id"]: quest for quest in quests}
    for step in steps:
        quest_id = step["id"]
        if not positive_id(quest_id) or quest_id in rows:
            raise ValueError(f"duplicate or invalid step {quest_id}")
        rows[quest_id] = step
        if not text(step["name"]) or not text(step["npc"]) or not positive_id(step["map"]):
            raise ValueError(f"invalid pickup for step {quest_id}")
        if not positive_id(step["minimum"]) or step["minimum"] > 60:
            raise ValueError(f"invalid level for step {quest_id}")
        if not all(ids(step.get(field, [])) for field in ("all", "any", "races", "excluded")):
            raise ValueError(f"invalid IDs for step {quest_id}")
    finished = set()

    def visit(quest_id, path):
        if quest_id in path:
            raise ValueError(f"quest prerequisite cycle at {quest_id}")
        if quest_id in rows and quest_id not in finished:
            for previous in rows[quest_id].get("all", []) + rows[quest_id].get("any", []):
                visit(previous, path | {quest_id})
            finished.add(quest_id)

    for quest_id in rows:
        visit(quest_id, frozenset())


def positive_id(value):
    return type(value) is int and 0 < value <= 4294967295


def ids(values):
    return isinstance(values, list) and all(positive_id(value) for value in values) and len(
        values
    ) == len(set(values))


def text(value):
    return isinstance(value, str) and 0 < len(value.encode()) <= 160 and all(
        ord(char) >= 32 for char in value
    )


def validate(data):
    instances, quest_rows = data["instances"], data["quests"]
    maps, names, quests = set(), set(), {}
    for field in ("bossNames", "containerNames"):
        for source, name in data.get(field, {}).items():
            if not source.isdecimal() or not positive_id(int(source)) or not text(name):
                raise ValueError(f"invalid {field} entry {source}")
    for key, instance in instances.items():
        if not re.fullmatch(r"[a-z][A-Za-z]+", key):
            raise ValueError(f"invalid instance key {key}")
        if "map" in instance:
            if not positive_id(instance["map"]) or instance["map"] in maps:
                raise ValueError(f"duplicate or invalid map for {key}")
            maps.add(instance["map"])
        if "area" in instance and not positive_id(instance["area"]):
            raise ValueError(f"invalid area for {key}")
        if not instance["names"] or not instance["bosses"]:
            raise ValueError(f"missing instance names or bosses for {key}")
        for name in instance["names"]:
            if not text(name) or name.casefold() in names:
                raise ValueError(f"duplicate or invalid instance name for {key}")
            names.add(name.casefold())
        drops = set(instance.get("zoneDrops", []))
        if not ids(instance.get("zoneDrops", [])):
            raise ValueError(f"invalid zone drops for {key}")
        for field in ("bosses", "containers"):
            for source, items in instance.get(field, {}).items():
                if not source.isdecimal() or not positive_id(int(source)) or not ids(items) or not items:
                    raise ValueError(f"invalid {field} drops for {source} in {key}")
                drops.update(items)
        # Encounters in the order they are met; other creatures count as common.
        encounters = instance.get("encounters", [])
        if not ids(encounters) or not {str(boss) for boss in encounters} <= set(instance["bosses"]):
            raise ValueError(f"invalid encounters for {key}")
        if not ids(instance.get("rares", [])) or not set(instance.get("rares", [])) <= set(encounters):
            raise ValueError(f"invalid rares for {key}")
        level = instance.get("level")
        if level is not None and (
            not isinstance(level, list) or len(level) != 2
            or not all(positive_id(value) and value <= 100 for value in level) or level[0] > level[1]
        ):
            raise ValueError(f"invalid level range for {key}")
        if "zone" in instance and not positive_id(instance["zone"]):
            raise ValueError(f"invalid entrance zone for {key}")
        if instance.get("raid", True) is not True:
            raise ValueError(f"invalid raid flag for {key}")
        equipment = instance.get("equipment", [])
        if not ids(equipment) or not set(equipment) <= drops:
            raise ValueError(f"invalid equipment for {key}")

    # Display and level facts of the named creatures, both optional.
    for field, limit in (("bossPortraits", None), ("bossLevels", 63)):
        for source, value in data.get(field, {}).items():
            if source not in data["bossNames"] or not positive_id(value) or (limit and value > limit):
                raise ValueError(f"invalid {field} entry {source}")
    for sources, labels in (("bosses", "bossNames"), ("containers", "containerNames")):
        referenced = {source for instance in instances.values() for source in instance.get(sources, {})}
        named = set(data.get(labels, {}))
        if referenced != named:
            raise ValueError(f"{labels} must match {sources}: missing {referenced - named}, unused {named - referenced}")

    for quest in quest_rows:
        quest_id = quest["id"]
        if not positive_id(quest_id) or quest_id in quests:
            raise ValueError(f"duplicate or invalid quest {quest_id}")
        quests[quest_id] = quest
        destinations = quest["dungeons"]
        if not destinations or len(destinations) != len(set(destinations)) or any(
            key not in instances for key in destinations
        ):
            raise ValueError(f"invalid dungeon or wing for quest {quest_id}")
        if not text(quest["name"]) or not text(quest["npc"]) or not positive_id(quest["map"]):
            raise ValueError(f"invalid pickup for quest {quest_id}")
        if not positive_id(quest["minimum"]) or quest["minimum"] > 100:
            raise ValueError(f"invalid level for quest {quest_id}")
        if quest.get("faction") not in (None, "Alliance", "Horde"):
            raise ValueError(f"invalid faction for quest {quest_id}")
        if "class" in quest and (not positive_id(quest["class"]) or quest["class"] > 32):
            raise ValueError(f"invalid class for quest {quest_id}")
        if "classes" in quest and ("class" in quest or not ids(quest["classes"]) or len(quest["classes"]) < 2):
            raise ValueError(f"invalid classes for quest {quest_id}")
        if type(quest["objective"]) is not bool:
            raise ValueError(f"invalid objective status for quest {quest_id}")
        for field in ("all", "any", "races", "excluded", "reward", "choice"):
            if not ids(quest.get(field, [])):
                raise ValueError(f"invalid {field} IDs for quest {quest_id}")
        if set(quest.get("all", [])) & set(quest.get("any", [])):
            raise ValueError(f"contradictory prerequisites for quest {quest_id}")
        if quest.get("within", destinations[0]) not in instances:
            raise ValueError(f"invalid giver's dungeon for quest {quest_id}")
        if "maximum" in quest and (not positive_id(quest["maximum"]) or quest["maximum"] < quest["minimum"]):
            raise ValueError(f"invalid maximum level for {quest_id}")

    for slot, rows in data.get("personalEquipmentSlots", {}).items():
        if not re.fullmatch(r"[A-Z][A-Za-z0-9]*Slot", slot) or not rows:
            raise ValueError(f"invalid personal equipment slot {slot}")
        if not ids([row["id"] for row in rows]):
            raise ValueError(f"invalid personal equipment items for {slot}")
        for row in rows:
            dungeons = row["dungeons"]
            if set(row) != {"id", "dungeons"} or not dungeons or len(dungeons) != len(set(dungeons)) or any(
                key not in instances or row["id"] not in instances[key].get("equipment", []) for key in dungeons
            ):
                raise ValueError(f"invalid personal equipment source for {row['id']} in {slot}")

    visited, visiting = set(), set()

    def visit(quest_id):
        if quest_id in visiting:
            raise ValueError(f"quest prerequisite cycle at {quest_id}")
        if quest_id not in visited and quest_id in quests:
            visiting.add(quest_id)
            quest = quests[quest_id]
            for previous in quest.get("all", []) + quest.get("any", []):
                visit(previous)
            visiting.remove(quest_id)
            visited.add(quest_id)

    for quest_id in quests:
        visit(quest_id)


def lua(value):
    if isinstance(value, list):
        return "{ " + ", ".join(lua(entry) for entry in value) + " }"
    return json.dumps(value, ensure_ascii=False)


def render(data):
    lines = [
        "local _, addon = ...",
        "",
        "-- Generated by scripts/generate_dungeon_catalogue.py. See REFERENCES.md.",
        "-- stylua: ignore",
        "addon.DungeonData = {",
    ]
    slots = data.get("personalEquipmentSlots", {})
    if slots:
        lines.append("    personalEquipmentSlots = {")
        for slot, rows in sorted(slots.items()):
            lines.append(f"        {slot} = {{")
            for row in sorted(rows, key=lambda entry: entry["id"]):
                lines.append(f"            {{ id = {row['id']}, dungeons = {lua(row['dungeons'])} }},")
            lines.append("        },")
        lines.append("    },")
    lines.append("    instances = {")
    for key, instance in sorted(data["instances"].items()):
        lines.append(f"        {key} = {{")
        for field in ("map", "area", "names", "raid", "level", "zone", "encounters", "rares",
                      "zoneDrops", "equipment"):
            if field in instance:
                lines.append(f"            {field} = {lua(instance[field])},")
        for field in ("bosses", "containers"):
            if field in instance:
                lines.append(f"            {field} = {{")
                for source, items in sorted(instance[field].items(), key=lambda row: int(row[0])):
                    lines.append(f"                [{source}] = {lua(sorted(items))},")
                lines.append("            },")
        lines.append("        },")
    lines.append("    },")
    for field in ("bossNames", "containerNames"):
        lines.append(f"    {field} = {{")
        for source, name in sorted(data.get(field, {}).items(), key=lambda row: int(row[0])):
            lines.append(f"        [{source}] = {lua(name)},")
        lines.append("    },")
    for field in ("bossLevels", "bossPortraits"):
        lines.append(f"    {field} = {{")
        for source, value in sorted(data.get(field, {}).items(), key=lambda row: int(row[0])):
            lines.append(f"        [{source}] = {value},")
        lines.append("    },")
    lines.append("    quests = {")
    for record in sorted(data["quests"], key=lambda quest: quest["id"]):
        lines.append(f"        [{record['id']}] = {{")
        for field in ("name", "npc", "map", "minimum", "faction", "class", "classes", "objective", "dungeons", "within",
                      "all", "any", "races", "excluded", "maximum", "reward", "choice"):
            if field in record:
                lines.append(f"            {field} = {lua(record[field])},")
        lines.append("        },")
    lines.append("    },")
    lines.append("    -- Quests of no dungeon that a dungeon quest needs first.")
    lines.append("    steps = {")
    for record in data.get("steps", []):
        facts = ", ".join(f"{field} = {lua(record[field])}" for field in (
            "name", "npc", "map", "minimum", "class", "classes", "profession", "within", "all", "any", "races", "excluded")
            if field in record)
        lines.append(f"        [{record['id']}] = {{ {facts} }},")
    lines.extend(("    },", "}", ""))
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="check the checked-in generated catalogue")
    parser.add_argument("--reference", type=Path, help="read the missing steps again from the pinned QuestieDB archive")
    args = parser.parse_args()
    data = json.loads(SOURCE.read_text(encoding="utf-8"))
    if args.reference:
        from generate_quest_places import Reference

        reference = Reference(args.reference)
        steps = missing_steps(reference, data["quests"])
        mark_within(reference, data["instances"], data["quests"] + steps)
        SOURCE.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        STEPS.write_text("[\n" + ",\n".join("  " + json.dumps(row, ensure_ascii=False) for row in steps) + "\n]\n",
                         encoding="utf-8")
    validate(data)
    progression = json.loads((ROOT / "catalogues" / "quest_progression.json").read_text(encoding="utf-8"))
    removed = alliance_quests(data["quests"], progression["quests"])
    shipped = horde_catalogue(data, removed)
    validate(shipped)
    shipped["steps"] = horde_steps(json.loads(STEPS.read_text(encoding="utf-8")), shipped["quests"])
    validate_steps(shipped["steps"], shipped["quests"])
    expected = render(shipped)
    if args.check:
        if OUTPUT.read_text(encoding="utf-8") != expected:
            sys.exit("Dungeon catalogue is out of date. Run scripts/generate_dungeon_catalogue.py.")
    else:
        OUTPUT.write_text(expected, encoding="utf-8")


if __name__ == "__main__":
    main()
