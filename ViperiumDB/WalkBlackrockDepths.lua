local _, addon = ...
-- The ways through Blackrock Depths for the window that follows the group.
-- Format in WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The rooms are the names of the client's building data; none was seen in the
-- game yet. "Shadowforge City" stands for more places on both floors, so no step
-- goes by it alone.
local maps = addon.BlackrockDepthsMaps
addon.BlackrockDepthsMaps = nil

local block, law, ring = "Detention Block", "Halls of the Law", "Ring of the Law"
local road, crafting = "Dark Iron Highway", "Hall of Crafting"
local east, west = "East Garrison", "West Garrison"
local shrine, domicile, town = "Shrine of Thaurissan", "The Domicile", "Shadowforge City"
local vault, workshop, tavern = "The Black Vault", "The Manufactory", "The Grim Guzzler"
local chamber, foundry, tomb = "Chamber of Enchantment", "Mold Foundry", "Summoners' Tomb"
local bridge, lyceum = "The Molten Bridge", "The Lyceum"
local hall, seat = "The Iron Hall", "The Imperial Seat"

-- The ways are in pixels of the floor, as the maps; each belongs to the map of its
-- room (`floors`) or of the step.
local path = addon.DungeonPlans.path

local function map(drawing, room)
    return setmetatable({ rooms = {}, room = room }, { __index = drawing })
end

-- From the portal through the two gates to the door of the garrison.
local gates = {
    330,
    524,
    344,
    519,
    360,
    512,
    364,
    500,
    357,
    480,
    353,
    455,
    356,
    434,
    372,
    432,
    396,
    440,
    424,
    462,
    446,
    468,
    463,
    450,
    460,
    430,
}

-- From the big room to the south entrance of the arena.
local toRing = { 440, 490, 484, 484, 514, 478, 513, 446 }

-- From the garrison along the ring of the spectators, out of it in the east and over
-- the bridge to the Domicile.
local toDomicile = {
    438,
    601,
    476,
    600,
    480,
    584,
    492,
    573,
    507,
    569,
    522,
    573,
    534,
    584,
    538,
    600,
    570,
    601,
    569,
    560,
    563,
    498,
    556,
    470,
}

-- Before that, from the floor of the arena: out by the west gate and up the ramp.
local upToRing = { 507, 600, 438, 601 }

-- And from there to the stairs down to Fineous.
local toStairs = { 556, 470, 548, 448, 555, 429, 574, 427, 590, 412, 598, 401, 630, 399, 646, 392 }

local function join(...)
    local result = {}
    for _, points in ipairs({ ... }) do
        for _, value in ipairs(points) do
            result[#result + 1] = value
        end
    end
    return result
end

local arena = map(maps.arena, ring)
-- It is not among the floors to choose from: its name shows on the way back.
arena.name = "Arena"

addon.DungeonWalkData.blackrockDepths = {
    known = {
        block,
        law,
        ring,
        road,
        crafting,
        east,
        west,
        shrine,
        domicile,
        town,
        vault,
        workshop,
        tavern,
        chamber,
        foundry,
        tomb,
        bridge,
        lyceum,
        hall,
        seat,
    },
    routes = {
        {
            id = "arena",
            name = "L'arena",
            about = "Prigioni e Ring of Law. Il giro più corto, senza chiave.",
            steps = { "gerstahn", "prisoners", "corridor", "arena" },
            detours = { "corridor" },
            ending = "Dal cancello ovest si continua: per andare avanti cambiate percorso.",
        },
        {
            id = "key",
            name = "La Shadowforge Key",
            about = "Arena, Fineous, monumento, Incendius e Bael'Gar.",
            quest = 3802,
            questText = "Hai la missione",
            steps = {
                "gerstahn",
                "prisoners",
                "corridor",
                "arena",
                "fineous",
                "vault",
                "shrine",
                "incendius",
                "baelgar",
            },
            detours = { "corridor", "vault" },
            ending = "I cancelli a sud della strada riportano all'entrata: usate la chiave.",
        },
        {
            id = "emperor",
            name = "L'imperatore",
            about = "Dalle guarnigioni al trono. Uno di voi deve avere la Shadowforge Key.",
            item = 11000,
            itemText = "Hai la chiave",
            steps = {
                "lock",
                "angerforge",
                "argelmach",
                "phalanx",
                "ribbly",
                "hurley",
                "flamelash",
                "seven",
                "braziers",
                "magmus",
                "emperor",
            },
            detours = { "ribbly", "hurley" },
        },
        {
            id = "all",
            name = "Tutto",
            about = "Prima la chiave, poi l'imperatore. Lunghissimo: tenetevi la serata libera.",
            steps = {
                "gerstahn",
                "prisoners",
                "corridor",
                "arena",
                "fineous",
                "vault",
                "shrine",
                "incendius",
                "baelgar",
                "lock",
                "angerforge",
                "argelmach",
                "phalanx",
                "ribbly",
                "hurley",
                "flamelash",
                "seven",
                "braziers",
                "magmus",
                "emperor",
            },
        },
    },
    steps = {
        {
            id = "gerstahn",
            title = "High Interrogator Gerstahn",
            level = "prison",
            bosses = { { 9018, 227, name = "High Interrogator Gerstahn" } },
            way = { "A destra, poi dritto fra le celle" },
            path = {
                {
                    330,
                    524,
                    344,
                    519,
                    366,
                    512,
                    416,
                    504,
                    446,
                    505,
                    455,
                    524,
                    457,
                    547,
                    462,
                    562,
                    467,
                    582,
                    474,
                    612,
                },
            },
            quests = { { 4081, "15 Guardsman, 10 Warden e 5 Footman: sono qui" } },
        },
        {
            id = "prisoners",
            title = "Gor'shak e Kharan",
            level = "prison",
            needs = { 3981, 3982, 4001 },
            bosses = { { "prisoners" } },
            way = { "Aprite le celle: chiave di Gerstahn" },
            path = {
                { 477, 618, 482, 650, 507, 637, 521, 607, 519, 580, 500, 581, 519, 580, 515, 562, 524, 547 },
            },
            signs = {
                {
                    { "ring", 526, 546, 62, 62, "gold" },
                    { "ring", 498, 581, 62, 62, "gold" },
                },
            },
            tip = "Prima Gor'shak: arrivano le guardie. Poi Kharan: ascolta tutto il racconto.",
        },
        {
            id = "corridor",
            title = "Grebmar e Roccor",
            level = "prison",
            aside = "Grebmar e Roccor",
            during = { "arena" },
            bosses = {
                { 9319, 229, name = "Houndmaster Grebmar" },
                { 9025, 228, name = "Lord Roccor" },
            },
            way = { "Il corridoio attorno all'arena" },
            path = { { 440, 490, 484, 484, 520, 479, 548, 468, 564, 447, 567, 420, 556, 394, 534, 377 } },
            tip = "Roccor fa la ronda: aspettatelo in un punto già ripulito.",
        },
        {
            id = "arena",
            title = "Ring of Law",
            level = "prison",
            floors = { [ring] = "arena" },
            bosses = { { "arena", 230, name = "Ring of Law" } },
            rooms = { ring },
            over = { east, shrine, domicile },
            leaves = { "gerstahn", "prisoners", "corridor" },
            way = {
                "Dalla sala grande a est, entrata a sud",
                [ring] = "Tutti dentro, poi sulla grata al centro",
            },
            path = { toRing, [ring] = { 507, 632, 507, 602 } },
            tip = "Entrate tutti prima di iniziare: i cancelli si chiudono. Due ondate, poi un campione a caso.",
        },
        {
            id = "fineous",
            title = "Fineous Darkvire",
            level = "city",
            floors = { [road] = "highway", [crafting] = "highway", [block] = "prison", [law] = "prison" },
            bosses = { { 9056, 234, name = "Fineous Darkvire" } },
            rooms = { crafting },
            way = {
                "Anello sopra l'arena, ponte, Domicile",
                [block] = "Passa dall'arena, cancello ovest",
                [law] = "Passa dall'arena, cancello ovest",
                [ring] = "Esci a ovest, sali, anello fino a est",
                [east] = "Su per la rampa, poi l'anello fino a est",
                [shrine] = "Torna al bivio e passa il ponte a nord",
                [domicile] = "Scendi dalla rampa nell'angolo in fondo",
                [town] = "Prendi la porta più a destra",
                [road] = "In fondo alla strada, oltre Incendius",
            },
            path = {
                join(toDomicile, toStairs),
                [block] = toRing,
                [law] = toRing,
                [ring] = join(upToRing, toDomicile, toStairs),
                [crafting] = { 654, 201, 664, 180, 662, 162, 638, 142 },
                [shrine] = join({ 567, 624, 570, 601, 569, 560, 563, 498 }, toStairs),
                [domicile] = toStairs,
                [town] = { 574, 427, 590, 412, 598, 401, 630, 399, 646, 392 },
                [road] = { 340, 393, 386, 380, 414, 346, 450, 317, 488, 284, 606, 170, 632, 140 },
            },
            quests = { { 3802, "raccogliete Ironfel dal corpo" } },
            tips = {
                [east] = "Non usate ancora la ruota della Garrison: chiude la strada per Bael'Gar e non si riapre.",
            },
            tip = "Nella Hall of Crafting uccidete prima tutti i Warbringer Construct (golem), poi tirate Fineous.",
        },
        {
            id = "vault",
            title = "Black Vault: Stilgiss e Verek",
            level = "city",
            aside = "Black Vault",
            during = { "fineous", "shrine" },
            bosses = { { 9041, 233, name = "Warder Stilgiss" } },
            rooms = { vault },
            way = { "Da Shadowforge City, prima di Fineous" },
            path = { { 555, 429, 570, 430, 580, 440, 602, 440 } },
            quests = { { 4123, "aprite i 12 Relic Coffer, poi la cassaforte" } },
        },
        {
            id = "shrine",
            title = "Loregrain e il monumento",
            level = "city",
            floors = { [road] = "highway" },
            bosses = {
                { 9024, 231, name = "Pyromancer Loregrain" },
                { "monument", item = 11000 },
            },
            rooms = { shrine },
            way = {
                "Torna su, passa il Domicile e il ponte",
                [shrine] = "Loregrain, poi il monumento alle spalle",
                [domicile] = "Passa il ponte e vai dritto a sud",
                [road] = "Risali dalla Hall of Crafting",
            },
            path = {
                {
                    646,
                    392,
                    630,
                    399,
                    598,
                    401,
                    590,
                    412,
                    574,
                    427,
                    555,
                    429,
                    548,
                    448,
                    556,
                    470,
                    563,
                    498,
                    570,
                    601,
                    567,
                    624,
                    536,
                    646,
                },
                [shrine] = { 569, 580, 570, 601, 567, 624, 536, 646 },
                [domicile] = { 556, 470, 563, 498, 570, 601, 567, 624, 536, 646 },
                [road] = { 566, 207, 606, 170, 634, 136, 664, 164, 654, 201 },
            },
            quests = { { 3802, "mettete Ironfel sul monumento: ecco la chiave", true } },
        },
        {
            id = "incendius",
            title = "Lord Incendius",
            level = "highway",
            floors = { [shrine] = "city", [domicile] = "city", [town] = "city" },
            bosses = { { 9017, 232, name = "Lord Incendius" } },
            way = {
                "Giù dalla Hall of Crafting, sul ponte",
                [shrine] = "Domicile, poi giù alla Hall of Crafting",
                [domicile] = "Giù in città, poi Hall of Crafting",
                [town] = "Prendi la porta più a destra",
                [road] = "In fondo alla strada, a est",
            },
            path = {
                { 634, 138, 606, 170, 568, 205 },
                [shrine] = join({ 567, 624, 570, 601, 569, 560, 563, 498 }, toStairs),
                [domicile] = toStairs,
                [town] = { 574, 427, 590, 412, 598, 401, 630, 399, 646, 392 },
                [road] = { 340, 393, 386, 380, 414, 346, 450, 317, 488, 284, 562, 211 },
            },
            quests = { { 3907, "prendi la Tablet of Kurniya" } },
            tip = "Spinge via: combattete lontano dal bordo della piattaforma.",
        },
        {
            id = "baelgar",
            title = "Bael'Gar",
            level = "highway",
            bosses = { { 9016, 235, name = "Bael'Gar" } },
            way = { "Giù per la strada, in fondo a ovest" },
            path = { { 562, 211, 488, 284, 450, 317, 414, 346, 386, 380, 340, 393, 300, 376, 258, 352 } },
            -- The giant door is shut: only from the entrance, with the key.
            shut = {
                by = "lock",
                floors = { [block] = "prison", [law] = "prison" },
                way = {
                    "Torna all'entrata: cancelli a sinistra",
                    [block] = "Cancello a sinistra, poi a ovest",
                    [law] = "Torna verso l'entrata, poi i cancelli",
                    [road] = "In fondo alla strada, a ovest",
                },
                path = {
                    { 357, 474, 353, 455, 355, 430, 350, 396, 340, 393, 300, 376, 258, 352 },
                    [block] = {
                        330,
                        524,
                        344,
                        519,
                        360,
                        512,
                        364,
                        500,
                        357,
                        480,
                        353,
                        455,
                        356,
                        434,
                        350,
                        400,
                    },
                    [law] = { 440, 490, 416, 504, 366, 512, 364, 500, 357, 480, 353, 455, 356, 434, 350, 400 },
                },
                tip = "La porta della Highway non si riapre. Senza Shadowforge Key saltate Bael'Gar: premete Fatto.",
            },
            quests = {
                { 4024, "usa la Molt sui suoi resti, prima che spariscano" },
                { 4082, "10 Medic, 10 Soldier e 10 Officer: sulla strada" },
            },
        },
        {
            id = "lock",
            title = "Shadowforge Lock",
            level = "prison",
            floors = { [ring] = "arena", [road] = "highway", [east] = "garrison" },
            bosses = { { "lock" } },
            rooms = { east },
            over = { west, workshop, tavern },
            after = { "incendius", "baelgar" },
            way = {
                "Due cancelli a sinistra, poi la Garrison",
                [ring] = "Esci dal cancello ovest",
                [road] = "Cancelli a sud, poi porta della Garrison",
                [east] = "Giù per la scala: usa la grande ruota",
            },
            path = {
                gates,
                [ring] = { 507, 600, 446, 601 },
                [road] = { 262, 350, 300, 376, 340, 393, 352, 400, 356, 436 },
                [east] = { 470, 601, 440, 601, 418, 594 },
            },
            tip = "La ruota chiude per sempre la porta della Highway: prima fate Incendius e Bael'Gar.",
        },
        {
            id = "angerforge",
            title = "General Angerforge",
            level = "garrison",
            bosses = { { 9033, 236, name = "General Angerforge" } },
            rooms = { west },
            way = {
                "Corridoio a nord, poi a ovest",
                [west] = "Scale a sinistra. Svuotate prima la sala",
            },
            path = {
                {
                    416,
                    592,
                    440,
                    600,
                    449,
                    577,
                    465,
                    574,
                    478,
                    546,
                    470,
                    528,
                    446,
                    502,
                    423,
                    489,
                    388,
                    506,
                    386,
                    530,
                    366,
                    534,
                    366,
                    552,
                },
                [west] = { 386, 526, 366, 534, 366, 552 },
            },
            tip = "Chiama rinforzi: tenete per lui le abilità forti.",
        },
        {
            id = "argelmach",
            title = "Golem Lord Argelmach",
            level = "garrison",
            leaves = { "angerforge" },
            bosses = { { 8983, 237, name = "Golem Lord Argelmach" } },
            rooms = { workshop },
            way = {
                "Risali e prendi le scale a destra",
                [workshop] = "Svuotate l'officina, poi in fondo a nord",
            },
            path = { { 366, 552, 366, 476, 364, 434 }, [workshop] = { 366, 490, 364, 434 } },
            quests = { { 4063, "la sua testa e 10 Elemental Core dai golem" } },
            tip = "Uccidete prima i golem dell'officina: quando lo attaccate chiama tutti quelli rimasti.",
        },
        {
            id = "phalanx",
            title = "La porta della taverna",
            level = "garrison",
            floors = { [tavern] = "tavern" },
            bosses = { { 9502, 239, name = "Phalanx" } },
            rooms = { tavern },
            over = { chamber, foundry, tomb },
            way = {
                "Dall'officina, il ponte a est",
                [tavern] = "Da Plugger 6 boccali, poi a Rocknot",
            },
            path = {
                { 366, 476, 408, 458, 436, 446, 474, 434, 492, 430 },
                [tavern] = { 456, 440, 476, 436, 498, 432, 524, 416 },
            },
            quests = { { 4201, "consegna a Mistress Nagmara: apre anche la porta", true } },
            tip = "Sono i Dark Iron Ale Mug, due alla volta. Non colpite i clienti: si rivolta tutto il bar.",
        },
        {
            id = "ribbly",
            at = tavern,
            title = "Ribbly Screwspigot",
            level = "garrison",
            floors = { [tavern] = "tavern" },
            aside = "Ribbly Screwspigot",
            during = { "phalanx" },
            bosses = { { 9543, 240, name = "Ribbly Screwspigot" } },
            way = { "Nella taverna: parlagli per iniziare" },
            path = {
                { 366, 476, 408, 458, 436, 446, 474, 434, 492, 430 },
                [tavern] = { 456, 440, 476, 434, 494, 424 },
            },
            quests = { { 4136, "prendi la testa di Ribbly" } },
        },
        {
            id = "hurley",
            at = tavern,
            title = "Hurley Blackbreath",
            level = "garrison",
            floors = { [tavern] = "tavern" },
            aside = "Hurley Blackbreath",
            during = { "phalanx" },
            bosses = { { 9537, 238, name = "Hurley Blackbreath" } },
            way = { "Rompete i 3 barili nella dispensa" },
            path = {
                { 366, 476, 408, 458, 436, 446, 474, 434, 492, 430 },
                [tavern] = { 456, 440, 476, 434, 506, 440 },
            },
            quests = { { 4134, "prendi la Lost Thunderbrew Recipe" } },
        },
        {
            id = "flamelash",
            title = "Ambassador Flamelash",
            level = "throne",
            floors = { [tavern] = "tavern" },
            leaves = { "ribbly", "hurley" },
            bosses = { { 9156, 242, name = "Ambassador Flamelash" } },
            rooms = { chamber },
            way = {
                "Porta sul retro, poi a sinistra e giù",
                [tavern] = "Esci dalla porta sul retro",
            },
            path = {
                { 536, 404, 540, 378, 532, 368, 512, 351, 524, 334, 539, 324 },
                [tavern] = { 480, 436, 510, 430, 526, 415, 540, 410 },
            },
        },
        {
            id = "seven",
            title = "The Seven",
            level = "throne",
            bosses = { { 9034, 243, name = "The Seven" } },
            rooms = { tomb },
            over = { lyceum, hall, seat },
            way = { "Oltre la Mold Foundry, nella tomba" },
            path = {
                { 541, 322, 526, 306, 482, 264, 471, 240, 473, 222, 490, 208, 498, 206, 512, 186, 535, 166 },
            },
            quests = { { 4083, "lo Spectral Chalice è in questa sala", true } },
        },
        {
            id = "braziers",
            title = "I due bracieri del Lyceum",
            level = "throne",
            bosses = { { "braziers" } },
            rooms = { lyceum },
            over = { hall, seat },
            way = {
                "Uscendo dalla tomba, a sinistra",
                [bridge] = "Torna indietro: il Lyceum è a nord",
                [lyceum] = "2 torce dai Flame Keeper, poi i bracieri",
            },
            path = {
                { 540, 164, 574, 152, 604, 130, 624, 112 },
                [bridge] = { 654, 233, 612, 182, 592, 160, 604, 130, 624, 112 },
                [lyceum] = { 620, 114, 664, 80, 712, 54 },
            },
            tip = "I nani tornano finché i bracieri sono spenti. Una torcia dura 5 minuti.",
        },
        {
            id = "magmus",
            title = "Magmus",
            level = "throne",
            bosses = { { 9938, 244, name = "Magmus" } },
            rooms = { hall },
            over = { seat },
            way = { "La porta in fondo al Lyceum, a est" },
            path = { { 664, 79, 748, 77, 800, 77 } },
            quests = { { 97197, "prendi il Fragment of the Firelands" } },
        },
        {
            id = "emperor",
            title = "Emperor Dagran Thaurissan",
            level = "throne",
            bosses = { { 9019, 2790, 245, name = "Emperor Dagran Thaurissan" } },
            rooms = { seat },
            way = { "Oltre Magmus, la sala del trono" },
            path = { { 808, 77, 858, 77, 884, 74 } },
            quests = { { 4003, "Moira deve restare viva. Poi parlale", true } },
        },
    },
    floors = {
        { "prison", "Prigioni" },
        { "city", "Città" },
        { "highway", "Highway" },
        { "garrison", "Garrison" },
        { "tavern", "Taverna" },
        { "throne", "Trono" },
    },
    -- After a wipe. The key opens the two gates near the entrance: from there to the
    -- garrison and to the highway. Without it, the west gate of the arena.
    back = {
        portal = { "prison", 330, 524 },
        roads = {
            { "prison", gates },
            { "prison", { 366, 512, 416, 504, 440, 490 } },
            { "prison", toRing },
            { "arena", { 507, 632, 507, 600, 446, 601 } },
            { "highway", { 357, 474, 353, 455, 355, 430, 350, 396, 340, 393 } },
        },
        links = {
            {
                "prison",
                460,
                430,
                "garrison",
                449,
                601,
                item = 11000,
                gives = "shrine",
                way = "Due cancelli a sinistra, poi la Garrison",
            },
            {
                "prison",
                460,
                430,
                "city",
                449,
                601,
                item = 11000,
                gives = "shrine",
                way = "Due cancelli a sinistra, poi la Garrison",
            },
            {
                "prison",
                353,
                455,
                "highway",
                353,
                455,
                item = 11000,
                gives = "shrine",
                way = "I due cancelli a sinistra",
            },
            { "prison", 513, 446, "arena", 507, 632, way = "Dalla sala grande a est, entrata a sud" },
            {
                "arena",
                446,
                601,
                "garrison",
                449,
                601,
                need = "arena",
                way = "Attraversate l'arena: cancello ovest",
            },
            {
                "arena",
                446,
                601,
                "city",
                438,
                601,
                need = "arena",
                way = "Attraversate l'arena: cancello ovest",
            },
            { "city", 646, 392, "highway", 654, 201, way = "Anello, ponte, Domicile, porta a destra" },
            { "garrison", 492, 430, "tavern", 456, 440, way = "Corridoio a nord, officina, ponte a est" },
            { "tavern", 540, 410, "throne", 536, 404, way = "Esci dalla porta sul retro" },
        },
        -- The giant door of the highway.
        walls = { { "highway", 450, 317, by = "lock" } },
    },
    levels = {
        prison = map(maps.prison, block),
        arena = arena,
        highway = map(maps.highway, road),
        city = map(maps.city),
        garrison = map(maps.garrison),
        tavern = map(maps.tavern, tavern),
        throne = map(maps.throne),
    },
}

local data = addon.DungeonWalkData.blackrockDepths
local function place(step, own)
    for room, points in pairs(step.path) do
        step.path[room] = path(step.floors and data.levels[step.floors[room]] or own, points)
    end
    for _, signs in pairs(step.signs or {}) do
        for _, sign in ipairs(signs) do
            sign[2], sign[3] = unpack(path(own, { sign[2], sign[3] }))
        end
    end
end
for _, step in ipairs(data.steps) do
    place(step, data.levels[step.level])
    if step.shut then
        place(step.shut, data.levels[step.level])
    end
end
local back = data.back
local function put(entry, at)
    entry[at + 1], entry[at + 2] = unpack(path(data.levels[entry[at]], { entry[at + 1], entry[at + 2] }))
end
put(back.portal, 1)
for _, entry in ipairs(back.roads) do
    entry[2] = path(data.levels[entry[1]], entry[2])
end
for _, link in ipairs(back.links) do
    put(link, 1)
    put(link, 4)
end
for _, wall in ipairs(back.walls) do
    put(wall, 1)
end
