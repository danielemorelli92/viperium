#!/usr/bin/env python3
"""List the anvils, forges and fires a Horde character can use, and the recipes
that ask for one of them or for a camp feature.

    python3 -I scripts/generate_craft_stations.py --reference PATH_TO_ARCHIVE

The archive is ForeverDB 2026.12.26.331 (REFERENCES.md). A station counts only
among friends: at least two creatures friendly to the Horde within FRIENDS yards,
more than the others, and no Alliance but for one in five, as in the neutral towns.
"""

import argparse
from collections import Counter, defaultdict
from pathlib import Path
import re
import zipfile

OUTPUT = Path(__file__).resolve().parents[1] / "ViperiumDB" / "CraftStationsData.lua"
ANVIL, FORGE, FIRE = 1, 3, 4
CONTINENTS = {0, 1, 2991, 2997}
CITIES = {1454, 1456, 1458}
UNDERCITY = 1458
# Where the Alliance starts, and its cities: no place to send the Horde to.
ALLIANCE = {1426, 1429, 1431, 1432, 1433, 1436, 1438, 1439, 1453, 1455, 1457}
ZONES = {*range(1411, 1459), 2482, 2521, 2524, 2548, 2652} - {1414, 1415} - ALLIANCE
FRIENDS = 40
# The people of Caer Darrow, seen only with the Spectral Essence.
GHOSTS = {11277, 11279, 11280, 11281}
# Spots this close are one for the player.
APART = {ANVIL: 15, FORGE: 15, FIRE: 40}
# The decorations the client counts as fires are often out of reach (braziers on
# the walls, lamps): these stand on the ground.
FIRES = {"Campfire", "Bonfire", "Raging Bonfire", "Cozy Fire", "Warm Fire", "Roaring Fire", "Fire",
         "Firepit", "Stove", "Cauldron", "Bubbling Cauldron", "Boiling Cauldron", "Meat Rack",
         "Smoked Meat Rack", "Meat Smoker", "Smoking Rack", "Table Cooker", "Cooking Table",
         "Orc Cooker", "Cooking Brazier", "Cooking Fire"}


def numbers(text):
    return [float(value) for value in re.findall(r"-?\d+\.?\d*", text)]


def groups(text):
    return [numbers(group) for group in re.findall(r"\{(-?[\d,.-]+)\}", text or "")]


def read(path):
    tables = defaultdict(dict)
    with zipfile.ZipFile(path) as archive:
        for name in sorted(archive.namelist()):
            if not re.match(r"ForeverDB(_Full)?/ForeverDB[^/]*\.lua$", name):
                continue
            current = None
            for line in archive.read(name).decode("utf-8").splitlines():
                header = re.match(r"D\.(\w+) ?= ?D\.\w+ or", line)
                current = header[1] if header else current
                row = re.match(r't\[("?)(\w+)\1\]=(.*)$', line)
                if row and current:
                    tables[current][int(row[2]) if row[2].isdigit() else row[2]] = row[3]
    return tables


def places(tables):
    """{ map: (continent, south, east, north, west) }, in yards."""
    found = {}
    for row in tables["umaa"].values():
        values = numbers(row)
        if int(values[0]) in ZONES:
            found.setdefault(int(values[0]), (int(values[1]), values[7], values[8], values[10], values[11]))
    return found


def borders(tables):
    found = {}
    for row in tables["zbord"].values():
        zone, world = re.search(r"ui=(\d+)", row), re.search(r"w=\{(.*)\}\}$", row)
        if zone and world:
            found[int(zone[1])] = [list(zip(points[::2], points[1::2])) for points in groups(world[1] + "}")]
    return found


def inside(polygon, x, y):
    within = False
    for (ax, ay), (bx, by) in zip(polygon, polygon[1:] + polygon[:1]):
        if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax:
            within = not within
    return within


def zone_of(maps, edges, continent, x, y, z):
    def holds(zone):
        where, south, east, north, west = maps[zone]
        return where == continent and south <= x <= north and east <= y <= west

    for city in CITIES:
        if holds(city) and (city != UNDERCITY or z < 0):
            return city
    for zone in sorted(maps):
        if zone not in CITIES and holds(zone) and any(inside(edge, x, y) for edge in edges.get(zone, ())):
            return zone
    return None


def creatures(tables):
    """Who stands where, without the guests of the events. Creatures marked for
    both sides are also the neutral ones to fight: those leave money."""
    sides, found = {"H": "friend", "AH": "friend", "A": "foe"}, defaultdict(list)
    for key, row in tables["spw"].items():
        if not str(key).startswith("c") or int(key[1:]) in tables["nevent"] or int(key[1:]) in GHOSTS:
            continue
        mark = (tables["nfac"].get(int(key[1:])) or "").strip('"')
        side = "other" if mark == "AH" and int(key[1:]) in tables["gold"] else sides.get(mark, "other")
        for values in groups(row):
            for x, y in zip(values[1::2], values[2::2]):
                found[int(values[0])].append((x, y, side))
    return found


def friendly(near):
    count = Counter(near)
    return count["friend"] >= 2 and count["friend"] > count["other"] and count["friend"] >= 5 * count["foe"]


def stations(tables):
    maps, edges, crowd = places(tables), borders(tables), creatures(tables)
    rows = []
    for entity, focus in sorted(tables["gofocus"].items()):
        kind, name = int(focus), (re.match(r'\{"([^"]*)"', tables["obj"].get(entity, "")) or [0, ""])[1]
        if kind not in APART or kind == FIRE and name not in FIRES:
            continue
        for values in groups(tables["spwz"].get(f"o{entity}")):
            continent = int(values[0])
            if continent not in CONTINENTS:
                continue
            for x, y, z in zip(values[1::3], values[2::3], values[3::3]):
                near = [side for a, b, side in crowd[continent]
                        if (a - x) ** 2 + (b - y) ** 2 <= FRIENDS ** 2]
                zone = friendly(near) and zone_of(maps, edges, continent, x, y, z)
                if not zone or any(row[0] == kind and row[1] == continent and row[2] == zone
                                   and (row[3] - x) ** 2 + (row[4] - y) ** 2 < APART[kind] ** 2 for row in rows):
                    continue
                _, south, east, north, west = maps[zone]
                rows.append((kind, continent, zone, int(x), int(y),
                             round((west - y) / (west - east) * 100, 1), round((north - x) / (north - south) * 100, 1)))
    return sorted(rows)


def recipes(tables):
    found = defaultdict(list)
    for spell, row in tables["spell"].items():
        focus = re.search(r"focus=(\d+)", row)
        if focus and "reag=" in row and spell in tables["skt"]:
            found[int(focus[1])].append(spell)
    return found


def render(rows, asked, names):
    lines = ["local _, addon = ...", "",
             "-- Generated by scripts/generate_craft_stations.py. See REFERENCES.md.",
             "-- `recipes`: what each recipe asks to stand near, by station; `names` the",
             "-- stations. `places`, for the Horde: station; continent; yards north; yards",
             "-- west; UI map; x; y.", "-- stylua: ignore", "addon.CraftStationsData = {", "    names = {"]
    lines += [f'        [{kind}] = "{names[kind]}",' for kind in sorted(asked)]
    lines += ["    },", "    recipes = {"]
    for kind, spells in sorted(asked.items()):
        lines.append(f'        [{kind}] = "{",".join(map(str, sorted(spells)))}",')
    lines += ["    },", "    places = [["]
    lines += [f"{kind};{continent};{x};{y};{zone};{left};{top}" for kind, continent, zone, x, y, left, top in rows]
    return "\n".join([*lines, "]],", "}", ""])


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--reference", type=Path, required=True)
    tables = read(parser.parse_args().reference)
    rows, asked = stations(tables), recipes(tables)
    names = {kind: tables["sfocus"][kind].strip('"') for kind in asked}
    OUTPUT.write_text(render(rows, asked, names), encoding="utf-8")
    print(Counter(row[0] for row in rows), sum(map(len, asked.values())), "recipes")


if __name__ == "__main__":
    main()
