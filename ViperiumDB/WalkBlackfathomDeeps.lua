local _, addon = ...
-- The way through Blackfathom Deeps for the window that follows the group.
-- Format in WalkSunkenTemple.lua. North is up.
--
-- "The Pool of Ask'ar" is all the west of the first floor, Lady Sarevess and
-- the way south too: after Ghamoo-ra the steps follow the kills. The place of
-- Gelihast has no name.
local askar, sacellum = "The Pool of Ask'ar", "The Drowned Sacellum"
local ruins, sanctum, forgotten = "Moonshrine Ruins", "Moonshrine Sanctum", "The Forgotten Pool"
local lair = "Aku'mai's Lair"

addon.DungeonWalkData.blackfathomDeeps = {
    known = { askar, sacellum, ruins, sanctum, forgotten, lair },
    steps = {
        {
            id = "ghamoora",
            title = "Ghamoo-ra",
            level = "pool",
            bosses = { { 4887, 2697, 2761, 2916, name = "Ghamoo-ra" } },
            tip = "Se cadi dai pilastri torni all'inizio: salta senza fretta.",
            rooms = { askar },
            way = { "Salta sui pilastri, poi a ovest", [sacellum] = "Salta sui pilastri, poi a ovest" },
            path = {
                { 0.66, 0.088, 0.768, 0.088, 0.768, 0.339, 0.717, 0.409, 0.491, 0.424, 0.453, 0.485 },
                [sacellum] = { 0.768, 0.182, 0.768, 0.339, 0.717, 0.409, 0.491, 0.424, 0.453, 0.485 },
            },
        },
        {
            id = "sarevess",
            title = "Lady Sarevess",
            level = "pool",
            bosses = { { 4831, 2699, 2762, 2915, name = "Lady Sarevess" } },
            tip = "Bloccate una delle due naga, uccidete l'altra, poi lei.",
            way = { "Passaggio sott'acqua a nord-ovest" },
            path = { { 0.358, 0.515, 0.292, 0.433, 0.132, 0.433 } },
        },
        {
            id = "gelihast",
            title = "Gelihast",
            level = "pool",
            bosses = { { 6243, 2704, 2763, 2914, name = "Gelihast" } },
            quests = {
                { 6564, "la Damp Note cade dalle Blackfathom Tide Priestess" },
            },
            tip = "Argent Guard Thaelrid (1) dà la missione su Kelris. Dopo Gelihast clicca l'altare: è un bonus.",
            way = { "A sud, poi a est fino ai murloc" },
            path = {
                {
                    0.132,
                    0.433,
                    0.289,
                    0.433,
                    0.289,
                    0.773,
                    0.409,
                    0.773,
                    0.409,
                    0.918,
                    0.836,
                    0.918,
                    0.836,
                    0.712,
                },
            },
        },
        {
            id = "lorgus",
            title = "Lorgus Jett",
            level = "shrine",
            bosses = { { 12902, 2710, 2764, 2913, name = "Lorgus Jett" } },
            quests = {
                { 6565, "Lorgus Jett è il bersaglio" },
                { 1740, "i Soran'ruk Fragment cadono dai Twilight Acolyte" },
            },
            tip = "Fa la ronda: può stare in uno dei due rami. Uccidetelo prima di proseguire.",
            way = { "Oltre i murloc, corridoio a nord" },
            path = { { 0.332, 0.187, 0.183, 0.187, 0.183, 0.271 } },
        },
        {
            id = "aquanis",
            title = "Baron Aquanis",
            level = "shrine",
            optional = true,
            during = { "kelris" },
            aside = "Baron Aquanis: Fathom Stone",
            bosses = { { 12876, 2694, name = "Baron Aquanis" } },
            quests = {
                { 6921, "prendi il Fathom Core dalla Fathom Stone" },
                { 6922, "Baron Aquanis è il bersaglio" },
            },
            tip = "Compare quando si tocca la Fathom Stone: aspettate il gruppo.",
            way = { "Tuffati: la pietra è sul fondo a ovest" },
            path = { { 0.077, 0.512, 0.077, 0.648, 0.143, 0.723 } },
        },
        {
            id = "serrakis",
            title = "Old Serra'kis",
            level = "shrine",
            optional = true,
            during = { "kelris" },
            aside = "Old Serra'kis: sott'acqua",
            bosses = { { 4830, 2765, 2912, name = "Old Serra'kis" } },
            tip = "Occhio al respiro: risalite prima che la barra finisca.",
            rooms = { forgotten },
            way = { "Tuffati e nuota sotto il tempio" },
            path = { { 0.077, 0.512, 0.077, 0.648, 0.245, 0.648 } },
        },
        {
            id = "kelris",
            title = "Twilight Lord Kelris",
            level = "shrine",
            bosses = { { 4832, 2766, 2825, 2911, name = "Twilight Lord Kelris" } },
            quests = {
                { 6561, "prendi la Head of Kelris" },
                { 1740, "i Soran'ruk Fragment cadono dai Twilight Acolyte" },
            },
            rooms = { sanctum },
            way = {
                "Oltre l'acqua, su nel tempio",
                [ruins] = "Oltre l'acqua, su nel tempio",
                [forgotten] = "Riemergi, poi su nel tempio",
            },
            path = {
                { 0.183, 0.337, 0.183, 0.491, 0.077, 0.491, 0.077, 0.617, 0.226, 0.617, 0.377, 0.753 },
                [ruins] = { 0.077, 0.617, 0.226, 0.617, 0.377, 0.753 },
                [forgotten] = { 0.298, 0.723, 0.377, 0.753 },
            },
        },
        {
            id = "braziers",
            title = "I quattro bracieri",
            level = "shrine",
            over = { lair },
            bosses = { { "braziers" } },
            tip = "Quattro ondate: 3 tartarughe grandi, 10 piccole, 4 granchi, 2 servitori.",
            rooms = { sanctum },
            way = {
                "Un braciere alla volta, dietro Kelris",
                [sanctum] = "Un braciere alla volta, dietro Kelris",
            },
            path = { { 0.445, 0.753, 0.509, 0.681 } },
        },
        {
            id = "akumai",
            title = "Aku'mai",
            level = "shrine",
            bosses = { { 4829, 2767, 2891, 2910, name = "Aku'mai" } },
            rooms = { lair },
            way = { "Oltre la porta dietro la statua", [sanctum] = "Oltre la porta dietro la statua" },
            path = { { 0.494, 0.792, 0.726, 0.792 } },
        },
    },
    floors = { { "pool", "Grotte" }, { "shrine", "Tempio" } },
    levels = {
        pool = {
            ground = "cave",
            height = 330,
            shapes = {
                { "wall", 0.708, 0.088, 90, 26, "path" },
                { "wall", 0.768, 0.13, 26, 54, "path" },
                { "wall", 0.6, 0.409, 124, 26, "path" },
                { "area", 0.774, 0.339, 116, 116, "water" },
                { "area", 0.4, 0.561, 132, 132, "water" },
                { "wall", 0.202, 0.433, 126, 26, "path" },
                { "area", 0.087, 0.433, 78, 78, "stone" },
                { "wall", 0.289, 0.633, 26, 118, "path" },
                { "wall", 0.311, 0.773, 130, 26, "path" },
                { "wall", 0.409, 0.845, 26, 74, "path" },
                { "wall", 0.623, 0.918, 252, 26, "path" },
                { "wall", 0.836, 0.827, 26, 86, "path" },
                { "wall", 0.904, 0.839, 70, 26, "path" },
                { "area", 0.853, 0.606, 84, 84, "stone" },
            },
            tokens = {
                { "door", 0.645, 0.088, text = "Entrata" },
                { 4887, 0.4, 0.561, text = "Ghamoo-ra" },
                { 4831, 0.079, 0.433, text = "Sarevess" },
                { "watch", 0.215, 0.773, text = "Thaelrid", number = 1 },
                { 6243, 0.842, 0.594, text = "Gelihast" },
                { "stairs", 0.921, 0.836, text = "Al tempio" },
            },
            rooms = {
                [askar] = { 0.292, 0.658, 250, 202 },
                [sacellum] = { 0.679, 0.339, 220, 116 },
            },
        },
        shrine = {
            ground = "cave",
            height = 332,
            shapes = {
                { "wall", 0.258, 0.187, 106, 28, "path" },
                { "wall", 0.183, 0.289, 26, 160, "path" },
                { "wall", 0.13, 0.491, 82, 26, "path" },
                { "wall", 0.077, 0.56, 26, 72, "path" },
                { "wall", 0.23, 0.702, 164, 114, "water" },
                { "wall", 0.481, 0.735, 110, 96, "stone" },
                { "wall", 0.657, 0.792, 84, 26, "path" },
                { "area", 0.823, 0.789, 124, 124, "stone" },
            },
            tokens = {
                { "stairs", 0.332, 0.187, text = "Da Gelihast" },
                { 12902, 0.183, 0.337, text = "Lorgus Jett" },
                { 12876, 0.143, 0.795, text = "Fathom Stone" },
                { 4830, 0.268, 0.62, text = "Serra'kis" },
                { 4832, 0.423, 0.777, text = "Kelris" },
                { "flame", 0.54, 0.651, text = "Bracieri", task = "braziers" },
                { "door", 0.638, 0.792, text = "" },
                { 4829, 0.823, 0.789, text = "Aku'mai" },
            },
            rooms = {
                [ruins] = { 0.219, 0.702, 180, 118 },
                [sanctum] = { 0.481, 0.735, 118, 104 },
                [lair] = { 0.823, 0.789, 124, 124 },
            },
        },
    },
}

-- After a wipe: beyond Gelihast, to the temple.
addon.DungeonWalkData.blackfathomDeeps.back = {
    roads = { { "pool", { 0.84, 0.71, 0.84, 0.84, 0.92, 0.84 } } },
    links = { { "pool", 0.92, 0.84, "shrine", 0.33, 0.19 } },
}
