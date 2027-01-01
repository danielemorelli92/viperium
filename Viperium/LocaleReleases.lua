local _, addon = ...
-- Versions: updates, Novità and what changed in each one, the newest first.
local L = addon.L

L.releaseInstalled = "Versione %s · %s"
L.releaseDebug = "Debug"
L.releaseOperational = "Operativa"
L.releaseShowChanges = "Mostra le novità dopo un aggiornamento"
L.releaseWhatsNew = "Novità di Viperium"
L.releaseDebugReports = "Versioni debug segnalate negli ultimi 30 giorni"
L.releaseDebugNone = "Nessuna versione debug trovata."
L.releaseDebugPlayer = "%s · %s"
L.releaseNews = "Novità"
L.releaseNewsClose = "Chiudi"
L.releaseWhatsNewTitle = "Novità di Viperium %s"
L.releaseGotIt = "Ho capito"
L.releaseKinds = { new = "Nuovo", better = "Migliorato", fixed = "Corretto" }
L.releaseCounts = {
    new = { "%d novità", "%d novità" },
    better = { "%d miglioramento", "%d miglioramenti" },
    fixed = { "%d correzione", "%d correzioni" },
}
L.releaseMore = "Mostra altre %d"
L.releaseAreas = { app = "App per PC", addon = "Tutto l'addon" }
L.releaseUpdate = "È disponibile Viperium %s. Stai usando la versione %s."
L.releaseBlocked =
    "Viperium %s è obsoleto e ora è sospeso. Installa la versione %s o successiva per riattivarlo."
-- What changed in each version. A note is { page, kind, title, detail }: the page
-- where it is found ("page" or "page#screen" of Shell.groups, "app" for the app
-- for PC, "addon" for what is everywhere), "new", "better" or "fixed", a few
-- words that name the thing and one or two sentences on what it gives. Never
-- what to do after an update: who reads this has already done it. A stable
-- version sums up its trials in one entry; what is older than the entries below
-- is in CHANGELOG.md.
L.releaseChanges = {
    {
        version = "3.146.0",
        {
            "dungeonLoot",
            "better",
            "Mappe di Dire Maul e Blackrock Depths",
            "Per ogni percorso leggi che cosa ottieni, che cosa salti e quanto dura. Sulla mappa le freccette indicano la direzione.",
        },
        {
            "dungeonLoot",
            "new",
            "Dungeon e boss per il joystick",
            "Una parete di immagini, poi boss, missioni e bottino. Per ogni boss, prima cosa fare nel tuo ruolo.",
        },
        {
            "upgrades",
            "new",
            "Equipaggiamento per il joystick",
            "Le caselle a sinistra e, accanto, il pezzo migliore con ciò che cambia e come ottenerlo.",
        },
        {
            "bisRoad",
            "new",
            "Percorso BIS per il joystick",
            "Tre elenchi con la loro scheda: Dove andare, Intanto e Mancano.",
        },
        {
            "addon",
            "better",
            "Indietro e avvisi con il joystick",
            "Indietro riporta alla pagina e al punto da cui arrivi. Gli avvisi stanno in una riga in basso e non coprono ciò che leggi.",
        },
        {
            "rewardRecipeMaterials",
            "new",
            "Engineering e Mining insieme",
            "Una guida unica per chi ha entrambe. Ciò che si fa con i materiali che estrai si crea, non si compra.",
        },
    },
    {
        version = "3.145.0",
        {
            "rewardRecipeMaterials",
            "new",
            "Incudine, forgia o fuoco più vicini",
            "Quando una lavorazione li chiede, la guida mostra il posto più vicino, con freccia e Mappa.",
        },
    },
    {
        version = "3.144.0",
        {
            "addon",
            "new",
            "Con il joystick, a tutto schermo",
            "Le pagine sono a tutto schermo e con testi più grandi. Con il mouse non cambia nulla.",
        },
        {
            "overview",
            "new",
            "Panoramica per il joystick",
            "Immagini da scorrere e, in grande, i dettagli di quella scelta. Con X rispondi agli eventi.",
        },
        {
            "members",
            "new",
            "Membri, Compagni ed Eventi per il joystick",
            "L'elenco a sinistra e la scheda di chi o cosa hai scelto accanto.",
        },
    },
    {
        version = "3.143.0",
        {
            "rewardExperience",
            "better",
            "Cosa chiede una missione",
            "Il primo passo dice cosa serve prima: un Dungeon in cui essere entrati, una reputazione, una professione o un'altra missione.",
        },
        {
            "rewardExperience",
            "fixed",
            "Portami lì",
            "Non porta più da chi non ti offrirebbe ancora la missione.",
        },
        {
            "reputations",
            "better",
            "Missioni in ordine",
            "Una missione che ne aspetta un'altra sta in Più avanti e dice quale viene prima.",
        },
    },
    {
        version = "3.142.0",
        {
            "dungeonLoot",
            "new",
            "Mappa e strada",
            "Dire Maul e Blackrock Depths: la strada da seguire, le tue missioni e, se serve, la deviazione per farle.",
        },
    },
    {
        version = "3.141.0",
        {
            "recruiting",
            "better",
            "Conversazioni senza seguito",
            "Dopo mezz'ora di silenzio un contatto si chiude automaticamente. Se riscrive, torna In corso.",
        },
        {
            "recruiting",
            "new",
            "Ci pensa",
            "Tiene per 7 giorni chi può entrare in Da risentire, dove ogni reclutatore può scrivere, invitare o chiudere.",
        },
        {
            "recruiting",
            "better",
            "Ultimo messaggio",
            "Si legge anche quando parla un altro reclutatore, appena la conversazione si ferma.",
        },
        {
            "recruiting",
            "better",
            "Statistiche",
            "Senza seguito e Non interessati sono due numeri separati.",
        },
    },
    {
        version = "3.140.0",
        {
            "calendar",
            "fixed",
            "Prenotazioni durante un boss",
            "Dopo lo scontro arrivano anche le prenotazioni e le risposte date dagli altri nel frattempo.",
        },
        {
            "tournaments",
            "fixed",
            "Gare di un torneo",
            "Se due persone cambiano due gare insieme, restano entrambe le modifiche.",
        },
        {
            "dungeonLoot",
            "better",
            "Guide dei Dungeon",
            "Chiavi, cancelli e scorciatoie più precisi in Stratholme, Krol'dok Stronghold, Shaper's Terrace e Hall of Thanes.",
        },
    },
    {
        version = "3.139.0",
        {
            "upgrades",
            "better",
            "Equipaggiamento ai primi livelli",
            "Oltre 850 pezzi fino al livello 19: missioni, mercanti vicini, artigianato e nemici. Ora ci sono consigli anche sotto il livello 10.",
        },
        {
            "upgrades",
            "better",
            "Caselle senza consigli",
            "Dicono se indossi già il pezzo migliore o se per quella casella i primi pezzi arrivano dai Dungeon.",
        },
    },
    {
        version = "3.138.0",
        {
            "addon",
            "fixed",
            "La ruota si apre con il joystick",
            "Con LT + Menu (L2 + Start), o con Share da solo sui joystick PlayStation. Anche il pulsante sulla minimappa apre la finestra e le dà il joystick.",
        },
        {
            "addon",
            "better",
            "Tasti del joystick in uso",
            "Disegni e nomi sono quelli Xbox, PlayStation o Nintendo, e cambiano subito se colleghi un altro joystick.",
        },
        {
            "overview",
            "better",
            "Percorso BIS",
            "Si vede dal livello 56. Prima, in Panoramica c'è la zona adatta al tuo livello.",
        },
        {
            "rewardAccess",
            "better",
            "Accessi da sbloccare",
            "Ogni scheda dice da che livello serve la chiave.",
        },
    },
    {
        version = "3.137.0",
        {
            "upgrades",
            "better",
            "Pezzi dei set dei Raid",
            "Dice come si ottengono davvero, e dove si imparano undici ricette.",
        },
        {
            "upgrades",
            "fixed",
            "Pezzo già ottimo",
            "Lo dice solo se il pezzo è stato confrontato con altri.",
        },
        {
            "bisRoad",
            "better",
            "Percorso BIS",
            "Aggiornati quindici posti nei BIS delle build.",
        },
        {
            "rewardAccess",
            "better",
            "Accessi da sbloccare",
            "Sotto il livello 50 si apre sulla chiave di Dalaran.",
        },
        {
            "overview",
            "better",
            "Alla tua portata",
            "Prima la zona, poi la missione.",
        },
        {
            "addon",
            "fixed",
            "Professioni con QuestIT",
            "I nomi sono in italiano in tutte le pagine.",
        },
    },
    {
        version = "3.136.0",
        {
            "guildBoard",
            "better",
            "Quadro e Raid di gilda",
            "I profili mancanti o vecchi si chiedono automaticamente a chi è online.",
        },
        {
            "dungeonLoot",
            "better",
            "Missioni di classe nei Dungeon",
            "Il libro del {Paladino|Paladin}, Quel'Serrar, il sangue di satiro per lo {Stregone|Warlock} e l'amuleto di Lord Valthalak, anche in Seguimi.",
        },
        {
            "calendar",
            "better",
            "Finestre del bottino",
            "Angoli e pulsanti tondi come nella finestra principale, senza i quattro rombi.",
        },
        {
            "competitions",
            "fixed",
            "Gare e tornei",
            "Corretti i casi rari di una gara cambiata dopo la chiusura.",
        },
    },
    {
        version = "3.135.0",
        {
            "classGuide",
            "better",
            "Guide di classe riviste",
            "Talenti e rotazioni dei migliori giocatori di oggi per sette classi.",
        },
        {
            "dungeonLoot",
            "better",
            "Boss e missioni dei Dungeon",
            "Dettagli corretti per undici Dungeon e Raid e per venti missioni. Nuove le tappe per la cavalcatura del {Paladino|Paladin}.",
        },
        {
            "upgrades",
            "better",
            "Percentuali di bottino aggiornate",
            "Dungeon, Raid e mondo aperto seguono ciò che i giocatori hanno visto finora.",
        },
        {
            "reputations",
            "better",
            "Argent Dawn e Darkmoon Faire",
            "La guida dice fino a che grado contano i non morti e quando smette di valere ogni consegna.",
        },
        {
            "rewardExperience",
            "fixed",
            "Posti delle missioni",
            "Corretti oltre cento, e per Mount Hyjal anche l'ordine in cui farle.",
        },
    },
    {
        version = "3.134.0",
        {
            "calendar",
            "better",
            "Hard reserve con il nome",
            "Un pezzo tenuto dalla gilda può avere già il nome di chi lo riceve. Quando cade, chi distribuisce il bottino ha il pulsante Consegna.",
        },
        {
            "calendar",
            "new",
            "Registro del bottino",
            "Le ultime 12 serate, con chi ha avuto ogni pezzo e perché. Si apre dalla scheda Soft reserve di un raid e da Cerca.",
        },
        {
            "reputations",
            "better",
            "Pagina di una reputazione",
            "Tre capitoli al posto di sette. Come salire mostra la tappa di adesso, cosa fare e quanti punti dà.",
        },
        {
            "upgrades",
            "better",
            "Più oggetti tra i consigli",
            "Contano i danni di una sola scuola di magia, la Spell Piercing e altri effetti: circa 460 oggetti in più.",
        },
        {
            "addon",
            "fixed",
            "Chi rientra in gioco",
            "Gare, tornei, eventi, soft reserve e reclutamento arrivano giusti anche a chi era offline o impegnato in un boss.",
        },
    },
    {
        version = "3.133.0",
        {
            "addon",
            "new",
            "Tutto Viperium con il joystick",
            "Dentro le pagine la croce sceglie, e una riga sotto la finestra dice cosa fa ogni tasto, con i disegni del tuo joystick.",
        },
        {
            "addon",
            "new",
            "Scrivere senza tastiera",
            "Scrivi apre frasi pronte per quel posto, con nomi e oggetti già dentro. Per il resto ci sono le lettere sullo schermo.",
        },
        {
            "addon",
            "new",
            "Avvisi e bottino con il joystick",
            "LT + View (L2 + touchpad o Share su PlayStation) passa a ciò che aspetta una risposta: bottino, sussurri, avvisi, Seguimi e Guidami.",
        },
        {
            "addon",
            "better",
            "Ruota per il joystick",
            "Risponde appena l'interfaccia joystick è accesa. Opzioni › Joystick la spegne.",
        },
    },
    {
        version = "3.132.0",
        {
            "rewardRecipeMaterials",
            "fixed",
            "Cooking con Fishing",
            "La guida dice dove pescare e cucina il pescato, senza mandare a raccogliere altro. Prima si cucina ciò che è già in borsa o in banca.",
        },
        {
            "rewardRecipeMaterials",
            "better",
            "Dove comprare i materiali",
            "Latte, farina, bevande, semi e inchiostri hanno venditore, luogo e Mappa.",
        },
        {
            "addon",
            "fixed",
            "Ruota per il joystick (prova)",
            "Non si chiude più quando si muove la levetta destra, e si comporta come la ruota del gioco.",
        },
        {
            "addon",
            "fixed",
            "Errore dei tasti all'avvio",
            "L'avviso «Binding header VIPERIUM» non compare più.",
        },
    },
    {
        version = "3.131.0",
        {
            "addon",
            "better",
            "Finestra principale con gli angoli tondi",
            "La cornice è la stessa delle altre finestre, senza i quattro rombi agli angoli.",
        },
    },
    {
        version = "3.130.0",
        {
            "addon",
            "better",
            "Angoli smussati in tutte le pagine",
            "Schede, pannelli, elenchi, icone, mappe e menu hanno gli angoli tondi, come le finestre della versione precedente.",
        },
        {
            "addon",
            "new",
            "Ruota per il joystick (prova)",
            "Con l'interfaccia joystick accesa, si avvia da Opzioni e apre una ruota con le pagine.",
        },
    },
    {
        version = "3.129.0",
        {
            "addon",
            "better",
            "Angoli smussati come nel gioco",
            "Finestre, pulsanti, campi ed etichette hanno gli angoli tondi. Le finestre sopra il gioco hanno una cornice dorata in rilievo.",
        },
    },
    {
        version = "3.128.0",
        {
            "rewardRecipeMaterials",
            "new",
            "Specializzazioni delle professioni",
            "Quale fa per te, dove prendere le missioni e cosa fare passo passo, con ciò che hai già fatto.",
        },
    },
    {
        version = "3.127.0",
        {
            "addon",
            "fixed",
            "Blocco dell'addon con il joystick",
            "Veniva dai pulsanti che scrivono a un giocatore. Con l'interfaccia per il joystick ora scrivi in una finestra di Viperium.",
        },
    },
    {
        version = "3.126.0",
        {
            "rewardRecipeMaterials",
            "fixed",
            "I venditori giusti per i materiali",
            "Rune Thread e le fiale si comprano solo dai venditori specializzati: la guida non ti manda più da Shadi Mistrunner.",
        },
        {
            "rewardRecipeMaterials",
            "new",
            "Se il venditore non ce l'ha",
            "Quando apri un venditore senza il materiale che cerchi, la guida te ne indica subito un altro.",
        },
    },
    {
        version = "3.125.0",
        {
            "upgrades",
            "better",
            "Le missioni prima di un pezzo",
            "Nella guida ogni missione dice se è fatta, in corso, da prendere o da consegnare, e i pulsanti dicono cosa mostrano.",
        },
        {
            "addon",
            "better",
            "Mappa e freccia dicono cosa fare lì",
            "Accanto al punto leggi il nome della missione o del mercante e se è da prendere, da fare o da consegnare.",
        },
        {
            "upgrades",
            "fixed",
            "Due catene di missioni corrette",
            "Per Bloodmaster's Ring e The Wayward Warrior la guida non trovava la prima missione.",
        },
    },
    {
        version = "3.124.0",
        {
            "addon",
            "better",
            "Cerca capisce le parole di tutti i giorni",
            "ubrs, talenti, chiave: il risultato giusto è il primo. Anche dalla chat, con /vm ubrs.",
        },
        {
            "addon",
            "better",
            "Menu con i nomi",
            "Per chi installa l'addon adesso. Una voce con un numero apre la pagina che lo riguarda.",
        },
        {
            "addon",
            "fixed",
            "Blocco dell'addon con il joystick",
            "Con l'interfaccia per il joystick i menu e le finestre di Viperium si aprono in un altro modo, per non farsi bloccare dal gioco.",
        },
        {
            "recruiting",
            "better",
            "Il benvenuto solo nei primi 5 minuti",
            "Poi il pulsante sparisce e accanto al nome resta «Entrato in gilda».",
        },
    },
    {
        version = "3.123.0",
        {
            "addon",
            "better",
            "Novità più ordinate",
            "Per pagina del menu, con un clic che la apre.",
        },
    },
    {
        version = "3.122.0",
        {
            "crafting",
            "better",
            "Chi mette i materiali di un ordine",
            "Una scelta sola: li dai tu, li mette l'artigiano o un po' a testa.",
        },
        {
            "dungeonLoot",
            "better",
            "In cima i pezzi che ti migliorano",
            "Nel bottino di ogni dungeon, dal guadagno più grande.",
        },
        {
            "rewardExperience",
            "better",
            "Gli stessi segni del gioco",
            "Il ! per le missioni da accettare, il ? grigio per quelle in corso, il ? d'oro per quelle da consegnare.",
        },
        { "options", "new", "Il tasto che apre Viperium", "Lo scegli in Opzioni." },
    },
    {
        version = "3.121.0",
        {
            "upgrades",
            "new",
            "Quanto vale un oggetto, nel suo riquadro",
            "Passandoci sopra leggi se è meglio del tuo e se è nel tuo Percorso BIS. Si spegne in Opzioni › Durante il gioco.",
        },
        {
            "overview",
            "new",
            "Primi passi",
            "Per chi inizia, in cima alla Panoramica. Sotto il livello 50 c'è la zona adatta al posto del Percorso BIS.",
        },
    },
    {
        version = "3.120.0",
        {
            "calendar",
            "new",
            "Un evento in cinque clic",
            "Scegli il dungeon e il giorno: il resto si compila automaticamente. «Crea evento» c'è anche nella pagina di un dungeon, per chi può.",
        },
        {
            "calendar",
            "new",
            "Prima del raid",
            "Nella pagina di un raid, sotto la tua risposta: livello e accesso, soft reserve, pezzi pre-raid e strategie.",
        },
        { "overview", "new", "Le soft reserve da scegliere", "Panoramica te le ricorda prima del raid." },
    },
    {
        version = "3.119.0",
        {
            "addon",
            "better",
            "Ruoli: Tank, Healer e DPS",
            "Gli stessi nomi ovunque, anche nelle guide e nell'app per PC.",
        },
        {
            "dungeonLoot",
            "fixed",
            "Armature più leggere nel bottino",
            "Un pezzo che può migliorarti sta tra i tuoi, non più sotto «Per altre classi».",
        },
        { "upgrades", "fixed", "Percentuale dei pezzi in borsa", "È la stessa in tutte le pagine." },
    },
    {
        version = "3.118.0",
        {
            "goals",
            "fixed",
            "Bottino del raid",
            "Chi entra a serata iniziata vede anche i pezzi già usciti, due pezzi uguali non si confondono e, se cambia chi distribuisce, la serata resta la stessa per tutti.",
        },
        {
            "calendar",
            "fixed",
            "Soft reserve dopo una riapertura",
            "Una scelta fatta subito dopo la riapertura delle prenotazioni non va più persa.",
        },
        {
            "recruiting",
            "fixed",
            "Un solo riquadro per persona",
            "Chi rientra sa chi ha già ricevuto un no e dove si è appena scritto in General.",
        },
    },
    {
        version = "3.117.0",
        { "app", "fixed", "Elenchi delle guide allineati", "Con l'app 0.3.15." },
    },
    {
        version = "3.116.0",
        {
            "goals",
            "new",
            "Bottino dei raid con Master Loot",
            "Quando si apre il corpo di un boss tutti vedono i pezzi, le proprie soft reserve e quali sono BIS o migliori per la propria build.",
        },
        {
            "goals",
            "new",
            "Tiri con Need, Greed e Pass",
            "Sono a tempo e conta solo il numero di /roll. Chi distribuisce avvia il tiro e consegna. /vm bottino mostra chi ha avuto ogni pezzo e perché.",
        },
        {
            "calendar",
            "better",
            "Soft reserve per chi non è in gilda",
            "Chi organizza può prenotare anche per loro, scrivendo il nome.",
        },
    },
    {
        version = "3.114.0",
        {
            "classGuide",
            "fixed",
            "Articoli giusti con QuestIT",
            "I nomi tradotti dentro le frasi hanno il loro articolo, per esempio «la Furtività».",
        },
    },
    {
        version = "3.113.0",
        {
            "classGuide",
            "better",
            "Nomi in italiano solo con QuestIT",
            "Abilità, oggetti, luoghi e personaggi usano i suoi nomi. Senza QuestIT restano in inglese.",
        },
        {
            "classGuide",
            "better",
            "Statistiche che si trovano su pochi oggetti",
            "Quelle come Expertise stanno in fondo, sotto «Su pochi oggetti».",
        },
    },
    {
        version = "3.112.0",
        {
            "calendar",
            "better",
            "Cosa si può prenotare",
            "Equipaggiamento, ricette, oggetti missione, libri di classe, pezzi dei set da consegnare e la borsa di Onyxia. Cavalcature e collezioni no.",
        },
    },
    {
        version = "3.111.0",
        {
            "app",
            "new",
            "Guide nell'app: Dungeon e Raid, Classi",
            "Sono quelle dell'addon, con le nostre immagini, e si leggono anche a gioco chiuso.",
        },
    },
    {
        version = "3.110.0",
        {
            "worldEvents",
            "better",
            "Feste del gioco",
            "I capitoli stanno in una riga, «Cambia festa» passa da una festa all'altra e ciò che hai già si apre con un clic.",
        },
        { "collection", "better", "Oggetti speciali", "Una sola scelta: Da ottenere, Ottenuti o Tutti." },
        {
            "reputations",
            "better",
            "Prossime ricompense",
            "Si chiama così la lista di ciò che puoi avere.",
        },
    },
    {
        version = "3.109.0",
        {
            "rewardRecipeMaterials",
            "better",
            "Un passo alla volta",
            "Il passo da fare adesso è aperto, gli altri sono una riga. Prezzi e motivi stanno dietro «Perché questa ricetta?».",
        },
        { "rewardRecipeMaterials", "new", "Raccogliere o comprare", "Lo scegli accanto a ogni materiale." },
        {
            "classGuide#quests",
            "better",
            "Missioni di classe",
            "Un passo aperto alla volta con la sua mappa, e i premi accanto al titolo.",
        },
    },
    {
        version = "3.108.0",
        {
            "dungeonLoot",
            "better",
            "Pagina di ogni dungeon",
            "Tre capitoli, Boss, Missioni e Bottino, e un solo tasto principale: Cerca compagni fuori, Apri Seguimi dentro.",
        },
        {
            "dungeonLoot",
            "better",
            "Pagina di un boss",
            "Comincia dal tuo ruolo, poi Come si affronta e Da evitare. Gli altri ruoli si aprono con un clic.",
        },
    },
    {
        version = "3.107.0",
        { "reputations", "better", "Reputazioni sta sotto Esplora", "Nel menu è dopo Dungeon." },
    },
    {
        version = "3.106.0",
        {
            "classGuide",
            "better",
            "Guide di classe più ordinate",
            "La build si cambia da «Cambia build», i capitoli sono cinque, sei nel PvP. Ogni abilità è spiegata in Rotazione, passando il mouse sulla sua riga.",
        },
    },
    {
        version = "3.105.0",
        { "bisRoad", "better", "Due soli obiettivi", "Scegli tra Pre-raid BIS e BIS." },
    },
    {
        version = "3.104.0",
        {
            "bisRoad",
            "better",
            "Cosa fare, in ordine",
            "Prima ciò che puoi finire al tuo livello, dal più semplice. Poi «Sali al livello» dice cosa si apre salendo.",
        },
    },
    {
        version = "3.103.0",
        { "bisRoad", "fixed", "Dettaglio dei riquadri", "Si apre subito, senza l'errore al primo clic." },
        {
            "rewardRecipeMaterials",
            "better",
            "Chi vende ciò che ti serve",
            "Leggi nome, zona e coordinate, anche per le ricette.",
        },
        {
            "upgrades",
            "better",
            "Oggetti lasciati dai nemici",
            "Mostra sulla mappa fa vedere tutti i posti di quel nemico, e la freccia porta dove ce ne sono di più.",
        },
    },
    {
        version = "3.102.0",
        {
            "guildBoard",
            "new",
            "Rendimento del reclutamento",
            "Quali zone, fasce orarie e giorni danno più risposte, quanti sono entrati e a che livello.",
        },
        {
            "recruiting",
            "better",
            "Contatti con l'ultima frase",
            "Un clic apre tutta la conversazione, fino all'invito.",
        },
    },
    {
        version = "3.101.0",
        {
            "recruiting",
            "new",
            "Benvenuto con un clic",
            "Quando un tuo contatto entra in gilda puoi salutarlo in chat di gilda e in privato. Mai in automatico.",
        },
    },
    {
        version = "3.100.0",
        {
            "dungeonLoot",
            "better",
            "Seguimi in Shadowfang Keep",
            "Ogni piano usa la mappa del gioco e i nomi non si coprono più.",
        },
    },
    {
        version = "3.99.0",
        {
            "dungeonLoot",
            "new",
            "Mappe dei dungeon nuovi",
            "Undici dungeon e raid di Forever mostrano le stanze vere della minimappa sotto la strada da seguire.",
        },
        {
            "bisRoad",
            "better",
            "Riquadri che si aprono",
            "Ognuno spiega chi lascia i pezzi, dove si consegnano e i passi in ordine.",
        },
    },
    {
        version = "3.98.0",
        {
            "dungeonLoot",
            "new",
            "Mappe del gioco nei dungeon classici",
            "Venticinque tra dungeon, ali e raid, con boss, nomi e strada disegnati sopra.",
        },
        {
            "bisRoad",
            "better",
            "In primo piano il pezzo finale",
            "I pezzi del primo set da consegnare stanno sotto, in «Prendi».",
        },
        { "bisRoad", "better", "Il percorso di un'altra build", "Si sceglie dal menu in alto a destra." },
    },
    {
        version = "3.97.0",
        {
            "goals",
            "better",
            "Contano anche borse e banca",
            "La pagina mostra la percentuale e i posti da migliorare, mai i pezzi.",
        },
    },
    {
        version = "3.96.0",
        {
            "guildBoard",
            "new",
            "Equipaggiamento della gilda",
            "Per capogilda e vice: al 60 quanti posti possono migliorare rispetto al BIS pre-raid. Sotto il 60, posti vuoti e pezzi vecchi.",
        },
        {
            "upgrades",
            "new",
            "Cosa condividi al 60",
            "Il tuo pezzo migliore per ogni posto da migliorare, anche se è in borsa o in banca. Il resto di borse e banca non parte mai.",
        },
    },
    {
        version = "3.95.0",
        {
            "recruiting",
            "better",
            "Chi non è interessato",
            "Se lo segni così non ricompare più, nemmeno se riscrive.",
        },
    },
    {
        version = "3.94.0",
        {
            "dungeonLoot",
            "fixed",
            "Seguimi in Sunken Temple",
            "La sala d'ingresso ha il nord in alto, come la minimappa.",
        },
    },
    {
        version = "3.93.0",
        {
            "recruiting",
            "better",
            "Meno riquadri",
            "Da quando rispondi resta una riga silenziosa con il nome e «Invita». La X la toglie.",
        },
    },
    {
        version = "3.92.0",
        {
            "bisRoad",
            "new",
            "Percorso BIS",
            "Cosa fare adesso e cosa ti manca, posto per posto. È anche la prima scheda della Panoramica.",
        },
        {
            "calendar",
            "new",
            "Soft reserve nei raid",
            "Nell'evento scegli i pezzi che vuoi e vedi chi altro li vuole. Si chiudono 15 minuti prima del raid o a mano.",
        },
        { "goals", "better", "Raid di gilda", "È il nuovo nome di Obiettivi." },
    },
    {
        version = "3.91.0",
        {
            "upgrades",
            "better",
            "Guide dei pezzi pre-raid e BIS",
            "Dicono tutto ciò che un pezzo chiede e quanto ti manca: missioni, pezzi da consegnare, reputazione.",
        },
    },
    {
        version = "3.88.0",
        {
            "addon",
            "better",
            "Icone e illustrazioni ridipinte",
            "Anche nell'app per PC. Il pacchetto da scaricare è più leggero.",
        },
    },
    {
        version = "3.87.0",
        { "upgrades", "fixed", "Pezzi che hai già addosso", "Non vengono più consigliati." },
    },
    {
        version = "3.86.0",
        {
            "overview",
            "new",
            "Alla tua portata",
            "Pezzi, borse e oggetti utili che puoi avere ora, con cosa ti danno e dove si prendono.",
        },
        {
            "rewardExperience",
            "new",
            "Portami qui",
            "Per tutte le missioni del diario, con scritto dove si fanno o a chi si consegnano.",
        },
        {
            "rewardExperience",
            "fixed",
            "Missioni consegnate o abbandonate",
            "Spariscono subito dall'elenco.",
        },
        {
            "groups#help",
            "new",
            "Borse per i compagni",
            "Chi sa farle vede a chi servono. La gilda vede solo quanto è grande la tua borsa più piccola, mai cosa c'è dentro.",
        },
        {
            "recruiting",
            "better",
            "Suoni e «Invita»",
            "Un suono quando la campagna parte e quando si può scrivere in General. Dopo «Scrivi» c'è «Invita».",
        },
        { "addon", "better", "Nuove illustrazioni", "Per dungeon, reputazioni, professioni ed eventi." },
        { "addon", "fixed", "Guide ricontrollate", "Classi, reputazioni e dungeon." },
        {
            "app",
            "better",
            "Aggiornamenti più chiari",
            "Dice cosa serve dopo ogni aggiornamento. Quella del Microsoft Store si aggiorna automaticamente.",
        },
    },
    {
        version = "3.65.0",
        {
            "addon",
            "new",
            "Nuovo aspetto",
            "Menu di simboli a sinistra e più spazio alle pagine. Il tasto in fondo al menu mostra i nomi.",
        },
        {
            "dungeonLoot",
            "new",
            "Seguimi nei dungeon e nei raid",
            "Ti porta da un boss all'altro, con la mappa e la strategia. Compare quando entri.",
        },
        {
            "dungeonLoot",
            "new",
            "Portami qui",
            "Ti guida fino all'entrata, con le missioni nell'ordine giusto e quelle da condividere con i compagni.",
        },
        {
            "upgrades",
            "better",
            "Al massimo cinque scelte per pezzo",
            "Con la guida per ottenerle e il segno su «Bis pre-raid» e «Bis raid».",
        },
        { "goals", "new", "Quanto manca al prossimo raid", "Per te e per la gilda." },
        {
            "rewardRecipeMaterials",
            "better",
            "Guidami passo per passo",
            "Spiega ogni passo e ti porta dal mercante o dal maestro.",
        },
        { "groups", "new", "Cerca compagni anche fuori gilda", "E in Compagni vedi chi puoi aiutare." },
        {
            "recruiting",
            "new",
            "Reclutamento",
            "Chi vuole partecipa e scrive in General a turno, con un clic.",
        },
        { "app", "new", "Accedi con Discord", "In gioco vedi chi è online su Discord." },
        { "addon", "better", "Nomi del gioco in inglese", "In italiano solo con QuestIT attivo." },
    },
}
L.releaseFloorSaved = "Versione minima aggiornata: verrà comunicata ai membri online."
L.releaseFloorInvalid =
    "Versione minima non valida: usa una versione della stessa serie, non successiva alla tua."
L.releaseRestored = "La tua versione è di nuovo accettata. Scrivi /reload per riattivare Viperium."
