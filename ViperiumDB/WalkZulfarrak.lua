local _, addon = ...
-- The way through Zul'Farrak for the window that follows the group. Format in
-- WalkSunkenTemple.lua; the maps are those of the guide.
--
-- The client's data name no room here: the steps follow the kills, and the
-- window never knows that the group has arrived.
local maps = addon.ZulfarrakMaps
addon.ZulfarrakMaps = nil

local function map(drawing)
    return {
        ground = drawing.ground,
        height = drawing.height,
        shapes = drawing.shapes,
        tokens = drawing.tokens,
        rooms = {},
    }
end

addon.DungeonWalkData.zulfarrak = {
    known = {},
    routes = {
        {
            id = "chief",
            name = "Dritti a Chief Ukorz",
            about = "Theka, Zum'rah, la piramide e l'ultimo boss.",
            steps = {
                "theka",
                "antusul",
                "zumrah",
                "cages",
                "stairs",
                "weegli",
                "bly",
                "velratha",
                "gahzrilla",
                "ukorz",
            },
            detours = { "antusul", "bly", "velratha", "gahzrilla" },
        },
        {
            id = "all",
            name = "Tutti i boss",
            about = "Anche Antu'sul, Velratha e Gahz'rilla. Per lui serve il Mallet of Zul'Farrak.",
            item = 9240,
            itemText = "Hai il martello",
            steps = {
                "theka",
                "antusul",
                "zumrah",
                "cages",
                "stairs",
                "weegli",
                "bly",
                "velratha",
                "gahzrilla",
                "ukorz",
            },
            detours = { "bly" },
        },
    },
    steps = {
        {
            id = "theka",
            title = "Theka the Martyr",
            level = "loop",
            bosses = { { 7272, 596, name = "Theka the Martyr" } },
            way = { "Dritto alla piazza, poi a destra" },
            path = { { 0.77, 0.87, 0.77, 0.56, 0.85, 0.5, 0.85, 0.32, 0.75, 0.3, 0.72, 0.26 } },
            quests = {
                { 2936, "clicca la Tablet of Theka, vicino a lui" },
                { 3527, "la First Mosh'aru Tablet da Theka" },
                { 2865, "5 Uncracked Scarab Shell dagli scarabei" },
                { 3042, "20 Troll Temper: controlla ogni troll ucciso" },
            },
            tip = "Niente danni ad area: gli scarabei intorno si uniscono a lui.",
        },
        {
            id = "antusul",
            title = "Antu'sul",
            level = "loop",
            aside = "Antu'sul",
            during = { "theka", "zumrah" },
            bosses = { { 8127, 595, name = "Antu'sul" } },
            way = { "La grotta a est di Theka" },
            path = { { 0.74, 0.22, 0.88, 0.22 } },
            tip = "Parte appena vi avvicinate alla grotta: entra prima il tank.",
        },
        {
            id = "zumrah",
            title = "Witch Doctor Zum'rah",
            level = "loop",
            bosses = { { 7271, 597, name = "Witch Doctor Zum'rah" } },
            way = { "Da Theka a ovest, in fondo al cimitero" },
            path = { { 0.67, 0.21, 0.61, 0.17, 0.53, 0.16 } },
            quests = {
                { 96775, "prendi la testa di Zum'rah" },
                { 82084, "il Farraki Papyrus: zombie e tombe basse" },
            },
            tip = "Prima liberate il cimitero. Sembra pacifico: attacca quando siete vicini.",
        },
        {
            id = "cages",
            title = "Le gabbie in cima",
            level = "pyramid",
            bosses = { { "cages" } },
            way = { "Uccidete l'Executioner: ha la chiave" },
            path = { { 0.88, 0.28, 0.76, 0.4, 0.3, 0.4, 0.16, 0.32 } },
            tip = "Recuperate vita e mana prima di aprire: poi non c'è pausa.",
        },
        {
            id = "stairs",
            title = "La scalinata, Nekrum e Sezz'ziz",
            level = "pyramid",
            bosses = {
                { 7796, 598, name = "Nekrum Gutchewer" },
                { 7275, 599, name = "Shadowpriest Sezz'ziz" },
            },
            proves = { "cages" },
            way = { "Restate in cima, poi i due boss ai piedi" },
            path = { { 0.26, 0.4, 0.58, 0.4 } },
            signs = { { { "ring", 0.27, 0.4, 70, 70, "safe" } } },
            quests = { { 3042, "20 Troll Temper: controlla ogni troll ucciso" } },
            tip = "Chi scende presto sveglia tutta la scalinata.",
        },
        {
            id = "weegli",
            title = "La porta di Chief Ukorz",
            level = "pyramid",
            bosses = { { "weegli" } },
            way = { "Parlate con Weegli, il goblin di Bly" },
            tip = "Prima lui, poi Bly: se Bly vi attacca, la porta può restare chiusa.",
        },
        {
            id = "bly",
            title = "Sergeant Bly",
            level = "pyramid",
            aside = "Sergeant Bly",
            during = { "velratha", "gahzrilla", "ukorz" },
            bosses = { { 7604, name = "Sergeant Bly" } },
            way = { "Parlategli: attacca con i compagni" },
            quests = { { 2768, "prendi la Divino-matic Rod da Bly" } },
        },
        {
            id = "velratha",
            title = "Hydromancer Velratha",
            level = "loop",
            aside = "Hydromancer Velratha",
            during = { "ukorz" },
            bosses = { { 7795, 593, name = "Hydromancer Velratha" } },
            way = { "Dai piedi della piramide a sud" },
            path = { { 0.21, 0.18, 0.27, 0.22, 0.27, 0.42, 0.17, 0.44 } },
            quests = {
                { 2846, "prendi la Tiara of the Deep" },
                { 3527, "la Second Mosh'aru Tablet da Velratha" },
            },
            tip = "Gira attorno alla piscina: tiratela da sola.",
        },
        {
            id = "gahzrilla",
            title = "Gahz'rilla",
            level = "loop",
            aside = "Gahz'rilla: serve il martello",
            during = { "velratha", "ukorz" },
            bosses = { { 7273, 594, name = "Gahz'rilla" } },
            way = { "Suonate il gong vicino alla piscina" },
            path = { { 0.27, 0.24, 0.27, 0.46 } },
            quests = { { 2770, "prendi la Electrified Scale" } },
            tip = "Basta un Mallet of Zul'Farrak nel gruppo. Prima liberate la sala.",
        },
        {
            id = "ukorz",
            title = "Chief Ukorz e Ruuzlu",
            level = "loop",
            bosses = { { 7267, 600, name = "Chief Ukorz Sandscalp" } },
            proves = { "cages", "stairs", "weegli" },
            way = { "Piedi della piramide, porta a sud-est" },
            path = { { 0.21, 0.18, 0.29, 0.22, 0.36, 0.28, 0.45, 0.34 } },
        },
    },
    floors = { { "loop", "Il giro" }, { "pyramid", "Piramide" } },
    levels = { loop = map(maps.loop), pyramid = map(maps.pyramid) },
}

-- After a wipe: the city is a ring, so the pool is near the entrance.
addon.DungeonWalkData.zulfarrak.back = {
    roads = {
        { "loop", { 0.77, 0.87, 0.77, 0.56, 0.61, 0.58, 0.6, 0.68, 0.32, 0.68, 0.32, 0.6, 0.27, 0.46 } },
        { "loop", { 0.53, 0.16, 0.35, 0.18, 0.21, 0.18 } },
    },
}
