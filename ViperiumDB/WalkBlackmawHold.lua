local _, addon = ...
-- The ways through Blackmaw Hold for the window that follows the group. Format
-- in WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The client's data names only the rooms outside and the grotto; nothing was
-- seen in the game yet. Inside the hold a place has no name, or that of the
-- dungeon: from the bridge on the steps follow the kills.
local maps = addon.BlackmawHoldMaps
addon.BlackmawHoldMaps = nil

local grove, lake, peak = "Blackmaw Grove", "Blackmaw Stillwater", "Defiled Peak"
local grotto, thicket = "Festering Grotto", "Bonesnout's Thicket"

local function map(drawing, rooms, room)
    return {
        ground = drawing.ground,
        height = drawing.height,
        shapes = drawing.shapes,
        tokens = drawing.tokens,
        rooms = rooms,
        room = room,
    }
end

local outside = {
    [grove] = "outside",
    [lake] = "outside",
    [peak] = "outside",
    [grotto] = "grotto",
    [thicket] = "outside",
}
local cave = { [grotto] = "grotto" }

-- From the thicket up its west side and over the bridge.
local toHold = { 0.74, 0.6, 0.66, 0.83, 0.57, 0.83, 0.57, 0.45, 0.92, 0.45 }
local throughCave = { 0.27, 0.45, 0.32, 0.36, 0.32, 0.13, 0.81, 0.13, 0.81, 0.74, 0.92, 0.74 }

addon.DungeonWalkData.blackmawHold = {
    known = { grove, lake, peak, grotto, thicket },
    ending = "La corrente nella pozza riporta su. Dietro Varrox si entra in The Barrow Deeps.",
    routes = {
        {
            id = "all",
            name = "Tutti i boss",
            about = "Sette scontri, prima fuori e poi nella fortezza. Per missioni e bottino.",
            steps = { "impaan", "withermaw", "bonesnout", "spirit", "bloodmane", "behemoth", "varrox" },
        },
        {
            id = "varrox",
            name = "Dritti a Varrox",
            about = "Ponte, salto dalla sporgenza, Behemoth e Varrox. Serve una caduta lenta per tutti.",
            quest = 92065,
            questText = "Hai la missione",
            steps = { "jump", "behemoth", "varrox" },
        },
    },
    steps = {
        {
            id = "impaan",
            title = "Impaan the Imprisoner",
            level = "outside",
            floors = cave,
            bosses = { { 247206, 3316, name = "Impaan the Imprisoner" } },
            rooms = { peak },
            way = {
                "Dritto a est, poi su per la spirale",
                [grotto] = "Esci a ovest e sali sul Defiled Peak",
                [thicket] = "Torna a ovest e sali sul Defiled Peak",
            },
            path = {
                { 0.08, 0.6, 0.08, 0.4, 0.48, 0.4, 0.48, 0.9, 0.36, 0.9, 0.36, 0.76 },
                [grotto] = { 0.71, 0.46, 0.71, 0.88, 0.55, 0.88 },
                [thicket] = { 0.57, 0.83, 0.57, 0.45, 0.48, 0.45, 0.48, 0.9, 0.36, 0.9, 0.36, 0.76 },
            },
            quests = { { 97327, "5 Blackmaw Pouch dai nemici, fuori e dentro" } },
            tip = "Qui fuori si può andare a cavallo. Morto lui, può apparire il raro Mopes.",
        },
        {
            id = "withermaw",
            title = "Withermaw",
            level = "outside",
            floors = cave,
            bosses = { { 247195, 3315, name = "Withermaw" } },
            rooms = { grotto },
            way = {
                "La grotta a nord, a est del lago",
                [grotto] = "Salta giù dal gradino, poi in fondo",
                [peak] = "Scendi, poi la grotta a nord",
                [thicket] = "Rientra nella grotta a nord",
            },
            path = {
                { 0.08, 0.6, 0.08, 0.4, 0.48, 0.4, 0.48, 0.12 },
                [grotto] = { 0.55, 0.88, 0.71, 0.88, 0.71, 0.46, 0.27, 0.46, 0.19, 0.38 },
                [peak] = { 0.36, 0.76, 0.36, 0.9, 0.48, 0.9, 0.48, 0.12 },
                [thicket] = { 0.74, 0.6, 0.74, 0.24, 0.85, 0.24, 0.85, 0.12 },
            },
            signs = { [grotto] = { { "fall", 0.33, 0.46, 46, 46, "safe" } } },
            quests = { { 92069, "prendi le Claws of the Great Bear" } },
            tip = "Attenti alla rara Tunnelweb Matriarch: è invisibile. Dal gradino non si risale.",
        },
        {
            id = "bonesnout",
            title = "Bonesnout the Unbroken",
            level = "outside",
            floors = cave,
            bosses = { { 247198, 3322, name = "Bonesnout the Unbroken" } },
            rooms = { thicket },
            way = {
                "Nel boschetto, sotto il ponte sospeso",
                [grotto] = "Gira a nord ed esci a est",
                [thicket] = "Prima i quattro Legashi Ritualist",
            },
            path = {
                { 0.48, 0.45, 0.57, 0.45, 0.57, 0.83, 0.66, 0.83, 0.74, 0.62 },
                [grotto] = throughCave,
                [thicket] = { 0.85, 0.12, 0.85, 0.24, 0.74, 0.24, 0.74, 0.62 },
            },
            quests = { { 92069, "prendi le Tusks of the Unbroken" } },
            tip = "Fa la ronda. Ogni Ritualist morto toglie un quarto del suo scudo.",
        },
        {
            id = "jump",
            title = "Il salto verso il Behemoth",
            level = "hold",
            floors = outside,
            bosses = { { "jump" } },
            way = {
                "Dalla sporgenza di fronte, tutti insieme",
                [grove] = "Dritto a est, poi il ponte sospeso",
                [lake] = "Torna sulla strada, poi il ponte a est",
                [peak] = "Scendi, poi il ponte sospeso a est",
                [grotto] = "Gira a nord ed esci a est",
                [thicket] = "Rampa a ovest, poi il ponte a est",
            },
            path = {
                { 0.05, 0.53, 0.2, 0.53 },
                [grove] = { 0.08, 0.6, 0.08, 0.4, 0.48, 0.4, 0.48, 0.45, 0.92, 0.45 },
                [lake] = { 0.27, 0.28, 0.27, 0.4, 0.48, 0.4, 0.48, 0.45, 0.92, 0.45 },
                [peak] = { 0.36, 0.76, 0.36, 0.9, 0.48, 0.9, 0.48, 0.45, 0.92, 0.45 },
                [grotto] = throughCave,
                [thicket] = toHold,
            },
            signs = {
                { { "fall", 0.22, 0.53, 50, 50, "safe" } },
                [grove] = {},
                [lake] = {},
                [peak] = {},
                [grotto] = {},
                [thicket] = {},
            },
            tip = "Slow Fall o Levitate su tutti prima di saltare. Atterrati, premete Fatto.",
        },
        {
            id = "spirit",
            title = "Unbound Spirit",
            level = "hold",
            floors = outside,
            leaves = { "impaan", "withermaw", "bonesnout" },
            bosses = { { 247231, 3336, name = "Unbound Spirit" } },
            way = {
                "A sinistra, oltre il tronco e a destra",
                [grove] = "Il ponte sospeso, a est",
                [lake] = "Torna sulla strada, poi il ponte a est",
                [peak] = "Scendi, poi il ponte sospeso a est",
                [grotto] = "Gira a nord ed esci a est",
                [thicket] = "Rampa a ovest, poi il ponte a est",
            },
            path = {
                {
                    0.05,
                    0.53,
                    0.13,
                    0.53,
                    0.13,
                    0.24,
                    0.47,
                    0.24,
                    0.47,
                    0.38,
                    0.35,
                    0.38,
                    0.35,
                    0.64,
                    0.53,
                    0.64,
                    0.53,
                    0.88,
                    0.7,
                    0.88,
                },
                [grove] = { 0.48, 0.45, 0.92, 0.45 },
                [lake] = { 0.27, 0.28, 0.27, 0.4, 0.48, 0.4, 0.48, 0.45, 0.92, 0.45 },
                [peak] = { 0.36, 0.76, 0.36, 0.9, 0.48, 0.9, 0.48, 0.45, 0.92, 0.45 },
                [grotto] = throughCave,
                [thicket] = toHold,
            },
            quests = { { 92343, "10 Nordrassil Root Cap a terra, da qui in poi" } },
            tip = "Parla con Elder Bramblesnap solo quando siete pronti: lo scontro parte subito.",
        },
        {
            id = "bloodmane",
            title = "Elder Shaman Bloodmane",
            level = "hold",
            leaves = { "impaan", "withermaw", "bonesnout" },
            bosses = { { 247209, 3327, name = "Elder Shaman Bloodmane" } },
            way = { "Torna al bivio, a destra, poi giù" },
            path = {
                {
                    0.7,
                    0.88,
                    0.53,
                    0.88,
                    0.53,
                    0.64,
                    0.77,
                    0.64,
                    0.77,
                    0.52,
                    0.95,
                    0.52,
                    0.95,
                    0.33,
                    0.83,
                    0.33,
                    0.83,
                    0.17,
                },
            },
            quests = {
                { 92066, "Totem of Ursol: in sala, dal lato opposto al boss" },
                { 97198, "prendi il Blackmaw Ritual Totem" },
                { 99187, "prendi il Reliquary of Tyr" },
            },
            tip = "Tenete il muro a destra. Nella sala uccidete prima i Blackmaw Devotee.",
        },
        {
            id = "behemoth",
            title = "Clawbert e Blackmaw Behemoth",
            level = "depths",
            leaves = { "impaan", "withermaw", "bonesnout", "spirit", "bloodmane" },
            bosses = { { 247207, 3323, name = "Blackmaw Behemoth" } },
            way = { "A ovest, giù per la rampa, poi a destra" },
            path = { { 0.86, 0.1, 0.12, 0.1, 0.12, 0.66, 0.58, 0.66 } },
            quests = { { 92066, "Totem of Ursoc: poco prima della sala, sorvegliato" } },
            tip = "Lungo la strada, il Flesh-Eating Lasher scambia la Fel-Tainted Flesh.",
        },
        {
            id = "varrox",
            title = "Varrox Bleakhoof",
            level = "depths",
            leaves = { "impaan", "withermaw", "bonesnout", "spirit", "bloodmane" },
            bosses = { { 247234, 3334, name = "Varrox Bleakhoof" } },
            way = { "Salta nel buco dietro il Behemoth" },
            path = { { 0.64, 0.66, 0.84, 0.66, 0.84, 0.89, 0.52, 0.89 } },
            quests = { { 92065, "prendi la testa di Varrox" } },
            tip = "Si cade nell'acqua. Saltate solo quando siete tutti pronti.",
        },
    },
    floors = {
        { "outside", "Fuori" },
        { "grotto", "Grotta" },
        { "hold", "Fortezza" },
        { "depths", "In fondo" },
    },
    levels = {
        outside = map(maps.outside, {
            [grove] = { 0.28, 0.4, 260, 70 },
            [lake] = { 0.27, 0.17, 150, 110 },
            [peak] = { 0.34, 0.76, 170, 120 },
            [thicket] = { 0.75, 0.64, 220, 210 },
        }, grove),
        grotto = map(maps.grotto, {}, grotto),
        hold = map(maps.hold, {}),
        depths = map(maps.depths, {}),
    },
}

-- After a wipe: from the valley over the hanging bridge.
addon.DungeonWalkData.blackmawHold.back = {
    portal = { "outside", 0.08, 0.6 },
    roads = {
        { "outside", { 0.08, 0.6, 0.08, 0.4, 0.48, 0.4, 0.48, 0.45, 0.92, 0.45 } },
        { "hold", { 0.83, 0.17, 0.72, 0.12, 0.61, 0.12 } },
    },
    links = {
        { "outside", 0.92, 0.45, "hold", 0.05, 0.53 },
        { "hold", 0.61, 0.12, "depths", 0.86, 0.1 },
        {
            "hold",
            0.2,
            0.53,
            "depths",
            0.86,
            0.1,
            need = "jump",
            way = "Dalla sporgenza di fronte, tutti insieme",
        },
    },
}
