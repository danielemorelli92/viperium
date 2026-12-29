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

local function map(drawing, rooms)
    return {
        ground = drawing.ground,
        height = drawing.height,
        shapes = drawing.shapes,
        tokens = drawing.tokens,
        rooms = rooms,
    }
end

-- The streets are on the map of the city, also for the steps in the bastion.
local streets = { [king] = "city", [market] = "city", [festival] = "city", [crusaders] = "city" }

local fromGate = { 0.55, 0.82, 0.55, 0.62, 0.46, 0.5, 0.46, 0.225, 0.12, 0.225 }
local fromFestival = { 0.83, 0.28, 0.784, 0.28, 0.784, 0.13, 0.68, 0.13, 0.57, 0.225, 0.12, 0.225 }
local toBastion = { 0.12, 0.22, 0.12, 0.31 }

-- The way of a step in the bastion: the streets first, then `inside`; `last` from the
-- throne.
local function through(inside, last)
    return {
        inside,
        [throne] = last,
        [king] = fromGate,
        [market] = { 0.57, 0.225, 0.12, 0.225, 0.12, 0.31 },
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
        [crusaders] = "Entrate a sud: serve la Scarlet Key",
    }
end

local quarters = {
    [elders] = { 0.656, 0.74, 150, 110 },
    [chapel] = { 0.8, 0.745, 70, 70 },
    [gauntlet] = { 0.7, 0.35, 270, 250 },
    [square] = { 0.3, 0.15, 140, 130 },
    [house] = { 0.09, 0.15, 84, 84 },
}

-- From the living side Barthilas is still in front of the chapel.
local arrival = setmetatable({ tokens = {} }, { __index = maps.undead })
for index, token in ipairs(maps.undead.tokens) do
    arrival.tokens[index] = token[1] == 10435 and { 10435, 0.65, 0.73, text = "Barthilas" } or token
end

local toSquare = { 0.723, 0.29, 0.723, 0.19, 0.51, 0.19, 0.51, 0.14 }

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
            about = "Dall'ingresso di servizio a Baron Rivendare. Serve la Key to the City o un {ladro|Rogue}.",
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
            path = { { 0.55, 0.82, 0.55, 0.62, 0.44, 0.58, 0.423, 0.72 } },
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
                { 0.55, 0.82, 0.55, 0.62, 0.46, 0.5, 0.46, 0.225, 0.57, 0.2, 0.62, 0.15 },
                [market] = { 0.46, 0.225, 0.57, 0.2, 0.62, 0.15 },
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
                [market] = { 0.57, 0.225, 0.12, 0.225 },
                [festival] = fromFestival,
                [crusaders] = { 0.12, 0.22, 0.12, 0.3 },
            },
            quests = {
                { 5243, "Holy Water nelle Supply Crate lungo le strade" },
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
            path = through({ 0.8, 0.13, 0.61, 0.13, 0.61, 0.24, 0.74, 0.27 }),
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
            path = through({ 0.589, 0.36, 0.553, 0.45, 0.4, 0.45, 0.31, 0.33 }),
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
            path = through({ 0.61, 0.24, 0.589, 0.36, 0.553, 0.45, 0.36, 0.45, 0.22, 0.42 }),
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
            path = through(
                { 0.36, 0.45, 0.553, 0.45, 0.553, 0.69, 0.68, 0.69 },
                { 0.525, 0.84, 0.553, 0.7, 0.68, 0.69 }
            ),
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
            path = through({ 0.68, 0.69, 0.553, 0.7, 0.525, 0.84 }),
            quests = {
                { 5251, "consegnala prima di lui: solo dopo cade la testa", true },
            },
        },
        {
            id = "jarien",
            title = "Jarien e Sothos",
            level = "bastion",
            floors = streets,
            needs = { 8968 },
            rooms = { throne },
            bosses = { { 16101, name = "Jarien" } },
            way = captions("Usa qui il Brazier of Beckoning"),
            path = through({ 0.553, 0.69, 0.525, 0.84 }),
            quests = { { 8968, "prendi il pezzo dell'amuleto" } },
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
                { 0.5, 0.745, 0.62, 0.745 },
                [throne] = {
                    0.525,
                    0.8,
                    0.553,
                    0.7,
                    0.553,
                    0.45,
                    0.589,
                    0.36,
                    0.61,
                    0.24,
                    0.61,
                    0.13,
                    0.78,
                    0.13,
                },
                [bastion] = { 0.553, 0.7, 0.553, 0.45, 0.589, 0.36, 0.61, 0.24, 0.61, 0.13, 0.78, 0.13 },
                [hoard] = { 0.3, 0.45, 0.553, 0.45, 0.589, 0.36, 0.61, 0.24, 0.61, 0.13, 0.78, 0.13 },
                [lights] = { 0.61, 0.24, 0.61, 0.13, 0.78, 0.13 },
                [crusaders] = {
                    0.12,
                    0.3,
                    0.12,
                    0.225,
                    0.57,
                    0.225,
                    0.68,
                    0.13,
                    0.784,
                    0.13,
                    0.784,
                    0.28,
                    0.87,
                    0.28,
                },
                [market] = { 0.4, 0.225, 0.57, 0.225, 0.68, 0.13, 0.784, 0.13, 0.784, 0.28, 0.87, 0.28 },
                [king] = {
                    0.46,
                    0.5,
                    0.46,
                    0.225,
                    0.57,
                    0.225,
                    0.68,
                    0.13,
                    0.784,
                    0.13,
                    0.784,
                    0.28,
                    0.87,
                    0.28,
                },
                [festival] = { 0.784, 0.16, 0.784, 0.28, 0.87, 0.28 },
            },
            tip = "Se il cancello è chiuso serve la Key to the City o un {ladro|Rogue}.",
        },
        {
            id = "aurius",
            title = "Aurius",
            level = "undead",
            aside = "Aurius, se avete il medaglione",
            during = { "nerubenkan" },
            quests = { { 5122, "portagli il Medallion of Faith" } },
            rooms = { chapel },
            over = { square, house },
            bosses = { { "aurius" } },
            way = { "Nella cappella, a est della piazza", [chapel] = "Dai il Medallion of Faith ad Aurius" },
            path = { { 0.69, 0.87, 0.69, 0.76, 0.78, 0.745 } },
            signs = { { { "ring", 0.8, 0.745, 66, 66, "gold" } } },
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
                { 0.69, 0.87, 0.67, 0.74, 0.617, 0.68, 0.617, 0.435, 0.52, 0.435 },
                [gauntlet] = { 0.617, 0.55, 0.617, 0.435, 0.52, 0.435 },
            },
            quests = {
                { 8945, "da quel cancello avete 45 minuti: non fermatevi" },
                { 5213, "cerca gli Scourge Data nello ziggurat" },
                { 5243, "Holy Water nelle Supply Crate lungo le strade" },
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
            path = { { 0.52, 0.435, 0.84, 0.435 } },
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
            path = { { 0.62, 0.435, 0.81, 0.435, 0.83, 0.53 } },
            tip = "Serve ai fabbri: compare toccando i progetti.",
        },
        {
            id = "maleki",
            title = "Maleki the Pallid",
            level = "undead",
            over = { square, house },
            leaves = { "swordsmith" },
            bosses = { { 10438, 481, name = "Maleki the Pallid" } },
            way = {
                "Il terzo ziggurat, a nord",
                [gauntlet] = "Sali a nord: il terzo ziggurat",
            },
            path = { { 0.84, 0.43, 0.77, 0.34, 0.723, 0.29, 0.723, 0.19 } },
            quests = {
                { 5213, "cerca gli Scourge Data nello ziggurat" },
                { 84330, "prendi la Necrotic Runestone" },
            },
            tip = "Finiti gli Acolyte dei tre ziggurat si apre la piazza del mattatoio.",
        },
        {
            id = "barthilas",
            title = "Magistrate Barthilas",
            level = "undead",
            bosses = { { 10435, 482, name = "Magistrate Barthilas" } },
            way = { "A ovest, al cancello della piazza" },
            path = { toSquare },
            tip = "È scappato qui quando avete aperto l'ingresso di servizio.",
        },
        {
            id = "ramstein",
            title = "Ramstein the Gorger",
            level = "undead",
            rooms = { square },
            over = { house },
            leaves = { "barthilas", "swordsmith" },
            bosses = { { 10439, 483, name = "Ramstein the Gorger" } },
            way = {
                "Oltre Barthilas, nella piazza a ovest",
                [square] = "Abomini uno alla volta, poi esce lui",
            },
            path = {
                { 0.51, 0.15, 0.34, 0.15 },
                [square] = { 0.43, 0.15, 0.36, 0.15 },
            },
            quests = { { 6163, "prendi la testa di Ramstein" } },
            tip = "Morto lui non sedetevi: arrivano subito gli scheletri, poi le guardie del barone.",
        },
        {
            id = "rivendare",
            title = "Baron Rivendare",
            level = "undead",
            rooms = { house },
            leaves = { "barthilas" },
            bosses = { { 10440, 484, name = "Baron Rivendare" } },
            way = {
                "La porta a ovest della piazza",
                [square] = "Scheletri, guardie, poi la porta a ovest",
            },
            path = { { 0.32, 0.15, 0.14, 0.15 } },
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
    },
    levels = {
        city = map(maps.city, {
            [king] = { 0.5, 0.6, 150, 200 },
            [market] = { 0.42, 0.22, 200, 60 },
            [festival] = { 0.78, 0.2, 150, 130 },
            [crusaders] = { 0.12, 0.25, 134, 140 },
        }),
        bastion = map(maps.bastion, {
            [lights] = { 0.625, 0.235, 116, 90 },
            [hoard] = { 0.29, 0.41, 140, 150 },
            [throne] = { 0.525, 0.86, 102, 90 },
        }),
        undead = map(maps.undead, quarters),
        arrival = map(arrival, quarters),
    },
}

-- After a wipe, on the way through both sides: the gate east of the city.
addon.DungeonWalkData.stratholme.back = {
    roads = { { "undead", { 0.5, 0.745, 0.62, 0.745, 0.69, 0.76 } } },
    links = { { "city", 0.87, 0.28, "undead", 0.5, 0.745 } },
}
addon.DungeonWalkData.stratholme.levels.arrival.name = "Elders' Square"
