#!/usr/bin/env python3
"""Pack the known places of herbs, veins, schools of fish and skinnable creatures.

The input is not in the repository. Download the five packages listed in
REFERENCES.md ("Gathering places"), extract each one in its own directory and run:

    pip install cbor2
    python3 -I scripts/generate_gathering_spots.py --forever-nodes DIR --gathermate DIR \
        --gathering-guide DIR --questiedb DIR --foreverdb DIR

With --update only the creatures ForeverDB has seen skinned and the table lacks
are added to it: --questiedb and --foreverdb are enough.

Only facts are read: names, required ranks, levels, yields and coordinates.
"""

import argparse
import base64
import collections
import re
from pathlib import Path

import cbor2


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "ViperiumDB" / "GatheringSpots.lua"
ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
GRID = 512
HERBALISM, MINING, FISHING = 182, 186, 356

# Outdoor zones a Horde character gathers in, with the lowest sensible level:
# those of QuestZones.lua, then zones it has no quests for.
ZONES = {
    1411: 1, 1412: 1, 1420: 1, 2521: 1, 1413: 10, 1421: 10, 1442: 15, 1440: 19, 1424: 20,
    1441: 24, 1417: 30, 1443: 30, 1434: 30, 1418: 35, 1445: 35, 1444: 40, 1446: 40, 1425: 42,
    1427: 43, 1435: 38, 2548: 36, 2652: 38, 1448: 48, 1449: 48, 1428: 50, 1422: 51, 1452: 53,
    1423: 54, 2482: 54, 1451: 56,
    1416: 30, 1419: 45, 1430: 55, 1431: 20, 1447: 45,
}

# Veins that take the place of a commoner one now and then: the sources list
# every place where they may appear.
RARE = {"Silver Vein", "Gold Vein", "Truesilver Deposit", "Black Lotus"}
OOZE = {"Ooze Covered Thorium Vein": "Small Thorium Vein"}

ITEMS = {
    "Peacebloom": [2447], "Silverleaf": [765], "Earthroot": [2449], "Mageroyal": [785, 2452],
    "Briarthorn": [2450, 2452], "Stranglekelp": [3820], "Bruiseweed": [2453], "Wild Steelbloom": [3355],
    "Grave Moss": [3369], "Kingsblood": [3356], "Liferoot": [3357], "Fadeleaf": [3818],
    "Goldthorn": [3821], "Khadgar's Whisker": [3358], "Wintersbite": [3819], "Firebloom": [4625],
    "Purple Lotus": [8831, 8153], "Arthas' Tears": [8836], "Sungrass": [8838], "Blindweed": [8839],
    "Ghost Mushroom": [8845], "Gromsblood": [8846], "Golden Sansam": [13464], "Dreamfoil": [13463],
    "Mountain Silversage": [13465], "Plaguebloom": [13466], "Icecap": [13467], "Black Lotus": [13468],
    "Demonsage": [248821], "Marefoil": [248823],
    "Copper Vein": [2770], "Tin Vein": [2771], "Silver Vein": [2775], "Iron Deposit": [2772],
    "Gold Vein": [2776], "Mithril Deposit": [3858], "Truesilver Deposit": [7911],
    "Small Thorium Vein": [10620], "Rich Thorium Vein": [10620], "Dark Iron Deposit": [11370],
    "Heavy Thorium Vein": [248815], "Incendicite Mineral Vein": [3340], "Lesser Bloodstone Deposit": [4278],
    "Firefin Snapper School": [6359], "Oily Blackmouth School": [6358], "Sagefish School": [21071],
    "Greater Sagefish School": [21153], "Stonescale Eel Swarm": [13422], "School of Deviate Fish": [6522],
    "Floating Debris": [], "Floating Wreckage": [],
}
LEATHERS = ["Light Leather", "Medium Leather", "Heavy Leather", "Thick Leather", "Rugged Leather"]

# The items of LEATHERS, in the same order.
LEATHER_ITEMS = [2318, 2319, 4234, 4304, 8170]

# Beasts of the four zones new in Forever. No source tells yet which can be
# skinned, so the kind of animal decides, and the leather follows the level.
NEW_ZONES = {2482, 2521, 2548, 2652}
BEAST = re.compile(
    r"\b(Bear|Stag|Fox|Nightsaber|Chimaerok|Prideclaw|Galestrider|Vuldren|Ursera|Skyhopper|Crocolisk"
    r"|Tallstrider|Paletusk|Worg|Prowler|Wildplains|Snapper)\b"
)


def named_nodes(root):
    text = (root / "ForeverNodes" / "Data.lua").read_text(encoding="utf-8")
    kinds = {"herb": HERBALISM, "ore": MINING, "fish": FISHING}
    nodes, points, name = {}, collections.defaultdict(list), None
    for key, kind, title, skill in re.findall(
        r'key = "(\w+)", kind = "(\w+)", name = "([^"]+)".*?skill = (\d+)', text
    ):
        nodes[key] = (title, kinds[kind], max(1, int(skill)))
    for line in text[text.index("FN.points"):].split("\n"):
        header = re.match(r"    (\w+) = \{", line)
        name = nodes[header[1]][0] if header else name
        zone = re.match(r"\s*\[(\d+)\]=\{([^}]*)\}", line)
        if zone:
            values = [float(value) for value in zone[2].split(",") if value]
            points[(name, int(zone[1]))] += zip(values[::2], values[1::2])
    return {title: (skill, rank) for title, skill, rank in nodes.values()}, points


def recorded_nodes(root, guide):
    text = (guide / "GatheringGuideForever" / "Data" / "NodeNames.lua").read_text(encoding="utf-8")
    names = {int(key): value for key, value in re.findall(r'\[(\d+)\] = "([^"]+)"', text)}
    points, zone = collections.defaultdict(list), None
    for part in ("Herbalism", "Mining"):
        path = root / "GatherMate2_Data" / "forever" / f"{part}Data.lua"
        for line in path.read_text(encoding="utf-8").split("\n"):
            match = re.match(r"\s*\[(\d+)\] = (\{|\d+)", line)
            if match and match[2] == "{":
                zone = int(match[1])
            elif match and int(match[2]) in names:
                place, name = int(match[1]), names[int(match[2])]
                name = OOZE.get(name, name.replace("Ooze Covered ", ""))
                points[(name, zone)].append((place // 1000000 / 10000, place // 100 % 10000 / 10000))
    return points


def plain(value):
    if isinstance(value, list):
        value = dict(enumerate(value, 1))
    return {
        key: entry.decode("utf-8", "replace") if isinstance(entry, bytes) else entry
        for key, entry in value.items()
        if not isinstance(key, bytes)
    }


def entities(root, kind, field):
    """{ id: (scalars, { area: [[x, y], ...] }) } of QuestieDB's baked store."""
    stored, parts = collections.defaultdict(dict), collections.defaultdict(list)
    pattern = re.compile(rf"## X-{kind}-(\d+)-(S|{field})(?:-(\d+))?: (\S+)")
    with open(root / "QuestieDB" / "QuestieDB_Forever.toc", encoding="utf-8") as toc:
        for line in toc:
            match = pattern.match(line)
            if match and match[3]:
                parts[(int(match[1]), match[2])].append(match[4])
            elif match and not match[4].startswith("~"):
                stored[int(match[1])][match[2]] = match[4]
    for (key, part), chunks in parts.items():
        stored[key][part] = "".join(chunks)

    def decode(text):
        return plain(cbor2.loads(base64.b64decode(text + "=" * (-len(text) % 4)))) if text else {}

    return {key: (decode(row.get("S")), decode(row.get(str(field)))) for key, row in stored.items()}


def area_maps(root):
    text = (root / "QuestieDB" / "support" / "Forever" / "Zones" / "areaIdToUiMapId.lua").read_text(
        encoding="utf-8"
    )
    maps = {}
    for block in reversed(re.findall(r"\[\[return \{(.*?)\}\]\]", text, re.S)):
        maps.update({int(a): int(b) for a, b in re.findall(r"^\s*\[(\d+)\] = (\d+)", block, re.M)})
    return maps


def places(spawns, maps):
    for area, rows in spawns.items():
        for row in rows:
            yield maps.get(area), (row[0] / 100, row[1] / 100)


def distinct(points, reach):
    """The points of all the sources, one for each place."""
    kept, cells = [], collections.defaultdict(list)
    for x, y in points:
        if not (0 < x < 1 and 0 < y < 1):
            continue
        column, row = int(x / reach), int(y / reach)
        near = (
            other
            for i in (-1, 0, 1)
            for j in (-1, 0, 1)
            for other in cells[(column + i, row + j)]
        )
        if all(abs(x - a) > reach or abs(y - b) > reach for a, b in near):
            cells[(column, row)].append((x, y))
            kept.append((x, y))
    return kept


def pack(points):
    values = sorted(int(x * GRID) * GRID + int(y * GRID) for x, y in points)
    return "".join(ALPHABET[v >> 12] + ALPHABET[v >> 6 & 63] + ALPHABET[v & 63] for v in values)


def leather(yields, level):
    if yields:
        rows = sorted(((yields.get(name, 0), i) for i, name in enumerate(LEATHERS, 1)), reverse=True)
        return "".join(str(i) for amount, i in rows[:2] if amount >= 0.25)
    # The leather most Classic creatures of the level give.
    return str(1 if level <= 26 else 2 if level <= 31 else 3 if level <= 40 else 4 if level <= 50 else 5)


def skinned(root):
    """{ creature: { leather: share } } of the creatures players of Forever skinned."""
    text = (root / "ForeverDB" / "ForeverDB_5.lua").read_text(encoding="utf-8")
    text = text[text.index("\nD.skin = "):]
    yields = collections.defaultdict(dict)
    for item, body in re.findall(r"\[(\d+)\]=\{([\d,]+)\}", text[: text.index("\nD.", 5)]):
        if int(item) in LEATHER_ITEMS:
            values = list(map(int, body.split(",")))
            for creature, chance in zip(values[::2], values[1::2]):
                yields[creature][LEATHERS[LEATHER_ITEMS.index(int(item))]] = chance / 10000
    return yields


def measured(questiedb, foreverdb, maps):
    """The herds of `skinned` by zone, the neutral ones too: somebody did skin them."""
    herds, creatures = collections.defaultdict(dict), entities(questiedb, "Npc", 7)
    for key, yields in sorted(skinned(foreverdb).items()):
        scalars, spawns = creatures.get(key, ({}, {}))
        name, low, high = scalars.get(1), scalars.get(4, 0), scalars.get(5, 0)
        kinds = leather(yields, high)
        if name and low > 1 and kinds and not scalars.get(6):
            for zone, point in places(spawns, maps):
                herds[zone].setdefault((name, low, high, kinds, False), []).append(point)
    return herds


def herd_lines(herds):
    """{ creature: its line }, without those of a few places."""
    lines = {}
    for (name, low, high, kinds, presumed), rows in sorted(herds.items()):
        rows = distinct(rows, 0.005)
        if len(rows) >= 4:
            mark = ", true" if presumed else ""
            lines[name] = f"                {{ {quote(name)}, {low}, {high}, {quote(kinds)}, {quote(pack(rows))}{mark} }},"
    return lines


def update(herds):
    """Adds to the table the herds of creatures it does not have in a zone."""
    added = 0

    def zone(match):
        nonlocal added
        lines = match[3].splitlines()
        known = {re.match(r'\s+\{ "((?:[^"\\]|\\.)*)"', line)[1]: line for line in lines}
        new = {name: line for name, line in herd_lines(herds[int(match[2])]).items() if name not in known}
        added += len(new)
        return match[1] + "".join(line + "\n" for _, line in sorted({**known, **new}.items())) + match[4]

    text = re.sub(
        r"(^        \[(\d+)\] = \{\n.*?^            skins = \{\n)(.*?)(^            \},\n)",
        zone, OUTPUT.read_text(encoding="utf-8"), flags=re.M | re.S,
    )
    OUTPUT.write_text(text, encoding="utf-8", newline="\n")
    print(f"{added} herds added, {OUTPUT.stat().st_size} bytes")


def quote(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    parser.add_argument("--update", action="store_true", help="only add the creatures of ForeverDB")
    for name in ("questiedb", "foreverdb"):
        parser.add_argument(f"--{name}", type=Path, required=True)
    for name in ("forever-nodes", "gathermate", "gathering-guide"):
        parser.add_argument(f"--{name}", type=Path)
    args = parser.parse_args()
    seen = measured(args.questiedb, args.foreverdb, area_maps(args.questiedb))
    if args.update:
        return update(seen)
    if not (args.forever_nodes and args.gathermate and args.gathering_guide):
        parser.error("without --update every package is needed")

    nodes, points = named_nodes(args.forever_nodes)
    nodes["School of Deviate Fish"] = (FISHING, 1)
    for key, rows in recorded_nodes(args.gathermate, args.gathering_guide).items():
        points[key] += rows
    maps = area_maps(args.questiedb)
    # QuestieDB lists every vein a place may hold, so it only fills the gaps.
    gaps = collections.defaultdict(list)
    for scalars, spawns in entities(args.questiedb, "Object", 4).values():
        if scalars.get(1) in nodes:
            for zone, point in places(spawns, maps):
                gaps[(scalars[1], zone)].append(point)
    for key, rows in gaps.items():
        if not points.get(key):
            points[key] = rows

    guide = args.gathering_guide / "GatheringGuideForever_Skinning" / "SkinningYields.lua"
    yields = {
        int(key): {name: float(amount) for name, amount in re.findall(r'\["([^"]+)"\] = ([\d.]+)', body)}
        for key, body in re.findall(r"\[(\d+)\] = \{(.*?)\n\t\}", guide.read_text(encoding="utf-8"), re.S)
    }
    herds = collections.defaultdict(dict)
    for key, (scalars, spawns) in entities(args.questiedb, "Npc", 7).items():
        name, low, high = scalars.get(1), scalars.get(4, 0), scalars.get(5, 0)
        # Only ordinary creatures the Horde can attack.
        # Rabid Longtooth is 8-48 in the source: a typing error for the low end.
        low = high - 1 if high - low > 10 else low
        if not name or low < 1 or scalars.get(6) or "H" in scalars.get(13, ""):
            continue
        presumed = key not in yields and low > 1 and BEAST.search(name)
        if key not in yields and not presumed:
            continue
        for zone, point in places(spawns, maps):
            if key in yields or zone in NEW_ZONES:
                kinds = leather(yields.get(key), high)
                if kinds:
                    row = herds[zone].setdefault((name, low, high, kinds, bool(presumed)), [])
                    row.append(point)

    order = sorted(nodes, key=lambda name: (nodes[name][0], nodes[name][1], name))
    lines = [
        "local _, addon = ...",
        "",
        "-- Generated by scripts/generate_gathering_spots.py. See REFERENCES.md.",
        "-- Known places of the outdoor zones, three characters each: x and y on a grid",
        "-- of 512 by 512, read by GatheringAdvisor.",
        "-- nodes: { skill, rank, name, items, rare = true when it seldom appears }.",
        "-- zones: { low = lowest sensible level, nodes = { [node] = places }, skins = {",
        "-- { creature, lowest level, highest level, leathers (1 light to 5 rugged),",
        "-- places, true when only presumed skinnable } } }.",
        "-- stylua: ignore",
        "addon.GatheringSpots = {",
        "    nodes = {",
    ]
    total = 0
    for name in order:
        skill, rank = nodes[name]
        items = ", ".join(map(str, ITEMS.get(name, [])))
        rare = ", rare = true" if name in RARE else ""
        lines.append(f"        {{ {skill}, {rank}, {quote(name)}, {{ {items} }}{rare} }},")
    lines += ["    },", "    zones = {"]
    for zone, low in sorted(ZONES.items()):
        lines += [f"        [{zone}] = {{", f"            low = {low},", "            nodes = {"]
        for index, name in enumerate(order, 1):
            rows = distinct(points.get((name, zone), []), 0.003)
            if rows:
                total += len(rows)
                lines.append(f"                [{index}] = {quote(pack(rows))},")
        lines += ["            },", "            skins = {"]
        kept = {**herd_lines(seen[zone]), **herd_lines(herds[zone])}
        lines += [line for _, line in sorted(kept.items())]
        lines += ["            },", "        },"]
    lines += ["    },", "}", ""]
    OUTPUT.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print(f"{total} places in {len(ZONES)} zones, {OUTPUT.stat().st_size} bytes")


if __name__ == "__main__":
    main()
