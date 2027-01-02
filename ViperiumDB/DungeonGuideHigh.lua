local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Strategy guide, dungeons from level 50. Format in DungeonGuideLow.lua.
-- The maps are floor plans (DungeonPlans in GuideContents.lua) in pixels of the
-- client's maps 250-255, which share the same coordinates: floors that lie side by
-- side are on one map. WalkLowerBlackrockSpire.lua uses the same ones.
local drawing, points = addon.DungeonPlans.drawing, addon.DungeonPlans.points

local city, mokdoom, tazz = "Hordemar City", "Mok'Doom", "Tazz'Alaor"
local tunnels, storehouse = "Skitterweb Tunnels", "The Storehouse"
local lair, chamber = "Halycon's Lair", "Chamber of Battle"

-- From the portal to the ogres (floors 253 and 252).
-- The portal is west of the hall: areatrigger_teleport of the instance, and the minimap.
local ogres = drawing({ 244, 206, 442, 236 }, "stone", {
    { room = city, 12, points("262,256 284,256") },
    { room = city, 50, points("280,256 458,256") },
    { room = city, 14, points("369,276 369,284") },
    { room = city, 14, points("366,280 380,282 386,290 386,342") },
    { room = city, 14, points("366,322 410,322") },
    { room = city, 14, points("386,310 402,304 424,304") },
    { room = city, 33, points("420,303 470,303") },
    { room = city, 24, points("462,298 488,286 508,264 520,240") },
    { room = city, 44, points("519,210 519,256") },
    { room = city, 22, points("476,210 476,276") },
    { room = city, 42, points("508,280 562,280") },
    { room = city, 28, points("552,246 552,270") },
    { room = city, 16, points("558,284 656,284") },
    { room = city, 26, points("661,244 661,302") },
    { room = city, 14, points("636,280 656,260") },
    { room = city, 13, points("662,298 662,340") },
    { room = city, 93, points("573,382 676,382") },
    { room = city, 13, points("527,341 580,341") },
    { room = city, 13, points("472,386 578,386") },
    { room = mokdoom, 27, points("414,382 476,382") },
    { room = mokdoom, 46, points("347,383 440,383") },
    { room = mokdoom, 38, points("396,400 396,435") },
    { tint = "dark", over = true, 30, points("625,342 625,386") },
}, {
    { "door", 268, 256, text = "Entrata" },
    { "door", 369, 282, text = "A destra", turn = true },
    { "stairs", 617, 284, text = "Scale" },
    { 9196, 386, 392, text = "Omokk" },
    { "watch", 520, 386, text = "Ponte" },
    { "stairs", 540, 341, text = "Ai troll" },
})

-- The trolls: the upper floor (251), then the big hall below (250).
local trollsUp = drawing({ 490, 328, 185, 166 }, "temple", {
    { room = tazz, 13, points("527,341 588,341") },
    { room = tazz, 8, points("535,346 535,364") },
    { room = tazz, 50, points("515,386 569,386") },
    { room = tazz, 9, points("555,408 555,444") },
    { room = tazz, 21, points("556,442 556,487") },
    { room = tazz, 12, points("567,389 628,389") },
    { room = tazz, 12, points("596,378 596,430") },
    { room = tazz, 13, points("565,429 621,429") },
    { room = tazz, 13, points("631,350 631,380") },
    { room = tazz, 20, points("635,374 635,402") },
}, {
    { "stairs", 578, 341, text = "Dagli ogre" },
    { 9236, 556, 466, text = "Vosh'gajin" },
    { "stairs", 580, 428, text = "Scendi" },
})
local trollsDown = drawing({ 460, 296, 222, 232 }, "temple", {
    { room = tazz, 94, points("546,389 674,389") },
    { room = tazz, 25, points("523,352 523,420") },
    { room = tazz, 8, points("532,411 550,411") },
    { room = city, 17, points("664,345 664,305") },
    { room = city, 25, points("506,317 676,317") },
    { room = city, 20, points("515,304 515,349") },
    { room = city, 15, points("522,342 476,342") },
    { room = city, 27, points("480,336 480,434") },
    { room = city, 50, points("487,453 540,453") },
    { room = tunnels, 21, points("536,469 645,469") },
    { room = tunnels, 21, points("581,476 581,525") },
}, {
    { "stairs", 578, 424, text = "Da Vosh'gajin" },
    { 9237, 523, 366, text = "Voone" },
    { "stairs", 632, 469, text = "Ai ragni" },
})

-- Up through the spiders, Urok's landing, then down to the worgs (floors 251-254).
local worgs = drawing({ 328, 344, 344, 252 }, "cave", {
    { room = tunnels, 19, points("654,455 654,505") },
    { room = tunnels, 22, points("658,494 600,494") },
    { room = tunnels, 34, points("594,499 634,499") },
    { room = tunnels, 24, points("581,485 581,526") },
    { room = tunnels, 24, points("568,497 597,497") },
    { room = tunnels, 20, points("572,502 512,502") },
    { room = city, 16, points("518,498 497,494 480,482 468,462 462,440 454,424") },
    { room = city, 22, points("454,440 454,352") },
    { room = city, 16, points("418,360 465,360") },
    { room = city, 17, points("426,352 426,497") },
    { room = city, 9, points("426,494 426,532") },
    { room = city, 16, points("385,537 541,537") },
    { room = city, 9, points("399,490 399,532") },
    { room = city, 56, points("336,463 413,463") },
    { room = city, 34, points("367,489 367,508") },
    { room = city, 18, points("366,438 366,408") },
    { room = city, 20, points("347,402 407,402") },
    { tint = "dark", over = true, 9, points("364,466 414,469") },
    { room = lair, 24, points("369,537 400,537") },
    { room = lair, 14, points("379,545 379,552") },
    { room = lair, 29, points("361,562 402,562") },
    { room = storehouse, 19, points("530,541 530,552") },
    { room = storehouse, 36, points("517,566 566,566") },
}, {
    { "stairs", 654, 464, text = "Dai troll" },
    { 10596, 613, 499, text = "Smolderweb" },
    { 10584, 454, 364, text = "Urok" },
    { 9736, 540, 565, text = "Zigris" },
    { 10220, 377, 562, text = "Halycon" },
    { 10268, 436, 537, text = "Gizrul" },
    { "stairs", 398, 402, text = "Alla fine" },
})

-- The last hall (floor 255).
local arena = drawing({ 398, 350, 226, 104 }, "stone", {
    { room = city, 9, points("405,403 443,403") },
    { room = city, 20, points("441,403 501,403") },
    { room = chamber, 9, points("498,403 510,403") },
    { room = chamber, 20, points("507,403 546,403") },
    { room = chamber, 76, points("543,403 615,403") },
}, {
    { "stairs", 412, 403, text = "Dai worg" },
    { 9568, 577, 405, text = "Wyrmthalak" },
})

-- WalkLowerBlackrockSpire.lua takes them from here.
addon.LowerBlackrockSpireMaps = {
    ogres = ogres,
    trollsUp = trollsUp,
    trollsDown = trollsDown,
    worgs = worgs,
    arena = arena,
}

add("lowerBlackrockSpire", {
    about = "Un labirinto in verticale, tutto rampe e ponti. Il rischio vero non sono i boss ma i gruppi tirati per sbaglio: avanzate piano e combattete lontano dai bordi.",
    order = {
        10263,
        9219,
        9218,
        9217,
        9196,
        9236,
        9237,
        16080,
        9596,
        10596,
        10376,
        10584,
        9736,
        10220,
        10268,
        9718,
        9568,
    },
    parts = {
        {
            "1 · Gli ogre",
            "Entrati, a metà della prima sala prendete il passaggio a destra: quello a sinistra porta a Upper Blackrock Spire.",
            "Seguite il passaggio fino alle scale e scendete nella sala degli ogre. Il ponte verso ovest porta a Highlord Omokk.",
            "Tenete la sua testa se volete evocare Urok.",
            draw = ogres,
        },
        {
            "2 · I troll, piano di sopra",
            "Ripassate il ponte e subito a sinistra scendete dai troll.",
            "Attraversate la sala: Vosh'gajin è oltre la scala a sud.",
            draw = trollsUp,
        },
        {
            "3 · I troll, piano di sotto",
            "Tornate nella sala, poi giù per la grande rampa a est.",
            "War Master Voone è in fondo alle stanze sul lato ovest.",
            "Per i ragni uscite dall'angolo a nord-est e seguite il passaggio che gira attorno alla sala.",
            draw = trollsDown,
        },
        {
            "4 · Ragni, magazzino e worg",
            "Si sale fra le ragnatele: in cima c'è Mother Smolderweb.",
            "Nella sala degli ogre dopo di lei il Tribute Pile serve a evocare Urok Doomhowl, facoltativo.",
            "Zigris è nel magazzino. Poi i worg: ucciso Halycon arriva subito Gizrul, quindi bevete prima.",
            draw = worgs,
        },
        {
            "5 · L'ultima sala",
            "Dai worg risalite le rampe, poi sempre dritto verso est.",
            "In fondo vi aspetta Overlord Wyrmthalak.",
            draw = arena,
        },
    },
    tips = {
        "Sui ponti stai lontano dai bordi: gli ogre lanciano via.",
        "Nascondetevi dietro un angolo per far avvicinare i maghi.",
    },
    mobs = {
        { "Firebrand Invoker", "interrupt", "Fuoco ad area sul gruppo: interrompi e blocca.", 11829 },
        { "Spirestone Ogre", "tank", "Spinge lontano: combatti contro un muro.", 26027 },
        {
            "Spire Spider",
            "kill",
            "Alla morte libera piccoli ragni: colpiscili insieme.",
            "Ability_Hunter_Pet_Spider",
        },
    },
    bosses = {
        [9196] = {
            "Blocca i due ogre che lo accompagnano. Spalle al muro.",
            "wall",
            { 18945, "Knock Away", "tank", "Lancia via il tank." },
            { 5532, "Cleave", "face", "Davanti solo il tank." },
            { 8269, "Enrage", "heal", "Colpisce più forte nel finale." },
        },
        [9236] = {
            "Uccidi prima i due aiutanti che curano.",
            "adds",
            { 22566, "Hex", "dispel", "Trasforma un compagno: dissolvi." },
            { 8282, "Curse of Blood", "dispel", "Aumenta i danni subiti: toglila." },
        },
        [9237] = {
            "Semplice: tienilo girato di spalle al gruppo.",
            "cleave",
            { 5532, "Cleave", "face", "Davanti solo il tank." },
        },
        [10596] = {
            "Girala verso il muro. Il veleno stordisce anche chi è vicino.",
            "cleave",
            { 16104, "Crystallize", "face", "Blocca chi le sta davanti." },
            { 16468, "Mother's Milk", "dispel", "Togli il veleno e allontanati dagli altri." },
        },
        [10584] = {
            "Ondate di ogre, poi Urok. Un giocatore resta alla picca.",
            "adds",
            { 0, "Picca", "watch", "Cliccala ogni 30 secondi: uccide un ogre.", "INV_Spear_06" },
            { 16508, "Intimidating Roar", "watch", "Fa scappare chi è vicino." },
            { 13443, "Rend", "heal", "Sanguinamento sul tank." },
            steps = {
                "Liberate la sala, poi mettete la testa di Omokk sulla picca.",
                "Un giocatore resta al Tribute Pile e clicca la picca appena è pronta, circa ogni 30 secondi.",
                "Bloccate un ogre per ondata e uccidete gli altri uno alla volta.",
                "Tenete mana e difese per Urok, che arriva alla fine.",
            },
            mistakes = { "Dimenticare la picca: uccide un ogre gratis a ogni uso." },
        },
        [9736] = {
            "Libera tutta la stanza prima: scappare lì è pericoloso.",
            "simple",
        },
        [10220] = {
            "Prima i cuccioli. Curatevi bene: Gizrul arriva appena muore.",
            "adds",
            { 13443, "Rend", "heal", "Sanguinamento sul tank." },
            { 3391, "Thrash", "tank", "Colpi multipli." },
        },
        [10268] = {
            "Arriva automaticamente dopo Halycon: tenete del mana per lui.",
            "simple",
            { 20539, "Fatal Bite", "heal", "Morso pesante che lo cura." },
            { 16128, "Infected Bite", "dispel", "Togli la malattia." },
            { 8269, "Enrage", "tank", "Colpisce più forte nel finale." },
        },
        [9568] = {
            "Spalle al muro. Al 50% arrivano aiutanti: ignorali e finisci il boss.",
            "wall",
            { 25322, "Sweeping Slam", "tank", "Lancia via chi è vicino." },
            { 19983, "Cleave", "face", "Davanti solo il tank." },
            { 0, "Aiutanti", "control", "Bloccali mentre finite il boss.", "INV_Misc_GroupNeedMore" },
            steps = {
                "Libera la rampa e la sala prima di iniziare.",
                "Il tank lo mette con le spalle al muro, gli altri dietro al boss.",
                "Al 50% arrivano due aiutanti: bloccateli e continuate sul boss.",
            },
            mistakes = { "Dividersi sugli aiutanti: finito il boss, restano due nemici facili." },
            draw = {
                ground = "stone",
                height = 210,
                shapes = {
                    { "wall", 0.05, 0.42, 14, 160, "gold" },
                    { "cone", 0.2, 0.42, 130, 120, "danger", true },
                },
                tokens = {
                    { "tank", 0.13, 0.4 },
                    { "melee", 0.46, 0.4 },
                    { "healer", 0.62, 0.18 },
                    { "ranged", 0.62, 0.62 },
                    { "control", 0.86, 0.18, text = "Aiutante 1", color = "danger" },
                    { "control", 0.86, 0.62, text = "Aiutante 2", color = "danger" },
                },
                boss = 0.32,
                bossY = 0.4,
            },
        },
        [9219] = { "Raro, fra gli ogre. Corpo a corpo semplice: libera la zona e tiralo da solo.", "simple" },
        [9218] = { "Raro, fra gli ogre. Tiralo da solo, prima di Omokk se è sulla strada.", "simple" },
        [9596] = { "Raro, vicino al corridoio dei Firebrand. Libera prima i maghi.", "simple" },
        [10376] = { "Raro, vicino a Mother Smolderweb. Tieni pronto chi toglie i veleni.", "simple" },
        [9217] = {
            "Raro, nel gruppo di ogre prima di Omokk. Uccidilo per primo.",
            "interrupt",
            { 15230, "Arcane Bolt", "interrupt", "Interrompi i lanci." },
            { 13323, "Polymorph", "dispel", "Trasforma un compagno: dissolvi." },
            { 16170, "Bloodlust", "dispel", "Rende più veloce un ogre: toglilo se puoi." },
            { 8365, "Enlarge", "dispel", "Rende più forte un ogre: toglilo se puoi." },
        },
        [9718] = {
            "Raro, dopo la stanza di Halycon, con due élite. Controlla gli aiutanti e uccidilo per primo.",
            "control",
            {
                0,
                "Due élite",
                "control",
                "Tienili fermi finché il boss è vivo.",
                "Ability_Warrior_DefensiveStance",
            },
            { 11972, "Shield Bash", "watch", "Interrompe le magie di chi ha vicino per alcuni secondi." },
            { 8269, "Enrage", "heal", "Con poca vita colpisce più forte." },
        },
        [10263] = {
            "Raro, esce dai portali degli Scarshield Warlock. Solo il tank gli sta vicino.",
            "range",
            { 16046, "Blast Wave", "range", "Fuoco intorno a lui: chi può resti lontano." },
            { 15588, "Thunderclap", "range", "Colpisce e rallenta chi è vicino." },
            { 15580, "Strike", "heal", "Un colpo più forte sul tank." },
        },
        [16080] = {
            "Si evoca con il Brazier nella stanza di Voone. Cambia forma e si cura.",
            "interrupt",
            damage = "Non contare sugli stordimenti: ne è immune.",
            { 27527, "Healing Touch", "interrupt", "Interrompi ogni cura." },
            { 27530, "Hurricane", "move", "Esci dalla tempesta." },
            { 27564, "Reflection", "watch", "In forma di spirito rimanda le magie: smetti di lanciarle." },
            { 27543, "{Forma d'orso|Bear Form}", "heal", "Colpisce molto più forte: cura il tank." },
            {
                27545,
                "{Forma Felina|Cat Form}",
                "heal",
                "Attacca più in fretta: tieni alta la vita del tank.",
            },
        },
    },
})
