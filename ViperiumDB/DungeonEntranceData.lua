local _, addon = ...
-- The way to each dungeon and raid and what it takes to get in, read by
-- DungeonEntrance.lua. Sources in REFERENCES.md, "Entrances".
--
-- [dungeon] = { flight, doors }
--   flight   the nearest flight master of the Horde
--   doors    the ways in; the first is the usual one, another has a `label`.
--            A door is the list of points to pass, the last is the way in:
--     { map, x, y }  zone (uiMapID) and coordinates 0-100
--     name     what stands there, when it is not the entrance yet
--     travel   not passed on foot: something there takes the player away
--     need     what to do there to get in (below); nothing when one just walks in
--     or       another point as good as this one: the nearest is taken
--   past     yards from the last point within which the others are behind;
--            by default two thirds of the way between them
--
-- A need: { title, item, own, open, without, get, access }
--   item     the item that opens; own = each player needs theirs
--   open     what to do; without = how to do without the item; get = where it
--   comes from; access = its page in Accessi da sbloccare
local needs = {
    scarlet = {
        item = 7146,
        title = "The Scarlet Key",
        open = "Apre la porta per tutti: basta uno nel gruppo.",
        without = "Un ladro può scassinarla.",
        get = "Nel forziere dietro Arcanist Doan, in fondo a Scarlet Library.",
    },
    dalaran = {
        item = 277507,
        title = "Dalaran Sewer Key",
        open = "Apre il cancello delle fogne per tutti: basta uno nel gruppo.",
        without = "Può aprire anche chi è già dentro, con la leva.",
        get = "Missione Heart of Disruption, dall'immagine di Archmage Modera lì vicino.",
        access = "dalaran",
    },
    scholomance = {
        item = 13704,
        title = "Skeleton Key",
        open = "Apre il cancello per tutti: basta uno nel gruppo.",
        without = "Ladro con Scassinare 280, Powerful Seaforium Charge (Ingegneria 275) o chi è già dentro.",
        get = "Catena di missioni dal Bulwark, dal livello 55.",
        access = "scholomance",
    },
    ascension = {
        item = 12344,
        title = "Seal of Ascension",
        open = "Entra in Blackrock Spire: la porta è in alto a sinistra. Basta uno nel gruppo.",
        get = "Missioni di Vaelan, in Lower Blackrock Spire.",
        access = "ubrs",
    },
    crescent = {
        item = 18249,
        title = "Crescent Key",
        open = "Apre la porta per tutti: basta uno nel gruppo.",
        without = "Ladro con Scassinare 300.",
        get = "La lascia Pusillin, in Dire Maul East: parlagli e inseguilo.",
    },
    city = {
        item = 12382,
        title = "Key to the City",
        open = "Apre il cancello di servizio per tutti: basta uno nel gruppo.",
        without = "Ladro con Scassinare 275, oppure si passa dall'entrata principale.",
        get = "La lascia Magistrate Barthilas, dentro Stratholme.",
    },
    amulet = {
        item = 16309,
        own = true,
        title = "Drakefire Amulet",
        open = "Ognuno deve avere il suo nelle borse. Non serve indossarlo.",
        get = "Ultima missione della catena di Onyxia. Se l'hai fatta, guarda in banca.",
        access = "onyxia",
    },
    transponder = {
        item = 9173,
        title = "Goblin Transponder",
        open = "Tienilo nelle borse e sali sul teletrasporto ai moli: porta davanti a Gnomeregan.",
        without = "A piedi da Badlands e Loch Modan, terre dell'Alleanza.",
        get = "Da Scooty, a Booty Bay. La missione comincia da Sovik, a Orgrimmar.",
    },
    dive = {
        title = "L'entrata è sott'acqua",
        open = "Immergiti qui: la grotta ha una grande lastra di pietra accanto.",
    },
}

-- Blackrock Mountain has a side in Searing Gorge and one in Burning Steppes.
local function mountain(last)
    return {
        {
            map = 1427,
            x = 34.8,
            y = 85.3,
            name = "Blackrock Mountain",
            ["or"] = { map = 1428, x = 29.4, y = 38.3, name = "Blackrock Mountain" },
        },
        last,
    }
end

local function monastery(x, y, need)
    return {
        flight = "Undercity",
        doors = {
            {
                { map = 1420, x = 82.6, y = 33.8, name = "Scarlet Monastery" },
                { map = 1420, x = x, y = y, need = need },
            },
        },
    }
end

local function maul(x, y, need)
    return {
        flight = "Camp Mojache",
        doors = {
            {
                { map = 1444, x = 59.2, y = 45.1, name = "Dire Maul" },
                { map = 1444, x = x, y = y, need = need },
            },
        },
    }
end

local function simple(flight, map, x, y, need)
    return { flight = flight, doors = { { { map = map, x = x, y = y, need = need } } } }
end

addon.DungeonEntranceData = {
    ragefireChasm = simple("Orgrimmar", 1454, 53.2, 48.7),
    wailingCaverns = simple("The Crossroads", 1413, 46, 36.3),
    ruinsOfLordaeron = simple("Undercity", 1458, 72.4, 11.4),
    shadowfangKeep = simple("The Sepulcher", 1421, 44.6, 67.7),
    razorfenKraul = simple("Camp Taurajo", 1413, 42.2, 89.8),
    razorfenDowns = {
        flight = "Camp Taurajo",
        doors = {
            {
                { map = 1413, x = 49, y = 93.9, name = "Razorfen Downs" },
                { map = 1413, x = 50.9, y = 92.9 },
            },
        },
    },
    blackfathomDeeps = {
        flight = "Zoram'gar Outpost",
        doors = {
            {
                { map = 1440, x = 14.5, y = 14.2, name = "Blackfathom Deeps" },
                { map = 1440, x = 16.4, y = 10.9 },
            },
        },
    },
    deadmines = {
        flight = "Grom'gol",
        doors = {
            {
                { map = 1436, x = 42.5, y = 71.7, name = "Moonbrook" },
                { map = 1436, x = 38.2, y = 77.5 },
            },
        },
    },
    stockade = simple(nil, 1453, 50.3, 66.1),
    hallOfThanes = simple(nil, 1455, 27.6, 47.8),
    gnomeregan = {
        flight = "Booty Bay",
        doors = {
            {
                past = 2500,
                {
                    map = 1434,
                    x = 27.6,
                    y = 77.4,
                    name = "Scooty, a Booty Bay",
                    travel = true,
                    need = needs.transponder,
                },
                { map = 1426, x = 18, y = 38.9 },
            },
        },
    },
    excavationWetlands = simple("Hammerfall", 1437, 47.8, 56.2),
    cityOfDalaran = simple("Tarren Mill", 1416, 8.5, 59.2, needs.dalaran),
    scarletGraveyard = monastery(84.8, 30.3),
    scarletLibrary = monastery(85.4, 32.5),
    scarletArmory = monastery(85.7, 31.9, needs.scarlet),
    scarletCathedral = monastery(85.3, 30.3, needs.scarlet),
    drownedCity = simple("Grom'gol", 1434, 21.4, 27.9, needs.dive),
    kroldokStronghold = simple("Rog'mar", 2548, 37.5, 39),
    uldaman = simple("Kargath", 1418, 44.4, 12.2),
    zulfarrak = simple("Gadgetzan", 1446, 38.7, 20),
    maraudon = simple("Shadowprey Village", 1443, 29.2, 62.5),
    alcazPrison = simple("Brackenwall Village", 1445, 75.5, 13.7),
    sunkenTemple = simple("Stonard", 1435, 70, 53),
    blackrockDepths = {
        flight = "Thorium Point",
        doors = { mountain({ map = 1427, x = 27.6, y = 72.4 }) },
    },
    lowerBlackrockSpire = {
        flight = "Flame Crest",
        doors = { mountain({ map = 1428, x = 36.5, y = 25.4 }) },
    },
    upperBlackrockSpire = {
        flight = "Flame Crest",
        doors = { mountain({ map = 1428, x = 36.5, y = 25.4, need = needs.ascension }) },
    },
    direMaulEast = maul(64.9, 30.1),
    direMaulWest = maul(60.3, 31.4, needs.crescent),
    direMaulNorth = maul(62.6, 24.9, needs.crescent),
    blackmawHold = {
        flight = "Valormok",
        doors = {
            {
                { map = 1447, x = 38.6, y = 33.2, name = "Galleria di Blackmaw Hold" },
                { map = 1452, x = 66.6, y = 84.4 },
            },
        },
    },
    scholomance = simple("Light's Hope Chapel", 1422, 69.7, 73.3, needs.scholomance),
    shapersTerrace = {
        flight = "Marshal's Refuge",
        doors = {
            {
                { map = 1449, x = 48.4, y = 8.6, name = "Scalinata di pietra" },
                { map = 1449, x = 48.1, y = 6.1 },
            },
        },
    },
    stratholme = {
        flight = "Light's Hope Chapel",
        doors = {
            { { map = 1423, x = 26.4, y = 10.4 } },
            { label = "Entrata di servizio", { map = 1423, x = 41.5, y = 17.7, need = needs.city } },
        },
    },
    onyxiasLair = simple("Brackenwall Village", 1445, 52.4, 76.4, needs.amulet),
    hyjalSummit = simple("Summit of Eternity", 2482, 89.7, 32.6),
    barrowDeeps = {
        flight = "Everlook",
        doors = {
            {
                {
                    map = 1452,
                    x = 49.7,
                    y = 47.2,
                    ["or"] = { map = 2482, x = 68.9, y = 62.4 },
                },
            },
        },
    },
}
