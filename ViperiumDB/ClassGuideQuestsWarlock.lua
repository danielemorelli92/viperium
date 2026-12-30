local _, addon = ...
-- The class quests of the Warlock (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuideContent.wanted(9) then
    return
end

local undercityLetter = {
    1472,
    "Devourer of Souls",
    "Carendin Halgar, nel Magic Quarter di Undercity, ti manda da Godrick Farsan, "
        .. "poco più a nord nel Temple of the Damned.",
}
local orgrimmarLetter = {
    1507,
    "Devourer of Souls",
    "Gan'rul Bloodeye, nella Cleft of Shadow di Orgrimmar, ti manda da Cazul, a pochi passi da lui.",
}

-- Shared by the two ways of the Orb of Orahil.
local orbLetter = {
    { 4967, 4969 },
    "Knowledge of the Orb of Orahil",
    "Te la danno Zevrost a Orgrimmar o Kaal Soulreaper a Undercity. "
        .. "Puoi anche andare subito da Menara Voidrender, nella torre sopra Ratchet.",
}
local orbFragments = {
    1799,
    "Fragments of the Orb of Orahil",
    "Prendila da Menara e, prima di uscire dalla torre, prendi anche il passo 3. "
        .. "In Desolace i Burning Blade Summoner lasciano l'Infernal Orb: portalo a Tabetha, in Dustwallow Marsh.",
    items = { { 7291, 1 } },
}
local orbCleansing = {
    4961,
    "Cleansing of the Orb of Orahil",
    "Accettando la missione di Tabetha appare il Demon of the Orb, livello 40 élite. "
        .. "Uccidilo entro 3 minuti e parlale di nuovo.",
    first = "Allontana gli animali attorno alla casa: anche loro ti attaccano.",
    where = "Nel giardino accanto alla casa di Tabetha, sul lato aperto. Un amico può aiutarti.",
    sign = "il diario segna il demone ucciso. Parla con Tabetha prima " .. "che scada il tempo, o non vale.",
    lost = "se il tempo scade, abbandona la missione e riprendila da Tabetha: il demone torna.",
    after = { 2, 3 },
    group = "help",
    warn = "Prima di accettare recupera tutto il mana, evoca il Voidwalker e porta un amico: "
        .. "se il tempo scade si ricomincia.",
}
local orbReturn = {
    4976,
    "Returning the Cleansed Orb",
    "Riporta il globo purificato a Menara, a Ratchet.",
}

-- What a duel with a summoned demon starts with.
local duel = { 25311, 25309, 6215 }

addon.ClassGuideContent.addQuests(9, {
    names = {
        [713] = "Summon Incubus",
        [1122] = "Inferno",
        [5784] = "Summon Felsteed",
        [18540] = "Ritual of Doom",
        [23161] = "Summon Dreadsteed",
    },
    chains = {
        {
            id = "imp",
            name = "Il primo demone: Imp",
            level = 1,
            group = "alone",
            icon = { spell = 688 },
            about = "Il tuo primo compagno: attacca da lontano mentre tu lanci le magie. "
                .. "Falla subito, nella zona di partenza: da qui in poi non combatti più da solo.",
            rewards = {
                { spell = 688, "Un demone che lancia palle di fuoco." },
                { item = 4925, "Arma a una mano.", choice = true, races = { 2, 8 } },
                { item = 5778, "Bastone.", choice = true, races = { 2, 8 } },
            },
            tips = {
                "L'Imp ha poca vita: comincia tu il combattimento, così i nemici vengono da te e non da lui.",
            },
            paths = {
                {
                    races = { 2, 8 },
                    steps = {
                        {
                            1485,
                            "Vile Familiars",
                            "Ruzan è nella tana della Valley of Trials. Uccidi i Vile Familiar a nord, "
                                .. "davanti alla grotta, "
                                .. "finché hai 6 teste. Alla consegna impari a evocare l'Imp.",
                            items = { { 6487, 6 } },
                            warn = "Lanciano palle di fuoco: affrontane uno alla volta e resta fuori dalla grotta.",
                        },
                        {
                            1499,
                            "Vile Familiars",
                            "Parla con Zureetha Fargaze, a due passi da Ruzan, e scegli una delle due armi.",
                        },
                    },
                },
                {
                    races = { 5 },
                    steps = {
                        {
                            1470,
                            "Piercing the Veil",
                            "Venya Marthand è a Deathknell, accanto al primo istruttore. Vuole 3 teschi "
                                .. "dei Rattlecage "
                                .. "Skeleton, gli scheletri poco fuori dal paese. Alla consegna impari a "
                                .. "evocare l'Imp.",
                            items = { { 6281, 3 } },
                        },
                    },
                },
            },
        },
        {
            id = "voidwalker",
            name = "Il difensore: Voidwalker",
            level = 10,
            group = "alone",
            icon = { spell = 697 },
            about = "Il demone che prende i colpi al posto tuo. Per salire di livello da solo è quello che conta "
                .. "di più: falla appena arrivi al 10.",
            rewards = {
                { spell = 697, "Tiene i nemici su di sé mentre i tuoi danni lavorano." },
            },
            bring = {
                { item = 6265, count = 1, "Evocarlo consuma un frammento: ottienilo con Drain Soul." },
            },
            tips = {
                "Nel duello finale parti con vita e mana pieni e l'Imp già evocato. "
                    .. "Metti tutti i danni nel tempo, poi Fear quando il demone ti raggiunge.",
                "Se muori non perdi la missione: torna al cerchio e usa di nuovo l'oggetto.",
            },
            paths = {
                {
                    races = { 2, 8 },
                    steps = {
                        {
                            1506,
                            "Gan'rul's Summons",
                            "Ophek è a Razor Hill, vicino all'istruttore {degli stregoni|dei Warlock}. "
                                .. "Ti manda da Gan'rul Bloodeye, nella Cleft of Shadow di Orgrimmar.",
                        },
                        {
                            1501,
                            "Creature of the Void",
                            "Entra nella grotta di Skull Rock, a est di Orgrimmar. "
                                .. "In fondo c'è il Burning Blade Stash: aprilo e prendi la tavoletta.",
                            items = { { 6535, 1 } },
                            group = "help",
                            warn = "I cultisti sono molto vicini tra loro: in due è più sicuro. "
                                .. "Se arrivano in tanti, Fear su uno e finisci l'altro.",
                        },
                        {
                            1504,
                            "The Binding",
                            "Usa i glifi nel cerchio dentro la tenda di Neeru Fireblade, dall'altra parte della "
                                .. "Cleft of Shadow. Sconfiggi il Voidwalker, livello 10, e torna da Gan'rul.",
                            first = "Vita e mana pieni: il demone attacca appena appare.",
                            where = "Solo dentro il cerchio nella tenda di Neeru Fireblade: altrove l'oggetto non funziona.",
                            sign = "il Voidwalker appare. Quando muore, il diario segna il passo completato.",
                            spells = duel,
                        },
                    },
                },
                {
                    races = { 5 },
                    steps = {
                        {
                            1478,
                            "Halgar's Summons",
                            "Ageron Kargal è a Brill. Ti manda da Carendin Halgar, "
                                .. "nel Magic Quarter di Undercity.",
                        },
                        {
                            1473,
                            "Creature of the Void",
                            "Il grimorio è nella cassa di Perrine, in una torre in rovina a ovest di Undercity, "
                                .. "occupata dalla Scarlet Crusade. Apri la cassa e riportalo.",
                            items = { { 6285, 1 } },
                            warn = "Libera un nemico alla volta attorno alla torre prima di entrare: "
                                .. "dentro non c'è spazio per scappare.",
                        },
                        {
                            1471,
                            "The Binding",
                            "Usa le rune nel cerchio al piano sotto Carendin. "
                                .. "Sconfiggi il Voidwalker, livello 10, e torna da lui.",
                            first = "Vita e mana pieni: il demone attacca appena appare.",
                            where = "Solo dentro il cerchio sotto Carendin Halgar: altrove l'oggetto non funziona.",
                            sign = "il Voidwalker appare. Quando muore, il diario segna il passo completato.",
                            spells = duel,
                        },
                    },
                },
            },
        },
        {
            id = "succubus",
            name = "Succubus o Incubus",
            level = 20,
            group = "help",
            icon = { spell = 712 },
            about = "Molto danno e Seduction, che blocca un umanoide: utile nei dungeon e contro gli altri giocatori. "
                .. "I due demoni sono uguali, cambia l'aspetto: scegli la strada che preferisci.",
            rewards = {
                { spell = 712, "Strada Succubus: danni in mischia e Seduction." },
                { spell = 713, "Strada Incubus: le stesse abilità." },
                { item = 22243, "Strada Succubus: borsa per i frammenti dell'anima." },
            },
            bring = {
                { item = 6265, count = 2, "Uno per il Voidwalker, uno per la prima evocazione." },
            },
            tips = {
                "Evoca il Voidwalker prima di usare l'oggetto nel cerchio: tiene fermo il nuovo demone "
                    .. "mentre i danni nel tempo lo consumano.",
                "Da solo il Voidwalker resta il demone più sicuro: tieni questo per i gruppi.",
            },
            paths = {
                {
                    name = "Succubus",
                    races = { 2, 8 },
                    steps = {
                        orgrimmarLetter,
                        {
                            1508,
                            "Blind Cazul",
                            "Zankaja è a Orgrimmar, sulle alture a ovest della torre dei viverna.",
                        },
                        {
                            1509,
                            "News of Dogran",
                            "Vai alle Barrens e parla con Gazrog, {al Crocevia|a The Crossroads}.",
                        },
                        {
                            1510,
                            "News of Dogran",
                            "Ken'zigla è a Malaka'jin, all'estremo sud delle Stonetalon Mountains: "
                                .. "ci si entra dalle Barrens.",
                        },
                        {
                            1511,
                            "Ken'zigla's Draught",
                            "Porta la pozione a Grunt Logmar, a Camp Taurajo.",
                        },
                        {
                            1515,
                            "Dogran's Captivity",
                            "Grunt Dogran è prigioniero nel campo di quilboar a nord di Camp Taurajo, "
                                .. "dove ci sono due capanne. "
                                .. "Raggiungilo e dagli la pozione.",
                            warn = "I quilboar attorno sono in gruppo: aprine il minimo per arrivare a Dogran.",
                        },
                        {
                            1512,
                            "Love's Gift",
                            "Dogran ti affida un ciondolo: riportalo a Gan'rul, a Orgrimmar.",
                        },
                        {
                            1513,
                            "The Binding",
                            "Usa il ciondolo nel cerchio della tenda di Neeru Fireblade, "
                                .. "nella Cleft of Shadow. Sconfiggi la Succubus, livello 20, e torna da Gan'rul.",
                            first = "Vita e mana pieni: il demone attacca appena appare.",
                            where = "Solo dentro il cerchio nella tenda di Neeru Fireblade: altrove l'oggetto non funziona.",
                            sign = "la Succubus appare. Quando muore, il diario segna il passo completato.",
                            spells = duel,
                        },
                    },
                },
                {
                    name = "Succubus",
                    races = { 5 },
                    steps = {
                        undercityLetter,
                        {
                            1476,
                            "Hearts of the Pure",
                            "Servono due cuori. Dalin Forgewright, livello 20, è nel sud di Silverpine Forest. "
                                .. "Corma Villard, livello 22, è nel nord delle Wetlands.",
                            items = { { 6312, 1 }, { 6313, 1 } },
                            warn = "Le Wetlands sono una zona per livelli più alti, con l'{Alleanza|Alliance} vicina: "
                                .. "resta sulla strada o vai in due.",
                        },
                        {
                            1474,
                            "The Binding",
                            "Usa i cuori nel cerchio sotto Carendin Halgar. "
                                .. "Sconfiggi la Succubus, livello 20, e torna da lui.",
                            first = "Vita e mana pieni: il demone attacca appena appare.",
                            where = "Solo dentro il cerchio sotto Carendin Halgar: altrove l'oggetto non funziona.",
                            sign = "la Succubus appare. Quando muore, il diario segna il passo completato.",
                            spells = duel,
                        },
                    },
                },
                {
                    name = "Incubus",
                    races = { 2, 8 },
                    steps = {
                        orgrimmarLetter,
                        {
                            65601,
                            "Love Hurts",
                            "Dopo la prima missione Cazul propone anche questa: parla con Magar, a Orgrimmar.",
                        },
                        {
                            65610,
                            "Wish You Were Here",
                            "Cerca la sciarpa a Fallen Sky Lake, nel sud-est di Ashenvale: la lasciano gli "
                                .. "Shadethicket, i custodi di pietra e corteccia attorno al lago. "
                                .. "Poi torna da Gan'rul, a Orgrimmar.",
                            items = { { 190232, 1 } },
                            group = "help",
                            warn = "È il passo più duro: i nemici sono di livello 25-30. "
                                .. "Se sei al 20 fatti aiutare o torna verso il 25.",
                        },
                        {
                            65604,
                            "The Binding",
                            "Usa la sciarpa nel cerchio della tenda di Neeru Fireblade, "
                                .. "nella Cleft of Shadow. Sconfiggi l'Incubus, livello 20, e torna da Gan'rul.",
                            first = "Vita e mana pieni: il demone attacca appena appare.",
                            where = "Solo dentro il cerchio nella tenda di Neeru Fireblade: altrove l'oggetto non funziona.",
                            sign = "l'Incubus appare. Quando muore, il diario segna il passo completato.",
                            spells = duel,
                            pins = { { 1454, 49.4, 50, "Cerchio di evocazione" } },
                        },
                    },
                },
                {
                    name = "Incubus",
                    races = { 5 },
                    steps = {
                        undercityLetter,
                        {
                            65593,
                            "Hearts of the Lovers",
                            "Servono due cuori, da due umani di livello 22: Avelina Lilly è nel sud-est di "
                                .. "Silverpine Forest, Isaac Pearson è alle Barrens, vicino a Ratchet.",
                            items = { { 190179, 1 }, { 190180, 1 } },
                            warn = "Già che sei a Ratchet prendi la rotta di volo: ci torni al 30 per il Felhunter.",
                        },
                        {
                            65597,
                            "The Binding",
                            "Usa i cuori nel cerchio sotto Carendin Halgar. "
                                .. "Sconfiggi l'Incubus, livello 20, e torna da lui.",
                            first = "Vita e mana pieni: il demone attacca appena appare.",
                            where = "Solo dentro il cerchio sotto Carendin Halgar: altrove l'oggetto non funziona.",
                            sign = "l'Incubus appare. Quando muore, il diario segna il passo completato.",
                            spells = duel,
                            pins = { { 1458, 86.6, 27.1, "Cerchio di evocazione" } },
                        },
                    },
                },
            },
        },
        {
            id = "soranruk",
            name = "Bastone o globo di Soran'ruk",
            level = 20,
            group = "dungeon",
            icon = { item = 15109 },
            about = "Un bastone con danno da ombra e fuoco, ottimo dal 25 in poi. Prendi la missione prima di "
                .. "entrare in Blackfathom Deeps e Shadowfang Keep: i frammenti cadono solo a chi la ha.",
            rewards = {
                {
                    item = 15109,
                    "Bastone: danno di ombra e fuoco. Quasi sempre la scelta giusta.",
                    choice = true,
                },
                { item = 6898, "Globo per la mano secondaria: ridà vita nel tempo.", choice = true },
            },
            steps = {
                {
                    1740,
                    "The Orb of Soran'ruk",
                    "Doan Karhan è nelle Barrens, a est di Camp Taurajo. Vuole 3 frammenti dai Twilight Acolyte "
                        .. "di Blackfathom Deeps e un frammento grande dallo Shadowfang Darksoul di Shadowfang Keep.",
                    items = { { 6914, 3 }, { 6915, 1 } },
                    pins = {
                        { 1440, 14.5, 14.2, "Ingresso di Blackfathom Deeps" },
                        { 1421, 44.8, 67.8, "Ingresso di Shadowfang Keep" },
                    },
                    warn = "In Blackfathom Deeps uccidete tutti gli Acolyte: se ne saltate uno può mancare un "
                        .. "frammento.",
                },
            },
        },
        {
            id = "felhunter",
            name = "Il cacciatore di maghi: Felhunter",
            level = 30,
            group = "help",
            icon = { spell = 691 },
            about = "Il demone contro chi lancia magie: le interrompe e toglie gli effetti magici. "
                .. "È lunga e con molti viaggi, ma in PvP e in molti dungeon fa la differenza.",
            rewards = {
                { spell = 691, "Interrompe le magie con Spell Lock." },
                { item = 22244, "Borsa più grande per i frammenti dell'anima." },
            },
            bring = {
                { item = 6265, count = 2, "Uno per il Voidwalker, uno per la prima evocazione." },
            },
            tips = {
                "Prima i due libri, poi le bacchette: le bacchette cadono solo dopo aver consegnato i libri.",
            },
            steps = {
                {
                    { 2996, 3001 },
                    "Seeking Strahad",
                    "Te la danno Gan'rul Bloodeye a Orgrimmar o Carendin Halgar a Undercity. "
                        .. "Strahad Farsan è nella torre sulla collina sopra Ratchet, nelle Barrens.",
                },
                {
                    1801,
                    "Tome of the Cabal",
                    "Strahad ti manda da Jorah Annison, nel Magic Quarter di Undercity.",
                },
                {
                    1803,
                    "Tome of the Cabal",
                    "Recupera i due libri, nell'ordine che vuoi, e riportali a Jorah.",
                    parts = {
                        "Moldy Tome: è in un campo di murloc sulla costa sud-ovest di Hillsbrad Foothills.",
                        "Tattered Manuscript: è in una cassa a Splithoof Hold, la grotta dei centauri in "
                            .. "Thousand Needles. Entrato, gira a destra.",
                    },
                    items = { { 6931, 1 }, { 6997, 1 } },
                    group = "help",
                    warn = "Tra i murloc manda avanti il Voidwalker: con Suffering li attira tutti, "
                        .. "tu prendi il libro e corri via.",
                },
                {
                    1805,
                    "Tome of the Cabal",
                    "Jorah ricompone il libro. Raccogli 3 Rod of Channeling dai Dragonmaw Shadowwarder e "
                        .. "Bonewarder nelle Wetlands, poi torna da Strahad a Ratchet.",
                    items = { { 6930, 3 } },
                    warn = "Il campo dei Dragonmaw è affollato: resta ai bordi e uccidi solo chi lancia magie.",
                },
                {
                    1795,
                    "The Binding",
                    "Segui Strahad al cerchio della torre e aspetta che diventi verde. "
                        .. "Solo allora usa il tomo e sconfiggi il Felhunter, livello 30.",
                    first = "Il rito di Strahad finito: prima compare un cerchio viola, poi uno verde più grande.",
                    where = "Solo nel cerchio dentro la torre di Ratchet.",
                    sign = "il Felhunter appare e ti attacca. Uccidilo, senza "
                        .. "soggiogarlo, e parla di nuovo con Strahad.",
                    lost = "se il Felhunter ti batte, abbandona la missione e "
                        .. "riprendila da Strahad: ti ridà il tomo.",
                    warn = "Il Felhunter interrompe le magie: usa quelle istantanee e lascia che lo tenga il "
                        .. "Voidwalker.",
                },
            },
        },
        {
            id = "bloodrobe",
            name = "La veste: Enchanted Gold Bloodrobe",
            level = 31,
            group = "alone",
            icon = { item = 6900 },
            about = "Una veste rara, ma senza danno magico e con tanti viaggi, due fino a Booty Bay. "
                .. "Falla se ti piace l'aspetto; altrimenti salta alla missione del globo, al 35.",
            rewards = {
                { item = 6900, "Veste: molto {Intelletto|Intellect} e un po' di {Tempra|Stamina}." },
            },
            bring = {
                { item = 5770, count = 1, "La cuce un Sarto; di solito si trova all'asta." },
                { item = 3577, count = 1, "La fonde un Minatore, oppure all'asta." },
                { item = 6265, count = 1, "Serve per l'ultima consegna." },
            },
            tips = {
                "Aspetta il 35 e fai i passi di Desolace insieme alla missione del globo: "
                    .. "i demoni sono gli stessi.",
                "Quando consegni la prima veste non indossarla: Menara la prende e resti senza.",
            },
            steps = {
                {
                    { 4737, 4739 },
                    "In Search of Menara Voidrender",
                    "Te la danno Zevrost a Orgrimmar o Kaal Soulreaper a Undercity. "
                        .. "Menara Voidrender è nella torre sopra Ratchet. Puoi anche andare subito da lei.",
                },
                {
                    1796,
                    "Components for the Enchanted Gold Bloodrobe",
                    "Consegna a Menara una Robes of Arcana. Comprala o fattela cucire prima di partire.",
                    items = { { 5770, 1 } },
                },
                {
                    4781,
                    "Components for the Enchanted Gold Bloodrobe",
                    "Porta un lingotto d'oro a Xizk Goodstitch, il sarto di Booty Bay. "
                        .. "Da Ratchet ci arrivi con la nave.",
                    items = { { 3577, 1 } },
                },
                {
                    4782,
                    "Components for the Enchanted Gold Bloodrobe",
                    "Riprendi la nave e torna da Menara.",
                },
                {
                    4783,
                    "Components for the Enchanted Gold Bloodrobe",
                    "Tutto in Desolace: 10 fiale di sangue dai satiri Hatefury, a nord-est, e una pietra dai "
                        .. "Lesser Infernal, a sud. Poi torna da Menara.",
                    items = { { 6989, 10 }, { 6990, 1 } },
                    level = 34,
                    warn = "Tra i satiri ci sono ladri invisibili: tieni il Voidwalker accanto e non fermarti "
                        .. "nel campo.",
                },
                {
                    4784,
                    "Components for the Enchanted Gold Bloodrobe",
                    "Prendi il filo d'oro da Xizk, a Booty Bay, con la sua missione Fine Gold Thread. "
                        .. "Poi 2 carboni dai Burning Exile, in Arathi Highlands, e un frammento dell'anima.",
                    items = { { 12293, 1 }, { 6991, 2 }, { 6265, 1 } },
                    level = 37,
                    warn = "Il filo si ottiene solo ora: al primo viaggio a Booty Bay Xizk non te lo dà.",
                },
                {
                    4786,
                    "The Completed Robe",
                    "Resta vicino a Menara finché finisce di cucire, poi parlale.",
                },
            },
        },
        {
            id = "orahil",
            name = "Bastone o globo di Orahil",
            level = 35,
            group = "help",
            icon = { item = 15106 },
            about = "Un ottimo bastone per salire fino al 50. Scegli tu la strada: Felhound dà danno da ombra, "
                .. "Infernal danno da fuoco. Se ne può finire una sola.",
            rewards = {
                { item = 15106, "Strada Felhound: bastone con danno da ombra.", choice = true },
                { item = 15108, "Strada Felhound: globo con danno da ombra.", choice = true },
                { item = 15105, "Strada Infernal: bastone con danno da fuoco.", choice = true },
                { item = 15107, "Strada Infernal: globo con danno da fuoco.", choice = true },
            },
            tips = {
                "Se usi soprattutto Shadow Bolt, Corruption e Drain Life scegli Felhound. "
                    .. "Infernal ha senso solo se il tuo danno viene dal fuoco.",
                "Prendi tutte le missioni alla torre di Ratchet prima di partire: "
                    .. "in Desolace si fa tutto nella stessa zona, il Mannoroc Coven.",
            },
            paths = {
                {
                    name = "Ombra (Felhound)",
                    races = { 2, 5, 8 },
                    steps = {
                        orbLetter,
                        orbFragments,
                        {
                            4962,
                            "Shard of a Felhound",
                            "Prendi il rubino da Acolyte Wytula, nella torre. In Desolace indebolisci un "
                                .. "Mana Eater, usa la gemma quando sta per morire e torna da Menara.",
                            first = "Il Mana Eater quasi morto: la gemma non fa danni, servono le tue magie nel tempo.",
                            where = "Solo sui Mana Eater di Desolace: i demoni simili possono non valere.",
                            sign = "il demone muore mentre usi la gemma e Imprisoned Felhound Spirit compare nelle borse.",
                            after = { 1 },
                            warn = "Metti i danni nel tempo e usa la gemma negli ultimi istanti: se il demone "
                                .. "muore prima, cercane un altro.",
                        },
                        orbCleansing,
                        orbReturn,
                        {
                            4964,
                            "The Completed Orb of Dar'Orahil",
                            "Aspetta che Menara finisca, poi parlale e scegli bastone o globo.",
                        },
                    },
                },
                {
                    name = "Fuoco (Infernal)",
                    races = { 2, 5, 8 },
                    steps = {
                        orbLetter,
                        orbFragments,
                        {
                            4963,
                            "Shard of an Infernal",
                            "Prendi lo smeraldo da Acolyte Magaz, nella torre. In Desolace indebolisci "
                                .. "un Lesser Infernal, usa la gemma quando sta per morire e torna da Menara.",
                            first = "L'infernale quasi morto: la gemma non fa danni, servono le tue magie nel tempo.",
                            where = "Solo sui Lesser Infernal di Desolace: quelli di Ashenvale non valgono.",
                            sign = "il demone muore mentre usi la gemma e Imprisoned Infernal Spirit compare nelle borse.",
                            after = { 1 },
                            warn = "Metti i danni nel tempo e usa la gemma negli ultimi istanti: se il demone "
                                .. "muore prima, cercane un altro.",
                        },
                        orbCleansing,
                        orbReturn,
                        {
                            4975,
                            "The Completed Orb of Noh'Orahil",
                            "Aspetta che Menara finisca, poi parlale e scegli bastone o globo.",
                        },
                    },
                },
            },
        },
        {
            id = "felsteed",
            name = "La cavalcatura: Felsteed",
            level = 40,
            group = "alone",
            icon = { spell = 5784 },
            about = "La cavalcatura del 40 senza spendere niente: due conversazioni e hai destriero e abilità "
                .. "di cavalcare. Falla il giorno stesso in cui arrivi al 40.",
            rewards = {
                { spell = 5784, "Un destriero che evochi con una magia: non occupa spazio nelle borse." },
            },
            tips = {
                "Non comprare l'addestramento a cavalcare: è compreso. Se dopo la missione ti manca, "
                    .. "Zevrost a Orgrimmar te lo insegna gratis.",
            },
            steps = {
                {
                    { 3631, 4489 },
                    "Summon Felsteed",
                    "Prendila da Zevrost a Orgrimmar o da Kaal Soulreaper a Undercity, "
                        .. "poi vai da Strahad Farsan, nella torre sopra Ratchet.",
                },
                {
                    4490,
                    "Summon Felsteed",
                    "Parla di nuovo con Strahad: impari subito a evocare il Felsteed.",
                },
            },
        },
        {
            id = "sunkenTemple",
            name = "I tre premi di Impsy",
            level = 50,
            group = "dungeon",
            icon = { item = 20536 },
            about = "Tre oggetti rari in una volta sola: bastone, veste e {monile|Trinket}. "
                .. "È la missione migliore {dello Stregone|del Warlock} prima del 60: non saltarla.",
            rewards = {
                { item = 20536, "Bastone: molto danno da ombra. Ti accompagna fino al 60." },
                { item = 20530, "Veste con danno da ombra e fuoco." },
                { item = 20534, "{Monile|Trinket}: evoca un Voidwalker senza frammenti, ogni 15 minuti." },
            },
            bring = {
                { item = 14256, count = 1, "All'asta, oppure dai satiri di Felwood." },
            },
            tips = {
                "Impsy sta accanto a Niby: prendi insieme anche la missione dell'Inferno.",
            },
            steps = {
                {
                    { 8419, 8420 },
                    "An Imp's Request",
                    "Te la danno Zevrost a Orgrimmar o Kaal Soulreaper a Undercity. Porta un Felcloth a Impsy, "
                        .. "in Felwood. Se vai subito da lui la missione si chiama Hot and Itchy, ed è la stessa.",
                    items = { { 14256, 1 } },
                },
                {
                    8421,
                    "The Wrong Stuff",
                    "Raccogli 4 essenze dai Tainted Ooze, vicino a Impsy, e 10 pezzi di legno marcio dagli "
                        .. "Irontree Wanderer e Stomper, nel nord di Felwood.",
                    items = { { 20613, 10 }, { 20614, 4 } },
                },
                {
                    8422,
                    "Trolls of a Feather",
                    "In Sunken Temple servono 6 piume, 2 per colore, dai sei troll dei balconi: "
                        .. "Gasher, Zul'Lor, Hukku, Mijan, Zolo e Loro. Poi torna da Impsy.",
                    items = { { 20606, 2 }, { 20607, 2 }, { 20608, 2 } },
                    dungeon = "sunkenTemple",
                    boss = 5713,
                    group = "dungeon",
                    warn = "Raccogli da ogni troll e controlla i colori prima di proseguire: "
                        .. "chi ne salta uno deve rifare il dungeon.",
                },
            },
        },
        {
            id = "inferno",
            name = "Il demone di fuoco: Inferno",
            level = 50,
            group = "help",
            icon = { spell = 1122 },
            about = "Fa cadere un Infernal dal cielo. Lo userai poco, perché poi si ribella, ma la missione dà "
                .. "anche un buon oggetto per la mano secondaria.",
            rewards = {
                { spell = 1122, "Evoca un Infernal, che va tenuto sotto controllo." },
                { item = 18762, "{Mano secondaria|Off Hand}: danno da fuoco e {Tempra|Stamina}." },
            },
            tips = {
                "Le tre essenze sono lontane tra loro: unisci la tappa di Azshara e quella delle "
                    .. "Blasted Lands ad altre missioni.",
            },
            steps = {
                {
                    7601,
                    "What Niby Commands",
                    "Niby the Almighty è in Felwood, poco a nord delle Bloodvenom Falls. "
                        .. "Ti manda da Impsy, che è accanto a lui.",
                },
                {
                    7602,
                    "Flawless Fel Essence",
                    "Un'essenza per zona: dai satiri Legashi in Azshara, dai Jaedenar Legionnaire a Jaedenar, "
                        .. "in Felwood, e dalle Felguard Sentry vicino al Dark Portal, nelle Blasted Lands.",
                    items = { { 18624, 1 }, { 18622, 1 }, { 18623, 1 } },
                    warn = "Jaedenar è piena di nemici ravvicinati: resta all'esterno, i Legionnaire girano "
                        .. "anche lì.",
                },
                {
                    7603,
                    "Kroshius' Infernal Core",
                    "A Shatter Scar Vale, nel nord di Felwood, usa il Fel Fire accanto ai resti di Kroshius. "
                        .. "Si risveglia, livello 55 élite: uccidilo e porta il nucleo a Niby.",
                    first = "Fel Fire nelle borse e la missione nel diario.",
                    where = "Solo accanto ai resti di Kroshius: sugli altri infernali non funziona.",
                    sign = "Kroshius si alza e attacca. Quando muore, prendi il nucleo dal suo corpo.",
                    items = { { 18625, 1 } },
                    group = "help",
                    warn = "Libera prima gli Infernal attorno ai resti e porta un amico: "
                        .. "Kroshius attacca appena si alza.",
                },
            },
        },
        {
            id = "seal",
            name = "Il sigillo di Dire Maul",
            level = 54,
            group = "dungeon",
            icon = { item = 18467 },
            about = "Un {monile|Trinket} con danno e cure per chi trova il libro {dello Stregone|del Warlock}, che cade di rado in Dire Maul. "
                .. "Si può anche comprare: guarda all'asta.",
            rewards = {
                { item = 18467, "{Monile|Trinket}: danno magico e cure, di più contro i demoni." },
            },
            bring = {
                { item = 18360, count = 1, "Libro raro di Dire Maul: si può vendere e comprare." },
            },
            steps = {
                {
                    7502,
                    "Harnessing Shadows",
                    "Usa il libro per avere la missione. Portalo a Lorekeeper Mykos, nella biblioteca "
                        .. "dell'Athenaeum, dentro Dire Maul.",
                    where = "Il libro si apre ovunque, anche fuori da Dire Maul. Si consegna solo nella biblioteca.",
                    sign = "la missione entra nel diario dopo il clic sul libro.",
                    items = { { 18360, 1 } },
                    dungeon = "direMaulNorth",
                    warn = "Per la biblioteca serve la Crescent Key, o qualcuno del gruppo che apra la porta.",
                },
            },
        },
        {
            id = "doomguard",
            name = "Il gigante: Doomguard",
            level = 60,
            group = "dungeon",
            icon = { spell = 18540 },
            about = "Insegna un rituale a cinque che evoca un Doomguard. È più spettacolo che utilità: "
                .. "falla quando hai già finito la cavalcatura epica.",
            rewards = {
                { spell = 18540, "Rituale in cinque: evoca un Doomguard, e uno dei partecipanti muore." },
                { item = 18602, "{Mano secondaria|Off Hand} con {Tempra|Stamina} e vita che si rigenera." },
            },
            tips = {
                "Winterspring serve anche per la cavalcatura epica: "
                    .. "prendi prima tutte le missioni e fai un solo viaggio.",
            },
            steps = {
                {
                    7581,
                    "The Prison's Bindings",
                    "Daio the Decrepit è nelle Blasted Lands, a ovest, al bordo della Tainted Scar. "
                        .. "Vuole 15 sangue di satiro da Dire Maul est.",
                    items = { { 18603, 15 } },
                    dungeon = "direMaulEast",
                    group = "dungeon",
                },
                {
                    7582,
                    "The Prison's Casing",
                    "Raccogli 5 lacrime dai demoni Hederine di Darkwhisper Gorge, "
                        .. "all'estremo sud di Winterspring.",
                    items = { { 18604, 5 } },
                    after = {},
                    group = "help",
                    warn = "Sono tutti élite: vai in due o tre e uccidili uno alla volta.",
                },
                {
                    7583,
                    "Suppression",
                    "Nella Tainted Scar trova un Doomguard Commander, livello 61 élite, e usa su di lui la "
                        .. "prigione di cristallo. Poi raccogli il demone catturato e torna da Daio.",
                    first = "Vita piena e pietra della salute pronta: la cattura dura una decina di secondi o più.",
                    where = "Su qualsiasi Doomguard Commander della Tainted Scar, dalla distanza massima.",
                    sign = "il demone si riduce a un cristallo a terra, facile da non "
                        .. "vedere: cliccalo per averlo nelle borse.",
                    items = { { 18605, 1 } },
                    pins = {
                        { 1419, 38, 69.2, "Doomguard Commander" },
                        { 1419, 34.5, 63.7, "Doomguard Commander" },
                    },
                    after = { 1, 2 },
                    group = "help",
                    warn = "Mentre lo catturi attacca solo te e il suo War Stomp interrompe l'incantesimo: "
                        .. "sacrifica il Voidwalker per lo scudo e comincia da lontano.",
                },
            },
        },
        {
            id = "dreadsteed",
            name = "La cavalcatura epica: Dreadsteed",
            level = 60,
            group = "dungeon",
            icon = { spell = 23161 },
            about = "La cavalcatura veloce del 60, con l'abilità di cavalcare compresa. Lunga e cara: circa 400 ori "
                .. "più i materiali: raccogli i materiali mentre fai i primi passi.",
            rewards = {
                { spell = 23161, "Il destriero epico: va al doppio della velocità a piedi." },
            },
            bring = {
                { item = 9264, count = 10, "{Alchimia|Alchemy} o asta, per il passo 4." },
                { item = 14344, count = 6, "{Incantamento|Enchanting} o asta, per il passo 5." },
                { item = 11370, count = 25, "{Estrazione|Mining} o asta, per il passo 5." },
                { item = 15416, count = 35, "{Scuoiatura|Skinning} o asta, per il passo 6." },
                { item = 12360, count = 3, "{Alchimia|Alchemy} o asta, per il passo 7." },
                { item = 6265, count = 15, "Per riaccendere gli oggetti del rituale." },
            },
            tips = {
                "{Uno Stregone|Un Warlock} che ha già il Dreadsteed può portare vaso, Black Lodestone e glifi: "
                    .. "sono riutilizzabili e risparmi 250 ori. Chiedi in gilda.",
                "Più {Stregoni|Warlock} possono finire la missione con lo stesso rituale: organizzatevi insieme.",
                "La spesa sicura è 150 ori per la polvere di Ur'dan, più 6 per le pozioni.",
            },
            steps = {
                {
                    7562,
                    "Mor'zul Bloodbringer",
                    "Te la danno Kurgul a Orgrimmar o Greshka nelle Swamp of Sorrows. Mor'zul è in Burning Steppes, "
                        .. "all'Altar of Storms, all'estremo ovest. Puoi anche andare subito da lui.",
                    pins = { { 1454, 47.5, 46.7, "Kurgul" } },
                },
                {
                    7563,
                    "Rage of Blood",
                    "Raccogli 30 bottiglie di sangue dagli orsi gufo di Winterspring. "
                        .. "Il posto migliore è il nord-est; con un amico si fa molto prima.",
                    items = { { 18590, 30 } },
                    warn = "Il sangue cade solo con la missione nel diario: parla con Mor'zul prima di andare.",
                },
                {
                    7564,
                    "Wildeyes",
                    "Consegna la cassa di sangue a Gorzeeki Wildeyes, accanto a Mor'zul. "
                        .. "Si aprono i tre oggetti del rituale: campana, ruota e candela.",
                },
                {
                    7626,
                    "Bell of Dethmoora",
                    "Per la campana porta a Gorzeeki 10 Elixir of Shadow Power.",
                    items = { { 9264, 10 } },
                    after = { 3 },
                },
                {
                    7627,
                    "Wheel of the Black March",
                    "Per la ruota porta 6 Large Brilliant Shard e 25 Dark Iron Ore.",
                    items = { { 14344, 6 }, { 11370, 25 } },
                    after = { 3 },
                },
                {
                    7628,
                    "Doomsday Candle",
                    "Per la candela porta 35 Black Dragonscale. Chi scuoia le trova sui draghi neri "
                        .. "della stessa Burning Steppes.",
                    items = { { 15416, 35 } },
                    after = { 3 },
                },
                {
                    7630,
                    "Arcanite",
                    "Consegnati i tre gruppi di materiali, Gorzeeki chiede 3 Arcanite Bar.",
                    items = { { 12360, 3 } },
                    after = { 4, 5, 6 },
                },
                {
                    7623,
                    "Lord Banehollow",
                    "Compra le Shadowy Potion da Gorzeeki, 6 ori per tre. Bevine una davanti a Shadow Hold, "
                        .. "a Jaedenar in Felwood, e scendi fino a Lord Banehollow.",
                    after = { 1 },
                    warn = "La pozione rende amici i cultisti, non le melme: evitale. Non attaccare nessuno "
                        .. "mentre è attiva.",
                },
                {
                    7624,
                    "Ulathek the Traitor",
                    "Ulathek è nella stessa Shadow Hold. Affrontalo, uccidilo e porta il cuore a Banehollow.",
                    items = { { 18719, 1 } },
                    group = "help",
                    warn = "Due guardie combattono con lui: usa Banish o Fear, oppure vai in due.",
                },
                {
                    7625,
                    "Xorothian Stardust",
                    "Compra la polvere da Ur'dan, accanto a Banehollow: costa 150 ori. "
                        .. "Poi portala a Gorzeeki in Burning Steppes.",
                    items = { { 18687, 1 } },
                    warn = "Porta gli ori con te: Ur'dan è in fondo a Shadow Hold e tornarci costa un'altra pozione.",
                },
                {
                    7629,
                    "Imp Delivery",
                    "Con un gruppo porta l'imp nel vaso al laboratorio di alchimia di Scholomance, vicino a "
                        .. "Ras Frostwhisper. Liberalo, aspetta che finisca la pergamena e torna da Gorzeeki.",
                    dungeon = "scholomance",
                    boss = 10508,
                    group = "dungeon",
                },
                {
                    7631,
                    "Dreadsteed of Xoroth",
                    "Serve un gruppo completo in Dire Maul ovest. Porta almeno 10 frammenti dell'anima.",
                    parts = {
                        "Compra da Gorzeeki J'eevee's Jar (150 ori), Black Lodestone (50) e Xorothian "
                            .. "Glyphs (50), o fatteli prestare.",
                        {
                            "Uccidete Immol'thar, riposate, poi usa il vaso al centro della sua piattaforma: "
                                .. "compaiono campana, ruota e candela.",
                            first = "Immol'thar morto.",
                            where = "Solo al centro della sua piattaforma.",
                            sign = "compaiono campana, ruota e candela.",
                        },
                        {
                            "Arrivano ondate di imp e felguard. Il gruppo li uccide, tu tieni accesi i tre "
                                .. "oggetti con la Black Lodestone.",
                            first = "Almeno un frammento dell'anima per ogni riaccensione.",
                            where = "Clicca l'oggetto che si è abbassato: è quello spento.",
                            sign = "l'oggetto torna a galleggiare in alto.",
                        },
                        "Facoltativo: blocca un felguard con Banish e prendine un altro con Subjugate Demon.",
                        {
                            "Quando i nove simboli sono accesi e le ondate finiscono, riposate e usa i "
                                .. "glifi. Non riusare il vaso.",
                            first = "I nove simboli a terra accesi e nessun demone in vita.",
                            where = "Solo nel cerchio, sulla stessa piattaforma.",
                            sign = "arriva lo Xorothian Dreadsteed.",
                        },
                        "Uccidete lo Xorothian Dreadsteed. Arriva anche Lord Hel'nurath: attenti alle cure.",
                        {
                            "Parla con lo spirito del destriero per chiudere la missione.",
                            first = "Il destriero battuto.",
                            where = "Lo spirito compare dove è morto.",
                            sign = "impari a evocare il destriero.",
                        },
                    },
                    lost = "Vaso, Black Lodestone e glifi si ricomprano da Gorzeeki.",
                    dungeon = "direMaulWest",
                    boss = 11496,
                    group = "dungeon",
                    after = { 7, 11 },
                    warn = "Ogni riaccensione costa un frammento e si interrompe se ti colpiscono: fatti coprire. "
                        .. "Se si spengono tutti e tre il rituale fallisce.",
                },
            },
        },
    },
})
