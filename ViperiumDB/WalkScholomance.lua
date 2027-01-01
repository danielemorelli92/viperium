local _, addon = ...
-- The ways through Scholomance for the window that follows the group. Format in
-- WalkSunkenTemple.lua; the maps are those of the guide, and the ways are in
-- pixels of their floors.
--
-- The rooms are the names of the client's building data; none was seen in the
-- game yet. "Headmaster's Study" is both floors of the crypt's hall, so there it
-- stands for all six bosses around it. The crossing and Jandice's hall seem to have
-- no name.
local maps = addon.ScholomanceMaps
addon.ScholomanceMaps = nil

local reliquary, summoning = "The Reliquary", "Chamber of Summoning"
local ossuary, viewing, laboratory = "The Great Ossuary", "The Viewing Room", "The Laboratory"
local study = "Headmaster's Study"
local secrets, damned, coven = "Hall of Secrets", "Hall of the Damned", "The Coven"
local shadow, family, ravenian = "The Shadow Vault", "Barov Family Vault", "Vault of the Ravenian"
local beyond = { viewing, laboratory, study, secrets, damned, coven, shadow, family, ravenian }

local function way(text)
    return { addon.DungeonPlans.points(text) }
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
local entryFloors = { [reliquary] = "entry", [summoning] = "hall" }
local entryWay = {
    [reliquary] = "Dritto sul ponte, scale a sinistra",
    [summoning] = "In fondo alla sala, poi a sinistra",
}
local entryPath = {
    [reliquary] = way("391,428 391,380 400,368 480,366 630,366 631,293 640,262 676,246 676,232"),
    [summoning] = way("630,175 408,177 370,177 358,190 358,250 360,290 360,386"),
}

-- The same up to the Viewing Room: from the crossing the locked door is on the east.
local ossuaryFloors = join({ [ossuary] = "hall" }, entryFloors)
local ossuaryWay = join({
    [summoning] = "In fondo a sinistra, poi porta chiusa",
    [ossuary] = "Esci a nord: porta chiusa a destra",
}, entryWay)
local ossuaryPath = join({
    [summoning] = way(
        "630,175 408,177 370,177 358,190 358,250 372,300 400,312 470,312 514,312 536,336 540,352 540,390"
    ),
    [ossuary] = way("360,386 360,340 372,318 400,312 470,312 514,312 536,336 540,352 540,390"),
}, entryPath)

-- And up to the stairs of the crypt.
local cryptFloors = join({ [viewing] = "classes", [laboratory] = "lab" }, ossuaryFloors)
local cryptWay = join({
    [viewing] = "Attraversa la sala: scale a est",
    [laboratory] = "Risali, poi le scale a est della sala",
}, ossuaryWay)
local cryptPath = join({
    [viewing] = way("540,392 540,440 556,459 598,459 607,452 607,416"),
    [laboratory] = way("405,543 402,480 402,450 402,410 412,400 462,400"),
}, ossuaryPath)

-- One of the six rooms around the study: from the door of its balcony, or from its
-- middle on the floor below, to the boss.
local spokes = {
    [secrets] = way("665,312 665,252 727,252 727,205 725,150"),
    [damned] = way("665,312 665,371 784,371 784,310 820,310 888,307"),
    [coven] = way("665,312 665,371 727,371 727,410 728,470"),
    [shadow] = way("675,202 674,170 674,140 674,100"),
    [family] = way("675,202 720,201 790,201"),
    [ravenian] = way("675,202 676,240 676,268 676,325"),
}
local upper, lower = { secrets, damned, coven }, { shadow, family, ravenian }
-- On the balcony, between the two rooms on that side.
local across = {
    [secrets] = { [damned] = way("725,150 727,205 727,252 784,252 784,310 820,310 888,307") },
    [damned] = { [secrets] = way("888,307 820,310 784,310 784,252 727,252 727,205 725,150") },
}

-- `points` followed by the way `spoke`, from one end or from the other.
local function follow(points, spoke, back)
    for index = 1, #spoke, 2 do
        local at = back and #spoke - index or index
        points[#points + 1], points[#points + 2] = spoke[at], spoke[at + 1]
    end
    return points
end

local function chamber(step, room, turn)
    local above = step.level == "above"
    local spoke = spokes[room]
    step.rooms = { room, study }
    step.proves = { "rattlegore" }
    step.leaves = { "classroom", "ras" }
    step.floors = cryptFloors
    step.way = join({ (above and "Nello studio, " or "Studio, di sotto: ") .. turn }, cryptWay)
    step.way[study] = (above and "Piano di sopra, " or "Giù per le scale, ") .. turn
    local first = follow(above and way("618,420 618,320 626,312") or {}, spoke)
    step.path = join({ first, [study] = above and spoke or first }, cryptPath)
    for _, other in ipairs(above and upper or lower) do
        if other ~= room then
            local near = across[other] and across[other][room]
            step.path[other] = near or follow(follow({}, spokes[other], true), spoke)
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
            way = { "Giù per le scale, poi la sala a destra" },
            path = { way("391,428 391,380 400,368 480,366 630,366 631,293 640,262 690,275 745,300 816,322") },
            tip = "È un foglio da cliccare: serve a chi fa Barov Family Fortune.",
        },
        {
            id = "kirtonos",
            title = "Kirtonos the Herald",
            level = "hall",
            floors = { [reliquary] = "entry" },
            optional = true,
            aside = "Kirtonos",
            during = { "southshore", "rattlegore" },
            bosses = { { 10506, 2805, name = "Kirtonos the Herald" } },
            way = {
                "Balcone a destra della sala grande",
                [reliquary] = "Prima il Blood Steward: ha il sangue",
            },
            path = {
                way("630,175 489,173 489,84 489,62"),
                [reliquary] = way("391,428 391,380 400,368 480,366 630,366 631,293 640,262 690,275 724,374"),
            },
            quests = { { 5384, "mettete il Blood of Innocents nel braciere" } },
            tip = "Si evoca al braciere con il Blood of Innocents, che lascia il Blood Steward.",
        },
        {
            id = "jandice",
            title = "Jandice Barov",
            level = "jandice",
            floors = entryFloors,
            aside = "Jandice Barov",
            during = { "tarren", "rattlegore" },
            bosses = { { 10503, 2804, name = "Jandice Barov" } },
            way = join({
                "Attraversa la sala, in fondo a sinistra",
                [summoning] = "In fondo a sinistra, poi scale a destra",
            }, entryWay),
            path = join({
                way("290,137 380,130 490,130 520,94 548,94"),
                [summoning] = way(
                    "630,175 408,177 370,177 358,190 358,250 330,300 310,313 270,313 264,300 264,262"
                ),
            }, entryPath),
            quests = { { 5515, "prendi Krastinov's Bag of Horrors" } },
        },
        {
            id = "tarren",
            title = "The Deed to Tarren Mill",
            level = "classes",
            floors = entryFloors,
            needs = { 5341 },
            bosses = { { "tarren", item = 13451 } },
            over = { viewing, laboratory, study },
            way = join({ "Vicino all'ingresso della Great Ossuary" }, entryWay),
            path = join({ way("360,386 360,410 340,416 291,420") }, entryPath),
        },
        {
            id = "rattlegore",
            title = "Rattlegore",
            level = "rattlegore",
            floors = join({ [ossuary] = "classes" }, entryFloors),
            leaves = { "jandice" },
            bosses = { { 11622, 2811, name = "Rattlegore" } },
            over = beyond,
            way = join({
                "In fondo alle scale, nella sala",
                [ossuary] = "Attraversa la sala: scale in fondo a sud",
            }, entryWay),
            path = join({
                way("355,558 355,602 282,602 282,540 283,500 300,456 318,428"),
                [ossuary] = way("360,386 360,410 362,520 366,530 366,628 298,628 298,590"),
            }, entryPath),
            quests = { { 5529, "20 Plagued Hatchling: sono nella sala sopra di lui" } },
            tip = "Raccogliete la Viewing Room Key dal suo corpo: senza non si va avanti.",
        },
        {
            id = "darkreaver",
            title = "Death Knight Darkreaver",
            level = "rattlegore",
            floors = join({ [ossuary] = "classes" }, entryFloors),
            needs = { 8258, 97185 },
            bosses = { { 14516, name = "Death Knight Darkreaver" } },
            way = join({
                "Nella sala di Rattlegore, dopo di lui",
                [ossuary] = "Scale in fondo a sud, da Rattlegore",
            }, entryWay),
            path = join({
                way("355,558 355,602 282,602 282,540 283,500 300,456 318,428"),
                [ossuary] = way("360,386 360,410 362,520 366,530 366,628 298,628 298,590"),
            }, entryPath),
            quests = {
                { 8258, "usa qui il Divination Scryer" },
                { 97185, "usa qui il Divination Scryer: un sigillo per ogni ondata" },
            },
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
            way = join({ "Viewing Room", [viewing] = "Marduk nell'angolo, Vectus al centro" }, ossuaryWay),
            path = join({ way("540,392 540,440 528,470 505,490 442,470 446,430") }, ossuaryPath),
            quests = { { 4771, "piazzate Dawn's Gambit, poi uccidete Vectus" } },
            tip = "Gli studenti sono neutrali: niente danni ad area, o si rivolta la sala.",
        },
        {
            id = "ras",
            title = "Ras Frostwhisper",
            level = "lab",
            floors = join({ [viewing] = "classes" }, ossuaryFloors),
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
                way("462,400 412,400 402,410 402,450 405,543"),
                [viewing] = way("540,392 540,440 520,500 481,544 481,594 424,594"),
            }, ossuaryPath),
            quests = {
                { 5466, "usa il Soulbound Keepsake prima di ucciderlo" },
                { 7629, "porta l'Imp in a Jar in questo laboratorio" },
            },
        },
        {
            id = "brill",
            title = "The Deed to Brill",
            level = "lab",
            floors = join({ [viewing] = "classes" }, ossuaryFloors),
            needs = { 5341 },
            bosses = { { "brill", item = 13471 } },
            rooms = { laboratory },
            way = join({
                "Laboratorio, sotto la Viewing Room",
                [viewing] = "In fondo alla sala, a destra e giù",
                [laboratory] = "Nella parte sud del laboratorio",
            }, ossuaryWay),
            path = join({
                way("462,400 412,400 402,410 402,450 404,560 380,612"),
                [viewing] = way("540,392 540,440 520,500 481,544 481,594 424,594"),
                [laboratory] = way("405,543 404,570 380,612"),
            }, ossuaryPath),
        },
        {
            id = "kormok",
            title = "Kormok",
            level = "lab",
            floors = join({ [viewing] = "classes" }, ossuaryFloors),
            needs = { 8969, 8992 },
            bosses = { { 16118, 3055, name = "Kormok" } },
            way = join({
                "Nella sala di Ras Frostwhisper",
                [viewing] = "In fondo alla sala, a destra e giù",
            }, ossuaryWay),
            path = join({
                way("462,400 412,400 402,410 402,450 405,543"),
                [viewing] = way("540,392 540,440 520,500 481,544 481,594 424,594"),
            }, ossuaryPath),
            quests = {
                { 8969, "usa qui il Brazier of Beckoning" },
                { 8992, "usa qui il Brazier of Beckoning" },
            },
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
                way("675,202 720,201 790,201 832,184"),
                [family] = way("790,201 832,184"),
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
                way("647,203 700,203"),
                [shadow] = way("674,100 674,140 674,170 700,203"),
                [family] = way("790,201 720,201 700,203"),
                [ravenian] = way("676,325 676,268 676,240 700,203"),
            }, cryptPath),
            tip = "Appare quando sono morti tutti e sei. Bevete prima di uscire dall'ultima stanza.",
        },
    },
    floors = {
        { "entry", "Ponte" },
        { "hall", "Sala" },
        { "jandice", "Jandice" },
        { "classes", "Aule" },
        { "rattlegore", "Ossuary" },
        { "lab", "Ras" },
        { "above", "Cripta" },
        { "below", "Sotto" },
    },
    levels = {
        entry = addon.DungeonPlans.map(maps.entry),
        hall = addon.DungeonPlans.map(maps.hall),
        jandice = addon.DungeonPlans.map(maps.jandice),
        classes = addon.DungeonPlans.map(maps.classes),
        rattlegore = addon.DungeonPlans.map(maps.rattlegore),
        lab = addon.DungeonPlans.map(maps.lab),
        above = addon.DungeonPlans.map(maps.above),
        below = addon.DungeonPlans.map(maps.below),
    },
}

-- After a wipe: the doors and the stairs from a map to the next one.
local walk = addon.DungeonWalkData.scholomance
walk.back = {
    portal = { "entry", 391, 428 },
    links = {
        { "entry", 676, 232, "hall", 630, 175 },
        { "hall", 264, 262, "jandice", 290, 137 },
        { "hall", 360, 386, "classes", 360, 386, "Attraversa la sala: scale in fondo a sud" },
        { "hall", 540, 390, "classes", 540, 392 },
        { "classes", 298, 590, "rattlegore", 355, 558 },
        { "classes", 424, 594, "lab", 462, 400 },
        { "classes", 607, 416, "above", 618, 420 },
        { "above", 665, 312, "below", 647, 203 },
    },
    roads = {
        { "below", way("647,203 675,202") },
    },
}
addon.DungeonPlans.place(walk)
