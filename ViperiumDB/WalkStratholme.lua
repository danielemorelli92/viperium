local _, addon = ...
-- The ways through Stratholme for the window that follows the group: the side of
-- the living, the side of the undead, or one after the other.
-- Format in WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The rooms are the names of the client's building data; none was seen in the
-- game yet. "The Gauntlet" is the whole way of the three ziggurats: there the
-- steps follow the kills.
local maps = addon.StratholmeMaps
addon.StratholmeMaps = nil

local king, market, festival = "King's Square", "Market Row", "Festival Lane"
local crusaders, lights, bastion = "Crusaders' Square", "The Hall of Lights", "The Scarlet Bastion"
local hoard, throne = "The Hoard", "The Crimson Throne"
local elders, chapel, gauntlet = "Elders' Square", "Alonsus Chapel", "The Gauntlet"
local square, house = "Slaughter Square", "The Slaughter House"

-- The ways are in pixels of the floor, as the maps (DungeonPlans.place).
local points, map = addon.DungeonPlans.points, addon.DungeonPlans.map

-- The streets are on the map of the city, also for the steps in the bastion.
local streets = { [king] = "city", [market] = "city", [festival] = "city", [crusaders] = "city" }

local toMarket = "667,574 666,470 670,400 652,385 620,372 603,350 601,300 605,212 "
local west = "580,199 551,187 500,175 428,178 380,182 352,176"
local fromGate = { points(toMarket .. west) }
local toDoor = "352,176 348,198 340,212 326,226"
local gateToMarket = "916,208 850,214 822,190 822,128 772,118 732,130 682,164 605,206 "
local fromFestival = { points(gateToMarket .. west) }
local toBastion = { points(toDoor) }

-- From the door of the bastion: Malor, the crossing, then west the armory or south
-- the library.
local toMalor = "340,212 320,232 308,237 296,229 264,222 250,228 244,240 251,261 267,275 294,275 "
local toCrossing = "294,275 270,292 253,308 216,331 204,340 "
local toArmory = "204,340 177,357 163,367 151,372 138,357 120,331 100,331 "
local toLibrary = "204,340 222,372 209,387 234,448 218,466 234,494 250,503 272,498"

-- And back: out of the bastion, and through the city to the gate of the undead.
local toExit =
    "204,340 216,331 253,308 270,292 267,275 251,261 244,240 250,228 264,222 296,229 308,237 320,232 340,212"
local toGate = "380,182 428,178 500,175 551,187 580,199 605,206 682,164 732,130 772,118 822,128 822,190"
    .. " 850,214 916,208"

-- The way of a step in the bastion: the streets first, then `inside`; `last` from the
-- throne.
local function through(inside, last)
    return {
        inside,
        [throne] = last,
        [king] = fromGate,
        [market] = { points("605,206 " .. west .. " 348,198 340,212 326,226") },
        [festival] = fromFestival,
        [crusaders] = toBastion,
    }
end

local function captions(inside, last)
    return {
        inside,
        [throne] = last,
        [king] = "A nord, poi a ovest per Market Row",
        [market] = "In fondo a ovest, poi il bastione",
        [festival] = "A ovest per Market Row fino in fondo",
        [crusaders] = "A sud-ovest: serve la Scarlet Key",
    }
end

-- From the living side Barthilas is still in front of the chapel.
local spot = addon.DungeonPlans.path(maps.undead, { 624, 494 })
local arrival = setmetatable({ tokens = {} }, { __index = maps.undead })
for index, token in ipairs(maps.undead.tokens) do
    arrival.tokens[index] = token[1] == 10435 and { 10435, spot[1], spot[2], text = "Barthilas" } or token
end

local toSquare = { points("677,148 632,161 598,159 576,139 569,112") }

local living = {
    "grimm",
    "malown",
    "unforgiven",
    "timmy",
    "malor",
    "hammersmith",
    "willey",
    "galford",
    "balnazzar",
    "jarien",
}
local undead =
    { "aurius", "nerubenkan", "anastari", "swordsmith", "maleki", "barthilas", "ramstein", "rivendare" }
local both = {}
for _, id in ipairs(living) do
    both[#both + 1] = id
end
both[#both + 1] = "key"
for _, id in ipairs(undead) do
    if id ~= "barthilas" then
        both[#both + 1] = id
    end
end

addon.DungeonWalkData.stratholme = {
    known = {
        king,
        market,
        festival,
        crusaders,
        lights,
        bastion,
        hoard,
        throne,
        elders,
        chapel,
        gauntlet,
        square,
        house,
    },
    routes = {
        {
            id = "living",
            name = "I viventi",
            about = "Dall'ingresso principale a Balnazzar. Uno di voi deve avere la Scarlet Key.",
            item = 7146,
            itemText = "Hai la chiave",
            steps = living,
            detours = { "grimm", "malown", "unforgiven", "hammersmith" },
            ending = "Per continuare dai non morti: cancello a est della città, poi cambiate percorso.",
        },
        {
            id = "undead",
            name = "I non morti",
            about = "Dall'ingresso di servizio a Baron Rivendare. Serve la Key to the City o un {ladro|Rogue} di livello 60.",
            item = 12382,
            itemText = "Hai la chiave",
            steps = undead,
            detours = { "aurius", "swordsmith" },
        },
        {
            id = "all",
            name = "Tutto",
            about = "Prima i viventi, poi i non morti passando dal cancello a est. È lungo: tenetevi la serata libera.",
            steps = both,
            detours = { "grimm", "malown", "unforgiven", "hammersmith", "swordsmith" },
        },
    },
    steps = {
        {
            id = "grimm",
            title = "Ezra Grimm",
            level = "city",
            aside = "Ezra Grimm",
            during = { "timmy" },
            bosses = { { 11058, 2797, name = "Ezra Grimm" } },
            way = { "Vicolo cieco a ovest di King's Square" },
            path = { { points("667,574 666,470 670,400 652,385 617,370 594,391 580,412 566,462") } },
            quests = { { 5214, "prendi il Grimm's Premium Tobacco" } },
            tip = "Compare toccando la scatola di tabacco: liberate prima la strada attorno.",
        },
        {
            id = "malown",
            title = "Postmaster Malown",
            level = "city",
            aside = "Postmaster Malown",
            during = { "timmy" },
            bosses = { { 11143, 2798, name = "Postmaster Malown" } },
            way = { "Aprite tre delle sei cassette postali" },
            tip = "Le chiavi le lascia lo Stratholme Courier. Ogni cassetta libera tre postini, la terza anche lui.",
        },
        {
            id = "unforgiven",
            title = "The Unforgiven",
            level = "city",
            aside = "The Unforgiven",
            during = { "timmy" },
            bosses = { { 10516, 472, name = "The Unforgiven" } },
            way = {
                "In cima a King's Square, poi a est",
                [market] = "All'estremità est di Market Row",
            },
            path = {
                { points(toMarket .. "682,164 726,130") },
                [market] = { points("605,206 682,164 726,130") },
            },
            tip = "Compare quando passate sotto l'arco, con altri spiriti.",
        },
        {
            id = "timmy",
            title = "Timmy the Cruel",
            level = "city",
            rooms = { crusaders },
            bosses = { { 10808, 474, name = "Timmy the Cruel" } },
            way = {
                "A nord, poi a ovest per Market Row",
                [market] = "In fondo alla strada, a ovest",
                [festival] = "A ovest, per tutta Market Row",
                [crusaders] = "Svuotate la piazza: arriva Timmy",
            },
            path = {
                fromGate,
                [market] = { points("605,206 " .. west) },
                [festival] = fromFestival,
                [crusaders] = { points("428,178 380,182 352,172") },
            },
            quests = {
                { 5243, "Holy Water nelle Supply Crate lungo le strade" },
                { 97179, "per Ott: 5 Holy Water dalle Supply Crate" },
                { 5282, "usa l'Egan's Blaster sui fantasmi, non ucciderli" },
                { 5212, "campioni di carne dai non morti, non dagli scheletri" },
            },
        },
        {
            id = "malor",
            title = "Malor the Zealous",
            level = "bastion",
            floors = streets,
            rooms = { lights },
            leaves = { "timmy", "grimm", "malown", "unforgiven" },
            bosses = { { 11032, 476, name = "Malor the Zealous" } },
            way = captions("Dopo la prima sala, nella stanza a est"),
            path = through({ points(toMalor) }),
            tip = "Prendete il Medallion of Faith dalla cassa accanto a lui: serve ad Aurius, dai non morti.",
        },
        {
            id = "hammersmith",
            title = "Crimson Hammersmith",
            level = "bastion",
            floors = streets,
            aside = "Crimson Hammersmith",
            during = { "willey" },
            bosses = { { 11120, 2796, name = "Crimson Hammersmith" } },
            way = captions("Nell'armeria: tocca i progetti a terra"),
            path = through({ points(toCrossing .. toArmory) }),
            tip = "Serve ai fabbri. Liberate prima la stanza: arriva insieme ad altri nemici.",
        },
        {
            id = "willey",
            title = "Cannon Master Willey",
            level = "bastion",
            floors = streets,
            rooms = { hoard },
            leaves = { "timmy", "malor" },
            bosses = { { 10997, 475, name = "Cannon Master Willey" } },
            way = captions("Dalla sala rotonda a ovest: l'armeria"),
            path = through({ points(toCrossing .. toArmory .. "95,345 101,366 90,382 74,388 54,364 46,348") }),
            tip = "Tenete le palle di cannone: servono contro i rinforzi.",
        },
        {
            id = "galford",
            title = "Archivist Galford",
            level = "bastion",
            floors = streets,
            leaves = { "timmy", "malor", "hammersmith" },
            bosses = { { 10811, 477, name = "Archivist Galford" } },
            -- In the hall of Balnazzar too: the Scarlet Archive is burnt and handed in
            -- before him, or his head does not drop.
            rooms = { throne },
            way = captions("Corridoio a sud, biblioteca a sinistra", "Prima Galford: la sala di fronte"),
            path = through({
                points(
                    "46,348 54,364 74,388 90,382 101,366 95,345 100,331 120,331 138,357 151,372 163,367 177,357 "
                        .. toLibrary
                ),
            }, { points("206,545 218,536 246,508 250,503 272,498") }),
            quests = {
                { 5251, "brucia lo Scarlet Archive sul tavolo dietro di lui" },
                { 5848, "il quadro è alla parete, in questa stanza" },
            },
        },
        {
            id = "balnazzar",
            title = "Dathrohan e Balnazzar",
            level = "bastion",
            floors = streets,
            rooms = { throne },
            leaves = { "timmy", "malor", "hammersmith", "willey", "galford", "grimm", "malown", "unforgiven" },
            bosses = { { 10813, 478, name = "Balnazzar" } },
            way = captions("La sala di fronte alla biblioteca"),
            path = through({ points("272,498 250,503 246,508 218,536 206,545") }),
            quests = {
                { 5251, "consegnala prima di lui: solo dopo cade la testa", true },
            },
        },
        {
            id = "jarien",
            title = "Jarien e Sothos",
            level = "bastion",
            floors = streets,
            needs = { 8968, 8991 },
            rooms = { throne },
            bosses = { { 16101, name = "Jarien" } },
            way = captions("Usa qui il Brazier of Beckoning"),
            path = through({ points("250,503 246,508 218,536 206,545") }),
            quests = { { 8968, "prendi il pezzo dell'amuleto" }, { 8991, "prendi il pezzo dell'amuleto" } },
        },
        {
            id = "key",
            title = "Barthilas e la chiave",
            level = "arrival",
            floors = {
                [king] = "city",
                [market] = "city",
                [festival] = "city",
                [crusaders] = "city",
                [bastion] = "bastion",
                [throne] = "bastion",
                [hoard] = "bastion",
                [lights] = "bastion",
            },
            rooms = { elders },
            over = { gauntlet, square, house },
            bosses = { { 10435, 482, name = "Magistrate Barthilas" } },
            way = {
                "Uscite dal bastione, cancello a est",
                [crusaders] = "Tutta Market Row, poi il cancello a est",
                [market] = "A est, poi il cancello in fondo",
                [king] = "In cima a nord, poi a est al cancello",
                [festival] = "Il cancello a est della strada",
                [elders] = "È davanti alla cappella: ha la chiave",
            },
            path = {
                { points("592,511 624,498") },
                [throne] = {
                    points(
                        "206,545 218,536 246,508 250,503 234,494 218,466 234,448 209,387 222,372 " .. toExit
                    ),
                },
                [bastion] = { points("250,503 234,494 218,466 234,448 209,387 222,372 " .. toExit) },
                [hoard] = {
                    points("101,366 95,345 100,331 120,331 138,357 151,372 163,367 177,357 " .. toExit),
                },
                [lights] = {
                    points("267,275 251,261 244,240 250,228 264,222 296,229 308,237 320,232 340,212"),
                },
                [crusaders] = { points("340,212 348,198 352,176 " .. toGate) },
                [market] = { points(toGate) },
                [king] = {
                    points(
                        "620,372 603,350 601,300 605,206 682,164 732,130 772,118 822,128 822,190 850,214 916,208"
                    ),
                },
                [festival] = { points("822,128 822,190 850,214 916,208") },
            },
            tip = "Di solito si passa senza chiave. Se è chiuso: Key to the City o {ladro|Rogue} (300 di {Scasso|Lockpicking}).",
            tips = {
                [elders] = "Uccidetelo prima di proseguire: la sua chiave apre il cancello a nord, verso gli ziggurat.",
            },
        },
        {
            id = "aurius",
            title = "Aurius",
            level = "undead",
            aside = "Aurius, col medaglione",
            during = { "nerubenkan" },
            quests = { { 5122, "portagli il Medallion of Faith" } },
            rooms = { chapel },
            over = { square, house },
            bosses = { { "aurius" } },
            way = { "Nella cappella, a est della piazza", [chapel] = "Dai il Medallion of Faith ad Aurius" },
            path = { { points("661,592 664,586 684,574 688,562 677,530 664,508 676,492") } },
            signs = { { { "ring", 678, 488, 66, 66, "gold" } } },
            tip = "Consegnatelo prima di Rivendare: Aurius combatte con voi.",
        },
        {
            id = "nerubenkan",
            title = "Nerub'enkan",
            level = "undead",
            over = { square, house },
            bosses = { { 10437, 480, name = "Nerub'enkan" } },
            way = {
                "Cancello a nord, poi a ovest",
                [gauntlet] = "A sinistra: il primo ziggurat",
            },
            path = {
                {
                    points(
                        "661,592 664,586 684,574 688,562 677,530 650,500 634,452 617,394 648,368 650,350 632,322 612,307 574,302"
                    ),
                },
                [gauntlet] = { points("617,394 648,368 650,350 632,322 612,307 574,302") },
            },
            quests = {
                { 8945, "da quel cancello avete 45 minuti: non fermatevi" },
                { 5213, "cerca gli Scourge Data nello ziggurat" },
                { 5243, "Holy Water nelle Supply Crate lungo le strade" },
                { 97179, "per Ott: 5 Holy Water dalle Supply Crate" },
                { 5212, "campioni di carne dai non morti, non dagli scheletri" },
            },
            tip = "Morto lui, entrate nello ziggurat e uccidete tutti gli Acolyte.",
        },
        {
            id = "anastari",
            title = "Baroness Anastari",
            level = "undead",
            over = { square, house },
            bosses = { { 10436, 479, name = "Baroness Anastari" } },
            way = {
                "Il secondo ziggurat, a est",
                [gauntlet] = "In fondo alla strada, a est",
            },
            path = { { points("574,302 612,307 670,326 714,322 756,304") } },
            quests = { { 5213, "cerca gli Scourge Data nello ziggurat" } },
            tip = "Poi tutti gli Acolyte nello ziggurat. Stonespine, raro, fa la ronda su questa strada.",
        },
        {
            id = "swordsmith",
            title = "Black Guard Swordsmith",
            level = "undead",
            aside = "Black Guard Swordsmith",
            during = { "anastari", "maleki" },
            bosses = { { 11121, 2795, name = "Black Guard Swordsmith" } },
            way = { "Vicino ad Anastari: progetti a terra" },
            path = { { points("574,302 612,307 670,326 714,344") } },
            tip = "Serve ai fabbri: compare toccando i progetti.",
        },
        {
            id = "maleki",
            title = "Maleki the Pallid",
            level = "slaughter",
            over = { square, house },
            leaves = { "swordsmith" },
            bosses = { { 10438, 481, name = "Maleki the Pallid" } },
            way = {
                "Il terzo ziggurat, a nord",
                [gauntlet] = "Sali a nord: il terzo ziggurat",
            },
            path = { { points("756,304 736,294 701,248 681,211 676,176 682,142") } },
            quests = {
                { 5213, "cerca gli Scourge Data nello ziggurat" },
                { 84330, "prendi la Necrotic Runestone" },
            },
            tip = "Finiti gli Acolyte dei tre ziggurat si apre la piazza del mattatoio.",
        },
        {
            id = "barthilas",
            title = "Magistrate Barthilas",
            level = "slaughter",
            bosses = { { 10435, 482, name = "Magistrate Barthilas" } },
            way = { "A ovest, al cancello della piazza" },
            path = { toSquare },
            tip = "È scappato qui quando avete aperto l'ingresso di servizio. Lascia lo stesso la Key to the City.",
        },
        {
            id = "ramstein",
            title = "Ramstein the Gorger",
            level = "slaughter",
            rooms = { square },
            over = { house },
            leaves = { "barthilas", "swordsmith" },
            bosses = { { 10439, 483, name = "Ramstein the Gorger" } },
            way = {
                "Oltre Barthilas, nella piazza a ovest",
                [square] = "Abomini uno alla volta, poi esce lui",
            },
            path = {
                { points("569,112 556,120 514,126 470,128") },
                [square] = { points("514,126 470,128") },
            },
            quests = { { 6163, "prendi la testa di Ramstein" } },
            tip = "Morto lui non sedetevi: arrivano subito gli scheletri, poi le guardie del barone.",
        },
        {
            id = "rivendare",
            title = "Baron Rivendare",
            level = "slaughter",
            rooms = { house },
            leaves = { "barthilas" },
            bosses = { { 10440, 484, name = "Baron Rivendare" } },
            way = {
                "La porta a ovest della piazza",
                [square] = "Scheletri, guardie, poi la porta a ovest",
            },
            path = { { points("470,128 436,132 400,136") } },
            quests = {
                { 8945, "poi libera Ysida Harmon dalla gabbia" },
                { 5263, "prendi la testa di Rivendare" },
                { 5125, "dopo lo scontro parla con Aurius, qui", true },
                { 5463, "tocca il simbolo a terra davanti a lui" },
            },
            tip = "Riposate, poi entrate tutti insieme: la porta si chiude.",
        },
        -- Not on any way: they come by chance, and are here for their fight.
        {
            id = "skul",
            title = "Skul",
            level = "city",
            bosses = { { 10393, 2799, name = "Skul" } },
            way = { "Raro, vicino a King's Square" },
        },
        {
            id = "forresten",
            title = "Hearthsinger Forresten",
            level = "city",
            bosses = { { 10558, 473, name = "Hearthsinger Forresten" } },
            way = { "Raro, fra King's Square e Market Row" },
        },
        {
            id = "stonespine",
            title = "Stonespine",
            level = "undead",
            bosses = { { 10809, 2800, name = "Stonespine" } },
            way = { "Raro, fra i primi due ziggurat" },
        },
    },
    floors = {
        { "city", "Città" },
        { "bastion", "Bastione" },
        { "undead", "Non morti" },
        { "slaughter", "Mattatoio" },
    },
    levels = {
        city = map(maps.city),
        bastion = map(maps.bastion),
        undead = map(maps.undead),
        slaughter = map(maps.slaughter),
        arrival = map(arrival, elders),
    },
}

-- After a wipe, on the way through both sides: the gate east of the city.
local walk = addon.DungeonWalkData.stratholme
walk.back = {
    roads = { { "undead", { points("592,511 624,506 650,500") } } },
    links = {
        { "city", 916, 208, "undead", 592, 511 },
        { "city", 916, 208, "arrival", 592, 511 },
        { "undead", 756, 304, "slaughter", 756, 304 },
    },
}
walk.levels.arrival.name = "Elders' Square"
addon.DungeonPlans.place(walk)
