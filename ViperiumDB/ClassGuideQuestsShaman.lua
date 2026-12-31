local _, addon = ...
-- The class quests of the Shaman (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuideContent.wanted(7) then
    return
end

-- The first quest of the two chains at Prate Cloudseer: the trainers give it.
local airStep = {
    { 1531, 1532, 96136 },
    "Call of Air",
    "Prendi la missione dall'istruttore (Searn a Orgrimmar, Xanis a Thunder Bluff) e raggiungi Prate Cloudseer, "
        .. "in una grotta sulla parete nord di Thousand Needles. Basta parlarle.",
    warn = "Da sotto la grotta non si vede: cerca il sentiero stretto che sale sulla parete, a est di Freewind Post.",
}
local airStepSkyborne = {
    { 96136, 1531, 1532 },
    "Call of Air",
    "Prendi la missione da Alaana Stormwalker, a Skywatcher Plateau in Mulgore, e raggiungi Prate Cloudseer, "
        .. "in una grotta sulla parete nord di Thousand Needles. Basta parlarle.",
    warn = "Da sotto la grotta non si vede: cerca il sentiero stretto che sale sulla parete, a est di Freewind Post.",
}
local tempestSteps = {
    {
        79360,
        "Elemental Aid",
        "Prate ti manda a Razorfen Kraul: uccidi Charlga Razorflank, l'ultimo boss, e prendi il suo biglietto. "
            .. "Portalo a Rau Cliffrunner, a Freewind Post.",
        items = { { 274463, 1 } },
        pins = { { 1441, 53.5, 42.7, "Prate Cloudseer dà la missione" } },
        group = "dungeon",
        dungeon = "razorfenKraul",
        boss = 4421,
        warn = "Il biglietto cade solo se hai già la missione: prendila prima di entrare.",
    },
    {
        79364,
        "Eyes on the Sky",
        "Rau ti rimanda da Prate Cloudseer, nella grotta. È solo un dialogo.",
        pins = {
            { 1441, 46.1, 51.7, "Rau Cliffrunner" },
            { 1441, 53.5, 42.7, "Prate Cloudseer" },
        },
    },
    {
        79361,
        "Storm, Earth, and Fire",
        "Raccogli 5 totem di ogni tipo: acqua dai murloc di Dustwallow, terra dai Lost One di Swamp of Sorrows, "
            .. "aria dai centauri di Desolace, fuoco dagli ogre delle Badlands. Poi torna da Prate.",
        items = { { 274046, 5 }, { 274045, 5 }, { 274047, 5 }, { 274044, 5 } },
        pins = {
            { 1445, 57, 21.8, "Acqua: murloc Mirefin, livello 35-37" },
            { 1435, 55.6, 25, "Terra: Lost One, livello 34-37" },
            { 1443, 36.4, 61.2, "Aria: centauri Maraudine, livello 36-38" },
            { 1418, 64.4, 23.9, "Fuoco: ogre Dustbelcher, livello 36-39" },
            { 1441, 53.5, 42.7, "Prate Cloudseer" },
        },
        warn = "Lascia stare chi lancia magie (Oracle, Windchaser, Seer): fa molto più male e gli altri bastano.",
    },
    {
        79366,
        "Heed My Call",
        "Interrompi il rituale dei quilboar alle pozze di vapore, a ovest di Freewind Post, e porta l'occhio a Rau.",
        parts = {
            {
                "Usa i Corrupted Totems nel cerchio blu, sul lato sud delle pozze.",
                first = "Allontana gli elementali vicini.",
                where = "Solo sul cerchio blu a terra: nel resto delle pozze non funziona.",
                sign = "parte la prima ondata di elementali.",
            },
            {
                "Arrivano quattro ondate di elementali: allontanati e lasciale sparire.",
                where = "Basta uscire dal cerchio, restando in vista: le ondate spariscono in circa un minuto.",
            },
            "Arrivano un quilboar d'élite e Ravaging Tempest, livello 40. In due: uno tiene il quilboar, l'altro la tempesta.",
            {
                "Uccidi Ravaging Tempest e prendi l'Eye of the Tempest.",
                where = "Vicino al cerchio: se la porti lontano può non lasciare nulla.",
                sign = "l'Eye of the Tempest è nelle borse.",
            },
        },
        items = { { 212792, 1 } },
        pins = {
            { 1441, 53.5, 42.7, "Prate Cloudseer dà la missione" },
            { 1441, 36.6, 39.1, "Cerchio del rituale" },
        },
        group = "help",
        warn = "Ti respingono indietro e fanno danno attorno a loro: combatti lontano dai bordi. "
            .. "Se fallisci, i totem si riusano dopo 10 minuti.",
    },
    {
        79442,
        "The Tempest's Weapons",
        "Porta l'occhio a Bath'rah the Windwatcher, sulle montagne di Alterac, a nord-est di Tarren Mill: "
            .. "segui il fiume verso nord. Scegli l'arma della tua build.",
    },
}

local function after(first)
    local steps = { first }
    for index, step in ipairs(tempestSteps) do
        steps[index + 1] = step
    end
    return steps
end

addon.ClassGuideContent.addQuests(7, {
    names = {
        [3599] = "Searing Totem",
        [5394] = "Healing Stream Totem",
        [8071] = "Stoneskin Totem",
        [2645] = "Ghost Wolf",
        [8024] = "Flametongue Weapon",
        [8042] = "Earth Shock",
        [8050] = "Flame Shock",
    },
    chains = {
        {
            id = "earth",
            name = "{Totem della terra|Earth Totem}",
            level = 4,
            group = "alone",
            icon = { spell = 8071 },
            about = "Il primo dei quattro totem: senza Earth Totem in borsa non puoi usare nessun totem di terra. "
                .. "Bastano pochi minuti, falla appena puoi.",
            rewards = {
                { item = 5175, "Serve per lanciare tutti i totem di terra. Non buttarlo mai." },
                { spell = 8071, "Il primo totem: riduce i danni fisici al gruppo." },
            },
            tips = {
                "Bevi l'Earth Sapta solo accanto alla roccia: altrove non succede nulla e l'elementale non si vede.",
            },
            paths = {
                {
                    races = { 2, 8 },
                    steps = {
                        {
                            1516,
                            "Call of Earth",
                            "Uccidi i Felstalker nella grotta della Burning Blade, a nord della valle, "
                                .. "finché hai 2 zoccoli.",
                            items = { { 6640, 2 } },
                            warn = "La grotta è stretta e piena di nemici: avanza uno alla volta.",
                        },
                        {
                            1517,
                            "Call of Earth",
                            "Prendi il sentiero nascosto a sud del campo fino a Spirit Rock. Lì bevi l'Earth Sapta, "
                                .. "uccidi l'elementale ostile e parla con quello amico che appare.",
                            first = "L'Earth Sapta bevuta: il suo effetto dura circa 20 minuti "
                                .. "e senza non vedi gli elementali.",
                            where = "Solo a Spirit Rock. Se l'hai bevuta prima di arrivare, raggiungilo finché dura.",
                            sign = "l'elementale amico ti parla: è il dialogo che completa la missione.",
                            items = { { 6635, 1 } },
                            pins = {
                                { 1411, 41, 73, "Inizio del sentiero nascosto" },
                                { 1411, 44, 76.2, "Spirit Rock" },
                            },
                            lost = "Finita o persa l'Earth Sapta? Canaga Earthcaller te ne dà un'altra.",
                        },
                        {
                            1518,
                            "Call of Earth",
                            "Torna da Canaga Earthcaller con il quarzo e ricevi il totem.",
                            items = { { 6656, 1 } },
                        },
                    },
                },
                {
                    races = { 6 },
                    steps = {
                        {
                            1519,
                            "Call of Earth",
                            "Uccidi i Bristleback Shaman nella gola a est di Camp Narache, finché hai 2 unguenti.",
                            items = { { 6634, 2 } },
                            warn = "Lanciano fulmini da lontano: vai loro addosso e affrontane uno alla volta.",
                        },
                        {
                            1520,
                            "Call of Earth",
                            "Raggiungi Kodo Rock, a sud-est del campo. Lì bevi l'Earth Sapta, uccidi l'elementale ostile "
                                .. "e parla con quello amico che appare.",
                            first = "L'Earth Sapta bevuta: il suo effetto dura circa 20 minuti "
                                .. "e senza non vedi gli elementali.",
                            where = "Solo a Kodo Rock. Se l'hai bevuta prima di arrivare, raggiungilo finché dura.",
                            sign = "l'elementale amico ti parla: è il dialogo che completa la missione.",
                            items = { { 6635, 1 } },
                            pins = { { 1412, 52, 80.4, "Kodo Rock" } },
                            lost = "Finita o persa l'Earth Sapta? Seer Ravenfeather te ne dà un'altra.",
                        },
                        {
                            1521,
                            "Call of Earth",
                            "Torna da Seer Ravenfeather con il quarzo e ricevi il totem.",
                            items = { { 6656, 1 } },
                        },
                    },
                },
                {
                    races = { 34 },
                    steps = {
                        {
                            92466,
                            "Call of Earth",
                            "Uccidi gli Al'Aketh Convert attorno a Thendal Grove, finché trovi un Signet of Akir.",
                            items = { { 251924, 1 } },
                        },
                        {
                            92467,
                            "Call of Earth",
                            "Vai a est, al Rise of Spirits. Lì bevi l'Earth Sapta, uccidi l'elementale ostile "
                                .. "e parla con quello amico che appare.",
                            first = "L'Earth Sapta bevuta: il suo effetto dura circa 20 minuti "
                                .. "e senza non vedi gli elementali.",
                            where = "Solo a Rise of Spirits. Se l'hai bevuta prima di arrivare, raggiungilo finché dura.",
                            sign = "l'elementale amico ti parla: è il dialogo che completa la missione.",
                            items = { { 6635, 1 } },
                            pins = { { 2521, 49.7, 23.8, "Rise of Spirits" } },
                        },
                        {
                            92468,
                            "Call of Earth",
                            "Torna da Windshaper Boro con il quarzo e ricevi il totem.",
                            items = { { 6656, 1 } },
                        },
                    },
                },
            },
        },
        {
            id = "fire",
            name = "{Totem del fuoco|Fire Totem}",
            level = 10,
            group = "alone",
            icon = { spell = 3599 },
            about = "Dà Fire Totem, che serve per tutti i totem di fuoco, e il primo totem che attacca automaticamente. "
                .. "Falla appena arrivi al 10: cambia il modo di salire di livello.",
            rewards = {
                { item = 5176, "Serve per lanciare tutti i totem di fuoco. Non buttarlo mai." },
                { spell = 3599, "Un totem che colpisce automaticamente i nemici vicini." },
                { item = 263412, "Reliquia: Flame Shock e Lightning Bolt costano 5 mana in meno." },
            },
            paths = {
                {
                    races = { 2, 6, 8 },
                    steps = {
                        {
                            { 1522, 1523, 2983, 2984 },
                            "Call of Fire",
                            "Prendi la missione da un istruttore: Swart a Razor Hill, Narm a Bloodhoof, Searn a Orgrimmar o "
                                .. "Xanis a Thunder Bluff. Ti manda da Kranal Fiss, nelle Barrens del nord.",
                            warn = "Ne basta una: è la stessa lettera. Puoi anche andare direttamente da Kranal Fiss.",
                        },
                        {
                            1524,
                            "Call of Fire",
                            "Porta la torcia a Telf Joolam, in cima al monte sul fiume Southfury, a Durotar. "
                                .. "Dal ponte delle Barrens scendi verso sud lungo la riva est, fino alla pietra scura con i simboli.",
                            items = { { 6653, 1 } },
                            pins = { { 1411, 36, 57, "Inizio del sentiero nascosto" } },
                            warn = "Il sentiero è stretto e ha uno strapiombo: nei punti peggiori cammina, non correre.",
                        },
                        {
                            1525,
                            "Call of Fire",
                            "Procurati i due ingredienti per la Fire Sapta e riportali a Telf Joolam. Puoi farli in qualsiasi ordine.",
                            parts = {
                                "Fire Tar: nelle Barrens del nord, dai quilboar Razormane che lanciano magie.",
                                "Reagent Pouch: nel nord di Durotar, dai Burning Blade Cultist.",
                            },
                            items = { { 5026, 1 }, { 6652, 1 } },
                            pins = {
                                { 1413, 54.4, 24.6, "Fire Tar: quilboar Razormane" },
                                { 1411, 52.7, 25.4, "Reagent Pouch: Burning Blade Cultist" },
                            },
                            warn = "I cultisti sono all'aperto, a nord-est dell'ingresso della grotta: non serve entrare.",
                        },
                        {
                            1526,
                            "Call of Fire",
                            "Affronta l'elementale di fuoco in cima al monte e accendi la torcia.",
                            parts = {
                                {
                                    "Bevi la Fire Sapta alla grande pietra vicino a Telf Joolam.",
                                    where = "Solo alla grande pietra grigia vicino a Telf Joolam: in cima non si può bere.",
                                    sign = "l'effetto della Fire Sapta è attivo e in cima vedi gli elementali.",
                                },
                                {
                                    "Sali subito in cima e uccidi l'elementale ostile, livello 12. Gli altri non attaccano.",
                                    first = "L'effetto della Fire Sapta ancora attivo.",
                                    sign = "hai Glowing Ember nelle borse.",
                                },
                                {
                                    "Prendi la brace e usa il braciere dietro di lui.",
                                    first = "Glowing Ember nelle borse.",
                                    where = "Solo il braciere in cima al monte.",
                                    sign = "la fiamma si accende e ricevi Torch of the Eternal Flame.",
                                },
                            },
                            items = { { 6636, 1 }, { 6655, 1 } },
                            pins = { { 1411, 38.7, 58.3, "Elementale di fuoco" } },
                            warn = "Il fuoco non gli fa quasi nulla: usa Earth Shock e uccidilo in fretta. "
                                .. "Più dura lo scontro, più diventa forte.",
                            spells = { 8042 },
                            lost = "Finita o persa la Fire Sapta? Telf Joolam te ne dà un'altra.",
                        },
                        {
                            1527,
                            "Call of Fire",
                            "Riporta la torcia accesa a Kranal Fiss, nelle Barrens, e ricevi il totem.",
                            items = { { 6654, 1 } },
                        },
                    },
                },
                {
                    races = { 34 },
                    steps = {
                        {
                            98517,
                            "Call of Fire",
                            "Sei già lontano da Zephras? L'istruttore dell'{Orda|Horde} ti rimanda sull'isola: la nave volante parte da "
                                .. "Skywatcher Plateau, a nord-ovest di Thunder Bluff.",
                            warn = "Se sei ancora sull'isola saltala: prendi la prossima da Aarnor o da Sessaria.",
                        },
                        {
                            97243,
                            "Call of Fire",
                            "Prendi la torcia da Sessaria Skystride a Valanaar o da Aarnor Galestrike a Shen'dar, e portala a "
                                .. "Olariaan Swiftburn, nelle Gustberry Lowlands.",
                            items = { { 6653, 1 } },
                            pins = { { 2521, 43.5, 44.9, "Aarnor Galestrike" } },
                        },
                        {
                            97244,
                            "Call of Fire",
                            "Uccidi Skypriest Faladiel nella fattoria a sud del santuario di Akir e prendi il suo cuore.",
                            items = { { 277267, 1 } },
                            pins = { { 2521, 64.4, 63.7, "Skypriest Faladiel" } },
                        },
                        {
                            97245,
                            "Call of Fire",
                            "Sali sulla collina vicino all'Anchor Pylon, negli Shen'dar Highlands, e bussa al ceppo. "
                                .. "Esce Kuramaa: uccidilo e riporta la sua maschera.",
                            items = { { 277269, 1 } },
                            pins = { { 2521, 42.4, 68.8, "{Ceppo di Kuramaa|Kuramaa's Stump}" } },
                            spells = { 8050, 8024 },
                            warn = "Solo il fuoco gli fa davvero male: prima impara Flame Shock e Flametongue Weapon dall'istruttore.",
                        },
                        {
                            97257,
                            "Call of Fire",
                            "Porta il fuoco del rituale fino a Valanaar prima che si spenga.",
                            parts = {
                                {
                                    "Aspetta che Olariaan inizi il rituale e, quando il fuoco si accende, usa la torcia per prenderlo.",
                                    where = "Resta accanto a Olariaan, al Brazier of Offering.",
                                    sign = "la torcia è accesa: Torch of Eternal Flame è nelle borse.",
                                },
                                {
                                    "Corri a Valanaar e accendi il braciere accanto all'istruttrice.",
                                    first = "La torcia accesa nelle borse.",
                                    where = "Solo il braciere vicino a Sessaria, a Valanaar. La pietra "
                                        .. "del ritorno non spegne la fiamma.",
                                    sign = "il braciere si accende.",
                                },
                                {
                                    "Parla subito con Sessaria e ritira il totem.",
                                    first = "Il braciere acceso e due posti liberi in borsa.",
                                    sign = "ricevi il totem: solo allora il tempo si ferma.",
                                },
                            },
                            items = { { 277329, 1 } },
                            pins = {
                                { 2521, 51.2, 85.9, "Rituale di Olariaan" },
                                { 2521, 58.4, 78.8, "Braciere di Valanaar" },
                            },
                            warn = "Hai pochi minuti e il tempo corre fino alla consegna: libera prima due posti in borsa. "
                                .. "Se hai {la pietra del ritorno|la Hearthstone} a Valanaar, usala.",
                        },
                    },
                },
            },
        },
        {
            id = "water",
            name = "{Totem dell'acqua|Water Totem}",
            level = 20,
            group = "alone",
            icon = { spell = 5394 },
            about = "La più lunga: Barrens, Hillsbrad, Ashenvale e Silverpine. Dà Water Totem, che serve per tutti i totem "
                .. "d'acqua, cure e mana compresi. Iniziala al 20 e falla a pezzi, quando passi da quelle zone.",
            rewards = {
                { item = 5177, "Serve per lanciare tutti i totem d'acqua. Non buttarlo mai." },
                { spell = 5394, "Un totem che cura poco alla volta tutto il gruppo." },
            },
            tips = {
                "Se ad Ashenvale muori spesso, aspetta il 22 o 23: gli elementali del lago arrivano a quel livello.",
                "Impara Ghost Wolf dall'istruttore prima di partire: accorcia molto i viaggi.",
                "Prima di partire per Tarren Mill lascia {la pietra del ritorno|la Hearthstone} nelle Barrens: ci torni più volte.",
            },
            steps = {
                {
                    { 1528, 1529, 2985, 2986 },
                    "Call of Water",
                    "Prendi la missione da un istruttore: Swart a Razor Hill, Narm a Bloodhoof, Searn a Orgrimmar o Xanis a "
                        .. "Thunder Bluff. Ti manda da Islen Waterseer, sulla costa a sud di Ratchet.",
                    warn = "Ne basta una: è la stessa lettera. Puoi anche andare direttamente da Islen Waterseer.",
                },
                {
                    1530,
                    "Call of Water",
                    "Raggiungi Brine, nella capanna sopra la pozza dei quilboar, nel sud delle Barrens.",
                },
                {
                    1535,
                    "Call of Water",
                    "Scendi alla pozza sotto la capanna, riempi l'otre marrone e risali da Brine.",
                    where = "Solo stando dentro la pozza: se il gioco dice che serve la "
                        .. "pozza dei quilboar, avanza ancora.",
                    sign = "l'otre diventa Filled Brown Waterskin.",
                    items = { { 7769, 1 } },
                    pins = { { 1413, 44.3, 76.8, "Pozza dei quilboar" } },
                    warn = "Attorno alla pozza ci sono quilboar di livello 23-24: libera la riva prima di riempire.",
                },
                {
                    1536,
                    "Call of Water",
                    "Riempi l'otre rosso al pozzo al centro di Tarren Mill, in Hillsbrad, e torna da Brine. "
                        .. "Con lo zeppelin arrivi a Undercity, poi scendi per Silverpine.",
                    where = "Solo attaccato al pozzo: fai clic destro sull'otre dalle borse.",
                    sign = "l'otre diventa Filled Red Waterskin.",
                    items = { { 7771, 1 } },
                    pins = { { 1424, 62.2, 20.8, "Pozzo di Tarren Mill" } },
                    warn = "Prendi il percorso di volo di Tarren Mill mentre sei lì: Bath'rah, al 40 e al 50, è vicino.",
                },
                {
                    1534,
                    "Call of Water",
                    "Riempi l'otre blu alla fontana delle Ruins of Stardust, sull'isoletta del lago a sud di Astranaar, "
                        .. "in Ashenvale. Poi torna da Brine.",
                    where = "Solo attaccato alla fontana, al centro dell'isoletta: fai "
                        .. "clic destro sull'otre dalle borse.",
                    sign = "l'otre diventa Filled Blue Waterskin.",
                    items = { { 7770, 1 } },
                    pins = { { 1440, 33.6, 67.5, "Fontana delle Ruins of Stardust" } },
                    warn = "Gli elementali attorno al lago ti bloccano con le radici: attirane uno alla volta e arriva "
                        .. "attaccato alla fontana prima di usare l'otre.",
                },
                {
                    220,
                    "Call of Water",
                    "Porta la fiala d'acqua pura a Islen Waterseer. Ti dà le gocce e la Water Sapta.",
                    items = { { 7810, 1 } },
                },
                {
                    63,
                    "Call of Water",
                    "Purifica il santuario sulla costa di Silverpine, a ovest del Sepulcher.",
                    parts = {
                        {
                            "Bevi la Water Sapta accanto alla pietra del santuario.",
                            first = "La missione nel diario e le gocce d'acqua pura nelle borse.",
                            where = "Solo accanto alla pietra del santuario: altrove non si può bere.",
                            sign = "compaiono gli elementali d'acqua.",
                        },
                        {
                            "Uccidi l'elementale corrotto, livello 22, e prendi i bracciali.",
                            first = "L'effetto della Water Sapta attivo.",
                            sign = "i bracciali sono nelle borse.",
                        },
                        {
                            "Usa il braciere: ci metti i bracciali e le gocce d'acqua pura.",
                            first = "Bracciali e gocce nelle borse.",
                            where = "Solo il braciere del santuario.",
                            sign = "il braciere si accende ed entro una decina di secondi appare l'elementale buono.",
                        },
                    },
                    lost = "Finita o persa la Water Sapta? Islen Waterseer te ne dà un'altra. "
                        .. "Se invece ti sfugge l'elementale buono, portane una a Tiev Mordune, lì accanto.",
                    items = { { 6637, 1 }, { 7811, 1 }, { 7812, 1 } },
                    pins = {
                        { 1421, 38.8, 44.3, "Elementale corrotto" },
                        { 1421, 37.3, 44.2, "Tiev Mordune" },
                    },
                    warn = "Solo uno degli elementali si può attaccare: trovalo con il tasto Tab. "
                        .. "Non farla in raid: i bracciali potrebbero non cadere.",
                },
                {
                    100,
                    "Call of Water",
                    "Aspetta qualche secondo: nella pozza accanto al braciere appare l'elementale buono. Parla con lui.",
                    first = "Il braciere già usato, con bracciali e gocce.",
                    where = "Resta accanto al braciere.",
                    sign = "l'elementale buono ti parla e il diario segna il passo completato.",
                    warn = "Se un altro {sciamano|Shaman} l'ha appena fatto, può volerci qualche minuto prima che riappaia.",
                },
                {
                    96,
                    "Call of Water",
                    "Torna da Islen Waterseer, nelle Barrens, con il frammento e ricevi il totem.",
                    items = { { 7813, 1 } },
                },
            },
        },
        {
            id = "air",
            name = "{Totem dell'aria|Air Totem}",
            level = 30,
            group = "alone",
            icon = { item = 5178 },
            about = "L'ultimo totem e il più semplice: basta raggiungere Prate Cloudseer e parlarle. "
                .. "Falla appena arrivi al 30: senza Air Totem niente Windfury e niente Grounding.",
            rewards = {
                { item = 5178, "Serve per lanciare tutti i totem d'aria. Non buttarlo mai." },
            },
            tips = {
                "Alla consegna ricevi per un'ora un effetto che ti fa correre più veloce: usalo per i prossimi viaggi.",
                "Prate ha subito un'altra missione: è l'inizio delle Armi della tempesta.",
            },
            paths = {
                { races = { 2, 6, 8 }, steps = { airStep } },
                { races = { 34 }, steps = { airStepSkyborne } },
            },
        },
        {
            id = "tempest",
            name = "Armi della tempesta",
            level = 30,
            group = "dungeon",
            icon = { item = 280604 },
            about = "Nuova di Forever: un'arma per la tua build, uno scudo e la runa di Maelstrom Weapon. Si prende al 30, "
                .. "ma i nemici sono di livello 34-40: in due o tre dal 32, da solo dal 37.",
            rewards = {
                {
                    item = 280604,
                    "Enhancement: mazza a due mani, {forza|Strength} e 10% di danno in più a Stormstrike.",
                    choice = true,
                },
                {
                    item = 280607,
                    "Elemental: danno magico e 1% di {critico|Crit} in più a Lightning Bolt.",
                    choice = true,
                },
                {
                    item = 280605,
                    "Restoration: cure più forti e 2% di {critico|Crit} in più a Healing Wave.",
                    choice = true,
                },
                {
                    item = 280696,
                    "Scudo con {tempra|Stamina}, {intelletto|Intellect} e mana: lo ricevi insieme all'arma.",
                },
                { item = 213086, "Insegna Maelstrom Weapon: i colpi in mischia accelerano Lightning Bolt." },
            },
            tips = {
                "Prima della consegna impara a usare l'arma che scegli: mazze a due mani o armi da pugno.",
                "Fatti accompagnare da un altro {sciamano|Shaman} della gilda: la missione serve a tutti e due.",
            },
            paths = {
                { races = { 2, 6, 8 }, steps = after(airStep) },
                { races = { 34 }, steps = after(airStepSkyborne) },
            },
        },
        {
            id = "voodoo",
            name = "Spirito dell'acqua",
            level = 50,
            group = "dungeon",
            icon = { item = 20503 },
            about = "Dà tre oggetti da livello 52, tutti insieme: il migliore è il {monile|Trinket}, utile a chi cura fino al 60. "
                .. "Prepara i primi due passi prima di cercare un gruppo per Sunken Temple.",
            rewards = {
                { item = 20503, "{Monile|Trinket}: un Mana Spring Totem in più per il gruppo." },
                { item = 20556, "Bastone: danno magico e cure, più {critico|Crit} e {impatto|Hit}." },
                { item = 20369, "Guanti di maglia: {critico|Crit} e un po' di tutto." },
            },
            bring = {
                { item = 7069, count = 1, "Casa d'aste, o elementali d'aria di Arathi." },
                { item = 7068, count = 1, "Casa d'aste, o elementali di fuoco di Arathi." },
                { item = 7067, count = 1, "Casa d'aste, o elementali di terra di Arathi." },
                { item = 7070, count = 1, "Casa d'aste, o elementali d'acqua di Arathi." },
            },
            tips = {
                "Il totem del {monile|Trinket} occupa il posto del totem d'acqua: non lanciarne un altro finché è attivo.",
            },
            steps = {
                {
                    { 8410, 8411 },
                    "Elemental Mastery",
                    "Porta un'aria, un fuoco, una terra e un'acqua elementale a Bath'rah the Windwatcher, sulle montagne di "
                        .. "Alterac. La missione la dà l'istruttore, oppure Bath'rah stesso.",
                    items = { { 7069, 1 }, { 7068, 1 }, { 7067, 1 }, { 7070, 1 } },
                    pins = {
                        { 1417, 52, 50, "Aria: Thundering Exile, livello 38-39" },
                        { 1417, 25.6, 28.5, "Fuoco: Burning Exile, livello 38-39" },
                        { 1417, 36.6, 60.8, "Terra: Rumbling Exile, livello 38-39" },
                        { 1417, 67.4, 28.5, "Acqua: Cresting Exile, livello 38-39" },
                    },
                    warn = "Alla casa d'aste costano poco: comprali prima di partire e risparmi un viaggio.",
                },
                {
                    8412,
                    "Spirit Totem",
                    "Nelle Western Plaguelands uccidi ragni, orsi e avvoltoi: 8 occhi dai ragni e 8 artigli dagli orsi. "
                        .. "Poi torna da Bath'rah.",
                    items = { { 20610, 8 }, { 20611, 8 } },
                    pins = {
                        { 1422, 33.4, 61.4, "Ragni, livello 50-51" },
                        { 1422, 37.2, 62.3, "Orsi, livello 51-52" },
                    },
                    warn = "Gli avvoltoi Carrion Vulture possono dare tutti e due gli oggetti: non saltarli.",
                },
                {
                    8413,
                    "Da Voodoo",
                    "A Sunken Temple uccidi i sei troll sulle balconate: Gasher e Zul'Lor hanno le piume ambra, Hukku e Mijan "
                        .. "le blu, Zolo e Loro le verdi. Riportale a Bath'rah.",
                    items = { { 20606, 2 }, { 20607, 2 }, { 20608, 2 } },
                    group = "dungeon",
                    dungeon = "sunkenTemple",
                    boss = 5716,
                    lost = "Se manca una piuma, i troll tornano quando il dungeon si azzera: rientra e completa la coppia.",
                    warn = "Servono tutti e sei: dillo al gruppo prima di entrare. Sono comunque da uccidere per arrivare a Jammal'an.",
                },
            },
        },
        {
            id = "book",
            name = "Sigillo di Eldre'Thalas",
            level = 54,
            group = "dungeon",
            icon = { item = 18471 },
            about = "Un libro che si trova a Dire Maul, da riportare alla biblioteca. Dà un {monile|Trinket} con danno magico e cure. "
                .. "Non serve cercarlo apposta: tienilo se lo trovi, o compralo alla casa d'aste.",
            rewards = {
                {
                    item = 18471,
                    "{Monile|Trinket}: 18 danni magici e cure, più {resistenza alla natura|Nature Resistance}.",
                },
            },
            bring = {
                { item = 18363, count = 1, "Boss e libri impolverati di Dire Maul, o casa d'aste." },
                { item = 18249, count = 1, "Apre la porta della biblioteca. Si prende a Dire Maul est." },
            },
            steps = {
                {
                    7505,
                    "Frost Shock and You",
                    "Usa il libro per iniziare la missione e portalo a Lorekeeper Javon, nella biblioteca di Dire Maul. "
                        .. "Da Dire Maul nord scendi a sinistra della rampa e segui il muro fino alla porta.",
                    where = "Il libro si apre ovunque, anche fuori da Dire Maul. Si consegna solo nella biblioteca.",
                    sign = "la missione entra nel diario dopo il clic sul libro.",
                    items = { { 18363, 1 } },
                    group = "dungeon",
                    dungeon = "direMaulNorth",
                    warn = "La porta si apre con la Crescent Key o con un {ladro|Rogue}. Dentro la biblioteca non ci sono nemici.",
                },
            },
        },
        {
            id = "darkreaver",
            name = "Elmo o guanti Skyfury",
            level = 58,
            group = "dungeon",
            icon = { item = 20134 },
            about = "Un boss in più a Scholomance, evocato solo dagli {sciamani|Shaman} e dai {paladini|Paladin}, per un pezzo epico. "
                .. "Falla al 60 con un gruppo preparato: lo scontro è lungo e difficile.",
            rewards = {
                {
                    item = 20134,
                    "Enhancement: {forza|Strength}, {tempra|Stamina} e 1,5% di {critico|Crit}.",
                    choice = true,
                },
                {
                    item = 20133,
                    "{Impatto|Hit}, {critico|Crit} e danno magico: vanno bene anche per Elemental.",
                    choice = true,
                },
            },
            bring = {
                { item = 12800, count = 1, "Dai filoni di torio, o casa d'aste." },
                { item = 18335, count = 1, "Raro, dai nemici di livello alto. Casa d'aste." },
            },
            tips = {
                "Porta un {sacerdote|Priest} per bloccare gli spiriti più forti, pozioni di mana, cibo e bevande.",
                "Con un altro {sciamano|Shaman} o un {paladino|Paladin} nel gruppo una sola evocazione può valere per tutti e due.",
            },
            steps = {
                {
                    7667,
                    "Material Assistance",
                    "Porta i due diamanti a Sagorne Creststrider, nella Valley of Wisdom a Orgrimmar.",
                    items = { { 12800, 1 }, { 18335, 1 } },
                    warn = "Il Pristine Black Diamond può costare molto: chiedi prima in gilda.",
                },
                {
                    { 8258, 7668 },
                    "The Darkreaver Menace",
                    "Evoca Death Knight Darkreaver a Scholomance e riporta la sua testa a Sagorne.",
                    parts = {
                        "Uccidi Rattlegore e libera tutta la sua stanza, nei sotterranei.",
                        {
                            "Usa il Divination Scryer al centro e mettetevi nell'angolo vicino all'ingresso.",
                            first = "Tutta la stanza libera, Rattlegore compreso.",
                            where = "Solo al centro della stanza di Rattlegore, nei sotterranei.",
                            sign = "appare la prima ondata di spiriti.",
                        },
                        "Superate quattro ondate di spiriti, attirandone pochi alla volta. La terza è la peggiore.",
                        {
                            "Darkreaver arriva subito dopo l'ultima: tieni Grounding Totem a terra e usa Purge sui compagni che controlla.",
                            sign = "la testa di Darkreaver è nelle borse. Raccoglila prima di uscire.",
                        },
                    },
                    items = { { 18746, 1 }, { 18880, 1 } },
                    group = "dungeon",
                    dungeon = "scholomance",
                    boss = 14516,
                    warn = "Entrate in 5 e non in raid: la testa potrebbe non cadere. Conserva il mana per il boss.",
                },
            },
        },
    },
})
