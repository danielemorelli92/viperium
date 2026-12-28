local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of Upper Blackrock Spire. Format in GuideSunkenTemple.lua.
-- The maps keep the north at the top; left and right in the texts are those of
-- who walks. WalkUpperBlackrockSpire.lua uses the same three maps, one for each
-- floor.

-- The side rooms are a scheme: the sources give their number, not their places.
local hall = {
    ground = "stone",
    height = 380,
    shapes = {
        { "wall", 0.61, 0.86, 34, 70, "path" },
        { "corridor", 0.61, 0.52, 230, 210, "stone" },
        { "wall", 0.42, 0.24, 34, 70, "path" },
        { "wall", 0.29, 0.14, 170, 30, "path" },
        { "wall", 0.15, 0.32, 32, 160, "path" },
        { "area", 0.33, 0.44, 70, 62, "stone" },
        { "area", 0.33, 0.66, 70, 62, "stone" },
        { "area", 0.89, 0.36, 70, 62, "stone" },
        { "area", 0.89, 0.54, 70, 62, "stone" },
        { "area", 0.89, 0.72, 70, 62, "stone" },
        { "area", 0.58, 0.16, 70, 62, "stone" },
        { "area", 0.74, 0.16, 70, 62, "stone" },
    },
    tokens = {
        { "door", 0.61, 0.9, text = "Entrata" },
        { "kill", 0.33, 0.43, text = "Runa", color = "danger", task = "runes" },
        { "kill", 0.33, 0.65, text = "Runa", color = "danger", task = "runes" },
        { "kill", 0.89, 0.35, text = "Runa", color = "danger", task = "runes" },
        { "kill", 0.89, 0.53, text = "Runa", color = "danger", task = "runes" },
        { "kill", 0.89, 0.71, text = "Runa", color = "danger", task = "runes" },
        { "kill", 0.58, 0.15, text = "Runa", color = "danger", task = "runes" },
        { "kill", 0.74, 0.15, text = "Runa", color = "danger", task = "runes" },
        { "door", 0.42, 0.13, text = "Porta" },
        { "stairs", 0.15, 0.52, text = "Emberseer" },
    },
}

local rookery = {
    ground = "stone",
    height = 440,
    shapes = {
        { "wall", 0.29, 0.1, 34, 60, "path" },
        { "corridor", 0.29, 0.24, 240, 140, "stone" },
        { "wall", 0.32, 0.45, 32, 80, "path" },
        { "area", 0.55, 0.7, 440, 230, "stone" },
        { "wall", 0.17, 0.53, 32, 100, "path" },
    },
    tokens = {
        { "stairs", 0.29, 0.05, text = "Entrata" },
        { 9816, 0.29, 0.23, text = "Emberseer" },
        { "egg", 0.4, 0.82, text = "", color = "danger", task = "eggs" },
        { "egg", 0.58, 0.62, text = "", color = "danger", task = "eggs" },
        { "egg", 0.58, 0.84, text = "Uova", color = "danger", task = "eggs" },
        { "watch", 0.47, 0.68, text = "Tavoletta", task = "tablet" },
        { "flame", 0.82, 0.59, text = "Father Flame", color = "fire" },
        { 10264, 0.75, 0.76, text = "Solakar" },
        { "stairs", 0.17, 0.42, text = "Sali" },
    },
}

local arena = {
    ground = "lava",
    height = 420,
    shapes = {
        { "wall", 0.1, 0.41, 30, 80, "path" },
        { "area", 0.21, 0.31, 180, 90, "stone" },
        { "wall", 0.36, 0.35, 90, 28, "path" },
        { "area", 0.55, 0.24, 170, 170, "gold" },
        { "wall", 0.53, 0.5, 28, 100, "path" },
        { "wall", 0.61, 0.57, 110, 28, "path" },
        { "wall", 0.69, 0.66, 28, 100, "path" },
        { "area", 0.69, 0.77, 90, 80, "stone" },
        { "wall", 0.79, 0.77, 90, 28, "path" },
        { "area", 0.9, 0.56, 105, 210, "fire" },
        { "wall", 0.47, 0.79, 190, 28, "path" },
        { "area", 0.21, 0.83, 170, 100, "stone" },
    },
    tokens = {
        { "stairs", 0.1, 0.5, text = "Rookery" },
        { 10899, 0.15, 0.28, text = "Goraluk" },
        { 10509, 0.27, 0.28, text = "Jed" },
        { "arrow", 0.44, 0.35, text = "Salta" },
        { 10429, 0.61, 0.24, text = "Rend", with = 10339 },
        { 10339, 0.49, 0.17, text = "Gyth" },
        { "door", 0.53, 0.44, text = "Cancello" },
        { "door", 0.69, 0.76, text = "Furnace" },
        { 10430, 0.91, 0.43, text = "The Beast" },
        { 16042, 0.9, 0.61, text = "Valthalak" },
        { 10363, 0.19, 0.81, text = "Drakkisath" },
    },
}

-- WalkUpperBlackrockSpire.lua takes them from here.
addon.UpperBlackrockSpireMaps = { hall = hall, rookery = rookery, arena = arena }

add("upperBlackrockSpire", {
    about = "Per dieci giocatori. La porta è a sinistra dell'ingresso della Spire, in cima alle scale: basta che uno di voi abbia il Seal of Ascension.",
    order = { 9816, 10264, 10509, 10899, 10339, 10429, 10430, 16042, 10363 },
    parts = {
        {
            "1 · Dragonspire Hall",
            "Dall'ingresso della Spire tenete la parete sinistra e salite: chi ha il Seal of Ascension apre la porta.",
            "Uccidete gli orchi in ognuna delle stanze laterali: ogni stanza vuota spegne la sua runa.",
            "Spente tutte e sette, si apre la porta in fondo alla sala.",
            draw = hall,
        },
        {
            "2 · Hall of Binding e Rookery",
            "Almeno tre giocatori toccano l'altare: gli Incarcerator si svegliano. Morti tutti, Pyroguard Emberseer si libera. Morto lui si apre la Rookery.",
            "Nella Rookery tenete la parete a ovest, a destra entrando, e salite dalla rampa: così le uova non si toccano.",
            "Facoltativo: in fondo, a est, raccogliere la Father Flame chiama le ondate e poi Solakar.",
            draw = rookery,
        },
        {
            "3 · Dall'arena al trono",
            "Nella Hall of Blackhand tenete gli orchi contro il muro: le loro spinte fanno cadere fra le uova. Goraluk e il raro Jed sono facoltativi.",
            "Salite la rampa a est e saltate nell'arena tutti insieme: partono le ondate, 7 o 8, poi Rend arriva in sella a Gyth.",
            "Dal cancello sud, a sinistra e su per la rampa, si arriva alla Furnace. Da lì The Beast è a est, il trono a ovest.",
            "Uccidete prima The Beast: la sua sala e il corridoio liberi servono per Drakkisath.",
            draw = arena,
        },
    },
    tips = { "Serve un gruppo più numeroso del solito e chi sappia bloccare i draconici." },
    mobs = {
        { "Blackhand Summoner", "kill", "Evoca aiuti e brucia il gruppo: è il primo bersaglio.", 25306 },
        { "Blackhand Dreadweaver", "interrupt", "Lancia ombra: interrompi.", 25307 },
        { "Blackhand Assassin", "watch", "Arriva invisibile, spesso sull'healer.", "Ability_Stealth" },
        { "Rage Talon Fire Tongue", "interrupt", "Esplosioni di fuoco sul gruppo.", 11313 },
        { "Rage Talon Captain", "tank", "Lancia via il tank: spalle al muro.", 18945 },
    },
    bosses = {
        [9816] = {
            "Uccidi insieme gli Incarcerator, poi il boss. Chi può resti lontano.",
            "range",
            { 0, "Blackhand Incarcerator", "kill", "Colpiscili ad area.", "INV_Misc_Head_Orc_01" },
            { 16079, "Fire Nova", "range", "Fuoco su chi è vicino." },
            steps = {
                "Mettetevi tutti attorno all'altare e attivatelo insieme.",
                "Gli Incarcerator hanno poca vita: attacchi ad area.",
                "Il tank prende il boss e chi può si allontana dal fuoco.",
            },
        },
        [10264] = {
            "Ondate di draconici, poi Solakar. Uccidi subito chi rompe le uova.",
            "wall",
            { 0, "Rookery Hatcher", "kill", "Sempre per primo.", "INV_Egg_03" },
        },
        [10509] = {
            "Raro, con altri nemici attorno. Blocca gli aiutanti.",
            "control",
            { 100, "Charge", "watch", "Carica chi è lontano." },
            { 11972, "Shield Bash", "watch", "Interrompe i maghi." },
            { 25710, "Heroic Strike", "heal", "Colpo più forte sul tank." },
        },
        [10899] = {
            "Colpisce forte solo il tank.",
            "simple",
            { 6253, "Backhand", "tank", "Stordisce il tank." },
            { 3148, "Head Crack", "heal", "Riduce la resistenza del tank." },
        },
        [10339] = {
            "Drago cavalcato da Rend: tienilo girato. Verso il 20% Rend scende.",
            "sides",
            { 9573, "Flame Breath", "face", "Solo il tank davanti." },
            { 20667, "Corrosive Acid Breath", "face", "Riduce l'{armatura|Armor}." },
            { 18798, "Freeze", "watch", "Congela per qualche secondo." },
            steps = {
                "Raccogliete ogni ondata lontano dal cancello, vicino al muro.",
                "Fra un'ondata e l'altra chi cura beve: sono 7 o 8.",
                "Il tank gira Gyth di spalle al gruppo. Quando Rend scende, l'altro tank lo prende.",
            },
            mistakes = { "Finire il mana nelle ondate: Gyth e Rend arrivano senza pausa." },
        },
        [10429] = {
            "Scende da Gyth: finite il drago e spostatevi su di lui.",
            "range",
            { 13736, "Whirlwind", "move", "Gira su sé stesso: allontanati." },
            { 20569, "Cleave", "face", "Davanti solo il tank." },
            { 15588, "Thunderclap", "range", "Rallenta chi è vicino." },
            steps = {
                "Finite Gyth prima di cambiare bersaglio.",
                "Quando Rend gira su sé stesso resta vicino solo il tank.",
            },
        },
        [10430] = {
            "Spinge e fa scappare: combattete contro il muro, in una sala vuota.",
            "wall",
            { 16785, "Flamebreak", "tank", "Fuoco che lancia via." },
            { 5782, "Fear", "watch", "Fa scappare un giocatore." },
            { 19471, "Berserker Charge", "stack", "Carica chi è lontano." },
            { 1094, "Immolate", "dispel", "Danno di fuoco nel tempo." },
        },
        [10363] = {
            "Un {cacciatore|Hunter} porta via Drakkisath mentre il gruppo uccide le due Elite Guard.",
            "kite",
            { 0, "Chromatic Elite Guard", "kill", "Prima le due guardie.", "INV_Misc_Head_Dragon_Bronze" },
            { 16805, "Conflagration", "watch", "Il bersaglio brucia: allontanati da lui." },
            { 9573, "Flame Breath", "face", "Davanti solo il tank." },
            { 20569, "Cleave", "face", "Tienilo di spalle al gruppo." },
            steps = {
                "Svuotate la sala di The Beast e la strada: il giro deve essere libero.",
                "Un {cacciatore|Hunter}, o un {mago|Mage} con Blink, colpisce Drakkisath e lo porta indietro verso la sala di The Beast.",
                "Gli altri uccidono le due guardie, una alla volta.",
                "Poi il {cacciatore|Hunter} lo riporta. Il tank lo gira contro il muro, il secondo lo riprende se il primo brucia.",
            },
            mistakes = {
                "Chi lo porta in giro si ferma troppo presto o troppo lontano: deve restare a portata di cura.",
                "Restare vicini a chi brucia con Conflagration.",
            },
            phases = {
                {
                    "Prima · Le due guardie",
                    "Drakkisath fuori dalla sala, il gruppo sulle guardie.",
                    draw = {
                        ground = "stone",
                        height = 200,
                        shapes = {
                            { "lane", 0.3, 0.42, 240, 50, "safe", true },
                        },
                        tokens = {
                            { "kite", 0.12, 0.4, text = "{Cacciatore|Hunter}", color = "safe" },
                            { "healer", 0.36, 0.74 },
                            { "tank", 0.6, 0.4 },
                            { "kill", 0.74, 0.18, number = 1, text = "Guardia 1", color = "danger" },
                            { "kill", 0.74, 0.62, number = 2, text = "Guardia 2", color = "danger" },
                            { "melee", 0.89, 0.18 },
                            { "ranged", 0.92, 0.62 },
                        },
                        boss = 0.36,
                        bossY = 0.36,
                    },
                },
                {
                    "Poi · Il generale",
                    "Muso contro il muro, tutti ai fianchi.",
                    draw = {
                        ground = "stone",
                        shapes = {
                            { "wall", 0.05, 0.5, 14, 170, "gold" },
                            { "cone", 0.21, 0.44, 150, 130, "danger", true },
                        },
                        tokens = {
                            { "tank", 0.13, 0.42 },
                            { "tank", 0.33, 0.78, text = "Riserva" },
                            { "melee", 0.48, 0.42 },
                            { "healer", 0.66, 0.16 },
                            { "ranged", 0.72, 0.64 },
                        },
                        boss = 0.34,
                        bossY = 0.4,
                    },
                },
            },
        },
        [16042] = {
            "Si evoca con il Brazier nella stanza di The Beast, già libera. Tieni le difese per il finale.",
            "adds",
            healer = "Tieni il mana e le cure di gruppo per l'ultimo 40%.",
            damage = "Uccidi gli assassini prima del boss.",
            {
                27249,
                "Summon Spectral Assassin",
                "kill",
                "Uccidilo subito: altrimenti uccide il suo bersaglio.",
            },
            {
                27382,
                "Shadow Bolt Volley",
                "heal",
                "Sotto il 40% colpisce tutto il gruppo, più forte sotto il 20%.",
            },
            { 27286, "Shadow Wrath", "heal", "Danni d'ombra: tieni tutti con la vita alta." },
            { 8269, "Enrage", "watch", "Colpisce più forte: usa una difesa." },
        },
    },
})
