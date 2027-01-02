local _, addon = ...
-- The class quests of the Warrior (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuideContent.wanted(1) then
    return
end
addon.ClassGuideContent.addQuests(1, {
    names = {
        [71] = "Defensive Stance",
        [355] = "Taunt",
        [772] = "Rend",
        [1160] = "Demoralizing Shout",
        [1715] = "Hamstring",
        [2458] = "Berserker Stance",
        [7386] = "Sunder Armor",
        [20230] = "Retaliation",
        [20252] = "Intercept",
    },
    chains = {
        {
            id = "defensive",
            name = "{Postura da Difesa|Defensive Stance}",
            level = 10,
            group = "alone",
            icon = { spell = 71 },
            about = "Insegna la posizione per difendere il gruppo e le prime due abilità da tank. "
                .. "Falla appena arrivi al 10: serve in ogni dungeon.",
            rewards = {
                { spell = 71, "Meno danni subiti e più minaccia: la posizione del tank." },
                { spell = 7386, "Riduce l'{armatura|Armor} del nemico e lo tiene su di te." },
                { spell = 355, "Costringe un nemico ad attaccarti." },
                { item = 7326, "Ascia a una mano.", choice = true, races = { 2, 6, 8 } },
                { item = 7328, "Mazza a una mano.", choice = true, races = { 2, 6, 8 } },
                { item = 7327, "Pugnale.", choice = true, races = { 2, 6, 8 } },
                { item = 7329, "Spada a una mano.", choice = true, races = { 2, 6, 8 } },
                { item = 7115, "Ascia a una mano.", choice = true, races = { 5 } },
                { item = 7117, "Mazza a una mano.", choice = true, races = { 5 } },
                { item = 7116, "Pugnale.", choice = true, races = { 5 } },
                { item = 7118, "Spada a una mano.", choice = true, races = { 5 } },
                {
                    item = 275290,
                    "Scudo da 311 di {armatura|Armor}: subito utile per difendere.",
                    races = { 34 },
                },
            },
            tips = {
                "Le armi delle ultime missioni si scelgono una volta sola: per fare il tank prendi una spada, un'ascia o una mazza.",
                "Taunt funziona solo nella Defensive Stance: metti le due posizioni a portata di tasto.",
            },
            paths = {
                {
                    races = { 2, 6, 8 },
                    steps = {
                        {
                            1505,
                            "Veteran Uzzek",
                            "Accetta la missione dall'istruttore dei {guerrieri|Warrior} e raggiungi Uzzek, "
                                .. "poco a sud di Far Watch Post, al confine tra Durotar e The Barrens.",
                        },
                        {
                            1498,
                            "Path of Defense",
                            "Uccidi Thunder Lizard e Lightning Hide a Thunder Ridge, a Durotar, finché hai 5 scaglie. "
                                .. "Al ritorno impari la posizione e le due abilità.",
                            items = { { 6486, 5 } },
                            warn = "Sono di livello 9-11, quanto te o più: affrontane una alla volta e mangia tra un combattimento e l'altro.",
                        },
                        {
                            1502,
                            "Thun'grim Firegaze",
                            "Sali sulla collina a est di The Crossroads: Thun'grim ha il campo sulla cima.",
                        },
                        {
                            1503,
                            "Forged Steel",
                            "Recupera l'acciaio rubato a Thun'grim nel campo dei quilboar a nord-ovest, "
                                .. "poi scegli una delle quattro armi.",
                            parts = {
                                "Scendi dalla collina verso nord-ovest e cerca il carro rotto nel campo dei Razormane.",
                                "Attira le guardie una alla volta e lascia passare il cacciatore di ronda con la sua bestia.",
                                {
                                    "Apri la cassa di ferro accanto al carro, poi torna in cima alla collina.",
                                    sign = "hai Forged Steel Bars nelle borse.",
                                },
                            },
                            items = { { 6534, 1 } },
                            pins = { { 1413, 55, 26.6, "Cassa di ferro" } },
                            warn = "I quilboar ricompaiono in fretta: appena hai l'acciaio vai via.",
                        },
                    },
                },
                {
                    races = { 5 },
                    steps = {
                        {
                            1818,
                            "Speak with Dillinger",
                            "Parla con Dillinger a Brill, vicino al cimitero.",
                        },
                        {
                            1819,
                            "Ulag the Cleaver",
                            "Libera Ulag dal mausoleo a nord di Brill, uccidilo (livello 11) e torna da Dillinger "
                                .. "per imparare la posizione e le due abilità.",
                            parts = {
                                "Cerca a terra, accanto al sentiero del mausoleo, la pietra piatta con un teschio.",
                                {
                                    "Con la vita piena, clicca la pietra e poi la porta: Ulag esce.",
                                    first = "Se gli occhi del teschio sono azzurri l'ha appena usata un "
                                        .. "altro: aspetta che si spengano.",
                                    where = "Solo la pietra a terra davanti al mausoleo: le lapidi non servono.",
                                    sign = "la porta si illumina. A quel punto cliccala.",
                                },
                                {
                                    "Uccidilo: è un combattimento corpo a corpo, senza aiutanti.",
                                    where = "Fuori dal mausoleo: chi combatte dentro può restare chiuso.",
                                    sign = "il diario segna Ulag ucciso.",
                                },
                            },
                            warn = "Se Dillinger non ti offre la missione, controlla di non avere già nel diario Path of Defense: "
                                .. "si può fare solo una delle due.",
                        },
                        {
                            1820,
                            "Speak with Coleman",
                            "Coleman Farthing è nella locanda di Brill, la Gallows' End Tavern.",
                        },
                        {
                            1821,
                            "Agamand Heirlooms",
                            "Prendi le quattro armi di famiglia nella cripta degli Agamand, "
                                .. "all'estremità nord di Agamand Mills.",
                            where = "Solo le quattro rastrelliere dentro la cripta.",
                            sign = "hai nelle borse ascia, spada, mazza e pugnale.",
                            parts = {
                                "Entra nella cripta e libera la sala in basso: qui c'è la prima rastrelliera.",
                                "Sali le scale: altre due sono nelle due stanze ai lati.",
                                "L'ultima è nella stanza più in alto. Clicca ogni rastrelliera per prendere l'arma.",
                            },
                            items = { { 7566, 1 }, { 7567, 1 }, { 7568, 1 }, { 7569, 1 } },
                            group = "help",
                            warn = "I non morti arrivano a gruppi di tre o quattro. Da solo colpiscine uno, torna indietro e combatti fuori dalla stanza.",
                        },
                        {
                            1822,
                            "Heirloom Weapon",
                            "Parla di nuovo con Coleman e scegli una delle quattro armi.",
                        },
                    },
                },
                {
                    races = { 34 },
                    steps = {
                        {
                            94003,
                            "The Skybreaker Bulwark",
                            "Uccidi Zaal Stormshield (livello 10) allo Shrine of Akir, su Zephras Isle, e riporta lo scudo "
                                .. "di famiglia a Seena. Impari la posizione e le due abilità, e ricevi uno scudo tuo.",
                            items = { { 263993, 1 } },
                            pins = { { 2521, 57.1, 50.4, "Zaal Stormshield" } },
                            warn = "Libera prima i cultisti vicini: Zaal ha il tuo stesso livello, ma non va affrontato con altri addosso.",
                        },
                    },
                },
            },
        },
        {
            id = "rugaShield",
            name = "Scudo di Ruga",
            level = 20,
            group = "alone",
            icon = { item = 7120 },
            about = "Una prova breve vicino a Camp Taurajo che regala uno scudo da tank. "
                .. "Apre anche la strada {all'armatura brutale|alla Brutal Armor} di Thun'grim.",
            rewards = {
                {
                    item = 7120,
                    "Scudo da 411 di {armatura|Armor}, 7 di {blocco|Block} e 3 di {Forza|Strength}.",
                },
            },
            tips = {
                "Prima di partire svuota le borse e fissa {la pietra del ritorno|la Hearthstone} a Camp Taurajo: accorcia il rientro.",
            },
            steps = {
                {
                    1823,
                    "Speak with Ruga",
                    "Accetta la missione dall'istruttore dei {guerrieri|Warrior} in città e raggiungi Ruga a Camp Taurajo, "
                        .. "nel sud di The Barrens.",
                },
                {
                    1824,
                    "Trial at the Field of Giants",
                    "Raccogli 5 antenne dai silithid del Field of Giants, a sud di Camp Taurajo, "
                        .. "e riportale subito a Ruga.",
                    where = "Vale qualsiasi silithid del Field of Giants.",
                    sign = "il diario segna 5 antenne su 5 quando parli con Ruga.",
                    parts = {
                        "Vai a sud fino ai silithid, livello 20-22, e uccidine cinque di fila: quasi ognuno ha l'antenna.",
                        "Appena hai la quinta torna a Camp Taurajo senza fermarti.",
                    },
                    items = { { 7119, 5 } },
                    warn = "Hai 30 minuti in tutto e ogni antenna dura solo 15 minuti da quando la prendi: non fare pause a metà.",
                    lost = "Se il tempo scade, abbandona la missione, riprendila da Ruga e raccogli antenne nuove.",
                },
            },
        },
        {
            id = "brutalArmor",
            name = "{Armatura brutale|Brutal Armor}",
            level = 20,
            group = "dungeon",
            icon = { item = 7133 },
            about = "Quattro pezzi di maglia per il livello 30. Si può accettare dal 20, dopo lo scudo di Ruga, "
                .. "ma conviene verso il 27-30: un ingrediente è nel Razorfen Kraul.",
            rewards = {
                {
                    item = 7133,
                    "Petto: 14 di {Tempra|Stamina}, 5 di {Forza|Strength} e 30 di {Rabbia|Rage} a comando, una volta all'ora.",
                },
                { item = 7129, "Guanti: 6 di {Forza|Strength} e 6 di {Tempra|Stamina}." },
                { item = 7130, "Elmo: 7 di {Agilità|Agility} e 8 di {Tempra|Stamina}." },
                { item = 7132, "Gambali: 7 di {Forza|Strength} e 7 di {Tempra|Stamina}." },
            },
            bring = {
                {
                    item = 3575,
                    count = 10,
                    "Casa d'aste, oppure un minatore della gilda che fonde il ferro.",
                },
            },
            tips = {
                "Il petto è obbligatorio per gli altri tre pezzi. Guanti, elmo e gambali si fanno in qualsiasi ordine.",
                "Prendi insieme le missioni dei tre pezzi da Thun'grim: poi segui l'ordine più comodo per i tuoi viaggi.",
            },
            steps = {
                {
                    1825,
                    "Speak with Thun'grim",
                    "Dopo la prova di Ruga, sali da Thun'grim sulla collina a est di The Crossroads.",
                },
                {
                    1838,
                    "Brutal Armor",
                    "Porta a Thun'grim i quattro materiali scritti sulla sua pergamena.",
                    parts = {
                        "Lingotti: uccidi i coboldi Windshear, livello 19-23, a Windshear Crag, nelle Stonetalon Mountains.",
                        "Azurite: uccidi gli Hillsbrad Miner, livello 26-27, nella miniera Azurelode, a Hillsbrad Foothills.",
                        "Barre di ferro: comprale alla casa d'aste o fattele fondere.",
                        "Fiala: la lascia sempre Roogug, nel Razorfen Kraul. Su Forever è dopo Overlord Ramtusk: "
                            .. "passa il ponte, è a sinistra prima del secondo.",
                    },
                    items = { { 7126, 15 }, { 7127, 10 }, { 3575, 10 }, { 6841, 1 } },
                    group = "dungeon",
                    dungeon = "razorfenKraul",
                    boss = 6168,
                    warn = "Roogug si può saltare: avvisa il gruppo prima di entrare.",
                },
                {
                    1848,
                    "Brutal Hauberk",
                    "Parla di nuovo con Thun'grim e ritira il petto. Poi accetta da lui le missioni per gli altri tre pezzi.",
                },
                {
                    1839,
                    "Ula'elek and the Brutal Gauntlets",
                    "Guanti: raggiungi Ula'elek a Sen'jin Village, nel sud di Durotar.",
                    after = { 3 },
                },
                {
                    1842,
                    "Satyr Hooves",
                    "Raccogli 7 zoccoli dai satiri nell'est di Ashenvale e riportali a Ula'elek.",
                    parts = {
                        "I satiri Xavian, livello 28-30, sono i più numerosi.",
                        "Se sono troppo forti, i Felmusk poco più a ovest sono di livello 25-27.",
                    },
                    items = { { 7128, 7 } },
                    pins = { { 1440, 67, 53.4, "Satiri Felmusk" } },
                },
                {
                    1843,
                    "Brutal Gauntlets",
                    "Parla di nuovo con Ula'elek e ritira i guanti.",
                },
                {
                    1840,
                    "Orm Stonehoof and the Brutal Helm",
                    "Elmo: raggiungi Orm Stonehoof a Thunder Bluff.",
                    after = { 3 },
                },
                {
                    1844,
                    "Chimaeric Horn",
                    "Uccidi la Chimaera Matriarch, livello 28, nel sud-ovest delle Stonetalon Mountains "
                        .. "e riporta il corno a Orm.",
                    items = { { 6840, 1 } },
                    warn = "Ce n'è una sola: se il posto è vuoto, aspetta che ricompaia. Tieni lontane le altre chimere.",
                },
                {
                    1845,
                    "Brutal Helm",
                    "Parla di nuovo con Orm e ritira l'elmo.",
                },
                {
                    1841,
                    "Velora Nitely and the Brutal Legguards",
                    "Gambali: raggiungi Velora Nitely a Undercity.",
                    after = { 3 },
                },
                {
                    1846,
                    "Dragonmaw Shinbones",
                    "Trova 8 stinchi robusti tra gli orchi Dragonmaw delle Wetlands e riportali a Velora.",
                    parts = {
                        "Vola a Hammerfall e scendi a sud fino all'Angerfang Encampment, nelle Wetlands.",
                        "Uccidi gli orchi, livello 26-29, e raccogli gli stinchi normali.",
                        {
                            "Fai clic destro su ogni stinco per provarlo: solo quelli che resistono contano.",
                            where = "Ovunque: lo stinco si prova dalle borse, anche lontano dagli orchi.",
                            sign = "diventa Sturdy Dragonmaw Shinbone e il conto nel diario sale. Se si rompe non vale.",
                        },
                    },
                    items = { { 7134, 8 } },
                    warn = "Prova gli stinchi mentre combatti, non alla fine: molti si rompono e possono servire 30 orchi o più. "
                        .. "Evita Dragonmaw Gate, dove i nemici sono di livello 60.",
                },
                {
                    1847,
                    "Brutal Legguards",
                    "Parla di nuovo con Velora e ritira i gambali.",
                },
            },
        },
        {
            id = "berserker",
            name = "{Postura da Berserker|Berserker Stance}",
            level = 30,
            group = "help",
            icon = { spell = 2458 },
            about = "Una serie di duelli sull'isola a sud-est di Ratchet. Insegna la terza posizione e la carica "
                .. "in combattimento: falla appena arrivi al 30, serve a ogni {guerriero|Warrior}.",
            rewards = {
                {
                    spell = 2458,
                    "Più {colpi critici|crit}, in cambio di più danni subiti: la posizione d'attacco.",
                },
                { spell = 20252, "Una carica che si usa anche durante il combattimento." },
            },
            bring = {
                { item = 1710, count = 5, "Casa d'aste o un alchimista della gilda." },
                { item = 6450, count = 10, "Bende di seta: le fa chi ha Pronto soccorso." },
            },
            tips = {
                "Mangia, ripara l'equipaggiamento e tieni pronta Retaliation prima di cominciare.",
                "Esci da un raid prima di iniziare: in raid l'uccisione di Big Will non conta.",
            },
            steps = {
                {
                    1718,
                    "The Islander",
                    "Accetta la missione dall'istruttore dei {guerrieri|Warrior} in città, poi raggiungi a nuoto "
                        .. "Fray Island da Ratchet, seguendo la costa verso sud.",
                },
                {
                    1719,
                    "The Affray",
                    "Batti gli sfidanti uno dopo l'altro, poi Big Will (livello 33), e torna da Klannoc. "
                        .. "Hai 10 minuti.",
                    parts = {
                        {
                            "Accetta la missione e sali sulla grata al centro della folla: arrivano gli sfidanti, livello 26-30.",
                            first = "La missione nel diario: i 10 minuti partono subito.",
                            where = "Solo sulla grata al centro della folla, a Fray Island.",
                            sign = "il primo sfidante ti attacca. Se non arriva nessuno, abbandona e riprendi la missione.",
                        },
                        "Combatti qualche passo fuori dalla folla, così tra uno e l'altro hai il tempo di bendarti.",
                        "Se ne arrivano due insieme, usa Demoralizing Shout: gli sfidanti scappano per un po'.",
                        {
                            "Big Will non attacca per primo: curati e aspetta che Retaliation sia pronta, poi colpiscilo.",
                            first = "Batti prima tutti gli altri sfidanti.",
                            sign = "il diario segna Big Will ucciso. Torna da Klannoc prima che scada il tempo.",
                        },
                        "Usa Retaliation nella Battle Stance e tieni Rend e Hamstring su di lui.",
                    },
                    spells = { 20230, 1160, 772, 1715 },
                    pins = { { 1413, 68.6, 48.7, "Grata della sfida" } },
                    warn = "Se un altro {guerriero|Warrior} sta già combattendo, aspetta il tuo turno: può portarti via Big Will.",
                    lost = "Se muori o scade il tempo, abbandona la missione e riprendila da Klannoc, sull'isola: "
                        .. "non serve tornare in città.",
                },
            },
        },
        {
            id = "whirlwind",
            name = "Arma del turbine",
            level = 30,
            group = "help",
            icon = { item = 6975 },
            about = "La migliore arma a due mani per salire dal 30 al 45 circa. Serve prima {la Postura da Berserker|la Berserker Stance}. "
                .. "Con due o tre compagni si fa già al 30; da solo conviene aspettare il 40.",
            rewards = {
                {
                    item = 6975,
                    "Ascia, 102-154 danni, velocità 3,60: la più lenta, quindi la migliore per i colpi forti.",
                    choice = true,
                },
                { item = 6976, "Mazza, 97-146 danni, velocità 3,40.", choice = true },
                { item = 6977, "Spada, 82-124 danni, velocità 2,90.", choice = true },
            },
            bring = {
                { item = 3357, count = 8, "Casa d'aste o un erborista della gilda." },
                { item = 4479, count = 8, "Casa d'aste, o i Burning Exile di Arathi Highlands." },
                { item = 4480, count = 8, "Casa d'aste, o i Thundering Exile di Arathi Highlands." },
                { item = 4481, count = 8, "Casa d'aste, o i Cresting Exile di Arathi Highlands." },
                {
                    item = 6052,
                    count = 2,
                    "Protegge dai danni da natura di Cyclonian. Casa d'aste o un alchimista.",
                },
            },
            tips = {
                "Le tre armi hanno la stessa {Forza|Strength} e la stessa {Tempra|Stamina}, 16 e 15: cambiano solo tipo e velocità.",
                "Vai da Bath'rah prima di Stranglethorn Vale: senza la sua missione i troll non lasciano le zanne.",
            },
            steps = {
                {
                    1791,
                    "The Windwatcher",
                    "Accettala da Klannoc dopo aver battuto Big Will. Bath'rah è nelle Alterac Mountains: "
                        .. "da Tarren Mill segui il fiume a est verso nord, è accampato sulla riva orientale.",
                },
                {
                    1712,
                    "Cyclonian",
                    "Raccogli tutto ciò che serve al rituale e riportalo a Bath'rah.",
                    parts = {
                        "Accetta la missione prima di raccogliere: le zanne compaiono solo dopo.",
                        "Liferoot: 8, meglio comprarle.",
                        {
                            "Zanne: 30 dai troll Bloodscalp, livello 33-37, nel nord-ovest di Stranglethorn Vale.",
                            where = "Solo dai troll Bloodscalp: gli altri troll non le lasciano.",
                        },
                        {
                            "Talismani: 8 per ogni tipo dagli Exile di livello 38-39 nei tre cerchi di pietre di Arathi Highlands, "
                                .. "o dalla casa d'aste.",
                            where = "Solo nei tre cerchi esterni: in quello interno, Circle of Inner Binding, non cadono.",
                        },
                        {
                            "Con i 24 talismani clicca il calderone vicino a Bath'rah: ti dà l'Essence of the Exile. Poi consegna tutto.",
                            first = "Tutti i 24 talismani nelle borse, 8 per tipo.",
                            where = "Solo il calderone vicino a Bath'rah.",
                            sign = "ricevi l'Essence of the Exile.",
                        },
                    },
                    items = { { 3357, 8 }, { 3901, 30 }, { 4479, 8 }, { 4480, 8 }, { 4481, 8 }, { 6851, 1 } },
                    pins = {
                        { 1416, 79.3, 66.8, "{Calderone di Bath'rah|Bath'rah's Cauldron}" },
                        { 1417, 25.6, 28.5, "Burning Exile" },
                        { 1417, 52.1, 50.4, "Thundering Exile" },
                        { 1417, 66.2, 28.5, "Cresting Exile" },
                    },
                },
                {
                    1713,
                    "The Summoning",
                    "Bath'rah evoca Cyclonian, elite di livello 40, poco più a nord. Uccidetelo e riportate il cuore.",
                    parts = {
                        {
                            "Raduna il gruppo prima di parlare con Bath'rah: accettando la missione parte il rituale.",
                            where = "Solo da Bath'rah, sulla riva del fiume.",
                            sign = "Cyclonian appare poco più a nord dopo qualche istante.",
                        },
                        "Chi fa da tank si mette con le spalle contro un ostacolo, lontano dal fiume.",
                        "Gli altri stanno larghi: stordisce per 4 secondi chi è vicino e il suo Whirlwind colpisce tutti attorno.",
                        "Raccogli il Whirlwind Heart dal suo corpo e portalo a Bath'rah.",
                    },
                    items = { { 6894, 1 } },
                    group = "help",
                    warn = "Il suo colpo ti lancia lontano: se finisci nel fiume, Cyclonian recupera tutta la vita.",
                    lost = "Se il gruppo muore, abbandona la missione e riprendila da Bath'rah: non devi raccogliere di nuovo i materiali.",
                },
                {
                    1792,
                    "Whirlwind Weapon",
                    "Parla di nuovo con Bath'rah e scegli l'arma. Nel dubbio prendi l'ascia.",
                },
            },
        },
        {
            id = "voodooFeathers",
            name = "Tre premi del Sunken Temple",
            level = 50,
            group = "dungeon",
            icon = { item = 20130 },
            about = "Due missioni nelle Blasted Lands, poi sei boss troll nel Sunken Temple. "
                .. "Su Forever ricevi tutti e tre i premi, senza scegliere. Conviene verso il 52.",
            rewards = {
                {
                    item = 20130,
                    "{Monile|Trinket}: cura per 5 secondi, poi dà 20 di {Forza|Strength} per un minuto.",
                },
                { item = 20521, "Elmo per fare danni." },
                { item = 20517, "Spalle che aiutano a colpire: utili anche al tank." },
            },
            tips = {
                "Diamond Flask dà la {Forza|Strength} solo se la cura finisce: usala poco prima di iniziare il combattimento.",
                "Tieni Voodoo Feathers nel diario prima di entrare nel dungeon: le piume servono solo a chi ha la missione.",
            },
            steps = {
                {
                    8417,
                    "A Troubled Spirit",
                    "Accetta la missione dall'istruttore dei {guerrieri|Warrior} in città e raggiungi il Fallen Hero of the Horde, "
                        .. "nel sud di Swamp of Sorrows, all'ingresso delle Blasted Lands.",
                },
                {
                    8423,
                    "Warrior Kinship",
                    "Uccidi 7 Helboar, livello 52-53, nelle Blasted Lands e torna dal Fallen Hero.",
                },
                {
                    8424,
                    "War on the Shadowsworn",
                    "Uccidi 20 Shadowsworn Adept, 10 Cultist e 20 Thug nel nord-est delle Blasted Lands, livello 51-53.",
                    group = "help",
                    warn = "Sono vicini tra loro e alcuni lanciano magie: attirane uno alla volta. In due si fa molto prima.",
                },
                {
                    8425,
                    "Voodoo Feathers",
                    "Nel Sunken Temple uccidi i sei boss troll e raccogli 2 piume per colore. "
                        .. "Poi torna dal Fallen Hero e ricevi i tre premi.",
                    parts = {
                        "I troll sono sui balconi attorno alla sala centrale: servono tutti e sei.",
                        "Piume ambra: Gasher e Zul'Lor.",
                        "Piume blu: Hukku e Mijan.",
                        "Piume verdi: Zolo e Loro.",
                    },
                    items = { { 20606, 2 }, { 20607, 2 }, { 20608, 2 } },
                    group = "dungeon",
                    dungeon = "sunkenTemple",
                    boss = 5713,
                    warn = "Di' subito al gruppo che ti servono tutti i troll e raccogli la piuma da ognuno prima di proseguire.",
                },
            },
        },
        {
            id = "codexDefense",
            name = "Sigillo per lo scudo",
            level = 54,
            group = "dungeon",
            icon = { item = 18466 },
            about = "Un libro raro del Dire Maul, da riportare alla biblioteca. Interessa solo a chi fa il tank con lo scudo.",
            rewards = {
                {
                    item = 18466,
                    "{Monile|Trinket}: 30 al {valore di blocco dello scudo|Block Value dello scudo} e 15 di {Resistenza alla natura|Nature Resistance}.",
                },
            },
            bring = { addon.ClassGuideContent.libraryKey() },
            tips = {
                "Il libro cade a caso: controlla la casa d'aste e chiedi in gilda, invece di ripetere il dungeon solo per quello.",
            },
            steps = {
                addon.ClassGuideContent.book(18357),
                {
                    7499,
                    "Codex of Defense",
                    "Usa il libro Codex of Defense per iniziare la missione e portalo a Lorekeeper Kildrath.",
                    where = "Il libro si apre ovunque, anche fuori da Dire Maul. Si consegna solo nella biblioteca.",
                    sign = "la missione entra nel diario dopo il clic sul libro.",
                    parts = {
                        "Fai clic destro sul libro per accettare la missione.",
                        "Kildrath è nell'Athenaeum, la biblioteca dentro il Dire Maul: ci arrivi dall'ala ovest o da quella nord.",
                    },
                    items = { { 18357, 1 } },
                    group = "dungeon",
                    dungeon = "direMaulWest",
                },
            },
        },
        {
            id = "legacyOfValor",
            name = "Ascia della vecchia guardia",
            level = 55,
            group = "help",
            icon = { item = 208222 },
            about = "Una sfida nascosta nelle Burning Steppes: nessuno ti dà la missione, la sblocchi tu. "
                .. "Il premio è un'ottima ascia a due mani senza entrare in un dungeon.",
            rewards = {
                {
                    item = 208222,
                    "Ascia a due mani, 145-218 danni. Dopo un'uccisione utile, il colpo seguente è {critico|crit}.",
                },
            },
            tips = {
                "Se l'effetto Rhythm of War non arriva subito, continua: di solito bastano 10-20 orchi, a volte ne servono di più.",
            },
            steps = {
                {
                    84124,
                    "Legacy of Valor",
                    "Sfida e batti il Revered Champion all'Altar of Reverence: la missione compare quando si arrende.",
                    parts = {
                        {
                            "Uccidi gli orchi dentro e attorno a Blackrock Stronghold finché ricevi l'effetto Rhythm of War.",
                            where = "Solo gli orchi di Blackrock Stronghold e lì attorno.",
                            sign = "tra gli effetti attivi compare Rhythm of War. Di solito bastano 10-20 orchi.",
                        },
                        "Sali all'Altar of Reverence, poco a nord della fortezza, e recupera tutta la vita.",
                        {
                            "Davanti all'altare scrivi /salute: appare il Revered Champion, che dopo poche frasi attacca.",
                            first = "L'effetto Rhythm of War ancora attivo.",
                            where = "Solo davanti all'altare: altrove il saluto non fa nulla.",
                            sign = "il Revered Champion compare davanti a te.",
                        },
                        {
                            "Battilo, accetta Legacy of Valor e consegnala subito all'altare.",
                            sign = "il campione si arrende e puoi accettare la missione.",
                        },
                    },
                    pins = {
                        { 1428, 41, 33, "Orchi di Blackrock Stronghold" },
                        { 1428, 39.6, 28, "Altar of Reverence" },
                    },
                    warn = "Il campione colpisce forte: con scudo e Defensive Stance è molto più facile. "
                        .. "Se la missione non compare, clicca di nuovo l'altare prima di andartene.",
                },
            },
        },
        {
            id = "quelSerrar",
            name = "Quel'Serrar, spada del tank",
            level = 60,
            group = "dungeon",
            icon = { item = 18348 },
            about = "Una spada da tank forgiata nel fuoco di Onyxia. La missione è di {Guerrieri|Warrior} e {Paladini|Paladin} "
                .. "e l'ultimo passo richiede un raid.",
            rewards = {
                { item = 18348, "Spada a una mano per il tank: colpendo può aumentare le tue difese." },
            },
            bring = { addon.ClassGuideContent.libraryKey() },
            tips = {
                "Parla con chi guida il raid prima di partire: Onyxia va girata verso la lama nel momento giusto.",
            },
            steps = {
                addon.ClassGuideContent.book(
                    18401,
                    "Il libro è Nostro's Compendium of Dragon Slaying: non è quello del sigillo di Eldre'Thalas."
                ),
                {
                    7507,
                    "Nostro's Compendium",
                    "Usa il libro per iniziare la missione e portalo a Lorekeeper Lydros, nell'Athenaeum del Dire Maul.",
                    where = "Il libro si apre ovunque, anche fuori da Dire Maul. Si consegna solo nella biblioteca.",
                    sign = "la missione entra nel diario dopo il clic sul libro.",
                    items = { { 18401, 1 } },
                    group = "dungeon",
                    dungeon = "direMaulWest",
                },
                {
                    7508,
                    "The Forging of Quel'Serrar",
                    "Usa la lama elfica smussata ricevuta con il libro e consegnala subito a Lydros, senza uscire.",
                    items = { { 18513, 1 } },
                    dungeon = "direMaulWest",
                    group = "dungeon",
                },
                {
                    7509,
                    "The Forging of Quel'Serrar",
                    "Scalda la lama con il soffio di Onyxia, piantala nel suo corpo e riportala a Lydros.",
                    parts = {
                        "Prima di uscire controlla di avere la lama non temprata (Unfired Ancient Blade).",
                        {
                            "Verso la fine del combattimento, con Onyxia a terra, pianta la lama dove arriva il suo soffio.",
                            first = "La lama non temprata nelle borse e la missione nel diario.",
                            where = "Solo nella tana di Onyxia, durante il combattimento: a "
                                .. "terra, dove il suo soffio la colpisce.",
                            sign = "al posto della lama compare quella rovente, Heated Ancient Blade.",
                        },
                        "Quando la lama è rovente, raccoglila e finite Onyxia.",
                        {
                            "Usa subito la lama rovente sul suo corpo, poi torna da Lydros.",
                            first = "Onyxia deve essere morta e la lama ancora rovente.",
                            where = "Solo accanto al corpo di Onyxia.",
                            sign = "ricevi la lama temprata, Treated Ancient Blade: è quella che vuole Lydros.",
                        },
                    },
                    items = { { 18492, 1 } },
                    group = "dungeon",
                    dungeon = "onyxiasLair",
                    boss = 10184,
                    pins = { { 1445, 52.6, 76.8, "Onyxia's Lair" } },
                    warn = "La lama rovente si raffredda: scaldatela solo quando Onyxia è quasi morta.",
                },
            },
        },
    },
})
