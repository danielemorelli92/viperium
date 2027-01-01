local _, addon = ...
-- The ways through The Shaper's Terrace for the window that follows the group.
-- Format in WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The rooms are the names of the client's own data; none was seen in the game
-- yet. "The Verdant Plains" is the grass of the whole crater, on every side of
-- the lake, so no step goes by it.
local maps, map = addon.ShapersTerraceMaps, addon.DungeonPlans.map
addon.ShapersTerraceMaps = nil

local spring, causeway, highlands = "Ruby Spring", "The Highlands Causeway", "Crystalline Highlands"
local overlook, tribunal = "Watcher's Overlook", "The Tribunal of Ages"
local walk, vestibule = "Walk of Communion", "Regrowth Vestibule"
local plateau, gardens = "Shaper's Plateau", "Botanical Grounds"
local pillar, plains = "Pillar of Assimilation", "The Verdant Plains"

-- From the high path down past the tar to the yellow panel.
local function toGardens()
    return { 540, 222, 600, 245, 646, 254, 690, 274, 636, 290, 600, 330, 560, 366, 505, 408, 480, 416 }
end

local all = {
    "cinder",
    "titanosaur",
    "snowtalon",
    "vitrix",
    "hunters",
    "matriarch",
    "kingop",
    "thunderhoof",
    "venomridge",
    "bolt",
    "fragment",
    "slimes",
    "nanaya",
}

addon.DungeonWalkData.shapersTerrace = {
    known = {
        spring,
        causeway,
        highlands,
        overlook,
        tribunal,
        walk,
        vestibule,
        plateau,
        gardens,
        pillar,
        plains,
    },
    routes = {
        {
            id = "nanaya",
            name = "Dritti a Nanaya",
            about = "I quattro boss dei cristalli, Venomridge che è sulla strada, e Nanaya.",
            steps = all,
            detours = { "titanosaur", "hunters", "matriarch", "thunderhoof" },
        },
        {
            id = "all",
            name = "Tutti i boss",
            about = "Il giro completo del cratere, in senso orario.",
            steps = all,
        },
    },
    steps = {
        {
            id = "cinder",
            title = "Cinder",
            level = "west",
            bosses = { { 261974, 3503, name = "Cinder" } },
            rooms = { spring },
            way = { "Giù nel laghetto, poi il monte a ovest" },
            path = {
                {
                    246,
                    460,
                    258,
                    432,
                    240,
                    402,
                    208,
                    380,
                    170,
                    374,
                    136,
                    388,
                    115,
                    412,
                    116,
                    440,
                    122,
                    462,
                    138,
                    468,
                    146,
                    460,
                },
            },
            quests = { { 95928, "prendi qui il Fiery Crystal" } },
            tip = "15 cristalli rossi nel pannello, tutti dalla stessa persona. Prima liberate la cima.",
        },
        {
            id = "titanosaur",
            title = "Titanosaur",
            level = "west",
            aside = "Titanosaur",
            during = { "cinder", "snowtalon" },
            bosses = { { 253201, 3498, name = "Titanosaur" } },
            rooms = { causeway, highlands },
            way = {
                "Di ronda sulla strada larga di pietra",
                [causeway] = "Di ronda sulla strada: cercatelo a est",
                [highlands] = "Di ronda sulla strada: cercatelo a est",
            },
            path = {
                { 122, 462, 115, 420, 132, 372, 138, 342, 176, 302 },
                [causeway] = { 44, 268, 150, 270, 178, 298 },
                [highlands] = { 44, 268, 150, 270, 178, 298 },
            },
            tip = "Fa scappare: liberate prima i nemici lungo la strada.",
        },
        {
            id = "snowtalon",
            title = "Snowtalon",
            level = "west",
            bosses = { { 262297, 3597, name = "Snowtalon" } },
            rooms = { overlook, tribunal },
            way = {
                "A nord della strada, alle due cascate",
                [overlook] = "Grotta dietro la cascata di sinistra",
            },
            path = {
                { 122, 462, 115, 420, 132, 372, 138, 342, 182, 292, 186, 226, 202, 194, 186, 168, 156, 146 },
                [overlook] = { 186, 168, 156, 146 },
            },
            quests = { { 95928, "prendi qui il Moist Crystal" } },
            tip = "15 cristalli blu nel pannello, poi portatelo fuori dalla grotta.",
        },
        {
            id = "vitrix",
            title = "Vitrix",
            level = "middle",
            bosses = { { 272561, 3600, name = "Vitrix" } },
            rooms = { vestibule, walk },
            way = {
                "A est, su per il sentiero, poi la grotta",
                [walk] = "Cancello nella roccia, poi la grotta",
            },
            path = {
                { 344, 226, 372, 246, 440, 247, 488, 240, 516, 214 },
                [walk] = { 440, 247, 488, 240, 516, 214 },
            },
            quests = { { 95928, "prendi qui il Noxious Crystal" } },
            tip = "15 cristalli verdi nel pannello. Colpisce molto forte: vita del tank sempre alta.",
        },
        {
            id = "hunters",
            title = "Tor'Rel e Izha'Rel",
            level = "middle",
            aside = "Tor'Rel e Izha'Rel",
            during = { "vitrix", "venomridge" },
            bosses = { { 261811, 3499, name = "Ravasaur Hunters" } },
            way = { "Di ronda sul sentiero alto, più a est" },
            path = { { 540, 214, 572, 224, 600, 245, 634, 246 } },
            tip = "Girano insieme: prima Tor'Rel, quello di fuoco.",
        },
        {
            id = "matriarch",
            title = "Direhorn Matriarch",
            level = "east",
            aside = "Direhorn Matriarch",
            during = { "hunters", "venomridge", "nanaya" },
            bosses = { { 262127, 3507, name = "Direhorn Matriarch" } },
            way = { "Segui il sentiero, a est del lago" },
            path = { { 640, 256, 700, 264, 744, 284, 780, 300, 806, 336, 824, 374, 836, 388 } },
            tip = "Combattetela lontano dal bordo e restate ai suoi fianchi.",
        },
        {
            id = "kingop",
            title = "King Op",
            level = "east",
            optional = true,
            aside = "King Op, se c'è",
            during = { "matriarch", "thunderhoof" },
            bosses = { { 261993, 3504, name = "King Op" } },
            way = { "Raro: angolo a sud-est del cratere" },
            path = { { 846, 410, 858, 470, 880, 520, 924, 570 } },
        },
        {
            id = "thunderhoof",
            title = "Thunderhoof",
            level = "east",
            aside = "Thunderhoof",
            during = { "venomridge", "nanaya" },
            bosses = { { 261812, 3500, name = "Thunderhoof" } },
            way = { "Attorno al lago, sul lato sud" },
            path = {
                { 838, 410, 838, 466, 846, 510, 800, 526, 740, 526, 684, 524, 640, 490 },
                [plateau] = { 800, 526, 740, 526, 684, 524, 640, 490 },
            },
            tip = "Passaggio stretto fra lago e bordo: chi cade finisce fuori dal dungeon.",
        },
        {
            id = "venomridge",
            title = "Venomridge",
            level = "middle",
            bosses = { { 261813, 3501, name = "Venomridge" } },
            rooms = { gardens },
            way = {
                "A sud del catrame, al cancello doppio",
                [walk] = "Giù a est, poi a ovest oltre il catrame",
                [vestibule] = "Esci, giù a est, poi oltre il catrame",
            },
            path = {
                {
                    540,
                    222,
                    600,
                    245,
                    646,
                    254,
                    690,
                    274,
                    636,
                    290,
                    600,
                    330,
                    560,
                    366,
                    505,
                    408,
                    466,
                    436,
                    430,
                    448,
                },
                [plateau] = { 660, 480, 590, 474, 552, 446, 470, 446, 430, 448 },
            },
            tip = "Avvelena tutti: tenete pronto chi toglie il veleno.",
        },
        {
            id = "bolt",
            title = "Bolt",
            level = "middle",
            bosses = { { 262081, 3505, name = "Bolt" } },
            rooms = { gardens },
            way = {
                "Pannello giallo, dietro Venomridge",
                [walk] = "Giù a est, poi a ovest oltre il catrame",
            },
            path = { { 420, 446, 452, 424 }, [walk] = toGardens() },
            quests = { { 95928, "prendi qui il Charged Crystal" } },
            tip = "15 cristalli gialli nel pannello. State larghi: i suoi fulmini rimbalzano.",
        },
        {
            id = "fragment",
            title = "Il Drained Crystal Fragment",
            level = "middle",
            needs = { 95926 },
            bosses = { { "fragment", item = 271771 } },
            way = { "In mezzo al catrame, al grande cristallo" },
            path = { { 466, 416, 446, 370, 480, 336 } },
            quests = { { 95926, "il frammento è a terra, vicino al cristallo" } },
        },
        {
            id = "slimes",
            title = "Le melme nel catrame",
            level = "middle",
            needs = { 97049 },
            bosses = { { "slimes" } },
            way = { "Seeping Slime, attorno al catrame" },
            path = { { 466, 416, 446, 380 } },
            signs = { { { "ring", 500, 336, 210, 170, "gold" } } },
            quests = { { 97049, "8 Seeping Slime Essence dai Seeping Slime" } },
        },
        {
            id = "nanaya",
            title = "Nanaya",
            level = "east",
            leaves = { "cinder", "snowtalon", "vitrix", "venomridge", "bolt" },
            bosses = { { 261809, 3502, name = "Nanaya" } },
            rooms = { pillar },
            way = {
                "A nord-est, poi il ponte a nord del lago",
                [walk] = "Segui il sentiero, poi il ponte a sud",
            },
            path = {
                { 572, 354, 600, 326, 634, 292, 690, 278, 722, 288, 735, 320, 735, 372 },
                [walk] = { 640, 256, 700, 264, 726, 288, 735, 320, 735, 372 },
            },
            tip = "Il Titan Panel la chiama quando i quattro boss dei pannelli colorati sono morti.",
        },
    },
    floors = { { "west", "Ovest" }, { "middle", "Centro" }, { "east", "Est" } },
    levels = { west = map(maps.west), middle = map(maps.middle), east = map(maps.east) },
}

-- After a wipe: from the pond north to the road, then up the high path.
addon.DungeonWalkData.shapersTerrace.back = {
    portal = { "west", 246, 460 },
    roads = {
        { "west", { 246, 460, 258, 432, 240, 402, 208, 380, 170, 374, 138, 342 } },
        { "west", { 202, 194, 220, 184, 298, 184, 330, 205, 350, 232 } },
        { "middle", { 516, 214, 540, 214, 572, 224, 600, 245, 634, 246, 690, 274 } },
        { "east", { 700, 264, 726, 288 } },
    },
    links = {
        { "west", 350, 232, "middle", 344, 226 },
        { "middle", 634, 246, "east", 640, 256 },
        { "middle", 600, 330, "east", 600, 326 },
    },
}
addon.DungeonPlans.place(addon.DungeonWalkData.shapersTerrace)
