local _, addon = ...
-- The way through Onyxia's Lair for the window that follows the group. Format in
-- WalkSunkenTemple.lua; the map is that of the guide.
--
-- The client's building data names no room here: the four Warders are ticked by
-- hand, and the pull of Onyxia or her death closes them.
-- The ways are in pixels of the floor, as the map (DungeonPlans.place).
local lair = addon.OnyxiasLairMap
addon.OnyxiasLairMap = nil

addon.DungeonWalkData.onyxiasLair = {
    known = {},
    ending = "Prendete la testa: chi la vince la porta a Orgrimmar.",
    steps = {
        {
            id = "warders",
            title = "I quattro Onyxian Warder",
            level = "lair",
            walk = true,
            bosses = { { "warders" } },
            way = { "I 4 Warder in galleria, uno alla volta" },
            path = { { 330, 138, 365, 142, 390, 198, 434, 244, 434, 378, 500, 455, 575, 540, 640, 543 } },
            tip = "Il tank li gira di spalle. La mischia entra dopo la prima Fire Nova.",
        },
        {
            id = "onyxia",
            title = "Onyxia",
            level = "lair",
            bosses = { { 10184, 1084, name = "Onyxia" } },
            proves = { "warders" },
            way = { "Tank al muro a nord, altri ai fianchi" },
            path = { { 640, 543, 655, 543, 674, 520, 674, 290 } },
            signs = {
                {
                    { "ring", 608, 215, 62, 62, "safe" },
                    { "ring", 740, 215, 62, 62, "safe" },
                },
            },
            quests = {
                { 7490, "la testa si porta a Orgrimmar", true },
                { 7509, "pianta la lama a terra dove soffia, poi nel suo corpo" },
            },
            tip = "Entrate tutti insieme e larghi dalla coda: lancia nelle uova. Prima decidete i Fear Ward.",
        },
    },
    levels = { lair = addon.DungeonPlans.map(lair) },
}

addon.DungeonPlans.place(addon.DungeonWalkData.onyxiasLair)
