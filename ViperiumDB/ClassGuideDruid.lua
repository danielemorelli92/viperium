local _, addon = ...
-- The Druid guide: normal play. ClassGuideDruidPvp.lua has the builds against
-- players. Sources in REFERENCES.md, "Class guides"; the texts are ours.
-- Format of a build:
-- - `id`; `mode` ("pve" or "pvp"); `name`; `icon`, the spell that shows it.
-- - `model`: the build of Equipaggiamento whose weights give the statistics;
--   `below`: the build is meant for characters under this level. Without a
--   model `suits` names the one it resembles and `stats` lists them by hand,
--   { stat, reason }, with `caps`: in the order of PvpWeights, which scores
--   the items under the same `id`. `also`: a second model it serves at 60.
-- - `stands`: the token of the player in the drawings, when not the drawing's own.
-- - `about`, `flow`: the build in a picture, { spell or spells, caption }.
-- - `rules`: { spell, title, text }. `spells`: { spell, chip, advice }.
-- - `ladder`: what comes at each level, { level, spell }.
-- - `layouts`: talents, { name, text } for a talent string or { name, order }
--   for one point a level. `why` = { spell, reason }.
-- - `statNotes`: what to know about a statistic, by stat.
-- - `rotations`: { name, rotation }: the animations (ClassGuide.timeline).
--   A step with `phase` starts a phase of the fight.
-- - `priority`: the list in words: { spell, when, from = level }.
-- - `play`: { title, lines, draw or flow }; `draw` names a scene and `icons`
--   gives its abilities (ClassGuide.scene).
-- - `versus` (pvp): { class, what to do }, for each class.
-- - `kit`: { item, when }. `mistakes`: { spell, wrong, instead }.
if not addon.ClassGuideContent.wanted(11) then
    return
end
local spells = {
    rake = 9904,
    rip = 9896,
    bite = 31018,
    shred = 9830,
    claw = 9850,
    ravage = 9867,
    pounce = 9827,
    shifting = 1322605,
    fire = 9907,
    prowl = 9913,
    dash = 9821,
    cat = 768,
    bearForm = 5487,
    direBear = 9634,
    travel = 783,
    moonkin = 24858,
    lacerate = 1235827,
    primal = 1238070,
    maul = 9881,
    swipe = 9908,
    roar = 9898,
    growl = 6795,
    bash = 8983,
    bark = 22812,
    frenzied = 22842,
    enrage = 5229,
    charge = 16979,
    wrath = 9912,
    starfire = 25298,
    moonfire = 9835,
    swarm = 24977,
    hurricane = 17402,
    roots = 9853,
    grasp = 17329,
    hibernate = 18658,
    innervate = 29166,
    regrowth = 9858,
    rejuvenation = 25299,
    touch = 25297,
    swiftmend = 18562,
    wild = 1238215,
    swiftness = 17116,
    tranquility = 9863,
    rebirth = 20748,
    thorns = 9910,
    mark = 9885,
    poison = 2893,
    curse = 2782,
}
-- For a client that does not answer: normally the names are the client's.
local names = {
    [spells.rake] = "Rake",
    [spells.rip] = "Rip",
    [spells.bite] = "Ferocious Bite",
    [spells.shred] = "Shred",
    [spells.claw] = "Claw",
    [spells.ravage] = "Ravage",
    [spells.pounce] = "Pounce",
    [spells.shifting] = "Shifting Power",
    [spells.fire] = "Faerie Fire",
    [spells.prowl] = "Prowl",
    [spells.dash] = "Dash",
    [spells.cat] = "Cat Form",
    [spells.bearForm] = "Bear Form",
    [spells.direBear] = "Dire Bear Form",
    [spells.travel] = "Travel Form",
    [spells.moonkin] = "Moonkin Form",
    [spells.lacerate] = "Lacerate",
    [spells.primal] = "Primal Bite",
    [spells.maul] = "Maul",
    [spells.swipe] = "Swipe",
    [spells.roar] = "Demoralizing Roar",
    [spells.growl] = "Growl",
    [spells.bash] = "Bash",
    [spells.bark] = "Barkskin",
    [spells.frenzied] = "Frenzied Regeneration",
    [spells.enrage] = "Enrage",
    [spells.charge] = "Feral Charge",
    [spells.wrath] = "Wrath",
    [spells.starfire] = "Starfire",
    [spells.moonfire] = "Moonfire",
    [spells.swarm] = "Insect Swarm",
    [spells.hurricane] = "Hurricane",
    [spells.roots] = "Entangling Roots",
    [spells.grasp] = "Nature’s Grasp",
    [spells.hibernate] = "Hibernate",
    [spells.innervate] = "Innervate",
    [spells.regrowth] = "Regrowth",
    [spells.rejuvenation] = "Rejuvenation",
    [spells.touch] = "Healing Touch",
    [spells.swiftmend] = "Swiftmend",
    [spells.wild] = "Wild Growth",
    [spells.swiftness] = "Nature’s Swiftness",
    [spells.tranquility] = "Tranquility",
    [spells.rebirth] = "Rebirth",
    [spells.thorns] = "Thorns",
    [spells.mark] = "Mark of the Wild",
    [spells.poison] = "Abolish Poison",
    [spells.curse] = "Remove Curse",
}

local catRotation = {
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
        {
            "fire",
            "Prima Faerie Fire: toglie {armatura|Armor} e non costa {energia|Energy}.",
            phase = "Apertura",
        },
        { "rake", "Rake subito: da ora ogni colpo fa il 15% in più." },
        { "shred", "Shred da dietro per i punti combo.", phase = "Punti combo", crit = true },
        { "shifting", "{Energia|Energy} bassa: Shifting Power ne ridà 40." },
        { "shred", "Ancora Shred: un altro punto combo." },
        { "shred", "Arriva a 5 punti combo…" },
        { "rip", "…e metti Rip. Adesso i due sanguinamenti sono attivi.", phase = "Rip" },
        {
            "shred",
            "Omen of Clarity: un colpo gratis. Usalo per Shred, il più caro.",
            free = true,
            crit = true,
        },
        {
            "rake",
            "Rake è finito: rimettilo. Mai prima, sprecheresti quello che resta.",
            phase = "Mantieni",
            after = "rake",
            crit = true,
        },
        { "shifting", "Di nuovo Shifting Power: è pronto e hai poca {energia|Energy}." },
        {
            "bite",
            "Rip dura ancora 5 secondi: aspetta 75 di {energia|Energy} e usa Ferocious Bite. Con 5 punti combo ne bastano 70.",
            phase = "Ferocious Bite",
            pool = 75,
        },
        { "shred", "E si ricomincia: punti combo per il prossimo Rip.", crit = true },
    },
}
local bearRotation = {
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
        {
            "fire",
            "Hai già usato Enrage: parti con della {rabbia|Rage}. Faerie Fire da lontano per attirare.",
            phase = "Apertura",
        },
        { "primal", "Primal Bite appena arriva: è il colpo con più minaccia." },
        { "lacerate", "Comincia a sommare Lacerate.", phase = "Primi Lacerate" },
        { "roar", "Demoralizing Roar: il nemico picchia meno forte." },
        { "lacerate", "Il secondo Lacerate, mentre Primal Bite torna pronto." },
        { "primal", "Primal Bite è pronto: passa davanti a tutto.", phase = "Fino a 5" },
        { "lacerate", "Il terzo: ogni Lacerate in più fa salire danni e minaccia." },
        { "maul", "{Rabbia|Rage} sopra 35: Maul, senza perdere tempo.", pool = 36 },
        { "lacerate", "Il quarto. Maul è già partito con l’attacco automatico." },
        { "primal", "Di nuovo Primal Bite, appena torna pronto." },
        { "lacerate", "5 Lacerate. Da qui non farli cadere: durano 15 secondi.", phase = "Mantieni" },
        { "maul", "Ancora {rabbia|Rage} in più: Maul.", pool = 36 },
        { "lacerate", "Lacerate resta a 5 e i 15 secondi ripartono." },
        { "primal", "Ricomincia: Primal Bite, Lacerate, Maul con la {rabbia|Rage} che avanza." },
    },
}
-- Three enemies or more, for the Bear.
local packRotation = {
    resource = "rage",
    start = 25,
    rate = 11,
    gcd = 1.5,
    track = { "roar", "bark" },
    spells = {
        roar = { spells.roar, cost = 10, lasts = 30 },
        swipe = { spells.swipe, cost = 15 },
        primal = { spells.primal, cost = 15, cooldown = 6 },
        bark = { spells.bark, lasts = 15, instant = true, cooldown = 60 },
        maul = { spells.maul, cost = 10, instant = true },
    },
    steps = {
        { "roar", "Demoralizing Roar: picchiano tutti meno forte.", phase = "Raccogli" },
        { "swipe", "Swipe: tre nemici in un colpo solo." },
        { "bark", "Barkskin subito, quando sono tutti vivi e fanno più male.", phase = "Resisti" },
        { "swipe", "Cambia bersaglio e ancora Swipe: ognuno deve avere la tua minaccia." },
        { "primal", "Primal Bite su quello che sta scappando verso il gruppo.", phase = "Tieni tutti" },
        { "swipe", "Torna a Swipe." },
        { "swipe", "Swipe è il riempitivo finché sono almeno tre." },
        { "maul", "{Rabbia|Rage} sopra 50: aggiungi Maul.", pool = 50, phase = "{Rabbia|Rage} in più" },
        { "primal", "Primal Bite di nuovo pronto: ricomincia da qui." },
    },
}
local soloRotation = {
    resource = "energy",
    start = 100,
    rate = 10,
    gcd = 1,
    points = { maximum = 5, name = "combo" },
    track = { "rake", "fire" },
    spells = {
        ravage = { spells.ravage, cost = 60, points = 1 },
        fire = { spells.fire, lasts = 40 },
        rake = { spells.rake, cost = 40, points = 1, lasts = 9 },
        claw = { spells.claw, cost = 45, points = 1 },
        shifting = { spells.shifting, gain = 40, cooldown = 8 },
        bite = { spells.bite, cost = 35, finish = true },
        rejuvenation = { spells.rejuvenation },
    },
    steps = {
        { "ravage", "Nascosto con Prowl, da dietro. Prima del livello 32 usa Shred.", phase = "Sorpresa" },
        { "fire", "Il nemico si gira. Faerie Fire non costa {energia|Energy}.", phase = "Sanguina" },
        { "rake", "Rake: danno mentre l’{energia|Energy} torna." },
        { "shifting", "Dal livello 40, con poca {energia|Energy}: Shifting Power." },
        { "claw", "Ora ti guarda: Claw funziona anche davanti.", phase = "Punti combo", crit = true },
        { "claw", "Ancora Claw fino a 4 o 5 punti combo." },
        {
            "bite",
            "Ferocious Bite per finirlo. Rip dura troppo per un nemico solo.",
            phase = "Finisci",
            pool = 50,
        },
        { "rejuvenation", "Fuori forma, Rejuvenation: ti curi mentre vai dal prossimo.", phase = "Riparti" },
    },
}

-- The Cat of the mixed build has no Shredding Attacks: Claw builds the points.
local hybridRotation = {
    resource = "energy",
    start = 100,
    rate = 10,
    gcd = 1,
    points = { maximum = 5, name = "combo" },
    track = { "rip", "rake", "fire" },
    spells = {
        fire = { spells.fire, lasts = 40 },
        rake = { spells.rake, cost = 35, points = 1, lasts = 9 },
        claw = { spells.claw, cost = 40, points = 1 },
        rip = { spells.rip, cost = 30, lasts = 12, finish = true },
        bite = { spells.bite, cost = 35, finish = true },
        shifting = { spells.shifting, gain = 40, cooldown = 8 },
    },
    steps = {
        { "fire", "Prima Faerie Fire: non costa {energia|Energy}.", phase = "Apertura" },
        { "rake", "Rake: da ora ogni colpo fa il 15% in più." },
        { "claw", "Claw per i punti combo.", phase = "Punti combo" },
        { "shifting", "{Energia|Energy} bassa: Shifting Power." },
        { "claw", "Ancora Claw." },
        { "claw", "Quattro punti: ne manca uno." },
        { "claw", "Cinque punti combo." },
        { "rip", "Rip: i due sanguinamenti lavorano insieme.", phase = "Rip" },
        { "rake", "Rake è finito: rimettilo.", after = "rake", phase = "Mantieni" },
        { "shifting", "Shifting Power è di nuovo pronto." },
        { "claw", "E si ricomincia: punti combo per il prossimo Rip." },
    },
}

local balanceRotation = {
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
        { "wrath", "Lancia Wrath poco prima dell’inizio: arriva insieme al tank.", phase = "Apertura" },
        { "moonfire", "Moonfire e Insect Swarm: lavorano mentre lanci il resto." },
        { "swarm", "Poi Insect Swarm: il nemico manca anche più spesso." },
        { "starfire", "Hai Eclipse: Starfire, più rapido.", phase = "Eclipse" },
        { "starfire", "Il secondo Starfire usa l’ultima carica." },
        { "wrath", "Niente Eclipse: un Wrath ne dà altre due." },
        { "starfire", "Primo Starfire con Eclipse." },
        { "starfire", "Secondo Starfire: la carica è finita." },
        { "moonfire", "Moonfire è finito: rimettilo subito.", phase = "Rinnova", after = "moonfire" },
        { "swarm", "È finito anche Insect Swarm: rimetti anche questo.", after = "swarm" },
        { "wrath", "E si ricomincia: un Wrath, due Starfire.", phase = "Ricomincia" },
        { "starfire", "Primo Starfire con Eclipse." },
        { "starfire", "Secondo Starfire, poi di nuovo Wrath." },
    },
}
local restorationRotation = {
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
        { "rejuvenation", "Rejuvenation sul tank prima che arrivino i danni.", phase = "Prima dei danni" },
        { "regrowth", "Il tank ha preso colpi: Regrowth cura subito e continua." },
        {
            "wrath",
            "Nessuno in pericolo: Wrath costa poco e può far scattare Omen of Clarity.",
            phase = "Momento calmo",
        },
        {
            "wild",
            "Omen of Clarity e gruppo ferito: Wild Growth gratis.",
            phase = "Danni a tutti",
            free = true,
        },
        {
            "swiftmend",
            "Colpo forte sul tank: Swiftmend è istantaneo e non consuma le cure attive.",
            phase = "Emergenza",
        },
        { "wrath", "Il gruppo sta bene: ancora Wrath, senza curare chi è già pieno.", phase = "Respira" },
        { "wrath", "Lascia lavorare le cure nel tempo: non rinnovarle in anticipo." },
        {
            "rejuvenation",
            "Rejuvenation è finita e Bloom ha curato: adesso rimettila. Regrowth invece dura ancora.",
            after = "rejuvenation",
        },
    },
}

local leveling = {
    id = "druidLeveling",
    mode = "pve",
    name = "Per salire",
    icon = spells.prowl,
    model = "feralCat",
    below = 60,
    about = "Da solo, dal 10 al 60. Il {Gatto|Cat} uccide in fretta, si nasconde e si cura fra un nemico e l’altro.",
    flow = {
        { spells.prowl, "Nasconditi" },
        { spells.ravage, "Colpisci da dietro" },
        { spells.rake, "Fai sanguinare" },
        { spells.claw, "Punti combo" },
        { spells.bite, "Finisci" },
    },
    rules = {
        {
            spells.cat,
            "Arma nuova, sempre",
            "Il suo danno conta anche in forma: è l’oggetto che cambia di più.",
        },
        { spells.prowl, "Un nemico alla volta", "Con Prowl scegli chi attaccare e salti gli altri." },
        {
            spells.rejuvenation,
            "Curati camminando",
            "Rejuvenation e via: il mana torna mentre sei in forma.",
        },
    },
    ladder = {
        { 10, spells.bearForm },
        { 14, spells.bash },
        { 18, spells.fire },
        { 20, spells.cat },
        { 24, spells.rake },
        { 26, spells.dash },
        { 30, spells.travel },
        { 32, spells.ravage },
        { 36, spells.pounce },
        { 40, spells.shifting },
        { 44, spells.bark },
    },
    layouts = {
        {
            "Un punto alla volta",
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
    },
    why = {
        { 17056, "Cambi forma e hai già {rabbia|Rage} o {energia|Energy}: niente attese." },
        { 17002, "Più veloce in {Forma Felina|Cat Form}: meno strada a vuoto." },
        { 1328613, "Ferocious Bite usa l’{energia|Energy} in più per fare male, ma te la lascia." },
        { 1223246, "15% di danni in più su chi sanguina." },
        { 1322605, "Al livello 40: 40 di {energia|Energy} ogni 8 secondi." },
    },
    statNotes = {
        weaponDps = "Cambia arma appena ne trovi una con più danni al secondo. La velocità non conta.",
        hit = "Contro nemici del tuo livello ne basta poco: non cercarlo mentre sali.",
        agility = "Danni, {critico|Crit} e {schivata|Dodge} insieme.",
    },
    rotations = { { "Un nemico", soloRotation } },
    priority = {
        { spells.ravage, "Da nascosto, alle spalle.", from = 32 },
        { spells.fire, "Appena ti vede: è gratis.", from = 18 },
        { spells.rake, "Se manca.", from = 24 },
        { spells.shifting, "Sotto 50 di {energia|Energy}, se ti resta mana per curarti.", from = 40 },
        { spells.bite, "Con 4 o 5 punti combo, o prima se basta a ucciderlo.", from = 24 },
        { spells.claw, "Per tutto il resto. Shred se riesci a stare dietro." },
    },
    play = {
        {
            "Il primo colpo",
            draw = "stealth",
            "Arriva da dietro con Prowl. Ravage fa più danni, Pounce stordisce.",
        },
        {
            "Se arrivano in tre",
            draw = "swipe",
            "Passa a {Orso|Bear}: Demoralizing Roar, poi Swipe. Barkskin se scendi troppo.",
        },
        {
            "Per scappare",
            flow = {
                { spells.grasp, "Blocca chi ti colpisce" },
                { spells.dash, "Corri" },
                { spells.travel, "Allontanati" },
                { spells.regrowth, "Curati" },
            },
        },
    },
    kit = {
        { 8345, "Dal livello 40: 5 di {energia|Energy} in più a ogni Shifting Power." },
        { 7676, "{Energia|Energy} subito. Si beve anche in forma." },
        { 211527, "Esperienza a riposo ovunque. Si ottiene con una serie di missioni: vedi Collezione." },
    },
    mistakes = {
        {
            spells.rip,
            "Rip su un nemico che muore in pochi secondi.",
            "Ferocious Bite: il danno arriva subito.",
        },
        { spells.shifting, "Shifting Power di continuo.", "Tieni il mana per una cura." },
        { spells.shred, "Girare intorno al nemico per usare Shred.", "Da solo ti guarda sempre: usa Claw." },
    },
}

local cat = {
    id = "feralCat",
    mode = "pve",
    name = "{Gatto|Cat}",
    icon = spells.cat,
    model = "feralCat",
    about = "Danni in mischia, da dietro. Due sanguinamenti sul nemico e l’{energia|Energy} spesa senza sprechi.",
    flow = {
        { { spells.rake, spells.rip }, "Sempre attivi" },
        { spells.shred, "Punti combo" },
        { spells.bite, "Quando avanzano" },
        { spells.shifting, "Altra {energia|Energy}" },
    },
    rules = {
        { spells.rip, "Rip e Rake sempre attivi", "Ogni altro colpo fa il 15% in più." },
        { spells.shred, "Resta alle spalle", "Shred funziona solo da lì e il nemico non para." },
        { spells.shifting, "Mai a 100 di {energia|Energy}", "Quella in più è persa." },
    },
    spells = {
        { spells.shred, "Il colpo principale", "Costruisce i punti combo. Solo da dietro." },
        { spells.rake, "Sanguinamento", "9 secondi. Rimettilo quando finisce, non prima." },
        { spells.rip, "Mossa finale", "12 secondi di sanguinamento. A 5 punti combo." },
        {
            spells.bite,
            "Mossa finale",
            "Per i punti combo che avanzano, con Rip già attivo e molta {energia|Energy}.",
        },
        {
            spells.shifting,
            "{Energia|Energy}",
            "Trasforma mana in 40 di {energia|Energy}, ogni 8 secondi.",
            from = 40,
        },
    },
    layouts = { { "Al 60", text = "050021-53200032123012125001-055" } },
    why = {
        { 1223246, "15% di danni in più su chi sanguina. È il cuore della build." },
        { 16966, "Shred costa 18 di {energia|Energy} in meno. Senza, conviene Claw." },
        { 16958, "Ogni {critico|Crit} che dà punti combo ne dà uno in più." },
        { 1328613, "Ferocious Bite usa l’{energia|Energy} in più per fare male, ma te la lascia." },
        { 1322605, "40 di {energia|Energy} in più ogni 8 secondi, finché hai mana." },
        { 16819, "4% di {impatto|Hit}. Se il tuo equipaggiamento arriva già all’8%, sposta i punti." },
    },
    statNotes = {
        hit = "Nei dungeon del tuo livello ne basta meno: l’8% serve contro i boss dei raid.",
        expertise = "Toglie {le schivate|i Dodge} del nemico. Da dietro {le parate|i Parry} non esistono.",
        weaponDps = "In Forever il danno dell’arma conta anche in {Forma Felina|Cat Form}: guardalo per primo.",
    },
    rotations = { { "Contro un boss", catRotation } },
    priority = {
        { spells.fire, "Se nessun altro la tiene sul nemico." },
        {
            spells.bite,
            "Se Rip dura almeno altri 4 secondi: con 5 punti combo e 70 di {energia|Energy}, o con 4 punti e 75.",
        },
        { spells.shifting, "Con 55 di {energia|Energy} o meno, appena è pronto.", from = 40 },
        { spells.shred, "Se è scattato Omen of Clarity: è gratis." },
        { spells.rip, "Se manca, con 5 punti combo. Vanno bene anche 4, piuttosto che lasciarlo cadere." },
        { spells.rake, "Se manca. Mai sopra uno ancora attivo." },
        { spells.shred, "Per tutto il resto dell’{energia|Energy}. Se non puoi stare dietro, usa Claw." },
    },
    play = {
        {
            "Dove stare",
            draw = "behind",
            "Alle spalle, mai davanti. Aspetta 2 o 3 secondi: il tank deve prendere la minaccia.",
        },
        {
            "Contro più nemici",
            draw = "rakeAll",
            "Rake su ognuno, Shred sul principale. Finisci i punti combo prima di cambiare bersaglio.",
        },
    },
    kit = {
        { 13452, "{Agilità|Agility} e {critico|Crit}, i valori migliori per il {Gatto|Cat}. In raid." },
        { 12643, "Per mazze e bastoni: il danno dell’arma conta anche in forma." },
        { 13444, "Il mana diventa {energia|Energy} con Shifting Power. Nei boss lunghi." },
        { 12662, "Altro mana, in cambio di vita. Avvisa l’healer." },
        { 8345, "Dà 5 di {energia|Energy} in più a ogni Shifting Power." },
    },
    mistakes = {
        {
            spells.shred,
            "Stare davanti al nemico.",
            "Alle spalle: niente {parate|Parry} e Shred disponibile.",
        },
        {
            spells.rip,
            "Lasciar cadere Rip per aspettare il quinto punto.",
            "Usalo a 4: fa quasi lo stesso danno.",
        },
        { spells.rake, "Rimettere Rake quando è ancora attivo.", "Aspetta che finisca." },
        {
            spells.shifting,
            "Shifting Power con più di 55 di {energia|Energy}.",
            "Prima un Shred, poi Shifting Power.",
        },
        { spells.charge, "Aprire con Feral Charge.", "Interrompe Prowl: avvicinati nascosto e usa Ravage." },
    },
}

local bear = {
    id = "feralBear",
    mode = "pve",
    name = "{Orso|Bear}",
    icon = spells.direBear,
    model = "feralBear",
    about = "Il tank con più vita e {armatura|Armor}. Tieni la minaccia su di te e proteggi il gruppo.",
    flow = {
        { spells.enrage, "{Rabbia|Rage} prima di partire" },
        { spells.primal, "Appena è pronto" },
        { spells.lacerate, "Fino a 5, poi ancora" },
        { spells.maul, "{Rabbia|Rage} in più" },
    },
    rules = {
        { spells.primal, "Primal Bite prima di tutto", "È il colpo che fa più minaccia, ogni 6 secondi." },
        {
            spells.lacerate,
            "5 Lacerate, sempre",
            "Poi continua a usarlo fra un Primal Bite e l’altro: nel totale è la minaccia più grande.",
        },
        { spells.maul, "Tieni 20 di {rabbia|Rage}", "Servono al prossimo Primal Bite. Il resto va in Maul." },
    },
    spells = {
        { spells.primal, "Minaccia", "Ogni 6 secondi. Viene prima di tutto.", from = 40 },
        {
            spells.lacerate,
            "Minaccia",
            "Sanguinamento che si somma fino a 5 volte: ognuno rinforza anche il colpo. Dura 15 secondi.",
            from = 25,
        },
        {
            spells.maul,
            "{Rabbia|Rage} in più",
            "Rinforza il prossimo attacco automatico. Sopra i 35 di {rabbia|Rage}.",
        },
        { spells.swipe, "Più nemici", "Colpisce fino a 3 nemici vicini." },
        {
            spells.bark,
            "Difesa",
            "20% di danni fisici in meno per 15 secondi. Ora si usa anche da {Orso|Bear}.",
            from = 44,
        },
    },
    layouts = {
        { "Raid", text = "050022-5023030212310112501-055" },
        { "Più difesa", text = "-50230332123110125511-055" },
    },
    why = {
        { 407995, "Il colpo che fa più minaccia, ogni 6 secondi." },
        { 1328617, "Minaccia continua, e tiene attivo il 15% di Rend and Tear." },
        { 16819, "Solo per Raid: 4% di {impatto|Hit}, meno colpi mancati." },
        {
            417051,
            "Solo per Più difesa: 10% di {schivata|Dodge} in più, e ogni {schivata|Dodge} dà {rabbia|Rage}.",
        },
        { 16929, "Molta {armatura|Armor} in più, anche dalla {Difesa|Defense}." },
        { 17003, "20% di {Tempra|Stamina} in più in {Forma d’Orso|Bear Form}." },
        { 16947, "Swipe fa il 30% in più: serve soprattutto nei dungeon." },
    },
    statNotes = {
        hit = "Un Primal Bite mancato è minaccia persa.",
        expertise = "Toglie {schivate e parate|Dodge e Parry}. Un nemico che para attacca prima.",
        stamina = "Ogni punto dà 15 di vita. In {Forma d’Orso|Bear Form} hai anche il 20% di {Tempra|Stamina} in più.",
        armor = "Un punto vale poco, ma gli oggetti ne danno centinaia e la {Forma d’Orso|Bear Form} la moltiplica.",
        weaponDps = "In Forever il danno dell’arma conta anche in {Forma d’Orso|Bear Form}.",
    },
    rotations = { { "Contro un boss", bearRotation }, { "Tre nemici o più", packRotation } },
    priority = {
        { spells.lacerate, "Se ne hai 5 e mancano 3 secondi o meno: rinnovali.", from = 25 },
        { spells.fire, "Se il nemico non ha già un effetto che toglie {armatura|Armor}." },
        { spells.primal, "Appena è pronto.", from = 40 },
        { spells.roar, "Se nessuno riduce già {la potenza d’attacco|l’Attack Power} del nemico." },
        { spells.lacerate, "Fino a 5, poi come riempitivo.", from = 25 },
        { spells.maul, "Con più di 35 di {rabbia|Rage}. Contro gruppi numerosi, più di 50." },
    },
    play = {
        {
            "Come tenere il nemico",
            draw = "turned",
            "Giralo di spalle al gruppo: i colpi ad area prendono solo te.",
        },
        {
            "Contro più nemici",
            draw = "swipe",
            "Swipe ne colpisce 3: cambia bersaglio fra uno e l’altro. Growl solo per chi corre dall’healer.",
        },
        {
            "Restare vivo",
            flow = {
                { spells.roar, "All’inizio" },
                { spells.bark, "Presto e spesso" },
                { spells.frenzied, "Mentre arrivano danni" },
                { 13446, "Per ultima", item = true },
            },
            "Non uscire dalla forma per Rebirth o Innervate mentre il boss attacca te.",
        },
    },
    kit = {
        { 13455, "2000 di {armatura|Armor} per 2 minuti. Contro i boss che picchiano forte." },
        { 13442, "{Rabbia|Rage} e {Forza|Strength} per l’inizio dello scontro." },
        { 13446, "Per le emergenze. Tutte le pozioni hanno la stessa attesa: scegline una." },
        { 13452, "{Agilità|Agility}: {schivata|Dodge}, {armatura|Armor} e {critico|Crit}." },
        { 12643, "Per mazze e bastoni: più minaccia." },
    },
    mistakes = {
        { spells.maul, "Spendere tutto in Maul.", "Lascia 20 di {rabbia|Rage} per Primal Bite." },
        { spells.lacerate, "Lasciar cadere 5 Lacerate.", "Rinnovali quando mancano 3 secondi." },
        { spells.bark, "Tenere Barkskin per dopo.", "Torna dopo un minuto: usalo presto." },
        { spells.growl, "Growl su chi ti attacca già.", "Solo su chi sta andando da un altro." },
    },
}

local hybrid = {
    id = "feralHybrid",
    mode = "pve",
    name = "{Gatto|Cat} e {Orso|Bear}",
    icon = spells.charge,
    model = "feralCat",
    about = "Una sola build per fare danni e per tenere i nemici nei dungeon. Cambi forma secondo il momento.",
    flow = {
        { spells.cat, "Boss, se c’è un tank" },
        { spells.direBear, "Gruppi, o se il tank cade" },
        { spells.regrowth, "Cura, fra uno scontro e l’altro" },
    },
    rules = {
        {
            spells.cat,
            "{Gatto|Cat} sul nemico singolo",
            "Rip, Rake e Claw o Shred come nella build da {Gatto|Cat}.",
        },
        { spells.swipe, "{Orso|Bear} su tre o più", "Swipe colpisce tutti e ti tiene in vita." },
        {
            spells.charge,
            "Due insiemi di oggetti",
            "{Agilità|Agility} e {critico|Crit} per il {Gatto|Cat}, {Tempra|Stamina} e {armatura|Armor} per {l’Orso|il Bear}.",
        },
    },
    spells = {
        { spells.claw, "Punti combo", "Senza Shredding Attacks conviene più di Shred." },
        { spells.rip, "Mossa finale", "A 5 punti combo, sul nemico che vive più a lungo." },
        { spells.primal, "Minaccia", "Da {Orso|Bear}, ogni 6 secondi.", from = 40 },
        { spells.swipe, "Più nemici", "Da {Orso|Bear}, su gruppi di tre o più." },
        { spells.charge, "Entrata", "Da {Orso|Bear} blocca e interrompe per 4 secondi." },
    },
    layouts = { { "Al 60", text = "050012-50230302123110125011-055" } },
    why = {
        { 1223246, "Serve a tutte e due le forme: 15% in più su chi sanguina." },
        { 407995, "Il colpo più forte {dell’Orso|del Bear}." },
        { 1322605, "L’{energia|Energy} in più del {Gatto|Cat}." },
        { 16929, "{Armatura|Armor} per quando fai il tank." },
        { 16947, "Swipe fa il 30% in più." },
    },
    statNotes = {
        weaponDps = "Vale per tutte e due le forme: una sola arma forte basta.",
        stamina = "Per il {Gatto|Cat} conta poco. Tieni da parte gli oggetti con molta {Tempra|Stamina} per {l’Orso|il Bear}.",
    },
    rotations = { { "Da {Gatto|Cat}", hybridRotation }, { "Da {Orso|Bear}", packRotation } },
    priority = {
        { spells.direBear, "Tre nemici o più, oppure il tank è morto." },
        { spells.rip, "Da {Gatto|Cat}: se manca, con 5 punti combo." },
        { spells.rake, "Da {Gatto|Cat}: se manca." },
        { spells.claw, "Da {Gatto|Cat}: per tutto il resto dell’{energia|Energy}." },
        { spells.primal, "Da {Orso|Bear}: appena è pronto.", from = 40 },
        { spells.swipe, "Da {Orso|Bear}: riempitivo su più nemici." },
    },
    play = {
        { "Da {Gatto|Cat}", draw = "behind", "Alle spalle, come ogni attaccante in mischia." },
        {
            "Da {Orso|Bear}",
            draw = "swipe",
            "Raccogli i nemici che scappano dal tank: proteggi l’healer.",
        },
        {
            "Se il tank cade",
            flow = {
                { spells.direBear, "Cambia forma" },
                { spells.growl, "Prendi il boss" },
                { spells.bark, "Resisti" },
                { spells.primal, "Tieni la minaccia" },
            },
        },
    },
    kit = {
        { 13452, "Utile a tutte e due le forme." },
        { 12643, "Per mazze e bastoni." },
        { 13455, "Quando devi fare il tank." },
        { 13446, "Per le emergenze." },
    },
    mistakes = {
        {
            spells.cat,
            "Fare il tank con gli oggetti da {Gatto|Cat}.",
            "Porta in borsa un insieme con {Tempra|Stamina} e {armatura|Armor}.",
        },
        {
            spells.shifting,
            "Cambiare forma di continuo.",
            "Ogni cambio costa mana: decidi prima dello scontro.",
        },
        { spells.growl, "Growl quando il tank sta bene.", "Lo usi solo se qualcuno rischia di morire." },
    },
}

local balance = {
    id = "druidBalance",
    mode = "pve",
    name = "{Equilibrio|Balance}",
    icon = spells.moonkin,
    model = "druidBalance",
    about = "Incantesimi da lontano. Wrath carica Eclipse, Starfire la consuma.",
    flow = {
        { { spells.moonfire, spells.swarm }, "Sempre attivi" },
        { spells.wrath, "Carica 2 Eclipse" },
        { spells.starfire, "Usa la prima" },
        { spells.starfire, "Usa la seconda" },
    },
    rules = {
        { spells.moonfire, "Due effetti nel tempo", "Moonfire e Insect Swarm sempre sul nemico." },
        { spells.wrath, "Un Wrath, due Starfire", "Ogni Wrath prepara i due Starfire dopo." },
        { spells.starfire, "Starfire solo con Eclipse", "Senza, è troppo lento." },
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
        { 408248, "Più {critici|crit} con Wrath e Starfire più rapido: è la base della rotazione." },
        { 24858, "10% di danni in più, e Omen of Clarity scatta il doppio." },
        { 16909, "I {critici|crit} fanno il doppio del danno in più." },
        { 16814, "Wrath e Starfire più rapidi di mezzo secondo, Wrath a metà mana." },
        { 16819, "4% di {impatto|Hit} e più distanza." },
        { 17106, "Metà del mana continua a tornare mentre lanci." },
    },
    statNotes = {
        hit = "Contro i boss dei raid gli incantesimi ne chiedono il doppio della mischia.",
        haste = "Accorcia Wrath e Starfire, che sono quasi tutto quello che lanci.",
        intellect = "Conta poco per i danni. Serve soprattutto ad avere più mana.",
    },
    rotations = { { "Contro un boss", balanceRotation } },
    priority = {
        { spells.moonfire, "Se manca sul nemico." },
        { spells.swarm, "Se manca sul nemico.", from = 25 },
        { spells.starfire, "Se hai almeno una carica di Eclipse." },
        { spells.wrath, "Altrimenti. Non a cariche piene: quelle nuove andrebbero perse." },
    },
    play = {
        { "Dove stare", draw = "caster", "Lontano dal nemico e vicino all’healer: così ti può curare." },
        {
            "Cinque nemici o più",
            draw = "hurricane",
            "Hurricane. Con meno di cinque: Moonfire e Insect Swarm su tutti.",
        },
        {
            "Se il mana finisce",
            flow = {
                { spells.wrath, "Costa la metà" },
                { spells.starfire, "Solo quando è gratis" },
                { 13444, "Appena puoi", item = true },
                { spells.innervate, "Se l’healer non lo usa" },
            },
        },
    },
    kit = {
        { 13512, "Molta {potenza magica|Spell Power} per 2 ore. In raid." },
        { 13454, "{Potenza magica|Spell Power}, meno cara della fiasca." },
        { 13444, "Appena puoi recuperarla tutta, nei boss lunghi." },
        { 12662, "Altro mana, in cambio di vita." },
    },
    mistakes = {
        { spells.starfire, "Starfire senza Eclipse.", "Prima un Wrath." },
        {
            spells.wrath,
            "Wrath con le cariche piene.",
            "Usa i due Starfire: le cariche nuove andrebbero perse.",
        },
        { spells.moonfire, "Rinnovare Moonfire troppo presto.", "Aspetta che finisca." },
        { spells.hurricane, "Hurricane su pochi nemici.", "Da cinque in su: costa molto mana." },
    },
}

local restoration = {
    id = "druidRestoration",
    mode = "pve",
    name = "Cura",
    icon = spells.swiftmend,
    model = "druidRestoration",
    about = "Cure che durano nel tempo, lanciate prima che servano. Scegli in base a chi prende danni.",
    flow = {
        { { spells.rejuvenation, spells.regrowth }, "Sempre sul tank" },
        { spells.swiftmend, "Colpo forte" },
        { spells.wild, "Tutti feriti" },
        { { spells.swiftness, spells.touch }, "Sta per morire" },
    },
    rules = {
        { spells.rejuvenation, "In anticipo", "Le cure nel tempo servono prima dei danni." },
        { spells.regrowth, "Lasciale finire", "Alla fine Bloom cura ancora." },
        { spells.innervate, "Risparmia mana", "Non curare chi è già pieno." },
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
        {
            1328621,
            "Quando Rejuvenation o Regrowth finiscono, curano ancora quanto il tuo {Spirito|Spirit}.",
        },
        { 17074, "50% di {critico|Crit} in più su Regrowth." },
        { 1223083, "Le cure nel tempo durano di più." },
        { 17104, "10% di cure in più su tutto." },
        { 408120, "La cura per tutto il gruppo." },
    },
    statNotes = {
        spirit = "Fa tornare il mana e rende più forte Bloom.",
        crit = "In Forever anche le cure nel tempo possono essere {critiche|crit}.",
        haste = "Accorcia i lanci, ma non aggiunge cure a quelle nel tempo.",
        intellect = "Più mana. Meglio dello {Spirito|Spirit} se sei spesso a corto negli scontri brevi.",
    },
    rotations = { { "Un esempio", restorationRotation } },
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
            "Chi curare prima",
            draw = "triage",
            "Il tank ha sempre due cure. Chi è ferito ne ha una. Chi è pieno, niente.",
        },
        {
            "Non finire il mana",
            flow = {
                { spells.rejuvenation, "Lancia le cure insieme" },
                { spells.wrath, "Poi fermati, o Wrath" },
                { spells.innervate, "A metà mana" },
            },
            "Dopo ogni incantesimo il mana torna piano per 5 secondi. Per i danni piccoli usa un Regrowth di grado basso.",
        },
        {
            "Quando va male",
            flow = {
                { spells.swiftmend, "Subito" },
                { { spells.swiftness, spells.touch }, "Cura enorme" },
                { spells.tranquility, "Tutto il gruppo" },
                { spells.rebirth, "Riporta in vita" },
            },
        },
    },
    kit = {
        { 13444, "Appena puoi recuperarla tutta." },
        { 12662, "Altro mana, in cambio di vita: non quando il gruppo prende danni." },
        { 13511, "Molto più mana. Per gli scontri lunghi in raid." },
    },
    mistakes = {
        { spells.rejuvenation, "Rinnovare le cure prima che finiscano.", "Aspetta: Bloom cura alla fine." },
        {
            spells.touch,
            "Healing Touch come cura normale.",
            "Regrowth. Healing Touch solo con Nature’s Swiftness.",
        },
        { spells.wild, "Wild Growth per un solo ferito.", "Quando sono feriti in tre o più." },
        { spells.tranquility, "Tranquility se poi devi muoverti.", "Usala da fermo e al sicuro." },
    },
}

addon.ClassGuideContent.add(11, {
    cover = "RepCenarion",
    names = names,
    spells = spells,
    builds = { leveling, cat, bear, hybrid, balance, restoration },
})
