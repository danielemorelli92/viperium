local _, addon = ...
-- The way through Alcaz Prison for the window that follows the group. Format
-- in WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The client names only the floor below, "Maximum Security", and perhaps not all
-- of it. Elsewhere the room is "Alcaz Prison" (seen in the game on 2026-12-28):
-- the steps follow the kills, and the window never knows that the group has
-- arrived.
local maximum = "Maximum Security"
local maps, map = addon.AlcazPrisonMaps, addon.DungeonPlans.map
addon.AlcazPrisonMaps = nil

local below = { [maximum] = "lower" }

addon.DungeonWalkData.alcazPrison = {
    known = { maximum },
    ending = "Hai la chiave di The Questioner? Riportatela a Mason: se non è più nella cella, è all'ingresso.",
    steps = {
        {
            id = "cazass",
            title = "Tidemistress Ca'zass",
            level = "upper",
            floors = below,
            bosses = { { 255997, 3410, name = "Tidemistress Ca'zass" } },
            quests = { { 96332, "la testa di Ca'zass, 15 Soldier e 8 Enchantress" } },
            way = { "Sempre dritto dall'entrata", [maximum] = "Risali le scale" },
            path = { { 556, 355, 232, 355 }, [maximum] = { 228, 392, 298, 390, 298, 246, 316, 246 } },
        },
        {
            id = "wrex",
            title = "Overseer Wrex",
            level = "upper",
            floors = below,
            bosses = { { 255391, 3403, name = "Overseer Wrex" } },
            quests = { { 96334, "8 Blood Red Bandana dalle guardie umane" } },
            way = { "A sud. Prima svuotate le tre celle", [maximum] = "Risali le scale" },
            path = { { 439, 355, 439, 606 }, [maximum] = { 228, 392, 298, 390, 298, 246, 316, 246 } },
            signs = {
                {
                    { "ring", 540, 643, 62, 62, "danger" },
                    { "ring", 340, 643, 62, 62, "danger" },
                    { "ring", 440, 744, 62, 62, "danger" },
                },
            },
        },
        {
            id = "katerina",
            title = "Katerina the Cleaner",
            level = "upper",
            floors = below,
            bosses = { { 257016, 3418, name = "Katerina the Cleaner" } },
            quests = { { 95309, "morta lei, consegna a Folkar, dietro", true } },
            rooms = { maximum },
            stay = maximum,
            way = {
                "A nord, poi giù per le scale",
                [maximum] = "Apri con le chiavi di Wrex",
            },
            path = {
                { 439, 355, 439, 247, 372, 247 },
                [maximum] = { 316, 246, 298, 246, 298, 390, 240, 390 },
            },
        },
        {
            id = "blazeroar",
            title = "Zarla Ober, poi Blazeroar",
            level = "upper",
            floors = below,
            bosses = { { 255702, 3409, name = "Blazeroar" } },
            rooms = { maximum },
            stay = maximum,
            way = {
                "A nord, poi giù per le scale",
                [maximum] = "Parla con Folkar, poi sala in fondo",
            },
            path = { { 439, 355, 439, 247, 372, 247 }, [maximum] = { 190, 400, 190, 620 } },
        },
        {
            id = "questioner",
            title = "The Questioner",
            level = "upper",
            floors = below,
            bosses = { { 256236, 3415, name = "The Questioner" } },
            quests = { { 96335, "prendi la Ornate Shackle Key per Mason" } },
            way = {
                "Dalle scale sempre dritto",
                [maximum] = "Nota a terra, Mason, Folkar, poi sali",
            },
            path = {
                { 362, 247, 522, 247 },
                [maximum] = { 258, 660, 190, 640, 190, 400, 298, 390, 298, 246, 316, 246 },
            },
            signs = {
                [maximum] = { { "ring", 274, 660, 62, 62, "gold" }, { "ring", 154, 396, 62, 62, "gold" } },
            },
        },
    },
    floors = { { "upper", "Piano di sopra" }, { "lower", "Piano di sotto" } },
    levels = {
        upper = map(maps.upper),
        lower = map(maps.lower, maximum),
    },
}
addon.DungeonPlans.place(addon.DungeonWalkData.alcazPrison)
