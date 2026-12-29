local _, addon = ...
-- The complete guides of the reputations of towns, supplies and battlegrounds, in
-- the order of ReputationJourneyData.lua. Names of quests, items, creatures and
-- places stay as in the game. Written by Viperium from the facts of the public
-- guides listed in docs/FOREVER-REPUTATIONS.md.
local journey = addon.L.reputationJourney

-- Durotar Supply and Logistics
journey[2587] = {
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
}

-- Ratchet
journey[470] = {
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
}

-- Booty Bay
journey[21] = {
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
}

-- Gadgetzan
journey[369] = {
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
}

-- Everlook
journey[577] = {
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
}

-- Powderfuse
journey[2827] = {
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
}

-- Warsong Outriders
journey[889] = {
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
}

-- The Defilers
journey[510] = {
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
}

-- Darkspear Raiders
journey[2798] = {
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
}

-- Frostwolf Clan
journey[729] = {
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
}
