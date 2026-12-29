local _, addon = ...
-- The ways through the four wings of the Scarlet Monastery for the window that
-- follows the group. Format in WalkSunkenTemple.lua. The maps are ours, drawn from
-- the relative places in the client's data, north up; the guides show them too.
--
-- The wings are one instance for the client: DungeonLootModel tells them apart. The
-- rooms are the names of its building data; none was seen in the game yet. The
-- first hall of each wing has no name.
local guides, walks = addon.DungeonGuideContent.entries, addon.DungeonWalkData

-- The guide of a wing shows its way as one part with the map.
local function part(key, map)
    local text = { "Il percorso", draw = map }
    for _, line in ipairs(guides[key].route) do
        text[#text + 1] = line
    end
    guides[key].parts, guides[key].route = { text }, nil
end

local hearts = { 1113, "20 Heart of Zeal dai nemici Scarlet" }
local key = 7146

-- Graveyard ------------------------------------------------------------------

local atonement, cloister, tomb = "Chamber of Atonement", "Forlorn Cloister", "Honor's Tomb"
local graveyard = {
    ground = "stone",
    height = 330,
    rooms = {
        [atonement] = { 0.74, 0.43, 110, 100 },
        [cloister] = { 0.4, 0.5, 200, 190 },
        [tomb] = { 0.13, 0.27, 100, 150 },
    },
    shapes = {
        { "wall", 0.4, 0.5, 190, 180, "stone", 0.5 },
        { "wall", 0.74, 0.43, 100, 90, "stone", 0.5 },
        { "wall", 0.13, 0.27, 90, 140, "stone", 0.5 },
        { "wall", 0.855, 0.8, 100, 26, "path" },
        { "wall", 0.8, 0.68, 26, 105, "path" },
        { "wall", 0.655, 0.34, 100, 26, "path" },
        { "wall", 0.255, 0.4, 100, 26, "path" },
    },
    tokens = {
        { 3983, 0.74, 0.4, text = "Vishas" },
        { 4543, 0.13, 0.38, text = "Thalnos" },
        { 6488, 0.13, 0.12, text = "Champion" },
        { 6489, 0.46, 0.64, text = "Ironspine" },
        { 6490, 0.29, 0.64, text = "Azshir" },
        { "door", 0.93, 0.79, text = "Entrata" },
    },
}
part("scarletGraveyard", graveyard)

walks.scarletGraveyard = {
    known = { atonement, cloister, tomb },
    steps = {
        {
            id = "vishas",
            title = "Interrogator Vishas",
            level = "graveyard",
            bosses = { { 3983, 444, name = "Interrogator Vishas" } },
            rooms = { atonement },
            quests = { hearts },
            way = { "Segui il corridoio, prima sala" },
            path = { { 0.93, 0.8, 0.8, 0.8, 0.8, 0.5 } },
            tip = "Vorrel Sengutz, nella sala di Vishas, dà la missione Vorrel's Revenge.",
        },
        {
            id = "rares",
            title = "I tre rari",
            level = "graveyard",
            optional = true,
            list = true,
            during = { "thalnos" },
            aside = "I rari del cimitero",
            bosses = {
                { 6489, name = "Ironspine" },
                { 6490, name = "Azshir the Sleepless" },
                { 6488, name = "Fallen Champion" },
            },
            way = { "Fra le tombe. Clicca chi è morto", [cloister] = "Fra le tombe. Clicca chi è morto" },
            path = { { 0.52, 0.45, 0.46, 0.56, 0.29, 0.56 } },
            tip = "Non ci sono mai tutti e tre: finito il giro, «Fatto».",
        },
        {
            id = "thalnos",
            title = "Bloodmage Thalnos",
            level = "graveyard",
            leaves = { "vishas" },
            bosses = { { 4543, 445, 2779, 2818, name = "Bloodmage Thalnos" } },
            rooms = { tomb },
            way = {
                "Attraversa il cimitero, cripta a ovest",
                [cloister] = "La cripta è in fondo, a ovest",
            },
            path = {
                { 0.74, 0.34, 0.56, 0.34, 0.5, 0.5, 0.3, 0.5, 0.3, 0.4, 0.18, 0.4 },
                [cloister] = { 0.56, 0.34, 0.5, 0.5, 0.3, 0.5, 0.3, 0.4, 0.18, 0.4 },
            },
        },
    },
    levels = { graveyard = graveyard },
}

-- Library --------------------------------------------------------------------

local huntsman, gallery, athenaeum = "Huntsman's Cloister", "Gallery of Treasures", "Athenaeum"
local library = {
    ground = "stone",
    height = 380,
    rooms = {
        [huntsman] = { 0.298, 0.6, 112, 116 },
        [gallery] = { 0.528, 0.282, 62, 148 },
        [athenaeum] = { 0.884, 0.5, 100, 330 },
    },
    shapes = {
        { "wall", 0.089, 0.18, 26, 60, "path" },
        { "wall", 0.129, 0.147, 68, 26, "path" },
        { "wall", 0.168, 0.327, 26, 162, "path" },
        { "wall", 0.196, 0.506, 56, 26, "path" },
        { "wall", 0.278, 0.791, 26, 80, "path" },
        { "wall", 0.412, 0.629, 62, 26, "path" },
        { "wall", 0.446, 0.512, 26, 115, "path" },
        { "wall", 0.488, 0.394, 70, 26, "path" },
        { "wall", 0.708, 0.167, 215, 26, "path" },
        { "wall", 0.886, 0.449, 26, 240, "path" },
        { "wall", 0.298, 0.6, 106, 110, "stone", 0.5 },
        { "wall", 0.278, 0.86, 90, 80, "stone", 0.5 },
        { "wall", 0.528, 0.282, 56, 142, "stone", 0.5 },
        { "wall", 0.884, 0.282, 56, 142, "stone", 0.5 },
        { "area", 0.883, 0.77, 100, 100, "stone" },
    },
    tokens = {
        { 3974, 0.278, 0.84, text = "Loksey" },
        { 6487, 0.883, 0.74, text = "Doan" },
        { "door", 0.089, 0.24, text = "Entrata" },
    },
}
part("scarletLibrary", library)

-- The two side rooms with the books of the quests.
local books = {
    { "ring", 0.452, 0.293, 44, 44, "gold" },
    { "ring", 0.884, 0.1, 44, 44, "gold" },
}

walks.scarletLibrary = {
    known = { huntsman, gallery, athenaeum },
    ending = "Con la Scarlet Key si aprono Armory e Cathedral, dalla sala d'ingresso.",
    steps = {
        {
            id = "loksey",
            title = "Houndmaster Loksey",
            level = "library",
            bosses = { { 3974, 446, name = "Houndmaster Loksey" } },
            rooms = { huntsman },
            quests = { { 1048, "sconfiggi Houndmaster Loksey" }, hearts },
            way = {
                "Segui il corridoio fino al cortile",
                [huntsman] = "Nel cortile piccolo, a sud",
                [gallery] = "Torna al cortile, poi a sud",
                [athenaeum] = "Torna al cortile, poi a sud",
            },
            path = {
                { 0.089, 0.24, 0.089, 0.147, 0.168, 0.147, 0.168, 0.506, 0.224, 0.506 },
                [huntsman] = { 0.224, 0.528, 0.224, 0.71, 0.278, 0.71, 0.278, 0.79 },
                [gallery] = {
                    0.529,
                    0.282,
                    0.529,
                    0.394,
                    0.446,
                    0.394,
                    0.446,
                    0.629,
                    0.378,
                    0.629,
                    0.278,
                    0.71,
                    0.278,
                    0.79,
                },
                [athenaeum] = { 0.886, 0.167, 0.529, 0.167, 0.529, 0.394, 0.446, 0.394, 0.446, 0.629 },
            },
        },
        {
            id = "doan",
            title = "Arcanist Doan",
            level = "library",
            bosses = { { 6487, 447, name = "Arcanist Doan" } },
            rooms = { athenaeum },
            quests = {
                { 1160, "Beginnings of the Undead Threat: prima stanza segnata" },
                { 1049, "Compendium of the Fallen: seconda stanza segnata" },
                { 1951, "Rituals of Power: seconda stanza segnata" },
                hearts,
            },
            way = {
                "Esci a est e segui i corridoi",
                [huntsman] = "Esci a est e segui i corridoi",
                [gallery] = "Avanti a nord, poi a est",
                [athenaeum] = "In fondo a sud, nella sala rotonda",
            },
            path = {
                {
                    0.278,
                    0.79,
                    0.278,
                    0.71,
                    0.378,
                    0.629,
                    0.446,
                    0.629,
                    0.446,
                    0.394,
                    0.529,
                    0.394,
                    0.529,
                    0.167,
                    0.886,
                    0.167,
                    0.886,
                    0.67,
                },
                [gallery] = { 0.529, 0.282, 0.529, 0.167, 0.886, 0.167, 0.886, 0.67 },
                [athenaeum] = { 0.886, 0.22, 0.886, 0.67 },
            },
            signs = { books, [athenaeum] = { books[2] } },
            tip = "A metà vita prepara Detonation: tutti ai bordi o dietro un pilastro.",
        },
        {
            id = "key",
            title = "The Scarlet Key",
            level = "library",
            bosses = { { "key", item = key } },
            way = { "Nel forziere, dietro Arcanist Doan" },
            signs = { { { "ring", 0.883, 0.87, 50, 50, "gold" } } },
            tip = "Apre Armory e Cathedral: prendetela tutti.",
        },
    },
    levels = { library = library },
}

-- Armory ---------------------------------------------------------------------

local training, footman = "Training Grounds", "Footman's Armory"
local crusader, champions = "Crusader's Armory", "Hall of Champions"
local armory = {
    ground = "stone",
    height = 380,
    rooms = {
        [training] = { 0.405, 0.791, 132, 84 },
        [footman] = { 0.562, 0.555, 182, 62 },
        [crusader] = { 0.562, 0.35, 190, 72 },
        [champions] = { 0.76, 0.14, 116, 104 },
    },
    shapes = {
        { "wall", 0.405, 0.791, 127, 78, "stone", 0.5 },
        { "wall", 0.562, 0.555, 178, 58, "stone", 0.5 },
        { "wall", 0.562, 0.35, 186, 68, "stone", 0.5 },
        { "wall", 0.346, 0.901, 88, 26, "path" },
        { "wall", 0.404, 0.76, 26, 130, "path" },
        { "wall", 0.483, 0.619, 110, 26, "path" },
        { "wall", 0.562, 0.555, 26, 73, "path" },
        { "wall", 0.633, 0.491, 101, 26, "path" },
        { "wall", 0.703, 0.436, 26, 67, "path" },
        { "wall", 0.605, 0.381, 129, 26, "path" },
        { "wall", 0.508, 0.35, 26, 49, "path" },
        { "wall", 0.561, 0.319, 83, 26, "path" },
        { "wall", 0.615, 0.27, 26, 63, "path" },
        { "wall", 0.519, 0.23, 128, 26, "path" },
        { "wall", 0.423, 0.185, 26, 60, "path" },
        { "wall", 0.571, 0.14, 183, 26, "path" },
        { "area", 0.76, 0.14, 110, 100, "stone" },
    },
    tokens = {
        { 3975, 0.76, 0.12, text = "Herod" },
        { "door", 0.27, 0.89, text = "Entrata" },
    },
}
part("scarletArmory", armory)

local toHerod = {
    { 0.27, 0.901 },
    { 0.404, 0.901 },
    { 0.404, 0.619 },
    { 0.562, 0.619 },
    { 0.562, 0.491 },
    { 0.703, 0.491 },
    { 0.703, 0.381 },
    { 0.508, 0.381 },
    { 0.508, 0.319 },
    { 0.615, 0.319 },
    { 0.615, 0.23 },
    { 0.423, 0.23 },
    { 0.423, 0.14 },
    { 0.7, 0.14 },
}
-- The rest of the way from one of its corners.
local function from(corner)
    local path = {}
    for index = corner, #toHerod do
        path[#path + 1], path[#path + 2] = toHerod[index][1], toHerod[index][2]
    end
    return path
end

walks.scarletArmory = {
    known = { training, footman, crusader, champions },
    ending = "Arrivano più di 20 reclute: restate uniti e usate gli attacchi ad area.",
    steps = {
        {
            id = "herod",
            title = "Herod",
            level = "armory",
            bosses = { { 3975, 448, name = "Herod" } },
            rooms = { champions },
            quests = { { 1048, "sconfiggi Herod" }, hearts },
            way = {
                "Una sola strada, fino alla sala rotonda",
                [training] = "Attraversa il cortile, esci a nord",
                [footman] = "Attraversa la sala, poi a nord",
                [crusader] = "Attraversa la sala, poi a nord",
            },
            path = { from(1), [training] = from(2), [footman] = from(4), [crusader] = from(7) },
            tip = "Quando gira su sé stesso scappate tutti, anche il tank. Chi attacca a distanza stia sulle scale.",
        },
    },
    levels = { armory = armory },
}

-- Cathedral ------------------------------------------------------------------

local gardens, chapel = "Chapel Gardens", "Crusader's Chapel"
local cathedral = {
    ground = "stone",
    height = 420,
    rooms = {
        [gardens] = { 0.46, 0.65, 400, 210 },
        [chapel] = { 0.471, 0.24, 210, 196 },
    },
    shapes = {
        { "wall", 0.46, 0.54, 390, 100, "stone", 0.5 },
        { "wall", 0.453, 0.78, 300, 80, "stone", 0.5 },
        { "wall", 0.471, 0.28, 200, 130, "stone", 0.5 },
        { "area", 0.471, 0.12, 110, 90, "stone" },
        { "wall", 0.646, 0.9, 212, 26, "path" },
        { "wall", 0.471, 0.84, 26, 74, "path" },
        { "wall", 0.522, 0.78, 80, 26, "path" },
        { "wall", 0.573, 0.7, 26, 92, "path" },
        { "wall", 0.617, 0.62, 73, 26, "path" },
        { "wall", 0.661, 0.56, 26, 76, "path" },
        { "wall", 0.566, 0.5, 127, 26, "path" },
        { "wall", 0.471, 0.44, 26, 76, "path" },
        { "wall", 0.72, 0.34, 100, 20, "path" },
        { "wall", 0.815, 0.29, 20, 60, "path" },
    },
    tokens = {
        { 3976, 0.471, 0.31, text = "Mograine" },
        { 3977, 0.471, 0.1, text = "Whitemane" },
        { 4542, 0.815, 0.2, text = "Fairbanks" },
        { "door", 0.84, 0.89, text = "Entrata" },
    },
}
part("scarletCathedral", cathedral)

local toChapel = {
    0.84,
    0.9,
    0.471,
    0.9,
    0.471,
    0.78,
    0.573,
    0.78,
    0.573,
    0.62,
    0.661,
    0.62,
    0.661,
    0.5,
    0.471,
    0.5,
    0.471,
    0.41,
}

walks.scarletCathedral = {
    known = { gardens, chapel },
    steps = {
        {
            id = "fairbanks",
            title = "High Inquisitor Fairbanks",
            level = "cathedral",
            optional = true,
            during = { "mograine" },
            aside = "Fairbanks: stanza segreta",
            bosses = { { 4542, 449, name = "High Inquisitor Fairbanks" } },
            way = {
                "Lato destro: la torcia apre la porta",
                [gardens] = "Entra nella cappella, poi a destra",
            },
            path = {
                { 0.471, 0.41, 0.6, 0.34, 0.815, 0.34, 0.815, 0.28 },
                [gardens] = toChapel,
            },
            tip = "La torcia al muro apre la porta. Lui sembra morto finché non lo toccate.",
        },
        {
            id = "mograine",
            title = "Mograine e Whitemane",
            level = "cathedral",
            -- One encounter for the client: it ends when both are dead.
            bosses = {
                { 3976, 450, name = "Scarlet Commander Mograine" },
                { 3977, name = "High Inquisitor Whitemane" },
            },
            proves = { "mograine" },
            quests = { { 1048, "sconfiggi Mograine e Whitemane" }, hearts },
            way = {
                "Attraversa il cortile, poi la cappella",
                [chapel] = "Svuotala tutta, poi tira Mograine",
            },
            path = { toChapel },
            tip = "Morto lui arriva Whitemane: vi addormenta e lo resuscita. Poi uccidete lei e interrompete le cure.",
        },
    },
    levels = { cathedral = cathedral },
}

addon.DungeonWalkData.scarletCathedral.back = { portal = { "cathedral", 0.84, 0.9 } }
