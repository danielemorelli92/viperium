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

-- The flooded halls: from the alley of the nagas up to the pool in the middle.
local pool = drawing({ 190, 50, 640, 545 }, "water", {
    { 34, 280, 514, 380, 506, room = byzal },
    { 165, 385, 515, 515, 350, room = byzal },
    { 24, 488, 348, 535, 295, room = byzal },
    { 90, 505, 242, 620, 340, room = byzal },
    { 42, 565, 226, 685, 85, room = byzal },
    { 20, 628, 300, 655, 250, room = byzal },
    { 58, 666, 234, room = byzal },
    { 24, 612, 330, 655, 358, room = byzal },
    { 102, 674, 370, room = byzal },
    { 13, 372, 440, 465, 515, tint = "dark", over = true },
    { 13, 408, 393, 500, 465, tint = "dark", over = true },
    { 13, 445, 345, 537, 420, tint = "dark", over = true },
}, {
    { "stairs", 290, 513, text = "Vicolo dei naga" },
    { "stairs", 678, 95, text = "Vasca centrale" },
    { 263886, 674, 369, text = "Primeval Elemental" },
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
                    674,
                    370,
                    620,
                    330,
                    530,
                    311,
                    492,
                    345,
                    540,
                    385,
                    555,
                    410,
                    490,
                    505,
                    460,
                    540,
                    370,
                    500,
                    286,
                    514,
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
                    286,
                    514,
                    370,
                    500,
                    460,
                    540,
                    490,
                    505,
                    555,
                    410,
                    540,
                    385,
                    492,
                    345,
                    530,
                    311,
                    620,
                    330,
                    674,
                    370,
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
                [byzal] = { 674, 370, 620, 330, 560, 260, 600, 185, 681, 92 },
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
        links = { { "city", 586, 552, "pool", 286, 514 } },
    },
}

addon.DungeonPlans.place(addon.DungeonWalkData.drownedCity)
