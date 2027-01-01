local _, addon = ...
local L = addon.L

-- The words of who writes without a keyboard: the sentences ready to be sent
-- (Phrases.lua) and the board of the letters (Letters.lua). {place}, {role} and
-- {item} are filled in by the page; a sentence with an empty one is left out.
L.phrases = {
    -- To who looks for company.
    group = {
        "Ciao! Per {place} vengo come {role}.",
        "Arrivo tra 10 minuti, mi aspettate?",
        "A che ora si parte?",
        "C'è ancora posto?",
        "Mi inviti?",
        "Questa volta non riesco, grazie.",
    },
    -- To who answered one's own search.
    host = {
        "Ciao! Ti invito per {place}.",
        "Partiamo tra 10 minuti.",
        "Che ruolo fai?",
        "Ci vediamo all'entrata.",
        "Siamo al completo, alla prossima!",
    },
    -- The artisan to who ordered, and the other way round.
    make = {
        "Ciao! Posso farti {item}.",
        "È pronto, te lo mando per posta.",
        "Ci vediamo a Orgrimmar?",
        "Mi mancano ancora dei materiali.",
        "Lo faccio più tardi, va bene?",
    },
    order = {
        "Ciao! Hai novità su {item}?",
        "Ho già i materiali.",
        "Ti mando i materiali per posta.",
        "Ci vediamo a Orgrimmar?",
        "Con calma, non ho fretta.",
        "Grazie!",
    },
    help = {
        "Ho già i materiali.",
        "I materiali li porti tu?",
        "Te lo mando per posta.",
        "Ci vediamo a Orgrimmar?",
    },
    offer = {
        "Ciao! {item} è ancora disponibile?",
        "Mi interessa, quando ci sei?",
        "Ci vediamo a Orgrimmar?",
        "Me lo mandi per posta?",
        "Grazie!",
    },
    notice = {
        "Ciao! Ho letto il tuo annuncio, mi interessa.",
        "Quando hai un momento?",
        "Ci sono anch'io.",
        "Questa volta non riesco, grazie.",
    },
    recruit = {
        "Ciao! Siamo una gilda italiana, ti interessa?",
        "Ti va di entrare in gilda? Ti invito io.",
        "Se hai domande chiedi pure.",
        "Nessun problema, buon gioco!",
    },
    -- To the whisper of somebody.
    reply = {
        "Sì, arrivo.",
        "Va bene!",
        "Ora non posso, ti scrivo dopo.",
        "Sono in un dungeon, ci sentiamo dopo.",
        "Mi inviti?",
        "Ti invito io.",
        "Dove sei?",
        "No, grazie.",
        "Grazie!",
    },
    profile = {
        "Ciao! Hai un momento?",
        "Facciamo un dungeon?",
        "Facciamo qualche missione insieme?",
        "Ti invito nel gruppo.",
        "Grazie!",
    },
}
-- What the message is about, under the name.
L.phrasesAbout = {
    group = "Cerca compagni per {place}",
    host = "Cerca compagni per {place}",
    make = "Ordine: {item}",
    order = "Ordine: {item}",
    offer = "{item}",
    notice = "Il suo annuncio",
}

-- What Viperium shows over the game, with the joystick (GamepadBoards.lua).
L.gamepadBoards = {
    answer = "Rispondi",
    choose = "Scegli",
    later = "Non ora",
    more = "Dettagli",
    less = "Meno",
    options = "Opzioni avvisi",
    move = "Sposta",
    moving = "Muovi",
    stay = "Lascia qui",
    before = "Tappa prima",
    after = "Tappa dopo",
    whisper = "Ti hanno scritto",
    sticks = "Tieni premute le due levette: %s",
}

-- What the buttons do (GamepadLesson.lua), in the order of its columns.
L.gamepadLesson = {
    title = "I tasti, uguali in ogni pagina",
    share = "Basta anche Share, a sinistra del touchpad.",
    done = "Ho capito",
    left = {
        { "Sposta la scelta", "anche con la levetta sinistra" },
        { "Apre o conferma" },
        { "Indietro di un passo" },
        { "Il pulsante d'oro", "l'azione principale della pagina" },
        { "Altro", "tutto ciò che non si vede" },
    },
    right = {
        { "Capitolo prima, capitolo dopo" },
        { "Quello prima, quello dopo", "il boss, il dungeon, il gildano" },
        { "Scorre la pagina" },
        { "La ruota" },
        { "Torna al gioco", "poi riprendi da dove eri" },
    },
    openers = {
        { "Apre la ruota", "Mentre giochi: da lì vai in ogni pagina." },
        { "Passa a Viperium", "L'avviso che aspetta, o la finestra dov'era." },
    },
}

-- Under the code to frame with the phone (LinkWindow.lua).
L.guildLinkFrame = "Inquadra il codice con il telefono per entrare."

L.letters = {
    title = "Scrivi",
    level = "Livello %d",
    add = "Aggiungi %s",
    take = "Usa la parola",
    erase = "Cancella",
    space = "Spazio",
    done = "Fatto",
    put = "Metti",
    remove = "Togli",
    write = "Scrivi altro…",
    -- Notes ready for a field: more than one can be chosen.
    orderNotes = { "Con calma.", "Mi serve presto.", "Scrivimi prima di iniziare." },
    eventNotes = {
        "Portate pozioni e cibo.",
        "Puntuali.",
        "Va bene anche chi non l'ha mai fatto.",
        "Ci si trova all'entrata.",
    },
    found = "Risultati",
    start = "Forse cerchi",
    hint = "Accese le lettere che portano a qualcosa: la croce salta le altre.",
    -- Suggested while a text is written, after the names.
    common = {
        "adesso",
        "allora",
        "anche",
        "ancora",
        "arrivo",
        "aspetta",
        "boss",
        "buonasera",
        "capito",
        "cerco",
        "chiave",
        "ciao",
        "come",
        "cosa",
        "domani",
        "dopo",
        "dove",
        "dungeon",
        "equipaggiamento",
        "evento",
        "fatto",
        "gilda",
        "grazie",
        "gruppo",
        "healer",
        "insieme",
        "inventario",
        "invito",
        "livello",
        "materiali",
        "messaggio",
        "minuti",
        "missione",
        "momento",
        "oggi",
        "oppure",
        "perché",
        "perfetto",
        "posso",
        "posta",
        "pozioni",
        "prego",
        "prima",
        "pronto",
        "quando",
        "quanto",
        "questa",
        "questo",
        "raid",
        "ricetta",
        "scusa",
        "sera",
        "sono",
        "stasera",
        "subito",
        "tank",
        "tempo",
        "tutti",
        "vengo",
        "volentieri",
    },
}
