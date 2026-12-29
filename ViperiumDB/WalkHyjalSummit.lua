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

local function map(drawing, rooms)
    return {
        ground = drawing.ground,
        height = drawing.height,
        shapes = drawing.shapes,
        tokens = drawing.tokens,
        rooms = rooms,
    }
end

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

-- On the first map: from the two far ends to Bandalar, and from him outwards.
local fromEast = { 0.9, 0.5, 0.9, 0.31, 0.69, 0.31, 0.69, 0.56, 0.25, 0.56 }
local fromSouth = { 0.25, 0.8, 0.25, 0.56 }
local toLake = { 0.25, 0.56, 0.25, 0.15, 0.32, 0.15 }
local toDecay = { 0.25, 0.56, 0.42, 0.56 }
local toPeaks = { 0.25, 0.56, 0.25, 0.84 }
-- In the cave: back to the platform and up.
local up = { 0.83, 0.69, 0.53, 0.69, 0.53, 0.34, 0.27, 0.34, 0.1, 0.22 }
local upFrom = { [grove] = up, [monolith] = { 0.27, 0.34, 0.1, 0.22 }, [caverns] = up, [burial] = up }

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
            path = { { 0.07, 0.56, 0.25, 0.56 } },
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
                [grove] = { 0.53, 0.21, 0.34, 0.15 },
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
                { 0.34, 0.15, 0.53, 0.21 },
                [monolith] = { 0.1, 0.22, 0.27, 0.34 },
                [caverns] = { 0.8, 0.69, 0.53, 0.69, 0.53, 0.34, 0.27, 0.34 },
                [burial] = { 0.8, 0.69, 0.53, 0.69, 0.53, 0.34, 0.27, 0.34 },
                [root] = join(toLake, { 0.53, 0.21 }),
                [labyrinth] = join(fromEast, toLake, { 0.53, 0.21 }),
                [south] = join(fromSouth, toLake, { 0.53, 0.21 }),
            },
            signs = {
                { { "ring", 0.53, 0.21, 82, 82, "gold" }, { "fall", 0.62, 0.2, 50, 50, "safe" } },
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
                { 0.27, 0.34, 0.53, 0.34, 0.53, 0.69, 0.8, 0.69 },
                [caverns] = { 0.53, 0.69, 0.8, 0.69 },
                [grove] = { 0.45, 0.34, 0.53, 0.34, 0.53, 0.69, 0.8, 0.69 },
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
                { 0.44, 0.56, 0.67, 0.56 },
                [south] = join(fromSouth, { 0.25, 0.56, 0.67, 0.56 }),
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
                { 0.69, 0.56, 0.69, 0.31, 0.9, 0.31, 0.9, 0.5 },
                [south] = join(fromSouth, { 0.25, 0.56, 0.69, 0.56, 0.69, 0.31, 0.9, 0.31, 0.9, 0.5 }),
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
                { 0.77, 0.1, 0.77, 0.42, 0.64, 0.42 },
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
                { 0.6, 0.42, 0.72, 0.46, 0.72, 0.76, 0.48, 0.79 },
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
                { 0.43, 0.8, 0.38, 0.88, 0.17, 0.88, 0.17, 0.62 },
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
            floors = floors({ [labyrinth] = "summit", [south] = "summit" }),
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
                { 0.87, 0.36, 0.66, 0.36 },
                [labyrinth] = join(fromEast, { 0.12, 0.32 }),
                [south] = join(fromSouth, { 0.12, 0.32 }),
            }),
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
            path = { { 0.62, 0.36, 0.46, 0.36 } },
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
            path = { { 0.42, 0.36, 0.35, 0.7 } },
            signs = { { { "ring", 0.35, 0.77, 82, 82, "safe" } } },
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
    },
    levels = {
        summit = map(maps.summit, {
            [root] = { 0.25, 0.56, 112, 112 },
            [grove] = { 0.53, 0.21, 96, 96 },
            [labyrinth] = { 0.67, 0.5, 340, 210 },
        }),
        undergrove = map(maps.undergrove, {
            [monolith] = { 0.23, 0.32, 240, 180 },
            [grove] = { 0.49, 0.42, 110, 120 },
            [caverns] = { 0.62, 0.69, 170, 90 },
            [burial] = { 0.83, 0.68, 130, 126 },
        }),
        peaks = map(maps.peaks, { [south] = { 0.56, 0.62, 330, 280 } }),
        rootspire = map(maps.rootspire, {
            [root] = { 0.83, 0.36, 140, 90 },
            [antechamber] = { 0.52, 0.36, 270, 130 },
            [pinnacle] = { 0.12, 0.6, 120, 120 },
            [dream] = { 0.12, 0.6, 120, 120 },
        }),
    },
}

-- After a wipe: every wing starts from the platform of Bandalar.
addon.DungeonWalkData.hyjalSummit.back = {
    portal = { "summit", 0.07, 0.56 },
    roads = {
        { "summit", { 0.07, 0.56, 0.25, 0.56, 0.25, 0.84 } },
        { "summit", { 0.25, 0.56, 0.12, 0.32 } },
        { "undergrove", { 0.1, 0.22, 0.27, 0.34 } },
    },
    links = {
        { "summit", 0.25, 0.84, "peaks", 0.77, 0.1 },
        { "summit", 0.12, 0.32, "rootspire", 0.87, 0.36, way = "Rampa sotto la piattaforma di Bandalar" },
        { "summit", 0.53, 0.21, "undergrove", 0.1, 0.22, way = "Voragine a sud-est del lago: salta giù" },
    },
}
