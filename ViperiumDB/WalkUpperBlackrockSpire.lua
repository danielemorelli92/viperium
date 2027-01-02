local _, addon = ...
-- The way through Upper Blackrock Spire for the window that follows the group.
-- Format in WalkSunkenTemple.lua; the maps are those of the guide, and the ways are in
-- pixels of the client's floors.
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

local function way(text)
    return { addon.DungeonPlans.points(text) }
end

-- Along the west wall of the Rookery to the ramp: no egg is touched.
local toRamp = "305,216 305,240 301,254 290,270"
local toJump = "298,272 283,272 283,225 304,225 304,186 320,170 371,170 394,186 456,186"
local toBeast = "548,238 548,304 580,312 620,304 638,252 642,204"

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
                "A metà sala a sinistra, porta col Seal",
                [dragonspire] = "Svuotate ogni stanza laterale",
            },
            path = {
                way("268,256 373,256 373,160"),
                [dragonspire] = way("373,222 373,150 352,118 334,112 333,96"),
            },
            quests = {
                { 6569, "20 Black Dragonspawn Eye: dai dragonspawn, da qui in poi" },
                { 8994, "40 Blackrock Bracers: dagli orchi, da qui in poi" },
            },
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
                way("303,126 304,178"),
                [dragonspire] = way("373,222 373,150 352,118 334,112 333,87 303,87 303,95"),
                [binding] = way("303,126 304,178"),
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
            path = { way("305,216 305,240 318,260") },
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
            path = { way("305,216 305,240 334,238") },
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
            path = { way("305,216 305,240 340,256 384,254") },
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
            path = { way("298,272 283,272 283,225 304,225 304,186 320,168"), [eggs] = way(toRamp) },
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
                way(toJump),
                [stadium] = way("456,186 468,186 487,176"),
                [binding] = way("304,178 " .. toRamp),
                [eggs] = way(toRamp),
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
            level = "spire",
            floors = { [stadium] = "arena" },
            bosses = { { 10430, 3068, name = "The Beast" } },
            rooms = { furnace },
            way = {
                "Cancello sud, su per la rampa, poi a est",
                [stadium] = "Cancello sud, a sinistra, poi a destra",
                [furnace] = "A est, a sinistra entrando",
            },
            path = {
                way(toBeast),
                [stadium] = way("487,176 488,222 488,238 548,238 548,268"),
                [furnace] = way("548,276 " .. toBeast:sub(9)),
            },
            quests = {
                { 97413, "prendi i Lightforge Spaulders" },
            },
            tip = "Occhio agli assassini invisibili. Awbee e Pip Quickwit, dentro The Beast, danno due missioni.",
        },
        {
            id = "valthalak",
            title = "Lord Valthalak",
            level = "spire",
            optional = true,
            aside = "Lord Valthalak",
            during = { "drakkisath" },
            bosses = { { 16042, 3070, name = "Lord Valthalak" } },
            way = { "Con il Brazier, nella sala di The Beast" },
            path = { way("548,304 580,312 620,304 632,266") },
            quests = { { 8995, "usa l'amuleto sul suo corpo, poi parla con lo spirito", true } },
        },
        {
            id = "drakkisath",
            title = "General Drakkisath",
            level = "spire",
            leaves = { "valthalak" },
            bosses = { { 10363, 3069, name = "General Drakkisath" } },
            rooms = { throne },
            way = { "Torna indietro e prosegui a ovest" },
            path = { way("642,204 638,252 620,304 580,312 548,304 498,304 430,304 400,306 347,332") },
            quests = {
                { 6602, "prendi il Blood of the Black Dragon Champion" },
                { 6569, "ultimi dragonspawn per i 20 Black Dragonspawn Eye" },
            },
            tip = "Liberate tutta la strada fino alla sala di The Beast: serve per portarlo via dalle due guardie.",
        },
    },
    floors = {
        { "hall", "Rune" },
        { "rookery", "Rookery" },
        { "arena", "Arena" },
        { "spire", "Trono" },
    },
    levels = {
        hall = addon.DungeonPlans.map(maps.hall),
        rookery = addon.DungeonPlans.map(maps.rookery),
        arena = addon.DungeonPlans.map(maps.arena),
        spire = addon.DungeonPlans.map(maps.spire),
    },
}

-- After a wipe: the ways down and up from a floor to the next one.
local walk = addon.DungeonWalkData.upperBlackrockSpire
walk.back = {
    links = {
        { "hall", 303, 95, "rookery", 303, 126 },
        { "rookery", 290, 270, "arena", 298, 272 },
        { "arena", 548, 268, "spire", 548, 276 },
    },
}
addon.DungeonPlans.place(walk)
