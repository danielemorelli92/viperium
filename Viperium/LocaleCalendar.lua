local _, addon = ...
-- Calendario: events of the guild and of the game.
local L = addon.L

-- Events of the guild.
L.eventKeep = "Indietro"
L.eventRemove = "Cancella"
L.eventRemoveTitle = "Cancellare «%s»?"
L.eventRemoveHelp =
    "Sparisce per tutta la gilda e non si può recuperare. Chi è offline smette di vederlo quando si ricollega, chi ha una versione vecchia dell’addon quando la aggiorna."
L.eventEndNow = "Termina ora"
L.eventEndTitle = "Terminare ora «%s»?"
L.calendarModes = { month = "Mese", week = "Settimana", list = "Agenda" }
L.calendarActivity = "Tipo"
L.calendarGameEvents = "Eventi di gioco"
L.calendarUpcomingShort = "Prossimi"
L.calendarUpcomingRow = "%s · %s"
L.calendarRoleShort = { T = "T", H = "H", D = "D" }
L.calendarDetails = "Dettagli"
L.calendarTodayKicker = "OGGI"
L.calendarStateCancelled = "Annullato"
L.calendarStateOver = "Finito"
L.calendarStateRunning = "In corso"
L.calendarStateClosed = "Iscrizioni chiuse"
L.calendarStateOpen = "Iscrizioni aperte"
L.calendarSeriesChip = "Serie · %d"
L.calendarFactWhen = "Quando"
L.calendarFactDuration = "Durata"
L.calendarFactOrganizer = "Guida"
L.calendarFactLevel = "Livello"
L.calendarPatternNever = "Mai"
L.calendarPreviewCaption = "Prossime date"
L.calendarCutoffCaption = "Chiusura iscrizioni"
L.calendarCutoffAtStart = "All’inizio"
L.calendarCutoffCustom = "Personalizzata"
L.calendarDiscard = "Annulla"
L.calendarGameUnavailable = "Calendario di gioco non disponibile per questa data."
L.calendarGameLoading = "Caricamento degli eventi di gioco…"
L.calendarGamePartial = "Alcuni eventi di gioco non si possono leggere."
L.calendarMonths = {
    "Gennaio",
    "Febbraio",
    "Marzo",
    "Aprile",
    "Maggio",
    "Giugno",
    "Luglio",
    "Agosto",
    "Settembre",
    "Ottobre",
    "Novembre",
    "Dicembre",
}
L.calendarWeekdays = { "Lun", "Mar", "Mer", "Gio", "Ven", "Sab", "Dom" }
L.calendarKinds = {
    dungeon = "Dungeon",
    pvp = "PvP",
    progression = "Progressione",
    social = "Sociale",
    custom = "Personalizzato",
    raid = "Raid",
    competition = "Gara",
}
L.calendarRoles = { T = "Tank", H = "Healer", D = "DPS" }

-- An event in words, on every page (CalendarWords).
L.calendarThe, L.calendarElided = { "il ", "l’" }, { [1] = true, [8] = true, [11] = true }
L.calendarBetween = "tra %s e %s"
L.calendarAnd = " e "
L.calendarDate = "%s %d %s"
L.calendarMoment = "%s, %s"
L.calendarAway = { [-1] = "ieri", [0] = "oggi", "domani" }
L.calendarAwayDays = "tra %d giorni"
L.calendarHour = "1 ora"
L.calendarHours = "%d ore"
L.calendarMinute = "1 minuto"
L.calendarMinutes = "%d minuti"
L.calendarLevelOnly = "solo %d"
L.calendarLevelFrom = "dal %d in su"
L.calendarLevelTo = "fino al %d"
L.calendarLevelBetween = "dal %d al %d"
L.calendarPerson = { T = "1 Tank", H = "1 Healer", D = "1 DPS" }
L.calendarPeople = { T = "%d Tank", H = "%d Healer", D = "%d DPS" }
L.calendarMissingOne = "Manca %s"
L.calendarMissing = "Mancano %s"

-- The answer: the words of the player, what the page says back and how it
-- names the answers of the others.
L.calendarQuestion = "Ci sei?"
L.calendarSignup = "Iscrizione"
L.calendarAsRole = "Vengo come"
L.calendarJoinAs = "Vengo come %s"
L.calendarAnswers = { C = "Ci sono", U = "Forse", R = "Riserva", N = "Non posso" }
L.calendarIn = "Ci sei, come %s"
L.calendarInShort = "Ci sei, %s"
L.calendarOwn = {
    C = "Ci sei",
    U = "Forse",
    R = "Sei di riserva",
    N = "Non vieni",
    W = "In lista d’attesa",
    I = "Livello non adatto",
}
L.calendarStates = {
    C = "Viene",
    U = "Forse",
    R = "Riserva",
    N = "Non viene",
    W = "In lista d’attesa",
    I = "Livello non adatto",
}
L.calendarSeatsTaken = "%d su %d posti presi"
L.calendarSeatsShort = "%d su %d posti"
L.calendarReply = "Rispondi"
L.calendarOpenRace = "Apri la gara"
L.calendarAtHour = "ore %s"
L.calendarNoteOpen = "Hai tempo fino a %s."
L.calendarNoteChange = "Puoi cambiare idea fino a %s."
L.calendarNoteClosedIn = "Le iscrizioni sono chiuse: puoi ancora cambiare ruolo o dire che non vieni."
L.calendarNoteFull = "I posti sono finiti: con «Ci sono» vai in lista d’attesa."
L.calendarNoteFullRole = "Come %s i posti sono finiti: con «Ci sono» vai in lista d’attesa."
L.calendarNoteWaiting = "Entri appena si libera un posto, in ordine di iscrizione."
L.calendarNoteLevel = "Sei al livello %d. Per questo evento: %s."
L.calendarNoteWas = "Avevi risposto «%s»."
L.calendarComing = "Chi viene"
L.calendarComingCount = "%d su %d"
L.calendarComingOpenOne = "%s · 1 posto per qualsiasi ruolo"
L.calendarComingOpen = "%s · %d posti per qualsiasi ruolo"
L.calendarComingRoles = { T = "Tank", H = "Healer", D = "DPS" }
L.calendarComingNone = "Ancora nessuno."
L.calendarComingAll = "Tutte le risposte ›"
L.calendarComingAllCount = "Tutte le risposte (%d) ›"
L.calendarComingAllShort = "Tutte (%d) ›"
L.calendarFree = "posto libero"
L.calendarFreeMany = "%d posti liberi"
L.calendarReminderLabels = { popup = "avviso", center = "centro", off = "spenti" }
L.calendarReminderMode = "Promemoria: %s"
L.calendarToday = "Oggi"
L.calendarMonthHeading = "%s %d"
L.calendarWeekHeading = "%s – %s"
L.calendarUpcoming = "Prossimi eventi"
L.calendarListRow = "%s %s · %s"
L.calendarCancelledRow = "%s (annullato)"
L.calendarEmpty = "Nessun evento in questo periodo."
L.calendarEmptyLineup = "Nessuna risposta."
L.calendarNew = "Nuovo evento"
L.calendarSave = "Crea evento"
L.calendarSaveChanges = "Salva modifiche"
L.calendarBack = "Indietro"
L.calendarEdit = "Modifica"
L.calendarCancel = "Annulla evento"
L.calendarCancelHelp = "Con «Annulla evento» resta nel calendario, segnato come annullato."
L.calendarEndHelp = "La fine dell’evento diventa adesso. Nessuno potrà più iscriversi."
L.calendarEnded = "Evento terminato."
L.calendarRemoved = "Evento cancellato."
L.calendarRemoveSeries = "Cancella anche le successive"
L.calendarRemoveAll = "Cancella %d"
L.calendarCancelAll = "Annulla %d"
L.calendarParticipants = "Tutte le risposte"
L.calendarSeats = "Posti"
L.calendarTitle = "Titolo"
L.calendarLocation = "Ritrovo"
L.calendarStartForm = "Inizio"
L.calendarDay = "Giorno"
L.calendarOtherDay = "Altro"
L.calendarNote = "Nota per chi viene (facoltativa)"
L.calendarWhich = { dungeon = "Quale dungeon", raid = "Quale raid" }
L.calendarPlace = "%s  %d-%d"
L.calendarAllDungeons = "Tutti i dungeon"
L.calendarPickDungeon = "Scegli il dungeon, oppure scrivi un titolo in «Altre opzioni»."
L.calendarPickRaid = "Scegli il raid, oppure scrivi un titolo in «Altre opzioni»."
L.calendarMore = "Altre opzioni"
L.calendarMorePlace = "Titolo, ritrovo, si ripete, chiusura delle iscrizioni, corresponsabile"
L.calendarMoreOther = "Si ripete, chiusura delle iscrizioni, corresponsabile"
L.calendarDurationForm = "Durata (min)"
L.calendarCapacity = "Totale"
L.calendarMinimum = "Livello min."
L.calendarMaximum = "Livello max."
L.calendarAssistant = "Corresponsabile"
L.calendarRepeats = "Volte"
L.calendarPattern = "Si ripete"
L.calendarPatterns = {
    daily = "Ogni giorno",
    weekly = "Ogni settimana",
    biweekly = "Ogni due settimane",
    monthly = "Ogni mese",
}
L.calendarPatternMonthly = "Ogni mese, %s %s"
L.calendarOrdinals = { "1°", "2°", "3°", "4°", "ultimo" }
L.calendarOrdinalsSunday = { "1ª", "2ª", "3ª", "4ª", "ultima" }
L.calendarWeekdayNames = {
    "lunedì",
    "martedì",
    "mercoledì",
    "giovedì",
    "venerdì",
    "sabato",
    "domenica",
}
L.calendarPreviewInvalid = "Scegli da 1 a 8 occorrenze entro 180 giorni."
L.calendarSeriesCancelled = "Occorrenze annullate."
L.calendarOfflineOne = "Mentre eri offline è cambiato un evento a cui sei iscritto:"
L.calendarOfflineMany = "Mentre eri offline sono cambiati %d eventi a cui sei iscritto:"
L.calendarOfflineMore = "…e altri %d. Aprine uno per vedere i successivi."
L.calendarOfflineMoreOne = "…e un altro. Aprine uno per vederlo."
L.calendarOfflineDismiss = "Chiudi"
L.calendarQuotaReleased =
    "Iscrizioni chiuse: i posti riservati rimasti liberi vanno a chi è in lista d’attesa, in ordine di iscrizione."
L.calendarQuotaTooMany = "I posti riservati superano i posti totali."
L.calendarInvite = "Invita"
L.calendarPromote = "Promuovi"
L.calendarWait = "Metti in attesa"
L.calendarAuto = "Ordine automatico"
L.calendarSaved = "Evento salvato."
L.calendarCancelled = "Evento annullato."
L.calendarDenied = "Non hai il permesso per questa azione."
L.calendarClosed = "Le iscrizioni sono chiuse."
L.calendarLimit = "È stato raggiunto il limite di eventi o iscrizioni."
L.calendarInvalid = "Controlla titolo, data, durata, livelli, posti e occorrenze."
L.calendarEditConflict = "Qualcuno ha modificato l’evento nel frattempo. Chiudi e riapri la modifica."
L.calendarInvalidDate = "Scegli un orario valido per il giorno selezionato."
L.calendarInvalidAssistant = "Il corresponsabile deve essere un altro membro abilitato a gestire eventi."
L.calendarRestrictedName = "Un raid o una gara richiede il tipo di evento dedicato."
L.calendarLevelDenied = "Il livello del personaggio non rientra nei requisiti dell’evento."
L.calendarResponseSaved = "Risposta salvata."
L.calendarLineupSaved = "Composizione aggiornata."
L.calendarInviteRequested = "Invito inviato."
L.calendarInviteUnavailable = "Invito non disponibile. Invitalo dall’elenco della gilda."
L.calendarInviteGroup = "Per invitare, esci dal raid oppure guida un gruppo con un posto libero."
L.calendarInviteMember = "Questo personaggio non si può invitare: controlla che sia online."
L.calendarInviteRaid =
    "Per invitare, il raid deve avere un posto libero e tu devi guidarlo o esserne assistente."
L.calendarRaidFormed = "Il gruppo ora è un raid. Premi di nuovo Invita."
L.calendarInviteClient = "Il gioco ha rifiutato l’invito. Prova dall’elenco della gilda."

-- Events of the game.
L.worldEvents = "Eventi mondiali"
L.worldEventOverview = "In breve"
L.worldEventRewards = "Che cosa puoi ottenere"
L.worldEventLater = "Con i prossimi livelli"
L.worldEventLaterItem = "%s (livello %d)"
L.worldEventOwned = "Già tuoi · %d"
L.worldEventAllOwned = "Hai già tutti i premi di questa festa."
L.worldEventChange = "Cambia festa"
L.worldEventKinds = {
    pet = "Compagno",
    toy = "Gioco",
    outfit = "Vestito",
    recipe = "Ricetta",
    gear = "Da indossare",
    bag = "Borsa",
    use = "Da usare",
}
L.worldEventShort = {
    winterVeil = "{Grande Inverno|Winter Veil}",
    darkmoonFaire = "{Fiera di Lunacupa|Darkmoon Faire}",
    fishingContest = "{Gara di pesca|Fishing Extravaganza}",
    lunarFestival = "{Celebrazione della Luna|Lunar Festival}",
    loveInTheAir = "{Amore nell'Aria|Love is in the Air}",
}
L.worldEventNext = "Prossime feste"
L.worldEventStarts = "%d %s"
L.worldEventUntil = "Fino a %s. %s."
L.worldEventFrom = "Dal livello %d"
L.worldEventLevel = "livello %d"
L.worldEventOpens = "Dal %s"
L.worldEventPlace = "%s %.1f, %.1f"
L.worldEventStates = { done = "Fatta", active = "In corso", ready = "Da consegnare" }
