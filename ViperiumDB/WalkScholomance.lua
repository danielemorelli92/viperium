local _, addon = ...
-- The ways through Scholomance for the window that follows the group. Format in
-- WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The rooms are the names of the client's building data; none was seen in the
-- game yet. "Headmaster's Study" is both floors of the crypt's hall, so there it
-- stands for all six bosses around it. Jandice's corridor seems to have no name.
local maps = addon.ScholomanceMaps
addon.ScholomanceMaps = nil

local reliquary, summoning = "The Reliquary", "Chamber of Summoning"
local ossuary, viewing, laboratory = "The Great Ossuary", "The Viewing Room", "The Laboratory"
local study = "Headmaster's Study"
local secrets, damned, coven = "Hall of Secrets", "Hall of the Damned", "The Coven"
local shadow, family, ravenian = "The Shadow Vault", "Barov Family Vault", "Vault of the Ravenian"
local beyond = { viewing, laboratory, study, secrets, damned, coven, shadow, family, ravenian }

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

-- Joins what a step says of some rooms with what every step like it says.
local function join(own, shared)
    for room, value in pairs(shared) do
        if own[room] == nil then
            own[room] = value
        end
    end
    return own
end

-- From the portal to the crossing, for the steps after the first hall: a group
-- that comes back after a death walks it again.
local entryFloors = { [reliquary] = "entry", [summoning] = "entry" }
local entryWay = {
    [reliquary] = "Dritto sul ponte, scale a sinistra",
    [summoning] = "In fondo alla sala, poi a sinistra",
}
local entryPath = {
    [reliquary] = { 0.34, 0.75, 0.34, 0.7, 0.71, 0.7, 0.71, 0.37, 0.6, 0.37 },
    [summoning] = { 0.62, 0.37, 0.24, 0.4, 0.17, 0.44, 0.17, 0.58 },
}

-- The same up to the door of the Viewing Room.
local ossuaryFloors = join({ [ossuary] = "ossuary" }, entryFloors)
local ossuaryWay = join({ [ossuary] = "Apri la porta chiusa a est" }, entryWay)
local ossuaryPath = join({ [ossuary] = { 0.29, 0.32, 0.29, 0.47, 0.6, 0.47 } }, entryPath)

-- And up to the stairs of the crypt.
local cryptFloors = join({ [viewing] = "classes", [laboratory] = "classes" }, ossuaryFloors)
local cryptWay = join({
    [viewing] = "Attraversa la sala: scale a est",
    [laboratory] = "Risali, poi le scale a est della sala",
}, ossuaryWay)
local cryptPath = join({
    [viewing] = { 0.33, 0.13, 0.46, 0.25, 0.7, 0.22, 0.9, 0.18 },
    [laboratory] = { 0.25, 0.7, 0.17, 0.62, 0.17, 0.46, 0.4, 0.44, 0.7, 0.22, 0.9, 0.18 },
}, ossuaryPath)

-- One of the six rooms around the study. `spoke` goes from its middle to the
-- room; from another room of the same floor the way passes through the middle.
local spokes = {
    [secrets] = { 0.44, 0.38, 0.44, 0.2 },
    [damned] = { 0.52, 0.46, 0.78, 0.46 },
    [coven] = { 0.44, 0.56, 0.44, 0.74 },
    [shadow] = { 0.44, 0.38, 0.44, 0.2 },
    [family] = { 0.52, 0.46, 0.76, 0.46 },
    [ravenian] = { 0.44, 0.56, 0.44, 0.74 },
}
local upper, lower = { secrets, damned, coven }, { shadow, family, ravenian }

local function chamber(step, room, turn)
    local above = step.level == "above"
    local spoke = spokes[room]
    step.rooms = { room, study }
    step.proves = { "rattlegore" }
    step.leaves = { "classroom", "ras" }
    step.floors = cryptFloors
    step.way = join({ (above and "Nello studio, " or "Studio, di sotto: ") .. turn }, cryptWay)
    step.way[study] = (above and "Piano di sopra, " or "Giù per le scale, ") .. turn
    local first = above and { 0.13, 0.62, 0.13, 0.46, 0.4, 0.46 } or { 0.34, 0.46, 0.42, 0.46 }
    for _, value in ipairs(spoke) do
        first[#first + 1] = value
    end
    step.path = join({ first, [study] = above and spoke or first }, cryptPath)
    for _, other in ipairs(above and upper or lower) do
        if other ~= room then
            local back = spokes[other]
            step.path[other] = { back[3], back[4], back[1], back[2], spoke[1], spoke[2], spoke[3], spoke[4] }
        end
    end
    return step
end

local all = {
    "southshore",
    "kirtonos",
    "jandice",
    "tarren",
    "rattlegore",
    "darkreaver",
    "classroom",
    "ras",
    "brill",
    "kormok",
    "polkelt",
    "krastinov",
    "malicia",
    "illucia",
    "alexei",
    "caer",
    "ravenian",
    "gandling",
}

addon.DungeonWalkData.scholomance = {
    known = {
        reliquary,
        summoning,
        ossuary,
        viewing,
        laboratory,
        study,
        secrets,
        damned,
        coven,
        shadow,
        family,
        ravenian,
    },
    routes = {
        {
            id = "gandling",
            name = "Dritti a Gandling",
            about = "Rattlegore per la chiave, i sei boss della cripta e Gandling.",
            steps = all,
            detours = { "jandice", "classroom", "ras" },
        },
        {
            id = "all",
            name = "Tutti i boss",
            about = "Anche Jandice, Marduk, Vectus e Ras Frostwhisper.",
            steps = all,
        },
    },
    steps = {
        {
            id = "southshore",
            title = "The Deed to Southshore",
            level = "entry",
            needs = { 5341 },
            bosses = { { "southshore", item = 13450 } },
            over = { ossuary, viewing, laboratory, study },
            way = { "Prima delle scale, nella sala a destra" },
            path = { { 0.34, 0.75, 0.34, 0.7, 0.8, 0.7, 0.9, 0.61 } },
            tip = "È un foglio da cliccare: serve a chi fa Barov Family Fortune.",
        },
        {
            id = "kirtonos",
            title = "Kirtonos the Herald",
            level = "entry",
            optional = true,
            aside = "Kirtonos",
            during = { "southshore", "rattlegore" },
            bosses = { { 10506, 2805, name = "Kirtonos the Herald" } },
            way = {
                "Balcone a destra della sala grande",
                [reliquary] = "Prima il Blood Steward: ha il sangue",
            },
            path = {
                { 0.6, 0.37, 0.457, 0.35, 0.457, 0.19 },
                [reliquary] = { 0.34, 0.75, 0.34, 0.7, 0.74, 0.7 },
            },
            quests = { { 5384, "mettete il Blood of Innocents nel braciere" } },
            tip = "Si evoca al braciere con il Blood of Innocents, che lascia il Blood Steward.",
        },
        {
            id = "jandice",
            title = "Jandice Barov",
            level = "ossuary",
            floors = entryFloors,
            aside = "Jandice Barov",
            during = { "tarren", "rattlegore" },
            bosses = { { 10503, 2804, name = "Jandice Barov" } },
            way = join({ "Prima dell'Ossuary, scale a destra" }, entryWay),
            path = join({ { 0.55, 0.27, 0.13, 0.27, 0.13, 0.1, 0.76, 0.1 } }, entryPath),
            quests = { { 5515, "prendi Krastinov's Bag of Horrors" } },
        },
        {
            id = "tarren",
            title = "The Deed to Tarren Mill",
            level = "ossuary",
            floors = entryFloors,
            needs = { 5341 },
            bosses = { { "tarren", item = 13451 } },
            over = { viewing, laboratory, study },
            way = join({ "Vicino all'ingresso della Great Ossuary" }, entryWay),
            path = join({ { 0.55, 0.27, 0.29, 0.27, 0.32, 0.42 } }, entryPath),
        },
        {
            id = "rattlegore",
            title = "Rattlegore",
            level = "ossuary",
            floors = entryFloors,
            leaves = { "jandice" },
            bosses = { { 11622, 2811, name = "Rattlegore" } },
            over = beyond,
            way = join({
                "Sempre dritto, poi giù per le scale",
                [ossuary] = "Scale a sud, poi in fondo sotto la sala",
            }, entryWay),
            path = join({
                { 0.55, 0.27, 0.29, 0.27, 0.29, 0.47, 0.17, 0.6, 0.18, 0.76, 0.26, 0.84, 0.31, 0.72 },
                [ossuary] = { 0.29, 0.47, 0.17, 0.6, 0.18, 0.76, 0.26, 0.84, 0.31, 0.72 },
            }, entryPath),
            quests = { { 5529, "20 Plagued Hatchling: sono nella sala sopra di lui" } },
            tip = "Raccogliete la Viewing Room Key dal suo corpo: senza non si va avanti.",
        },
        {
            id = "darkreaver",
            title = "Death Knight Darkreaver",
            level = "ossuary",
            floors = entryFloors,
            needs = { 8258 },
            bosses = { { 14516, name = "Death Knight Darkreaver" } },
            way = join({ "Nella sala di Rattlegore, dopo di lui" }, entryWay),
            path = join({ { 0.29, 0.47, 0.17, 0.6, 0.18, 0.76, 0.26, 0.84, 0.31, 0.72 } }, entryPath),
            quests = { { 8258, "usa qui il Divination Scryer" } },
            tip = "Arrivano ondate di spiriti: uccideteli tutti, poi appare lui.",
        },
        {
            id = "classroom",
            title = "Marduk Blackpool e Vectus",
            level = "classes",
            floors = ossuaryFloors,
            aside = "Marduk e Vectus",
            during = { "ras", "polkelt" },
            bosses = {
                { 10433, 2809, name = "Marduk Blackpool" },
                { 10432, 2813, name = "Vectus" },
            },
            rooms = { viewing },
            proves = { "rattlegore" },
            way = join({ "Viewing Room", [viewing] = "Vicino alla porta, poi al centro" }, ossuaryWay),
            path = join({ { 0.3, 0.13, 0.41, 0.15, 0.6, 0.29 } }, ossuaryPath),
            quests = { { 4771, "piazzate Dawn's Gambit, poi uccidete Vectus" } },
            tip = "Gli studenti sono neutrali: niente danni ad area, o si rivolta la sala.",
        },
        {
            id = "ras",
            title = "Ras Frostwhisper",
            level = "classes",
            floors = ossuaryFloors,
            leaves = { "classroom" },
            aside = "Ras Frostwhisper",
            during = { "classroom", "polkelt" },
            bosses = { { 10508, 2810, name = "Ras Frostwhisper" } },
            rooms = { laboratory },
            proves = { "rattlegore" },
            way = join({
                "Laboratorio, sotto la Viewing Room",
                [viewing] = "In fondo alla sala, a destra e giù",
            }, ossuaryWay),
            path = join({
                { 0.3, 0.13, 0.43, 0.24, 0.42, 0.45, 0.17, 0.46, 0.17, 0.66, 0.28, 0.75 },
            }, ossuaryPath),
            quests = {
                { 5466, "usa il Soulbound Keepsake prima di ucciderlo" },
                { 7629, "porta l'Imp in a Jar in questo laboratorio" },
            },
        },
        {
            id = "brill",
            title = "The Deed to Brill",
            level = "classes",
            floors = ossuaryFloors,
            needs = { 5341 },
            bosses = { { "brill", item = 13471 } },
            rooms = { laboratory },
            way = join({
                "Laboratorio, sotto la Viewing Room",
                [viewing] = "In fondo alla sala, a destra e giù",
                [laboratory] = "Nella parte sud del laboratorio",
            }, ossuaryWay),
            path = join({
                { 0.3, 0.13, 0.43, 0.24, 0.42, 0.45, 0.17, 0.46, 0.17, 0.78 },
                [laboratory] = { 0.3, 0.76, 0.2, 0.82 },
            }, ossuaryPath),
        },
        {
            id = "kormok",
            title = "Kormok",
            level = "classes",
            floors = ossuaryFloors,
            needs = { 8969 },
            bosses = { { 16118, 3055, name = "Kormok" } },
            way = join({
                "Nella sala di Ras Frostwhisper",
                [viewing] = "In fondo alla sala, a destra e giù",
            }, ossuaryWay),
            path = join({
                { 0.3, 0.13, 0.43, 0.24, 0.42, 0.45, 0.17, 0.46, 0.17, 0.66, 0.28, 0.75 },
            }, ossuaryPath),
            quests = { { 8969, "usa qui il Brazier of Beckoning" } },
            tip = "Prima uccidete Ras e liberate la sala.",
        },
        chamber({
            id = "polkelt",
            title = "Lorekeeper Polkelt",
            level = "above",
            bosses = { { 10901, 2808, name = "Lorekeeper Polkelt" } },
            tip = "Gli zombi esplodono quando muoiono: allontanatevi.",
        }, secrets, "a sinistra"),
        chamber({
            id = "krastinov",
            title = "Doctor Theolen Krastinov",
            level = "above",
            bosses = { { 11261, 2802, name = "Doctor Theolen Krastinov" } },
            quests = { { 5382, "bruciate i resti di Eva e Lucien nella sua stanza" } },
        }, damned, "di fronte"),
        chamber({
            id = "malicia",
            title = "Instructor Malicia",
            level = "above",
            bosses = { { 10505, 2803, name = "Instructor Malicia" } },
        }, coven, "a destra"),
        chamber({
            id = "illucia",
            title = "Lady Illucia Barov",
            level = "below",
            bosses = { { 10502, 2806, name = "Lady Illucia Barov" } },
            tip = "Fa scappare: liberate la stanza prima di lei.",
        }, shadow, "a sinistra"),
        chamber({
            id = "alexei",
            title = "Lord Alexei Barov",
            level = "below",
            bosses = { { 10504, 2807, name = "Lord Alexei Barov" } },
        }, family, "di fronte"),
        {
            id = "caer",
            title = "The Deed to Caer Darrow",
            level = "below",
            floors = cryptFloors,
            needs = { 5341 },
            bosses = { { "caer", item = 13448 } },
            rooms = { family },
            way = join({
                "Nella stanza di Lord Alexei, in fondo",
                [family] = "In fondo alla stanza",
            }, cryptWay),
            path = join({
                { 0.34, 0.46, 0.76, 0.46, 0.86, 0.34 },
                [family] = { 0.78, 0.46, 0.86, 0.34 },
            }, cryptPath),
        },
        chamber({
            id = "ravenian",
            title = "The Ravenian",
            level = "below",
            bosses = { { 10507, 2812, name = "The Ravenian" } },
            tip = "Spinge via il tank: liberate prima tutta la stanza.",
        }, ravenian, "a destra"),
        {
            id = "gandling",
            title = "Darkmaster Gandling",
            level = "below",
            floors = cryptFloors,
            bosses = { { 1853, 2801, name = "Darkmaster Gandling" } },
            rooms = { study },
            proves = { "rattlegore", "polkelt", "krastinov", "malicia", "illucia", "alexei", "ravenian" },
            way = join({ "Al centro dello studio, di sotto" }, cryptWay),
            path = join({
                { 0.34, 0.46, 0.48, 0.46 },
                [shadow] = { 0.44, 0.2, 0.44, 0.38 },
                [family] = { 0.76, 0.46, 0.56, 0.46 },
                [ravenian] = { 0.44, 0.74, 0.44, 0.56 },
            }, cryptPath),
            tip = "Appare quando sono morti tutti e sei. Bevete prima di uscire dall'ultima stanza.",
        },
    },
    floors = {
        { "entry", "Entrata" },
        { "ossuary", "Ossuary" },
        { "classes", "Aule" },
        { "above", "Sopra" },
        { "below", "Sotto" },
    },
    levels = {
        entry = map(maps.entry, {
            [reliquary] = { 0.62, 0.7, 330, 140 },
            [summoning] = { 0.45, 0.37, 230, 130 },
        }),
        ossuary = map(maps.ossuary, { [ossuary] = { 0.33, 0.66, 230, 230 } }, ossuary),
        classes = map(maps.classes, {
            [viewing] = { 0.58, 0.28, 290, 200 },
            [laboratory] = { 0.33, 0.78, 280, 140 },
        }),
        above = map(maps.above, {
            [study] = { 0.44, 0.46, 150, 140 },
            [secrets] = { 0.44, 0.12, 124, 100 },
            [damned] = { 0.87, 0.46, 124, 116 },
            [coven] = { 0.44, 0.83, 144, 104 },
        }),
        below = map(maps.below, {
            [study] = { 0.44, 0.46, 220, 150 },
            [shadow] = { 0.44, 0.12, 134, 100 },
            [family] = { 0.86, 0.43, 142, 174 },
            [ravenian] = { 0.44, 0.83, 144, 104 },
        }),
    },
}

-- After a wipe: the stairs from the big hall and those in the study.
addon.DungeonWalkData.scholomance.back = {
    roads = {
        { "entry", { 0.62, 0.37, 0.24, 0.4, 0.17, 0.44, 0.17, 0.58 } },
        { "above", { 0.13, 0.62, 0.13, 0.46, 0.44, 0.46 } },
    },
    links = {
        { "entry", 0.17, 0.58, "ossuary", 0.55, 0.27 },
        { "above", 0.44, 0.46, "below", 0.34, 0.46 },
    },
}
