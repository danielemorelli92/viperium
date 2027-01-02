local _, addon = ...
-- Notifiche: what each notice says, the list and its settings.
local L = addon.L

L.noticeCalendarDay = "Evento entro 24 ore"
L.noticeCalendar60 = "Evento entro 1 ora"
L.noticeCalendar15 = "Evento entro 15 minuti"
L.noticeRosterNew = "Nuovo roster: puoi proporti"
L.noticeRosterIn = "Sei entrato nel roster"
L.noticeRaidCheck = "Prima del Raid ti manca qualcosa"
L.noticeCalendarChanged = "Evento modificato o annullato"
L.noticeCalendarRemoved = "Evento cancellato"
L.noticeImportant = "Importante"
L.noticeInformational = "Informativo"
L.noticeCalendarStart = "L’evento è iniziato"
L.noticeCalendarEnd = "L’evento è terminato"
L.noticeCalendarSeated = "Hai ottenuto un posto nell’evento"
L.noticeCalendarUnseated = "Sei tornato in lista d’attesa"
L.noticeRecipeWanted = "Un gildano cerca una ricetta di cui hai una copia."
L.noticeRecipeFound =
    "Hai trovato una ricetta. Apri Scambio ricette per vedere se qualcuno può essere interessato."
L.noticeRecipeAvailable = "Un membro ha reso disponibile una ricetta che cerchi."
L.noticeCraftReady = "Attesa finita"
L.noticeSpecialization = "Specializzazione sbloccata: apri la professione per confrontarle e scegliere."
L.noticeCraftOpportunity =
    "Hai creato un oggetto. Apri Equipaggiamento › Dagli artigiani per vedere a chi può servire."
L.noticeRecipeUpgrade =
    "Un artigiano ha imparato una ricetta per un possibile miglioramento. Apri le offerte per confrontarlo."
L.noticeOrder = "Un ordine di artigianato che ti riguarda è stato aggiornato."
L.noticeOrderPrepared = "Hai nelle borse un oggetto prodotto per un ordine in lavorazione."
L.noticeOrderRequesterOnline =
    "Il committente è online (anche con un altro personaggio). Hai un oggetto da consegnargli."
L.noticeOrderUnassigned = "Un tuo ordine è ancora senza artigiano."
L.noticeOrderExpiring = "Un tuo ordine scade entro tre giorni."
L.noticeOrderExpired = "Un tuo ordine è scaduto."
L.noticeOrderShipped = "Il tuo ordine è in viaggio: ritiralo alla posta."
L.noticeArtisanIncompatible =
    "Hai perso una professione: la tua iscrizione come artigiano per quella professione è stata rimossa e gli ordini non ancora spediti sono stati rilasciati."
L.noticeOrderReservationEnded =
    "La presa in carico di un tuo ordine è scaduta. L’ordine è di nuovo disponibile."
L.noticeOrderClaim = "Un artigiano si è proposto per un tuo ordine."
L.noNotifications = "Nessuna notifica recente."
L.noticeGroup = "Nuova ricerca di gruppo."
L.noticeSignalQuesting = "Un gildano sta facendo missioni vicino a te o in comune con te."
L.noticeSignalHelp = "Un gildano chiede aiuto per una missione."
L.noticeSignalHelpNeeded = "Un gildano chiede aiuto per una missione che hai anche tu."
L.noticeSignalDungeon = "Un gildano cerca compagni per un dungeon."
L.noticeSignalDungeonNeeded = "Cercano compagni per un dungeon che ti serve."
L.noticeSignalPvp = "Un gildano cerca compagni per il PvP."
L.noticeSignalBattleground = "Un gildano cerca compagni per i campi di battaglia."
L.noticeGroupInterest = "Un gildano vuole unirsi al tuo gruppo."
L.noticeCompetition = "Nuova gara di gilda."
L.noticeCompetitionResult = "Sono disponibili i risultati di una gara."
L.noticeCompetitionStart = "La gara è iniziata"
L.noticeCompetitionEnd = "La gara è terminata"
L.noticeCompetitionChanged = "Gara modificata: controlla orario, zona e regole"
L.noticeCompetitionRemoved = "Gara o torneo cancellato: punti e Scaglie non valgono più"
L.noticeTournamentChanged = "Torneo modificato: controlla date e premi"
L.noticeTournamentStageMoved = "Tappa di torneo spostata: controlla la nuova data"
L.noticeCompetitionEnrolled = "Ti hanno iscritto a una gara"
L.noticeCompetitionExpelled = "Ti hanno tolto da una gara"
L.noticeCompetitionPoints = "+%s punti"
L.noticeCompetitionOnePoint = "+1 punto"
L.noticeScaglieWon = "+%s Scaglie a fine gara"
L.noticeScaglieGiven = "+%s Scaglie da un responsabile"
L.noticeEvent = "Nuovo evento in calendario."
L.noticeCompatibleOrder = "È disponibile un ordine compatibile."
L.noticeAnnouncement = "C’è un aggiornamento negli annunci di gilda."
L.noticeOffline = "Arrivate mentre non c’eri: %d"
L.noticeAll = "Tutte"
L.noticeWhen = "Quando avvisarti"
L.noticeModesShort = { auto = "Consigliato", popup = "A schermo", center = "Solo in elenco", off = "Mai" }
L.noticeAutoMeaning = "Consigliato: a schermo ciò che ti riguarda, il resto nell’elenco della campanella."
L.noticeGroups = {
    guild = "Gilda, eventi e gruppi",
    crafting = "Artigianato ed equipaggiamento",
    races = "Gare e Scaglie",
}
L.noticeDurationLabel = "Quanto restano a schermo"
L.noticeEventKeep = "Tieni aperti gli avvisi degli eventi"
L.noticeGroupFlash = "Icona che lampeggia per i gruppi"
L.noticeGroupFlashHint =
    "Nella barra di Windows, quando un gildano cerca compagni e il gioco è dietro altre finestre"
L.noticeUnread = "Da leggere"
L.noticeUnreadCount = "Da leggere · %d"
L.noticeMarkRead = "Segna tutte come lette"
L.noticeMarkReadShort = "Segna lette"
L.noticeOptionsShort = "Opzioni"
L.noticeDeleteRead = "Cancella lette (%d)"
L.noticeNoUnread = "Hai letto tutte le notifiche."
L.noticeCategories = {
    orders = "Ordini",
    recipes = "Professioni e ricette",
    calendar = "Calendario",
    raidCheck = "Cosa manca prima di un Raid",
    upgrades = "Oggetti migliori per te",
    announcements = "Annunci",
    groups = "Ricerca compagni",
    quests = "Compagni per le missioni",
    competitions = "Gare",
    competitionPoints = "Punti nelle gare",
    results = "Risultati delle gare",
    scaglie = "Scaglie vinte",
    events = "Nuovi eventi",
}
L.noticeSeconds = "%d s"
L.noticePosition = "Dove compaiono"
L.noticePlaces = { left = "Sinistra", top = "Alto", bottom = "Basso" }
L.noticeSize = "Grandezza"
L.noticeSizes = { "Piccola", "Media", "Grande" }
L.noticeClose = "Chiudi avviso"
L.noticeMove = "Trascina per spostare · clic destro per le opzioni"
L.noticeOpen = "Clic per aprire"
L.noticeUntil = "Finisce %s"
-- Shorter titles for the cards, where the detail says the rest.
L.noticeCardTitles = {
    noticeOrder = "Un tuo ordine è cambiato",
    noticeCompatibleOrder = "Un ordine adatto a te",
    noticeAnnouncement = "Novità negli annunci di gilda",
    noticeRecipeWanted = "Cercano una ricetta che hai",
    noticeCompetitionResult = "Risultati disponibili",
    noticeEvent = "Nuovo evento",
}
L.noticeSample = "Mostra un avviso di prova"
L.noticeSampleKicker = "Avviso di prova"
L.noticeSampleTitle = "Gli avvisi compaiono qui"
L.noticeSampleDetail = "Trascinami dove preferisci: ricorderò il posto."
-- Avvisi with the joystick: what each choice means.
L.padNoticeOptions = {
    modes = {
        auto = "Consigliato: a schermo se ti riguarda, altrimenti nell’elenco della campanella.",
        popup = "Ogni avviso compare a schermo.",
        center = "Gli avvisi vanno solo nell’elenco della campanella.",
        off = "Questi avvisi non arrivano.",
    },
    look = "Vale mentre giochi, quando questa finestra è chiusa.",
    sounds = "Scegli quale suono accompagna ogni avviso.",
}
L.noticeVibration = "Vibrazione per bottino e inviti"
L.noticeStyleTitle = "Aspetto"
L.noticeNow = "ora"
L.noticeMinutesAgo = "%d min fa"
L.noticeYesterday = "Ieri"
L.noticeOptionsOpen = "Scegli quali ricevere"
L.noticeRecipeFoundNamed =
    "Hai trovato %s. Apri Scambio ricette per vedere se qualcuno può essere interessato."
L.noticeRecipeFoundCount = "%d ricette"
