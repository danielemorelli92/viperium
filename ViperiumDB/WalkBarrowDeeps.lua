local _, addon = ...
-- The ways through The Barrow Deeps for the window that follows the group.
-- Format in WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The rooms are the names of the client's building data; none was seen in the
-- game yet. "Shimmering Cavern" is both the cave of Chillhowl and the hall of
-- Amethrax above it, and Well of Sorrow shares "Fungi Forest" with the way to
-- Khalith: no step goes by those two. The entrances have no name.
local maps = addon.BarrowDeepsMaps
addon.BarrowDeepsMaps = nil

local forest, silken, lucent = "Fungi Forest", "Silken Hollow", "Lucent Grotto"
local shimmering, den, seer = "Shimmering Cavern", "Blackmaw Den", "Lair of the Seer"
local prison, enfeeblement, desire = "Vor'danaar Prison", "Enfeeblement Chamber", "Prison of Desire"
local expanse, seat, vault = "The Shadow Expanse", "Seat of the Raven", "Vault of Chains"

local map = addon.DungeonPlans.map

local function join(...)
    local path = {}
    for _, part in ipairs({ ... }) do
        for _, value in ipairs(part) do
            path[#path + 1] = value
        end
    end
    return path
end

-- What a step says of some rooms, with what every step like it says.
local function with(own, shared)
    for room, value in pairs(shared) do
        if own[room] == nil then
            own[room] = value
        end
    end
    return own
end

-- The same path from its end.
local function back(points)
    local path = {}
    for index = #points - 1, 1, -2 do
        path[#path + 1] = points[index]
        path[#path + 1] = points[index + 1]
    end
    return path
end

-- Pieces of the ways, each to be read in the direction of its name, in pixels of the
-- floors as the maps (DungeonPlans.place).
local hyjalToWell = { 328, 87, 350, 104, 362, 126, 388, 146, 394, 176, 415, 188, 432, 193 }
local winterToCavern = { 435, 420, 460, 402, 478, 360, 516, 321, 540, 298, 575, 304, 612, 316 }
local holdToDen = {
    680,
    615,
    640,
    606,
    606,
    598,
    606,
    575,
    598,
    550,
    584,
    526,
    568,
    500,
    582,
    472,
    610,
    452,
    645,
    464,
}
local wellToForest = { 432, 193, 462, 192, 470, 172, 494, 171, 526, 150, 554, 159, 572, 154 }
local forestToSilken =
    { 572, 154, 572, 130, 590, 117, 609, 132, 603, 152, 580, 150, 576, 135, 588, 108, 603, 82 }
local forestToLucent = { 572, 154, 590, 168, 616, 156, 640, 140, 683, 149, 664, 190, 666, 212, 699, 221 }
local silkenToLucent = { 603, 82, 588, 108, 598, 118, 630, 136, 683, 149, 664, 190, 666, 212, 699, 221 }
local wellToCavern =
    { 432, 193, 434, 205, 442, 232, 452, 256, 475, 272, 514, 273, 536, 285, 545, 300, 575, 304, 612, 316 }
local cavernToWell = back(wellToCavern)
local lucentToCavern = { 699, 221, 662, 220, 624, 240, 618, 262, 620, 295, 612, 316 }
local cavernToLucent = back(lucentToCavern)
local lucentToHall = { 699, 221, 717, 228, 721, 250, 725, 272, 752, 305 }
local cavernToDen = { 612, 316, 588, 345, 585, 392, 562, 405, 553, 420, 562, 434, 595, 441, 645, 464 }
local denToCavern = back(cavernToDen)
local denToSeer = { 645, 464, 700, 478, 718, 486, 724, 526, 740, 536, 782, 524 }
local seerToDen = back(denToSeer)
local cavernToGate = { 612, 316, 676, 321 }
-- From the caves to the door of the prison, also for who comes back after a death.
local toGate = {
    join(winterToCavern, cavernToGate),
    [shimmering] = cavernToGate,
    [lucent] = join(lucentToCavern, cavernToGate),
    [forest] = join(wellToCavern, cavernToGate),
    [silken] = join(silkenToLucent, lucentToCavern, cavernToGate),
    [den] = join(denToCavern, cavernToGate),
    [seer] = join(seerToDen, denToCavern, cavernToGate),
}
local caveFloors, caveWay, cavePath = {}, {}, {}
for _, room in ipairs({ forest, silken, lucent, shimmering, den, seer }) do
    caveFloors[room] = "caves"
    caveWay[room] = "Alla porta, giù per la scalinata"
    cavePath[room] = toGate[room]
end

-- And through the prison to the door of The Shadow Expanse.
local toHall = { 150, 374, 234, 372, 324, 358, 324, 338, 378, 338, 380, 370, 470, 372, 482, 395, 517, 425 }
local toNorth = { 517, 425, 478, 395, 474, 345, 514, 305, 517, 270, 517, 181, 383, 181 }
local toSouth = { 517, 425, 517, 558, 396, 558 }
local northToSouth = join({ 383, 181, 517, 181, 517, 270, 514, 305, 474, 345, 478, 395 }, toSouth)
local toEast = { 517, 425, 575, 405, 600, 370, 708, 370, 708, 304 }
local prisonFloors, prisonWay, prisonPath =
    with({ [prison] = "prison", [enfeeblement] = "prison", [desire] = "prison" }, caveFloors), with({
        [prison] = "Sala grande, porta a est, poi a nord",
        [enfeeblement] = "Torna alla sala grande, poi a est",
        [desire] = "Torna alla sala grande, poi a est",
    }, caveWay), with({
        [prison] = join(toHall, toEast),
        [enfeeblement] = { 383, 181, 517, 181, 517, 300, 560, 330, 600, 370, 708, 370, 708, 304 },
        [desire] = join(back(toSouth), toEast),
    }, cavePath)

local freeOrder = "Avete la Brooch of the Wardens? Cambiate percorso e scegliete la prigione."

addon.DungeonWalkData.barrowDeeps = {
    known = {
        forest,
        silken,
        lucent,
        shimmering,
        den,
        seer,
        prison,
        enfeeblement,
        desire,
        expanse,
        seat,
        vault,
    },
    -- The steps go in the order of the way chosen: the first five are free.
    routes = {
        {
            id = "north",
            name = "Da Winterspring o Hyjal",
            about = "I cinque boss liberi, da Well of Sorrow a Tangleclaw. Per cambiare ordine: Tappe.",
            steps = { "well", "khalith", "amethrax", "chillhowl", "tangleclaw" },
            ending = freeOrder,
        },
        {
            id = "south",
            name = "Da Blackmaw Hold",
            about = "I cinque boss liberi, da Tangleclaw a Well of Sorrow. Per cambiare ordine: Tappe.",
            steps = { "tangleclaw", "chillhowl", "amethrax", "khalith", "well" },
            ending = freeOrder,
        },
        {
            id = "prison",
            name = "La prigione",
            about = "Gli ultimi quattro boss. Uno di voi deve avere la Brooch of the Wardens.",
            item = 277136,
            itemText = "Hai la Brooch",
            steps = { "gate", "dellynar", "ravus", "sonya", "revive", "umbrinoth" },
        },
    },
    steps = {
        {
            id = "well",
            title = "Well of Sorrow",
            level = "caves",
            bosses = { { 259866, 3483, name = "Well of Sorrow" } },
            way = {
                "Dalla vostra entrata, fino all'altura",
                [forest] = "Altura all'estremo sud-ovest",
                [silken] = "Torna su, poi in fondo a ovest",
                [lucent] = "Tutta la foresta, fino in fondo a ovest",
                [shimmering] = "Passaggio a nord-ovest",
                [den] = "Su alla grotta, passaggio a nord-ovest",
                [seer] = "Su alla grotta, passaggio a nord-ovest",
            },
            -- The two entrances are the ends of one line, the boss is between.
            path = {
                join(
                    hyjalToWell,
                    back({
                        435,
                        420,
                        460,
                        402,
                        478,
                        360,
                        516,
                        321,
                        545,
                        300,
                        536,
                        285,
                        514,
                        273,
                        475,
                        272,
                        452,
                        256,
                        442,
                        232,
                        434,
                        205,
                    })
                ),
                [forest] = back(wellToForest),
                [silken] = join(back(forestToSilken), back(wellToForest)),
                [lucent] = join(back(forestToLucent), back(wellToForest)),
                [shimmering] = cavernToWell,
                [den] = join(denToCavern, cavernToWell),
                [seer] = join(seerToDen, denToCavern, cavernToWell),
            },
            tip = "Uccidete prima i funghi vicini alla pozza, o si uniscono allo scontro.",
        },
        {
            id = "khalith",
            title = "Khalith the Dreadspinner",
            level = "caves",
            bosses = { { 259902, 3489, name = "Khalith the Dreadspinner" } },
            rooms = { silken },
            way = {
                "Dalla foresta dei funghi, giù a nord",
                [forest] = "A est, poi giù per la spirale",
                [lucent] = "A ovest nella foresta, poi giù a nord",
                [shimmering] = "Passate dalla foresta, a nord",
                [den] = "Su alla grotta, poi la foresta a nord",
                [seer] = "Su alla grotta, poi la foresta a nord",
            },
            path = {
                join(wellToForest, forestToSilken),
                [lucent] = join(back(forestToLucent), forestToSilken),
                [shimmering] = join(cavernToLucent, back(forestToLucent), forestToSilken),
                [den] = join(denToCavern, cavernToWell, wellToForest, forestToSilken),
                [seer] = join(seerToDen, denToCavern, cavernToWell, wellToForest, forestToSilken),
            },
            tip = "Mettete quattro segnali attorno ad Arrax: è il giro che fa chi è inseguito.",
        },
        {
            id = "amethrax",
            title = "Amethrax",
            level = "caves",
            bosses = { { 259907, 3484, name = "Amethrax" } },
            way = {
                "Dalla foresta a est, poi Lucent Grotto",
                [forest] = "In fondo a est, poi Lucent Grotto",
                [silken] = "Torna su, poi a est",
                [lucent] = "A sud, nella sala alta",
                [shimmering] = "Sala alta a est: si entra da nord",
                [den] = "Su alla grotta, a nord, poi a est",
                [seer] = "Su alla grotta, a nord, poi a est",
            },
            path = {
                join(forestToLucent, lucentToHall),
                [silken] = join(silkenToLucent, lucentToHall),
                [lucent] = lucentToHall,
                [shimmering] = join(cavernToLucent, lucentToHall),
                [den] = join(denToCavern, cavernToLucent, lucentToHall),
                [seer] = join(seerToDen, denToCavern, cavernToLucent, lucentToHall),
            },
            tip = "Fa la ronda: svuotate tutta la sala prima di iniziare.",
        },
        {
            id = "chillhowl",
            title = "Chillhowl",
            level = "caves",
            bosses = { { 259867, 3491, name = "Chillhowl" } },
            way = {
                "Dall'entrata dritto nella grotta",
                [forest] = "Passaggio a sud, poi la grotta a est",
                [silken] = "Torna su, poi da Lucent Grotto a sud",
                [lucent] = "A ovest, poi giù nella grotta",
                [shimmering] = "Al centro, davanti alla scalinata",
                [den] = "Su a nord, nella grotta",
                [seer] = "Torna indietro, poi su a nord",
            },
            -- In the cavern from the hall of Amethrax and from the entrance: the
            -- boss is between the two.
            path = {
                winterToCavern,
                [forest] = wellToCavern,
                [silken] = join(silkenToLucent, lucentToCavern),
                [lucent] = lucentToCavern,
                [shimmering] = join(back(lucentToHall), lucentToCavern, back(winterToCavern)),
                [den] = denToCavern,
                [seer] = join(seerToDen, denToCavern),
            },
            tip = "Uccidete prima gli elementali lungo i bordi: lo scontro gira tutto attorno.",
        },
        {
            id = "tangleclaw",
            title = "Elder Tangleclaw",
            level = "caves",
            bosses = { { 259904, 3486, name = "Elder Tangleclaw" } },
            rooms = { seer },
            way = {
                "Dalla vostra entrata, poi in fondo a est",
                [forest] = "Passaggio a sud, poi oltre Chillhowl",
                [silken] = "Alla grotta di Chillhowl, poi a sud",
                [lucent] = "Alla grotta di Chillhowl, poi a sud",
                [shimmering] = "Vicino a Chillhowl, passaggio a sud",
                [den] = "In fondo a est, su per la passerella",
            },
            path = {
                join(holdToDen, denToSeer),
                [forest] = join(wellToCavern, cavernToDen, denToSeer),
                [silken] = join(silkenToLucent, lucentToCavern, cavernToDen, denToSeer),
                [lucent] = join(lucentToCavern, cavernToDen, denToSeer),
                [shimmering] = join(cavernToDen, denToSeer),
                [den] = denToSeer,
            },
            tip = "Tenete le abilità forti per il 30%: lì mette tutti e quattro i totem.",
        },
        {
            id = "gate",
            title = "La porta di Vor'danaar Prison",
            level = "caves",
            bosses = { { "gate" } },
            over = { prison, enfeeblement, desire, expanse, seat, vault },
            way = with({ "Alla grotta di Chillhowl, poi giù" }, caveWay),
            path = toGate,
            tip = "La apre la Brooch of the Wardens: basta che l'abbia uno di voi.",
        },
        {
            id = "dellynar",
            title = "Del'lynar Songwood",
            level = "prison",
            floors = caveFloors,
            bosses = { { 259911, 3487, name = "Del'lynar Songwood" } },
            rooms = { enfeeblement },
            way = with({
                "Dalla sala grande, corridoio a nord",
                [desire] = "Torna alla sala grande, poi dritto",
            }, caveWay),
            path = with({
                join(toHall, toNorth),
                [desire] = back(northToSouth),
            }, cavePath),
            tip = "Fate due gruppi uguali prima di iniziare: si alternano sulle sfere.",
        },
        {
            id = "ravus",
            title = "Ravus e Darlissa",
            level = "prison",
            floors = caveFloors,
            bosses = { { 259905, 3485, name = "Ravus and Darlissa" } },
            rooms = { desire },
            way = with({
                "Dalla sala grande, corridoio a sud",
                [enfeeblement] = "Torna alla sala grande, poi dritto",
            }, caveWay),
            path = with({
                join(toHall, toSouth),
                [enfeeblement] = northToSouth,
            }, cavePath),
            tip = "Prima di iniziare decidete un tank e un lato della sala per ciascuno.",
        },
        {
            id = "sonya",
            title = "Sonya Darkhallow",
            level = "expanse",
            floors = prisonFloors,
            bosses = { { 259912, 3490, name = "Sonya Darkhallow" } },
            rooms = { seat },
            way = with({ "Dritto a nord, sulla piattaforma" }, prisonWay),
            path = with({ { 428, 622, 491, 622, 491, 402 } }, prisonPath),
            tip = "Tenete le abilità forti per l'Avatar: arriva sotto il 25%.",
        },
        {
            id = "revive",
            title = "Riportate in vita Sonya",
            level = "expanse",
            floors = prisonFloors,
            bosses = { { "revive" } },
            rooms = { seat },
            over = { vault },
            way = with({
                "Dritto a nord, sulla piattaforma",
                [seat] = "Rianimatela, poi parlatele",
            }, prisonWay),
            path = with({ { 428, 622, 491, 622, 491, 402 } }, prisonPath),
            signs = { [seat] = { { "ring", 492, 395, 82, 82, "gold" } } },
            tip = "Un guaritore la rianima. Poi «Show me the path, Priestess»: si apre il passaggio a nord.",
        },
        {
            id = "umbrinoth",
            title = "Umbrinoth",
            level = "expanse",
            floors = prisonFloors,
            proves = { "revive" },
            bosses = { { 259913, 3488, name = "Umbrinoth" } },
            rooms = { vault },
            way = with({ "Il passaggio a nord, dietro Sonya" }, prisonWay),
            path = with({ { 492, 395, 492, 142 } }, prisonPath),
            tip = "Decidete chi toglie le maledizioni. Abilità forti per l'ultimo 20%.",
        },
    },
    floors = {
        { "caves", "Caverne" },
        { "prison", "Prigione" },
        { "expanse", "Sonya" },
    },
    levels = {
        caves = map(maps.caves),
        prison = map(maps.prison, prison),
        expanse = map(maps.expanse, expanse),
    },
}

addon.DungeonPlans.place(addon.DungeonWalkData.barrowDeeps)
