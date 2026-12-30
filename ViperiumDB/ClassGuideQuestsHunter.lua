local _, addon = ...
-- The class quests of the Hunter (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuideContent.wanted(3) then
    return
end
-- What happens in each of the three practice tames, whatever the beast.
local taming = { 1494, 5116 }
local lostRod =
    "Se finisci le 3 cariche o perdi la Taming Rod, abbandona la missione e riprendila: te ne danno un'altra."
addon.ClassGuideContent.addQuests(3, {
    names = {
        [883] = "Call Pet",
        [982] = "Revive Pet",
        [1494] = "Track Beasts",
        [1515] = "Tame Beast",
        [2641] = "Dismiss Pet",
        [5116] = "Concussive Shot",
        [5149] = "Beast Training",
        [5384] = "Feign Death",
        [6991] = "Feed Pet",
    },
    chains = {
        {
            id = "pet",
            name = "Il tuo primo famiglio",
            level = 10,
            group = "alone",
            icon = { spell = 1515 },
            about = "Domi tre bestie di prova, poi impari a tenerne una tua. È la missione più importante "
                .. "della classe: falla appena arrivi al 10, perché il famiglio tiene i nemici lontani da te.",
            rewards = {
                { spell = 1515, "Doma una bestia di livello pari o inferiore al tuo." },
                { spell = 883, "Richiama il famiglio al tuo fianco." },
                { spell = 2641, "Congeda il famiglio, senza perderlo." },
                { spell = 5149, "Insegna al famiglio nuove abilità. Arriva con l'ultima missione." },
                { spell = 6991, "Nutre il famiglio: contento fa più danni. Arriva con l'ultima missione." },
                { spell = 982, "Riporta in vita il famiglio. Arriva con l'ultima missione." },
            },
            tips = {
                "Per domare serve stare fermi circa 20 secondi mentre la bestia ti colpisce: parti con la vita piena e "
                    .. "senza altri nemici vicino.",
                "Comincia da lontano con Concussive Shot: la bestia arriva più tardi e prendi meno colpi. "
                    .. "Poi non colpirla più: ti serve viva.",
                "Il famiglio di prova resta 10 minuti: torna subito a consegnare. "
                    .. "Prima della bestia successiva congedalo, perché ne puoi avere uno solo.",
                "Finita la serie, doma subito una bestia tua e porta con te il cibo che mangia: "
                    .. "se resta scontento fa meno danni e può andarsene.",
            },
            paths = {
                {
                    races = { 2, 8 },
                    steps = {
                        {
                            { 6068, 6069, 6070 },
                            "The Hunter's Path",
                            "Un istruttore dei {cacciatori|Hunter} ti manda da Thotar, a Razor Hill. "
                                .. "Se sei già lì puoi saltarla: Thotar ti dà comunque la missione dopo.",
                        },
                        {
                            6062,
                            "Taming the Beast",
                            "Usa la Taming Rod su un Dire Mottled Boar, livello 6-7: "
                                .. "ce ne sono tutto intorno a Razor Hill. Torna da Thotar con il cinghiale.",
                            first = "Non devi avere un altro animale con te.",
                            where = "Su qualsiasi Dire Mottled Boar. Resta fermo e vicino per i 10 secondi della doma: "
                                .. "i colpi non la fermano, muoverti o essere stordito sì.",
                            sign = "la bestia diventa amica e ti segue. Portala con te dall'istruttore.",
                            spells = taming,
                            pins = { { 1411, 52, 50, "Cinghiali a sud di Razor Hill" } },
                            lost = lostRod,
                        },
                        {
                            6083,
                            "Taming the Beast",
                            "Doma un Surf Crawler, un granchio di livello 7-8. Vive sulla costa est: "
                                .. "molti sono di fronte a Sen'jin Village, pochi ma più vicini a nord-est di Razor Hill.",
                            first = "Lascia andare l'animale del passo prima, se è ancora con te: se ne tiene uno solo.",
                            where = "Su qualsiasi Surf Crawler. Resta fermo e vicino per i 10 secondi della doma: i "
                                .. "colpi non la fermano, muoverti o essere stordito sì.",
                            sign = "la bestia diventa amica e ti segue. Portala con te dall'istruttore.",
                            spells = taming,
                            pins = { { 1411, 60, 25.3, "Granchi più vicini a Razor Hill" } },
                            warn = "Aspettalo sulla spiaggia: in acqua profonda arrivano altri nemici.",
                            lost = lostRod,
                        },
                        {
                            6082,
                            "Taming the Beast",
                            "Doma un Armored Scorpid, livello 7-8, a ovest di Razor Hill. "
                                .. "Alla consegna impari a domare, richiamare e congedare un famiglio tuo.",
                            first = "Lascia andare l'animale del passo prima, se è ancora con te: se ne tiene uno solo.",
                            where = "Su qualsiasi Armored Scorpid. Resta fermo e vicino per i 10 secondi della doma: "
                                .. "i colpi non la fermano, muoverti o essere stordito sì.",
                            sign = "la bestia diventa amica e ti segue. Portala con te dall'istruttore.",
                            spells = taming,
                            pins = { { 1411, 43.7, 45.5, "Scorpioni più vicini a Razor Hill" } },
                            lost = lostRod,
                        },
                        {
                            6081,
                            "Training the Beast",
                            "Vai a Orgrimmar da Ormak Grimshot, nella Valley of Honor. "
                                .. "Ti insegna ad addestrare, nutrire e rianimare il famiglio.",
                            warn = "Non rimandarla: senza questa non puoi nutrire né rianimare il famiglio.",
                        },
                    },
                },
                {
                    races = { 6 },
                    steps = {
                        {
                            { 6065, 6066, 6067 },
                            "The Hunter's Path",
                            "Un istruttore dei {cacciatori|Hunter} ti manda da Yaw Sharpmane, a Bloodhoof Village. "
                                .. "Se sei già lì puoi saltarla: Yaw ti dà comunque la missione dopo.",
                        },
                        {
                            6061,
                            "Taming the Beast",
                            "Usa la Taming Rod su un Adult Plainstrider, livello 6-7, nei prati intorno a "
                                .. "Bloodhoof Village. Torna da Yaw con l'animale.",
                            first = "Non devi avere un altro animale con te.",
                            where = "Su qualsiasi Adult Plainstrider. Resta fermo e vicino per i 10 secondi della "
                                .. "doma: i colpi non la fermano, muoverti o essere stordito sì.",
                            sign = "la bestia diventa amica e ti segue. Portala con te dall'istruttore.",
                            spells = taming,
                            pins = { { 1412, 47.8, 51.4, "Plainstrider a nord del villaggio" } },
                            warn = "Leggi bene il nome: deve essere Adult Plainstrider, non un altro Plainstrider.",
                            lost = lostRod,
                        },
                        {
                            6087,
                            "Taming the Beast",
                            "Doma un Prairie Stalker, un lupo di livello 7-8, nei prati a nord di Bloodhoof Village.",
                            first = "Lascia andare l'animale del passo prima, se è ancora con te: se ne tiene uno solo.",
                            where = "Su qualsiasi Prairie Stalker. Resta fermo e vicino per i 10 secondi della doma: "
                                .. "i colpi non la fermano, muoverti o essere stordito sì.",
                            sign = "la bestia diventa amica e ti segue. Portala con te dall'istruttore.",
                            spells = taming,
                            pins = { { 1412, 49.5, 50.8, "Lupi più vicini al villaggio" } },
                            lost = lostRod,
                        },
                        {
                            6088,
                            "Taming the Beast",
                            "Doma uno Swoop, un rapace di livello 7-9, a nord di Bloodhoof Village. "
                                .. "Alla consegna impari a domare, richiamare e congedare un famiglio tuo.",
                            first = "Lascia andare l'animale del passo prima, se è ancora con te: se ne tiene uno solo.",
                            where = "Su qualsiasi Swoop. Resta fermo e vicino per i 10 secondi della doma: i "
                                .. "colpi non la fermano, muoverti o essere stordito sì.",
                            sign = "la bestia diventa amica e ti segue. Portala con te dall'istruttore.",
                            spells = taming,
                            pins = { { 1412, 47.9, 53.2, "Swoop più vicini al villaggio" } },
                            warn = "Sono pochi e si spostano: accendi Track Beasts per vederli sulla minimappa.",
                            lost = lostRod,
                        },
                        {
                            6089,
                            "Training the Beast",
                            "Vai a Thunder Bluff da Holt Thunderhorn, su Hunter Rise. "
                                .. "Ti insegna ad addestrare, nutrire e rianimare il famiglio.",
                            warn = "Non rimandarla: senza questa non puoi nutrire né rianimare il famiglio.",
                        },
                    },
                },
                {
                    races = { 34 },
                    steps = {
                        {
                            94007,
                            "Taming the Beast",
                            "Elayaa Easewind, a Shen'dar Village, ti manda da Quel'ana Quickgale a Valanaar. "
                                .. "Se sei già a Valanaar puoi saltarla.",
                        },
                        {
                            94978,
                            "Taming the Beast",
                            "Usa la Taming Rod su un Windsong Crawler, un granchio di livello 8-9. "
                                .. "Sta lungo fiumi e laghi di Zephras Isle. Torna da Quel'ana con l'animale.",
                            first = "Non devi avere un altro animale con te.",
                            where = "Su qualsiasi Windsong Crawler. Resta fermo e vicino per i 10 secondi della doma: "
                                .. "i colpi non la fermano, muoverti o essere stordito sì.",
                            sign = "la bestia diventa amica e ti segue. Portala con te dall'istruttore.",
                            spells = taming,
                            pins = { { 2521, 51.7, 72.5, "Granchi più vicini a Valanaar" } },
                            lost = lostRod,
                        },
                        {
                            94979,
                            "Taming the Beast",
                            "Doma un Ornery Galestrider, livello 8-9, nelle Gustberry Lowlands, "
                                .. "appena fuori Valanaar verso ovest.",
                            first = "Lascia andare l'animale del passo prima, se è ancora con te: se ne tiene uno solo.",
                            where = "Su qualsiasi Ornery Galestrider. Resta fermo e vicino per i 10 secondi della "
                                .. "doma: i colpi non la fermano, muoverti o essere stordito sì.",
                            sign = "la bestia diventa amica e ti segue. Portala con te dall'istruttore.",
                            spells = taming,
                            lost = lostRod,
                        },
                        {
                            94013,
                            "Taming the Beast",
                            "Doma un Vuldren Alpha, livello 10, nella parte sud delle Gustberry Lowlands. "
                                .. "Alla consegna impari a domare, richiamare e congedare un famiglio tuo.",
                            first = "Lascia andare l'animale del passo prima, se è ancora con te: se ne tiene uno solo.",
                            where = "Su qualsiasi Vuldren Alpha. Resta fermo e vicino per i 10 secondi della doma: i "
                                .. "colpi non la fermano, muoverti o essere stordito sì.",
                            sign = "la bestia diventa amica e ti segue. Portala con te dall'istruttore.",
                            spells = taming,
                            pins = { { 2521, 54.1, 75.1, "Vuldren Alpha più vicini a Valanaar" } },
                            warn = "È del tuo stesso livello e colpisce più degli altri due: comincia con la vita piena.",
                            lost = lostRod,
                        },
                        {
                            94050,
                            "Training the Beast",
                            "Parla con Quel'dora Quickgale, a Valanaar, a pochi passi da Quel'ana. "
                                .. "Ti insegna ad addestrare, nutrire e rianimare il famiglio.",
                        },
                    },
                },
            },
        },
        {
            id = "ogtinc",
            name = "Le prove di Ogtinc",
            level = 50,
            group = "alone",
            icon = { item = 19992 },
            about = "Due cacce ad Azshara e un drago nel Sunken Temple, per due {monili|Trinket} e una lancia: "
                .. "li ricevi tutti e tre. Fai le prime tre missioni da solo e arriva al dungeon con l'ultima già presa.",
            rewards = {
                {
                    item = 19991,
                    "{Monile|Trinket}: 16 {potenza d'attacco|Attack Power}. Se lo usi, il colpo dopo blocca una bestia sul posto.",
                },
                {
                    item = 19992,
                    "{Monile|Trinket}: 7 {Agilità|Agility}. Se lo usi, il Revive Pet dopo non costa mana.",
                },
                {
                    item = 20083,
                    "Lancia a due mani: 17 {Tempra|Stamina} e 1% di {critico|Crit}.",
                },
            },
            tips = {
                "I mostri di Azshara sono di livello 52-53: se al 50 fatichi, torna un livello o due dopo.",
                "Le corna e le scaglie sono rare: porta munizioni e cibo per il famiglio per una caccia lunga.",
            },
            steps = {
                {
                    8151,
                    "The Hunter's Charm",
                    "La danno Ormak Grimshot a Orgrimmar e Holt Thunderhorn a Thunder Bluff. "
                        .. "Porta ad Azshara, da Ogtinc: sta in cima alla scogliera a nord-est delle Ruins of Eldarath.",
                    pins = { { 1456, 57.3, 89.8, "Holt Thunderhorn" } },
                    warn = "Ogtinc è in alto, non sulla spiaggia: se arrivi dalle rovine devi risalire la scogliera.",
                },
                {
                    8153,
                    "Courser Antlers",
                    "Uccidi i Mosshoof Courser, i cervi di livello 52-53, finché hai 2 corna perfette. "
                        .. "Ne lascia uno circa ogni dodici o più.",
                    items = { { 20017, 2 } },
                    spells = { 1494 },
                    pins = {
                        { 1447, 50.7, 25.6, "Cervi a nord, più vicini a Ogtinc" },
                        { 1447, 40.6, 70, "Cervi a sud delle rovine" },
                    },
                    parts = {
                        "Accendi Track Beasts e parti dai cervi a nord di Ogtinc.",
                        "Se la zona è vuota o affollata, passa a quelli a sud.",
                    },
                    warn = "A sud girano giganti e draconici d'élite: guarda la strada prima di tirare.",
                },
                {
                    8231,
                    "Wavethrashing",
                    "Uccidi i Wavethrasher lungo la costa finché hai 6 scaglie. Il posto migliore è l'estremo est, "
                        .. "intorno alla Tower of Eldara: camminano sulla spiaggia.",
                    items = { { 20087, 6 } },
                    pins = { { 1447, 54.2, 42.3, "Pochi, ma vicini a Ogtinc" } },
                    parts = {
                        "Fatti seguire fino alla spiaggia: in acqua ti muovi piano e non vedi chi arriva.",
                        "Per trovarli scrivi in chat /target Wavethrasher: li seleziona se sono vicini.",
                        "Vanno bene anche i Great Wavethrasher, che però lasciano meno scaglie.",
                    },
                    warn = "Sulla costa ci sono murloc e giganti di livello 54-55: resta lontano dai gruppi.",
                },
                {
                    8232,
                    "The Green Drake",
                    "Entra nel Sunken Temple, nella Swamp of Sorrows, uccidi Morphaz e prendi il suo dente. "
                        .. "Riportalo a Ogtinc per i tre premi.",
                    items = { { 20019, 1 } },
                    spells = { 5384 },
                    group = "dungeon",
                    dungeon = "sunkenTemple",
                    boss = 5719,
                    parts = {
                        "Prendi la missione prima di entrare: il dente cade solo a chi ce l'ha.",
                        "Nella fossa dei draghi vai a sud: Morphaz e Hazzas chiudono il corridoio verso Eranikus.",
                        "Svuotate il corridoio, tirateli insieme contro una parete e uccidete prima Morphaz.",
                        "Raccogli il dente prima di proseguire.",
                    },
                    warn = "Soffiano entrambi in avanti: spara dal fianco e tieni lì anche il famiglio.",
                },
            },
        },
        {
            id = "seal",
            name = "Il sigillo di Eldre'Thalas",
            level = 54,
            group = "dungeon",
            icon = { item = 18473 },
            about = "Un libro perduto di Dire Maul da riportare alla biblioteca, in cambio di un {monile|Trinket} con 10 {Agilità|Agility}. "
                .. "Il libro è raro: non cercarlo apposta, prendilo se cade o compralo all'asta.",
            rewards = {
                {
                    item = 18473,
                    "{Monile|Trinket}: 10 {Agilità|Agility}, 15 {resistenza alla Natura|Nature Resistance} e 45 {potenza d'attacco|Attack Power} contro i demoni.",
                },
            },
            bring = {
                { item = 18361, "Cade a Dire Maul, o si compra alla casa d'aste." },
                {
                    item = 18249,
                    "La chiave per arrivare alla biblioteca: la lascia Pusillin, a Dire Maul est.",
                },
            },
            steps = {
                {
                    7503,
                    "The Greatest Race of Hunters",
                    "Trova il libro, aprilo per prendere la missione e portalo a Lorekeeper Mykos, "
                        .. "nella biblioteca di Dire Maul ovest.",
                    where = "Il libro si apre ovunque, anche fuori da Dire Maul. Si consegna solo nella biblioteca.",
                    sign = "la missione entra nel diario dopo il clic sul libro.",
                    items = { { 18361, 1 } },
                    dungeon = "direMaulWest",
                    pins = {
                        { 1444, 60.3, 30.2, "Entrata ovest" },
                        { 1444, 62.5, 24.9, "Entrata nord" },
                    },
                    parts = {
                        "Il libro cade da alcuni boss di tutte e tre le ali e dai libri impolverati sparsi in giro: "
                            .. "clicca ogni Dusty Tome che vedi.",
                        "Alla biblioteca arrivi dall'ala ovest, o da una porta chiusa dell'ala nord: "
                            .. "per entrambe serve la Crescent Key.",
                        "Senza chiave può aprire un {ladro|Rogue} con {scasso|Lockpicking} 300 o un ingegnere con una carica esplosiva.",
                    },
                    warn = "Mykos ritira i libri di {cacciatori|Hunter}, {paladini|Paladin} e {stregoni|Warlock}: gli altri due custodi non prendono il tuo.",
                },
            },
        },
    },
})
