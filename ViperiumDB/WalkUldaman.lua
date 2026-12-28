local _, addon = ...
-- The ways through Uldaman for the window that follows the group. Format in
-- WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The rooms are the names of the client's building data; none was seen in the
-- game yet. The caves between them have no name of their own. The Hall of the
-- Crafters goes on below, up to the door of Archaedas.
local maps = addon.UldamanMaps
addon.UldamanMaps = nil

local keepers, lodge, model = "Hall of the Keepers", "Dig Two", "Map Chamber"
local echomok, temple = "Echomok Cavern", "Temple Hall"
local dig, stone, crafters = "Dig Three", "The Stone Vault", "Hall of the Crafters"
local seat = "Khaz'goroth's Seat"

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

-- Joins what a step says of some rooms with what every step like it says.
local function join(own, shared)
    for room, value in pairs(shared) do
        if own[room] == nil then
            own[room] = value
        end
    end
    return own
end

-- From the three first rooms out to the caves, and through these to the north:
-- a group that comes back after a death walks it again.
local exit = { 0.29, 0.39, 0.25, 0.27, 0.25, 0.12, 0.13, 0.1 }
local entryFloors = { [keepers] = "hall", [lodge] = "hall", [model] = "hall" }
local entryWay = {
    [keepers] = "Dritto alla Map Chamber, poi a nord",
    [lodge] = "Risali, poi Map Chamber a sinistra",
    [model] = "Esci dal lato nord",
}
local entryPath = {
    [keepers] = { 0.86, 0.373, 0.38, 0.373, 0.25, 0.33, 0.25, 0.12, 0.13, 0.1 },
    [lodge] = {
        0.66,
        0.8,
        0.66,
        0.6,
        0.58,
        0.55,
        0.58,
        0.373,
        0.38,
        0.373,
        0.25,
        0.33,
        0.25,
        0.12,
        0.13,
        0.1,
    },
    [model] = exit,
}
local northFloors = join({ [echomok] = "caves", [temple] = "caves" }, entryFloors)
local northWay = join({
    [echomok] = "Torna in galleria, a nord e poi a est",
    [temple] = "Esci a nord, poi a ovest",
}, entryWay)
local northPath = join({
    [echomok] = { 0.2, 0.55, 0.27, 0.49, 0.39, 0.45, 0.39, 0.3, 0.66, 0.3, 0.72, 0.09, 0.52, 0.09 },
    [temple] = { 0.78, 0.18, 0.72, 0.09, 0.52, 0.09 },
}, entryPath)

local back = { "sentinel", "annora", "keeper", "galgann", "grimlok", "keepers", "archaedas" }

addon.DungeonWalkData.uldaman = {
    known = { keepers, lodge, model, echomok, temple, dig, stone, crafters, seat },
    ending = "In fondo alla sala si apre la stanza dei dischi: The Platinum Discs e un altro baule.",
    routes = {
        {
            id = "all",
            name = "Tutto",
            about = "Dall'entrata principale: tutti gli otto boss, con il bastone per Ironaya.",
            steps = {
                "paladin",
                "dwarves",
                "revelosh",
                "ironaya",
                "sentinel",
                "annora",
                "keeper",
                "galgann",
                "grimlok",
                "keepers",
                "archaedas",
            },
            detours = { "annora" },
        },
        {
            id = "back",
            name = "Dal retro",
            about = "Da Obsidian Sentinel ad Archaedas. Senza i nani, Revelosh e Ironaya.",
            quest = 1956,
            questText = "Hai la missione",
            steps = back,
            detours = { "annora" },
        },
        {
            id = "annora",
            name = "Solo Annora",
            about = "Dal retro. Insegna da livello 35 e {Incantamento|Enchanting} 200.",
            steps = { "annora" },
            ending = "Se volete arrivare ad Archaedas, cambiate percorso.",
        },
    },
    steps = {
        {
            id = "paladin",
            title = "Remains of a Paladin",
            level = "hall",
            needs = { 2284 },
            bosses = { { "paladin" } },
            way = { "Nel corridoio a nord-ovest della sala" },
            path = { { 0.86, 0.373, 0.78, 0.33, 0.78, 0.155, 0.55, 0.155 } },
            tip = "È un corpo da cliccare: prosegue Necklace Recovery, Take 2.",
        },
        {
            id = "dwarves",
            title = "Baelog, Eric e Olaf",
            level = "hall",
            bosses = { { 6906, 548, name = "The Lost Dwarves" } },
            rooms = { lodge },
            way = { "In fondo alla sala a sinistra, poi giù" },
            path = { { 0.86, 0.373, 0.58, 0.373, 0.58, 0.59, 0.66, 0.64, 0.66, 0.8 } },
            quests = {
                { 2339, "il topazio è nell'urna in un angolo della sala" },
                { 2283, "la Shattered Necklace cade dai nani Shadowforge" },
                { 2202, "12 Magenta Fungus Cap, a terra lungo la strada" },
            },
            tip = "Poi aprite il baule di Baelog: serve il Gni'kiv Medallion.",
        },
        {
            id = "revelosh",
            title = "Revelosh",
            level = "hall",
            bosses = { { 6910, 547, name = "Revelosh" } },
            way = { "In fondo alla sala, sempre dritto", [lodge] = "Risali nella sala, poi a sinistra" },
            path = {
                { 0.86, 0.373, 0.53, 0.373 },
                [lodge] = { 0.66, 0.8, 0.66, 0.64, 0.58, 0.59, 0.58, 0.373, 0.53, 0.373 },
            },
            tip = "Prendete The Shaft of Tsol: con il Medallion fa lo Staff of Prehistoria.",
        },
        {
            id = "ironaya",
            title = "Ironaya",
            level = "hall",
            bosses = { { 7228, 549, name = "Ironaya" } },
            rooms = { model },
            over = { echomok, temple, dig, stone, crafters, seat },
            way = {
                "Oltre Revelosh, nella Map Chamber",
                [model] = "Usate il bastone sul modello al centro",
            },
            path = { { 0.49, 0.373, 0.33, 0.373 }, [model] = { 0.25, 0.4, 0.13, 0.4 } },
            tip = "Un clic su uno dei due pezzi li unisce. Prima liberate tutta la sala dai trogg.",
        },
        {
            id = "sentinel",
            title = "Obsidian Sentinel",
            level = "caves",
            floors = entryFloors,
            bosses = { { 7023, 1887, name = "Obsidian Sentinel" } },
            rooms = { echomok },
            way = join({ "La caverna a ovest, vicino al retro" }, entryWay),
            path = join({ { 0.6, 0.8, 0.36, 0.78, 0.36, 0.52, 0.27, 0.49, 0.2, 0.55 } }, entryPath),
            quests = { { 1956, "prendi la Obsidian Power Source" } },
        },
        {
            id = "annora",
            title = "Annora, maestra di {incantamento|Enchanting}",
            level = "caves",
            floors = entryFloors,
            aside = "Annora: {incantamento|Enchanting}",
            during = { "sentinel", "keeper" },
            bosses = { { "annora" } },
            way = join({
                "Galleria verso est, poi giù a sud",
                [temple] = "Torna in galleria, est e poi a sud",
            }, entryWay),
            path = join({
                { 0.2, 0.55, 0.27, 0.49, 0.59, 0.47, 0.81, 0.47, 0.81, 0.6 },
                [temple] = { 0.65, 0.3, 0.39, 0.3, 0.39, 0.47, 0.81, 0.47, 0.81, 0.6 },
            }, entryPath),
            tip = "Compare quando tutti gli scorpioni della sua stanza sono morti.",
        },
        {
            id = "keeper",
            title = "Ancient Stone Keeper",
            level = "caves",
            floors = entryFloors,
            bosses = { { 7206, 551, name = "Ancient Stone Keeper" } },
            rooms = { temple },
            way = join({ "In galleria a nord, poi a est" }, entryWay),
            path = join({
                { 0.2, 0.55, 0.27, 0.49, 0.39, 0.45, 0.39, 0.3, 0.7, 0.3 },
            }, entryPath),
        },
        {
            id = "galgann",
            title = "Galgann Firehammer",
            level = "vault",
            floors = northFloors,
            bosses = { { 7291, 552, name = "Galgann Firehammer" } },
            rooms = { dig },
            leaves = { "dwarves", "revelosh", "ironaya", "sentinel", "keeper" },
            way = join({ "Segui la galleria verso ovest" }, northWay),
            path = join({ { 0.62, 0.86, 0.36, 0.86, 0.28, 0.79 } }, northPath),
            quests = {
                { 2339, "il rubino è nella Shadowforge Cache, qui" },
                { 2418, "le Power Stone cadono dai nani di questa zona" },
            },
            tip = "Aprendo la Shadowforge Cache escono quattro élite.",
        },
        {
            id = "grimlok",
            title = "Grimlok",
            level = "vault",
            floors = northFloors,
            bosses = { { 4854, 553, name = "Grimlok" } },
            rooms = { stone },
            leaves = { "dwarves", "revelosh", "ironaya", "sentinel", "keeper", "galgann" },
            way = join({
                "Da Dig Three esci a est, poi a nord",
                [stone] = "In fondo, a ovest",
                [crafters] = "Torna allo Stone Vault, a ovest",
            }, northWay),
            path = join({
                { 0.28, 0.79, 0.34, 0.78, 0.34, 0.58, 0.25, 0.43, 0.15, 0.52 },
                [stone] = { 0.33, 0.58, 0.25, 0.43, 0.15, 0.52 },
                [crafters] = { 0.77, 0.67, 0.65, 0.73, 0.52, 0.64, 0.33, 0.58, 0.25, 0.43, 0.15, 0.52 },
            }, northPath),
            quests = { { 2339, "prendi lo zaffiro da Grimlok" } },
        },
        {
            id = "keepers",
            title = "I quattro Stone Keeper",
            level = "vault",
            floors = northFloors,
            bosses = { { "keepers" } },
            rooms = { crafters },
            over = { seat },
            way = join({
                "A est, nella Hall of the Crafters",
                [crafters] = "Toccate l'altare nella seconda sala",
            }, northWay),
            path = join({
                { 0.16, 0.5, 0.25, 0.43, 0.33, 0.58, 0.52, 0.64, 0.65, 0.73, 0.77, 0.67 },
                [crafters] = { 0.77, 0.62, 0.75, 0.52, 0.68, 0.4 },
            }, northPath),
            tip = "Prima liberate la sala. Morti i quattro si apre la strada per Archaedas.",
        },
        {
            id = "archaedas",
            title = "Archaedas",
            level = "seat",
            floors = join({ [dig] = "vault", [stone] = "vault", [crafters] = "vault" }, northFloors),
            bosses = { { 2748, 554, name = "Archaedas" } },
            rooms = { seat },
            leaves = {
                "paladin",
                "dwarves",
                "revelosh",
                "ironaya",
                "sentinel",
                "keeper",
                "galgann",
                "grimlok",
                "keepers",
            },
            way = join({
                "Scendi dalla Hall of the Crafters",
                [dig] = "A nord, poi Hall of the Crafters",
                [stone] = "A est, nella Hall of the Crafters",
                [crafters] = "Oltre l'altare a nord, poi giù",
                [seat] = "Sala libera, poi l'altare in tre",
            }, northWay),
            path = join({
                { 0.72, 0.42, 0.8, 0.66, 0.56, 0.83, 0.4, 0.62 },
                [dig] = { 0.28, 0.79, 0.34, 0.78, 0.45, 0.64, 0.65, 0.73, 0.77, 0.67 },
                [stone] = { 0.33, 0.58, 0.52, 0.64, 0.65, 0.73, 0.77, 0.67 },
                [crafters] = { 0.65, 0.32, 0.6, 0.15, 0.6, 0.06, 0.8, 0.06, 0.83, 0.12, 0.83, 0.36 },
                [seat] = { 0.52, 0.8, 0.4, 0.6 },
            }, northPath),
            quests = { { 2339, "prendi la Power Source da Archaedas" } },
            tip = "Le statue si svegliano di continuo: uno di voi raccoglie i nuovi arrivati.",
        },
    },
    floors = {
        { "hall", "Entrata" },
        { "caves", "Caverne" },
        { "vault", "Volta" },
        { "seat", "Finale" },
    },
    levels = {
        hall = map(maps.hall, {
            [keepers] = { 0.67, 0.373, 330, 200 },
            [lodge] = { 0.67, 0.86, 190, 100 },
            [model] = { 0.29, 0.39, 160, 170 },
        }),
        caves = map(maps.caves, {
            [echomok] = { 0.13, 0.62, 146, 140 },
            [temple] = { 0.78, 0.25, 190, 120 },
        }),
        vault = map(maps.vault, {
            [dig] = { 0.22, 0.79, 130, 130 },
            [stone] = { 0.21, 0.52, 230, 170 },
            [crafters] = { 0.71, 0.5, 190, 250 },
        }),
        seat = map(maps.seat, { [seat] = { 0.37, 0.53, 270, 250 } }),
    },
}
