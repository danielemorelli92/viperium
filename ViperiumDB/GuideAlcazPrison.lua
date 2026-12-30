local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of Alcaz Prison. Format in GuideSunkenTemple.lua.
-- The maps are floor plans in pixels, in the frames of the drawn maps of the dungeon
-- that players use (REFERENCES.md): the client has none of its own. They have the
-- north on the left; here it is at the top, as on the minimap: every place is turned by a
-- quarter. The group comes in from the east walking west: left and right in the texts
-- are those of who has just come in. The format is in
-- GuideContents.lua. WalkAlcazPrison.lua uses the same two maps.
local Plans = addon.DungeonPlans

local cazass, wrex, katerina, blazeroar, questioner = 255997, 255391, 257016, 255702, 256236

local upper = Plans.drawing({ 38, 94, 574, 704 }, "stone", {
    { 34, 572, 355, 238, 355 },
    { 36, 439, 190, 439, 596 },
    { 34, 500, 247, 318, 247 },
    { 106, 549, 248 },
    { 52, 440, 104, 440, 192 },
    { 12, 468, 462, 414, 462 },
    { 12, 468, 534, 414, 534 },
    { 50, 549, 462, 463, 462 },
    { 50, 549, 534, 463, 534 },
    { 50, 419, 462, 332, 462 },
    { 50, 419, 534, 332, 534 },
    { 108, 442, 644 },
    { 12, 508, 643, 376, 643 },
    { 12, 440, 690, 440, 706 },
    { 50, 584, 643, 499, 643 },
    { 50, 383, 643, 296, 643 },
    { 50, 440, 701, 440, 788 },
    { 108, 191, 354 },
    { 12, 190, 290, 190, 418 },
    { 12, 148, 355, 128, 355 },
    { 50, 190, 210, 190, 296 },
    { 50, 190, 412, 190, 499 },
    { 50, 132, 355, 46, 355 },
    { 26, 414, 247, 324, 247, tint = "path", over = true },
    { 70, 191, 354, tint = "water", over = true },
}, {
    { "door", 564, 355, text = "Entrata" },
    { cazass, 194, 354, text = "Ca'zass" },
    { wrex, 444, 648, text = "Wrex" },
    { questioner, 556, 248, text = "Questioner" },
    { "stairs", 362, 247, text = "Scale" },
})

-- Maximum Security, below; the stairs are the same as on the floor above.
local lower = Plans.drawing({ 22, 96, 546, 684 }, "stone", {
    { 34, 298, 194, 298, 392 },
    { 34, 328, 246, 248, 246 },
    { 50, 299, 104, 299, 188 },
    { 12, 299, 184, 299, 200 },
    { 32, 420, 390, 228, 390 },
    { 14, 371, 362, 371, 418 },
    { 48, 512, 390, 427, 390 },
    { 12, 432, 390, 416, 390 },
    { 108, 190, 392 },
    { 34, 190, 440, 190, 566 },
    { 12, 218, 498, 162, 498 },
    { 50, 296, 498, 213, 498 },
    { 50, 168, 498, 82, 498 },
    { 106, 190, 608 },
    { 106, 190, 714 },
    { 104, 244, 660 },
    { 104, 134, 660 },
    { 106, 190, 608, 190, 714 },
    { 80, 190, 660, tint = "hall", over = true },
}, {
    { "stairs", 318, 246, text = "Scale" },
    { "door", 298, 336, text = "Chiavi" },
    { katerina, 224, 384, text = "Katerina" },
    { "watch", 154, 396, text = "Folkar" },
    { blazeroar, 192, 660, text = "Zarla Ober" },
    { "watch", 274, 660, text = "Mason" },
})

-- The first one with the marks of one part of the way over it, in the same pixels.
local function marked(...)
    local shapes = { ... }
    for _, shape in ipairs(shapes) do
        local at = Plans.path(upper, { shape[2], shape[3] })
        shape[2], shape[3] = at[1], at[2]
    end
    return setmetatable({ shapes = shapes }, { __index = upper })
end

-- WalkAlcazPrison.lua takes them from here.
addon.AlcazPrisonMaps = { upper = upper, lower = lower }

add("alcazPrison", {
    about = "Una prigione su due piani, 48-55: tre boss sopra e due sotto. Le chiavi di Overseer Wrex aprono il piano di sotto. Lascia The Questioner per ultimo: ucciderlo prima fa perdere una missione.",
    order = { cazass, wrex, katerina, blazeroar, questioner },
    parts = {
        {
            "1 · Sempre dritto, poi l'ala sinistra",
            "Dall'entrata vai sempre dritto fra i naga, fino a Tidemistress Ca'zass. Le stanze attorno a lei hanno altri naga, utili se ti mancano per la missione.",
            "Torna all'incrocio e prendi l'ala che entrando era a sinistra, a sud. Svuota le celle lungo il corridoio.",
            "In fondo c'è la sala rotonda di Overseer Wrex, con tre celle attorno. Aspetta che la ronda lo allontani e svuotale una alla volta.",
            "Morto Wrex, raccogli le sue chiavi: senza non si va avanti.",
            draw = marked(
                { "ring", 442, 648, 92, 92, "gold" },
                { "ring", 540, 643, 62, 62, "danger" },
                { "ring", 340, 643, 62, 62, "danger" },
                { "ring", 440, 744, 62, 62, "danger" }
            ),
        },
        {
            "2 · Le scale e la Maximum Security",
            "All'incrocio prendi l'ala che entrando era a destra, a nord. In fondo, a destra c'è la porta di The Questioner: lasciala chiusa. A sinistra scendono le scale.",
            "In fondo alle scale vai a sinistra e apri la porta della Maximum Security con le chiavi di Wrex. Poi a destra, nella sala di Katerina.",
            "Commander Folkar è incatenato dietro Katerina: consegnagli No Orc Left Behind e prendi la missione dopo.",
            "Prosegui fino alla sala grande. Libera tutto prima di toccare Zarla Ober.",
            draw = lower,
        },
        {
            "3 · Mason Connery e The Questioner",
            "Morta Blazeroar, clicca il Perfumed Note a terra: chiude la missione di Folkar e ne apre un'altra.",
            "Nella stessa sala, in una cella, parla con Mason Connery e prendi The Man in the Iron Chains.",
            "Risalendo passa da Folkar. In cima alle scale vai sempre dritto: è la sala di The Questioner.",
            "Prendi da lui la Ornate Shackle Key e riportala a Mason. È già sparito? Lo trovi all'ingresso del dungeon.",
            draw = marked({ "arrow", 472, 247, 40, 40, "safe" }),
        },
    },
    tips = {
        "Livello 50 o più: ogni nemico è d'élite.",
        "Prima di entrare prendi le tre missioni di Sergeant Ulka, su Alcaz Island: 15 Soldier, 8 Enchantress e la testa di Ca'zass, 8 bandane rosse, Katerina.",
        "Decidete all'inizio se fate la missione di Mason: The Questioner deve restare vivo fino alla fine.",
        "Portate chi interrompe, chi dissolve la magia e chi toglie il veleno. Un Tremor Totem aiuta molto contro Blazeroar.",
        "Thrall Needs to Know si chiude da Thrall, a Orgrimmar.",
    },
    mobs = {
        {
            "Strashaz Enchantress",
            "interrupt",
            "Trasforma un giocatore e lancia gelo su tutti. Bloccane una, uccidi l'altra.",
            12737,
        },
        {
            "Strashaz Soldier",
            "stack",
            "Carica chi è oltre 8 metri: restate vicini, alle loro spalle.",
            1270802,
        },
        { "Slavering Hound", "dispel", "Le sue malattie si sommano: toglile presto. Non scappare.", 3427 },
        { "Alcaz Jailer", "face", "Colpisce più bersagli davanti a sé: solo il tank di fronte.", 15496 },
        { "Alcaz Chaplain", "kill", "Cura tutti: è sempre il primo bersaglio.", 15586 },
        { "Defias Truthfinder", "dispel", "Dolore d'ombra da togliere subito.", 14032 },
        {
            "Renegade Conjurer",
            "control",
            "Gruppi da 4 o 5: bloccane uno e tirali dietro un angolo, così si avvicinano.",
            14034,
        },
    },
    bosses = {
        [cazass] = {
            "Ha due Strashaz Enchantress con sé: bloccane una e uccidi l'altra. Poi porta il boss fuori dalla bufera.",
            "move",
            { 1271375, "Blizzard", "move", "La lancia su di sé: il tank la sposta, gli altri escono." },
            {
                15532,
                "Frost Nova",
                "dispel",
                "Blocca sul posto, anche nella bufera: libera subito chi è dentro.",
            },
            {
                8398,
                "Frostbolt Volley",
                "interrupt",
                "Gelo su tutto il gruppo: fate a turno a interromperlo.",
            },
            {
                12825,
                "Polymorph · Enchantress",
                "interrupt",
                "Trasforma un giocatore: interrompila o dissolvila.",
            },
            steps = {
                "Libera la sala e le stanze attorno prima di tirarla.",
                "Controllo su una Enchantress, tutti sull'altra. Poi la prima, infine il boss.",
                "A ogni bufera il tank porta il boss qualche passo più in là.",
            },
            mistakes = { "Lasciare vive le due Enchantress: il gelo su tutti arriva da tre parti." },
            draw = {
                ground = "water",
                shapes = {
                    { "puddle", 0.36, 0.5, 150, 130, "danger" },
                    { "arrow", 0.24, 0.24, 40, 40, "safe", true },
                },
                tokens = {
                    { "tank", 0.13, 0.5 },
                    { "melee", 0.27, 0.8 },
                    { "kill", 0.52, 0.2, "interrupt", text = "Per prima", color = "danger" },
                    { "control", 0.56, 0.72, text = "Bloccata" },
                    { "healer", 0.8, 0.26 },
                    { "ranged", 0.8, 0.7 },
                },
                boss = 0.3,
            },
        },
        [wrex] = {
            "Da solo è semplice. Se lo tiri con le celle piene arrivano tutte le guardie insieme.",
            "simple",
            { 16856, "Mortal Strike", "tank", "Dimezza le cure sul tank per 5 secondi: usa una difesa." },
            { 9128, "Battle Shout", "watch", "Aumenta i suoi danni e quelli delle guardie vicine." },
            steps = {
                "Aspetta che la ronda lo porti lontano e svuota una cella.",
                "Ripeti per le altre due, portando le guardie nel corridoio.",
                "Quando è solo, tiratelo nel corridoio e uccidetelo.",
                "Raccogli le chiavi: aprono la Maximum Security.",
            },
            mistakes = { "Tirarlo con anche una sola cella piena: è la causa più comune di sconfitta." },
            draw = {
                shapes = {
                    { "ring", 0.3, 0.5, 170, 170, "danger" },
                    { "wall", 0.7, 0.5, 290, 60, "path" },
                    { "arrow", 0.47, 0.5, 36, 36, "safe" },
                },
                tokens = {
                    { "kill", 0.08, 0.46, text = "Cella", color = "danger" },
                    { "kill", 0.3, 0.12, text = "", color = "danger" },
                    { "kill", 0.3, 0.86, text = "", color = "danger" },
                    { "tank", 0.56, 0.5 },
                    { "melee", 0.66, 0.5 },
                    { "healer", 0.8, 0.5 },
                    { "ranged", 0.92, 0.5 },
                },
                boss = 0.3,
            },
        },
        [katerina] = {
            "Ha due Alcaz Chaplain che la curano: bloccali o uccidili, poi tutti su di lei.",
            "control",
            {
                1271761,
                "Grievous Garrote",
                "heal",
                "Su un giocatore a caso. Finisce solo se torna oltre il 90% di vita.",
            },
            { 3583, "Deadly Poison", "dispel", "Togli subito il veleno dal tank." },
            { 15586, "Heal · Alcaz Chaplain", "interrupt", "Interrompi ogni cura finché sono vivi." },
            steps = {
                "Controllo su un Chaplain, tutti sull'altro. Poi il primo, infine lei.",
                "Appare alle spalle di chi sta lontano e colpisce: il tank la riprende.",
                "Chi ha il laccio al collo va curato fino in fondo, non a metà.",
            },
            mistakes = { "Smettere di curare chi ha Grievous Garrote prima del 90%." },
            draw = {
                shapes = { { "ring", 0.8, 0.72, 74, 74, "danger" } },
                tokens = {
                    { "tank", 0.2, 0.5 },
                    { "kill", 0.5, 0.18, "interrupt", text = "Per primo", color = "danger" },
                    { "control", 0.5, 0.76, text = "Bloccato" },
                    { "melee", 0.62, 0.24 },
                    { "healer", 0.8, 0.22 },
                    { "ranged", 0.8, 0.68, "blood", text = "Oltre il 90%" },
                },
                boss = 0.33,
            },
        },
        [blazeroar] = {
            "Zarla Ober è un drago rosso travestito. Al 30% si rivela e torna a vita piena: tieni le difese per allora.",
            "sides",
            phases = {
                {
                    "Prima fase · Zarla Ober",
                    "Una maga di fuoco. Tenete difese e pozioni per il drago.",
                    {
                        18399,
                        "Flamestrike",
                        "move",
                        "Fuoco a terra: esci subito. Le colonne con le torce aiutano a misurare quanto spostarsi.",
                    },
                    {
                        12466,
                        "Fireball",
                        "heal",
                        "Non si interrompe. Mentre la lancia, il tank si sposta e il fuoco a terra cade lontano.",
                    },
                    draw = {
                        shapes = {
                            { "puddle", 0.62, 0.74, 110, 84, "fire" },
                            { "arrow", 0.73, 0.5, 40, 40, "safe" },
                        },
                        tokens = {
                            { "tank", 0.22, 0.5 },
                            { "melee", 0.54, 0.36 },
                            { "healer", 0.84, 0.26 },
                            { "ranged", 0.84, 0.7 },
                            { "flame", 0.62, 0.7, text = "", color = "fire" },
                        },
                        boss = 0.38,
                    },
                },
                {
                    "Seconda fase · Blazeroar, sotto il 30%",
                    "Drago a vita piena. Il tank lo gira di spalle al gruppo, tutti gli altri sul fianco. Usate tutto adesso.",
                    {
                        9573,
                        "Flame Breath",
                        "face",
                        "Soffio fortissimo davanti: solo il tank, con una difesa.",
                    },
                    {
                        1271593,
                        "Fear",
                        "watch",
                        "Fa scappare tutti tranne il tank: Tremor Totem prima che arrivi.",
                    },
                    {
                        1271604,
                        "Searing Scales",
                        "heal",
                        "Danno continuo a tutto il gruppo: finitelo in fretta.",
                    },
                    { 3391, "Thrash", "tank", "Colpi multipli sul tank: tienilo sempre a vita alta." },
                    draw = {
                        shapes = {
                            { "cone", 0.23, 0.5, 170, 140, "danger", true },
                            { "ring", 0.7, 0.8, 70, 70, "safe" },
                        },
                        tokens = {
                            { "tank", 0.14, 0.5 },
                            { "melee", 0.53, 0.2 },
                            { "healer", 0.8, 0.3 },
                            { "ranged", 0.86, 0.62 },
                            { "totem", 0.7, 0.76, text = "Tremor" },
                        },
                        boss = 0.4,
                    },
                },
            },
            steps = {
                "Svuota la sala prima di iniziare: la paura vi manda addosso a chi è rimasto.",
                "Intorno al 35% fermatevi un attimo: vita e mana alti prima del drago.",
                "Usate magie diverse dal fuoco: il drago lo subisce poco.",
            },
            mistakes = {
                "Usare le difese contro Zarla e restare senza contro il drago.",
                "Stare davanti al drago: il soffio uccide chi non è il tank.",
            },
            healer = "Prima della trasformazione porta tutti a vita alta: dopo, il danno sul gruppo non si ferma più.",
        },
        [questioner] = {
            "Per ultimo, dopo aver parlato con Mason Connery. Tira prima le guardie della sala, poi è semplice.",
            "interrupt",
            {
                17620,
                "Drain Life",
                "interrupt",
                "Si cura con la tua vita per 5 secondi: interrompila o dissolvila.",
            },
            { 12054, "Rend", "heal", "Sanguinamento sul tank per 15 secondi." },
            steps = {
                "Tira le guardie una alla volta verso le scale.",
                "Rimasto solo, uccidilo tenendo un'interruzione per Drain Life.",
                "Prendi la Ornate Shackle Key e riportala a Mason Connery: è nella cella, poi all'ingresso del dungeon.",
            },
            mistakes = {
                "Ucciderlo prima di avere The Man in the Iron Chains: la missione è persa per quel giro.",
            },
        },
    },
})
