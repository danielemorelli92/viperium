local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of Krol'dok Stronghold. Format in GuideSunkenTemple.lua.
-- The maps keep the north at the top, as the map of the game does. The roads
-- wind: the drawing gives their turns, not their shape. WalkKroldokStronghold.lua
-- uses the same three maps.

local quarry = {
    ground = "cave",
    height = 340,
    shapes = {
        { "wall", 0.09, 0.77, 28, 110, "path" },
        { "wall", 0.24, 0.66, 190, 28, "path" },
        { "wall", 0.29, 0.44, 28, 160, "path" },
        { "wall", 0.42, 0.21, 170, 28, "path" },
        { "wall", 0.58, 0.29, 28, 80, "path" },
        { "wall", 0.66, 0.4, 110, 28, "path" },
        { "wall", 0.75, 0.52, 28, 100, "path" },
        { "wall", 0.86, 0.63, 110, 28, "path" },
        { "puddle", 0.41, 0.7, 170, 130, "stone" },
        { "area", 0.8, 0.6, 120, 120, "stone" },
    },
    tokens = {
        { "door", 0.09, 0.83, text = "Entrata" },
        { 258966, 0.42, 0.67, text = "Grox" },
        { 258972, 0.79, 0.57, text = "Zarmok" },
        { "door", 0.93, 0.62, text = "Cancello" },
    },
}

local village = {
    ground = "cave",
    height = 400,
    shapes = {
        { "wall", 0.36, 0.89, 160, 28, "path" },
        { "wall", 0.5, 0.78, 28, 100, "path" },
        { "wall", 0.55, 0.67, 80, 28, "path" },
        { "wall", 0.6, 0.57, 28, 100, "path" },
        { "wall", 0.72, 0.46, 150, 28, "path" },
        { "wall", 0.88, 0.35, 28, 100, "path" },
        { "wall", 0.78, 0.21, 130, 26, "path" },
        { "wall", 0.66, 0.1, 110, 26, "path" },
        { "wall", 0.56, 0.17, 26, 80, "path" },
        { "wall", 0.33, 0.28, 270, 28, "path" },
        { "wall", 0.1, 0.38, 28, 110, "path" },
        { "area", 0.75, 0.42, 110, 100, "stone" },
        { "area", 0.09, 0.45, 100, 100, "acid" },
    },
    tokens = {
        { "door", 0.22, 0.87, text = "Cancello" },
        { 259281, 0.75, 0.4, text = "Ashka" },
        { "watch", 0.92, 0.25, text = "Tunk", task = "tunk" },
        { "door", 0.85, 0.07, text = "Krol'dok Gate", task = "gate" },
        { "kill", 0.28, 0.26, text = "Zalfan" },
        { 258964, 0.09, 0.43, text = "Nar'gurk" },
    },
}

local top = {
    ground = "cave",
    height = 430,
    shapes = {
        { "wall", 0.26, 0.9, 200, 28, "path" },
        { "wall", 0.56, 0.86, 130, 34, "gold", 0.45 },
        { "wall", 0.67, 0.79, 34, 80, "gold", 0.45 },
        { "wall", 0.74, 0.65, 28, 70, "path" },
        { "wall", 0.81, 0.58, 90, 28, "path" },
        { "wall", 0.88, 0.4, 28, 170, "path" },
        { "area", 0.7, 0.71, 90, 90, "stone" },
        { "area", 0.88, 0.16, 120, 110, "stone" },
        { "area", 0.7, 0.18, 76, 76, "stone" },
    },
    tokens = {
        { "arrow", 0.1, 0.88, text = "Nar'gurk" },
        { "kill", 0.42, 0.88, text = "Centurion", color = "danger" },
        { 264773, 0.7, 0.69, text = "Toof" },
        { 262716, 0.7, 0.16, text = "Kroog" },
        { 258968, 0.88, 0.14, text = "Mugg" },
    },
}

addon.KroldokStrongholdMaps = { quarry = quarry, village = village, top = top }

add("kroldokStronghold", {
    about = "Una fortezza all'aperto, 40-47, piena di ogre e di cultisti del Twilight's Hammer. La prima volta si fa tutta. Con la Krol'dok Compound Key si aprono due porte e si arriva prima da Overlord Mugg.",
    order = { 258966, 258972, 259281, 258964, 264773, 262716, 258968 },
    parts = {
        {
            "1 · La cava e il cancello",
            "Segui la strada e poi scendi a destra nella cava. Slavecrusher Grox gira fra i prigionieri: ripulite attorno mentre è lontano.",
            "Risali e segui la strada fino agli edifici. Twilight Commander Zarmok fa la ronda: tiratelo quando è solo.",
            "Morto lui si apre il cancello grande.",
            draw = quarry,
        },
        {
            "2 · Il villaggio",
            "Oltre il cancello la strada porta al recinto di War Handler Ashka, con i suoi due lupi.",
            "Poco dopo c'è la forgia di Tunk. Lascia il Krol'dok Moulding, che inizia la missione della Compound Key.",
            "Segui la strada sotto il ponte. Al bivio vai a sinistra, supera Zalfan Moonshadow e gira ancora a sinistra: Nar'gurk è nel cerchio rituale.",
            "Con la chiave, il Krol'dok Gate è sul sentiero a sinistra di Tunk e porta verso Mugg.",
            draw = village,
        },
        {
            "3 · Il ponte e Overlord Mugg",
            "Torna indietro e gira attorno agli edifici, fino al ponte di legno.",
            "I due Centurion all'inizio del ponte fanno partire lo scontro con Bossman Toof: i Brute arrivano a ondate mentre lo attraversate.",
            "Segui la strada fino in cima. Mugg è nella casa grande; Kroog, raro, a volte è in quella alla sua sinistra.",
            draw = top,
        },
    },
    tips = {
        "Dungeon grande e pieno di nemici: una cavalcatura fa risparmiare tempo.",
        "Scegliete un bersaglio alla volta invece di colpire ad area.",
    },
    mobs = {
        { "Krol'dok Shaman", "kill", "Accelera gli altri nemici: uccidilo per primo.", 6742 },
        { "Twilight Grunt", "move", "Colpisce tutti entro 8 metri: stordiscilo o allontanati.", 1307066 },
        {
            "Twilight Outrider",
            "dispel",
            "La rete blocca il tank per 10 secondi. Fallo avvicinare da dietro un angolo.",
            14030,
        },
        {
            "Twilight Peon",
            "slow",
            "Corre ad avvisare gli altri: rallentalo o stordiscilo.",
            "INV_Misc_Head_Orc_01",
        },
        { "Krol'dok Centurion", "tank", "Riduce le cure sul tank: uccidilo dopo gli sciamani.", 16856 },
    },
    bosses = {
        [258966] = {
            "Libera gli gnoll attorno, poi uccidi i prigionieri e infine Grox.",
            "adds",
            { 1280085, "Force Compliance", "kill", "Costringe i prigionieri a combattere: abbattili prima." },
            { 11428, "Knockdown", "heal", "Stende il tank." },
            { 21049, "Bloodlust", "tank", "Fa attaccare più in fretta." },
        },
        [258972] = {
            "Tiralo da solo. Quando gira, chi è vicino scappa.",
            "range",
            { 1280011, "Rending Whirl", "move", "Danno enorme entro 8 metri." },
            { 8599, "Enrage", "tank", "Alla fine colpisce più forte." },
        },
        [259281] = {
            "Uccidi o stordisci i suoi due lupi, poi Ashka.",
            "adds",
            { 1282076, "Command: Kill!", "heal", "I lupi puntano un giocatore a caso." },
            {
                0,
                "Paura",
                "watch",
                "Un lupo può farvi scappare: libera i bordi della gabbia.",
                "Spell_Shadow_PsychicScream",
            },
        },
        [258964] = {
            "Blocca Curseweaver e Warlock. Converte i giocatori: fermatevi al 50% della loro vita.",
            "control",
            { 1280259, "Convert", "kill", "Porta il compagno al 50% di vita per liberarlo." },
            { 1280356, "Shadow Bolt Volley", "heal", "Danno d'ombra a tutti." },
        },
        [264773] = {
            "Blocca i due Shaman e tieni bassi gli aiutanti.",
            "control",
            { 16856, "Mortal Strike", "tank", "Meno cure sul tank: pericoloso con tanti nemici." },
            { 15548, "Thunderclap", "range", "Colpisce e rallenta chi è vicino." },
        },
        [258968] = {
            "Elimina i due Centurion prima di abbassargli la vita. Cambia arma due volte.",
            "adds",
            { 1282397, "Crushing Slam", "tank", "Spinge chi è vicino: spalle al muro." },
            { 1282387, "Mugg's Fury", "tank", "Attacca più in fretta." },
            { 1282394, "Set of Mauls", "heal", "Con i magli fa il 50% di danni in più." },
        },
        [262716] = {
            "Raro, a volte in una casa a sinistra della zona di Mugg. Resta alle sue spalle.",
            "cleave",
            { 15284, "Cleave", "face", "Davanti solo il tank." },
        },
    },
})
