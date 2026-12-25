local _, addon = ...
local add = addon.WorldEvents.add

-- Guides of the game's events, for the Horde. Written for Viperium from the
-- facts of published guides (REFERENCES.md); names stay as the client shows
-- them.
-- Guide: { name, native, cover, summary, intro, rewards, sections = { { name,
-- blocks } } }.
-- Rewards, for the first page: { item ID, name, kind = key of
-- L.worldEventKinds, note = how to get it, section = the one that explains
-- it }, and what the character needs: quest = ID of a card below (its level
-- and day count), level, classes, skill = { skill line, rank }.
-- Blocks: { title = }, { text = }, { step = , number = }, and cards:
-- { card = name, level, xp, text, quest = ID, skill = { name, rank },
--   opens = { month, day }, items = { { ID, name } }, place = { map, x, y },
--   start = { map, x, y } }. `place` is where the quest is done; `start` who
--   gives it and QuestPlaceData who takes it back, when they are elsewhere.
-- `away` and `home` keep a block for one place of the Darkmoon Faire.

local orgrimmar, thunderBluff, alterac = 1454, 1456, 1416
local searingGorge, tanaris, stranglethorn = 1427, 1446, 1434
local mulgore, elwynn, undercity, moonglade = 1412, 1429, 1458, 1450
local durotar, tirisfal, barrens = 1411, 1420, 1413

-- Class IDs that a reward suits.
local maces = { [1] = true, [2] = true, [4] = true, [5] = true, [7] = true, [11] = true }
local melee = { [1] = true, [2] = true, [4] = true, [7] = true, [11] = true }
local fighters = { [1] = true, [2] = true, [3] = true, [4] = true, [7] = true, [11] = true }
local casters = { [2] = true, [5] = true, [7] = true, [8] = true, [9] = true, [11] = true }

add("winterVeil", {
    name = "Vigilia di Grande Inverno",
    native = "Feast of Winter Veil",
    cover = "RepFrostwolf",
    summary = "Un regalo per ogni livello, ricette e 375 punti reputazione con i goblin",
    intro = "La festa d'inverno di Azeroth: a Orgrimmar compare l'albero, con Great-father Winter e i suoi venditori. Fai le missioni dei biscotti, salva i dolci rubati dal Greench e apri i regali.",
    rewards = {
        {
            21301,
            "Green Helper Box",
            kind = "pet",
            section = 2,
            note = "Regalo dal 25 dicembre: uno a caso tra quattro",
            quest = 8768,
        },
        {
            21305,
            "Red Helper Box",
            kind = "pet",
            section = 2,
            note = "Regalo dal 25 dicembre: uno a caso tra quattro",
            quest = 8768,
        },
        {
            21309,
            "Snowman Kit",
            kind = "pet",
            section = 2,
            note = "Regalo dal 25 dicembre: uno a caso tra quattro",
            quest = 8768,
        },
        {
            21308,
            "Jingling Bell",
            kind = "pet",
            section = 2,
            note = "Regalo dal 25 dicembre: uno a caso tra quattro",
            quest = 8768,
        },
        {
            21325,
            "Mechanical Greench",
            kind = "toy",
            section = 2,
            note = "Regalo A Ticking Present",
            quest = 8769,
        },
        {
            21328,
            "Wand of Holiday Cheer",
            kind = "toy",
            section = 2,
            note = "Regalo A Festive Gift: veste a festa gli altri",
            quest = 8803,
        },
        {
            286210,
            "A Winter Veil Gift",
            kind = "use",
            section = 2,
            note = "Il regalo nuovo di Forever, da aprire",
            quest = 99145,
        },
        {
            17712,
            "Winter Veil Disguise Kit",
            kind = "toy",
            section = 1,
            note = "Per posta, un giorno dopo la missione del Greench",
            quest = 6984,
        },
        {
            21213,
            "Preserved Holly",
            kind = "use",
            section = 1,
            note = "Cavalcatura a forma di renna: libera Metzen",
            quest = 8746,
        },
        {
            21212,
            "Fresh Holly",
            kind = "use",
            section = 4,
            note = "Cavalcatura a forma di renna: /kiss a un Winter Reveler",
            level = 40,
        },
        {
            21519,
            "Mistletoe",
            kind = "use",
            section = 4,
            note = "20 Spirito a un compagno: /kiss a un Winter Reveler",
        },
        {
            21524,
            "Red Winter Hat",
            kind = "outfit",
            section = 4,
            note = "Cade da tre boss dei dungeon",
            level = 50,
        },
        {
            21525,
            "Green Winter Hat",
            kind = "outfit",
            section = 4,
            note = "Cade da tre boss dei dungeon",
            level = 50,
        },
        {
            34261,
            "Pattern: Green Winter Clothes",
            kind = "recipe",
            section = 3,
            note = "Da Penney Copperpinch, 50 argento. Sartoria 250",
            skill = { 197, 250 },
        },
        {
            34262,
            "Pattern: Winter Boots",
            kind = "recipe",
            section = 3,
            note = "Da Penney Copperpinch, 50 argento. Conciatura 285",
            skill = { 165, 285 },
        },
        {
            17709,
            "Recipe: Elixir of Frost Power",
            kind = "recipe",
            section = 3,
            note = "Nel pacco del Greench: una ricetta a caso tra sei",
            quest = 6984,
            skill = { 171, 190 },
        },
        {
            17706,
            "Plans: Edge of Winter",
            kind = "recipe",
            section = 3,
            note = "Nel pacco del Greench: una ricetta a caso tra sei",
            quest = 6984,
            skill = { 164, 165 },
        },
        {
            17725,
            "Formula: Enchant Weapon - Winter's Might",
            kind = "recipe",
            section = 3,
            note = "Nel pacco del Greench: una ricetta a caso tra sei",
            quest = 6984,
            skill = { 333, 190 },
        },
        {
            17720,
            "Schematic: Snowmaster 9000",
            kind = "recipe",
            section = 3,
            note = "Nel pacco del Greench: una ricetta a caso tra sei",
            quest = 6984,
            skill = { 202, 190 },
        },
        {
            17722,
            "Pattern: Gloves of the Greatfather",
            kind = "recipe",
            section = 3,
            note = "Nel pacco del Greench: una ricetta a caso tra sei",
            quest = 6984,
            skill = { 165, 165 },
        },
        {
            17724,
            "Pattern: Green Holiday Shirt",
            kind = "recipe",
            section = 3,
            note = "Nel pacco del Greench: una ricetta a caso tra sei",
            quest = 6984,
            skill = { 197, 155 },
        },
        {
            17201,
            "Recipe: Egg Nog",
            kind = "recipe",
            section = 3,
            note = "Dai venditori della festa. Cucina 35",
            skill = { 185, 35 },
        },
    },
    sections = {
        {
            name = "Missioni",
            blocks = {
                {
                    text = "Tutto parte da Orgrimmar, nella Valley of Strength, dove Great-father Winter sta accanto all'albero. Ogni personaggio può fare ogni missione una volta per festa.",
                },
                { title = "Dal livello 1" },
                {
                    card = "Winter's Presents",
                    quest = 8828,
                    level = 1,
                    text = "Parla con Great-father Winter: ti porta alla festa e ai regali.",
                    place = { orgrimmar, 52.5, 69.2 },
                },
                { title = "Dal livello 10" },
                {
                    card = "Great-father Winter is Here!",
                    quest = 6961,
                    level = 10,
                    xp = 660,
                    text = "La dà Kaymard Copperpinch, il venditore di Smokywood Pastures: basta parlare con Great-father Winter, a pochi passi.",
                    place = { orgrimmar, 52.5, 69.2 },
                    start = { orgrimmar, 53.3, 66.5 },
                },
                {
                    card = "Treats for Great-father Winter",
                    quest = 6962,
                    level = 10,
                    xp = 1650,
                    text = "Porta a Great-father Winter 5 Gingerbread Cookie e 1 Ice Cold Milk. Come farli è spiegato in «Ricette». Dà anche 25 punti reputazione con ogni città goblin.",
                    items = { { 17727, "Smokywood Pastures Gift Pack" } },
                    place = { orgrimmar, 52.5, 69.2 },
                },
                {
                    card = "The Reason for the Season",
                    quest = 6964,
                    level = 10,
                    xp = 660,
                    text = "La dà Furmund, vicino alla banca. Raggiungi Sagorne Creststrider nella Valley of Wisdom.",
                    place = { orgrimmar, 38.7, 35.9 },
                    start = { orgrimmar, 50.8, 65.3 },
                },
                {
                    card = "The Feast of Winter Veil",
                    quest = 7061,
                    level = 10,
                    xp = 660,
                    text = "Sagorne ti dà un libro da portare a Cairne Bloodhoof, a Thunder Bluff. Vale 200 punti reputazione con Thunder Bluff.",
                    place = { thunderBluff, 60.3, 51.7 },
                    start = { orgrimmar, 38.7, 35.9 },
                },
                { title = "Dal livello 30: il Greench" },
                {
                    card = "Stolen Winter Veil Treats",
                    quest = 6963,
                    level = 30,
                    xp = 1650,
                    text = "La dà Kaymard Copperpinch a Orgrimmar. Trova lo Strange Snowman nella neve di Alterac Mountains, a sud delle rovine: da Tarren Mill ci arrivi a piedi.",
                    place = { alterac, 35.4, 72.5 },
                    start = { orgrimmar, 53.3, 66.5 },
                },
                {
                    card = "You're a Mean One...",
                    quest = 6983,
                    level = 30,
                    xp = 3300,
                    text = "Uccidi The Abominable Greench, uno yeti d'élite di livello 36, e raccogli gli Stolen Treats. Gira tra gli yeti a nord del pupazzo e ricompare dopo 3-10 minuti. Sotto il livello 40 vai in due o tre: l'uccisione vale per tutto il gruppo. Poi torna da Kaymard.",
                    place = { alterac, 37.3, 71.2 },
                    start = { alterac, 35.4, 72.5 },
                },
                {
                    card = "A Smokywood Pastures' Thank You!",
                    quest = 6984,
                    level = 30,
                    xp = 4950,
                    text = "Prendila da Kaymard e parla con Great-father Winter. Il pacco contiene una ricetta a caso tra sei. Dà 100 punti reputazione con ogni città goblin e, circa un giorno dopo, arriva per posta un Winter Veil Disguise Kit.",
                    items = { { 17726, "Smokywood Pastures Special Gift" } },
                    place = { orgrimmar, 52.5, 69.2 },
                    start = { orgrimmar, 53.3, 66.5 },
                },
                { title = "Dal livello 40: la renna Metzen" },
                {
                    card = "Metzen the Reindeer",
                    quest = 8746,
                    level = 40,
                    xp = 4950,
                    text = "La dà Kaymard. Apri lo Smokywood Satchel e prendi il Pouch of Reindeer Dust. Metzen è prigioniero in due posti e ne basta uno: qui, tra i pirati di Lost Rigger Cove a est di Gadgetzan, oppure nel campo Dark Iron di Searing Gorge (68.8, 34.2). Le guardie sono di livello 45: liberane il posto, poi parla con Metzen e torna da Kaymard. Dà 200 punti reputazione con ogni città goblin.",
                    items = { { 21213, "Preserved Holly" } },
                    place = { tanaris, 73.3, 48.1 },
                    start = { orgrimmar, 53.3, 66.5 },
                },
                {
                    card = "The Hero of the Day",
                    quest = 8799,
                    level = 40,
                    skill = { "Cucina", 300 },
                    text = "Si apre dopo Metzen. Metti 1 Deeprock Salt e 5 monete d'oro in un Holly Preserver, la macchina accanto ai venditori. Se il sale ti manca, cercalo all'asta.",
                    items = { { 21213, "Preserved Holly" } },
                    place = { orgrimmar, 53.6, 67.2 },
                    start = { orgrimmar, 53.3, 66.5 },
                },
            },
        },
        {
            name = "Regali",
            blocks = {
                {
                    text = "Dal 25 dicembre alla fine della festa i pacchi sono sotto l'albero di Orgrimmar, accanto a Great-father Winter. Uno per tipo e per personaggio: vale la pena passare con tutti i tuoi.",
                },
                {
                    card = "A Gaily Wrapped Present",
                    quest = 8768,
                    level = 20,
                    opens = { 12, 25 },
                    text = "Il pacco da non perdere: contiene uno di questi quattro compagni, a caso.",
                    items = {
                        { 21301, "Green Helper Box" },
                        { 21305, "Red Helper Box" },
                        { 21309, "Snowman Kit" },
                        { 21308, "Jingling Bell" },
                    },
                    place = { orgrimmar, 52.5, 69.2 },
                },
                {
                    card = "A Ticking Present",
                    quest = 8769,
                    level = 40,
                    opens = { 12, 25 },
                    text = "Un piccolo Greench meccanico, 5 Preserved Holly e a volte una delle ricette della festa.",
                    items = { { 21325, "Mechanical Greench" }, { 21213, "Preserved Holly" } },
                    place = { orgrimmar, 52.5, 69.2 },
                },
                {
                    card = "A Festive Gift",
                    quest = 8803,
                    level = 10,
                    opens = { 12, 25 },
                    text = "Una bacchetta che veste a festa gli altri giocatori.",
                    items = { { 21328, "Wand of Holiday Cheer" } },
                    place = { orgrimmar, 52.5, 69.2 },
                },
                {
                    card = "A Winter Veil Gift",
                    quest = 99145,
                    level = 1,
                    opens = { 12, 25 },
                    text = "È il regalo nuovo di Forever, che in Classic non c'era. Aprilo e racconta in gilda che cosa hai trovato.",
                    items = { { 286210, "A Winter Veil Gift" } },
                    place = { orgrimmar, 52.5, 69.2 },
                },
                {
                    card = "A Carefully Wrapped Present",
                    quest = 8744,
                    level = 1,
                    opens = { 12, 25 },
                    text = "Biscotti della festa.",
                    items = { { 21254, "Winter Veil Cookie" } },
                    place = { orgrimmar, 52.5, 69.2 },
                },
                {
                    card = "A Gently Shaken Gift",
                    level = 1,
                    text = "Cibo o bevanda, secondo la tua classe.",
                    items = { { 21235, "Winter Veil Roast" }, { 21241, "Winter Veil Eggnog" } },
                    place = { orgrimmar, 52.5, 69.2 },
                },
            },
        },
        {
            name = "Ricette",
            blocks = {
                { title = "I cinque biscotti per Great-father Winter" },
                {
                    step = "Impara Cucina da qualsiasi istruttore, se non l'hai: per i biscotti basta il grado 1.",
                    number = 1,
                },
                {
                    step = "Compra da Penney Copperpinch la Recipe: Gingerbread Cookie (25 rame) e le Holiday Spices (10 rame per 5).",
                    number = 2,
                },
                {
                    step = "Procurati 5 Small Egg: le lasciano gli uccelli di Mulgore (Swoop) vicino a Thunder Bluff, oppure cercale all'asta.",
                    number = 3,
                },
                {
                    step = "Vicino a un fuoco cucina 5 biscotti: ognuno vuole 1 Small Egg e 1 Holiday Spices.",
                    number = 4,
                },
                {
                    step = "Compra 1 Ice Cold Milk da un locandiere: i venditori della festa non ce l'hanno.",
                    number = 5,
                },
                { title = "In vendita solo durante la festa" },
                {
                    card = "Penney Copperpinch",
                    text = "Oltre ai biscotti vende Egg Nog (Cucina 35, 2 argento 40 rame) e due modelli da 50 argento per vestiti solo estetici: Green Winter Clothes (Sartoria 250) e Winter Boots (Conciatura 285). Se una di queste professioni è la tua, comprali ora: tornano tra un anno.",
                    items = {
                        { 34261, "Pattern: Green Winter Clothes" },
                        { 34262, "Pattern: Winter Boots" },
                    },
                    place = { orgrimmar, 53.2, 65.9 },
                },
                {
                    card = "Che cosa serve per i vestiti",
                    text = "Green Winter Clothes: 4 Bolt of Runecloth, 1 Bolt of Woolen Cloth, 2 Green Dye e 1 Rune Thread. Winter Boots: 4 Rugged Leather, 1 Bolt of Woolen Cloth, 1 Copper Bar e 1 Rune Thread.",
                },
                { title = "Nel pacco del Greench, una a caso" },
                {
                    card = "Sei ricette della festa",
                    text = "Elixir of Frost Power (Alchimia 190), Edge of Winter (Forgiatura 165), Winter's Might (Incantamento 190), Snowmaster 9000 (Ingegneria 190), Gloves of the Greatfather (Conciatura 165), Green Holiday Shirt (Sartoria 155). Se ti capita quella di un'altra professione, proponila in Artigianato › Ricette.",
                    items = {
                        { 17706, "Plans: Edge of Winter" },
                        { 17725, "Formula: Enchant Weapon - Winter's Might" },
                        { 17722, "Pattern: Gloves of the Greatfather" },
                        { 17724, "Pattern: Green Holiday Shirt" },
                    },
                },
            },
        },
        {
            name = "Extra",
            blocks = {
                {
                    card = "Agrifoglio e vischio",
                    text = "Nelle locande delle città seleziona un Winter Reveler e scrivi /kiss: una volta all'ora ti dà Fresh Holly, che trasforma la tua cavalcatura in una renna, oppure Mistletoe, che dà 20 Spirito a un compagno.",
                },
                {
                    card = "Cappelli d'inverno",
                    text = "Il Red Winter Hat cade da Emperor Dagran Thaurissan, War Master Voone e Cannon Master Willey. Il Green Winter Hat da Prince Tortheldrin, Darkmaster Gandling e Goraluk Anvilcrack. Sono estetici: se avevi già in programma uno di quei dungeon, è il momento.",
                },
                {
                    card = "Diventa un aiutante di Grande Inverno",
                    text = "Il PX-238 Winter Wondervolt ti trasforma per 30 minuti. Quello di Orgrimmar è fuori dalle porte, accanto alla torre degli zeppelin.",
                    place = { durotar, 50, 13.6 },
                },
                {
                    card = "Il Wondervolt di Undercity",
                    text = "Accanto alla torre degli zeppelin di Tirisfal Glades. Altri due sono a Booty Bay (26.7, 73.5) e a Gadgetzan (53.5, 28).",
                    place = { tirisfal, 61, 59.4 },
                },
                {
                    card = "Venditori delle altre città",
                    text = "Whulwert e Seersa Copperpinch a Thunder Bluff, qui sulla mappa; Jaycrue e Nardstrum Copperpinch a Undercity (68.2, 38.9). Hanno le stesse spezie e le stesse ricette.",
                    place = { thunderBluff, 42.5, 55.3 },
                },
            },
        },
    },
})

add("darkmoonFaire", {
    name = "Fiera di Lunacupa",
    native = "Darkmoon Faire",
    cover = "EventTrophy",
    summary = "Un potenziamento di due ore, biglietti per una borsa da 14 e i mazzi di carte",
    intro = "Una fiera itinerante che torna ogni mese per una settimana. Fatti predire il futuro da Sayge per un potenziamento, consegna materiali in cambio di biglietti e spendili in premi.",
    rewards = {
        {
            19291,
            "Darkmoon Storage Box",
            kind = "bag",
            section = 4,
            note = "50 biglietti: borsa da 14, una per personaggio",
        },
        {
            11027,
            "Wood Frog Box",
            kind = "pet",
            section = 5,
            note = "Da Flik, circa una moneta d'oro: pochi pezzi",
        },
        { 11026, "Tree Frog Box", kind = "pet", section = 5, note = "Da Flik, circa una moneta d'oro" },
        {
            19462,
            "Unhatched Jubling Egg",
            kind = "pet",
            section = 5,
            note = "Da Morja, con 2 Dark Iron Ale Mug",
            level = 50,
        },
        {
            19293,
            "Last Year's Mutton",
            kind = "gear",
            section = 4,
            note = "50 biglietti: mazza a una mano",
            level = 50,
            classes = maces,
        },
        {
            19491,
            "Amulet of the Darkmoon",
            kind = "gear",
            section = 4,
            note = "1.200 biglietti: +15 Agilità, +8 Forza, +8 Tempra",
            level = 60,
            classes = fighters,
        },
        {
            19426,
            "Orb of the Darkmoon",
            kind = "gear",
            section = 4,
            note = "1.200 biglietti: +15 Intelletto, +9 Tempra, +6 Spirito",
            level = 60,
            classes = casters,
        },
        {
            19288,
            "Darkmoon Card: Blue Dragon",
            kind = "gear",
            section = 5,
            note = "Con il Beasts Deck: Spirito mentre lanci magie",
            level = 60,
            classes = casters,
        },
        {
            19287,
            "Darkmoon Card: Heroism",
            kind = "gear",
            section = 5,
            note = "Con il Warlords Deck: i colpi possono curarti",
            level = 60,
            classes = melee,
        },
        {
            19289,
            "Darkmoon Card: Maelstrom",
            kind = "gear",
            section = 5,
            note = "Con l'Elementals Deck: i colpi scagliano fulmini",
            level = 60,
            classes = melee,
        },
        {
            19290,
            "Darkmoon Card: Twisting Nether",
            kind = "gear",
            section = 5,
            note = "Con il Portals Deck: puoi rialzarti da morto",
            level = 60,
        },
        {
            22729,
            "Schematic: Steam Tonk Controller",
            kind = "recipe",
            section = 4,
            note = "40 biglietti. Ingegneria 275",
            skill = { 202, 275 },
        },
    },
    sections = {
        {
            name = "Da fare",
            blocks = {
                {
                    home = true,
                    card = "Dove si trova",
                    text = "Questo mese la fiera è a Mulgore, ai piedi degli ascensori di Thunder Bluff, a sud-ovest.",
                    place = { mulgore, 37, 38 },
                },
                {
                    away = true,
                    card = "Dove si trova",
                    text = "Questo mese la fiera è a Elwynn Forest, appena a sud di Goldshire, in terra dell'Alleanza. Prendi lo zeppelin per Stranglethorn Vale e cavalca verso nord attraverso Duskwood. Nei reami PvP lì sei attaccabile: meglio andare in gruppo.",
                    place = { elwynn, 42, 69 },
                },
                {
                    step = "Fatti predire il futuro da Sayge: due risposte e hai un potenziamento di 2 ore. Le risposte sono in «Sayge».",
                    number = 1,
                },
                {
                    step = "Consegna i materiali del tuo livello e prendi i biglietti. L'elenco è in «Biglietti».",
                    number = 2,
                },
                {
                    step = "Con 50 biglietti prendi da Gelvas Grimegate la Darkmoon Storage Box, una borsa da 14 spazi. È unica: una per personaggio.",
                    number = 3,
                },
                {
                    step = "Se hai un mazzo completo, dall'asso all'otto, portalo a Professor Thaddeus Paleo.",
                    number = 4,
                },
                {
                    card = "I primi 5 biglietti sono gratis",
                    level = 6,
                    text = "Kruban Darkblade, a Orgrimmar, annuncia la fiera e ti dà un buono: Gelvas Grimegate lo cambia con 5 biglietti.",
                },
            },
        },
        {
            name = "Sayge",
            blocks = {
                {
                    text = "Il potenziamento dura 2 ore e finisce se muori. Puoi chiederne un altro dopo 4 ore di gioco. Vale all'aperto e nei dungeon, non nelle incursioni. Scegli le risposte nell'ordine indicato.",
                },
                {
                    card = "+10% danni",
                    text = "Prima risposta 1, poi 1. È la scelta migliore per quasi tutti.",
                },
                { card = "+10% Agilità", text = "Prima risposta 3, poi 3." },
                { card = "+10% Forza", text = "Prima risposta 3, poi 2." },
                { card = "+10% Tempra", text = "Prima risposta 3, poi 1. Per chi fa il tank." },
                { card = "+10% Intelletto", text = "Prima risposta 2, poi 2. Per chi cura." },
                { card = "+10% Spirito", text = "Prima risposta 2, poi 1." },
                { card = "+10% armatura", text = "Prima risposta 1, poi 3." },
                { card = "+25 a tutte le resistenze", text = "Prima risposta 1, poi 2." },
            },
        },
        {
            name = "Biglietti",
            blocks = {
                {
                    text = "Ogni consegna dà anche reputazione con la fiera. Le consegne di livello basso spariscono quando la reputazione sale; quelle dal livello 40 restano sempre.",
                },
                {
                    card = "20 biglietti a consegna",
                    level = 40,
                    text = "8 Dense Grinding Stone a Kerri Hicks · 6 Thorium Widget a Rinling · 8 Rugged Armor Kit a Chronos · 10 Evil Bat Eye oppure 10 Glowing Scorpid Blood a Yebb Neblegear.",
                },
                {
                    card = "12 biglietti a consegna",
                    level = 30,
                    text = "1 Big Black Mace a Kerri Hicks · 6 Mechanical Repair Kit a Rinling · 1 Turtle Scale Leggings a Chronos · 5 Vibrant Plume a Yebb Neblegear.",
                },
                {
                    card = "8 biglietti a consegna",
                    level = 20,
                    text = "3 Green Iron Bracers a Kerri Hicks · 36 Green Firework a Rinling · 3 Barbaric Harness a Chronos · 5 Soft Bushy Tail a Yebb Neblegear.",
                },
                {
                    card = "4 biglietti a consegna",
                    level = 10,
                    text = "7 Heavy Grinding Stone a Kerri Hicks · 7 Whirring Bronze Gizmo a Rinling · 3 Toughened Leather Armor a Chronos · 5 Torn Bear Pelt a Yebb Neblegear.",
                },
                {
                    card = "1 biglietto a consegna",
                    level = 1,
                    text = "10 Coarse Weightstone a Kerri Hicks · 5 Copper Modulator a Rinling · 3 Embossed Leather Boots a Chronos · 5 Small Furry Paw a Yebb Neblegear.",
                },
            },
        },
        {
            name = "Premi",
            blocks = {
                {
                    text = "I biglietti si spendono da Gelvas Grimegate e restano validi alle fiere successive.",
                },
                {
                    card = "50 biglietti",
                    text = "La borsa conviene quasi a tutti. Last Year's Mutton è una mazza a una mano da livello 50.",
                    items = { { 19291, "Darkmoon Storage Box" }, { 19293, "Last Year's Mutton" } },
                },
                {
                    card = "1.200 biglietti",
                    level = 60,
                    text = "Le due collane della fiera. Servono 60 consegne da 20 biglietti: puoi accumularli di mese in mese.",
                    items = { { 19491, "Amulet of the Darkmoon" }, { 19426, "Orb of the Darkmoon" } },
                },
                {
                    card = "Da 5 a 40 biglietti",
                    text = "I pacchi contengono oggetti a caso: di livello 21-25 il Minor (5), 31-35 il Lesser (12), 46-50 il Greater (40). Lo schema dello Steam Tonk costa 40 e vuole Ingegneria 275.",
                    items = {
                        { 19298, "Minor Darkmoon Prize" },
                        { 19297, "Lesser Darkmoon Prize" },
                        { 19296, "Greater Darkmoon Prize" },
                        { 22729, "Schematic: Steam Tonk Controller" },
                    },
                },
            },
        },
        {
            name = "Mazzi",
            blocks = {
                {
                    text = "Un mazzo è fatto dall'asso e dalle carte dal due all'otto. Le carte cadono dai nemici di livello 45-60 e si possono scambiare: chiedi in gilda e guarda all'asta. Il monile che ricevi, da livello 60, non si scambia.",
                },
                {
                    card = "Beasts Deck",
                    text = "Ogni magia può dare 150 Spirito per 15 secondi: per chi cura. L'asso cade da The Beast, a Upper Blackrock Spire.",
                    items = { { 19288, "Darkmoon Card: Blue Dragon" } },
                },
                {
                    card = "Warlords Deck",
                    text = "I colpi in mischia possono curarti. L'asso cade da King Gordok, a Dire Maul.",
                    items = { { 19287, "Darkmoon Card: Heroism" } },
                },
                {
                    card = "Elementals Deck",
                    text = "I colpi possono scagliare un fulmine. L'asso cade da Lord Incendius, Hydrospawn, Avalanchion o The Windreaver.",
                    items = { { 19289, "Darkmoon Card: Maelstrom" } },
                },
                {
                    card = "Portals Deck",
                    text = "Quando muori hai una possibilità su dieci di rialzarti. L'asso cade da Darkmaster Gandling, a Scholomance.",
                    items = { { 19290, "Darkmoon Card: Twisting Nether" } },
                },
                { title = "Compagni" },
                {
                    card = "Le rane di Flik",
                    text = "Flik vende la Wood Frog Box, in pochi pezzi, e la Tree Frog Box: circa una moneta d'oro l'una. Si possono rivendere.",
                },
                {
                    card = "Il Jubling di Morja",
                    text = "Compra 2 Dark Iron Ale Mug da Plugger Spazzring, al Grim Guzzler di Blackrock Depths. Posa un boccale vicino a Morja, poi consegna il secondo: ricevi un uovo che si schiude dopo 7 giorni.",
                },
            },
        },
    },
})

add("fishingContest", {
    name = "Gara di pesca di Stranglethorn",
    native = "Stranglethorn Fishing Extravaganza",
    cover = "ProfFishing",
    summary = "40 Speckled Tastyfish a Riggle Bassbait: 250 vincitori e premi anche per gli altri",
    intro = "Ogni domenica dalle 14 si gareggia lungo la costa di Stranglethorn Vale: vince chi porta 40 Speckled Tastyfish a Booty Bay. Ci sono premi anche per i pesci rari e per chi non arriva a 40.",
    rewards = {
        {
            19970,
            "Arcanite Fishing Pole",
            kind = "gear",
            section = 1,
            note = "Ai vincitori: +35 a Pesca. Si impugna con Pesca 300",
            skill = { 356, 300 },
        },
        {
            19979,
            "Hook of the Master Angler",
            kind = "gear",
            section = 2,
            note = "Con la moneta della gara: respiri e nuoti da pesce",
        },
        {
            276274,
            "Surfer Shoes",
            kind = "gear",
            section = 2,
            note = "Con la moneta della gara: cammini sull'acqua",
        },
        { 276275, "Bitter Baitling", kind = "pet", section = 2, note = "Con la moneta della gara" },
        {
            276272,
            "Master Angler's Fishing Hat",
            kind = "outfit",
            section = 2,
            note = "Con la moneta della gara",
        },
        {
            276273,
            "Empty Fish Bucket",
            kind = "outfit",
            section = 2,
            note = "Con la moneta della gara, da tenere in mano",
        },
        {
            19972,
            "Lucky Fishing Hat",
            kind = "gear",
            section = 2,
            note = "+5 a Pesca: pesca un Keefer's Angelfish",
            skill = { 356, 1 },
        },
        {
            19969,
            "Nat Pagle's Extreme Anglin' Boots",
            kind = "gear",
            section = 2,
            note = "+5 a Pesca: pesca un Brownell's Blue Striped Racer",
            skill = { 356, 1 },
        },
        {
            19971,
            "High Test Eternium Fishing Line",
            kind = "use",
            section = 2,
            note = "+5 a Pesca sulla canna: pesca un Dezian Queenfish",
            skill = { 356, 1 },
        },
    },
    sections = {
        {
            name = "La gara",
            blocks = {
                {
                    card = "Master Angler",
                    quest = 8193,
                    text = "Consegna 40 Speckled Tastyfish a Riggle Bassbait, sul molo di Booty Bay. Non serve iscriversi. I primi 250 vincono la canna da pesca (+35, si impugna con Pesca 300), una moneta della gara e il titolo di Master Angler fino alla gara seguente.",
                    items = { { 19970, "Arcanite Fishing Pole" } },
                    place = { stranglethorn, 27.4, 76.8 },
                },
                {
                    step = "Metti la pietra del ritorno a Booty Bay: a pesca finita torni subito.",
                    number = 1,
                },
                {
                    step = "Impugna la canna e usa un'esca, per esempio Bright Baubles (+75). Con 225 di Pesca, esca compresa, perdi pochi pesci.",
                    number = 2,
                },
                {
                    step = "Dalle 14 alle 16 segui la costa di Stranglethorn Vale e pesca solo nei branchi di Tastyfish, non a Booty Bay. I branchi continuano a comparire fino alle 16.",
                    number = 3,
                },
                {
                    step = "Con 40 pesci usa la pietra e consegna subito. Riggle accetta i pesci fino alle 17.",
                    number = 4,
                },
                {
                    text = "I Tastyfish durano 4 ore: non conservarli. Chi è di livello basso può partecipare: in acqua le bestie della costa non ti seguono.",
                },
            },
        },
        {
            name = "Premi",
            blocks = {
                {
                    card = "La moneta della gara",
                    text = "Jang, vicino a Riggle, la cambia con uno di questi premi: Hook of the Master Angler, Surfer Shoes per camminare sull'acqua, Master Angler's Fishing Hat, Empty Fish Bucket o il compagno Bitter Baitling.",
                    items = { { 19979, "Hook of the Master Angler" } },
                    place = { stranglethorn, 27.4, 76.8 },
                },
                {
                    card = "Se non arrivi a 40",
                    text = "Jang prende anche pochi pesci: 1, 5 o 10 per un sacchetto di monete, 20 per un Message in a Bottle.",
                    items = { { 19807, "Speckled Tastyfish" } },
                },
                { title = "Pesci rari, da consegnare a Fishbot 5000" },
                {
                    card = "Keefer's Angelfish",
                    text = "Vale il cappello da pesca.",
                    items = { { 19972, "Lucky Fishing Hat" } },
                },
                {
                    card = "Brownell's Blue Striped Racer",
                    text = "Vale gli stivali da pesca.",
                    items = { { 19969, "Nat Pagle's Extreme Anglin' Boots" } },
                },
                {
                    card = "Dezian Queenfish",
                    text = "Vale la lenza, che aggiunge 5 a Pesca in modo permanente.",
                    items = { { 19971, "High Test Eternium Fishing Line" } },
                },
            },
        },
    },
})

add("lunarFestival", {
    name = "Festa della Luna",
    native = "Lunar Festival",
    cover = "RepNightclaw",
    summary = "Gli anziani danno monete e reputazione, Omen una benedizione",
    intro = "Si onorano gli anziani sparsi per Azeroth: ognuno dona una moneta, da spendere a Moonglade in abiti, razzi e ricette. Con la gilda si può affrontare Omen.",
    rewards = {
        {
            21540,
            "Elune's Lantern",
            kind = "toy",
            section = 1,
            note = "Uccidi Omen con la gilda, a Moonglade",
            level = 40,
        },
        {
            21713,
            "Elune's Candle",
            kind = "use",
            section = 1,
            note = "Da Valadar Starsong, 5 monete: utile contro Omen",
            level = 10,
        },
        {
            21157,
            "Festive Green Dress",
            kind = "outfit",
            section = 1,
            note = "Da Valadar Starsong, 5 monete",
        },
        { 21538, "Festive Pink Dress", kind = "outfit", section = 1, note = "Da Valadar Starsong, 5 monete" },
        {
            21539,
            "Festive Purple Dress",
            kind = "outfit",
            section = 1,
            note = "Da Valadar Starsong, 5 monete",
        },
        {
            21544,
            "Festive Blue Pant Suit",
            kind = "outfit",
            section = 1,
            note = "Da Valadar Starsong, 5 monete",
        },
        {
            21543,
            "Festive Teal Pant Suit",
            kind = "outfit",
            section = 1,
            note = "Da Valadar Starsong, 5 monete",
        },
        {
            21541,
            "Festive Black Pant Suit",
            kind = "outfit",
            section = 1,
            note = "Da Valadar Starsong, 5 monete",
        },
        {
            21722,
            "Pattern: Festival Dress",
            kind = "recipe",
            section = 1,
            note = "Da Fariel Starsong, 5 monete. Sartoria 250",
            level = 50,
            skill = { 197, 250 },
        },
        {
            21723,
            "Pattern: Festival Suit",
            kind = "recipe",
            section = 1,
            note = "Da Fariel Starsong, 5 monete. Sartoria 250",
            level = 50,
            skill = { 197, 250 },
        },
        {
            21738,
            "Schematic: Firework Launcher",
            kind = "recipe",
            section = 1,
            note = "Da Fariel Starsong, 5 monete. Ingegneria 225",
            level = 45,
            skill = { 202, 225 },
        },
    },
    sections = {
        {
            name = "Da fare",
            blocks = {
                {
                    step = "In una città parla con un Lunar Festival Herald, poi con l'Harbinger. Per Lunar Fireworks compra 8 razzi piccoli e 2 grappoli e lanciali.",
                    number = 1,
                },
                {
                    step = "Consegna la missione all'Harbinger: ricevi un Lunar Festival Invitation, che dal raggio di luna ti porta a Moonglade e indietro.",
                    number = 2,
                },
                {
                    step = "Visita gli anziani che incontri: ognuno dà 1 Coin of Ancestry e 50 punti reputazione, una volta per festa. Sono neutrali anche nelle città dell'Alleanza, le guardie no.",
                    number = 3,
                },
                {
                    step = "Spendi le monete a Nighthaven, in Moonglade, da Valadar e Fariel Starsong.",
                    number = 4,
                },
                {
                    card = "Elune's Blessing: Omen",
                    level = 40,
                    text = "Un nemico da incursione, da fare con la gilda. A Moonglade lanciate una ventina di grappoli di razzi vicino al lago e uccidete i suoi servitori finché compare Omen. Dopo la vittoria resta qualche secondo nella luce sul suo corpo e torna da Valadar Starsong. Dà Elune's Lantern e reputazione con Cenarion Circle.",
                    place = { moonglade, 63.5, 62.5 },
                },
                {
                    card = "Che cosa comprare",
                    text = "Festival Dumplings (1 moneta per 8), abiti da festa (5 monete), Elune's Candle (5 monete, utile contro Omen). Per gli ingegneri gli schemi dei razzi, per i sarti i modelli degli abiti: 5 monete l'uno.",
                    place = { moonglade, 53, 35 },
                },
            },
        },
        {
            name = "Kalimdor",
            blocks = {
                { text = "In quest'ordine li prendi quasi tutti volando da Orgrimmar verso sud." },
                {
                    card = "Elder Darkhorn",
                    text = "Orgrimmar, Valley of Wisdom.",
                    place = { orgrimmar, 41, 33 },
                },
                { card = "Elder Runetotem", text = "Razor Hill.", place = { durotar, 53, 44 } },
                { card = "Elder Windtotem", text = "Ratchet.", place = { barrens, 62, 36 } },
                { card = "Elder Moonwarden", text = "The Crossroads.", place = { barrens, 51, 30 } },
                { card = "Elder High Mountain", text = "Camp Taurajo.", place = { barrens, 45, 57 } },
                {
                    card = "Elder Bloodhoof",
                    text = "Vicino a Bloodhoof Village.",
                    place = { mulgore, 48, 53 },
                },
                {
                    card = "Elder Proudhorn",
                    text = "Thunder Bluff, Elder Rise.",
                    place = { thunderBluff, 73, 23 },
                },
                { card = "Elder Skyseer", text = "Freewind Post.", place = { 1441, 45, 50 } },
                { card = "Elder Morningdew", text = "Mirage Raceway.", place = { 1441, 79, 77 } },
                { card = "Elder Dreamseer", text = "Gadgetzan.", place = { tanaris, 51, 28 } },
                { card = "Elder Ragetotem", text = "Valley of the Watchers.", place = { tanaris, 37, 79 } },
                { card = "Elder Thunderhorn", text = "The Slithering Scar.", place = { 1449, 50, 76 } },
                { card = "Elder Bladesing", text = "Cenarion Hold.", place = { 1451, 49, 38 } },
                { card = "Elder Primestone", text = "The Crystal Vale.", place = { 1451, 23, 11 } },
                { card = "Elder Grimtotem", text = "Lariss Pavilion.", place = { 1444, 77, 38 } },
                { card = "Elder Mistwalker", text = "L'arena fuori da Dire Maul.", place = { 1444, 62, 31 } },
                {
                    card = "Elder Riversong",
                    text = "Astranaar, villaggio dell'Alleanza.",
                    place = { 1440, 36, 49 },
                },
                { card = "Elder Skygleam", text = "Ravencrest Monument.", place = { 1447, 72, 85 } },
                { card = "Elder Nightwind", text = "Jaedenar.", place = { 1448, 38, 53 } },
                { card = "Elder Stonespire", text = "Everlook.", place = { 1452, 61, 37 } },
                { card = "Elder Brightspear", text = "Lake Kel'Theril.", place = { 1452, 55, 43 } },
                {
                    card = "Elder Starweave",
                    text = "Auberdine, porto dell'Alleanza.",
                    place = { 1439, 36, 46 },
                },
            },
        },
        {
            name = "Regni Orientali",
            blocks = {
                {
                    card = "Elder Darkcore",
                    text = "Undercity, appena dentro.",
                    place = { undercity, 67, 38 },
                },
                { card = "Elder Graveborn", text = "Brill.", place = { tirisfal, 62, 54 } },
                { card = "Elder Obsidian", text = "The Sepulcher.", place = { 1421, 45, 41 } },
                {
                    card = "Elder Moonstrike",
                    text = "Sul tetto, fuori da Scholomance.",
                    place = { 1422, 69, 73 },
                },
                { card = "Elder Meadowrun", text = "Vicino a Weeping Cave.", place = { 1422, 65, 47 } },
                { card = "Elder Windrun", text = "Crown Guard Tower.", place = { 1423, 39, 75 } },
                { card = "Elder Snowcrown", text = "Light's Hope Chapel.", place = { 1423, 81, 60 } },
                { card = "Elder Highpeak", text = "The Creeping Ruin.", place = { 1425, 50, 48 } },
                { card = "Elder Ironband", text = "Blackchar Cave.", place = { searingGorge, 21, 79 } },
                { card = "Elder Dawnstrider", text = "Vicino a Flame Crest.", place = { 1428, 64, 23 } },
                { card = "Elder Rumblerock", text = "Dreadmaul Rock.", place = { 1428, 82, 47 } },
                { card = "Elder Starglade", text = "Fuori da Zul'Gurub.", place = { stranglethorn, 53, 18 } },
                { card = "Elder Winterhoof", text = "Booty Bay.", place = { stranglethorn, 27, 74 } },
                { card = "Elder Bellowrage", text = "Vicino al Dark Portal.", place = { 1419, 58, 51 } },
                {
                    card = "Nelle terre dell'Alleanza",
                    text = "Silvervein a Thelsamar, Goldwell a Kharanos, Stormbrow vicino a Goldshire e Skychaser a Sentinel Hill. Bronzebeard e Hammershout sono dentro Ironforge e Stormwind: solo in gruppo.",
                },
                { title = "Nei dungeon" },
                {
                    card = "Sei anziani",
                    text = "Wildmane a Zul'Farrak, Splitrock a Maraudon, Starsong a Sunken Temple, Morndeep a Blackrock Depths, Stonefort a Lower Blackrock Spire e Farwhisper a Stratholme.",
                },
            },
        },
    },
})

add("loveInTheAir", {
    name = "Amore nell'Aria",
    native = "Love is in the Air",
    cover = "GuildFire",
    summary = "Doni e promesse nelle tre città dell'Orda, e un abito a chi scopre il colpevole",
    intro = "Nelle città tutti sono innamorati: regala pegni d'amore a guardie e cittadini, raccogli i loro doni e scopri chi ha avvelenato il profumo.",
    rewards = {
        {
            22235,
            "Truesilver Shafted Arrow",
            kind = "pet",
            section = 1,
            note = "Un dono a sorpresa quando regali un Love Token",
        },
        {
            22279,
            "Lovely Black Dress",
            kind = "outfit",
            section = 1,
            note = "Un dono a sorpresa quando regali un Love Token",
        },
        {
            22261,
            "Love Fool",
            kind = "toy",
            section = 1,
            note = "Un dono a sorpresa quando regali un Love Token",
        },
        {
            22276,
            "Lovely Red Dress",
            kind = "outfit",
            section = 2,
            note = "Uno a scelta alla fine di Dangerous Love",
        },
        {
            22278,
            "Lovely Blue Dress",
            kind = "outfit",
            section = 2,
            note = "Uno a scelta alla fine di Dangerous Love",
        },
        {
            22280,
            "Lovely Purple Dress",
            kind = "outfit",
            section = 2,
            note = "Uno a scelta alla fine di Dangerous Love",
        },
        {
            22277,
            "Red Dinner Suit",
            kind = "outfit",
            section = 2,
            note = "Uno a scelta alla fine di Dangerous Love",
        },
        {
            22281,
            "Blue Dinner Suit",
            kind = "outfit",
            section = 2,
            note = "Uno a scelta alla fine di Dangerous Love",
        },
        {
            22282,
            "Purple Dinner Suit",
            kind = "outfit",
            section = 2,
            note = "Uno a scelta alla fine di Dangerous Love",
        },
        {
            22200,
            "Silver Shafted Arrow",
            kind = "use",
            section = 1,
            note = "A scelta con la raccolta di doni delle tre città",
        },
        {
            22218,
            "Handful of Rose Petals",
            kind = "use",
            section = 1,
            note = "A scelta con la raccolta di doni delle tre città",
        },
    },
    sections = {
        {
            name = "Doni",
            blocks = {
                {
                    step = "Da un locandiere compra dei Love Token, un Cologne Bottle e un Perfume Bottle.",
                    number = 1,
                },
                {
                    step = "Usa la colonia per parlare ai personaggi femminili, il profumo per quelli maschili: chi ha un cuore sopra la testa accetta un Love Token.",
                    number = 2,
                },
                {
                    step = "Il primo dono ti rende Adored per un'ora ed è una sorpresa: petali, cioccolatini, a volte il Lovely Black Dress.",
                    number = 3,
                },
                {
                    step = "Finché sei Adored, le guardie danno promesse e biglietti, i cittadini doni della città: raccoglili.",
                    number = 4,
                },
                {
                    step = "Se resti Heartbroken, un Unbestowed Friendship Bracelet di un altro giocatore ti cura: scambiateveli in gilda.",
                    number = 5,
                },
                { title = "I doni delle tre città" },
                {
                    card = "Orgrimmar: +30 Agilità",
                    text = "I cittadini danno Freshly Baked Pie, i Grunt promesse e Grunt's Card.",
                },
                {
                    card = "Thunder Bluff: +30 Tempra",
                    text = "I cittadini danno Freshly Picked Flowers, i Bluffwatcher promesse e biglietti.",
                },
                {
                    card = "Undercity: +30 Intelletto",
                    text = "I cittadini danno Romantic Poem, le guardie promesse e Guardian's Moldy Card.",
                },
                {
                    card = "Gift Giving",
                    text = "Cinque pezzi uguali fanno una pila; una pila per tipo fa la raccolta della città, che dà il potenziamento per 30 minuti. Le tre raccolte insieme si consegnano a Kwee Q. Peddlefeet accanto a un capo dell'Orda: ricevi una scatola di cioccolatini e un premio a scelta, e voti per quella città.",
                },
            },
        },
        {
            name = "Dangerous Love",
            blocks = {
                {
                    text = "Una catena d'indagine sul profumo che fa innamorare tutti. In fondo c'è un abito elegante a scelta.",
                },
                {
                    step = "Dearest Elenia: la danno Orok Deathbane alla banca di Orgrimmar, Temma of the Wells a Thunder Bluff o Deathguard Tor fuori da Undercity. Porta la lettera a Elenia Haydon, alla banca di Undercity.",
                    number = 1,
                },
                {
                    step = "Lì accanto Fenstad Argyle vuole un Guardian's Moldy Card: lo danno le guardie di Undercity.",
                    number = 2,
                },
                {
                    step = "Porta l'indizio ad Apothecary Zinge nell'Apothecarium, poi torna da Fenstad.",
                    number = 3,
                },
                { step = "Innkeeper Norman ti indica la mercante Mara Rennick.", number = 4 },
                {
                    step = "Mara porta a Staffron Lerent, in Alterac Mountains. Da Hillsbrad vai verso Ravenholdt, supera il cerchio di addestramento a destra del maniero e risali i due pendii fino allo stagno.",
                    number = 5,
                },
                { step = "Consegna al calderone vicino a lui: scegli l'abito.", number = 6 },
            },
        },
    },
})
