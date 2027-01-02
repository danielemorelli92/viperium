local _, addon = ...
-- Every word of Viperium's own that the player reads, in Italian. This file has
-- the names of the pages, the window and what several pages share; each area has
-- a file of its own, LocaleXxx.lua, and a text is written in one place only.
-- Names of the game are written in both languages, {Italiano|English}: Terms.lua
-- chooses one at load.
addon.L = {}
local L = addon.L

-- Names of the pages, as the menu, the notices and the search write them.
L.title = "Viperium"
-- Shown alone in the chat, in place of the addon (Main.lua).
L.updateNeedsRestart =
    "Viperium è stato aggiornato: chiudi e riapri il gioco per usarlo. Se succede ancora, reinstallalo."
L.startFailed = "Viperium non è partito. Se lo hai appena aggiornato, chiudi e riapri il gioco."
L.overview = "Panoramica"
L.competitions = "Gare"
L.scaglie = "Scaglie"
L.tournaments = "Tornei"
L.adjust = "Assegna o togli"
L.groups = "Cerca compagni"
L.goals = "Raid di gilda"
L.bisRoad = "Percorso BIS"
L.search = "Cerca"
L.calendar = "Calendario"
L.collection = "Oggetti speciali"
L.upgrades = "Equipaggiamento"
L.crafting = "Artigianato"
L.members = "Membri"
L.notifications = "Notifiche"
L.diagnostics = "Diagnostica"
L.administration = "Amministrazione"
L.options = "Opzioni"
L.publicCopies = "Dati di chi è offline"
L.discord = "Discord"
L.reports = "Differenze"
L.announcements = "Annunci"
L.treasury = "Tesoro"
L.activities = "Attività consigliate"
L.rehearsals = "Prove"

-- The menu and the top of the window.
L.defaultRanks = "Ripristina i gradi del roster"
L.currentRole = "Ruolo Viperium: %s"
L.windowClose = "Chiudi Viperium"
-- The menu: one concrete name for each thing a member looks for.
L.navigationNames = {
    equipment = "Equipaggiamento",
    class = "Classe",
    professions = "Professioni",
    reputations = "Reputazioni",
    quests = "Missioni",
    dungeons = "Dungeon",
    discoveries = "Scoperte",
    help = "Compagni",
    crafting = "Artigianato",
    bis = "Percorso BIS",
    goals = "Raid di gilda",
    events = "Eventi",
    guild = "Gilda",
    tools = "Opzioni",
}
L.navigationAbout = {
    home = "Le guide che stai seguendo e cosa c’è di nuovo.",
    equipment = "Cosa indossi, cosa cambiare e dove prenderlo.",
    class = "Come giocare la tua classe, in gruppo e da solo.",
    professions = "Come far salire le professioni e dove trovare le ricette.",
    reputations = "Cosa offre ogni fazione e come ottenerlo.",
    quests = "Zone al tuo livello e missioni da fare.",
    dungeons = "Guide, bottino e accessi di dungeon e raid.",
    discoveries = "Oggetti particolari e feste del gioco, con i loro premi.",
    help = "Chi puoi aiutare, chi può aiutare te, chi cerca un gruppo.",
    crafting = "Ordini tra compagni e ricette degli artigiani.",
    bis = "I pezzi migliori per te: dove andare adesso e cosa ti manca.",
    goals = "La prossima uscita, chi manca e quanto è pronta la squadra.",
    events = "Appuntamenti, gare e tornei.",
    guild = "Membri, annunci, Scaglie e canali.",
}
L.navigationSections = {
    improve = "Migliora",
    explore = "Esplora",
    together = "Collabora",
    guild = "Gilda",
}
-- Shorter still, for a window where the tabs do not fit (UI:layoutTabs).
L.navigationTabsShort = { discord = "Discord", recruiting = "Recluta" }
-- Short tab captions where the section name already says the rest.
L.navigationTabs = {
    rewardRecipeMaterials = "Le mie professioni",
    recipeExchange = "Ricette",
    dungeonLoot = "Dungeon e Raid",
    guildBoard = "Quadro",
    ["groups#help"] = "Chi puoi aiutare",
    rewardAccess = "Accessi da sbloccare",
    collection = "Oggetti speciali",
    worldEvents = "Feste del gioco",
    classGuide = "Guida PvE",
    ["classGuide#pvp"] = "Guida PvP",
    ["classGuide#quests"] = "Missioni di classe",
    crafting = "Ordini",
    ["crafting#catalog"] = "Cosa si può ordinare",
    ["crafting#registration"] = "Profilo artigiano",
    competitions = "Gare",
    treasury = "Scaglie",
    awardLog = "Registro",
    discord = "Discord e Telegram",
    options = "Generali",
    notificationSettings = "Avvisi",
    diagnostics = "Dati e diagnostica",
}
L.resize = "Ridimensiona"
L.shellCollapse = "Stringi il menu"
L.shellCollapseAbout = "Restano solo i simboli, più spazio alla pagina."
L.shellExpand = "Allarga il menu"
L.shellExpandAbout = "Mostra i nomi accanto ai simboli."
L.shellPathList = "Scegli dall’elenco"
L.shellBackTo = "Torna a: %s"
L.shellBalance = "Le tue Scaglie"
L.shellSyncedNow = "Aggiornato ora"
L.shellSyncedMinute = "Aggiornato 1 minuto fa"
L.shellSyncedMinutes = "Aggiornato %d minuti fa"
L.shellSyncedHour = "Aggiornato 1 ora fa"
L.shellSyncedHours = "Aggiornato %d ore fa"
L.shellVersion = "Viperium %s"

-- Panoramica.
-- A short line for the cards; miningHints has the same as facts for the page.
L.homeGatherVeins = {
    rewardMiningCopper = "Estrai Copper Vein · Durotar",
    rewardMiningTin = "Estrai Tin Vein · The Barrens",
}
L.dashboardDate = "%s %d %s"
L.dashboardWeekdays = { "lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato", "domenica" }
L.dashboardEventRunning = "In corso"
L.homeClassQuest = "Missione di classe: %s"
L.homeZoneLevels = "livelli %d–%d"
L.homeZoneReadyOne = "1 da consegnare"
L.homeZoneReady = "%d da consegnare"
L.homeZoneOpenOne = "1 missione per te"
L.homeZoneOpen = "%d missioni per te"
L.homeZonePotentialOne = "una missione adatta"
L.homeZonePotential = "circa %d missioni adatte"
L.homeProfessionRank = "Impara il prossimo grado: %s"
L.homeProfessionNext = "Prosegui la professione al prossimo passo"
L.homeGatherItem = "Raccogli %s"
L.homeGatherSkin = "Scuoia %s"
L.homeGatherFish = "Pesca %s"
L.homeGatherFishing = "Vai a pescare: %s"
L.homeGatherWaters = {
    rewardFishingStarterPractice = "Vai a pescare: Durotar o Mulgore",
    rewardFishingCityPractice = "Vai a pescare in una capitale",
    rewardFishingExpertPractice = "Vai a pescare: Dustwallow Marsh o Stranglethorn Vale",
}
L.homeGatherZone = {
    herbs = "Raccogli erbe: %s",
    ore = "Estrai minerali: %s",
    skins = "Scuoia animali: %s",
}
L.homeProfessionFirst = "Impara una professione"
L.homeProfessionSecond = "Impara una seconda professione"
L.homeProfessionLearn = "Puoi averne due. Gli istruttori sono nelle capitali"
L.homeProfessionStart = "Inizia %s"
L.homeSecondary = {
    [129] = "{Primo Soccorso|First Aid}",
    [185] = "{Cucina|Cooking}",
    [356] = "{Pesca|Fishing}",
}
L.homeProfessionSecondary = {
    [129] = "Bende per tutti: Arnok, a Orgrimmar",
    [185] = "Cibo con bonus: Zamja, a Orgrimmar",
    [356] = "Si alza bene insieme a {Cucina|Cooking}: Lumak, a Orgrimmar",
}
L.homeDungeonTake = "Da prendere: %s"
L.homeDungeonComplete = "Da completare: %s"
L.homeDungeonMoreOne = "%s e un'altra"
L.homeDungeonMore = "%s e altre %d"
L.homeDataTitle = "Completa i dati di Viperium"
L.homeDataMeta = "ogni voce sparisce dopo la lettura"
L.homeData = {
    bank = { "Apri la banca", "per contare materiali, ricette ed equipaggiamento che hai già" },
    professions = { "Apri la finestra di %s", "per scegliere le ricette e i materiali della guida" },
    mailbox = { "Apri la cassetta postale", "per contare i materiali che hai nella posta" },
    auction = { "Apri la casa d'aste", "per confrontare i costi delle ricette" },
    -- Only among the first steps, with the button that does them.
    guides = { "Scegli le guide da seguire", "qui trovi sempre il loro prossimo passo", "Scegli" },
    discord = { "Entra su Discord", "voce durante dungeon e raid", "Apri il link" },
}
L.homeSteps = "Primi passi"
L.homeStepsMeta = "ogni voce sparisce quando è fatta"
L.homeStepsHide = "Nascondi"
L.homeNow = "Adesso"
L.homeAtLevel = "Al tuo livello"
L.homeLevelShare = "%d%% verso il livello %d"
L.homeAnd = "%s e %s"
L.homeForBuild = "per %s"
L.homeAnyDungeon = "Scegli un dungeon"
L.homeAnyDungeonMeta = "Missioni, bottino e gruppo di gilda"
L.homeRewardReady = "puoi già prenderlo da %s"
L.homeRewardReadyNow = "puoi già prenderlo"
L.homeRewardMissing = "serve %s, ti mancano %s punti"
L.homeSettingsClose = "Chiudi"
L.homeEvent = "%s, %s"
L.homePiece = "1 pezzo migliore è già nelle tue borse"
L.homePieces = "%d pezzi migliori sono già nelle tue borse"
L.homeSee = "Vedi"
L.homeRelease = "È uscita Viperium %s"
L.homeReleaseHow = "si aggiorna dall’app"
L.homeFollowing = "Stai seguendo"
L.homeFollowingOne = "1 guida · il suo prossimo passo"
L.homeFollowingMany = "%d guide · il prossimo passo di ognuna"
L.homeFollowingNone = "Non stai seguendo nessuna guida"
L.homeFollowingAbout = "Scegline una e qui trovi sempre il suo prossimo passo."
L.homeFollowingChoose = "Scegli le guide"
L.homeFollowingAdvised = "Usa quelle consigliate"
L.homeEdit = "Modifica ›"
L.homeOpen = "Apri"
L.homeFinds = "Alla tua portata"
L.homeFindsMeta = "cosa puoi migliorare e dove si prende"
L.homeFindFrom = "%s: %s"
L.homeDiscover = "Da scoprire"
L.homeDiscoverMeta = "adatte al tuo personaggio"
L.homeDungeonItem = "1 oggetto adatto a te"
L.homeDungeonItems = "%d oggetti adatti a te"
L.homeDungeonQuest = "1 missione"
L.homeDungeonQuests = "%d missioni"
L.homeHolidayUntil = "Fino a %s %d %s"
L.homeInGuild = "In gilda"
L.homeAnnouncement = "annuncio"
L.homeLendHand = "Puoi dare una mano"
L.homeNoHelp = "Nessuna richiesta per te"
L.homeSeeHelp = "Chi puoi aiutare ›"
L.homeWorking = "%d ordini che hai accettato"
L.homeWorkingOne = "Un ordine che hai accettato"
L.homeCraftedMeta = "scegli a chi darlo"
L.homeSettingsDone = "Fatto"
L.homeUpcomingEvents = "Prossimi eventi"
L.homeOpenCalendar = "Calendario ›"
L.homeSeeGroups = "Vedi gruppi ›"
L.homeNoEvents = "Nessun evento in programma"
L.homeSeeCalendar = "Apri il calendario ›"
L.homeNoGroups = "Nessuno cerca compagni"
L.homeSearchMates = "Crea un gruppo ›"
L.homeToday = "oggi"
L.homeDayAt = "%s %s"
L.homeWeekdaysShort = { "lun", "mar", "mer", "gio", "ven", "sab", "dom" }
L.homeRoles = { T = "Tank", H = "Healer", D = "DPS" }
L.homeSeeks = "gioca come %s"
L.homeWorkingMeta = "Da consegnare"

-- Why a button is off, shown under the pointer: what is missing, in a sentence.
L.why = {
    level = "Livello richiesto: %s. Tu sei al %d.",
    levelUnknown = "Sto ancora leggendo il tuo livello.",
    combat = "Si può fare a combattimento finito.",
    offline = "Adesso non è in linea.",
    unchanged = "Non hai cambiato niente.",
    eventKind = "Scegli prima il tipo di evento.",
    noAnswer = "Prima deve rispondere che viene.",
    noSeat = "Si invita chi ha già un posto.",
    results = "Possono arrivare ancora risultati: aspetta 30 secondi.",
    dungeon = "Scegli prima il dungeon.",
    noCompare = "Questa ricetta non crea un oggetto da confrontare.",
    noArtisan = "Nessun altro in gilda la fa su ordine.",
    ownRecipe = "Questa ricetta è tua.",
    noOrders = "Non accetta ordini per questa professione.",
    guides = "Ne segui già %d: prima togline una.",
    allRead = "Le hai già lette tutte.",
    noneRead = "Non ci sono notifiche già lette.",
    noFilters = "Non c’è nessun filtro da togliere.",
    noReports = "Non c’è niente da copiare.",
    noLog = "Il registro è già vuoto.",
    updating = "Sto aggiornando questo pezzo.",
    wearing = "Lo stai indossando.",
    unknownWay = "Questa strada adesso non si può seguire.",
}

-- Search, and the choice of an item, a zone or a player.
L.pickerSearch = "Cerca"
L.pickerEmpty = "Nessuna corrispondenza. Prova con un altro nome."
L.pickerItemsEmpty =
    "Oggetto non trovato tra quelli noti al client. Prova con il nome esatto o apri il catalogo o la professione che lo mostra."
L.pickerItemsUnavailable = "Dati degli oggetti non ancora pronti. Riprova tra poco."
L.pickerZonesUnavailable = "Dati delle zone non ancora pronti. Riprova tra poco."
L.pickerItemLevel = "Livello oggetto %d"
L.pickerItem = "Scegli oggetto"
L.pickerZone = "Scegli zona"
L.pickerUnknownItem = "Caricamento oggetto…"
L.pickerUnknownZone = "Caricamento zona…"
L.searchTip = "Cerca in tutto l’addon"
L.searchHint = "Cerca oggetti, ricette, membri, dungeon e pagine"
L.searchWait = "Sto leggendo i nomi degli oggetti: i risultati arrivano tra poco."
L.searchNothing =
    "Nessun risultato. Le ricette che nessuno in gilda conosce sono in Professioni, scheda Ricette."
L.searchLoading = "ricerca in corso"
L.searchCount = { "%d risultato", "%d risultati" }
L.searchAll = "Tutti (%d)"
L.searchFirst = "I primi %d di %d"
L.searchKinds = {
    items = "Oggetti",
    recipes = "Ricette",
    members = "Membri",
    pages = "Pagine",
    shortcuts = "Scorciatoie",
}
L.searchKnownOwn = "la conosci"
L.searchKnownOwnMore = "la conosci, con altri %d"
L.searchKnownOwnMoreOne = "la conosci, con un altro"
L.searchKnownOne = "la conosce %s"
L.searchKnownMore = "la conoscono %s e altri %d"
L.searchKnownMoreOne = "la conoscono %s e un altro"
L.searchRecipe = "%s · %s"
L.searchMember = "Livello %d · %s"
L.searchWorld = "Fuori dai dungeon · come ottenerlo"
L.searchDungeon = "Dungeon · livelli %d–%d"
L.searchRaid = "Raid"
L.searchBoss = "Boss di %s"
L.searchPage = "Pagina"
L.searchFeast = "Festa in corso"
L.searchPath = "%s › %s"
L.searchAccess = "Accesso a %s"
L.searchQuests = "Missioni di %s"
L.searchSpecialization = "Specializzazione: %s"
L.searchGroup = "Cerca compagni per %s"
L.searchReserves = "Soft reserve"
L.searchNews = "Novità"
L.searchLootRecord = "Registro del bottino"
L.searchForLevel = "Per il tuo livello · %d–%d"
L.searchBis = "I pezzi migliori per te e dove prenderli"
L.searchOptions = "Finestra, minimappa e avvisi"

-- Opzioni and the button on the minimap.
L.optionsWindow = "Finestra"
L.optionsMenu = "Menu laterale largo"
L.optionsMenuHint = "Mostra i nomi accanto ai simboli"
L.optionsPlay = "Durante il gioco"
L.optionsWindowSize = "Dimensione"
L.optionsWindowHint = "Puoi anche trascinare l’angolo in basso a destra"
L.optionsWindowSizes = { compact = "Compatta", normal = "Normale", large = "Grande" }
L.optionsShortcut = "Apri con la combinazione"
L.optionsShortcutNone = "Non assegnata"
L.optionsShortcutSet = "Assegna"
L.optionsShortcutStop = "Annulla"
L.optionsShortcutPress = "Premi il tasto…"
L.optionsShortcutCombat = "Non in combattimento"
L.optionsShortcutRefused = "Il gioco non accetta questo tasto"
L.optionsShortcutTaken = "%s è già assegnato"
L.optionsShortcutAsk = "Oggi serve a: %s. Se lo usi per Viperium, quella funzione resta senza questo tasto."
L.optionsShortcutUse = "Usalo per Viperium"
L.gamepadWheel = {
    option = "Joystick",
    hint = "Apre e usa Viperium senza tastiera e mouse",
    ready = "%s apre la ruota di Viperium, %s riapre la finestra dov'era",
    sticks = "Tieni premute le due levette per un secondo: si apre la ruota di Viperium",
    faces = { "Il tuo personaggio", "La gilda" },
    help = "Punta con la levetta destra e lascia per aprire, clic per annullare\n%s %s    %s cerca gruppo    %s chiudi    %s ruota del gioco",
    later = "%s\ndal livello %d",
    combat = "Viperium si apre a fine combattimento.",
    bindingWheel = "Apri la ruota",
    bindingTake = "Usa il joystick nella finestra",
    lesson = "Tasti del joystick",
    keys = { wheel = "Tasto della ruota", take = "Tasto della finestra" },
    keysHint = {
        wheel = "Apre la ruota mentre giochi",
        take = "Riapre la finestra dov'era, o l'avviso che aspetta",
    },
    keysReserve = "Se un tasto non va, tieni premute le due levette per un secondo: la ruota si apre sempre.",
    lessonShow = "Vedi",
    -- Beside the wheel: what a page is and what waits there.
    pages = {
        options = "Finestra, tasti, riquadri mentre giochi.",
        notifications = "Ciò che è successo mentre non c'eri.",
        search = "Oggetti, missioni, dungeon, gildani.",
    },
    news = {
        unread = { "1 notifica da leggere", "%d notifiche da leggere" },
        groups = { "1 richiesta fa per te", "%d richieste fanno per te" },
        crafting = { "1 ordine che puoi fare", "%d ordini che puoi fare" },
        recruiting = { "1 persona aspetta una risposta", "%d persone aspettano una risposta" },
    },
}
-- What the buttons of the joystick do in a page.
-- Panoramica with the joystick (PadHome.lua).
L.padHome = {
    waits = "Ti aspetta una risposta",
    now = "Puoi farlo subito",
    event = "Evento",
    eventLine = "%s · iscritti %d su %d",
    underWay = "In corso",
    guild = "In gilda",
}
-- A list with its sheet (PadList.lua), and Membri (PadMembers.lua).
L.padList = { place = "%d di %d" }
L.padMembers = {
    lists = {
        all = "Tutti",
        online = "Online",
        tank = "Tank",
        healer = "Healer",
        damager = "DPS",
        artisan = "Artigiani",
        near = "Vicino a te",
        quests = "Missioni in comune",
    },
    level = "%s · livello %d",
    where = "Dove si trova",
    plays = "Può fare",
    crafts = "Professioni",
    voice = "Discord",
    profile = "Apri il profilo",
    invite = "Invita nel gruppo",
    together = "Potete farle insieme",
    both = "L'avete presa tutti e due",
}
L.padGroups = {
    all = "Tutte",
    questing = "In gruppo",
    help = "Aiuto",
    dungeon = "Dungeon",
    battleground = "PvP",
    why = "Perché no",
    state = "A che punto è",
    from = "Capogruppo",
    about = "Cerca",
    nobody = "Nessuno lo cerca ancora",
    searches = "Ricerche",
    join = "Vuoi unirti?",
    write = "Scrivi a %s",
    invite = "Invita %s",
    nobodyYet = "Chi risponde alla ricerca compare qui.",
    others = "Altri %d dopo questi.",
}
L.padCalendar = {
    all = "Tutti",
    changed = "Cambiati",
    new = "Invita la gilda a fare qualcosa insieme",
    seen = "Ho visto i cambiamenti",
    coming = "Chi viene",
    answer = "La tua risposta",
    missing = "Mancano",
    seats = "Posti",
}
L.padClass = { own = "La tua build", other = "Un'altra build" }
L.padForm = {
    empty = "Niente",
    choose = "Scegli",
    none = "Nessuna",
    nobody = "Nessuno",
    noLevel = "Nessun limite",
    eventNew = "Scegli dove e quando: il resto è già compilato",
    eventEdit = "Chi ha già risposto lo viene a sapere",
    dungeon = "Dungeon",
    raid = "Raid",
    dungeonAbout = "Titolo, ritrovo, livello e posti si compilano automaticamente.",
    raidAbout = "Titolo, ritrovo, livello, posti e riserve si compilano automaticamente.",
    dayAbout = "Un giorno alla volta, oppure dal calendario del mese.",
    hourAbout = "Un quarto d’ora alla volta, oppure dall’elenco delle ore.",
    note = "Nota",
    noteAbout = "Facoltativa: la legge chi apre l’evento.",
    seatsAbout = "I posti riservati a questo ruolo. Con 0 non se ne riservano.",
    everybody = "In tutto",
    capacityAbout = "Chi risponde dopo va in lista d’attesa.",
    closing = "Chiude",
    closingAbout = "Fino a quando si può rispondere «Ci sono».",
    closings = {
        "All’inizio",
        "1 ora prima",
        "2 ore prima",
        "6 ore prima",
        "12 ore prima",
        "1 giorno prima",
        "2 giorni prima",
    },
    closingOther = "Come adesso",
    assistantAbout = "Può modificare l’evento e invitare al posto tuo.",
}
L.padCompany = { invite = "Da invitare" }
L.padGroupForm = {
    new = "Di’ cosa cerchi: i gildani adatti vengono avvisati",
    kind = "Cosa fare",
    dungeon = "Dungeon",
    suited = "Del tuo livello",
    battleground = "Campo di battaglia",
    role = "Il tuo ruolo",
    roleAbout = "Con A puoi sceglierne più di uno.",
    quest = "Missione",
    quests = "Missioni",
    questsAbout = "Quelle del tuo diario che si fanno in questo dungeon.",
    leave = "Partenza",
    now = "Subito",
    later = "Più tardi",
    leaveAbout = "Al più tra 7 giorni.",
    interest = "Ti interessa: %s",
    zone = "La tua zona",
}
L.padOrderForm = {
    new = "Cosa vuoi, da chi, e chi porta i materiali",
    online = "online",
    share = "%d di %d",
    supply = "Chi li porta",
    recipeAbout = "Cambia ricetta: il resto dell’ordine resta com’è.",
    methodAbout = "Come preferisci riceverlo.",
    durationAbout = "Se nessuno lo prende entro allora, l’ordine si chiude automaticamente.",
    notesAbout = "Facoltativa: la legge chi prende l’ordine.",
    shareAbout = "Con sinistra e destra cambi quanti ne porti tu, con A quanti ne servono in tutto.",
    materialAbout = "Quanti ne servono. Per toglierlo dall’ordine c’è «Altro».",
}
L.padReserves = {
    own = "Le tue",
    mine = "Tua",
    free = "Posto libero",
    freeAbout = "Scegli un pezzo dal bottino",
    choose = "Scegli al suo posto",
    compare = "Confronta",
    slot = "Slot",
    from = "Da",
    worth = "Per te",
    line = "Scelte %d su %d",
    record = "Registro del bottino",
}
L.padMap = {
    world = "Apri la mappa del gioco",
    gold = "Mostra dove guadagnare",
    rank = "Mostra dove salire",
    lead = "Portami qui",
    zone = "Zona",
    levels = "Livelli",
    places = "Punti noti",
    many = "I punti sono dove si trovano.",
    one = "Il punto è dove si trova.",
    rare = "Può comparire in uno di questi punti.",
}
L.padRules = {
    about = "Chi si prende cosa: ogni scelta vale subito",
    shownAbout = "Quando ognuno vede le scelte degli altri.",
    close = "Le prenotazioni sono aperte",
    reopen = "Le prenotazioni sono chiuse",
    contested = "Contesi",
}
L.padGoals = {
    lists = { raids = "Raid", evenings = "Le sere" },
    leads = "Guida",
    seats = "Posti",
    gear = "Equipaggiamento",
    ready = "Pronti",
    there = "Ci sei",
    come = "Ci sono",
    notThere = "Questa sera non posso più",
    leave = "Esci dal roster",
    best = "È la sera migliore per adesso.",
    role = "Ruolo",
    noRole = "Non ancora noto",
    level = "Livello",
    ready60 = "60",
    nextRaid = "Prossimo raid",
    gaps = "%d pezzi da migliorare",
    improve = "Da migliorare",
    members = "Vedi i membri",
}
L.padLog = {
    movements = "Movimenti",
    all = "Tutto il dettaglio",
    gone = "Non è più in gilda",
    clear = "Togli la ricerca",
}
L.padRecipes = {
    lists = { bags = "Le tue", W = "Richieste", O = "Disponibili" },
    search = "Cerca una ricetta",
    clear = "Togli la ricerca",
    offers = "Ce l’ha",
    wants = "La cerca",
    lasts = "Durata",
    wishFor = "Cerca in gilda: %s",
    forever = "senza scadenza",
}
L.padAccess = {
    gate = "Come si entra",
    done = "Fatto",
}
L.padDiscord = {
    lists = { people = "Chi c’è", channels = "Canali" },
    channel = "Canale",
    member = "In gilda",
    unknown = "Non si sa con che nome gioca.",
    none = "Nessun link",
    own = "Il tuo nome su Discord",
}
L.padRecruit = {
    styles = {
        box = "Mostra il testo prima di inviarlo.",
        bar = "Una riga sola, senza il testo.",
        round = "Il più piccolo, senza il testo.",
    },
    lists = {
        campaign = "Campagna",
        zones = "Zone",
        contacts = "Contatti",
        numbers = "Statistiche",
        texts = "Testi",
        changes = "Modifiche",
        look = "Il tasto in gioco",
    },
    groups = {
        waiting = "Da contattare",
        running = "In corso",
        again = "Da risentire",
        closed = "Chiuso",
    },
    sent = "Messaggi",
    last = "Ultimo",
    place = "Dove",
    answers = "Risposte",
    state = "Stato",
    wait = "Attesa",
    people = "Ci sono",
    wrote = "Ha scritto",
    to = "a %s",
    brief = "In breve",
    edit = "Modifica",
    empty = "Vuoto",
    textsTitle = "Testi e attese",
    now = "Adesso",
    before = "Prima",
    free = "Si può scrivere adesso",
    past = { list = "Campagne", alone = "Senza campagna", zone = "Zone", band = "Ore", day = "Giorni" },
    chosen = "Scelta",
    only = "Solo questa",
    allOf = "Togli la scelta",
    onlyAbout = "Con A le altre due liste contano solo questa.",
    everything = "Togli tutte le scelte",
}
L.padCopies = {
    ask = "Cerca altre copie",
    asked = "Ricerca",
    about = "Ciò che ha scritto chi adesso è offline, chiesto ai gildani online con Viperium.",
}
L.padAdmin = {
    nobody = "Nessuno",
    from = "Da %s in su",
    guild = "Per tutta la gilda",
    rank = "Il grado della gilda che ha questo ruolo in Viperium. La scelta vale subito per tutti.",
    permission = "Il ruolo più basso che può farlo. La scelta vale subito per tutti.",
    least = "Minima",
    floor = "Chi ha una versione più vecchia deve aggiornare.",
    floorAsk = "Chi ha una versione più vecchia della %s deve aggiornare per usare Viperium.",
    defaultAsk = "I ruoli scelti qui lasciano il posto a quelli del roster, per tutta la gilda.",
    tests = "Versioni di prova",
}
L.padQuests = {
    lists = { all = "Tutte", turnIn = "Da consegnare", active = "Nel diario", offer = "Da prendere" },
    group = "Da fare in gruppo",
    stop = "Fermata %d",
    stops = "%d fermate",
    start = "Comincia il giro",
    goOn = "Continua il giro",
    skip = "Salta questa fermata",
    restore = "Rimetti nel giro: %s",
    notTake = "Non prendere",
    see = "Vedi il giro",
    state = "Stato",
    zone = "Zona",
    gives = "Vale",
    quests = "Missioni",
}
L.padRaces = {
    next = "In programma",
    past = "Concluse",
    new = "Scegli cosa vale punti e cosa si vince",
    race = "La gara",
    rules = "Cosa dà punti",
    joined = "Ci sei",
    change = "Cambia squadra",
    standings = "Guarda la classifica",
    register = "Registro",
    prize = "%s Scaglie",
    place = "Posto",
    played = "Campi",
    how = "Come",
    closed = "Chiusa",
    winner = "Vince",
    nobody = "Nessuno",
    won = "Vinta",
    took = "C’eri",
    screens = {
        score = "Registra risultato",
        unfinished = "Chiudi la gara",
        final = "Chiudi la gara",
        historyReprice = "Cambia i punti",
        adjustment = "Assegna o togli",
    },
    untitled = "Scrivi il titolo.",
    kindAbout = "Decide che cosa può dare punti.",
    zoneAbout = "Contano solo i risultati ottenuti in questa zona.",
    allMatches = "Tutti",
    publicAbout = "Tutti vedono la classifica mentre si gioca.",
    lootAbout = "Scegli che cosa vale punti.",
    ruleAbout = "Destra e sinistra cambiano i punti. Dall’elenco puoi anche toglierlo.",
    offAbout = "Non dà punti. Premi per farlo valere.",
    drops = "Anche dai nemici",
    dropsAbout = "Vale anche il bottino preso dai nemici uccisi.",
    prizeOf = "Scaglie al %d° posto",
    prizeAbout = "Arrivano quando la gara viene chiusa.",
    otherPrize = "Altro premio",
    oneRule = "1 regola",
    manyRules = "%d regole",
    locked = "Iniziata",
    lockedAbout = "zona, regole e squadre restano fisse",
    chosen = "In gara",
    suggested = "Suggerito",
    add = "Aggiungi",
    outOfRace = "Non dà punti",
    turnInForm = "I punti si cambiano nella pagina della gara.",
    who = "Chi",
    whoFirst = "Scegli chi ha fatto il risultato.",
    outside = "Il giorno e l’ora devono essere dentro la gara.",
    against = "Contro",
    nobodyIn = "Nessuno è iscritto.",
    match = "Campo",
    now = "Adesso",
    nowAbout = "Con No scegli il giorno e l’ora del risultato.",
    why = "Motivo",
    reason = "Motivo",
    reasonAbout = "Scrivi il motivo: lo legge la gilda.",
    reasonFree = "Facoltativo: serve solo per uno spareggio.",
    shared = "Vittoria condivisa",
    tieAbout = "Scegli chi vince, oppure lascia la vittoria a tutti i primi.",
    ahead = "I primi",
    sealHelp = "La classifica diventa definitiva.",
    samePoints = "Cambia prima i punti.",
}
L.padTournaments = {
    when = "Quando",
    state = "Stato",
    points = "Punti",
    about = "Più gare in una sola classifica",
    link = "Una gara già in programma diventa una tappa",
    manual = "I punti li scrivi tu",
    noStages = "Ancora nessuna tappa.",
    untitled = "Scrivi il nome.",
    backwards = "L’ultimo giorno viene prima del primo.",
    prizeAbout = "Arrivano quando il torneo viene concluso.",
    add = "Aggiungi un gildano",
    addAbout = "Scegli chi ha fatto punti in questa tappa.",
    pointsAbout = "Senza un numero i suoi punti vengono tolti.",
    none = "Nessun punto",
    stageSummary = "I punti valgono dopo che hai confermato la tappa.",
    screens = { sources = "Collega gara", adjustment = "Assegna o togli" },
}
L.padAnnouncements = {
    about = "Lo vede tutta la gilda, finché non scade",
    text = "Testo",
    textAbout = "Una o due frasi: cosa, quando e dove.",
    hoursAbout = "Dopo sparisce automaticamente.",
    hours = { "3 ore", "6 ore", "12 ore", "1 giorno", "2 giorni", "3 giorni", "7 giorni" },
    seen = "Come si legge",
    nothing = "Scrivi il testo.",
    publish = "Pubblica",
    new = "Un messaggio per tutta la gilda",
    written = "Scritto",
    ends = "Scade",
}
L.padEvent = {
    event = "L'evento",
    answers = "Risposte",
    ready = "%s: %s",
    role = "Ruolo",
    level = "Livello",
}
L.padBis = {
    lists = { todo = "Dove andare", meanwhile = "Intanto", gear = "Mancano" },
    goal = "%s %d/%d",
    take = "Cosa prendi",
    why = "Perché andarci",
}
L.padNotices = { lists = { all = "Tutte", unread = "Da leggere" }, when = "Quando" }
L.padSearch = { write = "Scrivi", words = "Hai scritto «%s»", again = "Scrivi cosa cerchi" }
L.padScales = {
    lists = { movements = "Movimenti", ways = "Come averle", shop = "Bottega" },
    balance = "Le tue Scaglie",
    week = "Ultimi 7 giorni",
    when = "Quando",
    amount = "Costo",
    prizes = "Premi",
}
L.padGallery = {
    reputations = { useful = "Utili a te", started = "In corso", all = "Tutte" },
    artisan = "Crea oggetti per la gilda",
    orders = "Quelli che puoi fare tu",
}
L.padCrafting = {
    arrived = "Arrivati %d su %d",
    promised = "Promessi %d su %d",
    profession = "Professione",
    ask = "Chiedi un oggetto agli artigiani",
    choose = "Scegli",
    clear = "Togli la ricerca",
    state = "A che punto è",
    amount = "Quanti: %d su %d",
    less = "Uno in meno",
    more = "Uno in più",
    another = "Un altro materiale",
    nothing = "Adesso non devi fare nulla.",
    extend = "Proroga di %s",
    method = "Consegna: %s",
    result = "Risultato",
    needs = "Serve",
    read = "Ultima lettura",
    recipes = "Le tue ricette",
}
L.padBoard = {
    lists = {
        brief = "In breve",
        watch = "Da seguire",
        gear = "Equipaggiamento",
        under = "In crescita",
        help = "Come aiutare",
        roles = "Ruoli",
        crafts = "Professioni",
        moves = "Entrate e uscite",
    },
    title = "Quadro",
    last = "Ultimi %d giorni",
    need = "Da migliorare molto",
    unknown = "Chi non è misurato",
    percent = "Bis pre-raid",
    seen = "Aggiornato",
    missing = "Pezzi che mancano",
    pieces = "Chi li aspetta",
    own = "ha %s",
    empty = "posto vuoto",
    holes = "Posti vuoti",
    old = "Pezzi vecchi",
    taken = "Pre-raid presi",
    people = "Livello %s",
    open = "Apri il profilo",
}
L.padEquipment = { place = "Scelta %d di %d", beside = "Da mettere in %s" }
L.padGuide = {
    marked = "È il punto in evidenza sulla mappa.",
    chapters = {
        ["do"] = "Cosa fare",
        phases = "Fasi",
        abilities = "Abilità",
        loot = "Bottino",
        way = "Percorso",
        maps = "Mappe",
    },
    stop = "Tappa %d",
    plain = "Boss %d",
    detour = "Deviazione",
    quests = "Missioni",
    here = "Missioni qui",
    of = "Mappa %d di %d",
    map = "Mappa %d",
    several = "Più boss",
    boss = "Cosa fare qui",
    better = "Ti migliora",
    see = "Vedi l'oggetto",
    level = "Livello %s",
    place = "boss %d di %d",
}
L.padDungeon = {
    second = "Seconda entrata",
    label = "Dungeon",
    none = "Qui non c’è niente di meglio di ciò che indossi.",
    full = "In Panoramica: già %d, togline una",
}
L.gamepadPage = {
    news = "%s (+%d)",
    open = "Apri",
    choose = "Scegli",
    change = "Cambia",
    write = "Scrivi",
    hold = "Tieni premuto: %s",
    more = "Altro",
    page = "Questa pagina",
    back = "Indietro",
    close = "Chiudi",
    wheel = "Ruota",
    game = "Gioco",
    on = "Sì",
    off = "No",
}
L.optionsMinimap = "Pulsante sulla minimappa"
L.optionsHome = "Panoramica"
L.optionsHomeCustomize = "Modifica"
L.optionsHomeCards = "Guide da seguire"
L.optionsHomeHint = "Scegli quali guide compaiono nella prima pagina"
L.optionsVersion = "Versione"
L.minimap = "Viperium"
L.minimapActions = {
    { "Clic", "apri o chiudi" },
    { "Clic destro", "notifiche" },
    { "Trascina", "sposta il pulsante" },
}

-- The arrow to a place and the steps of the guides.
-- The arrow to a place chosen on a map button.
L.pointerTitle = "Destinazione"
L.pointerActions = { { "Clic", "apri la mappa" }, { "Trascina", "sposta" } }
L.pointerClose = "Chiudi la freccia"
L.pointerDistance = "%d iarde"
L.pointerPreference = "Freccia di direzione"
L.pointerHint = "Indica il posto scelto sulla mappa e quanto è lontano"
L.stepDone = "Fatto"
L.stepNext = "Prossimo passo"

-- Words used by more than one page.
L.dateChooseDay = "Scegli giorno"
L.dateToday = "Oggi"
L.dateNow = "Adesso"
L.dateHour = "Ora"
L.dateMinute = "Minuti"
L.combatRoles = { TANK = "Tank", HEALER = "Healer", DAMAGER = "DPS" }
L.popup = "avviso e centro"
L.center = "solo centro"
L.clockUnavailable = "orologio del client non disponibile"
L.unavailable = "Operazione non disponibile."
L.none = "—"
L.yes = "sì"
L.no = "no"
L.syncQueueFull = "Coda di sincronizzazione piena. Riprova tra poco."

-- Chat commands and key binding.
L.bindingToggle = "Apri o chiudi Viperium"
L.discover = "Cerca altri client"
L.nextDiscovery = "Ricerca programmata."
L.hashMismatch = "gilda non autorizzata"
L.hashUnavailable = "calcolo dell’hash non disponibile"
L.hashHelp = "Il gioco in questo momento non permette di riconoscere la gilda."
L.hashOutput = "Hash della gilda corrente: %s"
L.commands = {
    diagnostics = "diagnosi",
    liveChecks = "collaudo",
    liveChecksRestart = "nuovo",
    liveChecksNetwork = "rete",
    liveChecksExtended = "tecnico",
    liveChecksObserve = "osserva",
    liveChecksRead = "leggi",
    hash = "hash",
    search = "cerca",
    discover = "sincronizza",
    help = "aiuto",
    loot = "bottino",
    mapRank = "rango",
    releaseFloor = "minimo",
    capability = "permesso",
}
L.help =
    "/vm apre la finestra, /vm seguito da una parola la cerca: /vm ubrs. Comandi: bottino, sincronizza, diagnosi, hash, aiuto."

-- Start: access to the guild and loading.
L.loadingGuild = "Lettura della gilda…"
L.loadingStepGuild = "Gilda"
L.loadingStepAccess = "Accesso"
L.loadingStepRoster = "Elenco della gilda"
L.loadingStepData = "Profili, ordini e calendario"
L.status = "Accesso: %s"
L.checking = "controllo della gilda in corso"
L.needsHash = "hash di autorizzazione da configurare"
L.authorized = "autorizzato"
L.noGuild = "personaggio senza gilda"
L.membershipUnavailable = "API di appartenenza non disponibili"
L.wrongClient = "client diverso da WoW Forever"
L.future = "dati di una versione più recente, accesso in sola lettura"
L.invalid = "struttura dei dati non riconosciuta, accesso in sola lettura"
L.configHelp =
    "Questa copia non è un pacchetto della gilda: installa Viperium con l’app o con il pacchetto ricevuto dalla gilda."
L.rosterRefreshing = "aggiornamento in corso"
L.suspendedTitle = "Viperium %s è sospeso"
L.suspendedText =
    "Questa versione non funziona correttamente. Attendi la prossima: i tuoi dati sono al sicuro."
L.suspendedReason = "Motivo: %s"
L.suspendedReload = "Quando l’app avrà installato la nuova versione, ricarica l’interfaccia."
L.databaseTitle = "Mancano i dati del gioco"
L.databaseLines = {
    "Viperium funziona solo insieme a ViperiumDB, alla stessa versione. I tuoi dati sono al sicuro.",
    "Chiudi il gioco e riaprilo: ricaricare l’interfaccia non basta.",
    "Se questo avviso torna, controlla che ViperiumDB sia attivo nell’elenco degli AddOn, oppure reinstalla Viperium dall’app per PC.",
}
L.suspendedClose = "Chiudi"
L.preloadStepOrders = "Ordini e calendario"
L.preloadStepProfile = "Profili e professioni"
L.preloadStepCatalogue = "Catalogo dei bottini"
L.preloadStepEquipment = "Equipaggiamento consigliato"
L.preloadStepActivities = "Attività consigliate"
L.preloadStepRecipes = "Ricette delle professioni"
L.preloadEnterNow = "Entra subito"
L.preloadProgress = "%d/%d · %s"
L.preloadProgressCount = "%d/%d"
L.preloadStepReputations = "Ricompense delle reputazioni"
