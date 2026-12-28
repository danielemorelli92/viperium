local _, addon = ...
-- The way through Excavation Site: Wetlands for the window that follows the
-- group. Format in WalkSunkenTemple.lua.
--
-- One long way from east to west, then south and back east. The four names are
-- those of the client's data, none seen in the game yet. North is up.
local marsh, thicket = "Lost Marsh", "Stalker's Thicket"
local dig, site = "Lost Dig Site", "Site of the Guardian"

addon.DungeonWalkData.excavationWetlands = {
    known = { marsh, thicket, dig, site },
    ending = "Raccogliete il Titan Relic: avvia una missione.",
    steps = {
        {
            id = "saltspine",
            title = "Saltspine",
            level = "wetlands",
            bosses = { { 260322, 3480, name = "Saltspine" } },
            rooms = { marsh },
            way = { "Segui il sentiero giù fino al lago" },
            path = {
                {
                    0.882,
                    0.123,
                    0.814,
                    0.131,
                    0.775,
                    0.077,
                    0.706,
                    0.154,
                    0.711,
                    0.246,
                    0.647,
                    0.254,
                    0.598,
                    0.323,
                },
            },
            tip = "Gira attorno al lago: tiratelo all'asciutto, dove è già libero.",
        },
        {
            id = "shadetooth",
            title = "Shadetooth",
            level = "wetlands",
            bosses = { { 260325, 3481, name = "Shadetooth" } },
            quests = { { 95697, "4 Thicket Raptor Meat, dai raptor qui attorno" } },
            rooms = { thicket },
            way = { "A ovest del lago, nell'erba alta" },
            path = { { 0.52, 0.462, 0.495, 0.508, 0.441, 0.5, 0.373, 0.508 } },
            tip = "Prima i raptor nascosti nell'erba. Non portatelo in acqua: si azzera.",
        },
        {
            id = "horror",
            title = "Highland Horror",
            level = "wetlands",
            optional = true,
            aside = "Highland Horror: non lascia bottino",
            during = { "guardian" },
            bosses = { { 260808, 3644, name = "Highland Horror" } },
            way = { "A nord dello scavo" },
            path = {
                { 0.294, 0.469, 0.255, 0.523, 0.196, 0.508, 0.113, 0.477, 0.103, 0.4 },
                [dig] = { 0.118, 0.492, 0.108, 0.4 },
            },
        },
        {
            id = "guardian",
            title = "Relic Guardian",
            level = "wetlands",
            bosses = { { 260326, 3482, name = "Relic Guardian" } },
            leaves = { "saltspine", "shadetooth" },
            quests = {
                { 95682, "2 Saboteur, 4 Warder e il Dispatch, nello scavo" },
            },
            rooms = { site },
            way = {
                "A ovest fino allo scavo degli orchi",
                [dig] = "Giù a sud, poi segui la strada a est",
            },
            path = {
                {
                    0.294,
                    0.469,
                    0.255,
                    0.523,
                    0.196,
                    0.508,
                    0.113,
                    0.492,
                    0.103,
                    0.662,
                    0.157,
                    0.815,
                    0.216,
                    0.885,
                    0.265,
                    0.862,
                    0.314,
                    0.862,
                },
                [dig] = { 0.11, 0.538, 0.103, 0.662, 0.157, 0.815, 0.216, 0.885, 0.265, 0.862, 0.314, 0.862 },
            },
            tip = "Dorme: si sveglia usando l'Archival Panel, alla sua destra.",
        },
    },
    levels = {
        wetlands = {
            ground = "cave",
            height = 270,
            shapes = {
                { "wall", 0.804, 0.138, 170, 32, "path" },
                { "wall", 0.676, 0.231, 90, 32, "path" },
                { "wall", 0.196, 0.508, 130, 30, "path" },
                { "wall", 0.103, 0.446, 34, 130, "path" },
                { "wall", 0.108, 0.615, 34, 80, "path" },
                { "wall", 0.196, 0.846, 130, 34, "path" },
                { "area", 0.554, 0.385, 150, 110, "water" },
                { "area", 0.328, 0.492, 140, 72, "acid" },
                { "area", 0.108, 0.492, 84, 64, "stone" },
                { "area", 0.333, 0.815, 130, 80, "stone" },
            },
            tokens = {
                { "door", 0.902, 0.154, text = "Entrata" },
                { 260322, 0.556, 0.369 },
                { 260325, 0.328, 0.492 },
                { 260808, 0.099, 0.231 },
                { 260326, 0.35, 0.8 },
            },
            rooms = {
                [marsh] = { 0.554, 0.385, 168, 124 },
                [thicket] = { 0.328, 0.492, 156, 86 },
                [dig] = { 0.108, 0.508, 98, 80 },
                [site] = { 0.333, 0.815, 146, 94 },
            },
        },
    },
}
