#!/usr/bin/env python3
"""Add to the world equipment the pieces a low level Horde character gets alone.

`generate_world_gear.py` takes the items from the database of a simulator, which
has almost none below level 20: no reward of the first quests, no goods of the
first merchants. Run this one after it, with the packages of ForeverDB (GPL-3)
and LibItemDB (GPL-3) unpacked, see REFERENCES.md, "Equipment of the low levels":

    python3 -I scripts/extend_world_gear.py FOREVERDB_DIR LIBITEMDB_DIR

It only adds: an item already in WorldGearData.lua or in the loot of a dungeon
stays as it is. Only facts are read, as text. Nothing is executed.
"""

import collections
import importlib.util
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("world_gear", ROOT / "scripts" / "generate_world_gear.py")
gear = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gear)

# Up to where the other database is almost empty, for white pieces and for green ones.
WHITE, GREEN = 14, 19
SLOTS = {
    "HEAD": "Head", "NECK": "Neck", "SHOULDER": "Shoulder", "CLOAK": "Back", "CHEST": "Chest", "ROBE": "Chest",
    "WRIST": "Wrist", "HAND": "Hands", "WAIST": "Waist", "LEGS": "Legs", "FEET": "Feet", "FINGER": "Finger",
    "TRINKET": "Trinket", "WEAPON": "Weapon", "WEAPONMAINHAND": "Weapon", "2HWEAPON": "Weapon",
    "WEAPONOFFHAND": "OffHand", "SHIELD": "OffHand", "HOLDABLE": "OffHand", "RANGED": "Ranged",
    "RANGEDRIGHT": "Ranged", "THROWN": "Ranged", "RELIC": "Ranged",
}
STATS = {
    "ITEM_MOD_STRENGTH_SHORT": "a", "ITEM_MOD_AGILITY_SHORT": "b", "ITEM_MOD_STAMINA_SHORT": "c",
    "ITEM_MOD_INTELLECT_SHORT": "d", "ITEM_MOD_SPELL_HEALING_DONE": "e", "ITEM_MOD_SPELL_DAMAGE_DONE": "f",
    "ITEM_MOD_SPIRIT_SHORT": "g", "ITEM_MOD_ATTACK_POWER_SHORT": "h", "ITEM_MOD_RANGED_ATTACK_POWER_SHORT": "u",
    "ITEM_MOD_HIT_RATING_SHORT": "i", "ITEM_MOD_CRIT_RATING_SHORT": "j", "ITEM_MOD_HASTE_RATING_SHORT": "k",
    "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT": "m", "ITEM_MOD_BLOCK_RATING_SHORT": "n", "ITEM_MOD_BLOCK_VALUE_SHORT": "o",
    "ITEM_MOD_DODGE_RATING_SHORT": "p", "ITEM_MOD_PARRY_RATING_SHORT": "q", "RESISTANCE0_NAME": "r",
    "ITEM_MOD_MANA_REGENERATION_SHORT": "s", "ITEM_MOD_DAMAGE_PER_SECOND_SHORT": "t",
    "ITEM_MOD_PHYSICAL_DAMAGE_DONE_SHORT": "D", "ITEM_MOD_ARCANE_DAMAGE_DONE_SHORT": "A",
    "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT": "F", "ITEM_MOD_FROST_DAMAGE_DONE_SHORT": "R",
    "ITEM_MOD_HOLY_DAMAGE_DONE_SHORT": "H", "ITEM_MOD_NATURE_DAMAGE_DONE_SHORT": "N",
    "ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT": "S",
}
# Orc, Undead, Tauren and Troll: a quest for some of them only is left out.
HORDE = 2 | 16 | 32 | 128
# A creature that drops a piece less often than this is not worth hunting.
WORTH = 300
# The home of the Horde below level 20: a merchant there comes first. The others
# named here are near enough from the level beside them. Zephras Isle counts for
# who is there: WorldGear.lua checks it.
NEAR = {
    1411: 1, 1412: 1, 1420: 1, 1454: 1, 1456: 1, 1458: 1, 2521: 1, 1413: 8, 1421: 8, 1424: 14, 1440: 14, 1442: 14,
    1441: 16,
}
# No place to send them for a random drop or a quest, beside the first zones of
# the Alliance: Redridge Mountains, Duskwood and Wetlands.
gear.ALLIANCE_LANDS |= {1431, 1433, 1437}
HOMES = {1411, 1412, 1413, 1420, 1421, 1454, 1456, 1458}
# The first lands, each with its city. All of them sell the same goods: a merchant
# of each is kept, and WorldGear.lua names the nearest one.
LANDS = {1411: "D", 1454: "D", 1412: "M", 1456: "M", 1420: "T", 1458: "T", 2521: "Z"}
# The part of the journal where the quests of a class are: some lack its mask.
JOURNAL = {-61: 256, -81: 1, -82: 64, -141: 2, -161: 128, -162: 8, -261: 4, -262: 16, -263: 1024}
# Crafted pieces only their maker can wear: they ask for Engineering. The last two
# are like the third, whose page names it.
BOUND = {4368, 4373, 285275, 285279, 250602}
# Fishing poles are no weapon.
POLES = 20
PROFESSIONS = set(gear.PROFESSIONS.values())


def table(folder, name):
    text = (folder / "Data" / "Forever" / "_core" / f"{name}.lua").read_text(encoding="utf-8")
    return {int(key): value for key, value in re.findall(r"^\[(\d+)\]=(.*?),?$", text, re.M)}


def read_items(folder):
    """{ item: quality, slot, item level, stats } as the client gives them."""
    rows = {}
    for name in ("Armor", "Weapon"):
        for item, raw in table(folder, name).items():
            fields = raw.strip('"').split("\\031")
            slot = SLOTS.get(fields[2].removeprefix("INVTYPE_"))
            if slot:
                rows[item] = (int(fields[0]), slot, int(fields[3]), fields[4] if len(fields) > 4 else "")
    return rows


def stats_of(text):
    found = collections.Counter()
    for name, value in re.findall(r"(\w+)=([\d.]+)", text):
        letter = STATS.get(name) or STATS.get(name + "_SHORT") or STATS.get(name.removesuffix("_SHORT"))
        if letter and float(value) > 0:
            found[letter] += float(value)
    return found


class HowTo(gear.HowTo):
    """The merchants a young character can reach: one of each first land, then the others."""

    shops = 4

    def reach(self, npc):
        maps = self.places(f"c{npc}")
        return max(maps, key=lambda area: (len(maps[area]), -area), default=None)

    def merchants(self, item):
        near = [npc for npc in super().merchants(item) if self.reach(npc) in NEAR and not self.has("nevent", npc)]
        near.sort(key=lambda npc: self.reach(npc) not in HOMES)
        firsts = {}
        for npc in near:
            firsts.setdefault(LANDS.get(self.reach(npc), npc), npc)
        return [*firsts.values(), *(npc for npc in near if npc not in firsts.values())]


class Extra:
    def __init__(self, forever, library):
        self.how = HowTo(forever, {})
        self.items = read_items(library)
        self.needs = {item: int(value) for item, value in table(library, "ReqLevels").items()}
        self.hidden = set(table(library, "Hidden"))
        self.masks = {item: int(value) for item, value in table(library, "Classes").items()}
        self.area = {}
        for key in self.how.tables["umaa"]:
            row = self.how.values("umaa", key)
            if row[2] > 0:
                self.area.setdefault(row[0], row[2])
        self.foreign = {self.area[area] for area in gear.ALLIANCE_LANDS if area in self.area}
        self.names, self.quests = {}, {}

    def quest(self, number):
        """The row, the zone and the classes of a quest the Horde can take without a profession."""
        how = self.how
        row, more = how.get("quest", number), how.get("qx", number) or {}
        side = how.tables["qflag"].get(number, "")
        if not row or not row.get(2) or "A" in side or how.has("qnoclient", number) or how.has("qgone", number):
            return None
        if more.get(14) or more.get(1) and more[1] & HORDE != HORDE:
            return None
        givers = re.findall(r"c(\d+)", how.tables["qg"].get(number, ""))
        if not givers or all(how.has("nevent", int(npc)) for npc in givers):
            return None
        zone = more.get(11) or 0
        if zone in self.foreign:
            return None
        return row, zone if zone > 0 else 0, more.get(2) or JOURNAL.get(zone) or 0

    def place(self, npc):
        best = self.how.reach(npc)
        return self.area.get(best), best

    def sources(self, item, quality, level, needs, stats):
        how, codes, opens, classes = self.how, [], 0, 0
        found = {quest: self.quest(quest) for quest in how.values("rew", item)}
        found = {quest: facts for quest, facts in found.items() if facts}
        # The quest of a class is not for the others: one for everybody comes alone,
        # else the one for most of them first.
        found = {quest: facts for quest, facts in found.items() if not facts[2]} or found
        order = sorted(found, key=lambda quest: (-found[quest][2].bit_count(), found[quest][0][2], f"q{quest}"))
        for quest in order[:2]:
            row, zone, mask = found[quest]
            self.quests[quest] = row[1]
            codes.append(f"q{quest}@{zone}" if zone else f"q{quest}")
            opens = min(opens or 99, row.get(3) or 1)
            classes |= mask
        merchants = [npc for npc in how.merchants(item) if how.price(npc, item) and NEAR[how.reach(npc)] <= needs]
        if merchants and item not in self.guarded:
            npc = merchants[0]
            self.names[npc] = how.get("npc", npc)[1]
            zone = self.place(npc)[0]
            codes.append(f"v{npc}@{zone}" if zone else f"v{npc}")
        for spell in how.values("rmade", item)[:1]:
            recipe = how.get("recipe", spell)
            learned = recipe and (recipe.get("t") or spell in how.trained) or recipe and any(
                str(pattern) in how.patterns for pattern in how.lua.listed(recipe.get("i"))
            )
            if learned and recipe.get("s") in PROFESSIONS:
                codes.append(("b" if item in BOUND else "c") + str(recipe["s"]))
        if quality > 1:
            hunted = []
            for npc, chance in how.pairs("drop", item).items():
                row, (zone, where) = how.get("npc", npc), self.place(npc)
                if chance >= WORTH and row and zone and not how.has("nfac", npc) and not how.has("nevent", npc):
                    if where in NEAR and (row.get(3) or 99) <= level + 3:
                        hunted.append((-chance, npc, zone))
            for _, npc, zone in sorted(hunted)[:2]:
                self.names[npc] = how.get("npc", npc)[1]
                codes.append(f"d{npc}@{zone}")
            # The armor with a random suffix has nothing to compare before it drops.
            if how.has("world", item) and not hunted and set(stats) != {"r"}:
                codes.append("w")
        return codes[:3], opens, classes

    def run(self, known):
        """{ slot: lines } of the pieces to add."""
        how, added = self.how, collections.defaultdict(list)
        self.guarded = set(how.tables["repitem"]) | set(gear.reputation_rewards())
        for item, (quality, slot, level, text) in sorted(self.items.items()):
            most = WHITE if quality == 1 else GREEN
            named = how.get("item", item) or {}
            # Each of the two lacks some levels.
            needs = max(self.needs.get(item, 0), named.get(3) or 0)
            if needs <= 1:
                needs = max(1, level - 5)
            if item in known or item in self.hidden or item in gear.UNLEARNABLE or not named.get(1):
                continue
            if named.get(5) == 2 and named.get(6) == POLES:
                continue
            if not 1 <= quality <= 3 or needs > most or re.search(r"Test|Deprecated|Monster -|^OLD|Insignia", named[1]):
                continue
            stats = stats_of(text)
            if not stats:
                continue
            codes, opens, quest_classes = self.sources(item, quality, level, needs, stats)
            if not codes:
                continue
            if all(code[0] == "q" for code in codes):
                needs = max(needs, opens)
            if needs > most:
                continue
            mask = self.masks.get(item) or quest_classes or 0
            classes = "".join(f"{value:x}" for value in range(1, 12) if mask >> (value - 1) & 1)
            classes = "" if set("12345789b") <= set(classes) else classes
            if stats.get("u") == stats.get("h"):
                stats.pop("u", None)
            if slot == "OffHand" and "t" in stats and "r" in stats:
                stats.pop("t")
            packed = "".join(f"{key}{gear.number(value)}" for key, value in sorted(stats.items()))
            # The tables do not say it: a reward is bound, like the goods of
            # Zephras Isle; those of the other merchants are not, and a green piece
            # binds to who wears it (samples read on Wowhead).
            bound = item in BOUND or all(code[0] == "q" or code.endswith("@16593") for code in codes)
            bind = 1 if bound else 2 if quality > 1 else 0
            how.add(
                {
                    "id": item, "name": named[1], "quality": quality, "bindType": bind, "boxes": [],
                    "scalingOptions": {"0": {"ilvl": level}},
                },
                codes,
                slot,
            )
            added[slot].append(f"{item};{needs};{level};{classes};{packed};;{','.join(codes)}")
        return added


def merge(text, title, rows, indent):
    """Adds the rows a block of lines lacks, in the order of the block."""
    head, rest = text.split(f"{indent}{title} = [[\n", 1)
    body, tail = rest.split("]],", 1)
    lines = body.splitlines()
    have = {line.split(";")[0] for line in lines}
    lines += [row for row in rows if row.split(";")[0] not in have]

    def order(line):
        letter, digits = re.match(r"(\D*)(\d+)", line).groups()
        return (letter, int(digits)) if title == "creatures" or not letter else (line.split(";")[0], 0)

    lines.sort(key=order)
    return head + f"{indent}{title} = [[\n" + "\n".join(lines) + "\n]]," + tail


def in_order(squares):
    return "".join(sorted(squares, key=lambda square: [gear.ALPHABET.index(sign) for sign in square]))


def widen(text, rows):
    """Adds to the ground of the random drops the levels and the squares it lacks."""
    head, rest = text.split("    ground = [[\n", 1)
    body, tail = rest.split("]],", 1)
    found = collections.defaultdict(dict)
    for line in [*rows, *body.splitlines()]:
        area, packed = line.split(";")
        for part in packed.split(","):
            level, squares = part.split(":")
            found[int(area)].setdefault(int(level), set()).update(re.findall("..", squares))
    lines = [
        f"{area};" + ",".join(f"{level}:{in_order(levels[level])}" for level in sorted(levels))
        for area, levels in sorted(found.items())
    ]
    return head + "    ground = [[\n" + "\n".join(lines) + "\n]]," + tail


def main():
    extra = Extra(Path(sys.argv[1]), Path(sys.argv[2]))
    world, sources = gear.OUTPUT.read_text(encoding="utf-8"), gear.SOURCES.read_text(encoding="utf-8")
    known = gear.loot() | {int(value) for value in re.findall(r"^(\d+);\d+;\d+;", world, re.M)}
    added = extra.run(known)
    for slot, rows in added.items():
        world = merge(world, slot, rows, "        ")
    for title, names in (("creatures", extra.names), ("quests", extra.quests)):
        head, rest = world.split(f"    {title} = {{\n", 1)
        body, tail = rest.split("    },", 1)
        rows = {int(key): line for line in body.splitlines() for key in re.findall(r"\[(\d+)\]", line)[:1]}
        for key, value in names.items():
            rows.setdefault(key, f"        [{key}] = {json.dumps(value, ensure_ascii=False)},")
        world = head + f"    {title} = {{\n" + "\n".join(rows[key] for key in sorted(rows)) + "\n    }," + tail
    how = extra.how
    sources = merge(sources, "items", how.lines, "    ")
    for title, store in (
        ("creatures", how.creatures), ("things", how.things), ("quests", how.quests), ("spots", how.spots),
    ):
        sources = merge(sources, title, [f"{key};{value}" for key, value in store.items()], "    ")
    gear.OUTPUT.write_text(world, encoding="utf-8")
    gear.SOURCES.write_text(widen(sources, how.ground()), encoding="utf-8")
    print({slot: len(rows) for slot, rows in added.items()}, sum(map(len, added.values())))


if __name__ == "__main__":
    main()
