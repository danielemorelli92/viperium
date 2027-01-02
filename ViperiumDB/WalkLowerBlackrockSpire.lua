local _, addon = ...
-- The way through Lower Blackrock Spire for the window that follows the group.
-- Format in WalkSunkenTemple.lua.
--
-- "Hordemar City" is the name of most passages, on every floor: it tells the
-- floor only together with the step in front. The other rooms have a name of
-- their own. The maps are those of the guide (DungeonGuideHigh.lua), and the ways
-- are in pixels of the client's floors.
local maps = addon.LowerBlackrockSpireMaps
addon.LowerBlackrockSpireMaps = nil

local function way(text)
    return { addon.DungeonPlans.points(text) }
end

local city, mokdoom, tazz = "Hordemar City", "Mok'Doom", "Tazz'Alaor"
local tunnels, storehouse = "Skitterweb Tunnels", "The Storehouse"
local lair, chamber = "Halycon's Lair", "Chamber of Battle"

local overBridge = "386,392 440,384 498,386 573,386 590,392 590,352 580,341 541,341"
local toStorehouse = "426,537 530,537 530,560 540,565"
local toRamps = "399,537 399,490 384,486 350,484 350,450 366,438 366,408 398,402"

addon.DungeonWalkData.lowerBlackrockSpire = {
    known = { city, mokdoom, tazz, tunnels, storehouse, lair, chamber },
    ending = "Per il Seal of Ascension servono le gemme di Omokk, Voone e Wyrmthalak.",
    steps = {
        {
            id = "omokk",
            title = "Highlord Omokk",
            level = "ogres",
            quests = {
                { 4867, "prendete la testa di Omokk e la picca" },
                { 4742, "Gemstone of Spirestone, da Omokk" },
                { 4903, "Omokk è uno dei tre bersagli" },
                { 8994, "40 Blackrock Bracers: dagli orchi, da qui in poi" },
            },
            tip = "Volete Urok? Servono la testa di Omokk e la picca nella sala degli ogre.",
            bosses = { { 9196, 267, name = "Highlord Omokk" } },
            rooms = { mokdoom },
            way = { "A metà sala a destra, giù, poi ponte" },
            -- The whole way: it is long, and the group starts at its other end.
            zoom = 442,
            path = {
                way(
                    "268,256 367,256 369,284 385,290 386,320 398,321 406,314 410,304 440,303 474,294 500,274 522,248 536,262 552,284 655,284 662,300 662,345 655,410 590,410 575,386 498,386 440,384 386,392"
                ),
            },
        },
        {
            id = "voshgajin",
            title = "Shadow Hunter Vosh'gajin",
            level = "trollsUp",
            floors = { [mokdoom] = "ogres", [city] = "ogres" },
            quests = {
                { 4788, "Fifth Mosh'aru Tablet, vicino a lei" },
                { 4981, "cercate Bijou in queste sale" },
            },
            bosses = { { 9236, 268, name = "Shadow Hunter Vosh'gajin" } },
            rooms = { tazz },
            way = {
                "Scendi dai troll",
                [mokdoom] = "Ripassa il ponte, poi a sinistra e giù",
                [city] = "Dopo il ponte a sinistra, poi giù",
                [tazz] = "Attraversa la sala, poi la scala a sud",
            },
            path = {
                way("578,341 535,341 535,365 555,400 556,466"),
                [mokdoom] = way(overBridge),
                [city] = way(overBridge),
            },
        },
        {
            id = "voone",
            title = "War Master Voone",
            level = "trollsDown",
            quests = {
                { 4788, "Sixth Mosh'aru Tablet, vicino a lui" },
                { 4742, "Gemstone of Smolderthorn, da Voone" },
                { 4903, "Voone è uno dei tre bersagli" },
                { 4982, "cercate gli oggetti di Bijou su questo piano" },
            },
            bosses = { { 9237, 269, name = "War Master Voone" } },
            rooms = { tazz },
            way = {
                "Torna nella sala, poi rampa giù a est",
                [tazz] = "Indietro, rampa a est, poi a ovest",
            },
            path = { way("578,428 560,411 523,411 523,366") },
        },
        {
            id = "grayhoof",
            title = "Mor Grayhoof",
            level = "trollsDown",
            needs = { 8966, 8989 },
            bosses = { { 16080, name = "Mor Grayhoof" } },
            rooms = { tazz },
            way = { "Da Voone, usa il Brazier" },
            path = { way("578,428 560,411 523,411 523,366") },
            quests = { { 8966, "prendi il pezzo dell'amuleto" }, { 8989, "prendi il pezzo dell'amuleto" } },
        },
        {
            id = "smolderweb",
            title = "Mother Smolderweb",
            level = "worgs",
            floors = { [tazz] = "trollsDown" },
            quests = {
                { 4862, "15 Spire Spider Egg: sono in questi cunicoli" },
                { 4866, "fatevi avvelenare e non togliete il veleno" },
            },
            bosses = { { 10596, 270, name = "Mother Smolderweb" } },
            rooms = { tunnels },
            way = {
                "Segui le ragnatele: è in cima",
                [tazz] = "Angolo a nord-est, poi gira attorno",
                [tunnels] = "Sali fra le ragnatele: è in cima",
            },
            path = {
                way("654,464 654,494 621,497"),
                [tazz] = way(
                    "523,366 523,411 560,411 655,352 664,340 664,317 515,317 515,342 480,342 480,430 500,466 632,469"
                ),
            },
        },
        {
            id = "urok",
            title = "Urok Doomhowl",
            level = "worgs",
            optional = true,
            during = { "zigris" },
            aside = "Urok: testa di Omokk",
            quests = {
                { 4867, "testa di Omokk sulla picca, poi le ondate" },
            },
            bosses = { { 10584, 271, name = "Urok Doomhowl" } },
            way = { "Nella sala dopo i ragni" },
            path = { way("621,497 581,498 516,499 497,494 480,482 468,462 462,440 454,424 454,364") },
        },
        {
            id = "zigris",
            title = "Quartermaster Zigris",
            level = "worgs",
            zoom = 344,
            bosses = { { 9736, 272, name = "Quartermaster Zigris" } },
            rooms = { storehouse },
            way = {
                "Sala di Urok, corridoio, poi a sinistra",
                [lair] = "Esci: è all'altro capo del corridoio",
            },
            path = {
                way(
                    "621,497 581,498 516,499 497,494 480,482 468,462 462,440 454,424 454,360 426,360 426,494 "
                        .. toStorehouse
                ),
                [lair] = way("379,563 379,537 " .. toStorehouse),
            },
        },
        {
            id = "halycon",
            title = "Halycon, poi Gizrul",
            level = "worgs",
            quests = {
                { 4724, "Halycon è il bersaglio" },
                { 4729, "usate la gabbia su un cucciolo" },
            },
            tip = "Bevete prima: morto Halycon, Gizrul vi arriva subito addosso.",
            bosses = {
                { 10220, 274, name = "Halycon" },
                { 10268, 273, name = "Gizrul the Slavener" },
            },
            rooms = { lair },
            way = { "Indietro: all'altro capo del corridoio" },
            path = { way("540,565 530,560 530,537 379,537 379,563") },
        },
        {
            id = "wyrmthalak",
            title = "Overlord Wyrmthalak",
            level = "arena",
            floors = { [lair] = "worgs", [storehouse] = "worgs", [city] = "worgs" },
            quests = {
                { 4742, "Gemstone of Bloodaxe, da Wyrmthalak" },
                { 4903, "Wyrmthalak è uno dei tre bersagli" },
            },
            bosses = { { 9568, 275, name = "Overlord Wyrmthalak" } },
            rooms = { chamber },
            way = {
                "Sempre dritto fino all'arena",
                [lair] = "Esci, poi su per le rampe a nord",
                [storehouse] = "Corridoio a ovest, poi a destra le rampe",
                [city] = "Oltre i worg, su per le rampe",
            },
            path = {
                way("412,403 577,405"),
                [lair] = way("379,563 379,537 " .. toRamps),
                [storehouse] = way("540,565 530,560 530,537 " .. toRamps),
                [city] = way(toRamps),
            },
        },
    },
    floors = {
        { "ogres", "Ogre" },
        { "trollsUp", "Troll su" },
        { "trollsDown", "Troll giù" },
        { "worgs", "Ragni e worg" },
        { "arena", "Fine" },
    },
    levels = {
        ogres = addon.DungeonPlans.map(maps.ogres),
        trollsUp = addon.DungeonPlans.map(maps.trollsUp),
        trollsDown = addon.DungeonPlans.map(maps.trollsDown),
        worgs = addon.DungeonPlans.map(maps.worgs),
        arena = addon.DungeonPlans.map(maps.arena),
    },
}

-- After a wipe: the ramps from a floor to the next one, and the way from
-- Vosh'gajin to the one that goes down.
local walk = addon.DungeonWalkData.lowerBlackrockSpire
walk.back = {
    roads = {
        { "trollsUp", way("556,466 555,410 562,389 596,389 596,428 580,428") },
        { "trollsDown", way("578,428 655,352") },
    },
    links = {
        { "ogres", 541, 341, "trollsUp", 578, 341 },
        { "trollsUp", 580, 428, "trollsDown", 578, 428 },
        { "trollsDown", 632, 469, "worgs", 654, 464 },
        { "worgs", 398, 402, "arena", 412, 403 },
    },
}
addon.DungeonPlans.place(walk)
