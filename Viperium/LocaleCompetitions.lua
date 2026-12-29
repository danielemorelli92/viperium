local _, addon = ...
-- Competizioni, Tornei and Tesoro: races, their points, prizes, the register.
local L = addon.L

-- Races.
L.competitionKinds = { "Pesca", "Raccolta", "Caccia", "Duelli", "Personalizzata", "Campi di battaglia" }
L.competitionBattlegroundRules = { "Punto Onore", "Vittoria nel campo di battaglia", "Uccisione onorevole" }
L.competitionAnyBattleground = "Tutti i campi di battaglia"
L.competitionTitleScope = "%s · %s"
-- Battleground names by instance ID, for competitions limited to one.
L.competitionBattlegrounds = {
    [489] = "{Forra dei Cantaguerra|Warsong Gulch}",
    [529] = "{Bacino d’Arathi|Arathi Basin}",
    [2997] = "Darkspear Islands",
    [30] = "{Valle d’Alterac|Alterac Valley}",
}
L.competitionCustomRules = { "Vittoria", "Obiettivo", "Partecipazione", "Bonus", "Risultato" }
L.competitionDuelWin = "Vittoria nel duello"
L.competitionGenericRule = "Regola %d"
L.competitionCreatureUnknown = "Creatura in caricamento…"
L.competitionPickCreature = "Seleziona in gioco una creatura per aggiungerla alle regole."
L.competitionUseCreature = "Usa creatura selezionata"
L.competitionNew = "Nuova competizione"
L.competitionFormSections = {
    race = "La gara",
    time = "Quando",
    play = "Come si gioca",
    prizes = "Premi e note",
}
L.competitionNoRules = "Ancora nessun punteggio."
L.competitionNoRulesHint = "Premi «Bottino e punteggi» e scegli che cosa vale punti."
L.competitionChoosePlayer = "Scegli tra gli iscritti"
L.competitionRuleCaption = "Regola"
L.competitionTie = "In caso di parità"
L.competitionScoreSave = "Registra"
L.competitionClosedOn = "Chiusa il %s"
L.competitionParticipants = "Partecipanti"
L.competitionFinished = "Gare concluse"
L.competitionWonBy = "Vince %s"
L.competitionAttendedShort = "Ha partecipato"
L.competitionEnrolledShort = "Iscritto, presenza non verificata"
L.competitionRules = "Note"
L.competitionPrize = "Altro premio (facoltativo)"
L.competitionDuration = "Durata (min)"
L.competitionMatches = "Campi da giocare"
L.competitionMatchesHint =
    "La gara aspetta chi non ha finito. Un campo non giocato vale 0. Lascia vuoto il numero per contare tutto nel tempo."
L.competitionScoring = "Punteggio finale"
L.competitionScoringModes = { "Il migliore", "Media", "Somma" }
L.competitionScoringFacts = { "Il migliore di %d campi", "Media di %d campi", "Somma di %d campi" }
L.competitionScoringOne = "Un solo campo"
L.competitionMatchesInvalid = "Campi da giocare: da 1 a 10, oppure vuoto."
L.competitionMatch = "Campo %d di %d"
L.competitionMatchesPlayed = "%d di %d giocati"
L.competitionStateWaiting = "Tempo scaduto"
L.competitionWaitingFor = "Devono finire"
L.competitionWaitingCount = "%d su %d"
L.competitionAllFinished = "Tutti hanno giocato i loro campi."
L.competitionUnfinished = "Non hanno ancora finito"
L.competitionUnfinishedRow = "%s · %d di %d giocati · %s"
L.competitionMissingOne = "ne manca 1"
L.competitionMissingMany = "ne mancano %d"
L.competitionUnfinishedMore = "e altri %d"
L.competitionUnfinishedHelp =
    "Se termini ora, i campi che mancano valgono 0. Un campo ancora in corso non viene contato."
L.competitionSealAnyway = "Termina comunque"
L.competitionWait = "Attendi"
L.competitionTerminate = "Termina la gara"
L.competitionZone = "Zona"
L.competitionCurrentZone = "Usa la zona attuale"
L.competitionDropsOn = "Drop nemici: sì"
L.competitionDropsOff = "Drop nemici: no"
L.competitionDropsEnabled = "Bottino personale dei nemici incluso."
L.competitionPublish = "Crea competizione"
L.competitionPoints = "Punti"
L.competitionPointsUnit = "pt"
L.competitionPointsValue = "%d pt"
L.competitionMode = "Modalità"
L.competitionVisibility = "Visibilità"
L.competitionBattlegroundScope = "Campi validi"
L.competitionStateLive = "In corso"
L.competitionStateScheduled = "Programmata"
L.competitionStateToClose = "Da chiudere"
L.competitionStateEnded = "In attesa della chiusura"
L.competitionCloseIt = "Controlla i risultati, poi chiudi la gara: punti e Scaglie arrivano solo allora."
L.competitionAwaitsClosing = "Punti e Scaglie arrivano quando l’organizzatore chiude la gara."
L.competitionStateCancelled = "Annullata"
L.competitionStateSealed = "Conclusa"
L.competitionStartsIn = "Inizia tra"
L.competitionTimeLeft = "Tempo rimasto"
L.competitionMoreRules = "+%d altre"
L.competitionRulesCaption = "Regole"
L.competitionPrizeCaption = "Premi"
L.competitionOrganizerCaption = "Organizzatore"
L.competitionZoneCaption = "Zona"
L.competitionPlayers = "%d iscritti"
L.competitionPlayersOne = "1 iscritto"
L.competitionWinnerShort = "Vincitore"
L.competitionEmpty = "Nessuna competizione in calendario."
L.competitionEmptyHint = "Crea una gara: scegli il tipo, la zona e i premi in Scaglie."
L.competitionDetails = "Dettagli"
L.competitionActive = "Gare attive"
L.competitionSolo = "Individuale"
L.competitionTeams = "%d squadre"
L.competitionTeam = "Squadra %d"
L.competitionPublic = "Pubblica"
L.competitionHidden = "Nascosta"
L.competitionResults = "Classifica"
L.competitionDuplicate = "Duplica"
L.competitionJoin = "Iscriviti"
L.competitionLeave = "Abbandona la gara"
L.competitionLeaveConfirm = "Conferma abbandono"
L.competitionEdit = "Modifica"
L.competitionEndHelp =
    "La gara finisce entro due minuti. I risultati già fatti restano validi: dopo potrai chiuderla e la classifica diventerà definitiva."
L.competitionEnding = "La gara finisce entro due minuti. Poi puoi chiuderla."
L.competitionRemoved = "Gara cancellata."
L.competitionRemoveAwards = "I punti e le Scaglie già assegnati vengono tolti."
L.competitionRemoveScores = "I risultati fatti finora vanno persi."
L.competitionRemoveStage = "La sua tappa esce dai tornei ancora aperti. I tornei conclusi non cambiano."
L.competitionSaveEdit = "Salva modifiche"
L.competitionRecord = "Registra risultato"
L.competitionManage = "Gestisci la gara"
L.competitionSeal = "Chiudi la gara"
L.competitionReconciling = "Attendi i risultati"
L.competitionFinalReview =
    "Se la chiudi ora, i risultati che il responsabile non ha ancora ricevuto non verranno contati."
L.competitionMember = "Nome completo del partecipante"
L.competitionChooseRule = "Scegli una regola"
L.competitionAmount = "Quantità"
L.competitionWhen = "Momento del risultato"
L.competitionUseNow = "Adesso · Cambia orario"
L.competitionReason = "Motivazione (obbligatoria)"
L.competitionScoreHelp = "Registra un risultato verificato entro gli orari e nella zona della gara."
L.competitionOpponent = "Nome completo dell’avversario"
L.competitionPairing = "Avversario da incontrare: %s"
L.competitionDuelRecorded = "Il risultato per questa coppia è già registrato."
L.competitionAudit = "Registro dei punti"
L.competitionTieWinner = "Spareggio (nome completo o numero squadra)"
L.competitionTieHelp = "Lascia vuoto per condividere la vittoria tra i primi a pari merito."
L.competitionNativeHint = "Il gioco ha rilevato un’attività recente: controlla il risultato."
L.competitionWinner = " · Vincitore"
L.competitionSources = {
    N = "Rilevata dal gioco",
    D = "Bottino dei nemici",
    M = "Inserita a mano",
    C = "Correzione",
    A = "Deciso a mano",
}
L.competitionExpelled = "Ti hanno tolto da questa gara: solo un responsabile può iscriverti di nuovo."
L.competitionExpelledNote = "Ti hanno tolto da questa gara: solo un responsabile può iscriverti di nuovo."
L.competitionScoresHidden = "Classifica nascosta fino alla fine della gara."
L.competitionOwnPoints = "Punti guadagnati: %d"
L.competitionHiddenHint = "Classifica svelata alla chiusura della gara."
L.competitionLive = "Classifica provvisoria"
L.competitionWaiting = "Risultato in sincronizzazione."
L.competitionNoScores = "Nessun risultato da mostrare."
L.competitionJoined = "Iscrizione registrata."
L.competitionSaved = "Modifica registrata."
L.competitionCancelled = "Gara annullata."
L.competitionLeft = "Hai abbandonato la gara."
L.competitionLeftLate =
    "Hai abbandonato la gara dopo l’inizio: i punti ottenuti restano nel registro, ma non sei in classifica."
L.competitionLeaveLateHelp = "Dopo l’inizio l’abbandono è definitivo e non potrai iscriverti di nuovo."
L.competitionEdited = "Gara aggiornata."
L.competitionEditLocked = "A gara iniziata zona, regole, squadre e livelli restano fissi."
L.competitionUnchanged = "Nessuna modifica da salvare."
L.competitionEditing =
    "Modifica gara: il tipo resta invariato. Squadre e livelli si cambiano solo prima dell’inizio."
L.competitionEnrolmentKept =
    "Squadre o livelli escluderebbero un iscritto: chiedigli di cambiare squadra o di ritirarsi."
L.competitionFinalized = "Gara chiusa: la classifica è definitiva."
L.competitionDenied = "Azione non disponibile per questa gara."
L.competitionLedgerIncomplete = "Registro dei punti in recupero: attendi prima di chiudere la gara."
L.competitionAdminSeal = "Chiusa da un responsabile: l’organizzatore non l’aveva chiusa."
L.competitionLimit = "Registro pieno: non si possono aggiungere altri risultati."
L.competitionInvalid =
    "Controlla titolo, data, durata (da 5 a 1440 minuti), livelli, zona e regole del punteggio."
L.competitionBeforeEnrolment = "A quell’ora non era ancora iscritto alla gara."
L.competitionInvalidScore = "Controlla partecipante, orario, zona, regola e quantità."
L.competitionInvalidTie = "Scegli tra i primi a pari merito e indica la motivazione."
L.competitionHistory = "Storico gare"
L.competitionGuildPoints = "Punti di gilda: %.0f"
L.competitionPointsUnavailable = "Storico dei punti non ancora completo"
L.competitionReprice = "Cambia i punti"
L.competitionRepriceRule = "%s · ora vale %d pt"
L.competitionRepriceValue = "Nuovi punti per unità"
L.competitionRepriceReview = "Verifica modifica"
L.competitionRepriceConfirm = "Conferma modifica"
L.competitionRepriceCancel = "Annulla"
L.competitionRepriceSummary = "%s: da %d a %d pt per unità, per tutta la gilda"
L.competitionRepriceStale = "Non puoi più modificare: i tuoi permessi o la gara sono cambiati."
L.competitionRefreshHistory = "Cerca nello storico di gilda"
L.competitionHistoryEmpty = "Nessuna gara nello storico."
L.competitionHistoryHint = "Le gare concluse restano qui con i loro risultati."
L.competitionHistoricTitle = "Gara archiviata"
L.competitionReceiptCounts = "Risultati inviati: in attesa %d, confermati %d, scartati %d"
L.competitionLegacyEntries = "Di alcuni risultati più vecchi non si conosce l’autore."
L.competitionSubmitted = "Risultato inviato: aspetta la conferma del responsabile."

-- Loot and its points.
L.lootRules = "Bottino e punteggi"
L.lootSearch = "Cerca per nome"
L.lootScope = "Zona: %s"
L.lootOnlySelected = "Solo selezionati"
L.lootAll = "Tutto il bottino"
L.lootSuggestion = "%s · Suggerito"
L.lootNoResults = "Nessun oggetto corrispondente."
L.lootLoadingNames = "Caricamento dei nomi del bottino…"
L.lootItemScore = "%s · %d pt"
L.lootPoints = "Punti per oggetto"
L.lootApply = "Salva punti"
L.lootRemove = "Rimuovi"
L.lootMissingRules = "Seleziona almeno un oggetto e assegna i punti."
L.lootPointsInvalid = "Inserisci un numero intero da 1 a 1000."
L.fishingTitle = "Bottino di pesca"
L.fishingChangeZone = "Cambia zona"
L.fishingSearch = "Cerca"
L.fishingAdd = "Aggiungi oggetto"
L.fishingSuggest = "Usa punteggi suggeriti"
L.fishingDone = "Fatto"
L.fishingItem = "Oggetto"
L.fishingRate = "Frequenza"
L.fishingEach = "A testa in gara"
L.fishingPoints = "Punti"
L.fishingSpecial = "Speciale"
L.fishingPercent = "%s%%"
L.fishingPlaceRate = "%s %s"
L.fishingPlaces = {
    inland = "nelle acque interne",
    coast = "sulla costa",
    oasis = "nelle oasi",
    sludge = "nelle acque inquinate",
    jademir = "nel lago Jademir",
    storms = "{nella Baia delle Tempeste|nella Bay of Storms}",
}
L.fishingPool = "Solo dai banchi"
L.fishingNoValue = "–"
L.fishingTimes = "circa %d"
L.fishingLessThanOne = "meno di 1"
L.fishingGroups = {
    fish = "Pesci (%d)",
    rare = "Rari e speciali (%d)",
    junk = "Altro e spazzatura (%d)",
    outside = "Scelti da te (%d)",
}
L.fishingSources = {
    mine = "Percentuali dalle tue {catches} catture qui",
    guild = "Percentuali da {catches} catture della gilda qui",
    forever = "Percentuali da {catches} catture su Forever",
    shares = "Percentuali delle catture registrate su Forever",
    limited = "Percentuali da poche catture registrate su Forever",
    few = "Percentuali da {catches} catture su Forever: pesca qui per migliorarle",
    classic = "Percentuali di Classic: pesca qui per avere quelle di Forever",
    none = "Pesca qui per raccogliere le percentuali della zona",
}
L.fishingSkill = "nessuna fuga da %d di {Pesca|Fishing}"
L.fishingPreview = "In %d minuti: circa %d catture e %d punti a testa"
L.fishingPreviewEmpty = "In %d minuti: circa %d catture a testa. Assegna i punti."
L.fishingPreviewNote = "Oggetti in gara: %d / %d"
L.fishingPreviewSpecial = " · %d speciali, in più rispetto alla media"
L.fishingPreviewSpecialOne = " · %d speciale, in più rispetto alla media"
L.fishingEmpty = "Nessun dato di pesca per questa zona."
L.fishingEmptyHint =
    "Cambia zona o aggiungi gli oggetti a mano. Quello che peschi qui compare automaticamente."
L.lootRulesLimit = "Hai raggiunto il limite di 50 oggetti."

-- The window during a race.
L.raceHudPreference = "Punti della gara a schermo"
L.raceHudHint = "Un riquadro con tempo, punti e posizione mentre gareggi"
L.raceHudMove = "Trascina per spostare, clicca per aprire la gara"
L.raceHudClose = "Nascondi per questa gara"
L.raceHudGain = "+%d pt"
L.raceHudLog = "%+d  %s"
L.raceHudOwnGain = "Punti assegnati"
L.raceHudCorrection = "Correzione dell’organizzatore"
L.raceHudGap = "%d punti dal 1°"
L.raceHudGapOne = "%d punto dal 1°"
L.raceHudPrize = "Da %d° vinci %s Scaglie"
L.raceHudNoPrize = "Sali tra i primi 3 per vincere Scaglie"
L.raceHudMatches = "%d/%d"
L.raceHudHidden = "Classifica nascosta fino alla fine"
L.raceHudStart = "Fai il primo punto per entrare in classifica"
L.raceHudFree = "Gara senza premi in Scaglie"
L.raceHudTeam = "Punti della tua squadra"
L.raceHudOvertaking = "Sorpasso"
L.raceHudPlace = "Ora sei %d°!"
L.raceHudTeamPlace = "La tua squadra ora è al %d° posto!"
L.raceHudPassed = "Hai superato %s"
L.raceHudStake = "in palio %s Scaglie"

-- Tournaments.
L.tournamentNew = "Nuovo torneo"
L.tournamentKicker = "Torneo di gilda"
L.tournamentStagesDone = "%d tappe su %d"
L.tournamentStagesDoneOne = "%d tappa su %d"
L.tournamentStandings = "Classifica"
L.tournamentMemberColumn = "Gildano"
L.tournamentTotalColumn = "Totale"
L.tournamentStageColumn = "T%d"
L.tournamentStageLinked = "gara collegata"
L.tournamentStageManual = "tappa manuale"
L.tournamentStageCancelledShort = "gara annullata"
L.tournamentStageOutsideShort = "fuori dal periodo"
L.tournamentChipConfirmed = "Confermata"
L.tournamentChipZero = "0 punti"
L.tournamentChipExcluded = "Esclusa"
L.tournamentChipHidden = "Nascosta"
L.tournamentChipAwaiting = "Da chiudere"
L.tournamentChipProvisional = "Provvisoria"
L.tournamentEmpty = "Nessun torneo di gilda disponibile."
L.tournamentEmptyHint =
    "Un torneo unisce più gare in una sola classifica: ogni tappa dà punti in base al piazzamento."
L.tournamentAwards = "Punti: %s"
L.tournamentRacePoints = "%.0f punti nella gara"
L.tournamentRacePointsOne = "1 punto nella gara"
L.tournamentStageDouble = "vale doppio"
L.tournamentDoubleMark = "×2"
L.tournamentCountDouble = "Vale doppio"
L.tournamentCountNormal = "Vale normale"
L.tournamentFrom = "Dal"
L.tournamentThrough = "Al"
L.tournamentStageDate = "Giorno della tappa"
L.tournamentFilter = "Filtra"
L.tournamentAllDates = "Intero torneo"
L.tournamentStages = "Tappe"
L.tournamentNoStages = "Aggiungi una tappa manuale o collega una competizione."
L.tournamentLink = "Collega gara"
L.tournamentNoSources = "Nessuna gara pubblica disponibile da collegare nel periodo."
L.tournamentManual = "Tappa manuale"
L.tournamentEnterPoints = "Inserisci punti"
L.tournamentBatchHelp = "Una riga per gildano: Nome = 24. Con Nome = - togli i punti."
L.tournamentConfirm = "Conferma"
L.tournamentConfirmStage = "Conferma tappa"
L.tournamentReopen = "Riapri tappa"
L.tournamentSave = "Salva"
L.tournamentCreate = "Crea torneo"
L.tournamentName = "Nome"
L.tournamentDateRange = "%s – %s"
L.tournamentSaved = "Modifica salvata."
L.tournamentRemove = "Rimuovi"
L.tournamentRemoveStage = "Rimuovi tappa"
L.tournamentRemoveHelp = "La tappa e i suoi punti saranno rimossi dal torneo."
L.tournamentClose = "Concludi torneo"
L.tournamentCloseHelp =
    "La classifica generale diventerà definitiva e le tappe saranno bloccate. In caso di parità il primo posto è condiviso."
L.tournamentClosed = "Torneo concluso"
L.tournamentEdit = "Modifica"
L.tournamentEditTitle = "Modifica torneo"
L.tournamentCloseEarly =
    "Queste tappe non hanno ancora un risultato confermato e resteranno fuori dalla classifica: %s."
L.tournamentCloseNothing =
    "Nessuna tappa ha ancora un risultato confermato: non c’è una classifica da rendere definitiva. Se il torneo non serve più, cancellalo."
L.tournamentRemoved = "Torneo cancellato."
L.tournamentRemoveAwards = "Le Scaglie assegnate dal torneo vengono tolte."
L.tournamentRemoveRaces = "Le gare collegate restano, con i loro punti."
L.tournamentStagesOutside = "Una tappa resterebbe fuori dalle nuove date. Spostala o rimuovila prima."
L.tournamentScheduled = "In programma"
L.tournamentProvisional = "Provvisoria"
L.tournamentSyncing = "Tappe in sincronizzazione"
L.tournamentInvalidDates = "Inserisci un titolo e un intervallo valido."
L.tournamentInvalidFilter = "Scegli un intervallo compreso nelle date del torneo."
L.tournamentInvalidStage = "Controlla il titolo e la data della tappa o scegli una gara pubblica del torneo."
L.tournamentInvalidScore =
    "Controlla i nomi dei gildani, i punti interi e i duplicati. Nessun risultato è stato cambiato."
L.tournamentNoScores = "Scrivi almeno una riga, per esempio: Nome Cognome = 24."
L.tournamentRowWrong = "Riga %d: %s Nessun punto è cambiato."
L.tournamentRowShape = "scrivi il nome, il segno = e i punti."
L.tournamentRowUnknown = "nessun gildano si chiama «%s»."
L.tournamentRowTwice = "%s è già in una riga sopra."
L.tournamentRowPoints = "dopo = serve un numero intero, oppure - per togliere i punti."
L.tournamentStageNotReady = "Per procedere servono tappe disputate con risultati confermati."
L.tournamentLimit = "Hai raggiunto il limite di tornei, tappe o partecipanti per questa operazione."
L.tournamentPoints = "Totale del periodo: %.0f punti"
L.tournamentPointsOne = "Totale del periodo: 1 punto"

-- Points and Scaglie given by hand.
L.adjustGive = "Assegna"
L.adjustTake = "Togli"
L.adjustEnrol = "Iscrivi"
L.adjustExpel = "Rimuovi"
L.adjustMemberCaption = "Gildano"
L.adjustChoose = "Scegli un gildano"
L.adjustEnrolled = "iscritto"
L.adjustTeamCaption = "Squadra"
L.adjustGivenRow = "Punti decisi a mano"
L.adjustHelpOpen =
    "I punti entrano subito nella classifica e valgono per piazzamenti e premi. Le Scaglie arrivano subito."
L.adjustHelpClosed =
    "La gara è chiusa: cambiano i punti e le Scaglie di questo gildano, non i piazzamenti né i premi già assegnati."
L.adjustHelpOpenTournament =
    "I punti sono punti del torneo: entrano subito nella classifica e valgono per i premi. Le Scaglie arrivano subito."
L.adjustHelpClosedTournament =
    "Il torneo è concluso: cambiano i punti e le Scaglie di questo gildano, non i piazzamenti né i premi già assegnati."
L.adjustHelpEnrol =
    "Lo iscrive senza chiedergli conferma, anche se il suo livello non rientra. Contano i risultati che fa da adesso."
L.adjustHelpExpel =
    "Esce dalla classifica e non può iscriversi di nuovo da solo. I suoi punti restano nel registro: tornano se lo iscrivi di nuovo. In una gara a squadre restano alla squadra."
L.adjustHelpEnrolTournament =
    "Lo iscrive a tutte le gare del torneo ancora aperte. In quelle a squadre va nella squadra con meno iscritti."
L.adjustHelpExpelTournament =
    "Esce dalla classifica del torneo e dalle sue gare ancora aperte, e non può tornarci da solo. I punti delle gare già chiuse restano suoi, ma non contano per il torneo."
L.adjustDirect = "Assegna o togli Scaglie"
L.adjustDirectTitle = "Fuori dagli eventi"
L.adjustDirectLatest = "Ultime decisioni"
L.adjustDirectNone = "Qui compaiono le Scaglie assegnate o tolte fuori da gare e tornei."
L.adjustHelpDirect =
    "Non serve una gara né un torneo. Le Scaglie cambiano subito e il gildano legge il motivo nei suoi movimenti."
L.adjustSaved = "Fatto: la gilda riceve la modifica."
L.adjustMember = "Scegli un gildano."
L.adjustReason = "Scrivi il motivo."
L.adjustAmount = "Scrivi quanti punti o quante Scaglie, in numeri interi."
L.adjustScaglieAmount = "Scrivi quante Scaglie, in numeri interi."
L.adjustTooMuch = "Non ne ha così tanti: puoi togliere al massimo quello che ha."
L.adjustHidden = "La classifica è nascosta fino alla chiusura: dopo potrai togliere punti."
L.adjustNotEnrolled = "Non è iscritto: per dargli punti iscrivilo prima."
L.adjustAlreadyIn = "È già iscritto."
L.adjustAlreadyOut = "Non è iscritto."
L.adjustEnrolmentClosed = "Troppo tardi per cambiare gli iscritti."
L.adjustTeam = "Scegli la squadra."
L.adjustLimit = "Limite raggiunto: non si può aggiungere altro."

-- Tesoro and the register of points and Scaglie.
L.scagliePlace = "%d°"
L.scagliePrizes = "Scaglie ai primi posti"
L.scagliePrizePanel = "Premi in Scaglie"
L.scagliePrizeInvalid = "Scaglie da 0 a 10000 per posto."
L.scaglieOtherPrize = "+ %s"
L.treasuryBalance = "Le tue Scaglie"
L.treasuryWeek = "%s negli ultimi 7 giorni"
L.treasuryWeekNone = "nessuna negli ultimi 7 giorni"
L.treasurySources = "Come si ottengono"
L.treasuryWays = {
    { "Gare di gilda", "ai primi classificati" },
    { "Tornei", "ai primi classificati" },
    { "Assegnate dal capogilda", "per merito" },
}
L.treasuryNext = "Prossima gara con premi"
L.treasuryShop = "Bottega delle Scaglie"
L.treasuryInactive = "Non ancora aperta"
L.treasuryPreview = { gold = "Conversione in oro", events = "Iscrizione al torneo" }
L.treasuryMovements = "Movimenti"
L.treasuryNoMovements = "Nessun premio ancora"
L.treasuryNoMovementsHint = "Si vincono con competizioni e tornei di gilda."
L.treasuryToday = "oggi %02d:%02d"
L.treasuryTournament = "torneo"
L.treasuryCompetition = "gara"
L.treasuryDirect = "a mano"
L.awardLog = "Registro"
L.awardLogTitle = "Registro di punti e Scaglie"
L.awardLogCharacters = "Personaggi"
L.awardLogSearch = "Cerca un personaggio"
L.awardLogEmpty = "Nessun punto assegnato"
L.awardLogEmptyHint = "Qui compare ogni accredito, correzione o ritiro di punti e Scaglie."
L.awardLogNotFound = "Nessun personaggio con questo nome"
L.awardLogUnknown = "Nome non disponibile"
L.awardLogHolds = "%s pt · %s Scaglie"
L.awardLogMovement = "Movimento"
L.awardLogPoints = "Punti"
L.awardLogScaglie = "Scaglie"
L.awardLogTotal = "Saldo"
L.awardLogTotals = "%s pt"
L.awardLogSteps = {
    award = "Assegnati",
    removed = "Ritirati per eliminazione",
    cancelled = "Ritirati per annullamento",
    withdrawn = "Ritirati",
    restored = "Assegnati di nuovo",
    repriced = "Corretti per nuovo punteggio",
    changed = "Corretti per modifica del torneo",
    recount = "Corretti per nuovo spareggio",
    given = "Assegnati a mano",
    taken = "Tolti a mano",
    adjusted = "Cambiati a mano",
    enrolled = "Iscrizione forzata",
    expelled = "Rimozione forzata",
}
-- Names of the rows in the detail of a line.
L.awardLogFacts = {
    amount = "Quanto",
    reason = "Motivo",
    race = "Gara",
    tournament = "Torneo",
    owner = "Organizzatore",
    closed = "Conclusione",
    tie = "Spareggio",
    note = "Nota",
    points = "Da dove vengono i punti",
    auto = "Rilevati dal gioco",
    manual = "A mano",
    correction = "Correzione",
}
L.awardLogRacePoints = "%s pt in gara"
L.awardLogTournamentPoints = "%s pt del torneo"
L.awardLogScaglieAmount = "%s Scaglie"
L.awardLogUncounted = "I punti contano nella classifica: entrano nel saldo quando la gara si chiude."
L.awardLogUncountedTournament = "I punti del torneo contano solo nella sua classifica, non nel saldo."
L.awardLogOpen = "La gara non è ancora chiusa."
L.awardLogOpenTournament = "Il torneo non è ancora concluso."
L.awardLogReceived = "notizia ricevuta da %s"
L.awardLogClosedUnknown = "non si sa da chi"
L.awardLogTie = "deciso alla chiusura"
L.awardLogBy = "da %s"
L.awardLogByAt = "da %s, %s"
L.awardLogRecount = "A pari punti conta chi aveva più Scaglie prima della gara: è cambiato con «%s»."
L.awardLogAuto = "%d risultati"
L.awardLogAutoOne = "1 risultato"
L.awardLogAgainst = "contro %s"
L.awardLogStage = "Tappa «%s»"
L.awardLogStageManual = "inseriti a mano"
L.awardLogNoEvidence = "Il dettaglio dei punti non è arrivato su questo computer."
L.awardLogPointless = "Punti della gara non ricevuti: ci sono solo le Scaglie."
L.awardLogMore = "Altre %d righe"
