local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of The Shaper's Terrace. Format in GuideSunkenTemple.lua.
-- One open crater, so one map, north at the top as on the minimap; every part
-- of the guide leaves faint the encounters of the others. WalkShapersTerrace.lua
-- uses the same map.
local crater = {
    ground = "temple",
    height = 400,
    shapes = {
        { "wall", 0.16, 0.415, 160, 14, "path" },
        { "area", 0.12, 0.2, 130, 96, "water" },
        { "area", 0.12, 0.66, 96, 90, "fire" },
        { "area", 0.262, 0.67, 76, 74, "water" },
        { "area", 0.53, 0.2, 104, 78, "acid" },
        { "area", 0.505, 0.485, 140, 104, "dark" },
        { "area", 0.735, 0.6, 176, 190, "water" },
        { "wall", 0.735, 0.44, 30, 46, "path" },
        { "area", 0.735, 0.59, 116, 116, "stone" },
        { "wall", 0.37, 0.91, 110, 10, "path" },
    },
    tokens = {
        { "door", 0.262, 0.65, text = "Entrata" },
        { 261974, 0.12, 0.65, text = "Cinder" },
        { 253201, 0.2, 0.4, text = "Titanosaur" },
        { 262297, 0.12, 0.18, text = "Snowtalon" },
        { 272561, 0.53, 0.18, text = "Vitrix" },
        { 261811, 0.66, 0.29, text = "Tor'Rel" },
        { 262127, 0.9, 0.5, text = "Matriarch" },
        { 261993, 0.92, 0.83, text = "King Op" },
        { 261812, 0.59, 0.8, text = "Thunderhoof" },
        { 261813, 0.38, 0.73, text = "Venomridge" },
        { 262081, 0.48, 0.66, text = "Bolt" },
        { "watch", 0.505, 0.46, text = "Cristallo", task = "fragment" },
        { 261809, 0.735, 0.57, text = "Nanaya" },
    },
}

-- WalkShapersTerrace.lua takes it from here.
addon.ShapersTerraceMap = crater

local function part(...)
    local focus = {}
    for _, id in ipairs({ ... }) do
        focus[id] = true
    end
    return setmetatable({ focus = focus }, { __index = crater })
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
            draw = part(261974),
        },
        {
            "2 · La strada di pietra e Snowtalon",
            "Torna giù e vai a nord. Il Titanosaur fa la ronda sulla strada larga: è facoltativo.",
            "Oltre la strada ci sono due cascate. Il pannello blu è nella grotta dietro quella di sinistra.",
            draw = part(253201, 262297),
        },
        {
            "3 · Il sentiero alto e Vitrix",
            "Vai a est e sali sul sentiero. Il cancello nella roccia porta alla grotta del pannello verde: chiama Vitrix.",
            "Tor'Rel e Izha'Rel girano insieme sullo stesso sentiero, più a est. Sono facoltativi.",
            draw = part(272561, 261811),
        },
        {
            "4 · Il giro del lago",
            "Questa parte è facoltativa: serve solo per Direhorn Matriarch e Thunderhoof.",
            "Il sentiero scende a est, dalla Matriarch, poi gira a sud del lago verso Thunderhoof.",
            "A sud il passaggio è stretto: chi cade dal bordo finisce fuori dal dungeon.",
            "King Op è un raro: se c'è, è nell'angolo a sud-est.",
            draw = part(262127, 261812, 261993),
        },
        {
            "5 · Il catrame, Venomridge e Bolt",
            "Venomridge è a sud del catrame, davanti al cancello doppio.",
            "Il pannello giallo è subito dietro di lui: chiama Bolt.",
            "Nel catrame ci sono l'Achromatic Crystal e i Seeping Slime delle missioni.",
            draw = part(261813, 262081),
        },
        {
            "6 · Nanaya",
            "Dal catrame vai a nord-est e passa il ponte a nord del lago, fino al Pillar of Assimilation.",
            "Il Titan Panel al centro funziona solo dopo tutti e quattro i pannelli colorati.",
            draw = part(261809),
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
                "Evocatelo, poi portatelo fuori dalla grotta e lontano dai cristalli blu.",
                "Il tank lo tiene lontano da chi cura e da chi colpisce a distanza.",
            },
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
            { 1310513, "Chain Lightning", "spread", "Rimbalza fra chi è vicino." },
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
            { 1287756, "Fiery Talons", "dispel", "Dissolvi il fuoco dal tank." },
            { 15089, "Frost Shock", "watch", "Rallenta il bersaglio." },
            { 1287747, "Berserk", "tank", "Dal 30% attacca più in fretta." },
        },
        [262127] = {
            "Restate ai suoi fianchi, entro 10 metri: né davanti né dietro.",
            "sides",
            { 1287872, "Tail Lash", "move", "Coda: non stare dietro." },
            { 1287876, "Trihorn Charge", "stack", "Carica chi è lontano." },
            { 1287886, "Puncture", "heal", "Ferita sul tank." },
        },
        [261809] = {
            "Boss finale. Ogni cristallo attiva un pericolo diverso: guarda a terra.",
            "sides",
            { 1290464, "Sonic Screech", "face", "Davanti solo il tank." },
            { 1290463, "Powerful Slam", "tank", "Colpo pesante sul tank." },
            { 1291301, "Poison Cloud", "move", "Cristallo verde: esci dalla nube." },
            { 1291167, "Blizzard", "move", "Cristallo blu: esci dalla bufera." },
            steps = {
                "Uccidete i due Stone Guardian all'ingresso, poi usate il Titan Panel al centro.",
                "Guardate quale cristallo la carica: il colore dice quale pericolo arriva.",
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
