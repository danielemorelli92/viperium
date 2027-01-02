local _, addon = ...
-- The class quests of the Paladin (format in ClassGuideQuests.lua, sources in REFERENCES.md).
-- In the Horde only the Undead can be Paladins, so no chain has paths by race.
if not addon.ClassGuideContent.wanted(2) then
    return
end
addon.ClassGuideContent.addQuests(2, {
    names = {
        [5502] = "Sense Undead",
        [7328] = "Redemption",
        [20164] = "Seal of Justice",
        [20271] = "Judgement",
        [20293] = "Seal of Righteousness",
        [20349] = "Seal of Light",
        [20357] = "Seal of Wisdom",
        [33388] = "Apprentice Riding",
        [33391] = "Journeyman Riding",
        [1279399] = "Summon Warhorse",
        [1296534] = "Summon Forsaken Charger",
    },
    chains = {
        {
            id = "bandarion",
            name = "Da Deathknell a Bandarion Keep",
            level = 1,
            group = "alone",
            icon = { item = 246265 },
            about = "Le prime missioni del {Paladino|Paladin}, tutte a Tirisfal Glades. Ti portano a Bandarion Keep, "
                .. "la base da cui partono quasi tutte le altre, e danno un'arma e uno scudo adatti al livello.",
            rewards = {
                { item = 246165, "Mazza a due mani: la scelta giusta per salire da solo.", choice = true },
                { item = 246164, "Mazza a una mano, da usare con lo scudo.", choice = true },
                { item = 246265, "Scudo: tienilo per quando difendi il gruppo." },
            },
            tips = {
                "Fai Making Repairs e The Tarnished nello stesso viaggio: si svolgono entrambe a Shadowvale.",
                "La prima missione arriva dopo The Mindless Ones, una delle missioni normali di Deathknell.",
                "Se hai la missione di Brill per l'elisir di Shadowvale, portala con te: è lo stesso posto.",
            },
            steps = {
                {
                    98601,
                    "A Difficult Path",
                    "Leggi la pergamena che ti dà Shadow Priest Sarvis e parla con Aramis Hammerhand, "
                        .. "nella stessa chiesa di Deathknell.",
                },
                {
                    90902,
                    "Rediscovering the Light",
                    "Cura con Holy Light 5 Injured Deathguard: sono sparsi per il villaggio, attorno alla chiesa.",
                    first = "Seleziona il soldato prima di lanciare la cura, o curi te stesso.",
                    where = "Solo i soldati chiamati Injured Deathguard, dentro Deathknell.",
                    sign = "il soldato ti ringrazia e il conto nel diario sale, fino a 5.",
                    level = 2,
                    warn = "Sei un non morto: qui Holy Light ferisce anche te. Guarda la tua vita tra una cura e l'altra.",
                },
                {
                    91208,
                    "Coming to Terms",
                    "Parla con il Frightened Paladin, a ovest della chiesa, poi torna da Aramis.",
                    level = 4,
                },
                {
                    91209,
                    "Continue Your Training",
                    "Segui la strada verso est fino a Brill e parla con Shari Stilwell.",
                    level = 4,
                },
                {
                    91282,
                    "A Second Home",
                    "Shari ti manda a Bandarion Keep, la fortezza a ovest di Tirisfal Glades. "
                        .. "Appena arrivi parla con Breton Samuels.",
                    level = 8,
                },
                {
                    91285,
                    "Murlocs at the Gates",
                    "Uccidi 8 Vile Fin Attacker e 8 Vile Fin Seer negli accampamenti dei murloc a ovest della fortezza. "
                        .. "Al ritorno scegli una delle due mazze.",
                    level = 7,
                    pins = { { 1420, 13.6, 56.2, "Accampamento dei murloc" } },
                    warn = "I murloc scappano e chiamano gli altri: attirane uno alla volta e combatti lontano dalle capanne.",
                },
                {
                    91294,
                    "Touring the Grounds",
                    "Parla con quattro abitanti della fortezza: Hilda the Breaker, Jorin Croge, Ander Solliden "
                        .. "e per ultima Danitha Morr, a cui consegni. Hilda insegna le abilità del {Paladino|Paladin}.",
                    level = 8,
                    pins = {
                        { 1420, 22, 47.3, "Hilda the Breaker, istruttrice" },
                        { 1420, 22.7, 44.7, "Jorin Croge" },
                        { 1420, 25.4, 50.4, "Ander Solliden" },
                        { 1420, 22.1, 44.7, "Danitha Morr" },
                    },
                },
                {
                    91316,
                    "Making Repairs",
                    "Raccogli 12 assi nella cantina sotto Shadowvale: si scende dalle case in rovina "
                        .. "sul lato sud del villaggio. Riportale a Jorin per lo scudo.",
                    level = 8,
                    items = { { 246213, 12 } },
                    pins = { { 1420, 12.9, 65.9, "Ingresso della cantina" } },
                },
                {
                    91317,
                    "The Tarnished",
                    "A Shadowvale uccidi 8 Tarnished Drudge e 6 Tarnished Zealot. Poi sali al piano di sopra della casa "
                        .. "di Rudolph Gelhardt, livello 12, uccidilo e prendi la sua testa.",
                    level = 9,
                    after = { 7 },
                    items = { { 270435, 1 } },
                    pins = { { 1420, 11.5, 64.2, "Rudolph Gelhardt, piano di sopra" } },
                    warn = "Gelhardt stordisce con Hammer of Justice: libera prima la casa e affrontalo con la vita piena.",
                },
                {
                    95803,
                    "A Token of Good Faith",
                    "Porta la testa a Lady Sylvanas Windrunner, nel Royal Quarter di Undercity.",
                    level = 9,
                },
            },
        },
        {
            id = "redemption",
            name = "Redemption",
            level = 12,
            group = "alone",
            icon = { spell = 7328 },
            about = "Insegna a riportare in vita i compagni. Falla appena arrivi al 12, prima dei dungeon: "
                .. "un {Paladino|Paladin} senza Redemption fa tornare tutti di corsa dal cimitero.",
            rewards = {
                { spell = 7328, "Riporta in vita un compagno, fuori dal combattimento." },
            },
            bring = {
                {
                    item = 2589,
                    count = 10,
                    "Cade dagli umanoidi di basso livello, come gli Scarlet di Tirisfal Glades. Si trova anche all'asta.",
                },
            },
            tips = {
                "Parti con le 10 stoffe già in borsa: risparmi un viaggio a Undercity.",
            },
            steps = {
                {
                    94427,
                    "A Lesson in Divinity",
                    "Danitha Morr, a Bandarion Keep, ti manda da Tanis Alderwood a Undercity.",
                },
                {
                    94434,
                    "A Lesson in Divinity",
                    "Consegna 10 Linen Cloth a Tanis.",
                    items = { { 2589, 10 } },
                },
                {
                    94435,
                    "A Lesson in Divinity",
                    "Torna da Danitha Morr a Bandarion Keep.",
                },
                {
                    94436,
                    "A Lesson in Divinity",
                    "Danitha ti dà il Symbol of Life. Parla con Deathguard Billmuth, a pochi passi da lei.",
                },
                {
                    94438,
                    "A Lesson in Divinity",
                    "Attraversa Tirisfal Glades fino a Venomweb Vale, all'estremo est, e riporta in vita Deathguard Falgan "
                        .. "con il Symbol of Life.",
                    items = { { 6866, 1 } },
                    warn = "Parla con Falgan appena si rialza: dopo un po' muore di nuovo e ti serve un altro simbolo. "
                        .. "Elimina prima gli Scarlet più vicini.",
                    lost = "Danitha Morr, a Bandarion Keep, ti dà un altro Symbol of Life.",
                },
                {
                    94440,
                    "A Lesson in Divinity",
                    "Uccidi gli Scarlet Zealot e gli Scarlet Friar poco a nord di Falgan finché trovi i piani d'attacco. "
                        .. "Riportali a Billmuth.",
                    items = { { 264693, 1 } },
                    pins = { { 1420, 87.1, 43.2, "Scarlet Zealot e Scarlet Friar" } },
                },
                {
                    94441,
                    "A Lesson in Divinity",
                    "Parla con Danitha Morr: impari Redemption.",
                },
            },
        },
        {
            id = "wolfsbane",
            name = "Wolfsbane",
            level = 18,
            group = "help",
            icon = { item = 267369 },
            about = "Una delle migliori spade a due mani per il livello 20-30. La prima metà si fa da solo a Silverpine Forest, "
                .. "poi servono pezzi da due dungeon e una gemma dei naga. Parti al 18, chiudila tra il 22 e il 26.",
            rewards = {
                {
                    item = 267369,
                    "Spada a due mani con danni sacri a sorpresa sui colpi, tripli contro lupi e worgen.",
                },
            },
            tips = {
                "I pezzi dei dungeon si ottengono solo con la missione A Moon-Kissed Blade nel diario: prendila prima di entrare.",
                "Tieni Trevan's Weapon Notes in borsa, non in banca: senza, il legno può non cadere.",
                "Avvisa il gruppo prima di partire per The Deadmines e Shadowfang Keep, così ti aspettano ai pezzi.",
            },
            steps = {
                {
                    91858,
                    "Diplomatic Incident",
                    "Prendi la missione da Danitha Morr, a Bandarion Keep, e raggiungi Trevan Rol al Sepulcher, "
                        .. "a Silverpine Forest.",
                },
                {
                    91859,
                    "A Curious Pair",
                    "Parla con Deathguard Baldren, di guardia sul lato est del Sepulcher.",
                },
                {
                    91860,
                    "A Grim Fate",
                    "Nuota fino a Fenris Isle, l'isola nel lago a est, ed esamina i resti bruciati sulla riva sud.",
                },
                {
                    91861,
                    "Into Fenris Keep",
                    "Entra nella fortezza al centro dell'isola e scendi alle prigioni: Lumina Windsinger è chiusa in una cella.",
                    warn = "La fortezza è piena di gnoll di livello 18-23, vicini tra loro: attirane uno alla volta.",
                },
                {
                    91862,
                    "Lumina Windsinger",
                    "Uccidi gli gnoll Rot Hide attorno alla cella finché trovi la chiave, poi libera Lumina.",
                    items = { { 267412, 1 } },
                    pins = { { 1421, 65.7, 23.5, "Gnoll Rot Hide" } },
                },
                {
                    96204,
                    "The Windshaper's Wrath",
                    "Scorta Lumina fuori da Fenris Keep.",
                    parts = {
                        {
                            "Libera il corridoio attorno alla cella prima di accettare: Lumina parte subito.",
                            where = "Solo alla cella di Lumina, dentro Fenris Keep.",
                            sign = "Lumina esce e si incammina.",
                        },
                        {
                            "Seguila oltre il cortile e l'ingresso della fortezza, fino al molo, e tieni gli gnoll su di te: due volte ne spuntano due insieme.",
                            where = "Restale vicino per tutta la strada: se ti allontani troppo la scorta può fallire.",
                            sign = "Lumina dice che siete fuori dalla fortezza e corre verso il molo.",
                        },
                        {
                            "Al molo prosegue da sola. Raggiungila al Sepulcher e consegna.",
                            sign = "il diario segna la scorta completata: da lì puoi lasciarla.",
                        },
                    },
                    group = "help",
                    warn = "Se Lumina muore si ricomincia: non correre avanti e curala quando serve.",
                },
                {
                    95034,
                    "The Debt",
                    "Ascolta il racconto di Lumina, al Sepulcher.",
                },
                {
                    95036,
                    "A Moon-Kissed Blade",
                    "Porta a Trevan Rol i suoi appunti e tre pezzi, nell'ordine che preferisci.",
                    parts = {
                        "Legno: in The Deadmines cade dai Goblin Woodcarver, attorno all'officina di Sneed. "
                            .. "L'{Orda|Horde} ci arriva a nuoto da Grom'gol, a Stranglethorn Vale.",
                        "Lingotto: a Shadowfang Keep è sul tavolo nella stanza di Arugal, l'ultimo boss. "
                            .. "Cliccalo e controlla di averlo in borsa.",
                        "Gemma: ad Ashenvale prendi Seeking the Kor Gem da Ulric Frostveil, a Zoram'gar Outpost.",
                        "Uccidi i naga nelle rovine davanti a Blackfathom Deeps finché cade la Corrupted Kor Gem: "
                            .. "capita circa una volta su quattro.",
                        "Riporta la gemma a Ulric: te la ridà purificata.",
                    },
                    level = 20,
                    group = "dungeon",
                    items = { { 267454, 1 }, { 6994, 1 }, { 267361, 1 }, { 272448, 1 } },
                    pins = {
                        { 1436, 42.5, 71.7, "The Deadmines: legno" },
                        { 1421, 44.8, 67.8, "Shadowfang Keep: lingotto" },
                        { 1440, 11.8, 34.5, "Ulric Frostveil: Seeking the Kor Gem" },
                        { 1440, 13.6, 12.1, "Naga con la gemma" },
                    },
                    warn = "Parla con Ulric prima di uccidere i naga: senza la sua missione la gemma non cade. "
                        .. "I naga sono élite, vai almeno in due.",
                },
                {
                    95111,
                    "An Underrated Talent",
                    "Porta il pacco di Trevan a Ott, il fabbro appena fuori Tarren Mill, a Hillsbrad Foothills.",
                    level = 20,
                },
                {
                    95125,
                    "Ott's Masterwork",
                    "Resta vicino a Ott mentre forgia la lama, poi parla di nuovo con lui.",
                    level = 20,
                },
                {
                    95126,
                    "The Moonsilver Blade",
                    "Riporta la lama a Trevan Rol, al Sepulcher.",
                    level = 20,
                },
                {
                    95140,
                    "Old Fire-Eye",
                    "Uccidi Old Fire-Eye, un worgen élite che gira nel sud di Silverpine Forest, vicino al cancello di Gilneas.",
                    parts = {
                        {
                            "Impugna la Moonsilver Blade: il primo colpo a segno rompe lo scudo viola che lo protegge.",
                            first = "La lama impugnata: nelle borse non basta.",
                            where = "Ovunque lo trovi: gira in una zona ampia, senza un punto fisso.",
                            sign = "lo scudo viola sparisce.",
                        },
                        {
                            "Finiscilo, anche con un'altra arma. Colpisce piano: dal 23 si riesce anche da soli.",
                            first = "Lo scudo viola già rotto.",
                            sign = "il diario segna Old Fire-Eye ucciso.",
                        },
                        "Porta la lama a Lumina, al Sepulcher: diventa Wolfsbane.",
                    },
                    level = 20,
                    group = "help",
                    items = { { 268484, 1 } },
                    pins = { { 1458, 57.3, 32.8, "Archibald: insegna le spade a due mani" } },
                    warn = "Impara prima le spade a due mani e alza un po' l'abilità, o lo mancherai spesso. "
                        .. "Non vendere la lama: serve per la consegna.",
                    lost = "Ott, a Tarren Mill, vende un'altra Moonsilver Blade.",
                },
            },
        },
        {
            id = "warhorse",
            name = "Cavallo da guerra",
            level = 40,
            group = "alone",
            icon = { spell = 1279399 },
            about = "La cavalcatura del livello 40, gratis e senza combattere. Falla appena arrivi al 40.",
            rewards = {
                { spell = 1279399, "Evoca il tuo cavallo: 60% di velocità in più." },
                { spell = 33388, "L'abilità per cavalcare è compresa." },
            },
            tips = {
                "Non comprare l'abilità di cavalcare dall'istruttore: qui è gratis e risparmi fino a 100 monete d'oro.",
            },
            steps = {
                {
                    97022,
                    "Report to Danitha",
                    "Prendila da Garen Largo a Undercity o da Alodan the Hopeful a Thunder Bluff, "
                        .. "poi vai da Danitha Morr a Bandarion Keep.",
                    pins = { { 1458, 47.5, 15, "Garen Largo" }, { 1456, 25.4, 14.7, "Alodan the Hopeful" } },
                },
                {
                    94971,
                    "A Paladin's Steed",
                    "Parla di nuovo con Danitha: ti insegna a evocare il cavallo.",
                },
            },
        },
        {
            id = "mourning",
            name = "Sword of Mourning",
            level = 50,
            group = "dungeon",
            icon = { item = 286408 },
            about = "Una spada a due mani rara per chi fa danni. Si prende al 50, ma Blackmaw Hold è per i livelli 55-60: "
                .. "tieni la missione nel diario finché trovi un gruppo.",
            rewards = {
                {
                    item = 286408,
                    "Spada a due mani con {Forza|Strength}, {critico|Crit} e {potenza magica|Spell Power}: ottima per {Castigo|Retribution}.",
                },
            },
            tips = {
                "La reliquia cade solo a chi ha già la missione: prendila prima di entrare nel dungeon.",
                "Con più {Paladini|Paladin} nel gruppo possono prenderla tutti: controlla di averla in borsa prima di uscire.",
            },
            steps = {
                {
                    93030,
                    "The Knight of Mourning",
                    "Parla con il Knight of Mourning, tra i funghi bianchi a sud di Bandarion Keep, "
                        .. "e ascolta tutta la sua storia.",
                },
                {
                    99187,
                    "The Reliquary of Tyr",
                    "A Blackmaw Hold, nel nord di Azshara, sconfiggi Elder Shaman Bloodmane, il penultimo boss, "
                        .. "e prendi la reliquia. Riportala al cavaliere.",
                    group = "dungeon",
                    dungeon = "blackmawHold",
                    boss = 247209,
                    items = { { 286415, 1 } },
                    warn = "Uccidi per primi i Blackmaw Champion, lontano dagli altri gruppi: il loro urlo fa scappare tutti.",
                },
            },
        },
        {
            id = "thane",
            name = "Hammer of the Fallen Thane",
            level = 54,
            group = "dungeon",
            icon = { item = 227935 },
            about = "Una mazza a una mano con molta {potenza magica|Spell Power}, per chi cura. "
                .. "Quasi tutto si fa da solo a Eastern Plaguelands, poi serve un gruppo per Stratholme.",
            rewards = {
                {
                    item = 227935,
                    "Mazza a una mano: 68 a cure e danni magici, {Intelletto|Intellect} e mana.",
                },
            },
            tips = {
                "Orthas si allontana, ma puoi richiamarlo quando vuoi: usa il suo dente d'oro, che ricevi con la prima missione.",
                "Arriva alla terza missione prima di entrare a Stratholme: la runa cade solo a chi l'ha nel diario.",
            },
            steps = {
                {
                    84318,
                    "Oi!",
                    "Libera lo spirito di Orthas e trova il suo martello a Corrin's Crossing.",
                    parts = {
                        {
                            "Uccidi lo Slack-Jawed Ghoul sulla strada a nord di Darrowshire: appare Orthas, che ti dà la missione.",
                            where = "Solo lo Slack-Jawed Ghoul della strada, non gli altri ghoul.",
                            sign = "appare Orthas. A volte servono due o tre tentativi.",
                        },
                        {
                            "A Corrin's Crossing entra nella casa a due piani più a est: il martello è di sopra.",
                            where = "Solo quel martello, all'ultimo piano della casa.",
                            sign = "il martello è nelle borse.",
                        },
                        {
                            "Usa il dente d'oro per richiamare Orthas e consegna.",
                            first = "Il martello già nelle borse.",
                            where = "A Corrin's Crossing, dopo aver preso il martello.",
                            sign = "Orthas appare accanto a te e ritira il martello.",
                        },
                    },
                    items = { { 227686, 1 } },
                    spells = { 5502 },
                    pins = {
                        { 1423, 32.9, 67.2, "Slack-Jawed Ghoul: qui appare Orthas" },
                        { 1423, 53.5, 58.6, "Il martello di Orthas" },
                    },
                    warn = "Il ghoul cammina lungo la strada: Sense Undead aiuta a trovarlo. "
                        .. "Se Orthas non appare, aspetta che torni e uccidilo di nuovo.",
                },
                {
                    84319,
                    "Oh No Ye Don't!",
                    "Uccidi gli abomini di Plaguewood finché trovi l'armatura mezza digerita. "
                        .. "Poi usa il dente d'oro per richiamare Orthas.",
                    where = "Vale qualsiasi abominio di Plaguewood. Di solito ne bastano pochi.",
                    sign = "l'armatura è nelle borse e, usando il dente, Orthas appare e la ritira.",
                    items = { { 227689, 1 } },
                    pins = { { 1423, 28.6, 22.3, "Abomini di Plaguewood" } },
                },
                {
                    84330,
                    "A Wee Bit O' Necromancy",
                    "Nel lato non morto di Stratholme sconfiggi Maleki the Pallid e prendi la runa. "
                        .. "Portala al Rotting Dwarf Corpse, vicino all'Undercroft, nel sud-ovest di Eastern Plaguelands.",
                    group = "dungeon",
                    dungeon = "stratholme",
                    boss = 10438,
                    items = { { 227690, 1 } },
                    warn = "Maleki chiude il tank nel ghiaccio per alcuni secondi: chi cura tenga tutti con la vita alta.",
                },
                {
                    84414,
                    "Send Me On Me Way",
                    "Resta accanto al corpo e guarda Orthas lasciare questo mondo. Poi apri il Mysterious Chest lì vicino.",
                    where = "Solo accanto al Rotting Dwarf Corpse: non allontanarti finché lo spirito parla.",
                    sign = "lo spirito svanisce e puoi aprire il Mysterious Chest.",
                },
                {
                    84332,
                    "A Thane's Gratitude",
                    "Tocca di nuovo il baule: dentro c'è il martello.",
                    first = "Consegna prima la missione del passo sopra.",
                    where = "Lo stesso baule, vicino al corpo del nano.",
                    sign = "il martello è nelle borse.",
                },
            },
        },
        {
            id = "libram",
            name = "Royal Seal of Eldre'Thalas",
            level = 54,
            group = "dungeon",
            icon = { item = 18472 },
            about = "Un {monile|Trinket} per chi cura, in cambio di un libro di Dire Maul. "
                .. "Il libro si può anche comprare all'asta: allora serve il gruppo solo per la consegna.",
            rewards = {
                { item = 18472, "{Monile|Trinket} con più cure, danni magici e mana." },
            },
            bring = { addon.ClassGuideContent.libraryKey() },
            steps = {
                addon.ClassGuideContent.book(18359),
                {
                    7501,
                    "The Light and How To Swing It",
                    "Usa il libro per iniziare la missione e portalo a Lorekeeper Mykos, nella biblioteca di Dire Maul West.",
                    where = "Il libro si apre ovunque, anche fuori da Dire Maul. Si consegna solo nella biblioteca.",
                    sign = "la missione entra nel diario dopo il clic sul libro.",
                    dungeon = "direMaulWest",
                    group = "dungeon",
                    items = { { 18359, 1 } },
                    warn = "Nella biblioteca ci sono più studiosi, uno per ogni gruppo di classi: per il {Paladino|Paladin} è Mykos.",
                },
            },
        },
        {
            id = "charger",
            name = "Destriero epico dei Forsaken",
            level = 60,
            group = "dungeon",
            icon = { spell = 1296534 },
            about = "La cavalcatura epica del {Paladino|Paladin}. Costa 350 monete d'oro più i materiali e passa per Stratholme, "
                .. "Dire Maul West e Scholomance. Censore e bardatura si possono portare avanti insieme.",
            rewards = {
                { spell = 1296534, "Evoca il destriero epico: 100% di velocità in più." },
                {
                    spell = 33391,
                    "L'abilità per le cavalcature veloci è compresa. Se manca, la insegna Danitha Morr gratis.",
                },
            },
            bring = {
                { item = 14047, count = 40, "All'asta, o dagli umanoidi di livello 50-60." },
                { item = 12360, count = 6, "All'asta, o da un alchimista della gilda." },
                {
                    item = 8836,
                    count = 10,
                    "All'asta, o da un erborista: crescono nelle Plaguelands e a Felwood.",
                },
                {
                    item = 13180,
                    count = 5,
                    "Nelle casse di Stratholme. Non si compra: devi raccoglierla tu.",
                },
                { item = 13724, count = 20, "Dai furieri dell'Argent Dawn, da {Alleato|Friendly} in su." },
                { item = 12800, count = 1, "All'asta, o dai filoni di torio." },
                { item = 18335, count = 1, "All'asta: cade di rado dai nemici di livello 55-60." },
                {
                    item = 18249,
                    count = 1,
                    "Apre Dire Maul West. La lascia Pusillin, in Dire Maul East: basta averne una nel gruppo.",
                },
            },
            tips = {
                "Le 350 monete d'oro vanno in tre volte: 150 a Zayus, 150 a Ott e 50 a Nathanos.",
                "A Scholomance ogni ondata ha il suo sigillo. In ordine: Wisdom, Justice, Righteousness, Light. "
                    .. "Judgement con quello giusto stordisce gli spiriti e fa molti danni.",
                "La terza ondata è la più pericolosa: tieni per lei Divine Shield e Lay on Hands, "
                    .. "togli subito Corruption e attiva Shadow Resistance Aura.",
                "Porta un secondo {Paladino|Paladin}, se c'è: due Judgement tengono gli spiriti quasi sempre storditi.",
            },
            steps = {
                {
                    97174,
                    "A Worthy Endeavor",
                    "Prendila da Garen Largo a Undercity, da Alodan the Hopeful a Thunder Bluff o da Breton Samuels "
                        .. "a Bandarion Keep, e parla con Danitha Morr. Da lei prendi tutte e due le missioni che offre.",
                    pins = { { 1458, 47.5, 15, "Garen Largo" }, { 1456, 25.4, 14.7, "Alodan the Hopeful" } },
                },
                {
                    97175,
                    "Due Sacrifice",
                    "Vai da Zayus, a Orgrimmar, e dagli 150 monete d'oro per il suo incensiere.",
                },
                {
                    97177,
                    "Acts of Mercy",
                    "Riporta l'incensiere a Danitha Morr.",
                    items = { { 276614, 1 } },
                },
                {
                    97176,
                    "Exorcising Terrordale",
                    "A Terrordale, nel nord-ovest di Eastern Plaguelands, usa l'incensiere sulle chiazze di terra verde. "
                        .. "Ogni volta escono da uno a tre spiriti: uccidine 25.",
                    first = "L'incensiere nelle borse e la missione nel diario.",
                    where = "Solo stando dentro una chiazza verde di Terrordale: fuori non succede nulla.",
                    sign = "escono gli spiriti. Il conto sale quando li uccidi, non quando usi l'incensiere.",
                    items = { { 18752, 1 } },
                    warn = "Gli spiriti attaccano appena escono: riprendi vita e mana prima di usare di nuovo l'incensiere.",
                },
                {
                    97178,
                    "Ott of Tarren Mill",
                    "Raggiungi Ott, il fabbro appena fuori Tarren Mill. Puoi farlo mentre lavori all'incensiere.",
                    after = { 1 },
                },
                {
                    97179,
                    "Collection of Goods",
                    "Consegna a Ott stoffa, barre, erbe, acqua santa e 150 monete d'oro. "
                        .. "L'acqua santa è nelle casse di Stratholme: servono 5 fiale.",
                    group = "dungeon",
                    dungeon = "stratholme",
                    items = { { 14047, 40 }, { 12360, 6 }, { 8836, 10 }, { 13180, 5 } },
                    warn = "Alcune casse di Stratholme sono trappole: aprile quando la stanza è già libera.",
                },
                {
                    97180,
                    "Ott's Finest Work",
                    "Porta la bardatura a Danitha Morr.",
                    items = { { 18753, 1 } },
                },
                {
                    97182,
                    "An Offering of Vengeance",
                    "Fai benedire la bardatura dallo spirito di un cavallo, a Dire Maul West.",
                    parts = {
                        "Prima procurati il mangime da Nathanos: è la missione qui sotto.",
                        "A Dire Maul West libera il cortile dagli Ironbark Protector, poi uccidi Tendris Warpwood.",
                        {
                            "Appare l'Ancient Equine Spirit: dagli il mangime, poi la bardatura.",
                            first = "Tendris Warpwood morto e il mangime nelle borse.",
                            where = "Solo accanto allo spirito, a Dire Maul West: può spostarsi per il cortile.",
                            sign = "hai nelle borse la bardatura benedetta, Blessed Arcanite Barding.",
                        },
                    },
                    after = { 4, 7 },
                    group = "dungeon",
                    dungeon = "direMaulWest",
                    boss = 11489,
                    items = { { 18775, 1 }, { 18753, 1 } },
                    warn = "Senza il mangime lo spirito non benedice la bardatura e devi tornare con un altro gruppo.",
                },
                {
                    97186,
                    "Manna-Enriched Horse Feed",
                    "Porta a Nathanos Blightcaller, a Eastern Plaguelands, 20 Enriched Manna Biscuit e 50 monete d'oro. "
                        .. "Fallo prima di entrare a Dire Maul, con la missione precedente già nel diario.",
                    after = { 4, 7 },
                    items = { { 13724, 20 } },
                    pins = {
                        { 1420, 83.3, 68.1, "Hasana: vende i biscotti" },
                        { 1423, 71.8, 50.3, "Miranda Breechlock: vende i biscotti" },
                    },
                },
                {
                    97183,
                    "Blessed Arcanite Barding",
                    "Riporta la bardatura benedetta a Danitha Morr. Porta già con te i due diamanti.",
                    after = { 8, 9 },
                    items = { { 18792, 1 } },
                },
                {
                    97184,
                    "The Divination Scryer",
                    "Consegna a Danitha un Azerothian Diamond e un Pristine Black Diamond.",
                    items = { { 12800, 1 }, { 18335, 1 } },
                },
                {
                    97185,
                    "Justice and Retribution",
                    "Libera l'anima del destriero a Scholomance, nella stanza di Rattlegore.",
                    parts = {
                        "Apri la borsa di Danitha: dentro c'è il Divination Scryer.",
                        {
                            "Con il gruppo libera tutta la stanza, Rattlegore compreso, poi usa lo Scryer al centro.",
                            first = "Tutta la stanza libera, Rattlegore compreso.",
                            where = "Solo al centro della stanza di Rattlegore, nei sotterranei.",
                            sign = "appare la prima ondata di spiriti.",
                        },
                        {
                            "Prima ondata: Seal of Wisdom e Judgement.",
                            first = "Il sigillo indicato attivo, poi Judgement sugli spiriti. Vale "
                                .. "per ogni ondata, con il suo sigillo.",
                            sign = "l'ondata finisce quando muore lo spirito più forte, quello chiamato Aspect.",
                        },
                        "Seconda ondata: Seal of Justice e Judgement. Arriva con vita e mana pieni.",
                        "Terza ondata, la più dura: Seal of Righteousness e Judgement. Togli subito Corruption.",
                        "Quarta ondata: Seal of Light e Judgement.",
                        {
                            "Uccidi Death Knight Darkreaver, prendi Charger's Lost Soul e usala sul suo corpo.",
                            first = "Darkreaver morto.",
                            where = "Sul corpo del cavallo, Darkreaver's Fallen Charger, non su quello del cavaliere.",
                            sign = "ricevi lo Spirit of Retribution.",
                        },
                        {
                            "Dai al cavallo lo Spirit of Retribution e la bardatura: è tuo.",
                            first = "Spirit of Retribution e bardatura benedetta nelle borse.",
                            where = "Solo dal cavallo, dentro la stessa stanza.",
                            sign = "impari a evocare il destriero.",
                        },
                    },
                    group = "dungeon",
                    dungeon = "scholomance",
                    boss = 14516,
                    items = { { 276783, 1 }, { 18792, 1 } },
                    spells = { 20357, 20164, 20293, 20349, 20271 },
                    warn = "Darkreaver prende il controllo di un compagno: dissolvi subito Dominate Mind. "
                        .. "Chi cura stia a più di 20 metri da lui.",
                    lost = "Se lo scontro va male, abbandona la missione e riprendila da Danitha Morr: ti ridà lo Scryer.",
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
