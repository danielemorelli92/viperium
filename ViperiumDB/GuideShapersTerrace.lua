local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of The Shaper's Terrace. Format in GuideSunkenTemple.lua.
-- One open crater, cut in three so that its encounters do not cover each other: the
-- west with the entrance, the middle with the tar, the east with the lake. In pixels
-- of the drawn map of the dungeon that players use (REFERENCES.md): the client has none
-- of its own. North is at the top. The format is in GuideContents.lua. Every part of
-- the guide leaves faint the encounters of the others. WalkShapersTerrace.lua uses the
-- same maps.
local drawing = addon.DungeonPlans.drawing

local maps = {
    west = drawing({ 24, 74, 340, 420 }, "temple", {
        { 210, 40, 288, 346, 288 },
        { 130, 50, 142, 350, 142, room = "The Tribunal of Ages" },
        { 130, 50, 142, 214, 142, room = "Watcher's Overlook" },
        { 100, 150, 390, 150, 484, room = "Ruby Spring" },
        { 110, 282, 380, 282, 484 },
        { 34, ring = { 148, 138, 46 }, tint = "water", over = true },
        { 28, 268, 126, 286, 164, 328, 164, 342, 118, tint = "water", over = true },
        { 30, 300, 208, tint = "water", over = true },
        { 14, 40, 268, 262, 268, 300, 320, 346, 386, tint = "path", over = true },
        { 58, 262, 412, 262, 474, tint = "water", over = true },
        { 78, 154, 432, tint = "lava", over = true },
    }, {
        { "door", 246, 460, text = "Entrata" },
        { 261974, 158, 444, text = "Cinder" },
        { 253201, 190, 290, text = "Titanosaur" },
        { 262297, 140, 134, text = "Snowtalon" },
    }),
    middle = drawing({ 340, 150, 390, 388 }, "temple", {
        { 76, 340, 212, 730, 212, room = "Walk of Communion" },
        { 76, 484, 212, 580, 212, room = "Regrowth Vestibule" },
        { 128, 352, 334, 730, 334 },
        { 140, 672, 174, 672, 500 },
        { 86, 352, 436, 620, 436, room = "Botanical Grounds" },
        { 44, 468, 292, 510, 312, 546, 350, tint = "dark", over = true },
        { 26, 458, 402, 508, 402, tint = "dark", over = true },
        { 14, 352, 386, 440, 384, tint = "path", over = true },
        { 14, 520, 386, 636, 398, tint = "path", over = true },
        { 34, 384, 496, 476, 496, tint = "hall" },
        { 34, 676, 344, 656, 400, 668, 460, 664, 500, tint = "water", over = true },
    }, {
        { 272561, 529, 204, text = "Vitrix" },
        { 261811, 650, 240, text = "Tor'Rel" },
        { "watch", 500, 326, text = "Cristallo", task = "fragment" },
        { 262081, 466, 416, text = "Bolt" },
        { 261813, 410, 450, text = "Venomridge" },
        { "door", 430, 498, text = "Cancello" },
    }),
    east = drawing({ 566, 224, 414, 396 }, "temple", {
        { 84, 566, 280, 910, 280 },
        { 96, 614, 240, 614, 502 },
        { 100, 868, 240, 868, 540 },
        { 190, 738, 320, 738, 500 },
        { 76, 640, 536, 900, 536, room = "Shaper's Plateau" },
        { 76, 880, 520, 944, 592 },
        { 104, 735, 402, room = "Pillar of Assimilation" },
        {
            38,
            769,
            338,
            788,
            353,
            801,
            373,
            807,
            396,
            805,
            419,
            795,
            441,
            779,
            459,
            758,
            470,
            735,
            474,
            712,
            470,
            691,
            459,
            675,
            441,
            665,
            419,
            663,
            396,
            669,
            373,
            682,
            353,
            701,
            338,
            tint = "water",
            over = true,
        },
        { 46, 654, 470, 654, 500, tint = "water", over = true },
        { 40, 806, 482, 806, 506, tint = "water", over = true },
    }, {
        { 261811, 640, 256, text = "Tor'Rel" },
        { 262127, 846, 393, text = "Matriarch" },
        { 261993, 934, 580, text = "King Op" },
        { 261812, 622, 470, text = "Thunderhoof" },
        { 261809, 735, 396, text = "Nanaya" },
    }),
}

-- WalkShapersTerrace.lua takes them from here.
addon.ShapersTerraceMaps = maps

local function part(map, ...)
    local focus = {}
    for _, id in ipairs({ ... }) do
        focus[id] = true
    end
    return setmetatable({ focus = focus }, { __index = map })
end

add("shapersTerrace", {
    about = "Un cratere all'aperto, dove si può andare a cavallo. Per la boss finale servono 60 Power Crystal: 15 rossi, 15 blu, 15 verdi e 15 gialli. Si raccolgono a Un'Goro o qui dentro.",
    order = {
        261974,
        253201,
        262297,
        272561,
        261811,
        262127,
        261993,
        261812,
        261813,
        262081,
        261809,
    },
    parts = {
        {
            "1 · I cristalli e Cinder",
            "Quattro boss si evocano: 15 cristalli del loro colore nel loro pannello. Deve averli tutti addosso la stessa persona.",
            "Raccoglieteli a Un'Goro prima di entrare: dentro ci sono, ma costano molti nemici in più.",
            "Dall'entrata salta nel laghetto e segui il bordo del cratere a ovest.",
            "Sali sul monte fra gli elementali di fuoco. In cima il pannello rosso chiama Cinder.",
            draw = part(maps.west, 261974),
        },
        {
            "2 · La strada di pietra e Snowtalon",
            "Torna giù e vai a nord. Il Titanosaur fa la ronda sulla strada larga: è facoltativo.",
            "Oltre la strada ci sono due cascate. Il pannello blu è nella grotta dietro quella di sinistra.",
            draw = part(maps.west, 253201, 262297),
        },
        {
            "3 · Il sentiero alto e Vitrix",
            "Vai a est e sali sul sentiero. Il cancello nella roccia porta alla grotta del pannello verde: chiama Vitrix.",
            "Tor'Rel e Izha'Rel girano insieme sullo stesso sentiero, più a est. Sono facoltativi.",
            draw = part(maps.middle, 272561, 261811),
        },
        {
            "4 · Il giro del lago",
            "Questa parte è facoltativa: serve solo per Direhorn Matriarch e Thunderhoof.",
            "Il sentiero scende a est, dalla Matriarch, poi gira a sud del lago verso Thunderhoof.",
            "A sud il passaggio è stretto: chi cade dal bordo finisce fuori dal dungeon.",
            "King Op è un raro: se c'è, è nell'angolo a sud-est.",
            draw = part(maps.east, 262127, 261812, 261993),
        },
        {
            "5 · Il catrame, Venomridge e Bolt",
            "Venomridge è a sud del catrame, davanti al cancello doppio.",
            "Il pannello giallo è subito dietro di lui: chiama Bolt.",
            "Nel catrame ci sono l'Achromatic Crystal e i Seeping Slime delle missioni.",
            draw = part(maps.middle, 261813, 262081),
        },
        {
            "6 · Nanaya",
            "Dal catrame vai a nord-est e passa il ponte a nord del lago, fino al Pillar of Assimilation.",
            "Il Titan Panel al centro funziona solo quando i quattro boss dei pannelli colorati sono morti.",
            draw = part(maps.east, 261809),
        },
    },
    tips = {
        "Dividete i colori prima di partire: una persona per ogni colore.",
        "I dinosauri più grandi fanno scappare: combattete in zone già vuote.",
    },
    mobs = {
        { "Tyrannosaur e Devilsaur", "watch", "Fanno scappare tutti: Tremor Totem.", 14100 },
        { "Ravasaur", "heal", "Sanguinamento e rallentamento su un bersaglio.", 13443 },
        { "Tar Walker", "dispel", "Blocca con le radici e rallenta con la pece.", 14180 },
        { "Stalker", "watch", "Attacca da invisibile: restate uniti.", "Ability_Stealth" },
    },
    bosses = {
        [253201] = {
            "Spinge e fa scappare: spalle al muro.",
            "wall",
            { 1294313, "Roar", "watch", "Fa scappare: Tremor Totem." },
            { 1294312, "Mighty Blow", "tank", "Lancia via il tank." },
        },
        [262297] = {
            "Gelo attorno a sé: distanza.",
            "range",
            { 1310514, "Howling Blast", "range", "Colpisce entro 8 metri." },
            { 1310354, "Frost Nova", "range", "Blocca chi è vicino." },
            steps = {
                "Evocatelo, poi portatelo fuori dalla grotta e lontano dai cristalli blu: zittiscono chi è vicino.",
                "Il tank lo tiene lontano da chi cura e da chi colpisce a distanza.",
            },
            tank = "Portalo fuori dalla grotta, lontano dai cristalli blu e da chi sta a distanza.",
        },
        [261974] = {
            "Stordisce il tank per 4 secondi: il secondo in minaccia deve reggere.",
            "swap",
            { 1310512, "Conflagration", "tank", "Il boss passa al secondo in minaccia." },
            { 1310267, "Radiating Heat", "heal", "Danno continuo a chi è vicino." },
            { 1289610, "Roar", "watch", "Fa scappare: Tremor Totem." },
            steps = {
                "Liberate prima gli elementali di fuoco attorno al pannello.",
                "Quando il tank è bloccato, il secondo in minaccia si allontana dal gruppo e usa le difese.",
                "Chi è a distanza resta lontano: scotta chi gli sta vicino.",
            },
        },
        [261813] = {
            "Veleno su tutto il gruppo.",
            "simple",
            { 1310365, "Poison Bolt Volley", "dispel", "Togli il veleno, iniziando dal tank." },
            { 3604, "Tendon Rip", "watch", "Rallenta il tank." },
            steps = {
                "Liberate i nemici attorno: spesso sono più pericolosi di lui.",
                "Togliete il veleno a tutti. Con uno {sciamano|Shaman} basta il Poison Cleansing Totem.",
            },
        },
        [262081] = {
            "Fulmini a catena: state larghi.",
            "spread",
            { 1310513, "Chain Lightning", "spread", "Rimbalza fra chi è vicino." },
            { 15588, "Thunderclap", "range", "Rallenta chi è vicino." },
        },
        [261812] = {
            "State larghi e uscite dalle nubi.",
            "spread",
            { 6535, "Lightning Cloud", "move", "Esci subito dalla nube." },
            { 1310513, "Chain Lightning", "spread", "Rimbalza fra chi è vicino: si può interrompere." },
            { 1244981, "Lightning Bolt", "interrupt", "Interrompi i lanci." },
        },
        [272561] = {
            "Tienilo girato di spalle al gruppo.",
            "cleave",
            { 1312870, "Poison Shock", "face", "Veleno davanti a lui." },
            { 1312869, "Leech Poison", "dispel", "Si cura con il veleno: toglilo." },
            steps = {
                "Chi attacca da vicino sta al limite della portata, gli altri oltre 10 metri.",
                "Tenete il tank sempre con la vita alta: i colpi di veleno sono pesanti.",
            },
        },
        [261811] = {
            "Combatte con Izha'Rel. Uccidi prima Tor'Rel.",
            "adds",
            damage = "Prima Tor'Rel, poi Izha'Rel.",
            { 1287756, "Fiery Talons", "dispel", "Dissolvi il fuoco dal tank." },
            { 15089, "Frost Shock", "watch", "Rallenta il bersaglio." },
            { 1287747, "Berserk", "tank", "Dal 30% attacca più in fretta." },
        },
        [262127] = {
            "Restate ai suoi fianchi, entro 8 metri: né davanti né dietro.",
            "sides",
            { 1287872, "Tail Lash", "move", "Coda: non stare dietro." },
            { 1287876, "Trihorn Charge", "stack", "Carica chi è oltre 8 metri." },
            { 1287886, "Puncture", "heal", "Ferita sul tank." },
        },
        [261809] = {
            "Boss finale. Ogni cristallo attiva un pericolo diverso: guarda a terra.",
            "sides",
            { 1290464, "Sonic Screech", "face", "Davanti solo il tank: interrompe chi lancia." },
            { 1290463, "Powerful Slam", "tank", "Colpo pesante sul tank." },
            { 1291301, "Poison Cloud", "move", "Cristallo verde: esci dalla nube." },
            { 1291167, "Blizzard", "move", "Cristallo blu: esci dalla bufera." },
            steps = {
                "Uccidete i due Stone Guardian all'ingresso, poi usate il Titan Panel al centro.",
                "Cambia elemento ogni 25% di vita. Guardate quale cristallo la carica: il colore dice quale pericolo arriva.",
                "Giallo: fulmini che rimbalzano, state larghi. Rosso: fiammata, allontanatevi.",
                "Verde e blu: uscite dalla nube o dalla bufera.",
            },
            mistakes = { "Stare davanti a lei senza essere il tank: l'urlo colpisce tutti quelli di fronte." },
        },
        [261993] = {
            "Raro gorilla bianco, all'estremo sud-est. Tieni il tank con la vita alta.",
            "simple",
            { 12553, "Shock", "heal", "Danni di natura sul tank: cura." },
        },
    },
})
