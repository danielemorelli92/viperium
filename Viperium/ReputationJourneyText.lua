local _, addon = ...
local L = addon.L

-- Italian texts of the complete reputation guides, in the order of
-- ReputationJourney.lua. Names of quests, items, creatures and places stay
-- as in the game. Written by Viperium from the facts of the public guides
-- listed in docs/FOREVER-REPUTATIONS.md.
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

L.reputationJourney = {
    [2587] = {
        phases = {
            {
                "Le tre consegne iniziali",
                "Shipping Label, You're Hired! e Special Deliveries valgono 9.000 punti in tutto: da sole portano a Honored. Bastano 4 casse riempite e 3 Craftsman's Writ.",
            },
            {
                "Un ordine dopo l'altro",
                "Consegna i Craftsman's Writ che trovi e trasforma le casse vuote con le Forged Delivery Receipt.",
            },
            {
                "Solo per il Kodo",
                "Restano 21.000 punti. Ha senso se vuoi le redini del Pack Kodo: metti da parte anche 6.000 Merchant's Favor.",
            },
        },
        sources = {
            {
                "Craftsman's Writ",
                "Cadono dai nemici come buste sigillate. Journeyman vale 175 punti, Expert 225, Artisan 300. L'oggetto richiesto puoi crearlo, comprarlo o ordinarlo in gilda.",
            },
            {
                "Forged Delivery Receipt",
                "15 Favor l'una. Si applica a una cassa vuota, che diventa una consegna da 50 punti.",
            },
            {
                "Casse riempite",
                "Danno solo Favor, non reputazione. Un'Apprentice vale 5 o 10, una Journeyman 10 o 20, una Expert 15 o 30.",
            },
        },
        people = {
            "Consegna delle casse",
            "Mascotte, giocattolo e tabarda",
            "Forged Delivery Receipt",
            "Redini del Pack Kodo",
        },
        tips = {
            {
                "gold",
                "Scegli il gruppo più economico",
                "Ogni cassa accetta da 2 a 5 gruppi di materiali, e il prezzo può cambiare di dieci volte. Riempine uno solo.",
            },
            {
                "bag",
                "Non buttare le casse vuote",
                "Anche quelle che non ti conviene riempire valgono 50 punti con una Forged Delivery Receipt.",
            },
            {
                "warn",
                "Spedisci solo casse vuote",
                "Una cassa riempita si lega a te e non si può più dare a un altro personaggio.",
            },
            { "note", "I Favor si spendono, i punti no", "Comprare ricette non abbassa la reputazione." },
        },
    },
    [470] = {
        phases = {
            {
                "Torna amico della città",
                "Sotto Neutral, consegna le stoffe a Mupsi Shacklefridd. A Neutral la missione sparisce.",
            },
            {
                "Missioni di The Barrens",
                "Quelle di Ratchet e dintorni danno all'{Orda|Horde} circa 5.200 punti, quelle delle altre città goblin altri 7.600. Completa con i pirati Southsea sulla costa.",
            },
            {
                "Pirati della Merchant Coast",
                "Continua con i pirati. Una guida li dà validi per tutto Honored, un'altra dice che si fermano appena ci arrivi: controlla i primi.",
            },
            {
                "Solo per chi vuole Exalted",
                "Non ci sono ricompense oltre Revered. Restano le consegne di Feralas e Dire Maul, utili a tutte le città goblin.",
            },
        },
        sources = {
            { "Mending Old Wounds", "40 Linen Cloth e 4 Empty Vial. Solo se sei sotto Neutral." },
            {
                "Pirati Southsea",
                "Southsea Brigand e Cannoneer sulla Merchant Coast, livello 12-16. A sud di Ratchet ci sono Cutthroat e Privateer.",
            },
            {
                "The Gordok Ogre Suit",
                "A Dire Maul, da Knot Thimblejack: 4 Bolt of Runecloth, 8 Rugged Leather, 2 Rune Thread e 1 Ogre Tannin.",
            },
            {
                "Consegne di Zorbin Fandazzle",
                "A Feralas: 10 Miniaturization Residue o 6 Water Elemental Core per volta.",
            },
            {
                "Free Knot!",
                "Nel nord di Dire Maul libera Knot Thimblejack con una Gordok Shackle Key, che cade dai Gordok. Gli stessi punti vanno a tutte e cinque le città goblin.",
            },
        },
        people = { "Ricompense", "Stoffe, sotto Neutral" },
        tips = {
            {
                "warn",
                "Non toccare i Bruiser",
                "Ogni Ratchet Bruiser ucciso toglie 125 punti, e una parte la perdi anche nelle altre città goblin.",
            },
            {
                "time",
                "Falla al livello giusto",
                "I nemici troppo bassi per te danno meno reputazione. I pezzi in vendita sono di livello 20.",
            },
            {
                "bag",
                "Vale anche per le altre",
                "I punti fatti qui danno spesso una parte a Booty Bay, Gadgetzan, Everlook e Powderfuse.",
            },
        },
    },
    [21] = {
        phases = {
            {
                "Torna amico della città",
                "Sotto Neutral, consegna le stoffe al Bloodsail Traitor. A Neutral la missione sparisce.",
            },
            {
                "Missioni di Stranglethorn",
                "Quelle di Booty Bay danno all'{Orda|Horde} circa 5.900 punti. Con i 6.700 delle altre città goblin arrivi a Honored.",
            },
            {
                "Venture Co. di Stranglethorn",
                "Finite le missioni, elimina i nemici della Venture Co.: 5 punti l'uno.",
            },
            {
                "Solo per chi vuole Exalted",
                "Non ci sono ricompense oltre Revered. Restano le consegne di Feralas e Dire Maul.",
            },
        },
        sources = {
            { "Traitor to the Bloodsail", "40 Silk Cloth e 4 Red Dye. Solo se sei sotto Neutral." },
            { "Venture Co.", "Base Camp e Operations Center a Stranglethorn, livello 34-38." },
            {
                "Pirati Bloodsail",
                "Lungo la costa sud. Contano solo fino a Friendly. I capitani Firallon e Keelhaul valgono 25 punti.",
            },
            {
                "The Gordok Ogre Suit",
                "A Dire Maul, da Knot Thimblejack: 4 Bolt of Runecloth, 8 Rugged Leather, 2 Rune Thread e 1 Ogre Tannin.",
            },
            {
                "Consegne di Zorbin Fandazzle",
                "A Feralas: 10 Miniaturization Residue o 6 Water Elemental Core per volta.",
            },
            {
                "Free Knot!",
                "Nel nord di Dire Maul libera Knot Thimblejack con una Gordok Shackle Key, che cade dai Gordok. Gli stessi punti vanno a tutte e cinque le città goblin.",
            },
        },
        people = { "Ricompense", "Stoffe, sotto Neutral", "Missioni di Drowned City, nella locanda" },
        tips = {
            {
                "warn",
                "I Bloodsail non perdonano",
                "Ogni pirata ucciso toglie 25 punti con i Bloodsail, Stranglethorn Fever ne toglie 1.000. Se vuoi il loro titolo, decidi prima.",
            },
            {
                "warn",
                "Non toccare i Bruiser",
                "Ogni Booty Bay Bruiser ucciso toglie 125 punti, e una parte anche nelle altre città goblin.",
            },
            {
                "group",
                "Drowned City rende ovunque",
                "Le due missioni di Krazek danno 175 punti qui e da 125 a 150 in ognuna delle altre città goblin.",
            },
        },
    },
    [369] = {
        phases = {
            {
                "Torna amico della città",
                "Sotto Neutral, consegna le stoffe a Rumsen Fizzlebrack. A Neutral la missione sparisce.",
            },
            {
                "Missioni di Tanaris",
                "Quelle di Tanaris danno all'{Orda|Horde} circa 3.500 punti, quelle delle altre città goblin altri 8.300.",
            },
            {
                "Lost Rigger Cove",
                "I pirati della baia sono la via più veloce: 5 punti l'uno, e una parte va anche alle altre città.",
            },
            {
                "Solo per chi vuole Exalted",
                "Non ci sono ricompense oltre Revered. Restano le consegne di Feralas e Dire Maul.",
            },
        },
        sources = {
            { "War at Sea", "40 Mageweave Cloth e 4 Strong Flux. Solo se sei sotto Neutral." },
            {
                "Pirati di Lost Rigger Cove",
                "Nell'est di Tanaris, livello 44-45. Andre Firebeard vale 25 punti.",
            },
            {
                "Banditi Wastewander",
                "Waterspring Field, Wavestrider Beach e Noonshade Ruins. Contano solo fino a Friendly. Caliph Scorpidsting vale 15 punti.",
            },
            {
                "The Gordok Ogre Suit",
                "A Dire Maul, da Knot Thimblejack: 4 Bolt of Runecloth, 8 Rugged Leather, 2 Rune Thread e 1 Ogre Tannin.",
            },
            {
                "Consegne di Zorbin Fandazzle",
                "A Feralas: 10 Miniaturization Residue o 6 Water Elemental Core per volta.",
            },
            {
                "Free Knot!",
                "Nel nord di Dire Maul libera Knot Thimblejack con una Gordok Shackle Key, che cade dai Gordok. Gli stessi punti vanno a tutte e cinque le città goblin.",
            },
        },
        people = { "Ricompense", "Stoffe, sotto Neutral" },
        tips = {
            { "warn", "Non toccare i Bruiser", "Ogni Gadgetzan Bruiser ucciso toglie 125 punti." },
            {
                "bag",
                "Prima i banditi, poi i pirati",
                "I Wastewander si fermano a Friendly: falli all'inizio, insieme alle loro tre missioni.",
            },
            {
                "note",
                "I pirati e Honored",
                "Una guida dice che i pirati si fermano a Honored, un'altra a Revered. Controlla i primi dopo Honored.",
            },
        },
    },
    [577] = {
        phases = {
            {
                "Torna amico della città",
                "Sotto Neutral, consegna le stoffe a Bronn Fitzwrench. A Neutral la missione sparisce.",
            },
            {
                "Missioni e consegne",
                "Quelle di Winterspring, Feralas e Burning Steppes valgono circa 2.400 punti, quelle delle altre città goblin altri 8.100. Nessun nemico di Winterspring dà punti con Everlook.",
            },
            {
                "Consegne e altre città",
                "Alterna l'Ogre Suit e le consegne di Feralas. I pirati di Tanaris danno a Everlook metà dei loro punti.",
            },
            { "Solo per chi vuole Exalted", "Non ci sono ricompense oltre Revered." },
        },
        sources = {
            { "Making Amends", "40 Runecloth e 4 Coal. Solo se sei sotto Neutral." },
            {
                "Pirati di Lost Rigger Cove",
                "A Tanaris. I punti di Gadgetzan arrivano per metà anche qui, finché Gadgetzan non è a Revered.",
            },
            {
                "The Gordok Ogre Suit",
                "A Dire Maul, da Knot Thimblejack: 4 Bolt of Runecloth, 8 Rugged Leather, 2 Rune Thread e 1 Ogre Tannin. La prima volta vale 100 punti.",
            },
            {
                "Consegne di Zorbin Fandazzle",
                "A Feralas: 10 Miniaturization Residue o 6 Water Elemental Core per volta.",
            },
            {
                "Free Knot!",
                "Nel nord di Dire Maul libera Knot Thimblejack con una Gordok Shackle Key, che cade dai Gordok. Gli stessi punti vanno a tutte e cinque le città goblin.",
            },
        },
        people = { "Ricompense", "Stoffe, sotto Neutral" },
        tips = {
            {
                "bag",
                "Falla insieme a Gadgetzan",
                "Salire a Gadgetzan con i pirati porta avanti anche Everlook, senza fare altro.",
            },
            {
                "note",
                "Un {monile|Trinket} solo",
                "I tre {monili|Trinket} di Honored non si possono portare insieme: scegline uno.",
            },
            { "warn", "Attento a chi colpisci", "Umi Rumplesnicker costa 25 punti, Azzleby 125." },
        },
    },
    [2827] = {
        phases = {
            {
                "Tutte le missioni del porto",
                "Parti da A Taste of the Sea al 36 e dai pirati di Whizzbuzz al 38, poi segui la catena di Friz. In tutto sono circa 2.400 punti.",
            },
            {
                "Missioni delle altre città",
                "Quasi tutte le missioni di Ratchet, Booty Bay, Gadgetzan ed Everlook danno metà dei loro punti anche qui: per l'{Orda|Horde} circa 8.500, abbastanza per Honored.",
            },
            {
                "Consegne ripetibili",
                "Finite le missioni restano Dire Maul e Feralas: Free Knot! vale 150 punti ogni volta.",
            },
        },
        sources = {
            {
                "The Gordok Ogre Suit",
                "A Dire Maul, da Knot Thimblejack: 4 Bolt of Runecloth, 8 Rugged Leather, 2 Rune Thread e 1 Ogre Tannin.",
            },
            {
                "Consegne di Zorbin Fandazzle",
                "A Feralas: 10 Miniaturization Residue o 6 Water Elemental Core per volta.",
            },
            {
                "Free Knot!",
                "Nel nord di Dire Maul libera Knot Thimblejack con una Gordok Shackle Key, che cade dai Gordok. Gli stessi punti vanno a tutte e cinque le città goblin.",
            },
        },
        people = {
            "Ricompense e catena dei contrabbandieri",
            "A Taste of the Sea",
            "Missioni sui pirati Eastsea",
        },
        tips = {
            {
                "warn",
                "Le missioni sì, i pirati no",
                "Uccidere i pirati di Ratchet, Booty Bay e Tanaris non dà punti con Powderfuse. Le missioni di quelle città invece sì.",
            },
            {
                "gold",
                "Porta 10 monete d'argento",
                "Servono per la dogana di Steamwheedle Port, in Tazzik's Dues.",
            },
            {
                "map",
                "La catena esce dalla zona",
                "Dopo Eastwind Shore si va a Tanaris e poi si torna da Friz.",
            },
            {
                "bag",
                "State Secrets va a Rix Xizzix",
                "Dopo More Valuable Than Gold, ad Alcaz Prison, scegli lui a Booty Bay: 150 punti in ogni città goblin. Se la consegni a Orgrimmar li perdi.",
            },
            { "note", "La canna non pesca", "La Primitive Fishing Pole è un'arma: non migliora la pesca." },
        },
    },
    [889] = {
        phases = {
            {
                "Le missioni della tua fascia",
                "Prendi Quell the Silverwing Usurpers: 200 punti con la prima Mark di ogni fascia di livello. Poi porta le bandiere.",
            },
            {
                "Bandiere e Mark",
                "Ogni bandiera vale 35 punti a tutta la squadra. Tre bandiere e la consegna delle Mark fanno circa 205 punti a vittoria.",
            },
            {
                "Verso Exalted",
                "Servono circa 100 vittorie da Revered. Una sconfitta con una o due bandiere rende comunque.",
            },
        },
        sources = {
            { "Bandiere portate", "Contano solo le bandiere: vincere non aggiunge altri punti." },
            {
                "Consegna delle Mark",
                "3 Mark of Honor per volta a un Horde Warbringer. Una vittoria ne dà 3, una sconfitta 1.",
            },
            {
                "Clear the Forest!",
                "Giornaliera di Ashenvale da Kazragore, dal livello 18. La riporta una sola guida: se la trovi, vale cinque vittorie.",
            },
        },
        people = { "Ricompense", "Missione di ogni fascia", "Mark of Honor, nelle capitali" },
        tips = {
            {
                "group",
                "Scorta chi porta la bandiera",
                "Combattere a centro campo non dà reputazione. Con un gruppo di gilda si chiude in fretta.",
            },
            { "warn", "Mai più di 30 Mark", "Oltre 30 si perdono: consegnale a fine serata." },
            { "time", "Resta fino alla fine", "Chi esce da una partita persa rinuncia alla Mark." },
        },
    },
    [510] = {
        phases = {
            {
                "Le missioni della tua fascia",
                "Assalta le basi e riporta una cassa di rifornimenti: 200 punti per missione, una volta per fascia di livello.",
            },
            {
                "Risorse, non uccisioni",
                "Ogni 160 risorse raccolte valgono 10 punti, anche se si perde. Con le Mark una vittoria vale circa 220 punti.",
            },
            {
                "Verso Exalted",
                "Dal 50 prova Take Four Bases, che vale 800 punti. In tutto servono circa 190 vittorie.",
            },
        },
        sources = {
            {
                "Partita vinta",
                "2.000 risorse valgono circa 120 punti. Una sconfitta con 1.000 risorse ne vale circa 60.",
            },
            {
                "Consegna delle Mark",
                "3 Mark of Honor per volta a un Horde Warbringer. Una vittoria ne dà 3, una sconfitta 1.",
            },
        },
        people = {
            "Ricompense",
            "Assalto e controllo delle basi",
            "Casse di rifornimenti",
            "Mark of Honor, nelle capitali",
        },
        tips = {
            { "group", "Tieni tre basi", "Difendere tre basi rende più che inseguirne cinque." },
            { "bag", "Fai la missione a ogni fascia", "Chi le salta perde circa 2.200 punti prima del 60." },
            { "warn", "Mai più di 30 Mark", "Oltre 30 si perdono: consegnale prima di rimetterti in coda." },
        },
    },
    [2798] = {
        phases = {
            {
                "Le prime vittorie",
                "La prima consegna di Mark vale 150 punti. Vinci una partita per i 200 punti di Nizook Boof.",
            },
            {
                "Consegne di Mark",
                "Dal 50 vinci tenendo almeno 3 basi, per altri 200 punti. Poi sono tutte consegne da 100.",
            },
            { "Verso Exalted", "Restano 210 consegne: una vittoria basta per una consegna." },
        },
        sources = {
            {
                "Consegna delle Mark",
                "3 Mark of Honor per volta a un Horde Warbringer. Una vittoria ne dà 3, una sconfitta 1.",
            },
        },
        people = { "Ricompense", "Missioni per le vittorie", "Mark of Honor, nelle capitali" },
        tips = {
            {
                "group",
                "In coda con la gilda",
                "Sono 15 contro 15 e vince chi arriva prima a 2.000 punti: conta tenere le basi.",
            },
            {
                "gold",
                "Le ricompense costano oro",
                "Tra 7 e 37 monete d'oro l'una: mettile da parte prima di arrivare al traguardo.",
            },
            { "warn", "Mai più di 30 Mark", "Oltre 30 si perdono." },
        },
    },
    [729] = {
        phases = {
            {
                "Prima partita, tutte le missioni",
                "Prendi Proving Grounds e le missioni del campo prima di entrare: circa 1.000 punti, una volta sola.",
            },
            {
                "Obiettivi e insegna",
                "Torri, cimiteri, miniere e ufficiali danno punti a tutta la squadra. A ogni traguardo migliora l'insegna da Laggrond.",
            },
            {
                "Verso Exalted",
                "Continua a giocare e a consegnare Mark. A Exalted arrivano armi epiche e cavalcatura.",
            },
        },
        sources = {
            {
                "Vanndar Stormpike",
                "Il valore viene da una sola guida, un'altra lo dà ridotto di recente. Attacca dopo aver bruciato i bunker.",
            },
            {
                "Captain Balinda Stonehearth",
                "Va eliminata prima del generale. Le guardie e gli ufficiali valgono 5 punti l'uno.",
            },
            {
                "Consegne in battaglia",
                "Armor Scraps, sangue e carne degli Stormpike: poco per te, ma chiamano rinforzi per tutti.",
            },
            { "Consegna delle Mark", "3 Mark of Honor per volta a un Horde Warbringer." },
        },
        people = {
            "Ricompense, fuori dalla valle",
            "Proving Grounds e insegna",
            "Ricompense, dentro la valle",
        },
        tips = {
            {
                "gold",
                "Cavalcatura: compra fuori",
                "Jekyll Flandring sulle Alterac Mountains la vende a circa 200 monete d'oro. Dentro la valle ne chiedono 800.",
            },
            {
                "time",
                "Conta quello che tieni alla fine",
                "Nelle partite oltre i 20 minuti, cimiteri e miniere ancora vostri danno punti in più.",
            },
            {
                "warn",
                "Raccogli dai nemici",
                "Gli oggetti da consegnare lasciati sui corpi non arrivano per posta.",
            },
        },
    },
    [2787] = {
        phases = {
            {
                "Missioni, poi 10 Mote",
                "Ogni dungeon ha una missione da 300 punti: prendile prima di entrare. Unstable Magic al 48 ne vale 500 e dà l'Elemental Attractor.",
            },
            {
                "Consegne fino a Honored",
                "Continua solo se ti serve: le ricette si comprano già a Friendly, e a Honored non c'è altro.",
            },
        },
        sources = {
            {
                "More Unstable Magic",
                "Le Mote cadono da incantatori ed élite dal livello 50. Le rese migliori: Blackmaw Hold (25-42%), Scholomance, Stratholme e Sunken Temple (circa 25%).",
            },
        },
        people = { "Ricette", "Consegna delle Mote", "Missioni dei dungeon", "Missioni di Blackfathom Deeps" },
        tips = {
            {
                "warn",
                "Senza Attractor niente Mote",
                "Usa l'Elemental Attractor prima di entrare: l'effetto dura 2 ore e senza non cade nulla.",
            },
            {
                "bag",
                "Quando fermarsi",
                "Se vuoi solo le ricette, fermati a Friendly. Oltre Honored nessuna fonte dà punti.",
            },
            {
                "group",
                "Raccogliete insieme l'occhio",
                "In Razorfen Downs il Coldbringer's Eye resta a terra circa 30 secondi dopo che il primo lo prende.",
            },
            {
                "note",
                "Altre missioni di classe",
                "{Paladini|Paladin} e Skyborne hanno missioni in più, che qui non sono elencate.",
            },
        },
    },
    [576] = {
        phases = {
            {
                "Passaggio sicuro",
                "Elimina i Deadwood nel sud di Felwood con Timbermaw Ally. A Unfriendly puoi attraversare il tunnel.",
            },
            {
                "Verso Neutral",
                "Fai le missioni di Nafien e Salfa e continua con i nemici. Metti da parte piume e perline: ti servono dopo.",
            },
            {
                "Blackmaw Hold subito",
                "Nemici e boss di Blackmaw Hold contano solo fino a Friendly: vacci adesso. Consegna i due Ritual Totem e apri le missioni di Azshara.",
            },
            {
                "Azshara e furbolg",
                "Completa la catena di Rageroar e consegna i Legashi Horn. I furbolg ostili contano fino a Revered.",
            },
            {
                "Solo consegne",
                "I nemici comuni non danno più punti: usa corna, sacche, piume e perline messe da parte.",
            },
        },
        sources = {
            {
                "Furbolg Deadwood",
                "Deadwood Village a sud, livello 48-51, e Felpaw Village a nord, livello 53-56. I capi contano anche oltre Revered.",
            },
            {
                "Furbolg Winterfall",
                "Accampamenti a ovest e Winterfall Village a est di Winterspring, livello 53-59.",
            },
            { "Blackmaw Hold", "100 punti a boss, 5 a nemico. Solo fino a Friendly." },
            {
                "Legashi Horns",
                "Cadono dai satiri nel nord di Azshara, circa uno ogni 3 uccisioni. Serve prima The Legashi Threat.",
            },
            { "Blackmaw Pouches", "Si scambiano: puoi anche comprarle all'asta." },
            {
                "Piume Deadwood",
                "Una ogni 3 nemici a Felpaw, una ogni 10 a sud. Cadono solo dopo la missione sui nemici del posto.",
            },
            { "Perline Winterfall", "Cadono dal 5 al 10% dei nemici, dopo Winterfall Activity." },
        },
        people = {
            "Prime missioni, sud di Felwood",
            "Ingresso di Felwood, piume",
            "Ricette",
            "Azshara, corna e sacche",
            "Missioni di Blackmaw",
            "Winterspring, perline",
        },
        tips = {
            {
                "warn",
                "Mai colpire un Timbermaw",
                "Costa almeno 25 punti a uccisione, anche se ti difendi. Prima di Unfriendly attraversa il tunnel di corsa.",
            },
            {
                "bag",
                "Tieni piume e perline",
                "Valgono lo stesso anche a Revered, quando i nemici non danno più nulla.",
            },
            {
                "time",
                "Scegli le corna",
                "Da Revered a Exalted bastano 1.050 corna, contro 2.100 piume o perline.",
            },
        },
    },
    [59] = {
        phases = {
            {
                "Thorium Point",
                "Le missioni di Searing Gorge valgono circa 950 punti. Il resto viene dagli Incendosaur, con una consegna a Burninate.",
            },
            {
                "Dark Iron Residue",
                "Servono circa 960 Residue, quasi tutti da Blackrock Depths. Cadono anche prima di Friendly: tienili.",
            },
            {
                "Solo se ti serve la ricetta",
                "Con il minerale servono 6.600 Dark Iron Ore fino a Exalted. I materiali di Molten Core accorciano molto.",
            },
        },
        sources = {
            {
                "Consegne a Burninate",
                "2 Incendosaur Scale e 1 Coal, più 4 Iron Bar, 4 Kingsblood o 10 Heavy Leather. Gli Incendosaur sono nello Slag Pit.",
            },
            {
                "Dark Iron Residue",
                "I più generosi sono gli Arena Spectator attorno al Ring of Law di Blackrock Depths, circa 2 a testa quando cadono.",
            },
            {
                "Dark Iron Ore",
                "A Lokhtos. Si estrae con Mining 230 a Blackrock Depths, qualcosa anche a Searing Gorge e Burning Steppes.",
            },
            { "Core Leather", "Da Molten Core, a Lokhtos." },
            {
                "Fiery Core, Lava Core o Blood of the Mountain",
                "A Lokhtos. Il Blood of the Mountain esce ogni tanto dai giacimenti di Dark Iron.",
            },
        },
        people = {
            "Consegne fino a Honored",
            "Missioni di Thorium Point",
            "Ricette, nel Grim Guzzler di Blackrock Depths",
        },
        tips = {
            {
                "warn",
                "Le scaglie vogliono la missione",
                "Le Incendosaur Scale cadono solo con una consegna di Burninate nel diario. Ne bastano circa 230.",
            },
            {
                "bag",
                "Porta un conciatore",
                "Gli Incendosaur si scuoiano: l'Heavy Leather serve per la stessa consegna.",
            },
            { "note", "Nessun nemico dà punti", "Contano solo missioni e consegne." },
            {
                "gold",
                "Consegna minerale, non lingotti",
                "La fusione dei Dark Iron non serve per la reputazione.",
            },
        },
    },
    [529] = {
        phases = {
            {
                "Commission e Plaguelands",
                "Prendi il {monile|Trinket} al Bulwark e tienilo addosso. I non morti all'aperto contano solo fino a Friendly.",
            },
            {
                "Scholomance e Stratholme",
                "I nemici comuni dei due dungeon contano fino a Honored. Metti da parte le Scourgestone.",
            },
            {
                "Consegna le Scourgestone",
                "Ora usa quelle messe da parte. Tieni 10 Valor Token per il mantello di Revered.",
            },
            {
                "Boss e pietre",
                "Continua con i boss dei due dungeon. A Exalted servono 25 token per il Chromatic Mantle.",
            },
        },
        sources = {
            {
                "Non morti delle Plaguelands",
                "Nell'est delle Eastern Plaguelands cade circa una Minion's Scourgestone ogni 3 nemici.",
            },
            { "Nemici di Scholomance e Stratholme", "5 punti l'uno, fino a Honored." },
            {
                "Un giro di Scholomance o Stratholme",
                "Solo i boss: 25 punti l'uno, 50 per Ras Frostwhisper e Baron Rivendare.",
            },
            {
                "Scourgestone",
                "20 Minion's, 10 Invader's o 1 Corruptor's per volta: 25 punti, più 25 se usi il token.",
            },
            {
                "Calderoni",
                "Quattro campi delle Western Plaguelands. Serve l'Arcane Quickener, che dura 30 minuti.",
            },
        },
        people = {
            "Commission e pietre, al Bulwark",
            "Ricompense, al Bulwark",
            "Ricompense, Light's Hope Chapel",
            "Pietre, Light's Hope Chapel",
        },
        tips = {
            {
                "warn",
                "Senza {monile|Trinket} niente pietre",
                "Tieni la Commission, oppure il Seal o la Rune of the Dawn, che hanno anche statistiche.",
            },
            {
                "bag",
                "Non consegnare subito le pietre",
                "Prima di Honored bastano i nemici: le pietre valgono lo stesso anche dopo.",
            },
            {
                "note",
                "Da piccolo a Tirisfal",
                "Al livello 10 The Argent Emissary apre sei missioni per l'{Orda|Horde}, 850 punti in tutto.",
            },
            {
                "gold",
                "Tieni i token per i mantelli",
                "10 per la resistenza a Revered, 25 per il Chromatic Mantle a Exalted.",
            },
        },
    },
    [2747] = {
        phases = {
            {
                "Dall'ostilità a Neutral",
                "Inizia da Brerufa, fuori dalla tana, poi parla con gli anziani: le missioni valgono in tutto 5.600 punti.",
            },
            {
                "Altre missioni, prime ricette",
                "A Neutral Elder Mistpaw ne ha una nuova. Completa con le perline.",
            },
            {
                "La borsa da 18",
                "Circa 40 consegne. Prima di dare tutto, tieni 15 perline per il Barkskin Satchel.",
            },
            {
                "Armi e {monile|Trinket}",
                "Da qui sono solo perline. Le armi di Revered ne costano 20, il {monile|Trinket} di Exalted 25.",
            },
        },
        sources = {
            {
                "Beads for Brerufa",
                "Dai Deadwood nella parte sud-ovest di Hyjal, circa una ogni 2 nemici. Gira da ovest verso est, senza salire dal capo.",
            },
        },
        people = {
            "Perline e prima missione",
            "Sweetpaw Jam e anziani",
            "Missioni sui Deadwood",
            "Missioni sui gufi",
            "Ricompense, in perline",
        },
        tips = {
            {
                "bag",
                "Le perline sono anche la moneta",
                "Ogni ricompensa si paga in perline. Non si comprano: si legano a te quando le raccogli.",
            },
            {
                "map",
                "Il muschio è sugli alberi",
                "Il Moonveil Moss di Barkbound Blessings cresce sui tronchi, non a terra.",
            },
            {
                "group",
                "Open Season paga bene",
                "Scortare la Barkskin Matriarch fuori dalla Deadwood Den vale 500 punti.",
            },
            {
                "note",
                "Torna a ogni traguardo",
                "A Neutral e a Friendly gli anziani danno una missione nuova da 200 punti.",
            },
        },
    },
    [609] = {
        phases = {
            { "Le missioni di Silithus", "Valgono circa 4.400 punti: da sole portano oltre Friendly." },
            {
                "Silithyst e cultisti",
                "Porta il Silithyst al campo dell'{Orda|Horde}. I cultisti Twilight valgono 1 punto l'uno, ma lasciano i pezzi per evocare i Templar.",
            },
            {
                "Abyssal Council",
                "In gruppo evoca Duke e Lord. Fermati quando hai la ricetta che cercavi: quasi tutte sono a Friendly e Honored.",
            },
        },
        sources = {
            {
                "Scouring the Desert",
                "Raccogli il Silithyst nel deserto e portalo al campo dell'{Orda|Horde}. Attento: chi lo trasporta è un bersaglio per l'{Alleanza|Alliance}.",
            },
            {
                "Abyssal Crest",
                "Dai Templar, che a 60 si battono anche da soli. Si evocano con i pezzi dei cultisti.",
            },
            { "Cultisti Twilight", "Campi a nord-ovest, sud-ovest, al centro e a nord-est." },
            { "Abyssal Signet", "Dai Duke, in gruppo." },
            { "Abyssal Scepter", "Dai Lord, in gruppo." },
        },
        people = {
            "Consegne dell'Abyssal Council",
            "Ricette di {Sartoria|Tailoring}",
            "Ricette di {Forgiatura|Blacksmithing}",
            "Ricette di {Conciatura|Leatherworking}",
            "Ricette di {Incantamento|Enchanting}",
        },
        tips = {
            {
                "warn",
                "Lascia perdere i Twilight Text",
                "La consegna ripetibile che si usava in Classic qui non è disponibile. Sulla prima, Secret Communication, le guide non concordano.",
            },
            {
                "bag",
                "Due reputazioni insieme",
                "Ve'han's Fall e The Gods of the Summit danno gli stessi punti anche ai Guardians of Hyjal.",
            },
            { "note", "I {druidi|Druid} partono avanti", "I {druidi|Druid} Tauren iniziano a 2.000 punti." },
        },
    },
    [2765] = {
        phases = {
            {
                "Il {Monte Hyjal|Mount Hyjal}",
                "La catena di The Staff of the Mountain e le missioni della cima valgono 1.250 punti. I nemici di Hyjal Summit fanno il resto.",
            },
            {
                "Un raid a settimana",
                "Dopo Friendly contano solo i boss. A Revered la Rousing Seed Pod permette due pezzi artigianali invece di uno.",
            },
            { "Solo la tabarda", "A Exalted c'è solo la Guardians of Hyjal Tabard." },
        },
        sources = {
            { "Nemici di Hyjal Summit", "Da 10 a 50 punti l'uno, in media 30. Solo fino a Friendly." },
            { "Boss di Hyjal Summit", "Quasi tutti valgono 250 punti, una volta a settimana." },
        },
        people = {
            "Prime missioni",
            "Work Well Done",
            "Ultima missione della catena",
            "Ricompense in oro",
            "Ricette, in Malleable Essence of Nature",
        },
        tips = {
            {
                "bag",
                "Prima del raid",
                "Work Well Done dà un pezzo di livello 61 a scelta: conviene farla prima di entrare.",
            },
            {
                "group",
                "Due missioni vogliono un gruppo",
                "Paying Back the Pact e Ve'han's Fall sono contro nemici élite.",
            },
            {
                "map",
                "Jereman non c'è?",
                "Chiamalo con la statua del corvo sul ponte. Se la statua manca, cambia layer.",
            },
            {
                "gold",
                "Le essenze per le ricette",
                "Vengono dal disincantare gli oggetti di Hyjal Summit e Barrow Deeps.",
            },
        },
    },
    [2819] = {
        phases = {
            {
                "Primo ingresso",
                "I nemici comuni di Barrow Deeps contano solo fino a Friendly. Per il primo anello porta 8 Enchanted Thorium Bar.",
            },
            {
                "La chiave dell'ala finale",
                "Raccogli un frammento da ognuno dei primi cinque boss. A Honored compri l'Intricate Filigree, che serve per il Brooch of the Wardens.",
            },
            {
                "Anelli migliori",
                "Ogni settimana i boss continuano a dare punti. L'anello migliora a ogni traguardo.",
            },
        },
        sources = {
            { "Nemici di Barrow Deeps", "Da 5 a 40 punti l'uno, in media 20. Solo fino a Friendly." },
            {
                "Boss di Barrow Deeps",
                "Danno punti a ogni uccisione, una volta a settimana. Il valore viene da una sola guida.",
            },
            {
                "Unsullied Owl Statuette",
                "Cade dai nemici comuni e si porta a Thera Duskwhisper. Una guida la dà ripetibile, un'altra una volta sola.",
            },
        },
        people = { "Ricompense e primo anello", "Statuette e chiave" },
        tips = {
            { "bag", "Tieni la statuetta", "Consegnala dopo Friendly: prima bastano i nemici comuni." },
            {
                "gold",
                "Metti da parte 200 monete d'oro",
                "È il costo dell'Intricate Filigree. Servono anche 2 Arcanite Bar e 1 Greater Eternal Essence.",
            },
            {
                "note",
                "Un anello solo",
                "I sedici Initiate's Signet non si possono portare insieme: scegli la linea del tuo ruolo.",
            },
        },
    },
    [2758] = {
        phases = {
            { "La catena di Elegael", "Nove missioni per 5.100 punti: portano oltre Friendly senza altro." },
            { "Orecchie degli Al'Aketh", "Circa 20 consegne dopo le missioni." },
            {
                "Mascotte e mantello",
                "La Shadowgale Squirrel è a Revered, circa 60 consegne. Il Nightclaw Mantle e il titolo sono a Exalted, altre 105.",
            },
        },
        sources = {
            {
                "More Al'Aketh Ears",
                "Dai cultisti di livello 10-11 attorno alla grotta e allo Shrine of Akir, circa uno su 4 o 5. A sud ne cadono la metà.",
            },
        },
        people = { "Prima missione, a Valanaar", "Il resto della catena", "Ricompense e orecchie" },
        tips = {
            {
                "warn",
                "Fruga il corpo di Haalien",
                "La Ripped Missive apre due missioni da 500 punti: non lasciarla lì.",
            },
            {
                "note",
                "Una delle due",
                "Unnerving Silence e A Sacrifice in Vain si escludono: basta prenderne una.",
            },
            { "bag", "Il venditore si sblocca", "Vayn Moongaze vende solo dopo Mercy Falls on Deaf Ears." },
        },
    },
    [92] = {
        phases = {
            {
                "Scegli il clan",
                "Gelkis Alliance, poi i centauri Magram e Buying Friendship: Gelkis. Si parte da Neutral, a 2.000 punti.",
            },
            {
                "Missioni del clan",
                "Le missioni di Desolace valgono da 500 a 1.000 punti. I centauri Magram contano fino a Honored.",
            },
            {
                "Totem e Shen'dralas",
                "A Honored si apre la catena di Nerlokh a Shen'dralas, che finisce con Khan Jehn: 6.000 punti. Il resto viene dai totem.",
            },
        },
        sources = {
            {
                "Centauri Magram",
                "Magram Village, a sud-est di Desolace. Ogni uccisione toglie punti con i Magram.",
            },
            {
                "Economic Warfare",
                "Si apre dopo Buying Friendship. I Carved Centaur Totem cadono dai centauri di Desolace e si possono comprare.",
            },
        },
        people = {
            "Prima missione, a Ghost Walker Post",
            "Missioni di Desolace",
            "Ricette e totem",
            "Missioni di Shen'dralas",
        },
        tips = {
            {
                "warn",
                "Uno esclude l'altro",
                "Ogni punto con i Gelkis ne costa 5 con i Magram. Scegli in base alla tua professione prima di cominciare.",
            },
            {
                "gold",
                "Gelkis o Magram?",
                "A Honored i Gelkis hanno le ricette per incantatori, conciatori e sarti. Le altre ricette arrivano a Exalted e costano 60 totem.",
            },
            {
                "bag",
                "Conta i totem",
                "Una ricetta costa 15 totem a Honored e 60 a Exalted, oltre a quelli consegnati.",
            },
        },
    },
    [93] = {
        phases = {
            {
                "Scegli il clan",
                "Magram Alliance, poi i centauri Gelkis e Buying Friendship: Magram. Si parte da Neutral, a 2.000 punti.",
            },
            {
                "Missioni del clan",
                "Le missioni di Desolace valgono da 500 a 1.000 punti. I centauri Gelkis contano fino a Honored.",
            },
            {
                "Totem e Shen'dralas",
                "A Honored si apre la catena di Orgrul a Shen'dralas, che finisce con Khan Jehn: 6.000 punti. Il resto viene dai totem.",
            },
        },
        sources = {
            {
                "Centauri Gelkis",
                "Gelkis Village, a sud-ovest di Desolace. Ogni uccisione toglie punti con i Gelkis.",
            },
            {
                "Economic Warfare",
                "Si apre dopo Buying Friendship. I Carved Centaur Totem cadono dai centauri di Desolace e si possono comprare.",
            },
        },
        people = {
            "Prima missione, a Ghost Walker Post",
            "Missioni di Desolace",
            "Ricette e totem",
            "Missioni di Shen'dralas",
        },
        tips = {
            {
                "warn",
                "Uno esclude l'altro",
                "Ogni punto con i Magram ne costa 5 con i Gelkis. Scegli in base alla tua professione prima di cominciare.",
            },
            {
                "gold",
                "Magram o Gelkis?",
                "A Honored i Magram hanno le ricette per alchimisti, fabbri e ingegneri. Le altre ricette arrivano a Exalted e costano 60 totem.",
            },
            {
                "bag",
                "Conta i totem",
                "Una ricetta costa 15 totem a Honored e 60 a Exalted, oltre a quelli consegnati.",
            },
        },
    },
    [630] = {
        phases = {
            {
                "Carne per i ravasaur",
                "Solo Ravasaur Provisions all'inizio. Da 1.500 punti Mor'vek aggiunge Silithid Intrusion: falle insieme.",
            },
            { "Due missioni a giro", "Carne e silithid insieme valgono 100 punti a giro." },
            {
                "Verso la cavalcatura",
                "A Honored si aggiunge Stomping Giants. Da Neutral a Exalted servono 840 consegne in tutto.",
            },
        },
        sources = {
            {
                "Ravasaur Provisions",
                "5 Diemetradon Meat e 5 Pterrordax Meat, da diemetradon e pterrordax di Un'Goro.",
            },
            {
                "Silithid Intrusion",
                "5 Gorishi Wasp e 5 Gorishi Tunneler a The Slithering Scar. Si apre a 1.500 punti.",
            },
            { "Stomping Giants", "8 stegodon a Terror Run: sono forti, meglio in gruppo." },
        },
        people = { "Tutte le missioni, a est di Un'Goro" },
        tips = {
            {
                "time",
                "Tutto si ripete",
                "Le tre missioni si rifanno subito, senza attendere il giorno dopo.",
            },
            {
                "group",
                "Vai in gruppo",
                "Uccisioni e nemici da colpire si dividono: a Terror Run un gruppo fa molto prima.",
            },
            {
                "note",
                "Raptor Riding non serve",
                "Dal 17 dicembre 2026 tutta l'{Orda|Horde} può usare il Whistle of the Venomhide Ravasaur, dal livello 60.",
            },
        },
    },
}
