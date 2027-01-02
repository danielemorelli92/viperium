local _, addon = ...
-- Cerca compagni: searches, answers, players outside the guild, Chi puoi aiutare.
local L = addon.L

-- A search and who answers.
L.signalKinds = {
    questing = "Missioni in gruppo",
    help = "Aiuto per missioni",
    dungeon = "Dungeon",
    battleground = "Campi di battaglia",
}
L.signalKindInfo = {
    questing = "Trova chi sta facendo missioni nella tua zona",
    help = "Chiedi una mano per una missione difficile",
    dungeon = "Cerca compagni per un dungeon del tuo livello",
    battleground = "Entrate insieme in un campo di battaglia",
}
L.signalPublish = {
    questing = "Cerca compagni",
    help = "Chiedi aiuto",
    dungeon = "Cerca compagni",
    battleground = "Cerca compagni",
}
L.signalAll = "Tutte"
L.signalNew = "Crea un gruppo"
L.signalEmpty = "Nessuno sta cercando compagni in questo momento."
L.signalUnavailable = "Le ricerche non sono ancora pronte: sto verificando la gilda."
L.signalChooseBattleground = "Scegli un campo di battaglia disponibile."
L.signalChooseHelp = "Scegli una missione dal diario"
L.signalChooseQuest = "Scegli missioni"
L.signalQuestCount = "Missioni (%d)"
L.signalClearQuests = "Rimuovi tutte"
L.signalQuestingInfo = "La gilda vedrà per un’ora la tua zona e le missioni che hai nel diario."
L.signalGoals = "Cosa ti interessa"
L.signalPvpActivities = {
    "Qualsiasi campo di battaglia",
    "{Forra dei Cantaguerra|Warsong Gulch}",
    "{Bacino d’Arathi|Arathi Basin}",
    "Darkspear Islands",
    "{Valle d’Alterac|Alterac Valley}",
}
L.signalBattlegroundLocked = "Dal livello %d"
L.signalOfferedRoles = "Il tuo ruolo"
L.signalBracketDetail = "Solo livelli %d–%d"
L.signalDungeonRange = "Livelli consigliati %d–%d"
L.signalHelpLevel = "Missione dal livello %d"
L.signalLevelRange = "Livelli %d–%d"
L.signalLevelValue = "Livello %d"
L.signalXp = "Esperienza"
L.signalLoot = "Oggetti"
L.signalCopy = "l’autore è offline"
L.signalCopyDetail = "Chi ha pubblicato è offline: un altro gildano ti ha passato la ricerca."
L.signalOwn = "La tua ricerca"
L.signalNow = "Parte subito"
L.signalSchedule = "Partenza più tardi"
L.signalDungeonAllLevels = "Tutti i livelli"
L.signalDungeonNoMatch = "Nessun dungeon per il tuo livello."
L.signalDungeonNoRange = "Il gioco non indica un livello minimo o massimo."
L.signalDungeonNoRangeShort = "–"
L.signalDungeonLowRange = "Consigliato dal livello %d"
L.signalDungeonHighRange = "Consigliato fino al livello %d"
L.signalScheduleInvalid = "Indica un orario futuro entro 7 giorni."
L.signalScheduled = "Parte %s"
L.signalSince = "Da %s"
L.signalWithdraw = "Ferma la ricerca"
L.signalPublished = "Ricerca avviata: la gilda è stata avvisata."
L.signalInterested = "Mi interessa"
L.signalInterestCancel = "Rinuncia"
L.signalInterestAdded = "Fatto: chi cerca sa che vuoi unirti."
L.signalInterestRemoved = "Non risulti più tra gli interessati."
L.signalWithdrawn = "Ricerca fermata."
L.signalModerate = "Chiudi (moderazione)"
L.signalModerated = "Ricerca chiusa dalla moderazione."
L.signalRetry = "La coda è piena. Riprova tra poco."
L.signalLimit = "Hai troppe ricerche attive: ritirane una o aspetta che una scada."
L.signalInvalid = "Controlla i dati della ricerca."
L.signalUnknownLevel = "Il gioco sta caricando il tuo livello. Riprova tra poco."
L.signalContextUnavailable = "Zona o diario delle missioni non ancora pronti. Riprova tra poco."
L.signalQuestingExists = "Stai già cercando compagni per le missioni."
L.signalSelectHelpQuest = "Scegli una missione attiva dal tuo diario."
L.signalSelectActivity = "Scegli un’attività dall’elenco."
L.signalBracketInvalid = "Il tuo livello non rientra nelle fasce di questo campo di battaglia."
L.signalQuestUnavailable = "Alcune missioni scelte non sono più attive nel diario."
L.signalQuestLimit = "Puoi indicare fino a otto missioni."
L.signalChooseGoal = "Scegli almeno un obiettivo: esperienza, bottino o una missione."
L.signalShortWarning = {
    signalXpMismatch = "Sei di livello troppo alto per l’esperienza",
    signalPvpMismatch = "Gruppo per altri livelli",
    signalLevelLow = "Il tuo livello è troppo basso",
    signalUnknownLevel = "Livello in caricamento",
}
L.signalSharedQuest = "Avete almeno una missione in comune."
L.signalSharedZone = "State facendo missioni nella stessa zona."
L.signalSimilarLevel = "Avete livelli simili."
L.signalLevelDifferent = "Siete di livelli molto diversi."
L.signalLevelLow = "Il tuo livello è troppo basso per entrare."
L.signalXpMismatch =
    "Sei sopra i livelli consigliati: chi cerca vuole fare anche esperienza e con te ne farebbe meno."
L.signalExtraAlterac = "{Valle d’Alterac|Alterac Valley}: 51–60"
L.signalPvpAlteracOnly = "Potete giocare insieme nella {Valle d’Alterac|Alterac Valley}."
L.signalPvpMismatch = "Non potete entrare insieme: i vostri livelli sono in due fasce diverse."
L.signalAltMatches = "Puoi entrare con: %s"
L.signalActiveQuests = "%d missioni nel diario"
L.signalActiveQuestOne = "1 missione nel diario"
L.signalListRow = "%s · %s"
L.groupsYou = "Tu"
L.groupsWhichDungeon = "Quale dungeon"
L.groupsNewSearch = "Nuova ricerca"
L.groupsPreview = "Come ti vede la gilda"
L.groupsKind = "Cosa vuoi fare"
L.groupsQuest = "Per quale missione"
L.groupsQuestCount = "%d missioni"
L.groupsQuestOne = "1 missione"
L.groupsFromLevel = "Dal livello %d"
L.groupsInterested = "%d vogliono unirsi"
L.groupsInterestedOne = "1 vuole unirsi"
L.groupsNobodyYet = "Ancora nessuno"
L.groupsSeeking = "Manca: %s"
L.groupsSeekingMany = "%d %s"
L.groupsComplete = "Gruppo al completo"
L.groupsLooking = "%s cerca %s"
L.groupsLackingAnd = "%s e %s"
L.groupsPlace = "Posto libero"
L.groupsComposition = "Il gruppo"
L.groupsWhoWants = "Vogliono unirsi"
L.groupsAuthorWants = "Cosa vuole fare"
L.groupsForYou = "Perché ti serve"
L.groupsForYouReading = "Sto guardando cosa ti serve qui…"
L.groupsForYouNothing = "Niente da fare qui per te, ma puoi dare una mano."
L.groupsForYouQuests = "Missioni da fare"
L.groupsForYouPickup = "Missioni da prendere"
L.groupsForYouItems = "Oggetti migliori per te"
L.groupsForYouRecipes = "Ricette che ti mancano"
L.groupsCommon = "in comune"
L.groupsMore = "e altri %d"
L.groupsSuggested = "Consigliati per te"
L.groupsNobodySuggested = "Nessuno cerca compagni: consigliati per te"
L.groupsColumns = {
    where = "Dove",
    leader = "Capogruppo",
    state = "Chi manca e cosa ci trovi",
}
L.groupsSuggestedFind = "Cerca compagni"
L.groupsAudience = "Avviserai %d gildani online del livello giusto"
L.groupsAudienceOne = "Avviserai 1 gildano online del livello giusto"
L.groupsAudienceNone = "Nessuno del livello giusto è online: la vedrà chi entra"
L.groupsInvite = "Invita"
L.groupsInvited = "Invito mandato."
L.groupsInGroup = "In gruppo"
L.groupsAlreadyInGroup = "È già nel tuo gruppo."
L.groupsInviteCombat = "Non puoi invitare durante un combattimento."
L.groupsInviteUnavailable = "Non puoi invitare adesso: serve essere capogruppo con un posto libero."
L.groupsXpGoal = "Fare esperienza"
L.groupsLootGoal = "Trovare oggetti"
L.groupsWaiting = "In attesa da %s"
L.groupsOthers = "Ruolo non indicato o già coperto"
L.groupsYouWant = "Cosa vuoi fare"
L.groupsNotChosen = "Ancora da scegliere"
L.groupsAudiencePick = "Scegli cosa fare: avviserò i gildani del livello giusto."
L.groupsQuestingInfo =
    "Non devi scegliere niente: chi è nella tua zona o ha le tue stesse missioni ti trova."
L.groupsEmptyHint = "Inizia tu: chi è del livello giusto riceve subito un avviso."
L.groupsWaitingNow = "Appena avviata"
L.groupsMinutes = "%d min"
L.groupsHours = "%d h %02d min"
L.groupsWhisper = "Scrivi"

-- What a group gives the player, its window and its proposal.
L.groupNeedsReason = "Ti serve: %s"
L.groupNeedsQuestOne = "1 missione da fare"
L.groupNeedsQuests = "%d missioni da fare"
L.groupNeedsPickupOne = "1 missione da prendere"
L.groupNeedsPickup = "%d missioni da prendere"
L.groupNeedsPickupToo = ", %d da prendere"
L.groupNeedsItemOne = "1 oggetto migliore per te"
L.groupNeedsItems = "%d oggetti migliori per te"
L.groupNeedsItemOneShort = "1 oggetto per te"
L.groupNeedsItemsShort = "%d oggetti per te"
L.groupNeedsRecipeOne = "1 ricetta che ti manca"
L.groupNeedsRecipes = "%d ricette che ti mancano"
L.groupNeedsNoteQuest = " · da fare"
L.groupNeedsNotePickup = " · da prendere"
L.groupNeedsNoteRecipe = " · ricetta che ti manca"
L.groupNeedsShared = "Hai anche tu questa missione"
L.groupActivitiesUnavailable = "Elenco dei dungeon non disponibile."
L.groupDungeonsEmpty = "Nessun dungeon disponibile."
L.groupQuestsFor = "Missioni per il dungeon"
L.groupQuestsHere = "Nel tuo diario, per questo dungeon"
L.groupQuestsPicked = "Aggiunte da te"
L.groupQuestsPickup = "Ancora da prendere"
L.groupQuestsOthers = "Altre missioni del diario"
L.groupQuestsGroup = "Da fare in gruppo"
L.groupQuestsNoZone = "Altre"
L.groupQuestsSearch = "Cerca un’altra missione del diario"
L.groupQuestsSearchHelp = "Cerca per nome o zona"
L.groupQuestsFrom = "Da %s · %s"
L.groupQuestsReady = "Già fatta: da consegnare"
L.groupQuestsCount = "%d di %d scelte"
L.groupQuestsPickOne = "Scegli la missione per cui ti serve aiuto."
L.groupQuestsNone = "Non hai missioni per questo dungeon."
L.groupQuestsNoneHint = "Puoi cercarne un’altra del diario qui sopra."
L.groupQuestsNotFound = "Nessuna missione del diario con questo nome."
L.groupQuestsDone = "Fatto"
L.groupNoActiveQuests = "Nessuna missione attiva nel diario."
L.groupQuestsUnavailable = "Diario delle missioni non disponibile."
-- The search window and its minimap button.
L.groupHudTitle = "Cerchi compagni"
L.groupHudMinimap = "Ricerca compagni attiva"
L.groupHudMinimapActions = {
    { "Clic", "mostra o nascondi il riquadro" },
    { "Clic destro", "apri la pagina Compagni" },
}
L.groupHudMove = "Trascina per spostare · clic per aprire la pagina"
L.groupHudHide = "Nascondi (la ricerca continua)"
L.groupHudOpen = "Dettagli"
L.groupHudNext = "Altra ricerca (%d di %d)"
L.groupHudEmpty = "La gilda è stata avvisata. Qui vedrai chi vuole unirsi."
-- The proposal shown when a search matters to the player.
L.groupAlertTitle = "Questo dungeon ti serve"
L.groupAlertHelp = "Puoi farla insieme"
L.groupAlertInterest = "Vuole unirsi al tuo gruppo"
L.groupAlertDungeon = "Cercano compagni"
L.groupAlertAsk = "Chiede aiuto per una missione"
L.groupAlertPvp = "Cercano compagni per il PvP"
L.groupAlertPlaces = "Posti nel gruppo"
L.groupAlertNoPlaces = "Gruppo aperto"
L.groupAlertPage = "Apri pagina"
L.groupAlertMore = "Clic per i dettagli"
L.groupAlertLess = "Clic per ridurre"
L.groupAlertBusy = "Mentre eri occupato"
L.groupAlertOf = "%d di %d"
L.groupAlertLater = "Non ora"
L.groupAlertMute = "Silenzia per oggi"
L.groupAlertMuteHint = "Fino alle 6:00 solo il numero accanto alla minimappa"
L.groupAlertMuted = "Cerca gruppo silenziato fino alle 6:00. Si riattiva dal pulsante accanto alla minimappa."
-- The quick panel, from the button beside the minimap.
L.groupQuick = {
    title = "Cerca gruppo",
    move = "Trascina per spostare",
    close = "Chiudi",
    levels = "%d–%d",
    kinds = { help = "Missione", questing = "Missioni", pvp = "Campo di battaglia" },
    helping = "%s chiede aiuto",
    company = "%s cerca compagni",
    answered = "Hai risposto a %s",
    own = "La tua ricerca è attiva",
    ownHint = "Nella pagina vedi chi vuole unirsi",
    open = "Apri la tua ricerca",
    search = "Cerca gruppo",
    role = "I tuoi ruoli, anche più di uno",
    now = "Cercano adesso",
    which = "Dungeon",
    near = "Del tuo livello",
    all = "Tutti",
    others = "Missioni, bg, altro",
    othersHint = "Apre Compagni: tutte le ricerche della gilda e quelle che non sono Dungeon",
    empty = "Nessun Dungeon del tuo livello per ora.",
    muted = "Avvisi silenziati fino alle 6:00",
    wake = "Riattiva",
    minimap = "Cerca gruppo",
    minimapActions = {
        { "Clic", "cerca o rispondi" },
        { "Clic destro", "apri la pagina Compagni" },
    },
    option = "Cerca gruppo accanto alla minimappa",
    optionHint = "Un pulsante sempre pronto, con il numero di chi cerca compagni",
}

-- The search outside the guild for the places still free.
L.outsideSearch = "Cerca fuori gilda"
L.outsideStop = "Ferma"
L.outsideGuide = "Guida"
L.outsideDungeonGuide = "Guida del dungeon"
L.outsideMember = "Esterno"
L.outsideWants = "Vuole unirsi"
L.outsideWanted = "Cercasi %s"
L.outsideAnywhere = "dalla gilda o da fuori"
L.outsideFromGuild = "Dalla gilda"
L.outsideTold = "Online e del livello giusto, già avvisati"
L.outsideGuildNobody = "Nessun gildano online del livello giusto"
L.outsideGuildNobodyHint = "Chi entra in gioco vede la tua ricerca."
L.outsideTitle = "Fuori gilda"
L.outsideTabGuild = "Gilda"
L.outsidePlayers = "Giocatori"
L.outsidePlayersCount = "Giocatori %d"
L.outsideGroups = "Gruppi"
L.outsideGroupsCount = "Gruppi %d"
L.outsideMissing = "Manca"
L.outsideTheySeek = "Cercano"
L.outsideRoleTip = "Clic per includerlo o escluderlo"
L.outsideClassTip = "Clic per vedere solo le classi scelte"
L.outsideLevel = "Livello"
L.outsideAllStyles = "Tutti gli stili"
L.outsideReload = "Aggiorna"
L.outsideWrite = "Scrivi"
L.outsideInvited = "Invitato"
L.outsideAsk = "Chiedi posto"
L.outsideAsked = "Richiesta mandata al capogruppo."
L.outsideAskedShort = "Chiesto"
L.outsideNote = "«%s»"
L.outsideNear = "%s, vicino al dungeon"
L.outsideSize = "%d su 5"
L.outsideStart = "Prima la gilda, poi gli altri"
L.outsideStartHint = "La gilda è stata avvisata. Se restano posti, cerca anche fuori."
L.outsideStartNow = "In gilda per ora non risponde nessun altro."
L.outsideFull = "Hai già tutti"
L.outsideFullHint = "Ogni posto è di chi ha risposto in gilda: invitalo."
L.outsideSearching = "Cerco chi vuole fare lo stesso dungeon…"
L.outsideFailedHint = "Aspetta qualche secondo e premi Aggiorna."
L.outsideNoPlayers = "Nessun giocatore per i posti liberi"
L.outsideNoGroups = "Nessun gruppo cerca il tuo ruolo"
L.outsideNobodyHint = "Cambia i filtri, oppure pubblica il gruppo: saranno gli altri a scriverti."
L.outsidePlayersFor = "%d giocatori adatti cercano %s"
L.outsidePlayersForOne = "%d giocatore adatto cerca %s"
L.outsideGroupsFor = "%d gruppi con posto per %s"
L.outsideGroupsForOne = "%d gruppo con posto per %s"
L.outsideMessages = "Messaggi"
L.outsideMessagesCount = "Messaggi (%d)"
L.outsideCloseMessages = "Chiudi"
L.outsideNoMessages = "Ancora nessun messaggio"
L.outsideNoMessagesHint = "Qui trovi chi hai contattato e chi ti scrive per il gruppo."
L.outsideSend = "Invia"
L.outsideLanguages = "Lingue"
L.outsideLanguagesCount = "Lingue: %d"
L.outsideLanguageNext = "Premi Aggiorna per cercare in queste lingue."
L.outsideLanguageNames = {
    itIT = "Italiano",
    enUS = "Inglese",
    deDE = "Tedesco",
    frFR = "Francese",
    esES = "Spagnolo",
    esMX = "Spagnolo (America)",
    ptBR = "Portoghese",
    ruRU = "Russo",
    koKR = "Coreano",
    zhCN = "Cinese semplificato",
    zhTW = "Cinese tradizionale",
}
L.outsidePublish = "Pubblica il gruppo"
L.outsidePublishNow = "Pubblica"
L.outsidePublishTitle = "Come volete giocare?"
L.outsidePublishFor = "Nell’annuncio: %s, %s"
L.outsideCancel = "Annulla"
L.outsideStyles = {
    { "Per imparare", "Prima volta o quasi. Si spiega ogni boss." },
    { "Tranquilla", "Senza fretta, missioni comprese." },
    { "Impegnata", "Gruppo preparato, si va spediti." },
}
L.outsidePublishing = "Pubblico l’annuncio…"
L.outsideListed = "Il gruppo è nel Cerca gruppo del gioco: chi è interessato ti scrive."
L.outsideListedAlready = "Hai già un annuncio nel Cerca gruppo del gioco."
L.outsidePublishFailed = "Il gioco non ha preso l’annuncio. Pubblicalo dalla sua finestra."
L.outsideOpenNative = "Apri Cerca gruppo"
L.outsideUnlist = "Togli l’annuncio"
L.outsideUnlisted = "Annuncio tolto."
L.outsideUnlistFailed = "Il gioco non ha tolto l’annuncio: toglilo dal suo Cerca gruppo."
L.outsideLeader = "Può farlo solo chi guida il gruppo."
L.outsideNoFinder = "Il Cerca gruppo del gioco non risponde."
L.outsideOpenFinder = "Apri tu il Cerca gruppo dal menu del gioco: con il joystick un addon non può farlo."
L.outsideLocked = "Adesso il gioco nasconde i messaggi: riprova a fine combattimento."
L.outsideCombat = "Non puoi farlo durante un combattimento."
L.outsideWait = "Aspetta un paio di secondi."
L.outsidePause = "Aspetta due secondi tra un contatto e l’altro."
L.outsideFailed = "Il gioco non ha risposto alla ricerca"
L.outsideNoPlace = "I posti sono tutti presi: chi ha risposto in gilda ha la precedenza."
L.outsideNoText = "Scrivi un messaggio."
L.outsideNotSent = "Il gioco non ha mandato il messaggio."
L.outsideHudDue = "In gilda per ora non risponde nessun altro."
L.outsideReady = "Pronti a partire"
L.outsideMix = "%d della gilda e %d da fuori"
L.outsideClosed = "La ricerca in gilda è chiusa."
L.outsideClosedListed = "La ricerca in gilda è chiusa. Togli anche l’annuncio dal gioco."
-- What people outside the guild read, in the language of the client.
L.outsideWhispers = {
    itIT = {
        hello = "Ciao, facciamo %s. Ti va di unirti?",
        ask = "Ciao, avete posto per un %s di livello %d per %s?",
        askAny = "Ciao, avete posto per un livello %d per %s?",
        askMany = "Ciao, siamo in %d: avete posto per %s?",
        roles = { T = "tank", H = "healer", D = "DPS" },
    },
    enUS = {
        hello = "Hi, we are running %s. Want to join?",
        ask = "Hi, any room for a %s, level %d, for %s?",
        askAny = "Hi, any room for a level %d for %s?",
        askMany = "Hi, we are %d: any room for %s?",
        roles = { T = "tank", H = "healer", D = "dps" },
    },
}

-- Chi puoi aiutare.
L.helpGive = "Puoi aiutare"
L.helpGiveHint =
    "Dalle tue ricette e da ciò che i compagni indossano. Niente oggetti costosi a chi è ai primi livelli."
L.helpWho = "Chi"
L.helpWhat = "Gli serve"
L.helpNeeds = "Ti manca"
L.helpEmpty = "%s · vuoto"
L.helpOld = "%s · migliorabile"
L.helpBagEmpty = "{Borsa|Bag} · posto vuoto"
L.helpBagSmall = "{Borsa|Bag} · ora da %d posti"
L.helpWants = "Ricetta cercata"
L.helpKit = "Rinforzo"
L.helpEnchant = "{Incantamento|Enchant}"
L.helpJoin = "Missione in gruppo"
L.helpTimes = "%s ×%d"
L.helpReady = "Pronto"
L.helpBank = "In banca"
L.helpAgree = "Da concordare"
L.helpMissing = { "ne manca 1", "ne mancano %d" }
L.helpOthers = { "più un altro materiale", "più altri %d materiali" }
L.helpPropose = "Proponi"
L.helpOffer = "Offri"
L.helpAnswer = "Rispondi"
L.helpWhisperItem = "Ciao! Posso farti %s, ti serve?"
L.helpWhisperPiece = "un pezzo di equipaggiamento"
L.helpWhisperEnchant = "Ciao! Posso incantarti %s, ti serve?"
L.helpReading = "Lettura in corso…"
L.helpNobody = "Nessuno per ora"
L.helpNoSkill = "Nessuna ricetta letta"
L.helpProfessions = "Professioni"
L.helpGet = "Può aiutare te"
L.helpGetHint = "Accanto a ciò che fa la gilda c'è sempre il meglio che puoi ottenere da solo."
L.helpSlot = "Pezzo"
L.helpAlone = "Da solo"
L.helpGuild = "In gilda"
L.helpSearch = "Cerca"
L.helpOpen = "Guida"
L.helpOrder = "Ordina"
L.helpNormal =
    "/vm apre la finestra, /vm seguito da una parola la cerca: /vm ubrs. Comandi: bottino, sincronizza, hash, aiuto."
