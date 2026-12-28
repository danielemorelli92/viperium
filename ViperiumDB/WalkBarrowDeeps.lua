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

local function map(drawing, rooms)
    return {
        ground = drawing.ground,
        height = drawing.height,
        shapes = drawing.shapes,
        tokens = drawing.tokens,
        rooms = rooms,
    }
end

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

-- Pieces of the ways, each to be read in the direction of its name.
local wellToCavern = { 0.27, 0.27, 0.26, 0.37, 0.4, 0.37, 0.4, 0.47 }
local cavernToWell = { 0.4, 0.47, 0.4, 0.37, 0.26, 0.37, 0.27, 0.27 }
local lucentToCavern = { 0.76, 0.33, 0.6, 0.33, 0.6, 0.43 }
local cavernToLucent = { 0.56, 0.48, 0.6, 0.42, 0.6, 0.33, 0.76, 0.33 }
local cavernToDen = { 0.54, 0.52, 0.53, 0.66, 0.59, 0.74 }
local denToCavern = { 0.59, 0.74, 0.53, 0.66, 0.54, 0.52 }
local denToSeer = { 0.59, 0.76, 0.86, 0.76 }
local seerToDen = { 0.86, 0.76, 0.59, 0.76 }

-- From the caves to the door of the prison, also for who comes back after a death.
local toGate = {
    { 0.17, 0.57, 0.3, 0.55, 0.56, 0.52, 0.71, 0.52 },
    [shimmering] = { 0.54, 0.52, 0.71, 0.52 },
    [lucent] = join(lucentToCavern, { 0.62, 0.51, 0.71, 0.52 }),
    [forest] = join(wellToCavern, { 0.54, 0.52, 0.71, 0.52 }),
    [silken] = join({ 0.57, 0.1, 0.55, 0.2 }, wellToCavern, { 0.54, 0.52, 0.71, 0.52 }),
    [den] = join(denToCavern, { 0.71, 0.52 }),
    [seer] = join(seerToDen, denToCavern, { 0.71, 0.52 }),
}
local caveFloors, caveWay, cavePath = {}, {}, {}
for _, room in ipairs({ forest, silken, lucent, shimmering, den, seer }) do
    caveFloors[room] = "caves"
    caveWay[room] = "Alla porta, giù per la scalinata"
    cavePath[room] = toGate[room]
end

-- And through the prison to the door of The Shadow Expanse.
local eastDoor = { 0.63, 0.49, 0.92, 0.49, 0.92, 0.28 }
local prisonFloors, prisonWay, prisonPath =
    with({ [prison] = "prison", [enfeeblement] = "prison", [desire] = "prison" }, caveFloors), with({
        [prison] = "Sala grande, porta a est, poi a nord",
        [enfeeblement] = "Torna alla sala grande, poi a est",
        [desire] = "Torna alla sala grande, poi a est",
    }, caveWay), with({
        [prison] = join({ 0.12, 0.49 }, eastDoor),
        [enfeeblement] = join({ 0.44, 0.14, 0.63, 0.14 }, eastDoor),
        [desire] = join({ 0.44, 0.84, 0.63, 0.84 }, eastDoor),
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
                join({ 0.06, 0.12, 0.06, 0.25, 0.27, 0.25 }, wellToCavern, { 0.3, 0.55, 0.17, 0.57 }),
                [forest] = { 0.57, 0.2, 0.3, 0.22 },
                [silken] = { 0.57, 0.1, 0.55, 0.2, 0.3, 0.22 },
                [lucent] = { 0.76, 0.28, 0.72, 0.2, 0.3, 0.22 },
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
                { 0.3, 0.22, 0.57, 0.2, 0.57, 0.1 },
                [lucent] = { 0.76, 0.28, 0.72, 0.2, 0.57, 0.2, 0.57, 0.1 },
                [shimmering] = join(cavernToLucent, { 0.74, 0.2, 0.57, 0.2, 0.57, 0.1 }),
                [den] = join(denToCavern, cavernToWell, { 0.3, 0.22, 0.57, 0.2, 0.57, 0.1 }),
                [seer] = join(seerToDen, denToCavern, cavernToWell, { 0.3, 0.22, 0.57, 0.2, 0.57, 0.1 }),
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
                { 0.57, 0.2, 0.74, 0.2, 0.77, 0.33, 0.86, 0.39 },
                [silken] = { 0.57, 0.1, 0.57, 0.2, 0.74, 0.2, 0.77, 0.33, 0.86, 0.39 },
                [lucent] = { 0.76, 0.24, 0.77, 0.33, 0.86, 0.39 },
                [shimmering] = join(cavernToLucent, { 0.86, 0.39 }),
                [den] = join(denToCavern, cavernToLucent, { 0.86, 0.39 }),
                [seer] = join(seerToDen, denToCavern, cavernToLucent, { 0.86, 0.39 }),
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
                { 0.17, 0.57, 0.3, 0.55, 0.55, 0.49 },
                [forest] = join(wellToCavern, { 0.55, 0.49 }),
                [silken] = join({ 0.57, 0.1, 0.57, 0.2, 0.74, 0.2 }, lucentToCavern, { 0.56, 0.47 }),
                [lucent] = join(lucentToCavern, { 0.56, 0.47 }),
                [shimmering] = join({ 0.86, 0.39 }, lucentToCavern, { 0.56, 0.48, 0.3, 0.55 }),
                [den] = join(denToCavern, { 0.56, 0.49 }),
                [seer] = join(seerToDen, denToCavern, { 0.56, 0.49 }),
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
                join({ 0.62, 0.87, 0.6, 0.82 }, denToSeer),
                [forest] = join(wellToCavern, cavernToDen, denToSeer),
                [silken] = join({ 0.57, 0.1, 0.57, 0.2, 0.74, 0.2 }, lucentToCavern, cavernToDen, denToSeer),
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
                { 0.12, 0.49, 0.63, 0.49, 0.63, 0.14, 0.47, 0.14 },
                [desire] = { 0.44, 0.84, 0.63, 0.84, 0.63, 0.14, 0.47, 0.14 },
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
                { 0.12, 0.49, 0.63, 0.49, 0.63, 0.84, 0.47, 0.84 },
                [enfeeblement] = { 0.44, 0.14, 0.63, 0.14, 0.63, 0.84, 0.47, 0.84 },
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
            path = with({ { 0.5, 0.88, 0.5, 0.62 } }, prisonPath),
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
            path = with({ { 0.5, 0.88, 0.5, 0.62 } }, prisonPath),
            signs = { [seat] = { { "ring", 0.5, 0.53, 82, 82, "gold" } } },
            tip = "Un curatore la rianima. Poi «Show me the path, Priestess»: si apre il passaggio a nord.",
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
            path = with({ { 0.5, 0.45, 0.5, 0.2 } }, prisonPath),
            tip = "Decidete chi toglie le maledizioni. Abilità forti per l'ultimo 20%.",
        },
    },
    floors = {
        { "caves", "Caverne" },
        { "prison", "Prigione" },
        { "expanse", "Sonya" },
    },
    levels = {
        caves = map(maps.caves, {
            [forest] = { 0.44, 0.21, 300, 120 },
            [silken] = { 0.57, 0.08, 120, 86 },
            [lucent] = { 0.76, 0.25, 110, 120 },
            [den] = { 0.59, 0.74, 150, 120 },
            [seer] = { 0.89, 0.78, 110, 100 },
        }),
        prison = map(maps.prison, {
            [prison] = { 0.63, 0.49, 170, 164 },
            [enfeeblement] = { 0.41, 0.15, 114, 102 },
            [desire] = { 0.41, 0.84, 114, 102 },
        }),
        expanse = map(maps.expanse, {
            [seat] = { 0.5, 0.55, 120, 110 },
            [vault] = { 0.5, 0.16, 120, 100 },
        }),
    },
}
