local _, addon = ...
-- The way through the City of Dalaran for the window that follows the group.
-- Format in WalkSunkenTemple.lua.
--
-- Two maps: the sewers, turned so that the portal is at the left, and the city
-- with north up. The names of the rooms are those of the client's building
-- data, none seen in the game yet. In the city the order is free: the room puts
-- its boss in front. Krasus' Landing has no name of its own.
local sewer, tavern, underbelly = "Sewer", "Cantrips & Crows", "The Underbelly"
local streets, hold, square = "Dalaran", "The Violet Hold", "Runeweaver Square"
local renewal, exchange = "Path of Renewal", "Magus Commerce Exchange"
local citadel, atrium = "The Violet Citadel", "The Atrium of Fortune"

-- For the steps of the city: a group that comes back after a death crosses the
-- sewers again.
local below = { [sewer] = "sewers", [tavern] = "sewers", [underbelly] = "sewers" }

local function city(step)
    step.level = "city"
    step.floors = below
    for _, room in ipairs({ sewer, tavern }) do
        step.way[room] = "Oltre il ponte, a destra, canale a est"
        step.path[room] = {
            0.175,
            0.18,
            0.302,
            0.169,
            0.391,
            0.336,
            0.45,
            0.357,
            0.509,
            0.38,
            0.546,
            0.451,
            0.574,
            0.547,
            0.623,
            0.668,
            0.676,
            0.753,
        }
    end
    step.way[underbelly] = "Canale a est: in fondo sali in città"
    step.path[underbelly] = { 0.563, 0.474, 0.574, 0.547, 0.623, 0.668, 0.676, 0.753 }
    return step
end

addon.DungeonWalkData.cityOfDalaran = {
    known = {
        sewer,
        tavern,
        underbelly,
        streets,
        hold,
        square,
        renewal,
        exchange,
        citadel,
        atrium,
    },
    steps = {
        {
            id = "atrexis",
            title = "Atrexis the Grave Knight",
            level = "sewers",
            bosses = { { 247126, 3311, name = "Atrexis the Grave Knight" } },
            quests = { { 96986, "sconfiggi Atrexis" } },
            rooms = { underbelly },
            way = { "Oltre il ponte, a destra nei tubi" },
            path = { { 0.126, 0.17, 0.302, 0.169, 0.391, 0.336, 0.45, 0.357, 0.509, 0.38, 0.544, 0.413 } },
            tip = "È nel cerchio rituale al centro: prima liberate attorno.",
        },
        {
            id = "lyn",
            title = "Lyn the Ignored",
            level = "sewers",
            optional = true,
            aside = "Lyn: serve il Tome of Dalaran",
            during = { "anomaly" },
            bosses = { { 247032, 3310, name = "Lyn the Ignored" } },
            way = { "Dritto, fino alla stanza in fondo" },
            path = { { 0.566, 0.345, 0.641, 0.355, 0.712, 0.373, 0.746, 0.33, 0.787, 0.368, 0.852, 0.366 } },
            tip = "Si evoca usando il Tome of Dalaran nel cerchio della stanza.",
        },
        city({
            id = "anomaly",
            title = "Arcane Anomaly",
            bosses = { { 245999, 3298, name = "Arcane Anomaly" } },
            quests = { { 96988, "6 Cracked Sentry Core, dalle sentinelle in città" } },
            way = { "Usciti in città, a destra: la piazzola" },
            path = { { 0.657, 0.791, 0.588, 0.82, 0.539, 0.86 } },
        }),
        city({
            id = "devourer",
            title = "Mana Devourer",
            bosses = { { 246008, 3300, name = "Mana Devourer" } },
            rooms = { hold },
            way = { "A ovest, davanti alla Violet Hold" },
            path = { { 0.5, 0.872, 0.461, 0.802, 0.392, 0.771, 0.314, 0.771 } },
            tip = "Liberate prima tutta l'area: chi resta vivo si unisce a lui.",
        }),
        city({
            id = "ancient",
            title = "Fel Ancient",
            bosses = { { 246003, 3299, name = "Fel Ancient" } },
            rooms = { square },
            way = { "Piazza al centro: parla con il mago" },
            path = { { 0.314, 0.771, 0.359, 0.733, 0.402, 0.721, 0.435, 0.686, 0.427, 0.634, 0.457, 0.605 } },
            tip = "Il mago è Magus Fansy Goodbringer: abbassa lui la barriera.",
        }),
        city({
            id = "enigma",
            title = "Arcanic Enigma",
            bosses = { { 246016, 3301, name = "Arcanic Enigma" } },
            rooms = { renewal },
            way = {
                "A est della piazza",
                [exchange] = "A sud-est, angolo del giardino",
            },
            path = {
                { 0.5, 0.552, 0.529, 0.507, 0.653, 0.503, 0.68, 0.459, 0.755, 0.465, 0.784, 0.494 },
                [exchange] = { 0.68, 0.419, 0.68, 0.459, 0.755, 0.465, 0.784, 0.494 },
            },
        }),
        city({
            id = "sentinel",
            title = "Unstable Sentinel",
            bosses = { { 246017, 3302, name = "Unstable Sentinel" } },
            rooms = { exchange },
            way = {
                "A nord-est della piazza, fra le botteghe",
                [renewal] = "Torna a ovest, poi a nord",
            },
            path = {
                { 0.5, 0.552, 0.529, 0.507, 0.653, 0.503, 0.68, 0.459, 0.68, 0.424 },
                [renewal] = { 0.784, 0.488, 0.755, 0.465, 0.68, 0.459, 0.68, 0.424 },
            },
            tip = "Uccidete gli Angry Tome prima di tirarla.",
        }),
        city({
            id = "tome",
            title = "The Founding of Dalaran",
            needs = { 96987 },
            bosses = { { "tome", item = 275996 } },
            way = { "Atrium of Fortune: libro in fondo" },
            path = { { 0.657, 0.407, 0.608, 0.421, 0.549, 0.43, 0.461, 0.403, 0.373, 0.372, 0.314, 0.349 } },
            tip = "È fra gli scaffali. Si consegna a Rexxie, all'entrata delle fogne.",
        }),
        city({
            id = "shade",
            title = "Shade of the Archmage",
            bosses = { { 246020, 3303, name = "Shade of the Archmage" } },
            quests = {
                { 96984, "prendi l'Arcane Mote" },
            },
            way = {
                "A nord: scalinata della Violet Citadel",
                [citadel] = "Archmage Modera apre il portale",
            },
            path = {
                { 0.657, 0.407, 0.608, 0.421, 0.549, 0.43, 0.461, 0.403, 0.463, 0.337, 0.471, 0.233 },
            },
            tip = "Nella sala del boss nessuno deve uscire: si azzera.",
        }),
    },
    floors = { { "sewers", "Fogne" }, { "city", "Città" } },
    levels = {
        sewers = {
            ground = "water",
            height = 290,
            room = underbelly,
            shapes = {
                { "wall", 0.195, 0.176, 170, 32, "path" },
                { "wall", 0.655, 0.718, 130, 34, "path" },
                { "wall", 0.747, 0.376, 200, 36, "path" },
                { "area", 0.385, 0.315, 130, 100, "stone" },
                { "area", 0.583, 0.425, 190, 150, "stone" },
                { "area", 0.886, 0.345, 84, 84, "stone" },
                { "ring", 0.569, 0.423, 100, 100, "gold" },
            },
            tokens = {
                { "door", 0.085, 0.171, text = "Entrata" },
                { 247126, 0.569, 0.423 },
                { 247032, 0.885, 0.341 },
                { "stairs", 0.71, 0.795, text = "In città" },
            },
            rooms = {
                [sewer] = { 0.195, 0.176, 180, 60 },
                [tavern] = { 0.385, 0.315, 146, 116 },
                [underbelly] = { 0.583, 0.425, 206, 166 },
            },
        },
        city = {
            ground = "temple",
            height = 350,
            shapes = {
                { "wall", 0.461, 0.337, 34, 90, "path" },
                { "wall", 0.569, 0.424, 130, 28, "path" },
                { "wall", 0.68, 0.442, 34, 50, "path" },
                { "wall", 0.608, 0.503, 130, 28, "path" },
                { "wall", 0.431, 0.686, 34, 90, "path" },
                { "wall", 0.412, 0.779, 110, 30, "path" },
                { "wall", 0.569, 0.808, 110, 40, "path" },
                { "area", 0.476, 0.174, 130, 90, "stone" },
                { "area", 0.267, 0.336, 90, 70, "stone" },
                { "area", 0.686, 0.384, 90, 60, "stone" },
                { "area", 0.804, 0.512, 84, 66, "stone" },
                { "area", 0.488, 0.562, 96, 80, "stone" },
                { "area", 0.255, 0.785, 110, 90, "stone" },
                { "area", 0.514, 0.901, 90, 64, "stone" },
            },
            tokens = {
                { "watch", 0.267, 0.336, text = "Libro", task = "tome" },
                { "stairs", 0.696, 0.785, text = "Fogne" },
                { 245999, 0.514, 0.895 },
                { 246008, 0.255, 0.773 },
                { 246003, 0.488, 0.562 },
                { 246016, 0.804, 0.506 },
                { 246017, 0.686, 0.378 },
                { 246020, 0.476, 0.151 },
            },
            rooms = {
                [hold] = { 0.255, 0.785, 126, 104 },
                [square] = { 0.488, 0.562, 110, 94 },
                [renewal] = { 0.804, 0.512, 98, 80 },
                [exchange] = { 0.686, 0.384, 104, 74 },
                [citadel] = { 0.476, 0.174, 146, 104 },
                [atrium] = { 0.267, 0.336, 104, 84 },
            },
        },
    },
}
