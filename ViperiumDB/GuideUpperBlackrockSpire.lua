local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of Upper Blackrock Spire. Format in GuideSunkenTemple.lua.
-- The maps are floor plans (DungeonPlans in GuideContents.lua) in pixels of the
-- client's maps, which share the same coordinates: the first two floors are drawn on
-- those of the lower part (254 and 255), the last one on 1002297. Left and right in
-- the texts are those of who walks. WalkUpperBlackrockSpire.lua uses the same maps.
local drawing, points = addon.DungeonPlans.drawing, addon.DungeonPlans.points

local dragonspire, binding, eggs = "Dragonspire Hall", "Hall of Binding", "The Rookery"
local blackhand, stadium = "Hall of Blackhand", "Blackrock Stadium"
local furnace, throne = "The Furnace", "Spire Throne"

local function rune(x, y)
    return { "kill", x, y, text = "", color = "danger", task = "runes" }
end

-- The seven side rooms, and the door in the north-west corner.
-- South of them the hall of the portal, which the lower part shares.
local hall = drawing({ 250, 66, 210, 208 }, "stone", {
    { 12, points("262,256 284,256") },
    { 44, points("280,256 455,256") },
    { room = dragonspire, 14, points("373,232 373,192") },
    { room = dragonspire, 44, points("372,196 372,130") },
    { room = dragonspire, 50, points("372,180 372,157") },
    { room = dragonspire, 35, points("317,118 392,118") },
    { room = dragonspire, 21, points("342,84 362,84") },
    { room = dragonspire, 6, points("353,92 353,103") },
    { room = dragonspire, 19, points("385,93 398,106") },
    { room = dragonspire, 9, points("389,101 379,111") },
    { room = dragonspire, 19, points("401,168 420,168") },
    { room = dragonspire, 6, points("393,167 404,167") },
    { room = dragonspire, 19, points("390,209 403,196") },
    { room = dragonspire, 9, points("395,202 387,193") },
    { room = dragonspire, 19, points("342,197 355,209") },
    { room = dragonspire, 9, points("350,202 358,193") },
    { room = dragonspire, 19, points("326,168 344,168") },
    { room = dragonspire, 6, points("342,167 352,167") },
    { room = dragonspire, 21, points("294,125 314,125") },
    { room = dragonspire, 5, points("312,125 320,125") },
    { room = dragonspire, 7, points("333,103 333,87 303,87 303,108") },
}, {
    { "door", 268, 256, text = "Entrata" },
    { "door", 373, 222, text = "A sinistra", turn = true },
    rune(352, 84),
    rune(392, 99),
    rune(411, 168),
    rune(397, 203),
    rune(348, 203),
    rune(334, 168),
    rune(303, 126),
    { "door", 333, 96, text = "Porta" },
    { "stairs", 303, 95, text = "Emberseer" },
})

local rookery = drawing({ 246, 114, 180, 198 }, "stone", {
    { room = binding, 9, points("303,106 303,150") },
    { room = binding, 54, points("304,147 304,214") },
    { room = binding, 16, points("270,155 339,155") },
    { room = binding, 14, points("270,180 339,180") },
    { room = binding, 13, points("270,206 339,206") },
    { room = eggs, 12, points("305,211 305,224") },
    { room = eggs, 66, points("277,253 393,253") },
    { room = eggs, 10, points("305,282 305,318") },
    { room = eggs, 11, points("364,282 364,303") },
    { tint = "dark", over = true, 8, points("293,227 293,240") },
    { tint = "dark", over = true, 7, points("323,227 323,239") },
    { tint = "dark", over = true, 7, points("347,227 347,239") },
    { tint = "dark", over = true, 8, points("376,227 376,239") },
    { tint = "dark", over = true, 7, points("347,269 347,281") },
    { tint = "dark", over = true, 8, points("376,269 376,281") },
}, {
    { "stairs", 303, 126, text = "Entrata" },
    { 9816, 304, 178, text = "Emberseer" },
    { "egg", 333, 277, text = "", color = "danger", task = "eggs" },
    { "egg", 334, 238, text = "", color = "danger", task = "eggs" },
    { "egg", 362, 277, text = "Uova", color = "danger", task = "eggs" },
    { "watch", 318, 260, text = "Tavoletta", task = "tablet" },
    { "flame", 384, 254, text = "Father Flame", color = "fire" },
    { 10264, 357, 254, text = "Solakar" },
    { "stairs", 290, 270, text = "Sali" },
})

-- The top floor on two maps: the arena, then the furnace and the throne.
local top = {
    { room = blackhand, 18, points("300,258 300,284") },
    { room = blackhand, 13, points("283,285 283,220") },
    { room = blackhand, 11, points("277,225 393,225") },
    { room = blackhand, 12, points("387,224 387,240") },
    { room = blackhand, 12, points("304,184 304,224") },
    { room = blackhand, 12, points("365,184 365,224") },
    { room = blackhand, 35, points("283,170 398,170") },
    { room = stadium, 44, points("394,170 463,170") },
    { room = stadium, 9, points("425,152 425,125") },
    { room = stadium, 9, points("425,188 425,272") },
    { room = stadium, 20, points("413,238 438,238") },
    { room = stadium, 8, points("434,238 545,238") },
    { room = stadium, 24, points("477,238 499,238") },
    { room = stadium, 24, points("537,238 560,238") },
    { room = stadium, 7, points("488,210 488,232") },
    { room = stadium, 8, points("460,186 470,186") },
    { room = stadium, 42, points("487,122 487,216") },
    { room = stadium, 58, points("487,129 487,145") },
    { room = stadium, 58, points("487,196 487,214") },
    { room = stadium, 6, points("450,129 525,129") },
    { room = stadium, 6, points("450,213 520,213") },
    { room = stadium, 24, points("487,112 487,128") },
    { room = stadium, 23, points("455,104 518,104") },
    { room = stadium, 42, points("513,170 555,170") },
    { room = stadium, 8, points("548,188 548,230") },
    { room = furnace, 6, points("548,246 548,294") },
    { room = furnace, 27, points("511,304 572,304") },
    { room = furnace, 26, points("523,326 572,326") },
    { room = furnace, 13, points("498,287 498,322") },
    { room = furnace, 12, points("502,304 514,304") },
    { room = furnace, 22, points("569,312 594,312") },
    { room = furnace, 57, points("619,241 619,338") },
    { room = furnace, 34, points("645,244 645,186") },
    { room = furnace, 9, points("428,304 494,304") },
    { room = throne, 16, points("408,304 432,304") },
    { room = throne, 72, points("292,330 412,330") },
    { room = throne, 10, points("304,298 304,288") },
    { room = throne, 9, points("365,298 365,288") },
    { tint = "dark", over = true, 18, points("402,171 421,171") },
    { tint = "dark", over = true, 18, points("433,171 452,171") },
    { tint = "dark", over = true, 20, points("523,170 541,170") },
}
local arena = drawing({ 268, 84, 300, 212 }, "stone", top, {
    { "stairs", 298, 272, text = "Rookery" },
    { 10899, 320, 168, text = "Goraluk" },
    { 10509, 371, 168, text = "Jed" },
    { "arrow", 456, 186, text = "Salta" },
    { 10429, 487, 176, text = "Rend", with = 10339 },
    { 10339, 487, 134, text = "Gyth" },
    { "door", 488, 222, text = "Cancello" },
    { "door", 548, 268, text = "Furnace" },
})
local spire = drawing({ 286, 176, 382, 204 }, "stone", top, {
    { "door", 548, 276, text = "Arena" },
    { 10430, 642, 204, text = "The Beast" },
    { 16042, 632, 266, text = "Valthalak" },
    { 10363, 347, 332, text = "Drakkisath" },
})

-- WalkUpperBlackrockSpire.lua takes them from here.
addon.UpperBlackrockSpireMaps = { hall = hall, rookery = rookery, arena = arena, spire = spire }

add("upperBlackrockSpire", {
    about = "Per dieci giocatori. La porta è a sinistra, a metà della prima sala: basta che uno di voi abbia il Seal of Ascension.",
    order = { 9816, 10264, 10509, 10899, 10339, 10429, 10430, 16042, 10363 },
    parts = {
        {
            "1 · Dragonspire Hall",
            "A metà della prima sala prendete il passaggio a sinistra: chi ha il Seal of Ascension apre la porta.",
            "Uccidete gli orchi in ognuna delle stanze laterali: ogni stanza vuota spegne la sua runa.",
            "Spente tutte e sette, si apre la porta nell'angolo a nord-ovest.",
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
            "3 · Hall of Blackhand e arena",
            "Nella Hall of Blackhand tenete gli orchi contro il muro: le loro spinte fanno cadere fra le uova. Goraluk e il raro Jed sono facoltativi.",
            "Salite la rampa a est e saltate nell'arena tutti insieme: partono le ondate, 7 o 8, poi Rend arriva in sella a Gyth.",
            draw = arena,
        },
        {
            "4 · The Furnace e il trono",
            "Dal cancello sud dell'arena andate a sinistra, poi a destra fino alla Furnace. Da lì The Beast è a est, il trono a ovest.",
            "Uccidete prima The Beast: la sua sala e il corridoio liberi servono per Drakkisath.",
            draw = spire,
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
            tank = "Tieni le due guardie. Quando Drakkisath torna, giralo contro il muro.",
            damage = "Uccidi le due guardie, una alla volta. Poi Drakkisath, dai fianchi.",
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
