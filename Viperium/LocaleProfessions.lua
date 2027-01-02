local _, addon = ...
-- Professioni: the guide of each profession, Guidami, where to gather, prices of
-- the auction house.
local L = addon.L

-- The page of a profession.
-- Names of the rows about learning a recipe.
-- How a recipe is learned, in a sentence: "Istruttore: Nome · Zona. Costa 1a."
L.learningWords = {
    where = "%s: %s.",
    pattern = "Schema: %s.",
    cost = "Costa %s.",
    needs = "Serve %s.",
    -- The event and when it ends: "oggi 06:00", "11 gen 04:00".
    season = "Il venditore c’è solo durante l’evento %s, fino a %s.",
}
L.professionAdvised = "Consigliata"
L.professionTrainerMap = "Mappa"
L.professionLearn = {
    main = "Professioni principali: scegline due",
    second = "Seconda professione principale",
    secondary = "Professioni secondarie: puoi averle tutte",
}
L.professionNames = {
    [129] = "{Primo Soccorso|First Aid}",
    [164] = "{Forgiatura|Blacksmithing}",
    [165] = "{Conciatura|Leatherworking}",
    [171] = "{Alchimia|Alchemy}",
    [182] = "{Erbalismo|Herbalism}",
    [185] = "{Cucina|Cooking}",
    [186] = "{Estrazione|Mining}",
    [197] = "{Sartoria|Tailoring}",
    [202] = "{Ingegneria|Engineering}",
    [333] = "{Incantamento|Enchanting}",
    [356] = "{Pesca|Fishing}",
    [393] = "{Scuoiatura|Skinning}",
}
L.professionGives = {
    [129] = "Bende per curarti tra un combattimento e l’altro",
    [164] = "Armi, scudi e armature pesanti",
    [165] = "Armature di cuoio e maglia, toppe",
    [171] = "Pozioni ed elisir",
    [182] = "Erbe per l’{Alchimia|Alchemy} o da vendere",
    [185] = "Cibo che cura e dà bonus",
    [186] = "Minerali per {Forgiatura|Blacksmithing} e {Ingegneria|Engineering}",
    [197] = "Armature di stoffa e borse",
    [202] = "Bombe, congegni e mirini",
    [333] = "Potenzia gli oggetti già indossati",
    [356] = "Pesce per la {Cucina|Cooking} o da vendere",
    [393] = "Pelli per la {Conciatura|Leatherworking} o da vendere",
}
L.trainingBuy = "Da acquistare"
L.trainingKnown = "Conosciute"
L.trainingBalance = "Denaro personale · %s"
L.trainingBalanceUnknown = "Denaro in lettura"
L.trainingMoney = "%d oro, %d argento, %d rame"
L.trainingKnownCount = "Magie nel grimorio: %d"
L.trainingBookPending = "Grimorio in lettura."
L.trainingTrainerPending = "Apri un istruttore di classe in gioco per leggere le magie e i prezzi."
L.trainingTrainerSample = "Istruttore visitato l’ultima volta al livello %d."
L.trainingCatalogueSample = "L’istruttore può applicare sconti o chiedere requisiti."
L.trainingEstimatedTotal = "Puoi comprare magie per %s"
L.trainingEstimatedNone = "Non ti manca nessuna magia."
L.trainingBlocked = "Prerequisiti mancanti"
L.trainingTotal = "Acquistabili · %s"
L.trainingPartialTotal = "Acquistabili · almeno %s"
L.trainingNone = "All’ultima visita dall’istruttore non ti mancava nessuna magia."
L.professionGuildTitle = "Artigianato della gilda"
L.professionGuildNone = "Fai sapere alla gilda cosa sai creare: chi ne ha bisogno ti manda un ordine."
L.professionGuildArtisan = "Sei registrato come artigiano di %s: %s."
L.professionGuildNoOrders = "nessun ordine da fare ora"
L.professionGuildOneOrder = "c’è un ordine che puoi fare"
L.professionGuildOrders = "ci sono %d ordini che puoi fare"
L.professionGuildJoin = "Registrati come artigiano"
L.professionGuildOpen = "Apri gli ordini"
L.professionOpen = "Apri %s"
L.professionNext = {
    combined = "{Pesca|Fishing} e {cucina|Cooking} insieme",
    complete = "Professione al massimo",
    craft = "Crea %s",
    learn = "Impara %s",
    gather = "Scuoia %s · %s",
    level = "Livello %d per il grado successivo",
    skill = "Sali a %d per il grado successivo",
    rank = "Grado successivo: %s",
    fish = "{Pesca|Fishing} · %s",
    gatherZone = "Raccogli · %s",
    disenchant = "Disincanta oggetti verdi",
    raise = "Sali fino a %d",
    cap = "Al massimo del grado: serve il grado successivo",
}
L.professionChips = {
    route = "Percorso 1–300",
    shared = "Percorso condiviso",
    rank = "Grado pronto",
    complete = "Completa",
    specialization = "Specializzazione da scegliere",
}
L.professionPairs = {
    [164] = "{Forgiatura|Blacksmithing} {ed Estrazione|e Mining}",
    [171] = "{Alchimia|Alchemy} {ed Erbalismo|e Herbalism}",
    [202] = "{Ingegneria|Engineering} {ed Estrazione|e Mining}",
}
L.professionBannerRank = "%d » %d"
L.professionPathTitle = "Le tappe"
L.professionPathTarget = "Le tappe fino a %d"
L.professionStepMaterials = "%d materiali"
L.professionMaterialsFor = "per %d creazioni"
L.professionMaterialsForOne = "per una creazione"
L.professionMaterialsSaved = "letti l’ultima volta"
-- The facts of a guide: a short name and a value, never a paragraph.
L.professionGuide = {
    yield = "Ogni creazione",
    yieldItems = "%d oggetti",
    yieldRange = "%d–%d oggetti",
    before = "Prima",
    open = "apri %s: così leggo ricette e colori",
    missing = "Se ti manca",
    trainer = "istruttore di %s",
    perCraft = "Per crearne una",
    needs = "Serve",
    fire = "un fuoco da cucina",
    nextRank = "Prossimo grado",
    rankAt = "da %d di competenza",
    levelAt = "dal livello %d",
    creature = "Creatura",
    levels = "Livelli",
    check = "Controlla",
    checkSkin = "passa il cursore sul corpo: vedi se puoi scuoiarlo",
    checkBags = "in borsa i materiali per una creazione",
    alsoIn = "Anche in",
    waters = "Dove pescare",
    fishFrom = "da %d per pescare",
    fishSafe = "da %d i pesci non scappano",
    findSeller = "cerca chi la vende",
    instead = "In alternativa",
    meanwhile = "Intanto",
    make = "Crea",
    covered = "hai già i materiali",
    book = "Manuale",
    bookOwned = "è nelle tue borse: usalo",
    sells = "da %s",
    sellsFew = "da %s, scorte limitate",
    drops = "nel bottino di %s",
    brackenwall = "Brackenwall Village: vende il manuale",
    quest = "Missione",
    from = "Da",
    what = "Cosa",
    disenchant = "oggetti verdi o migliori",
    why = "Perché",
    disenchantWhy = "dà punti e ti lascia i materiali per le tappe dopo",
}
L.professionStepKinds = {
    withdraw = "BANCA",
    verify_reserve = "BANCA",
    convert = "LAVORAZIONE",
    gather = "RACCOLTA",
    purchase = "IN CITTÀ",
    craft = "PRODUZIONE",
    skinning_skillup = "{SCUOIATURA|SKINNING}",
    skinning_trainer = "ADDESTRATORE",
    trainer = "ADDESTRATORE",
    next = "PROSSIMO PASSO",
}
L.professionStepTitles = {
    gather = "Raccogli",
    convert = "Lavora i materiali",
    convertOne = "Crea %d × %s",
    purchase = "Compra il resto",
    purchaseOne = "Compra %d × %s",
    withdraw = "Ritira le scorte",
    mailbox = "Ritira dalla posta",
    withdrawOne = "Ritira %d × %s",
    verify_reserve = "Controlla le scorte",
    craft = "Crea %d × %s",
}
L.professionSourceAuction = "asta"
L.professionSourceVendor = "venditore"
L.learningListed = "%s"
-- The routes of the crafting professions.
L.professionRouteLearnType = {
    trainer = "Istruttore",
    vendor = "Da un mercante",
    drop = "Bottino raro",
    quest = "Missione breve, poi l’istruttore",
    auction = "Dalla casa d’aste",
    owned = "Hai già la ricetta nelle borse, in banca o nella posta: usala",
}
L.professionRoutePlaces = { hyjal = "{Monte Hyjal|Mount Hyjal} (è un raro e si sposta)" }
L.professionRouteNotes = {
    timbermaw = "Vende solo a chi è almeno {Alleato|Friendly} con Timbermaw Hold.",
    uldaman = "È dentro Uldaman: serve un gruppo.",
}
L.professionRouteDisenchantStep = "Disincanta oggetti"
L.professionRouteRank = "A %d impara il grado successivo per continuare la tappa."

-- The recipes to craft and where to learn them.
L.rewardOpenProfession = "Apri %s per aggiornare le ricette note."
L.rewardProfessionNotLearned = "Questo personaggio non ha appreso la professione."
L.rewardRecipeMaterials = "Professioni"
L.rewardLeatherRouteCap = "Impara il grado successivo per superare %d."
L.rewardLeatherRouteUnobserved = "Apri la professione: così vedo se conosci già questa ricetta."
L.rewardLeatherLearnType = {
    trainer = "Istruttore",
    vendor = "Schema da mercante",
    drop = "Schema da bottino",
    auction = "Schema dalla casa d’aste",
    owned = "Hai già lo schema: usalo",
    known = "Istruttore",
}
L.rewardLeatherLearnSkill = "{Conciatura|Leatherworking} %d"
L.rewardCraftBatchCount = "Fino a %d · %d da creare"
L.rewardProfessionSkillUnknown = "Apri la professione"
L.rewardProfessionRecipe = "Ricetta · %s"
L.rewardProfessionPattern = "Schema · %s"
L.rewardProfessionHistorical = "Ricetta letta l’ultima volta · %s"
L.rewardProfessionCombinedChoice = "{Pesca|Fishing} e {Cucina|Cooking}"
L.rewardProfessionCombinedUnavailable =
    "Servono {Pesca|Fishing} e {Cucina|Cooking} su un personaggio dell’{Orda|Horde}: apri le due professioni almeno una volta."
L.rewardProfessionCombinedUnknown = "Apri {Cucina|Cooking} in gioco: così leggo grado e ricette."
L.rewardProfessionCombinedOutside = "Il grado attuale è fuori dalla fascia coperta da questa tappa."
L.rewardProfessionCombinedCap = "Al limite del grado, questa tappa non propone ricette."
L.rewardProfessionCombinedLearn = "Hai lo schema in borsa. Impara la ricetta se puoi."
L.rewardProfessionCombinedThunderBluff = "le acque aperte di Thunder Bluff"
L.rewardProfessionCombinedSunRock = "lo stagno di {Rifugio Roccia del Sole|Sun Rock Retreat}"
L.rewardProfessionCombinedDustwallow = "le acque di Dustwallow Marsh"
L.rewardProfessionCombinedTanaris = "la costa di Tanaris"
L.rewardProfessionCombinedStranglethorn = "la costa di Stranglethorn Vale"
L.rewardProfessionCombinedSteamwheedle = "Porto di Acqualunga"
L.rewardProfessionCombinedFishingSkill =
    "Per il pesce di questa tappa serve {Pesca|Fishing} %d: prima va alzata."
L.rewardProfessionCombinedFishingUnknown =
    "Apri {Pesca|Fishing} per leggere il grado prima di andare a Tanaris."
L.rewardProfessionCombinedArtisan = {
    [6610] = {
        "{Cucina|Cooking} oltre 225",
        "missione Clamlette Surprise",
        "Gadgetzan · dal livello 35",
    },
    [6607] = { "{Pesca|Fishing} oltre 225", "missione Nat Pagle", "Dustwallow Marsh · dal livello 35" },
}
L.rewardProfessionCombinedFishingRank = "{Pesca|Fishing}"
L.rewardProfessionCombinedArtisanLevelUnknown = "Per sbloccare il grado successivo serve il livello 35."
L.rewardProfessionCombinedBridge = "Intanto usa la ricetta precedente, finché dà punti."
L.rewardProfessionCombinedFishingCap =
    "{Pesca|Fishing} è al massimo del grado. Puoi fare comunque la tappa; per sbloccare guarda la scheda {Pesca|Fishing}."
L.rewardProfessionCombinedFishNames = {
    [6291] = "Raw Brilliant Smallfish",
    [6289] = "Raw Longjaw Mud Snapper",
    [6308] = "Raw Bristle Whisker Catfish",
    [8365] = "Raw Mithril Head Trout",
    [4603] = "Raw Spotted Yellowtail",
}
L.miningHints = {
    rewardMiningCopper = { { "Cerca", "Copper Vein" } },
    rewardMiningTin = { { "Cerca", "Tin Vein" } },
}
L.rewardMiningUnknown = "Apri Mining in gioco per leggere il grado attuale."
L.rewardSkinningStart = {
    { "Orco o troll", "Mottled Boar", detail = "Durotar" },
    { "Tauren", "Plainstrider", detail = "Mulgore" },
    { "Controlla", "passa il cursore sul corpo: vedi se puoi scuoiarlo" },
}
L.rewardProfessionZones = {
    [1411] = "Durotar",
    [1412] = "Mulgore",
    [1413] = "The Barrens",
    [1421] = "Silverpine Forest",
    [1417] = "Arathi Highlands",
    [1424] = "Hillsbrad Foothills",
    [1434] = "Stranglethorn Vale",
    [1441] = "Thousand Needles",
    [1442] = "Stonetalon Mountains",
    [1444] = "Feralas",
    [1445] = "Dustwallow Marsh",
    [1446] = "Tanaris",
    [1448] = "Felwood",
    [1449] = "Un'Goro Crater",
    [1420] = "Tirisfal Glades",
    [1423] = "Eastern Plaguelands",
    [1422] = "Western Plaguelands",
    [1450] = "Moonglade",
    [1451] = "Silithus",
    [1452] = "Winterspring",
    [1454] = "Orgrimmar",
    [1456] = "Thunder Bluff",
    [1458] = "Undercity",
}
L.rewardFirstAidMageweaveCloth = "Mageweave Cloth"
L.rewardFirstAidVerifyCloth = "Controlla quanto %s hai."
L.rewardCookingRoastRaptorVendor = { "Ogg’marr", "Brackenwall Village, Dustwallow Marsh" }
L.rewardCookingBearVendor = { "Andrew Hilbert", "Silverpine Forest" }
L.rewardCookingCrabTrainer = { "Aska Mistrunner", "Thunder Bluff" }
L.rewardCookingOmeletVendor = { "Keena", "Hammerfall" }
L.rewardCookingWolfVendor = { "Dirge Quikcleave", "Gadgetzan" }
L.rewardCookingPracticeMaterial = "1 × %s"
L.rewardCookingPracticeItems = {
    [6889] = "Small Egg",
    [2678] = "Mild Spices",
    [3173] = "Bear Meat",
    [2674] = "Crawler Meat",
    [3685] = "Raptor Egg",
    [2692] = "Hot Spices",
    [12184] = "Raptor Flesh",
    [12208] = "Tender Wolf Meat",
    [3713] = "Soothing Spices",
}
L.rewardFishingStarterPractice = {
    { "Dove", "Durotar o Mulgore" },
}
L.rewardFishingCityPractice = {
    { "Dove", "Orgrimmar, Thunder Bluff o Undercity" },
}
L.rewardFishingExpertPractice = {
    { "Dove", "Dustwallow Marsh o Stranglethorn Vale" },
    { "Oppure", "una capitale" },
}
L.rewardFishingArtisanPractice = {
    { "Dove", "Dustwallow Marsh" },
    { "Oppure", "Tanaris" },
}
L.rewardProfessionOpenMap = "Apri mappa"
L.rewardProfessionStretchGated =
    "Le ricette trovate hanno altri requisiti: controllali nella finestra della professione."
L.rewardProfessionStretchUnconfirmed = "Nessuna ricetta ti dà punti con quello che hai."
L.rewardProfessionNone =
    "Le professioni di questo personaggio non sono ancora state lette: apri il libro delle professioni (tasto K) e torna qui."
L.rewardProfessionProgressState = {
    observationUnknown = "Apri la finestra delle competenze per leggere grado e limite.",
    gatherLevel = "Per il prossimo bersaglio consigliato, raggiungi il livello %d del personaggio.",
    gatherLevelUnknown = "Riapri Viperium tra qualche secondo per leggere il tuo livello.",
    complete = "Hai raggiunto il grado 300.",
    unlearned = "Questo personaggio non conosce {Forgiatura|Blacksmithing}.",
    unobserved = "Apri {Forgiatura|Blacksmithing} in gioco per leggere il grado.",
    unsupported = "Chiedi a un istruttore della professione come continuare.",
    skill = "Porta la competenza base a %d prima di cercare il prossimo grado.",
    level = "Raggiungi il livello %d del personaggio per il prossimo grado.",
    levelUnknown = "Chiedi all’istruttore quale livello serve per il prossimo grado.",
}
L.pairRaise = "Porta a %d"
L.pairRaiseFor = "per raccogliere %s"
L.pairMeanwhile = "Intanto"
L.makeTitle = "Da creare tu"
L.makeYourself = "creane %d"
L.makeYourselfWhy = "ti costa meno che comprarli"
L.makeSmeltWhy = "li fondi dal minerale che estrai"
L.makeDugWhy = "li crei con ciò che estrai"
L.makeSwap = "ricavane %d"
L.makeSwapWhy = "dalle essenze che hai"

-- The plan of the materials.
L.farmLeatherworkingCombined = "{Conciatura|Leatherworking} e {Scuoiatura|Skinning}"
L.farmToggleOff = "Guidami"
L.farmToggleOn = "Smetti di guidarmi"
L.farmMaterials = "Materiali"
-- Where a material comes from, one word beside its name.
L.farmSources = { gather = "raccogli", auction = "dall’asta", vendor = "dal mercante" }
L.farmSourceHints = {
    gather = "Clic: lo compri all’asta",
    auction = "Clic: lo raccogli tu",
}
L.farmBuyAll = "Compra tutto ciò che manca"
L.farmBuyAllPrice = "Compra tutto ciò che manca · %s"
L.farmZoneMapOpen = "Apri mappa: %s"
L.farmZoneMapClose = "Chiudi mappa: %s"
L.farmZoneCount = "Area di raccolta: %s · %s ancora da raccogliere: %s"
L.farmZoneCountUnknown = "non so"
L.farmZoneMapArea = "%s."
L.farmZoneMapLoading = "Caricamento mappa · %s."
L.farmZoneMapUnavailable = "%s."
L.farmZoneAlternative = "Alternativa: %s."
L.farmValleyOfTrials = "{Valle delle Sfide|Valley of Trials}"
L.farmProjectionLocked = "Serve il grado successivo"
L.farmProjectionMaterial = "%s ×%d"
L.farmProjectionConversion = " · %d da conversione"
L.farmProjectionMissing = " · %d da procurare"
L.farmLastReading = "Ultima lettura"
L.farmRouteExpand = "Mostra tutte le tappe"
L.farmRouteCollapse = "Mostra meno tappe"
L.farmRouteComplete = "{Conciatura|Leatherworking} completata · 300/300"
L.farmUnknownRank = "Controlla dall’istruttore come sbloccare il grado."
L.farmCraftTarget = "Fino a %d"
L.farmCraftAction = "Crea %d × %s"
L.farmConvertAction = "Crea %d × %s con %s"
L.farmGatherAction = "Raccogli %d × %s · %s"
L.farmWithdrawAction = "Ritira %d × %s · %s"
L.farmWithdrawBankList = "Ritira dalla banca"
L.professionSpot = "%s %.1f, %.1f"
L.farmBuyStop = "Compra da %s · %s"
L.farmVendorAction = "Compra %d × %s dal mercante di materiali"
L.farmNamedVendorAction = "Compra %d × %s da %s · %s"
L.farmAuctionAction = "Cerca %d × %s all’asta"
L.farmVerifyReserveAction = "Controlla %s · %s"
L.farmStopLater = {
    both = "%d per questa tappa, %d per quelle dopo.",
    only = "Serve alle tappe dopo questa.",
    list = "C’è anche ciò che serve alle tappe dopo questa.",
}
L.farmUnreadReserves = "Apri banca e posta per contare anche quelle."
L.farmPrice = "Prezzo"
L.farmCopper = "%d rame"
L.farmLearnRecipe = "Impara %s"
L.farmAwaitStock = "Sto leggendo le scorte, un attimo."
L.farmSourceUnknown = "zona sulla mappa"
L.farmSkinningSkillup = "Alza Skinning fino a %d · %s · %s"
L.farmSkinningTrainer = "Sblocca Skinning fino a %d · %s · %s"
L.farmSkinningTrainerLevel = " · controlla il livello richiesto"
L.farmTrainer = "Sblocca il grado da %s · richiede livello %d"
L.farmBank = "Banca personale"
L.farmMailbox = "Posta"
L.farmReadProfession = "Apri %s per leggere ricette e colori"
L.farmRecipeGated = "%s: ti manca qualche requisito"
L.farmCheckRecipe = "Controlla %s in %s"
L.farmMaterialsPreview = "anteprima · creazioni: %d"
L.farmMaterialsPerCraft = "anteprima · per creazione"

-- Where to gather: material, how, zones, and "Dove farmare".
L.gatherWhere = "%s · %s · %s"
L.gatherOr = " o "
L.gatherHow = {
    kill = "uccidi %s (livelli %d–%d)",
    skin = "scuoia %s (livelli %d–%d)",
    ore = "estrai da %s",
    herb = "raccogli",
    fish = "pesca",
}
-- "Dove farmare", the window of the richest areas.
L.gatherMapOpen = "Dove farmare"
L.gatherMapTitle = "Dove farmare · %s"
L.gatherMapSkills = {
    [182] = "{Erbalismo|Herbalism}",
    [186] = "{Estrazione|Mining}",
    [393] = "{Scuoiatura|Skinning}",
    [356] = "{Pesca|Fishing}",
}
L.gatherMapRank = "Per salire"
L.gatherMapGold = "Per guadagnare"
L.gatherMapBest = "Migliore"
L.gatherMapHere = "Sei qui"
L.gatherMapAbove = "Oltre il tuo livello"
L.gatherMapLevels = "Livelli %d–%d"
L.gatherMapPlaces = "Punti conosciuti: %d"
L.gatherMapArea = "Area %d"
L.gatherMapAreaTip = "Fai clic per segnarla sulla mappa."
L.gatherMapGo = "Vai all’area %d"
L.gatherMapFound = "Punti trovati dalla gilda"
L.gatherMapKept = "Sulla mappa resta il segnalino che hai messo tu."
L.gatherMapLoop = "Giro di %d aree, %d minuti"
L.gatherMapHerds = "%d aree ricche di animali per il tuo livello"
L.gatherMapOneArea = "Una sola area ricca: resta qui"
L.gatherMapTarget = "Area %d di %d: %s"
L.gatherMapUnpriced = "Apri la casa d’aste per ordinare le zone in base al guadagno."
L.gatherMapPresumed = "Animali nuovi di Forever: passa il cursore sul corpo per vedere se puoi scuoiarli."
L.gatherMapEmpty = "Nessun punto conosciuto adatto al tuo grado e al tuo livello."
L.gatherMapShrink = "Mostra solo la mappa"
L.gatherMapGrow = "Mostra anche le zone"
L.gatherMapClose = "Chiudi"

-- Guidami, the follow-along window.
L.guidamiPreference = "Guidami nelle professioni"
L.guidamiHint = "Percorsi e passi per far salire le professioni"
L.guidamiMinimap = "Guidami nelle professioni"
L.guidamiMinimapActions = {
    pause = { { "Clic", "metti in pausa" }, { "Clic destro", "smetti di guidarmi" } },
    resume = { { "Clic", "riprendi" }, { "Clic destro", "smetti di guidarmi" } },
}
L.guidamiWorldMapZone = "Guidami · zona da visitare"
L.guidamiWorldMapVendor = "Guidami · %.1f, %.1f"
L.guidamiTitle = "Guidami"
L.guidamiNext = "Poi"
L.guidamiFacts = {
    -- Names of the rows of the window; the others are sentences.
    zone = "Zona",
    -- Who gives a quest and who it is handed in to.
    giver = "Da",
    taker = "A",
    trainer = "Istruttore",
    known = "Istruttore",
    vendor = "Venditore",
    drop = "Creatura",
    cost = "Costo",
    -- When the merchant of a feast leaves.
    leaves = "Resta fino a",
    gather = "Raccogli",
    alternative = "In alternativa",
    auction = "All’asta",
    orAuction = "Oppure all’asta",
    orGather = "Oppure raccogli",
    orAuctionLook = "guarda prima di partire",
    lookFor = "Cerca",
    level = "Livello",
    profession = "Professione",
    unmet = "Ti manca",
    inBank = "In banca",
    inMailbox = "Nella posta",
    offer = "Già che ci sei",
    rank = "sblocca il grado fino a %d",
    rankCost = "sblocca il grado fino a %d · %s",
    convertRefused = "Non convertire %d × %s in %d × %s: vendendoli e comprando spendi meno.",
    makes = "Per creare",
    lacking = "Con quello che hai puoi crearne uno: ti manca %s.",
    auctionUnread = "apri la casa d’aste per vedere il prezzo",
    cheaper = "Crearlo ti costa meno che comprarlo.",
}
-- What a recipe asks to stand near, by SpellFocusObject.
L.craftStations = {
    [1] = "{Incudine|Anvil}",
    [3] = "{Forgia|Forge}",
    [4] = "Fuoco da cucina",
}
L.craftStationNeeded = "Serve"
L.craftStationInside = { [543] = "Blackrock Depths", [623] = "Blackrock Depths" }
L.craftStationCamp = "Si monta accanto a un fuoco da campo."
L.craftFireKit = "Puoi accenderlo dove sei, all’aperto: usa %s."
L.craftFireWood = "Puoi accenderlo dove sei, all’aperto: crea %s con 1 × %s e %s."
L.guidamiKinds = {
    craft = "PRODUZIONE",
    convert = "PRODUZIONE",
    auction = "CASA D’ASTE",
    vendor = "VENDITORE",
    mailbox = "POSTA",
    learn = "RICETTA DA IMPARARE",
    rank = "NUOVO GRADO",
}
L.guidamiBags = "In borsa"
L.guidamiMaterials = "MATERIALI"
L.guidamiList = "DA PRENDERE"
L.guidamiInMail = "NELLA POSTA"
L.guidamiMore = "altri nella guida: %d"
L.guidamiGather = "Raccogli %d × %s"
L.guidamiSwap = "Ricava %d × %s"
L.guidamiBuyList = "Compra dal venditore"
L.guidamiRank = "Sblocca il grado fino a %d"
L.guidamiSkinning = "Alza Skinning fino a %d"
L.guidamiSkinningRank = "Sblocca Skinning fino a %d"
L.guidamiCheck = {
    bank = "Apri la banca e controlla %s",
    mailbox = "Apri la posta e controlla %s",
}
L.guidamiLookFor = "Cerca: %s"
L.guidamiProcure = "Procurati %d × %s"
L.guidamiMap = "Mappa"
L.guidamiProfession = "Professione"
L.guidamiGo = "Portami qui"
L.guidamiOpenPage = "Torna alla guida"
L.guidamiCollapse = "Comprimi"
L.guidamiExpand = "Espandi"
L.guidamiStop = "Smetti di guidarmi"
L.guidamiMove = "Trascina per spostare"
L.guidamiResize = "Trascina per ridimensionare"
L.guidamiMapTip = "Apri la mappa sulla destinazione"
L.guidamiGoTip = "Apri la mappa sul punto esatto e segui la freccia"
L.guidamiProfessionTip = "Apri la finestra della professione"
L.guidamiOpenPageTip = "Apri la guida completa in Viperium"

-- Auction prices of the materials.
L.priceGold = "%do"
L.priceSilver = "%da"
L.priceCopper = "%dr"
L.priceEach = "%s l’uno"
L.priceListed = "in vendita: %d"
-- Names of the rows; the others are sentences.
L.priceWhy = "Perché questa ricetta?"
L.priceFacts = {
    total = "Da spendere",
    read = "Prezzi d’asta",
    point = "A punto",
    resale = "Vendita",
    learn = "Impararla",
    second = "Subito dopo",
}
L.pricePartial = "Altri materiali di cui leggere il prezzo nella casa d’aste: %d."
L.priceNone = "Apri la casa d’aste e resta qualche secondo: così leggo i prezzi."
L.priceSources = { worldOfTools = "World of Tools", auctionator = "Auctionator", own = "letti da Viperium" }
L.priceToday = "nelle ultime 24 ore"
L.priceYesterday = "ieri"
L.priceDays = "%d giorni fa"
L.priceOld = "più di 21 giorni fa"
L.priceAbout = "costa %s"
L.priceGain = "guadagni %s"
L.pricePerPoint = "%s a punto"
L.priceCheapestTitle = "Conviene questa"
L.priceCheapestThis = "tra le ricette che conosci"
L.priceCheapestAll = "tra quelle che conosci o puoi imparare"
L.priceReadyTitle = "Prima questa"
L.priceReady = "Hai già il cibo: si cucina prima di andare a pescare."
L.priceHeldTitle = "Passo iniziato"
L.priceHeld = "Finiscilo, poi si sceglie di nuovo la ricetta."
L.priceCountedBoth = "vendita e ricetta già contate"
L.priceCountedResale = "vendita già contata"
L.priceCountedLearn = "ricetta già contata"
L.priceLearn = "divisi su %d punti"
L.priceLearnOne = "per un solo punto"
L.priceFished = "Il pesce che peschi tu non è contato nel costo."
L.priceSecond = "a punto %s"
L.priceSkipped = "Apri la casa d’aste per confrontare altre %d ricette."
L.priceSkippedOne = "Apri la casa d’aste per confrontare un’altra ricetta."
L.priceEstimated = "Apri la professione per aggiornare il calcolo."
L.priceFallbackTitle = "Passo di una guida online"
L.priceFallbackPrices = "Per calcolare il più conveniente apri la casa d’aste e resta qualche secondo."
L.priceFallbackRecipes = "Per calcolare il più conveniente apri la professione: così leggo le tue ricette."
L.priceResaleVendor = "vendendoli al mercante"
L.priceResaleAuction = "vendendone %d all’asta"
L.priceResaleBoth = "vendendone %d all’asta e gli altri al mercante"
