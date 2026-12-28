local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of Zul'Farrak. Format in GuideSunkenTemple.lua.
-- The maps keep the north at the top, as the map of the game does: the portal is
-- at the bottom. WalkZulfarrak.lua uses the same two maps.

local maps = {
    -- The whole ring, from the portal to the foot of the pyramid and back.
    loop = {
        ground = "cave",
        height = 500,
        shapes = {
            { "wall", 0.77, 0.77, 32, 200, "path" },
            { "area", 0.72, 0.54, 150, 110, "stone" },
            { "wall", 0.85, 0.42, 32, 130, "path" },
            { "wall", 0.79, 0.31, 90, 30, "path" },
            { "area", 0.72, 0.22, 140, 104, "gold" },
            { "wall", 0.83, 0.22, 60, 26, "path" },
            { "pit", 0.92, 0.22, 78, 78, "dark" },
            { "wall", 0.61, 0.17, 60, 28, "path" },
            { "area", 0.49, 0.15, 130, 96, "stone" },
            { "wall", 0.35, 0.18, 90, 28, "path" },
            { "area", 0.14, 0.16, 140, 110, "gold" },
            { "wall", 0.27, 0.3, 28, 130, "path" },
            { "wall", 0.4, 0.28, 110, 24, "path" },
            { "area", 0.49, 0.36, 110, 84, "gold" },
            { "corridor", 0.2, 0.5, 190, 150, "stone" },
            { "wall", 0.2, 0.51, 80, 60, "water", 0.7 },
            { "wall", 0.32, 0.62, 28, 100, "path" },
            { "wall", 0.45, 0.68, 160, 30, "path" },
            { "wall", 0.6, 0.6, 30, 90, "path" },
        },
        tokens = {
            { "door", 0.77, 0.93, text = "Entrata" },
            { 10082, 0.72, 0.53, text = "Zerillis" },
            { 7272, 0.7, 0.2, text = "Theka" },
            { 8127, 0.92, 0.2, text = "Antu'sul" },
            { 7271, 0.49, 0.13, text = "Zum'rah" },
            { "stairs", 0.14, 0.14, text = "Piramide" },
            { 7267, 0.49, 0.35, text = "Ukorz" },
            { 7795, 0.11, 0.44, text = "Velratha" },
            { 7273, 0.24, 0.51, text = "Gahz'rilla" },
            { 10080, 0.45, 0.67, text = "Sandarr" },
        },
    },
    -- The stairway: the cages on top, to the west, and the foot to the east.
    pyramid = {
        ground = "temple",
        height = 330,
        shapes = {
            { "area", 0.16, 0.4, 150, 180, "gold" },
            { "wall", 0.42, 0.4, 170, 90, "stone", 0.5 },
            { "wall", 0.34, 0.4, 5, 90, "path" },
            { "wall", 0.4, 0.4, 5, 90, "path" },
            { "wall", 0.46, 0.4, 5, 90, "path" },
            { "wall", 0.52, 0.4, 5, 90, "path" },
            { "area", 0.7, 0.4, 190, 170, "stone" },
            { "wall", 0.91, 0.28, 90, 28, "path" },
            { "wall", 0.65, 0.74, 30, 90, "path" },
            { "wall", 0.86, 0.6, 90, 28, "path" },
        },
        tokens = {
            { "watch", 0.12, 0.24, text = "Gabbie", task = "cages" },
            { 7604, 0.19, 0.52, text = "Bly" },
            { 7796, 0.65, 0.2, text = "Nekrum" },
            { 7275, 0.65, 0.54, text = "Sezz'ziz" },
            { "door", 0.92, 0.24, text = "Cimitero" },
            { "door", 0.89, 0.58, text = "Ukorz", task = "weegli" },
            { "door", 0.65, 0.83, text = "Piscina" },
        },
    },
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
        "Sulla scalinata servono attacchi ad area e un healer con il mana pieno.",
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
            { 0, "Murta Grimgut", "kill", "È l'healer: va per prima.", "Spell_Holy_FlashHeal" },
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
