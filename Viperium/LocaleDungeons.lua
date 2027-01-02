local _, addon = ...
-- Dungeon & Raid: quests, loot, access, Seguimi.
local L = addon.L

-- The list and the page of a dungeon.
L.planBefore = "Prima di cercare gruppo"
L.planMissing = "Ti manca ancora: %s."
L.planAnd = " e "
L.planPrequestOne = "una prequest da fare"
L.planPrequestCount = "%d prequest da fare"
L.planPickupOne = "una missione da prendere"
L.planPickupCount = "%d missioni da prendere"
L.planReady = "Sei pronto per cercare gruppo"
L.planReadyHint = "Hai già nel diario tutto quello che si fa nel dungeon."
L.planReadyInside = "Le missioni di questo dungeon si prendono all’interno."
L.planProgress = "Missioni prese: %d su %d"
L.planPrequests = "Prequest da fare prima"
L.planPickup = "Missioni da prendere"
L.planInside = "Da fare nel dungeon"
L.planLater = "Più avanti"
L.planChainUnknown = "Catena che porta a questo dungeon"
L.planStepOne = "manca un passo"
L.planSteps = "mancano %d passi"
L.planDone = "Passi fatti: %d su %d"
L.planMore = "Mostra gli altri %d passi"
L.planLess = "Mostra meno passi"
L.planTake = "Da prendere: %s"
L.planTakeInside = "Si prende nel dungeon: %s"
L.planTakeUnknown = "Da prendere"
L.planDoing = "In corso: %s"
L.planHandIn = "Da consegnare: %s"
L.planElsewhere = "si fa in %s"
L.planThenInside = "poi si fa nel dungeon"
L.planOutside = "si completa fuori dal dungeon"
L.planAfter = "Si sblocca dopo «%s»"
L.planMap = "Mappa"
L.activityDetailNext = "Prossima tappa"
L.activityDetailRewards = "Ricompense"
L.activityDetailQuestReward = "Ricompensa di missione"
L.activityQuestsReady = "Da consegnare"
L.activityLootForYou = "Bottino per te"
L.activityLootFor = "Bottino per te · %s"
L.activityLootRole = "come %s"
L.activityLootBoth = "%s e %s"
L.activityLootMore = "Mostra gli altri %d"
L.activityLootLess = "Mostra meno"
L.activityDetailChoice = "Ricompensa a scelta"
L.activityDetailGuaranteed = "Ricompensa garantita"
L.activityDetailInJournal = "Nel diario"
L.activityDetailDungeonQuestEmpty = "Nessuna missione per te in questo dungeon"
L.activityDetailLootBrowse = "Bottino da esplorare per boss o fonte"
L.activityLootSources = { boss = "Boss", container = "Forziere", zone = "Bottino generico" }
L.activityLootSearchLoading = "Sto ancora caricando gli oggetti da cercare…"
L.activityReading = "Sto leggendo missioni, professioni e dungeon…"
L.activityGoalLevels = "ti mancano %d livelli"
L.activityGoalOneLevel = "ti manca un livello"
L.activityEmpty = "Nessun suggerimento al momento."
L.activityUnavailable = "Il gioco non ha ancora inviato questi dati: torna qui tra poco."
L.activityTurnIn = "Pronta da consegnare"
L.activityXP = "%s esperienza"
L.activityLootLoading = "Sto ancora caricando alcuni oggetti del bottino."
L.activityLootNoEquipment = "Sto leggendo il tuo equipaggiamento per confrontare il bottino."
L.activityLootEmpty = "Nel bottino noto non c’è niente che ti migliori."
L.activityOpenLoot = "Bottino"
L.activityLootItemLoading = "Caricamento oggetto…"
L.activityUnlock = "Sblocca %s"
L.activityChainUnlock = "Prosegui la catena per sbloccare %s"
L.activityQuestDungeon = "Missione per %s"
L.activityChainDungeon = "Prosegui la catena che porta a %s"
L.activityOpenQuest = "Apri nel diario"
L.activityOpenMap = "Apri la mappa"
L.activityMapOffer = "Segnata sulla mappa · parla con il PNG"
L.activityChainOffer = "È il seguito di una missione che hai fatto"
L.activityCatalogueOffer = "Si prende da %s"
L.activityNpcOfferUnknown = "Un PNG te l’ha offerta di recente"
L.activityOpenGroup = "Cerca compagni"

-- Missions, loot, guides and Seguimi.
-- Missioni: the list and the page of one quest.
L.dungeonQuestTitle = "Missioni"
L.dungeonQuestOf = "Missioni di %s"
L.dungeonQuestHint = "Apri la missione"
L.dungeonQuestEmpty = "Qui non ci sono missioni da fare per il tuo personaggio."
L.dungeonQuestLead = "Portami alla prossima"
L.dungeonQuestInside = "dentro il dungeon"
L.dungeonQuestInsideOf = "dentro %s"
L.dungeonQuestGate = "Portami all’ingresso"
L.dungeonQuestWhere = "Dove andare · %s"
L.dungeonQuestFirst = "Prima: %s"
L.dungeonQuestGain = "%s per te"
L.dungeonQuestCount = "%d di %d"
L.dungeonQuestPrequestOne = "1 prequest"
L.dungeonQuestPrequests = "%d prequest"
L.dungeonQuestNeeds = "Manca un requisito"
-- What a giver wants before offering a quest (QuestNeeds).
L.questNeedVisit = "Entra una volta in %s"
L.questNeedVisitHow = "Basta varcare l’ingresso, poi torna da chi dà la missione"
L.questNeedProfession = "Impara %s"
L.dungeonQuestSections = {
    deliver = "Da consegnare",
    take = "Da prendere prima di entrare",
    work = "Da fare nel dungeon",
    found = "Si prendono dentro",
    later = "Più avanti",
}
L.dungeonQuestStates = {
    offer = "Da prendere",
    active = "In corso",
    ready = "Da consegnare",
    done = "Fatta",
    later = "Più avanti",
}
L.dungeonQuestSteps = "Cosa fare"
L.dungeonQuestBefore = "Prima fai «%s»"
L.dungeonQuestBeforeReady = "Consegna «%s»"
L.dungeonQuestMore = "Poi altre %d prequest"
L.dungeonQuestTake = "Prendila da %s"
-- After the name of who gives it, when nothing shows over their head (QuestLead).
L.questTaken = {
    talk = "niente punto esclamativo, parlaci fino in fondo",
    dead = "si vede solo da morto",
    spectral = "si vede solo con Spectral Essence addosso",
}
L.dungeonQuestTakeAny = "Prendi la missione"
L.dungeonQuestReturn = "Torna da %s"
L.dungeonQuestHand = "Consegnala a %s"
L.dungeonQuestHandAny = "Consegna la missione"
L.dungeonQuestGo = "Portami lì"
L.dungeonQuestOpen = "Apri"
L.dungeonQuestLevel = "Livello %d"
L.dungeonQuestFrom = "si prende dal livello %d"
L.dungeonQuestScheme = "Dove si trovano"
L.dungeonQuestSchemeOf = "%s: %s"
L.dungeonQuestJournal = "Nel diario"
L.dungeonQuestRewards = "Ricompensa"
L.dungeonQuestChoice = "Uno a scelta:"
L.dungeonQuestExperience = "Esperienza"
L.dungeonQuestParty = "Nel tuo gruppo"
L.dungeonQuestWith = "Ce l’ha"
L.dungeonQuestWithout = "Non ce l’ha"
L.dungeonQuestShare = "Puoi condividerla dal diario."
L.dungeonQuestWarning = "Buono a sapersi"
L.dungeonLoot = "Bottini dei dungeon"
L.dungeonGuide = "Guida ai dungeon"
L.dungeonQuests = "Missioni dei dungeon"
L.dungeonGuideOpen = "Guida"
L.dungeonShare = {
    title = "Missioni da condividere",
    to = "Manca a: %s",
    share = "Condividi",
    sent = "Inviata",
    more = "e altre %d",
    moreOne = "e un’altra",
    close = "Chiudi. Torna solo se entra qualcun altro o prendi una missione nuova.",
    preference = "Missioni da condividere nei dungeon",
    preferenceHint = "Avvisa se un gildano del gruppo, con Viperium, può ricevere da te una missione di quel dungeon",
}
L.dungeonWalk = {
    open = "Apri Guidami",
    preference = "Guidami nei Dungeon",
    preferenceHint = "Si apre automaticamente entrando. Spento, resta il pulsante alla minimappa",
    minimap = "Guidami nel Dungeon",
    minimapShow = { { "Clic", "riapri la finestra" } },
    minimapHide = { { "Clic", "chiudi la finestra" } },
    openTip = "Apre la finestra che ti accompagna nel dungeon, un passo alla volta.",
    move = "Trascina per spostare",
    close = "Chiudi. Si riapre dal pulsante accanto alla minimappa.",
    collapse = "Riduci a una riga",
    expand = "Mostra tutto",
    tune = "Trasparenza",
    clear = "Trasparenza",
    resize = "Trascina per ridimensionare",
    resizeTip = {
        { "Più larga", "mappa e testo affiancati" },
        { "Più bassa", "solo ciò che conta" },
        { "Doppio clic", "misura di partenza" },
    },
    shape = "Forma",
    shapes = {
        { "tall", "Alta", "Mappa sopra, testo sotto. Misura di partenza." },
        { "wide", "Larga", "Mappa accanto al testo." },
        { "low", "Bassa", "Solo il testo. La mappa si apre dal suo tasto." },
    },
    positions = "Posizioni",
    figureTip = "Mostra o nasconde il disegno.",
    missing = "Consiglio",
    endingShort = "Quando è finita premi «Fatto».",
    endingLater = "Quando è finita premi «Fatto». Se andate avanti si chiude automaticamente, con uno dei prossimi boss.",
    shut = "Torna",
    go = "DOVE ANDARE",
    here = "SEI ARRIVATO",
    kill = "DA UCCIDERE",
    fight = "IN COMBATTIMENTO",
    over = "FINITO",
    overTitle = "Dungeon completato",
    raidOver = "Raid completato",
    routeOver = "Percorso completato",
    aside = "Facoltativo · %s",
    asideTip = "Ti porta lì. Poi riprendi da dove eri.",
    choose = "PRIMA DI PARTIRE",
    chooseTitle = "Cosa volete fare?",
    steps = "Tappe",
    stepsTitle = "Tutte le tappe",
    stepsTip = "Mostra tutte le tappe: clicca quella che volete fare.",
    now = "adesso",
    detour = "facoltativa",
    skipped = "saltata",
    quest = "missione",
    questLine = "Missione · %s",
    goThere = "Vai a questa tappa",
    reopen = "Riapri questa tappa",
    returning = "DALL'ENTRATA",
    onward = "Fino al passaggio per: %s",
    upTo = "Fino a: %s",
    afterwards = "Dopo: %s",
    stretch = "Tratto",
    pageTip = "Mostra questo tratto di strada.",
    forward = "Avanti",
    forwardTip = "Passa alla mappa del prossimo tratto.",
    there = "Arrivati",
    whole = "Dall'entrata",
    wholeTip = "Dopo un wipe: la strada dall'entrata fino a questa tappa.",
    change = "Percorso",
    changeTip = "Scegli un altro percorso. I boss già uccisi restano segnati.",
    optional = "FACOLTATIVO",
    skip = "Salta",
    skipTip = "Passa al prossimo passo senza fare questo.",
    done = "Fatto",
    endings = {
        hand = "Questa tappa non avanza automaticamente: quando è finita, premi «Fatto».",
        voice = "Di solito avanza automaticamente. Se resta qui, premi «Fatto».",
        loot = "Avanza automaticamente se apri il suo corpo. Altrimenti premi «Fatto».",
    },
    doneTip = "Segna questo passo come finito e passa al prossimo.",
    back = "Indietro",
    backTip = "Riapre l'ultimo passo finito.",
    ahead = "COME SI AFFRONTA",
    peek = "Strategia",
    peekTip = "Mostra dove stare e le abilità del prossimo boss, al posto della mappa.",
    map = "Mappa",
    mapTip = "Chiude l'elenco delle tappe.",
    toMap = "Strada",
    bossTip = "Clicca per vedere come si affronta",
    hall = "Ingresso",
    floorTip = "Mostra questo piano sulla mappa.",
    wholeView = "Tutta",
    nearView = "Vicino",
    viewTip = "Passa dalla mappa da vicino a quella intera, e viceversa.",
    phase = "Fase %d",
    phaseTip = "Mostra dove stare e le abilità di questa fase.",
    again = "Ricomincia",
    againTip = "Riparte dalla prima tappa.",
    guide = "Guida",
    guideTip = "Apre la guida completa di questo boss.",
}
L.dungeonGuideOverview = "Mappa e strada"
L.dungeonGuideOverviewInfo = "Strada e consigli"
L.dungeonGuideMobs = "Nemici"
L.dungeonGuideMobsInfo = "A cosa stare attenti"
L.dungeonGuideRoute = "Il percorso"
L.dungeonGuideTips = "Prima di partire"
L.dungeonGuidePositions = "Dove stare"
L.dungeonGuideSteps = "Come si affronta"
L.dungeonGuideAlways = "Per tutto lo scontro"
L.dungeonGuideMistakes = "Da evitare"
L.dungeonGuideAbilities = "Abilità da conoscere"
L.dungeonGuideRoleTitle = "Il tuo ruolo"
L.dungeonGuideOtherRoles = "Gli altri ruoli"
L.dungeonGuideRoles = "Cosa fa ogni ruolo"
L.dungeonGuideRoleNames = { tank = "Tank", healer = "Healer", damage = "DPS" }
L.dungeonGuideMissing = "Affrontalo con prudenza"
L.dungeonGuideMissingText = "Tiralo da solo, con la zona libera e il gruppo a vita piena."
L.dungeonGuideSource = "Da guide online per Forever, non ancora provata dalla gilda."
L.dungeonGuideTokens = {
    tank = "Tank",
    healer = "Healer",
    melee = "Mischia",
    ranged = "Distanza",
    add = "Aiutanti",
}
L.dungeonGuideActions = {
    interrupt = "Interrompi",
    kill = "Uccidi",
    move = "Spostati",
    tank = "Tank",
    face = "Gira il boss",
    kite = "Porta in giro",
    heal = "Cura",
    dispel = "Dissolvi",
    spread = "State larghi",
    stack = "State vicini",
    range = "State lontani",
    control = "Controlla",
    slow = "Rallenta",
    watch = "Attenzione",
}
-- Per plan: name, tank, healer, damage dealers.
L.dungeonGuidePlans = {
    simple = {
        "Scontro semplice",
        "Tienilo fermo, lontano dagli altri nemici.",
        "Pensa soprattutto al tank.",
        "Lascia al tank i primi secondi, poi colpisci.",
    },
    cleave = {
        "Boss girato",
        "Giralo di spalle al gruppo e non muoverlo.",
        "Resta di lato o dietro, mai davanti.",
        "Attacca sempre da dietro.",
    },
    sides = {
        "Restate ai lati",
        "Tieni la testa lontana dal gruppo.",
        "Stai di fianco: né davanti né dietro.",
        "Attacca dal fianco, lontano da testa e coda.",
    },
    wall = {
        "Spalle al muro",
        "Mettiti contro una parete: la spinta non ti sposta.",
        "Tieni il tank a vita alta dopo ogni spinta.",
        "Se la spinta azzera la minaccia, aspetta un attimo.",
    },
    range = {
        "Lontani dal boss",
        "Tienilo al centro, il gruppo sta fuori dall'area.",
        "Resta alla massima distanza.",
        "A distanza stai lontano. In mischia esci quando lancia.",
    },
    spread = {
        "State larghi",
        "Tienilo fermo al centro.",
        "Stai da solo, ma con tutti a portata.",
        "Lascia spazio fra te e i compagni.",
    },
    stack = {
        "State vicini",
        "Tienilo accanto al gruppo.",
        "Resta nel gruppo e usa le cure ad area.",
        "Non allontanarti: chi è lontano viene punito.",
    },
    adds = {
        "Prima gli aiutanti",
        "Raccogli gli aiutanti prima che vadano sull'healer.",
        "Attento ai nuovi arrivi: possono venire da te.",
        "Cambia bersaglio sugli aiutanti, poi torna sul boss.",
    },
    control = {
        "Controllo pronto",
        "Prendi solo i nemici liberi, non quelli bloccati.",
        "Prepara la dissoluzione.",
        "Tieni un nemico bloccato e non colpirlo.",
    },
    interrupt = {
        "Interrompi i lanci",
        "Tienilo fermo e interrompi quando puoi.",
        "Tieni da parte mana per i lanci che passano.",
        "Fate a turno con le interruzioni.",
    },
    move = {
        "Muovetevi spesso",
        "Sposta il boss fuori dalle zone pericolose.",
        "Usa cure rapide mentre ti muovi.",
        "Prima esci dal pericolo, poi attacca.",
    },
    kite = {
        "Portalo in giro",
        "Muoviti in cerchio e non farti raggiungere.",
        "Segui chi è inseguito e tienilo a portata.",
        "Rallenta l'inseguitore e colpisci da lontano.",
    },
    swap = {
        "Scambio dei tank",
        "Quando il malus si accumula, lascia il boss all'altro tank.",
        "Passa subito le cure sul nuovo tank.",
        "Rallenta i danni durante lo scambio.",
    },
}
L.dungeonFilters = { suited = "Al tuo livello", all = "Tutti", raid = "Raid" }
L.dungeonNoneSuited = "Nessun dungeon è adatto al tuo livello. Il primo da fare è %s, dal livello %d."
L.dungeonRouteForYou = "%d per te"
L.dungeonChapters = { bosses = "Boss", quests = "Missioni", loot = "Bottino" }
L.dungeonBossesTitle = "I boss, in ordine"
L.dungeonBossesLegend = "oggetti che ti migliorano"
L.dungeonLootSourceHint = "Clicca per il bottino del suo boss"
L.dungeonOneQuest = "1 missione"
L.dungeonQuestTotal = "%d missioni"
L.dungeonOneUpgrade = "1 oggetto per te"
L.dungeonUpgrades = "%d oggetti per te"
L.dungeonNext = "Successivo"
L.dungeonPrevious = "Precedente"
L.dungeonLootSearch = "Cerca un oggetto o un boss"
L.dungeonLootSearchShort = "Cerca"
L.dungeonLootResults = "%d risultati per «%s»"
L.dungeonLootOneResult = "1 risultato per «%s»"
L.dungeonLootSearching = "Cerco in tutti i dungeon… %d%%"
L.dungeonLootNoResults = "Nessun oggetto o boss con questo nome."
L.dungeonLootOpen = "Apri"
L.dungeonLootMine = "Per me"
L.dungeonLootEveryone = "Tutti"
L.dungeonLootMap = "Mappa"
L.dungeonLootSlots = {
    head = "{Testa|Head}",
    neck = "{Collo|Neck}",
    shoulder = "{Spalle|Shoulders}",
    back = "{Schiena|Back}",
    chest = "{Torso|Chest}",
    wrist = "{Polsi|Wrist}",
    hands = "{Mani|Hands}",
    waist = "{Fianchi|Waist}",
    legs = "{Gambe|Legs}",
    feet = "{Piedi|Feet}",
    finger = "{Anelli|Rings}",
    trinket = "{Monili|Trinkets}",
    weapon = "{Armi|Weapons}",
    offhand = "{Mano secondaria|Off Hand}",
    ranged = "{A distanza|Ranged}",
    recipes = "Ricette",
    other = "Altri oggetti",
}
L.dungeonLootRaid = "Raid"
L.dungeonLootLevels = "Livelli %s"
L.dungeonLootBosses = "%d boss"
L.dungeonLootRare = "Boss raro"
L.dungeonLootPosition = "Boss %d di %d"
L.dungeonLootItems = "%d oggetti"
L.dungeonLootOneItem = "1 oggetto"
L.dungeonLootBetter = "%d oggetti ti migliorano"
L.dungeonLootOneBetter = "1 oggetto ti migliora"
L.dungeonLootGroups = {
    mine = "Equipaggiamento per te",
    other = "Missioni e reagenti",
    classes = "Per altre classi",
    recipes = "Ricette",
}
L.dungeonLootFrom = "Da %s"
L.dungeonLootWorn = "Ora indossi"
L.dungeonLootForYou = "%s per te"
L.dungeonLootGains = "ti migliora"
L.dungeonLootNoGain = "Non ti migliora"
L.dungeonLootNotWorn = "Non è un pezzo di equipaggiamento."
L.dungeonLootCompare = "Confronto completo"
L.dungeonLootEmpty = "Qui non c’è niente per la tua classe. Scegli Tutti per vedere il resto."

-- "Portami qui" at the entrance.
L.entrance = {
    go = "Portami qui",
    main = "Entrata principale",
    doorNeeds = "%s · serve %s",
    goTip = "Apre la mappa e segue la strada fino all'entrata",
    flight = "Volo più vicino",
    needs = "Serve",
    title = "Per entrare: %s",
    carried = "Ce l'hai",
    missing = "Non ce l'hai",
    without = "In alternativa",
    get = "Si ottiene",
    how = "Come ottenerla",
    known = "Non mostrare più",
    knownTip = "Non appare più davanti a questo dungeon. Si riattiva da Opzioni.",
    close = "Chiudi per questa volta",
    option = "Riquadri nascosti davanti ai dungeon",
    optionHint = "Quelli su cui hai scelto Non mostrare più",
    optionReset = "Mostra di nuovo",
}

-- Sblocca accesso: keys and attunements.
L.rewardAccess = "Sblocca accesso"
L.accessOnyxia = "Onyxia’s Lair"
L.accessDalaran = "City of Dalaran"
L.accessBarrow = "Barrow Deeps"
L.accessBarrowEntrance = "I primi cinque boss non richiedono nessuna chiave."
L.accessBarrowFinalGate =
    "Per la porta della prigione interna basta un giocatore del raid con il Brooch of the Wardens."
L.accessUBRS = "UBRS"
L.accessScholomance = "Scholomance"
L.accessDungeonLevels = "Livello 55–60"
L.accessBarrowLevel = "Livello 60"
L.accessKeyChip = "In borsa"
L.accessCardMeta = {
    dalaran = "Dalaran Sewer Key · facoltativa",
    scholomance = "Skeleton Key · basta un membro",
    ubrs = "Seal of Ascension · basta un membro",
    onyxia = "Drakefire Amulet · serve a ognuno",
    barrow = "Brooch of the Wardens per i boss finali",
}
L.accessUBRSGate =
    "Basta un membro del gruppo con il Seal of Ascension: apre a tutti la porta interna di Blackrock Spire."
L.accessUBRSAlternative = "Dopo l’apertura può anche lasciare il gruppo."
L.accessScholomanceGate =
    "Basta un membro del gruppo con la Skeleton Key: apre a tutti il cancello di Caer’Darrow."
L.accessScholomanceAlternatives =
    "In alternativa: Powerful Seaforium Charge ({Ingegneria|Engineering} 275), un {ladro|Rogue} con {Scasso|Lockpicking} 280 o chi è già dentro, con la torcia."
L.accessDalaranKeyFound = "Chiave in borsa"
L.accessDalaranKeyMissing = "Chiave non in borsa"
L.accessDalaranKeyUnknown = "Apri le borse per controllare se hai la chiave"
L.accessDalaranLastQuest = "Ultima missione vista: %s"
L.accessDalaranGate =
    "Basta una Dalaran Sewer Key: apre a tutti il cancello esterno. Per entrare conta solo il livello."
L.accessDalaranGateAlternatives =
    "Può aprire anche chi ha la chiave fuori dal gruppo o chi è già dentro, con la leva."
L.accessDalaranAllianceStart = "Per iniziare: Emissary Jacques a Southshore, con An Alarming Request."
L.accessState = {
    ready = "Requisiti soddisfatti",
    locked = "Da sbloccare",
    active = "Missione in corso",
    verify = "Segui i passi",
}
L.accessFromLevel = "Dal livello %d"
L.accessLevel = "Livello %d · requisito %d"
L.accessLevelUnknown = "Livello in lettura"
L.accessAmuletFound = "Amuleto di Fuocodrago in borsa"
L.accessAmuletMissing = "Amuleto di Fuocodrago non in borsa"
L.accessAmuletUnknown = "Apri le borse per controllare se hai l’Amuleto di Fuocodrago"
L.accessActiveStep = "Prosegui: %s"
L.accessTurnInStep = "Consegna: %s"
L.accessOnyxiaFindAmulet =
    "Missione finale completata. Controlla se hai lasciato l’amuleto in banca: devi portarlo con te."
L.accessOnyxiaAllianceStart =
    "Se devi iniziare, cerca Helendis Riverhorn nelle Burning Steppes per Dragonkin Menace."
L.accessOnyxiaHordeStart = "Se devi iniziare, cerca Warlord Goretooth a Kargath per Blood and Thunder."
L.accessOnyxiaHordeNext =
    "Dopo Blood and Thunder, la guida indica Warlord’s Command a Lower Blackrock Spire."
L.accessShowMap = "Mostra sulla mappa"
L.accessMapOf = "Mappa: %s"
L.accessStateStart = "Da iniziare"
L.accessEntrance = "Ingresso: %s"
L.accessStepMeta = {
    active = "In corso",
    turnIn = "Da consegnare",
    last = "Ultima missione vista",
}
L.accessGuideSteps = {
    accessDalaranAllianceStart = { "Parla con Emissary Jacques", "Southshore · An Alarming Request" },
    accessOnyxiaHordeStart = { "Parla con Warlord Goretooth", "Kargath · Blood and Thunder" },
    accessOnyxiaAllianceStart = { "Parla con Helendis Riverhorn", "Burning Steppes · Dragonkin Menace" },
    accessOnyxiaHordeNext = { "Warlord’s Command", "Lower Blackrock Spire · dopo Blood and Thunder" },
    accessOnyxiaFindAmulet = {
        "Controlla la banca",
        "Missione finale completata · porta l’amuleto con te",
    },
}
-- By position, as addon.RewardAccessData.routes: where each quest is done.
L.accessOnyxiaSteps = {
    Horde = {
        "Da Warlord Goretooth a Kargath",
        "Lower Blackrock Spire · da Warlord Goretooth",
        "Upper Blackrock Spire · da Myranda the Hag",
        "Upper Blackrock Spire · da Rexxar, ricevi l’amuleto",
    },
    Alliance = { "Da Helendis Riverhorn nelle Burning Steppes" },
}
L.accessBefore = "Prima: %s, da %s"
L.accessInBank = "In banca: ricordati di portarlo con te."
-- Who else in the guild is on the way to a key, and who has it.
L.accessGuild = {
    title = "In gilda",
    same = "Al tuo stesso passo",
    others = "Agli altri passi",
    owners = { key = "Hanno la chiave", amulet = "Hanno l’amuleto" },
    count = { key = "%d con la chiave", amulet = "%d con l’amuleto" },
    nobody = { key = "nessuno con la chiave", amulet = "nessuno con l’amuleto" },
    here = { "%d gildano qui", "%d gildani qui" },
    more = { "e un altro", "e altri %d" },
    find = "Cerca insieme",
    note = "Si vede solo di chi usa Viperium.",
    online = "online",
    seen = {
        recent = "poco fa",
        hours = { "un’ora fa", "%d ore fa" },
        days = { "ieri", "%d giorni fa" },
        months = { "un mese fa", "%d mesi fa" },
        years = { "un anno fa", "%d anni fa" },
    },
}
-- One key for the whole group first, then how to get your own.
L.accessGroupTitle = "In gruppo"
L.accessHordeOnly = "I passi per ottenerla sono verificati solo per l’{Orda|Horde}."
-- By position, as addon.RewardKeys.routes: title, meta, place of the map.
L.accessKeyRoutes = {
    dalaran = {
        {
            "Prison Break In e Key to the City",
            "Da Magus Wordeen Voidglare a Tarren Mill, livello 30 · quattro Bloodstone e la Grimy Key al Lordamere Internment Camp",
            "Tarren Mill",
        },
        {
            "Dalaran Patrols",
            "Stesso PNG · Dalaran Summoner ed Elemental Slave alle rovine di Dalaran",
            "Tarren Mill",
        },
        {
            "Blood in the Streets",
            "Stesso PNG · raggiungi Image of Archmage Modera davanti alle fogne di Dalaran",
            "fogne di Dalaran",
        },
        {
            "Heart of Disruption",
            "Da Image of Archmage Modera · con questa missione ricevi la chiave",
            "fogne di Dalaran",
        },
    },
    scholomance = {
        {
            "Scarlet Diversions",
            "Da High Executor Derrington al Bulwark · brucia la tenda Scarlet a nord-est di Felstone Field",
            "il Bulwark",
        },
        { "All Along the Watchtowers", "Stesso PNG · segna le quattro torri di Andorhal", "Andorhal" },
        {
            "Scholomance e Skeletal Fragments",
            "Da Apothecary Dithers al Bulwark, livello 55 · 15 frammenti dagli scheletri di Andorhal",
            "Andorhal",
        },
        {
            "Mold Rhymes With...",
            "Krinkle Goodsteel a Gadgetzan, Tanaris · lo stampo costa 15 oro",
            "Gadgetzan",
        },
        {
            "Fire Plume Forged",
            "Lava in cima a Fire Plume Ridge, Un’Goro Crater · servono 2 Thorium Bar",
            "Un’Goro Crater",
        },
        {
            "Araj’s Scarab",
            "Centro di Andorhal · Araj the Summoner, élite 61: vai in gruppo",
            "Andorhal",
        },
        {
            "The Key to Scholomance",
            "Torna da Apothecary Dithers al Bulwark · ricevi la chiave",
            "il Bulwark",
        },
    },
    ubrs = {
        {
            "Unadorned Seal of Ascension",
            "Cade dai nemici di Lower Blackrock Spire",
            "Blackrock Mountain",
        },
        {
            "Tre gemme",
            "Da Highlord Omokk, War Master Voone e Overlord Wyrmthalak in Lower Blackrock Spire",
            "Blackrock Mountain",
        },
        {
            "Seal of Ascension",
            "Consegna sigillo e gemme a Scarshield Infiltrator (Vaelan) in Lower Blackrock Spire, livello 57",
            "Blackrock Mountain",
        },
        {
            "Forgia il sigillo da Emberstrife",
            "Wyrmbog, Dustwallow Marsh, in gruppo · posa il sigillo a terra, sotto il 10% di vita usa l’Orb of Draconic Energy e soffia sul sigillo",
            "Dustwallow Marsh",
        },
        {
            "Torna da Vaelan",
            "Lower Blackrock Spire · ricevi il Seal of Ascension",
            "Blackrock Mountain",
        },
    },
    barrow = {
        {
            "Cinque Corrupted Shard",
            "Uno da ciascuno dei primi cinque boss · tutti alla stessa persona",
        },
        {
            "Secret of the Barrow Deeps",
            "Unisci i frammenti e parla con Thera Duskwhisper a Lake Kel’Theril, Winterspring",
            "Winterspring",
        },
        {
            "Intricate Filigree",
            "Da Nelanna Keeneye, accanto a Thera · {Onorato|Honored} con The Watchers, circa 200 oro",
            "Winterspring",
        },
        {
            "Consegna a Thera Duskwhisper",
            "Filigree, 2 Arcanite Bar e 1 Greater Eternal Essence · ricevi il Brooch",
            "Winterspring",
        },
    },
}
L.accessPlaces = { blackrock = "Blackrock Mountain", caerDarrow = "Caer’Darrow" }

-- What a quest without a place on the map asks for.
L.questGuideOpen = "Apri la guida di Viperium"
-- What to do in a quest that has no place on the map: an item to get, then
-- anything else, then the quests that need their own words.
L.questHowItem =
    "%s: non si trova in un posto solo. Compralo all'asta, fattelo preparare da chi ha la professione o guadagnalo come dice il diario."
L.questHowJournal = "Nel diario delle missioni è scritto dove si fa questa missione."
L.questHow = {
    [713] = "Frost Oil: lo prepara chi conosce {Alchimia|Alchemy}, oppure cercalo all'asta.",
    [714] = "Gyrochronatom: lo prepara chi conosce {Ingegneria|Engineering}, oppure cercalo all'asta.",
    [716] = "Patterned Bronze Bracers: lo prepara chi conosce {Forgiatura|Blacksmithing}, oppure cercalo all'asta.",
    [1203] = "Moonsteel Broadsword: lo prepara chi conosce {Forgiatura|Blacksmithing}, oppure cercalo all'asta.",
    [1371] = "Advanced Target Dummy: lo prepara chi conosce {Ingegneria|Engineering}, oppure cercalo all'asta.",
    [1796] = "Robes of Arcana: lo prepara chi conosce {Sartoria|Tailoring}, oppure cercalo all'asta.",
    [3845] = "Apri lo zaino che hai trovato (Small Pack): dentro ci sono i tre oggetti da esaminare.",
    [5504] = "Gli Argent Dawn Valor Token si ricevono consegnando le Scourgestone agli ufficiali dell'Argent Dawn.",
    [5513] = "Gli Argent Dawn Valor Token si ricevono consegnando le Scourgestone agli ufficiali dell'Argent Dawn.",
    [5517] = "Gli Argent Dawn Valor Token si ricevono consegnando le Scourgestone agli ufficiali dell'Argent Dawn.",
    [5518] = "L'Ogre Tannin è in un cesto dentro Dire Maul North. Bolt of Runecloth, Rugged Leather e Rune Thread si comprano o si preparano prima.",
    [5524] = "Gli Argent Dawn Valor Token si ricevono consegnando le Scourgestone agli ufficiali dell'Argent Dawn.",
    [6026] = "Servono un fabbro (Thorium Bar e Golden Rod) e un ingegnere (Hi-Explosive Bomb e Unstable Trigger), oppure cercali all'asta.",
    [6031] = "La Runecloth cade dagli umanoidi e dai non morti dal livello 50 circa, oppure cercala all'asta.",
    [6032] = "Mooncloth: lo prepara chi conosce {Sartoria|Tailoring}, oppure cercalo all'asta.",
    [7626] = "Elixir of Shadow Power: lo prepara chi conosce {Alchimia|Alchemy}, oppure cercalo all'asta.",
    [7630] = "Arcanite Bar: lo prepara chi conosce {Alchimia|Alchemy}, oppure cercalo all'asta.",
    [8367] = "I Mark of Honor si guadagnano nei campi di battaglia: Warsong Gulch, Arathi Basin e Alterac Valley.",
    [92474] = "Sali in cima alla torre di guardia di Thendal Grove, salta e usa Walk on Air per rallentare la caduta.",
    [92754] = "Greater Shadow Protection Potion: lo prepara chi conosce {Alchimia|Alchemy}, oppure cercalo all'asta.",
    [92755] = "Greater Mystic Essence: si ottiene disincantando oggetti intorno al livello 35, oppure cercala all'asta.",
    [92814] = "White Bandit Mask: lo prepara chi conosce {Sartoria|Tailoring}, oppure cercalo all'asta.",
    [92817] = "Barbaric Harness: lo prepara chi conosce {Conciatura|Leatherworking}, oppure cercalo all'asta.",
    [92818] = "Massive Iron Axe: lo prepara chi conosce {Forgiatura|Blacksmithing}, oppure cercalo all'asta.",
    [93830] = "Riempi la borraccia allo stagno fuori dalla tana dei furbolg Deadwood, in Hyjal.",
    [95982] = "Briny Seafood Stew: lo prepara chi conosce {Cucina|Cooking}, oppure cercalo all'asta.",
    [96026] = "Heavy Weightstone: lo prepara chi conosce {Forgiatura|Blacksmithing}, oppure cercalo all'asta.",
    [96666] = "Porta la reputazione con Barkskin Burrow {ad Alleato|a Friendly}: le altre missioni della tana la fanno salire.",
    [97119] = "Savory Stag Sliders: lo prepara chi conosce {Cucina|Cooking}, oppure cercalo all'asta.",
    [97235] = "Enchanted Thorium Bar: lo prepara chi conosce {Incantamento|Enchanting}, oppure cercalo all'asta.",
    [98476] = "I Mote of Unstable Magic cadono dai nemici che usano la magia dal livello 55 circa: Lower Blackrock Spire, Scholomance, Stratholme e i Blackmaw.",
    [98477] = "I Mote of Unstable Magic cadono dai nemici che usano la magia dal livello 55 circa: Lower Blackrock Spire, Scholomance, Stratholme e i Blackmaw.",
    [99199] = "La Runecloth cade dagli umanoidi e dai non morti dal livello 50 circa, oppure cercala all'asta.",
}

-- The road and the quests on the maps of a guide.
L.dungeonMap = {
    route = "Percorso",
    north = "N",
    quests = "Le tue missioni qui",
    locked = "serve la chiave",
    ways = {
        gives = "Ottieni",
        skips = "Salti",
        suits = "Conviene",
        quests = "Le missioni",
        nothing = "Niente",
        all = "Le fai tutte",
        some = "Ne fai %d su %d. Resta fuori: %s",
        you = "Per te",
    },
    legend = {
        road = "Strada",
        detour = "Deviazione per una missione",
        take = "Si prende",
        hand = "Si consegna",
        work = "Da fare",
    },
}
