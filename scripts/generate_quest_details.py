#!/usr/bin/env python3
"""Write ViperiumDB/QuestDetailData.lua: what the window of a round says of a quest.

For each quest of ViperiumDB/QuestTourData.lua below level 60, and those of level 60
on the way to a piece of equipment that have something to do: what it asks for with
the level of the creatures, who leaves each item and how often, the items it gives
to be used, the elite creatures that stand where it is done, and the numbers of who
gives it and who takes it back. Needs the QuestieDB package for Forever (see
REFERENCES.md):

    python3 scripts/generate_quest_details.py QuestieDB.zip
"""

import math
import pathlib
import re
import sys
import zipfile

from generate_quest_places import Reference, at, items
from generate_quest_tours import close, drops, targets

ROOT = pathlib.Path(__file__).resolve().parent.parent
PLACES = ROOT / "ViperiumDB" / "QuestPlaceData.lua"
TOURS = ROOT / "ViperiumDB" / "QuestTourData.lua"
PIECES = ROOT / "ViperiumDB" / "ItemSourceData.lua"
TARGET = ROOT / "ViperiumDB" / "QuestDetailData.lua"
TOP = 60
# Classes of items: what only quests use; keys; money and the like.
QUEST_CLASS = 12
# Quests whose friendly creature has to be beaten all the same.
FOUGHT = {590, 608, 1173, 91770}
# Ranks of creatures: elite and boss. A rare one is mostly not there.
STRONG = {1, 3}
# Creatures of the Season of Discovery, which the reference still names.
SEASON = range(200000, 242000)
# Something that can be traded is not looked for where it is this rare.
RARE = 10
# An object is where to look for something that can be traded when no more than this many
# hold it: any chest may have some cloth or a gem. Veins and herbs are for a profession.
OWN = 2
GATHERED = re.compile(r"(Vein|Deposit|Lotus)$")
# Merchants that make it something sold, and something sold everywhere.
SHOPS, EVERYWHERE = 3, 20
# Who else leaves an item, at most.
OTHERS = 10
# An elite creature this near, in hundredths of the map, is worth a warning.
AROUND = 4


def clean(text):
    return text.replace(";", ",").replace("|", "/")


def levels(reference, npc):
    low, high = reference.scalar("Npc", npc, 4) or 0, reference.scalar("Npc", npc, 5) or 0
    if high <= 0 or high > 63:
        return ""
    text = str(high) if low in (0, high) else f"{low}-{high}"
    return text + ("+" if reference.scalar("Npc", npc, 6) in STRONG else "")


def creature(reference, npc):
    return [str(npc), levels(reference, npc), clean(reference.name("Npc", npc))]


def dropper(reference, chances, item, place):
    """Who leaves the item: the likeliest of those at the place, else of all."""
    best = None
    for npc in items(reference.record("Item", item).get("2")):
        near = place and close(reference.entity("Npc", npc).get(place[0], ()), place[1:]) or 0
        rank = near > 0, chances.get(item, {}).get(npc, 0), near, -npc
        if reference.name("Npc", npc) and npc not in SEASON and (not best or rank > best[0]):
            best = rank, npc
    return best and best[1]


def merchants(reference, item):
    """Who sells an item, without the Season of Discovery."""
    return [one for one in items(reference.record("Item", item).get("14")) if one not in SEASON]


def holder(reference, item, place):
    """The object of its own where something that can be traded is found: it has its
    name, or stands in the zone of the quest."""
    lying = items(reference.record("Item", item).get("3"))
    if len(lying) > OWN or len(merchants(reference, item)) >= EVERYWHERE:
        return None
    for one in lying:
        name = reference.name("Object", one)
        here = place and reference.entity("Object", one).get(place[0])
        if name == reference.name("Item", item) or here and not GATHERED.search(name):
            return one
    return None


def asked(reference, chances, kind, entities, place, fought=False):
    """One objective as a list of fields."""
    if kind == "event" or not entities:
        return ["e"]
    entity = entities[0]
    if kind == "monster":
        if place:
            entity = max(entities, key=lambda one: close(
                reference.entity("Npc", one).get(place[0], ()), place[1:]))
        # A friend with quests of its own is talked to, not killed.
        one = reference.record("Npc", entity)
        friend = (b"H" in (reference.scalar("Npc", entity, 13) or b"") and not fought
                  and bool(one.get("10") or one.get("11")))
        return ["t" if friend else "m", *creature(reference, entity)]
    if kind == "object":
        return ["o", str(entity), clean(reference.name("Object", entity))]
    record = reference.record("Item", entity)
    goods = "g" if reference.scalar("Item", entity, 12) not in (QUEST_CLASS, None) else ""
    row = ["i", str(entity), clean(reference.name("Item", entity)), goods]
    npc = dropper(reference, chances, entity, place)
    if goods and npc and chances.get(entity, {}).get(npc, 0) < RARE:
        npc = None
    lying = items(record.get("3"))
    near = npc and place and close(reference.entity("Npc", npc).get(place[0], ()), place[1:])
    if npc and (near or not lying):
        chance = chances.get(entity, {}).get(npc, 0)
        others = [str(one) for one in items(record.get("2")) if one != npc and one not in SEASON][:OTHERS]
        return [*row, str(round(chance)) if chance >= 1 else "", *creature(reference, npc), ",".join(others)]
    lies = holder(reference, entity, place) if goods else lying and lying[0]
    if lies:
        return [*row, "o", "", "", clean(reference.name("Object", lies))]
    if len(merchants(reference, entity)) >= (SHOPS if goods else 1):
        return [*row, "v"]
    return row


def dangers(reference, standing, place, rows):
    """The elite creatures at a place, without those the quest is about."""
    found, own = {}, {npc for row in rows for npc in row}
    for npc, points in standing.get(place[0], ()):
        away = min(math.dist(point, place[1:]) for point in points)
        if npc not in own and away <= AROUND:
            found[npc] = away
    return sorted(found, key=found.get)[:1]


def strongholds(reference):
    """{ map: [(elite creature hostile to the Horde, its places)] }."""
    found = {}
    for kind, npc in reference.records:
        side = reference.scalar("Npc", npc, 13) if kind == "Npc" else b"H"
        if npc in SEASON or b"H" in (side or b"") or reference.scalar("Npc", npc, 6) not in STRONG:
            continue
        if reference.record("Npc", npc).get("10") or not levels(reference, npc):
            continue
        for zone, points in reference.spots(reference.record("Npc", npc).get("7")).items():
            found.setdefault(zone, []).append((npc, points))
    return found


def used(reference, record):
    """What the quest gives, or asks to have, to be used: not a letter to carry."""
    text = b" ".join(line for line in items(record.get("8")) if isinstance(line, bytes)).decode()
    found = []
    given = at(record.get("S"), 11)
    wanted = {at(row, 1) for row in items(at(record.get("10"), 3))}
    for item in [*([given] if given else []), *items(record.get("21"))]:
        name = reference.name("Item", item)
        if name and item not in wanted and item not in found and (
                name.lower() in text.lower() or re.search(r"\b[Uu]se\b", text)):
            found.append(item)
    return found


def extract(path):
    places = {int(quest): line.split("|") for quest, line in re.findall(
        r"^(\d+)\|(.*)$", PLACES.read_text(encoding="utf-8"), re.M)}
    tours = {int(quest): int(level or 0) for quest, level in re.findall(
        r"^(\d+);(\d*);", TOURS.read_text(encoding="utf-8"), re.M)}
    # The quests that give a piece and the ones before them: id;level;before;name.
    pieces = {int(quest) for quest in re.findall(
        r"^(\d+);\d*;[^;\n]*;[^;\n]+$", PIECES.read_text(encoding="utf-8"), re.M)}
    with zipfile.ZipFile(path) as archive:
        chances = drops(archive)
    reference = Reference(path)
    standing, lines = strongholds(reference), {}
    for quest, level in tours.items():
        high = level >= TOP
        if level <= 0 or quest not in places or high and quest not in pieces:
            continue
        record, rows = reference.record("Quest", quest), targets(reference, quest)
        fields = places[quest]
        work = [field for field in fields if field[:1] in "moiex"]
        spots = []
        for field in work:
            numbers = field[1:].split()
            spots.append((int(numbers[0]), float(numbers[1]), float(numbers[2])) if len(numbers) == 3 else None)
        parts = []
        for letter, key in (("S", "2"), ("E", "3")):
            name = next((field.split(" ", 3)[3] for field in fields
                         if field.startswith(letter) and field.count(" ") >= 3), None)
            if letter == "E" and "E=" in fields:
                continue
            npcs = items(at(record.get(key), 1))
            npc = next((npc for npc in npcs if reference.name("Npc", npc) == name), None)
            if npc:
                parts.append([letter, str(npc)])
        for index, (kind, entities) in enumerate(rows):
            # Objectives done in one place are one field of the table.
            place = spots[index] if len(spots) == len(rows) else spots[0] if spots else None
            parts.append(asked(reference, chances, kind, entities, place, quest in FOUGHT))
        parts += [["u", str(item), clean(reference.name("Item", item))] for item in used(reference, record)]
        elite = any(part[0] in "mi" and any(field.endswith("+") for field in part) for part in parts)
        if not elite:
            warned = []
            for place in filter(None, spots):
                warned += [npc for npc in dangers(reference, standing, place, [e for _, e in rows])
                           if npc not in warned]
            parts += [["w", *creature(reference, npc)] for npc in warned[:1]]
        if parts and not (high and all(part[0] in "SEe" for part in parts)):
            lines[quest] = "|".join(";".join(part).rstrip(";") for part in parts)
    return lines


def render(lines):
    return "\n".join(["local _, addon = ...", "",
                      "-- Generated by scripts/generate_quest_details.py. See REFERENCES.md.",
                      "-- One line per quest, read by QuestDetails.lua: S and E who gives it and who",
                      "-- takes it back, then one part for each thing it asks for: m a creature with its",
                      "-- levels (+ elite), t a friend to talk to, o an object, i an item (g when it can be traded, how often it",
                      "-- is left out of a hundred, by whom and by whom else; o when it lies there, v when it is sold), e",
                      "-- a place; u an item to use, w an elite creature that stands there.",
                      "addon.QuestDetailData = [==[", "",
                      *(f"{quest}|{line}" for quest, line in sorted(lines.items())), "]==]", ""])


def main():
    lines = extract(sys.argv[1])
    TARGET.write_text(render(lines), encoding="utf-8")
    print(f"{len(lines)} quests")


if __name__ == "__main__":
    main()
