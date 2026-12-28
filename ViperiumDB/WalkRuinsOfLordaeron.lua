local _, addon = ...
-- The way through the Ruins of Lordaeron for the window that follows the group.
-- Format in WalkSunkenTemple.lua.
--
-- The way is a ring around the palace, from the north-east clockwise. The names
-- of the rooms are those of the client's building data, none seen in the game
-- yet. "Lordamere Overlook" begins at The Baron and goes on past Viktor's
-- house: it does not tell where the group is. North is up.
local alley, overlook = "King's Alley", "Lordamere Overlook"
local market, graveyard = "Market Street", "Lordaeron Graveyard"

addon.DungeonWalkData.ruinsOfLordaeron = {
    known = { alley, overlook, market, graveyard },
    ending = "Ora può apparire il Lordaeron Captain, un raro: guardate a ovest, in Market Street.",
    steps = {
        {
            id = "witherfang",
            title = "Witherfang",
            level = "ruins",
            bosses = { { 250483, 3353, name = "Witherfang" } },
            quests = {
                { 95216, "prendi la Highly Toxic Strain" },
                { 92421, "25 Intact Limbs, dai non morti di tutto il dungeon" },
            },
            rooms = { alley },
            way = { "Giù per le scale, a est" },
            path = { { 0.685, 0.108, 0.852, 0.115, 0.859, 0.308 } },
        },
        {
            id = "baron",
            title = "The Baron",
            level = "ruins",
            bosses = { { 250660, 3355, name = "The Baron" } },
            way = { "A sud lungo il muro, poi a ovest" },
            path = { { 0.859, 0.415, 0.859, 0.6, 0.769, 0.646, 0.731, 0.738, 0.676, 0.815 } },
            tip = "La Abominable Head che lascia dà una missione: raccoglietela.",
        },
        {
            id = "viktor",
            title = "Viktor the Vile",
            level = "ruins",
            bosses = { { 256035, 3411, name = "Viktor the Vile" } },
            way = {
                "Oltre il muretto a ovest, casa bruciata",
                [market] = "Torna a sud, nella casa bruciata",
                [graveyard] = "Esci, poi a ovest: casa bruciata",
            },
            path = {
                { 0.611, 0.823, 0.5, 0.818, 0.389, 0.823, 0.333, 0.762, 0.287, 0.757 },
                [market] = { 0.315, 0.585, 0.333, 0.692, 0.315, 0.757 },
                [graveyard] = { 0.37, 0.585, 0.315, 0.585, 0.333, 0.692, 0.315, 0.757 },
            },
            tip = "Accendi il fuoco nel camino: cinque ondate, poi arriva lui.",
        },
        {
            id = "abandoned",
            title = "The Abandoned",
            level = "ruins",
            bosses = { { 250631, 3357, name = "The Abandoned" } },
            rooms = { market },
            way = { "A nord: statua dagli occhi rossi" },
            path = { { 0.296, 0.757, 0.333, 0.738, 0.333, 0.631 } },
            tip = "Avvicinarsi alla statua fa partire tre ondate, poi arriva lui.",
        },
        {
            id = "bjork",
            title = "Bjork",
            level = "ruins",
            bosses = { { 256097, 3412, name = "Bjork" } },
            quests = { { 95204, "tieni lo stemma fino alla consegna" } },
            rooms = { market },
            way = {
                "Dalla statua a nord",
                [market] = "Scale in fondo, a destra, poi finestra",
            },
            path = { { 0.315, 0.538, 0.317, 0.446, 0.333, 0.4, 0.315, 0.338 } },
            tip = "Crest of Lordaeron: cercalo nelle torri e sui muri, qui e alla statua.",
        },
        {
            id = "rathmael",
            title = "Rath'mael",
            level = "ruins",
            bosses = { { 250657, 3354, name = "Rath'mael" } },
            quests = {
                { 92422, "sconfiggi Rath'mael" },
                { 92401, "Edward è a ovest nel cimitero, vicino a una lapide" },
            },
            rooms = { graveyard },
            way = {
                "Dentro il recinto: si entra da nord",
                [market] = "A est, poi giù nel cimitero",
            },
            path = { { 0.324, 0.431, 0.37, 0.462, 0.389, 0.538, 0.404, 0.669 } },
        },
    },
    levels = {
        ruins = {
            ground = "stone",
            height = 340,
            shapes = {
                { "wall", 0.778, 0.115, 110, 26, "path" },
                { "wall", 0.859, 0.369, 44, 190, "path" },
                { "wall", 0.787, 0.631, 90, 34, "path" },
                { "wall", 0.722, 0.738, 60, 60, "path" },
                { "wall", 0.5, 0.823, 190, 36, "path" },
                { "wall", 0.315, 0.692, 34, 90, "path" },
                { "wall", 0.315, 0.446, 40, 130, "path" },
                { "wall", 0.37, 0.438, 50, 26, "path" },
                { "area", 0.852, 0.385, 74, 90, "stone" },
                { "area", 0.648, 0.831, 90, 70, "stone" },
                { "area", 0.25, 0.762, 80, 64, "stone" },
                { "area", 0.296, 0.569, 90, 62, "stone" },
                { "area", 0.287, 0.315, 100, 70, "stone" },
                { "area", 0.426, 0.692, 74, 84, "dark" },
                { "pit", 0.593, 0.415, 130, 150, "dark" },
            },
            tokens = {
                { "door", 0.667, 0.092, text = "Entrata" },
                { 250483, 0.854, 0.377 },
                { 250660, 0.646, 0.823 },
                { 256035, 0.241, 0.762 },
                { 250631, 0.287, 0.569 },
                { 256097, 0.296, 0.308 },
                { 250657, 0.426, 0.692 },
            },
            rooms = {
                [alley] = { 0.833, 0.446, 100, 220 },
                [market] = { 0.296, 0.446, 110, 190 },
                [graveyard] = { 0.426, 0.692, 90, 100 },
            },
        },
    },
}
