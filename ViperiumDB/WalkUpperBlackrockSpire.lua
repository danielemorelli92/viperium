local _, addon = ...
-- The way through Upper Blackrock Spire for the window that follows the group.
-- Format in WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The rooms are the names of the client's building data; none was seen in the
-- game yet. "Hall of Blackhand" may also be the entrance hall of the whole Spire,
-- so no step goes by it alone. One way only: Solakar, Goraluk and Valthalak are
-- detours, the same for every group.
local maps = addon.UpperBlackrockSpireMaps
addon.UpperBlackrockSpireMaps = nil

local dragonspire, binding, eggs = "Dragonspire Hall", "Hall of Binding", "The Rookery"
local blackhand, stadium = "Hall of Blackhand", "Blackrock Stadium"
local furnace, throne = "The Furnace", "Spire Throne"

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

-- Along the west wall of the Rookery to the ramp: no egg is touched.
local ramp = { 0.33, 0.5, 0.28, 0.63, 0.19, 0.62, 0.17, 0.46 }
local toEast = { 0.33, 0.5, 0.5, 0.56, 0.76, 0.58 }

addon.DungeonWalkData.upperBlackrockSpire = {
    known = { dragonspire, binding, eggs, blackhand, stadium, furnace, throne },
    steps = {
        {
            id = "runes",
            title = "Le sette rune",
            level = "hall",
            bosses = { { "runes" } },
            rooms = { dragonspire },
            over = { binding, eggs, stadium, furnace, throne },
            way = {
                "A sinistra e su: porta con il Seal",
                [dragonspire] = "Svuotate ogni stanza laterale",
            },
            path = {
                { 0.61, 0.9, 0.61, 0.68 },
                [dragonspire] = { 0.61, 0.72, 0.61, 0.5, 0.42, 0.34, 0.42, 0.2 },
            },
            quests = { { 6569, "20 Black Dragonspawn Eye: dai dragonspawn, da qui in poi" } },
            tip = "Senza orchi la runa della stanza si spegne. Spente tutte, si apre la porta in fondo.",
        },
        {
            id = "emberseer",
            title = "Pyroguard Emberseer",
            level = "rookery",
            floors = { [dragonspire] = "hall" },
            bosses = { { 9816, 3062, name = "Pyroguard Emberseer" } },
            rooms = { binding },
            over = { eggs, stadium, furnace, throne },
            way = {
                "In fondo al corridoio, poi giù a sud",
                [dragonspire] = "Porta in fondo a sinistra, poi giù",
                [binding] = "Tutti all'altare, poi gli Incarcerator",
            },
            path = {
                { 0.29, 0.05, 0.29, 0.2 },
                [dragonspire] = { 0.42, 0.34, 0.42, 0.14, 0.15, 0.14, 0.15, 0.48 },
                [binding] = { 0.29, 0.08, 0.29, 0.2 },
            },
            tip = "Toccando l'altare insieme si svegliano gli Incarcerator. Morti tutti, si libera lui.",
        },
        {
            id = "tablet",
            title = "La Darkstone Tablet",
            level = "rookery",
            needs = { 4768 },
            bosses = { { "tablet", item = 12358 } },
            rooms = { eggs },
            way = { "Nella Rookery, a terra fra le uova", [eggs] = "A terra fra le uova, a sud" },
            path = { { 0.33, 0.5, 0.38, 0.62, 0.46, 0.67 } },
            tip = "Chi rompe un uovo libera i draghetti: ci vada solo chi ha la missione.",
        },
        {
            id = "eggs",
            title = "Le uova della Rookery",
            level = "rookery",
            needs = { 4734, 4735 },
            bosses = { { "eggs" } },
            rooms = { eggs },
            way = { "Nella Rookery", [eggs] = "Usa l'attrezzo di Tinkee sulle uova" },
            path = { { 0.33, 0.5, 0.42, 0.6, 0.56, 0.62 } },
            quests = {
                { 4734, "usa l'Eggscilloscope Prototype su un uovo" },
                { 4735, "8 uova con il Collectronic Module" },
            },
            tip = "Avvisate il gruppo: le uova vicine possono schiudersi.",
        },
        {
            id = "solakar",
            title = "Solakar Flamewreath",
            level = "rookery",
            optional = true,
            aside = "Solakar Flamewreath",
            during = { "rend" },
            bosses = { { 10264, name = "Solakar Flamewreath" } },
            way = { "In fondo a est: prendi la Father Flame" },
            path = { toEast },
            quests = {
                { 9019, "prendi il Devout Mantle" },
                { 84190, "prendi il Devout Mantle" },
            },
            tip = "Arrivano 5 o 6 ondate, poi lui. Uccidete per primi i Rookery Hatcher: rompono le uova.",
        },
        {
            id = "goraluk",
            title = "Goraluk Anvilcrack e Jed",
            level = "arena",
            optional = true,
            aside = "Goraluk e Jed",
            during = { "rend" },
            floors = { [eggs] = "rookery" },
            bosses = { { 10899, name = "Goraluk Anvilcrack" } },
            way = {
                "Sala in cima alla rampa. Jed è raro",
                [eggs] = "Parete a destra, poi su per la rampa",
            },
            path = { { 0.1, 0.48, 0.1, 0.34, 0.24, 0.32 }, [eggs] = ramp },
            quests = { { 5127, "usa la Blood Stained Pike sul corpo, poi la corazza" } },
            tip = "Combattete contro il muro: gli orchi spingono giù fra le uova.",
        },
        {
            id = "rend",
            title = "Gyth e Rend Blackhand",
            level = "arena",
            floors = { [binding] = "rookery", [eggs] = "rookery" },
            -- One encounter for both, with the name of Rend: it ends when both are dead.
            bosses = { { 10339, 3063, name = "Warchief Rend Blackhand" } },
            leaves = { "tablet", "eggs", "solakar", "goraluk" },
            rooms = { stadium },
            over = { furnace, throne },
            way = {
                "Rampa a est, poi saltate tutti insieme",
                [binding] = "Porta a sud, poi tieni la destra",
                [eggs] = "Parete a destra, poi su per la rampa",
                [stadium] = "7 o 8 ondate, poi Gyth con Rend in sella",
            },
            path = {
                [stadium] = { 0.46, 0.35, 0.55, 0.3 },
                { 0.1, 0.48, 0.1, 0.34, 0.33, 0.35, 0.47, 0.34 },
                [binding] = { 0.29, 0.3, 0.33, 0.5, 0.28, 0.63, 0.19, 0.62, 0.17, 0.46 },
                [eggs] = ramp,
            },
            quests = {
                { 4974, "prendi la testa di Rend" },
                { 8957, "prendi i Pauldrons of Elements da Gyth" },
                { 84192, "prendi i Pauldrons of Elements da Gyth" },
                { 9022, "prendi gli Spaulders of Valor da Rend" },
                { 84194, "prendi gli Spaulders of Valor da Rend" },
            },
            tip = "Saltando partono le ondate, 7 o 8. Bevete prima e tenete i nemici lontani dal cancello.",
        },
        {
            id = "beast",
            title = "The Beast",
            level = "arena",
            bosses = { { 10430, 3068, name = "The Beast" } },
            rooms = { furnace },
            way = {
                "Cancello sud, su per la rampa, poi a est",
                [furnace] = "A est, a sinistra entrando",
            },
            path = {
                { 0.53, 0.4, 0.53, 0.57, 0.69, 0.57, 0.69, 0.77, 0.8, 0.77, 0.89, 0.6, 0.91, 0.5 },
                [furnace] = { 0.69, 0.68, 0.69, 0.77, 0.8, 0.77, 0.89, 0.6, 0.91, 0.5 },
            },
            quests = {
                { 97413, "prendi i Lightforge Spaulders" },
            },
            tip = "Occhio agli assassini invisibili. Awbee e Pip Quickwit, dentro The Beast, danno due missioni.",
        },
        {
            id = "valthalak",
            title = "Lord Valthalak",
            level = "arena",
            optional = true,
            aside = "Lord Valthalak",
            during = { "drakkisath" },
            bosses = { { 16042, 3070, name = "Lord Valthalak" } },
            way = { "Con il Brazier, nella sala di The Beast" },
            path = { { 0.69, 0.77, 0.8, 0.77, 0.88, 0.64 } },
        },
        {
            id = "drakkisath",
            title = "General Drakkisath",
            level = "arena",
            leaves = { "valthalak" },
            bosses = { { 10363, 3069, name = "General Drakkisath" } },
            rooms = { throne },
            way = { "Torna indietro e prosegui a ovest" },
            path = { { 0.91, 0.5, 0.89, 0.64, 0.8, 0.77, 0.6, 0.79, 0.36, 0.79, 0.25, 0.81 } },
            quests = {
                { 6602, "prendi il Blood of the Black Dragon Champion" },
                { 6569, "ultimi dragonspawn per i 20 Black Dragonspawn Eye" },
            },
            tip = "Liberate tutta la strada fino alla sala di The Beast: serve per portarlo via dalle due guardie.",
        },
    },
    floors = {
        { "hall", "Dragonspire" },
        { "rookery", "Rookery" },
        { "arena", "Arena e trono" },
    },
    levels = {
        hall = map(maps.hall, { [dragonspire] = { 0.61, 0.52, 250, 220 } }),
        rookery = map(maps.rookery, {
            [binding] = { 0.29, 0.24, 250, 150 },
            [eggs] = { 0.55, 0.7, 450, 240 },
        }),
        arena = map(maps.arena, {
            [blackhand] = { 0.21, 0.31, 190, 100 },
            [stadium] = { 0.55, 0.24, 180, 180 },
            [furnace] = { 0.8, 0.62, 230, 260 },
            [throne] = { 0.21, 0.83, 180, 110 },
        }),
    },
}
