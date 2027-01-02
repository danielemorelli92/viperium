local _, addon = ...
-- Diagnostica and what only the owner reads: checks, differences of the data,
-- copies of who is offline, rehearsals.
local L = addon.L

-- The page and the log.
L.debugRole = "Prova grado: %s"
L.debugRoleNative = "Grado reale"
L.diagnosticsCollect = "Raccogli diagnostica"
L.diagnosticsStatus = "Stato"
L.diagnosticsLog = "Log tecnico"
L.diagnosticsLogShort = "Log"
L.diagnosticsLogCount = "%s · %d"
L.diagnosticsAdminOnly = "Solo %s"
L.diagnosticsTiles = {
    access = "Accesso",
    sync = "Sincronizzazione",
    versions = "Versione",
    queue = "Coda invii",
}
L.diagnosticsAuthorized = "Autorizzato"
L.diagnosticsNotAuthorized = "Non autorizzato"
L.diagnosticsPeers = "%d client"
L.diagnosticsHeard = "%d ricevuti · %d inviati"
L.diagnosticsFloor = "minima richiesta %s"
L.diagnosticsQueue = "%d in attesa"
L.diagnosticsQueueMeta = "%d rallentati · %d non accodati"
L.diagnosticsCheck = "Controllo"
L.diagnosticsDetail = "Dettaglio"
L.diagnosticsState = "Stato"
L.diagnosticsStates = { ok = "OK", warn = "Attenzione", busy = "In corso", error = "Errore" }
L.diagnosticsRows = {
    roster = "Roster",
    chat = "Prefisso chat",
    sync = "Sincronizzazione",
    rejected = "Messaggi scartati",
    modules = "Moduli",
    client = "Client",
    addon = "Addon",
    policy = "Permessi",
    battlegrounds = "Campi di battaglia",
    liveChecks = "Verifiche in gioco",
}
L.diagnosticsRosterDetail = "%d membri letti"
L.diagnosticsCodes = "registrazione %s · ultimo invio %s"
L.diagnosticsTraffic = "%d ricevuti · %d inviati · %d falliti"
L.diagnosticsRejected = "%d scartati · %d da versioni incompatibili"
L.diagnosticsModules = "%d inviati · %d falliti · %d rallentati"
L.diagnosticsClient = "%s · build %s · interface %s"
L.diagnosticsAddon = "%s · protocollo %d · schema %d"
L.diagnosticsPolicy = "revisione %d · %s"
L.diagnosticsCharacter = "Personaggio"
L.diagnosticsCharacterNamed = "Personaggio: %s"
L.diagnosticsThisCharacter = "questo personaggio"
L.diagnosticsOtherCharacter = "altro personaggio"
L.diagnosticsAll = "Tutti"
L.diagnosticsAllCount = "Tutti · %d"
L.diagnosticsKindCount = "%s · %d"
L.diagnosticsLogKinds = { access = "Accesso", chat = "Prefisso", send = "Invii" }
L.diagnosticsTime = "Ora"
L.diagnosticsKind = "Tipo"
L.diagnosticsOutcome = "Esito"
L.diagnosticsError = "Errore"
L.diagnosticsCopy = "Copia log"
L.diagnosticsClear = "Svuota"
L.diagnosticsLogExport = "Viperium %s | log tecnico | %s"
L.technicalLogHeadingOne = "Log tecnico di questo personaggio (ultimi 30 giorni): 1 voce"
L.technicalLogHeading = "Log tecnico di questo personaggio (ultimi 30 giorni): %d voci"
L.technicalLogEmpty = "Nessun errore tecnico registrato."
L.technicalLogEntry = "%s  ·  %s"
L.technicalLogRepeated = "%s (×%d)"
L.technicalLogKinds = {
    chat = "Il client ha rifiutato la registrazione del prefisso di Viperium.",
    send = "Un invio tra addon non è riuscito.",
    access = "L’accesso ai dati condivisi è stato sospeso.",
}
L.capabilityCodes = {
    guildDiagnostics = "diagnostica",
    publishAnnouncement = "annunci",
    createEvent = "eventi",
    createRestrictedEvent = "gare",
    manageOwnEvent = "gestione",
    moderatePublic = "modera",
}
L.debugCopy = "Registro di Viperium. Premi Ctrl+C per copiare il testo selezionato."
L.debugProbeCommand = "prova"
L.debugSetCommand = "set"
L.debugSetHead = "testa"
L.debugSetNeck = "collo"
L.debugSetShoulder = "spalle"
L.debugSetHelp = "Usa /vm log set [testa|collo|spalle]."
L.debugSetResult = "Build %s · cache %s · setID #16: %s"
L.debugSetReady = "pronta"
L.debugSetNotReady = "non pronta"
L.debugSetUnknown = "non leggibile"
L.debugMode = "Modalità debug"
L.diagnosticsExportTitle = "Diagnostica locale"
L.diagnosticsUnknownVersion = "ignota"
L.diagnosticsUnavailable = "non disponibile"
L.diagnosticsUpgradeBuild = "Build Equipaggiamento"
L.diagnosticsUpgradeChecks = "Verifiche Equipaggiamento"
L.diagnosticsUpgradeManual = "Profili manuali"
L.diagnosticsDefenseRatings = "Conversioni {difesa|Defense}"
L.diagnosticsDefenseNow = "{Difesa|Defense} attuale"
L.diagnosticsDefenseConversion = "Per 100 rating: %s · %s · %s"
L.diagnosticsDefenseSkill = "{difesa|Defense}"
L.diagnosticsDefenseParry = "{parata|Parry}"
L.diagnosticsDefenseBlock = "{blocco|Block}"
L.diagnosticsDefenseCurrent =
    "{Difesa|Defense} %s+%s · {schivata|Dodge} %s · {parata|Parry} %s · {blocco|Block} %s · liv. %s"

-- Live checks.
L.liveChecksStart = "Avvia collaudo"
L.liveChecksExport = "Esporta collaudo"
L.liveChecksCopy = "Collaudo Viperium. Premi Ctrl+C per copiare il rapporto selezionato."
L.liveChecksHeader = "Viperium %s | collaudo | timestamp Unix UTC"
L.liveChecksWindow = "Inizio: %d | Ora del rapporto: %d | Stato: %s"
L.liveChecksRunning = "IN CORSO"
L.liveChecksFinished = "CONCLUSO"
L.liveChecksActive = "Collaudo in corso. Puoi esportare i risultati."
L.liveChecksEnded = "Finestra di collaudo conclusa. Puoi esportare i risultati."
L.liveChecksOk = "OK"
L.liveChecksCheck = "DA VERIFICARE"
L.liveChecksProfessionSpec = "Specializzazione di professione rilevata"
L.liveChecksTiming = "Ciclo addon: %d campioni | picco %.2f ms | almeno 16 ms: %d | almeno 50 ms: %d"
L.liveChecksNetwork = "Test di rete Viperium su dati sintetici"
L.liveChecksNetworkInvite = "Per la prova a tre, usa /vm collaudo rete su tre personaggi della stessa gilda."
L.liveChecksNetworkUnavailable = "Scambio di prova in attesa di accesso e roster verificati."
L.liveChecksNetworkReady =
    "Client A: puoi disconnettere il personaggio. Attendi che C completi il recupero prima di rientrare."
L.liveChecksNetworkDelivered = "Client B: conferma di recupero ricevuta dal client C."
L.liveChecksNetworkRecovered = "Client C: recupero riuscito mentre il client A era offline."
L.liveChecksNetworkTraffic = "Messaggi di prova accettati dal gioco: %d | Errori: %d | Limitati: %d"
L.liveChecksNetworkPeers = "Altri client con scambio di prova confermato: %d"
L.liveChecksNetworkRoles = {
    "A · Autore del record",
    "B · Copia del record",
    "C · Recupero dalla copia",
}
L.liveChecksNetworkWait = {
    "Client A: attendi la conferma di C prima di disconnetterti.",
    "Client B: tieni il personaggio online per inoltrare la copia.",
    "Client C: tieni il personaggio online. Il recupero parte quando A risulta offline.",
}
L.liveChecksNetworkSteps = {
    prefix = "Prefisso riservato al collaudo",
    guild = "Annuncio di collaudo ricevuto in gilda",
    ready = "Client C pronto a recuperare dalla copia del client B",
    cached = "Copia ricevuta dall’autore e verificata",
    relaySent = "Frammenti della copia inviati a C",
    delivered = "Conferma di C ricevuta",
    cacheReady = "Disponibilità della copia confermata da B",
    sourceOffline = "Client autore osservato offline nel roster",
    recovered = "Copia recuperata da B e verificata",
}
L.liveSurfaceTitles = {
    mail = "Cassetta della posta",
    bank = "Banca del personaggio",
    auction = "Casa d’aste",
    trade = "Commercio tra giocatori",
}
L.liveSurfaceStates = {
    ok = "OK",
    pending = "DA VERIFICARE",
    unavailable = "API NON DISPONIBILE",
    empty = "LETTO, NESSUN ELEMENTO",
    observed = "OSSERVATO",
    restricted = "LETTURA NON VERIFICATA",
}
L.liveSurfaceLabels = {
    mailInbox = "Stato della posta in arrivo",
    mailOrderInbox = "Lettura degli allegati associati a ordini",
    mailDraft = "Disponibilità dei campi della bozza",
    mailSlots = "Lettura degli allegati della bozza",
    mailDraftPrepared = "Bozza preparata su richiesta",
    mailSendStaged = "Tentativo associato a destinatario e allegati",
    mailSent = "Conferma di invio della posta",
    mailPickupSignal = "Esito postale con oggetto leggibile",
    mailSendEvidence = "Spedizione associata a un ordine",
    mailPickupEvidence = "Ritiro associato a un ordine",
    mailReturnEvidence = "Reso associato a un ordine",
    mailFailureCleared = "Tentativo scartato dopo l’errore",
    mailFailed = "Errore di posta osservato",
    bankTabs = "Accesso alle schede della banca personale",
    bankSnapshot = "Rilevazione della banca in questa apertura",
    bankRecipeCache = "Rilevazione disponibile per lo scambio ricette",
    bankRefreshed = "Rilevazione aggiornata dopo una modifica",
    bankClosed = "Scansione arrestata alla chiusura",
    auctionTransport = "Canale nativo pronto per le richieste",
    auctionBrowse = "Lettura dei risultati di ricerca",
    auctionFull = "Disponibilità della lista completa",
    auctionSearch = "Aggiornamento dopo una ricerca",
    auctionOwned = "Lettura delle tue inserzioni",
    auctionBids = "Lettura delle tue offerte",
    tradePartner = "Controparte riconosciuta nel roster",
    tradeOffer = "Lettura degli oggetti offerti",
    tradeAcceptance = "Conferma osservata",
    tradeStaged = "Offerta rilevata al momento della conferma",
    tradeCompleted = "Scambio riuscito segnalato dal gioco",
    tradeCancelCleared = "Offerta scartata dopo l’annullamento",
    tradeCancelled = "Annullamento segnalato dal gioco",
    tradeEvidence = "Scambio associato a un ordine",
}
L.liveChecksTimeline = "Sequenza recente degli eventi | secondi dall’avvio"
L.liveChecksEvents = "Eventi ricevuti dal client. L’esito delle operazioni va verificato."
L.liveChecksDomainEvents = "Aggiornamenti applicati da Viperium durante il collaudo"
L.liveChecksObserved = "%s | OSSERVATO x%d"
L.liveChecksErrors = "Errori Lua durante il collaudo"
L.liveChecksNoErrors = "Nessun errore registrato nella finestra di collaudo."
L.liveShareActive = "Collaudo guidato in corso · il referente può leggere la sintesi."
L.liveShareDenied = "Il collaudo a distanza è riservato al referente della build debug."
L.liveShareMemberMissing = "Indica il nome di un altro gildano collegato."
L.liveShareCooldown = "Attendi qualche secondo prima di chiedere un’altra sintesi."
L.liveShareRequested = "Sintesi richiesta al tester."
L.liveShareStartRequested = "Avvio del collaudo richiesto al tester."
L.liveShareSendFailed = "La richiesta non è partita. Riprova tra qualche secondo."
L.liveShareTimeout =
    "Nessuna sintesi ricevuta. Controlla che il tester sia online con la build debug attuale."
L.liveShareHeader = "Viperium · sintesi del collaudo ricevuta"
L.liveShareMetrics =
    "Ciclo addon · %d campioni · picco %.2f ms\nCicli di almeno 16 ms · %d\nCicli di almeno 50 ms · %d\nErrori Lua registrati · %d"
L.liveChecksPagesCompact = "Pagine aperte sotto 940 px | %s"
L.liveChecksPagesWide = "Pagine aperte da 940 px | %s"

-- Differences between our data and the game.
L.reportVersion = "Addon %s  ·  Protocollo %d  ·  Schema %d"
L.reportBuild = "Client %s  ·  Build %s  ·  Interface %s  ·  Progetto %s"
L.reportRoster = "Roster verificato: %s"
L.reportChat = "Prefisso chat: %s  ·  Codici registrazione / ultimo invio: %s / %s"
L.reportPeers = "Client Viperium online rilevati: %d"
L.reportTraffic = "Sincronizzazione centrale · Ricevuti: %d · Inviati: %d · Falliti: %d"
L.reportRejected = "Sincronizzazione centrale · Scartati: %d · Versioni incompatibili: %d"
L.reportFeatureTraffic = "Moduli · Inviati: %d · Falliti: %d · Rallentati dal client: %d"
L.reportFieldData = "Dati raccolti in gioco · Prezzi: %d · Pesci: %d · Materiali: %d · Membri: %d"
L.reportFeatureBacklog = "Moduli · Invii in attesa: %d · Modifiche non accodate: %d"
L.reportBattlegroundSources = "Campi di battaglia · Messaggi Onore leggibili: %s · Rilevamento istanza: %s"
L.reportBattlegroundHonor =
    "Campi di battaglia · Messaggi: %d · Onore: %d · Uccisioni onorevoli: %d · Vittorie: %d · Fuori dal campo: %d"
L.reportBattlegroundCurrency =
    "Campi di battaglia · Variazioni valuta Onore: %d (+%d) · Messaggi non riconosciuti: %d"
L.reportBattlegroundInstance =
    "Campi di battaglia · ID istanza attuale: %s (%s) · Guadagni non assegnati a gare limitate: istanza illeggibile %d, altro campo %d"
L.reportBattlegroundNoInstance = "illeggibile"
L.reportGuild = "Membri rilevati nel roster: %d  ·  Revisione permessi: %d (%s)"
L.reportNote = "Quello che i membri hanno visto giocando e che non coincide con i dati dell’addon."
L.reportNoteMany = "Le prime %d differenze su %d. «Esporta» le comprende tutte."
L.reportNone = "Tutto ciò che la gilda ha visto finora coincide con i dati."
L.reportExport = "Esporta"
L.reportClear = "Togli le esportate"
L.reportRemove = "Togli dall’elenco"
L.reportExportTitle = "Esporta le differenze"
L.reportExportHint =
    "Premi Ctrl+C, poi incolla il testo nella chat del progetto con Ctrl+V. Dopo puoi togliere dall’elenco ciò che hai esportato."
L.reportExportNext = "Parte successiva"
L.reportExportPart = "Parte %d di %d"
L.reportTitle = "%s · %s"
L.reportCompared = "Nei dati: %s. Nel gioco: %s."
L.reportUnlisted = "Manca nei dati. Nel gioco: %s."
L.reportNamed = "%s, %s"
L.reportGives = "%s da %s"
L.reportAt = "%s a %s"
L.reportMember = "Visto da %d membro"
L.reportMembers = "Visto da %d membri"
L.reportCatches = "Su %d catture"
L.reportLoots = "Su %d bottini"
L.reportShare = "%.0f%%"
L.reportLevels = "livelli %d–%d"
L.reportPoint = "%s %.1f, %.1f"
L.reportZone = "zona %d"
L.reportItem = "Oggetto %d"
L.reportQuest = "Missione %d"
L.reportGain = "%d punti con %s"
L.reportSold = "lo vende %s"
L.reportNotSold = "non lo vende"
L.reportSpots = "Manca nei dati: %s."
L.reportSpotsMore = "Manca nei dati: %s. Altri posti: %d."
L.reportClient = "Gioco %d"
L.reportKinds = {
    blocked = "Azione bloccata",
    start = "Dove si prende",
    finish = "Dove si consegna",
    loot = "Bottino",
    gain = "Reputazione",
    price = "Prezzo",
    seller = "Venditore",
    stock = "Venditore",
    npc = "Posizione",
    zone = "Zona",
    levels = "Livelli",
    fish = "Frequenza",
    spots = "Raccolta",
}

-- What the client refused to the addon.
L.blockedTab = "Blocchi"
L.blockedRun = "Prova a tappeto"
L.blockedNote =
    "Apre una alla volta pagine e finestre e trova quale provoca il blocco. Intanto cambia bersaglio qualche volta."
L.blockedEmpty = "Il gioco non ha bloccato nulla su questo account."
L.blockedCombat = "Non si può fare in combattimento."
L.blockedNoGamepad =
    "Prima attiva l'interfaccia per il joystick nelle opzioni del gioco: con mouse e tastiera il blocco non esce."
L.blockedBefore = "Prima della prova"
L.blockedPage = "Pagina %s"
L.blockedWhere = "Dove"
L.blockedFound = "Causa"
L.blockedRefused = "Bloccata"
L.blockedHere = "Il gioco ha bloccato un'azione in questo momento: la causa può essere una riga sopra."
L.blockedAfter = "Dopo la prova"
L.blockedSkipped = "Saltata"
L.blockedNothing = "Questo personaggio non ha nulla da aprire qui."
L.blockedMarks = "Valori toccati: %s"
L.blockedOnce = "1 volta"
L.blockedTimes = "%d volte"
L.blockedGamepad = "joystick"
L.blockedMouse = "mouse e tastiera"
L.blockedDetail = {
    refused = "Dopo: %s · %s · pagina %s · %s",
    marked = "Dopo: %s · valore toccato: %s · pagina %s · %s",
}
L.blockedFrom = "%s · da %s"
L.blockedEvents = "%s · poco prima: %s"
L.blockedHappened = { control = "controllo perso", death = "morte", fight = "combattimento", loot = "loot" }
L.blockedActions = {
    none = "nessuna azione",
    map = "Mappa",
    quest = "Missione nel diario",
    profession = "Finestra del mestiere",
    finder = "Cerca gruppo",
    mail = "Posta",
    menu = "Menu a tendina",
    command = "Comando in chat",
    whisper = "Sussurro",
    wheel = "Ruota",
    dressing = "Camerino",
    wear = "Indossa",
    invite = "Invito nel gruppo",
    lists = "Tasto Esc e comandi in chat",
}
L.blockedReload =
    "Ora usi l'interfaccia per il joystick: scrivi /reload una volta, altrimenti il gioco può bloccare Viperium."

-- The line to write to a player, with the joystick.
L.whisperTo = "Messaggio per %s"
L.whisperHint = "Messaggio"
L.whisperSend = "Invia"
L.whisperRecent = "Usate da poco"
L.whisperOthers = "Altre frasi"
L.whisperWrite = "Scrivi altro…"
L.whisperAnswer = "Ti ha scritto:"
L.whisperFailed = "Messaggio non inviato: riprova tra poco."

-- Copies of who is offline.
L.relayCategory = "Che cosa cercare"
L.relayRequest = "Cerca"
L.relayKinds = {
    A = "Annunci",
    E = "Calendario",
    O = "Ordini pubblici",
    G = "Ricerche di compagni",
    R = "Ricette",
    C = "Gare",
    F = "Storico gare",
}
L.relayReadOnly = "Sola lettura"
L.relayWaiting = "Chiedo le copie a un gildano online…"
L.relayNoPeer = "Nessun gildano online con Viperium: riprova tra poco"
L.relayReceived = "Copie ricevute da un gildano online"
L.relayPartial = "Risposta arrivata in parte: ripeti la richiesta"
L.relayNoCopy = "Nessuna copia nuova"
L.relayOrder = "Ordine · %s × %d"
L.relayWish = "Ricetta cercata · %s"
L.relayOffer = "Ricetta offerta · %s"
L.relayProvenanceTitle = "Provenienza"
L.relayAuthor = "Autore indicato"
L.relayCopiedFrom = "Copia da"
L.relayOriginalDate = "Data originale"
L.relayReadOnlyShort = "sola lettura"
L.relayListTitle = "%s · copie: %d"
L.relayRowMeta = "Autore: %s · copia da %s"
L.relayEmpty = "Nessuna copia"
L.relayEmptyHint = "Scegli che cosa cercare e premi «Cerca»."
L.relayChoose = "Seleziona una copia"

-- Rehearsals in the game (Prove).
L.rehearsalGroups = { notices = "Avvisi", scenes = "Pagine" }
L.rehearsalNotes = {
    notices = "Viperium si chiude e l'avviso arriva dopo un attimo, come in gioco. La gilda è inventata: niente arriva agli altri e niente resta salvato.",
    scenes = "La pagina si apre con una gilda inventata: niente arriva agli altri e niente resta salvato.",
}
L.rehearsalStart = "Prova"
L.rehearsalAgain = "Ripeti"
L.rehearsalBack = "Torna alle prove"
L.rehearsalChip = "PROVA"
L.rehearsalSign = "PROVA · DATI FINTI"
L.rehearsalClear = "Cancella le prove"
L.rehearsalCleared = "Prove cancellate: %s. I dati veri non sono stati toccati."
L.rehearsalNothingLeft = "Nessuna prova da cancellare: ci sono solo i dati veri."
L.rehearsalLeft = {
    members = "gildani inventati %d",
    notices = "avvisi %d",
    races = "gare %d",
    tournaments = "tornei %d",
    events = "eventi %d",
    groups = "gruppi %d",
    announcements = "annunci %d",
    campaigns = "campagne %d",
    contacts = "contatti %d",
}
L.rehearsalInvented = "GILDA INVENTATA"
L.rehearsalNoGuild = "Le prove partono quando la gilda è caricata: riprova tra qualche secondo."
L.rehearsalNoPage = "Prova: questo collegamento si apre solo con i dati veri."
L.rehearsalNothingSent = "Prova: il gildano è inventato, non è partito nulla."
L.rehearsalSilent = "Non è comparso nulla: controlla le tue opzioni."
L.rehearsalRaceOff = "Il riquadro delle gare è spento nelle tue opzioni."
L.rehearsalNoQuest = "Serve almeno una missione nel diario: prendine una e ripeti."
L.rehearsalRealNeeds = "I motivi che leggi sono quelli veri del tuo personaggio."
L.rehearsalSampleNeeds = "Ora non ti serve nessun dungeon: i motivi sono di esempio."
L.rehearsalShown = {
    popup = "Mostrato come avviso in evidenza.",
    toast = "Mostrato come avviso piccolo.",
    center = "Con le tue opzioni resta solo nel centro notifiche.",
    off = "Non compare: questi avvisi sono spenti nelle tue opzioni.",
}
L.rehearsalTexts = {
    goneMember = "Vashnik Prova",
    whisper = "Ciao, stasera vieni a Scholomance con noi?",
    leather = "{Conciatura|Leatherworking}",
    recruiting = {
        names = { "Korvash", "Zanjara", "Mirelle", "Brakka", "Thunor", "Selmara", "Dravok", "Ulgrin" },
        lines = {
            "ciao, cercate ancora gente? sono al 42",
            "siete attivi anche la sera tardi?",
            "va bene anche se sono appena al 20?",
            "sono in una gilda ma siamo rimasti in tre",
            "ci sono, invitami pure",
            "ne parlo con un amico e vi dico",
            "ah ok",
            "no grazie, cerco altro",
        },
        talk = {
            "ciao! certo, siamo un po' di tutti i livelli. giochi di solito la sera?",
            "sì, dopo cena quasi sempre. fate anche dungeon?",
            "quasi ogni sera, e nel weekend ci organizziamo per qualcosa di più lungo. ti invito?",
        },
        edits = {
            "ciao, siamo una gilda italiana tranquilla, facciamo dungeon insieme quasi ogni sera. se ti va scrivimi",
            "cerchi compagnia per livellare? da noi c'è sempre qualcuno online, scrivimi in privato",
        },
    },
    dungeon = "Dungeon di prova",
    outsideNotes = {
        "Sono già all’ingresso",
        "Cerco gruppo fino all’ultimo boss",
        "Guarisco, prima volta qui",
        "Manca solo il tank",
        "Missioni e tutti i boss",
    },
    outsideFirst = "Ciao, guarisco. C’è posto?",
    outsideReply = "Sì, arrivo. Fate anche le missioni?",
    quest = "Missione di prova",
    announcement = "Annuncio di prova: stasera alle 21 ci troviamo a Orgrimmar.",
    announcementLong = "Annuncio di prova numero %d, lungo quasi quanto permesso, per vedere come va a capo il testo quando qualcuno scrive tutto quello che ha da dire in una volta sola.",
    event = "Evento di prova",
    eventNumber = "Evento di prova %d",
    place = "Orgrimmar",
    farPlace = "Undercity",
    pointer = "È comparsa la freccia verso il posto scelto.",
    race = "Gara di prova",
    raceNumber = "Gara di prova %d",
    fullRace = "Gara di prova al completo",
    lateRace = "Gara di prova con ritardatari",
    missingRace = "Gara di prova con dati mancanti",
    removedRace = "Gara di prova eliminata",
    handResult = "Risultato di prova",
    tournament = "Torneo di prova",
    stage = "Tappa di prova %d",
    recipe = "Ricetta di prova",
    suspended = "motivo di prova scritto da te",
}
-- Each case is { title, what happens and what to look at }.
L.rehearsalCases = {
    gearAtHand = {
        "Pezzi migliori già nelle borse",
        "Premi «Indossa»: ogni pezzo finisce addosso e la pagina passa al prossimo. L'anello il gioco lo rifiuta, e la pagina dice cosa fare. Il pezzo per le spalle è in banca: non ha guida.",
    },
    questPiece = {
        "Missioni per ottenere un pezzo",
        "Ogni missione dice se è fatta, in corso o più avanti. Quella in corso dice cosa manca e dove; il pulsante porta all'ingresso del dungeon.",
    },
    recruitInvite = {
        "Invito a una campagna di reclutamento",
        "Un reclutatore ha avviato una campagna. «Partecipa» la prima volta chiede lo stile del pulsante.",
    },
    recruitTurn = {
        "Il tuo turno di scrivere",
        "Sei a Orgrimmar con un altro: l'attesa finisce, poi il turno passa ogni 10 secondi. Dopo mezzo minuto General è per poco quello di un'altra zona. Prova il clic, l'ingranaggio e il pulsante alla minimappa.",
    },
    recruitWelcome = {
        "Un nuovo gildano da accogliere",
        "La scheda con «Dai il benvenuto» dopo che un contatto è entrato in gilda.",
    },
    recruitAnswer = {
        "Qualcuno risponde, da reclutatore",
        "Un caso ogni 10 secondi: chi ha scritto a te, chi aspetta ancora un tuo messaggio, chi ti passa un compagno, chi è in un'altra gilda. Alla fine due con cui già parli, in una riga ciascuno, e sotto due nuovi. «Ci pensa» toglie la riga e tiene la persona in «Da risentire».",
    },
    recruitBox = {
        "Invitare un contatto in gilda",
        "Il riquadro con la riga già selezionata. Premi Ctrl+C e leggi cosa fare. Dopo 12 secondi il gioco finto conferma e il riquadro si chiude.",
    },
    recruitHelper = {
        "Qualcuno risponde, da aiutante",
        "Prova «Passa a un reclutatore». Dopo un po' un reclutatore se ne occupa e puoi avvisare chi ha scritto.",
    },
    recruitLast = {
        "Fine della campagna",
        "L'ultimo reclutatore che esce chiude la campagna; dopo 10 secondi, la domanda che arriva dopo tre ore.",
    },
    recruitStyle = {
        "Scelta dello stile del pulsante",
        "La pagina che appare la prima volta che partecipi.",
    },
    recruitPage = {
        "Reclutamento: pagina e campagne passate",
        "Persone, contatti, numeri e testi di una campagna inventata. In Contatti: chi è da risentire, chi è rimasto senza seguito e chi ha detto no. Le campagne finite sono nel Quadro.",
    },
    questSpace = {
        "Fai spazio nel diario",
        "Le missioni da lasciare, da quella che conviene meno, e la domanda prima di abbandonarne una.",
    },
    dungeonQuest = {
        "Una missione di dungeon",
        "La pagina di The Pariah's Instructions a metà strada, con due compagni in gruppo: uno ha la missione, l’altro no. Le frecce in alto passano alle altre missioni.",
    },
    dungeonWalk = {
        "Guidami in un Dungeon",
        "La finestra ti accompagna in Sunken Temple: ogni pochi secondi il gruppo cambia stanza o uccide un boss. Prova anche i pulsanti, l'angolo in basso a destra per la dimensione e il simbolo in alto per la trasparenza.",
    },
    entrance = {
        "Davanti a un dungeon con la chiave",
        "Il riquadro che appare appena fuori quando hai premuto Portami qui: prima Scholomance, poi The Drowned City.",
    },
    raidElsewhere = {
        "Davanti a un Raid con un altro gruppo",
        "Il riquadro che avvisa prima di entrare in un Raid con chi non è della gilda, se in settimana lo stesso Raid è in calendario. «Ho capito» lo chiude, «Vedi l’evento» apre la pagina.",
    },
    gearBeside = {
        "Il tuo equipaggiamento accanto al personaggio",
        "Il pannello che si apre con la finestra del personaggio, qui da solo. Premi «Indossa»: il primo pezzo sparisce dall’elenco, uno resta perché il gioco non risponde.",
    },
    rollHint = {
        "Il consiglio quando si tira il dado",
        "Due pezzi: uno per te, uno che serve di più a un gildano. Nel gioco la riga è sotto la finestra del dado e non ha pulsanti.",
    },
    dungeonShare = {
        "Missioni da condividere nel dungeon",
        "Sei a Maraudon con due compagni a cui mancano missioni che hai tu. «Condividi» qui non invia nulla.",
    },
    questTour = {
        "Giro delle missioni mentre giochi",
        "La finestra di un giro a Un'Goro Crater: due fermate, poi una missione che rende poco e la zona dopo. «Abbandona» qui non tocca il tuo diario.",
    },
    wishSaved = {
        "«Lo voglio» su un oggetto",
        "Un pezzo salvato: prova «Annulla» o «Guidami», poi sposta il riquadro. Sparisce dopo pochi secondi.",
    },
    wishFull = {
        "Dodici pezzi già seguiti",
        "Per seguirne un altro scegli quale mettere in pausa. Resta comunque nella lista.",
    },
    dungeonWalkLong = {
        "Guidami in un Dungeon lungo",
        "A Blackrock Depths scegli prima il percorso. Poi prova «Tappe» e le righe facoltative. Alla fine un wipe: rientri e vedi la strada dall'entrata.",
    },
    pointer = {
        "Freccia verso un posto",
        "Compare la freccia che apri dai pulsanti Mappa. Girati e cammina: segue il punto, 120 iarde a nord. Dopo dieci secondi il posto è lontano: porta allo zeppelin da prendere. Con il mouse sopra leggi la destinazione, con il clic destro la togli.",
    },
    dungeon = {
        "Dungeon per il tuo livello",
        "Un gildano cerca compagni per un dungeon adatto al tuo livello, dove però non hai nulla da fare.",
    },
    dungeonNeeded = {
        "Dungeon che ti serve",
        "Lo stesso avviso quando lì hai missioni o oggetti utili, con i motivi. Resta finché scegli «Mi interessa», «Non ora» o «Silenzia per oggi».",
    },
    questHelp = {
        "Aiuto per una missione che hai anche tu",
        "Un gildano chiede aiuto per una missione che è nel tuo diario.",
    },
    battleground = {
        "Campo di battaglia per il tuo livello",
        "Un gildano cerca compagni per un campo di battaglia. Serve almeno il livello 10.",
    },
    groupBusy = {
        "Due ricerche mentre sei occupato",
        "Arrivano mentre combatti: non compare nulla. Qualche secondo dopo la fine esce la prima, «1 di 2», e con la risposta la seconda.",
    },
    groupQuick = {
        "Riquadro rapido",
        "Quello che si apre dal pulsante accanto alla minimappa: un gildano cerca già, oppure scegli un altro Dungeon e premi «Cerca gruppo».",
    },
    groupSearch = {
        "Cerchi un gruppo e qualcuno si propone",
        "Compare il riquadro della tua ricerca, poi si propongono tre gildani, uno alla volta. Prova anche «Invita». Il terzo è già con te: al posto del pulsante c’è «In gruppo».",
    },
    outsideSearch = {
        "Restano posti liberi nel gruppo",
        "Il riquadro propone «Cerca fuori gilda», poi due esterni prendono gli ultimi posti: la ricerca si chiude automaticamente e puoi togliere l’annuncio.",
    },
    outsidePlayers = {
        "Ricerca fuori gilda",
        "La pagina della tua ricerca con giocatori, gruppi e messaggi inventati. Prova filtri, «Invita», «Scrivi», «Chiedi posto» e «Pubblica il gruppo»: non parte niente.",
    },
    gathering = {
        "Dove farmare",
        "La finestra con le zone migliori per un erborista del tuo livello. Le zone sono vere, il grado è inventato.",
    },
    wheel = {
        "Ruota per il joystick",
        "Le pagine in cerchio, due facce da otto. Col joystick: la levetta destra o la croce sceglie, i dorsali girano la ruota. Qui non apre le pagine e si chiude dopo pochi secondi.",
    },
    gamepadLesson = {
        "Tasti del joystick",
        "Ciò che si vede la prima volta che apri la finestra col joystick. Poi si ritrova in Opzioni. «Ho capito» lo chiude.",
    },
    whisperLine = {
        "Scrivi a un gildano col joystick",
        "La finestra che prende il posto della chat del gioco: frasi pronte, oppure «Scrivi altro…» con le lettere sullo schermo. Nella prova non parte nulla.",
    },
    whisperAnswer = {
        "Rispondi a un sussurro col joystick",
        "Ciò che si apre col joystick quando qualcuno ti scrive: il suo messaggio e le risposte pronte. Nella prova non parte nulla.",
    },
    guildLink = {
        "Link di Discord",
        "La finestra con un link inventato, già selezionato. Premi Ctrl+C: dice «Copiato» e si chiude automaticamente.",
    },
    announcement = {
        "Nuovo annuncio di gilda",
        "Un ufficiale pubblica un annuncio.",
    },
    eventReminder = {
        "Evento tra 15 minuti",
        "Il promemoria di un evento a cui sei iscritto.",
    },
    eventStart = {
        "Evento che inizia",
        "Un evento a cui sei iscritto comincia dopo pochi secondi. L’avviso resta finché non lo chiudi.",
    },
    eventChanged = {
        "Evento modificato",
        "L’organizzatore cambia un evento a cui sei iscritto.",
    },
    recipeWanted = {
        "Qualcuno cerca una tua ricetta",
        "Un gildano cerca una ricetta di cui hai una copia.",
    },
    craftReady = {
        "Creazione di nuovo pronta",
        "Finisce l’attesa di giorni di una tua creazione, come una trasmutazione.",
    },
    specializationNew = {
        "Specializzazione sbloccata",
        "Una tua professione arriva al grado in cui si sceglie la specializzazione.",
    },
    order = {
        "Ordine di artigianato",
        "Cambia un ordine che ti riguarda.",
    },
    raceEnrolled = {
        "Ti iscrivono e ti tolgono da una gara",
        "Un responsabile ti iscrive a una gara senza chiedertelo e dopo pochi secondi ti toglie.",
    },
    scaglieGiven = {
        "Scaglie assegnate a mano",
        "Un responsabile ti dà 50 Scaglie e 20 punti in una gara.",
    },
    scaglieDirect = {
        "Scaglie assegnate senza un evento",
        "Il capogilda ti dà 30 Scaglie fuori da ogni gara: l'avviso dice il motivo.",
    },
    raceNew = {
        "Nuova gara pubblicata",
        "Un organizzatore pubblica una gara che comincia tra un’ora.",
    },
    race = {
        "Gara dall’inizio alla fine",
        "In 40 secondi: inizio, punti che volano nel riquadro, sorpasso, punti di un rivale e avviso di fine.",
    },
    raceLate = {
        "Gara scaduta, ma ti mancano campi",
        "Il tempo è finito e hai giocato 1 campo di battaglia su 3: il riquadro resta e dopo poco ne concludi un altro.",
    },
    stageMoved = {
        "Tappa di torneo spostata",
        "Cambia la data di una tappa di un torneo a cui partecipi.",
    },
    scaglie = {
        "Scaglie vinte",
        "Hai vinto 100 Scaglie in una gara.",
    },
    queue = {
        "Più avvisi insieme",
        "Quattro avvisi nello stesso momento: devono uscire uno dopo l’altro, senza coprirsi.",
    },
    combat = {
        "Avviso durante un combattimento",
        "Un annuncio arriva mentre combatti: deve comparire solo alla fine, dopo circa 8 secondi.",
    },
    suspended = {
        "Versione sospesa",
        "La finestra che vede chi ha una versione che hai sospeso, con il motivo.",
    },
    withoutData = {
        "Senza i dati del gioco",
        "La finestra che vede chi ha Viperium senza ViperiumDB, o con una versione diversa.",
    },
    fullGuild = {
        "Gilda piena",
        "Tutte le pagine cariche: gara con 64 iscritti, torneo con 12 tappe, molti gruppi, eventi, annunci e notifiche.",
    },
    emptyGuild = {
        "Gilda vuota",
        "Le stesse pagine quando non c’è ancora nulla: cosa vede chi apre Viperium per la prima volta.",
    },
    homeWaiting = {
        "Panoramica: ciò che aspetta te",
        "In cima un raid a cui non hai risposto, due pezzi migliori nelle borse e una versione nuova. «Rispondi» apre il raid: dopo la risposta la riga sparisce.",
    },
    homeFirst = {
        "Panoramica: addon appena installato",
        "Un personaggio di livello 24: in cima i primi passi, poi la zona adatta al livello. «Scegli» apre le guide, «Apri il link» qui toglie solo la voce, «Nascondi» chiude i primi passi e ciò che manca va in fondo.",
    },
    homeEmpty = {
        "Panoramica: nessuna guida e gilda ferma",
        "Al posto delle guide c'è un riquadro con due pulsanti: scegliere le guide o usare quelle consigliate. In basso tre riquadri portano a gruppi, richieste e calendario.",
    },
    raidAnswer = {
        "Un raid che aspetta la tua risposta",
        "Rispondi con un clic, cambia ruolo e guarda chi manca. Torna poi al calendario: nell'Agenda c'è un evento per ogni risposta.",
    },
    raidEvent = {
        "Raid nel calendario",
        "Un raid da 10 posti quasi pieno, organizzato da te: posti per ruolo, lista d'attesa e incerti.",
    },
    raidReserves = {
        "Soft reserve da scegliere",
        "Manca un’ora alla chiusura delle prenotazioni e non hai scelto niente. «Apri» porta ai pezzi del raid.",
    },
    raidCheck = {
        "Cosa manca prima di un Raid",
        "Mezz’ora prima del Raid, una volta sola, a chi ha qualcosa da riparare o non ha pozioni o cibo. «Apri» porta all’evento, con le righe «Nelle borse» e «Riparazioni».",
    },
    lootReserved = {
        "Bottino: tira un pezzo prenotato da te",
        "Si apre il bottino del boss, poi parte il tiro tra te e un altro. Premi Need: il dado si ferma su 87. Il numero è inventato, /roll non parte.",
    },
    lootFree = {
        "Bottino: tira un pezzo libero",
        "Need, Greed e Pass in quattro. Prova una volta Need e una Greed: con Greed esce 95 ma vince chi ha scelto Need.",
    },
    lootWatched = {
        "Bottino: tirano altri",
        "Il pezzo è prenotato da altri due: vedi solo una striscia, poi chi ha vinto.",
    },
    lootMaster = {
        "Bottino: lo assegni tu",
        "Sei il master looter di un raid inventato: avvia i tiri, consegna, prova «Altro». Gli altri tirano da soli.",
    },
    masterLootOff = {
        "Master Loot non attivo",
        "Guidi un raid con le reserve e Master Loot è spento. «Attiva» qui non cambia il tuo gruppo.",
    },
    lootRecord = {
        "Registro del bottino",
        "Il bottino della serata: un pezzo da consegnare con il tempo che resta, gli altri con chi li ha avuti e perché. «Serata prima» mostra quella della settimana scorsa.",
    },
    raidReady = {
        "Prima del raid",
        "Vieni e non hai ancora scelto: sotto la risposta ci sono le quattro righe, in Panoramica la riga per scegliere. «Scegli» apre le soft reserve.",
    },
    raidReserve = {
        "Soft reserve di un raid",
        "Prenota e togli un pezzo, prova i tre filtri e guarda chi ha scelto. Passa il mouse su un pezzo prenotato: la descrizione dice da chi.",
    },
    raidRules = {
        "Regole delle soft reserve",
        "Il raid lo organizzi tu: cambia raid e numero, aggiungi una hard reserve, chiudi e riapri le prenotazioni.",
    },
    raidReport = {
        "Resoconto della serata",
        "L’evento di un Raid finito, visto da chi l’ha organizzato: boss, tentativi, presenti e bottino. «Strategia» apre la guida del boss da rivedere.",
    },
    raidChecks = {
        "Chi ha tutto prima di un Raid",
        "L’elenco di chi viene nell’ora prima del Raid, visto da chi organizza: quanti hanno tutto e, accanto al nome, cosa manca.",
    },
    eventForm = {
        "Nuovo evento",
        "Il modulo con Maraudon già scelto: cambia dungeon, tipo e giorno e guarda cosa si compila. Apri «Altre opzioni» e premi Crea evento: resta nella prova.",
    },
    raidRoster = {
        "Roster dei Raid",
        "Due roster senza data: scegli le tue sere e gli orari, proponiti e poi ritirati, passa da un roster all’altro. Chi crea i Raid apre le proposte, accetta qualcuno, prova «Più avanti», «Aggiungi o togli» e «Modifica».",
    },
    raidRosterNone = {
        "Nessun roster",
        "La pagina prima del primo roster. Chi crea i Raid preme «Nuovo roster» e lo crea: resta nella prova. Gli altri possono già dire le loro sere.",
    },
    rosterNew = {
        "Nuovo roster",
        "Un ufficiale ha creato un roster a cui puoi proporti. «Apri» porta al roster.",
    },
    rosterIn = {
        "Entrato nel roster",
        "Un ufficiale ha accettato la tua proposta. «Apri» porta al roster, dove ci sei anche tu.",
    },
    raidSquad = {
        "Squadra raid, vista da un ufficiale",
        "Raid di gilda con una data per Onyxia: in alto chi può entrare, chi non ha l’amuleto e chi l’ha già uccisa con un altro gruppo. Sotto, per ruolo, quanti vengono e quanti ne mancano.",
    },
    accesses = {
        "Accessi di tutti",
        "Dungeon › Accessi da sbloccare con una gilda inventata: a destra chi è al tuo stesso passo, gli altri e chi ha già la chiave. «Cerca insieme» qui non apre la ricerca.",
    },
    milestones = {
        "Traguardi della gilda",
        "Panoramica, più in basso «In gilda»: un gildano al 60 e una professione a 300, con «Complimenti». Premilo: il tasto sparisce e qui non si scrive a nessuno.",
    },
    guildBoard = {
        "Quadro della gilda",
        "La pagina di capogilda e vice con una gilda inventata: attività, dungeon, raid, ordini, equipaggiamento, ruoli e professioni. Clicca un gildano al 60 per vedere cosa gli manca, poi prova «30 giorni». In fondo «Entrate e uscite».",
    },
    helpMates = {
        "Chi puoi aiutare",
        "Quattro compagni a cui serve qualcosa che sai fare e uno che può aiutare te. I pulsanti qui non scrivono a nessuno.",
    },
    lateRace = {
        "Gara con ritardatari, vista da chi organizza",
        "Il tempo è scaduto e quattro iscritti non hanno finito. Apri «Termina la gara» e prova le due scelte.",
    },
    awardLog = {
        "Registro di punti e Scaglie",
        "Risultati inseriti a mano, una correzione, una gara eliminata e una arrivata tardi. Scegli un personaggio e una riga: sotto compare chi ha fatto cosa.",
    },
    wishList = {
        "«Lo voglio» con 14 pezzi",
        "Raggruppati per luogo: prova «Recenti», «Guidami», «Guidami per tutti», «Lo segui» e la × per togliere.",
    },
    wishRoad = {
        "Percorso BIS al livello 56",
        "Prima i passi che puoi finire subito, dal più semplice, poi «Sali al livello 58» e quelli che lo chiedono. Prova anche BIS e «Cosa mi manca».",
    },
    wishDetail = {
        "Dettaglio di un riquadro del percorso",
        "I pezzi del primo posto, i passi in ordine e il perché. Clicca un pezzo per la sua guida, poi torna a Cosa fare e apri un altro riquadro.",
    },
    collection = {
        "Oggetti speciali in ogni stato",
        "Una borsa più grande, una missione da consegnare e una in corso, ricompense per un livello più alto e altre ottenute. Prova i filtri e apri le righe per vedere come si ottengono.",
    },
    missingData = {
        "Dati mancanti",
        "Gara con iscritti usciti dalla gilda, livelli e classi sconosciuti e un oggetto che il gioco non riconosce.",
    },
    worldEvents = {
        "Guide agli eventi del gioco",
        "Le guide di tutti gli eventi, anche fuori stagione. Nella finestra vera ognuna compare solo mentre l'evento è in corso.",
    },
    specialization = {
        "Specializzazione di una professione",
        "Un fabbro a metà strada per Weaponsmith: i passi fatti sono verdi, il prossimo dice cosa manca. Prova i due modi sopra i passi e le altre schede.",
    },
    firstProfession = {
        "Personaggio senza professioni",
        "Le professioni da imparare, con quelle consigliate alla tua classe e gli istruttori più vicini. I pulsanti Mappa aprono davvero la mappa.",
    },
    dungeonPlan = {
        "Prequest di un dungeon",
        "Maraudon con prequest a metà e missioni già prese. In alto deve dire cosa manca prima di cercare gruppo; «Portami alla prossima» porta dove si prende o si consegna.",
    },
    firstDungeon = {
        "Personaggio di livello 5: quanto manca al primo dungeon",
        "La pagina del dungeon mostra il primo da fare, quanti livelli mancano e da che livello si prendono le sue missioni.",
    },
    reputationsLoading = {
        "Reputazioni in caricamento",
        "Per quattro secondi vedi il riquadro del caricamento, poi la pagina compare già completa.",
    },
}
