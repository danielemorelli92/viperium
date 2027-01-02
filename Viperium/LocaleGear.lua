local _, addon = ...
-- Equipaggiamento and Obiettivi: advice for each slot, comparison of two pieces,
-- how to get them.
local L = addon.L

-- The page: worn pieces and a few choices for each slot.
L.equipmentSlots = {
    HeadSlot = "{Testa|Head}",
    NeckSlot = "{Collo|Neck}",
    ShoulderSlot = "{Spalle|Shoulders}",
    BackSlot = "{Schiena|Back}",
    ChestSlot = "{Torso|Chest}",
    ShirtSlot = "{Camicia|Shirt}",
    TabardSlot = "{Insegna|Tabard}",
    WristSlot = "{Polsi|Wrist}",
    HandsSlot = "{Mani|Hands}",
    WaistSlot = "{Fianchi|Waist}",
    LegsSlot = "{Gambe|Legs}",
    FeetSlot = "{Piedi|Feet}",
    Finger0Slot = "{Anello 1|Ring 1}",
    Finger1Slot = "{Anello 2|Ring 2}",
    Trinket0Slot = "{Monile 1|Trinket 1}",
    Trinket1Slot = "{Monile 2|Trinket 2}",
    MainHandSlot = "{Mano primaria|Main Hand}",
    SecondaryHandSlot = "{Mano secondaria|Off Hand}",
    RangedSlot = "{A distanza|Ranged}",
}
L.equipmentWorn = "Cosa indossi"
L.equipmentReady = { "1 da indossare subito", "%d da indossare subito" }
L.equipmentMuch = { "1 migliorabile di molto", "%d migliorabili di molto" }
L.equipmentLittle = { "1 migliorabile di poco", "%d migliorabili di poco" }
L.equipmentFine = { "1 già ottimo", "%d già ottimi" }
L.equipmentLists = "Tutte le migliorie"
L.equipmentListsHint =
    "Tutte le migliorie in un elenco, gli oggetti offerti in gilda e quelli degli artigiani."
L.equipmentShort = {
    MainHandSlot = "{Arma|Weapon}",
    SecondaryHandSlot = "{Mano sin.|Off Hand}",
    RangedSlot = "{Distanza|Ranged}",
    bags = "{Borse|Bags}",
}
L.equipmentRelic = { [2] = "Libram", [7] = "Totem", [11] = "{Idolo|Idol}" }
L.equipmentBest = "Miglior scelta per questo posto"
L.equipmentChoice = "Un'altra scelta per questo posto"
L.equipmentNone = "Nulla"
L.equipmentNothing = "Adesso qui non indossi nulla"
L.equipmentNoBag = "Adesso qui non hai una borsa"
L.equipmentInstead = "Al posto di %s"
L.equipmentHeld = { bags = "%s, che hai nelle borse", bank = "%s, che hai in banca" }
-- The same in the column of a list, on two lines.
L.equipmentHeldColumn = { bags = "%s\nnelle borse", bank = "%s\nin banca" }
L.equipmentPoints = "punti"
L.equipmentGet = "Come prenderlo"
L.equipmentWhere = "Dove si trova"
L.equipmentChanges = "Cosa cambia"
L.equipmentEffort = {
    now = "Impegno: subito",
    short = "Impegno: breve",
    long = "Impegno: lungo",
    guild = "Lo fa un gildano",
}
L.equipmentEffortShort = { now = "Subito", short = "Breve", long = "Lungo", guild = "In gilda" }
L.equipmentEffortHint = {
    now = "Una commissione: è già tuo, si compra o si riscuote.",
    short = "Una serata: un dungeon, qualche missione o una ricerca.",
    long = "Giorni o settimane: reputazione, onore, raid o bottino raro.",
    guild = "Serve qualcuno della gilda che lo crei o lo offra.",
}
L.equipmentFilters = {
    all = "Tutto",
    dungeon = "Dungeon",
    quest = "Missioni",
    guild = "Gilda",
    auction = "Asta",
}
L.equipmentGuide = "Apri la guida"
-- A piece that is already in the bags: over its slot, in its panel, its button.
L.equipmentBagTag = "in borsa"
L.equipmentAtHand = "Ce l'hai già: è nelle tue borse."
L.equipmentInBank = "Ce l'hai già: è nella tua banca."
L.equipmentAtHandPair =
    "Ce l'hai già: è nelle tue borse. Il miglioramento vale insieme a %s: indossa tutti e due."
L.equipmentNotWorn =
    "Non è ancora indosso. Se il gioco ti chiede conferma, accetta. Se no trascinalo dalle borse al personaggio."
L.equipmentWear = "Indossa"
L.equipmentCompanions = "Cerca compagni"
L.equipmentMakes = "Lo fa %s"
L.equipmentOffers = "Lo offre %s"
-- By the list the piece is in: before the raids, with them or in both.
L.bisChip = { pre = "Bis pre-raid", raid = "Bis dei raid", both = "Bis" }
L.bisShort = { pre = "Bis pre-raid", raid = "Bis raid", both = "Bis" }
-- The rows on an item of the game.
L.gainRows = {
    you = "Per te",
    less = "il tuo è meglio",
    lists = { pre = "pre-raid", raid = "raid", both = "pre-raid e raid" },
    preference = "Migliorie nel riquadro degli oggetti",
    preferenceHint = "Dice se un pezzo è meglio del tuo e, dal livello 56, se è nel tuo Percorso BIS",
}
-- The panel beside the character window.
L.beside = {
    title = "Il tuo equipaggiamento",
    ofBest = "del tuo set migliore",
    before = "%s, prima dei Raid",
    build = "Per la build %s",
    now = "Ciò che ti migliora adesso",
    reading = "Sto leggendo il tuo equipaggiamento",
    wear = "Da indossare subito",
    bags = "Nelle borse",
    bank = "In banca",
    with = "insieme a %s",
    notWorn = "Trascinalo tu sul personaggio",
    more = { "e un altro in Equipaggiamento", "e altri %d in Equipaggiamento" },
    next = "I prossimi, dal più facile",
    nextRaids = "I prossimi, nei Raid",
    none = "Apri Equipaggiamento: cerco tra tutti i pezzi del gioco quelli che ti migliorano.",
    hands = "Le due armi",
    chance = "%s, %d%%",
    places = "Ogni posto",
    best = "%d su %d già al meglio",
    colors = {
        "Verde: è già il migliore prima dei Raid",
        "Oro: si può migliorare",
        "Freccia: il pezzo migliore ce l'hai già",
    },
    tones = {
        best = "È già il migliore prima dei Raid",
        better = "Qui puoi migliorare",
    },
    open = "Apri Equipaggiamento",
    close = "Chiudi. Si riapre dal pulsante accanto alla finestra del personaggio",
    show = "Mostra il tuo equipaggiamento",
    theirs = "Anche Gear+ di World of Tools apre un pannello qui.",
    keep = "Tieni solo Viperium",
    kept = "Fatto. Per tornare indietro c'è Opzioni.",
    preference = "Pannello accanto al personaggio",
    preferenceHint = "Cosa indossare subito e i prossimi pezzi, accanto alla finestra del gioco",
}
-- Under the window of a loot roll.
L.rollHint = {
    you = "Per te %s",
    less = "Per te vale meno di ciò che indossi",
    have = "Ce l'hai già",
    class = "Non è per la tua classe",
    bis = "nel tuo Percorso BIS",
    onlyBis = "È nel tuo Percorso BIS",
    nobody = "A nessun gildano serve di più",
    useless = "Non serve a nessun gildano",
    other = "A %s serve di più",
    preference = "Consiglio quando si tira il dado",
    preferenceHint = "Quanto vale il pezzo per te e se nel gruppo serve di più a un gildano",
}
-- The arrow on the pieces of the bags.
L.bagMarks = {
    preference = "Freccia sui pezzi migliori nelle borse",
    preferenceHint = "Solo sul pezzo da indossare di ogni posto, nelle borse del gioco",
}
-- Which of the two addons says how good a piece is, where both are there.
L.toolsGear = {
    name = "Consigli sui pezzi",
    hint = "Viperium oppure Gear+ di World of Tools: uno solo, così i numeri non sono doppi",
    late = "Le frecce di Backpack+ cambiano dal prossimo /reload",
    viperium = "Viperium",
    worldOfTools = "World of Tools",
    back = "Com'era prima",
    backHint = "Rimette tutto com'era prima della tua scelta, anche in World of Tools.",
}
-- Who in the guild makes an item of the game.
L.makersRow = {
    one = "Lo fa",
    many = "Lo fanno",
    you = "tu",
    more = { "%s e un altro", "%s e altri %d" },
    preference = "Chi può farlo nel riquadro degli oggetti",
    preferenceHint = "Dice chi in gilda sa fare un oggetto, in verde chi è online",
}
L.bisHint = {
    pre = "Il pezzo migliore di questo posto prima dei raid, per la tua build e secondo le guide pubblicate.",
    raid = "Il pezzo migliore di questo posto con i raid aperti (Onyxia's Lair, Hyjal Summit e The Barrow Deeps), per la tua build e secondo le guide pubblicate.",
    both = "Il pezzo migliore di questo posto per la tua build, secondo le guide pubblicate: nemmeno i raid aperti ne danno uno migliore.",
}
L.bisWorn = {
    pre = "Indossi già il pezzo bis pre-raid della tua build.",
    raid = "Indossi già il pezzo migliore della tua build, raid compresi.",
    both = "Indossi già il pezzo migliore della tua build, raid compresi.",
}
L.equipmentFineTitle = "Qui sei già a posto"
L.equipmentFineText = "Tra ciò che puoi ottenere adesso non c'è niente di meglio."
L.equipmentStronger =
    "È il più forte dei due che indossi, ma c'è di meglio. Le proposte sono sotto %s: prendi prima quelle."
L.equipmentStrongerKeeps =
    "È il più forte dei due che indossi: tienilo. Il pezzo migliore che ho trovato è sotto %s e prende quel posto."
L.equipmentTwoHands = "La tua arma è a due mani: questo posto resta vuoto."
L.equipmentReading = "Sto ancora leggendo gli oggetti per questo posto."
L.equipmentEmptyText = "Non ho trovato oggetti adatti a questo posto."
L.equipmentLaterText = "Al tuo livello quasi nulla va in questo posto: i primi pezzi arrivano con i Dungeon."
L.equipmentDungeons = "Dungeon con più pezzi per te"
L.equipmentDungeonsHint = "un solo dungeon, più miglioramenti"
L.equipmentPieces = "%d pezzi per te"
L.equipmentUpdating = "In aggiornamento"

-- The full lists: builds, sources, what a row says, pieces offered by the
-- guild.
L.rewardEmptySlot = "Nessun oggetto"
L.rewardEffort = { low = "Sforzo basso", moderate = "Sforzo medio", high = "Sforzo alto" }
L.upgradeAutomaticBuildUnknown = "Build automatica"
L.upgradeActiveBuildUpdating = "Aggiornamento della build attiva…"
L.upgradeAutomaticNamed = "%s · automatica"
L.upgradeBuildUnknown = "Build non riconosciuta"
L.upgradeManualGeneric = "%s (generico)"
L.upgradeManualNamed = "%s · scelta a mano"
L.upgradeManualUnavailable = "%s · apri i talenti per abilitarla"
L.upgradeChooseBuild = "Oppure scegli una build"
L.upgradeChoosePvp = "Contro altri giocatori"
L.upgradePvpBuild = "%s · PvP"
L.upgradeChooseRole = "Oppure un ruolo generico"
L.upgradeManualModelNames = {
    feralBear = "{Orso|Bear} · Tank",
    feralCat = "{Gatto|Cat} · DPS",
    retribution = "{Castigo|Retribution}",
    warriorArms = "{Armi|Arms}",
    warriorFury = "{Furia|Fury}",
    warriorProtection = "{Protezione|Protection}",
    paladinHoly = "{Sacro|Holy}",
    paladinProtection = "{Protezione|Protection}",
    hunterBeast = "{Affinità Animale|Beast Mastery}",
    hunterMarksman = "{Precisione di Tiro|Marksmanship}",
    hunterMelee = "Mischia",
    hunterSurvival = "{Sopravvivenza|Survival}",
    rogueAssassination = "{Assassinio|Assassination}",
    rogueCombat = "{Combattimento|Combat}",
    rogueSubtlety = "{Scaltrezza|Subtlety}",
    priestDiscipline = "{Disciplina|Discipline}",
    priestHoly = "{Sacro|Holy}",
    priestShadow = "{Ombra|Shadow}",
    shamanElemental = "{Elementale|Elemental}",
    shamanEnhancement = "{Potenziamento|Enhancement}",
    shamanRestoration = "{Rigenerazione|Restoration}",
    mageArcane = "{Arcano|Arcane}",
    mageFire = "{Fuoco|Fire}",
    mageFrost = "{Gelo|Frost}",
    warlockAffliction = "{Afflizione|Affliction}",
    warlockDemonology = "{Demonologia|Demonology}",
    warlockDestruction = "{Distruzione|Destruction}",
    druidBalance = "{Equilibrio|Balance}",
    druidRestoration = "Healer",
    pvpCat = "{Gatto|Cat} · PvP",
    pvpCarrier = "Portabandiera · PvP",
}
L.upgradeDetailChanges = "Cosa cambia"
L.upgradeDetailForBuild = "per la tua build"
L.upgradeDetailForChosen = "per la build scelta"
L.upgradeDetailOfGear = "su tutto l’equipaggiamento"
L.upgradeDetailEquivalent = "come %s %s"
L.upgradeDetailHow = "Come ottenerlo"
L.upgradeDetailOpenRoute = "Apri fonte"
L.upgradeDetailUnknown = "Altra fonte"
L.upgradePilotSources = "Fonte: %s"
L.upgradeChooseSource = "Scegli fonte"
L.upgradeContactSource = "Contatta %s"
L.upgradeArtisanSource = "%s · Ricetta %d"
L.upgradePilotCurrent = "%s · Indossato: %s"
L.upgradePilotNoGain = "Niente di meglio al tuo livello."
L.upgradePilotNotEligible = "Niente di indossabile al tuo livello."
L.upgradePilotSourceKinds = {
    bags = "Nelle borse",
    bank = "In banca",
    dungeon = "Dungeon",
    quest = "Missione",
    event = "Evento",
    craft = "Fabbricazione",
    reputation = "Reputazione",
    guild = "Gilda",
    artisan = "Artigiani",
    recipe = "Da fabbricare",
    vendor = "Mercante",
    world = "Nel mondo",
    pvp = "JcJ",
}
L.gearOffersReading = "Lettura delle offerte di gilda…"
L.gearOffersEmpty = "Nessun oggetto offerto in gilda ti migliora."
L.gearOffersUnavailable = "Le offerte di gilda non sono disponibili in questo momento."
L.gearOffersInventoryReading = "Sto leggendo le borse, un attimo."
L.gearOfferChoose = "Offri oggetto"
L.gearOfferPublish = "Pubblica offerta"
L.gearOfferConfirm = "%s · Offerta di gilda per 24 ore"
L.gearOfferBagEmpty = "Nessun equipaggiamento cedibile corrisponde alla ricerca."
L.gearOfferInvalid = "Seleziona un pezzo cedibile dalle borse."
L.gearOfferMissing = "La copia cedibile deve essere nelle borse."
L.gearOfferClosed = "L’offerta è già chiusa."
L.gearOfferAlreadyListed = "Questa copia è già in offerta."
L.gearOfferLimit = "Hai raggiunto il numero massimo di offerte."
L.gearOfferPublished = "Offerta pubblicata per 24 ore."
L.gearOfferRemoved = "Offerta ritirata."
L.gearOwnRow = "%s · La tua offerta"
L.gearOfferedBy = "Offerto da %s"
L.upgradeCompare = "Confronta"
L.upgradeInput = "Seleziona l’oggetto che vuoi confrontare."
L.upgradeInstructions = "Confronta un oggetto con quello che indossi."
L.upgradePickOrDrop = "Scegli o trascina un oggetto"
L.upgradeEquipped = "Equipaggiato"
L.upgradeCandidate = "Da confrontare"
L.upgradeEmptySlot = "Slot libero"
L.upgradeTwoHanded = "Due mani"
L.upgradeOffhandCovered = "Occupata dall’arma a due mani"
L.upgradeModes = {
    auto = "Ruolo automatico",
    TANK = "Tank",
    HEALER = "Healer",
    physical = "DPS fisico",
    caster = "DPS magico",
    feralBear = "{Ferale|Feral} · {Orso|Bear} (Tank)",
    feralCat = "{Ferale|Feral} · {Felino|Cat} (DPS)",
    retribution = "{Paladino|Paladin} · {Castigo|Retribution}",
    warriorArms = "{Guerriero|Warrior} · {Armi|Arms}",
    warriorFury = "{Guerriero|Warrior} · {Furia|Fury}",
    warriorProtection = "{Guerriero|Warrior} · {Protezione|Protection}",
    paladinHoly = "{Paladino|Paladin} · {Sacro|Holy}",
    paladinProtection = "{Paladino|Paladin} · {Protezione|Protection}",
    hunterBeast = "{Cacciatore|Hunter} · {Affinità Animale|Beast Mastery}",
    hunterMarksman = "{Cacciatore|Hunter} · {Precisione di Tiro|Marksmanship}",
    hunterMelee = "{Cacciatore|Hunter} · {Sopravvivenza|Survival} · mischia",
    hunterSurvival = "{Cacciatore|Hunter} · {Sopravvivenza|Survival}",
    rogueAssassination = "{Ladro|Rogue} · {Assassinio|Assassination}",
    rogueCombat = "{Ladro|Rogue} · {Combattimento|Combat}",
    rogueSubtlety = "{Ladro|Rogue} · {Scaltrezza|Subtlety}",
    priestDiscipline = "{Sacerdote|Priest} · {Disciplina|Discipline}",
    priestHoly = "{Sacerdote|Priest} · {Sacro|Holy}",
    priestShadow = "{Sacerdote|Priest} · {Ombra|Shadow}",
    shamanElemental = "{Sciamano|Shaman} · {Elementale|Elemental}",
    shamanEnhancement = "{Sciamano|Shaman} · {Potenziamento|Enhancement}",
    shamanRestoration = "{Sciamano|Shaman} · {Rigenerazione|Restoration}",
    mageArcane = "{Mago|Mage} · {Arcano|Arcane}",
    mageFire = "{Mago|Mage} · {Fuoco|Fire}",
    mageFrost = "{Mago|Mage} · {Gelo|Frost}",
    warlockAffliction = "{Stregone|Warlock} · {Afflizione|Affliction}",
    warlockDemonology = "{Stregone|Warlock} · {Demonologia|Demonology}",
    warlockDestruction = "{Stregone|Warlock} · {Distruzione|Destruction}",
    druidBalance = "{Druido|Druid} · {Equilibrio|Balance}",
    druidRestoration = "{Druido|Druid} · {Rigenerazione|Restoration}",
    pvpCarrier = "{Ferale|Feral} · Portabandiera · PvP",
}
L.upgradeUsingScale = "Valutato per: %s"
L.upgradeArmorMismatch =
    "{Tipo di armatura|Tipo di Armor} diverso da quello consigliato per la build (puoi comunque indossarla)."
L.upgradeLighterArmor =
    "{Armatura più leggera|Armor più leggera} di quella consigliata: conviene lo stesso, anche contando {l’armatura|l’Armor} in meno."
L.upgradeArmorConditional = "Controlla nella descrizione dell’oggetto di poterlo indossare."
L.upgradeEligibilityUnknown =
    "Apri la descrizione dell’oggetto e controlla che il personaggio possa indossarlo."
L.upgradeRequiredLevel = "Richiede il livello %d"
L.upgradeRawStat = "%s %s"
L.upgradeShieldBlockValue = "{Valore di blocco|Block Value} (non conta nel punteggio): %s » %s"
L.upgradeShieldBlockDelta = " (%s)"
L.upgradeUnknownSet = "Set dell’equipaggiamento"
L.upgradeHideEffects = "Nascondi effetti"
L.upgradeAvailableNow = "Disponibili ora"
L.upgradeToAcquire = "Da ottenere"
L.upgradePersonalReading = "Cerco le migliorie per il tuo equipaggiamento…"
L.upgradePersonalEmpty = "Nessuna miglioria trovata."
L.upgradePilotEmpty = "Nessuna miglioria trovata."
L.upgradeBagCopy = "Nelle borse"
L.upgradeBankCopy = "In banca (visitata %s)"
L.upgradeBankUncertain = "In banca"
L.upgradeBankSeen = "Come alla tua ultima visita: %s."
L.upgradeBagSlot = "Borsa"
L.upgradeUnknownSlot = "Slot in lettura"
L.upgradeViewQuest = "Vedi missione"
L.upgradeViewDungeon = "Vedi dungeon"
L.upgradeLoading = "Sto caricando l’oggetto e il tuo profilo…"
L.upgradeItemUnreadable = "Il gioco non ha ancora caricato questo oggetto. Riprova o scegline un altro."
L.upgradeUnsupported = "Questo tipo di oggetto non si può ancora confrontare."
L.upgradeIneligible = "Non puoi indossare questo oggetto."
L.upgradeNoEquipment = "Sto leggendo il tuo equipaggiamento…"
L.upgradeNotComparable = "Questo oggetto non si può confrontare con quello che indossi."
L.upgradeBagLocal = "Puoi confrontare solo le borse del personaggio con cui giochi."
L.upgradeBagUnknown = "Il gioco sta caricando la borsa: riprova tra poco."
L.upgradeBagFamily = "Non hai borse dello stesso tipo da sostituire."
L.upgradeBagUsed = "Posti occupati nella borsa attuale: %d"
L.upgradeBagOccupied = "Prima di sostituirla, libera alcuni posti."
L.upgradeNormalBag = "Borsa %d"
L.upgradeReagentBag = "Borsa dei reagenti"
L.upgradeEffects = "Effetti e rinforzi"
L.upgradeEffectEquipped = "Equipaggiato · %s"
L.upgradeEffectCandidate = "Proposto · %s"
L.upgradeEffectCounted = "già nel punteggio"
L.upgradeEffectKind = { enchant = "Incanto: %s", trigger = "Effetto: %s", socket = "Castone: %s" }
L.upgradeEnchantAbsent = "Incanto permanente: nessuno"
L.upgradeEnchantObserved = "Incanto permanente: n. %d"
L.upgradeEnchantStat = "Incanto · %s %s (non conta nel confronto)"
L.upgradeRank = "Grado di potenziamento: %d / %d"
L.upgradeTemporaryInactive = "Nessun incanto temporaneo su %s"
L.upgradeTemporary = "Incanto temporaneo attivo su %s"
L.upgradeSetComplete = "%s · pezzi indossati da %d a %d"
L.upgradeSetActivated = "si attiva"
L.upgradeSetDeactivated = "si disattiva"
L.upgradeSetThreshold = "Bonus a %d pezzi: %s"
L.upgradeSetContribution = "Bonus del set: %s punti"
L.upgradeSetPartial = "%s · pezzi visti da %d a %d"
L.upgradeEmpty = "Nessun risultato."
L.upgradeMember = "Profilo di %s"
L.upgradeUniqueConditional = "Potrebbe essere unico: controlla di non averne già uno indossato."
L.upgradeHandConditional = "Il risultato dipende da cosa tieni nell’altra mano."
L.upgradePositive = "Miglioria"
L.upgradeNegative = "Peggioramento"
L.upgradeEqual = "Punteggio equivalente"
L.upgradeSpeed = "Velocità arma: %s s · attuale %s"
L.upgradeStat = "%s: %s (%s punti)"
L.upgradeCapLine = "%s: %s%% ora, %s%% con l’oggetto (contro i boss basta %s%%)"
L.upgradeCapStats = { hit = "{Impatto|Hit Chance}", expertise = "{Perizia|Expertise}" }
L.upgradeRatingStats = {
    dodge = "{Schivata|Dodge}",
    hit = "{Impatto|Hit Chance}",
    crit = "{Probabilità di critico|Crit Chance}",
    haste = "{Celerità|Haste}",
}
L.upgradeRecipientLevel = "livello medio degli slot sostituiti %.2f"
L.upgradeRecipientRelative = "beneficio confrontabile"
L.upgradeRecipientPercent = "%s%%"
L.upgradeStats = {
    strength = "{Forza|Strength}",
    agility = "{Agilità|Agility}",
    stamina = "{Tempra|Stamina}",
    intellect = "{Intelletto|Intellect}",
    spirit = "{Spirito|Spirit}",
    attackPower = "{Potenza d’attacco|Attack Power}",
    rangedAttackPower = "{Potenza d’attacco a distanza|Ranged Attack Power}",
    feralAttackPower = "{Potenza d’attacco in forma ferale|Feral Attack Power}",
    spellPower = "{Potenza magica|Spell Power}",
    spellDamage = "{Danni magici|Spell Damage}",
    holyDamage = "{Danni sacri|Holy Damage}",
    fireDamage = "{Danni da fuoco|Fire Damage}",
    natureDamage = "{Danni da natura|Nature Damage}",
    frostDamage = "{Danni da gelo|Frost Damage}",
    shadowDamage = "{Danni da ombra|Shadow Damage}",
    arcaneDamage = "{Danni arcani|Arcane Damage}",
    spellPiercing = "{Penetrazione magica|Spell Piercing}",
    physicalDamage = "{Danni fisici|Physical Damage}",
    healing = "{Cure|Healing}",
    crit = "{Critico|Crit}",
    hit = "{Indice d’impatto|Hit Rating}",
    expertise = "{Perizia|Expertise}",
    haste = "{Celerità|Haste}",
    defense = "{Difesa|Defense}",
    dodge = "{Schivata|Dodge}",
    parry = "{Parata|Parry}",
    blockRating = "{Indice di blocco|Block Rating}",
    blockValue = "{Valore di blocco|Block Value}",
    mana = "{Rigenerazione mana|Mana Regeneration}",
    armor = "{Armatura|Armor}",
    weaponDps = "{Danni al secondo dell’arma|Weapon DPS}",
    weaponHit = "Danno medio per colpo dell’arma",
    weaponTalent = "Talento per quest’arma",
    attackSpeed = "{Velocità d’attacco|Attack Speed}",
    spellHit = "{Impatto degli incantesimi|Spell Hit}",
    spellCrit = "{Critico degli incantesimi|Spell Crit}",
    rangedHit = "{Impatto a distanza|Ranged Hit}",
    rangedCrit = "{Critico a distanza|Ranged Crit}",
    physicalCrit = "{Critico in mischia e a distanza|Melee e Ranged Crit}",
    meleePower = "Danni aggiunti in mischia",
    reflected = "Danni a chi ti colpisce",
    fightMana = "Mana dai tuoi attacchi",
    survival = "Danni evitati e cure su di te",
    healerMana = "Mana per le cure",
    tankPower = "Colpi da Tank",
    feralHit = "{Impatto in forma ferina|Feral Hit}",
    offhandHit = "{Impatto della mano secondaria|Off Hand Hit}",
    petAttack = "Danni del tuo famiglio",
    petSpell = "Danni del tuo famiglio",
    strike = "Danni diretti dell’oggetto",
}
L.upgradeComparePath = "Confronto"
L.upgradeRecipientsPath = "A chi serve"
L.upgradeChipMine = "Tutte le migliorie"
L.upgradeChipGuild = "In gilda"
L.upgradeChipArtisans = "Dagli artigiani"
L.upgradeGroupBy = "Raggruppa:"
L.upgradeGroupSource = "Per fonte"
L.upgradeGroupSlot = "Per slot"
L.upgradeColumns = {
    best = "Miglior opzione",
    slot = "Slot",
    replaces = "Al posto di",
    gain = "Guadagno",
}
L.upgradeSources = {
    dungeon = "Dungeon",
    quest = "Missioni",
    artisan = "Artigiani della gilda",
    guild = "In gilda",
    event = "Eventi",
    reputation = "Reputazione",
    craft = "Fabbricazione",
    recipe = "Da fabbricare",
    vendor = "Mercanti",
    world = "Nel mondo",
    pvp = "Giocatore contro giocatore",
    bags = "Nelle borse",
    bank = "In banca",
    other = "Altre fonti",
}
L.upgradeGroupOne = "1 miglioria"
L.upgradeGroupMany = "%d migliorie"
L.upgradeDetailTitle = "Dettaglio"
L.upgradeDetailPick = "Seleziona un oggetto della lista."
L.upgradeDetailClose = "Chiudi"
L.upgradeRoleShort = { TANK = "Tank", HEALER = "Healer", physical = "Fisico", caster = "Magico" }
L.upgradeRoleDruid = {
    TANK = "{Orso|Bear}",
    HEALER = "Healer",
    physical = "{Gatto|Cat}",
    caster = "{Equilibrio|Balance}",
}
L.upgradeAutomaticPlain = "Automatica"
L.upgradeDetectedActive = "Attiva: %s"
L.upgradePreviousBuildLiveChecks = "Equipaggiabilità e capacità sono verificate sulla build attiva."
L.upgradeSecondBuild = "Seconda: %s"
L.upgradeSecondBuildUnknown = "Seconda build non letta"
L.upgradeManualNone = "Con questa build non trovo migliorie."
L.upgradeManualCaptionAll = "Migliorie per il profilo scelto"
L.upgradeManualCoverageSources =
    "Catalogo con armi, missioni del diario, artigiani, offerte di gilda, borse e banca: ricalcolati per il profilo."
L.upgradeManualEligibilityOwn =
    "Equip corrente; armi che sai usare e doppia impugnatura del personaggio attivo."
L.upgradePersonalPartialEmpty = "Nessuna miglioria per ora · oggetti letti: %d"
L.upgradeProbeStats = {
    holyResistance = "{Resistenza al Sacro|Holy Resistance}",
    fireResistance = "{Resistenza al Fuoco|Fire Resistance}",
    natureResistance = "{Resistenza alla Natura|Nature Resistance}",
    frostResistance = "{Resistenza al Gelo|Frost Resistance}",
    shadowResistance = "{Resistenza all’Ombra|Shadow Resistance}",
    arcaneResistance = "{Resistenza all’Arcano|Arcane Resistance}",
    attackPowerVsHumanoid = "{Potenza d’attacco contro umanoidi|Attack Power vs Humanoid}",
    attackPowerVsBeast = "{Potenza d’attacco contro bestie|Attack Power vs Beast}",
    attackPowerVsDemon = "{Potenza d’attacco contro demoni|Attack Power vs Demon}",
    attackPowerVsDragonkin = "{Potenza d’attacco contro dragoidi|Attack Power vs Dragonkin}",
    attackPowerVsElemental = "{Potenza d’attacco contro elementali|Attack Power vs Elemental}",
    attackPowerVsGiant = "{Potenza d’attacco contro giganti|Attack Power vs Giant}",
    attackPowerVsMechanical = "{Potenza d’attacco contro le unità meccaniche|Attack Power vs Mechanical}",
    attackPowerVsUndead = "{Potenza d’attacco contro non morti|Attack Power vs Undead}",
}
L.upgradeProbeRatingStats = {
    expertise = "{Perizia|Expertise}",
    parry = "{Probabilità di parata|Parry Chance}",
    blockRating = "{Probabilità di blocco|Block Chance}",
}

-- The comparison of two pieces.
L.comparisonUnknown = "–"
L.comparisonPoints = "%s punti"
L.comparisonCapacity = "%s posti"
L.comparisonTinyPositive = "miglioria minima"
L.comparisonTinyNegative = "peggioramento minimo"
L.comparisonTiny = "Differenza minima"
L.comparisonCapacityPositive = "Più posti"
L.comparisonCapacityNegative = "Meno posti"
L.comparisonEqualCapacity = "Stessi posti"
L.comparisonSummary = "%s · %s (punteggio da %s a %s)"
L.comparisonBagSummary = "%s · %s (capienza da %s a %s)"
L.comparisonUpdating = "In aggiornamento"
L.comparisonGeneric = "valori generici del ruolo"
L.comparisonInferred = "build dedotta"
L.comparisonProfile = "talenti non considerati"
L.comparisonSimulation = "build scelta: %s"
L.comparisonAlternativeDetail = "Alternativa (%s): %s (da %s a %s)."
L.comparisonVersus = "vs"
L.comparisonCaption = "per la tua build · %s"
L.comparisonStatsTitle = "Cosa cambia"
L.comparisonStatColumn = "Statistica"
L.comparisonDeltaColumn = "Differenza"
L.comparisonPointsColumn = "Punti"
L.comparisonShowHow = "Come è calcolato"
L.comparisonVerdict = "Verdetto"
L.comparisonBetterAs = "Conviene come %s"
L.comparisonWorseAs = "Peggiora come %s"
L.comparisonNoRole = "Non migliora nessun ruolo"
L.comparisonBetter = "Meglio"
L.comparisonWorse = "Peggio"
L.comparisonHideHow = "Nascondi il calcolo"
L.comparisonDataObserved = "Dati letti in gioco"
L.comparisonStriderKickMelee =
    "Strider Kick usa il danno dell’arma da mischia, non quello dell’arma a distanza."
L.comparisonArcaneMindIntellect = "L’{Intelletto|Intellect} tiene conto del bonus di Arcane Mind (+%s%%)."
L.comparisonHeartIntellect = "L’{Intelletto|Intellect} tiene conto del bonus di Heart of the Wild (+%s%%)."
L.comparisonSpiritualGuidance =
    "Lo {Spirito|Spirit} contribuisce al punteggio tramite {Guida Spirituale|Spiritual Guidance} (%s%%)."
L.comparisonLivingSpirit = "Lo {Spirito|Spirit} tiene conto del bonus di Living Spirit (+%s%%)."
L.comparisonAncestralKnowledge =
    "L’{Intelletto|Intellect} tiene conto del bonus di Ancestral Knowledge (+%s%%)."
L.comparisonMentalDexterity =
    "L’{Intelletto|Intellect} conta anche come {potenza d’attacco|Attack Power} grazie a Mental Dexterity."
L.comparisonMutilateDaggers = "Mutilate richiede un pugnale per mano: con questo cambio non potrai usarla."
L.comparisonReferenceAt = "Dati del confronto letti %s."
L.comparisonModelVersion = "Calcolo versione %s · livello del personaggio %s"
L.comparisonAgeOld = "Dati letti più di 24 ore fa: si aggiornano quando il personaggio entra in gioco."
L.comparisonEligibilityUnverified =
    "Controlla i requisiti nella descrizione dell’oggetto prima di prenderlo."
L.comparisonWandDpsUnweighted =
    "I danni della bacchetta sono mostrati a parte: non contano in questo punteggio."
L.comparisonBreakdown = "Da dove viene la differenza: oggetto %s · set %s · effetti %s punti."

-- The guide of one piece.
L.itemGuideKind = "Equipaggiamento · %s"
L.itemGuideGain = "%s · %s"
L.itemGuideSteps = "I passi"
L.itemGuideDone = "%d fatti su %d"
L.itemGuideDoneOne = "1 fatto su %d"
L.itemGuideGet = "Cosa ottieni"
L.itemGuideStats = "Le statistiche sono nel riquadro dell'oggetto: passa il mouse sull'icona."
L.itemGuideOther = "Altri modi per averlo"
L.itemGuideBrief = "In breve"
L.itemGuideOwned = "Ce l'hai: ti resta da indossarlo."
L.itemGuideWorn = "Lo indossi già."
L.itemGuideKinds = {
    dungeon = "Un dungeon si fa in cinque: un Tank, un Healer e tre DPS. Di solito porta via una serata. Se il pezzo non esce, il dungeon si può rifare.",
    quest = "La ricompensa di una missione è sicura: alla consegna scegli questo pezzo tra quelli proposti.",
    reputation = "Il mercante della fazione lo vende solo a chi ha il grado richiesto. La reputazione sale con le missioni, contro i nemici della fazione o nei suoi campi di battaglia: la guida della fazione dice dove conviene.",
    vendor = "Questo pezzo si compra da un mercante: servono solo le monete e il viaggio.",
    chain = "È la ricompensa di una lunga catena di missioni. Ogni parte prende un pezzo del primo set e in cambio ti fa scegliere la versione per la tua build. Mokvar vende le altre versioni solo a catena finita.",
    reals = "Pix Xizzix non accetta monete, solo Tarnished Undermine Real. Ne puoi tenere al massimo 165: spendili prima di riempire la scorta.",
    unpriced = "Questo pezzo lo ha un mercante: parlaci per vedere il prezzo. Può chiedere monete, altri oggetti o una missione già finita.",
    world = "Il bottino dei nemici del mondo dipende dalla fortuna. Se il pezzo è in vendita all'asta, spesso si fa prima a comprarlo.",
    recipe = "Lo crea chi ha la professione giusta. Di solito chi ordina porta i materiali e l'artigiano mette la ricetta.",
    pvp = "Si compra con l'Onore guadagnato combattendo contro altri giocatori, soprattutto nei campi di battaglia.",
    event = "È legato a un evento del gioco: si ottiene solo mentre l'evento è in corso.",
    guild = "Un gildano ce l'ha e lo offre. Scrivigli per accordarvi sulla consegna.",
}
L.itemStepLevel = "Raggiungi il livello %d"
L.itemStepLevelWear = "Raggiungi il livello %d per indossarlo"
L.itemStepLevelNow = "Sei al livello %d"
L.itemStepLevels = "Livelli %d-%d"
L.itemStepAccess = "Sblocca l'accesso a %s"
L.itemStepAccessOpen = "Apri i passi"
L.itemStepGroup = "Trova un gruppo per %s"
L.itemStepRaid = "Partecipa a un raid a %s"
L.itemStepDungeonOpen = "Prepara il dungeon"
L.itemStepDefeat = "Sconfiggi %s"
L.itemStepOpen = "Cerca %s"
L.itemStepTrash = "Sconfiggi i nemici comuni"
L.itemStepChance = "Lo lascia circa 1 volta su %d. Se non esce, si può riprovare."
L.itemStepAlways = "Lo lascia quasi sempre."
L.itemStepRetry = "Se non esce, si può riprovare."
L.itemStepPercent = "probabilità: %s"
L.itemStepBuy = "Compralo da %s"
L.itemStepStanding = "Arriva a %s con %s"
L.itemStepReputation = "Guida della reputazione"
L.questUnnamed = "una missione"
L.itemStepPassed = "%d missioni già fatte"
L.itemStepPassedNote = "Fatte"
L.itemStepTaken = "Presa"
L.itemStepMore = "Poi altre %d missioni"
L.itemStepNames = "%s e altre %d"
-- The map button of a quest says what the place is for (QuestLead).
L.questLeadMap = {
    offer = "Mostra dove si prende",
    active = "Mostra dove si fa",
    ready = "Mostra dove si consegna",
}
L.itemStepSeller = "Mostra il mercante"
L.itemStepSells = "Vende %s"
L.itemStepTake = "Prendi la missione %s"
L.itemStepFinish = "Completa %s"
L.itemStepWhere = "Dove: %s"
L.itemStepWhole = "La dà e la riprende %s"
L.itemStepReward = "Alla consegna scegli questo pezzo come ricompensa."
L.itemStepRank = "Raggiungi il grado JcJ %d"
L.itemStepHonor = "Raccogli %s Onore"
L.itemStepProfession = "Porta %s a %d"
L.itemStepNoProfession = "Non hai %s: solo chi ha la professione può indossarlo."
L.itemStepRecipe = "Impara la ricetta"
L.itemStepMaterials = "Raccogli i materiali"
L.itemStepCraft = "Crealo con %s"
L.itemStepAsk = "Fallo creare da chi ha %s"
L.itemStepMakers = "In gilda lo fa %s"
L.itemStepNoMakers = "Nessun artigiano della gilda ha segnato questa ricetta: lascia un ordine."
L.itemStepOrderOpen = "Vai agli ordini"
L.itemStepAuction = "Cercalo all'asta"
L.itemStepOrAuction = "Oppure cercalo all'asta"
L.itemStepAuctionHint = "Si vende tra giocatori: la disponibilità cambia ogni giorno."
L.itemStepOrHunt = "Oppure cercalo tra il bottino dei nemici"
L.itemStepHunt = "Cercalo tra il bottino dei nemici"
L.itemStepOrder = "Ordinalo a %s"
L.itemStepOrderHint = "I materiali si concordano tra voi."
L.itemStepOrderAction = "Ordina"
L.itemStepWrite = "Scrivi a %s"
L.itemStepWriteHint = "Lo ha offerto alla gilda."
L.itemStepWriteAction = "Contatta"
L.itemStepHave = "Procurati l'oggetto"
L.itemStepInBank = "È nella tua banca"
L.itemStepWear = "Indossalo"
-- What a merchant or a quest asks for besides money (PieceCosts).
L.itemStepPoints = "ti mancano %s punti"
L.itemStepRaise = "Per salire adesso: %s"
L.itemStepFirstSet = "Procurati %s"
L.itemStepFirstSetPiece = "il pezzo del primo set"
L.itemStepChain = "Vai avanti con la catena: %s"
L.itemStepChainAt = "Missione %d di %d"
L.itemStepHandIn = "Consegna %s"
L.itemStepChainChoose = "Dai il pezzo del primo set e scegli questo"
L.itemStepChainDone = "La catena di Mokvar è finita"
L.itemStepChainEnd = "Finisci la catena di Mokvar"
L.itemStepChainOther = "Alla consegna hai già scelto un’altra versione: questa si compra alla fine"
L.itemStepReals = "Raccogli %d Tarnished Undermine Real"
L.itemStepRealsQuest = "Prima di questa missione i Real raccolti potrebbero non contare"
L.itemStepRealsLeft = "Ne hai %d, te ne mancano %d"
L.itemStepRealsWhere = "Uno al giorno da quasi ogni boss. Un giro intero: %s"
L.itemStepGet = "Procurati %s"
L.itemStepRaidToken = "Lo lascia %s. Se non esce, si può riprovare."
L.itemStepFair = "Aspetta la {Fiera di Lunacupa|Darkmoon Faire}"
L.itemStepFairOpen = "È aperta adesso"
L.itemStepFairClosed = "Si consegna solo mentre è aperta: guarda in Eventi quando torna"
L.pieceReals = "%d Real"
L.pieceRealsHave = "Ne hai %d"
L.pieceChain = "Catena di Mokvar, parte %d di %d"
L.pieceChainAt = "Missione %d di %d: %s"
L.pieceChainOver = "Catena finita"
L.pieceRaidGiver = "di Loren Ravenlock, a Mount Hyjal"
L.pieceNotes = {
    tribute = "Nella cassa del tributo dopo King Gordok, lasciando vive tutte le guardie",
    book = "Lo lasciano i boss e i libri impolverati di Dire Maul, e si vende all'asta",
    deck = "Si compone con l'asso e le carte dal 2 all'8, da boss e nemici o all'asta",
    tickets = "Si ricevono con le consegne alla fiera: servono 60 consegne da 20 biglietti",
    dreams = "Una missione della catena si fa dentro Stratholme",
    korrak = "Si fa dentro Alterac Valley",
}
-- What each quest of the chain wants, in the order of PieceCostData.chain.
L.pieceChainNeeds = {
    "15 Silithus Venom Sample, 20 monete d'oro e i polsi del primo set",
    "Porta il contenitore a Mux Manascrambler, a Gadgetzan",
    "1 Delicate Arcanite Converter, 4 Greater Eternal Essence, 10 Stonescale Oil, 25 Volcanic Ash e 40 monete d'oro",
    "12 ectoplasmi a Silithus, 12 a Winterspring e 12 nelle Eastern Plaguelands",
    "Sconfiggi Magma Lord Bokk nelle Burning Steppes",
    "Compra la Fel Elemental Rod da Vi'el, a Winterspring: 40 monete d'oro",
    "Torna a Orgrimmar",
    "Cintura e guanti del primo set",
    "Trova Anthion Harmon davanti a Stratholme con l'Extra-Dimensional Ghost Revealer",
    "Salva Ysida a Stratholme: Baron Rivendare va sconfitto entro 45 minuti",
    "Porta il medaglione di Ysida ad Anthion",
    "3 Dark Iron Bar, 20 Enchanted Leather, 3 Mooncloth e 4 Cured Rugged Hide",
    "Parla con Falrin Treeshaper nella biblioteca di Dire Maul",
    "25 Ogre Warbeads dagli ogre di Dire Maul o Blackrock Spire",
    "1 Jeering Spectre's Essence da Dire Maul West, 4 Dark Rune e 8 Large Brilliant Shard",
    "Sfida Theldren nell'arena di Blackrock Depths",
    "Stivali, gambali e spalle del primo set",
    "Trova Bodley davanti a Blackrock Spire",
    "Tre braci da Lord Incendius, Pyroguard Emberseer ed Executor Asharell, più l'Hallowed Brazier: 120 monete d'oro, con Argent Dawn Honored",
    "I componenti che chiede Bodley",
    "Evoca il boss che ti indica Bodley e prendi la metà sinistra dell'amuleto",
    "20 Bloodkelp dai naga di Alcaz Island",
    "I nuovi componenti che chiede Bodley",
    "Evoca il secondo boss e prendi la metà destra dell'amuleto",
    "40 Blackrock Bracer e 1 Flask of Supreme Power",
    "Sconfiggi Lord Valthalak a Upper Blackrock Spire",
    "Torna da Bodley",
    "Torna da Mokvar, a Orgrimmar",
    "Elmo e corazza del primo set",
}

-- "Come ottenerlo" of a piece (ItemSources).
L.worldGearProfessions = {
    [164] = "{Forgiatura|Blacksmithing}",
    [165] = "{Conciatura|Leatherworking}",
    [171] = "{Alchimia|Alchemy}",
    [197] = "{Sartoria|Tailoring}",
    [202] = "{Ingegneria|Engineering}",
    [333] = "{Incantamento|Enchanting}",
}
L.worldGearRecipe = "Chiedilo a un artigiano o cercalo all'asta."
L.worldGearOwnRecipe = "Puoi usarlo solo se lo crei tu."
L.worldGearRandom = "Bottino casuale: cercalo all'asta."
L.worldGearAnywhere = "Nemici di molte zone"
L.worldGearPvp = "Ricompense JcJ"
L.howTo = {
    from = "Chi lo lascia",
    inside = "Si trova in",
    where = "Dove",
    chance = "Probabilità",
    sells = "Chi lo vende",
    price = "Prezzo",
    auction = "Asta",
    quest = "Missione",
    questLevel = "Livello minimo",
    questFirst = "Prima",
    questStart = "Parti da",
    questState = "Situazione",
    reputation = "Reputazione",
    needs = "Serve",
    rank = "Grado JcJ",
    seal = "Versione epica",
    make = "Puoi farlo?",
    profession = "Professione",
    guild = "In gilda lo fa",
    pattern = "Ricetta",
}
L.howToRandom = "Bottino casuale: nessun nemico lo lascia di preciso, quindi conviene comprarlo all'asta."
L.howToRandomBound = "Bottino casuale: nessun nemico lo lascia di preciso."
L.howToLevels = "Nemici di livello %d-%d"
L.howToHardlyEver = "meno dello 0,1%"
L.howToLevel = "Nemici di livello %d"
L.howToTrash = "I nemici comuni"
L.howToCreature = { [1] = "élite", [2] = "raro élite", [3] = "boss", [4] = "raro" }
L.howToCreatureLevel = "livello %s"
L.howToPriceUnseen = "Lo vedi quando parli con il mercante"
L.howToAuctionPrice = "circa %s"
L.howToAuctionSearch = "Si vende: cercalo all'asta"
L.howToQuestBefore = "%d missioni da completare"
L.howToQuestBeforeOne = "1 missione da completare"
L.howToStandingNow = "Ora sei %s"
L.howToHonor = "%s Onore"
L.howToMarks = "%d Marchi di %s"
L.howToDarkspear = "Darkspear Islands"
L.howToRank = "Grado %d"
L.howToSeal = "Migliora il pezzo raro con un sigillo da %s Onore (grado %d)"
L.howToMake = {
    yes = "Sì, conosci già la ricetta",
    recipe = "Non ancora: ti manca la ricetta",
    rank = "Non ancora: ti mancano la ricetta e %d punti di %s",
    rankOne = "Non ancora: ti mancano la ricetta e 1 punto di %s",
    unread = "Apri %s una volta: così l'addon legge le ricette che conosci",
    profession = "No, non hai %s",
}
L.howToRankNow = "Ora sei a %d"
L.howToGetRecipe = "Come ottenere la ricetta"
L.howToMaterials = "Materiali"
L.howToTrainer = "La insegnano i maestri di %s"
-- What else to know, by key of ItemSourceData.things.
L.howToNotes = {
    o179697 = "Compare ogni 3 ore, da mezzanotte (ora del server), al centro dell'arena. Lo prende chi riesce ad aprirlo: servono 10 secondi senza subire danni.",
}
L.howToMap = "Mostra sulla mappa"
L.howToMapRecipe = "Mostra dove prendere la ricetta"
L.howToMapPoints = "%s: i punti sono dove si trovano."
L.howToMapPoint = "%s: il punto è dove si trova."
L.howToMapRare = "%s: può comparire in uno di questi punti."
L.howToMapTip = "Clicca per ingrandire la mappa."
L.howToBrief = {
    yes = "Puoi farlo",
    recipe = "Ti manca la ricetta",
    profession = "Da un artigiano",
}

-- Rewards of quests, factions and events (RewardEquipmentReader).
L.rewardMissingObservation = "Apri la professione in gioco per leggere il dato."
L.rewardEquipment = "Equipaggiamento"
L.rewardScholomanceGate = "Cancello esterno: basta che un membro del gruppo lo apra con la Skeleton Key."
L.rewardGroupDungeonLoot = "%s · Dungeon di gruppo · possibile bottino di %s"
L.rewardSourceState = {
    ready = "Fattibile ora",
    locked = "Da sbloccare",
    unknown = "Guarda i requisiti",
}
L.rewardEquipmentAllSources = "Tutte"
L.rewardSourceKind = {
    dungeon = "Dungeon",
    craft = "Fabbricazione",
    reputation = "Reputazione",
    event = "Evento",
    quest = "Missione",
    recipe = "Da fabbricare",
    vendor = "Mercante",
    world = "Nel mondo",
    pvp = "JcJ",
}
L.rewardTwilightQuest = "Tome of Twilight"
L.rewardTwilightChoice = "Consegna la missione e scegli Indoctrinated Choker come ricompensa."
L.rewardHermitQuest = "Work Well Done"
L.rewardFairywingQuest = "A Fine Mess"
L.rewardFairywingChoice =
    "Nel diario: da consegnare a Scooty, Booty Bay. Scegli questo oggetto come ricompensa."
L.rewardHermitChoice =
    "Nel diario: da consegnare a Ketharas, {Monte Hyjal|Mount Hyjal}. Scegli questo oggetto come ricompensa."
L.rewardDarkmoonObservedOffer =
    "Durante la {Fiera di Lunacupa|Darkmoon Faire}, consegna %d biglietti premio a Gelvas Grimegate."
L.rewardDarkmoonCountUnknown = "Apri le borse per contare i biglietti premio."
L.rewardDarkmoonCount = "Biglietti premio nelle borse: %d / %d."
L.rewardDarkmoonShort = "Mancanti: %d."
L.rewardDarkspearUnknown =
    "Darkspear Raiders: serve {Osannato|Exalted}. Apri la scheda Reputazione del personaggio per leggere il grado."
L.rewardDarkspearRankMissing = "Darkspear Raiders: manca il grado {Osannato|Exalted}."
L.rewardDarkspearRankMet = "Darkspear Raiders: grado {Osannato|Exalted} raggiunto."
L.rewardDarkspearObservedVendor = "Lo vende un mercante dell’{Orda|Horde} in The Barrens."
L.rewardEverlookUnknown =
    "Everlook: serve {Alleato|Friendly}. Apri la scheda Reputazione del personaggio per leggere il grado."
L.rewardEverlookRankMissing = "Everlook: manca il grado {Alleato|Friendly}."
L.rewardEverlookRankMet = "Everlook: grado raggiunto."
L.rewardEverlookObservedOffer = "Winterspring · costa 5 oro 84 argento 16 rame (scorte limitate)."
L.rewardBlacksmithing = "{Forgiatura|Blacksmithing}"
L.rewardCraftMissing =
    "Nelle borse mancano: {Lingotto d’Acciaio|Steel Bar} ×%d, {Pietra da Molatura Solida|Solid Grinding Stone} ×%d."
L.rewardCraftRequirementsUnknown = "Materiali in borsa; controlla gli altri requisiti nella professione."
L.rewardDungeonBossDrop = "Lo lascia un boss del dungeon, non sempre."
L.rewardMissingExternalEvidence = "Su questa ricompensa non abbiamo ancora dati certi."

-- Raid di gilda: readiness for the raids.
L.goalsKicker = "Prossimo raid"
L.goalsKickerNone = "Raid di gilda"
L.goalsNoDate = "Nessuna uscita in calendario"
L.goalsWhen = "%s · raid da %d, lo guida %s"
L.goalsGuide = "Guida del raid"
L.goalsEvent = "Vedi l’evento"
L.goalsPlan = "Metti in calendario"
L.goalsSquad = "Squadra"
L.goalsAverage = "In media %d%% del bis pre-raid"
L.goalsRead = "Profili letti: %d su %d"
L.goalsPercent = "%d%% del bis pre-raid"
L.goalsShare = "%d%%"
L.goalsSlots = {
    Finger0Slot = "{Anelli|Rings}",
    Finger1Slot = "{Anelli|Rings}",
    Trinket0Slot = "{Monili|Trinkets}",
    Trinket1Slot = "{Monili|Trinkets}",
    MainHandSlot = "{Arma|Weapon}",
}
L.goalsNow = "Ora"
L.goalsEmpty = "Posto vuoto"
L.goalsPlaces = { frostwolf = "Frostwolf Clan, grado {Osannato|Exalted}" }
L.goalsOwnState = {
    reading = "Sto confrontando i tuoi pezzi con il pre-raid BIS.",
    level = "Assegna i talenti: il percorso dipende dalla build. Fino al livello 60 i consigli migliori sono in Equipaggiamento.",
    profile = "Sto leggendo cosa indossi.",
    build = "Assegna i talenti: il percorso dipende dalla build.",
}
L.goalsTotal = "Dove si può migliorare di più"
L.goalsOf = "%d su %d"
L.goalsLack = "manca a %d su %d"
L.goalsSeatsOne = "ne manca 1"
L.goalsSeatsMissing = "ne mancano %d"
L.goalsSeatsFull = "al completo"
L.goalsShared =
    "Contano i pezzi addosso, in borsa e in banca; di chi ha una versione precedente, solo quelli addosso. Il dettaglio per nome lo vedono gli ufficiali."
L.goalsNext = "%s: %s"
L.goalsDetails = "Dettaglio della squadra"
L.goalsDetailsHint = "visibile solo agli ufficiali"
L.goalsImproves = "Da migliorare: %s"
L.goalsMemberDone = "Ha già il bis pre-raid"
L.goalsMemberNear = "Mancano solo piccoli miglioramenti"
L.goalsMemberState = {
    reading = "Confronto in corso",
    level = "Non è ancora al livello 60",
    profile = "Profilo non ancora ricevuto: arriva quando entra con Viperium",
    build = "Talenti non ancora ricevuti: arrivano quando entra con Viperium",
}
-- Who is ready for a raid of ten (RaidReady).
L.raidPrepared = {
    count = "Pronti: %d su %d",
    unknown = "non noti: %d",
    ready = "Pronto",
    lacks = "Manca: %s",
    untold = "Non noto: %s",
    parts = { level = "livello 60", access = "accesso", gear = "equipaggiamento" },
    about = "È pronto chi è al livello 60, ha l’accesso al raid e un equipaggiamento sufficiente per la sua build.",
}
L.goalsNone = "Nessun raid in calendario"
L.goalsOthers = "Altri obiettivi"
L.goalsLevel = "%d membri al livello %d"
L.goalsLevelCount = "Adesso %d su %d"
L.goalsCraft = "%s a 300"
L.goalsCraftCount = "%s è a %d"

-- Who can enter the next raid: GoalsEntry.lua.
L.raidEntry = {
    title = "Chi può entrare %s",
    ready = "%d nel roster al 60",
    guests = "%d nel roster al 60 e %d da fuori",
    no = { "uno non viene", "%d non vengono" },
    silent = { "di uno non si sa ancora", "di %d non si sa ancora" },
    free = { "può entrare", "possono entrare" },
    freeBoth = "con l’accesso e la settimana libera",
    freeItem = "con l’accesso",
    freeWeek = "con la settimana libera",
    lacks = "senza l’amuleto",
    lacksInfo = "Drakefire Amulet ancora da prendere",
    items = "con il Brooch",
    itemsInfo = "ne basta uno, per i boss finali",
    busy = { "già impegnato", "già impegnati" },
    busyInfo = {
        onyxiasLair = "Onyxia già uccisa con un altro gruppo",
        other = "Raid già iniziato con un altro gruppo",
    },
    begun = { onyxiasLair = "già uccisa", other = "già iniziato" },
    untilDay = "%s, fino a %s",
    steps = { "amuleto: %d passo su %d", "amuleto: %d passi su %d" },
    unknown = "accesso non noto",
    shared = "L’accesso e la settimana si conoscono solo di chi usa Viperium.",
}

-- At the door of a raid with a group of others, in the week of the one of the guild.
L.raidElsewhere = {
    title = "%s c’è con la gilda",
    text = "Se uccidi un boss con questo gruppo, %s non potrai entrare con noi.",
    days = { "Manca 1 giorno", "Mancano %d giorni" },
    answers = {
        C = "sei tra chi viene",
        R = "sei di riserva",
        U = "hai risposto «Forse»",
        none = "non hai ancora risposto",
    },
    done = "Ho capito",
    see = "Vedi l’evento",
}

-- The probe labels join the stat tables the comparison views read.
for key, label in pairs(L.upgradeProbeStats) do
    L.upgradeStats[key] = label
end
for key, label in pairs(L.upgradeProbeRatingStats) do
    L.upgradeRatingStats[key] = label
end
