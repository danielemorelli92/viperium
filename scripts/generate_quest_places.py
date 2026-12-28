#!/usr/bin/env python3
"""Build where each Horde quest is taken, done and handed in from numeric Forever game facts."""

import argparse
import collections
import json
import math
from pathlib import Path
import re
import zipfile

from generate_zone_quest_catalogue import ROOT, WITHDRAWN, decode, numeric_map


# Reviewed places that the pinned reference export misses. "work": [] says that
# a quest has no single place: its items are bought, crafted or earned.
SUPPLEMENT = ROOT / "catalogues" / "quest_place_supplement.json"
OUTPUT = ROOT / "ViperiumDB" / "QuestPlaceData.lua"
HORDE = 0x2000000B2
ALLIANCE_CITIES = {1453, 1455, 1457}
BATTLEGROUNDS = {2597, 3277, 3358, 16606}
KINDS = {"monster": "m", "object": "o", "item": "i", "event": "e", "any": "x"}
NEAR = 6
# How far, in hundredths of the map, the game may show somebody from the place
# written here before Differenze tells it (DataReports.questDistance).
AGREES = 4
OTHERS = 12
RECORD = re.compile(
    rb"^## X-(Quest|Npc|Object|Item)-(\d+)-(S|\d+)(?:-(\d+))?: ([^\r\n]+)", re.M)
DUNGEON = re.compile(
    rb"^\s*\[(\d+)\] = \{\"[^\"]*\",(nil|\{[\d,]*\}),\d+,\{\{(\d+), ([\d.]+), ([\d.]+)\}", re.M)


def at(value, index):
    """One field of a record: lists and maps both count from 1."""
    if isinstance(value, list):
        return value[index - 1] if len(value) >= index else None
    return value.get(index) if isinstance(value, dict) else None


def items(value):
    if isinstance(value, dict):
        return [value[key] for key in sorted(key for key in value if isinstance(key, int))]
    return [entry for entry in value or [] if entry is not None]


class Reference:
    def __init__(self, path):
        with zipfile.ZipFile(path) as archive:
            toc = archive.read("QuestieDB/QuestieDB_Forever.toc")
            self.maps = numeric_map(archive, "areaIdToUiMapId")
            self.parents = numeric_map(archive, "subZoneToParentZone")
            dungeons = archive.read("QuestieDB/support/Forever/Zones/dungeons.lua")
        self.entrances = {}
        for area, others, parent, x, y in DUNGEON.findall(dungeons):
            for alias in [area, *re.findall(rb"\d+", others)]:
                self.entrances[int(alias)] = (int(parent), float(x), float(y))
        parts = collections.defaultdict(dict)
        for kind, entity, field, part, raw in RECORD.findall(toc):
            if not raw.startswith(b"~"):
                parts[kind.decode(), int(entity), field.decode()][int(part or 0)] = raw
        self.records = collections.defaultdict(dict)
        for (kind, entity, field), chunks in parts.items():
            raw = b"".join(chunks[part] for part in sorted(chunks))
            self.records[kind, entity][field] = decode(raw + b"=" * (-len(raw) % 4))

    def record(self, kind, entity):
        return self.records.get((kind, entity), {})

    def scalar(self, kind, entity, field):
        return at(self.record(kind, entity).get("S"), field)

    def name(self, kind, entity):
        return (self.scalar(kind, entity, 1) or b"").decode()

    def zone(self, area):
        while area not in self.maps and area in self.parents:
            area = self.parents[area]
        return self.maps.get(area)

    def entrance(self, area):
        if area in self.entrances:
            parent, x, y = self.entrances[area]
            return {self.zone(parent): [(x, y)]}
        return {}

    def spots(self, spawns):
        """Places by map; what is inside a dungeon stands at its entrance."""
        found = collections.defaultdict(list)
        if isinstance(spawns, list):
            spawns = {index: value for index, value in enumerate(spawns, 1) if value}
        for area, points in (spawns or {}).items():
            for point in items(points):
                x, y = at(point, 1), at(point, 2)
                if area in self.entrances:
                    merge(found, self.entrance(area))
                elif x > 0 and y > 0 and self.zone(area):
                    found[self.zone(area)].append((x, y))
        return found

    def friendly(self, entity):
        """Whether a character talks to the Horde: not of the Alliance, nor in its cities."""
        return self.scalar("Npc", entity, 13) != b"A" and not (
            self.entity("Npc", entity).keys() & ALLIANCE_CITIES)

    def entity(self, kind, entity):
        if kind == "Npc":
            found = self.spots(self.record(kind, entity).get("7"))
            return found or self.entrance(self.scalar(kind, entity, 9))
        return self.spots(self.record(kind, entity).get("4"))

    def item(self, entity, seen=()):
        """Who drops it, else what contains it, else who sells it."""
        record, found = self.record("Item", entity), collections.defaultdict(list)
        for field, kind in (("2", "Npc"), ("3", "Object")):
            for source in items(record.get(field)):
                merge(found, self.entity(kind, source))
        if not found:
            for source in items(record.get("4")):
                if source not in seen:
                    merge(found, self.item(source, (*seen, entity)))
        if not found:
            for source in filter(self.friendly, items(record.get("14"))):
                merge(found, self.entity("Npc", source))
        return found


def merge(found, more):
    for zone, points in more.items():
        found[zone].extend(points)


def choose(found, *preferred):
    """The spot with the most neighbours, in the quest's own zone if it has a fair share."""
    if not found:
        return None
    # A character who stands in the cities of both factions is met in the Horde's.
    found = {zone: points for zone, points in found.items() if zone not in ALLIANCE_CITIES} or found
    ranked = sorted(found, key=lambda zone: (-len(found[zone]), zone))
    most = len(found[ranked[0]])
    zone = next((zone for zone in preferred if zone in found and len(found[zone]) * 10 >= most), ranked[0])
    points = found[zone]
    centre = max(points, key=lambda one: sum(math.dist(one, other) < NEAR for other in points))
    near = [point for point in points if math.dist(centre, point) < NEAR]
    middle = (sum(x for x, _ in near) / len(near), sum(y for _, y in near) / len(near))
    x, y = min(near, key=lambda point: math.dist(point, middle))
    return [zone, round(x, 1), round(y, 1)]


def person(reference, sources, *preferred):
    """The character or object at one end of a quest: its place and its name."""
    found, names = collections.defaultdict(list), {}
    for index, kind in ((1, "Npc"), (2, "Object")):
        known = items(at(sources, index))
        if index == 1:
            known = list(filter(reference.friendly, known)) or known
        for source in known:
            for zone, points in reference.entity(kind, source).items():
                found[zone].extend(points)
                for point in points:
                    names.setdefault((zone, *point), reference.name(kind, source) if kind == "Npc" else "")
    place = choose(found, *preferred)
    if not place:
        return None
    name = next(name for (zone, x, y), name in names.items()
                if zone == place[0] and round(x, 1) == place[1] and round(y, 1) == place[2])
    return [*place, name]


def others(reference, sources, main):
    """Everybody else who gives or takes back the quest, a place for each zone."""
    rows = []
    for index, kind in ((1, "Npc"), (2, "Object")):
        for source in items(at(sources, index)):
            if index == 1 and not reference.friendly(source):
                continue
            found = reference.entity(kind, source)
            for zone in sorted(found):
                place = choose({zone: found[zone]})
                if all(place[0] != row[0] or max(abs(place[1] - row[1]), abs(place[2] - row[2])) > AGREES
                       for row in [main, *rows]):
                    rows.append([*place, reference.name(kind, source) if kind == "Npc" else ""])
    return rows[:OTHERS]


def walkers(reference, rows):
    """{ character: how far from its place it walks } of those at one end of a quest."""
    result = {}
    ends = {source for quest in rows for field in ("2", "3")
            for source in items(at(reference.record("Quest", quest).get(field), 1))}
    for source in sorted(ends):
        places = reference.entity("Npc", source)
        paths = reference.record("Npc", source).get("8")
        for area, ways in (paths.items() if isinstance(paths, dict) else ()):
            zone = reference.zone(area)
            for x, y in places.get(zone, ()):
                for way in items(ways):
                    for point in items(way):
                        far = max(abs(at(point, 1) - x), abs(at(point, 2) - y))
                        result[source] = max(result.get(source, 0), far)
    return {source: math.ceil(far) for source, far in result.items() if far > AGREES}


def starter(reference, sources, *preferred):
    """Where the item that starts a quest is found, with the item's name."""
    for item in items(at(sources, 3)):
        place = choose(reference.item(item), *preferred)
        if place:
            return [*place, reference.name("Item", item)]
    return None


def extra(reference, record, *preferred):
    """The first place the reference adds to a quest beyond its objectives."""
    for row in items(record.get("29")):
        found = reference.spots(at(row, 1))
        for target in items(at(row, 5)):
            merge(found, reference.entity("Npc" if at(target, 1) == b"monster" else "Object", at(target, 2)))
        if found:
            return [["any", *choose(found, *preferred)]]
    return []


def work(reference, quest, *preferred):
    record, area = reference.record("Quest", quest), reference.scalar("Quest", quest, 17)
    objectives, places = record.get("10"), []

    def add(kind, found):
        places.append([kind, *(choose(found, *preferred) or [])])

    for target in items(at(objectives, 1)):
        add("monster", reference.entity("Npc", at(target, 1)))
    for credit in items(at(objectives, 5)):
        found = collections.defaultdict(list)
        for target in items(at(credit, 1)):
            merge(found, reference.entity("Npc", target))
        add("monster", found)
    for target in items(at(objectives, 2)):
        add("object", reference.entity("Object", at(target, 1)))
    for target in items(at(objectives, 3)):
        found = reference.item(at(target, 1))
        if not found:
            for source in items(record.get("21")):
                merge(found, reference.item(source))
        add("item", found)
    if at(record.get("9"), 2):
        add("event", reference.spots(at(record["9"], 2)))
    if all(len(place) == 1 for place in places):
        added = extra(reference, record, *preferred)
        if added or not places:
            return added
        if area in reference.entrances:
            return [["any", *choose(reference.entrance(area))]]
        if area in BATTLEGROUNDS and reference.zone(area):
            return [["any", reference.zone(area)]]
    known = [place for place in places if len(place) > 1]
    if len(places) > 1 and len(known) == len(places) and all(
            place[1] == known[0][1] and math.dist(place[2:], known[0][2:]) < 3 for place in known):
        return [["any", *known[0][1:]]]
    return places if known else []


def extract(path):
    reference, rows = Reference(path), {}
    # The reputation guides also show quests that the reference gives to the Alliance.
    guides = (ROOT / "ViperiumDB" / "ReputationJourneyData.lua").read_text(encoding="utf-8")
    shown = {int(quest) for quest in re.findall(r"\bid = (\d+)", guides)}
    for kind, quest in sorted(key for key in reference.records if key[0] == "Quest"):
        races = reference.scalar(kind, quest, 6)
        if races and not races & HORDE and quest not in shown:
            continue
        record = reference.record(kind, quest)
        if any(WITHDRAWN in line for line in items(record.get("8"))):
            continue
        area = reference.scalar(kind, quest, 17)
        entrance = next(iter(reference.entrance(area)), None)
        zone = entrance or (area and area > 0 and reference.zone(area)) or None
        met = person(reference, record.get("2"), zone)
        start = met or starter(reference, record.get("2"), zone)
        giver = start and start[0]
        end = person(reference, record.get("3"), giver, zone)
        rows[quest] = {
            "start": start,
            "end": end,
            "givers": others(reference, record.get("2"), met) if met else [],
            "takers": others(reference, record.get("3"), end) if end else [],
            "work": work(reference, quest, zone, giver),
            "found": bool(items(at(record.get("2"), 3))),
        }
    return rows, walkers(reference, rows)


def keep(rows, table):
    """Givers the reference still names but no longer places stay where the last table had them."""
    for quest, line in table.items():
        row, places = rows.get(int(quest)), {}
        if not row:
            continue
        for field in line.split("|"):
            match = re.fullmatch(r"([SE])(\d+) ([\d.]+) ([\d.]+) ?(.*)", field)
            if match:
                places[match[1]] = [int(match[2]), float(match[3]), float(match[4]), match[5]]
            elif field == "E=":
                places["E"] = places.get("S")
        row["start"] = row["start"] or (None if row["found"] else places.get("S"))
        row["end"] = row["end"] or places.get("E")


def number(value):
    return f"{value:g}"


def working(places):
    return [KINDS[place[0]] + " ".join(map(number, place[1:])) for place in places]


def render(rows, walking):
    lines = ["local _, addon = ...", "",
             "-- Generated by scripts/generate_quest_places.py. See REFERENCES.md.",
             "-- One line per quest, read by QuestPlaces.lua: id, who gives it (S), who",
             "-- takes it back (E, \"=\" when it is the same) and where each objective is",
             "-- done (m creature, o object, i item, e event, x any of them), as map, x",
             "-- and y (0-100), then the name. An objective without a place is only its",
             "-- letter. A and B are the others who give it and who take it back.",
             "addon.QuestPlaceData = [==[", ""]
    for quest, row in sorted(rows.items()):
        fields = []
        if row["start"]:
            fields.append("S" + " ".join([*map(number, row["start"][:3]), row["start"][3]]).strip())
        if row["end"]:
            fields.append("E=" if row["end"] == row["start"] else
                          "E" + " ".join([*map(number, row["end"][:3]), row["end"][3]]).strip())
        fields += working(row["work"])
        for letter, field in (("A", "givers"), ("B", "takers")):
            fields += [letter + " ".join([*map(number, place[:3]), place[3]]).strip() for place in row[field]]
        if fields:
            lines.append(f"{quest}|" + "|".join(fields) + "|")
    lines += ["]==]", "", "-- The characters above who walk: how far from their place, in hundredths of the",
              "-- map.", "-- stylua: ignore", "addon.QuestWalkers = {"]
    walking = [f"[{source}] = {far}," for source, far in sorted(walking.items())]
    lines += ["    " + " ".join(walking[index:index + 7]) for index in range(0, len(walking), 7)]
    return "\n".join([*lines, "}", ""])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--check", action="store_true", help="the reviewed places are in the table")
    mode.add_argument("--reference", type=Path, help="build the table from the pinned archive")
    args = parser.parse_args()
    supplement = {int(quest): row for quest, row in json.loads(SUPPLEMENT.read_text(encoding="utf-8")).items()}
    if args.check:
        table = dict(re.findall(r"^(\d+)\|(.*)$", OUTPUT.read_text(encoding="utf-8"), re.M))
        for quest, row in supplement.items():
            fields = table.get(str(quest), "").split("|")
            if "work" in row and [field for field in fields if field[:1] in KINDS.values()] != working(row["work"]):
                parser.exit(1, f"{OUTPUT.name} is stale: {quest}\n")
        return
    rows, walking = extract(args.reference)
    keep(rows, dict(re.findall(r"^(\d+)\|(.*)$", OUTPUT.read_text(encoding="utf-8"), re.M)))
    for quest, row in supplement.items():
        rows[quest].update(row)
    OUTPUT.write_text(render(rows, walking), encoding="utf-8")


if __name__ == "__main__":
    main()
