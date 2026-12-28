local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of Maraudon. Format in GuideSunkenTemple.lua. The maps are
-- schemes with the north at the top; WalkMaraudon.lua uses the same two.

local caves = {
    ground = "cave",
    height = 450,
    shapes = {
        -- The orange side: portal, cave to go around, Noxxion, Razorlash.
        { "wall", 0.72, 0.18, 90, 28, "fire", 0.4 },
        { "wall", 0.66, 0.22, 28, 50, "fire", 0.4 },
        { "corridor", 0.6, 0.38, 150, 112, "fire" },
        { "wall", 0.54, 0.21, 28, 60, "fire", 0.4 },
        { "area", 0.43, 0.16, 140, 116, "acid" },
        { "wall", 0.4, 0.31, 28, 100, "fire", 0.4 },
        { "wall", 0.29, 0.37, 130, 28, "fire", 0.4 },
        { "area", 0.17, 0.36, 90, 80, "fire" },
        { "wall", 0.2, 0.46, 28, 40, "fire", 0.4 },
        { "area", 0.33, 0.6, 210, 150, "acid" },
        -- The purple side: portal, high paths, the seat, then the falls.
        { "wall", 0.82, 0.71, 120, 28, "path" },
        { "wall", 0.72, 0.655, 28, 78, "path" },
        { "wall", 0.67, 0.6, 80, 28, "path" },
        { "wall", 0.62, 0.77, 28, 178, "path" },
        { "wall", 0.455, 0.935, 200, 28, "path" },
        { "wall", 0.29, 0.86, 28, 95, "path" },
        { "area", 0.47, 0.86, 120, 100, "stone" },
        -- Below the jump.
        { "area", 0.075, 0.72, 76, 100, "stone" },
        { "wall", 0.075, 0.87, 28, 80, "path" },
    },
    tokens = {
        { "door", 0.78, 0.17, text = "Arancione", color = "fire" },
        { 13282, 0.42, 0.12, text = "Noxxion" },
        { 12258, 0.16, 0.34, text = "Razorlash" },
        { 12237, 0.36, 0.57, text = "Meshlok" },
        { "door", 0.92, 0.7, text = "Viola" },
        { 12236, 0.47, 0.82, text = "Vyletongue" },
        { 12225, 0.075, 0.7, text = "Celebras" },
        { "arrow", 0.075, 0.91, text = "In fondo" },
    },
}

-- The way to Gizlock passes over the others in the game: here it goes around.
local falls = {
    ground = "water",
    height = 440,
    shapes = {
        { "area", 0.16, 0.26, 130, 150, "water" },
        { "wall", 0.2, 0.46, 28, 60, "path" },
        { "wall", 0.4, 0.5, 240, 28, "path" },
        { "wall", 0.36, 0.29, 28, 190, "path" },
        { "wall", 0.62, 0.1, 300, 28, "path" },
        { "wall", 0.88, 0.22, 28, 130, "path" },
        { "area", 0.88, 0.4, 90, 90, "stone" },
        { "wall", 0.6, 0.55, 28, 250, "path" },
        { "area", 0.6, 0.27, 90, 90, "stone" },
        { "area", 0.42, 0.86, 280, 116, "water" },
        { "wall", 0.42, 0.8, 216, 24, "path" },
        { "area", 0.15, 0.8, 120, 110, "stone" },
    },
    tokens = {
        { "arrow", 0.1, 0.1, text = "Arrivo" },
        { "stairs", 0.3, 0.49, text = "Rampa 1" },
        { "stairs", 0.47, 0.49, text = "Rampa 2" },
        { 13601, 0.88, 0.38, text = "Gizlock" },
        { 12203, 0.6, 0.25, text = "Landslide" },
        { 12201, 0.15, 0.78, text = "Theradras" },
        { 13596, 0.44, 0.9, text = "Rotgrip" },
    },
}

-- Before the walks are read.
addon.MaraudonMaps = { caves = caves, falls = falls }

add("maraudon", {
    about = "Grotte grandi con due ingressi e una terza strada più breve. Il giro completo è lungo: con lo Scepter of Celebras si arriva direttamente alla parte finale. Seguimi, dentro il dungeon, vi chiede da che parte siete entrati.",
    order = { 13282, 12258, 12236, 12237, 12225, 13601, 12203, 12201, 13596 },
    parts = {
        {
            "1 · I due lati",
            "Superate le grotte esterne la strada si divide: a destra i cristalli arancioni, per Noxxion; a sinistra quelli viola, per Vyletongue.",
            "Lato arancione: girate attorno alla grande grotta, poi la pozza di Noxxion a nord e Razorlash in fondo a ovest.",
            "Lato viola: restate in alto, senza scendere le rampe, fino a Vyletongue Seat.",
            "I due lati si uniscono alle Poison Falls. Lì gira Meshlok, raro. Dal bordo a sud-ovest si salta giù, da Celebras.",
            "Il salto è senza ritorno: prima finite l'altro lato, se vi serve.",
            "Morto Celebras fate la sua missione: lo Scepter of Celebras vi risparmia tutto questo la prossima volta.",
            draw = caves,
        },
        {
            "2 · Earth Song Falls",
            "Dopo Celebras si salta dalla cascata. Con lo scettro si arriva direttamente qui.",
            "Dalla grotta di fronte salite la prima rampa. Da lì una strada scende a nord-est da Gizlock.",
            "La seconda rampa porta al ponte: a destra Landslide, nel punto più alto, a sinistra Princess Theradras.",
            "Rotgrip nuota sotto il ponte della principessa: morta lei, saltate in acqua. Prima uccidete le idre.",
            "Da Rotgrip si arriva a Gizlock anche a nuoto: la pozza di fronte alla principessa, poi la rampa.",
            draw = falls,
        },
    },
    tips = {
        "Se vuoi solo la parte finale usa lo scettro e salta la prima metà.",
        "Attento alle spinte: in fondo un volo ti porta in mezzo ad altri nemici.",
    },
    mobs = {
        {
            "Putridus Shadowstalker",
            "watch",
            "Pattuglia invisibile nella Wicked Grotto: avanza piano.",
            "Ability_Stealth",
        },
        { "Deeprot Tangler", "dispel", "Blocca con le radici.", 12747 },
        {
            "Subterranean Diemetradon",
            "range",
            "Zittisce ad area: maghi lontani. Arrivano sempre in gruppo.",
            "Ability_Hunter_Pet_Crocolisk",
        },
        {
            "Theradrim Guardian",
            "kill",
            "Alla morte si divide in schegge: colpiscile insieme.",
            "Spell_Nature_EarthElemental_Totem",
        },
        { "Primordial Behemoth", "tank", "Colpisce fortissimo: uno alla volta.", "INV_Misc_MonsterClaw_03" },
    },
    bosses = {
        [13282] = {
            "Si divide in piccole copie, poi si ricompone. Uccidi le copie e ricomincia.",
            "adds",
            { 21687, "Toxic Volley", "dispel", "Veleno su tutto il gruppo." },
            { 18072, "Uppercut", "tank", "Lancia via il tank: portalo fuori dalla pozza." },
        },
        [12258] = {
            "Facoltativo. Tank davanti, gli altri dietro o molto lontani.",
            "cleave",
            { 15284, "Cleave", "face", "Davanti resta solo il tank." },
            { 15976, "Puncture", "heal", "Ferita che dura 10 secondi." },
        },
        [12236] = {
            "Restate tutti addosso al tank: così non può usare l'arco. Le guardie dopo.",
            "stack",
            { 14443, "Multi-Shot", "stack", "Non lo usa se siete tutti vicini." },
            { 1953, "Blink", "move", "Si sposta: raggiungetelo subito tutti insieme." },
            { 7964, "Smoke Bomb", "heal", "Stordisce chi è vicino." },
        },
        [12237] = {
            "Raro. Tank lontano dal gruppo, a distanza state larghi.",
            "range",
            { 15501, "Earth Shock", "watch", "Interrompe i maghi." },
            { 11876, "War Stomp", "range", "Stordisce chi è vicino." },
        },
        [12225] = {
            "Evoca alberi di continuo: uccidi prima lui.",
            "interrupt",
            { 9739, "Wrath", "interrupt", "Interrompi i lanci." },
            { 12747, "Entangling Roots", "dispel", "Blocca un giocatore." },
            { 21793, "Twisted Tranquility", "move", "Allontanati finché dura." },
            { 6913, "Force of Nature", "tank", "Il tank tiene gli alberi, voi colpite il boss." },
        },
        [12203] = {
            "Tank spalle al muro, gli altri lontani. Le schegge spariscono quando muore.",
            "wall",
            { 10101, "Knock Away", "tank", "Contro il muro non voli via." },
            { 5568, "Trample", "range", "Danno a chi è vicino." },
            {
                0,
                "Theradrim Shardling",
                "watch",
                "Non perdere tempo sulle schegge.",
                "Spell_Nature_EarthElemental_Totem",
            },
        },
        [13601] = {
            "Giralo di spalle e restate tutti vicini: usa meno bombe.",
            "cleave",
            { 13183, "Goblin Dragon Gun", "face", "Fiamme davanti a lui: solo il tank." },
            { 8858, "Bomb", "stack", "Le lancia a chi è lontano." },
        },
        [13596] = {
            "Un coccodrillo che colpisce fortissimo. Lascia al tank il primo colpo.",
            "simple",
            { 16495, "Fatal Bite", "heal", "Morso pesante: tank a vita alta." },
            { 15976, "Puncture", "heal", "Ferita che dura 10 secondi." },
            steps = {
                "Uccidete le idre nella vasca, una alla volta.",
                "Tiratelo da lontano e portatelo in superficie: sott'acqua si rischia di finire il fiato.",
                "Il tank usa una difesa quando la vita scende dopo Fatal Bite.",
            },
        },
        [12201] = {
            "Boss finale. Combattete in fondo alla grotta, a distanza state al massimo.",
            "range",
            {
                21869,
                "Repulsive Gaze",
                "watch",
                "Fa scappare: usate Tremor Totem, Fear Ward o Berserker Rage.",
            },
            { 21868, "Dust Field", "range", "Danno a chi le sta attorno." },
            { 9483, "Boulder", "heal", "Masso su chi è lontano." },
            steps = {
                "Il tank la porta in fondo alla piattaforma, contro la parete.",
                "Curatori e distanza alla massima portata: Dust Field non li raggiunge.",
                "Durante Dust Field la mischia viene spinta via: aspettate e tornate insieme.",
                "Chi può toglie la paura al tank per primo.",
            },
            mistakes = { "Combattere vicino al bordo: la spinta vi butta di sotto." },
            draw = {
                ground = "cave",
                height = 210,
                shapes = {
                    { "wall", 0.05, 0.42, 14, 150, "gold" },
                    { "ring", 0.26, 0.42, 170, 170, "danger" },
                },
                tokens = {
                    { "tank", 0.13, 0.4, "totem" },
                    { "melee", 0.39, 0.4 },
                    { "healer", 0.66, 0.2 },
                    { "ranged", 0.8, 0.6 },
                    { "ranged", 0.6, 0.64 },
                },
                boss = 0.26,
                bossY = 0.4,
            },
        },
    },
})
