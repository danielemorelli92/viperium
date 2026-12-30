local _, addon = ...
-- The Druid builds against players (format in ClassGuideDruid.lua).
local Guide = addon.ClassGuideContent
if not Guide.wanted(11) then
    return
end
local spells = Guide.classes[11].spells

local bearRotation = {
    resource = "rage",
    start = 0,
    rate = 7,
    gcd = 1.5,
    track = { "bash", "bark" },
    spells = {
        form = { spells.direBear, gain = 10 },
        bark = { spells.bark, lasts = 15, instant = true, cooldown = 60 },
        charge = { spells.charge, cost = 5, cooldown = 15 },
        bash = { spells.bash, cost = 10, lasts = 5, cooldown = 30 },
        maul = { spells.maul, cost = 10, instant = true },
        frenzied = { spells.frenzied, cooldown = 180 },
        travel = { spells.travel },
    },
    steps = {
        {
            "form",
            "{Orso|Bear}: esci da rallentamenti e radici, e con Furor hai subito 10 di {rabbia|Rage}.",
            phase = "Cambia forma",
        },
        { "bark", "Barkskin: 20% di danni fisici in meno per 15 secondi." },
        {
            "charge",
            "Qualcuno lancia da lontano? Feral Charge lo blocca e interrompe per 4 secondi.",
            phase = "Ferma chi attacca",
        },
        { "bash", "Bash: con Brutal Impact resta stordito 5 secondi." },
        {
            "frenzied",
            "Se la vita scende, Frenzied Regeneration: la {rabbia|Rage} diventa cura.",
            phase = "Riprenditi",
            pool = 30,
        },
        { "maul", "Con la {rabbia|Rage} che avanza, Maul su chi ti sta addosso." },
        { "travel", "È ancora stordito o lontano? Travel Form e vai via.", phase = "Riparti" },
    },
}

local catRotation = {
    resource = "energy",
    start = 100,
    rate = 10,
    gcd = 1,
    points = { maximum = 5, name = "combo" },
    track = { "pounce", "rake", "rip" },
    spells = {
        pounce = { spells.pounce, cost = 50, points = 1, lasts = 3 },
        rake = { spells.rake, cost = 35, points = 1, lasts = 9 },
        shifting = { spells.shifting, gain = 40, cooldown = 8 },
        shred = { spells.shred, cost = 42, points = 1 },
        rip = { spells.rip, cost = 30, lasts = 12, finish = true },
        bite = { spells.bite, cost = 35, finish = true },
        form = { spells.direBear },
    },
    steps = {
        { "pounce", "Da nascosto, alle spalle: Pounce stordisce per 3 secondi.", phase = "Sorpresa" },
        { "rake", "Rake mentre è fermo." },
        { "shifting", "Shifting Power: altra {energia|Energy} finché è stordito." },
        {
            "shred",
            "Shred da dietro. Se si gira, Claw.",
            crit = true,
            phase = "Punti combo",
        },
        { "shred", "Ancora uno: cinque punti combo." },
        { "rip", "Rip se vivrà ancora 12 secondi. Passa {armatura|Armor} e scudi.", phase = "Rip" },
        { "rake", "Rake di nuovo, quando finisce.", after = "rake", crit = true, phase = "Chiudi" },
        { "shifting", "Shifting Power subito prima del colpo finale." },
        { "shred", "Quattro o cinque punti bastano.", crit = true },
        { "bite", "Rip è attivo e lui ha poca vita: Ferocious Bite." },
        { "form", "Se sono in due su di te, non insistere: passa a {Orso|Bear}.", phase = "Se va male" },
    },
}

local carryRotation = {
    gcd = 1.5,
    track = { "rejuvenation", "regrowth", "dash" },
    spells = {
        rejuvenation = { spells.rejuvenation, lasts = 12 },
        regrowth = { spells.regrowth, cast = 2, lasts = 21 },
        cat = { spells.cat },
        dash = { spells.dash, lasts = 15, cooldown = 300 },
        travel = { spells.travel },
        form = { spells.direBear },
        bark = { spells.bark, lasts = 15, instant = true },
        swiftmend = { spells.swiftmend, cooldown = 15 },
    },
    steps = {
        { "regrowth", "Fuori dalla base nemica: Regrowth su di te.", phase = "Prima di entrare" },
        { "rejuvenation", "E Rejuvenation: ti curano mentre corri." },
        { "cat", "{Gatto|Cat}: è il più veloce al chiuso.", phase = "Prendi e scappa" },
        { "dash", "Bandiera presa e stanza alle spalle: ora Dash." },
        {
            "travel",
            "All’aperto, Travel Form. Ogni cambio toglie radici e rallentamenti.",
            phase = "Attraversa",
        },
        { "form", "Ti raggiungono: {Orso|Bear}.", phase = "Se ti prendono" },
        { "bark", "Barkskin subito, prima che la vita scenda." },
        { "swiftmend", "Un attimo libero: Swiftmend su di te, poi di nuovo in corsa." },
        { "travel", "Verso i tuoi compagni, mai da solo.", phase = "Consegna" },
    },
}

local balanceRotation = {
    gcd = 1.5,
    points = { maximum = 4, name = "eclipse" },
    track = { "roots", "moonfire", "swarm" },
    spells = {
        moonfire = { spells.moonfire, lasts = 15 },
        swarm = { spells.swarm, lasts = 14 },
        wrath = { spells.wrath, cast = 1.5, points = 2 },
        roots = { spells.roots, cast = 1.5, lasts = 27 },
        starfire = { spells.starfire, cast = 3, fast = 2.5, points = -1 },
        grasp = { spells.grasp, cooldown = 60 },
        bark = { spells.bark, instant = true, cooldown = 60 },
        travel = { spells.travel },
    },
    steps = {
        { "moonfire", "Moonfire e Insect Swarm: istantanei, anche in corsa.", phase = "Da lontano" },
        { "swarm", "Insect Swarm: fa danno e lo fa mancare più spesso." },
        { "wrath", "Nessuno ti guarda? Wrath carica Eclipse." },
        { "roots", "Entangling Roots su chi corre verso di te.", phase = "Blocca" },
        { "starfire", "È fermo: ora Starfire. I colpi possono liberarlo.", phase = "Colpisci" },
        { "starfire", "Il secondo Starfire. Può anche stordire." },
        { "grasp", "Ti raggiunge: Nature’s Grasp blocca il primo che ti colpisce.", phase = "Difenditi" },
        { "bark", "Barkskin mentre ti allontani." },
        { "travel", "Travel Form: esci da rallentamenti e radici, poi ricomincia." },
    },
}

local healRotation = {
    gcd = 1.5,
    track = { "rejuvenation", "regrowth", "bark" },
    spells = {
        rejuvenation = { spells.rejuvenation, lasts = 15 },
        regrowth = { spells.regrowth, cast = 2, lasts = 27 },
        swiftmend = { spells.swiftmend, cooldown = 15 },
        swiftness = { spells.swiftness, instant = true, cooldown = 180 },
        touch = { spells.touch },
        form = { spells.direBear },
        bark = { spells.bark, instant = true, lasts = 15 },
        bash = { spells.bash },
        travel = { spells.travel },
    },
    steps = {
        {
            "rejuvenation",
            "Su chi sta per prendere colpi: chi porta la bandiera, chi va avanti.",
            phase = "Prima",
        },
        { "regrowth", "Regrowth su chi è già ferito." },
        { "swiftmend", "Scende in fretta: Swiftmend, istantaneo.", phase = "Emergenza" },
        { "swiftness", "Non basta? Nature’s Swiftness…" },
        { "touch", "…e Healing Touch arriva subito." },
        { "form", "Attaccano te: {Orso|Bear}, prima di essere stordito.", phase = "Se attaccano te" },
        { "bark", "Barkskin insieme al cambio di forma." },
        { "bash", "Bash su chi ti picchia." },
        { "travel", "Travel Form: allontanati e curati dietro un ostacolo.", phase = "Allontanati" },
        { "rejuvenation", "E riprendi a curare." },
    },
}

-- How to answer each class: { class, what to do }.
local meleeVersus = {
    { 1, "Barkskin quando ti colpisce. Bloccalo con le radici: non può toglierle." },
    { 2, "Da {Orso|Bear}. Tieni Feral Charge e Bash per Holy Light, e riapri dopo lo scudo." },
    { 3, "Stagli addosso e cambia forma se ti rallenta. Hibernate sull’animale." },
    { 4, "Subito Faerie Fire: non può più nascondersi. Combatti da {Orso|Bear}." },
    { 5, "Feral Charge su Mind Blast, Bash sulla cura dopo." },
    { 7, "Hibernate se diventa lupo. Non scambiare colpi da {Gatto|Cat}." },
    { 8, "Aprigli da nascosto. Cambiando forma esci da Polymorph e dal gelo." },
    { 9, "Feral Charge e Bash per interrompere Fear. Scontro breve: a lungo vince." },
    { 11, "Faerie Fire perché non si nasconda. Mai inseguire un {Orso|Bear} da davanti." },
}
local casterVersus = {
    { 1, "Dimezza le tue cure: Swiftmend presto e stai lontano. Le radici lo fermano." },
    { 2, "Passa a {Orso|Bear} prima che ti stordisca. Aspetta la fine dello scudo." },
    { 3, "Da lontano vince: usa un ostacolo e cambia forma se ti rallenta." },
    { 4, "Cure nel tempo su di te prima che arrivi. Faerie Fire e poi {Orso|Bear}." },
    { 5, "Toglie le tue cure nel tempo: rimetti solo quella che serve." },
    { 7, "Earth Shock ferma i tuoi incantesimi: usa quelli istantanei." },
    { 8, "Non lanciare Starfire davanti a lui: Counterspell. Cambia forma se ti trasforma." },
    { 9, "Stai oltre i 20 metri. Remove Curse sulle sue maledizioni." },
    { 11, "Faerie Fire perché non si nasconda. Tieni attive le cure nel tempo." },
}

local trinket =
    { Guide.insignia, "Libera da stordimenti e paura. Non usarla su un rallentamento: basta cambiare forma." }
local freedom = { 5634, "Niente radici né rallentamenti per un po’. Prima di prendere la bandiera." }
local healing = { 13446, "Si beve anche in forma." }
local bandage = { 14530, "Dietro un ostacolo, quando non hai più mana." }

local cat = {
    id = "pvpCat",
    mode = "pvp",
    suits = "feralCat",
    name = "{Gatto|Cat}",
    icon = spells.cat,
    about = "Scegli tu quando comincia lo scontro. Colpisci chi è solo o distratto, e vai via se arrivano in due.",
    flow = {
        { spells.prowl, "Avvicinati" },
        { spells.pounce, "Stordisci" },
        { spells.rake, "Fai sanguinare" },
        { spells.rip, "5 punti combo" },
        { spells.bite, "Finisci" },
    },
    rules = {
        { spells.prowl, "Attacca per primo", "Guaritori e incantatori soli sono i bersagli migliori." },
        {
            spells.direBear,
            "{Orso|Bear} prima dei colpi",
            "Cambia quando li vedi arrivare, non a vita finita.",
        },
        {
            spells.travel,
            "Cambiare forma libera",
            "Toglie radici, rallentamenti e Polymorph. Non gli stordimenti.",
        },
    },
    spells = {
        { spells.pounce, "Apertura", "Stordisce per 3 secondi. Contro chi sa difendersi.", from = 36 },
        {
            spells.ravage,
            "Apertura",
            "Molto danno, nessuno stordimento. Contro chi veste stoffa.",
            from = 32,
        },
        {
            spells.fire,
            "Contro chi si nasconde",
            "{Ladri|Rogue} e {Druidi|Druid} non possono più sparire.",
            from = 18,
        },
        {
            spells.charge,
            "Interruzione",
            "Solo da {Orso|Bear}: blocca e interrompe per 4 secondi.",
            from = 20,
        },
        { spells.bash, "Stordimento", "Da {Orso|Bear}: 5 secondi con Brutal Impact.", from = 14 },
    },
    layouts = {
        { "Campi di battaglia", text = "-05202332123012125011-05523" },
        { "Duelli", text = "-53202032123112125-55500000001" },
    },
    why = {
        { 1223246, "15% di danni in più su chi sanguina." },
        { 16940, "Bash e Pounce durano un secondo in più." },
        { 16934, "Nei duelli: Claw e Rake costano meno." },
        { 16833, "Cambiare forma costa meno mana." },
        { 18562, "Nei duelli: una cura istantanea quando esci dalla forma." },
    },
    stats = {
        { "hit", "Un Pounce mancato rovina tutta l’apertura." },
        { "stamina", "I {critici|crit} dei giocatori fanno danno pieno: la vita ti dà tempo per reagire." },
        { "weaponDps", "Vale per ogni colpo, in ogni forma." },
        { "agility", "Danni, {critico|Crit}, {schivata|Dodge} e {armatura|Armor}." },
        { "strength", "Solo danni." },
        { "intellect", "Più mana per cambiare forma." },
    },
    caps = { kind = "melee", hit = 5 },
    rotations = { { "Apertura", catRotation }, { "Se ti attaccano", bearRotation } },
    priority = {
        { spells.pounce, "Da nascosto, su chi può difendersi.", from = 36 },
        { spells.ravage, "Da nascosto, su chi veste stoffa ed è già ferito.", from = 32 },
        { spells.rip, "Con 4 o 5 punti combo, se vivrà ancora 12 secondi." },
        { spells.bite, "Se ha poca vita, o Rip è già attivo.", from = 24 },
        { spells.rake, "Se manca.", from = 24 },
        { spells.shred, "Da dietro. Se si gira, Claw." },
    },
    play = {
        {
            "Chi colpire",
            draw = "healerFirst",
            "Prima il guaritore lasciato solo, mai chi sta in mezzo ai suoi.",
        },
        { "L’apertura", draw = "stealth", "Sempre alle spalle. Aspetta che stia già combattendo." },
        {
            "Difendere una base",
            draw = "guard",
            "Resta nascosto e lontano dalla bandiera: colpisci chi la sta prendendo.",
        },
    },
    versus = meleeVersus,
    kit = { trinket, { 7676, "{Energia|Energy} subito, anche in forma." }, healing, freedom, bandage },
    mistakes = {
        {
            spells.charge,
            "Feral Charge da {Gatto|Cat} quando sei nascosto.",
            "Interrompe Prowl e non blocca: arriva a piedi.",
        },
        { spells.cat, "Restare {Gatto|Cat} contro due nemici.", "{Orso|Bear} e Barkskin, poi scappa." },
        {
            spells.travel,
            "Cambiare forma a ogni rallentamento.",
            "Solo se serve: il mana finisce in fretta.",
        },
        { spells.ravage, "Ravage su chi veste piastre.", "Pounce: lo stordimento vale di più." },
    },
}

local carrier = {
    id = "pvpCarrier",
    mode = "pvp",
    stands = "tank",
    suits = "feralBear",
    name = "Portabandiera",
    icon = spells.direBear,
    about = "{Orso|Bear} difficile da uccidere e veloce a scappare. Per la bandiera e per difendere una base.",
    flow = {
        { { spells.rejuvenation, spells.regrowth }, "Prima di entrare" },
        { spells.dash, "Presa la bandiera" },
        { spells.travel, "All’aperto" },
        { spells.direBear, "Se ti prendono" },
    },
    rules = {
        { spells.regrowth, "Curati prima", "Le cure nel tempo lavorano mentre corri." },
        { spells.dash, "Dash dopo la stanza", "Dura 15 secondi e torna dopo 5 minuti: una volta a corsa." },
        { spells.travel, "Vai verso i compagni", "Con un guaritore accanto vali il doppio." },
    },
    spells = {
        { spells.bark, "Difesa", "20% di danni fisici in meno, in ogni forma.", from = 44 },
        {
            spells.frenzied,
            "Cura",
            "Da {Orso|Bear}: la {rabbia|Rage} diventa vita per 10 secondi.",
            from = 36,
        },
        { spells.charge, "Interruzione", "Blocca e interrompe per 4 secondi.", from = 20 },
        { spells.bash, "Stordimento", "5 secondi, ogni 30, con Brutal Impact.", from = 14 },
        { spells.swiftness, "Emergenza", "Healing Touch istantaneo, fuori dalla forma.", from = 30 },
    },
    layouts = {
        { "Da solo", text = "-052023021220121205-055330010211" },
        { "Con un guaritore", text = "-5523230212310210051-05503" },
    },
    why = {
        { 16929, "Molta {armatura|Armor} in più." },
        { 417051, "10% di {schivata|Dodge} in più, e ogni {schivata|Dodge} dà {rabbia|Rage}." },
        { 16940, "Bash ogni 30 secondi." },
        { 17003, "20% di {Tempra|Stamina} in più da {Orso|Bear}." },
        { 17116, "Da solo: una cura enorme e istantanea." },
        { 17002, "Più veloce da {Gatto|Cat}, anche al chiuso." },
    },
    stats = {
        { "stamina", "Prima di tutto: ogni punto dà 15 di vita, e da {Orso|Bear} ne hai il 20% in più." },
        { "armor", "Contro chi picchia. Gli incantesimi la ignorano." },
        { "agility", "{Schivata|Dodge}, {armatura|Armor} e {critico|Crit}." },
        { "hit", "Bash e Feral Charge non devono mancare." },
        { "intellect", "Più mana per cambiare forma e curarti." },
    },
    caps = { kind = "melee", hit = 5 },
    rotations = { { "La corsa", carryRotation }, { "Se ti raggiungono", bearRotation } },
    priority = {
        { spells.travel, "Se sei rallentato o bloccato e hai la strada libera." },
        { spells.direBear, "Se arrivano in due o più.", from = 40 },
        { spells.bark, "Al primo stordimento, non all’ultimo.", from = 44 },
        { spells.charge, "Su chi lancia da lontano.", from = 20 },
        { spells.bash, "Su chi ti sta addosso, poi allontanati.", from = 14 },
        { spells.frenzied, "Sotto metà vita, con molta {rabbia|Rage}.", from = 36 },
    },
    play = {
        { "La corsa", draw = "flag", "Con la bandiera non puoi usare Prowl." },
        {
            "Contro chi lancia",
            draw = "pillar",
            "Un ostacolo ferma gli incantesimi: l’{armatura|Armor} no.",
        },
        {
            "Se sei in difesa",
            flow = {
                { spells.fire, "Scopri chi si nasconde" },
                { spells.charge, "Ferma chi ha la bandiera" },
                { spells.bash, "Stordiscilo" },
            },
        },
    },
    versus = meleeVersus,
    kit = { freedom, trinket, healing, { 13455, "2000 di {armatura|Armor} per 2 minuti." }, bandage },
    mistakes = {
        { spells.dash, "Dash dentro la stanza della bandiera.", "Usalo appena fuori: lì ti serve." },
        { spells.bash, "Bash su chi accompagna.", "In difesa tienilo per chi ha la bandiera." },
        { spells.growl, "Growl sui giocatori.", "Non funziona: usa Bash o Feral Charge." },
        { spells.direBear, "Fermarti a combattere.", "Ogni secondo fermo ne arriva un altro." },
    },
}

local balance = {
    id = "pvpBalance",
    mode = "pvp",
    stands = "ranged",
    suits = "druidBalance",
    name = "{Equilibrio|Balance}",
    icon = spells.moonkin,
    about = "Blocchi chi si avvicina e colpisci da lontano. Forte in gruppo e in difesa di una base.",
    flow = {
        { { spells.moonfire, spells.swarm }, "Su tutti" },
        { spells.roots, "Blocca chi arriva" },
        { spells.starfire, "Colpisci chi è fermo" },
        { spells.travel, "Allontanati" },
    },
    rules = {
        { spells.moonfire, "Danni in movimento", "Moonfire e Insect Swarm non ti fermano." },
        { spells.starfire, "Starfire solo al sicuro", "Su chi è bloccato, stordito o quasi morto." },
        { spells.moonkin, "Esci per curarti", "In Moonkin Form non puoi lanciare cure." },
    },
    spells = {
        { spells.roots, "Controllo", "Con Overgrowth blocca fino a 3 nemici.", from = 8 },
        { spells.moonkin, "Forma", "Molta {armatura|Armor}, e Polymorph non ha effetto.", from = 40 },
        { spells.starfire, "Colpo forte", "15% di probabilità di stordire per 3 secondi.", from = 20 },
        { spells.grasp, "Difesa", "Blocca il primo che ti colpisce. In ogni forma.", from = 10 },
        { spells.hurricane, "Porte e bandiere", "Su un passaggio stretto. Costa molto mana.", from = 40 },
    },
    layouts = {
        { "Campi di battaglia", text = "5532223013221301--50533" },
        { "Da solo", text = "35322231102213--505300300311" },
    },
    why = {
        { 24858, "Da gruppo: 10% di danni in più e molta {armatura|Armor}." },
        { 16918, "Le radici reggono molti più danni." },
        { 16850, "Starfire può stordire per 3 secondi." },
        { 17063, "I colpi ricevuti rallentano meno i tuoi lanci." },
        { 17116, "Da solo: radici o cura istantanee." },
    },
    stats = {
        { "spellPower", "Ogni incantesimo fa più danni, e cura di più." },
        { "stamina", "Resistere al primo assalto conta quanto fare danni." },
        { "intellect", "Mana e un po’ di {critico|Crit}." },
        { "crit", "Con Vengeance i {critici|crit} fanno molto male." },
        { "hit", "Bastano 4 punti, e Nature’s Reach li dà già." },
    },
    caps = { kind = "spell", hit = 4 },
    rotations = { { "Uno contro uno", balanceRotation } },
    priority = {
        { spells.roots, "Su chi corre verso di te.", from = 8 },
        { spells.moonfire, "Se manca, su ogni nemico vicino." },
        { spells.swarm, "Se manca: colpisce meno spesso.", from = 25 },
        { spells.starfire, "Su chi è fermo, se nessuno ti guarda.", from = 20 },
        { spells.wrath, "Negli altri momenti tranquilli." },
    },
    play = {
        { "Tienili lontani", draw = "kite", "Bloccalo, allontanati, poi lancia. Mai restare vicino." },
        { "In difesa", draw = "hurricane", "Hurricane sulla bandiera interrompe chi la prende." },
        {
            "Contro chi lancia",
            draw = "pillar",
            "{Maghi|Mage} e {Cacciatori|Hunter} vincono da lontano: costringili a venire da te.",
        },
    },
    versus = casterVersus,
    kit = {
        trinket,
        { 13454, "{Potenza magica|Spell Power}." },
        { 13444, "Nelle difese lunghe." },
        healing,
        bandage,
    },
    mistakes = {
        { spells.starfire, "Starfire davanti a un {Mago|Mage}.", "Fagli sprecare Counterspell su Wrath." },
        { spells.moonkin, "Restare in Moonkin Form quando sei ferito.", "Esci, cura, rientra." },
        { spells.hurricane, "Hurricane in campo aperto.", "Solo su porte, passaggi e bandiere." },
    },
}

local healer = {
    id = "pvpRestoration",
    mode = "pvp",
    suits = "druidRestoration",
    name = "Cura",
    icon = spells.swiftmend,
    about = "Curi in movimento e sei difficile da prendere. Fra i migliori anche per portare la bandiera.",
    flow = {
        { spells.rejuvenation, "Prima dei colpi" },
        { spells.swiftmend, "Subito dopo" },
        { { spells.swiftness, spells.touch }, "Emergenza" },
        { spells.travel, "Scappa e ricomincia" },
    },
    rules = {
        { spells.rejuvenation, "Cura in anticipo", "Senza una cura nel tempo attiva, Swiftmend non parte." },
        { spells.direBear, "{Orso|Bear} se ti attaccano", "Prima dello stordimento, non dopo." },
        { spells.swiftness, "Tienila per ultima", "Torna dopo 3 minuti: solo se qualcuno sta per morire." },
    },
    spells = {
        { spells.swiftmend, "Cura istantanea", "Solo su una tua Rejuvenation o Regrowth.", from = 25 },
        { spells.swiftness, "Emergenza", "Rende istantaneo Healing Touch, o le radici.", from = 30 },
        { spells.charge, "Interruzione", "Da {Orso|Bear}. L’unica che hai.", from = 20 },
        { spells.curse, "Aiuto", "Togli maledizioni e veleni. La magia no.", from = 24 },
        { spells.wild, "Tutto il gruppo", "Quando nessuno ti attacca.", from = 40 },
    },
    layouts = {
        { "Campi di battaglia", text = "-052021001-5453305103113051" },
        { "Bandiera", text = "-052023001-3552305103113051" },
        { "Duelli", text = "053222011-052021001-0553300102113" },
    },
    why = {
        { 18562, "Una cura istantanea ogni 15 secondi." },
        { 17116, "La cura che salva." },
        { 1238122, "L’unico modo per interrompere." },
    },
    stats = {
        { "stamina", "Sei il primo bersaglio: devi reggere finché arriva aiuto." },
        { "healing", "Ogni cura rende di più." },
        { "intellect", "Cambiare forma e curare costano molto mana." },
        { "spirit", "Mana che torna, e Bloom più forte." },
        { "crit", "Anche le cure nel tempo possono essere {critiche|crit}." },
    },
    caps = {},
    rotations = { { "Cura e difesa", healRotation }, { "Con la bandiera", carryRotation } },
    priority = {
        { spells.swiftmend, "Se qualcuno scende in fretta e ha già una tua cura.", from = 25 },
        { spells.rejuvenation, "Su chi sta per prendere danni, soprattutto con la bandiera." },
        { spells.regrowth, "Su chi è già ferito, se puoi stare fermo." },
        { spells.wild, "Su un gruppo ferito, se nessuno ti attacca.", from = 40 },
        { spells.poison, "Su chi è avvelenato: {Ladri|Rogue} e {Cacciatori|Hunter}.", from = 26 },
    },
    play = {
        { "Dove stare", draw = "backline", "Dietro i tuoi, con un ostacolo vicino." },
        { "Se ti prendono di mira", draw = "pillar", "Esci dalla vista di chi lancia e curati lì." },
        { "Portare la bandiera", draw = "flag", "Cure nel tempo su di te prima di entrare." },
    },
    versus = casterVersus,
    kit = { trinket, freedom, { 13444, "Appena puoi recuperarla tutta." }, healing, bandage },
    mistakes = {
        { spells.rejuvenation, "Curare solo dopo i colpi.", "Rejuvenation prima, poi Swiftmend." },
        {
            spells.wild,
            "Wild Growth con un nemico addosso.",
            "Costa molto e si interrompe: prima allontanati.",
        },
        { spells.direBear, "Restare {Orso|Bear} troppo a lungo.", "Mentre sei {Orso|Bear} nessuno cura." },
    },
}

Guide.extend(11, { cat, carrier, balance, healer })
