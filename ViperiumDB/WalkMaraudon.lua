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

-- The ways are in pixels of the floor, as the maps (DungeonPlans.place).
local points, map = addon.DungeonPlans.points, addon.DungeonPlans.map

-- The last part is the same for every way.
local function way(...)
    local steps = { ... }
    for _, id in ipairs({ "gizlock", "landslide", "theradras", "rotgrip" }) do
        steps[#steps + 1] = id
    end
    return steps
end

-- From the end of Razorlash's tunnel along the Poison Falls to the jump.
local edge = " 260,296 290,294 338,294 374,314 394,342 412,366 416,384 402,401 382,416 362,440 346,446"
    .. " 314,437 292,444 270,464 250,493"
local jump = " 236,463 213,428 196,408 180,399"
-- From the seat to the falls.
local fromSeat = "378,470 378,492 362,505 336,510 320,522 313,534 310,569 303,592 288,598 268,586 262,566"
    .. " 268,536 262,514 250,493"
-- The way from the falls back to the tunnel of Razorlash.
local toTunnel = " 270,464 292,444 314,437 346,446 362,440 382,416 402,401 416,384 412,366 394,342 374,314"
    .. " 338,294 290,294 260,296 226,308 214,296 216,274 213,254 200,238 170,227"
-- Ramp 1 from the fall, up to where the road to Gizlock leaves.
local ramp = "280,246 294,266 302,327 314,404 338,406 352,391 364,384 382,387 408,400 424,404 442,401"
    .. " 454,390 455,376 444,372"
local toFork = " 430,383 416,390 409,416 400,421 384,417"
local toLandslide = " 368,397 366,382 379,365 398,355 403,335 413,326"
local toPrincess = " 409,434 432,453 456,448 461,466 456,484 441,498 421,507 392,520 361,526 318,520 262,522"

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
                    points(
                        "622,186 615,166 612,146 575,146 548,168 520,186 487,209 452,240 418,275 411,290 418,307 436,316 462,314 483,302 490,283 526,246 530,234 508,222 488,206 471,188 466,172 471,150 449,130 430,112 398,86 366,70"
                    ),
                },
                [poison] = {
                    points(
                        "250,493"
                            .. toTunnel
                            .. " 215,238 244,240 305,264 326,262 338,239 354,204 364,180 362,110 361,76"
                    ),
                },
            },
            quests = {
                { 7044, "prendi la Celebrian Rod da Noxxion" },
                { 7067, "usa l'amuleto su Veng: gira per la grotta" },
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
                {
                    points(
                        "361,76 362,110 364,180 354,204 338,239 326,262 305,264 259,244 215,238 180,228 168,226"
                    ),
                },
                [grotto] = { points("250,493" .. toTunnel) },
                [seat] = { points(fromSeat .. toTunnel) },
                [poison] = { points("250,493" .. toTunnel) },
            },
            quests = {
                { 7067, "usa l'amuleto su Veng: a volte è vicino a Razorlash" },
                { 7029, "8 Noxxious Scion: finiscili prima di uscire da qui" },
            },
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
                {
                    points(
                        "170,227 200,238 213,254 216,274 214,296 226,308"
                            .. edge
                            .. " 262,514 268,536 262,566 268,586 288,598 303,592 310,569 313,534 320,522 336,510 362,505 378,492 378,470"
                    ),
                },
                [grotto] = {
                    points(
                        "768,438 762,420 750,418 719,432 708,430 692,412 672,400 638,392 620,383 604,364 590,354 573,340 555,333 537,335 514,353 508,372 501,410 496,436 492,507 487,544 478,562 454,575 384,578 362,556 364,534 408,532 414,520 392,508 380,492 378,470"
                    ),
                },
                [seat] = { points("384,578 362,556 364,534 408,532 414,520 392,508 380,492 378,470") },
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
            path = { { points("226,308" .. edge .. " 252,460 258,424") } },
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
                [poison] = "Vai al bordo a ovest e salta giù",
            },
            path = {
                { points("226,308" .. edge .. jump) },
                [grotto] = { points(fromSeat .. jump) },
                [seat] = { points(fromSeat .. jump) },
            },
            quests = { { 7044, "morto lui, parla con Celebras the Redeemed", true } },
            tip = "Il salto è senza ritorno: prima finite l'altro lato, se vi serve.",
        },
        {
            id = "ritual",
            title = "Lo scettro di Celebras",
            level = "pool",
            needs = { 7044, 7046 },
            bosses = { { "ritual", item = 17191 } },
            over = { earth },
            way = { "Parla con Celebras the Redeemed" },
            path = { { points("275,36 256,54 248,70 246,88") } },
            signs = { { { "ring", 246, 92, 82, 82, "gold" } } },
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
            floors = { [grave] = "princess" },
            leaves = { "celebras", "ritual" },
            bosses = { { 13601, 427, name = "Tinkerer Gizlock" } },
            way = {
                "Giù dalla cascata, rampa 1, poi scendi",
                [earth] = "Grotta di fronte, rampa 1, poi scendi",
                [grave] = "Torna al ponte, giù fino alla rampa 1",
            },
            path = {
                {
                    points(
                        ramp
                            .. " 434,374 449,348 458,339 480,338 510,341 528,346 539,362 538,384 526,388 498,381 490,388 490,403 500,412 538,408 538,430"
                    ),
                },
                [grave] = {
                    points(
                        "318,520 361,526 392,520 421,507 441,498 456,484 461,466 456,448 432,453 409,434 384,417"
                    ),
                },
            },
            tip = "È una deviazione: se avete fretta, «Salta» e su per la rampa 2.",
        },
        {
            id = "landslide",
            title = "Landslide",
            level = "falls",
            floors = { [grave] = "princess" },
            leaves = { "celebras", "ritual" },
            bosses = { { 12203, 426, name = "Landslide" } },
            way = {
                "Rampa 2, passa il ponte, poi a destra",
                [grave] = "Torna su al ponte, in cima",
            },
            path = {
                { points(ramp .. toFork .. toLandslide) },
                [grave] = {
                    points(
                        "318,520 361,526 392,520 421,507 441,498 456,484 461,466 456,448 432,453 409,434 384,417"
                            .. toLandslide
                    ),
                },
            },
            quests = {
                { 96776, "clicca lo Shard of Pure Light, dietro Landslide" },
                { 7028, carvings },
            },
        },
        {
            id = "theradras",
            title = "Princess Theradras",
            level = "princess",
            floors = { [earth] = "falls" },
            leaves = { "celebras", "ritual" },
            bosses = { { 12201, 429, name = "Princess Theradras" } },
            rooms = { grave },
            way = {
                "Torna al ponte, poi dall'altra parte",
                [earth] = "Rampe 1 e 2, passa il ponte, a sinistra",
            },
            path = {
                { points("413,326 403,335 398,355 379,365 366,382 368,397 384,417" .. toPrincess) },
                [earth] = { points(ramp .. toFork .. " 409,434 432,453 452,449") },
            },
            quests = { { 7064, "sconfiggi la principessa" } },
        },
        {
            id = "rotgrip",
            title = "Rotgrip",
            level = "princess",
            floors = { [earth] = "falls" },
            bosses = { { 13596, 428, name = "Rotgrip" } },
            way = {
                "Salta in acqua dal ponte di Theradras",
                [earth] = "Rampe 1 e 2, a sinistra, poi in acqua",
            },
            path = {
                { points("262,522 318,520 361,526 384,530 408,546") },
                [earth] = { points(ramp .. toFork .. " 409,434 432,453 452,449") },
            },
            quests = { { 93404, "riempi la fiala nell'acqua di Rotgrip" } },
            tip = "Prima di saltare parlate con Zaetar's Spirit, dove è morta Theradras: dà la missione Seed of Life.",
        },
    },
    floors = {
        { "caves", "I due lati" },
        { "pool", "Celebras" },
        { "falls", "Rampe" },
        { "princess", "In fondo" },
    },
    levels = {
        caves = map(maps.caves),
        pool = map(maps.pool),
        falls = map(maps.falls, earth),
        princess = map(maps.princess, grave),
    },
}

-- After a wipe: with the scepter there is a portal, without it the jumps again.
local scepter = "Con lo scettro usate il portale"
local walk = addon.DungeonWalkData.maraudon
walk.back = {
    roads = { { "pool", { points("275,36 256,54 248,70 246,88 251,115 268,160 280,200 280,246") } } },
    links = {
        { "caves", 180, 399, "pool", 275, 36, way = "Dalle Poison Falls salta giù a ovest" },
        { "pool", 280, 246, "falls", 280, 246, way = "Oltre Celebras, giù dalla cascata" },
        { "falls", 384, 417, "princess", 384, 417 },
        { "caves", 622, 186, "falls", 280, 246, need = "ritual", way = scepter },
        { "caves", 768, 438, "falls", 280, 246, need = "ritual", way = scepter },
    },
}
for _, route in ipairs(walk.routes) do
    if route.id == "purple" then
        route.portal = { "caves", 768, 438 }
    end
end
addon.DungeonPlans.place(walk)
