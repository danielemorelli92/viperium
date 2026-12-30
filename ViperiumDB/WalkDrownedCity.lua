local _, addon = ...
-- The way through The Drowned City for the window that follows the group. Format
-- in WalkSunkenTemple.lua. North is up. Every part has a room name; the pearls
-- are clicked, and being beyond the barrier proves both.
local hollow, shrine, archives = "Sunken Hollow", "Flooded Shrine", "Deep Archives"
local altar, theater, dais = "Altar of the Serpent", "Eternal Amphitheater", "Abyssal Dais"
local byzal = "Ataal'Byzal"

-- The maps are floor plans in the pixels of the client's own maps (uiMapID 1029701,
-- and 1029702 under water), and
-- the ways are in the same pixels (DungeonPlans in GuideContents.lua).
local drawing, map = addon.DungeonPlans.drawing, addon.DungeonPlans.map

-- Points of a path one after the other.
local function join(...)
    local path = {}
    for _, points in ipairs({ ... }) do
        for _, value in ipairs(points) do
            path[#path + 1] = value
        end
    end
    return path
end

local city = drawing({ 150, 120, 765, 500 }, "water", {
    { 34, 852, 344, 800, 305, 765, 294, 742, 305, 730, 340, 722, 370, room = hollow },
    { 34, 852, 344, room = hollow },
    { 34, 722, 370, room = hollow },
    { 18, 722, 374, 690, 363, 664, 363, room = shrine },
    { 26, 664, 285, 664, 408, room = shrine },
    { 18, 664, 398, 612, 412, room = shrine },
    { 38, 610, 420, 610, 290, 585, 262, room = shrine },
    { 28, 625, 419, 465, 419, 440, 395, 440, 310, 470, 285, 500, 268, room = shrine },
    { 66, 520, 255, 580, 255, room = altar },
    { 34, 560, 240, 560, 160, room = altar },
    { 60, 560, 172, room = altar },
    { 18, 554, 425, 554, 510, room = archives },
    { 46, 556, 514, room = archives },
    { 24, 492, 530, 556, 530, room = archives },
    { 13, 513, 530, 513, 495, room = archives },
    { 52, 515, 442, 515, 495, room = archives },
    { 10, 531, 446, 531, 425, room = archives },
    { 34, 565, 553, 607, 553, room = archives },
    { 24, 570, 553, 602, 553, tint = "water", over = true },
    { 14, 440, 356, 300, 356, room = theater },
    { 50, 326, 356, 374, 356, room = theater },
    { 56, 240, 357, 305, 357, room = theater },
    { 34, 240, 357, 190, 357, room = dais },
    { 48, 190, 356, room = dais },
}, {
    { "door", 848, 342, text = "Entrata" },
    { 258905, 721, 372, text = "Zul'Alai" },
    { "watch", 650, 402, text = "Tavola 1", number = 1 },
    { 258924, 515, 488, text = "Var'Taka" },
    { "watch", 500, 428, text = "", task = "pearlSouth", color = "safe" },
    { "stairs", 586, 552, text = "Sott'acqua" },
    { 260042, 532, 262, text = "Dreadrise" },
    { "watch", 566, 176, text = "", task = "pearlNorth", color = "safe" },
    { "door", 411, 356, text = "Barriera" },
    { 260202, 288, 356, text = "Marrow" },
    { 260243, 190, 355, text = "Min'loth" },
})

-- The flooded halls: from the alley of the nagas up to the pool in the middle. The drawn
-- map is turned by 52 degrees: here the north is at the top.
local pool = drawing({ 385, 3, 370, 649 }, "water", {
    { 34, 520, 621, 575, 538, room = byzal },
    { 165, 585, 539, 535, 335, room = byzal },
    { 24, 517, 355, 504, 286, room = byzal },
    { 90, 444, 277, 592, 246, room = byzal },
    { 42, 468, 220, 431, 38, room = byzal },
    { 20, 565, 215, 543, 163, room = byzal },
    { 58, 537, 145, room = byzal },
    { 24, 579, 247, 628, 230, room = byzal },
    { 102, 649, 222, room = byzal },
    { 13, 518, 503, 634, 476, tint = "dark", over = true },
    { 13, 503, 446, 617, 418, tint = "dark", over = true },
    { 13, 488, 387, 604, 361, tint = "dark", over = true },
}, {
    { "stairs", 525, 613, text = "Vicolo dei naga" },
    { "stairs", 435, 50, text = "Vasca centrale" },
    { 263886, 648, 222, text = "Primeval Elemental" },
})

-- From Zul'Alai down to the square, and left to the nagas.
local toPlaza = { 720, 372, 690, 363, 664, 363, 664, 398, 608, 413 }
local toVartaka = { 608, 413, 556, 424, 553, 505, 540, 530, 513, 530, 513, 480 }

addon.DungeonWalkData.drownedCity = {
    known = { hollow, shrine, archives, altar, theater, dais, byzal },
    steps = {
        {
            id = "zulalai",
            title = "Zul'Alai",
            level = "city",
            bosses = { { 258905, 3474, name = "Zul'Alai" } },
            tip = "Al 30% si infuria e si cura: tenete per lui i colpi più forti.",
            rooms = { hollow },
            way = { "Avanza nella grotta, poi in cima" },
            path = { { 847, 342, 800, 305, 765, 294, 742, 305, 730, 340, 720, 372 } },
        },
        {
            id = "vartaka",
            title = "Var'Taka",
            level = "city",
            floors = { [byzal] = "pool" },
            bosses = { { 258924, 3475, name = "Var'Taka" } },
            quests = {
                { 95775, "tavola 1 al teschio di troll, la 2 dietro Var'Taka" },
                { 95776, "Var'Taka è il bersaglio" },
            },
            tip = "Non cadete nella vasca centrale: lo squalo Zin'aka è di livello 45.",
            rooms = { archives },
            way = {
                "Giù per le scale, poi sempre a sinistra",
                [hollow] = "Giù per le scale, poi sempre a sinistra",
                [shrine] = "Primo vicolo a sinistra, poi le scale",
                [altar] = "Alla piazza, poi il vicolo a sud",
                [byzal] = "Riemergi, poi le scale lì accanto",
            },
            path = {
                join(toPlaza, toVartaka),
                [hollow] = join(toPlaza, toVartaka),
                [shrine] = toVartaka,
                [altar] = {
                    546,
                    241,
                    585,
                    265,
                    608,
                    300,
                    608,
                    400,
                    556,
                    424,
                    553,
                    505,
                    540,
                    530,
                    513,
                    530,
                    513,
                    480,
                },
                [byzal] = {
                    649,
                    222,
                    584,
                    240,
                    514,
                    299,
                    517,
                    350,
                    578,
                    337,
                    607,
                    341,
                    642,
                    450,
                    651,
                    496,
                    564,
                    542,
                    523,
                    617,
                },
            },
        },
        {
            id = "elemental",
            title = "Primeval Elemental",
            level = "pool",
            optional = true,
            during = { "vartaka", "pearlSouth", "dreadrise" },
            aside = "Primeval Elemental: sott'acqua",
            bosses = { { 263886, 3511, name = "Primeval Elemental" } },
            tip = "Per farlo comparire uccidete tutti gli Undying Offering. Serve respirare sott'acqua.",
            rooms = { byzal },
            way = { "In fondo al vicolo, tuffati a sinistra" },
            path = {
                {
                    523,
                    617,
                    564,
                    542,
                    651,
                    496,
                    642,
                    450,
                    607,
                    341,
                    578,
                    337,
                    517,
                    350,
                    514,
                    299,
                    584,
                    240,
                    649,
                    222,
                },
            },
        },
        {
            id = "pearlSouth",
            title = "La perla di Var'Taka",
            level = "city",
            over = { theater, dais },
            bosses = { { "pearlSouth" } },
            quests = {
                { 95775, "tavola 2, dietro Var'Taka" },
            },
            rooms = { archives },
            way = { "Clicca la perla dietro Var'Taka", [archives] = "Clicca la perla dietro Var'Taka" },
            path = { { 513, 530, 513, 480, 500, 455 } },
        },
        {
            id = "dreadrise",
            title = "Captain Dreadrise",
            level = "city",
            floors = { [byzal] = "pool" },
            bosses = { { 260042, 3476, name = "Captain Dreadrise" } },
            quests = {
                { 95791, "Dreadrise e 3 Saltseer Coroner, attorno alla nave" },
                { 95789, "10 Voodoo-Infused Artifact dai pirati, qui" },
                { 95775, "tavola 3, nella bocca del serpente di pietra" },
            },
            tip = "Non colpite i cristalli instabili: esplodono e spingono via.",
            rooms = { altar },
            way = {
                "Alla piazza, poi dai pirati a nord",
                [archives] = "Salta giù a destra, gira a ovest",
                [shrine] = "Costeggia la vasca, poi a nord",
                [hollow] = "Alla piazza, poi dai pirati a nord",
                [byzal] = "Riemergi, poi dai pirati a nord",
            },
            path = {
                { 608, 410, 608, 300, 585, 265, 546, 241 },
                [archives] = {
                    513,
                    470,
                    531,
                    445,
                    520,
                    420,
                    465,
                    418,
                    440,
                    395,
                    440,
                    312,
                    470,
                    288,
                    546,
                    241,
                },
                [hollow] = join(toPlaza, { 608, 400, 608, 300, 585, 265, 546, 241 }),
                [byzal] = { 649, 222, 584, 240, 492, 244, 457, 167, 434, 46 },
            },
        },
        {
            id = "pearlNorth",
            title = "La perla dei pirati",
            level = "city",
            over = { theater, dais },
            bosses = { { "pearlNorth" } },
            quests = {
                { 95775, "tavola 3, nella bocca del serpente di pietra" },
            },
            rooms = { altar },
            way = {
                "Clicca la perla sotto la nave arenata",
                [altar] = "Clicca la perla sotto la nave arenata",
            },
            path = { { 546, 241, 560, 215 } },
        },
        {
            id = "marrow",
            title = "Deathless Marrow",
            level = "city",
            bosses = { { 260202, 3478, name = "Deathless Marrow" } },
            quests = {
                { 96774, "prendi l'Ancient Gurubashi Idol" },
            },
            tip = "Barriera ancora su? Manca una delle due perle: Var'Taka o la nave dei pirati.",
            rooms = { theater },
            way = {
                "A ovest: la barriera è caduta",
                [altar] = "Alla piazza, poi a ovest",
                [shrine] = "A ovest: la barriera è caduta",
                [archives] = "Alla piazza, poi a ovest",
            },
            path = {
                { 440, 356, 272, 357 },
                [altar] = { 546, 241, 470, 288, 440, 312, 440, 356, 272, 357 },
                [shrine] = { 465, 418, 440, 395, 440, 356, 272, 357 },
                [archives] = { 513, 470, 531, 445, 520, 420, 465, 418, 440, 395, 440, 356, 272, 357 },
            },
        },
        {
            id = "minloth",
            title = "Min'loth the Serpent",
            level = "city",
            bosses = { { 260243, 3479, name = "Min'loth the Serpent" } },
            quests = {
                { 95775, "tavola 4, dietro Min'loth" },
            },
            tip = "A vita zero torna intero e diventa un serpente: tenete mana per la seconda fase.",
            rooms = { dais },
            way = { "Sempre dritto a ovest", [theater] = "Sempre dritto a ovest" },
            path = { { 440, 356, 205, 356 }, [theater] = { 272, 357, 205, 356 } },
        },
    },
    floors = { { "city", "Città" }, { "pool", "Sott'acqua" } },
    levels = { city = map(city), pool = map(pool, byzal) },
    -- After a wipe: the dive at the end of the alley.
    back = {
        roads = { { "city", { 553, 505, 575, 550, 586, 552 } } },
        links = { { "city", 586, 552, "pool", 523, 617 } },
    },
}

addon.DungeonPlans.place(addon.DungeonWalkData.drownedCity)
