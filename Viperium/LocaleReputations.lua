local _, addon = ...
local L = addon.L

-- Italian texts of the reputation guide. The steps follow the order of
-- ReputationGuide.lua; names of quests, items and NPCs stay as in the game.
L.reputations = "Reputazioni"
L.reputationLater = "Più avanti"
L.reputationFactions = "Fazioni"
L.reputationFilters = { useful = "Utili a te", started = "In corso", all = "Tutte e %d" }
L.reputationUsefulCount = "%d con ricompense utili a te"
L.reputationNoneStarted = "Nessuna reputazione in corso. Apri una fazione per vedere come iniziare."
L.reputationNoneUseful = "Per ora nessuna fazione ha ricompense nuove per te."
L.reputationCard = "%d ricompense a %s"
L.reputationCardOne = "1 ricompensa a %s"
L.reputationCardDone = "Tutte le ricompense sbloccate"
L.reputationOpens = "Cosa ti apre %s"
L.reputationStepsTitle = "I passi"
L.reputationHere = "Sei qui"
L.reputationIn = "tra %s punti"
L.reputationGainPoints = "%s punti"
L.reputationVendorMap = "Mappa del venditore"
L.reputationFromLevel = "Dal livello %d"
L.reputationUnknown = "Da iniziare"
L.reputationStandings =
    { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
L.reputationMissing = "%s punti a %s"
L.reputationRewards = "Ricompense"
L.reputationMine = "Per me"
L.reputationEveryone = "Tutte"
L.reputationMineCount = "%d per te su %d"
L.reputationAllCount = "%d ricompense"
L.reputationAllCountOne = "1 ricompensa"
L.reputationAllRewards = "Vedi tutte (%d) ›"
L.reputationNothingMine = "Nessuna ricompensa per la tua classe e le tue professioni. Guarda in Tutte."
L.reputationReached = "Raggiunto"
L.reputationVersions = "Versioni per livello"
L.reputationOtherClass = "Non per la tua classe"
L.reputationOtherSkill = "Serve %s"
L.reputationUsable = "Adatta al tuo personaggio"
L.reputationBack = "Ricompense"
L.reputationRecipe = "Ricetta"
L.reputationConsumables = "Consumabili"
L.reputationNoRewards = "Nessun'altra ricompensa per te."
L.reputationTimes = "ancora %d volte circa"
L.reputationOnce = "una volta sola"
L.reputationStepLevel = "dal livello %d"
L.reputationStepFrom = "da %s"
L.reputationMap = "Mostra sulla mappa"
L.reputationVendor = "Venditore: %s"
L.reputationPrice = "Prezzo: circa %s"
L.reputationPriceSeen = "Prezzo: %s"
L.reputationPriceEach = "%s l'uno"
L.reputationPriceToken = "Prezzo: %d × %s"
L.reputationPriceQuest = "Dalla missione %s"
L.reputationItemLoading = "Oggetto in caricamento…"
L.reputationPageLoading = "Preparo le reputazioni…"
L.reputationNeedSkill = "%s %d"
L.reputationNeedLevel = "livello %d"
L.reputationSkills = {
    [129] = "{Primo Soccorso|First Aid}",
    [164] = "{Forgiatura|Blacksmithing}",
    [165] = "{Conciatura|Leatherworking}",
    [171] = "{Alchimia|Alchemy}",
    [185] = "{Cucina|Cooking}",
    [197] = "{Sartoria|Tailoring}",
    [202] = "{Ingegneria|Engineering}",
    [333] = "{Incantamento|Enchanting}",
}
L.reputationBase = "Valori base: il gioco può mostrarne di diversi per bonus o aggiornamenti."

L.reputationGuide = {
    [2587] = {
        summary = "Ricette per le professioni e cavalcatura, con le casse trovate in giro.",
        steps = {
            "Raccogli una Waylaid Crate mentre fai missioni e porta la Shipping Label a Dokimi, a ovest di The Crossroads.",
            "You're Hired!: consegna 3 casse riempite. Riempile con il gruppo di materiali che ti costa meno.",
            "Special Deliveries: consegna 3 Craftsman's Writ ai clienti indicati nelle missioni.",
            "Compra le Forged Delivery Receipt (15 Favor), applicale alle casse vuote e consegnale a Dokimi.",
            "Consegna i Craftsman's Writ, 175, 225 o 300 punti l'uno: l'oggetto richiesto puoi crearlo, comprarlo o ordinarlo in gilda.",
        },
    },
    [470] = {
        summary = "Mantello, bracciali e gambali dal livello 20.",
        steps = {
            "Mending Old Wounds: consegna 40 Linen Cloth e 4 Empty Vial, solo finché sei sotto Neutral.",
            "Fai le missioni di Ratchet e dintorni.",
            "Elimina i pirati Southsea sulla Merchant Coast. Non colpire mai i Bruiser.",
            "Per salire ancora, dal 56 consegna The Gordok Ogre Suit a Dire Maul: nessuna ricompensa oltre Revered.",
        },
    },
    [21] = {
        summary = "Guanti, anello e stivali dal livello 30.",
        steps = {
            "Traitor to the Bloodsail: consegna 40 Silk Cloth e 4 Red Dye, solo finché sei sotto Neutral.",
            "Fai le missioni di Booty Bay e di Stranglethorn.",
            "Elimina i nemici della Venture Co. a Stranglethorn.",
            "Per salire ancora, dal 56 consegna The Gordok Ogre Suit a Dire Maul: nessuna ricompensa oltre Revered.",
        },
    },
    [369] = {
        summary = "Bracciali, spalle ed elmo dal livello 40.",
        steps = {
            "War at Sea: consegna 40 Mageweave Cloth e 4 Strong Flux, solo finché sei sotto Neutral.",
            "Fai le missioni di Gadgetzan e Tanaris.",
            "Elimina i pirati di Lost Rigger Cove, nell'est di Tanaris.",
            "Per salire ancora, dal 56 consegna The Gordok Ogre Suit a Dire Maul: nessuna ricompensa oltre Revered.",
        },
    },
    [577] = {
        summary = "Equipaggiamento dal livello 50 e {monili|Trinket} utili a Honored.",
        steps = {
            "Making Amends: consegna 40 Runecloth e 4 Coal, solo finché sei sotto Neutral.",
            "Fai le missioni di Everlook tra Winterspring, Feralas e Burning Steppes.",
            "Elimina i pirati di Lost Rigger Cove, a Tanaris: metà dei punti di Gadgetzan arriva anche qui.",
            "Dal 56 consegna The Gordok Ogre Suit a Dire Maul.",
        },
    },
    [2827] = {
        summary = "Anello, guanti e gambali dal livello 40. Le missioni del porto e delle altre città goblin portano a Honored.",
        steps = {
            "A Taste of the Sea: è la prima missione di Powderfuse Port.",
            "Continua con i pirati di Whizzbuzz e la catena di Friz Frazzlespark.",
            "Fai le missioni di Booty Bay, Gadgetzan ed Everlook: metà dei loro punti arriva anche qui.",
            "Dal 56 consegna The Gordok Ogre Suit a Dire Maul.",
        },
    },
    [889] = {
        summary = "Anelli, collana e arco dal Warsong Gulch.",
        steps = {
            "Quell the Silverwing Usurpers: consegna la prima Mark of Honor. Torna a ogni nuova fascia di livello.",
            "In partita porta le bandiere: ogni cattura vale 35 punti per tutta la squadra.",
            "Consegna 3 Mark of Honor per volta a un Horde Warbringer. Una vittoria ne dà 3, una sconfitta 1.",
        },
    },
    [510] = {
        summary = "{Monile|Trinket}, cinture, stivali e spalle da Arathi Basin.",
        steps = {
            "Cut Arathor Supply Lines: riporta una cassa di rifornimenti. Torna a ogni nuova fascia di livello.",
            "Gioca Arathi Basin: ogni 160 risorse valgono 10 punti, circa 120 a vittoria.",
            "Consegna 3 Mark of Honor per volta a un Horde Warbringer. Una vittoria ne dà 3, una sconfitta 1.",
        },
    },
    [2798] = {
        summary = "{Monili|Trinket}, anelli, mantello e armi dalle Darkspear Islands.",
        steps = {
            "Conflict at Darkspear Islands: consegna i primi 3 Mark of Honor. Una vittoria ne dà 3, una sconfitta 1.",
            "Continua a consegnare 3 Mark of Honor per volta.",
        },
    },
    [729] = {
        summary = "Cavalcatura e armi epiche dalla Alterac Valley.",
        steps = {
            "Prendi Proving Grounds e le altre missioni del campo prima di entrare in battaglia.",
            "Gioca Alterac Valley: torri, cimiteri, miniere e ufficiali danno punti a tutta la squadra.",
            "Consegna 3 Mark of Honor per volta a un Horde Warbringer. Una vittoria ne dà 3, una sconfitta 1.",
        },
    },
    [2787] = {
        summary = "Ricette di elmi e spalle a Friendly per chi ha 175 in una professione.",
        steps = {
            "Fai le missioni dei dungeon e, dal 48, Unstable Magic: dà l'Elemental Attractor.",
            "More Unstable Magic: consegna 5 Mote per volta, fino a Honored.",
        },
    },
    [576] = {
        summary = "Ricette per quasi tutte le professioni e un {monile|Trinket} a Exalted.",
        steps = {
            "Timbermaw Ally: parla con Grazle nel sud di Felwood. Non attaccare mai i Timbermaw.",
            "Fai le missioni dei Timbermaw tra Felwood, Azshara e Winterspring.",
            "Elimina i Deadwood (5 punti l'uno fino a Revered) e consegna 5 Deadwood Headdress Feather per volta.",
            "Ad Azshara, dopo The Legashi Threat, consegna 5 Severed Legashi Horn per volta.",
            "A Winterspring, dopo Winterfall Activity, consegna 5 Winterfall Spirit Beads per volta.",
        },
    },
    [59] = {
        summary = "Ricette di alto livello per cinque professioni.",
        steps = {
            "Fai le missioni di Thorium Point a Searing Gorge.",
            "Consegna a Burninate 2 Incendosaur Scale e 1 Coal con 4 Iron Bar, 4 Kingsblood o 10 Heavy Leather.",
            "Consegna 4 Dark Iron Residue per volta: cadono dai Dark Iron di Blackrock Depths.",
            "Consegna a Lokhtos, a Blackrock Depths, 10 Dark Iron Ore per volta. I materiali di Molten Core valgono di più.",
        },
    },
    [529] = {
        summary = "Ricette a Honored e Revered, mantelli di resistenza per i raid.",
        steps = {
            "Argent Dawn Commission: prendi il {monile|Trinket} al Bulwark e tienilo addosso contro i non morti.",
            "Elimina i non morti delle Plaguelands: 5 punti l'uno, fino a Friendly.",
            "Fai Scholomance e Stratholme: fino a Honored contano anche i nemici comuni, circa 450 punti a giro.",
            "Consegna le Scourgestone messe da parte e continua con i boss dei due dungeon.",
        },
    },
    [2747] = {
        summary = "Borsa da 18 posti a Honored, armi a Revered, {monile|Trinket} a Exalted.",
        steps = {
            "Balance Through Strength: elimina 9 Deadwood Den Guardian per Brerufa.",
            "Fai le missioni degli anziani e torna da loro a ogni traguardo.",
            "Beads for Brerufa: consegna 8 Deadwood Tribal Beads per volta. Tienine 15 per la borsa.",
        },
    },
    [609] = {
        summary = "Ricette con {resistenza alla natura|Nature Resistance} per sarti, fabbri e conciatori.",
        steps = {
            "Fai le missioni di Silithus: valgono circa 5.500 punti.",
            "Scouring the Desert: raccogli il Silithyst e portalo al campo dell'{Orda|Horde}.",
            "Evoca i Templar dell'Abyssal Council e consegna 3 Abyssal Crest per volta a Bor Wildmane.",
            "Elimina i cultisti Twilight, 1 punto l'uno fino a Honored.",
        },
    },
    [2765] = {
        summary = "Incantamenti e munizioni a Friendly, più pezzi artigianali equipaggiabili a Revered.",
        steps = {
            "The Staff of the Mountain: segui le missioni del {Monte Hyjal|Mount Hyjal} da Tiala Whitemane, fino a 1.250 punti.",
            "Entra a Hyjal Summit con la gilda: ogni nemico comune vale da 10 a 50 punti fino a Friendly.",
            "Continua con i boss di Hyjal Summit, 250 punti l'uno, ogni settimana.",
        },
    },
    [2819] = {
        summary = "Anelli da raid per ogni ruolo e la chiave dell'ala finale.",
        steps = {
            "Entra a Barrow Deeps con la gilda: ogni nemico comune vale circa 20 punti fino a Friendly.",
            "Continua con i primi cinque boss, 700 punti l'uno. A Honored puoi forgiare il Brooch of the Wardens.",
            "Consegna la Unsullied Owl Statuette, se la trovi.",
        },
    },
    [2758] = {
        summary = "Ricette, mascotte e titolo dalla Zephras Isle (serve il pacchetto Skyborne).",
        steps = {
            "Fai la catena di Lotheluum Starbreeze a Valanaar.",
            "More Al'Aketh Ears: consegna 5 Al'Aketh Cultist's Ear per volta.",
        },
    },
    [92] = {
        summary = "Ricette per incantatori, conciatori e sarti a Honored. Rivali dei Magram.",
        steps = {
            "Gelkis Alliance: parla con Gurda Wildmane a Ghost Walker Post.",
            "Elimina i centauri Magram: 20 punti l'uno. Tieni i Carved Centaur Totem.",
            "Buying Friendship: Gelkis, da Gurda Wildmane: 3.000 punti in una volta. Puoi farla con un clan solo.",
            "Fai le missioni del clan a Desolace e, dal livello 35, a Shen'dralas.",
            "Economic Warfare: consegna 5 Carved Centaur Totem per volta. Tienine 15 o 60 per la ricetta.",
        },
    },
    [93] = {
        summary = "Ricette per alchimisti, fabbri e ingegneri a Honored. Rivali dei Gelkis.",
        steps = {
            "Magram Alliance: parla con Gurda Wildmane a Ghost Walker Post.",
            "Elimina i centauri Gelkis: 20 punti l'uno. Tieni i Carved Centaur Totem.",
            "Buying Friendship: Magram, da Gurda Wildmane: 3.000 punti in una volta. Puoi farla con un clan solo.",
            "Fai le missioni del clan a Desolace e, dal livello 35, a Shen'dralas.",
            "Economic Warfare: consegna 5 Carved Centaur Totem per volta. Tienine 15 o 60 per la ricetta.",
        },
    },
    [630] = {
        summary = "Solo per l'{Orda|Horde}: la cavalcatura Venomhide Ravasaur a Exalted.",
        steps = {
            "Ravasaur Provisions: porta a Mor'vek 5 Diemetradon Meat e 5 Pterrordax Meat, quante volte vuoi.",
        },
    },
}

-- The complete guide of a reputation (ReputationJourney.lua): its chapters, its
-- quests and its sources of points. The words of each faction are in
-- LocaleReputationTowns.lua and LocaleReputationZones.lua.
L.reputationQuestsLeft = "Missioni fatte: %d su %d · altri %s punti"
L.reputationQuestsAll = "Missioni: tutte fatte"
L.reputationChapters = {
    overview = "In breve",
    path = "Percorso",
    quests = "Missioni",
    sources = "Dove fare punti",
    tips = "Consigli",
    people = "Personaggi",
    rewards = "Ricompense",
}
L.reputationChaptersShort = { sources = "Punti", people = "Persone" }
L.reputationChapterInfo = {
    path = "Tappa %d di %d",
    pathDone = "Completato",
    quests = "Fatte: %d su %d",
    sources = "%d ripetibili",
    noSources = "Solo missioni",
    noQuests = "Solo ripetibili",
}
L.reputationPhaseRange = "%s › %s"
L.reputationQuestsNow = "Missioni da fare adesso: %d"
L.reputationTimesShort = "%s volte"
L.reputationTimesShortOne = "1 volta"
L.reputationQuestLevel = "Livello %d"
L.reputationQuestFrom = "Da %s"
L.reputationQuestGroups = { group = "In gruppo", dungeon = "Dungeon", pvp = "PvP" }
L.reputationQuestStates = {
    open = "Da fare",
    unknown = "Da fare, se non le hai già fatte",
    locked = "Più avanti",
    done = "Fatte",
}
L.reputationQuestPoints = "Altri %s punti dalle missioni"
L.reputationQuestNone = "Nessuna missione da fare una volta sola: contano quelle ripetibili."
L.reputationSourceGain = "+%s"
L.reputationSourceLevel = "Dal livello %d"
L.reputationSourceFrom = "Da %s"
L.reputationSourceUpTo = "Fino a %s"
L.reputationSourceTimes = "Ancora %s volte per arrivare a %s"
L.reputationSourceTimesOne = "Ancora una volta per arrivare a %s"
L.reputationSourceItems = "%s × %s"
L.reputationSourceDone = "Non dà più punti"
L.reputationSourceNone = "Qui si sale con le missioni."
L.reputationJourney = {}
