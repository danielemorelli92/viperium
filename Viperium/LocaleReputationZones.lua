local _, addon = ...
-- The complete guides of the reputations earned in zones, dungeons and Raids, in
-- the order of ReputationJourneyData.lua. Names of quests, items, creatures and
-- places stay as in the game. Written by Viperium from the facts of the public
-- guides listed in docs/FOREVER-REPUTATIONS.md.
local journey = addon.L.reputationJourney

-- Earthen Ring
journey[2787] = {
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
}

-- Timbermaw Hold
journey[576] = {
    phases = {
        {
            "Passaggio sicuro",
            "Elimina i Deadwood nel sud di Felwood con Timbermaw Ally. A Unfriendly puoi attraversare il tunnel.",
        },
        {
            "Verso Neutral",
            "Fai le missioni di Nafien e Salfa e continua con i nemici. Ad Azshara puoi già fare The Legashi Threat e consegnare le corna. Metti da parte piume e perline: ti servono dopo.",
        },
        {
            "Blackmaw Hold subito",
            "Nemici e boss di Blackmaw Hold contano solo fino a Friendly: vacci adesso. Consegna i due Ritual Totem e apri le missioni di Azshara.",
        },
        {
            "Azshara e furbolg",
            "Completa la catena di Rageroar e continua con le Legashi Horn. I furbolg ostili contano fino a Revered.",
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
}

-- Thorium Brotherhood
journey[59] = {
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
}

-- Argent Dawn
journey[529] = {
    phases = {
        {
            "Commission e Plaguelands",
            "Prendi il {monile|Trinket} al Bulwark e tienilo addosso. I non morti all'aperto contano fino a Honored.",
        },
        {
            "Scholomance e Stratholme",
            "Qui nemici comuni e boss danno punti insieme: rendono più delle Plaguelands. Metti da parte le Scourgestone.",
        },
        {
            "Ancora nei dungeon",
            "I nemici comuni contano fino a Revered: tieni ancora le Scourgestone. Per il mantello di Revered servono 10 Valor Token, uno a consegna.",
        },
        {
            "Boss e pietre",
            "Ora consegna le pietre messe da parte e continua con i boss dei due dungeon. A Exalted servono 25 token per il Chromatic Mantle.",
        },
    },
    sources = {
        {
            "Non morti delle Plaguelands",
            "Nell'est delle Eastern Plaguelands cade circa una Minion's Scourgestone ogni 3 nemici.",
        },
        { "Nemici di Scholomance e Stratholme", "5 punti l'uno, fino a Revered." },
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
            "Prima di Revered bastano i nemici: le pietre valgono lo stesso anche dopo.",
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
}

-- Barkskin Burrow
journey[2747] = {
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
}

-- Cenarion Circle
journey[609] = {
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
}

-- Guardians of Hyjal
journey[2765] = {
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
}

-- The Watchers
journey[2819] = {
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
            "Cade dai nemici comuni e si porta a Thera Duskwhisper: 1500 punti, una volta per personaggio.",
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
}

-- Nightclaw Druids
journey[2758] = {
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
}

-- Gelkis Clan Centaur
journey[92] = {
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
}

-- Magram Clan Centaur
journey[93] = {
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
}

-- Ravasaur Trainers
journey[630] = {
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
}
