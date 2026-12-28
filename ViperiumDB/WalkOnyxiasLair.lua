local _, addon = ...
-- The way through Onyxia's Lair for the window that follows the group. Format in
-- WalkSunkenTemple.lua; the map is that of the guide.
--
-- The client's building data names no room here: the four Warders are ticked by
-- hand, and the pull of Onyxia or her death closes them.
local map = addon.OnyxiasLairMap
addon.OnyxiasLairMap = nil

addon.DungeonWalkData.onyxiasLair = {
    known = {},
    ending = "Prendete la testa: chi la vince la porta a Orgrimmar.",
    steps = {
        {
            id = "warders",
            title = "I quattro Onyxian Warder",
            level = "lair",
            bosses = { { "warders" } },
            way = { "Giù per la galleria, uno alla volta" },
            path = { { 0.12, 0.13, 0.24, 0.13, 0.24, 0.56, 0.4, 0.56, 0.4, 0.86, 0.55, 0.86 } },
            tip = "Il tank li gira di spalle. La mischia entra dopo la prima Fire Nova.",
        },
        {
            id = "onyxia",
            title = "Onyxia",
            level = "lair",
            bosses = { { 10184, 1084, name = "Onyxia" } },
            proves = { "warders" },
            way = { "Tank al muro a nord, altri ai fianchi" },
            path = { { 0.55, 0.86, 0.72, 0.86, 0.72, 0.55 } },
            signs = {
                {
                    { "ring", 0.6, 0.24, 62, 62, "safe" },
                    { "ring", 0.84, 0.24, 62, 62, "safe" },
                },
            },
            quests = { { 7490, "la testa si porta a Orgrimmar", true } },
            tip = "Entrate tutti insieme e larghi dalla coda: lancia nelle uova. Prima decidete i Fear Ward.",
        },
    },
    levels = {
        lair = {
            ground = map.ground,
            height = map.height,
            shapes = map.shapes,
            tokens = map.tokens,
            rooms = {},
        },
    },
}
