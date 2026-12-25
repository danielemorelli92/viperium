local _, addon = ...
-- The Druid guide. Sources in REFERENCES.md, "Class guides"; the texts are
-- ours. Format of a build:
-- - `id`: the model of Equipaggiamento (its weights give the statistics).
-- - `about`, `rules`: the first page. `spells` = { spell, action, advice }.
-- - `layouts`: talents, { name, text } for a talent string or { name, order }
--   for one point a level; `below` is the level under which it comes first.
--   `why` = { spell, reason }.
-- - `statNotes`: what to know about a statistic, by stat.
-- - `rotation`: the animation (ClassGuide.timeline) and `priority`, the list
--   in words: { spell, when, from = level }.
-- - `play`: { title, lines, draw } parts, for groups and alone.
-- - `kit`: { item, when }. `mistakes`: lines.
local spells = {
    rake = 9904,
    rip = 9896,
    bite = 31018,
    shred = 9830,
    shifting = 1322605,
    fire = 9907,
    lacerate = 1235827,
    primal = 1238070,
    maul = 9881,
    swipe = 9908,
    roar = 9898,
    bark = 22812,
    wrath = 9912,
    starfire = 25298,
    moonfire = 9835,
    swarm = 24977,
    hurricane = 17402,
    regrowth = 9858,
    rejuvenation = 25299,
    swiftmend = 18562,
    wild = 408120,
    swiftness = 17116,
}
-- For a client that does not answer: normally the names are the client's.
local names = {
    [spells.rake] = "Rake",
    [spells.rip] = "Rip",
    [spells.bite] = "Ferocious Bite",
    [spells.shred] = "Shred",
    [spells.shifting] = "Shifting Power",
    [spells.fire] = "Faerie Fire",
    [spells.lacerate] = "Lacerate",
    [spells.primal] = "Primal Bite",
    [spells.maul] = "Maul",
    [spells.swipe] = "Swipe",
    [spells.roar] = "Demoralizing Roar",
    [spells.bark] = "Barkskin",
    [spells.wrath] = "Wrath",
    [spells.starfire] = "Starfire",
    [spells.moonfire] = "Moonfire",
    [spells.swarm] = "Insect Swarm",
    [spells.hurricane] = "Hurricane",
    [spells.regrowth] = "Regrowth",
    [spells.rejuvenation] = "Rejuvenation",
    [spells.swiftmend] = "Swiftmend",
    [spells.wild] = "Wild Growth",
    [spells.swiftness] = "Nature’s Swiftness",
}

-- Cat and Bear in one talent layout.
local hybrid = { "Gatto e Orso insieme", text = "050012-50230302123110125011-055" }

-- The enemy looks left: the fight as seen from above.
local behind = {
    height = 170,
    shapes = {
        { "cone", 0.33, 0.5, 170, 120, "danger", true },
        { "cone", 0.665, 0.5, 170, 120, "safe" },
    },
    tokens = {
        { "tank", 0.25, 0.5 },
        { "kill", 0.5, 0.5, text = "Nemico", color = "danger" },
        { "melee", 0.7, 0.5, text = "Tu" },
    },
}
local turned = {
    height = 190,
    shapes = {
        { "cone", 0.33, 0.5, 170, 120, "danger", true },
        { "arrow", 0.42, 0.22, 34, 34, "gold", true },
    },
    tokens = {
        { "tank", 0.28, 0.5, text = "Tu" },
        { "kill", 0.5, 0.5, text = "Nemico", color = "danger" },
        { "melee", 0.66, 0.5 },
        { "healer", 0.86, 0.26 },
        { "ranged", 0.86, 0.72 },
    },
}

local cat = {
    id = "feralCat",
    about = "Attacchi in mischia da dietro. Tieni due sanguinamenti sul nemico e spendi l’energia senza sprecarne. Ogni colpo su chi sanguina fa il 15% di danni in più.",
    rules = {
        "Rip e Rake sempre attivi: con Rend and Tear aumentano tutti gli altri colpi.",
        "Resta alle spalle del nemico: Shred funziona solo da lì e il nemico non può parare.",
        "Non arrivare mai a 100 di energia: quella in più è persa.",
    },
    spells = {
        { spells.shred, "Il colpo principale", "Costruisce i punti combo. Solo da dietro." },
        { spells.rake, "Sanguinamento", "9 secondi. Rimettilo quando finisce, non prima." },
        { spells.rip, "Mossa finale", "12 secondi di sanguinamento. A 5 punti combo." },
        {
            spells.bite,
            "Mossa finale",
            "Per i punti combo che avanzano, con Rip già attivo e molta energia.",
        },
        { spells.shifting, "Energia", "Trasforma mana in 40 di energia, ogni 8 secondi.", from = 40 },
    },
    layouts = {
        {
            "Mentre sali",
            below = 60,
            order = {
                { 17056, 5 },
                { 17002, 2 },
                { 16947, 3 },
                { 1238122, 1 },
                { 16942, 2 },
                { 16966, 2 },
                { 1328613, 1 },
                { 16972, 3 },
                { 16958, 1 },
                { 17007, 1 },
                { 1223242, 2 },
                { 16958, 1 },
                { 16966, 1 },
                { 1223246, 5 },
                { 1322605, 1 },
                { 17003, 5 },
                { 17069, 5 },
                { 1223081, 5 },
                { 1223082, 2 },
                { 16998, 2 },
                { 16934, 1 },
            },
        },
        { "Al 60", text = "050021-53200032123012125001-055" },
        hybrid,
    },
    why = {
        { 1223246, "15% di danni in più su chi sanguina. È il cuore della build." },
        { 16966, "Shred costa 18 di energia in meno. Senza, conviene Claw." },
        { 16958, "Ogni critico che dà punti combo ne dà uno in più." },
        { 1328613, "Ferocious Bite usa l’energia in più per fare male, ma te la lascia." },
        { 1322605, "40 di energia in più ogni 8 secondi, finché hai mana." },
        { 16819, "4% di precisione. Se il tuo equipaggiamento arriva già all’8%, sposta i punti." },
    },
    statNotes = {
        hit = "Nei dungeon del tuo livello ne basta meno: l’8% serve contro i boss delle incursioni.",
        expertise = "Toglie le schivate del nemico. Da dietro le parate non esistono.",
        weaponDps = "In Forever il danno dell’arma conta anche in forma di Gatto: guardalo per primo.",
    },
    rotation = {
        resource = "energy",
        start = 100,
        rate = 10,
        gcd = 1,
        points = { maximum = 5, name = "combo" },
        track = { "rip", "rake", "fire" },
        spells = {
            fire = { spells.fire, lasts = 40 },
            rake = { spells.rake, cost = 35, points = 1, lasts = 9 },
            shred = { spells.shred, cost = 42, points = 1 },
            rip = { spells.rip, cost = 30, lasts = 12, finish = true },
            bite = { spells.bite, cost = 35, finish = true },
            shifting = { spells.shifting, gain = 40, cooldown = 8 },
        },
        steps = {
            { "fire", "Prima Faerie Fire: toglie armatura e non costa energia." },
            { "rake", "Rake subito: da ora ogni colpo fa il 15% in più." },
            { "shred", "Shred da dietro per i punti combo.", crit = true },
            { "shifting", "Energia bassa: Shifting Power ne ridà 40." },
            { "shred", "Ancora Shred: un altro punto combo." },
            { "shred", "Arriva a 5 punti combo…" },
            { "rip", "…e metti Rip. Adesso i due sanguinamenti sono attivi." },
            {
                "shred",
                "Omen of Clarity: un colpo gratis. Usalo per Shred, il più caro.",
                free = true,
                crit = true,
            },
            {
                "rake",
                "Rake è finito: rimettilo. Mai prima, sprecheresti quello che resta.",
                after = "rake",
                crit = true,
            },
            { "shifting", "Di nuovo Shifting Power: è pronto e hai poca energia." },
            {
                "bite",
                "Rip dura ancora 5 secondi: aspetta 75 di energia e usa Ferocious Bite. Con 5 punti combo ne bastano 70.",
                pool = 75,
            },
            { "shred", "E si ricomincia: punti combo per il prossimo Rip.", crit = true },
        },
    },
    priority = {
        { spells.fire, "Se nessun altro la tiene sul nemico." },
        {
            spells.bite,
            "Se Rip dura almeno altri 4 secondi: con 5 punti combo e 70 di energia, o con 4 punti e 75.",
        },
        { spells.shifting, "Con 55 di energia o meno, appena è pronto.", from = 40 },
        { spells.shred, "Se è scattato Omen of Clarity: è gratis." },
        { spells.rip, "Se manca, con 5 punti combo. Vanno bene anche 4, piuttosto che lasciarlo cadere." },
        { spells.rake, "Se manca. Mai sopra uno ancora attivo." },
        { spells.shred, "Per tutto il resto dell’energia. Se non puoi stare dietro, usa Claw." },
    },
    play = {
        {
            "Dove stare",
            draw = behind,
            "Alle spalle, mai davanti: davanti arrivano i colpi ad area e il nemico può parare.",
            "Aspetta 2 o 3 secondi prima di colpire forte: il tank deve prendere la minaccia.",
        },
        {
            "Contro più nemici",
            "Il Gatto non ha attacchi ad area: metti Rake su ognuno, poi Shred su quello principale.",
            "Finisci i punti combo prima di cambiare bersaglio: restano sul nemico su cui li hai fatti.",
            "Rip sul nemico che vivrà più a lungo.",
            "Con la build Gatto e Orso, su gruppi grandi passa a Orso e usa Swipe.",
        },
        {
            "Da solo",
            "Avvicinati con Prowl e apri con Ravage da dietro, oppure con Pounce per stordire.",
            "Poi Rake e Claw: da solo il nemico ti guarda sempre. Usa Shred quando è stordito.",
            "Rip solo se il nemico vive almeno altri 8 secondi. Altrimenti Ferocious Bite.",
            "Tieni Thorns e Mark of the Wild. Se va male, passa a Orso.",
        },
    },
    kit = {
        { 13452, "Agilità e critico, i valori migliori per il Gatto. In incursione." },
        { 12643, "Per mazze e bastoni: il danno dell’arma conta anche in forma." },
        { 13444, "Il mana diventa energia con Shifting Power. Nei boss lunghi." },
        { 12662, "Altro mana, in cambio di vita. Avvisa il curatore." },
        { 8345, "Dà 5 di energia in più a ogni Shifting Power." },
    },
    mistakes = {
        "Stare davanti al nemico.",
        "Lasciar cadere Rip per aspettare il quinto punto combo: a 4 fa quasi lo stesso danno.",
        "Rimettere Rake quando è ancora attivo.",
        "Usare Shifting Power con più di 55 di energia: una parte va persa.",
        "Cambiare bersaglio con punti combo da spendere.",
        "Aprire con Feral Charge: interrompe Prowl e perdi Ravage.",
    },
}

local bear = {
    id = "feralBear",
    about = "Il tank con più vita e armatura. Tieni la minaccia con Primal Bite e Lacerate e scarichi la rabbia in più con Maul.",
    rules = {
        "Primal Bite ogni volta che è pronto: è il tuo colpo più forte.",
        "5 Lacerate sul nemico, e non lasciarli mai cadere.",
        "Tieni sempre 20 di rabbia per il prossimo Primal Bite, prima di usare Maul.",
    },
    spells = {
        { spells.primal, "Minaccia", "Ogni 6 secondi. Viene prima di tutto.", from = 40 },
        {
            spells.lacerate,
            "Minaccia",
            "Sanguinamento che si somma fino a 5 volte. Dura 15 secondi.",
            from = 25,
        },
        { spells.maul, "Rabbia in più", "Rinforza il prossimo attacco automatico. Sopra i 35 di rabbia." },
        { spells.swipe, "Più nemici", "Colpisce fino a 3 nemici vicini." },
        {
            spells.bark,
            "Difesa",
            "20% di danni fisici in meno per 15 secondi. Ora si usa anche da Orso.",
            from = 44,
        },
    },
    layouts = {
        { "Solo Orso", text = "-50230332123110125511-055" },
        hybrid,
    },
    why = {
        { 407995, "Il colpo che fa più minaccia, ogni 6 secondi." },
        { 1328617, "Minaccia continua, e tiene attivo il 15% di Rend and Tear." },
        { 417051, "10% di schivata in più, e ogni schivata dà rabbia." },
        { 16929, "Molta armatura in più, anche dalla Difesa." },
        { 17003, "20% di Tempra in più in forma di Orso." },
        { 16947, "Swipe fa il 30% in più: serve soprattutto nei dungeon." },
    },
    statNotes = {
        hit = "Un Primal Bite mancato è minaccia persa.",
        expertise = "Toglie schivate e parate. Un nemico che para attacca prima.",
        armor = "Un punto vale poco, ma gli oggetti ne danno centinaia e la forma di Orso la moltiplica.",
        weaponDps = "In Forever il danno dell’arma conta anche in forma di Orso.",
    },
    rotation = {
        resource = "rage",
        start = 30,
        rate = 9,
        gcd = 1.5,
        track = { "lacerate", "roar", "fire" },
        spells = {
            fire = { spells.fire, lasts = 40 },
            primal = { spells.primal, cost = 15, cooldown = 6 },
            roar = { spells.roar, cost = 10, lasts = 30 },
            lacerate = { spells.lacerate, cost = 12, lasts = 15, stacks = 5 },
            maul = { spells.maul, cost = 10, instant = true },
        },
        steps = {
            { "fire", "Hai già usato Enrage: parti con della rabbia. Faerie Fire da lontano per attirare." },
            { "primal", "Primal Bite appena arriva: è la minaccia più grande." },
            { "lacerate", "Comincia a sommare Lacerate." },
            { "roar", "Demoralizing Roar: il nemico picchia meno forte." },
            { "lacerate", "Il secondo Lacerate, mentre Primal Bite torna pronto." },
            { "primal", "Primal Bite è pronto: passa davanti a tutto." },
            { "lacerate", "Il terzo: ogni Lacerate in più fa salire danni e minaccia." },
            { "maul", "Rabbia sopra 35: Maul, senza perdere tempo.", pool = 36 },
            { "lacerate", "Il quarto. Maul è già partito con l’attacco automatico." },
            { "primal", "Di nuovo Primal Bite, appena torna pronto." },
            { "lacerate", "5 Lacerate. Da qui basta rinnovarli prima dei 15 secondi." },
            { "maul", "Ancora rabbia in più: Maul.", pool = 36 },
            { "lacerate", "Lacerate resta a 5 e i 15 secondi ripartono." },
            { "primal", "Ricomincia: Primal Bite, Lacerate, Maul con la rabbia che avanza." },
        },
    },
    priority = {
        { spells.lacerate, "Se ne hai 5 e mancano 3 secondi o meno: rinnovali.", from = 25 },
        { spells.fire, "Se il nemico non ha già un effetto che toglie armatura." },
        { spells.primal, "Appena è pronto.", from = 40 },
        { spells.roar, "Se nessuno riduce già la potenza d’attacco del nemico." },
        { spells.lacerate, "Fino a 5, poi come riempitivo.", from = 25 },
        { spells.maul, "Con più di 35 di rabbia. Contro gruppi numerosi, più di 50." },
    },
    play = {
        {
            "Come tenere il nemico",
            draw = turned,
            "Girato di spalle al gruppo: i colpi ad area prendono solo te.",
            "Prima di partire: Enrage e Maul in coda, poi Faerie Fire o Feral Charge.",
            "Usa Enrage prima del contatto: finché dura toglie armatura.",
        },
        {
            "Contro più nemici",
            "Due nemici: Lacerate su tutti e due, passando dall’uno all’altro.",
            "Tre o più: Demoralizing Roar, poi Swipe. Ne colpisce 3, quindi cambia bersaglio fra uno e l’altro.",
            "Primal Bite su quello che sta per scapparti.",
            "Growl e Challenging Roar solo per chi corre verso il curatore.",
        },
        {
            "Restare vivo",
            "Barkskin presto e spesso: torna dopo un minuto, non conservarlo per un’emergenza.",
            "Frenzied Regeneration trasforma la rabbia in vita: usala mentre arrivano danni, non all’ultimo.",
            "Non lasciare la forma per Rebirth o Innervate mentre il boss attacca te.",
        },
    },
    kit = {
        { 13455, "2000 di armatura per 2 minuti. Contro i boss che picchiano forte." },
        { 13442, "Rabbia e Forza per l’inizio dello scontro." },
        { 13446, "Per le emergenze. Tutte le pozioni hanno la stessa attesa: scegline una." },
        { 13452, "Agilità: schivata, armatura e critico." },
        { 12643, "Per mazze e bastoni: più minaccia." },
    },
    mistakes = {
        "Spendere la rabbia in Maul e non averne per Primal Bite.",
        "Lasciar cadere 5 Lacerate e ricominciare da zero.",
        "Restare a 100 di rabbia.",
        "Tenere Barkskin per un momento che non arriva mai.",
        "Usare Growl su un nemico che ti sta già attaccando.",
    },
}

local balance = {
    id = "druidBalance",
    about = "Incantesimi da lontano. Tieni due effetti nel tempo sul nemico, poi alterni: Wrath carica Eclipse, Starfire la consuma.",
    rules = {
        "Moonfire e Insect Swarm sempre attivi.",
        "Starfire solo con Eclipse: senza, è troppo lento.",
        "Un Wrath, due Starfire: ogni Wrath prepara i due Starfire dopo.",
    },
    spells = {
        { spells.wrath, "Prepara", "Ogni Wrath dà 2 cariche di Eclipse, fino a 4." },
        { spells.starfire, "Il colpo forte", "Con Eclipse si lancia mezzo secondo prima." },
        { spells.moonfire, "Effetto nel tempo", "15 secondi con Nature’s Splendor." },
        { spells.swarm, "Effetto nel tempo", "14 secondi. Il nemico manca anche più spesso.", from = 25 },
        { spells.hurricane, "Più nemici", "Da 5 nemici in su. Costa molto mana.", from = 40 },
    },
    layouts = { { "Al 60", text = "5532220115001321--5553" } },
    why = {
        { 408248, "Più critici con Wrath e Starfire più rapido: è la base della rotazione." },
        { 24858, "10% di danni in più, e Omen of Clarity scatta il doppio." },
        { 16909, "I critici fanno il doppio del danno in più." },
        { 16814, "Wrath e Starfire più rapidi di mezzo secondo, Wrath a metà mana." },
        { 16819, "4% di precisione e più distanza." },
        { 17106, "Metà del mana continua a tornare mentre lanci." },
    },
    statNotes = {
        hit = "Contro i boss delle incursioni gli incantesimi ne chiedono il doppio della mischia.",
        haste = "Accorcia Wrath e Starfire, che sono quasi tutto quello che lanci.",
        intellect = "Conta poco per i danni. Serve soprattutto ad avere più mana.",
    },
    rotation = {
        gcd = 1.5,
        points = { maximum = 4, name = "eclipse" },
        track = { "moonfire", "swarm" },
        spells = {
            wrath = { spells.wrath, cast = 1.5, points = 2 },
            starfire = { spells.starfire, cast = 3, fast = 2.5, points = -1 },
            moonfire = { spells.moonfire, lasts = 15 },
            swarm = { spells.swarm, lasts = 14 },
        },
        steps = {
            { "wrath", "Lancia Wrath poco prima dell’inizio: arriva insieme al tank." },
            { "moonfire", "Moonfire e Insect Swarm: lavorano mentre lanci il resto." },
            { "swarm", "Poi Insect Swarm: il nemico manca anche più spesso." },
            { "starfire", "Hai Eclipse: Starfire, più rapido." },
            { "starfire", "Il secondo Starfire usa l’ultima carica." },
            { "wrath", "Niente Eclipse: un Wrath ne dà altre due." },
            { "starfire", "Primo Starfire con Eclipse." },
            { "starfire", "Secondo Starfire: la carica è finita." },
            { "moonfire", "Moonfire è finito: rimettilo subito.", after = "moonfire" },
            { "swarm", "È finito anche Insect Swarm: rimetti anche questo.", after = "swarm" },
            { "wrath", "E si ricomincia: un Wrath, due Starfire." },
            { "starfire", "Primo Starfire con Eclipse." },
            { "starfire", "Secondo Starfire, poi di nuovo Wrath." },
        },
    },
    priority = {
        { spells.moonfire, "Se manca sul nemico." },
        { spells.swarm, "Se manca sul nemico.", from = 25 },
        { spells.starfire, "Se hai almeno una carica di Eclipse." },
        { spells.wrath, "Altrimenti. Non a cariche piene: quelle nuove andrebbero perse." },
    },
    play = {
        {
            "Contro più nemici",
            "Da 2 a 4: Moonfire e Insect Swarm su tutti, poi la rotazione normale sul principale.",
            "Da 5 in su: Hurricane. Stai lontano, attira facilmente la minaccia.",
        },
        {
            "Se il mana finisce",
            "Usa Wrath e lancia Starfire solo quando Omen of Clarity lo rende gratis: circa 10% di danni in meno.",
            "Innervate su di te solo se nessun curatore ne ha bisogno.",
        },
        {
            "In movimento",
            "Muovendoti puoi lanciare solo Moonfire e Insect Swarm: usa quei momenti per rinnovarli.",
            "Per una distanza lunga passa a Gatto e usa Dash.",
        },
    },
    kit = {
        { 13512, "Molta potenza magica per 2 ore. In incursione." },
        { 13454, "Potenza magica, meno cara della fiasca." },
        { 13444, "Appena puoi recuperarla tutta, nei boss lunghi." },
        { 12662, "Altro mana, in cambio di vita." },
    },
    mistakes = {
        "Lanciare Starfire senza Eclipse.",
        "Lanciare Wrath con le cariche piene.",
        "Rinnovare Moonfire o Insect Swarm prima che finiscano.",
        "Usare Hurricane su pochi nemici: finisci il mana.",
    },
}

local restoration = {
    id = "druidRestoration",
    about = "Cure che durano nel tempo, lanciate prima che servano. Non c’è una rotazione fissa: scegli in base a chi prende danni.",
    rules = {
        "Rejuvenation e Regrowth sempre attivi sul tank.",
        "Lascia finire le cure nel tempo: alla fine Bloom cura ancora.",
        "Il mana è la tua vera barra della vita: non curare chi è già pieno.",
    },
    spells = {
        {
            spells.regrowth,
            "La cura principale",
            "Cura subito e poi per 27 secondi con Nature’s Splendor.",
        },
        { spells.rejuvenation, "Cura nel tempo", "Istantanea: su chi prende danni continui." },
        {
            spells.swiftmend,
            "Emergenza",
            "Cura subito chi ha già Rejuvenation o Regrowth. Ogni 15 secondi.",
            from = 25,
        },
        { spells.wild, "Tutto il gruppo", "Costa molto: meglio con Omen of Clarity.", from = 40 },
        {
            spells.swiftness,
            "Emergenza",
            "La cura dopo è istantanea: Healing Touch o Wild Growth.",
            from = 30,
        },
    },
    layouts = { { "Al 60", text = "05102201--5553005123113051" } },
    why = {
        { 17106, "Metà del mana continua a tornare mentre curi." },
        { 1328621, "Quando Rejuvenation o Regrowth finiscono, curano ancora quanto il tuo Spirito." },
        { 17074, "50% di critico in più su Regrowth." },
        { 1223083, "Le cure nel tempo durano di più." },
        { 17104, "10% di cure in più su tutto." },
        { 408120, "La cura per tutto il gruppo." },
    },
    statNotes = {
        spirit = "Fa tornare il mana e rende più forte Bloom.",
        crit = "In Forever anche le cure nel tempo possono essere critiche.",
        haste = "Accorcia i lanci, ma non aggiunge cure a quelle nel tempo.",
        intellect = "Più mana. Meglio dello Spirito se sei spesso a corto negli scontri brevi.",
    },
    rotation = {
        gcd = 1.5,
        track = { "regrowth", "rejuvenation" },
        spells = {
            regrowth = { spells.regrowth, cast = 2, lasts = 27 },
            rejuvenation = { spells.rejuvenation, lasts = 15 },
            swiftmend = { spells.swiftmend, cooldown = 15 },
            wild = { spells.wild, cast = 2.5, cooldown = 6 },
            wrath = { spells.wrath, cast = 1.5 },
        },
        steps = {
            { "rejuvenation", "Rejuvenation sul tank prima che arrivino i danni." },
            { "regrowth", "Il tank ha preso colpi: Regrowth cura subito e continua." },
            { "wrath", "Nessuno in pericolo: Wrath costa poco e può far scattare Omen of Clarity." },
            { "wild", "Omen of Clarity e gruppo ferito: Wild Growth gratis.", free = true },
            { "swiftmend", "Colpo forte sul tank: Swiftmend è istantaneo e non consuma le cure attive." },
            { "wrath", "Il gruppo sta bene: ancora Wrath, senza curare chi è già pieno." },
            { "wrath", "Lascia lavorare le cure nel tempo: non rinnovarle in anticipo." },
            {
                "rejuvenation",
                "Rejuvenation è finita e Bloom ha curato: adesso rimettila. Regrowth invece dura ancora.",
                after = "rejuvenation",
            },
        },
    },
    priority = {
        { spells.swiftmend, "Se qualcuno scende in fretta e ha già una cura nel tempo.", from = 25 },
        { spells.regrowth, "Sul tank sempre, sugli altri se hanno perso molta vita." },
        { spells.rejuvenation, "Sul tank sempre, e su chi sta per prendere danni continui." },
        { spells.wild, "Se tutto il gruppo è ferito, meglio con Omen of Clarity.", from = 40 },
        { spells.swarm, "Sul boss: lo fa mancare più spesso.", from = 25 },
        { spells.wrath, "Nei momenti tranquilli, per cercare Omen of Clarity." },
    },
    play = {
        {
            "Non finire il mana",
            "Dopo ogni incantesimo il mana torna piano per 5 secondi: raggruppa le cure, poi fermati.",
            "Tieni sulla barra anche un grado più basso di Regrowth, per i danni piccoli.",
            "Innervate su di te a metà mana, non quando è finito.",
            "Con Omen of Clarity lancia Regrowth al grado massimo o Wild Growth.",
        },
        {
            "Quando va male",
            "Nature’s Swiftness e Healing Touch: una cura grande e istantanea.",
            "Tranquility cura il gruppo, ma devi restare fermo fino alla fine.",
            "Rebirth riporta in vita durante lo scontro: prima tank e curatori.",
        },
        {
            "Mentre sali",
            "Da solo i danni sono pochi: conviene salire da Gatto e curare solo nei dungeon.",
        },
    },
    kit = {
        { 13444, "Appena puoi recuperarla tutta." },
        { 12662, "Altro mana, in cambio di vita: non quando il gruppo prende danni." },
        { 13511, "Molto più mana. Per gli scontri lunghi in incursione." },
    },
    mistakes = {
        "Rinnovare le cure nel tempo prima che finiscano: perdi Bloom.",
        "Curare chi è già pieno.",
        "Usare Healing Touch come cura normale: costa troppo.",
        "Lanciare Wild Growth ogni volta che è pronto, anche con un solo ferito.",
        "Cominciare Tranquility se poi devi muoverti.",
    },
}

addon.ClassGuide.add(
    11,
    { cover = "RepCenarion", names = names, builds = { cat, bear, balance, restoration } }
)
