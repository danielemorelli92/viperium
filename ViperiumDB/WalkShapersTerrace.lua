local _, addon = ...
-- The ways through The Shaper's Terrace for the window that follows the group.
-- Format in WalkSunkenTemple.lua; the map is that of the guide.
--
-- The rooms are the names of the client's own data; none was seen in the game
-- yet. "The Verdant Plains" is the grass of the whole crater, on every side of
-- the lake, so no step goes by it.
local crater = addon.ShapersTerraceMap
addon.ShapersTerraceMap = nil

local spring, causeway, highlands = "Ruby Spring", "The Highlands Causeway", "Crystalline Highlands"
local overlook, tribunal = "Watcher's Overlook", "The Tribunal of Ages"
local walk, vestibule = "Walk of Communion", "Regrowth Vestibule"
local plateau, gardens = "Shaper's Plateau", "Botanical Grounds"
local pillar, plains = "Pillar of Assimilation", "The Verdant Plains"

-- From the high path down through the tar to the yellow panel.
local toGardens = { 0.53, 0.3, 0.6, 0.36, 0.7, 0.385, 0.66, 0.42, 0.59, 0.52, 0.53, 0.61 }
-- From the high path to the island.
local toPillar = { 0.64, 0.375, 0.7, 0.385, 0.735, 0.42, 0.735, 0.52 }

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
            level = "crater",
            bosses = { { 261974, 3503, name = "Cinder" } },
            rooms = { spring },
            way = { "Giù nel laghetto, poi il monte a ovest" },
            path = { { 0.255, 0.64, 0.236, 0.58, 0.2, 0.54, 0.16, 0.53, 0.12, 0.56, 0.12, 0.62 } },
            quests = { { 95928, "prendi qui il Fiery Crystal" } },
            tip = "15 cristalli rossi nel pannello, tutti dalla stessa persona. Prima liberate la cima.",
        },
        {
            id = "titanosaur",
            title = "Titanosaur",
            level = "crater",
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
                { 0.12, 0.6, 0.135, 0.5, 0.16, 0.44 },
                [causeway] = { 0.04, 0.44, 0.16, 0.44 },
                [highlands] = { 0.03, 0.48, 0.05, 0.44, 0.16, 0.44 },
            },
            tip = "Fa scappare: liberate prima i nemici lungo la strada.",
        },
        {
            id = "snowtalon",
            title = "Snowtalon",
            level = "crater",
            bosses = { { 262297, 3597, name = "Snowtalon" } },
            rooms = { overlook, tribunal },
            way = {
                "A nord della strada, alle due cascate",
                [overlook] = "Grotta dietro la cascata di sinistra",
            },
            path = {
                { 0.13, 0.54, 0.175, 0.45, 0.187, 0.35, 0.2, 0.28, 0.16, 0.21 },
                [overlook] = { 0.2, 0.28, 0.16, 0.21 },
            },
            quests = { { 95928, "prendi qui il Moist Crystal" } },
            tip = "15 cristalli blu nel pannello, poi portatelo fuori dalla grotta.",
        },
        {
            id = "vitrix",
            title = "Vitrix",
            level = "crater",
            bosses = { { 272561, 3600, name = "Vitrix" } },
            rooms = { vestibule, walk },
            way = {
                "A est, su per il sentiero, poi la grotta",
                [walk] = "Cancello nella roccia, poi la grotta",
            },
            path = {
                { 0.16, 0.22, 0.21, 0.275, 0.29, 0.275, 0.37, 0.37, 0.45, 0.37, 0.52, 0.29 },
                [walk] = { 0.42, 0.37, 0.48, 0.36, 0.52, 0.29 },
            },
            quests = { { 95928, "prendi qui il Noxious Crystal" } },
            tip = "15 cristalli verdi nel pannello. Colpisce molto forte: vita del tank sempre alta.",
        },
        {
            id = "hunters",
            title = "Tor'Rel e Izha'Rel",
            level = "crater",
            aside = "Tor'Rel e Izha'Rel",
            during = { "vitrix", "venomridge" },
            bosses = { { 261811, 3499, name = "Ravasaur Hunters" } },
            way = { "Di ronda sul sentiero alto, più a est" },
            path = { { 0.53, 0.3, 0.6, 0.36, 0.65, 0.35 } },
            tip = "Girano insieme: prima Tor'Rel, quello di fuoco.",
        },
        {
            id = "matriarch",
            title = "Direhorn Matriarch",
            level = "crater",
            aside = "Direhorn Matriarch",
            during = { "hunters", "venomridge", "nanaya" },
            bosses = { { 262127, 3507, name = "Direhorn Matriarch" } },
            way = { "Segui il sentiero, a est del lago" },
            path = { { 0.64, 0.375, 0.7, 0.385, 0.77, 0.42, 0.82, 0.45, 0.86, 0.48 } },
            tip = "Combattetela lontano dal bordo e restate ai suoi fianchi.",
        },
        {
            id = "kingop",
            title = "King Op",
            level = "crater",
            optional = true,
            aside = "King Op, se c'è",
            during = { "matriarch", "thunderhoof" },
            bosses = { { 261993, 3504, name = "King Op" } },
            way = { "Raro: angolo a sud-est del cratere" },
            path = { { 0.86, 0.6, 0.875, 0.72, 0.92, 0.79 } },
        },
        {
            id = "thunderhoof",
            title = "Thunderhoof",
            level = "crater",
            aside = "Thunderhoof",
            during = { "venomridge", "nanaya" },
            bosses = { { 261812, 3500, name = "Thunderhoof" } },
            way = { "Attorno al lago, sul lato sud" },
            path = {
                { 0.86, 0.6, 0.86, 0.72, 0.81, 0.82, 0.73, 0.88, 0.64, 0.83 },
                [plateau] = { 0.81, 0.82, 0.73, 0.88, 0.64, 0.83 },
            },
            tip = "Passaggio stretto fra lago e bordo: chi cade finisce fuori dal dungeon.",
        },
        {
            id = "venomridge",
            title = "Venomridge",
            level = "crater",
            bosses = { { 261813, 3501, name = "Venomridge" } },
            rooms = { gardens },
            way = {
                "A sud del catrame, al cancello doppio",
                [walk] = "Giù a est, poi a ovest oltre il catrame",
                [vestibule] = "Esci, giù a est, poi oltre il catrame",
            },
            path = {
                { 0.55, 0.77, 0.49, 0.77, 0.44, 0.75 },
                [walk] = toGardens,
                [vestibule] = toGardens,
            },
            tip = "Avvelena tutti: tenete pronto chi toglie il veleno.",
        },
        {
            id = "bolt",
            title = "Bolt",
            level = "crater",
            bosses = { { 262081, 3505, name = "Bolt" } },
            rooms = { gardens },
            way = {
                "Pannello giallo, dietro Venomridge",
                [walk] = "Giù a est, poi a ovest oltre il catrame",
            },
            path = {
                { 0.41, 0.7, 0.45, 0.67 },
                [walk] = toGardens,
            },
            quests = { { 95928, "prendi qui il Charged Crystal" } },
            tip = "15 cristalli gialli nel pannello. State larghi: i suoi fulmini rimbalzano.",
        },
        {
            id = "fragment",
            title = "Il Drained Crystal Fragment",
            level = "crater",
            needs = { 95926 },
            bosses = { { "fragment", item = 271771 } },
            way = { "In mezzo al catrame, al grande cristallo" },
            path = { { 0.48, 0.61, 0.5, 0.54 } },
            quests = { { 95926, "il frammento è a terra, vicino al cristallo" } },
        },
        {
            id = "slimes",
            title = "Le melme nel catrame",
            level = "crater",
            needs = { 97049 },
            bosses = { { "slimes" } },
            way = { "Seeping Slime, attorno al catrame" },
            path = { { 0.46, 0.68, 0.49, 0.61 } },
            signs = { { { "ring", 0.505, 0.485, 176, 136, "gold" } } },
            quests = { { 97049, "8 Seeping Slime Essence dai Seeping Slime" } },
        },
        {
            id = "nanaya",
            title = "Nanaya",
            level = "crater",
            leaves = { "cinder", "snowtalon", "vitrix", "venomridge", "bolt" },
            bosses = { { 261809, 3502, name = "Nanaya" } },
            rooms = { pillar },
            way = {
                "A nord-est, poi il ponte a nord del lago",
                [walk] = "Segui il sentiero, poi il ponte a sud",
            },
            path = {
                { 0.51, 0.62, 0.55, 0.59, 0.59, 0.52, 0.66, 0.42, 0.71, 0.4, 0.735, 0.43, 0.735, 0.52 },
                [walk] = toPillar,
            },
            tip = "Il Titan Panel la chiama solo dopo i quattro pannelli colorati.",
        },
    },
    levels = {
        crater = {
            ground = crater.ground,
            height = crater.height,
            shapes = crater.shapes,
            tokens = crater.tokens,
            rooms = {
                [spring] = { 0.12, 0.66, 112, 106 },
                [overlook] = { 0.12, 0.2, 146, 112 },
                [tribunal] = { 0.12, 0.2, 146, 112 },
                [walk] = { 0.6, 0.35, 250, 90 },
                [vestibule] = { 0.53, 0.2, 118, 92 },
                [gardens] = { 0.43, 0.71, 170, 110 },
                [plateau] = { 0.73, 0.88, 150, 60 },
                [pillar] = { 0.735, 0.59, 130, 130 },
            },
        },
    },
}
