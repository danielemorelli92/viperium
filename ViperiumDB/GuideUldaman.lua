local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of Uldaman. Format in GuideSunkenTemple.lua.
-- The maps keep the north at the top, as the map of the game does: the portal is
-- on the right of the first one. WalkUldaman.lua uses the same four maps.

local hall = {
    ground = "stone",
    height = 370,
    shapes = {
        { "wall", 0.64, 0.373, 330, 32, "path" },
        { "wall", 0.67, 0.155, 260, 28, "path" },
        { "wall", 0.67, 0.59, 260, 28, "path" },
        { "wall", 0.58, 0.373, 28, 190, "path" },
        { "wall", 0.78, 0.373, 28, 190, "path" },
        { "wall", 0.66, 0.72, 28, 110, "path" },
        { "area", 0.67, 0.373, 100, 100, "stone" },
        { "area", 0.67, 0.86, 180, 96, "stone" },
        { "wall", 0.29, 0.39, 150, 160, "stone", 0.6 },
        { "area", 0.075, 0.4, 76, 96, "gold" },
        { "wall", 0.25, 0.18, 28, 90, "path" },
        { "wall", 0.17, 0.1, 110, 28, "path" },
    },
    tokens = {
        { "door", 0.91, 0.36, text = "Entrata" },
        { 6906, 0.61, 0.85, text = "Baelog" },
        { "watch", 0.77, 0.85, text = "Urna" },
        { "watch", 0.5, 0.13, text = "{Paladino|Paladin}", task = "paladin" },
        { 6910, 0.49, 0.36, text = "Revelosh" },
        { "watch", 0.29, 0.38, text = "Modello", color = "gold" },
        { 7228, 0.075, 0.39, text = "Ironaya" },
        { "arrow", 0.09, 0.09, text = "Caverne" },
    },
}

local caves = {
    ground = "cave",
    height = 400,
    shapes = {
        { "wall", 0.46, 0.8, 150, 28, "path" },
        { "wall", 0.36, 0.64, 28, 150, "path" },
        { "wall", 0.27, 0.49, 120, 28, "path" },
        { "wall", 0.39, 0.38, 28, 100, "path" },
        { "wall", 0.55, 0.3, 190, 28, "path" },
        { "wall", 0.59, 0.47, 240, 26, "path" },
        { "wall", 0.81, 0.55, 26, 90, "path" },
        { "wall", 0.12, 0.82, 28, 90, "path" },
        { "wall", 0.65, 0.09, 180, 28, "path" },
        { "area", 0.13, 0.62, 136, 130, "stone" },
        { "wall", 0.78, 0.25, 180, 110, "stone", 0.6 },
        { "area", 0.81, 0.68, 96, 96, "gold" },
    },
    tokens = {
        { "door", 0.64, 0.79, text = "Map Chamber" },
        { "door", 0.12, 0.87, text = "Retro" },
        { 7023, 0.13, 0.6, text = "Sentinel" },
        { 7206, 0.79, 0.22, text = "Stone Keeper" },
        { "watch", 0.81, 0.67, text = "Annora", task = "annora" },
        { "arrow", 0.47, 0.08, text = "Dig Three" },
    },
}

local vault = {
    ground = "stone",
    height = 390,
    shapes = {
        { "wall", 0.51, 0.86, 200, 28, "path" },
        { "wall", 0.34, 0.75, 28, 110, "path" },
        { "wall", 0.45, 0.64, 130, 28, "path" },
        { "wall", 0.55, 0.69, 28, 60, "path" },
        { "wall", 0.65, 0.73, 150, 28, "path" },
        { "wall", 0.75, 0.52, 28, 90, "path" },
        { "wall", 0.7, 0.06, 130, 26, "path" },
        { "wall", 0.83, 0.25, 26, 150, "path" },
        { "area", 0.22, 0.79, 120, 120, "fire" },
        { "area", 0.33, 0.58, 124, 104, "stone" },
        { "area", 0.25, 0.42, 82, 82, "stone" },
        { "area", 0.1, 0.54, 100, 100, "stone" },
        { "area", 0.77, 0.67, 112, 110, "stone" },
        { "area", 0.65, 0.34, 126, 120, "gold" },
        { "wall", 0.6, 0.15, 70, 80, "stone", 0.6 },
    },
    tokens = {
        { "arrow", 0.66, 0.85, text = "Temple Hall" },
        { 7291, 0.22, 0.76, text = "Galgann" },
        { 4854, 0.1, 0.52, text = "Grimlok" },
        { "door", 0.77, 0.66, text = "Crafters" },
        { "watch", 0.65, 0.32, text = "Altare", task = "keepers" },
        { "stairs", 0.83, 0.42, text = "Archaedas" },
    },
}

local seat = {
    ground = "temple",
    height = 380,
    shapes = {
        { "wall", 0.72, 0.42, 90, 120, "stone", 0.6 },
        { "wall", 0.8, 0.66, 170, 120, "stone", 0.6 },
        { "wall", 0.56, 0.83, 150, 90, "path" },
        { "wall", 0.2, 0.17, 130, 100, "gold", 0.6 },
        { "corridor", 0.37, 0.53, 260, 240, "stone" },
    },
    tokens = {
        { "stairs", 0.72, 0.36, text = "Crafters" },
        { "door", 0.52, 0.8, text = "Porta" },
        { 2748, 0.37, 0.5, text = "Archaedas" },
        { "watch", 0.2, 0.14, text = "Dischi", color = "gold" },
    },
}

addon.UldamanMaps = { hall = hall, caves = caves, vault = vault, seat = seat }

add("uldaman", {
    about = "Una città dei titani, 41-51, con due ingressi. Da quello principale trovi i tre nani, Revelosh e Ironaya; da quello sul retro arrivi subito a Obsidian Sentinel. Da lì la strada è la stessa fino ad Archaedas.",
    order = { 6906, 6910, 7228, 7023, 7206, 7291, 4854, 2748 },
    parts = {
        {
            "1 · Hall of the Keepers e Map Chamber",
            "Attraversa la sala d'ingresso: in fondo a sinistra si scende dai tre nani. Nel baule di Baelog c'è il Gni'kiv Medallion.",
            "Risali e vai sempre dritto: Revelosh lascia The Shaft of Tsol.",
            "Unisci i due pezzi con un clic: diventano lo Staff of Prehistoria. Usalo sul modello della città, nella Map Chamber: si apre la stanza di Ironaya.",
            "Per proseguire esci dal lato nord della Map Chamber. Ironaya è facoltativa.",
            draw = hall,
        },
        {
            "2 · Le caverne e il Temple Hall",
            "In fondo alla galleria, a sinistra, c'è l'Echomok Cavern con Obsidian Sentinel. Alle sue spalle c'è l'ingresso sul retro.",
            "Torna nella galleria e vai a nord, poi a est: è il Temple Hall. Ancient Stone Keeper è in fondo.",
            "Annora, la maestra di {incantamento|Enchanting}, è a est della galleria e poi a sud. Compare quando gli scorpioni della sua stanza sono tutti morti.",
            draw = caves,
        },
        {
            "3 · Dig Three, Stone Vault e Hall of the Crafters",
            "Dal Temple Hall esci a nord e poi a ovest: Galgann è nel Dig Three.",
            "Nella sua sala c'è la Shadowforge Cache. Aprendola escono quattro élite: prima finite lo scontro.",
            "A nord c'è lo Stone Vault. Grimlok è in fondo, a ovest.",
            "Torna a est, fino alla Hall of the Crafters. Nella seconda sala toccate l'altare e uccidete i quattro Stone Keeper: si apre la strada per Archaedas.",
            draw = vault,
        },
        {
            "4 · Khaz'goroth's Seat",
            "Scendi e libera la sala di Archaedas prima di svegliarlo.",
            "Per l'altare servono almeno tre di voi.",
            "Alla sua morte si apre la stanza in fondo, con The Discs of Norgannon e un altro baule.",
            draw = seat,
        },
    },
    tips = {
        "I golem di pietra ignorano veleni e sanguinamenti: servono colpi diretti.",
        "Nei tunnel usa gli angoli: i maghi ti vengono incontro.",
    },
    mobs = {
        {
            "Shadowforge Darkcaster",
            "watch",
            "Per 10 secondi ogni magia, tua o sua, colpisce forte: smetti di lanciare.",
            "Spell_Shadow_ShadowBolt",
        },
        {
            "Stone Steward",
            "tank",
            "Molta {armatura|Armor} e molta vita: pazienza.",
            "INV_Misc_StoneTablet_04",
        },
        { "Maghi Shadowforge", "move", "Fuoco a terra: esci subito.", 11829 },
    },
    bosses = {
        [6910] = {
            "Blocca uno dei due aiutanti e abbattilo in fretta.",
            "control",
            { 16033, "Chain Lightning", "interrupt", "Interrompilo: rimbalza su tutti." },
            { 9532, "Lightning Bolt", "interrupt", "Interrompi se resta un colpo libero." },
        },
        [6906] = {
            "Tre nani insieme: blocca Baelog, uccidi Eric, poi Olaf e infine Baelog.",
            "control",
            { 20252, "Intercept", "kill", "Eric stordisce con la carica: per questo muore per primo." },
            { 8242, "Shield Slam", "tank", "Olaf colpisce con lo scudo." },
        },
        [7228] = {
            "Girala verso il muro. A distanza state larghi.",
            "cleave",
            { 8374, "Arcing Smash", "face", "Colpo frontale: solo il tank davanti." },
            { 45, "War Stomp", "range", "Stordisce chi è vicino." },
            { 18670, "Knock Away", "tank", "Lancia via il tank." },
        },
        [7023] = {
            "Al 66% e al 33% nascono due schegge: uccidile, poi torna sul boss.",
            "adds",
            { 10061, "Summon Obsidian Shard", "kill", "Schegge prima, boss dopo." },
        },
        [7206] = {
            "Le tempeste di sabbia zittiscono e rallentano.",
            "move",
            { 10094, "Sand Storms", "move", "Allontanati dai vortici, soprattutto se lanci magie." },
        },
        [7291] = {
            "Blocca un Geologist, uccidi l'altro, poi il primo e infine Galgann.",
            "control",
            { 9482, "Amplify Flames", "dispel", "Aumenta i danni di fuoco: toglilo." },
            { 11970, "Fire Nova", "range", "Esplode su chi è vicino." },
            { 3356, "Flame Lash", "face", "Tienilo girato di spalle al gruppo." },
        },
        [4854] = {
            "Uccidi prima Grimlok, poi il Geomancer e gli altri.",
            "interrupt",
            { 7289, "Shrink", "dispel", "Rimpicciolisce e indebolisce." },
            { 8292, "Chain Bolt", "interrupt", "Fulmine a catena da interrompere." },
            { 6742, "Bloodlust", "tank", "Accelera i suoi aiutanti." },
        },
        [2748] = {
            "Scontro lungo: le statue si svegliano di continuo. Uccidile appena arrivano.",
            "adds",
            { 10252, "Awaken Earthen Guardians", "kill", "Un giocatore pronto a prendere i nuovi arrivati." },
            {
                10258,
                "Awaken Vault Warder",
                "tank",
                "Verso il 20% arrivano quattro élite: muoiono con lui.",
            },
            { 6524, "Ground Tremor", "heal", "Stordisce chi è vicino: tank a vita alta." },
            steps = {
                "Liberate la sala, poi toccate l'altare davanti a lui: servono tre di voi.",
                "Il tank tiene Archaedas al centro. Un altro raccoglie le statue appena si muovono.",
                "Uccidete ogni statua sveglia, poi tornate sul boss.",
                "Dal 20% tutti su Archaedas: i Vault Warder muoiono con lui.",
            },
        },
    },
})
