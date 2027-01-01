#!/usr/bin/env python3
"""Pack the equipment found outside the dungeons of the loot catalogue.

Quest rewards, recipes, merchants, reputations, named creatures of the world,
random drops and player versus player rewards that a Horde character can get.
The inputs are not in the repository: clone https://github.com/wowsims/forever
(MIT) and unpack ForeverDB (GPL-3), see REFERENCES.md, "World equipment", and
run:

    python3 -I scripts/generate_world_gear.py DIR/assets/database/db.json FOREVERDB_DIR

The first gives the items and what kind of source they have, the second how to
get each one: ItemSourceData.lua. Only facts are read: IDs, names, levels,
stats, places, chances and prices. Nothing is executed. Then run
extend_world_gear.py, which adds the pieces of the low levels this database lacks.
"""

import collections
import importlib.util
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "ViperiumDB" / "WorldGearData.lua"
SOURCES = ROOT / "ViperiumDB" / "ItemSourceData.lua"
ALLIANCE = 1
SLOTS = {
    1: "Head", 2: "Neck", 3: "Shoulder", 4: "Back", 5: "Chest", 6: "Wrist", 7: "Hands", 8: "Waist",
    9: "Legs", 10: "Feet", 11: "Finger", 12: "Trinket", 13: "Weapon", 14: "Ranged",
}
# Letter of each stat, as Viperium/WorldGear.lua reads them.
STATS = {
    0: "a", 1: "b", 2: "c", 3: "d", 4: "e", 5: "f",
    # Damage of one school, piercing of the spells, damage of the blows.
    6: "A", 7: "F", 8: "R", 9: "H", 10: "N", 11: "S", 12: "P", 37: "D", 13: "g", 14: "h", 15: "u", 17: "i", 18: "j", 19: "k",
    21: "l", 22: "m", 23: "n", 24: "o", 25: "p", 26: "q", 27: "r", 28: "r", 31: "s",
}
PROFESSIONS = {1: 171, 2: 164, 3: 333, 4: 202, 8: 165, 11: 197}
# Raids that are not open yet: Blackwing Lair, Zul'Gurub, Ruins and Temple of
# Ahn'Qiraj, Naxxramas.
CLOSED = {2677, 1977, 3429, 3428, 3456}
# Quests before a quest where the database closes a circle: as in
# catalogues/zone_quests.json, all of them needed.
BEFORE = {95183: [95424, 95425], 95427: [95601, 95602]}
OFF_HAND = 3
# Crafted pieces whose recipe nobody can learn: no list names it, nor did Classic.
UNLEARNABLE = {7925, 9718, 12764, 12769, 12772, 12795, 12802, 15141}
# A boss reported by one player at 0% for a piece that only Pix Xizzix sells.
NOT_DROPPED = {(272403, 250076)}


def loot():
    """The items the dungeon catalogue already lists."""
    text = (ROOT / "ViperiumDB" / "DungeonData.lua").read_text(encoding="utf-8")
    found = set()
    for block in re.findall(r"equipment = \{(.*?)\}", text, re.S):
        found.update(int(value) for value in re.findall(r"\d+", block))
    return found


def reputation_rewards():
    """{ item: "r<faction>:<rank>" } of the reviewed reputations. The item
    database often names only the merchant of a reward, not the rank it asks."""
    text = (ROOT / "ViperiumDB" / "ReputationGuideData.lua").read_text(encoding="utf-8")
    text = re.sub(r"--[^\n]*", "", text)
    found, faction, rank = {}, None, None
    for match in re.finditer(r"\bid = (\d+),\s*name =|\brank = (\d+)|\bitem = (\d+)|\{ \d+, (\d+) \}", text):
        faction, rank = match[1] or faction, match[2] or rank
        item = match[3] or match[4]
        if item:
            found.setdefault(int(item), f"r{faction}:{rank}")
    return found


def with_reputation(item, sources, rewards):
    """What a reputation sells needs its rank: the merchant alone, or as player
    versus player gear, would look open to everybody."""
    if item in rewards and not any(row[0] == "r" for row in sources) and any(row[0] == "v" for row in sources):
        sources = [rewards[item], *sources]
    if any(row[0] == "r" for row in sources):
        sources = [row for row in sources if row[0] not in "vp"]
    return sources


def lua_reader():
    """The parser of Lua tables of the recipe generator."""
    spec = importlib.util.spec_from_file_location("recipes", ROOT / "scripts" / "generate_recipe_sources.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


# Rank, honor, marks and battleground of the Horde's rank gear by slot, and the
# seal that turns the rare piece into the epic one: rank and honor. Read on
# 2026-12-27, see REFERENCES.md, "World equipment".
RANK_GEAR = {
    "Back": ((3, 4500, 10, 3358), None),
    "Wrist": ((0, 4500, 10, 3277), (8, 1200)),
    "Waist": ((0, 6000, 10, 3358), (8, 1500)),
    "Feet": ((0, 7500, 10, 0), (9, 1500)),
    "Hands": ((0, 7500, 10, 3277), (10, 2250)),
    "Shoulder": ((0, 6350, 10, 3358), (12, 2250)),
    "Legs": ((0, 9000, 15, 3277), (12, 2650)),
    "Head": ((0, 9000, 15, 2597), (13, 2650)),
    "Chest": ((0, 9350, 15, 3358), (13, 2650)),
}
TWO_HANDED, WEAPONS, OFF_HANDS = (14, 22500, 20, 2597), (14, 12000, 10, 0), (14, 10500, 10, 0)
INSIGNIA, NECKLACE = (2, 5250, 0, 0), (4, 7500, 10, 0)
ARMORER, WEAPONSMITH, ACCESSORIES = 12792, 14581, 12793
# The quartermasters of Stormwind, whose side ForeverDB does not know, and the
# two of the Horde without a place in it.
STORMWIND = {12777, 12781}
CHESTS = {179697: "1434;30.5;47.8"}
PLACES = {15126: "1417;73.4;29.8", 14754: "1413;46.6;8.4"}
# Classic rank gear that no merchant of Forever sells.
OLD_RANKS = re.compile(
    r"^(Knight|Marshal|Field Marshal|Lieutenant Commander|General|Warlord|High Warlord|Grand Marshal|Champion|"
    r"Legionnaire|Blood Guard|First Sergeant|Sergeant Major|Senior Sergeant|Master Sergeant|Sergeant|Centurion|"
    r"Stone Guard)(-\w+)?'s "
)
# Most creatures that drop a random piece are from three levels below the item
# to one above: for the seven pieces without a list of creatures.
BELOW, ABOVE = 3, 1
SPARSE = 5
# The first zones of the Alliance: no place to send a Horde character of level 10.
# Dun Morogh, Elwynn Forest, Loch Modan, Westfall, Teldrassil and Darkshore.
ALLIANCE_LANDS = {1426, 1429, 1432, 1436, 1438, 1439}
# Places are packed in characters of this alphabet, as in GatheringSpots.lua:
# three for one on a grid of 512 by 512; two on a grid of 50 by 50, as fine as
# ForeverDB is, for the enemies of random drops.
ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
GRID, GROUND = 512, 50


def cells(points, grid):
    """The numbers of the squares that hold the points (percent of the map)."""
    return sorted({int(x * grid / 100) * grid + int(y * grid / 100) for x, y in points if 0 <= x < 100 and 0 <= y < 100})


class HowTo:
    """How to get each item, from the tables of ForeverDB."""

    shops = 2

    def __init__(self, folder, names):
        self.lua, self.names = lua_reader(), names
        text = (ROOT / "ViperiumDB" / "RecipeSourceData.lua").read_text(encoding="utf-8")
        self.patterns = dict(re.findall(r"^(\d+);(\S+)$", text, re.M))
        text = (ROOT / "ViperiumDB" / "TrainerRecipes.lua").read_text(encoding="utf-8")
        # The rank that lets learn a recipe: for some ForeverDB has the one where it turns yellow.
        self.trained = {int(spell): rank for spell, rank in re.findall(r"\{ (\d+), (\d+), \d+, \d+, \d+, ", text)}
        self.tables = {}
        for file in sorted(folder.glob("ForeverDB*.lua")):
            rows = None
            for line in file.read_text(encoding="utf-8").split("\n"):
                head = re.match(r"D\.(\w+) ?= ?D\.\w+ or", line)
                if head:
                    rows = self.tables.setdefault(head[1], {})
                    continue
                row = re.match(r't\[("?)([^\]"]+)\1\]=(.*)$', line)
                if row and rows is not None:
                    rows[row[2] if row[1] else int(row[2])] = row[3]
        self.creatures, self.things, self.quests, self.lines = {}, {}, {}, []
        # Known places by "d<creature>" or "o<object>", those already worked
        # out, and the creatures that drop random pieces.
        self.spots, self.located, self.crowd = {}, {}, set()
        self.zones = {}
        for key in self.tables["umaa"]:
            row = self.values("umaa", key)
            if row[2] > 0:
                # Continent, then the edges in the game's coordinates.
                self.zones.setdefault(row[0], (row[1], row[7], row[8], row[10], row[11]))
        self.near, self.areas = {}, set()

    def has(self, name, key):
        return key in self.tables[name]

    def get(self, name, key):
        raw = self.tables[name].get(key)
        if raw is None:
            return None
        return self.lua.table("X " + raw, "X") if raw[0] == "{" else self.lua.value_of(raw)

    def values(self, name, key):
        row = self.get(name, key)
        return self.lua.listed(row) if isinstance(row, dict) else []

    def pairs(self, name, key):
        """{ source: chance in ten-thousandths }, 0 when nobody knows it."""
        row = self.values(name, key)
        return dict(zip(row[::2], row[1::2]))

    def zone_at(self, continent, x, y):
        """The zone of a point in the game's coordinates. Where the squares of
        several overlap, that of the nearest creature with a zone."""
        inside = [
            area
            for area, (land, west, south, east, north) in self.zones.items()
            if land == continent and west <= x <= east and south <= y <= north
        ]
        if len(inside) < 2:
            return inside[0] if inside else None
        if not self.near:
            self.near = collections.defaultdict(set)
            for key in self.tables["spm"]:
                for area, points in (self.get("spm", key) or {}).items() if str(key)[0] == "c" else ():
                    if area in self.zones:
                        _, west, south, east, north = self.zones[area]
                        self.near[area].update(
                            (east - top / 1000 * (east - west), north - left / 1000 * (north - south))
                            for left, top in self.lua.groups(points, 2)
                        )
        return min(
            inside,
            key=lambda area: min(((a - x) ** 2 + (b - y) ** 2 for a, b in self.near[area]), default=float("inf")),
        )

    def places(self, key):
        """{ map: [(x, y), ...] } in percent: the points on the maps, else those
        in the game's coordinates."""
        if key in self.located:
            return self.located[key]
        found = {
            area: [(x / 10, y / 10) for x, y in self.lua.groups(points, 2)]
            for area, points in (self.get("spm", key) or {}).items()
        }
        if not found:
            for row in self.values("spw", key):
                continent, *points = self.lua.listed(row)
                for x, y in zip(points[::2], points[1::2]):
                    area = self.zone_at(continent, x, y)
                    if area:
                        _, west, south, east, north = self.zones[area]
                        spot = ((north - y) / (north - south) * 100, (east - x) / (east - west) * 100)
                        found.setdefault(area, []).append(spot)
        self.located[key] = found
        return found

    def spot(self, key):
        """Map and percent coordinates: the point in the middle of the map
        where most of them stand."""
        maps = self.places(key)
        best = max(maps, key=lambda area: (len(maps[area]), -area), default=None)
        if best is None:
            return ""
        points = maps[best]
        x, y = (sum(point[axis] for point in points) / len(points) for axis in (0, 1))
        near = min(points, key=lambda point: (point[0] - x) ** 2 + (point[1] - y) ** 2)
        return f"{best};{round(near[0], 1):g};{round(near[1], 1):g}"

    def mark(self, letter, number):
        """Keeps every known place of a creature or an object."""
        maps = self.places(("c" if letter == "d" else "o") + str(number))
        rows = []
        for area in sorted(maps, key=lambda area: (-len(maps[area]), area)):
            packed = "".join(
                ALPHABET[cell >> 12] + ALPHABET[cell >> 6 & 63] + ALPHABET[cell & 63] for cell in cells(maps[area], GRID)
            )
            if packed:
                rows.append(f"{area}:{packed}")
        if rows:
            self.spots[f"{letter}{number}"] = ",".join(rows)

    def ground(self):
        """Where the creatures that drop random pieces stand, by zone and by
        their lowest level."""
        found = collections.defaultdict(set)
        for npc in self.crowd:
            for area, points in self.places(f"c{npc}").items():
                if area in self.areas:
                    found[area, self.get("npc", npc)[3]].update(cells(points, GROUND))
        rows = collections.defaultdict(list)
        for (area, level), squares in sorted(found.items()):
            packed = "".join(ALPHABET[cell >> 6] + ALPHABET[cell & 63] for cell in sorted(squares))
            rows[area].append(f"{level}:{packed}")
        return [f"{area};{','.join(rows[area])}" for area in sorted(rows)]

    def creature(self, npc):
        row = self.get("npc", npc)
        if not row or not row.get(1):
            # The newest raids: only the item database has the name.
            if npc in self.names:
                self.creatures.setdefault(npc, f"{self.names[npc]};0;0;0;")
            return npc in self.names
        if npc not in self.creatures:
            place = PLACES.get(npc) or self.spot(f"c{npc}")
            self.creatures[npc] = f"{row[1]};{row.get(3) or 0};{row.get(4) or 0};{row.get(5) or 0};{place}"
        return True

    def thing(self, letter, number):
        name = self.get("obj" if letter == "o" else "item", number)
        if not name:
            return False
        self.things[f"{letter}{number}"] = f"{name[1]};{(CHESTS.get(number) or self.spot(f'o{number}')) if letter == 'o' else ''}"
        return True

    def quest(self, quest):
        """The quest and all those before it."""
        waiting = [quest]
        while waiting:
            number = waiting.pop()
            row = self.get("quest", number)
            if number in self.quests or not row:
                continue
            extra = self.get("qx", number) or {}

            def open_to_horde(value):
                return self.has("quest", value) and "A" not in self.tables["qflag"].get(value, "")

            anyone = [value for value in self.lua.listed(extra.get(3)) if value > 0 and open_to_horde(value)]
            every = [value for value in self.lua.listed(extra.get(4)) if value > 0 and open_to_horde(value)]
            if number in BEFORE:
                anyone, every = [], BEFORE[number]
            before = "|" + ".".join(map(str, anyone)) if anyone else ".".join(map(str, every))
            self.quests[number] = f"{row.get(3) or 0};{before};{row[1]}"
            waiting.extend(anyone + every)

    def merchants(self, item):
        """The Horde's and the neutral ones, those with a place first."""
        rows = []
        for npc in self.values("vend", item):
            row = self.get("npc", npc)
            side = self.tables["nfac"].get(npc, "")
            if row and side != '"A"' and npc not in STORMWIND and not re.search(r"Guard$|Elite$", row[1]):
                rows.append((not self.has("spm", f"c{npc}"), side != '"H"', npc))
        return [npc for _, _, npc in sorted(rows)]

    def only_alliance_sells(self, item):
        return self.has("vend", item) and not self.merchants(item)

    def price(self, npc, item):
        asked = self.get("vp", npc) or {}
        listed = self.get("iprice", item) or {}
        return asked[item][1] if item in asked else listed.get(1) or 0

    def craft(self, spell):
        row = self.get("recipe", spell)
        if not row:
            return f"c{spell}:0:::"
        reagents = ".".join(f"{item}x{count}" for item, count in sorted((row.get("re") or {}).items()))
        patterns = ".".join(map(str, self.lua.listed(row.get("i"))))
        # Where the first merchant or creature that gives the pattern stands.
        for pattern in self.lua.listed(row.get("i")):
            for kind, source in re.findall(r"\b([vdq])(\d+)", self.patterns.get(str(pattern), "")):
                (self.quest if kind == "q" else self.creature)(int(source))
                if kind == "d":
                    self.mark("d", int(source))
        for item in row.get("re") or {}:
            self.things[f"m{item}"] = f"{self.get('item', item)[1]};"
        rank = self.trained.get(spell, row["l"])
        return f"c{spell}:{rank}:{patterns}:{'t' if row.get('t') else ''}:{reagents}"

    def add(self, item, codes, slot):
        """The line of an item: `codes` are its sources in WorldGearData."""
        number, facts = item["id"], []
        letters = {code[0] for code in codes}
        if "w" in letters and "w" in codes:
            level = item["scalingOptions"]["0"].get("ilvl") or 0
            enemies = {}
            for npc in self.pairs("drop", number):
                row = self.get("npc", npc)
                # Whoever is a friend of somebody is no enemy to hunt.
                if row and row.get(3) and not self.has("nfac", npc):
                    enemies[npc] = (row[3], row.get(4) or row[3])
            low, high = max(1, level - BELOW), max(1, level + ABOVE)
            if len(enemies) > 8:
                # Without the odd creature far from the others.
                edge = len(enemies) // 10
                low = sorted(enemies.values())[edge][0]
                high = max(low, sorted(top for _, top in enemies.values())[len(enemies) - 1 - edge])
            maps = collections.Counter()
            for npc, (lowest, _) in enemies.items():
                if low <= lowest <= high:
                    self.crowd.add(npc)
                    for area, points in self.places(f"c{npc}").items():
                        # A few stand on a map of a whole continent.
                        if area in self.zones and area not in ALLIANCE_LANDS:
                            maps[area] += len(points)
            most = sorted(maps.items(), key=lambda row: (-row[1], row[0]))[:3]
            # Not a zone with a handful of them beside a full one.
            most = [area for area, count in most if count * SPARSE >= most[0][1]]
            self.areas.update(most)
            areas = ".".join(map(str, most))
            facts.append(f"w{low}-{high}:{areas}")
        named = {int(code[1:].split("@")[0]) for code in codes if code[0] == "d"}
        if named or "w" not in codes:
            drops = {npc: chance for npc, chance in self.pairs("drop", number).items() if chance > 0}
            if letters & {"d", "w"}:
                chosen = named or set(sorted(drops, key=lambda npc: (-drops[npc], npc))[:3])
                for npc in sorted(chosen, key=lambda npc: (-drops.get(npc, 0), npc)):
                    if self.creature(npc):
                        facts.append(f"d{npc}:{drops.get(npc, 0)}")
                        self.mark("d", npc)
                for letter, table in (("o", "odrop"), ("i", "idrop")):
                    chances = self.pairs(table, number)
                    for source in sorted(chances, key=lambda key: (-chances[key], key))[:2]:
                        if self.thing(letter, source):
                            facts.append(f"{letter}{source}:{chances[source]}")
                            if letter == "o":
                                self.mark("o", source)
            box = next((name for name in item["boxes"] if name), None)
            if box and not any(fact[0] == "o" for fact in facts):
                facts.append(f"n{box}:0")
        for code in codes:
            if code[0] == "q":
                self.quest(int(code[1:].split("@")[0]))
        if letters & {"v", "r", "p"}:
            for npc in self.merchants(number)[: self.shops]:
                self.creature(npc)
                facts.append(f"v{npc}:{self.price(npc, number)}")
        if letters & {"c", "b"}:
            made = item.get("spells") or self.values("rmade", number)
            facts.extend(self.craft(spell) for spell in made[:1])
        if "p" in letters and self.is_rank_gear(item):
            facts.append(self.rank_gear(item, slot))
        bind = item.get("bindType") or 0
        self.lines.append(f"{number};{bind};{','.join(fact for fact in facts if fact)}")

    @staticmethod
    def is_rank_gear(item):
        return item["name"].startswith(("Premier", "Insignia of the Horde"))

    def rank_gear_sold(self, item):
        return self.is_rank_gear(item) or bool(self.merchants(item["id"]))

    def rank_gear(self, item, slot):
        epic, seal, npc = item["quality"] >= 4, None, ACCESSORIES
        if slot == "Weapon" or slot == "Ranged" or slot == "OffHand":
            price, npc = WEAPONS, WEAPONSMITH
            if item.get("handType") == 4:
                price = TWO_HANDED
            elif slot == "OffHand" or item.get("weaponType") in (0, 7):
                price = OFF_HANDS
        elif slot == "Trinket":
            price = INSIGNIA
        elif slot == "Neck":
            price = NECKLACE
        elif slot in RANK_GEAR:
            price, seal = RANK_GEAR[slot]
            npc = ARMORER if seal else ACCESSORIES
        else:
            return ""
        self.creature(npc)
        rank, honor = seal if epic and seal else (0, 0)
        return "p" + ":".join(map(str, (npc, *price, rank, honor)))

    def dungeon_drops(self, items):
        """The chances ForeverDB knows for the encounters of the catalogue."""
        text = (ROOT / "ViperiumDB" / "DungeonData.lua").read_text(encoding="utf-8")
        ids = set(map(int, re.findall(r"\d+", text)))
        rows = []
        for item in sorted(items):
            chances = [(npc, chance) for npc, chance in self.pairs("drop", item).items() if chance > 0 and npc in ids]
            if chances:
                rows.append(f"{item};" + ",".join(f"{npc}:{chance}" for npc, chance in sorted(chances)))
        return rows

    def write(self, dungeon_items):
        lines = [
            "local _, addon = ...",
            "",
            "-- Generated by scripts/generate_world_gear.py. See REFERENCES.md.",
            "-- How to get the items of WorldGearData.lua, read by ItemSources.lua, which",
            "-- describes the lines. Chances in ten-thousandths, prices in copper.",
            "-- stylua: ignore",
            "addon.ItemSourceData = {",
            "    items = [[",
            *sorted(self.lines, key=lambda line: int(line.split(";")[0])),
            "]],",
        ]
        stores = (
            ("creatures", self.creatures), ("things", self.things), ("quests", self.quests), ("spots", self.spots),
        )
        for title, store in stores:
            lines.append(f"    {title} = [[")
            lines.extend(f"{key};{store[key]}" for key in sorted(store, key=lambda key: (str(type(key)), key)))
            lines.append("]],")
        lines += ["    ground = [[", *self.ground(), "]],"]
        lines += ["    dungeons = [[", *self.dungeon_drops(dungeon_items), "]],", "}"]
        SOURCES.write_text("\n".join(lines) + "\n", encoding="utf-8")


def number(value):
    return f"{round(value, 1):g}"


def main():
    data = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    known, rewards = loot(), reputation_rewards()
    npcs = {row["id"]: row["name"] for row in data["npcs"]}
    how = HowTo(Path(sys.argv[2]), npcs)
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
        # The names of the random pieces "of the Champion" and "Warlord's Axe" are
        # not of rank gear.
        if item["id"] in UNLEARNABLE:
            continue
        rank_gear = item.get("bindType") == 1
        if rank_gear and (OLD_RANKS.match(item["name"]) and not how.merchants(item["id"])):
            continue
        if how.only_alliance_sells(item["id"]) or re.match(r"Insignia of the Alliance|Stormpike ", item["name"]):
            continue
        sources = []
        item["boxes"] = [
            name
            for row in item.get("sources") or []
            if (name := row.get("drop", {}).get("otherName")) not in (None, "World Drop", "Trash", "Multiple NPCs")
        ]
        item["spells"] = [
            row["crafted"]["spellId"] for row in item.get("sources") or [] if row.get("crafted", {}).get("spellId")
        ]
        for row in item.get("sources") or []:
            kind = next(iter(row))
            value = row[kind]
            zone = value.get("zoneId") or 0
            if ALLIANCE in (value.get("faction"), value.get("factionId")) or zone in CLOSED:
                continue
            if (item["id"], value.get("npcId")) in NOT_DROPPED:
                continue
            place = f"@{zone}" if zone > 0 else ""
            if kind == "quest":
                if "A" in how.tables["qflag"].get(value["id"], ""):
                    continue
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
                sources.append("p" if rank_gear else "w")
            elif kind == "drop":
                name = value.get("npcId") and npcs.get(value["npcId"])
                if name:
                    names[value["npcId"]] = name
                    sources.append(f"d{value['npcId']}{place}")
                elif item.get("bindType") == 2 or place:
                    sources.append(f"w{place}")
        sources = with_reputation(item["id"], sources, rewards)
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
        # Quest rewards the item database also counts as player versus player.
        if not how.rank_gear_sold(item):
            sources = [row for row in sources if row != "p"]
            if not sources:
                continue
        how.add(item, sources, slot)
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
    how.write(known)
    print({slot: len(rows) for slot, rows in slots.items()}, sum(map(len, slots.values())))


if __name__ == "__main__":
    main()
