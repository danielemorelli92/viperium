local _, addon = ...
-- The ways through Maraudon for the window that follows the group. Format in
-- WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The rooms are the names of the client's building data; none was seen in the
-- game yet. "Foulspore Cavern" and "The Wicked Grotto" stand for more places, so
-- no step goes by them alone. The place of Celebras and the tunnels of the last
-- part seem to have no name: there the steps follow the kills.
local maps = addon.MaraudonMaps
addon.MaraudonMaps = nil

local cavern, hollow = "Foulspore Cavern", "The Noxious Hollow"
local grotto, seat = "The Wicked Grotto", "Vyletongue Seat"
local poison, earth, grave = "Poison Falls", "Earth Song Falls", "Zaetar's Grave"

local function map(drawing, rooms)
    return {
        ground = drawing.ground,
        height = drawing.height,
        shapes = drawing.shapes,
        tokens = drawing.tokens,
        rooms = rooms,
    }
end

-- The last part is the same for every way.
local function way(...)
    local steps = { ... }
    for _, id in ipairs({ "gizlock", "landslide", "theradras", "rotgrip" }) do
        steps[#steps + 1] = id
    end
    return steps
end

-- From the Poison Falls, and from the seat, to the jump.
local jump = { 0.38, 0.72, 0.29, 0.76, 0.2, 0.65, 0.1, 0.7 }
local seatToJump = { 0.47, 0.86, 0.44, 0.935, 0.29, 0.935, 0.29, 0.76, 0.2, 0.65, 0.1, 0.7 }

-- From the arrival below the falls to the bridge.
local toBridge = { 0.16, 0.26, 0.2, 0.5, 0.6, 0.5 }

local function onward(...)
    local path = {}
    for _, list in ipairs({ toBridge, { ... } }) do
        for _, value in ipairs(list) do
            path[#path + 1] = value
        end
    end
    return path
end

local carvings = "Theradric Crystal Carving da quasi tutti i nemici"

addon.DungeonWalkData.maraudon = {
    known = { cavern, hollow, grotto, seat, poison, earth, grave },
    ending = "Per uscire conviene l'Hearthstone: a piedi non si torna indietro.",
    routes = {
        {
            id = "orange",
            name = "Lato arancione",
            about = "Entrata dei cristalli arancioni: Noxxion, Razorlash, poi fino in fondo.",
            steps = way("noxxion", "razorlash", "meshlok", "celebras", "ritual"),
            detours = { "meshlok" },
        },
        {
            id = "purple",
            name = "Lato viola",
            about = "Entrata dei cristalli viola: Vyletongue, poi fino in fondo.",
            steps = way("vyletongue", "meshlok", "celebras", "ritual"),
            detours = { "meshlok" },
        },
        {
            id = "both",
            name = "Tutti e due i lati",
            about = "Entrate dall'arancione. È il giro completo, quello per ottenere lo scettro.",
            quest = 7044,
            questText = "Hai la missione",
            steps = way("noxxion", "razorlash", "vyletongue", "meshlok", "celebras", "ritual"),
            detours = { "meshlok" },
        },
        {
            id = "scepter",
            name = "Con lo scettro",
            about = "Dal portale al centro: solo gli ultimi quattro boss. Il giro più corto.",
            item = 17191,
            itemText = "Hai lo scettro",
            steps = way(),
        },
    },
    steps = {
        {
            id = "noxxion",
            title = "Noxxion",
            level = "caves",
            bosses = { { 13282, 422, name = "Noxxion" } },
            rooms = { hollow },
            way = {
                "Gira attorno alla grotta, poi a nord",
                [grotto] = "Rientra dal portale arancione",
                [seat] = "Rientra dal portale arancione",
                [poison] = "Torna a nord, oltre Razorlash",
            },
            path = {
                {
                    0.78,
                    0.18,
                    0.66,
                    0.18,
                    0.66,
                    0.28,
                    0.5,
                    0.38,
                    0.6,
                    0.48,
                    0.7,
                    0.38,
                    0.6,
                    0.28,
                    0.54,
                    0.26,
                    0.54,
                    0.16,
                    0.46,
                    0.13,
                },
                [poison] = { 0.2, 0.5, 0.2, 0.37, 0.4, 0.37, 0.4, 0.18 },
            },
            quests = {
                { 7044, "prendi la Celebrian Rod da Noxxion" },
                { 7067, "usa l'amuleto su Veng, vicino alla pozza" },
                { 7029, "usa la fiala sulle Vylestem Vine, poi 8 Noxxious Scion" },
                { 7028, carvings },
            },
        },
        {
            id = "razorlash",
            title = "Razorlash",
            level = "caves",
            leaves = { "noxxion" },
            bosses = { { 12258, 423, name = "Razorlash" } },
            way = {
                "Dalla pozza a sud, poi in fondo a ovest",
                [grotto] = "Alle Poison Falls, poi a nord",
                [seat] = "Alle Poison Falls, poi a nord",
                [poison] = "Torna su dal lato nord",
            },
            path = {
                { 0.4, 0.18, 0.4, 0.37, 0.2, 0.37 },
                [grotto] = { 0.29, 0.935, 0.29, 0.76, 0.2, 0.5, 0.2, 0.4 },
                [seat] = { 0.44, 0.935, 0.29, 0.935, 0.29, 0.76, 0.2, 0.5, 0.2, 0.4 },
                [poison] = { 0.29, 0.6, 0.2, 0.5, 0.2, 0.4 },
            },
            quests = { { 7029, "8 Noxxious Scion: finiscili prima di uscire da qui" } },
        },
        {
            id = "vyletongue",
            title = "Lord Vyletongue",
            level = "caves",
            bosses = { { 12236, 424, name = "Lord Vyletongue" } },
            rooms = { seat },
            way = {
                "Alle Poison Falls, poi la grotta a sud",
                [grotto] = "Resta in alto, fino a Vyletongue Seat",
                [seat] = "È nella parte nord della sala",
                [poison] = "Segui il bordo, poi la grotta a sud",
            },
            path = {
                { 0.2, 0.4, 0.2, 0.5, 0.4, 0.5, 0.48, 0.6, 0.38, 0.72, 0.29, 0.76, 0.29, 0.935, 0.44, 0.935 },
                [grotto] = {
                    0.92,
                    0.71,
                    0.72,
                    0.71,
                    0.72,
                    0.6,
                    0.62,
                    0.6,
                    0.62,
                    0.935,
                    0.5,
                    0.935,
                },
                [seat] = { 0.62, 0.935, 0.47, 0.935, 0.47, 0.86 },
            },
            quests = {
                { 7044, "prendi il Celebrian Diamond da Vyletongue" },
                { 7067, "usa l'amuleto su Maraudos, vicino all'entrata viola" },
                { 7028, carvings },
            },
            tip = "Attorno a lui ci sono satiri invisibili: avanzate piano. Se cadete, vi segue tutto il piano di sotto.",
        },
        {
            id = "meshlok",
            title = "Meshlok the Harvester",
            level = "caves",
            aside = "Meshlok (raro)",
            during = { "vyletongue", "celebras" },
            bosses = { { 12237, name = "Meshlok the Harvester" } },
            way = { "Gira attorno alle Poison Falls, in alto" },
            path = { { 0.2, 0.5, 0.4, 0.5, 0.48, 0.6, 0.38, 0.72, 0.29, 0.76 } },
            tip = "È raro: se non lo vedete, saltatelo.",
        },
        {
            id = "celebras",
            title = "Celebras the Cursed",
            level = "caves",
            leaves = { "noxxion", "razorlash", "vyletongue", "meshlok" },
            bosses = { { 12225, 425, name = "Celebras the Cursed" } },
            over = { earth },
            way = {
                "Dalle Poison Falls salta giù a ovest",
                [grotto] = "Esci alle Poison Falls, salta a ovest",
                [seat] = "Esci a ovest, poi salta dalle cascate",
                [poison] = "Vai al bordo a sud-ovest e salta giù",
            },
            path = { jump, [grotto] = seatToJump, [seat] = seatToJump },
            signs = { { { "fall", 0.2, 0.68, 50, 50, "safe" } } },
            quests = { { 7044, "morto lui, parla con Celebras the Redeemed", true } },
            tip = "Il salto è senza ritorno: prima finite l'altro lato, se vi serve.",
        },
        {
            id = "ritual",
            title = "Lo scettro di Celebras",
            level = "caves",
            needs = { 7044, 7046 },
            bosses = { { "ritual", item = 17191 } },
            over = { earth },
            way = { "Parla con Celebras the Redeemed" },
            signs = { { { "ring", 0.075, 0.7, 82, 82, "gold" } } },
            quests = {
                { 7044, "consegna qui Celebrian Rod e Celebrian Diamond", true },
                { 7046, "seguilo e leggi l'incantesimo quando lo chiede", true },
            },
            tip = "Va fatto prima di scendere. Con lo scettro, la prossima volta saltate i due lati.",
        },
        {
            id = "gizlock",
            title = "Tinkerer Gizlock",
            level = "falls",
            leaves = { "celebras", "ritual" },
            bosses = { { 13601, 427, name = "Tinkerer Gizlock" } },
            way = {
                "Giù dalla cascata, rampa 1, poi scendi",
                [earth] = "Grotta di fronte, rampa 1, poi scendi",
                [grave] = "Torna al ponte, giù fino alla rampa 1",
            },
            path = {
                { 0.16, 0.26, 0.2, 0.5, 0.36, 0.5, 0.36, 0.1, 0.88, 0.1, 0.88, 0.3 },
                [grave] = { 0.3, 0.8, 0.6, 0.8, 0.6, 0.5, 0.36, 0.5, 0.36, 0.1, 0.88, 0.1, 0.88, 0.3 },
            },
            tip = "È una deviazione: se avete fretta, «Salta» e su per la rampa 2.",
        },
        {
            id = "landslide",
            title = "Landslide",
            level = "falls",
            leaves = { "celebras", "ritual" },
            bosses = { { 12203, 426, name = "Landslide" } },
            way = {
                "Rampa 2, passa il ponte, poi a destra",
                [grave] = "Torna su al ponte, in cima",
            },
            path = {
                { 0.88, 0.3, 0.88, 0.1, 0.36, 0.1, 0.36, 0.5, 0.6, 0.5, 0.6, 0.36 },
                [earth] = onward(0.6, 0.36),
                [grave] = { 0.3, 0.8, 0.6, 0.8, 0.6, 0.36 },
            },
            quests = {
                { 96776, "clicca lo Shard of Pure Light, dietro Landslide" },
                { 7028, carvings },
            },
        },
        {
            id = "theradras",
            title = "Princess Theradras",
            level = "falls",
            leaves = { "celebras", "ritual" },
            bosses = { { 12201, 429, name = "Princess Theradras" } },
            rooms = { grave },
            way = {
                "Torna al ponte, poi dall'altra parte",
                [earth] = "Rampe 1 e 2, passa il ponte, a sinistra",
            },
            path = {
                { 0.6, 0.36, 0.6, 0.8, 0.24, 0.8 },
                [earth] = onward(0.6, 0.8, 0.24, 0.8),
            },
            quests = { { 7064, "sconfiggi la principessa" } },
        },
        {
            id = "rotgrip",
            title = "Rotgrip",
            level = "falls",
            bosses = { { 13596, 428, name = "Rotgrip" } },
            way = {
                "Salta in acqua dal ponte di Theradras",
                [earth] = "Rampe 1 e 2, a sinistra, poi in acqua",
            },
            path = {
                { 0.24, 0.8, 0.44, 0.8, 0.44, 0.86 },
                [earth] = onward(0.6, 0.8, 0.44, 0.8, 0.44, 0.86),
            },
            quests = { { 93404, "riempi la fiala nell'acqua di Rotgrip" } },
            tip = "Prima di saltare parlate con Zaetar's Spirit, dove è morta Theradras: dà la missione Seed of Life.",
        },
    },
    floors = { { "caves", "I due lati" }, { "falls", "In fondo" } },
    levels = {
        caves = map(maps.caves, {
            [cavern] = { 0.6, 0.38, 166, 128 },
            [hollow] = { 0.43, 0.16, 150, 126 },
            [grotto] = { 0.67, 0.72, 120, 160 },
            [seat] = { 0.47, 0.86, 130, 110 },
            [poison] = { 0.33, 0.6, 220, 160 },
        }),
        falls = map(maps.falls, {
            [earth] = { 0.16, 0.26, 140, 160 },
            [grave] = { 0.3, 0.83, 330, 140 },
        }),
    },
}

-- After a wipe: with the scepter there is a portal, without it the pool of Celebras.
local scepter = "Con lo scettro usate il portale"
addon.DungeonWalkData.maraudon.back = {
    links = {
        { "caves", 0.1, 0.7, "falls", 0.16, 0.26 },
        { "caves", 0.78, 0.18, "falls", 0.16, 0.26, need = "ritual", way = scepter },
        { "caves", 0.92, 0.71, "falls", 0.16, 0.26, need = "ritual", way = scepter },
    },
}
for _, route in ipairs(addon.DungeonWalkData.maraudon.routes) do
    if route.id == "purple" then
        route.portal = { "caves", 0.92, 0.71 }
    end
end
