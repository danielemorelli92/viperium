local _, addon = ...
-- The ways through Ragefire Chasm and the Stockade for the window that follows
-- the group. Format in WalkSunkenTemple.lua. The maps are ours, drawn from the
-- relative places in the client's data, north up; the guides show them too.
--
-- The client names no room in either, except the "Cleft of Shadow" above the
-- first hall of Ragefire: the steps follow the kills and a path starts at the boss
-- before. Not tried in the game yet.
local guides = addon.DungeonGuideContent.entries

-- The guide of a small dungeon shows its way as one part with the map.
local function part(key, map)
    local text = { "Il percorso", draw = map }
    for _, line in ipairs(guides[key].route) do
        text[#text + 1] = line
    end
    guides[key].parts, guides[key].route = { text }, nil
end

local chasm = {
    ground = "lava",
    height = 370,
    rooms = {},
    shapes = {
        { "wall", 0.772, 0.118, 78, 26, "path" },
        { "wall", 0.821, 0.386, 26, 224, "path" },
        { "wall", 0.763, 0.653, 87, 26, "path" },
        { "wall", 0.705, 0.491, 26, 146, "path" },
        { "wall", 0.605, 0.328, 133, 26, "path" },
        { "wall", 0.504, 0.454, 26, 119, "path" },
        { "wall", 0.432, 0.58, 102, 26, "path" },
        { "wall", 0.239, 0.58, 155, 26, "path" },
        { "wall", 0.117, 0.726, 26, 134, "path" },
        { "wall", 0.251, 0.872, 168, 26, "path" },
        { "area", 0.4, 0.58, 110, 110, "stone" },
        { "area", 0.865, 0.653, 90, 90, "stone" },
        { "area", 0.225, 0.75, 80, 80, "stone" },
    },
    tokens = {
        { 11517, 0.865, 0.653, text = "Oggleflint" },
        { 11520, 0.4, 0.56, text = "Taragaman" },
        { 11519, 0.42, 0.86, text = "Bazzalan" },
        { 11518, 0.225, 0.73, text = "Jergosh" },
        { "watch", 0.71, 0.49, text = "Maur" },
        { "door", 0.7, 0.118, text = "Entrata" },
    },
}
part("ragefireChasm", chasm)

addon.DungeonWalkData.ragefireChasm = {
    known = {},
    steps = {
        {
            id = "oggleflint",
            title = "Oggleflint",
            level = "chasm",
            bosses = { { 11517, 2732, name = "Oggleflint" } },
            quests = {
                { 5722, "clicca il corpo di Maur Grimtotem, fra i trogg" },
                { 5723, "8 Ragefire Trogg e 8 Shaman: sono tutti qui" },
            },
            way = { "Avanti fra i trogg, fino alla sua grotta" },
            path = { { 0.7, 0.118, 0.821, 0.118, 0.821, 0.62 } },
        },
        {
            id = "taragaman",
            title = "Taragaman the Hungerer",
            level = "chasm",
            leaves = { "oggleflint" },
            bosses = { { 11520, 2733, name = "Taragaman the Hungerer" } },
            quests = {
                { 5761, "prendi il cuore di Taragaman" },
                { 5725, "i due libri, dai Searing Blade Cultist e Warlock" },
            },
            way = { "Su per la rampa, poi la piattaforma" },
            path = {
                { 0.821, 0.653, 0.705, 0.653, 0.705, 0.328, 0.504, 0.328, 0.504, 0.58, 0.43, 0.58 },
            },
            tip = "Combattete al centro: il suo colpo vi lancia in aria e il bordo dà sulla lava.",
        },
        {
            id = "bazzalan",
            title = "Bazzalan",
            level = "chasm",
            bosses = { { 11519, 2735, name = "Bazzalan" } },
            quests = {
                { 5728, "sconfiggi Bazzalan e Jergosh" },
                { 5725, "i due libri, dai Searing Blade Cultist e Warlock" },
            },
            way = { "Avanti, poi la rampa verso l'alto" },
            path = { { 0.35, 0.58, 0.117, 0.58, 0.117, 0.872, 0.36, 0.872 } },
        },
        {
            id = "jergosh",
            title = "Jergosh the Invoker",
            level = "chasm",
            bosses = { { 11518, 2734, name = "Jergosh the Invoker" } },
            quests = {
                { 5728, "sconfiggi Bazzalan e Jergosh" },
                { 5725, "i due libri, dai Searing Blade Cultist e Warlock" },
            },
            way = { "Salta giù nella sala sotto Bazzalan" },
            path = { { 0.4, 0.872, 0.225, 0.872, 0.225, 0.79 } },
            signs = { { { "fall", 0.3, 0.85, 40, 40, "safe" } } },
        },
    },
    levels = { chasm = chasm },
}

local cells = {
    ground = "stone",
    height = 330,
    rooms = {},
    shapes = {
        { "wall", 0.516, 0.623, 34, 200, "path" },
        { "wall", 0.516, 0.286, 34, 90, "path" },
        { "wall", 0.363, 0.37, 188, 26, "path" },
        { "wall", 0.211, 0.314, 26, 62, "path" },
        { "wall", 0.625, 0.37, 142, 26, "path" },
        { "wall", 0.735, 0.429, 26, 64, "path" },
        { "wall", 0.82, 0.488, 116, 26, "path" },
        { "wall", 0.904, 0.518, 26, 60, "path" },
        { "wall", 0.735, 0.328, 26, 60, "path" },
        { "wall", 0.284, 0.422, 26, 70, "path" },
        { "wall", 0.477, 0.462, 67, 26, "path" },
        { "wall", 0.557, 0.599, 69, 26, "path" },
        { "corridor", 0.516, 0.17, 80, 80, "stone" },
        { "corridor", 0.211, 0.19, 80, 80, "stone" },
        { "corridor", 0.735, 0.19, 80, 80, "stone" },
        { "corridor", 0.284, 0.57, 80, 80, "stone" },
        { "corridor", 0.904, 0.68, 80, 80, "stone" },
        { "corridor", 0.4, 0.462, 46, 46, "stone" },
        { "corridor", 0.637, 0.599, 46, 46, "stone" },
    },
    tokens = {
        { 1696, 0.516, 0.17, text = "Targorr" },
        { 1663, 0.211, 0.19, text = "Dextren" },
        { 1720, 0.284, 0.57, text = "Bruegal" },
        { 1666, 0.735, 0.19, text = "Kam" },
        { 1717, 0.82, 0.46, text = "Hamhock" },
        { 1716, 0.904, 0.7, text = "Bazil" },
        { "door", 0.516, 0.89, text = "Entrata" },
    },
}
part("stockade", cells)

addon.DungeonWalkData.stockade = {
    known = {},
    steps = {
        {
            id = "targorr",
            title = "Targorr the Dread",
            level = "cells",
            bosses = { { 1696, 2756, name = "Targorr the Dread" } },
            way = { "Sempre dritto, o in una cella segnata" },
            path = { { 0.516, 0.877, 0.516, 0.24 } },
            signs = {
                {
                    { "ring", 0.4, 0.462, 56, 56, "gold" },
                    { "ring", 0.637, 0.599, 56, 56, "gold" },
                },
            },
            tip = "Sta in una di tre celle: in fondo al corridoio, o in una delle due segnate.",
        },
        {
            id = "dextren",
            title = "Dextren Ward",
            level = "cells",
            bosses = { { 1663, 2759, name = "Dextren Ward" } },
            way = { "All'incrocio a sinistra, in fondo" },
            path = { { 0.516, 0.24, 0.516, 0.37, 0.211, 0.37, 0.211, 0.27 } },
            tip = "Prima svuotate le celle attorno: il suo urlo vi fa scappare fra i prigionieri.",
        },
        {
            id = "bruegal",
            title = "Bruegal Ironknuckle",
            level = "cells",
            optional = true,
            during = { "dextren", "kam" },
            aside = "Bruegal (raro): ala sinistra",
            bosses = { { 1720, name = "Bruegal Ironknuckle" } },
            way = { "Ala sinistra, una cella a sud" },
            path = { { 0.516, 0.37, 0.284, 0.37, 0.284, 0.48 } },
            tip = "È raro: se non lo vedete, saltatelo.",
        },
        {
            id = "kam",
            title = "Kam Deepfury",
            level = "cells",
            bosses = { { 1666, 2757, name = "Kam Deepfury" } },
            way = { "Ala destra, cella a nord" },
            path = { { 0.211, 0.27, 0.211, 0.37, 0.735, 0.37, 0.735, 0.28 } },
        },
        {
            id = "hamhock",
            title = "Hamhock",
            level = "cells",
            bosses = { { 1717, 2758, name = "Hamhock" } },
            way = { "Avanti nell'ala destra" },
            path = { { 0.735, 0.28, 0.735, 0.488, 0.79, 0.488 } },
        },
        {
            id = "bazil",
            title = "Bazil Thredd",
            level = "cells",
            bosses = { { 1716, 2760, name = "Bazil Thredd" } },
            way = { "In fondo all'ala destra" },
            path = { { 0.82, 0.488, 0.904, 0.488, 0.904, 0.6 } },
        },
    },
    levels = { cells = cells },
}
