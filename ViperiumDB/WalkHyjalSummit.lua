local _, addon = ...
-- The ways through Hyjal Summit for the window that follows the group. Format in
-- WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The rooms are the names of the client's building data; none was seen in the
-- game yet. Most of the open air has no name: there the steps follow the kills.
-- "The Rootspire" is both the platform of Bandalar and the hall below it, "The
-- Undergrove" both the shaft and the tunnel, so no step goes by them alone. The
-- three wings are free: a room of a wing puts that wing in front.
local maps = addon.HyjalSummitMaps
addon.HyjalSummitMaps = nil

local root, labyrinth, south = "The Rootspire", "Verdant Labyrinth", "Southern Peaks"
local grove, monolith = "The Undergrove", "The Sunken Monolith"
local caverns, burial = "Hyjal Caverns", "Burial Chamber"
local antechamber = "Emerald Antechamber"
local pinnacle, dream = "Dreambound Pinnacle", "Pinnacle of the Dream"

local map = addon.DungeonPlans.map

-- Points of a path one after the other.
local function join(...)
    local path = {}
    for _, list in ipairs({ ... }) do
        for _, value in ipairs(list) do
            path[#path + 1] = value
        end
    end
    return path
end

-- The same path from its end.
local function back(points)
    local path = {}
    for index = #points - 1, 1, -2 do
        path[#path + 1] = points[index]
        path[#path + 1] = points[index + 1]
    end
    return path
end
local wings = {
    north = { "gloomlurker", "gharalis", "kathris" },
    east = { "decay", "battalion", "sylvestris" },
    south = { "anara", "minderel", "stillwind" },
}
local last = { "council", "nythus", "wildKing" }

local function way(...)
    local steps = { "bandalar" }
    for _, wing in ipairs({ ... }) do
        steps = join(steps, wings[wing])
    end
    return join(steps, last)
end

-- The ways are in pixels of the floors, as the maps (DungeonPlans.place).
-- On the first map: from Bandalar outwards and from the two far ends back to him.
local toBandalar = { 252, 332, 300, 333, 313, 353, 332, 336, 404, 336 }
local toLake = { 404, 336, 400, 300, 403, 250, 401, 188, 409, 175, 420, 179, 437, 216, 461, 212, 491, 190 }
local toShaft = { 491, 190, 567, 205 }
local toDecay = { 404, 336, 461, 337, 480, 356, 500, 341, 559, 331, 600, 336 }
local toBattalion = { 600, 336, 657, 329, 690, 322, 731, 328, 768, 334 }
local toSylvestris =
    { 768, 334, 758, 310, 776, 275, 788, 248, 805, 239, 824, 252, 838, 312, 854, 329, 900, 332 }
local toPeaks = { 404, 336, 397, 380, 380, 394 }
local fromEast = back(join(toDecay, toBattalion, toSylvestris))
local fromSouth = back(toPeaks)
-- Up the mountain, from one boss to the next.
local toAnara = {
    404,
    336,
    397,
    380,
    375,
    396,
    360,
    404,
    360,
    416,
    401,
    430,
    412,
    438,
    396,
    454,
    371,
    482,
    360,
    486,
    334,
    472,
}
local toMinderel = {
    334,
    472,
    360,
    490,
    349,
    540,
    338,
    566,
    311,
    556,
    293,
    531,
    289,
    502,
    274,
    493,
    265,
    509,
    265,
    531,
    270,
    563,
    305,
    580,
    309,
    615,
    298,
    632,
    263,
    636,
}
local toStillwind =
    { 263, 636, 240, 673, 216, 687, 196, 677, 189, 653, 204, 613, 219, 590, 210, 582, 160, 597 }
-- In the cave: down to the platform, along the tunnel, back and up.
local toGharalis = { 347, 205, 413, 263 }
local toKathris = {
    413,
    263,
    452,
    295,
    500,
    322,
    522,
    345,
    531,
    382,
    575,
    424,
    602,
    448,
    640,
    462,
    665,
    474,
    698,
    498,
    712,
    502,
    788,
    504,
}
local rise = { 413, 263, 438, 247 }
local up = join(back(toKathris), rise)
local upFrom = { [grove] = up, [monolith] = rise, [caverns] = up, [burial] = up }
-- A step of another wing: from the cave its map is that of the cave.
local function elsewhere(path)
    path[grove], path[monolith] = upFrom[grove], upFrom[monolith]
    path[caverns], path[burial] = upFrom[caverns], upFrom[burial]
    return path
end

local function leaving(captions)
    for _, room in ipairs({ grove, monolith, caverns, burial }) do
        captions[room] = "Torna da Gharalis: da lì si vola su"
    end
    return captions
end

local function floors(others)
    for _, room in ipairs({ grove, monolith, caverns, burial }) do
        others[room] = "undergrove"
    end
    return others
end

local beyond = { antechamber, pinnacle, dream }
local wingRooms = { labyrinth, south, grove, monolith, caverns, burial, antechamber, pinnacle, dream }

addon.DungeonWalkData.hyjalSummit = {
    known = { root, labyrinth, south, grove, monolith, caverns, burial, antechamber, pinnacle, dream },
    routes = {
        {
            id = "north",
            name = "Prima il nord",
            about = "The Undergrove, poi est e sud. Finita un'ala potete cambiare idea.",
            steps = way("north", "east", "south"),
        },
        {
            id = "east",
            name = "Prima l'est",
            about = "Verdant Labyrinth, poi nord e sud.",
            steps = way("east", "north", "south"),
        },
        {
            id = "south",
            name = "Prima il sud",
            about = "Southern Peaks, poi nord ed est.",
            steps = way("south", "north", "east"),
        },
        {
            id = "last",
            name = "Gli ultimi tre boss",
            about = "Se le tre ali sono già finite: Council of Thorns, Nythus e The Wild King.",
            quest = 99600,
            questText = "Hai la missione",
            steps = last,
        },
    },
    steps = {
        {
            id = "bandalar",
            title = "Bandalar",
            level = "summit",
            bosses = { { 249790, 3337, name = "Bandalar" } },
            over = wingRooms,
            way = { "Dritto dall'entrata, oltre il cancello" },
            path = { toBandalar },
            tip = "Morto lui, prendete tutti la missione di Jereman: The Gods of the Summit.",
        },
        {
            id = "gloomlurker",
            title = "Old Gloomlurker",
            level = "summit",
            bosses = { { 250070, 3338, name = "Old Gloomlurker" } },
            proves = { "bandalar" },
            over = { caverns, burial, antechamber, pinnacle, dream },
            rooms = { grove },
            way = {
                "Da Bandalar a nord, fino al lago",
                [labyrinth] = "Torna da Bandalar, poi a nord",
                [south] = "Torna da Bandalar, poi a nord",
                [grove] = "È nel lago, a nord-ovest di qui",
            },
            path = {
                toLake,
                [labyrinth] = join(fromEast, toLake),
                [south] = join(fromSouth, toLake),
                [grove] = back(toShaft),
            },
            tip = "Combattete restando nel lago: se ne uscite lo scontro si azzera.",
        },
        {
            id = "gharalis",
            title = "Gharalis the Abyssal",
            level = "summit",
            floors = { [monolith] = "undergrove", [caverns] = "undergrove", [burial] = "undergrove" },
            bosses = { { 250075, 3345, name = "Gharalis the Abyssal" } },
            proves = { "bandalar" },
            over = beyond,
            rooms = { monolith, grove },
            way = {
                "Voragine a sud-est del lago: salta giù",
                [grove] = "Salta giù: sotto l'acqua è profonda",
                [labyrinth] = "Torna al lago, poi giù per la voragine",
                [south] = "Torna al lago, poi giù per la voragine",
                [root] = "A nord fino al lago, poi la voragine",
                [caverns] = "Torna su, alla piattaforma",
                [burial] = "Torna su, alla piattaforma",
            },
            path = {
                toShaft,
                [monolith] = toGharalis,
                [caverns] = back(toKathris),
                [burial] = back(toKathris),
                [root] = join(toLake, toShaft),
                [labyrinth] = join(fromEast, toLake, toShaft),
                [south] = join(fromSouth, toLake, toShaft),
            },
            signs = {
                { { "ring", 567, 203, 82, 82, "gold" }, { "fall", 625, 203, 50, 50, "safe" } },
                [monolith] = {},
                [caverns] = {},
                [burial] = {},
            },
            tip = "Prima tre perle dal fondo sui piedistalli vuoti. Durano circa un minuto: portatele insieme.",
        },
        {
            id = "kathris",
            title = "Kathris the Haunted",
            level = "undergrove",
            bosses = { { 250077, 3346, name = "Kathris the Haunted" } },
            proves = { "bandalar", "gloomlurker", "gharalis" },
            over = beyond,
            rooms = { burial, caverns, monolith, grove },
            way = {
                "Dalla piattaforma, galleria a sud-est",
                [caverns] = "Avanti, in fondo alla galleria",
                [monolith] = "Dalla piattaforma, galleria a sud-est",
                [grove] = "Avanti nella galleria, a sud-est",
            },
            path = {
                toKathris,
                [caverns] = { 640, 462, 665, 474, 698, 498, 712, 502, 788, 504 },
            },
            quests = { { 93314, "sconfiggi Kathris the Haunted" } },
        },
        {
            id = "decay",
            title = "Ancient of Decay",
            level = "summit",
            floors = floors({}),
            bosses = { { 250076, 3344, name = "Ancient of Decay" } },
            proves = { "bandalar" },
            over = beyond,
            rooms = { labyrinth },
            way = leaving({
                "Da Bandalar a est, nella piazza",
                [labyrinth] = "Nella piazza aperta fra le rovine",
                [south] = "Torna da Bandalar, poi a est",
            }),
            path = elsewhere({ toDecay, [south] = join(fromSouth, toDecay) }),
        },
        {
            id = "battalion",
            title = "Time-Lost Battalion",
            level = "summit",
            floors = floors({}),
            bosses = { { 250080, 3339, name = "Time-Lost Battalion" } },
            proves = { "bandalar" },
            over = beyond,
            rooms = { labyrinth },
            way = leaving({
                "A nuoto oltre il fiume, poi a sinistra",
                [labyrinth] = "A nuoto oltre il fiume, poi a sinistra",
                [south] = "Torna da Bandalar, poi a est",
            }),
            path = elsewhere({
                toBattalion,
                [south] = join(fromSouth, toDecay, toBattalion),
            }),
            tip = "Passate dentro l'anello spezzato nel fiume. A riva si sale a sinistra, accanto alle radici.",
        },
        {
            id = "sylvestris",
            title = "Sylvestris Dusksong",
            level = "summit",
            floors = floors({}),
            bosses = { { 257638, 3340, name = "Sylvestris Dusksong" } },
            proves = { "bandalar" },
            over = beyond,
            rooms = { labyrinth },
            way = leaving({
                "Esci dal cortile a nord, gira attorno",
                [labyrinth] = "Esci dal cortile a nord, gira attorno",
                [south] = "Torna da Bandalar, poi in fondo a est",
            }),
            path = elsewhere({
                toSylvestris,
                [south] = join(fromSouth, toDecay, toBattalion, toSylvestris),
            }),
            quests = { { 93314, "sconfiggi Sylvestris Dusksong" } },
        },
        {
            id = "anara",
            title = "Anara Chillwind",
            level = "peaks",
            floors = floors({ [root] = "summit", [labyrinth] = "summit" }),
            bosses = { { 249787, 3341, name = "Anara Chillwind" } },
            proves = { "bandalar" },
            over = beyond,
            rooms = { south },
            way = leaving({
                "Da Bandalar a sud, verso la neve",
                [root] = "Da qui a sud, verso la neve",
                [labyrinth] = "Torna da Bandalar, poi a sud",
                [south] = "Sulla piattaforma, nell'acqua bassa",
            }),
            path = elsewhere({
                toAnara,
                [root] = toPeaks,
                [labyrinth] = join(fromEast, toPeaks),
            }),
        },
        {
            id = "minderel",
            title = "Elder Minderel",
            level = "peaks",
            floors = floors({ [root] = "summit", [labyrinth] = "summit" }),
            bosses = { { 253861, 3342, name = "Elder Minderel" } },
            proves = { "bandalar" },
            over = beyond,
            rooms = { south },
            way = leaving({
                "Passa i ponti, poi la riva est",
                [root] = "Da qui a sud, oltre Anara",
                [labyrinth] = "Torna da Bandalar, poi a sud",
                [south] = "Passa i ponti, poi la riva est",
            }),
            path = elsewhere({
                toMinderel,
                [root] = toPeaks,
                [labyrinth] = join(fromEast, toPeaks),
            }),
        },
        {
            id = "stillwind",
            title = "Tracker Stillwind",
            level = "peaks",
            floors = floors({ [root] = "summit", [labyrinth] = "summit" }),
            bosses = { { 250074, 3343, name = "Tracker Stillwind" } },
            proves = { "bandalar" },
            over = beyond,
            rooms = { south },
            way = leaving({
                "Sentiero a sud-ovest, poi sali",
                [root] = "Da qui a sud, oltre Minderel",
                [labyrinth] = "Torna da Bandalar, poi a sud",
                [south] = "Sentiero a sud-ovest, poi sali",
            }),
            path = elsewhere({
                toStillwind,
                [root] = toPeaks,
                [labyrinth] = join(fromEast, toPeaks),
            }),
            quests = { { 93314, "sconfiggi Tracker Stillwind" } },
            tip = "Lassù il vento butta di sotto. Per tornare al bivio cercate il volo vicino a Stillwind.",
        },
        {
            id = "council",
            title = "Council of Thorns",
            level = "rootspire",
            floors = floors({ [labyrinth] = "summit", [south] = "summit", [antechamber] = "rootspire" }),
            bosses = { { 250082, 3347, name = "Council of Thorns" } },
            proves = join({ "bandalar" }, wings.north, wings.east, wings.south),
            over = { pinnacle, dream },
            rooms = { antechamber },
            way = leaving({
                "Rampa sotto la piattaforma di Bandalar",
                [root] = "Giù per la rampa, poi a ovest",
                [labyrinth] = "Torna da Bandalar, poi giù dalla rampa",
                [south] = "Torna da Bandalar, poi giù dalla rampa",
            }),
            path = elsewhere({
                { 866, 438, 740, 434, 604, 424 },
                [labyrinth] = fromEast,
                [south] = fromSouth,
            }),
            signs = {
                {},
                [labyrinth] = { { "ring", 404, 334, 82, 82, "gold" } },
                [south] = { { "ring", 404, 334, 82, 82, "gold" } },
            },
            quests = { { 93314, "a Jereman, poi prendi la seguente", true } },
            tip = "La rampa si apre solo con le tre ali finite. Servono quattro tank.",
        },
        {
            id = "nythus",
            title = "Nythus the Dreambound",
            level = "rootspire",
            bosses = { { 250078, 3348, name = "Nythus the Dreambound" } },
            proves = { "council" },
            over = { pinnacle, dream },
            rooms = { antechamber },
            way = {
                "Avanti nella sala, un gradino più giù",
                [antechamber] = "Avanti nella sala, un gradino più giù",
            },
            path = { { 604, 424, 527, 400 } },
            quests = { { 99600, "sconfiggi Nythus the Dreambound" } },
        },
        {
            id = "wildKing",
            title = "The Wild King",
            level = "rootspire",
            bosses = { { 250079, 3349, name = "The Wild King" } },
            proves = { "nythus" },
            rooms = { pinnacle, dream },
            way = { "Entra nel portale accanto a Nythus" },
            path = {
                { 527, 400, 490, 440, 480, 482 },
                [pinnacle] = { 486, 123, 485, 468 },
                [dream] = { 486, 123, 485, 468 },
            },
            floors = { [pinnacle] = "pinnacle", [dream] = "pinnacle" },
            signs = { { { "ring", 480, 490, 82, 82, "safe" } }, [pinnacle] = {}, [dream] = {} },
            quests = {
                { 99600, "consegna a Jereman, accanto a Nythus", true },
                { 99602, "sconfiggi Valdrus Blackthorne" },
            },
            tip = "Prima del portale, tutti da Jereman: The Wild King Must Die non si può condividere.",
        },
    },
    floors = {
        { "summit", "Bivio" },
        { "undergrove", "Grotta" },
        { "peaks", "Sud" },
        { "rootspire", "Rootspire" },
        { "pinnacle", "Vetta" },
    },
    levels = {
        summit = map(maps.summit),
        undergrove = map(maps.undergrove),
        peaks = map(maps.peaks, south),
        rootspire = map(maps.rootspire),
        pinnacle = map(maps.pinnacle, pinnacle),
    },
    -- After a wipe: every wing starts from the platform of Bandalar.
    back = {
        portal = { "summit", 252, 332 },
        roads = {
            { "summit", join(toBandalar, toPeaks) },
            { "undergrove", toGharalis },
        },
        links = {
            { "summit", 380, 394, "peaks", 380, 394 },
            { "summit", 404, 336, "rootspire", 866, 438, way = "Rampa sotto la piattaforma di Bandalar" },
            { "summit", 567, 205, "undergrove", 347, 205, way = "Voragine a sud-est del lago: salta giù" },
            { "rootspire", 480, 482, "pinnacle", 486, 123, way = "Portale accanto a Nythus" },
        },
    },
}

addon.DungeonPlans.place(addon.DungeonWalkData.hyjalSummit)
