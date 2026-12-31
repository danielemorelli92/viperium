local _, addon = ...
-- Guides: class, special objects, experience, the guides being followed.
local L = addon.L

-- The guides being followed.
L.guideKinds = {
    raid = "Raid",
    item = "Equipaggiamento",
    reputation = "Reputazione",
    access = "Accesso",
    profession = "Professione",
    holiday = "Festa",
    dungeon = "Dungeon",
}
L.guideStep = "passo %d di %d"
L.guideRank = "%d su %d"
L.guideQuests = "missioni: %d su %d"
L.guideFinished = "completata"
L.guideCraft = "Crea %s"
L.guideTake = "Prendi la missione %s"
L.guideComplete = "Completa la missione %s"
L.guideDeliver = "Consegna la missione %s"
L.guideRun = "Trova un gruppo"
L.guideRunQuests = "Missioni prese: trova un gruppo"
L.guideFollow = "In Panoramica"
L.guideKeep = "Tieni qui"
L.guideAdd = "Aggiungi"
L.guideFollowHint = "Clicca per averla in Panoramica, con il suo prossimo passo."
L.guideFollowedHint = "È in Panoramica. Clicca per toglierla."
L.guideFullHint = "In Panoramica ci sono già %d guide: togline una per aggiungere questa."
L.guideOpenProfession = "Apri la professione"
L.guideRemove = "Togli"
L.guideReset = "Torna alla scelta iniziale"
L.guidePickerTitle = "Guide in Panoramica"
L.guidePickerNone = "Nessuna guida. Aggiungine una dall’elenco a destra."
L.guideOthers = "Puoi aggiungere"
L.guideOthersNone = "Hai già aggiunto tutto quello che è adatto a te ora."
L.guideCount = "%d su %d"

-- Guida di classe.
L.classGuide = "Gioca meglio la tua classe"
L.classGuideClassNames = {
    [1] = "{Guerriero|Warrior}",
    [2] = "{Paladino|Paladin}",
    [3] = "{Cacciatore|Hunter}",
    [4] = "{Ladro|Rogue}",
    [5] = "{Sacerdote|Priest}",
    [7] = "{Sciamano|Shaman}",
    [8] = "{Mago|Mage}",
    [9] = "{Stregone|Warlock}",
    [11] = "{Druido|Druid}",
}
L.classGuideSections = {
    overview = { "In breve", "Come si gioca e cosa evitare" },
    talents = { "Talenti", "Dove mettere i punti" },
    rotation = { "Rotazione", "Cosa usare e quando" },
    play = { "Situazioni", "Dove stare e cosa fare" },
    versus = { "Avversari", "Cosa temere da ogni classe e come rispondere" },
    gear = { "Preparazione", "Statistiche da cercare e consumabili" },
}
L.classGuideChange = "Cambia build"
L.classGuideChangeHint = "Ogni build ha la sua guida."
L.classGuideOwn = "%s · la tua build"
L.classGuideMistakes = "Gli errori da evitare"
L.classGuideKit = "Consumabili"
L.classGuideTree = "I punti da mettere"
L.classGuideFight = "Lo scontro, passo per passo"
L.classQuestSummary = "Missioni di classe fatte: %d su %d"
L.classQuestLevel = "Livello %d"
L.classQuestLengthOne = "un passo"
L.classQuestLength = "%d passi"
L.classQuestAt = "Passo %d di %d"
L.classQuestStates = {
    done = "Fatta",
    ready = "Da consegnare",
    active = "In corso",
    offer = "Da fare",
    waiting = "Più avanti",
}
L.classQuestGroups = {
    alone = "Si fa da soli",
    help = "Meglio con un aiuto",
    dungeon = "Serve un gruppo",
    solo = "Da soli, fuori dal gruppo",
}
L.classQuestNow = "Adesso · passo %d di %d"
L.classQuestNowText = {
    offer = { "Prendi la missione da %s", "Prendi la missione." },
    active = { "Vai qui: %s", "Segui il passo qui sotto." },
    ready = { "Consegna a %s", "Consegna la missione." },
}
L.classQuestLater = "Più avanti"
L.classQuestLaterText = "Comincia da %s"
L.classQuestFinished = "Hai già finito questa missione."
L.classQuestRewards = "Cosa ottieni"
L.classQuestOther = "Una strada nuova"
L.classQuestChoice = "Ne scegli uno solo"
L.classQuestBring = "Cosa portare"
L.classQuestMapLegend =
    "Clicca un nome o un numero per aprire la mappa. Rosso: dove si fa. Scuro: con chi parlare."
L.classQuestMapStep = "La mappa · passo %d di %d"
L.classQuestMap = "La mappa"
L.classQuestMapBefore = "Precedente"
L.classQuestMapAfter = "Successivo"
L.classQuestMapKinds = {
    start = "prendi la missione",
    finish = "consegna",
    both = "prendi e consegna",
    work = "",
}
L.classQuestEntrance = "Ingresso: %s"
L.classQuestMarkOpen = "Clicca per aprire la mappa."
L.classQuestTake = "Dove inizia"
L.classQuestWork = "Dove si fa"
L.classQuestGive = "Dove si consegna"
L.classQuestZone = "Zona %d"
L.classQuestSteps = "I passi"
L.classQuestFrom = "Prendi da"
L.classQuestTo = "Consegna a"
L.classQuestWho = "Come"
L.classQuestAnswers = { first = "Prima", where = "Dove", sign = "Riuscito se" }
L.classQuestInside = "Con un gruppo, dentro %s"
L.classQuestOr = " oppure "
L.classQuestCount = "%d × %s"
L.classQuestLost = "Se l’hai perso: %s"
L.classQuestWays = "Scegli una strada"
L.classQuestWay = "Strada %d"
L.classQuestTips = "Da sapere"
L.classQuestSource = "Da guide online e dai dati di Forever."
L.classGuideLevel = "Liv. %d\n%s"
L.classGuideLadder = "Cosa impari salendo"
L.classGuideVersusIntro = "L’icona è l’abilità da temere di più."
L.classGuideFear = "Attento a %s"
L.classGuideRules = "Le tre regole"
L.classGuideSpells = "Altre abilità utili"
L.classGuideFrom = "Dal livello %d"
L.classGuideTrees = {
    [1] = { "{Armi|Arms}", "{Furia|Fury}", "{Protezione|Protection}" },
    [2] = { "{Sacro|Holy}", "{Protezione|Protection}", "{Castigo|Retribution}" },
    [3] = { "{Bestie|Beast Mastery}", "{Precisione|Marksmanship}", "{Sopravvivenza|Survival}" },
    [4] = { "{Assassinio|Assassination}", "{Combattimento|Combat}", "{Scaltrezza|Subtlety}" },
    [5] = { "{Disciplina|Discipline}", "{Sacro|Holy}", "{Ombra|Shadow}" },
    [7] = { "{Elementale|Elemental}", "{Potenziamento|Enhancement}", "{Rigenerazione|Restoration}" },
    [8] = { "{Arcano|Arcane}", "{Fuoco|Fire}", "{Gelo|Frost}" },
    [9] = { "{Afflizione|Affliction}", "{Demonologia|Demonology}", "{Distruzione|Destruction}" },
    [11] = { "{Equilibrio|Balance}", "{Ferino|Feral Combat}", "{Rigenerazione|Restoration}" },
}
L.classGuideTalentAdvice = "Nella guida: %d su %d"
L.classGuideTalentOwn = "Tu: %d"
L.classGuidePointsAt = "Al livello %d hai %d punti: ecco dove metterli."
L.classGuidePointsAtOne = "Al livello %d hai 1 punto: ecco dove metterlo."
L.classGuideNoPoints = "Il primo punto arriva al livello 10."
L.classGuideNextTalent = "Il prossimo va in %s."
L.classGuideSame = "I tuoi talenti sono già questi."
L.classGuideCompare = "I tuoi punti: %d come nella guida, %d ancora da mettere, %d in altri talenti."
L.classGuideLegend = "Accesi i talenti da prendere, con i punti da mettere."
L.classGuideLegendOwn =
    "Il primo numero è tuo, il secondo della guida. Verde: a posto. Oro: mancano punti. Rosso: punti in più."
L.classGuideWhy = "Perché questi"
L.classGuideStatsOrder = "In ordine: la prima è quella da cercare di più."
L.classGuideStatsPvp = "Per vedere gli oggetti adatti, in Equipaggiamento scegli la build “%s”."
L.classGuideStatsTitle = "Quanto vale un punto, da 0 a 100"
L.classGuideWeapon = "1 danno al secondo in più sull’arma vale come %s punti di %s."
L.classGuideStatNames = {
    hit = "{Precisione|Hit}",
    mana = "{Mana ogni 5 secondi|Mana per 5 sec.}",
    blockRating = "{Blocco|Block}",
}
L.classGuideWeaponNote = "Guardalo per primo quando cambi arma."
L.classGuideCaps = "Fino a quanto servono"
L.classGuideHitCap = "Contro i boss dei raid basta %s%%. Oltre vale poco."
L.classGuideHitCapLevelling =
    "Mentre sali basta %s%% contro i nemici dei tuoi dungeon. Contro i boss dei raid servirà di più."
L.classGuideExpertiseCapLevelling = "Al %s%% i nemici dei tuoi dungeon non schivano più i tuoi colpi."
L.classGuideHitCapPlayers = "Contro i giocatori basta il %s%%."
L.classGuideExpertiseCap = "Al %s%% i boss non schivano più i tuoi colpi."
L.classGuideNow = "Tu: %s%%"
L.classGuideStatsSource = "Sono gli stessi valori usati in Equipaggiamento."
L.classGuidePriority = "Cosa usare per primo, dall’alto"
L.classGuideAboutHint = "Passa il mouse sulle abilità con un’etichetta per leggere cosa fanno."
L.classGuidePhasesHint = "Clicca una fase o un’icona per tornare a quel momento."
L.classGuidePrevious = "Indietro"
L.classGuideNext = "Avanti"
L.classGuidePlay = "Riproduci"
L.classGuidePause = "Pausa"
L.classGuideAgain = "Ripeti fase"
L.classGuideThen = "Poi"
L.classGuideFree = "%s · gratis"
L.classGuidePoints = { combo = "Punti combo", eclipse = "Cariche di Eclipse" }
L.classGuideResources = { energy = "{Energia|Energy}", rage = "{Rabbia|Rage}" }
L.classGuideSeconds = "%d s"
L.classGuideMinutes = "%d min"
L.classGuideStacks = "%s ×%d"
L.classGuideKitIntro = "Per raid e dungeon difficili."
L.classGuideKitLevelling = "Pochi oggetti che aiutano mentre sali."
L.classGuideKitPvp = "Pochi oggetti, da avere sempre in borsa."
L.classGuideItemLoading = "Oggetto in lettura…"
L.classGuideSource = "Da guide online e simulazioni per Forever."

-- Oggetti speciali.
L.specialEmpty = "Leggo le missioni del personaggio: tra poco compaiono qui le ricompense."
L.specialFilters = { todo = "Da ottenere", done = "Ottenuti", all = "Tutti" }
L.specialNone = "Nessun oggetto con questi filtri."
L.specialObtained = "Ottenuti: %d su %d"
L.specialFromLevel = "Dal livello %d"
L.specialDone = "Ottenuto"
L.specialPieces = "%d × %s"
L.specialPiecesHeld = "Ne hai %d su %d"
L.specialPiecesReady = "Le hai tutte: mettile nelle borse e usane una, fuori dal combattimento, per unirle."
L.specialFacts = { zone = "Zona", npc = "Da chi andare", turnIn = "Consegna a" }
L.specialHow = "Come ottenerlo"
L.specialBefore = "Prima di partire"
L.specialGroup = "Serve un gruppo"
L.specialLevel = "Consigliata dal livello %d"
L.specialBagGain = "%d spazi al posto di %d"
L.specialBagFree = "%d spazi: hai un posto libero per una borsa"
L.specialKinds = {
    bag = "Borsa",
    companion = "Compagno",
    tool = "Oggetto utile",
    toy = "Giocattolo",
    travel = "Spostamenti",
}
L.specialAllKinds = "Tutti i tipi"
L.specialKindNames = {
    bag = "Borse",
    companion = "Compagni",
    tool = "Oggetti utili",
    toy = "Giocattoli",
    travel = "Spostamenti",
}
-- Quests of SpecialQuestData: what the reward does, one hint per step.
L.specialQuests = {
    barov = {
        benefit = "Chiama tre servitori che combattono per te.",
        "Raccogli i quattro atti della famiglia Barov a Scholomance.",
        "Sconfiggi Weldon Barov a Chillwind Camp, zona dell’{Alleanza|Alliance}.",
    },
    baubleBag = {
        "È l’ultima di tre missioni del raid Hyjal Summit: sconfiggi The Wild King.",
    },
    chicken = {
        benefit = "Una gallina meccanica che ti segue.",
        "Il segnalatore di OOX-22/FE lo lasciano i nemici di Feralas: usalo per iniziare.",
        "Scorta OOX-22/FE fuori dalla grotta di Feralas.",
        "Il segnalatore di OOX-17/TN lo lasciano i nemici di Tanaris: usalo per iniziare.",
        "Scorta OOX-17/TN a Tanaris.",
        "Il segnalatore di OOX-09/HL lo lasciano i nemici di The Hinterlands: usalo per iniziare.",
        "Scorta OOX-09/HL a The Hinterlands.",
        "Parla con Oglethorpe Obnoticus, a Booty Bay.",
    },
    cocoon = {
        benefit = "Ti protegge per 5 secondi, poi ti fa correre il 60% più veloce per 8. Si riusa ogni 5 minuti.",
        "Muln Earthfury è a Camp Gev’rek, su Skywatcher Plateau. Sconfiggi i ragni di Gloomrise.",
        "Sconfiggi Broodmother Valraxx, élite di livello 30, a Gloomrise (33,6 · 6,8).",
    },
    compass = {
        benefit = "Indica il forziere più vicino, all’aperto.",
        "Smotts è a Booty Bay. Sconfiggi Gorlash, il gigante sulla costa di Stranglethorn Vale, e riporta il forziere.",
        "La Monogrammed Sash si trova su Gorlash: usala per iniziare la missione.",
        "Parla con Sprogger, accanto a Smotts.",
        "Porta 10 Barbecued Buzzard Wing e 5 Junglevine Wine alla scialuppa di Smotts, sulla costa a sud, e sconfiggi Negolash. Come ricompensa scegli Smotts’ Compass.",
    },
    cortelloBag = {
        "Clicca la pergamena sotto il ponte delle navi Bloodsail, a sud di Booty Bay.",
        "La Soggy Scroll è sotto il ponte a ovest di Swamp of Sorrows. Consegna a Dustwallow Marsh.",
        "La Musty Scroll è nella grotta dei raptor Bloodfen. Il tesoro è sotto la cascata sulla costa di The Hinterlands (80,8 · 46,8).",
    },
    demonBag = {
        continue = "Segui la catena. Alla fine si sconfigge Razelikh the Defiler, a Blasted Lands.",
    },
    deviateBag = {
        "Nalpak è sopra l’ingresso di Wailing Caverns: portagli 20 Deviate Hide, poi scegli la borsa.",
    },
    disguise = {
        benefit = "Ti traveste da agente Defias per 10 minuti. Si crea con sei Fractured Insignia, una data dalle missioni.",
        "Ad Alcaz Prison lascia The Questioner per ultimo: prima parla con Mason Connery, in fondo alla prigione.",
        "Le assi del pavimento da esaminare sono al primo piano della locanda di Moonbrook, a Westfall. Non vendere la Document Box.",
        "Consegna la Document Box a Nazgrel, a Orgrimmar, o a Rix Xizzix, a Booty Bay: lui dà anche 150 punti reputazione con ogni città goblin. In cambio ricevi una Fractured Insignia: non venderla.",
        pieces = "Ogni personaggio ne riceve una sola dalle missioni. Le altre cinque si comprano all’asta o te le passano altri personaggi: si possono scambiare. Con sei nelle borse, usane una fuori dal combattimento per unirle.",
    },
    durotarBag = {
        "Furl Scornbrow è a Razor Hill: portagli 8 Canvas Scraps, che lasciano gli umani di Tiragarde Keep.",
    },
    insignia = {
        benefit = "Ti riporta a Frostwolf Keep dentro Alterac Valley.",
        "Warmaster Laggrond è ad Alterac Mountains: prendi il Frostwolf Banner nella grotta di Wildpaw, in Alterac Valley.",
    },
    library = {
        benefit = "Premi per i libri che trovi in giro: collana, anello e infine una lampada, un arco o uno stemma.",
        "Porta 10 libri della biblioteca a Owen Thadd, nel quartiere della magia di Undercity.",
        "Porta 20 libri in tutto a Owen Thadd. Serve il livello 20.",
        "Porta 25 libri in tutto a Owen Thadd. Serve il livello 30.",
    },
    luffa = {
        benefit = "Toglie un sanguinamento. In acqua toglie anche malattie e veleni.",
        "Hansel Heavyhands è a Thorium Point: sconfiggi 20 Incendosaur in Searing Gorge.",
    },
    mulgoreBag = {
        "È tra le prime missioni di Red Cloud Mesa: segui quelle del campo.",
    },
    platinumBag = {
        "I dischi sono nella stanza segreta dietro Archaedas, alla fine di Uldaman: parla con il guardiano di pietra.",
        "Prendi i dischi in miniatura e portali ai saggi di Thunder Bluff.",
        "Prendi il buono da Sage Truthseeker e portalo a Bena Winterhoof, a Thunder Bluff.",
    },
    postalBag = {
        benefit = "Con lei arriva Hyjal Postal Clasp: +5% di velocità a piedi e a nuoto.",
        "Sebelia è la locandiera del campo in cima a Mount Hyjal. Porta la posta a Everlook.",
        "Raccogli 4 Missing Mail dagli Ice Thistle Yeti, a est di Everlook.",
        "Riporta la posta a Sebelia, a Mount Hyjal (70,8 · 51,4).",
    },
    ratchetBag = {
        "Wrenix the Wretched è a Ratchet: portagli 5 Handful of Complicated Parts.",
    },
    redBag = {
        benefit = "Abbassa un po’ la furtività {di ladri e druidi|di Rogue e Druid}.",
        "Clicca Half-Buried Mech, sulla costa a sud di Tanaris.",
        "Bevi il Guided Buoyancy Accelerant e nuota verso il faro fino all’isola di Sebastian Jurgens.",
        "Porta il pacco a Numi, a Everlook.",
        "Sali al campo dei bracconieri di Burning Steppes (53,0 · 24,8) e clicca la Red Bag sul tavolo.",
    },
    rifle = {
        benefit = "Un fucile giocattolo per duelli scherzosi con gli amici.",
        "Servono 15 Legacy Point. Innkeeper Wiley è a Ratchet.",
    },
    scepter = {
        benefit = "Apre il portale che porta subito alla parte finale di Maraudon.",
        "Raccogli Celebrian Rod e Celebrian Diamond a Maraudon, poi vai da Celebras.",
        "Aiuta Celebras, dentro Maraudon, a creare lo scettro.",
    },
    sleepingBag = {
        benefit = "Riposandoci 3 minuti hai +3% di esperienza per 2 ore. Si riusa sempre.",
        "Esamina Burned-Out Remains nella torre bruciata a sud di Camp Taurajo, poi consegna ad Alexston Farmstead, a Westfall. Da Grom’gol si arriva a nuoto lungo la costa.",
        "Consegna a Pocket Litter, nel campo abbandonato di Stonetalon Mountains (40,6 · 52,4).",
        "Dal campo sali sulla collina a nord e salta fino a Mound of Dirt (39,6 · 49,8).",
        "Consegna sulla diga di Loch Modan (49,4 · 12,9): scendi sulle teste scolpite. È zona dell’{Alleanza|Alliance}.",
        "A Thoradin’s Wall, tra Hillsbrad e Arathi, sali dal carro rotto (87,3 · 49,6) fino alla Messenger Bag.",
        "Clicca Hastily Rolled-Up Satchel, subito sotto la Messenger Bag.",
    },
    smolderweb = {
        benefit = "Un piccolo ragno che ti segue.",
        "Kibler è a Flame Crest. Raccogli 15 Spire Spider Egg a Lower Blackrock Spire.",
    },
    spidersilkBag = {
        benefit = "Come ricompensa scegli Spidersilk Pouch.",
        "Raccogli 3 Crystalline Silk dai Gloomrise Spinner vicino a Skywatcher Plateau.",
    },
    stopwatch = {
        benefit = "Corri il 40% più veloce per 10 secondi. Si riusa ogni 6 minuti.",
        "Porta 10 Small Stone Shard, dagli elementali di Badlands.",
        "Porta 3 Large Stone Slab, dagli elementali di Badlands.",
        "Porta 5 Bracers of Rock Binding, dagli elementali di Badlands.",
        "Porta un Frost Oil: lo crea un alchimista.",
        "Porta un Gyrochronatom: lo crea un ingegnere.",
        "Parla con Lucien Tosselwrench, lì accanto.",
        "Torna da Lotwil Veriatus.",
        "Sconfiggi Fam’retor Guardian e torna da Lotwil Veriatus.",
    },
    symbols = {
        benefit = "Lascia un cartello con un messaggio per gli altri giocatori.",
        "A Blackrock Depths, appena entrati, raggiungi il ponte a est del Ring of Law: Rugged Traveler è sulla sporgenza sotto il ponte e se ne va dopo circa 5 minuti.",
    },
    talisman = {
        benefit = "Per 15 secondi i nemici ti notano da più vicino: utile per passare senza combattere.",
        "Raccogli 10 Atal’ai Artifact nel lago intorno al Sunken Temple.",
        "Porta il pacco all’Atal’ai Exile, a The Hinterlands (33,8 · 75,2).",
        "Torna da Fel’zerul, a Stonard.",
        "Raccogli 20 Fetish of Hakkar nel Sunken Temple.",
    },
    tirisfalBag = {
        "È tra le prime missioni di Tirisfal Glades: cercala al villaggio di Brill.",
    },
    toolbox = {
        benefit = "È sulla strada per il sacco a pelo.",
        "Esamina Burned-Out Remains nella torre bruciata a sud di Camp Taurajo, poi consegna ad Alexston Farmstead, a Westfall. Da Grom’gol si arriva a nuoto lungo la costa.",
        "Consegna a Pocket Litter, nel campo abbandonato di Stonetalon Mountains (40,6 · 52,4).",
    },
    torch = {
        benefit = "Illumina intorno a te per 5 minuti e apre il segreto di Dawn Waker a Zephras Isle.",
        "Cerca il corpo di una Night Watch Guard: si accetta e si consegna lì. Compare in uno di questi punti di Duskwood:\n20,9 · 34,4        23,7 · 33,4        17,0 · 54,8\n21,8 · 72,6        30,0 · 67,4        47,8 · 59,4\n45,9 · 78,3        66,1 · 34,0        68,8 · 69,7",
    },
    weevil = {
        benefit = "Un piccolo insetto che ti segue.",
        "Compra Entomology Starter Kit da Amaryllis Webb e cattura tre insetti:\nStranglethorn Vale (44 · 20)\nArathi Highlands (31 · 28)\nDesolace (51 · 58)",
    },
    worg = {
        benefit = "Un cucciolo di worg che ti segue.",
        "Kibler è a Flame Crest. A Lower Blackrock Spire usa la gabbia su un Bloodaxe Worg Pup.",
    },
    zephrasBag = {
        "Porta a Indari Sunseam 10 pelli dei Prideclaw.",
    },
}

-- Esperienza: quests worth doing at this level.
L.rewardExperience = "Esperienza"
L.experienceLevel = "livello %d"
L.experiencePercent = "%d%% verso il livello %d"
L.experienceBar = "%s / %s esperienza"
L.experienceReady = "+%s esperienza da ritirare"
L.experienceZones = "Zone al tuo livello"
L.experienceSteps = "Prossime tappe"
L.experienceRange = "Liv. %d–%d"
L.experienceToTurnIn = "%d da consegnare"
-- On the card of a zone, for one quest and for more.
L.experienceZoneCount = {
    turnIn = { "1 finita", "%d finite" },
    active = { "1 in corso", "%d in corso" },
    offer = { "1 nuova", "%d nuove" },
}
L.experienceQuestOne = "1 missione"
L.experienceQuestCount = "%d missioni"
L.experienceModes = { zones = "Zone", quests = "Missioni", class = "Di classe" }
L.experienceOffer = "Da accettare"
L.experienceZoneMap = "Mostra sulla mappa"
L.experienceCompare = "Confronta"
L.rewardZoneNoMap = "Nel diario delle missioni"
L.rewardZoneChoose = "Scegli una zona per vedere le missioni suggerite."
L.rewardZoneNoQuests = "Nessuna missione nota per questa zona."
L.rewardZoneUnavailable = "Nessuna zona da consigliare per questo personaggio."
L.rewardQuestPickupZone = "Zona in cui cercare l’NPC: %s"
L.rewardQuestEliteOptional = "Opzionale, bersaglio élite"
L.rewardQuestEvidence = {
    turnIn = "Da consegnare",
    active = "Nel diario",
    suggested = "Consigliata",
    catalogued = "Da accettare",
}
L.experienceTrackNext = "Portami alla prossima missione"
L.experienceTrack = "Portami qui"
L.experienceTracked = "Già tracciata"
L.experienceTrackDone = "Ti porto a: %s"
L.experienceTrackFailed = "Non riesco a portarti a: %s"
L.experienceTrackCombat = "In combattimento non posso tracciare la missione."
L.experienceGuildHelp = "Cerca aiuto in gilda"
L.experienceClose = "Chiudi"
L.experienceFacts = { state = "Stato", zone = "Zona", place = "Da" }
-- Where the quest leads: who gives it, where it is done, who takes it back.
L.experiencePlace = { offer = "Da", active = "Dove", ready = "Consegna" }
L.experienceInsideAlready = "Sei già dentro %s."
L.experienceXP = "%s esp."
