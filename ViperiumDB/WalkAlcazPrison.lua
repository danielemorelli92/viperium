local _, addon = ...
-- The way through Alcaz Prison for the window that follows the group. Format
-- in WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The client names only the floor below, "Maximum Security", and perhaps not all
-- of it. Elsewhere the room is "Alcaz Prison" (seen in the game on 2026-12-28):
-- the steps follow the kills, and the window never knows that the group has
-- arrived.
local maximum = "Maximum Security"
local parts = addon.DungeonGuideContent.entries.alcazPrison.parts

-- A map without the marks that belong to one part of the guide.
local function map(drawing, count, room)
    local shapes = {}
    for index = 1, count or #drawing.shapes do
        shapes[index] = drawing.shapes[index]
    end
    return {
        ground = drawing.ground,
        height = drawing.height,
        shapes = shapes,
        tokens = drawing.tokens,
        rooms = {},
        room = room,
    }
end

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
            path = {
                { 0.637, 0.79, 0.637, 0.28 },
                [maximum] = { 0.571, 0.45, 0.571, 0.62, 0.776, 0.62, 0.776, 0.76 },
            },
        },
        {
            id = "wrex",
            title = "Overseer Wrex",
            level = "upper",
            floors = below,
            bosses = { { 255391, 3403, name = "Overseer Wrex" } },
            quests = { { 96334, "8 Blood Red Bandana dalle guardie umane" } },
            way = { "A sinistra entrando. Prima le 3 celle", [maximum] = "Risali le scale" },
            path = {
                { 0.637, 0.573, 0.32, 0.573 },
                [maximum] = { 0.571, 0.45, 0.571, 0.62, 0.776, 0.62, 0.776, 0.76 },
            },
            signs = {
                {
                    { "ring", 0.226, 0.79, 62, 62, "danger" },
                    { "ring", 0.226, 0.355, 62, 62, "danger" },
                    { "ring", 0.075, 0.573, 62, 62, "danger" },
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
                "A destra entrando, poi giù a sinistra",
                [maximum] = "Apri con le chiavi di Wrex",
            },
            path = {
                { 0.637, 0.573, 0.79, 0.573, 0.79, 0.37 },
                [maximum] = { 0.776, 0.76, 0.776, 0.62, 0.571, 0.62, 0.571, 0.45 },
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
                "A destra entrando, poi giù a sinistra",
                [maximum] = "Parla con Folkar, poi sala in fondo",
            },
            path = {
                { 0.637, 0.573, 0.79, 0.573, 0.79, 0.37 },
                [maximum] = { 0.5, 0.31, 0.27, 0.31 },
            },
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
                { 0.79, 0.37, 0.79, 0.7 },
                [maximum] = { 0.186, 0.56, 0.186, 0.31, 0.571, 0.31, 0.571, 0.62, 0.776, 0.62, 0.776, 0.76 },
            },
            signs = {
                [maximum] = {
                    { "ring", 0.186, 0.68, 62, 62, "gold" },
                    { "ring", 0.7, 0.2, 62, 62, "gold" },
                },
            },
        },
    },
    floors = { { "upper", "Piano di sopra" }, { "lower", "Piano di sotto" } },
    levels = {
        upper = map(parts[1].draw, #parts[1].draw.shapes - 4),
        lower = map(parts[2].draw, nil, maximum),
    },
}
