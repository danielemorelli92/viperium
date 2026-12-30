local _, addon = ...
-- The class quests of the Priest (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuideContent.wanted(5) then
    return
end
local undead, troll = 5, 8
addon.ClassGuideContent.addQuests(5, {
    names = {
        [1243] = "Power Word: Fortitude",
        [2052] = "Lesser Heal",
        [2652] = "Touch of Weakness",
        [9035] = "Hex of Weakness",
        [18137] = "Shadowguard",
        [1277324] = "Dark Sacrifice",
    },
    chains = {
        {
            id = "robesTroll",
            name = "La veste da {sacerdote|Priest}",
            level = 5,
            group = "alone",
            races = { troll },
            icon = { item = 16606 },
            about = "La prima veste della classe, in cambio di una cura e di una benedizione. "
                .. "Si fa in pochi minuti: conviene sempre.",
            rewards = {
                { item = 16606, "Veste di stoffa con {Spirito|Spirit}, utile nei primi livelli." },
            },
            tips = {
                "Se la cura non viene contata, lancia Lesser Heal (Rank 2) dal libro degli incantesimi: "
                    .. "macro e addon a volte usano un altro grado.",
                "Il ferito può sembrare già in piena salute: curalo lo stesso, vale comunque.",
            },
            steps = {
                {
                    5649,
                    "In Favor of Spirituality",
                    "Prendila da Ken'jai prima di lasciare la Valley of Trials e raggiungi Tai'jin a Razor Hill.",
                },
                {
                    5648,
                    "Garments of Spirituality",
                    "Grunt Kor'ja è appena fuori dalla porta sud di Razor Hill, tra le rocce a est della strada. "
                        .. "Lancia su di lei Lesser Heal (Rank 2) e subito dopo Power Word: Fortitude, poi torna da Tai'jin.",
                    first = "Metti sulla barra il Rank 2 dal libro degli incantesimi: il "
                        .. "tasto vecchio può lanciare un altro grado.",
                    where = "Solo su Grunt Kor'ja. Prima la cura, poi subito Power Word: "
                        .. "Fortitude: al contrario non vale.",
                    sign = "ti ringrazia e corre via. Se era già a vita piena e non succede "
                        .. "nulla, abbandona e riprendi la missione.",
                    spells = { 2052, 1243 },
                    warn = "Serve proprio il Rank 2 di Lesser Heal, che impari dall'istruttore al livello 4: "
                        .. "gli altri gradi non contano.",
                },
            },
        },
        {
            id = "robesUndead",
            name = "La veste da {sacerdote|Priest}",
            level = 5,
            group = "alone",
            races = { undead },
            icon = { item = 16607 },
            about = "La prima veste della classe, in cambio di una cura e di una benedizione. "
                .. "Si fa in pochi minuti: conviene sempre.",
            rewards = {
                { item = 16607, "Veste di stoffa con {Spirito|Spirit}, utile nei primi livelli." },
            },
            tips = {
                "Se la cura non viene contata, lancia Lesser Heal (Rank 2) dal libro degli incantesimi: "
                    .. "macro e addon a volte usano un altro grado.",
                "Il ferito può sembrare già in piena salute: curalo lo stesso, vale comunque.",
            },
            steps = {
                {
                    5651,
                    "In Favor of Darkness",
                    "Prendila da Duesten prima di lasciare Deathknell e raggiungi Dark Cleric Beryl a Brill.",
                },
                {
                    5650,
                    "Garments of Darkness",
                    "Deathguard Kel è a nord del cimitero di Brill. "
                        .. "Lancia su di lui Lesser Heal (Rank 2) e subito dopo Power Word: Fortitude, poi torna da Beryl.",
                    first = "Metti sulla barra il Rank 2 dal libro degli incantesimi: il "
                        .. "tasto vecchio può lanciare un altro grado.",
                    where = "Solo su Deathguard Kel. Prima la cura, poi subito Power "
                        .. "Word: Fortitude: al contrario non vale.",
                    sign = "ti ringrazia e si inchina. Se era già a vita piena e non succede "
                        .. "nulla, abbandona e riprendi la missione.",
                    spells = { 2052, 1243 },
                    warn = "Serve proprio il Rank 2 di Lesser Heal, che impari dall'istruttore al livello 4: "
                        .. "gli altri gradi non contano.",
                },
            },
        },
        {
            id = "hex",
            name = "Hex of Weakness",
            level = 10,
            group = "alone",
            races = { troll },
            icon = { spell = 9035 },
            about = "Una magia che ha solo la tua razza. Basta parlare con il maestro in città: falla appena arrivi al 10.",
            rewards = { { spell = 9035, "Per 2 minuti il nemico colpisce meno forte e riceve meno cure." } },
            tips = {
                "Se sei già in città vai subito da Ur'kyo: dà la missione e la chiude sul posto. Gli altri istruttori servono solo a mandarti lì.",
            },
            steps = {
                {
                    { 5652, 5654, 5655, 5656, 5657 },
                    "Hex of Weakness",
                    "Parla con Ur'kyo nella Valley of Spirits, a Orgrimmar: ti insegna la magia.",
                    pins = {
                        { 1411, 54.3, 42.9, "Tai'jin, Razor Hill" },
                        { 1412, 46.2, 62.3, "Var'jun, Bloodhoof Village" },
                        { 1456, 25.3, 15.3, "Miles Welsh, Spirit Rise" },
                        { 1458, 49, 18.3, "Aelthalyste, War Quarter" },
                    },
                },
            },
        },
        {
            id = "touch",
            name = "Touch of Weakness",
            level = 10,
            group = "alone",
            races = { undead },
            icon = { spell = 2652 },
            about = "Una magia che ha solo la tua razza. Basta parlare con il maestro in città: falla appena arrivi al 10.",
            rewards = {
                {
                    spell = 2652,
                    "Il prossimo che ti colpisce subisce danni d'Ombra e per 2 minuti colpisce meno forte.",
                },
            },
            tips = {
                "Se sei già in città vai subito da Aelthalyste: dà la missione e la chiude sul posto. Gli altri istruttori servono solo a mandarti lì.",
            },
            steps = {
                {
                    { 5658, 5660, 5661, 5662, 5663 },
                    "Touch of Weakness",
                    "Parla con Aelthalyste nel War Quarter, a Undercity: ti insegna la magia.",
                    pins = {
                        { 1411, 54.3, 42.9, "Tai'jin, Razor Hill" },
                        { 1412, 46.2, 62.3, "Var'jun, Bloodhoof Village" },
                        { 1454, 35.6, 87.8, "Ur'kyo, Valley of Spirits" },
                        { 1456, 25.3, 15.3, "Miles Welsh, Spirit Rise" },
                    },
                },
            },
        },
        {
            id = "shadowguard",
            name = "Shadowguard",
            level = 20,
            group = "alone",
            races = { troll },
            icon = { spell = 18137 },
            about = "La seconda magia che ha solo la tua razza. Passa dal maestro quando torni in città per l'addestramento del 20.",
            rewards = {
                {
                    spell = 18137,
                    "Per 10 minuti i primi 3 colpi che subisci fanno danni d'Ombra a chi ti attacca.",
                },
            },
            tips = {
                "Se sei già in città vai subito da Ur'kyo: dà la missione e la chiude sul posto. Gli altri istruttori servono solo a mandarti lì.",
            },
            steps = {
                {
                    { 5680, 5642, 5643 },
                    "Shadowguard",
                    "Torna da Ur'kyo nella Valley of Spirits, a Orgrimmar: ti insegna la magia.",
                    pins = {
                        { 1456, 25.3, 15.3, "Miles Welsh, Spirit Rise" },
                        { 1458, 49, 18.3, "Aelthalyste, War Quarter" },
                    },
                },
            },
        },
        {
            id = "sacrifice",
            name = "Dark Sacrifice",
            level = 20,
            group = "alone",
            races = { undead },
            icon = { spell = 1277324 },
            about = "La seconda magia che ha solo la tua razza. Passa dal maestro quando torni in città per l'addestramento del 20.",
            rewards = {
                {
                    spell = 1277324,
                    "Trasforma parte della tua vita in mana in 15 secondi, di più se hai molto {Spirito|Spirit}.",
                },
            },
            tips = {
                "Se sei già in città vai subito da Aelthalyste: dà la missione e la chiude sul posto. Gli altri istruttori servono solo a mandarti lì.",
            },
            steps = {
                {
                    { 5679, 5644, 5646 },
                    "Dark Sacrifice",
                    "Torna da Aelthalyste nel War Quarter, a Undercity: ti insegna la magia.",
                    pins = {
                        { 1454, 35.6, 87.8, "Ur'kyo, Valley of Spirits" },
                        { 1456, 25.3, 15.3, "Miles Welsh, Spirit Rise" },
                    },
                    warn = "La magia toglie vita: non usarla mentre ti stanno colpendo.",
                },
            },
        },
        {
            id = "morphaz",
            name = "Il sangue di Morphaz",
            level = 50,
            group = "dungeon",
            icon = { item = 19990 },
            about = "La catena più lunga del {sacerdote|Priest}: due raccolte ad Azshara, poi un drago del Sunken Temple. "
                .. "Alla fine ricevi tutti e tre gli oggetti, sia per curare sia per fare danni.",
            rewards = {
                { item = 19990, "{Monile|Trinket}: più cure e, quando lo usi, una cura immediata." },
                { item = 20082, "Bacchetta con danni d'Ombra: per l'Ombra e per salire di livello." },
                { item = 20006, "Anello con danni Sacri: per chi attacca con Smite e Holy Fire." },
            },
            bring = {
                {
                    item = 7972,
                    count = 1,
                    "All'asta costa di solito poche monete e ti risparmia il terzo passo.",
                },
            },
            tips = {
                "Fai prima tutto Azshara: Morphaz lascia il sangue solo se hai già l'ultima missione nel diario.",
                "Ogtinc sta in cima alla scogliera. Non scendere verso la spiaggia: risalire è lungo.",
                "Nel Sunken Temple porta anche le altre missioni del dungeon: basta un solo giro completo.",
            },
            steps = {
                {
                    8254,
                    "Cenarion Aid",
                    "Prendila da Ur'kyo a Orgrimmar o da Malakai Cross a Thunder Bluff. Vola a Valormok, segui la strada "
                        .. "verso est fino alle Ruins of Eldarath e sali a nord-est: Ogtinc è sulla scogliera.",
                    pins = {
                        { 1456, 24.6, 22.6, "Malakai Cross, Spirit Rise" },
                        { 1447, 22, 49.6, "Volo dell'{Orda|Horde}, Valormok" },
                    },
                },
                {
                    8255,
                    "Of Coursers We Know",
                    "Uccidi i Mosshoof Courser, cervi di livello 52-53, finché hai 4 ghiandole. Sono sparsi a nord-est "
                        .. "di Ogtinc e nel sud di Azshara: a sud trovi meno nemici élite. Non tutti la lasciano.",
                    items = { { 20027, 4 } },
                    pins = {
                        { 1447, 51, 27, "Mosshoof Courser, a nord" },
                        { 1447, 37, 69, "Mosshoof Courser, a sud" },
                    },
                    warn = "Contano solo i Courser: Mosshoof Runner e Mosshoof Stag, più a ovest, non danno la ghiandola.",
                },
                {
                    8256,
                    "The Ichor of Undeath",
                    "Se hai comprato l'icore, consegnalo subito a Ogtinc. Altrimenti uccidi i fantasmi degli elfi: quelli "
                        .. "vicino all'ingresso di Azshara sono di livello 45-47, quelli delle Ruins of Eldarath 48-50. "
                        .. "Lo lasciano anche i non morti delle Plaguelands.",
                    items = { { 7972, 1 } },
                    pins = {
                        { 1447, 16.5, 70, "Highborne Apparition e Lichling" },
                        { 1447, 39, 52, "Lingering Highborne" },
                    },
                    warn = "Cade di rado: possono volerci più di 30 uccisioni. L'asta è quasi sempre la via più breve.",
                },
                {
                    8257,
                    "Blood of Morphaz",
                    "Uccidi Morphaz, un drago del Sunken Temple, e porta il suo sangue a Greta Mosshoof, "
                        .. "all'Emerald Sanctuary nel sud di Felwood.",
                    parts = {
                        "Con il gruppo entra nel tempio, nella Swamp of Sorrows: il volo più vicino è Stonard.",
                        "Uccidete i sei difensori sui balconi: cade lo scudo di Jammal'an.",
                        "Uccidete Jammal'an e Ogom, a est della fossa dei draghi.",
                        "A sud ci sono Morphaz e Hazzas, che combattono insieme. Prendi il sangue da Morphaz.",
                        "Vola a Splintertree Post, in Ashenvale, e sali a nord in Felwood fino a Greta.",
                    },
                    items = { { 20025, 1 } },
                    pins = {
                        { 1435, 46.1, 54.8, "Volo dell'{Orda|Horde}, Stonard" },
                        { 1440, 73.2, 61.6, "Volo dell'{Orda|Horde}, Splintertree Post" },
                    },
                    group = "dungeon",
                    dungeon = "sunkenTemple",
                    boss = 5719,
                    warn = "Non tornare da Ogtinc: il sangue si consegna solo a Greta Mosshoof.",
                },
            },
        },
        {
            id = "eldrethalas",
            name = "Il sigillo di Eldre'Thalas",
            level = 54,
            group = "dungeon",
            icon = { item = 18469 },
            about = "Un libro raro di Dire Maul in cambio di un {monile|Trinket} per chi cura. "
                .. "Falla se trovi il libro o se all'asta costa poco: non vale giri fatti apposta.",
            rewards = {
                {
                    item = 18469,
                    "{Monile|Trinket} per le cure, con {Spirito|Spirit} in più nei luoghi sotterranei.",
                },
            },
            bring = {
                { item = 18362, count = 1, "Dai boss e dai Dusty Tome di Dire Maul, oppure all'asta." },
                {
                    item = 18249,
                    count = 1,
                    "La lascia Pusillin nell'ala est di Dire Maul. Basta che l'abbia uno del gruppo.",
                },
            },
            tips = {
                "Senza la chiave aprono la porta anche un {ladro|Rogue} con 300 in Lockpicking o un ingegnere con le cariche.",
            },
            steps = {
                {
                    7504,
                    "Holy Bologna: What the Light Won't Tell You",
                    "Usa il libro per iniziare la missione e portalo a Lorekeeper Javon, nell'Athenaeum: "
                        .. "è la biblioteca in fondo all'ala ovest di Dire Maul.",
                    where = "Il libro si apre ovunque, anche fuori da Dire Maul. Si consegna solo nella biblioteca.",
                    sign = "la missione entra nel diario dopo il clic sul libro.",
                    parts = {
                        "Dall'ala ovest: ci si arriva dopo Immol'thar.",
                        "Dall'ala nord: c'è una porta chiusa, che si apre con la Crescent Key.",
                    },
                    items = { { 18362, 1 } },
                    group = "dungeon",
                    dungeon = "direMaulWest",
                    warn = "Ogni classe ha il suo libro: controlla il titolo prima di comprarlo.",
                },
            },
        },
    },
})
