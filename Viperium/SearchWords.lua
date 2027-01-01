local _, addon = ...
-- The words players use for a place of the addon that its name does not carry:
-- how the dungeons are written in chat, what a page is for, the same thing in
-- the other language. Small letters, no accents; "-" counts as a space.
-- SearchIndex reads them once, when the search opens. A dungeon, a profession
-- or a page that is not here is still found by its name.
addon.SearchWords = {
    -- By key of DungeonData. A word of more than one dungeon finds them all.
    dungeons = {
        alcazPrison = { "alcaz" },
        barrowDeeps = { "barrow" },
        blackfathomDeeps = { "bfd" },
        blackrockDepths = { "brd", "blackrock" },
        cityOfDalaran = { "dalaran" },
        deadmines = { "vc", "dm", "van cleef" },
        direMaulEast = { "dm", "dm east", "dme", "dire maul" },
        direMaulNorth = { "dm", "dm north", "dmn", "dire maul" },
        direMaulWest = { "dm", "dm west", "dmw", "dire maul" },
        drownedCity = { "drowned" },
        gnomeregan = { "gnomer" },
        hallOfThanes = { "thanes" },
        hyjalSummit = { "hyjal" },
        kroldokStronghold = { "kroldok" },
        lowerBlackrockSpire = { "lbrs", "blackrock", "blackrock spire" },
        maraudon = { "mara" },
        onyxiasLair = { "ony" },
        ragefireChasm = { "rfc" },
        razorfenDowns = { "rfd" },
        razorfenKraul = { "rfk" },
        ruinsOfLordaeron = { "lordaeron" },
        scarletArmory = { "sm", "sm arm", "scarlet monastery" },
        scarletCathedral = { "sm", "sm cath", "scarlet monastery" },
        scarletGraveyard = { "sm", "sm gy", "scarlet monastery" },
        scarletLibrary = { "sm", "sm lib", "scarlet monastery" },
        scholomance = { "scholo" },
        shadowfangKeep = { "sfk" },
        shapersTerrace = { "shapers" },
        stratholme = { "strat" },
        sunkenTemple = { "st" },
        uldaman = { "ulda" },
        upperBlackrockSpire = { "ubrs", "blackrock", "blackrock spire" },
        wailingCaverns = { "wc" },
        zulfarrak = { "zf" },
    },
    -- By id of the profession, in both languages.
    professions = {
        [129] = { "primo soccorso", "first aid", "bende" },
        [164] = { "forgiatura", "blacksmithing", "fabbro" },
        [165] = { "conciatura", "leatherworking", "cuoio", "conciatore" },
        [171] = { "alchimia", "alchemy", "alchimista" },
        [182] = { "erbalismo", "herbalism", "erbe", "erborista" },
        [185] = { "cucina", "cooking", "cuoco" },
        [186] = { "estrazione", "mining", "miniera", "minatore" },
        [197] = { "sartoria", "tailoring", "sarto" },
        [202] = { "ingegneria", "engineering", "ingegnere" },
        [333] = { "incantamento", "enchanting", "incantatore" },
        [356] = { "pesca", "fishing", "pescatore" },
        [393] = { "scuoiatura", "skinning" },
    },
    -- Of the chapter "Specializzazione" of a profession.
    specialization = { "specializzazione", "specializzazioni", "specialization" },
    -- By id of the class: they open the guide of the player's own one.
    classes = {
        [1] = { "guerriero", "warrior" },
        [2] = { "paladino", "paladin" },
        [3] = { "cacciatore", "hunter" },
        [4] = { "ladro", "rogue" },
        [5] = { "sacerdote", "priest" },
        [7] = { "sciamano", "shaman" },
        [8] = { "mago", "mage" },
        [9] = { "stregone", "warlock" },
        [11] = { "druido", "druid" },
    },
    -- `pages` are names of tabs (Shell.groups): the first one open to the
    -- player. `section` is a chapter of the class guide; `place` a spot inside
    -- a page, when there is one now.
    places = {
        { pages = { "classGuide" }, section = "talents", words = { "talenti", "talents", "spec" } },
        { pages = { "classGuide" }, section = "rotation", words = { "rotazione", "rotation", "abilita" } },
        {
            pages = { "classGuide" },
            section = "gear",
            words = { "consumabili", "pozioni", "statistiche", "stat" },
        },
        { pages = { "classGuide" }, words = { "guida", "guide", "classe", "build" } },
        { pages = { "classGuide#pvp" }, words = { "pvp", "bg", "battleground", "campi di battaglia" } },
        { pages = { "bisRoad" }, words = { "bis", "pre-raid", "preraid", "set" } },
        {
            pages = { "upgrades" },
            words = { "gear", "equip", "pezzi", "migliorie", "upgrade", "borsa", "borse", "bag" },
        },
        { pages = { "recipeExchange" }, words = { "ricetta", "recipe", "pattern", "schema" } },
        -- Esperienza ends at the last level.
        {
            pages = { "rewardExperience", "classGuide#quests", "dungeonLoot" },
            words = { "quest", "missione", "missioni" },
        },
        { pages = { "rewardExperience", "bisRoad" }, words = { "livellare", "exp", "xp", "zona" } },
        {
            pages = { "dungeonLoot" },
            words = { "boss", "bottino", "loot", "mappa", "mappe", "istanza" },
        },
        { pages = { "rewardAccess" }, words = { "accesso", "attunement", "chiave", "chiavi", "key" } },
        { pages = { "reputations" }, words = { "rep", "reputazione", "fazione", "fazioni" } },
        { pages = { "groups" }, words = { "gruppo", "gruppi", "party", "lfg", "compagni" } },
        { pages = { "groups#help" }, words = { "aiuto", "aiutare", "help" } },
        { pages = { "crafting" }, words = { "ordine", "ordinare", "craft", "artigianato" } },
        { pages = { "goals" }, words = { "raid" } },
        { pages = { "goals" }, place = "reserves", words = { "soft reserve", "reserve", "sr" } },
        { pages = { "calendar" }, words = { "evento", "eventi", "serata" } },
        {
            pages = { "calendar" },
            place = "lootRecord",
            words = { "registro del bottino", "registro bottino", "master loot" },
        },
        { pages = { "worldEvents", "calendar" }, words = { "festa", "feste" } },
        { pages = { "competitions" }, words = { "gara" } },
        { pages = { "tournaments" }, words = { "torneo" } },
        { pages = { "members" }, words = { "gilda" } },
        { pages = { "collection" }, words = { "cavalcatura", "mount", "pet" } },
        { pages = { "treasury" }, words = { "punti", "premi", "bottega" } },
        {
            pages = { "options" },
            words = {
                "opzioni",
                "impostazioni",
                "finestra",
                "scala",
                "dimensione",
                "minimappa",
                "tasto",
                "freccia",
                "guidami",
                -- What Guidami in a dungeon was called up to 3.153.0.
                "seguimi",
            },
        },
        { pages = { "notificationSettings" }, words = { "avviso" } },
        { pages = { "sounds" }, words = { "suono", "audio", "muto", "silenzio", "volume" } },
        { pages = { "options" }, place = "news", words = { "novita", "versione", "aggiornamento" } },
    },
}
