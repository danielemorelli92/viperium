local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of Onyxia's Lair. Format in GuideSunkenTemple.lua.

-- Onyxia seen from above against the back wall: head up, tail down.
local function landed(cracks)
    local shapes = {
        { "wall", 0.5, 0.045, 300, 14, "gold" },
        { "fall", 0.5, 0.78, 150, 104, "danger" },
        { "fall", 0.5, 0.18, 150, 80, "danger", true },
        { "egg", 0.07, 0.5, 34, 34, "fire" },
        { "egg", 0.93, 0.5, 34, 34, "fire" },
    }
    local tokens = {
        { "tank", 0.5, 0.15 },
        { "melee", 0.36, 0.42 },
        { "melee", 0.64, 0.42 },
        { "healer", 0.21, 0.34 },
        { "ranged", 0.24, 0.66 },
        { "healer", 0.79, 0.34 },
        { "ranged", 0.76, 0.66 },
        { "tank", 0.67, 0.15, text = "Riserva" },
    }
    if cracks then
        shapes[#shapes + 1] = { "crack", 0.33, 0.62, 74, 60, "fire" }
        shapes[#shapes + 1] = { "crack", 0.67, 0.62, 74, 60, "fire", true }
        shapes[#shapes + 1] = { "crack", 0.1, 0.85, 60, 50, "fire" }
        shapes[#shapes + 1] = { "crack", 0.9, 0.85, 60, 50, "fire", true }
        tokens[4][4] = "totem"
        tokens[6][4] = "totem"
    end
    return { ground = "lava", height = 260, shapes = shapes, tokens = tokens, boss = 0.5, bossY = 0.45 }
end

-- A floor plan in the pixels of the client's own map (uiMapID 248), north at the top;
-- the format is in GuideContents.lua. WalkOnyxiasLair.lua uses the same map.
local lair = addon.DungeonPlans.drawing({ 235, 72, 640, 580 }, "lava", {
    { 24, 306, 138, 375, 138 },
    { 24, 306, 138 },
    { 24, 375, 138 },
    { 28, 375, 138, 500, 146 },
    { 40, 480, 118, 500, 146 },
    { 40, 480, 118 },
    { 40, 500, 146 },
    { 24, 385, 108, 470, 104 },
    { 24, 385, 108 },
    { 24, 470, 104 },
    { 38, 382, 172, 390, 200 },
    { 28, 372, 150, 390, 198, 434, 244, 434, 378, 500, 455, 575, 540, 655, 543, 674, 520, 674, 360 },
    { 62, 645, 600, 690, 605 },
    { 62, 645, 600 },
    { 62, 690, 605 },
    { 34, 620, 565 },
    { 166, 674, 215 },
    { 160, 674, 250 },
    { 124, 674, 312 },
    { 26, 600, 262, 562, 274, 558, 305, 578, 340, 588, 385, 612, 410, 632, 422 },
    { 26, 600, 262 },
    { 26, 632, 422 },
    { 26, 748, 262, 786, 274, 790, 305, 770, 340, 760, 385, 736, 410, 716, 422 },
    { 26, 748, 262 },
    { 26, 716, 422 },
}, {
    { "door", 330, 138, text = "Ingresso" },
    { "kill", 434, 280, number = 1, text = "", color = "danger", task = "warders" },
    { "kill", 440, 385, number = 2, text = "", color = "danger", task = "warders" },
    { "kill", 508, 465, number = 3, text = "", color = "danger", task = "warders" },
    { "kill", 590, 541, number = 4, text = "", color = "danger", task = "warders" },
    { 10184, 674, 205, text = "Onyxia" },
    { "egg", 566, 318, text = "Uova", color = "fire" },
    { "egg", 782, 318, text = "Uova", color = "fire" },
})
addon.OnyxiasLairMap = lair

add("onyxiasLair", {
    about = "Un raid da 40 con un solo boss. Per entrare ognuno deve avere la Drakefire Amulet. L'ingresso è nella Wyrmbog, a Dustwallow Marsh. Contano le posizioni e la pazienza di chi fa danni, più dell'equipaggiamento.",
    parts = {
        {
            "Dal portale alla tana",
            "Un solo corridoio in discesa, con quattro Onyxian Warder. Uno alla volta: la mischia entra dopo la prima Fire Nova.",
            "Prima della tana dividete i compiti: tank principale, un tank per lato, chi toglie la paura.",
            "Entrate tutti insieme. Il tank corre per primo e porta Onyxia contro la parete di fondo.",
            "Il gruppo passa largo attorno alla coda e si ferma ai fianchi, lontano dalle uova sui due lati.",
            draw = lair,
        },
    },
    tips = {
        "Quattro o cinque tank, 8 o più healer, molti attacchi a distanza: per un quarto dello scontro Onyxia vola.",
        "Mettete un Tremor Totem in ogni gruppo con uno {sciamano|Shaman} e decidete l'ordine dei Fear Ward sul tank.",
        "Non contate sulle provocazioni per riprenderla. Chi provoca sta fra lei e la parete, o si gira verso il gruppo.",
    },
    mobs = {
        {
            "Onyxian Warder",
            "tank",
            "Uno alla volta, girato di spalle. La sua Fire Nova fa molto male: la mischia aspetta la prima.",
            20203,
        },
        {
            "Onyxian Whelp",
            "kill",
            "Escono dalle uova sui due lati. Un tank per lato li raccoglie, poi attacchi ad area.",
            "INV_Misc_Head_Dragon_Black",
        },
        {
            "Onyxian Lair Guard",
            "tank",
            "Due nella seconda fase, dalla galleria. Tank su di loro e mischia. Quando preparano Blast Nova allontanatevi 13 metri.",
            "INV_Misc_Head_Dragon_Black",
        },
    },
    bosses = {
        [10184] = {
            "Tre fasi: a terra fino al 65%, in volo fino al 40%, poi di nuovo a terra con la paura. Si perde quasi sempre per fretta.",
            "sides",
            phases = {
                {
                    "Fase 1 · A terra, fino al 65%",
                    "Muso contro la parete di fondo. Tutti ai fianchi: davanti brucia, dietro la coda ti lancia nelle uova.",
                    {
                        18435,
                        "Flame Breath",
                        "face",
                        "Cono di fuoco davanti a lei, mortale per chi non è il tank.",
                    },
                    {
                        15847,
                        "Tail Sweep",
                        "move",
                        "La coda lancia via. Chi cade fra le uova sveglia decine di piccoli draghi.",
                    },
                    {
                        18670,
                        "Knock Away",
                        "tank",
                        "Toglie al tank il 25% della minaccia. Il secondo tank resta subito sotto di lui.",
                    },
                    {
                        18500,
                        "Wing Buffet",
                        "tank",
                        "Spinge chi ha davanti: contro la parete il tank non si sposta.",
                    },
                    draw = landed(false),
                },
                {
                    "Fase 2 · In volo, dal 65% al 40%",
                    "Solo chi è a distanza la colpisce. Tank e mischia restano su piccoli draghi e guardie, metà per lato. State a 8-10 metri uno dall'altro.",
                    {
                        17086,
                        "Deep Breath",
                        "move",
                        "Attraversa la sala lasciando una striscia di fuoco quasi sempre mortale. All'avviso esci dalla linea davanti a lei, di lato.",
                    },
                    {
                        18392,
                        "Fireball",
                        "spread",
                        "Colpisce chi ha più minaccia e chi gli sta vicino, e gli azzera la minaccia.",
                    },
                    {
                        0,
                        "Onyxian Whelp",
                        "kill",
                        "Arrivano a ondate dai due lati: un tank li raccoglie, poi attacchi ad area.",
                        "INV_Misc_Head_Dragon_Black",
                    },
                    draw = {
                        ground = "lava",
                        height = 250,
                        shapes = {
                            { "lane", 0.54, 0.44, 390, 74, "fire" },
                            { "ring", 0.27, 0.14, 50, 50, "safe" },
                            { "ring", 0.44, 0.14, 50, 50, "safe" },
                            { "ring", 0.61, 0.14, 50, 50, "safe" },
                            { "ring", 0.27, 0.76, 50, 50, "safe" },
                            { "ring", 0.44, 0.76, 50, 50, "safe" },
                            { "ring", 0.61, 0.76, 50, 50, "safe" },
                        },
                        tokens = {
                            { "ranged", 0.27, 0.14 },
                            { "healer", 0.44, 0.14 },
                            { "ranged", 0.61, 0.14 },
                            { "ranged", 0.27, 0.76, text = "" },
                            { "healer", 0.44, 0.76, text = "" },
                            { "ranged", 0.61, 0.76, text = "" },
                            { "tank", 0.78, 0.14 },
                            { "egg", 0.9, 0.14, text = "Uova", color = "fire" },
                            { "tank", 0.78, 0.76, text = "" },
                            { "egg", 0.9, 0.76, text = "Uova", color = "fire" },
                            { "watch", 0.62, 0.42, text = "Deep Breath", color = "danger" },
                        },
                        boss = 0.11,
                        bossY = 0.44,
                    },
                },
                {
                    "Fase 3 · Di nuovo a terra, dal 40%",
                    "Stesse posizioni della prima fase. Fermate i danni finché il tank non l'ha riportata alla parete con un buon vantaggio.",
                    {
                        445498,
                        "Bellowing Roar",
                        "watch",
                        "Fa scappare tutti. Tremor Totem in ogni gruppo, Fear Ward e Berserker Rage per il tank.",
                    },
                    {
                        17731,
                        "Eruption",
                        "move",
                        "A ogni ruggito le crepe del pavimento eruttano lava: state negli spazi fra una crepa e l'altra.",
                    },
                    draw = landed(true),
                },
            },
            {
                15496,
                "Cleave",
                "face",
                "A terra: colpisce anche chi sta accanto al tank. Nessun altro davanti.",
            },
            mistakes = {
                "Fare danni appena atterra: si gira e il soffio colpisce tutto il gruppo.",
                "Stare vicino alla coda: finisci nelle uova.",
                "Lasciare vivi piccoli draghi all'inizio della terza fase.",
                "Curare solo dopo il ruggito: tutti a vita piena prima.",
            },
            tank = "Contro la parete di fondo, muso lontano da tutti. Nella terza fase tieni le difese per i primi secondi.",
            healer = "Healer fissi sul tank. Nella terza fase riporta tutti a vita piena fra un ruggito e l'altro.",
            damage = "Resta sotto la minaccia del tank. In volo colpisci lei solo da distanza, la mischia pensa ai piccoli draghi.",
        },
    },
})
