local _, addon = ...
-- The way through the Ruins of Lordaeron for the window that follows the group.
-- Format in WalkSunkenTemple.lua.
--
-- The map is a floor plan in pixels of a full map of 1002 x 668 (DungeonPlans in
-- GuideContents.lua), and so are the ways. The client has no map of this dungeon:
-- where the measures come from is in REFERENCES.md.
--
-- The way is a ring around the palace, from the north-east clockwise. The names
-- of the rooms are those of the client's building data, none seen in the game
-- yet. "Lordamere Overlook" begins at The Baron and goes on past Viktor's
-- house: it does not tell where the group is. North is up.
local alley, overlook = "King's Alley", "Lordamere Overlook"
local market, graveyard = "Market Street", "Lordaeron Graveyard"

local Plans = addon.DungeonPlans

addon.DungeonWalkData.ruinsOfLordaeron = {
    known = { alley, overlook, market, graveyard },
    ending = "Ora può apparire il Lordaeron Captain, un raro: guardate a ovest, in Market Street.",
    steps = {
        {
            id = "witherfang",
            title = "Witherfang",
            level = "ruins",
            bosses = { { 250483, 3353, name = "Witherfang" } },
            quests = {
                { 95216, "prendi la Highly Toxic Strain" },
                { 92421, "25 Intact Limbs, dai non morti di tutto il dungeon" },
            },
            rooms = { alley },
            way = { "Giù per le scale, a est" },
            path = { { 612, 145, 630, 150, 633, 170, 645, 168, 648, 148, 702, 150, 703, 246 } },
        },
        {
            id = "baron",
            title = "The Baron",
            level = "ruins",
            bosses = { { 250660, 3355, name = "The Baron" } },
            way = { "A sud lungo il muro, poi a ovest" },
            path = { { 704, 282, 704, 366, 662, 370, 645, 400, 620, 440, 600, 460 } },
            tip = "La Abominable Head che lascia dà una missione: raccoglietela.",
        },
        {
            id = "viktor",
            title = "Viktor the Vile",
            level = "ruins",
            bosses = { { 256035, 3411, name = "Viktor the Vile" } },
            way = {
                "Oltre il muretto a ovest, casa bruciata",
                [market] = "Torna a sud, nella casa bruciata",
                [graveyard] = "Esci, poi a ovest: casa bruciata",
            },
            path = {
                { 588, 466, 565, 456, 490, 462, 450, 457, 424, 440, 418, 432, 390, 431 },
                [market] = { 410, 345, 418, 390, 418, 432, 390, 431 },
                [graveyard] = {
                    464,
                    408,
                    457,
                    380,
                    450,
                    320,
                    440,
                    293,
                    418,
                    289,
                    410,
                    345,
                    418,
                    390,
                    418,
                    432,
                    390,
                    431,
                },
            },
            tip = "Accendi il fuoco nel camino: cinque ondate, poi arriva lui.",
        },
        {
            id = "abandoned",
            title = "The Abandoned",
            level = "ruins",
            bosses = { { 250631, 3357, name = "The Abandoned" } },
            rooms = { market },
            way = { "A nord: statua dagli occhi accesi" },
            path = { { 384, 430, 418, 430, 418, 390, 411, 358 } },
            tip = "Avvicinarsi alla statua fa partire tre ondate, poi arriva lui.",
        },
        {
            id = "bjork",
            title = "Bjork",
            level = "ruins",
            bosses = { { 256097, 3412, name = "Bjork" } },
            quests = { { 95204, "tieni lo stemma fino alla consegna" } },
            rooms = { market },
            way = {
                "Dalla statua a nord",
                [market] = "Scale in fondo, a destra, poi finestra",
            },
            path = { { 410, 340, 412, 297, 418, 282, 420, 268, 411, 252, 405, 240 } },
            tip = "Crest of Lordaeron: cercalo nelle torri e sui muri, qui e alla statua.",
        },
        {
            id = "rathmael",
            title = "Rath'mael",
            level = "ruins",
            bosses = { { 250657, 3354, name = "Rath'mael" } },
            quests = {
                { 92422, "sconfiggi Rath'mael" },
                { 92401, "Edward è a ovest nel cimitero, vicino a una lapide" },
            },
            rooms = { graveyard },
            way = {
                "Dentro il recinto: si entra da nord",
                [market] = "A est, poi giù nel cimitero",
            },
            path = { { 404, 236, 411, 252, 420, 268, 418, 285, 440, 293, 450, 320, 457, 380, 463, 400 } },
        },
    },
    levels = {
        ruins = Plans.map(Plans.drawing({ 278, 88, 500, 516 }, "stone", {
            -- The palace, and the walls around the city.
            { 92, 527, 215, 527, 320, tint = "hall" },
            { 124, 527, 330, tint = "hall" },
            {
                9,
                527,
                95,
                447,
                95,
                380,
                104,
                307,
                113,
                307,
                250,
                312,
                330,
                318,
                400,
                334,
                465,
                380,
                520,
                430,
                565,
                495,
                592,
                555,
                592,
                618,
                566,
                672,
                522,
                716,
                468,
                734,
                400,
                742,
                330,
                746,
                250,
                748,
                115,
                680,
                105,
                607,
                92,
                527,
                95,
                tint = "path",
            },
            { 18, 612, 145, 630, 150, 633, 170, 645, 168, 648, 148, 704, 150 },
            { 42, 704, 134, 704, 384, room = alley },
            { 24, 704, 366, 662, 370, 645, 400, 620, 440, 596, 464 },
            { 14, 704, 380, 700, 455, 662, 518, 612, 545, 552, 560, 522, 545, 510, 500, 494, 464 },
            { 42, 592, 466, room = overlook },
            { 28, 592, 466, 565, 456, 490, 462, 450, 457, 424, 440, room = overlook },
            { 20, 424, 442, 418, 430, 380, 431 },
            { 40, 374, 431 },
            { 34, 418, 432, 418, 390, 410, 345, 412, 297, 418, 280, room = market },
            { 34, 418, 282, 420, 268, 411, 252, 404, 236, room = market },
            { 46, 403, 232, room = market },
            { 20, 405, 226, 403, 190, 378, 158, 347, 152, 345, 300, 345, 430, 376, 431, room = market },
            { 14, 418, 289, 440, 293, 450, 320, 457, 382 },
            { 56, 464, 406, room = graveyard },
        }, {
            { "door", 614, 146, text = "Entrata" },
            { 250483, 704, 264 },
            { 250660, 592, 466 },
            { 256035, 372, 432 },
            { 250631, 408, 346 },
            { 256097, 403, 232 },
            { 250657, 468, 402 },
        })),
    },
}
Plans.place(addon.DungeonWalkData.ruinsOfLordaeron)
