local _, addon = ...
-- The guild: members, profiles, Quadro, announcements, Discord, administration.
local L = addon.L

-- Members and profiles.
L.membersOnlyArtisans = "Solo artigiani"
L.memberName = "Nome"
L.memberStatusOnline = "Online"
L.memberStatusOffline = "Offline"
L.memberOfflineRecent = "Offline da < 1 ora"
L.memberOfflineAge = {
    years = { "Offline da %d anno", "Offline da %d anni" },
    months = { "Offline da %d mese", "Offline da %d mesi" },
    days = { "Offline da %d giorno", "Offline da %d giorni" },
    hours = { "Offline da %d ora", "Offline da %d ore" },
}
L.memberStatusMobile = "Da mobile"
L.memberStatusUnknown = "–"
L.memberRankUnknown = "–"
L.membersPending = "Sto leggendo l’elenco della gilda…"
L.membersFull = "%d membri"
L.membersEmpty = "L’elenco della gilda è vuoto."
L.membersNobodyOnline = "Nessun membro online."
L.membersNoMatches = "Nessun membro corrisponde alla ricerca o al filtro."
L.membersNoMatchesHint = "Prova con un altro nome o togli un filtro."
L.membersSearch = "Cerca nome"
L.membersFilter = { all = "Tutti", online = "Online" }
L.membersOnlineCount = "Online · %d"
L.membersNeed = "Mi serve"
L.membersNeeds = {
    tank = "Tank",
    healer = "Healer",
    artisan = "Artigiano",
    near = "Vicino a me",
    quests = "Missioni in comune",
}
L.membersCanHelpCount = "%d possono aiutarti"
L.membersCanHelpOne = "1 può aiutarti"
L.membersArtisan = "artigiano"
L.membersColumns = {
    name = "Nome",
    level = "Livello",
    class = "Classe",
    crafts = "Professioni",
    place = "Dove si trova",
}
L.membersNearChip = "vicino"
L.membersOneQuest = "1 missione in comune"
L.membersQuestCount = "%d missioni in comune"
L.membersClassLevel = "%s %d"
L.membersMoreFilters = "Filtri"
L.membersActiveFilters = "Filtri (%d)"
L.membersResetFilters = "Azzera filtri"
L.membersResultCount = "%d di %d membri"
L.membersResultLimited = "%d di %d con Viperium"
L.membersAllClasses = "Tutte le classi"
L.membersAllRanks = "Tutti i gradi"
L.membersAllProfessions = "Tutte le professioni"
L.membersAllCombatRoles = "Tutti i ruoli"
L.membersRecipeSearch = "Cerca ricetta"
L.profileAutomaticRole = "Ruolo automatico"
L.membersProfessionOption = "Professione: %s"
L.membersClassOption = "Classe: %s"
L.membersRankOption = "Grado: %s"
L.membersLevelRange = "Livello da/a"
L.membersInvalidLevels = "Usa livelli da 1 a 255, dal minore al maggiore."
L.membersPrevious = "Indietro"
L.membersNext = "Avanti"
L.membersPage = "%d / %d"
L.profileLevelShort = "Livello %s"
L.profileProfessionTitle = "Professioni"
L.profileNoProfessions = "Nessuna professione letta."
L.profileVacantHint = "Arriva automaticamente quando questo personaggio usa Viperium."
L.profileCharacterSettings = "Impostazioni del personaggio"
L.profileSummary = "Riepilogo"
L.profileInShort = "In breve"
L.profileFacts = {
    role = "Ruolo",
    talents = "Talenti",
    rank = "Grado in gilda",
    character = "Personaggio",
    logout = "Ultima uscita",
    updated = "Aggiornato",
}
L.profileClassLevel = "%s di livello %s"
L.profileOneRecipe = "1 ricetta"
L.profileManyRecipes = "%d ricette"
L.profileArtisan = "artigiano registrato"
L.profileTalents = "Talenti"
L.profileWeaponSkills = "Competenze nelle armi"
L.profileTalentGroup = "Talenti, configurazione %d"
L.profileTalentsEmpty = "Nessun talento letto."
L.profileTalentRankOnly = "Rango %d"
L.profileTalentID = "Talento n. %d"
L.profileWeaponSkill = "Competenza nelle armi · %d / %d"
L.profileTraining = "Magie e oro"
L.profileRecipes = "Ricette"
L.profileRecipeCount = "Ricette apprese: %d"
L.profileRecipeYield = "%s · ×%s"
L.profileRecipesPending = "Apri una tua professione in gioco per leggere le ricette."
L.profileCharacterIndependent = "Personaggio indipendente"
L.profileContact = "Scrivi"
L.profileInvite = "Invita"
L.profileCharacterMain = "Personaggio principale"
L.profileCharacterAlt = "Secondario di %s"
L.profileCharacterLinkUnavailable =
    "Non puoi collegarlo da qui: per cambiare il principale, entra con un secondario già collegato."
L.profileSkillProgress = "%d su %d"
L.profilePreviousReading = "%s (lettura precedente)"
L.profileEquipment = "Equipaggiamento del tuo personaggio"
L.profileSavedEquipment = "Equipaggiamento salvato su questo PC"
L.profileOpenEquipment = "Equipaggiamento"
L.profileItemID = "Oggetto n. %d"
L.profileEmptySlot = "Vuoto"
L.profileUnknown = "–"
L.profileWaiting = "Si riempie quando il personaggio entra in gioco con Viperium."
L.profileObserved = "Aggiornato %s"
L.profileReceivedEquipment = "Equipaggiamento ricevuto"

-- Traguardi della gilda, in Panoramica (GuildDiary.lua).
L.diary = {
    titles = {
        level = "{nome} è al 60",
        craft = "{nome}: {cosa} a 300",
        raid = "{cosa}: la prima volta della gilda",
    },
    greet = "Complimenti",
    -- Una a caso, in chat di gilda.
    greetings = {
        level = {
            "Complimenti per il 60, {nome}!",
            "{nome} al 60! Complimenti!",
            "60 raggiunto: gran lavoro, {nome}!",
            "Grande {nome}, ora si fa sul serio: complimenti per il 60!",
        },
        craft = {
            "Complimenti {nome}, {cosa} a 300!",
            "{cosa} a 300: gran lavoro, {nome}!",
            "Grande {nome}, {cosa} al massimo!",
            "{nome} ha portato {cosa} a 300. Complimenti!",
        },
        raid = {
            "Complimenti a tutti per {cosa}!",
            "{cosa} concluso per la prima volta: grande gilda!",
            "Gran lavoro a chi ha concluso {cosa}!",
            "Il primo {cosa} della gilda. Complimenti a tutti!",
        },
    },
    sent = "Complimenti mandati in chat di gilda.",
    notSent = "Complimenti non mandati: la chat di gilda non risponde.",
}

-- Quadro della gilda.
L.guildBoard = "Quadro della gilda"
L.boardTitle = "Quadro della gilda"
L.boardWho = "visibile a capogilda, vice e amministratore"
L.boardDays = "%d giorni"
L.boardActiveWeek = "attivi questa settimana"
L.boardActiveMonth = "attivi questo mese"
L.boardKnown = { "%d con Viperium", "%d con Viperium" }
L.boardRuns = { "dungeon concluso", "dungeon conclusi" }
L.boardTogether = "%d con almeno due gildani"
L.boardRaids = "raid della settimana"
L.boardRaidsDone = "raid conclusi"
L.boardRaidsReset = "il reset è %s"
L.boardRaidsPlanned = "conclusi su quelli in calendario"
L.boardRaidsMonth = "negli ultimi 30 giorni"
L.boardOrders = { "ordine consegnato", "ordini consegnati" }
L.boardOrdersOpen = "%d senza artigiano"
L.boardOrdersNone = "nessuno in attesa di un artigiano"
L.boardGear = "Equipaggiamento al 60"
L.boardGearHint = "Pezzi addosso, in borsa e in banca · misurati %d su %d"
L.boardGearNone = "Nessun gildano è ancora al 60."
L.boardGearHeads = { "Gildano", "Ruolo", "Da migliorare molto", "% bis", "Aggiornato" }
L.boardGearMuchShort = "Da migliorare"
L.boardGearAll = "Tutti (%d)"
L.boardGearFew = "Solo i primi"
L.boardGapOwn = "Il suo pezzo migliore"
L.boardGapBest = "Bis pre-raid"
L.boardHeld = { worn = "addosso", bags = "in borsa", bank = "in banca" }
L.boardProfile = "Apri il profilo"
L.boardUnknownTitle = "Non misurati: %s"
L.boardUnknown = {
    profile = "%s (profilo non ancora ricevuto)",
    old = "%s (profilo di oltre 14 giorni fa)",
    pvp = "%s (build PvP)",
    build = "%s (talenti non ancora ricevuti)",
}
L.boardMore = "e altri %d"
L.boardUnder = "Sotto il 60"
L.boardUnderHint = "Posti vuoti e pezzi di circa 10 livelli fa"
L.boardUnderNone = "Nessun profilo ricevuto per ora."
L.boardUnderHeads = { "Gildano", "Livello", "Vuoti", "Vecchi", "Pre-raid presi" }
L.boardHelp = "Come aiutare chi è al 60"
L.boardHelpHint = "Dove si prendono i pezzi che mancano a più gildani"
L.boardPieces = { "%d pezzo", "%d pezzi" }
L.boardFor = { "per %d gildano", "per %d gildani" }
L.boardPlan = "Crea evento"
L.boardArtisans = "Artigiani"
L.boardRoles = "Ruoli per fascia"
L.boardRoleHeads = { "Livelli", "Tank", "Healer", "DPS" }
L.boardUpTo = "fino a %d"
L.boardBand = "%d–%d"
L.boardCrafts = "Professioni"
L.boardCraftOne = "uno solo a %d"
L.boardCraftMany = "%d a %d"
L.boardCraftBest = "%s, a %d"
L.boardCraftNone = "nessuno"
L.boardMoves = {
    title = "Entrate e uscite",
    came = "Entrati: %d",
    left = "Usciti: %d",
    joined = "ingresso %s",
    gone = "uscita %s",
    since = { "in gilda da un giorno", "in gilda da %d giorni" },
    today = "in gilda da oggi",
    stay = { "un giorno in gilda", "%d giorni in gilda" },
    brief = "meno di un giorno in gilda",
    away = "non c’è più",
    none = "Nessuno è entrato e nessuno è uscito.",
    from = "Il conto parte %s: di prima non si sa.",
    stayed = "Dei nuovi, quanti sono rimasti: %d su %d (entrati da almeno 30 giorni).",
}
L.boardWatch = "Da tenere d’occhio"
L.boardQuiet = "Niente da segnalare."
L.boardSquad = "Squadra per %s"
L.boardSquadCount = "In media %d%% del bis pre-raid"
L.boardWaiting = "%d ordini senza artigiano"
L.boardWaitingOne = "Un ordine senza artigiano"
L.boardWaitingNote = "in attesa da più di %d giorni"
L.boardAway = "non entra da %d giorni"
L.boardAlone = "nessun dungeon con un gildano da almeno %d giorni"

-- Announcements.
L.announcementNew = "Nuovo annuncio"
L.announcementPublish = "Salva annuncio"
L.announcementWithdraw = "Ritira annuncio"
L.announcementHours = "ore (1–168)"
L.announcementEmpty = "Nessun annuncio attivo."
L.announcementEmptyHint = "Qui compaiono i messaggi degli ufficiali, finché non scadono."
L.announcementEdit = "Modifica"
L.announcementEditTitle = "Modifica annuncio"
L.announcementCancel = "Annulla"
L.announcementDuration = "Durata"
L.announcementActive = "%d attivi"
L.announcementActiveOne = "1 attivo"
L.announcementDays = "tra %d giorni"
L.announcementOneDay = "tra un giorno"
L.announcementHoursLeft = "tra %d ore"
L.announcementOneHour = "tra un’ora"
L.announcementSoon = "entro un’ora"
L.announcementOnline = "in gioco"
L.announcementDates = "%s · scade %s"
L.announcementSaved = "Annuncio salvato: arriverà ai gildani online."
L.announcementRemoved = "Annuncio ritirato: la modifica arriverà ai gildani online."
L.announcementDenied = "Il tuo grado non consente questa modifica."
L.announcementInvalid = "Controlla il testo e imposta una durata da 1 a 168 ore."
L.announcementConflict = "Qualcuno ha modificato l’annuncio nel frattempo. Selezionalo di nuovo."
L.announcementLimit = "Hai raggiunto il numero massimo di annunci."

-- Discord and the links of the guild.
L.discordSideTitle = "Chi c’è su Discord"
L.discordChannel = "%s · %d"
L.discordOthers = "Online, fuori dai canali vocali"
L.discordWhen = "%d online · aggiornato %s"
L.discordNobody = "Nessuno è su Discord in questo momento."
L.discordEmpty = "Nessun elenco da Discord."
L.discordEmptyHint = "Arriva dall’app Viperium per PC: basta che l’abbia uno dei membri online."
L.discordOwnName = "Il tuo nome su Discord: %s"
L.discordNameNone = "Non sei ancora riconosciuto su Discord"
L.discordNameHint =
    "Apri l’app Viperium per PC e premi «Accedi con Discord». Vale per tutti i tuoi personaggi."
L.discordNameApp = "Dal tuo accesso con Discord nell’app. Vale per tutti i tuoi personaggi."
L.discordNameAppTaken = "Nell’app sei «%s», ma in gilda è già il nome di %s."
L.discordInVoice = "In vocale"
L.guildLinkNames = { D = "Discord", T = "Telegram" }
L.guildLinkTitles = { D = "Discord della gilda", T = "Telegram della gilda" }
L.guildLinkExamples = { D = "https://discord.gg/…", T = "https://t.me/…" }
L.guildLinkAbout = "Copialo e incollalo nel browser."
L.guildLinkCopy = "Copia il link"
L.guildLinkWrite = "Inserisci il link"
L.guildLinkNone = "nessun link"
L.guildLinkUses = {
    D = "Voce durante dungeon e raid.",
    T = "Messaggi quando non sei in gioco.",
}
L.guildLinkMissing = "Finché manca, i membri non lo vedono."
L.guildLinkHint = "Premi Ctrl+C, poi incolla il link nel browser con Ctrl+V."
L.guildLinkCopied = "Copiato: incollalo nel browser con Ctrl+V."
L.guildLinkEditHint = "Incolla qui il link d’invito. Lascialo vuoto per togliere il pulsante ai membri."
L.guildLinkSave = "Salva per la gilda"
L.guildLinkChange = "Cambia link"
L.guildLinkClose = "Chiudi"
L.guildLinkSaved = "Link salvato: arriva ai membri online con te."
L.guildLinkRemoved = "Link tolto: il pulsante sparisce ai membri online con te."
L.guildLinkInvalid = "Non è un link d’invito valido per questo canale."
L.guildLinkDenied = "Solo l’amministratore dell’addon può cambiare questo link."
L.discordAnswers = "Risposte da Discord"
L.discordConfirm = "Su Discord hai risposto «%s»: confermalo qui a fianco."

-- Administration: ranks, permissions, versions.
L.adminCheckingRoster = "Verifica del roster in corso…"
L.adminRole = "Amministratore"
L.adminPermissions = "Permessi per grado"
L.adminRoleColumn = "Ruolo"
L.adminRankColumn = "Grado nativo"
L.adminLeaderRank = "Capo della gilda"
L.adminCapShort = {
    publishAnnouncement = "Annunci",
    createEvent = "Eventi",
    createRestrictedEvent = "Gare",
    manageOwnEvent = "Propri",
    moderatePublic = "Modera",
}
L.adminVersions = "Versioni"
L.adminFloor = "Versione minima"
L.adminInstalled = "Tu usi"
L.adminRaiseFloor = "Alza alla tua versione"
L.policySources = {
    administrator = "amministratore",
    defaults = "predefiniti",
}
L.rankNames = { "Signore", "Vicario", "Capitano", "Cavaliere", "Armigero", "Novizio" }
L.rankMappingAutomatic = "Mappatura automatica dal roster."
L.rankMappingSaved = "Mappatura salvata dall'amministratore."
L.rankMappingUnavailable = "Mappatura automatica in attesa: servono sei gradi nel roster."
L.capDiagnostics = "Diagnostica gilda"
L.capAnnouncements = "Annunci"
L.capCreateEvents = "Eventi ordinari"
L.capRestrictedEvents = "Gare e tornei"
L.capManageOwn = "Gestione propri eventi"
L.capModerate = "Eventi altrui e moderazione"
L.policySaved = "Modifica dei permessi registrata."
L.policyRacesReserved = "Gare e tornei danno punti e Scaglie: li organizzano solo Signore e Vicario."
L.policyInvalid = "Modifica non valida per il roster o per i permessi correnti."
L.adminScaglie = "Scaglie"
L.adminScaglieEarned = "Si vincono con"
L.adminScaglieEarnedValue = "tornei e gare"
L.adminScagliePrizes = "Chi fissa i premi"
L.adminScagliePrizesValue = "l’organizzatore"
L.adminScaglieShop = "Bottega"
L.adminScaglieShopValue = "Non ancora attiva"
L.adminScaglieRecent = "Ultimi premi"
L.adminScaglieNone = "Nessun premio assegnato"
L.adminScaglieAward = "%s · %s · %s"
