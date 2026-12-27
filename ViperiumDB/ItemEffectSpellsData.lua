local _, addon = ...
-- The spells that item effects improve, read by ItemEffectSpells.lua.

-- `every`: seconds between two casts. `amount`: damage or healing of a cast,
-- with 200 spell power or the weapon of a level-60 character in it. `gain`:
-- what one point of spell power adds. `cost`: mana. `ticks`: seconds the damage
-- lasts. `kind`: who the spell serves.
local spells = {
    ["lightning bolt"] = { kind = "spell", every = 3, amount = 500, gain = 0.71, cost = 220 },
    ["chain lightning"] = { kind = "spell", every = 12, amount = 650, gain = 0.71, cost = 495 },
    ["flame shock"] = { kind = "spell", every = 12, amount = 730, gain = 0.61, cost = 410, ticks = 12 },
    ["healing wave"] = { kind = "heal", every = 6, amount = 1790, gain = 0.86, cost = 620 },
    ["lesser healing wave"] = { kind = "heal", every = 4, amount = 910, gain = 0.43, cost = 380 },
    ["stormstrike"] = { kind = "melee", every = 8, amount = 300 },
    ["healing stream"] = { kind = "heal", every = 120, cost = 80 },
    ["mana spring"] = { kind = "heal", every = 120, cost = 100 },
    ["healing touch"] = { kind = "heal", every = 7, amount = 2530, gain = 1, cost = 840 },
    ["rejuvenation"] = { kind = "heal", every = 6, amount = 940, gain = 0.8, cost = 360, ticks = 12 },
    ["swiftmend"] = { kind = "heal", every = 15, amount = 900 },
    ["moonfire"] = { kind = "spell", every = 12, amount = 740, gain = 0.73, cost = 375, ticks = 12 },
    ["wrath"] = { kind = "spell", every = 4, amount = 330, gain = 0.57, cost = 120 },
    ["starfire"] = { kind = "spell", every = 7, amount = 730, gain = 1, cost = 340 },
    ["insect swarm"] = { kind = "spell", every = 12, amount = 375, gain = 0.95, cost = 160, ticks = 12 },
    ["rip"] = { kind = "melee", every = 28, amount = 900, ticks = 12 },
    ["holy light"] = { kind = "heal", every = 6, amount = 1720, gain = 0.71, cost = 660 },
    ["flash of light"] = { kind = "heal", every = 2.5, amount = 390, gain = 0.43, cost = 140 },
    ["holy shock"] = { kind = "heal", every = 10, amount = 600, gain = 0.43, cost = 325 },
    ["judgement"] = { kind = "melee", every = 10, amount = 250 },
    ["swift judgement"] = { kind = "melee", every = 60, amount = 250 },
    ["seal"] = { kind = "melee", every = 30, cost = 210 },
    ["arcane shot"] = { kind = "ranged", every = 6, amount = 300, cost = 190 },
    ["multi-shot"] = { kind = "ranged", every = 6, amount = 500, cost = 240 },
    ["aimed shot"] = { kind = "ranged", every = 6, amount = 900, cost = 310 },
    ["frostbolt"] = { kind = "spell", every = 3, amount = 640, gain = 0.81, cost = 290 },
    ["mind blast"] = { kind = "spell", every = 8, amount = 600, gain = 0.43, cost = 350 },
    ["greater heal"] = { kind = "heal", every = 6, amount = 2130, gain = 0.86, cost = 710 },
    ["flash heal"] = { kind = "heal", every = 4, amount = 910, gain = 0.43, cost = 380 },
    ["power word: shield"] = { kind = "heal", every = 15, amount = 950, cost = 500 },
    ["shapeshifting"] = { kind = "melee", every = 30, cost = 680 },
}

-- Spells that change nothing in a fight against a boss: control, movement and
-- escapes, with every bonus an item gives them.
local idle = {
    "hamstring",
    "sprint",
    "ghost wolf",
    "fade",
    "counterspell",
    "kick",
    "feign death",
    "hammer of justice",
    "repentance",
    "cleanse",
    "grounding totem",
    "entangling roots",
    "blink",
    "vanish",
    "intercept",
    "psychic scream",
    "polymorph",
}

addon.ItemEffectSpellsData = {
    spells = spells,
    idle = idle,
}
