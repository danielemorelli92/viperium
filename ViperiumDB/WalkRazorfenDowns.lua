local _, addon = ...
-- The way through Razorfen Downs for the window that follows the group. Format
-- in WalkSunkenTemple.lua. North is up.
--
-- "Spiral of Thorns" is everything after Mordresh, Glutton and Amnennar too: there
-- the steps follow the kills.
local caller, pens = "The Caller's Chamber", "The Murder Pens"
local bones, spiral = "The Bone Pile", "Spiral of Thorns"

addon.DungeonWalkData.razorfenDowns = {
    known = { caller, pens, bones, spiral },
    steps = {
        {
            id = "tutenkash",
            title = "Tuten'kash",
            level = "downs",
            bosses = { { 7355, 2780, name = "Tuten'kash" } },
            tip = "Suonate il gong tre volte: due ondate di ragni, poi Tuten'kash.",
            rooms = { caller },
            way = { "Segui il sentiero fino al gong" },
            path = { { 0.057, 0.119, 0.3, 0.119, 0.3, 0.345, 0.462, 0.345 } },
        },
        {
            id = "plaguemaw",
            title = "Plaguemaw the Rotting",
            level = "downs",
            optional = true,
            during = { "tutenkash", "mordresh" },
            aside = "Plaguemaw: libera Belnistrasz",
            bosses = { { 7356, 2781, name = "Plaguemaw the Rotting" } },
            quests = {
                { 3523, "parla con Belnistrasz nella cella (1)", true },
                { 3525, "scorta Belnistrasz all'idolo e difendilo 5 minuti" },
            },
            tip = "Ripulite la strada prima di partire: Belnistrasz non aspetta.",
            way = { "Belnistrasz (1), poi indietro all'idolo" },
            path = {
                {
                    0.791,
                    0.116,
                    0.791,
                    0.203,
                    0.675,
                    0.203,
                    0.675,
                    0.42,
                    0.532,
                    0.377,
                    0.3,
                    0.345,
                    0.3,
                    0.119,
                    0.349,
                    0.119,
                },
            },
        },
        {
            id = "mordresh",
            title = "Mordresh Fire Eye",
            level = "downs",
            bosses = { { 7357, 2782, name = "Mordresh Fire Eye" } },
            tip = "Prima gli scheletri attorno: l'ultimo gruppo attira anche lui.",
            rooms = { bones },
            way = { "Oltre le celle, sul mucchio d'ossa" },
            path = { { 0.532, 0.377, 0.675, 0.42, 0.675, 0.203, 0.791, 0.203, 0.791, 0.362, 0.868, 0.406 } },
        },
        {
            id = "glutton",
            title = "Glutton",
            level = "downs",
            bosses = { { 8567, 2784, name = "Glutton" } },
            way = {
                "Indietro a ovest, poi giù a sinistra",
                [spiral] = "Lungo la spirale: fa la ronda in basso",
            },
            path = {
                { 0.868, 0.522, 0.83, 0.545, 0.17, 0.545, 0.17, 0.667 },
                [spiral] = { 0.453, 0.545, 0.17, 0.545, 0.17, 0.667 },
            },
        },
        {
            id = "ragglesnout",
            title = "Ragglesnout",
            level = "downs",
            optional = true,
            during = { "glutton", "amnennar" },
            aside = "Ragglesnout, se c'è",
            bosses = { { 7354, 2783, name = "Ragglesnout" } },
            tip = "È raro: se non lo vedete, saltatelo.",
            way = { "Fa la ronda lungo la spirale" },
            path = { { 0.17, 0.725, 0.17, 0.881, 0.453, 0.881, 0.453, 0.658, 0.358, 0.681 } },
        },
        {
            id = "amnennar",
            title = "Amnennar the Coldbringer",
            level = "downs",
            bosses = { { 7358, 2785, name = "Amnennar the Coldbringer" } },
            quests = {
                { 3341, "prendi lo Skull of the Coldbringer" },
                { 97196, "The Coldbringer's Eye: globo blu dietro Amnennar" },
            },
            tip = "Restate vicini al tank e uccidete subito ogni spettro evocato.",
            way = { "Su per la spirale, fino alla tenda" },
            path = { { 0.17, 0.725, 0.17, 0.881, 0.453, 0.881, 0.453, 0.658, 0.358, 0.681 } },
        },
    },
    levels = {
        downs = {
            ground = "cave",
            height = 345,
            shapes = {
                { "wall", 0.209, 0.119, 202, 26, "path" },
                { "wall", 0.3, 0.232, 26, 104, "path" },
                { "wall", 0.374, 0.345, 104, 26, "path" },
                { "area", 0.532, 0.336, 104, 104, "stone" },
                { "wall", 0.653, 0.42, 48, 26, "path" },
                { "wall", 0.675, 0.313, 24, 100, "path" },
                { "wall", 0.734, 0.203, 86, 24, "path" },
                { "wall", 0.791, 0.22, 26, 124, "path" },
                { "wall", 0.836, 0.362, 74, 26, "path" },
                { "area", 0.906, 0.481, 94, 94, "stone" },
                { "wall", 0.498, 0.545, 372, 24, "path" },
                { "wall", 0.17, 0.713, 24, 140, "path" },
                { "wall", 0.311, 0.881, 174, 24, "path" },
                { "wall", 0.453, 0.771, 24, 100, "path" },
                { "wall", 0.389, 0.658, 92, 22, "path" },
                { "area", 0.336, 0.719, 74, 74, "stone" },
            },
            tokens = {
                { "door", 0.068, 0.119, text = "Entrata" },
                { 7356, 0.375, 0.119, text = "Idolo" },
                { 7355, 0.532, 0.325, text = "Tuten'kash" },
                { "watch", 0.791, 0.087, text = "Belnistrasz", number = 1 },
                { 7357, 0.906, 0.481, text = "Mordresh" },
                { 8567, 0.158, 0.725, text = "Glutton" },
                { 7354, 0.453, 0.823, text = "Ragglesnout" },
                { 7358, 0.336, 0.719, text = "Amnennar" },
            },
            rooms = {
                [caller] = { 0.532, 0.336, 104, 104 },
                [pens] = { 0.734, 0.249, 90, 148 },
                [bones] = { 0.906, 0.481, 94, 94 },
                [spiral] = { 0.311, 0.713, 178, 144 },
            },
        },
    },
}
