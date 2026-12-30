local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of Uldaman. Format in GuideSunkenTemple.lua.
-- The maps are floor plans in the pixels of the client's own maps, uiMapID 230 and
-- 231, so roads and distances are the real ones; north is at the top. The format is
-- in GuideContents.lua. WalkUldaman.lua uses the same four maps.
local drawing = addon.DungeonPlans.drawing
local keepers, model = "Hall of the Keepers", "Map Chamber"

-- The halls have no straight way through: two corridors go around each block.
local hall = drawing({ 344, 394, 350, 258 }, "stone", {
    { 28, 655, 465, 655, 506, room = keepers },
    { 13, 656, 470, 656, 425, 621, 425, 621, 462, room = keepers },
    { 24, 638, 406, 638, 430, room = keepers },
    { 13, 656, 500, 656, 543, 621, 543, 621, 506, room = keepers },
    { 24, 638, 538, 638, 562, room = keepers },
    { 52, 562, 484, 628, 484, room = keepers },
    { 13, 569, 462, 569, 425, 534, 425, 534, 470, room = keepers },
    { 13, 569, 506, 569, 543, 534, 543, 534, 498, room = keepers },
    { 32, 518, 484, 553, 484, room = keepers },
    { 28, 534, 463, 534, 505, room = keepers },
    { 11, 482, 484, 520, 484 },
    { 12, 568, 543, 570, 564, 590, 576, 597, 590, 592, 604, room = "Dig Two" },
    { 42, 562, 615, 612, 615, room = "Dig Two" },
    { 20, 600, 604, 627, 600, room = "Dig Two" },
    { 54, 402, 504, 484, 482, room = model },
    { 40, 438, 474, 484, 474, room = model },
    { 24, 446, 474, 430, 450, 405, 434, 364, 420, 360, 398 },
    { 14, 388, 491, 408, 491, tint = "hall" },
    { 28, 353, 490, 392, 490, tint = "hall" },
    { 26, 370, 469, 370, 511, tint = "hall" },
}, {
    { "door", 664, 484, text = "Entrata" },
    { 6906, 574, 612, text = "Baelog" },
    { "watch", 612, 618, text = "Urna" },
    { "watch", 530, 419, text = "{Paladino|Paladin}", task = "paladin" },
    { 6910, 534, 482, text = "Revelosh" },
    { "watch", 446, 492, text = "Modello", color = "gold" },
    { 7228, 370, 488, text = "Ironaya" },
    { "arrow", 392, 428, text = "Caverne" },
})

local caves = drawing({ 248, 232, 270, 282 }, "cave", {
    { 10, 287, 463, 287, 424 },
    { 46, 286, 396, 286, 426, room = "Echomok Cavern" },
    { 46, 286, 394, room = "Echomok Cavern" },
    { 26, 292, 398, 312, 400, room = "Echomok Cavern" },
    { 14, 298, 386, 318, 364, 332, 361, 346, 368, 360, 382 },
    { 16, 330, 364, 332, 334, 312, 310, 306, 294, 314, 276, 332, 266, 342, 250 },
    { 18, 360, 378, 360, 420, 385, 428, 410, 436, 432, 450, 448, 474 },
    { 60, 420, 494, 480, 480 },
    { 16, 360, 376, 366, 360, 362, 340 },
    { 26, 356, 344, 364, 326, 384, 324 },
    { 14, 380, 324, 400, 324 },
    { 36, 396, 326, 440, 326 },
    { 12, 438, 325, 456, 325 },
    { 52, 475, 266, 475, 334, room = "Temple Hall" },
    { 16, 486, 328, 498, 344, 482, 360, 466, 364 },
    { 14, 474, 363, 446, 362, 422, 372 },
    { 40, 404, 387, 438, 387 },
    { 14, 364, 385, 408, 385 },
    { 16, 412, 398, 400, 416, 384, 426 },
    { 14, 462, 352, 472, 384, 484, 398 },
    { 27, 487, 387, 487, 418, tint = "hall" },
    { 12, 452, 273, 418, 273, 414, 262, 412, 246, 402, 241, 384, 250, 368, 259, 330, 256 },
}, {
    { "door", 440, 484, text = "Map Chamber" },
    { "door", 287, 456, text = "Retro" },
    { 7023, 286, 396, text = "Sentinel" },
    { 7206, 476, 294, text = "Stone Keeper" },
    { "watch", 487, 404, text = "Annora", task = "annora" },
    { "arrow", 346, 252, text = "Dig Three" },
})

local vault = drawing({ 200, 22, 324, 286 }, "stone", {
    { 38, 268, 199, 268, 236, room = "Dig Three" },
    { 14, 280, 222, 300, 231, 336, 234, room = "Dig Three" },
    { 22, 322, 286, 332, 266, 340, 246, 334, 232 },
    { 24, 334, 250, 376, 262 },
    { 12, 368, 260, 384, 250, 402, 241, 412, 246, 414, 262, 418, 274, 446, 274 },
    { 18, 357, 258, 357, 196 },
    { 12, 316, 234, 322, 204, 322, 182 },
    { 32, 324, 182, 384, 180 },
    { 14, 322, 182, 302, 162, 288, 150, room = "The Stone Vault" },
    { 34, 268, 152, 296, 128, room = "The Stone Vault" },
    { 16, 272, 153, 240, 182, 222, 176, room = "The Stone Vault" },
    { 28, 221, 170, room = "The Stone Vault" },
    { 14, 214, 164, 230, 144, room = "The Stone Vault" },
    { 14, 380, 190, 396, 204, 410, 221, 430, 222, 460, 214 },
    { 42, 466, 180, 466, 224, room = "Hall of the Crafters" },
    { 13, 460, 196, 440, 155, 428, 132, room = "Hall of the Crafters" },
    { 72, 417, 110, room = "Hall of the Crafters" },
    { 12, 402, 84, 396, 62, room = "Hall of the Crafters" },
    { 24, 380, 64, 404, 56, room = "Hall of the Crafters" },
    { 12, 398, 58, 420, 46, 448, 34, 470, 80, 491, 132, 474, 146, room = "Hall of the Crafters" },
}, {
    { "arrow", 440, 274, text = "Temple Hall" },
    { 7291, 266, 212, text = "Galgann" },
    { 4854, 222, 170, text = "Grimlok" },
    { "door", 466, 204, text = "Crafters" },
    { "watch", 417, 108, text = "Altare", task = "keepers" },
    { "stairs", 484, 138, text = "Archaedas" },
})

local seat = drawing({ 452, 186, 272, 282 }, "temple", {
    { 24, 642, 272, 660, 310 },
    { 17, 657, 300, 694, 382 },
    { 26, 626, 411, 709, 378 },
    { 44, 574, 437, 630, 412 },
    { 22, 584, 424, 574, 392, room = "Khaz'goroth's Seat" },
    { 130, 555, 336, room = "Khaz'goroth's Seat" },
    { 22, 516, 254, 532, 286 },
    { 46, 478, 249, 541, 215, tint = "hall" },
}, {
    { "stairs", 650, 288, text = "Crafters" },
    { "door", 594, 412, text = "Porta" },
    { 2748, 555, 330, text = "Archaedas" },
    { "watch", 508, 230, text = "Dischi", color = "gold" },
})

addon.UldamanMaps = { hall = hall, caves = caves, vault = vault, seat = seat }

add("uldaman", {
    about = "Una città dei titani, 41-51, con due ingressi. Da quello principale trovi i tre nani, Revelosh e Ironaya; da quello sul retro arrivi subito a Obsidian Sentinel. Da lì la strada è la stessa fino ad Archaedas.",
    order = { 6906, 6910, 7228, 7023, 7206, 7291, 4854, 2748 },
    parts = {
        {
            "1 · Hall of the Keepers e Map Chamber",
            "Dall'entrata gira attorno al muro: la sala grande è a ovest. Nel suo angolo a sud-ovest si scende dai tre nani. Nel baule di Baelog c'è il Gni'kiv Medallion.",
            "Risali e prendi il corridoio a ovest: Revelosh lascia The Shaft of Tsol.",
            "Unisci i due pezzi con un clic: diventano lo Staff of Prehistoria. Usalo sul modello della città, nella Map Chamber: si apre la stanza di Ironaya.",
            "Per proseguire esci dal lato nord della Map Chamber. Ironaya è facoltativa.",
            draw = hall,
        },
        {
            "2 · Le caverne e il Temple Hall",
            "In fondo alla galleria, a sinistra, c'è l'Echomok Cavern con Obsidian Sentinel. Alle sue spalle c'è l'ingresso sul retro.",
            "Torna nella galleria e vai a nord, poi a est: è il Temple Hall. Ancient Stone Keeper è in fondo.",
            "Annora, la maestra di {incantamento|Enchanting}, è a est della galleria, sotto il Temple Hall. Compare quando gli scorpioni della sua stanza sono tutti morti.",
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
            "Nemici solo per l'{Orda|Horde}. Tre nani insieme: blocca Baelog, uccidi Eric, poi Olaf e infine Baelog.",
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
            tank = "Tienilo al centro: un altro raccoglie le statue appena si muovono.",
        },
    },
})
