local _, addon = ...
-- The class quests of the Rogue (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuideContent.wanted(4) then
    return
end
local spells = {
    stealth = 1784,
    pocket = 921,
    lock = 1804,
    sap = 6770,
    sprint = 2983,
    evasion = 5277,
    ambush = 8676,
    rupture = 1943,
    evis = 6761,
    distract = 1725,
    vanish = 1856,
    traps = 2836,
    kidney = 408,
    poisons = 2842,
}
-- What several chains ask for.
local tools = {
    item = 5060,
    "Li vende Rekkul nella Cleft of Shadow di Orgrimmar, o Ezekiel Graves a Undercity. Non si consumano.",
}
local powder = {
    item = 5140,
    count = 5,
    "Serve per Vanish. La vendono Rekkul a Orgrimmar ed Ezekiel Graves a Undercity.",
}

addon.ClassGuideContent.addQuests(4, {
    names = {
        [spells.stealth] = "Stealth",
        [spells.pocket] = "Pick Pocket",
        [spells.lock] = "Pick Lock",
        [spells.sap] = "Sap",
        [spells.sprint] = "Sprint",
        [spells.evasion] = "Evasion",
        [spells.ambush] = "Ambush",
        [spells.rupture] = "Rupture",
        [spells.evis] = "Eviscerate",
        [spells.distract] = "Distract",
        [spells.vanish] = "Vanish",
        [spells.traps] = "Detect Traps",
        [spells.kidney] = "Kidney Shot",
        [spells.poisons] = "Poisons",
    },
    chains = {
        {
            id = "cunning",
            name = "Il primo pugnale",
            level = 10,
            group = "alone",
            icon = { item = 7298 },
            about = "Un buon pugnale per i primi livelli e l'ingresso tra i {ladri|Rogue} dell'{Orda|Horde}. "
                .. "I nemici sono di livello 13: all'11 o al 12 è molto più facile.",
            rewards = { { item = 7298, "Pugnale: con questo Backstab e Ambush colpiscono più forte." } },
            tips = {
                "Impara Pick Pocket dall'istruttore prima di partire: si usa in Stealth, alle spalle del bersaglio.",
            },
            paths = {
                {
                    races = { 2 },
                    steps = {
                        {
                            1859,
                            "Therzok",
                            "Parla con Therzok nella Cleft of Shadow, il quartiere buio di Orgrimmar.",
                        },
                        {
                            1963,
                            "The Shattered Hand",
                            "Uccidi il troll Tazan, tra i pirati a sud di Ratchet, e porta la sua borsa a Therzok.",
                            items = { { 7209, 1 } },
                            spells = { spells.stealth, spells.sap },
                            warn = "I pirati sono fitti: avvicinati in Stealth e attira Tazan lontano dagli altri.",
                        },
                        {
                            1858,
                            "The Shattered Hand",
                            "La borsa è chiusa e la chiave l'ha Gamon, il tauren nella locanda di Orgrimmar.",
                            parts = {
                                "Nella locanda della Valley of Strength entra in Stealth e mettiti dietro Gamon.",
                                {
                                    "Usa Pick Pocket per prendere Tazan's Key.",
                                    first = "Resta in Stealth e usa l'abilità dalla barra: il clic destro lo attacca.",
                                    where = "Solo da Gamon.",
                                    sign = "la chiave va nel portachiavi accanto alle borse. Se trovi solo monete "
                                        .. "l'ha già derubato un altro: aspetta che ricompaia.",
                                },
                                {
                                    "Apri la borsa di Tazan con la chiave: dentro c'è Tazan's Logbook.",
                                    first = "La chiave già presa.",
                                    where = "Ovunque: la borsa si apre dove vuoi.",
                                    sign = "Tazan's Logbook è nelle borse.",
                                },
                                "Porta il registro a Therzok e ricevi il pugnale.",
                            },
                            items = { { 7295, 1 } },
                            spells = { spells.stealth, spells.pocket },
                            pins = { { 1454, 54, 68, "Gamon, nella locanda" } },
                        },
                    },
                },
                {
                    races = { 8 },
                    steps = {
                        {
                            1963,
                            "The Shattered Hand",
                            "Prendila da Therzok nella Cleft of Shadow di Orgrimmar. Uccidi il troll Tazan, tra i pirati "
                                .. "a sud di Ratchet, e riporta la sua borsa.",
                            items = { { 7209, 1 } },
                            spells = { spells.stealth, spells.sap },
                            warn = "I pirati sono fitti: avvicinati in Stealth e attira Tazan lontano dagli altri.",
                        },
                        {
                            1858,
                            "The Shattered Hand",
                            "La borsa è chiusa e la chiave l'ha Gamon, il tauren nella locanda di Orgrimmar.",
                            parts = {
                                "Nella locanda della Valley of Strength entra in Stealth e mettiti dietro Gamon.",
                                {
                                    "Usa Pick Pocket per prendere Tazan's Key.",
                                    first = "Resta in Stealth e usa l'abilità dalla barra: il clic destro lo attacca.",
                                    where = "Solo da Gamon.",
                                    sign = "la chiave va nel portachiavi accanto alle borse. Se trovi solo monete "
                                        .. "l'ha già derubato un altro: aspetta che ricompaia.",
                                },
                                {
                                    "Apri la borsa di Tazan con la chiave: dentro c'è Tazan's Logbook.",
                                    first = "La chiave già presa.",
                                    where = "Ovunque: la borsa si apre dove vuoi.",
                                    sign = "Tazan's Logbook è nelle borse.",
                                },
                                "Porta il registro a Therzok e ricevi il pugnale.",
                            },
                            items = { { 7295, 1 } },
                            spells = { spells.stealth, spells.pocket },
                            pins = { { 1454, 54, 68, "Gamon, nella locanda" } },
                        },
                    },
                },
                {
                    races = { 5 },
                    steps = {
                        {
                            1885,
                            "Mennet Carkad",
                            "Parla con Mennet Carkad nel Rogues' Quarter di Undercity.",
                        },
                        {
                            1886,
                            "The Deathstalkers",
                            "Uccidi Astor Hadren, un messaggero di livello 13, e prendi la sua lettera.",
                            items = { { 7231, 1 } },
                            spells = { spells.stealth },
                            warn = "Astor cammina avanti e indietro sulla strada tra il Sepulcher e Brill: "
                                .. "se non è sul punto segnato, segui la strada.",
                        },
                        {
                            1898,
                            "The Deathstalkers",
                            "Porta la lettera ad Andron Gant, nella sua bottega vicino all'Apothecarium: "
                                .. "ti prenderà per il messaggero.",
                        },
                        {
                            1899,
                            "The Deathstalkers",
                            "Prendi il registro dalla libreria alle spalle di Andron e portalo a Mennet Carkad.",
                            items = { { 7294, 1 } },
                        },
                        {
                            1978,
                            "The Deathstalkers",
                            "Consegna il registro a Varimathras, accanto a Lady Sylvanas nel Royal Quarter, "
                                .. "e ricevi il pugnale.",
                        },
                    },
                },
            },
        },
        {
            id = "lockpicking",
            name = "Scuola di scasso",
            level = 16,
            group = "alone",
            icon = { spell = spells.lock },
            about = "Porta {lo Scasso|Lockpicking} a 80, che serve per la missione dei veleni del livello 20. "
                .. "Falla tra il 18 e il 20, così le fai una dopo l'altra.",
            rewards = {
                { item = 7676, "Dieci tazze: ognuna ridà subito 100 {energia|Energy}." },
                { item = 5060, "Gli attrezzi per aprire le serrature, gratis dalla macchina di Wrenix." },
            },
            tips = {
                "Impara Pick Lock dall'istruttore prima di partire: senza, la macchina di Wrenix non dà nulla.",
                "Lo scasso sale solo aprendo serrature. Dopo la nave continua con i forzieri sott'acqua "
                    .. "di Zoram Strand, ad Ashenvale, fino a 110.",
            },
            steps = {
                {
                    { 2380, 2378 },
                    "To Orgrimmar!",
                    "Parla con Shenthul nella Cleft of Shadow. Se sei già a Orgrimmar puoi andare subito da lui.",
                },
                {
                    2379,
                    "Zando'zan",
                    "Zando'zan è nella stessa grotta, a pochi passi da Shenthul.",
                },
                {
                    2382,
                    "Wrenix of Ratchet",
                    "Raggiungi Wrenix the Wretched a Ratchet, sulla costa delle Barrens.",
                },
                {
                    2381,
                    "Plundering the Plunderers",
                    "Ruba il tesoro dei pirati dalla nave a sud di Ratchet e portalo a Wrenix.",
                    parts = {
                        {
                            "Usa la macchina accanto a Wrenix e prendi i Thieves' Tools e l'E.C.A.C.",
                            where = "Solo la macchina accanto a Wrenix.",
                            sign = "hai entrambi gli oggetti nelle borse.",
                        },
                        "Sali in Stealth sulla nave e apri le casse di prova finché lo scasso arriva a 80.",
                        {
                            "Scendi in fondo alla stiva e apri lo scrigno: esce Polly, un pappagallo di livello 50.",
                            first = "L'E.C.A.C. già pronto sulla barra.",
                            where = "Solo lo scrigno in fondo alla stiva. Aprilo una volta sola: ogni "
                                .. "apertura fa uscire un altro pappagallo.",
                            sign = "appare Polly.",
                        },
                        {
                            "Usa subito l'E.C.A.C. su Polly: torna di livello 18 e si può uccidere.",
                            first = "Polly selezionata.",
                            where = "Vicino a lei, senza muri in mezzo.",
                            sign = "Polly si rimpicciolisce e il suo livello scende a 18.",
                        },
                        "Prendi il tesoro dal pappagallo e torna da Wrenix.",
                    },
                    items = { { 7968, 1 } },
                    spells = { spells.stealth, spells.lock },
                    pins = {
                        { 1413, 63.1, 36.3, "Macchina di Wrenix" },
                        { 1413, 65, 45.4, "Scrigno nella stiva" },
                    },
                    warn = "Tieni l'E.C.A.C. sulla barra prima di aprire lo scrigno: senza, Polly uccide in pochi colpi.",
                },
            },
        },
        {
            id = "deathstalkerTools",
            name = "Le carte di Dalaran",
            level = 16,
            races = { 5 },
            group = "alone",
            icon = { item = 7309 },
            about = "Due incarichi in Silverpine Forest, solo per i {Non morti|Undead}. "
                .. "Danno circa 2.400 punti esperienza: conviene se stai già salendo di livello lì.",
            rewards = { { item = 5060, "Gli attrezzi per aprire le serrature: li dà Estelle Gendry." } },
            steps = {
                {
                    1998,
                    "Fenwick Thatros",
                    "Uccidi Fenwick Thatros, livello 16, vicino al vecchio molo di Silverpine Forest. "
                        .. "Riporta la sua testa a Mennet Carkad.",
                    items = { { 7306, 1 } },
                    spells = { spells.stealth, spells.sap },
                },
                {
                    1999,
                    "Tools of the Trade",
                    "Ruba il rapporto dalla cassaforte dei maghi ad Ambermill, nel sud di Silverpine Forest.",
                    parts = {
                        "Passa da Estelle Gendry, a Undercity, e fatti dare gli attrezzi.",
                        "Entra ad Ambermill in Stealth e raggiungi la cassaforte.",
                        {
                            "Aprila con Pick Lock, prendi il rapporto e torna da Mennet Carkad.",
                            first = "Gli attrezzi di Estelle nelle borse.",
                            where = "La cassaforte è al piano di sopra, nell'angolo della stanza sul retro.",
                            sign = "Dalaran Status Report è nelle borse.",
                        },
                    },
                    items = { { 7309, 1 } },
                    spells = { spells.stealth, spells.lock },
                    pins = { { 1458, 78.2, 76.3, "Estelle Gendry" } },
                    warn = "I maghi si aiutano tra loro: usa Sap su chi sta vicino alla cassaforte. "
                        .. "Se la serratura è troppo difficile, allenati sulla nave a sud di Ratchet.",
                },
            },
        },
        {
            id = "poisons",
            name = "I veleni",
            level = 20,
            group = "alone",
            icon = { spell = spells.poisons },
            about = "La missione più importante del {Ladro|Rogue}: insegna a preparare i veleni per le armi. "
                .. "Falla appena puoi; al 22, con Vanish, la torre è molto più facile.",
            rewards = {
                {
                    spell = spells.poisons,
                    "Puoi preparare i veleni da mettere sulle armi: più danni in ogni combattimento.",
                },
                { item = 18160, "La ricetta della bevanda che ridà 100 {energia|Energy}." },
                { item = 8095, "Cura il veleno preso nella torre." },
            },
            bring = {
                tools,
                powder,
                {
                    item = 2928,
                    count = 5,
                    "Per il primo Instant Poison, appena impari i veleni. Da Rekkul a Orgrimmar.",
                },
                { item = 3371, count = 5, "Le fiale vuote per il primo veleno. Da Rekkul a Orgrimmar." },
            },
            tips = {
                "Serve lo scasso a 80: se non ci sei, apri prima le casse di prova sulla nave a sud di Ratchet.",
                "I nemici della torre sono indeboliti: Ambush, Rupture ed Eviscerate valgono più dei colpi normali.",
            },
            steps = {
                {
                    2460,
                    "The Shattered Salute",
                    "Seleziona Shenthul nella Cleft of Shadow e scrivi /salute in chat.",
                    warn = "Aspetta che ti saluti lui. Se la missione non si completa, abbandonala e riprendila.",
                },
                {
                    2458,
                    "Deep Cover",
                    "Vai alla torre della Venture Co., nel nord delle Barrens, e fatti riconoscere da Taskmaster Fizzule.",
                    parts = {
                        "Fermati appena vedi la torre, lontano da Fizzule.",
                        {
                            "Usa la Flare Gun due volte e aspetta che il nome di Fizzule diventi verde.",
                            first = "Seleziona Fizzule prima di sparare.",
                            where = "Da dove vedi Fizzule, restando lontano: sta fuori dalla torre, sotto il grande albero.",
                            sign = "il suo nome passa da rosso a verde.",
                        },
                        {
                            "Avvicinati, selezionalo e scrivi /salute.",
                            first = "Il nome di Fizzule verde.",
                            where = "Vicino, davanti a lui. Se non succede nulla, fai un passo avanti e saluta di nuovo.",
                            sign = "sopra la sua testa compare un punto interrogativo giallo.",
                        },
                    },
                    items = { { 8051, 1 } },
                    warn = "Fizzule è un élite di livello 30: se salti i due razzi o l'ordine è sbagliato ti attacca.",
                },
                {
                    2478,
                    "Mission: Possible But Not Probable",
                    "Ruba la chiave, ripulisci la torre, uccidi Gallywix e svuota la sua cassetta.",
                    parts = {
                        {
                            "Con Pick Pocket prendi la chiave a Foreman Silixiz, alla torre.",
                            first = "In Stealth, alle sue spalle.",
                            where = "Solo da Silixiz, fuori dalla torre.",
                            sign = "hai Silixiz's Tower Key.",
                        },
                        {
                            "Piano terra: due Drone di livello 25. Uccidili con Ambush.",
                            where = "Solo i nemici dentro la torre: quelli di ronda fuori non contano.",
                            sign = "il conto nel diario sale. Vale anche per i due piani sopra.",
                        },
                        "Secondo piano: due Patroller. Basta Rupture su ognuno.",
                        "Terzo piano: due Lookout. Basta un Eviscerate.",
                        "In cima: Gallywix, élite di livello 23. Apri con Ambush, poi Evasion. Al 22 Vanish e un altro Ambush.",
                        {
                            "Prendi la testa di Gallywix, poi apri la cassetta accanto a lui e torna da Shenthul.",
                            first = "Scasso almeno a 75 e la testa di Gallywix già presa.",
                            sign = "hai nelle borse la testa e la Cache of Zanzil's Altered Mixture.",
                        },
                    },
                    items = { { 8072, 1 }, { 8074, 1 }, { 8073, 1 } },
                    spells = {
                        spells.pocket,
                        spells.ambush,
                        spells.rupture,
                        spells.evis,
                        spells.evasion,
                        spells.vanish,
                        spells.lock,
                    },
                    pins = {
                        { 1413, 54.8, 6, "Foreman Silixiz" },
                        { 1413, 54.8, 5.6, "Gallywix, in cima alla torre" },
                    },
                    warn = "Apri la cassetta per ultima: ti avvelena, toglie {agilità|Agility} e rovina lo Stealth, anche dopo la morte.",
                    lost = "Silixiz lascia la chiave solo con Pick Pocket. Se ha le tasche vuote, uccidilo e aspetta che torni.",
                },
                {
                    2479,
                    "Hinott's Assistance",
                    "Porta il campione a Serge Hinott, a Tarren Mill. Prendi lo zeppelin per Undercity, "
                        .. "poi scendi a sud attraverso Silverpine Forest.",
                    warn = "Il veleno resta: finché non sei guarito non contare sullo Stealth, segui le strade.",
                },
                {
                    2480,
                    "Hinott's Assistance",
                    "Aspetta accanto a Hinott che finisca la cura. Impari i veleni e ricevi l'olio.",
                    parts = {
                        {
                            "Resta vicino a lui finché la missione risulta completata, poi consegnala.",
                            where = "Solo accanto a Hinott, a Tarren Mill.",
                        },
                        {
                            "Usa Hinott's Oil per togliere il veleno preso nella torre.",
                            where = "Ovunque.",
                            sign = "l'effetto Touch of Zanzil sparisce.",
                        },
                    },
                },
            },
        },
        {
            id = "xelthos",
            name = "Il corno di Xelthos",
            level = 20,
            group = "solo",
            icon = { item = 277210 },
            about = "Un furto in Shadowfang Keep, da soli e in Stealth, senza combattere. "
                .. "Apre anche la missione della spada del livello 30.",
            rewards = {
                {
                    item = 277210,
                    "Anello con {agilità|Agility}, {tempra|Stamina} e {impatto|Hit}: resta buono per molti livelli.",
                },
            },
            bring = { powder },
            tips = {
                "I nemici sono élite: con pochi punti in Master of Deception, al 20, ti vedono spesso. Al 22 o 23 è più facile.",
                "Esci dal gruppo prima di entrare: la missione si completa solo da soli.",
            },
            steps = {
                {
                    78261,
                    "The Horn of Xelthos",
                    "Al 20 passa da una capitale: per posta arriva la lettera di C. Prendi la missione dalla cassetta "
                        .. "nella casa a destra dell'ingresso di Pyrewood Village, poi ruba il corno.",
                    first = "Esci dal gruppo: questa missione vale solo da soli.",
                    parts = {
                        "Per la porta del cortile, prima del 22: ruba un Venture Co. Work Order ai goblin di Windshear Crag "
                            .. "e portalo a Veenix, che ti dà una Breaching Charge.",
                        "Dal 22, senza carica: libera Deathstalker Adamant dalla cella. Apre lui la porta, tu esci dal "
                            .. "combattimento con Vanish.",
                        {
                            "Nella cucina usa Pick Pocket su Gemela: ha metà della chiave.",
                            where = "Solo da Gemela.",
                            sign = "hai Sister's Half-Key.",
                        },
                        {
                            "Nella rocca, in cima alle scale, usa Pick Pocket su Gefell: ha l'altra metà.",
                            where = "Solo da Gefell.",
                            sign = "hai Brother's Half-Key.",
                        },
                        {
                            "Unisci le due metà in un angolo tranquillo: ti toglie dallo Stealth.",
                            first = "Entrambe le metà nelle borse.",
                            where = "Ovunque, non c'è un punto preciso.",
                            sign = "le due metà diventano Twin Key.",
                        },
                        {
                            "Torna nel cortile, entra nelle stalle e apri l'Ornamented Chest.",
                            first = "Twin Key nelle borse.",
                            where = "Il forziere è in fondo alle stalle, dietro il fieno.",
                            sign = "il corno è nelle borse.",
                        },
                        {
                            "Porta il corno alla cassetta di Pyrewood Village.",
                            where = "Solo la cassetta da cui hai preso la missione.",
                        },
                    },
                    items = { { 210183, 1 } },
                    spells = { spells.stealth, spells.pocket, spells.distract, spells.vanish },
                    dungeon = "shadowfangKeep",
                    pins = {
                        { 1442, 66.4, 52.5, "Goblin con il Work Order" },
                        { 1442, 58.2, 51.7, "Veenix" },
                    },
                    warn = "Non uccidere Gemela e Gefell: le metà della chiave si prendono dalle loro tasche.",
                },
                {
                    78307,
                    "The Horn of Xelthos",
                    "Passa da una capitale e leggi la nuova lettera, poi torna alla cassetta: dentro c'è l'anello.",
                    where = "Basta entrare in una capitale: la lettera arriva automaticamente.",
                    sign = "vicino alla minimappa compare l'icona della posta e la lettera è firmata C.",
                },
            },
        },
        {
            id = "ravenholdt",
            name = "Ravenholdt Manor",
            level = 24,
            group = "alone",
            icon = { item = 17125 },
            about = "La casa segreta dei {ladri|Rogue}, sulle colline tra Hillsbrad e Alterac. "
                .. "Da qui partono le missioni contro il Syndicate e quella del 45, e qui si consegnano la Azure Key e i Junkbox.",
            rewards = {
                {
                    icon = { item = 17125 },
                    "Apre Ravenholdt Manor e le sue missioni. Dà anche 1.950 punti esperienza.",
                },
            },
            tips = {
                "Impara prima Detect Traps dall'istruttore: il sentiero è pieno di trappole.",
                "Non attaccare nessuno al maniero: perdi reputazione con tutta la casa.",
            },
            steps = {
                {
                    6681,
                    "The Manor, Ravenholdt",
                    "Parla con un istruttore dei {ladri|Rogue} in una capitale per avere la Elegant Letter: leggila e parte la missione. "
                        .. "Poi trova il maniero.",
                    parts = {
                        "Vola a Tarren Mill e vai a est, verso le montagne sopra Durnholde Keep.",
                        "Prendi il sentiero nascosto a nord della fortezza e seguilo senza tagliare.",
                        "Passa vicino al forziere all'inizio della galleria, senza aprirlo.",
                        "Attraversa la galleria: Fahrad è dentro il maniero.",
                    },
                    items = { { 17125, 1 } },
                    spells = { spells.traps },
                    pins = {
                        { 1424, 75, 24, "Inizio del sentiero" },
                        { 1424, 78.6, 17.8, "Galleria" },
                    },
                    warn = "Il forziere nella galleria è una trappola: lascialo chiuso.",
                },
                {
                    6701,
                    "Syndicate Emblems",
                    "Facoltativo: porta gli stemmi del Syndicate a una guardia davanti al maniero. Alza la reputazione e si può ripetere.",
                    items = { { 17124, 1 } },
                    spells = { spells.pocket },
                    pins = { { 1424, 78.7, 46.3, "Durnholde Keep, livello 20-24" } },
                },
            },
        },
        {
            id = "syndicate",
            name = "Contro il Syndicate",
            level = 24,
            group = "alone",
            icon = { item = 275706 },
            about = "Sette missioni di Ravenholdt tra Hillsbrad, Alterac e Arathi: spie, furti e un travestimento. "
                .. "Solo la prima è adatta al 24, le altre vanno bene dal 30 al 36.",
            rewards = {
                {
                    icon = { item = 275706 },
                    "Circa 19.500 punti esperienza in tutto, monete e reputazione con Ravenholdt.",
                },
            },
            tips = {
                "Prendi da Myrokos Silentform tutte le missioni disponibili: Barton e le rovine di Alterac sono vicini.",
                "Tieni il Syndicate Uniform fino alla fine: Myrokos lo ritira con l'ultima missione.",
            },
            steps = {
                {
                    96779,
                    "Syndicate Sabotage",
                    "Uccidi Lord Tomas, livello 24, dentro Durnholde Keep.",
                    spells = { spells.stealth, spells.sap },
                    warn = "Può trovarsi in più punti della fortezza: se una stanza è vuota controlla le altre.",
                },
                {
                    96781,
                    "What's the Big Idea?",
                    "Ruba il rapporto dalle tasche di Barton, a Strahnbrad, e portalo a Myrokos.",
                    first = "In Stealth, alle sue spalle.",
                    where = "Solo da Barton.",
                    sign = "il rapporto è nelle borse.",
                    items = { { 275482, 1 } },
                    spells = { spells.stealth, spells.pocket },
                    level = 30,
                    after = {},
                    warn = "Non ucciderlo: il rapporto si prende solo con Pick Pocket. Barton è di livello 36.",
                },
                {
                    96782,
                    "Covert Extraction",
                    "Prendi la spada e lo scudo dei Perenolde tra le rovine di Alterac.",
                    parts = {
                        "La spada è nella parte sud delle rovine.",
                        "Lo scudo è più a nord.",
                    },
                    items = { { 275635, 1 }, { 275636, 1 } },
                    spells = { spells.stealth, spells.distract, spells.sprint },
                    level = 30,
                    after = { 2 },
                    pins = {
                        { 1416, 38.5, 58, "Blade of House Perenolde" },
                        { 1416, 41.4, 40.2, "Royal Aegis of Perenolde" },
                    },
                    warn = "Le rovine sono piene di ogre: resta in Stealth e giraci attorno, non serve combattere.",
                },
                {
                    96783,
                    "A Way In",
                    "Apri il forziere del Syndicate a Northfold Manor, in Arathi Highlands, e prendi l'uniforme.",
                    where = "Solo quel forziere.",
                    sign = "hai Syndicate Uniform nelle borse.",
                    items = { { 275706, 1 } },
                    spells = { spells.stealth, spells.sap },
                    level = 30,
                    after = {},
                    warn = "Prendi dallo stesso forziere anche la missione seguente, prima di andartene.",
                },
                {
                    96784,
                    "Master of Disguise",
                    "Indossa l'uniforme e parla con Anastasia Miller a Stromgarde Keep.",
                    first = "L'uniforme indossata. Non entrare in Stealth: la perdi.",
                    where = "Vale a Stromgarde Keep e solo con i Syndicate: gli altri nemici attaccano lo stesso.",
                    sign = "i Syndicate hanno il nome verde e non ti attaccano.",
                    level = 30,
                    after = { 4 },
                    items = { { 275706, 1 } },
                    warn = "Anastasia è su una sporgenza fuori dal muro: ci si sale dal tetto della casa accanto.",
                },
                {
                    96785,
                    "Ain't No Telling",
                    "Prendi i fondi rubati dal nascondiglio in una casa di Stromgarde Keep e mostrali ad Anastasia.",
                    first = "Tieni l'uniforme e non entrare in Stealth finché non hai riparlato con Anastasia.",
                    where = "Solo il nascondiglio al piano di sopra della casa vicino alla fortezza.",
                    sign = "hai Stolen Funds nelle borse e Anastasia accetta di parlare.",
                    level = 30,
                    after = { 5 },
                    items = { { 275709, 1 } },
                },
                {
                    96786,
                    "The Syndicate Sting",
                    "Prendi il carico ai due contrabbandieri all'estremità sud di Thoradin's Wall, poi torna da Myrokos.",
                    level = 30,
                    after = { 6 },
                    items = { { 275882, 1 }, { 275706, 1 } },
                    spells = { spells.stealth, spells.sap },
                    warn = "I contrabbandieri sono in coppia: usa Sap su uno e affronta l'altro.",
                },
            },
        },
        {
            id = "bhossca",
            name = "La spada di rubini",
            level = 30,
            group = "solo",
            icon = { item = 277246 },
            about = "Un colpo in Scarlet Monastery, da soli e travestiti. Dà una delle migliori spade a questo livello. "
                .. "Prima serve il corno di Xelthos.",
            rewards = {
                {
                    item = 277246,
                    "Spada a una mano: arma principale per Combat, secondaria per le altre build.",
                },
            },
            bring = { tools, powder },
            tips = {
                "Serve lo scasso a 75.",
                "Lascia il gruppo prima di entrare, e resta da solo anche tra un'ala e l'altra.",
                "Se resetti il dungeon le panche e il forziere vanno rifatti.",
            },
            steps = {
                {
                    78676,
                    "The Eye of Bhossca",
                    "Al 30 passa da una capitale: la lettera Return Customer arriva per posta. Prendi la missione dalla "
                        .. "cassetta di Pyrewood Village e ruba l'occhio in Scarlet Monastery.",
                    first = "Esci dal gruppo, o i forzieri possono non comparire. Serve lo scasso ad almeno 75.",
                    parts = {
                        "Nelle stalle dietro il monastero apri il Supply Locker e prendi lo Scarlet Initiate's Uniform.",
                        {
                            "Graveyard: usa Distract e poi Pick Pocket su uno Scarlet Scryer per la Scryer's Key.",
                            where = "Solo dagli Scarlet Scryer del Graveyard.",
                            sign = "hai Scryer's Key.",
                        },
                        "Library: nel corridoio prima di Arcanist Doan apri la Personal Letterbox e leggi il messaggio.",
                        {
                            "Graveyard, cortile: scrivi /sit sulla panca a sud tra le due statue, poi su quella a nord. "
                                .. "La chat conferma ogni scatto.",
                            first = "Rispetta l'ordine: prima sud, poi nord.",
                            where = "Solo seduto su quelle due panche. Va bene anche in Stealth.",
                            sign = "in chat leggi di uno scatto alla prima panca e di una pietra che si muove alla seconda.",
                        },
                        {
                            "Nella cripta a nord, a sinistra della panca, apri lo Stone Coffer: c'è la Reliquary Key.",
                            first = "Le due panche già fatte. Se esci e resetti il dungeon, rifalle.",
                            sign = "hai Reliquary Key.",
                        },
                        {
                            "Library, dietro la sala di Houndmaster Loksey: nella Gallery of Treasures, prima stanza a "
                                .. "sinistra, apri il Padlocked Reliquary.",
                            first = "Reliquary Key nelle borse.",
                            sign = "l'occhio è nelle borse.",
                        },
                        "Porta l'occhio alla cassetta di Pyrewood Village.",
                    },
                    items = { { 210955, 1 }, { 210963, 1 }, { 210967, 1 }, { 210968, 1 }, { 210953, 1 } },
                    spells = {
                        spells.stealth,
                        spells.pocket,
                        spells.distract,
                        spells.lock,
                        spells.kidney,
                        spells.sprint,
                        spells.vanish,
                    },
                    dungeon = "scarletLibrary",
                    pins = { { 1420, 81.2, 32.1, "Supply Locker, nelle stalle" } },
                    warn = "L'uniforme inganna solo gli Scarlet vivi, non i non morti, e si perde se attacchi o entri in Stealth. "
                        .. "Un fantasma élite sorveglia lo Stone Coffer: stordiscilo, apri e scappa.",
                    lost = "Se lo Scryer non c'è, esci e resetta il dungeon.",
                },
                {
                    78699,
                    "The Eye of Bhossca",
                    "Passa da una capitale e leggi la lettera Payment, poi torna alla cassetta: dentro c'è la spada.",
                    where = "Basta entrare in una capitale: la lettera arriva automaticamente.",
                    sign = "vicino alla minimappa compare l'icona della posta e la lettera è firmata C.",
                },
            },
        },
        {
            id = "kazdor",
            name = "Il talismano di Kazdor",
            level = 45,
            group = "solo",
            icon = { item = 219343 },
            about = "Un furto in Zul'Farrak, da soli e in Stealth, per chiudere i conti con C. "
                .. "Dà circa 22.400 punti esperienza e un mantello da Stealth.",
            rewards = {
                { item = 219343, "Mantello con {agilità|Agility} e un livello di Stealth in più." },
            },
            bring = { powder },
            tips = {
                "Entra nel portale già fuori dal gruppo: in gruppo il dungeon è quello normale e gli oggetti non ci sono.",
            },
            steps = {
                {
                    80526,
                    "Fool Me Twice",
                    "Parla con Fahrad a Ravenholdt Manor e ascolta il suo piano.",
                },
                {
                    80411,
                    "The Talisman of Kazdor",
                    "Ruba il talismano in cima alla piramide di Zul'Farrak e portalo a Fahrad.",
                    first = "Entra a Zul'Farrak da solo, senza gruppo: solo così "
                        .. "compaiono gli oggetti della missione.",
                    parts = {
                        "Prendi due Vile Concoction dai vasi nelle tende dei troll. "
                            .. "Lanciarle non toglie lo Stealth.",
                        {
                            "Lancia la prima nel calderone di Antu'sul e prendi Offering of Bone dalla sua borsa.",
                            where = "Solo nel calderone vicino ad Antu'sul.",
                            sign = "hai Offering of Bone.",
                        },
                        {
                            "Lancia la seconda nel calderone di Witch Doctor Zum'rah e prendi Ward of the Dead.",
                            where = "Solo nel calderone vicino a Zum'rah.",
                            sign = "hai Ward of the Dead.",
                        },
                        {
                            "Indossa Ward of the Dead: una tomba lì vicino si illumina. Dentro c'è Offering of Flesh.",
                            first = "Ward of the Dead indossato, non solo nelle borse.",
                            where = "Tra le tombe vicino a Zum'rah.",
                            sign = "una tomba si illumina e si può aprire.",
                        },
                        {
                            "Unisci le due offerte.",
                            first = "Le due offerte nelle borse.",
                            where = "Ovunque.",
                            sign = "diventano Blood Magic Essence.",
                        },
                        {
                            "Prendi Hollow Emblem dal piccolo forziere nelle tende sul lato destro della piramide "
                                .. "e uniscilo alle offerte.",
                            sign = "hai Emblem of Blood Magic.",
                        },
                        {
                            "Sali sulla piramide e apri lo Spellbound War Chest.",
                            first = "Emblem of Blood Magic nelle borse.",
                            where = "Solo il forziere in cima alla piramide.",
                            sign = "il talismano è nelle borse.",
                        },
                    },
                    items = { { 217716, 2 }, { 217721, 1 }, { 217720, 1 }, { 217717, 1 }, { 217609, 1 } },
                    spells = { spells.stealth, spells.distract, spells.sprint, spells.vanish },
                    dungeon = "zulfarrak",
                    warn = "Porta il talismano a Fahrad, non alla cassetta di Pyrewood Village.",
                },
                {
                    80453,
                    "Best Laid Plans",
                    "Scendi nella cantina del maniero: Zan Shivsproket mette una trappola nel talismano.",
                },
                {
                    80454,
                    "One Last Drop",
                    "Lascia il talismano modificato nella cassetta di Pyrewood Village, in Silverpine Forest.",
                    items = { { 217737, 1 } },
                },
                {
                    80455,
                    "Biding Our Time",
                    "Torna da Fahrad a Ravenholdt Manor per chiudere la storia.",
                },
            },
        },
        {
            id = "azureKey",
            name = "La chiave azzurra",
            level = 50,
            group = "dungeon",
            icon = { item = 19984 },
            about = "Porta a tre pezzi di equipaggiamento molto forti, tutti insieme. "
                .. "La parte ad Azshara si fa da soli, l'ultima serve un gruppo per Sunken Temple.",
            rewards = {
                { item = 19984, "Maschera con {potenza d'attacco|Attack Power} e {critico|Crit}." },
                { item = 20255, "Stivali con {agilità|Agility} e uno Stealth migliore." },
                { item = 19982, "Mantello con {agilità|Agility}." },
            },
            tips = {
                "Arriva fino alla Azure Key prima di cercare il gruppo: senza la missione Morphaz non ti serve.",
                "Fai la chiave insieme alle altre missioni di Sunken Temple: basta un solo giro.",
            },
            steps = {
                {
                    8233,
                    "A Simple Request",
                    "Prendila da un istruttore dei {ladri|Rogue} e raggiungi Lord Jorach a Ravenholdt Manor.",
                    pins = { { 1458, 85.2, 71.6, "Miles Dexter, a Undercity" } },
                },
                {
                    8234,
                    "Sealed Azure Bag",
                    "Ruba la borsa agli sciamani furbolg nel nord di Azshara e portala all'arcimago Xylem.",
                    parts = {
                        {
                            "Usa Pick Pocket sui Timbermaw Shaman finché esce la borsa.",
                            first = "Se Pick Pocket non parte, nella finestra Reputazione segna i "
                                .. "Timbermaw come «In guerra». Poi togli il segno.",
                            where = "Solo sugli sciamani: gli altri furbolg non hanno la borsa.",
                            sign = "hai Sealed Azure Bag. Possono servire anche 15 tentativi.",
                        },
                        "Vai da Sanath Lim-yo, ai piedi della montagna di Xylem: la sua breve missione ti teletrasporta in cima.",
                    },
                    items = { { 19775, 1 } },
                    spells = { spells.stealth, spells.pocket },
                    pins = { { 1447, 28.1, 50.1, "Sanath Lim-yo: teletrasporto" } },
                    warn = "Non uccidere i Timbermaw: perdi reputazione con la loro fazione. "
                        .. "La borsa ce l'hanno anche i vicini Blackmaw Shaman.",
                },
                {
                    8235,
                    "Encoded Fragments",
                    "Raccogli 10 frammenti dai Forest Ooze, nel nord-est di Azshara, e torna da Xylem.",
                    items = { { 20023, 10 } },
                    spells = { spells.stealth, spells.pocket },
                    parts = {
                        "Su ogni Forest Ooze usa prima Pick Pocket, poi uccidilo: hai due occasioni.",
                        "Se gli Ooze sono pochi, uccidi anche gli ippogrifi Thunderhead lì accanto.",
                    },
                },
                {
                    8236,
                    "The Azure Key",
                    "Uccidi Morphaz in Sunken Temple con il gruppo e porta la chiave a Lord Jorach, non a Xylem.",
                    items = { { 20022, 1 } },
                    group = "dungeon",
                    dungeon = "sunkenTemple",
                    boss = 5719,
                    warn = "Morphaz arriva insieme a Hazzas, nel corridoio prima dello Shade of Eranikus: uccidete prima Morphaz.",
                },
            },
        },
        {
            id = "junkboxes",
            name = "I Junkbox di Fahrad",
            level = 50,
            group = "alone",
            icon = { item = 16885 },
            about = "Uno scambio che si può ripetere: Heavy Junkbox rubati in cambio di un coltello da lancio "
                .. "e reputazione con Ravenholdt.",
            rewards = {
                {
                    item = 20086,
                    "Coltello da lancio con {agilità|Agility}, da tenere nello slot a distanza.",
                },
            },
            tips = {
                "Non serve aprirli. Se ne apri uno lascia dentro qualche moneta: se lo svuoti sparisce.",
            },
            steps = {
                {
                    { 98529, 8249 },
                    "Junkboxes Needed",
                    "Usa Pick Pocket sugli umanoidi dal livello 50 in su finché hai 5 Heavy Junkbox, poi portali a Fahrad.",
                    items = { { 16885, 5 } },
                    spells = { spells.stealth, spells.pocket },
                    warn = "Ogni consegna toglie reputazione al Syndicate: è normale e non cambia nulla per te.",
                },
            },
        },
        {
            id = "garona",
            name = "Il libro di Garona",
            level = 54,
            group = "dungeon",
            icon = { item = 18356 },
            about = "Un libro di Dire Maul che si scambia con un {monile|Trinket}. Il libro si trova per caso: "
                .. "tienilo se esce, o compralo all'asta.",
            rewards = {
                {
                    item = 18465,
                    "{Monile|Trinket} con {impatto|Hit}, e {potenza d'attacco|Attack Power} contro gli umanoidi.",
                },
            },
            steps = {
                {
                    7498,
                    "Garona: A Study on Stealth and Treachery",
                    "Procurati il libro, usalo per avere la missione e portalo a Lorekeeper Kildrath, "
                        .. "nella biblioteca di Dire Maul.",
                    where = "Il libro si apre ovunque, anche fuori da Dire Maul. Si consegna solo nella biblioteca.",
                    sign = "la missione entra nel diario dopo il clic sul libro.",
                    parts = {
                        "Il libro esce dai boss e dai libri polverosi di Dire Maul. Si può anche comprare all'asta.",
                        "Entra in Dire Maul con il gruppo e raggiungi la biblioteca, l'Athenaeum.",
                    },
                    items = { { 18356, 1 } },
                },
            },
        },
    },
})
