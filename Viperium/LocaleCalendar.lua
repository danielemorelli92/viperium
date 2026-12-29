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
L.calendarUpcomingRow = "%s %02d · %02d:%02d %s"
L.calendarRoleShort = { T = "T", H = "G", D = "D" }
L.calendarDetails = "Dettagli"
L.calendarSignup = "Iscrizione"
L.calendarRoleCaption = "Ruolo"
L.calendarAnswerCaption = "Risposta"
L.calendarTodayKicker = "OGGI"
L.calendarDayTitle = "%s %d %s"
L.calendarMissingOne = { T = "Manca un difensore", H = "Manca un guaritore", D = "Manca un posto danni" }
L.calendarMissingMany = {
    T = "Mancano %d difensori",
    H = "Mancano %d guaritori",
    D = "Mancano %d posti danni",
}
L.calendarJoinAs = "Iscriviti come %s"
L.calendarStateCancelled = "Annullato"
L.calendarStateClosed = "Iscrizioni chiuse"
L.calendarStateOpen = "Iscrizioni aperte"
L.calendarSeriesChip = "Serie · %d"
L.calendarFactWhen = "Quando"
L.calendarFactDuration = "Durata"
L.calendarFactOrganizer = "Responsabili"
L.calendarFactLevel = "Livello"
L.calendarFactCutoff = "Iscrizioni fino al"
L.calendarMinutes = "%d min"
L.calendarSeatsCaption = "posti"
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
    competition = "Competizione",
}
L.calendarRoles = { T = "Tank", H = "Guaritore", D = "Danni" }
L.calendarStates = {
    C = "Confermato",
    U = "Incerto",
    R = "Riserva",
    N = "Indisponibile",
    W = "In attesa",
    I = "Livello fuori dai limiti",
    none = "Nessuna risposta",
}
L.calendarReminderLabels = { popup = "avviso", center = "centro", off = "spenti" }
L.calendarReminderMode = "Promemoria: %s"
L.calendarToday = "Oggi"
L.calendarMonthHeading = "%s %d"
L.calendarWeekHeading = "%s – %s"
L.calendarUpcoming = "Prossimi eventi"
L.calendarListRow = "%s %02d · %02d:%02d · %s"
L.calendarCancelledRow = "%s (annullato)"
L.calendarEmpty = "Nessun evento in questo periodo."
L.calendarEmptyLineup = "Nessuna iscrizione."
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
L.calendarParticipants = "Iscritti"
L.calendarSeats = "Posti"
L.calendarTitle = "Titolo"
L.calendarDescription = "Descrizione"
L.calendarLocation = "Ritrovo"
L.calendarStartForm = "Inizio"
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
    "Iscrizioni chiuse: i posti riservati rimasti liberi vanno a chi è in coda, in ordine di iscrizione."
L.calendarQuotaTooMany = "I posti riservati superano i posti totali."
L.calendarLineupHeading = "%d/%d confermati"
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
L.calendarRestrictedName = "Un raid o una competizione richiede il tipo di evento dedicato."
L.calendarLevelDenied = "Il livello del personaggio non rientra nei requisiti dell’evento."
L.calendarResponseSaved = "Iscrizione aggiornata."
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
L.worldEventOwned = "Già tuo"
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
    fishingContest = "Gara di pesca",
    lunarFestival = "{Festa della Luna|Lunar Festival}",
    loveInTheAir = "Amore nell'Aria",
}
L.worldEventNext = "Prossime feste"
L.worldEventStarts = "%d %s"
L.worldEventUntil = "fino a %s %d %s alle %02d:%02d"
L.worldEventFrom = "Dal livello %d"
L.worldEventLevel = "livello %d"
L.worldEventOpens = "Dal %s"
L.worldEventPlace = "%s %.1f, %.1f"
L.worldEventStates = { done = "Fatta", active = "Nel diario", ready = "Da consegnare", todo = "Da fare" }
