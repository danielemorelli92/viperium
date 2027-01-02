local _, addon = ...
-- What the maps of a dungeon guide add to the road of Seguimi: the places of the quests
-- where it is not the one of a step, and the doors that want a key. Only the dungeons
-- listed here show road and quests (Viperium/DungeonMapWays.lua).
--
-- quests: { quest, level of the walk, x, y, kind, text, name }, in pixels of the floor.
-- They replace what the steps say of that quest; with "take" and "hand" alone the steps
-- still say what to do. Kinds: "take" for who can accept it,
-- "work" with the quest under way, "hand" once it is complete, "bring" handed in there as
-- soon as one has it. `text` is the row beside the map; `name`, if any, is written on the
-- map where no token stands.
-- doors: { level, text of the token, key item }.
-- parts: { [part of the guide] = level } where the guide has its own drawing of a floor.

local west = {
    quests = {
        { 7481, "prison", 790, 128, "work", "cerca gli Skeletal Remains, accanto a Lydros" },
        { 7461, "balconies", 486, 352, "take", "dallo Shen'dralar Ancient, sul balcone est" },
        { 7461, "prison", 616, 156, "work", "uccidi Immol'thar, poi il principe" },
        { 7461, "balconies", 486, 352, "hand", "torna dallo Shen'dralar Ancient" },
        { 97182, "court", 336, 372, "work", "uccidi Tendris, poi dai il mangime allo spirito" },
        { 97182, "court", 336, 372, "hand", "allo spirito del cavallo, morto Tendris" },
    },
    doors = { { "court", "Prigione", 18249 } },
}
for _, entry in ipairs({
    { "Kildrath", 7498, 7499, 7500 },
    { "Mykos", 7501, 7502, 7503 },
    { "Javon", 7504, 7505, 7506 },
    { "Lydros", 7507 },
}) do
    for index = 2, #entry do
        table.insert(
            west.quests,
            { entry[index], "prison", 790, 128, "bring", "porta il libro a Lorekeeper " .. entry[1] }
        )
    end
end

addon.DungeonMapMarks = {
    direMaulEast = {},
    direMaulWest = west,
    direMaulNorth = {
        quests = {
            { 5518, "halls", 291, 374, "take", "da Knot Thimblejack" },
            { 5518, "halls", 224, 364, "work", "prendi l'Ogre Tannin dalla cesta" },
            { 5518, "halls", 291, 374, "hand", "da Knot: ti dà il travestimento" },
            { 5525, "halls", 291, 374, "take", "da Knot Thimblejack" },
            { 5525, "commons", 694, 508, "work", "prendi una Gordok Shackle Key dagli ogre" },
            { 5525, "halls", 291, 374, "hand", "libera Knot: lascia un baule" },
            { 5528, "commons", 612, 455, "take", "da Stomper Kreeg, vivo, dopo il re" },
            { 5528, "commons", 612, 455, "hand", "da Stomper Kreeg, vivo, dopo il re" },
            { 7703, "throne", 318, 326, "take", "da Captain Kromcrush, vivo, dopo il re" },
            { 7703, "throne", 318, 326, "hand", "consegna il Gauntlet a Captain Kromcrush" },
        },
    },
    blackrockDepths = {
        quests = {
            { 3981, "prison", 498, 581, "hand", "da Commander Gor'shak, nella cella" },
            { 3982, "prison", 498, 581, "take", "da Commander Gor'shak, nella cella" },
            { 3982, "prison", 498, 581, "work", "difendi Commander Gor'shak dalle guardie" },
            { 3982, "prison", 498, 581, "hand", "parla di nuovo con Commander Gor'shak" },
            { 4001, "prison", 498, 581, "take", "da Commander Gor'shak, nella cella" },
            { 4001, "prison", 526, 546, "work", "ascolta tutto il racconto di Kharan" },
            { 82062, "city", 569, 578, "take", "sulla sporgenza sotto il ponte: se ne va", "Traveler" },
            { 82062, "city", 569, 578, "bring", "sulla sporgenza sotto il ponte: se ne va", "Traveler" },
            { 4132, "garrison", 366, 554, "work", "uccidi General Angerforge" },
            { 4201, "tavern", 512, 422, "take", "da Mistress Nagmara, nella taverna", "Nagmara" },
            { 4201, "tavern", 512, 422, "bring", "portale tutto: apre anche la porta", "Nagmara" },
            { 4083, "throne", 537, 163, "take", "tocca lo Spectral Chalice, in questa sala" },
            { 4083, "throne", 537, 163, "bring", "porta tutto allo Spectral Chalice" },
            { 4003, "throne", 880, 58, "work", "uccidi l'imperatore. Moira deve restare viva" },
            { 4003, "throne", 926, 94, "hand", "parla con Princess Moira Bronzebeard" },
            { 4004, "throne", 926, 94, "take", "da Princess Moira Bronzebeard" },
        },
        doors = {
            { "prison", "Cancelli", 11000 },
            { "prison", "Garrison", 11000 },
            { "highway", "Cancelli", 11000 },
        },
    },
}

-- The pieces of the second dungeon set, whose quest has two numbers.
local function pieces(list)
    local quests = {}
    for _, entry in ipairs(list) do
        local level, x, y, text = unpack(entry, 1, 4)
        for index = 5, #entry do
            quests[#quests + 1] = { entry[index], level, x, y, "work", text }
        end
    end
    return quests
end

local function with(quests, more)
    for _, row in ipairs(more) do
        quests[#quests + 1] = row
    end
    return quests
end

-- The others, shown since the owner has judged the first two (2027-01-01).
local others = {
    maraudon = {
        quests = {
            { 7044, "caves", 362, 64, "work", "prendi la Celebrian Rod da Noxxion" },
            { 7044, "caves", 378, 468, "work", "prendi il Celebrian Diamond da Vyletongue" },
            { 7044, "pool", 246, 92, "hand", "porta asta e diamante a Celebras the Redeemed" },
            { 7046, "pool", 246, 92, "take", "da Celebras the Redeemed" },
            { 7046, "pool", 246, 92, "work", "seguilo e leggi l'incantesimo quando lo chiede" },
            { 7046, "pool", 246, 92, "hand", "parla di nuovo con Celebras the Redeemed" },
            { 7066, "princess", 256, 520, "take", "da Zaetar's Spirit, morta la principessa" },
            { 7068, "caves", 766, 438, "work", "10 Shadowshard Fragment dagli elementali, lato viola" },
        },
    },
    stratholme = {
        quests = with(
            pieces({
                { "slaughter", 390, 136, "prendi il Kilt of Elements da Rivendare", 8957, 84192 },
                { "slaughter", 390, 136, "prendi il Wildheart Kilt da Rivendare", 9016, 84187 },
                { "undead", 562, 300, "prendi i Beaststalker's Boots da Nerub'enkan", 9017, 84188 },
                { "slaughter", 390, 136, "prendi i Beaststalker's Pants da Rivendare", 9017, 84188 },
                { "slaughter", 690, 132, "prendi i Devout Sandals da Maleki", 9019, 84190 },
                { "slaughter", 390, 136, "prendi la Devout Skirt da Rivendare", 9019, 84190 },
                { "bastion", 44, 344, "prendi gli Shadowcraft Spaulders da Willey", 9020, 84191 },
                { "slaughter", 390, 136, "prendi i Shadowcraft Pants da Rivendare", 9020, 84191 },
                { "undead", 768, 298, "prendi i Dreadmist Sandals da Anastari", 9021, 84193 },
                { "slaughter", 390, 136, "prendi i Dreadmist Leggings da Rivendare", 9021, 84193 },
                { "slaughter", 390, 136, "prendi i Legplates of Valor da Rivendare", 9022, 84194 },
                { "bastion", 204, 546, "prendi i Lightforge Boots da Balnazzar", 97413 },
                { "slaughter", 390, 136, "prendi i Lightforge Legplates da Rivendare", 97413 },
            }),
            {
                { 5122, "undead", 678, 488, "bring", "porta il Medallion of Faith ad Aurius" },
                { 5125, "undead", 678, 488, "take", "da Aurius, nella cappella" },
                { 5125, "slaughter", 390, 136, "work", "Aurius vi aiuta contro Baron Rivendare" },
                { 5125, "slaughter", 390, 136, "hand", "dopo lo scontro parla con Aurius, qui" },
                { 5251, "bastion", 278, 496, "work", "brucia l'archivio e consegnala prima di Balnazzar" },
                { 5463, "slaughter", 390, 136, "bring", "tocca il simbolo a terra davanti a lui" },
                { 8945, "undead", 562, 300, "work", "da quel cancello avete 45 minuti: non fermatevi" },
                { 8945, "slaughter", 390, 136, "work", "libera Ysida Harmon dalla gabbia" },
                { 8945, "slaughter", 390, 136, "hand", "parla con Ysida Harmon, appena liberata" },
            }
        ),
        doors = {
            { "city", "Bastione", 7146 },
            { "undead", "Entrata", 12382 },
            { "arrival", "Entrata", 12382 },
        },
    },
    lowerBlackrockSpire = {
        quests = with(
            pieces({
                { "ogres", 386, 392, "prendi i Boots of Elements da Omokk", 8957, 84192 },
                { "worgs", 613, 499, "prendi i Wildheart Boots da Smolderweb", 9016, 84187 },
                { "worgs", 436, 537, "prendi i Wildheart Spaulders da Gizrul", 9016, 84187 },
                { "arena", 577, 405, "prendi il Beaststalker's Mantle da Wyrmthalak", 9017, 84188 },
            }),
            {
                {
                    4742,
                    "ogres",
                    522,
                    230,
                    "take",
                    "Scarshield Infiltrator: nella sala prima delle scale",
                    "Vaelan",
                },
                {
                    4742,
                    "ogres",
                    522,
                    230,
                    "hand",
                    "Scarshield Infiltrator: nella sala prima delle scale",
                    "Vaelan",
                },
                { 4867, "ogres", 520, 386, "take", "da Warosh, che gira vicino al ponte" },
                { 4867, "ogres", 520, 386, "hand", "da Warosh, che gira vicino al ponte" },
                { 4981, "trollsUp", 556, 466, "bring", "cerca Bijou in queste sale: cambia posto" },
                { 4982, "trollsUp", 556, 466, "take", "da Bijou, in queste sale: cambia posto" },
                { 4982, "trollsUp", 556, 466, "hand", "da Bijou, in queste sale: cambia posto" },
            }
        ),
    },
    scholomance = {
        quests = pieces({
            { "rattlegore", 318, 428, "prendi i Shadowcraft Boots da Rattlegore", 9020, 84191 },
            { "jandice", 548, 94, "prendi il Dreadmist Mantle da Jandice", 9021, 84193 },
            { "hall", 489, 62, "prendi i Boots of Valor da Kirtonos", 9022, 84194 },
        }),
        doors = {
            -- Not the entrance: the guide opens with the Skeleton Key.
            { "hall", "Viewing Room", 13873 },
            { "above", "Viewing Room", 13873 },
        },
    },
    zulfarrak = {},
    upperBlackrockSpire = {
        quests = {
            { 5160, "spire", 548, 276, "take", "da Awbee, sulla sporgenza nella sala dopo Rend" },
            { 5047, "spire", 642, 204, "take", "da Pip Quickwit: scuoia The Beast" },
            { 8995, "spire", 632, 266, "work", "usa l'amuleto sul corpo di Lord Valthalak" },
            { 8995, "spire", 632, 266, "hand", "parla con lo Spirit of Lord Valthalak" },
        },
        doors = { { "hall", "Entrata", 12344 } },
    },
    blackmawHold = {},
    shapersTerrace = {},
    uldaman = {
        quests = {
            { 2278, "seat", 508, 230, "take", "tocca The Discs of Norgannon" },
            { 2278, "seat", 508, 230, "work", "parla con il Lore Keeper of Norgannon" },
            { 2278, "seat", 508, 230, "hand", "tocca di nuovo The Discs of Norgannon" },
            { 2284, "hall", 530, 419, "bring", "cerca i Remains of a Paladin" },
            { 2318, "hall", 530, 419, "take", "dai Remains of a Paladin" },
        },
    },
    kroldokStronghold = {
        quests = { { 94973, "village", 690, 330, "take", "clicca il Krol'dok Moulding, lasciato da Tunk" } },
    },
    sunkenTemple = {
        parts = { "basement", "ring" },
        quests = {
            { 3373, "pit", 670, 580, "take", "clicca The Essence of Eranikus, lasciata da lui" },
            { 3373, "pit", 670, 580, "bring", "metti l'essenza nella Essence Font, qui" },
        },
    },
    alcazPrison = {
        quests = {
            { 95309, "lower", 224, 384, "work", "sconfiggi Katerina the Cleaner" },
            { 95309, "lower", 154, 396, "hand", "da Commander Folkar, incatenato dietro di lei" },
            { 95454, "lower", 154, 396, "take", "da Commander Folkar" },
            { 95483, "lower", 154, 396, "take", "da Commander Folkar" },
            { 96369, "lower", 154, 396, "bring", "porta la Perfumed Note a Commander Folkar" },
            { 96335, "lower", 274, 660, "take", "da Mason Connery, in catene" },
            { 96335, "upper", 556, 248, "work", "prendi la Ornate Shackle Key per Mason" },
            { 96335, "lower", 274, 660, "hand", "porta la chiave a Mason Connery" },
            { 96337, "lower", 274, 660, "take", "da Mason Connery" },
        },
    },
    hyjalSummit = {
        quests = {
            { 93314, "summit", 404, 334, "take", "da Jereman, morto Bandalar" },
            { 93314, "rootspire", 604, 422, "hand", "da Jereman, morto il Council of Thorns" },
            { 99600, "rootspire", 604, 422, "take", "da Jereman, morto il Council of Thorns" },
            { 99600, "rootspire", 527, 398, "hand", "da Jereman, accanto a Nythus" },
            { 99602, "rootspire", 527, 398, "take", "da Jereman, accanto a Nythus" },
        },
    },
    barrowDeeps = {},
    onyxiasLair = {
        quests = { { 7490, "lair", 674, 205, "take", "clicca la Head of Onyxia, lasciata da lei" } },
    },
    drownedCity = {},
    wailingCaverns = {
        quests = { { 6981, "west", 345, 90, "take", "clicca The Glowing Shard, lasciato da Mutanus" } },
    },
    gnomeregan = {
        quests = {
            { 2841, "court", 314, 197, "work", "prendi la combinazione da Thermaplugg" },
            { 2841, "court", 404, 122, "work", "apri la cassaforte e prendi i Rig Blueprints" },
            { 2904, "gears", 826, 512, "take", "da Kernobee, nella Dormitory: va scortato" },
            { 2904, "gears", 826, 512, "work", "scorta Kernobee fino alla Clockwerk Run" },
            { 2951, "gears", 645, 422, "bring", "metti l'oggetto sporco nello Sparklematic 5200" },
            { 4602, "gears", 645, 422, "bring", "metti l'oggetto sporco nello Sparklematic 5200" },
            { 2945, "gears", 645, 422, "bring", "metti l'anello sporco nello Sparklematic 5200" },
            { 2949, "gears", 645, 422, "take", "dallo Sparklematic 5200, con l'anello pulito" },
        },
        doors = { { "bay", "Retro", 6893 } },
    },
    blackfathomDeeps = {
        quests = {
            { 6561, "pool", 207, 494, "take", "da Argent Guard Thaelrid" },
            { 6922, "shrine", 351, 531, "take", "clicca lo Strange Water Globe di Baron Aquanis" },
        },
    },
    razorfenKraul = {
        quests = {
            { 1144, "west", 352, 205, "take", "da Willix the Importer" },
            { 1144, "west", 352, 205, "work", "scorta Willix fino all'uscita" },
            { 1144, "east", 726, 562, "hand", "parla con Willix, arrivati all'uscita" },
            { 6522, "west", 220, 198, "take", "clicca lo Small Scroll, lasciato da Charlga" },
        },
    },
    razorfenDowns = {
        quests = {
            { 3523, "downs", 786, 112, "take", "da Belnistrasz, nella cella" },
            { 3523, "downs", 786, 112, "bring", "parla con Belnistrasz, nella cella" },
            { 3525, "downs", 786, 112, "take", "da Belnistrasz, nella cella" },
            { 3525, "downs", 478, 136, "work", "scorta Belnistrasz all'idolo e difendilo" },
            { 3525, "downs", 478, 136, "hand", "tocca il Belnistrasz's Brazier, all'idolo" },
        },
    },
    deadmines = {},
    shadowfangKeep = {
        quests = {
            { 1013, "tower", 95, 112, "work", "prendi The Book of Ur dallo scaffale" },
            { 1098, "ground", 215, 176, "work", "trova Deathstalker Adamant, nelle celle" },
            { 1098, "ground", 180, 142, "work", "trova Deathstalker Vincent, a terra nel cortile" },
            { 1098, "ground", 180, 142, "hand", "da Deathstalker Vincent, a terra nel cortile" },
        },
    },
    cityOfDalaran = {
        quests = {
            { 96987, "sewers", 27, 102, "take", "da Rexxie Copperclutch, vicino all'ingresso" },
            { 96987, "city", 408, 394, "work", "clicca il Dalaran Tome" },
            { 96987, "sewers", 27, 102, "hand", "da Rexxie Copperclutch, vicino all'ingresso" },
        },
    },
    ruinsOfLordaeron = {
        quests = { { 97288, "ruins", 592, 466, "take", "clicca l'Abominable Head, lasciata da The Baron" } },
    },
    excavationWetlands = {
        quests = {
            { 95664, "wetlands", 342, 446, "take", "clicca il Titan Relic, lasciato dal Relic Guardian" },
        },
    },
    hallOfThanes = {
        quests = {
            { 96395, "hall", 486, 550, "take", "dal Ghostly Attendant, nella prima sala", "Attendant" },
            { 96395, "hall", 510, 440, "work", "sconfiggi Faldrim Anvilmar" },
            { 96395, "hall", 486, 550, "hand", "dal Ghostly Attendant, nella prima sala", "Attendant" },
        },
    },
    ragefireChasm = {
        quests = {
            { 5722, "chasm", 622, 446, "bring", "clicca il corpo di Maur Grimtotem" },
            { 5724, "chasm", 622, 446, "take", "dal corpo di Maur Grimtotem" },
        },
    },
    stockade = {},
    scarletGraveyard = {
        quests = { { 1051, "graveyard", 725, 396, "take", "da Vorrel Sengutz, nella sala di Vishas" } },
    },
    scarletLibrary = {},
    scarletArmory = { doors = { { "armory", "Entrata", 7146 } } },
    scarletCathedral = { doors = { { "cathedral", "Entrata", 7146 } } },
}
for key, marks in pairs(others) do
    addon.DungeonMapMarks[key] = marks
end

-- What each way of a dungeon gives, leaves out (nothing without `skips`) and whom it
-- suits. The times are of groups that know the dungeon: sources in REFERENCES.md.
local function note(time, gives, skips, suits)
    return { time = time, gives = gives, skips = skips, suits = suits }
end
for key, routes in pairs({
    direMaulEast = {
        all = note(
            "circa 30 minuti",
            "La Crescent Key da Pusillin e tutti i boss dell'ala.",
            nil,
            "La prima volta, senza la chiave o con missioni da fare qui."
        ),
        jump = note(
            "circa 20 minuti",
            "Hydrospawn, Zevrim, Alzzin e i filoni di Rich Thorium in fondo.",
            "Pusillin con la Crescent Key, e Lethtendris.",
            "Se hai già la chiave e torni per il bottino. Si salta giù subito, a vita piena."
        ),
    },
    direMaulNorth = {
        tribute = note(
            "circa 35 minuti",
            "King Gordok, tre bonus dalle guardie e un baule con un premio per ogni boss lasciato vivo.",
            "Il bottino degli altri boss.",
            "Con un gruppo ordinato: si passa fra gli ogre con un travestimento."
        ),
        all = note(
            "circa 45 minuti",
            "Il bottino di ogni boss.",
            "I bonus delle guardie e quasi tutti i premi del baule.",
            "Se cerchi un pezzo di un boss o hai la missione di Knot."
        ),
    },
    blackrockDepths = {
        arena = note(
            "circa 25 minuti",
            "Gerstahn e il Ring of Law, con un boss dell'arena a caso.",
            "La Shadowforge Key, le guarnigioni, la taverna e l'imperatore.",
            "Con poco tempo o per il bottino dell'arena. Non serve la chiave."
        ),
        key = note(
            "circa 1 ora",
            "La Shadowforge Key, l'arena, Fineous, Incendius e Bael'Gar.",
            "Le guarnigioni, la taverna e l'imperatore.",
            "Se non hai ancora la chiave: dopo apre le scorciatoie. Serve la missione Dark Iron Legacy."
        ),
        emperor = note(
            "circa 1 ora",
            "Angerforge, Argelmach, Flamelash, The Seven, Magmus e l'imperatore.",
            "Le prigioni, l'arena, Fineous, Incendius e Bael'Gar.",
            "Per l'imperatore e la missione di Moira. La Shadowforge Key basta a uno di voi."
        ),
        all = note(
            "circa 2 ore",
            "La Shadowforge Key e tutti i boss, in un giro solo.",
            nil,
            "Con un gruppo affiatato e la serata libera."
        ),
    },
    maraudon = {
        orange = note(
            "circa 1 ora",
            "Noxxion, Razorlash, Celebras e i quattro boss in fondo.",
            "Lord Vyletongue.",
            "Se ti manca solo la Celebrian Rod o il bottino di questo lato."
        ),
        purple = note(
            "circa 1 ora",
            "Lord Vyletongue, Celebras e i quattro boss in fondo.",
            "Noxxion e Razorlash.",
            "Se ti manca solo il Celebrian Diamond o il bottino di questo lato."
        ),
        both = note(
            "circa 1 ora e mezza",
            "Tutti i boss e lo scettro, che poi porta subito al centro.",
            nil,
            "La prima volta: lo scettro accorcia tutti i giri dopo."
        ),
        scepter = note(
            "circa 35 minuti",
            "Gizlock, Landslide, Princess Theradras e Rotgrip.",
            "Noxxion, Razorlash, Vyletongue e Celebras.",
            "Se uno di voi ha lo scettro e tornate per la principessa."
        ),
    },
    stratholme = {
        living = note(
            "circa 40 minuti",
            "Timmy, Malor, Willey, Galford e Balnazzar.",
            "Tutta la parte dei non morti, con Baron Rivendare.",
            "Per il bottino di Balnazzar. Uno di voi deve avere la Scarlet Key."
        ),
        undead = note(
            "circa 35 minuti",
            "I tre ziggurat, Ramstein e Baron Rivendare.",
            "Tutta la parte dei viventi, con Balnazzar.",
            "Per Baron Rivendare. Serve la Key to the City, o un {ladro|Rogue} di livello 60."
        ),
        all = note(
            "circa 1 ora e 20",
            "Tutti i boss delle due parti.",
            nil,
            "Con missioni da una parte e dall'altra e la serata libera."
        ),
    },
    scholomance = {
        gandling = note(
            "circa 45 minuti",
            "Kirtonos se lo evocate, Rattlegore, i sei boss della cripta e Gandling.",
            "Jandice, Marduk, Vectus e Ras Frostwhisper.",
            "Per il bottino di Gandling e della cripta."
        ),
        all = note("circa 1 ora", "Tutti i boss.", nil, "Con missioni da fare qui, o per Jandice e Ras."),
    },
    zulfarrak = {
        chief = note(
            "circa 45 minuti",
            "Theka, Zum'rah, l'evento della piramide e Chief Ukorz.",
            "Antu'sul, Velratha e Gahz'rilla.",
            "Con poco tempo, o senza missioni sugli altri tre."
        ),
        all = note(
            "circa 1 ora",
            "Anche Antu'sul, Velratha e Gahz'rilla.",
            nil,
            "Con missioni da fare qui. Per Gahz'rilla uno di voi deve avere il Mallet of Zul'Farrak."
        ),
    },
    uldaman = {
        all = note(
            "circa 50 minuti",
            "Tutti gli otto boss, con il bastone per Ironaya.",
            nil,
            "La prima volta e con missioni da fare qui."
        ),
        back = note(
            "circa 35 minuti",
            "Da Obsidian Sentinel ad Archaedas.",
            "I nani, Revelosh e Ironaya.",
            "Se cerchi il bottino di Archaedas."
        ),
        annora = note(
            "circa 10 minuti",
            "Annora, che insegna {Incantamento|Enchanting}.",
            "Tutti i boss.",
            "Solo per chi ha {Incantamento|Enchanting} a 200 e il livello 35."
        ),
    },
    shapersTerrace = {
        nanaya = note(
            "circa 30 minuti",
            "I quattro boss dei cristalli, Venomridge e Nanaya.",
            "Titanosaur, Tor'Rel, la Matriarch, Thunderhoof e King Op.",
            "Per Nanaya e la missione dei cristalli."
        ),
        all = note(
            "circa 40 minuti",
            "Tutti i boss del cratere.",
            nil,
            "La prima volta, o per il bottino dei dinosauri."
        ),
    },
    hyjalSummit = {
        north = note(
            nil,
            "Tutti i boss, cominciando da Gloomlurker, Gharalis e Kathris.",
            nil,
            "È l'ordine che consigliamo la prima volta."
        ),
        east = note(
            nil,
            "Tutti i boss, cominciando da Decay, Battalion e Sylvestris.",
            nil,
            "Se volete subito il bottino dell'ala est."
        ),
        south = note(
            nil,
            "Tutti i boss, cominciando da Anara, Minderel e Stillwind.",
            nil,
            "Se volete subito il bottino dell'ala sud."
        ),
        last = note(
            nil,
            "Council of Thorns, Nythus e The Wild King.",
            "Le tre ali.",
            "Solo se le tre ali sono già finite questa settimana."
        ),
    },
    barrowDeeps = {
        north = note(
            nil,
            "I primi cinque boss, da Well of Sorrow a Tangleclaw.",
            "Gli ultimi quattro, nella prigione.",
            "Se entrate da Winterspring o da Hyjal."
        ),
        south = note(
            nil,
            "I primi cinque boss, da Tangleclaw a Well of Sorrow.",
            "Gli ultimi quattro, nella prigione.",
            "Se entrate da Blackmaw Hold."
        ),
        prison = note(
            nil,
            "Gli ultimi quattro boss, fino a Umbrinoth.",
            "I primi cinque.",
            "Se uno di voi ha già la Brooch of the Wardens."
        ),
    },
    blackmawHold = {
        all = note(
            "circa 45 minuti",
            "Tutti i sette boss, prima fuori e poi nel forte.",
            nil,
            "La prima volta e con missioni da fare qui."
        ),
        varrox = note(
            "circa 20 minuti",
            "Behemoth e Varrox.",
            "Gli altri cinque boss.",
            "Per la testa di Varrox. Serve una caduta lenta per tutti."
        ),
    },
    kroldokStronghold = {
        all = note(
            "circa 45 minuti",
            "Tutti i boss, dalla cava a Overlord Mugg.",
            nil,
            "La prima volta e con missioni da fare qui."
        ),
        key = note(
            "circa 25 minuti",
            "Zarmok, Mugg e, se volete, Kroog.",
            "Nar'gurk, Toof e il ponte.",
            "Per Mugg. Serve la Krol'dok Compound Key, o un {ladro|Rogue} di livello 51."
        ),
    },
}) do
    addon.DungeonMapMarks[key].routes = routes
end
