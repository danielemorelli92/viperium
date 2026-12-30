local _, addon = ...
-- The class quests of the Mage (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuideContent.wanted(8) then
    return
end

-- Every library book a Horde character can hand in: any of them opens Study.
-- The first one is the nearest to where the race starts.
local others = {
    79096,
    79097,
    78127,
    78145,
    78143,
    78149,
    78124,
    79093,
    78142,
    78148,
    78146,
    78147,
    79947,
    79948,
    79949,
    79950,
    79535,
    79951,
    79952,
    81947,
    81949,
    81954,
    81955,
    81956,
    81952,
    81953,
    84395,
    84396,
    84397,
    84398,
    84399,
    84400,
    84401,
    84402,
}
local function books(first, second)
    local list = { first, second }
    for _, id in ipairs(others) do
        list[#list + 1] = id
    end
    return list
end
local research = {
    97286,
    "Research Access",
    "Parla di nuovo con Owen Thadd, senza portargli altro: ti insegna subito Study.",
}

addon.ClassGuideContent.addQuests(8, {
    names = {
        [116] = "Frostbolt",
        [118] = "Polymorph",
        [120] = "Cone of Cold",
        [122] = "Frost Nova",
        [604] = "Dampen Magic",
        [1449] = "Arcane Explosion",
        [1953] = "Blink",
        [5143] = "Arcane Missiles",
        [12051] = "Evocation",
        [1302508] = "Study",
        [10140] = "Conjure Water",
        [28272] = "Polymorph",
    },
    chains = {
        {
            id = "library",
            name = "Study e i libri della biblioteca",
            level = 6,
            group = "alone",
            icon = { spell = 1302508 },
            about = "Porta un solo libro al bibliotecario di Undercity e impari Study: ogni ora trasforma "
                .. "una Light Feather in un pacco di pergamene già decifrate. Falla presto: il primo libro si prende in città.",
            rewards = {
                {
                    spell = 1302508,
                    "Una volta all'ora, dentro una biblioteca, dà un pacco di pergamene pronte da usare.",
                },
            },
            bring = {
                {
                    item = 17056,
                    count = 5,
                    "La lasciano uccelli e arpie, oppure si compra dai mercanti di reagenti e all'asta.",
                },
            },
            tips = {
                "Study funziona solo dentro una biblioteca, per esempio accanto a Owen Thadd.",
                "Le pergamene di Study non alzano Comprehension: per quella decifra quelle lasciate dai nemici.",
                "Continua a raccogliere libri: a 10, 20, 25 e 35 consegne ci sono collane, anelli e altri premi, per ogni classe.",
            },
            paths = {
                {
                    races = { 5 },
                    steps = {
                        {
                            books(79095, 79094),
                            "The Apothecary's Metaphysical Primer",
                            "Prendi il libro dallo scaffale all'ingresso dell'alchimista di Brill e portalo a Owen Thadd, "
                                .. "nel quartiere della magia di Undercity. Vale anche qualsiasi altro libro.",
                            items = { { 208185, 1 } },
                            pins = { { 1420, 59.4, 52.3, "Il libro, sullo scaffale" } },
                        },
                        research,
                    },
                },
                {
                    races = { 2, 8, 34 },
                    steps = {
                        {
                            books(79094, 79095),
                            "The Lessons of Ta'zo",
                            "Leggi il murale di Ta'zo, vicino ai maestri dei {maghi|Mage} di Orgrimmar, e porta il testo a Owen Thadd, "
                                .. "nel quartiere della magia di Undercity. Vale anche qualsiasi altro libro.",
                            items = { { 207972, 1 } },
                            pins = { { 1454, 38.7, 78.4, "Il murale di Ta'zo" } },
                        },
                        research,
                    },
                },
            },
        },
        {
            id = "staff",
            name = "Il primo bastone o la prima sfera",
            level = 10,
            group = "alone",
            icon = { item = 9513 },
            about = "Una missione breve per la prima arma da {mago|Mage}. Conviene se ce l'hai di strada: "
                .. "il premio si cambia presto.",
            rewards = {
                {
                    item = 9513,
                    "Il bastone: prendilo se non hai ancora un'arma decente.",
                    choice = true,
                    races = { 2, 8, 34 },
                },
                {
                    item = 7508,
                    "La sfera per la mano sinistra: usata, ridà un po' di mana ogni 30 minuti.",
                    choice = true,
                    races = { 2, 8, 34 },
                },
                {
                    item = 9514,
                    "Il bastone: prendilo se non hai ancora un'arma decente.",
                    choice = true,
                    races = { 5 },
                },
                {
                    item = 7507,
                    "La sfera per la mano sinistra: usata, ridà un po' di mana ogni 30 minuti.",
                    choice = true,
                    races = { 5 },
                },
            },
            tips = {
                "La versione di Durotar e quella di Undercity si escludono: se ne può fare una sola, con premi uguali.",
            },
            paths = {
                {
                    races = { 2, 8, 34 },
                    steps = {
                        {
                            1883,
                            "Speak with Un'thuwa",
                            "Prendila da Uthel'nay, nella Valley of Spirits di Orgrimmar, o dal maestro dei {maghi|Mage} "
                                .. "di Thunder Bluff. Un'Thuwa è a Sen'jin Village.",
                        },
                        {
                            1884,
                            "Ju-Ju Heaps",
                            "Nuota fino all'isola più grande delle Echo Isles, a est di Sen'jin. "
                                .. "Distruggi 4 mucchi di teschi dentro le capanne dei troll e torna da Un'Thuwa.",
                            where = "Solo i mucchi nelle capanne dell'isola: cliccali per distruggerli.",
                            sign = "il mucchio sparisce e il conto nel diario sale, fino a 4.",
                            pins = {
                                { 1411, 67, 87.8, "Mucchio di teschi" },
                                { 1411, 67.1, 86.4, "Mucchio di teschi" },
                                { 1411, 68.5, 84.2, "Mucchio di teschi" },
                            },
                            warn = "Le capanne sono abitate: libera prima quella in cui entri, un troll alla volta.",
                        },
                    },
                },
                {
                    races = { 5 },
                    steps = {
                        {
                            1881,
                            "Speak with Anastasia",
                            "Prendila da Cain Firesong, il maestro nella locanda di Brill. "
                                .. "Anastasia Hartwell è nel quartiere della magia di Undercity.",
                        },
                        {
                            1882,
                            "The Balnir Farmstead",
                            "Vai alla fattoria Balnir, a est di Tirisfal Glades. Raccogli i fiori vicino alle tombe "
                                .. "e riportali ad Anastasia.",
                            items = { { 7227, 1 } },
                            pins = { { 1420, 77.6, 61.8, "Balnir Snapdragons" } },
                        },
                    },
                },
            },
        },
        {
            id = "spellfire",
            name = "La veste Spellfire",
            level = 15,
            group = "alone",
            icon = { item = 7510 },
            about = "Tre passi tra Undercity e Silverpine Forest per la prima vera veste da {mago|Mage}. "
                .. "Falla appena puoi: dopo qualche livello la veste è già da cambiare.",
            rewards = {
                { item = 7510, "Una veste con 6 di Intellect: più mana e più {critico|Crit}." },
            },
            bring = {
                {
                    item = 2589,
                    count = 10,
                    "La lasciano gli umanoidi di basso livello; costa poco all'asta.",
                },
            },
            tips = {
                "Porta con te le 10 stoffe prima di partire: così dopo le gemme consegni subito.",
            },
            steps = {
                {
                    1959,
                    "Report to Anastasia",
                    "Prendila da un maestro dei {maghi|Mage} dell'{Orda|Horde}, a Orgrimmar, Thunder Bluff, Sen'jin o Brill. "
                        .. "Serve solo a mandarti da Anastasia a Undercity.",
                },
                {
                    1960,
                    "Investigate the Alchemist Shop",
                    "Rendi visibili le creature nella bottega di Algernon, a Undercity, e chiudine 3 negli scrigni.",
                    parts = {
                        "Prendi la pergamena e la cassa da terra, dietro Anastasia.",
                        {
                            "Vai da Algernon, nell'Apothecarium, e usa la pergamena: appare una creatura.",
                            where = "Solo dentro la bottega di Algernon.",
                            sign = "la creatura diventa visibile e si può colpire.",
                        },
                        {
                            "Indeboliscila con le magie finché resta stordita, poi usa la cassa vicino a lei.",
                            first = "La creatura visibile, stordita e ancora viva.",
                            where = "Accanto alla creatura.",
                            sign = "lei sparisce e a terra resta uno scrigno pieno.",
                        },
                        "Raccogli lo scrigno pieno. Ripeti fino a 3, poi riporta tutto ad Anastasia.",
                    },
                    items = { { 7308, 1 }, { 7247, 1 }, { 7292, 3 } },
                    pins = {
                        { 1458, 85.7, 10.1, "La pergamena e la cassa" },
                        { 1458, 53.3, 74.6, "Le creature invisibili" },
                    },
                    warn = "Sono di livello 16-17 e vanno chiuse nello scrigno mentre sono stordite: non finirle prima.",
                },
                {
                    1961,
                    "Gathering Materials",
                    "Uccidi i maghi di Dalaran attorno ad Ambermill, in Silverpine Forest, finché hai 6 gemme. "
                        .. "Porta gemme e stoffa a Josef Gregorian, il sarto di Undercity.",
                    items = { { 7293, 6 }, { 2589, 10 } },
                    pins = { { 1421, 60.9, 63.2, "Maghi di Dalaran" } },
                    warn = "Più ti avvicini al centro del villaggio e più i maghi sono forti: resta sul bordo ovest, dove sono di livello 13-15.",
                },
                {
                    1962,
                    "Spellfire Robes",
                    "Parla di nuovo con Josef Gregorian o con i suoi aiutanti: la veste è pronta.",
                },
            },
        },
        {
            id = "netherlace",
            name = "La veste Nether-lace",
            level = 26,
            group = "alone",
            icon = { item = 7512 },
            about = "La seconda veste, tutta in Ashenvale con consegna {al Crocevia|a The Crossroads}. "
                .. "Si può saltare; conviene se stai già facendo missioni in quella zona.",
            rewards = {
                { item = 7512, "La veste lunga: 6 di Stamina, Intellect e Spirit.", choice = true },
                { item = 9515, "La giacca: 6 di Stamina e 9 di Intellect, ma senza Spirit.", choice = true },
            },
            tips = {
                "Impara il teletrasporto per Orgrimmar e Undercity: i viaggi di questa catena si accorciano molto.",
            },
            steps = {
                {
                    1943,
                    "Speak with Deino",
                    "La dà Anastasia Hartwell a Undercity, ma non serve passare da lei: "
                        .. "Deino è a Orgrimmar, nella Valley of Spirits.",
                },
                {
                    1944,
                    "Waters of Xavian",
                    "Dal volo di Splintertree Post vai alla cascata più alta di Xavian, a est di Ashenvale. "
                        .. "Nuota sotto l'acqua che cade fino alla roccia e usa la fiasca di Deino.",
                    where = "Solo la cascata a nord del lago: in quella più a sud non funziona.",
                    sign = "la fiasca diventa Xavian Water Sample.",
                    items = { { 7268, 1 } },
                    pins = { { 1440, 76.3, 41.5, "La cascata di Xavian" } },
                    warn = "La fiasca funziona solo proprio sotto la cascata, a contatto con la roccia.",
                },
                {
                    1945,
                    "Laughing Sisters",
                    "Torna in Ashenvale, vicino a Raynewood Retreat, e prendi 12 ciocche dalle driadi. "
                        .. "Poi portale a Kil'hala, il sarto troll {del Crocevia|di The Crossroads}.",
                    spells = { 5143 },
                    items = { { 7270, 12 } },
                    pins = { { 1440, 58.5, 57.5, "Driadi Laughing Sister" } },
                    warn = "Resistono a fuoco e gelo: usa le magie arcane. Stai lontano dalla torre bianca a nord-est, le guardie colpiscono forte.",
                },
                {
                    1946,
                    "Nether-lace Garment",
                    "Parla ancora con Kil'hala e scegli tra veste e giacca.",
                },
            },
        },
        {
            id = "wand",
            name = "La bacchetta di Tabetha",
            level = 30,
            group = "dungeon",
            icon = { item = 7514 },
            about = "Una delle migliori bacchette per salire di livello, a scelta tra gelo, fuoco e arcano. "
                .. "Si apre al 30, ma i nemici arrivano al 39: è più comoda verso il 36, insieme alla Library.",
            rewards = {
                {
                    item = 7514,
                    "Per chi {gioca Gelo|gioca Frost}: 9 danni in più alle magie di gelo.",
                    choice = true,
                },
                {
                    item = 7513,
                    "Per chi {gioca Fuoco|gioca Fire}: 9 danni in più alle magie di fuoco.",
                    choice = true,
                },
                {
                    item = 11263,
                    "Per chi {gioca Arcano|gioca Arcane}: 9 danni in più alle magie arcane.",
                    choice = true,
                },
            },
            bring = {
                {
                    item = 1529,
                    count = 1,
                    "Si trova di rado nelle vene di stagno, ferro e oro: comprala all'asta.",
                },
            },
            tips = {
                "Prendi da Tabetha Hidden Secrets e Items of Power nella stessa visita: si fanno in parallelo.",
                "Arriva da Tabetha da ovest, partendo da Brackenwall Village: a est i nemici sono più forti.",
            },
            steps = {
                {
                    1947,
                    "Journey to the Marsh",
                    "La dà un maestro dei {maghi|Mage} a Orgrimmar, Undercity o Thunder Bluff. "
                        .. "Vola a Brackenwall Village e raggiungi la casa di Tabetha, in mezzo a Dustwallow Marsh.",
                    warn = "Attorno alla casa i nemici sono di livello 38-40: passa alla larga e non fermarti a combattere.",
                },
                {
                    1949,
                    "Hidden Secrets",
                    "Vai da Magus Tirth, alla pista delle corse di Shimmering Flats, in Thousand Needles.",
                },
                {
                    1950,
                    "Get the Scoop",
                    "Trova l'assistente di Tirth: è stato trasformato in un pollo, dall'altra parte della pista.",
                    parts = {
                        "Attraversa la pista verso est, fino alla torre.",
                        {
                            "Seleziona il piccolo pollo Plucky Johnson e scrivi /beckon: torna uomo.",
                            first = "Il pollo selezionato.",
                            where = "Vicino a lui, ai piedi della torre. Un pollo comprato non vale.",
                            sign = "torna uomo e puoi parlargli. Con /chicken si trasforma solo per un attimo.",
                        },
                        "Parlagli per avere la frase, poi torna da Tirth.",
                    },
                    pins = { { 1441, 79.6, 75.6, "Il pollo Plucky Johnson" } },
                    warn = 'Se non lo vedi, scrivi /target "Plucky" Johnson quando sei vicino alla torre.',
                },
                {
                    1951,
                    "Rituals of Power",
                    "Nella Library di Scarlet Monastery, all'inizio del lungo corridoio che porta ad Arcanist Doan, "
                        .. "prendi il libro dallo scaffale a sinistra. Poi portalo a Tabetha.",
                    items = { { 7274, 1 } },
                    group = "dungeon",
                    dungeon = "scarletLibrary",
                    boss = 6487,
                    warn = "Doan è più avanti del libro: raccoglilo prima di arrivare da lui, così non lo dimentichi.",
                },
                {
                    1948,
                    "Items of Power",
                    "Porta a Tabetha una giada e il Bolt Charged Bramble, che si crea in Arathi Highlands.",
                    parts = {
                        "Uccidi i troll Witherbark finché hai 10 Witherbark Totem Stick.",
                        "Al Circle of Outer Binding libera la pietra dagli elementali, uno alla volta.",
                        {
                            "Sali sulla pietra al centro, usa i bastoncini e aspetta il fulmine, circa 10 secondi.",
                            first = "I 10 bastoncini nelle borse.",
                            where = "Solo al Circle of Outer Binding, non a Inner Binding. Fai clic "
                                .. "destro sui bastoncini, non sulla pietra.",
                            sign = "dopo il fulmine il rovo compare sopra la pietra.",
                        },
                        {
                            "Raccogli il rovo dalla pietra e portalo a Tabetha con la giada.",
                            sign = "Bolt Charged Bramble è nelle borse: non ci entra automaticamente e, se aspetti, sparisce.",
                        },
                    },
                    items = { { 7272, 1 }, { 1529, 1 }, { 7273, 10 } },
                    pins = {
                        { 1417, 65.7, 63.8, "Troll Witherbark" },
                        { 1417, 52, 50.7, "Circle of Outer Binding" },
                    },
                    group = "help",
                    after = { 1 },
                    warn = "Tre elementali di livello 33-39 stanno attorno alla pietra: attirali uno alla volta prima di usare i bastoncini.",
                },
                {
                    1952,
                    "Mage's Wand",
                    "Consegnati libro, rovo e giada, aspetta che Tabetha finisca il rito e scegli la bacchetta della tua scuola.",
                    after = { 4, 5 },
                },
            },
        },
        {
            id = "celestial",
            name = "Il potere celeste",
            level = 35,
            group = "dungeon",
            icon = { item = 7515 },
            about = "Un bastone molto forte o una sfera che ridà mana. Si apre al 35, ma tutte le missioni sono "
                .. "di livello 40: è il momento giusto, con un gruppo per Uldaman.",
            rewards = {
                {
                    item = 9517,
                    "Il bastone: 46 di danno magico e 8 di Intellect. Il salto più grande se non hai una buona arma.",
                    choice = true,
                },
                {
                    item = 7515,
                    "La sfera: 13 di danno magico e, usata, fino a 1200 mana ogni 30 minuti. Resta utile a lungo.",
                    choice = true,
                },
            },
            tips = {
                "Bevi e fai la gemma di mana prima di ogni prova da Tabetha: il tempo parte appena accetti.",
                "Se una prova a tempo va male, abbandona la missione e riprendila da Tabetha.",
            },
            steps = {
                {
                    1953,
                    "Return to the Marsh",
                    "La dà un maestro dei {maghi|Mage} a Orgrimmar, Undercity o Thunder Bluff, ma puoi anche andare "
                        .. "direttamente da Tabetha.",
                },
                {
                    1954,
                    "The Infernal Orb",
                    "Al Mannoroc Coven, nel sud di Desolace, uccidi i Burning Blade Summoner finché uno lascia la sfera.",
                    items = { { 7291, 1 } },
                    pins = {
                        { 1443, 53.3, 79.3, "Burning Blade Summoner" },
                        { 1443, 50, 74.8, "Burning Blade Summoner" },
                    },
                    warn = "Ogni evocatore ha un demone: uccidi prima quello. Attento ai demoni che girano in coppia.",
                },
                {
                    1955,
                    "The Exorcism",
                    "Tabetha libera il demone nel suo giardino: è un'élite di livello 40 e hai 3 minuti per ucciderlo. Colpisce solo da vicino, quindi tienilo lontano.",
                    first = "Allontana gli animali attorno alla casa: anche loro ti attaccano.",
                    where = "Nel giardino accanto alla casa di Tabetha, sul lato aperto. Un amico può aiutarti.",
                    sign = "il diario segna il demone ucciso. Parla con Tabetha prima "
                        .. "che scada il tempo, o non vale.",
                    lost = "se il tempo scade, abbandona la missione e riprendila da Tabetha: il demone torna.",
                    parts = {
                        "Apri con Frostbolt dalla distanza massima.",
                        "Quando arriva, Frost Nova e qualche passo indietro, poi ancora Frostbolt.",
                        "Se si libera, Cone of Cold per rallentarlo e Blink per allontanarti.",
                        "Finito il mana, usa la gemma o Evocation. Poi parla subito con Tabetha.",
                    },
                    spells = { 116, 122, 120, 1953, 12051 },
                    group = "help",
                    pins = { { 1445, 45.8, 57, "Demon of the Orb" } },
                    warn = "Accetta solo con vita e mana pieni e, se puoi, con un amico già accanto.",
                },
                {
                    1956,
                    "Power in Uldaman",
                    "Uccidi l'Obsidian Sentinel e prendi la sua fonte di energia. Dall'ingresso sul retro di Uldaman "
                        .. "è subito dietro la prima porta.",
                    spells = { 1449, 120 },
                    items = { { 8053, 1 } },
                    group = "dungeon",
                    dungeon = "uldaman",
                    boss = 7023,
                    pins = { { 1418, 67, 44, "Ingresso sul retro di Uldaman" } },
                    warn = "Rimanda indietro le magie lanciate su di lui: usa Arcane Explosion, Cone of Cold o la bacchetta.",
                },
                {
                    1957,
                    "Mana Surges",
                    "Si apre un varco fuori dalla casa: uccidi 12 Mana Surge in 10 minuti. Non sono élite e non si aiutano: "
                        .. "allontanati e colpiscile una alla volta dalla distanza massima.",
                    where = "Solo le Mana Surge che escono dal varco accanto alla casa di Tabetha.",
                    sign = "il diario segna 12 su 12. Consegna subito: uccidere non basta, i "
                        .. "10 minuti valgono fino alla consegna.",
                    lost = "se il tempo scade, abbandona la missione e riprendila da Tabetha.",
                    spells = { 604 },
                    pins = { { 1445, 45.8, 56.9, "Il varco delle Mana Surge" } },
                    warn = "Lancia Dampen Magic su di te prima di iniziare: i loro colpi sono magici.",
                },
                {
                    1958,
                    "Celestial Power",
                    "Parla con Tabetha e scegli. Bastone se la tua arma è debole, sfera se hai già una buona arma a una mano.",
                },
            },
        },
        {
            id = "spellbook",
            name = "Il libro di magie personale",
            level = 42,
            group = "dungeon",
            icon = { item = 221344 },
            about = "Un'ottima mano sinistra per i livelli 40 e oltre, da un bibliotecario di Undercity. "
                .. "Prendi la missione prima di andare a Zul'Farrak.",
            rewards = {
                { item = 221344, "Mano sinistra: 16 di danno magico e 9 di Intellect." },
            },
            tips = {
                "I materiali cadono solo con la missione nel diario: senza, Zul'Farrak va rifatto.",
                "I tre materiali si raccolgono in qualsiasi ordine.",
            },
            steps = {
                {
                    82084,
                    "A Lesson in Literacy",
                    "Raccogli tre materiali in tre zone diverse e riportali a Owen Thadd.",
                    parts = {
                        "The Hinterlands: una penna intatta dai gufi-orso.",
                        "Feralas: 5 resine dagli insetti Zukk'ash, a sud di Camp Mojache.",
                        "Zul'Farrak: 8 papiri dagli zombi che escono dalle tombe, a metà dungeon.",
                    },
                    items = { { 221359, 1 }, { 221361, 5 }, { 221360, 8 } },
                    pins = {
                        { 1425, 51.4, 47, "Gufi-orso: la penna" },
                        { 1444, 76.6, 62.9, "Zukk'ash: la resina" },
                    },
                    group = "dungeon",
                    dungeon = "zulfarrak",
                    warn = "Di' al gruppo che ti servono le tombe di Zul'Farrak: spesso si saltano.",
                },
            },
        },
        {
            id = "morphaz",
            name = "I tesori di Archmage Xylem",
            level = 50,
            group = "dungeon",
            icon = { item = 20035 },
            about = "La catena più importante prima del 60: un pugnale, una collana e un {monile|Trinket} tutti insieme. "
                .. "Due passi da solo in Azshara, poi Sunken Temple con il gruppo.",
            rewards = {
                {
                    item = 20035,
                    "Pugnale: 60 di danno magico, e Frostbolt a volte ridà 50 mana. Tra le armi migliori fino al 60.",
                },
                { item = 20037, "Collana: 16 di danno magico e 6 di Intellect." },
                {
                    item = 20036,
                    "{Monile|Trinket} per chi gioca {Fuoco|Fire}: danni di fuoco e più forza al prossimo Fire Blast.",
                },
            },
            tips = {
                "Su Forever ricevi tutti e tre gli oggetti, non uno a scelta.",
                "Prima di Sunken Temple prendi anche le sue altre missioni: si finiscono nella stessa visita.",
            },
            steps = {
                {
                    8250,
                    "Magecraft",
                    "La dà un maestro dei {maghi|Mage} a Orgrimmar, Undercity o Thunder Bluff. In Azshara, al bivio delle Ruins of Eldarath "
                        .. "vai a nord fino alle rocce: Sanath Lim-yo ti teletrasporta alla torre di Archmage Xylem.",
                    pins = { { 1447, 28.1, 50.1, "Sanath Lim-yo" } },
                    warn = "Scendi dalla cavalcatura prima di parlargli, altrimenti il teletrasporto non riesce.",
                },
                {
                    8251,
                    "Magic Dust",
                    "Uccidi gli elfi del sangue nel campo Thalassian Base Camp, a nord di Azshara, finché hai 10 polveri. "
                        .. "Resta sulle rocce alte: dal basso il campo non si raggiunge.",
                    items = { { 20028, 10 } },
                    pins = {
                        { 1447, 57, 28, "Elfi del sangue" },
                        { 1447, 53.4, 21.8, "Kim'jael: un'altra missione qui" },
                    },
                    warn = "Gli elfi sono molto vicini tra loro: parti dal basso del campo e attirane uno alla volta.",
                },
                {
                    8252,
                    "The Siren's Coral",
                    "Uccidi le Spitelash Siren tra le Ruins of Eldarath e la spiaggia, finché hai 6 coralli, e torna alla torre.",
                    spells = { 118 },
                    items = { { 20029, 6 } },
                    pins = {
                        { 1447, 38.5, 52.5, "Spitelash Siren" },
                        { 1447, 46.5, 63.5, "Spitelash Siren" },
                    },
                    warn = "Le naga stanno in gruppi: Polymorph funziona su di loro, tienine una ferma mentre uccidi l'altra.",
                },
                {
                    8253,
                    "Destroy Morphaz",
                    "In Sunken Temple uccidi Morphaz, il draco verde vicino alla fine, e prendi l'Arcane Shard. "
                        .. "Riportalo ad Archmage Xylem.",
                    items = { { 20085, 1 } },
                    group = "dungeon",
                    dungeon = "sunkenTemple",
                    boss = 5719,
                    warn = "Morphaz combatte sempre insieme ad Hazzas: preparatevi a due draghi. Non uscire senza aver raccolto l'Arcane Shard.",
                },
            },
        },
        {
            id = "cookbook",
            name = "Il sigillo di Eldre'Thalas",
            level = 54,
            group = "dungeon",
            icon = { item = 18468 },
            about = "Un libro raro di Dire Maul, da riportare nella sua biblioteca. Il premio serve soprattutto a chi "
                .. "gioca {Arcano|Arcane}: per gli altri vendere il libro può convenire di più.",
            rewards = {
                { item = 18468, "{Monile|Trinket}: 21 di danno arcano e 4 mana ogni 5 secondi." },
            },
            bring = {
                {
                    item = 18249,
                    count = 1,
                    "Apre le porte della biblioteca: la lascia Pusillin in Dire Maul East. Basta che l'abbia uno del gruppo.",
                },
            },
            tips = {
                "Il libro si può scambiare e vendere: guarda anche all'asta.",
            },
            steps = {
                {
                    7500,
                    "The Arcanist's Cookbook",
                    "Trova il libro in Dire Maul o all'asta, usalo per avere la missione e portalo a Lorekeeper Kildrath, nella biblioteca di Dire Maul North.",
                    where = "Il libro si apre ovunque, anche fuori da Dire Maul. Si consegna solo nella biblioteca.",
                    sign = "la missione entra nel diario dopo il clic sul libro.",
                    parts = {
                        "Il libro lo lasciano alcuni boss delle tre ali; può essere anche nei Dusty Tome, i libretti rossi sparsi per il dungeon.",
                        "La biblioteca è in fondo a Dire Maul North, dietro due porte chiuse a chiave.",
                    },
                    items = { { 18358, 1 } },
                    group = "dungeon",
                    dungeon = "direMaulNorth",
                    pins = { { 1444, 59.2, 45.1, "Ingresso di Dire Maul" } },
                    warn = "Nella biblioteca ci sono più studiosi: quello del {mago|Mage} è Kildrath, non Lydros.",
                },
            },
        },
        {
            id = "water",
            name = "L'acqua migliore",
            level = 60,
            group = "dungeon",
            icon = { spell = 10140 },
            about = "Insegna l'ultimo grado di Conjure Water. Da fare appena arrivi al 60: "
                .. "in ogni dungeon e raid tutti chiedono l'acqua al {mago|Mage}.",
            rewards = {
                { spell = 10140, "Il grado 7: acqua che ridà 5048 mana, per te e per tutto il gruppo." },
            },
            bring = {
                {
                    item = 18249,
                    count = 1,
                    "Apre le porte della biblioteca: la lascia Pusillin in Dire Maul East. Basta che l'abbia uno del gruppo.",
                },
            },
            tips = {
                "Se al gruppo manca la chiave, cominciate da Dire Maul East: lì ci sono sia Pusillin sia Hydrospawn.",
                "Un {ladro|Rogue} con 300 di Lockpicking apre le porte anche senza chiave.",
            },
            steps = {
                {
                    7463,
                    "Arcane Refreshment",
                    "Prendi la missione da Lorekeeper Lydros e portagli l'essenza di Hydrospawn, il boss d'acqua di Dire Maul East.",
                    parts = {
                        "In Dire Maul North apri la prima porta e segui il muro a sinistra, lontano dalle iene.",
                        "Scendi dalla rampa più a sinistra, apri la seconda porta e parla con Lydros.",
                        "In Dire Maul East uccidi Hydrospawn, in fondo al corridoio a sud-est del cortile centrale.",
                        "Raccogli l'essenza e torna da Lydros.",
                    },
                    items = { { 18299, 1 } },
                    group = "dungeon",
                    dungeon = "direMaulEast",
                    boss = 13280,
                    pins = { { 1444, 59.2, 45.1, "Ingresso di Dire Maul" } },
                    warn = "Prendi la missione prima di Dire Maul East, altrimenti l'essenza non cade. Lydros la dà solo al 60.",
                },
            },
        },
        {
            id = "pig",
            name = "Polymorph: il maiale",
            level = 60,
            group = "alone",
            icon = { spell = 28272 },
            about = "Trasforma i nemici in maiali invece che in pecore. Cambia solo l'aspetto: "
                .. "è un ricordo divertente, da fare quando hai tempo.",
            rewards = {
                { spell = 28272, "Funziona come il Polymorph normale, ma il nemico diventa un maiale." },
            },
            tips = {
                "Per salire alla torre di Xylem parla con Sanath Lim-yo, ai piedi delle rocce, senza cavalcatura.",
            },
            steps = {
                {
                    { 9362, 90789 },
                    "Warlord Krellian",
                    "Serve una sola Prismatic Shell. La via più semplice è Warlord Krellian, livello 55, nel Temple of Zin-Malor "
                        .. "tra le Ruins of Eldarath. In alternativa Scalebeard, nella grotta sotto la baia.",
                    items = { { 23250, 1 } },
                    pins = {
                        { 1447, 41, 53, "Warlord Krellian" },
                        { 1447, 51.7, 49.5, "Scalebeard" },
                    },
                    warn = "Krellian ha una guardia accanto: trasformala con Polymorph e pensa prima a lui.",
                },
                {
                    9364,
                    "Fragmented Magic",
                    "Lancia Polymorph sulle naga Spitelash sotto la torre e uccidi 50 dei piccoli cloni che appaiono. Poi torna da Xylem.",
                    parts = {
                        {
                            "Trasforma una naga: dopo qualche secondo si divide in piccoli cloni.",
                            first = "Usa la pecora: la variante tartaruga non crea cloni. In "
                                .. "raid la missione non avanza.",
                            where = "Su qualsiasi naga Spitelash di Azshara. Puoi ritrasformare la stessa più volte.",
                            sign = "attorno alla naga appaiono i cloni.",
                        },
                        {
                            "Avvicinati e uccidili tutti insieme con Arcane Explosion.",
                            sign = "il conto nel diario sale a ogni clone ucciso.",
                        },
                        "Passa alla naga successiva, fino a 50.",
                    },
                    spells = { 118, 122, 1449 },
                    pins = {
                        { 1447, 29.9, 53.5, "Naga da trasformare" },
                        { 1447, 36.2, 54.6, "Naga da trasformare" },
                    },
                    warn = "I cloni hanno poca vita: usa il grado 1 di Arcane Explosion per risparmiare mana.",
                },
            },
        },
    },
})
