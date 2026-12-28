local _, addon = ...
-- The class quests of the Druid (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuideContent.wanted(11) then
    return
end
-- One source also names the Trolls (8) among the druids: they follow the Tauren.
local tauren, skyborne = { 6, 8 }, { 34 }

-- The visit to Dendrite that opens the Cat Form chain, and its way home.
local catStart = {
    98340,
    "The Great Cat Spirit",
    "Al 20 parla con Turak Runetotem a Thunder Bluff, poi usa Teleport: Moonglade. "
        .. "Dendrite Starblaze è al piano di sopra dell'edificio di Nighthaven.",
}
local catEnd = {
    98362,
    "To Thunder Bluff",
    "Torna da Turak Runetotem: qui impari la {forma di gatto|Cat Form}. "
        .. "Per il ritorno c'è Bunthen Plainswind, il volo gratuito dei {druidi|Druid} per Thunder Bluff.",
    pins = { { 1450, 44.3, 45.9, "Bunthen Plainswind, volo per Thunder Bluff" } },
}

-- The dive into the barrow, the same for both spirits.
local function relics(quest, name, giver)
    return {
        quest,
        name,
        "Prendi le tre reliquie nella Stormrage Barrow Den, a est del lago, senza farti vedere dagli spiriti.",
        parts = {
            {
                "Appena entri clicca la statua del gatto: la benedizione ti nasconde per 5 minuti.",
                where = "Solo la statua all'ingresso della tana.",
                sign = "hai l'effetto Feline Blessing of the Silent Shadow.",
            },
            {
                "Relic of the Claw: oltre il ponte, al centro della prima sala.",
                first = "La benedizione ancora attiva. Vale per tutte e tre le reliquie.",
                where = "Clicca la statua che la custodisce.",
                sign = "la reliquia è nelle borse.",
            },
            "Relic of the Fang: un piano sotto, in una stanzetta con una statua.",
            "Relic of the Silent Shadow: al centro della sala sotto il ponte.",
            "Esci e torna " .. giver .. ".",
        },
        items = { { 280679, 1 }, { 280502, 1 }, { 280680, 1 } },
        pins = { { 1450, 71.7, 61.9, "Statua del gatto, all'ingresso della tana" } },
        warn = "La benedizione finisce se entri in combattimento, e gli spiriti (livello 23) hanno molta vita. "
            .. "Se ti vedono, scappa e torna alla statua a riprenderla.",
    }
end

addon.ClassGuideContent.addQuests(11, {
    names = {
        [339] = "Entangling Roots",
        [467] = "Thorns",
        [740] = "Tranquility",
        [774] = "Rejuvenation",
        [783] = "Travel Form",
        [768] = "Cat Form",
        [1066] = "Aquatic Form",
        [1079] = "Rip",
        [1082] = "Claw",
        [1126] = "Mark of the Wild",
        [2637] = "Hibernate",
        [2782] = "Remove Curse",
        [2893] = "Abolish Poison",
        [5177] = "Wrath",
        [5215] = "Prowl",
        [5487] = "Bear Form",
        [6795] = "Growl",
        [6807] = "Maul",
        [8921] = "Moonfire",
        [8946] = "Cure Poison",
        [16914] = "Hurricane",
        [18960] = "Teleport: Moonglade",
    },
    chains = {
        {
            id = "bear",
            name = "{Forma di orso|Bear Form}",
            level = 10,
            group = "alone",
            icon = { spell = 5487 },
            about = "La tua prima trasformazione: molta più {armatura|Armor} e vita, per resistere e per fare il tank. "
                .. "Falla appena arrivi al 10: cambia il modo di giocare il {druido|Druid}.",
            rewards = {
                {
                    spell = 5487,
                    "La {forma di orso|Bear Form}: più vita e {armatura|Armor}, attacchi a base di {rabbia|Rage}.",
                },
                { spell = 6807, "Il colpo dell'orso: più danno e più minaccia al prossimo attacco." },
                { spell = 6795, "Costringe un nemico ad attaccarti." },
            },
            paths = {
                {
                    races = tauren,
                    steps = {
                        {
                            { 5926, 5927, 5928 },
                            "Heeding the Call",
                            "Una chiamata da Thunder Bluff: la danno la locandiera Pala, la locandiera Gryshka a Orgrimmar "
                                .. "e Gennia Runetotem a Bloodhoof Village. Ne basta una, e puoi anche andare subito "
                                .. "da Turak Runetotem, sull'Elder Rise.",
                        },
                        {
                            5922,
                            "Moonglade",
                            "Usa Teleport: Moonglade, che trovi tra le magie di {Equilibrio|Balance} o impari da Turak. "
                                .. "Entra nell'edificio davanti a te e sali: Dendrite Starblaze è al piano di sopra.",
                            where = "Teleport: Moonglade si lancia da qualsiasi punto, fuori dal combattimento.",
                            warn = "Il teletrasporto è di sola andata. Tieni pronta {la pietra del ritorno|la Hearthstone}.",
                        },
                        {
                            5930,
                            "Great Bear Spirit",
                            "Vai a nord-ovest di Moonglade e parla con il Great Bear Spirit. Leggi tutto il dialogo fino "
                                .. "all'ultima risposta, poi torna da Dendrite.",
                            where = "Solo dal Great Bear Spirit.",
                            sign = "il diario segna il passo completato. Se no, riapri il "
                                .. "dialogo e arriva all'ultima risposta.",
                        },
                        {
                            5932,
                            "Back to Thunder Bluff",
                            "Torna da Turak Runetotem. Bunthen Plainswind, a sud-ovest di Nighthaven, "
                                .. "fa volare gratis i {druidi|Druid} fino a Thunder Bluff.",
                            pins = { { 1450, 44.3, 45.9, "Bunthen Plainswind, volo per Thunder Bluff" } },
                        },
                        {
                            6002,
                            "Body and Heart",
                            "Evoca e sconfiggi Lunaclaw, livello 12, tra Mulgore e le Barrens. Al ritorno impari la forma.",
                            parts = {
                                "Raggiungi la Moonkin Stone, a ovest di Camp Taurajo, dietro la tenda a sud della strada.",
                                {
                                    "Metti Mark of the Wild e Thorns, poi usa la polvere lunare sulla pietra.",
                                    first = "La polvere lunare nelle borse.",
                                    where = "Solo accanto alla Moonkin Stone.",
                                    sign = "appare Lunaclaw e ti attacca.",
                                },
                                "Blocca Lunaclaw con Entangling Roots e colpiscilo da lontano con Moonfire e Wrath.",
                                {
                                    "Quando muore, parla con il suo spirito.",
                                    first = "Lunaclaw morto.",
                                    where = "Lo spirito appare sopra il suo corpo.",
                                    sign = "il diario segna il passo completato. Senza questo dialogo la vittoria non vale.",
                                },
                                "Torna da Turak Runetotem a Thunder Bluff.",
                            },
                            spells = { 1126, 467, 339, 8921, 5177 },
                            items = { { 15710, 1 } },
                            pins = { { 1413, 42, 60.9, "Moonkin Stone, dietro la tenda" } },
                            warn = "Arriva con vita e mana pieni. Se muori Lunaclaw può sparire: "
                                .. "abbandona la missione e riprendila da Turak.",
                        },
                    },
                },
                {
                    races = skyborne,
                    steps = {
                        {
                            94006,
                            "The Great Ursera Spirit",
                            "Prendi la missione da Lotheluum Starbreeze a Valanaar, poi raggiungi Urs'endris vicino "
                                .. "alle cascate a nord-est. Sta su un isolotto: basta una breve nuotata.",
                        },
                        {
                            94638,
                            "Strength and Mercy",
                            "Uccidi Ur'endra, livello 10, nella sua grotta sul bordo della scogliera delle Shen'dar Highlands. "
                                .. "Da Valanaar prendi il sentiero a ovest e passa il ponte di tronchi. "
                                .. "Torna da Urs'endris: impari la forma lì sul posto.",
                            spells = { 1126, 5177, 8921, 774 },
                            pins = { { 2521, 53.7, 65.1, "Grotta di Ur'endra" } },
                            warn = "La grotta si raggiunge dall'alto, dal lato nord. L'ingresso ai piedi "
                                .. "della scogliera è un altro.",
                        },
                    },
                },
            },
        },
        {
            id = "moonglade",
            name = "{Teletrasporto a Moonglade|Teleport: Moonglade}",
            level = 10,
            group = "alone",
            races = skyborne,
            icon = { spell = 18960 },
            about = "Lasciata l'isola, passa da Thunder Bluff e poi da Moonglade. "
                .. "Le missioni del 14, del 16 e del 20 partono tutte da qui.",
            rewards = {
                {
                    spell = 18960,
                    "Ti porta a Moonglade da ovunque: ti servirà per tutte le prossime forme.",
                },
            },
            steps = {
                {
                    94911,
                    "Child of Nature",
                    "Muln Earthfury, allo Skywatcher Plateau, a nord-ovest di Thunder Bluff, ti manda da Turak Runetotem. "
                        .. "Turak è sull'Elder Rise, la terrazza a est della città.",
                },
                {
                    94913,
                    "Moonglade",
                    "Usa Teleport: Moonglade, che trovi tra le magie di {Equilibrio|Balance} o impari da Turak. "
                        .. "Entra nell'edificio davanti a te e sali: Dendrite Starblaze è al piano di sopra.",
                    where = "Teleport: Moonglade si lancia da qualsiasi punto, fuori dal combattimento.",
                    warn = "Il teletrasporto è di sola andata. Tieni pronta {la pietra del ritorno|la Hearthstone}.",
                },
            },
        },
        {
            id = "poison",
            name = "Cura dei veleni",
            level = 14,
            group = "alone",
            icon = { spell = 8946 },
            about = "Insegna a togliere i veleni, da te e dai compagni. Utile in molti dungeon. "
                .. "Se aspetti il 16 la fai insieme alla {forma acquatica|Aquatic Form}: i viaggi sono gli stessi.",
            rewards = {
                { spell = 8946, "Toglie un veleno da te o da un compagno." },
                {
                    item = 15866,
                    "{Mano secondaria|Off Hand}: 1 {Intelletto|Intellect} e 1 {Spirito|Spirit}.",
                },
            },
            bring = {
                {
                    item = 2449,
                    count = 5,
                    "{Erboristeria|Herbalism} nelle Barrens, o all'asta. A volte la vende Hula'mahi {al Crocevia|a The Crossroads}.",
                },
            },
            tips = {
                "Con entrambe le catene in corso: prima Dreadmist Peak, poi il pendente nella Sludge Fen, "
                    .. "poi kodo e gazzelle. Consegni tutto a Moonglade in un solo viaggio.",
            },
            steps = {
                {
                    6126,
                    "Lessons Anew",
                    "Te la danno Hana Lighthoof allo Skywatcher Plateau, in Mulgore, o Turak Runetotem a Thunder Bluff. "
                        .. "Poi usa Teleport: Moonglade e parla con Dendrite Starblaze a Nighthaven.",
                    pins = { { 1456, 76.5, 27.2, "Turak Runetotem" } },
                },
                {
                    6127,
                    "The Principal Source",
                    "Prendi un campione d'acqua in cima a Dreadmist Peak, a nord-ovest {del Crocevia|di The Crossroads}.",
                    parts = {
                        "Sali in cima: i nemici lungo la strada sono di livello 10-12.",
                        {
                            "Entra nella pozza verde e usa la boccetta vuota che hai nelle borse.",
                            where = "Solo con i piedi nella pozza verde in cima: accanto non basta.",
                            sign = "la boccetta diventa Filled Dreadmist Peak Sampler.",
                        },
                        "Porta il campione a Tonga Runetotem, {al Crocevia|a The Crossroads}.",
                    },
                    items = { { 15843, 1 } },
                    pins = { { 1413, 48.4, 18.9, "Pozza verde, in cima" } },
                    warn = "Appena riempi la boccetta appaiono tre nemici di livello 13-14: scendi subito di corsa.",
                },
                {
                    6128,
                    "Gathering the Cure",
                    "Uccidi i Lost Barrens Kodo, livello 14-15, a ovest e a sud {del Crocevia|di The Crossroads}, finché hai 5 corni. "
                        .. "Aggiungi 5 Earthroot e porta tutto a Tonga.",
                    items = { { 2449, 5 }, { 15852, 5 } },
                    pins = {
                        { 1413, 42.1, 21, "Lost Barrens Kodo, a nord-ovest" },
                        { 1413, 54.3, 44.7, "Lost Barrens Kodo, a sud {del Crocevia|di The Crossroads}" },
                        { 1413, 51.4, 30.2, "Hula'mahi, a volte vende Earthroot" },
                    },
                },
                {
                    6129,
                    "Curing the Sick",
                    "Usa l'unguento su 10 Sickly Gazelle, a nord della strada che attraversa il Crocevia. "
                        .. "Molte sono lungo la via per Ashenvale. Poi torna a Moonglade da Dendrite.",
                    first = "Seleziona una gazzella malata: ha un effetto verde acceso.",
                    where = "Vicino alla gazzella, in qualsiasi punto delle Barrens del nord.",
                    sign = "il conto nel diario sale di uno, fino a 10.",
                    lost = "se finisci l'unguento, abbandona la missione e riprendila da chi te l'ha data.",
                    items = { { 15826, 1 } },
                    warn = "Le cariche dell'unguento sono contate: non sprecarle. Le gazzelle sono di livello 3, non colpirle.",
                },
                {
                    6130,
                    "Power over Poison",
                    "Torna da Turak Runetotem a Thunder Bluff: qui impari la magia.",
                    pins = { { 1450, 44.3, 45.9, "Bunthen Plainswind, volo per Thunder Bluff" } },
                },
            },
        },
        {
            id = "aquatic",
            name = "{Forma acquatica|Aquatic Form}",
            level = 16,
            group = "alone",
            icon = { spell = 1066 },
            about = "Respiri sott'acqua e nuoti molto più veloce. La catena è lunga e fa viaggiare parecchio, "
                .. "ma ti porti a casa anche un buon idolo.",
            rewards = {
                { spell = 1066, "Nuoti più veloce e non affoghi." },
                { item = 263411, "Idolo: ogni trasformazione costa 40 mana in meno." },
                { item = 16608, "Cintura di cuoio: 2 {Tempra|Stamina} e 2 {Intelletto|Intellect}." },
            },
            bring = {
                {
                    item = 5996,
                    count = 2,
                    "Elisir di respirazione acquatica, da un alchimista o all'asta: non obbligatorio.",
                },
            },
            tips = {
                "Le due metà del pendente si prendono nell'ordine che vuoi. Gli indizi degli abitanti di Moonglade "
                    .. "si possono saltare: i posti sono segnati qui.",
                "Metti {la pietra del ritorno|la Hearthstone} in una città prima di partire: Silverpine e le Barrens sono lontane.",
            },
            steps = {
                {
                    27,
                    "A Lesson to Learn",
                    "Prendi la missione da Turak Runetotem a Thunder Bluff, poi usa Teleport: Moonglade "
                        .. "e parla con Dendrite Starblaze. Questo passo non si può saltare.",
                },
                {
                    28,
                    "Trial of the Lake",
                    "Trova uno Shrine Bauble sul fondo del lago Elune'ara e usalo allo Shrine of Remulos.",
                    parts = {
                        "Tuffati e cerca un vaso sul fondo: cambia posto ogni volta. Respira nelle bolle che escono dal fondale.",
                        "Con lo Shrine Bauble nelle borse vai subito allo Shrine of Remulos, a ovest.",
                        {
                            "Usalo stando dentro il santuario, poi parla con Tajarri lì accanto.",
                            first = "Lo Shrine Bauble preso da meno di 5 minuti.",
                            where = "Solo dentro lo Shrine of Remulos, tra le sue colonne: se ne esci può sparire.",
                            sign = "la terra trema e sopra Tajarri compare un punto interrogativo giallo.",
                        },
                    },
                    items = { { 15877, 1 } },
                    pins = {
                        { 1450, 52.1, 53.4, "Vasi sul fondo del lago" },
                        { 1450, 54.7, 46.4, "Vasi sul fondo del lago" },
                        { 1450, 36, 41.4, "Shrine of Remulos" },
                    },
                    warn = "Lo Shrine Bauble dura solo 5 minuti: esci dall'acqua dal lato ovest e corri al santuario.",
                },
                {
                    30,
                    "Trial of the Sea Lion",
                    "Trova le due metà di un pendente in due casse sott'acqua e uniscile a Moonglade.",
                    parts = {
                        "Barrens: tuffati nello stagno della Sludge Fen, a nord, e apri la cassa sul fondo.",
                        "Silverpine: nuota al largo della costa ovest e apri la cassa sul fondo, vicino alle bolle d'aria.",
                        {
                            "Torna allo Shrine of Remulos e usa una delle due metà accanto a Remulos.",
                            first = "Entrambe le metà nelle borse.",
                            where = "Solo attaccato a Keeper Remulos: se il gioco dice che serve "
                                .. "il santuario, avvicinati ancora.",
                            sign = "le due metà diventano Pendant of the Sea Lion.",
                        },
                        "Porta il pendente a Dendrite Starblaze, a Nighthaven.",
                    },
                    items = { { 15883, 1 }, { 15882, 1 }, { 15885, 1 } },
                    pins = {
                        { 1413, 56.7, 8.3, "Cassa sul fondo dello stagno" },
                        { 1421, 29.6, 29.2, "Cassa sul fondo del mare" },
                        { 1450, 36.2, 41.8, "Remulos: qui unisci le due metà" },
                    },
                    warn = "Attorno allo stagno ci sono molti Venture Co. Drudger, livello 14. A Silverpine, "
                        .. "se appare la barra della fatica, sei troppo al largo: torna indietro.",
                },
                {
                    31,
                    "Aquatic Form",
                    "Mostra il pendente a Turak Runetotem a Thunder Bluff: qui impari la forma.",
                    items = { { 15885, 1 } },
                    pins = { { 1450, 44.3, 45.9, "Bunthen Plainswind, volo per Thunder Bluff" } },
                },
            },
        },
        {
            id = "cat",
            name = "{Forma di gatto|Cat Form}",
            level = 20,
            group = "alone",
            icon = { spell = 768 },
            about = "La forma per fare danno in mischia e muoverti invisibile: la migliore per salire di livello. "
                .. "Falla appena arrivi al 20. Non serve un gruppo: è una prova di furtività.",
            rewards = {
                {
                    spell = 768,
                    "La {forma di gatto|Cat Form}: {energia|Energy}, punti combo e colpi rapidi.",
                },
                { spell = 5215, "Ti muovi invisibile e scegli chi attaccare." },
                { spell = 1082, "Il colpo che accumula punti combo." },
                { spell = 1079, "Consuma i punti combo e fa sanguinare il nemico." },
            },
            tips = {
                "Dopo la forma passa dall'istruttore: Shred si compra lì, già al 20, e da dietro fa molto più danno di Claw.",
                "Se una statua non ti dà la reliquia aspetta qualche secondo e riprova: può averla appena usata un altro {druido|Druid}.",
                "In compagnia di altri {druidi|Druid} ognuno prende le proprie reliquie, quindi potete entrare insieme.",
            },
            paths = {
                {
                    races = tauren,
                    steps = {
                        catStart,
                        {
                            98405,
                            "The Great Cat Spirit",
                            "Il Great Cat Spirit è su una collina nel sud di Moonglade, sopra il ponte. "
                                .. "Parlaci per avere la prova.",
                        },
                        relics(98342, "The Great Cat Spirit", "dal Great Cat Spirit"),
                        {
                            98739,
                            "Blessings of the Great Cat Spirit",
                            "Porta la benedizione dello spirito a Dendrite Starblaze, a Nighthaven.",
                        },
                        catEnd,
                    },
                },
                {
                    races = skyborne,
                    steps = {
                        catStart,
                        {
                            98341,
                            "The Great Windborne Cat Spirit",
                            "Gli Skyborne hanno uno spirito diverso: l'Avatar of Saeyleenan, sulla riva sud del lago. "
                                .. "Parlaci per avere la prova.",
                            warn = "Il Great Cat Spirit sulla collina più a est è per i Tauren: a te non dà nulla.",
                        },
                        relics(98404, "The Great Windborne Cat Spirit", "dall'Avatar of Saeyleenan"),
                        {
                            98738,
                            "Blessings of the Great Windborne Cat Spirit",
                            "Porta la benedizione dello spirito a Dendrite Starblaze, a Nighthaven.",
                        },
                        catEnd,
                    },
                },
            },
        },
        {
            id = "guardians",
            name = "La saggezza dei guardiani",
            level = 40,
            group = "help",
            icon = { item = 219326 },
            about = "Tre santuari in tre zone, ognuno con una prova e un avatar di livello 50 da sconfiggere. "
                .. "Si può iniziare al 40, ma gli avatar sono duri: da solo conviene aspettare qualche livello.",
            rewards = {
                {
                    item = 219326,
                    "{Monile|Trinket}: a volte pianta un seme nel nemico. Se muore entro 30 secondi cresce un albero che cura.",
                },
            },
            tips = {
                "Tra una zona e l'altra controlla nel diario che il guardiano risulti completato.",
            },
            steps = {
                {
                    81924,
                    "Wisdom of the Guardians",
                    "Prendila da Tyrisius, a Feralas. Supera la prova dei tre santuari, nell'ordine che vuoi, "
                        .. "e torna da lui. Hurricane si impara al 40: passa dall'istruttore prima di partire.",
                    parts = {
                        {
                            "Feralas: tocca lo Shrine of the Warden. Fatti rimpicciolire da un Gordunni Warlock e togli "
                                .. "la maledizione con Remove Curse.",
                            first = "Tocca prima il santuario: l'effetto Duty of the Warden "
                                .. "deve restare attivo mentre ti curi.",
                            where = "La maledizione si toglie in qualsiasi punto, anche accanto ai "
                                .. "mob: non serve tornare al santuario.",
                            sign = "torni alla tua grandezza normale.",
                        },
                        {
                            "Feralas: fatti avvelenare da una Zukk'ash Wasp e usa Abolish Poison. Ricevi il Mark of the Warden.",
                            first = "L'effetto Duty of the Warden ancora attivo.",
                            where = "Anche il veleno si toglie in qualsiasi punto.",
                            sign = "ricevi l'effetto Mark of the Warden. Arriva solo dopo entrambe le cure.",
                        },
                        {
                            "Feralas: torna al santuario e sconfiggi il Treant Avatar.",
                            first = "L'effetto Mark of the Warden attivo.",
                            where = "Solo accanto allo Shrine of the Warden.",
                            sign = "appare il Treant Avatar.",
                        },
                        {
                            "Hinterlands: tocca lo Shrine of the Moon e restaci accanto. Lancia Tranquility, poi subito "
                                .. "Hurricane, e sconfiggi il Moonkin Avatar.",
                            first = "Tocca il santuario prima di lanciare le due magie.",
                            where = "Solo accanto allo Shrine of the Moon: lontano non vale.",
                            sign = "appare il Moonkin Avatar.",
                        },
                        {
                            "Azshara: tocca lo Shrine of the Beast, poi uccidi un Child of Apa'ro in {forma di gatto o orso|Cat Form o Bear Form}, "
                                .. "solo con attacchi fisici, e prendi il Sacred Stag Heart.",
                            first = "Tocca il santuario prima di cacciare.",
                            where = "Vale qualsiasi Child of Apa'ro, dove lo trovi.",
                            sign = "hai Sacred Stag Heart nelle borse. Se manca, uccidine un altro senza magie.",
                        },
                        {
                            "Azshara: usa il cuore al santuario e sconfiggi l'Hippogryph Avatar.",
                            first = "Sacred Stag Heart nelle borse.",
                            where = "Solo accanto allo Shrine of the Beast.",
                            sign = "appare l'Hippogryph Avatar.",
                        },
                    },
                    spells = { 2782, 2893, 740, 16914 },
                    pins = {
                        { 1444, 58.6, 52.2, "Shrine of the Warden" },
                        { 1444, 61.3, 56, "Gordunni Warlock, livello 43-44" },
                        { 1444, 75, 62.7, "Zukk'ash Wasp, livello 44-45" },
                        { 1425, 66.2, 53.1, "Shrine of the Moon" },
                        { 1447, 34.6, 49, "Shrine of the Beast" },
                        { 1447, 43.2, 33, "Child of Apa'ro, livello 50" },
                    },
                    warn = "Contro il veleno vale solo Abolish Poison: Cure Poison non fa avanzare la prova.",
                },
            },
        },
        {
            id = "temple",
            name = "Il veleno di Torwa",
            level = 50,
            group = "dungeon",
            icon = { item = 22274 },
            about = "La missione di classe più ricca: tre passi a Un'Goro e uno nel Sunken Temple, "
                .. "per tre oggetti rari adatti a ogni specializzazione.",
            rewards = {
                {
                    item = 22274,
                    "{Per gatto e orso|Per Cat e Bear}: 17 {Forza|Strength}, 16 {Agilità|Agility}, 13 {Tempra|Stamina}.",
                },
                { item = 22272, "Per curare: fino a 44 cure in più e mana ogni 5 secondi." },
                {
                    item = 22458,
                    "Per {Equilibrio|Balance} e cure: 60 {potere magico|Spell Power}, 1% {critico|Crit}.",
                },
            },
            tips = {
                "Trova prima un gruppo per il Sunken Temple: il sotterraneo con Atal'alarion spesso si salta, "
                    .. "quindi chiedi subito se il gruppo lo fa.",
            },
            steps = {
                {
                    9063,
                    "Torwa Pathfinder",
                    "Te la danno Turak Runetotem a Thunder Bluff o Loganaar a Moonglade. Puoi anche andare subito "
                        .. "da Torwa Pathfinder, nell'angolo sud-est di Un'Goro.",
                    pins = { { 1456, 76.5, 27.2, "Turak Runetotem" } },
                },
                {
                    9052,
                    "Bloodpetal Poison",
                    "Raccogli 8 Bloodcap dai germogli di Bloodpetal, sparsi in tutto il cratere, e 8 pungiglioni "
                        .. "dalle vespe Gorishi, livello 51-53, intorno alla Slithering Scar, a sud.",
                    items = { { 22434, 8 }, { 22435, 8 } },
                    pins = {
                        { 1449, 50.1, 76, "Gorishi Wasp, fuori dal nido" },
                        { 1449, 47.6, 86.7, "Gorishi Stinger, a sud" },
                    },
                    warn = "Le vespe avvelenano e portano una malattia: resta ai bordi del nido. "
                        .. "Se non ne vedi, uccidi gli altri insetti: rinascono negli stessi posti.",
                },
                {
                    9051,
                    "Toxic Test",
                    "Pungi un Devilsaur con il Devilsaur Barb e torna da Torwa. Vale uno qualsiasi e non devi ucciderlo.",
                    parts = {
                        "Addormentalo da lontano con Hibernate.",
                        {
                            "Avvicinati e usa su di lui il Devilsaur Barb, che hai nelle borse.",
                            where = "Su un Devilsaur qualsiasi di Un'Goro, da vicino.",
                            sign = "il diario segna il Devilsaur punto: puoi scappare subito.",
                        },
                        "Scappa subito in {forma di viaggio|Travel Form}.",
                    },
                    spells = { 2637, 783 },
                    items = { { 22432, 1 } },
                    pins = {
                        { 1449, 57.3, 61.7, "Ironhide Devilsaur, il più vicino" },
                        { 1449, 50.1, 60.7, "Tyrant Devilsaur" },
                        { 1449, 74.2, 33, "Tyrant Devilsaur, a nord-est" },
                    },
                    warn = "Sono d'élite, livello 54-56, e la puntura può svegliarli. Hibernate a volte fallisce: "
                        .. "lancialo da lontano e tieni libera la via di fuga.",
                },
                {
                    9053,
                    "A Better Ingredient",
                    "Prendi la Putrid Vine da Atal'alarion, il guardiano del sotterraneo del Sunken Temple.",
                    parts = {
                        "Libera i sei balconi del corridoio ad anello e la sala in basso.",
                        {
                            "Clicca le statue di serpente in quest'ordine: sud, nord, sud-ovest, sud-est, nord-ovest, nord-est.",
                            first = "I balconi liberi dai nemici.",
                            where = "Solo le sei statue del corridoio ad anello.",
                            sign = "ogni statua giusta si accende di verde.",
                        },
                        {
                            "In basso appare Atal'alarion: uccidilo e prendi la Putrid Vine.",
                            first = "Tutte e sei le statue accese.",
                            where = "Nella pozza in basso, al centro.",
                            sign = "Putrid Vine è nelle borse.",
                        },
                        "Torna da Torwa, a Un'Goro.",
                    },
                    items = { { 22444, 1 } },
                    group = "dungeon",
                    dungeon = "sunkenTemple",
                    boss = 8580,
                    warn = "Atal'alarion stordisce e scaglia lontano: combatti con le spalle al muro. "
                        .. "Se sbagli l'ordine delle statue prendi una maledizione e si ricomincia.",
                },
            },
        },
        {
            id = "book",
            name = "Il libro di Dire Maul",
            level = 54,
            group = "dungeon",
            icon = { item = 18470 },
            about = "Un libro per soli {druidi|Druid} che cade di rado a Dire Maul, scambiabile per un {monile|Trinket}. "
                .. "Non è legato: chi non lo trova può comprarlo all'asta.",
            rewards = {
                {
                    item = 18470,
                    "{Monile|Trinket} per chi cura: cure in più e 15 {resistenza alla Natura|Nature Resistance}.",
                },
            },
            tips = {
                "Per la biblioteca serve la Crescent Key, che si prende da Pusillin a Dire Maul East. "
                    .. "In alternativa la apre un {ladro|Rogue} con 295 di {scasso|Lockpicking}.",
            },
            steps = {
                {
                    7506,
                    "The Emerald Dream...",
                    "Porta il libro The Emerald Dream a Lorekeeper Javon, nella biblioteca di Dire Maul.",
                    where = "Il libro si apre ovunque, anche fuori da Dire Maul. Si consegna solo nella biblioteca.",
                    sign = "la missione entra nel diario dopo il clic sul libro.",
                    parts = {
                        "Trova il libro nelle tre ali di Dire Maul, oppure compralo all'asta.",
                        "Cliccalo nelle borse: è il libro che fa partire la missione.",
                        "Entra da Dire Maul North e apri la biblioteca, l'Athenaeum. Javon è lì.",
                    },
                    items = { { 18364, 1 } },
                    group = "dungeon",
                    dungeon = "direMaulNorth",
                    warn = "Il libro può cadere da molti nemici delle tre ali, ma è raro: non fare Dire Maul solo per quello.",
                },
            },
        },
    },
})
