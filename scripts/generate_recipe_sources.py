#!/usr/bin/env python3
"""Pack where every recipe of ViperiumDB/RecipeItems.lua comes from.

The inputs are not in the repository. Clone them and pass their folders (see
REFERENCES.md, "Where recipes come from"):

    python3 -I scripts/generate_recipe_sources.py \
        --craftseeker DIR --oneforall DIR --questiedb DIR

Only facts are read: IDs, names, places and levels. The files are parsed as
text and never executed. Merchants, quests and creatures a Horde character
cannot use are left out, unless a recipe has nothing but an Alliance merchant
or quest.
"""

import argparse
import collections
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "ViperiumDB" / "RecipeSourceData.lua"
SUPPLEMENT = ROOT / "catalogues" / "recipe_source_supplement.json"
ALLIANCE, HORDE = 1, 2
ALLIANCE_REPUTATIONS = {2586, 2740}
# More creatures than this and a recipe is a random drop: the levels say more.
FEW_CREATURES = 8
KEPT = {"vendor": 3, "quest": 2, "creature": 3}
PROFESSIONS = (
    "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering", "FirstAid", "Leatherworking", "Tailoring",
)
# The names the dungeon catalogue uses.
PLACES = {
    "Deadmines": "The Deadmines",
    "Stormwind Stockade": "The Stockade",
    "Scarlet Monastery: Cathedral": "Scarlet Cathedral",
    "Scarlet Monastery: Armory": "Scarlet Armory",
    "Scarlet Monastery: Library": "Scarlet Library",
    "The Temple of Atal'Hakkar": "Sunken Temple",
    "The Temple of Atal'hakkar": "Sunken Temple",
    "Barrow Deeps": "The Barrow Deeps",
    "The Shaper's Terrace": "Shaper's Terrace",
    "Dire Maul: North": "Dire Maul (North)",
    "Stratholme: Living": "Stratholme",
    "Krol'dok Stronghold": "The Krol'dok Stronghold",
    "City of Dalaran": "The City of Dalaran",
    "Ruins of Lordaeron": "The Ruins of Lordaeron",
    "Ahn'Qiraj Temple": "Temple of Ahn'Qiraj",
    "Zone 2597": "Alterac Valley",
}
# Zones without a map of their own, by the area ID QuestieDB gives.
AREAS = {
    209: "Shadowfang Keep", 491: "Razorfen Kraul", 717: "The Stockade", 718: "Wailing Caverns",
    719: "Blackfathom Deeps", 721: "Gnomeregan", 722: "Razorfen Downs", 796: "Scarlet Monastery",
    1176: "Zul'Farrak", 1337: "Uldaman", 1477: "Sunken Temple", 1581: "The Deadmines", 1583: "Blackrock Spire",
    1584: "Blackrock Depths", 1977: "Zul'Gurub", 2017: "Stratholme", 2057: "Scholomance", 2100: "Maraudon",
    2159: "Onyxia's Lair", 2437: "Ragefire Chasm", 2557: "Dire Maul", 2677: "Blackwing Lair", 2717: "Molten Core",
}
CONTINENTS = {"Kalimdor", "Eastern Kingdoms"}
TOKEN = re.compile(
    r'\s+|--\[\[.*?\]\]|--[^\n]*|"(?:[^"\\]|\\.)*"|\'(?:[^\'\\]|\\.)*\'|-?\d+(?:\.\d+)?|[A-Za-z_][\w.]*|[{}\[\]=,;]', re.S
)


def value_of(token):
    if token[0] in "\"'":
        return re.sub(r"\\(.)", r"\1", token[1:-1])
    if token[0].isdigit() or token[0] == "-":
        return float(token) if "." in token else int(token)
    # Craftseeker writes E for an empty list.
    return {"true": True, "false": False, "nil": None, "E": {}}.get(token, token.rsplit(".", 1)[-1])


def table(text, head):
    """The Lua table literal after `head`, as nested dictionaries."""
    at = text.index("{", text.index(head) + len(head))
    stack, key, last = [], None, None

    def put():
        nonlocal key, last
        if last is not None:
            target = stack[-1]
            if key is None:
                target[1] += 1
                target[0][target[1]] = last[0]
            else:
                target[0][key[0]] = last[0]
        key = last = None

    while True:
        match = TOKEN.match(text, at)
        if not match:
            raise ValueError(f"unexpected text: {text[at:at + 60]!r}")
        token, at = match[0], match.end()
        if token[0].isspace() or token.startswith("--"):
            continue
        if token == "{":
            stack.append([{}, 0, key])
            key = None
        elif token == "}":
            put()
            done, _, key = stack.pop()
            if not stack:
                return done
            last = (done,)
        elif token in ("]", "="):
            if last is not None:
                key, last = last, None
        elif token in ",;":
            # A nil still takes its place in the list.
            put()
        elif token != "[":
            last = (value_of(token),)


def listed(row):
    return [row[index] for index in sorted(key for key in (row or {}) if isinstance(key, int))]


def groups(row, size):
    values = listed(row)
    return [values[index:index + size] for index in range(0, len(values), size)]


class Sources:
    def __init__(self, craftseeker, oneforall, questiedb):
        text = (craftseeker / "Data.lua").read_text(encoding="utf-8")
        for name in (
            "SOURCES", "ITEM_SOURCES", "RATES", "VENDORS", "REWARDS", "PLACES", "NAMES", "OBJECTS", "FISH",
            "AREAMAPS", "LEVELS",
        ):
            setattr(self, name.lower(), table(text, f"\nCS.BUILTIN_{name} = "))
        self.containers = {row: listed(value)[0] for row, value in self.containers_of(text).items()}
        self.how = {row[4]: row for row in self.sources.values() if row.get(4)}
        self.recipes = {}
        for name in PROFESSIONS:
            text = (oneforall / "OneForAll" / "Data" / "Professions" / f"{name}.lua").read_text(encoding="utf-8")
            head = re.search(r'PROFESSION_RECIPES\["[^"]+"\] = ', text)[0]
            for row in table(text, head).values():
                if row.get("ri"):
                    self.recipes[row["ri"]] = row.get("src") or {}
        base = questiedb / "data" / "Forever"
        delta = questiedb / "src" / "corrections" / "Forever" / "generated"
        self.items = table((base / "foreverItemDB.lua").read_text(encoding="utf-8"), "itemData = [[return")
        self.npcs = table((base / "foreverNpcDB.lua").read_text(encoding="utf-8"), "npcData = [[return")
        self.item_delta = table((delta / "foreverBaseItem.lua").read_text(encoding="utf-8"), "return")
        self.npc_delta = table((delta / "foreverBaseNpc.lua").read_text(encoding="utf-8"), "return")
        self.maps = {}
        for source in self.recipes.values():
            for kind in "vdt":
                for row in listed(source.get(kind) if isinstance(source.get(kind), dict) else {}):
                    if row.get(4):
                        self.maps[row[4]] = row[3]

    @staticmethod
    def containers_of(text):
        return table(text, "\nCS.BUILTIN_SOURCE_ITEMS = ")

    def place(self, name):
        return None if name in CONTINENTS else PLACES.get(name, name)

    def side(self, npc):
        """The faction a creature is friendly to: "A", "H", "AH" or None."""
        delta = self.npc_delta.get(npc, {})
        return delta.get("friendlyToFaction") or self.npcs.get(npc, {}).get(13)

    def levels_of(self, npc):
        row, delta = self.npcs.get(npc, {}), self.npc_delta.get(npc, {})
        seen = self.levels.get(npc, {})
        low = delta.get("minLevel") or row.get(4) or seen.get(1)
        high = delta.get("maxLevel") or row.get(5) or seen.get(2)
        return (low, high) if low and high else None

    def npc_place(self, npc):
        found = self.places.get(npc)
        if isinstance(found, str):
            return self.place(found)
        for area in listed(found):
            if area in self.maps:
                return self.maps[area]
        zone = self.npcs.get(npc, {}).get(9)
        return self.maps.get(self.areamaps.get(zone)) or AREAS.get(zone)

    def vendors_of(self, item):
        """{ npc: (name, place, usable by the Horde) }"""
        rows = {}
        for npc, name, faction, area, _, _ in groups(self.vendors.get(item), 6):
            rows[npc] = [name, self.maps.get(area), faction != ALLIANCE]
        for row in listed(self.recipes.get(item, {}).get("v")):
            mine = "H" in (row.get("fac") or "H")
            if row[1] in rows:
                rows[row[1]][1] = rows[row[1]][1] or self.place(row.get(3))
                rows[row[1]][2] = rows[row[1]][2] or mine
            else:
                rows[row[1]] = [row[2], self.place(row.get(3)), mine]
        if not rows:
            # The merchants of Classic, for the few the others leave out.
            for npc in listed(self.items.get(item, {}).get(14)):
                if npc in self.npcs:
                    rows[npc] = [self.npcs[npc][1], None, "H" in (self.side(npc) or "H")]
        for npc, row in rows.items():
            row[1] = row[1] or self.npc_place(npc)
        return rows

    def quests_of(self, item):
        """{ quest: (name, place) } of the Horde and of both factions; then
        those of the Alliance."""
        rows, others = {}, {}
        for quest in listed(self.item_sources.get(item, {}).get(4)):
            reward = self.rewards.get(quest)
            if reward and reward.get(1) and reward.get(4) == ALLIANCE:
                others[quest] = (reward[1], self.maps.get(reward.get(3)))
            elif reward and reward.get(1):
                area = reward.get(5) if reward.get(5) else reward.get(3)
                rows[quest] = (reward[1], self.maps.get(area))
        for row in listed(self.recipes.get(item, {}).get("qs")):
            # Craftseeker knows the faction of a quest: what it leaves out as
            # an Alliance one stays out.
            if row[1] not in rows and self.rewards.get(row[1], {}).get(4) != ALLIANCE:
                rows[row[1]] = (row[2], None)
        return rows, others

    def creatures_of(self, item):
        """Every creature that drops it, the best documented first."""
        found = {}
        for npc, name, chance, looted in groups(self.rates.get(item), 4):
            found[npc] = [chance * looted, name, None]
        for row in listed(self.recipes.get(item, {}).get("d")):
            if row[2] == "Trash":
                continue
            entry = found.setdefault(row[1], [0, row[2], None])
            entry[2] = self.place(row.get(3))
        others = set(listed(self.item_sources.get(item, {}).get(1)))
        delta = self.item_delta.get(item, {})
        others |= set(listed(delta["npcDrops"] if "npcDrops" in delta else self.items.get(item, {}).get(2)))
        others |= set(listed(delta.get("npcDrops_add")))
        for npc in others:
            name = self.names.get(npc) or self.npcs.get(npc, {}).get(1) or self.npc_delta.get(npc, {}).get("name")
            if name:
                found.setdefault(npc, [0, name, None])
        rows = []
        for npc, (score, name, place) in found.items():
            if self.side(npc) != "H":
                rows.append((-score, npc, name, place or self.npc_place(npc)))
        rows.sort(key=lambda row: (row[0], row[3] is None, row[1]))
        return rows


def pack(sources, supplement, items):
    names = {"creatures": {}, "quests": {}, "factions": {}}
    places, things, lines = {}, {}, []
    counts = collections.Counter()

    def index(store, name):
        return store.setdefault(name, len(store) + 1)

    def at(place):
        return f"@{index(places, place)}" if place else ""

    neutral = set(supplement["bothFactions"]["creatures"])
    for item in sorted(items):
        codes = []
        how = sources.how.get(item, {})
        rank = next(
            (value for faction, value in groups(how.get(10), 2) if faction not in ALLIANCE_REPUTATIONS), None
        )
        rank = f":{rank}" if rank and rank > 4 else ""
        vendors = sources.vendors_of(item)
        # Those of the Horde alone come first, then the known places.
        order = sorted(vendors, key=lambda npc: (sources.side(npc) != "H", vendors[npc][1] is None, npc))
        usable = [npc for npc in order if vendors[npc][2] or npc in neutral]
        for extra in supplement["merchants"]:
            if item in extra["items"]:
                names["creatures"][extra["id"]] = extra["name"]
                codes.append(f"v{extra['id']}{at(extra['place'])}")
        for npc in usable[: KEPT["vendor"]]:
            names["creatures"][npc] = vendors[npc][0]
            codes.append(f"v{npc}{rank}{at(vendors[npc][1])}")
        quests, others = sources.quests_of(item)
        quests.update(
            {row["id"]: (row["name"], row["place"]) for row in supplement["quests"] if item in row["items"]}
        )
        for quest in sorted(quests, key=lambda row: (quests[row][1] is None, row))[: KEPT["quest"]]:
            names["quests"][quest] = quests[quest][0]
            codes.append(f"q{quest}{at(quests[quest][1])}")
        for place in ("Hyjal Summit", "The Barrow Deeps"):
            if item in supplement["raidTrash"][place]:
                codes.append(f"n{at(place)}")
        source = sources.recipes.get(item, {})
        codes.extend(f"n{at(sources.place(row[3]))}" for row in listed(source.get("d")) if row[2] == "Trash")
        creatures = sources.creatures_of(item)
        if len(creatures) > FEW_CREATURES:
            levels = sorted(level for row in creatures if (level := sources.levels_of(row[1])))
            if levels:
                # Without the odd creature far from the others.
                edge = len(levels) // 10
                low = levels[edge][0]
                high = sorted(level[1] for level in levels)[len(levels) - 1 - edge]
                codes.append(f"w{low}-{max(low, high)}")
            seen = [row for row in creatures if row[0] < 0 and row[3]][:1]
        else:
            seen = creatures[: KEPT["creature"]]
        for _, npc, name, place in seen:
            names["creatures"][npc] = name
            codes.append(f"d{npc}{at(place)}")
        for thing in listed(sources.item_sources.get(item, {}).get(3))[:2]:
            row = sources.objects.get(thing)
            if row and not row[1].startswith("Recipe: "):
                place = sources.maps.get(row[2]) or supplement["objects"].get(row[1])
                codes.append(f"o{index(things, row[1])}{at(place)}")
        if not any(code[0] == "o" for code in codes):
            for row in listed(source.get("o"))[:2]:
                # The recipe itself lies there: its name says nothing.
                codes.append(f"o0{at(sources.place(row[3]))}")
        boxes = [sources.containers.get(box) for box in listed(sources.item_sources.get(item, {}).get(5))]
        boxes = list(dict.fromkeys(name for name in [*boxes, source.get("ci")] if name))
        codes.extend(f"c{index(things, name)}" for name in boxes[:2])
        codes.extend(f"f{at(sources.maps.get(area))}" for area in listed(sources.fish.get(item))[:2])
        maker = source.get("mk")
        if maker:
            codes.append(f"m{index(things, maker[1])}")
        if source.get("wd") and not codes:
            codes.append("w0-0")
        if not codes and (source.get("t") or "t" in (how.get(2) or "")):
            teacher = next(iter(listed(source.get("t") if isinstance(source.get("t"), dict) else {})), None)
            if teacher:
                names["creatures"][teacher[1]] = teacher[2]
            codes.append(f"t{teacher[1]}{at(sources.place(teacher.get(3)))}" if teacher else "t")
        if not usable and vendors and not codes:
            npc = order[0]
            names["creatures"][npc] = vendors[npc][0]
            codes.append(f"a{npc}{at(vendors[npc][1])}")
        for quest in sorted(others)[:1] if not codes else ():
            names["quests"][quest] = others[quest][0]
            codes.append(f"e{quest}{at(others[quest][1])}")
        if item in supplement["unfound"]["items"]:
            codes.append("x")
        for code in dict.fromkeys(code[0] for code in codes):
            counts[code] += 1
        if codes:
            lines.append(f"{item};{','.join(codes)}")
        else:
            counts["none"] += 1
    return lines, names, places, things, counts


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for name in ("craftseeker", "oneforall", "questiedb"):
        parser.add_argument(f"--{name}", type=Path, required=True)
    options = parser.parse_args()
    catalogue = table((ROOT / "ViperiumDB" / "RecipeItems.lua").read_text(encoding="utf-8"), "addon.RecipeItems = ")
    items = {item for row in catalogue.values() for item in row.values()}
    supplement = json.loads(SUPPLEMENT.read_text(encoding="utf-8"))
    sources = Sources(options.craftseeker, options.oneforall, options.questiedb)
    lines, names, places, things, counts = pack(sources, supplement, items)

    def text(value):
        return json.dumps(value, ensure_ascii=False)

    output = [
        "local _, addon = ...",
        "",
        "-- Generated by scripts/generate_recipe_sources.py. See REFERENCES.md.",
        "-- One recipe item per line: ID; sources, the most useful first. A letter for",
        "-- the kind (RecipeSources.lua), its ID, :reaction it asks, @place.",
        "-- stylua: ignore",
        "addon.RecipeSourceData = {",
        "    items = [[",
        *lines,
        "]],",
    ]
    for title, store in (("creatures", names["creatures"]), ("quests", names["quests"])):
        output.append(f"    {title} = {{")
        output.extend(f"        [{key}] = {text(value)}," for key, value in sorted(store.items()))
        output.append("    },")
    for title, store in (("places", places), ("things", things)):
        output.append(f"    {title} = {{")
        output.extend(f"        {text(name)}," for name in store)
        output.append("    },")
    output.append("}")
    OUTPUT.write_text("\n".join(output) + "\n", encoding="utf-8")
    print(f"{len(lines)} of {len(items)} recipes", dict(counts))


if __name__ == "__main__":
    main()
