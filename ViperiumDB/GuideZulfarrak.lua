local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of Zul'Farrak. Format in GuideSunkenTemple.lua.
-- The maps are floor plans in the pixels of the client's own map, uiMapID 219, so
-- roads and distances are the real ones; north is at the top. The format is in
-- GuideContents.lua. WalkZulfarrak.lua uses the same two maps.
local drawing = addon.DungeonPlans.drawing

local maps = {
    -- The whole ring, from the portal to the foot of the pyramid and back.
    loop = drawing({ 200, 66, 482, 566 }, "cave", {
        { 34, 565, 606, 568, 560, 578, 520 },
        { 14, 578, 520, 588, 462 },
        { 26, 588, 462, 590, 440, 578, 400, 560, 350, 540, 310, 530, 290 },
        { 44, 520, 262, 498, 300, 470, 326 },
        { 40, 470, 326, 458, 360, 446, 366 },
        { 30, 458, 372, 420, 350, 385, 332 },
        { 20, 385, 332, 362, 314, 344, 288, 330, 276 },
        { 84, 306, 268 },
        { 54, 268, 258 },
        { 20, 336, 252, 346, 226, 347, 196, 338, 176, 318, 152 },
        { 32, 530, 284, 590, 278, 630, 290 },
        { 20, 592, 276, 594, 256, 576, 220, 556, 192 },
        { 44, 532, 180, 562, 178 },
        { 26, 484, 170, 516, 180 },
        { 18, 562, 172, 600, 176, 630, 182 },
        { 58, 648, 178 },
        { 18, 524, 166, 490, 150, 462, 134 },
        { 54, 420, 138, 450, 116 },
        { 24, 420, 140, 380, 136, 340, 130 },
        { 78, 316, 118 },
        { 44, 290, 111, 244, 111 },
        { 44, 226, 104, 226, 122 },
        { 16, 330, 148, 350, 148, 402, 200 },
        { 58, 406, 202, 446, 238 },
        { 44, 306, 272, tint = "water", over = true },
        { 2, 252, 92, 252, 130, tint = "stone", over = true },
        { 2, 261, 92, 261, 130, tint = "stone", over = true },
        { 2, 270, 92, 270, 130, tint = "stone", over = true },
        { 2, 279, 92, 279, 130, tint = "stone", over = true },
    }, {
        { "door", 566, 594, text = "Entrata" },
        { 10082, 518, 284, text = "Zerillis" },
        { 7272, 544, 178, text = "Theka" },
        { 8127, 646, 176, text = "Antu'sul" },
        { 7271, 440, 118, text = "Zum'rah" },
        { "stairs", 232, 110, text = "Piramide" },
        { 7267, 428, 222, text = "Ukorz" },
        { 7795, 262, 250, text = "Velratha" },
        { 7273, 316, 274, text = "Gahz'rilla" },
        { 10080, 456, 364, text = "Sandarr" },
    }),
    -- The stairway: the cages on top, to the west, and the foot to the east.
    pyramid = drawing({ 198, 76, 184, 124 }, "temple", {
        { 17, 346, 198, 346, 192, 334, 172, 316, 150 },
        { 78, 316, 118 },
        { 20, 340, 128, 380, 136, 390, 138 },
        { 14, 328, 148, 350, 148, 384, 182 },
        { 46, 290, 111, 240, 111 },
        { 44, 224, 104, 224, 120 },
        { 1.4, 250, 90, 250, 132, tint = "stone", over = true },
        { 1.4, 257, 90, 257, 132, tint = "stone", over = true },
        { 1.4, 264, 90, 264, 132, tint = "stone", over = true },
        { 1.4, 271, 90, 271, 132, tint = "stone", over = true },
        { 1.4, 278, 90, 278, 132, tint = "stone", over = true },
        { 1.4, 285, 90, 285, 132, tint = "stone", over = true },
    }, {
        { "watch", 214, 94, text = "Gabbie", task = "cages" },
        { 7604, 224, 118, text = "Bly" },
        { 7796, 308, 98, text = "Nekrum" },
        { 7275, 312, 132, text = "Sezz'ziz" },
        { "door", 362, 128, text = "Cimitero" },
        { "door", 366, 163, text = "Ukorz", task = "weegli" },
        { "door", 340, 180, text = "Piscina" },
    }),
}

-- WalkZulfarrak.lua takes them from here.
addon.ZulfarrakMaps = maps

add("zulfarrak", {
    about = "Una città di troll a cielo aperto, fatta ad anello: dalla piazza si gira a destra per il cimitero e la piramide, a sinistra per la piscina. I due lati si incontrano sotto la piramide.",
    order = { 10082, 7272, 8127, 7271, 10081, 7796, 7275, 7604, 7795, 7273, 10080, 7797, 7267 },
    parts = {
        {
            "1 · Il giro della città",
            "Dall'entrata sempre dritto fino alla piazza, poi a destra: Theka è sulla terrazza degli scarabei.",
            "Antu'sul è nella grotta a est di Theka, facoltativo. Parte appena vi avvicinate.",
            "A ovest di Theka c'è il cimitero di Zum'rah. Le tombe basse possono svegliare un élite: apritele solo se vi serve il Farraki Papyrus.",
            "In fondo al cimitero si arriva ai piedi della piramide. Da lì si scende a sud verso la piscina.",
            "Alla piscina ci sono Velratha e il gong di Gahz'rilla. Uscendo a sud si torna alla piazza.",
            draw = maps.loop,
        },
        {
            "2 · La piramide",
            "In cima uccidete il Sandfury Executioner e prendete la sua chiave: apre le gabbie di Sergeant Bly.",
            "Aperte le gabbie salgono decine di troll. Restate in cima alla scalinata: chi scende ne sveglia troppi.",
            "Nell'ultima ondata Nekrum e Sezz'ziz aspettano ai piedi della scala. Recuperate prima di scendere.",
            "Poi parlate con Weegli, il goblin: fa saltare la porta di Chief Ukorz. Solo dopo parlate con Bly, che per la Divino-matic Rod vi attacca.",
            draw = maps.pyramid,
        },
    },
    tips = {
        "Per Gahz'rilla uno di voi deve avere il Mallet of Zul'Farrak.",
        "Sulla scalinata servono attacchi ad area e un guaritore con il mana pieno.",
        "Portate chi interrompe le cure: le usano quasi tutti i boss.",
    },
    mobs = {
        {
            "Sandfury Shadowhunter",
            "dispel",
            "Trasforma il tank e tutti i nemici cambiano bersaglio. Dissolvi subito o tieni lui bloccato.",
            11641,
        },
    },
    bosses = {
        [7272] = {
            "Semplice. Al 30% ignora danni fisici e d'ombra per 30 secondi.",
            "simple",
            { 8600, "Fevered Plague", "dispel", "Togli la malattia." },
            {
                11089,
                "Theka Transform",
                "watch",
                "Resisti: servono fuoco, gelo o arcano. Gli scarabei dopo.",
            },
        },
        [8127] = {
            "Uccidi i basilischi ad area, distruggi i totem e ferma ogni cura.",
            "interrupt",
            { 11895, "Healing Wave of Antu'sul", "interrupt", "Lo riporta quasi a vita piena." },
            { 11899, "Healing Ward", "kill", "Distruggi il totem." },
            { 8376, "Earthgrab Totem", "kill", "Blocca i vicini: abbattilo." },
        },
        [7271] = {
            "Interrompi più che puoi e uccidi gli zombi appena escono dalle tombe.",
            "interrupt",
            { 12491, "Healing Wave", "interrupt", "Prima la cura." },
            { 15245, "Shadow Bolt Volley", "interrupt", "Poi il danno su tutti." },
            { 11086, "Ward of Zum'rah", "kill", "Distruggi il totem." },
        },
        [7796] = {
            "Arriva dopo le scale con Sezz'ziz. Uccidi prima lui.",
            "adds",
            damage = "Prima Nekrum. Uno di voi resta su Sezz'ziz e ferma le cure.",
            { 0, "Sezz'ziz", "interrupt", "Uno di voi resta sul sacerdote e ferma le cure.", 12039 },
        },
        [7275] = {
            "Il sacerdote delle scale. Muore dopo Nekrum.",
            "interrupt",
            { 12039, "Heal", "interrupt", "Mai lasciargli finire la cura." },
            { 13704, "Psychic Scream", "watch", "Fa scappare chi è vicino." },
            { 8362, "Renew", "dispel", "Toglilo, se puoi." },
        },
        [7604] = {
            "Facoltativo, se gli parli dopo le scale. Uccidi prima i suoi compagni.",
            "adds",
            { 0, "Murta Grimgut", "kill", "Cura gli altri: va per prima.", "Spell_Holy_FlashHeal" },
            { 0, "Oro Eyegouge", "interrupt", "Danni ad area.", "Spell_Shadow_RainOfFire" },
            { 11972, "Shield Bash", "watch", "Interrompe i maghi." },
        },
        [7795] = {
            "La sua sala è piena di élite: tirala da sola.",
            "interrupt",
            { 12491, "Healing Wave", "interrupt", "Interrompi la cura." },
        },
        [7273] = {
            "Boss evocato con il gong. Libera la sala, spalle al muro e tutti vicini al tank.",
            "wall",
            { 11902, "Gahz'rilla Slam", "stack", "Lancia in aria: contro il muro non voli lontano." },
            { 11836, "Freeze Solid", "dispel", "Congela un giocatore." },
            { 11131, "Icicle", "heal", "Danno di gelo." },
        },
        [10082] = {
            "Raro. Portalo subito in mischia.",
            "stack",
            { 12551, "Frost Shot", "dispel", "Rallenta e ferisce." },
            { 6533, "Net", "watch", "Blocca un giocatore." },
        },
        [7797] = {
            "Combatte insieme a Ukorz e muore per primo.",
            "cleave",
            { 15496, "Cleave", "face", "Entrambi girati di spalle al gruppo." },
        },
        [7267] = {
            "Uccidi prima Ruuzlu, poi Ukorz. Tutti alle loro spalle.",
            "cleave",
            { 11837, "Wide Slash", "face", "Colpo frontale molto ampio." },
            { 7366, "Berserker Stance", "tank", "Più danni a vita bassa." },
        },
        [10080] = {
            "Raro, a sud della vasca di Gahz'rilla. Chi lancia magie gli stia lontano.",
            "range",
            { 15615, "Pummel", "range", "Interrompe le magie di chi è vicino." },
            { 13730, "Demoralizing Shout", "watch", "Riduce l'attacco di chi è vicino." },
            { 14516, "Strike", "heal", "Un colpo più forte sul tank." },
        },
        [10081] = {
            "Raro, tra il cimitero di Zum'rah e la scala del tempio. Togli il veleno al tank.",
            "simple",
            { 12251, "Virulent Poison", "dispel", "Danni nel tempo: togli il veleno." },
            { 15667, "Sinister Strike", "heal", "Un colpo più forte sul tank." },
        },
    },
})
