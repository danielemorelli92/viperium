local _, addon = ...
-- The ways through Krol'dok Stronghold for the window that follows the group.
-- Format in WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The client names no room here: the steps follow the kills and what is ticked
-- by hand, so each way starts where the step before it ends. Bossman Toof is not
-- an encounter of the client: his body, "Fatto" or the kill of Mugg tell it.
local maps = addon.KroldokStrongholdMaps
addon.KroldokStrongholdMaps = nil

local function map(drawing)
    return {
        ground = drawing.ground,
        height = drawing.height,
        shapes = drawing.shapes,
        tokens = drawing.tokens,
        rooms = {},
    }
end

addon.DungeonWalkData.kroldokStronghold = {
    known = {},
    routes = {
        {
            id = "all",
            name = "Tutto",
            about = "Tutti i boss, dalla cava a Overlord Mugg.",
            steps = { "grox", "zarmok", "ashka", "tunk", "nargurk", "toof", "kroog", "mugg" },
            detours = { "tunk", "kroog" },
        },
        {
            id = "key",
            name = "Dritti a Mugg",
            about = "Dal Krol'dok Gate: salta Nar'gurk e il ponte. Serve la Krol'dok Compound Key.",
            item = 267089,
            itemText = "Hai la chiave",
            steps = { "grox", "zarmok", "ashka", "gate", "kroog", "mugg" },
            detours = { "grox", "ashka", "kroog" },
        },
    },
    steps = {
        {
            id = "grox",
            title = "Slavecrusher Grox",
            level = "quarry",
            aside = "Slavecrusher Grox",
            during = { "zarmok" },
            bosses = { { 258966, 3450, name = "Slavecrusher Grox" } },
            way = { "Segui la strada, poi giù a destra" },
            path = { { 0.09, 0.84, 0.09, 0.66, 0.36, 0.67 } },
            tip = "Gira per la cava: ripulite attorno mentre è lontano, poi tiratelo.",
        },
        {
            id = "zarmok",
            title = "Twilight Commander Zarmok",
            level = "quarry",
            leaves = { "grox" },
            bosses = { { 258972, 3452, name = "Twilight Commander Zarmok" } },
            way = { "Risali e segui la strada" },
            path = { { 0.36, 0.67, 0.29, 0.6, 0.29, 0.21, 0.58, 0.21, 0.58, 0.4, 0.75, 0.4, 0.77, 0.52 } },
            quests = { { 94975, "15 Cultist Ear dagli uomini del Twilight's Hammer" } },
            tip = "State vicini: la carica colpisce il più lontano. Morto lui si apre il cancello.",
        },
        {
            id = "ashka",
            title = "War Handler Ashka",
            level = "village",
            aside = "War Handler Ashka",
            during = { "gate" },
            leaves = { "grox", "zarmok" },
            bosses = { { 259281, 3453, name = "War Handler Ashka" } },
            way = { "Oltre il cancello, il recinto dei lupi" },
            path = { { 0.25, 0.89, 0.5, 0.89, 0.5, 0.67, 0.6, 0.67, 0.6, 0.46, 0.71, 0.43 } },
        },
        {
            id = "tunk",
            title = "Tunk, il fabbro",
            level = "village",
            aside = "Tunk: la Compound Key",
            during = { "ashka", "nargurk" },
            bosses = { { "tunk" } },
            way = { "Poco oltre Ashka, nella forgia" },
            path = { { 0.8, 0.45, 0.88, 0.4, 0.89, 0.29 } },
            tip = "Lascia il Krol'dok Moulding: inizia la missione della Compound Key.",
        },
        {
            id = "gate",
            title = "Il Krol'dok Gate",
            level = "village",
            leaves = { "grox", "zarmok", "ashka" },
            bosses = { { "gate" } },
            way = { "Sentiero a sinistra di Tunk" },
            path = {
                {
                    0.25,
                    0.89,
                    0.5,
                    0.89,
                    0.5,
                    0.67,
                    0.6,
                    0.67,
                    0.6,
                    0.46,
                    0.88,
                    0.44,
                    0.88,
                    0.21,
                    0.86,
                    0.14,
                },
            },
            tip = "La chiave apre anche la porta dietro Zarmok.",
        },
        {
            id = "nargurk",
            title = "Nar'gurk",
            level = "village",
            leaves = { "grox", "zarmok", "ashka" },
            bosses = { { 258964, 3449, name = "Nar'gurk" } },
            way = { "Sotto il ponte, poi sempre a sinistra" },
            path = {
                {
                    0.8,
                    0.45,
                    0.88,
                    0.42,
                    0.88,
                    0.21,
                    0.72,
                    0.21,
                    0.66,
                    0.1,
                    0.57,
                    0.1,
                    0.56,
                    0.27,
                    0.12,
                    0.28,
                    0.1,
                    0.38,
                },
            },
            quests = {
                { 94972, "prendi il Tome of Twilight da Nar'gurk" },
                { 94975, "15 Cultist Ear: qui ce ne sono molti" },
            },
        },
        {
            id = "toof",
            title = "Bossman Toof",
            level = "top",
            leaves = { "grox", "zarmok", "ashka", "nargurk" },
            bosses = { { 264773, name = "Bossman Toof" } },
            way = { "Torna indietro, poi il ponte di legno" },
            path = { { 0.12, 0.9, 0.42, 0.9, 0.47, 0.86, 0.64, 0.86, 0.68, 0.76 } },
            tip = "I due Centurion avviano lo scontro. Morto Toof, se resta questa tappa premi Fatto.",
        },
        {
            id = "kroog",
            title = "Kroog",
            level = "top",
            aside = "Kroog, raro",
            during = { "mugg" },
            bosses = { { 262716, name = "Kroog" } },
            way = { "La casa a sinistra di quella di Mugg" },
            path = { { 0.74, 0.62, 0.86, 0.58, 0.88, 0.3, 0.75, 0.2 } },
            tip = "Non c'è sempre.",
        },
        {
            id = "mugg",
            title = "Overlord Mugg",
            level = "top",
            leaves = { "grox", "zarmok", "ashka", "nargurk", "gate" },
            proves = { "toof" },
            bosses = { { 258968, 3451, name = "Overlord Mugg" } },
            way = { "In cima alla strada, la casa grande" },
            path = { { 0.74, 0.62, 0.86, 0.58, 0.88, 0.24 } },
            quests = { { 94968, "prendi l'Eye of Mugg" } },
            tip = "Prima i due Centurion. State larghi: salta addosso a tre di voi.",
        },
    },
    floors = { { "quarry", "Cava" }, { "village", "Villaggio" }, { "top", "Ponte e cima" } },
    levels = {
        quarry = map(maps.quarry),
        village = map(maps.village),
        top = map(maps.top),
    },
}

-- After a wipe: the gate beyond Zarmok.
addon.DungeonWalkData.kroldokStronghold.back = {
    roads = { { "quarry", { 0.77, 0.52, 0.93, 0.62 } } },
    links = { { "quarry", 0.93, 0.62, "village", 0.25, 0.89 } },
}
