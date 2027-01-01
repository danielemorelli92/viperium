#!/usr/bin/env python3
"""Build what each Horde quest is worth and whom it is done on from numeric Forever game facts."""

import argparse
import collections
import math
from pathlib import Path
import re
import zipfile

from generate_quest_places import KINDS, NEAR, OUTPUT as PLACES, Reference, at, items
from generate_zone_quest_catalogue import ROOT


OUTPUT = ROOT / "ViperiumDB" / "QuestTourData.lua"
EXPERIENCE = "QuestieDB/support/Forever/QuestXP/xpDB-%s.lua"
DROPS = "QuestieDB/support/Forever/DropTables/classicItemDrops.lua"
# Ranks of the creatures that take a group: elite, rare elite and boss.
STRONG = {1, 2, 3}
ESCORT = re.compile(rb"\bescort\b|\bprotect\b.{0,60}\b(?:until|while|as (?:he|she|it|they))\b", re.I)
# A quest is done along the way when what it asks for stands in this many
# places, each further from the others than FAR hundredths of the map.
SPREAD, FAR = 5, 18


def experience(archive):
    """{ quest: (level, experience) }; what players of Forever recorded wins."""
    found = {}
    for name in ("classic", "traces"):
        text = archive.read(EXPERIENCE % name).decode()
        for quest, level, amount in re.findall(r"(?:db\[|^\s*\[)(\d+)\] = \{(-?\d+), *(\d+)\}", text, re.M):
            found[int(quest)] = int(level), int(amount)
    return found


def drops(archive):
    """{ item: { creature: chance } }."""
    text = archive.read(DROPS).decode()
    return {int(item): {int(npc): float(chance) for npc, chance in re.findall(r"\[(\d+)\] = ([\d.]+)", rows)}
            for item, rows in re.findall(r"^    \[(\d+)\] = \{(.*?)^    \}", text, re.M | re.S)}


def close(points, place):
    return sum(math.dist(point, place) < NEAR for point in points)


def who(reference, chances, item, place):
    """The creature to look for at a place to have an item, else the item."""
    zone, x, y = place
    best = None
    for npc in items(reference.record("Item", item).get("2")):
        near = close(reference.entity("Npc", npc).get(zone, ()), (x, y))
        rank = near > 0, chances.get(item, {}).get(npc, 0), near, -npc
        if near and (not best or rank > best[0]):
            best = rank, reference.name("Npc", npc)
    return best[1] if best else reference.name("Item", item)


def targets(reference, quest):
    """What a quest asks for, in the order of QuestPlaceData: (kind, entities)."""
    record = reference.record("Quest", quest)
    wanted = record.get("10")
    rows = [("monster", [at(row, 1)]) for row in items(at(wanted, 1))]
    rows += [("monster", items(at(row, 1))) for row in items(at(wanted, 5))]
    rows += [("object", [at(row, 1)]) for row in items(at(wanted, 2))]
    rows += [("item", [at(row, 1)]) for row in items(at(wanted, 3))]
    if at(record.get("9"), 2):
        rows.append(("event", []))
    return rows


def label(reference, chances, kind, entities, place):
    if kind == "item" and place:
        return who(reference, chances, entities[0], place)
    if kind in ("monster", "object", "item") and entities:
        entity = entities[0]
        if kind == "monster" and place and len(entities) > 1:
            entity = max(entities, key=lambda one: close(
                reference.entity("Npc", one).get(place[0], ()), place[1:]))
        return reference.name({"monster": "Npc", "object": "Object", "item": "Item"}[kind], entity)
    return ""


def killed(reference, rows):
    """The creatures to kill for a quest."""
    found = set()
    for kind, entities in rows:
        if kind == "monster":
            found.update(entities)
        elif kind == "item":
            found.update(items(reference.record("Item", entities[0]).get("2")))
    return found


def strong(reference, rows):
    """Whether one of the things asked for comes only from elite creatures."""
    for kind, entities in rows:
        foes = killed(reference, [(kind, entities)])
        if kind == "item" and (items(reference.record("Item", entities[0]).get("3"))
                               or items(reference.record("Item", entities[0]).get("14"))):
            continue
        if foes and all(reference.scalar("Npc", foe, 6) in STRONG for foe in foes):
            return True
    return False


def scattered(reference, rows):
    """Whether everything a quest asks for falls from creatures all over one zone."""
    if not rows or any(kind != "item" for kind, _ in rows):
        return False
    for _, entities in rows:
        found = reference.item(entities[0])
        if not found or not items(reference.record("Item", entities[0]).get("2")):
            return False
        points, heart = max(found.values(), key=len), []
        for point in points:
            if all(math.dist(point, other) > FAR for other in heart):
                heart.append(point)
        if len(heart) < SPREAD:
            return False
    return True


def extract(path):
    places = {int(quest): line.split("|") for quest, line in re.findall(
        r"^(\d+)\|(.*)$", PLACES.read_text(encoding="utf-8"), re.M)}
    with zipfile.ZipFile(path) as archive:
        worth, chances = experience(archive), drops(archive)
    reference, lines = Reference(path), {}
    for quest, fields in places.items():
        record, rows = reference.record("Quest", quest), targets(reference, quest)
        known = worth.get(quest)
        level = known and known[0] or reference.scalar("Quest", quest, 5)
        flags = ""
        if strong(reference, rows):
            flags += "e"
        if any(ESCORT.search(text) for text in items(record.get("8"))):
            flags += "s"
        if scattered(reference, rows):
            flags += "w"
        work = [field for field in fields if field[:1] in KINDS.values()]
        names = []
        for index, field in enumerate(work):
            numbers = field[1:].split()
            place = (int(numbers[0]), float(numbers[1]), float(numbers[2])) if len(numbers) == 3 else None
            # Objectives done in one place are one field of the table.
            kind, entities = rows[index] if index < len(rows) else ("", [])
            names.append(label(reference, chances, kind, entities, place).replace(";", ",").replace("/", " "))
        row = [str(level if level and level > 0 else ""), str(known[1] if known else ""), flags,
               "/".join(names).rstrip("/")]
        if any(row):
            lines[quest] = ";".join(row)
    return lines


def render(lines):
    return "\n".join(["local _, addon = ...", "",
                      "-- Generated by scripts/generate_quest_tours.py. See REFERENCES.md.",
                      "-- One line per quest, read by QuestFacts.lua: id, its level, the experience it",
                      "-- gives in full, e when it takes a group, s for an escort, w when what it asks",
                      "-- for falls all over the zone, and whom it is done on, a name for each",
                      "-- objective of QuestPlaceData.",
                      "addon.QuestTourData = [==[", "",
                      *(f"{quest};{line}" for quest, line in sorted(lines.items())), "]==]", ""])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reference", type=Path, required=True, help="the pinned archive")
    lines = extract(parser.parse_args().reference)
    OUTPUT.write_text(render(lines), encoding="utf-8")
    counts = collections.Counter(flag for line in lines.values() for flag in line.split(";")[2])
    print(len(lines), "quests,", sum(bool(line.split(";")[1]) for line in lines.values()), "with experience", counts)


if __name__ == "__main__":
    main()
