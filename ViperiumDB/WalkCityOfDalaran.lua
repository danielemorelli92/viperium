local _, addon = ...
-- The way through the City of Dalaran for the window that follows the group.
-- Format in WalkSunkenTemple.lua.
--
-- Two maps, the sewers and the city, both with north up: floor plans in yards
-- (DungeonPlans in GuideContents.lua), each from its own corner in the north-west,
-- and so are the ways. The client has no map of this dungeon: where the measures come
-- from is in REFERENCES.md. The names of the rooms are those of the client's building
-- data, none seen in the game yet. In the city the order is free: the room puts
-- its boss in front. Krasus' Landing has no name of its own.
local sewer, tavern, underbelly = "Sewer", "Cantrips & Crows", "The Underbelly"
local streets, hold, square = "Dalaran", "The Violet Hold", "Runeweaver Square"
local renewal, exchange = "Path of Renewal", "Magus Commerce Exchange"
local citadel, atrium = "The Violet Citadel", "The Atrium of Fortune"
local Plans = addon.DungeonPlans

-- For the steps of the city: a group that comes back after a death crosses the
-- sewers again.
local below = { [sewer] = "sewers", [tavern] = "sewers", [underbelly] = "sewers" }

local function city(step)
    step.level = "city"
    step.floors = below
    for _, room in ipairs({ sewer, tavern }) do
        step.way[room] = "Oltre l'Underbelly, tubo a sud-est"
        step.path[room] = {
            27,
            102,
            140,
            131,
            141,
            148,
            175,
            182,
            203,
            197,
            238,
            202,
            242,
            230,
            258,
            256,
            275,
            290,
            300,
            316,
            313,
            338,
        }
    end
    step.way[underbelly] = "Il tubo a sud-est sale in città"
    step.path[underbelly] = { 262, 236, 258, 256, 275, 290, 300, 316, 313, 338 }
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
            path = { { 27, 102, 140, 131, 141, 148, 175, 182, 203, 197, 238, 202, 242, 230, 254, 231 } },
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
            way = { "A est dei cerchi, nella stanza in fondo" },
            path = { { 266, 226, 268, 210, 296, 217, 330, 235, 358, 235, 405, 243, 430, 249 } },
            tip = "Si evoca usando il Tome of Dalaran nel cerchio della stanza.",
        },
        city({
            id = "anomaly",
            title = "Arcane Anomaly",
            bosses = { { 245999, 3298, name = "Arcane Anomaly" } },
            quests = { { 96988, "6 Cracked Sentry Core, dalle sentinelle in città" } },
            way = { "Usciti in città, a destra: la piazzola" },
            path = { { 617, 565, 630, 575, 634, 592, 628, 606 } },
        }),
        city({
            id = "devourer",
            title = "Mana Devourer",
            bosses = { { 246008, 3300, name = "Mana Devourer" } },
            rooms = { hold },
            way = { "A ovest, davanti alla Violet Hold" },
            path = { { 616, 614, 582, 592, 576, 575, 545, 582, 522, 594, 504, 602 } },
            tip = "Liberate prima tutta l'area: chi resta vivo si unisce a lui.",
        }),
        city({
            id = "ancient",
            title = "Fel Ancient",
            bosses = { { 246003, 3299, name = "Fel Ancient" } },
            rooms = { square },
            way = { "Piazza al centro: parla con il mago" },
            path = { { 504, 602, 522, 594, 524, 570, 538, 558, 545, 535, 531, 508, 534, 478, 539, 466 } },
            tip = "Il mago è Magus Fansy Goodbringer: abbassa lui la barriera.",
        }),
        city({
            id = "enigma",
            title = "Arcanic Enigma",
            bosses = { { 246016, 3301, name = "Arcanic Enigma" } },
            rooms = { renewal },
            way = {
                "A nord-est della piazza",
                [exchange] = "Avanti a est, angolo del giardino",
            },
            path = {
                { 540, 456, 545, 430, 560, 408, 600, 393, 602, 360, 614, 362, 638, 350, 654, 360 },
                [exchange] = { 588, 340, 602, 360, 614, 362, 638, 350, 654, 360 },
            },
        }),
        city({
            id = "sentinel",
            title = "Unstable Sentinel",
            bosses = { { 246017, 3302, name = "Unstable Sentinel" } },
            rooms = { exchange },
            way = {
                "A nord della piazza, fra le botteghe",
                [renewal] = "Torna a ovest, fra le botteghe",
            },
            path = {
                { 540, 456, 545, 430, 560, 408, 600, 393, 602, 360, 590, 344 },
                [renewal] = { 662, 364, 638, 350, 614, 362, 602, 360, 590, 344 },
            },
            tip = "Uccidete gli Angry Tome prima di tirarla.",
        }),
        city({
            id = "tome",
            title = "The Founding of Dalaran",
            needs = { 96987 },
            bosses = { { "tome", item = 275996 } },
            way = { "A ovest, Atrium of Fortune: in fondo" },
            path = { { 588, 338, 576, 354, 555, 372, 520, 378, 480, 386, 440, 392, 414, 394 } },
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
                "A ovest, poi su per la scalinata a nord",
                [citadel] = "Archmage Modera apre il portale",
            },
            path = { { 588, 338, 576, 354, 555, 372, 520, 378, 490, 383, 480, 355, 452, 285 } },
            tip = "Nella sala del boss nessuno deve uscire: si azzera.",
        }),
    },
    floors = { { "sewers", "Fogne" }, { "city", "Città" } },
    levels = {
        sewers = Plans.map(
            Plans.drawing({ 5, 55, 488, 325 }, "water", {
                { 14, 25, 101, 188, 144, room = sewer },
                { 10, 139, 128, 141, 150, room = sewer },
                { 44, 130, 163, 178, 178, room = tavern },
                { 36, 166, 172, 173, 222, room = tavern },
                { 54, 168, 216, 172, 276, room = tavern },
                { 14, 172, 178, 204, 196, room = tavern },
                { 28, 216, 148, 216, 302 },
                { 32, 195, 302, 195, 336 },
                { 13, 226, 156, 229, 122, 212, 98, 190, 78 },
                { 70, 277, 128, 272, 215, 262, 302, room = underbelly },
                { 36, 285, 290, 292, 318, room = underbelly },
                { 36, 273, 188, tint = "hall", over = true },
                { 36, 265, 233, tint = "hall", over = true },
                { 36, 254, 277, tint = "hall", over = true },
                { 12, 206, 197, 246, 202 },
                { 12, 294, 217, 326, 232 },
                { 40, 334, 158, 330, 280 },
                { 14, 292, 306, 314, 346 },
                { 12, 346, 235, 358, 235, 412, 244 },
                { 58, 440, 250 },
            }, {
                { "door", 27, 102, text = "Entrata" },
                { 247126, 265, 233 },
                { 247032, 440, 250 },
                { "stairs", 316, 338, text = "In città" },
            }),
            underbelly
        ),
        city = Plans.map(Plans.drawing({ 285, 172, 480, 505 }, "temple", {
            { 76, 475, 688, tint = "hall" },
            { 14, 618, 564, 632, 576, 634, 600 },
            { 56, 627, 620 },
            { 18, 612, 613, 582, 592, 576, 575, 545, 582 },
            { 92, 466, 588, 544, 610, room = hold },
            { 26, 474, 594, tint = "water", over = true },
            { 28, 536, 616, tint = "water", over = true },
            { 16, 523, 578, 524, 568, 538, 556, 545, 535 },
            -- The square: a ring of streets around its houses and the way through them.
            {
                22,
                478,
                515,
                480,
                425,
                520,
                390,
                604,
                393,
                598,
                470,
                578,
                522,
                520,
                526,
                478,
                515,
                room = square,
            },
            { 18, 545, 535, 531, 508, 534, 478, 540, 456, 545, 430, 560, 408, 575, 398, room = square },
            { 44, 540, 456, room = square },
            { 20, 602, 396, 602, 360, 588, 340, 576, 354, 555, 372, 520, 378, 488, 384, room = exchange },
            { 44, 588, 336, room = exchange },
            { 15, 602, 360, 614, 362, 638, 350, 654, 360, room = renewal },
            { 44, 662, 364, room = renewal },
            { 16, 492, 386, 480, 355, 470, 330, room = citadel },
            { 156, 455, 262, room = citadel },
            { 16, 490, 384, 430, 393 },
            { 44, 398, 395, 436, 395, room = atrium },
            { 76, 373, 386, tint = "hall" },
            { 20, 478, 490, 430, 490 },
        }, {
            { "watch", 408, 394, text = "Libro", task = "tome" },
            { "stairs", 640, 556, text = "Fogne" },
            { 245999, 627, 622 },
            { 246008, 494, 604 },
            { 246003, 540, 458 },
            { 246016, 668, 366 },
            { 246017, 586, 334 },
            { 246020, 446, 262 },
        })),
    },
}
Plans.place(addon.DungeonWalkData.cityOfDalaran)
