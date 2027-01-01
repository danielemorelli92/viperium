#!/usr/bin/env python3
"""Build a standalone outdoor quest index from numeric Forever game facts."""

import argparse
import base64
import collections
import io
import json
from pathlib import Path
import re
import struct
import zipfile


ROOT = Path(__file__).resolve().parents[1]
SNAPSHOT = ROOT / "catalogues" / "zone_quests.json"
# Reviewed rows that the pinned reference export misses or misdescribes. A row
# whose ID is already in the snapshot updates that row; any other row is added.
SUPPLEMENT = ROOT / "catalogues" / "zone_quest_supplement.json"
OUTPUT = ROOT / "ViperiumDB" / "ZoneQuestData.lua"
RACES = {2, 5, 6, 8, 34}
REFERENCE = "1.1.20"
# Givers of Mount Hyjal whose side the reference lost after 1.1.17.
SIDES = {244512: b"H", 265788: b"H", 267121: b"AH"}
# A reward of another game mode and a contest of one week between players.
SKIPPED = {96383, 96919}
WITHDRAWN = b"no longer available within the game"


def zone_ids():
    text = (ROOT / "ViperiumDB" / "QuestZonesData.lua").read_text(encoding="utf-8")
    return {int(zone) for zone in re.findall(r"^    \{ (\d+), \d+, \d+ \},$", text, re.M)}


def decode(encoded):
    """Read the definite-length CBOR values used by the reference export."""
    stream = io.BytesIO(base64.b64decode(encoded, validate=True))

    def value():
        initial = stream.read(1)
        if not initial:
            raise ValueError("unexpected end of record")
        major, size = divmod(initial[0], 32)
        if major == 7:
            if size in (25, 26, 27):
                return struct.unpack({25: ">e", 26: ">f", 27: ">d"}[size], stream.read(2 ** (size - 24)))[0]
            return {20: False, 21: True, 22: None}[size]
        if 24 <= size <= 27:
            size = int.from_bytes(stream.read(2 ** (size - 24)), "big")
        if major == 0:
            return size
        if major == 1:
            return -1 - size
        if major in (2, 3):
            return stream.read(size)
        if major == 4:
            return [value() for _ in range(size)]
        if major == 5:
            return {value(): value() for _ in range(size)}
        raise ValueError("unsupported record type")

    result = value()
    if stream.read(1):
        raise ValueError("unread record bytes")
    return result


def scalars(record):
    """The single-value fields of a record by number: a list counts from 1."""
    values = record.get(b"S", {})
    if isinstance(values, list):
        return {index: value for index, value in enumerate(values, 1) if value is not None}
    return values


def numeric_map(archive, name):
    data = archive.read(f"QuestieDB/support/Forever/Zones/{name}.lua")
    return {int(src): int(dest) for src, dest in re.findall(rb"^\s*\[(\d+)\] = (\d+),", data, re.M)}


def extract(reference):
    with zipfile.ZipFile(reference) as archive:
        toc = archive.read("QuestieDB/QuestieDB_Forever.toc")
        version = re.search(rb"^## Version: ([^\r\n]+)", toc, re.M)
        if not version or version[1].decode() != REFERENCE:
            raise ValueError(f"expected Forever reference {REFERENCE}")
        area_maps = numeric_map(archive, "areaIdToUiMapId")
        parents = numeric_map(archive, "subZoneToParentZone")

    fields = {
        b"Quest": {b"S", b"2", b"8", b"9", b"10", b"12", b"13", b"16", b"18", b"19", b"20", b"21", b"28", b"35"},
        b"Npc": {b"S", b"7"}, b"Object": {b"4"}, b"Item": {b"2", b"3", b"4"},
    }
    records = {kind: collections.defaultdict(dict) for kind in fields}
    for match in re.finditer(rb"^## X-(Quest|Npc|Object|Item)-(\d+)-(S|\d+): ([^\r\n]+)", toc, re.M):
        kind, identifier, field, raw = match.groups()
        if field in fields[kind] and not raw.startswith(b"~"):
            records[kind][int(identifier)][field] = decode(raw)
    zones = zone_ids()

    def outdoor(area):
        for _ in range(6):
            if type(area) is not int:
                break
            if area_maps.get(area) in zones:
                return area_maps[area]
            area = parents.get(area)

    def spawns(kind, identifier):
        value = records[kind].get(identifier, {}).get(b"7" if kind == b"Npc" else b"4")
        return {outdoor(area) for area in value} if isinstance(value, dict) else set()

    def indexed(value, key):
        if isinstance(value, dict):
            return value.get(key)
        if isinstance(value, list) and key <= len(value):
            return value[key - 1]

    def targets(item_id):
        item = records[b"Item"].get(item_id, {})
        if item.get(b"4"):
            return set()  # Container sources need a separate traversal.
        sources = [spawns(kind, identifier)
            for field, kind in ((b"2", b"Npc"), (b"3", b"Object"))
            for identifier in item.get(field, [])]
        if sources and all(sources):
            return set.union(*sources)
        return set()

    def work_map(quest):
        objectives = quest.get(b"10")
        if not objectives or quest.get(b"9") or quest.get(b"28") or any(indexed(objectives, i) for i in (4, 5, 6)):
            return None
        locations = []
        for i, kind in ((1, b"Npc"), (2, b"Object"), (3, b"Item")):
            for objective in indexed(objectives, i) or []:
                maps = targets(objective[0]) if kind == b"Item" else spawns(kind, objective[0])
                # All mapped objective sources must point to a real outdoor destination.
                if len(maps) != 1 or None in maps:
                    return None
                locations.extend(maps)
        if len(set(locations)) == 1:
            return locations[0]

    rows = []
    for identifier, quest in sorted(records[b"Quest"].items()):
        info = scalars(quest)
        starters = indexed(quest.get(b"2"), 1)
        minimum, level = info.get(4), info.get(5)
        if not (starters and type(minimum) is int and 1 <= minimum <= 60
                and type(level) is int and 1 <= level <= 60 and outdoor(info.get(17))):
            continue
        if identifier in SKIPPED or b"<NYI>" in info.get(1, b""):
            continue
        # Season of Discovery leftovers, still in the client: "no longer available".
        if any(WITHDRAWN in text for text in quest.get(b"8") or [] if isinstance(text, bytes)):
            continue
        if (
            info.get(7) or info.get(23, 0) & (64 | 1024 | 4096 | 32768 | 65536)
            or info.get(24, 0) & 1
            or any(info.get(field) for field in (25, 30, 31, 33, 34, 36))
            or any(quest.get(field) for field in (b"18", b"19", b"20", b"21", b"35"))
            or indexed(quest.get(b"2"), 2) or indexed(quest.get(b"2"), 3)
        ):
            continue
        race_mask = info.get(6, 0)
        races = sorted(race for race in RACES if race_mask & (1 << (race - 1))) if race_mask else []
        if race_mask and not races:
            continue
        if any(scalars(records[b"Npc"].get(npc, {})).get(13, SIDES.get(npc)) not in (b"H", b"AH") for npc in starters):
            continue
        all_spawns = [spawns(b"Npc", npc) for npc in starters]
        maps = set.union(*all_spawns)
        if any(not entry for entry in all_spawns) or len(maps) != 1 or None in maps:
            continue
        start = maps.pop()
        row = {"id": identifier, "start": start, "minimum": minimum, "level": level}
        work = work_map(quest)
        if work:
            row["work"] = work
        if races and set(races) != RACES:
            row["races"] = races
        if info.get(32):
            row["maximum"] = info[32]
        for field, name in ((b"12", "all"), (b"13", "any"), (b"16", "excluded")):
            if quest.get(field):
                row[name] = sorted(set(quest[field]) - {identifier})
        rows.append(row)
    return rows


def render(rows):
    zones, index, seen = zone_ids(), collections.defaultdict(list), set()
    fields = ("start", "work", "minimum", "level", "maximum", "races", "all", "any", "excluded", "elite")
    for row in rows:
        identifier = row["id"]
        if type(identifier) is not int or identifier <= 0 or identifier in seen or set(row) - {"id", *fields}:
            raise ValueError(f"invalid or duplicate quest {identifier}")
        if row["start"] not in zones or row.get("work", row["start"]) not in zones:
            raise ValueError(f"invalid outdoor map for {identifier}")
        if any(not 1 <= row[field] <= 60 for field in ("minimum", "level")):
            raise ValueError(f"invalid level for {identifier}")
        if "elite" in row and row["elite"] is not True:
            raise ValueError(f"invalid elite flag for {identifier}")
        if "maximum" in row and not row["minimum"] <= row["maximum"] <= 60:
            raise ValueError(f"invalid maximum level for {identifier}")
        for field in ("all", "any", "excluded", "races"):
            values = row.get(field, [])
            if len(values) > 32 or any(type(value) is not int or value <= 0 or value == identifier for value in values):
                raise ValueError(f"invalid {field} list for {identifier}")
            if field == "races" and not set(values) <= RACES:
                raise ValueError(f"invalid race for {identifier}")
        seen.add(identifier)
        index[row.get("work", row["start"])].append(row)

    lines = ["local _, addon = ...", "", "-- Generated by scripts/generate_zone_quest_catalogue.py. See REFERENCES.md.",
             "-- stylua: ignore", "addon.ZoneQuestData = {"]
    for map_id, quests in sorted(index.items()):
        lines.append(f"    [{map_id}] = {{")
        for row in sorted(quests, key=lambda row: (row["level"], row["id"])):
            values = [f"id = {row['id']}"]
            for field in fields:
                if field in row and row[field] != []:
                    value = row[field]
                    if isinstance(value, list):
                        encoded = "{ " + ", ".join(map(str, value)) + " }"
                    else:
                        encoded = "true" if value is True else str(value)
                    values.append(f"{field} = {encoded}")
            lines.append("        { " + ", ".join(values) + " },")
        lines.append("    },")
    return "\n".join([*lines, "}", ""])


def supplemented(rows):
    """Apply the reviewed supplement to snapshot rows without changing the snapshot."""
    merged = {row["id"]: dict(row) for row in rows}
    for row in json.loads(SUPPLEMENT.read_text(encoding="utf-8")):
        merged.setdefault(row["id"], {}).update(row)
    return sorted(merged.values(), key=lambda row: row["id"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true")
    mode.add_argument("--reference", type=Path, help="recompute the reviewed numeric snapshot from the pinned archive")
    args = parser.parse_args()
    rows = extract(args.reference) if args.reference else json.loads(SNAPSHOT.read_text(encoding="utf-8"))
    output = render(supplemented(rows))
    if args.check:
        if OUTPUT.read_text(encoding="utf-8") != output:
            parser.exit(1, f"{OUTPUT.name} is stale\n")
        return
    if args.reference:
        SNAPSHOT.write_text("[\n" + ",\n".join("  " + json.dumps(row) for row in rows) + "\n]\n",
                            encoding="utf-8")
    OUTPUT.write_text(output, encoding="utf-8")


if __name__ == "__main__":
    main()
