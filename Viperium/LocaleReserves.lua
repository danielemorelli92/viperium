local _, addon = ...
-- Soft reserve and hard reserve of a raid. "Riserva" is already the answer of
-- who sits on the bench: here one says "prenota" and "prenotato".
local L = addon.L

L.noticeReserves = "Scegli la tua soft reserve"

L.reserves = {
    tabs = { detail = "Evento", reserves = "Soft reserve", rules = "Regole" },
    mine = "Le tue soft reserve",
    of = "Soft reserve di %s",
    back = "Torna alle tue",
    help = "Se il pezzo esce, lo tira solo chi l’ha prenotato.",
    -- When it closes.
    closesAt = "Si chiude %s",
    closesByHand = "Chiude chi organizza",
    closed = "Prenotazioni chiuse",
    -- The own places.
    free = "Scegli un pezzo qui sotto",
    freeClosed = "Nessun pezzo scelto",
    only = "Solo tu",
    onlyOther = "Nessun altro",
    also = "Lo vuole anche %s",
    alsoMany = "Lo vogliono anche %s",
    alsoCount = "Altri che lo vogliono: %d",
    state = {
        hard = "Lo tiene la gilda: scegline un altro",
        extra = "In più: togline uno",
        kind = "Questo non si prenota: scegline un altro",
        gone = "In questo raid non esce",
    },
    book = "Prenota",
    drop = "Togli",
    -- The loot.
    filters = { best = "Migliori per me", all = "Tutto il bottino", taken = "Prenotati" },
    piece = "Pezzo",
    who = "Chi lo vuole",
    open = "Libero",
    notBooked = "Non si prenota",
    one = "1 prenotazione",
    many = "%d prenotazioni",
    hard = "Hard reserve",
    bis = "BIS",
    gain = "%s per te",
    loading = "Caricamento…",
    empty = {
        best = "Qui non esce niente che ti migliori: guarda «Tutto il bottino».",
        all = "Il bottino di questo raid non è ancora noto.",
        taken = "Nessuno ha ancora prenotato.",
    },
    -- Who has chosen.
    chosen = "Chi ha scelto",
    chosenCount = "%d su %d",
    picked = "ha scelto",
    waits = "manca",
    nobody = "Ancora nessun iscritto.",
    byLeader = "Scelto da chi organizza",
    chooseFor = "Clic per scegliere al suo posto.",
    -- Why one cannot choose.
    noRaid = "Chi organizza deve ancora scegliere il raid.",
    noRaidLeader = "Scegli il raid in «Regole» per aprire le prenotazioni.",
    noSoft = "Questo raid è senza soft reserve.",
    notIn = "Per prenotare rispondi «Ci sono» o «Riserva» all’evento.",
    -- The rules.
    rules = "Regole",
    raid = "Raid",
    count = "Soft reserve a testa",
    advised = "Consigliate per questo raid: %d",
    pickRaid = "Prima scegli il raid",
    shown = "Le scelte si vedono",
    shownChoices = { "Subito", "Alla chiusura" },
    closing = "Si chiudono",
    closingChoices = { "15 minuti prima", "A mano" },
    closeNow = "Chiudi ora",
    reopen = "Riapri",
    closeTitle = "Chiudere le prenotazioni?",
    closeText = "La lista di adesso vale per tutti. Dopo puoi cambiarla solo tu.",
    hardTitle = "Hard reserve",
    hardHelp = "Facoltative: pezzi che la gilda tiene, anche per una persona precisa. Tutti le vedono prima di iscriversi.",
    hardAdd = "Aggiungi un pezzo",
    reason = "A chi va",
    keptFor = "Per %s",
    pieceFor = "%s (per %s)",
    toPerson = "A una persona…",
    toPersonTitle = "A chi va il pezzo",
    toOutsider = "Non è in gilda: scrivi il nome come si vede nel gruppo",
    reasons = { O = "Organizzatore", L = "Ufficiali", T = "Tank", H = "Healer", B = "Banca" },
    reasonLines = {
        O = "Lo assegna chi organizza",
        L = "Lo assegnano gli ufficiali",
        T = "Per un Tank",
        H = "Per un healer",
        B = "Va nella banca di gilda",
    },
    people = "Prima di partire",
    allChosen = "Hanno scelto tutti.",
    missing = "Mancano: %s",
    missingOne = "Manca: %s",
    contested = "Pezzi voluti da più persone: %d",
    chooseOther = "Scegli per un altro",
    chooseOtherHelp = "Per chi non ha Viperium, non può collegarsi o non è in gilda. Per un esterno scrivi il nome come si vede nel gruppo.",
    outsider = "Non è in gilda",
    outsiderAdd = "Non è in gilda: scegli al suo posto",
    -- On the page of the event.
    line = "Soft reserve: %d a testa.",
    lineOwn = "Soft reserve: %d a testa, ne hai scelte %d.",
    lineHard = "Hard reserve: %s.",
    -- On the item.
    bookedBy = "Prenotato da",
    booked = "Prenotazioni",
    tooltipRaid = "%s, %s",
}

-- The rows before a raid, under the answer.
L.raidReady = {
    title = "Prima del raid",
    access = "Livello e accesso",
    enter = "Puoi entrare",
    level = "Serve il livello %d",
    amulet = "Drakefire Amulet",
    steps = "%s: %d passi su %d",
    noAmulet = "%s: non in borsa",
    inBank = "%s: è in banca, portalo con te",
    week = "La tua settimana",
    weekBusy = "%s con un altro gruppo, fino a %s",
    unknown = "Apri le borse: cerco %s",
    reserves = "Soft reserve",
    chosen = "%d di %d · %s",
    closes = "fino a %s",
    closed = "chiuse",
    byHand = "chiude chi organizza",
    afterAnswer = "dopo la risposta",
    ifComing = "con «Ci sono» o «Riserva»",
    pieces = "Pezzi pre-raid",
    count = "%d su %d",
    fights = "Strategie",
    fightsAbout = "il tuo ruolo, boss per boss",
    see = "Vedi",
    choose = "Scegli",
    change = "Cambia",
    read = "Leggi",
    -- On Panoramica.
    waiting = "Scegli le soft reserve per %s",
    waitingOne = "Scegli la soft reserve per %s",
    untilHour = "%s · fino alle %s",
    untilDay = "%s · fino a %s",
}

L.reservesSaved = "Salvato."
L.reservesClosedNow = "Prenotazioni chiuse. La lista è stata mandata a tutti."
L.reservesNoRaid = L.reserves.noRaid
L.reservesNone = L.reserves.noSoft
L.reservesClosed = "Le prenotazioni sono chiuse: può cambiarle solo chi organizza."
L.reservesNotIn = L.reserves.notIn
L.reservesFull = "Hai già scelto tutto: togli un pezzo per prenderne un altro."
L.reservesKind = "Si prenotano solo equipaggiamento, ricette, oggetti missione e libri di classe."
L.reservesHard = "Questo pezzo lo tiene la gilda."
L.reservesHardLimit = "Al massimo 12 hard reserve."
L.reservesTaken = "Le prenotazioni sono chiuse e qualcuno ha già questo pezzo."
L.reservesNoRaidLeader = L.reserves.noRaidLeader

-- The choice of the administrator, in Amministrazione.
L.adminRaid = "Raid"
L.adminAllLoot = "Soft reserve su tutto il bottino"
L.adminAllLootHelp = {
    [false] = "Si prenotano equipaggiamento, ricette, oggetti missione, libri di classe e la borsa di Onyxia. Vale subito, anche per le liste già chiuse.",
    [true] = "Si prenota tutto, anche cavalcature, giocattoli e collezioni. Vale subito, anche per le liste già chiuse.",
}
L.adminAllLootSaved = "Salvato. Vale per tutta la gilda."

-- What a raid evening was, once it has been: CalendarReportView.lua.
L.raidReport = {
    tab = "Resoconto",
    hours = "%s · dalle %s alle %s",
    hour = "%s · %s",
    fallen = "%d boss su %d",
    together = "%d presenti, %d della gilda",
    allGuild = "%d presenti",
    bosses = "Boss",
    tries = "tentativi",
    many = "%d tentativi",
    standing = "non ucciso",
    untried = "non provato",
    legend = "Un quadrato è un tentativo: pieno se il boss è caduto.",
    present = "Presenti",
    guild = { "1 gildano", "%d gildani" },
    outside = { "1 esterno", "%d esterni" },
    absent = {
        "Aveva risposto «Ci sono», assente: %s",
        "Avevano risposto «Ci sono», assenti: %s",
    },
    loot = "Bottino",
    pieces = { "1 pezzo", "%d pezzi" },
    nextTime = "La prossima volta",
    again = "Da rivedere: %s",
    strategy = "Strategia",
    -- With the joystick.
    at = "ucciso alle %s",
    atOnce = "ucciso alle %s, al primo tentativo",
    atLast = "ucciso alle %s, al tentativo %d",
    failed = { "non ucciso, 1 tentativo", "non ucciso, %d tentativi" },
}

-- What one has along before a raid: RaidCheck.lua.
L.raidCheck = {
    bags = "Nelle borse",
    drinks = { "1 pozione o elisir", "%d tra pozioni ed elisir" },
    food = { "1 cibo con bonus", "%d cibi con bonus" },
    repairs = "Riparazioni",
    repairsText = "pezzo più consumato: %d%%",
    brokenText = { "un pezzo è rotto", "%d pezzi sono rotti" },
    see = "Vedi",
    -- What somebody lacks, in a list.
    worn = "riparazioni %d%%",
    broken = "un pezzo rotto",
    noDrinks = "nessuna pozione",
    noFood = "nessun cibo",
    count = { "%d su %d ha tutto", "%d su %d hanno tutto" },
    silent = { "di uno non si sa", "di %d non si sa" },
    notice = "%s: %s",
}
