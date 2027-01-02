-- Fixture guild for the offline preview (tests/preview.lua): an authorized
-- administrator, about fifteen online members of several classes and the
-- shared records the pages show.
local Fixtures = {}

local members = {
    { "Aurelia Sforza", 2, 2, 60, 1, "Orgrimmar" },
    { "Bruno Malatesta", 3, 1, 58, 1, "Un'Goro Crater" },
    { "Caterina Orsini", 3, 8, 60, 1, "Blackrock Depths" },
    { "Dante Colonna", 4, 4, 52, 1, "Tanaris" },
    { "Elena Farnese", 4, 5, 60, 1, "Eastern Plaguelands" },
    { "Filippo Gonzaga", 5, 3, 47, 1, "Feralas" },
    { "Giulia Estense", 5, 9, 60, 1, "Blackrock Depths" },
    { "Ippolito Medici", 5, 11, 44, 2 },
    { "Lucrezia Borgia", 5, 7, 60, 1, "Orgrimmar" },
    { "Marco Polo", 5, 1, 39, 1, "Dustwallow Marsh" },
    { "Niccolo Doria", 6, 8, 31, 1, "Desolace" },
    { "Ottavia Savelli", 6, 2, 27, 1, "The Barrens" },
    { "Pietro Aretino", 6, 4, 60, 1, "Winterspring" },
    { "Renata Valois", 6, 5, 55, 1, "Un'Goro Crater" },
    { "Silvio Pellico", 6, 3, 60, 4, "Stranglethorn Vale" },
    { "Tommaso Campanella", 6, 9, 22, 3 },
    { "Ugo Foscolo", 6, 1, 18, 3 },
    { "Vittoria Colonna", 6, 11, 60, 3 },
}

function Fixtures.prepare(world, player, env, addon)
    player.presence, player.zone = 1, "Un'Goro Crater"
    player.classID, player.raceID, player.level = 1, 1, 58
    player.professionSlots = { [1] = 4, [4] = 9 }
    player.professions = {
        [4] = { id = 165, name = "Conciatura", rank = 205, maximum = 225 },
        [9] = { id = 393, name = "Scuoiatura", rank = 277, maximum = 300 },
    }
    player.equipment = {
        HeadSlot = { id = 10, link = "|cff1eff00|Hitem:10::::::::60:::::::::|h[Elmo del Vespro]|h|r" },
        ShoulderSlot = {
            id = 11,
            link = "|cff0070dd|Hitem:11::::::::60:::::::::|h[Spallacci di Gilneas]|h|r",
        },
        ChestSlot = { id = 12, link = "|cff1eff00|Hitem:12::::::::60:::::::::|h[Corsetto della Vipera]|h|r" },
    }
    player.talentGroup, player.combatRole = 1, "DAMAGER"
    player.talentConfigs = { { nodeIDs = {}, nodes = {} } }
    for _, row in ipairs(members) do
        local member = world:player(row[1], row[2])
        member.classID, member.level, member.presence, member.zone = row[3], row[4], row[5], row[6]
        member.raceID = 1
        if row[5] == 3 then
            member.lastOnlineYear, member.lastOnlineDay = 0, 2
        end
    end
    Fixtures.items(env, addon)
    Fixtures.bags(env)
    Fixtures.worldApi(env, player.level)
    env.UnitLevel = function()
        return player.level
    end
    env.UnitFactionGroup = function()
        return "Horde"
    end
    -- Three reputations under way; the others are still to discover.
    local standings = {
        [576] = { "Timbermaw Hold", 4, 0, 3000, 1850 },
        [529] = { "Argent Dawn", 5, 3000, 9000, 7400 },
        [577] = { "Everlook", 6, 9000, 21000, 9900 },
    }
    env.C_Reputation = {
        GetNumFactions = function()
            return 0
        end,
        GetFactionDataByID = function(id)
            local row = standings[id]
            return row
                and {
                    factionID = id,
                    name = row[1],
                    reaction = row[2],
                    currentReactionThreshold = row[3],
                    nextReactionThreshold = row[4],
                    currentStanding = row[5],
                }
        end,
    }
    env.UnitXP = function()
        return 41200
    end
    env.UnitXPMax = function()
        return 58700
    end
    env.UnitClass = function()
        return "Guerriero", "WARRIOR", 1
    end
    env.GetMoney = function()
        return 1234567
    end
    return { world = world, player = player, env = env, addon = addon }
end

-- A deterministic item catalogue: every item ID answers with plausible
-- client data, so the upgrade reader and the loot pages finish loading.
local slots = {
    "INVTYPE_HEAD",
    "INVTYPE_SHOULDER",
    "INVTYPE_CHEST",
    "INVTYPE_WAIST",
    "INVTYPE_LEGS",
    "INVTYPE_FEET",
    "INVTYPE_WRIST",
    "INVTYPE_HAND",
    "INVTYPE_CLOAK",
    "INVTYPE_FINGER",
    "INVTYPE_NECK",
    "INVTYPE_WEAPON",
    "INVTYPE_2HWEAPON",
    "INVTYPE_SHIELD",
}
local names = {
    "Elmo",
    "Spallacci",
    "Corsetto",
    "Cintura",
    "Gambali",
    "Stivali",
    "Bracciali",
    "Guanti",
    "Mantello",
    "Anello",
    "Collana",
    "Spada",
    "Spadone",
    "Scudo",
}
local suffixes = { "della Vipera", "del Vespro", "di Gilneas", "dell'Orso", "del Falco", "di Lordaeron" }

-- Maraudon loot as the client names it, for the Bottini page: name, inventory
-- type, class, subclass, subclass caption, quality.
local special = {
    [211527] = { "Cozy Sleeping Bag", nil, 15, 0, nil, 2 },
    [280612] = { "Night Watchman's Torch", nil, 15, 0, nil, 1 },
    [277260] = { "Researcher's Night Light", "INVTYPE_HOLDABLE", 4, 0, nil, 3 },
    [221498] = { "Old Toolbox", "INVTYPE_BAG", 1, 0, nil, 1 },
    [279450] = { "Fractured Insignia", nil, 1, 40, nil, 2 },
    [279471] = { "Alcaz Operative Insignia", nil, 1, 40, nil, 3 },
    [11324] = { "Explorer's Knapsack", "INVTYPE_BAG", 1, 0, nil, 2 },
    [277332] = { "Medium Mechanic's Satchel", "INVTYPE_BAG", 1, 0, nil, 1 },
    [280456] = { "Pet Weevil", nil, 15, 2, nil, 1 },
    [2820] = { "Nifty Stopwatch", "INVTYPE_TRINKET", 4, 0, nil, 2 },
    [12264] = { "Worg Carrier", nil, 15, 2, nil, 1 },
    [276891] = { "Spidersilk Pouch", "INVTYPE_BAG", 1, 0, nil, 2 },
}
-- What the class guide advises to carry.
local consumables = {
    [13452] = { "Elixir of the Mongoose", "", 0, 0, "Consumabile", 1 },
    [12643] = { "Dense Weightstone", "", 0, 0, "Consumabile", 1 },
    [13444] = { "Major Mana Potion", "", 0, 0, "Consumabile", 1 },
    [12662] = { "Demonic Rune", "", 0, 0, "Consumabile", 2 },
    [8345] = { "Wolfshead Helm", "INVTYPE_HEAD", 4, 2, "Cuoio", 3 },
    [274444] = { "Greater Insignia of the Horde", "INVTYPE_TRINKET", 0, 0, "Varie", 3 },
    [7676] = { "Thistle Tea", "", 0, 0, "Consumabile", 1 },
    [13446] = { "Major Healing Potion", "", 0, 0, "Consumabile", 1 },
    [5634] = { "Free Action Potion", "", 0, 0, "Consumabile", 1 },
    [14530] = { "Heavy Runecloth Bandage", "", 0, 0, "Consumabile", 1 },
    [2459] = { "Swiftness Potion", "", 0, 0, "Consumabile", 1 },
    [3776] = { "Crippling Poison II", "", 0, 0, "Consumabile", 1 },
    [6373] = { "Elixir of Fire Power", "", 0, 0, "Consumabile", 1 },
    [6947] = { "Instant Poison", "", 0, 0, "Consumabile", 1 },
    [8410] = { "R.O.I.D.S.", "", 0, 0, "Consumabile", 1 },
    [8928] = { "Instant Poison VI", "", 0, 0, "Consumabile", 1 },
    [9187] = { "Elixir of Greater Agility", "", 0, 0, "Consumabile", 1 },
    [9206] = { "Elixir of Greater Strength", "", 0, 0, "Consumabile", 1 },
    [9264] = { "Elixir of Shadow Power", "", 0, 0, "Consumabile", 1 },
    [12404] = { "Dense Sharpening Stone", "", 0, 0, "Consumabile", 1 },
    [13442] = { "Mighty Rage Potion", "", 0, 0, "Consumabile", 1 },
    [13454] = { "Greater Arcane Elixir", "", 0, 0, "Consumabile", 1 },
    [13455] = { "Greater Stoneshield Potion", "", 0, 0, "Consumabile", 1 },
    [13459] = { "Greater Shadow Protection Potion", "", 0, 0, "Consumabile", 1 },
    [13511] = { "Flask of Distilled Wisdom", "", 0, 0, "Consumabile", 1 },
    [13512] = { "Flask of Supreme Power", "", 0, 0, "Consumabile", 1 },
    [15993] = { "Thorium Grenade", "", 0, 0, "Consumabile", 1 },
    [17708] = { "Elixir of Frost Power", "", 0, 0, "Consumabile", 1 },
    [20747] = { "Lesser Mana Oil", "", 0, 0, "Consumabile", 1 },
    [20750] = { "Wizard Oil", "", 0, 0, "Consumabile", 1 },
    [20844] = { "Deadly Poison V", "", 0, 0, "Consumabile", 1 },
}
-- Pieces of the pre-raid list of Fury, for Percorso BIS and Equipaggiamento.
local preRaid = {
    [12640] = { "Lionheart Helm", "INVTYPE_HEAD", 4, 4, "Piastre", 4 },
    [252484] = { "Timbermaw Tunic", "INVTYPE_CHEST", 4, 2, "Cuoio", 4 },
    [272408] = { "Cutthroat's Signet", "INVTYPE_FINGER", 4, 0, "Varie", 3 },
    [22321] = { "Heart of Wyrmthalak", "INVTYPE_TRINKET", 4, 0, "Varie", 3 },
    [22384] = { "Persuader", "INVTYPE_WEAPON", 2, 4, "Mazze a una mano", 4 },
    [871] = { "Flurry Axe", "INVTYPE_WEAPON", 2, 0, "Asce a una mano", 4 },
}
local maraudon = {
    [17707] = { "Gemshard Heart", "INVTYPE_NECK", 4, 0, "Varie", 3 },
    [17710] = { "Charstone Dirk", "INVTYPE_WEAPONMAINHAND", 2, 15, "Pugnali", 3 },
    [17711] = { "Elemental Rockridge Leggings", "INVTYPE_LEGS", 4, 4, "Piastre", 3 },
    [17713] = { "Blackstone Ring", "INVTYPE_FINGER", 4, 0, "Varie", 3 },
    [17714] = { "Bracers of the Stone Princess", "INVTYPE_WRIST", 4, 3, "Maglia", 3 },
    [17715] = { "Eye of Theradras", "INVTYPE_HEAD", 4, 1, "Stoffa", 3 },
    [17717] = { "Megashot Rifle", "INVTYPE_RANGEDRIGHT", 2, 3, "Armi da fuoco", 3 },
    [17718] = { "Gizlock's Hypertech Buckler", "INVTYPE_SHIELD", 4, 6, "Scudi", 3 },
    [17719] = { "Inventor's Focal Sword", "INVTYPE_WEAPON", 2, 7, "Spade a una mano", 3 },
    [17728] = { "Albino Crocscale Boots", "INVTYPE_FEET", 4, 2, "Cuoio", 3 },
    [17730] = { "Gatorbite Axe", "INVTYPE_2HWEAPON", 2, 1, "Asce a due mani", 3 },
    [17732] = { "Rotgrip Mantle", "INVTYPE_SHOULDER", 4, 1, "Stoffa", 3 },
    [17734] = { "Helm of the Mountain", "INVTYPE_HEAD", 4, 4, "Piastre", 3 },
    [17736] = { "Rockgrip Gauntlets", "INVTYPE_HAND", 4, 3, "Maglia", 3 },
    [17737] = { "Cloud Stone", "INVTYPE_HOLDABLE", 4, 0, "Varie", 3 },
    [17738] = { "Claw of Celebras", "INVTYPE_WEAPONOFFHAND", 2, 13, "Armi da pugno", 3 },
    [17739] = { "Grovekeeper's Drape", "INVTYPE_CLOAK", 4, 0, "Varie", 3 },
    [17740] = { "Soothsayer's Headdress", "INVTYPE_HEAD", 4, 2, "Cuoio", 3 },
    [17741] = { "Nature's Embrace", "INVTYPE_CHEST", 4, 1, "Stoffa", 3 },
    [17742] = { "Fungus Shroud Armor", "INVTYPE_CHEST", 4, 2, "Cuoio", 3 },
    [17744] = { "Heart of Noxxion", "INVTYPE_TRINKET", 4, 0, "Varie", 3 },
    [17745] = { "Noxious Shooter", "INVTYPE_RANGEDRIGHT", 2, 19, "Bacchette", 3 },
    [17746] = { "Noxxion's Shackles", "INVTYPE_WRIST", 4, 4, "Piastre", 3 },
    [17748] = { "Vinerot Sandals", "INVTYPE_FEET", 4, 1, "Stoffa", 3 },
    [17749] = { "Phytoskin Spaulders", "INVTYPE_SHOULDER", 4, 2, "Cuoio", 3 },
    [17750] = { "Chloromesh Girdle", "INVTYPE_WAIST", 4, 1, "Stoffa", 3 },
    [17751] = { "Brusslehide Leggings", "INVTYPE_LEGS", 4, 2, "Cuoio", 3 },
    [17752] = { "Satyr's Lash", "INVTYPE_WEAPON", 2, 15, "Pugnali", 3 },
    [17754] = { "Infernal Trickster Leggings", "INVTYPE_LEGS", 4, 3, "Maglia", 3 },
    [17755] = { "Satyrmane Sash", "INVTYPE_WAIST", 4, 1, "Stoffa", 3 },
    [17766] = { "Princess Theradras' Scepter", "INVTYPE_2HWEAPON", 2, 5, "Mazze a due mani", 3 },
    [17767] = { "Bloomsprout Headpiece", "INVTYPE_HEAD", 4, 3, "Maglia", 3 },
    [17780] = { "Blade of Eternal Darkness", "INVTYPE_WEAPONMAINHAND", 2, 15, "Pugnali", 4 },
    [17943] = { "Fist of Stone", "INVTYPE_WEAPONMAINHAND", 2, 4, "Mazze a una mano", 3 },
    [251403] = { "Plans: Officer's Gloves", "", 9, 4, "Forgiatura", 3 },
    [251404] = { "Plans: Sentinel's Gloves", "", 9, 4, "Forgiatura", 3 },
    [251405] = { "Plans: Warder's Gloves", "", 9, 4, "Forgiatura", 3 },
    [251407] = { "Plans: Justicar's Gloves", "", 9, 4, "Forgiatura", 3 },
    [252867] = { "Pattern: Prowler's Leather Gauntlets", "", 9, 1, "Conciatura", 3 },
    [252868] = { "Pattern: Skulker's Leather Gauntlets", "", 9, 1, "Conciatura", 3 },
    [252869] = { "Pattern: Warden's Leather Gauntlets", "", 9, 1, "Conciatura", 3 },
    [252871] = { "Pattern: Mender's Leather Gauntlets", "", 9, 1, "Conciatura", 3 },
    [252918] = { "Pattern: Stalker's Mail Gauntlets", "", 9, 1, "Conciatura", 3 },
    [252919] = { "Pattern: Skycaller's Mail Gauntlets", "", 9, 1, "Conciatura", 3 },
    [252920] = { "Pattern: Skirmisher's Mail Gauntlets", "", 9, 1, "Conciatura", 3 },
    [254096] = { "Pattern: Gilded Gloves", "", 9, 2, "Sartoria", 3 },
    [254098] = { "Pattern: Frothing Gloves", "", 9, 2, "Sartoria", 3 },
    [254100] = { "Pattern: Fiery Gloves", "", 9, 2, "Sartoria", 3 },
    [254102] = { "Pattern: Black Gloves", "", 9, 2, "Sartoria", 3 },
    [254106] = { "Pattern: Radiant Gloves", "", 9, 2, "Sartoria", 3 },
    [275864] = { "Putridus Wall", "INVTYPE_SHIELD", 4, 6, "Scudi", 3 },
}

-- The Defilers' rewards, for the Ricompense page of Reputazioni.
local defilers = {
    [17348] = { "Major Healing Draught", "", 0, 0, "Consumabili", 1 },
    [17349] = { "Superior Healing Draught", "", 0, 0, "Consumabili", 1 },
    [17351] = { "Major Mana Draught", "", 0, 0, "Consumabili", 1 },
    [17352] = { "Superior Mana Draught", "", 0, 0, "Consumabili", 1 },
    [20068] = { "Deathguard's Cloak", "INVTYPE_CLOAK", 4, 1, "Stoffa", 4 },
    [20072] = { "Defiler's Talisman", "INVTYPE_TRINKET", 4, 0, "Varie", 3 },
    [20131] = { "Battle Tabard of the Defilers", "INVTYPE_TABARD", 4, 0, "Varie", 1 },
    [20150] = { "Defiler's Chain Girdle", "INVTYPE_WAIST", 4, 3, "Maglia", 3 },
    [20151] = { "Defiler's Chain Girdle", "INVTYPE_WAIST", 4, 3, "Maglia", 3 },
    [20152] = { "Defiler's Chain Girdle", "INVTYPE_WAIST", 4, 3, "Maglia", 3 },
    [20153] = { "Defiler's Chain Girdle", "INVTYPE_WAIST", 4, 3, "Maglia", 3 },
    [20154] = { "Defiler's Chain Greaves", "INVTYPE_FEET", 4, 3, "Maglia", 3 },
    [20155] = { "Defiler's Chain Greaves", "INVTYPE_FEET", 4, 3, "Maglia", 3 },
    [20156] = { "Defiler's Chain Greaves", "INVTYPE_FEET", 4, 3, "Maglia", 3 },
    [20157] = { "Defiler's Chain Greaves", "INVTYPE_FEET", 4, 3, "Maglia", 3 },
    [20158] = { "Defiler's Chain Pauldrons", "INVTYPE_SHOULDER", 4, 3, "Maglia", 4 },
    [20159] = { "Defiler's Cloth Boots", "INVTYPE_FEET", 4, 1, "Stoffa", 3 },
    [20160] = { "Defiler's Cloth Boots", "INVTYPE_FEET", 4, 1, "Stoffa", 3 },
    [20161] = { "Defiler's Cloth Boots", "INVTYPE_FEET", 4, 1, "Stoffa", 3 },
    [20162] = { "Defiler's Cloth Boots", "INVTYPE_FEET", 4, 1, "Stoffa", 3 },
    [20163] = { "Defiler's Cloth Girdle", "INVTYPE_WAIST", 4, 1, "Stoffa", 3 },
    [20164] = { "Defiler's Cloth Girdle", "INVTYPE_WAIST", 4, 1, "Stoffa", 3 },
    [20165] = { "Defiler's Cloth Girdle", "INVTYPE_WAIST", 4, 1, "Stoffa", 3 },
    [20166] = { "Defiler's Cloth Girdle", "INVTYPE_WAIST", 4, 1, "Stoffa", 3 },
    [20167] = { "Defiler's Lizardhide Boots", "INVTYPE_FEET", 4, 2, "Cuoio", 3 },
    [20168] = { "Defiler's Lizardhide Boots", "INVTYPE_FEET", 4, 2, "Cuoio", 3 },
    [20169] = { "Defiler's Lizardhide Boots", "INVTYPE_FEET", 4, 2, "Cuoio", 3 },
    [20170] = { "Defiler's Lizardhide Boots", "INVTYPE_FEET", 4, 2, "Cuoio", 3 },
    [20171] = { "Defiler's Lizardhide Girdle", "INVTYPE_WAIST", 4, 2, "Cuoio", 3 },
    [20172] = { "Defiler's Lizardhide Girdle", "INVTYPE_WAIST", 4, 2, "Cuoio", 3 },
    [20173] = { "Defiler's Lizardhide Girdle", "INVTYPE_WAIST", 4, 2, "Cuoio", 3 },
    [20174] = { "Defiler's Lizardhide Girdle", "INVTYPE_WAIST", 4, 2, "Cuoio", 3 },
    [20175] = { "Defiler's Lizardhide Shoulders", "INVTYPE_SHOULDER", 4, 2, "Cuoio", 4 },
    [20176] = { "Defiler's Epaulets", "INVTYPE_SHOULDER", 4, 1, "Stoffa", 4 },
    [20186] = { "Defiler's Leather Boots", "INVTYPE_FEET", 4, 2, "Cuoio", 3 },
    [20187] = { "Defiler's Leather Boots", "INVTYPE_FEET", 4, 2, "Cuoio", 3 },
    [20188] = { "Defiler's Leather Boots", "INVTYPE_FEET", 4, 2, "Cuoio", 3 },
    [20189] = { "Defiler's Leather Boots", "INVTYPE_FEET", 4, 2, "Cuoio", 3 },
    [20190] = { "Defiler's Leather Girdle", "INVTYPE_WAIST", 4, 2, "Cuoio", 3 },
    [20191] = { "Defiler's Leather Girdle", "INVTYPE_WAIST", 4, 2, "Cuoio", 3 },
    [20192] = { "Defiler's Leather Girdle", "INVTYPE_WAIST", 4, 2, "Cuoio", 3 },
    [20193] = { "Defiler's Leather Girdle", "INVTYPE_WAIST", 4, 2, "Cuoio", 3 },
    [20194] = { "Defiler's Leather Shoulders", "INVTYPE_SHOULDER", 4, 2, "Cuoio", 4 },
    [20195] = { "Defiler's Mail Girdle", "INVTYPE_WAIST", 4, 3, "Maglia", 3 },
    [20196] = { "Defiler's Mail Girdle", "INVTYPE_WAIST", 4, 3, "Maglia", 3 },
    [20197] = { "Defiler's Mail Girdle", "INVTYPE_WAIST", 4, 3, "Maglia", 3 },
    [20198] = { "Defiler's Mail Girdle", "INVTYPE_WAIST", 4, 3, "Maglia", 3 },
    [20199] = { "Defiler's Mail Greaves", "INVTYPE_FEET", 4, 3, "Maglia", 3 },
    [20200] = { "Defiler's Mail Greaves", "INVTYPE_FEET", 4, 3, "Maglia", 3 },
    [20201] = { "Defiler's Mail Greaves", "INVTYPE_FEET", 4, 3, "Maglia", 3 },
    [20202] = { "Defiler's Mail Greaves", "INVTYPE_FEET", 4, 3, "Maglia", 3 },
    [20203] = { "Defiler's Mail Pauldrons", "INVTYPE_SHOULDER", 4, 3, "Maglia", 4 },
    [20204] = { "Defiler's Plate Girdle", "INVTYPE_WAIST", 4, 4, "Piastre", 3 },
    [20205] = { "Defiler's Plate Girdle", "INVTYPE_WAIST", 4, 4, "Piastre", 3 },
    [20206] = { "Defiler's Plate Girdle", "INVTYPE_WAIST", 4, 4, "Piastre", 3 },
    [20207] = { "Defiler's Plate Girdle", "INVTYPE_WAIST", 4, 4, "Piastre", 3 },
    [20208] = { "Defiler's Plate Greaves", "INVTYPE_FEET", 4, 4, "Piastre", 3 },
    [20209] = { "Defiler's Plate Greaves", "INVTYPE_FEET", 4, 4, "Piastre", 3 },
    [20210] = { "Defiler's Plate Greaves", "INVTYPE_FEET", 4, 4, "Piastre", 3 },
    [20211] = { "Defiler's Plate Greaves", "INVTYPE_FEET", 4, 4, "Piastre", 3 },
    [20212] = { "Defiler's Plate Spaulders", "INVTYPE_SHOULDER", 4, 4, "Piastre", 4 },
    [20214] = { "Mindfang", "INVTYPE_WEAPONMAINHAND", 2, 15, "Pugnali", 4 },
    [20220] = { "Ironbark Staff", "INVTYPE_2HWEAPON", 2, 10, "Bastoni", 4 },
    [20222] = { "Defiler's Enriched Ration", "", 0, 0, "Consumabili", 1 },
    [20223] = { "Defiler's Field Ration", "", 0, 0, "Consumabili", 1 },
    [20224] = { "Defiler's Iron Ration", "", 0, 0, "Consumabili", 1 },
    [20232] = { "Defiler's Mageweave Bandage", "", 0, 0, "Consumabili", 1 },
    [20234] = { "Defiler's Runecloth Bandage", "", 0, 0, "Consumabili", 1 },
    [20235] = { "Defiler's Silk Bandage", "", 0, 0, "Consumabili", 1 },
    [21115] = { "Defiler's Talisman", "INVTYPE_TRINKET", 4, 0, "Varie", 3 },
    [21116] = { "Defiler's Talisman", "INVTYPE_TRINKET", 4, 0, "Varie", 3 },
    [21120] = { "Defiler's Talisman", "INVTYPE_TRINKET", 4, 0, "Varie", 3 },
}

-- Catches of Thunder Bluff and The Barrens.
local fish = {
    [118] = { "Minor Healing Potion", "", 0, 0, "Pesca", 1 },
    [858] = { "Lesser Healing Potion", "", 0, 0, "Pesca", 1 },
    [2455] = { "Minor Mana Potion", "", 0, 0, "Pesca", 1 },
    [3385] = { "Lesser Mana Potion", "", 0, 0, "Pesca", 1 },
    [6289] = { "Raw Longjaw Mud Snapper", "", 0, 0, "Pesca", 1 },
    [6291] = { "Raw Brilliant Smallfish", "", 0, 0, "Pesca", 1 },
    [6292] = { "10 Pound Mud Snapper", "", 0, 0, "Pesca", 1 },
    [6294] = { "12 Pound Mud Snapper", "", 0, 0, "Pesca", 1 },
    [6295] = { "15 Pound Mud Snapper", "", 0, 0, "Pesca", 1 },
    [6303] = { "Raw Slitherskin Mackerel", "", 0, 0, "Pesca", 1 },
    [6308] = { "Raw Bristle Whisker Catfish", "", 0, 0, "Pesca", 1 },
    [6309] = { "17 Pound Catfish", "", 0, 0, "Pesca", 1 },
    [6310] = { "19 Pound Catfish", "", 0, 0, "Pesca", 1 },
    [6311] = { "22 Pound Catfish", "", 0, 0, "Pesca", 1 },
    [6358] = { "Oily Blackmouth", "", 0, 0, "Pesca", 1 },
    [6359] = { "Firefin Snapper", "", 0, 0, "Pesca", 1 },
    [6361] = { "Raw Rainbow Fin Albacore", "", 0, 0, "Pesca", 1 },
    [6455] = { "Old Wagonwheel", "", 0, 0, "Pesca", 0 },
    [6456] = { "Acidic Slime", "", 0, 0, "Pesca", 0 },
    [6457] = { "Rusted Engine Parts", "", 0, 0, "Pesca", 0 },
    [6458] = { "Oil Covered Fish", "", 0, 0, "Pesca", 1 },
    [6522] = { "Deviate Fish", "", 0, 0, "Pesca", 1 },
    [6643] = { "Bloated Smallfish", "", 0, 0, "Pesca", 1 },
    [6645] = { "Bloated Mud Snapper", "", 0, 0, "Pesca", 1 },
    [6647] = { "Bloated Catfish", "", 0, 0, "Pesca", 1 },
    [8350] = { "The 1 Ring", "", 0, 0, "Pesca", 2 },
    [20708] = { "Tightly Sealed Trunk", "", 0, 0, "Pesca", 2 },
}

function Fixtures.item(id)
    local index = id % #slots + 1
    local level = 20 + id % 41
    local known = special[id] or preRaid[id] or maraudon[id] or defilers[id] or fish[id] or consumables[id]
    local item = {
        id = id,
        name = names[index] .. " " .. suffixes[id % #suffixes + 1],
        slot = slots[index],
        level = level,
        required = math.max(1, level - 5),
        quality = id % 7 == 0 and 4 or id % 3 == 0 and 3 or 2,
        class = (index == 12 or index == 13) and 2 or 4,
        subclass = index >= 12 and index <= 13 and 7 or index == 14 and 6 or 4,
        stats = {
            ITEM_MOD_STRENGTH_SHORT = 3 + id % 9,
            ITEM_MOD_STAMINA_SHORT = 4 + id % 7,
            ITEM_MOD_AGILITY_SHORT = id % 2 == 0 and 2 + id % 5 or nil,
            RESISTANCE0_NAME = 40 + id % 60,
        },
    }
    if known then
        item.name, item.slot, item.class, item.subclass, item.subtype, item.quality = unpack(known)
    end
    return item
end

function Fixtures.items(env, addon)
    local function lookup(query)
        local id = type(query) == "number" and query or addon.Order.item(query)
        id = tonumber(id)
        return id and id > 0 and Fixtures.item(id) or nil
    end
    local function link(item)
        local colors = { [0] = "ff9d9d9d", "ffffffff", "ff1eff00", [3] = "ff0070dd", [4] = "ffa335ee" }
        return ("|c%s|Hitem:%d::::::::60:::::::::|h[%s]|h|r"):format(colors[item.quality], item.id, item.name)
    end
    env.Enum.ItemClass = { Armor = 4, Weapon = 2, Container = 1, Recipe = 9, Consumable = 0 }
    env.Enum.ItemArmorSubclass = { Generic = 0, Cloth = 1, Leather = 2, Mail = 3, Plate = 4, Shield = 6 }
    env.Enum.ItemWeaponSubclass = { Sword1H = 7, Sword2H = 8 }
    env.Enum.ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3 }
    env.Enum.TooltipDataLineType =
        { None = 0, ItemSpellTriggerOnEquip = 45, UsageRequirement = 43, ErrorLine = 41 }
    env.Enum.TooltipDataUsageRequirementType = { Level = 5 }
    env.ARMOR_TEMPLATE, env.DPS_TEMPLATE, env.SPEED = "%s Armatura", "(%s danni al secondo)", "Velocità"
    env.C_Item = {
        GetItemInfo = function(query)
            local item = lookup(query)
            if item then
                return item.name,
                    link(item),
                    item.quality,
                    item.level,
                    item.required,
                    nil,
                    nil,
                    1,
                    item.slot,
                    134400 + item.id % 50,
                    item.level * 10,
                    item.class,
                    item.subclass,
                    2
            end
        end,
        GetItemInfoInstant = function(query)
            local item = lookup(query)
            if item then
                return item.id, nil, item.subtype, item.slot, 134400 + item.id % 50, item.class, item.subclass
            end
        end,
        GetItemStats = function(query)
            local item = lookup(query)
            return item and item.stats
        end,
        GetItemQualityByID = function(query)
            local item = lookup(query)
            return item and item.quality
        end,
        GetItemIconByID = function(query)
            local item = lookup(query)
            return item and 134400 + item.id % 50
        end,
        GetItemNameByID = function(query)
            local item = lookup(query)
            return item and item.name
        end,
        GetItemUniquenessByID = function()
            return false
        end,
        IsItemDataCachedByID = function()
            return true
        end,
        RequestLoadItemDataByID = function() end,
        -- Allowed to an addon, as on Forever; a test that needs it does it.
        EquipItemByName = function() end,
        GetItemCount = function(query)
            local item = lookup(query)
            -- Gemshard Heart is not in the bags: its loot page has "Lo voglio".
            return item and item.id ~= 17707 and item.id % 4 or 0
        end,
    }
    env.GetItemInfo = env.C_Item.GetItemInfo
    env.GetItemIcon = env.C_Item.GetItemIconByID
    env.GetItemCount = env.C_Item.GetItemCount
    env.C_TooltipInfo = {
        GetHyperlink = function(query)
            local item = lookup(query)
            if not item then
                return nil
            elseif not defilers[item.id] then
                return { lines = { { type = 0 } } }
            end
            return {
                lines = {
                    { type = 0, leftText = item.name },
                    { type = 0, leftText = "Si vincola all'ottenimento" },
                    { type = 0, leftText = "+17 Forza" },
                    { type = 0, leftText = "+10 Tempra" },
                    {
                        type = 0,
                        leftText = "Equip: Migliora la possibilità di colpire dell'1%.",
                        leftColor = { r = 0.12, g = 1, b = 0 },
                    },
                },
            }
        end,
    }
    env.C_PlayerInfo = {
        CanUseItem = function(query)
            return lookup(query) ~= nil
        end,
    }
end

-- Shared records: some written by the player, some by connected peers whose
-- messages reach the player's client through the fixture world.
-- Zone and quest log of a fixture character (Desolace, Maraudon quests).
local quests = {
    { 7070, "Shadowshard Fragments", 41 },
    { 7028, "Twisted Evils", 42 },
    { 7044, "Legends of Maraudon", 45 },
    { 7065, "Corruption of Earth and Seed", 47 },
    { 1365, "Khan Dez'hepah", 38 },
}
function Fixtures.worldApi(api, level)
    api.UnitLevel = function()
        return level
    end
    api.C_TradeSkillUI = api.C_TradeSkillUI or {}
    api.C_TradeSkillUI.OpenTradeSkill = function()
        return true
    end
    api.C_Map = api.C_Map or {}
    api.C_Map.GetBestMapForUnit = function()
        return 1443
    end
    api.C_Map.GetMapInfo = function(id)
        local zones = {
            [1411] = "Durotar",
            [1413] = "The Barrens",
            [1421] = "Silverpine Forest",
            [1422] = "Western Plaguelands",
            [1423] = "Eastern Plaguelands",
            [1443] = "Desolace",
            [1449] = "Un'Goro Crater",
            [1450] = "Moonglade",
            [1454] = "Orgrimmar",
            [1456] = "Thunder Bluff",
            [1458] = "Undercity",
            [1452] = "Winterspring",
        }
        return { mapID = id, name = zones[id] or "Kalimdor", mapType = 3 }
    end
    api.C_QuestLog = api.C_QuestLog or {}
    local log = api.C_QuestLog
    log.GetNumQuestLogEntries = function()
        return #quests
    end
    log.GetInfo = function(index)
        local row = quests[index]
        return row and { questID = row[1], title = row[2], difficultyLevel = row[3], level = row[3] }
    end
    log.IsOnQuest = function(id)
        for _, row in ipairs(quests) do
            if row[1] == id then
                return true
            end
        end
        return false
    end
    log.GetTitleForQuestID = function(id)
        for _, row in ipairs(quests) do
            if row[1] == id then
                return row[2]
            end
        end
    end
    log.GetQuestsOnMap = function()
        return { { questID = 7070 }, { questID = 7028 } }
    end
end

function Fixtures.populate(context, core, tick)
    local world = context.world
    local statuses = {}
    local function try(label, fn)
        local ok, status = pcall(fn)
        statuses[#statuses + 1] = label .. "=" .. tostring(ok and status or "error: " .. tostring(status))
    end
    local peers = {}
    for index = 2, 5 do
        local peer = world.players[index]
        peers[#peers + 1] = world:connect(peer)
        Fixtures.items(peers[#peers].platform.api, context.addon)
        Fixtures.worldApi(peers[#peers].platform.api, peer.level)
    end
    tick(4)
    -- Two artisans register Sartoria (197) and Conciatura (165) recipes.
    local recipes = {
        [197] = {
            "Sartoria",
            {
                [12] = { "Tunica di seta", 2580, { { 4306, 6 }, { 4291, 3 } } },
                [13] = { "Mantello runico", 4327, { { 4338, 4 }, { 4291, 1 } } },
            },
        },
        [165] = {
            "Conciatura",
            {
                [21] = { "Spallacci di cuoio", 4234, { { 4304, 8 }, { 4291, 2 } } },
                [22] = { "Bracciali del tank", 15077, { { 4304, 14 } } },
            },
        },
    }
    for place, profession in ipairs({ 197, 165 }) do
        local artisan = peers[place + 2]
        local at = artisan.platform:serverTime()
        local profile = context.addon.Store.profile(artisan.db, artisan.identity.key, artisan.character, true)
        local spec = recipes[profession]
        profile.professions = {
            observedAt = at,
            values = {
                { slot = 1, id = profession, name = spec[1], rank = 280, maximum = 300, observedAt = at },
            },
        }
        local values = {}
        for recipe, row in pairs(spec[2]) do
            local materials = {}
            for index, material in ipairs(row[3]) do
                materials[index] = { quantity = material[2], options = { { id = material[1] } } }
            end
            values[recipe] = {
                name = row[1],
                observedAt = at,
                output = { item = row[2], minimum = 1, maximum = 1, materials = materials },
            }
        end
        profile.recipes = { [profession] = { name = spec[1], values = values } }
        -- Gilda: the artisans also share a combat role for the role tags.
        local role = place == 1 and "HEALER" or "TANK"
        profile.combat = { observedAt = at, role = role, preferred = role }
        -- One of them plays two roles, the other every one.
        profile.combat.preferredRoles = place == 1 and 3 or 7
        -- One craft with a wait each: ready for the tailor, not yet for the other.
        if place == 1 then
            profile.waits = { [13] = { skill = profession, ready = at, at = at, told = true } }
        else
            profile.waits = { [21] = { skill = profession, ready = at + 130000, at = at } }
        end
        try("registration " .. profession, function()
            return artisan.crafting:setRegistration(profession, true)
        end)
    end
    tick(2)
    for _, requester in ipairs({ core, peers[1], peers[2] }) do
        for index = 3, 4 do
            requester.profiles:requestMemberProfile(world.players[index + 1].guid)
            tick(6)
        end
    end
    local at = core.platform:serverTime()
    try("announcement", function()
        return core.announcements:save(
            "Raid a Onyxia sabato alle 21: portate pozioni di resistenza al fuoco.",
            48
        )
    end)
    local events = {
        { "social", "Riunione di gilda", 2, 40 },
        { "dungeon", "Spedizione a Maraudon", 1, 5 },
        { "social", "Serata di pesca a Booty Bay", 4, 20 },
        { "pvp", "Valle di Alterac", 6, 40 },
    }
    for _, row in ipairs(events) do
        try("event " .. row[2], function()
            local start = at + row[3] * 86400
            return core.calendar:save({
                kind = row[1],
                title = row[2],
                description = "Ritrovo all'ingresso dieci minuti prima.",
                location = "Ingresso",
                start = start,
                cutoff = start - 1800,
                duration = 120,
                capacity = row[4],
                minimum = 0,
                maximum = 0,
                tanks = 0,
                healers = 0,
                damage = 0,
            }, nil, 1)
        end)
    end
    try("competition", function()
        return core.competitions:create({
            title = "Gara di pesca d'inverno",
            description = "Il pescato più pesante vince.",
            prize = "5 monete d'oro",
            prizes = { 100, 50, 25 },
            start = at + 3600,
            duration = 120,
            kind = 5,
            zone = 41,
            hidden = false,
            teams = 0,
            minimum = 0,
            maximum = 0,
            rules = { { id = 77, points = 10 } },
        })
    end)
    try("tournament", function()
        local service = core.competitions.tournaments
        local status, key =
            service:create("Torneo delle Vipere", at - 3 * 86400, at + 10 * 86400, { 300, 150, 75 })
        local record = assert(service:get(key))
        local scorers = { core.character }
        for guid in pairs(core.roster.members) do
            if guid ~= core.character and #scorers < 5 then
                scorers[#scorers + 1] = guid
            end
        end
        table.sort(scorers)
        for index, stage in ipairs({
            { "Pesca a Orgrimmar", { 95, 62, 55, 40, 30 } },
            { "Tre campi di battaglia", { 350, 420, 610, 780, 640 }, true },
        }) do
            local _, id = service:addStage(record, stage[1], at - (3 - index) * 86400)
            local scores = {}
            for place, guid in ipairs(scorers) do
                scores[guid] = stage[2][place]
            end
            service:setScores(record, id, scores)
            service:confirm(record, id)
            service:setDouble(record, id, stage[3])
        end
        return status
    end)
    local orders = {
        { peers[1], "2580", 197, 12, 5, "Per il raid" },
        { peers[2], "4234", 165, 21, 2, "Armatura per l'alt" },
        { peers[1], "4327", 197, 13, 1, "" },
    }
    for _, row in ipairs(orders) do
        try("order " .. row[2], function()
            local order, reason = row[1].crafting:create({
                item = row[2],
                quantity = row[5],
                profession = row[3],
                recipe = row[4],
                method = 0,
                duration = 3,
                reason = "Quest",
                notes = row[6],
                materials = "401:10:7",
            })
            return order and "created" or tostring(reason)
        end)
        tick(11)
    end
    try("own order", function()
        local order, reason = core.crafting:create({
            item = "15077",
            quantity = 1,
            profession = 165,
            recipe = 22,
            method = 0,
            duration = 3,
            reason = "Quest",
            notes = "Bracciali per il tank",
            materials = "",
        })
        return order and "created" or tostring(reason)
    end)
    try("group", function()
        return peers[2].groups:publish({ kind = "questing" })
    end)
    try("help", function()
        return peers[3].groups:publish({ kind = "help", minimum = 1, quests = { 7044 } })
    end)
    try("dungeon", function()
        return peers[1].groups:publish({ kind = "dungeon", activity = 102, roles = 4, xp = true, loot = true })
    end)
    try("battleground", function()
        return peers[4].groups:publish({ kind = "pvp", activity = 1 })
    end)
    tick(10)
    context.statuses = statuses
end

-- Progressione: a backpack with a few wearable items, so Equipaggiamento
-- has bag suggestions next to the quest and dungeon ones.
function Fixtures.bags(env)
    local backpack = { 35, 47, 34, 36, 50 }
    env.Enum.BagIndex = env.Enum.BagIndex or { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 }
    env.C_Container = env.C_Container or {}
    local container = env.C_Container
    container.GetContainerNumSlots = function(bag)
        return bag == 0 and 16 or 0
    end
    -- Four worn bags: the special quests offer bigger ones.
    local worn = { { 4496, 6 }, { 5572, 6 }, { 856, 8 }, { 804, 10 } }
    container.ContainerIDToInventoryID = function(bag)
        return bag + 19
    end
    container.GetContainerNumFreeSlots = function(bag)
        return worn[bag] and worn[bag][2] or 0, 0
    end
    local size, equipped = container.GetContainerNumSlots, env.GetInventoryItemID
    container.GetContainerNumSlots = function(bag)
        return worn[bag] and worn[bag][2] or size(bag)
    end
    env.GetInventoryItemID = function(unit, slot)
        local bag = unit == "player" and worn[slot - 19]
        return bag and bag[1] or equipped and equipped(unit, slot)
    end
    container.GetContainerItemInfo = function(bag, slot)
        local id = bag == 0 and backpack[slot]
        if not id then
            return nil
        end
        local item = Fixtures.item(id)
        local colors = { [0] = "ff9d9d9d", "ffffffff", "ff1eff00", [3] = "ff0070dd", [4] = "ffa335ee" }
        return {
            itemID = id,
            stackCount = 1,
            isBound = false,
            hyperlink = ("|c%s|Hitem:%d::::::::60:::::::::|h[%s]|h|r"):format(
                colors[item.quality],
                id,
                item.name
            ),
        }
    end
    container.GetContainerItemID = function(bag, slot)
        return bag == 0 and backpack[slot] or nil
    end
end

-- The view module that draws each page (UI.lua pageViews).
Fixtures.pageViewNames = {
    overview = "Dashboard",
    members = "MembersView",
    announcements = "AnnouncementsView",
    discord = "DiscordView",
    upgrades = "UpgradeView",
    rewardAccess = "RewardAccessView",
    rewardExperience = "RewardExperienceView",
    rewardRecipeMaterials = "RewardRecipeMaterialsView",
    reputations = "ReputationView",
    collection = "CollectionView",
    crafting = "CraftingView",
    recipeExchange = "RecipeExchangeView",
    activities = "ActivitiesView",
    dungeonLoot = "DungeonLootView",
    dungeonGuide = "DungeonGuideView",
    dungeonQuests = "DungeonQuestsView",
    classGuide = "ClassGuideView",
    groups = "GroupsView",
    calendar = "CalendarView",
    competitions = "CompetitionView",
    tournaments = "TournamentView",
    worldEvents = "WorldEventView",
    treasury = "TreasuryView",
    awardLog = "AwardLogView",
    notifications = "InboxView",
    notificationSettings = "InboxView",
    sounds = "SoundView",
    publicCopies = "PublicRelayView",
    options = "ReleaseView",
    administration = "AdminView",
    diagnostics = "DiagnosticsView",
}

-- Clicks the visible control showing `label` in the window, as a player
-- would: an exact text match first, then a control whose text contains it.
local function clicker(client, ui)
    local function texts(control)
        local list = {}
        local own = control.GetText and control:GetText()
        if own then
            list[#list + 1] = own
        end
        for _, object in ipairs(client.visibleTree(control)) do
            if object._kind == "FontString" and object._text then
                list[#list + 1] = object._text
            end
        end
        return list
    end
    return function(label, hover)
        -- The page before the menu: both may have an entry of that name.
        local controls, menu = {}, {}
        for _, control in ipairs(client.controls(ui.frame)) do
            local list = control.group and ui.railItems[control.group.key] == control and menu or controls
            list[#list + 1] = control
        end
        for _, control in ipairs(menu) do
            controls[#controls + 1] = control
        end
        for pass = 1, 2 do
            for _, control in ipairs(controls) do
                if control._scripts.OnClick and control:IsEnabled() then
                    for _, text in ipairs(texts(control)) do
                        local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                        if plain == label or pass == 2 and plain:find(label, 1, true) then
                            if hover then
                                -- Draws the control's HIGHLIGHT layer, as under the mouse.
                                client.hovered = control
                                return control
                            end
                            control._scripts.OnClick(control, "LeftButton")
                            client.settle()
                            return control
                        end
                    end
                end
            end
        end
        error("preview: no visible control '" .. label .. "'", 0)
    end
end

--- The recruiting rehearsals work on any core: here on that of the previews.
-- What each member says of its accesses and of the raids of the week (EntryShare), by
-- its place in the list above: steps done of Onyxia, or true with the amulet, and the
-- raid already begun.
local entries = {
    { true },
    { true },
    { true, "onyxiasLair" },
    { 1 },
    { true },
    { 0 },
    { 2 },
    false,
    { true },
    { 0 },
    false,
    { 0 },
    { true, "onyxiasLair", true },
    { 3 },
    { 2 },
    { 0 },
    false,
    { 1 },
}
local restoreEntries
function Fixtures.entries(core)
    -- The addon of the window, not the one of the other clients.
    local addon, platform = Fixtures.context.runtime, core.platform
    local Share, Keys, said = addon.EntryShare, addon.RewardKeys, {}
    local at, index = platform:serverTime(), 0
    for _, member in ipairs(core.roster.namedMembers) do
        local row = member.guid ~= core.character and entries[index + 1]
        index = index + (member.guid ~= core.character and 1 or 0)
        row = member.guid == core.character and { 2 } or row
        if row then
            local access, has = {}, row[1] == true
            for place, key in ipairs(addon.Guides.accesses) do
                local total = key == "onyxia" and 4 or #Keys.routes[key].steps
                local owns = key == "onyxia" and has
                    or key ~= "onyxia" and index % 9 == place and member.guid ~= core.character
                local done = owns and total or key == "onyxia" and row[1] or (index * place) % 3
                done = type(done) == "number" and done or 0
                access[key] = { done = done, total = total, step = owns and 0 or done + 1, has = owns }
            end
            local weeks = {}
            if row[2] then
                weeks[row[2]] = { til = at + 6 * 86400, down = 1, guild = row[3] }
            end
            said[member.guid] = { access = access, weeks = weeks }
        end
    end
    local of, log = Share.of, platform.api.C_QuestLog
    local flagged, onQuest = log.IsQuestFlaggedCompleted, log.IsOnQuest
    -- The two halves of Blackrock Spire are in the group finder too.
    local finder = platform.api.C_LFGList
    local listed, described = finder.GetAvailableActivities, finder.GetActivityInfoTable
    finder.GetAvailableActivities = function(...)
        local ids = { 105, 106 }
        for _, id in ipairs(listed(...)) do
            ids[#ids + 1] = id
        end
        return ids
    end
    finder.GetActivityInfoTable = function(id)
        local name = ({ [105] = "Lower Blackrock Spire", [106] = "Upper Blackrock Spire" })[id]
        return name
                and {
                    shortName = name,
                    fullName = name,
                    categoryID = 2,
                    minLevel = 55,
                    minLevelSuggestion = 55,
                    maxLevelSuggestion = 60,
                }
            or described(id)
    end
    Share.of = function(_, guid)
        return said[guid]
    end
    log.IsQuestFlaggedCompleted = function(id)
        return id == 98325 or id == 4903 or flagged(id)
    end
    log.IsOnQuest = function(id)
        return id == 6569 or onQuest(id)
    end
    restoreEntries = function()
        Share.of, log.IsQuestFlaggedCompleted, log.IsOnQuest = of, flagged, onQuest
        finder.GetAvailableActivities, finder.GetActivityInfoTable = listed, described
    end
end

function Fixtures.noEntries()
    if restoreEntries then
        restoreEntries()
        restoreEntries = nil
    end
end

function Fixtures.recruiting(core, recruiter)
    local addon = Fixtures.context.addon
    local guests = {}
    for guid, member in pairs(core.roster.members) do
        if guid ~= core.character and member.presence == "memberStatusOnline" then
            guests[#guests + 1] = guid
        end
    end
    table.sort(guests)
    local stage = { core = core, guests = guests, cases = addon.RehearsalCases }
    function stage.replace(_, target, name, value)
        target[name] = value
    end
    Fixtures.recruitingOver({ core = core })()
    addon.RehearsalCases.recruitingClient(stage, recruiter)
    return stage
end

function Fixtures.recruitingOver(ui)
    return function()
        local service = ui.core.recruiting
        ui.core.guild.recruiting = nil
        service:reset()
        service:start(ui.core.platform:time())
        if ui.recruitHud then
            ui.recruitHud:clear()
        end
    end
end

-- Every view starts with the narrow menu, or with the wide one on request
-- (`--wide`), whatever the one before left.
function Fixtures.setMenu(ui)
    local settings = ui.core.settings
    if (settings.railWide or nil) ~= (Fixtures.wide or nil) then
        settings.railWide = Fixtures.wide or nil
        if ui.rail then
            ui:applyRail()
        end
    end
end

-- Every page and sub-view reachable from the shell, in rail order. A view
-- opens its page and clicks through the shell like a player.
function Fixtures.views(ui, client)
    -- Who has used the addon for a while; home-primi-passi is the new one.
    ui.core.settings.firstSteps = { [ui.core.character] = "over" }
    local click = clicker(client, ui)
    local list = {}
    local function page(name, pageName, steps, ready)
        list[#list + 1] = {
            name = name,
            page = pageName,
            settle = ready and 120 or 0,
            ready = ready,
            open = function()
                Fixtures.setMenu(ui)
                -- The calendar opens as the first time, on the agenda.
                ui.core.settings.calendarMode = nil
                -- A fresh view per preview, so one view's state (an open
                -- form, a chosen filter) does not leak into the next.
                local key = pageName == "overview" and "dashboard" or pageName
                local view = ui[key]
                if view and key ~= "administration" and view.pane then
                    if ui.activeView == view then
                        ui.activeView = nil
                    end
                    view.pane:Hide()
                    ui[key] = nil
                end
                -- From the menu: no page to come back to.
                ui:beginAt(function()
                    ui:navigate(pageName)
                end)
                client.settle()
                -- Sliced readers finish before the first click.
                if ready and steps and client.tick then
                    for _ = 1, 40 do
                        if ready(ui) then
                            break
                        end
                        client.tick(1)
                    end
                end
                for _, label in ipairs(steps or {}) do
                    -- "?label" clicks only when the control is there; a
                    -- function drives the shell where a click cannot.
                    local direct = type(label) == "function"
                    local optional = not direct and label:sub(1, 1) == "?"
                    if direct then
                        label()
                        client.settle()
                    elseif label:sub(1, 6) == "hover:" then
                        click(label:sub(7), true)
                    elseif optional then
                        pcall(click, label:sub(2))
                    else
                        click(label)
                    end
                end
            end,
        }
    end
    local function upgradesReady()
        local view = ui.upgrades
        return view and not view.initial and (view.pending or 0) == 0
    end
    local item = Fixtures.item
    page("home", "overview")
    -- Home once the reputation rewards have been compared: the pass is run to
    -- its end instead of waiting for the page's own steps.
    list[#list + 1] = {
        name = "home-reputazioni",
        page = "overview",
        open = function()
            client.settle()
            local home = ui.dashboard
            for _ = 1, 60 do
                ui.core.reputationGains:background()
            end
            home:refresh(true)
            client.settle()
        end,
    }
    page("home-modifica", "overview", { "Modifica" })
    -- What the guild has reached (GuildDiary): one to congratulate for, one that was.
    function Fixtures.milestones()
        local core, guids = ui.core, {}
        local at = core.platform:serverTime()
        for guid in pairs(core.roster.members) do
            guids[#guids + 1] = guid ~= core.character and guid or nil
        end
        table.sort(guids)
        local function name(guid)
            return core.roster.members[guid].target
        end
        core.guild.diary = {
            milestones = {
                { kind = "level", guid = guids[2], name = name(guids[2]), at = at - 3600 },
                {
                    kind = "craft",
                    guid = guids[3],
                    name = name(guids[3]),
                    subject = 197,
                    at = at - 90000,
                    done = true,
                },
            },
        }
    end
    page("home-traguardi", "overview", {
        function()
            Fixtures.milestones()
            ui.dashboard:refresh(true)
            ui.dashboard.pane:SetVerticalScroll(400)
        end,
    })
    list[#list].after = function()
        ui.core.guild.diary = nil
    end
    -- The menu: the card of an entry, and the names beside the signs.
    local function point(key)
        return function()
            local entry = key == "toggle" and ui.railToggle or ui.railItems[key]
            client.hovered = entry
            entry._scripts.OnEnter(entry)
        end
    end
    local function widen()
        ui.railToggle:Click()
    end
    page("menu-voce", "overview", { point("equipment") })
    page("menu-pagine", "members", { point("guild") })
    page("menu-largo", "overview", { widen })
    page("menu-largo-pagine", "calendar", { widen, point("dungeons") })
    page("menu-largo-schede", "members", { widen })
    page("gilda-membri", "members")
    page("gilda-membri-filtri", "members", { "Filtri" })
    page("gilda-membri-mi-serve", "members", { "Healer" })
    page("gilda-membri-vicino", "members", { "Vicino a me" })
    page("gilda-membri-nessuno", "members", {
        "Tank",
        function()
            ui.members.membersSearch:SetText("Zora")
        end,
    })
    page("gilda-membri-profilo", "members", { "Caterina Orsini" })
    page("gilda-membri-mio-profilo", "members", {
        function()
            ui.core.profiles:setPreferredRoles(3)
            ui.members:openMember(ui.core.character)
        end,
    })
    page("gilda-membri-profilo-equipaggiamento", "members", { "Caterina Orsini", "Equipaggiamento" })
    page("gilda-membri-profilo-ricette", "members", { "Caterina Orsini", "Ricette" })
    page("gilda-annunci", "announcements")
    page("gilda-annunci-nuovo", "announcements", { "Nuovo annuncio" })
    list[#list].after = function()
        ui.announcements:closeForm()
    end
    page("gilda-discord", "discord")
    page("gilda-discord-senza-accesso", "discord", {
        function()
            ui.core.discord:setName("")
        end,
    })
    list[#list].after = function()
        ui.core.discord:setName("Muzio")
    end
    page("progressione-equipaggiamento", "upgrades", nil, upgradesReady)
    local banked
    -- A piece to put on when the client did nothing, and one to go and get.
    page("progressione-equipaggiamento-non-indossato", "upgrades", {
        function()
            ui.upgrades.board:select(nil)
        end,
        "Indossa",
        function()
            local board = ui.upgrades.board
            board.asked.at = -100
            board:render()
        end,
    }, upgradesReady)
    -- A piece kept in the bank: where it is, and no guide.
    page("progressione-equipaggiamento-banca", "upgrades", {
        function()
            local board = ui.upgrades.board
            board:select("NeckSlot")
            banked = board.chosen
            banked.owned, banked.place = "bank", Fixtures.context.addon.L.upgradePilotSourceKinds.bank
            board:render()
        end,
    }, upgradesReady)
    list[#list].after = function()
        banked.owned = nil
    end
    page("progressione-equipaggiamento-guida", "upgrades", {
        function()
            ui.upgrades.board:select("NeckSlot")
        end,
        "Apri la guida",
    }, upgradesReady)
    page("progressione-equipaggiamento-elenco", "upgrades", { "Tutte le migliorie" }, upgradesReady)
    page(
        "progressione-equipaggiamento-offerte",
        "upgrades",
        { "Tutte le migliorie", "In gilda" },
        upgradesReady
    )
    page("progressione-equipaggiamento-slot", "upgrades", { "Tutte le migliorie", "Per slot" }, upgradesReady)
    page(
        "progressione-equipaggiamento-ordinata",
        "upgrades",
        { "Tutte le migliorie", "Miglior opzione" },
        upgradesReady
    )
    -- Every source group open: the first one alone starts open.
    local function unfold()
        ui.upgrades.collapsed = setmetatable({}, {
            __index = function()
                return false
            end,
        })
        ui.upgrades.sourceProjection = nil
        ui.upgrades:refreshList()
    end
    page(
        "progressione-equipaggiamento-dettaglio",
        "upgrades",
        { "Tutte le migliorie", unfold, "Collana di Gilneas" },
        upgradesReady
    )
    -- "Come ottenerlo" for each kind of source of ItemSources, on the panel of
    -- a row of the list: item, source, the character's professions.
    for name, example in pairs({
        mondo = { 943, "w" },
        zone = { 809, "w", below = true },
        mappa = { 899, "d217@10", window = true },
        forziere = { 18709, "w@33" },
        nemico = { 899, "d217@10" },
        raro = { 4449, "d574@10" },
        fabbricare = { 12633, "c164", { id = 164, rank = 275 } },
        missione = { 9534, "q2768@978" },
        jcj = { 272504, "p" },
        venditore = { 12253, "v11874@8" },
        reputazione = { 21326, "r576:8" },
    }) do
        page("progressione-equipaggiamento-ottenere-" .. name, "upgrades", {
            "Tutte le migliorie",
            unfold,
            "Collana di Gilneas",
            function()
                local core, detail, addon = ui.core, ui.upgrades.itemDetail, Fixtures.context.addon
                local id, code, own = unpack(example)
                local profession, learning = addon.WorldGear.profession, core.recipes.learning
                if own then
                    addon.WorldGear.profession = function()
                        return own
                    end
                    core.recipes.learning = function()
                        return false
                    end
                end
                local source = addon.WorldGear.source(core, id, code)
                local entry = setmetatable({
                    pilotSources = { { key = source.key, kind = source.kind, data = source } },
                }, { __index = detail.entry })
                local callbacks = {
                    isCurrent = function()
                        return true
                    end,
                    describe = function(_, data)
                        return addon.ItemSources.describe(core, id, data)
                    end,
                    places = addon.ItemSources.places,
                }
                detail:open(entry, { sourceGroups = {} }, callbacks)
                addon.WorldGear.profession, core.recipes.learning = profession, learning
                if example.below then
                    client.settle()
                    detail.scroll:SetVerticalScroll(170)
                elseif example.window then
                    local canvas = detail.rows[1].places.canvas
                    canvas:GetScript("OnClick")(canvas)
                end
            end,
        }, upgradesReady)
        if example.window then
            local view = list[#list]
            view.root = function()
                return ui.upgrades.itemDetail.window.frame
            end
            view.after = function()
                ui.upgrades.itemDetail.window.frame:Hide()
            end
        end
    end
    page("progressione-equipaggiamento-confronta-oggetto", "upgrades", {
        "Tutte le migliorie",
        unfold,
        "Collana di Gilneas",
        function()
            local compare = ui.upgrades.itemDetail.compare
            compare:GetScript("OnClick")(compare)
        end,
    }, upgradesReady)
    page(
        "progressione-equipaggiamento-artigiani",
        "upgrades",
        { "Tutte le migliorie", "Dagli artigiani" },
        upgradesReady
    )
    page("progressione-attunement", "rewardAccess")
    -- The same with what the guild says of its accesses.
    local function company(key)
        return function()
            Fixtures.entries(ui.core)
            ui:viewOf("rewardAccess"):choose(key)
            ui:viewOf("rewardAccess"):refresh(true)
        end
    end
    page("accessi-gilda", "rewardAccess", { company("onyxia") })
    list[#list].after = Fixtures.noEntries
    page("accessi-gilda-chiave", "rewardAccess", { company("ubrs") })
    list[#list].after = Fixtures.noEntries
    page("progressione-attunement-barrow", "rewardAccess", { "Barrow Deeps" })
    page("progressione-attunement-dalaran", "rewardAccess", { "City of Dalaran" })
    page("progressione-attunement-scholomance", "rewardAccess", { "Scholomance" })
    page("progressione-attunement-ubrs", "rewardAccess", { "Upper Blackrock Spire" })
    local function questsReady()
        local view = ui.rewardExperience
        local advice = ui.core.activities
        -- The rewards the client still has to send bring another reading.
        if not view or not view.snapshot or view.loading or advice.job or advice.nextRead then
            return false
        elseif not (advice.result and advice.result.tours) then
            return false
        end
        local zone = view.chapter == "tour" and view.tour:current()
        -- The page is drawn again a moment after the round is ready.
        return not zone or view.core.tours:read(zone) ~= nil and not view.tour.message:IsShown()
    end
    page("progressione-esperienza", "rewardExperience", nil, questsReady)
    page("progressione-esperienza-fermata", "rewardExperience", {
        function()
            local view = ui.rewardExperience
            view.tour.selected = 8
            view:refresh(true)
        end,
    }, questsReady)
    page("progressione-esperienza-zone", "rewardExperience", { "Cambia zona" }, questsReady)
    page("progressione-esperienza-gruppo", "rewardExperience", { "In gruppo" }, questsReady)
    page("progressione-esperienza-tutte", "rewardExperience", { "Tutte" }, questsReady)
    page("progressione-esperienza-spazio", "rewardExperience", { "Fai spazio" }, questsReady)
    page("progressione-esperienza-spazio-chiedi", "rewardExperience", {
        "Fai spazio",
        function()
            local space = ui.rewardExperience.space
            local mission = (space:missions() or {})[1]
            if mission then
                space:ask(mission)
            end
        end,
    }, questsReady)
    page(
        "progressione-esperienza-offerta",
        "rewardExperience",
        { "Tutte", "The Pariah's Instructions" },
        questsReady
    )
    page("progressione-esperienza-consegna", "rewardExperience", { "Tutte", "Blackmaw Magic" }, questsReady)
    page("progressione-esperienza-dentro", "rewardExperience", { "Tutte", "Operative Bijou" }, questsReady)
    page("progressione-professioni", "rewardRecipeMaterials")
    page("progressione-professioni-percorso", "rewardRecipeMaterials", { "Conciatura" })
    page("progressione-collezione", "collection")
    page("progressione-collezione-torcia", "collection", { "Night Watchman's Torch" })
    page("progressione-collezione-catena", "collection", { "Tutti", "Cozy Sleeping Bag" })
    page("progressione-collezione-tutti", "collection", { "Tutti" })
    page("progressione-reputazioni", "reputations")
    page("progressione-reputazioni-in-corso", "reputations", { "In corso" })
    page("progressione-reputazioni-tutte", "reputations", { "Tutte e 22" })
    page("progressione-reputazioni-dettaglio", "reputations", { "Tutte e 22", "Argent Dawn" })
    page("progressione-reputazioni-guida", "reputations", { "Timbermaw Hold" })
    page("progressione-reputazioni-guida-aperta", "reputations", {
        "Timbermaw Hold",
        function()
            local detail = ui.reputations.guide
            for _, kind in ipairs({ "source", "fold" }) do
                local blocks = kind == "fold" and detail.road or detail.road.pools.stage[1].blocks
                local row = blocks.pools[kind][#blocks.pools[kind]];
                (row.onClick or row.action)(row)
            end
            client.settle()
        end,
    })
    page("progressione-reputazioni-guida-missioni", "reputations", { "Timbermaw Hold", "Missioni" })
    page("progressione-reputazioni-ricompense", "reputations", { "Tutte e 22", "The Defilers", "Ricompense" })
    page(
        "progressione-reputazioni-ricompense-oggetto",
        "reputations",
        { "Tutte e 22", "The Defilers", "Ricompense", "Defiler's Talisman" }
    )
    page(
        "progressione-reputazioni-ricompense-tutte",
        "reputations",
        { "Tutte e 22", "Argent Dawn", "Ricompense", "Tutte" }
    )
    page("progressione-professioni-guidami", "rewardRecipeMaterials", { "Conciatura", "Guidami" })
    page("progressione-professioni-primo-soccorso", "rewardRecipeMaterials", { "Primo soccorso" })
    page(
        "progressione-professioni-pesca-cucina",
        "rewardRecipeMaterials",
        { _G.QuestIT and "Pesca e Cucina" or "Fishing e Cooking" }
    )
    page("artigianato-ordini", "crafting")
    page("artigianato-ordini-tutti", "crafting", { "Tutti" })
    page("artigianato-ordini-miei", "crafting", { "Richiesti da me" })
    page("artigianato-ordini-registro", "crafting", { "Registro" })
    page("artigianato-ordini-aperto", "crafting", { "Tutti", item(2580).name })
    page("artigianato-ordini-dettaglio", "crafting", { "Tutti", item(2580).name, "Passi e storico" })
    page("artigianato-ricette-attese", "crafting", { "Nuovo ordine" })
    page("artigianato-ricetta", "crafting", { "Nuovo ordine", "Tunica di seta" })
    page("artigianato-nuovo-ordine-modulo", "crafting", { "Nuovo ordine", "Tunica di seta", "Ordina" })
    page(
        "artigianato-nuovo-ordine-artigiano",
        "crafting",
        { "Nuovo ordine", "Tunica di seta", "Ordina", "Li mette l’artigiano" }
    )
    page(
        "artigianato-nuovo-ordine-un-po",
        "crafting",
        { "Nuovo ordine", "Tunica di seta", "Ordina", "Un po’ a testa" }
    )
    page(
        "artigianato-nuovo-ordine-cambia",
        "crafting",
        { "Nuovo ordine", "Tunica di seta", "Ordina", "Cambia" }
    )
    page(
        "artigianato-nuovo-ordine-materiali",
        "crafting",
        { "Nuovo ordine", "Tunica di seta", "Ordina", "+ Aggiungi" }
    )
    page("artigianato-catalogo", "crafting", { "Cosa si può ordinare" })
    page("artigianato-profilo", "crafting", { "Profilo artigiano" })
    -- Ricette: the Leatherworking patterns still to learn, already read,
    -- grouped by profession rank with the character's Expert group open.
    local function missingPatterns(view)
        local job = { index = 1, pending = {}, missing = {}, resume = 0 }
        local exchange = ui.core.recipes
        for pattern, rank in pairs(Fixtures.patternRanks) do
            local recipe = {
                item = pattern,
                spell = 900000 + pattern,
                name = Fixtures.materialData[pattern][1],
                profession = 165,
                professionName = "Conciatura",
                rank = rank,
                transferable = true,
            }
            job.missing[recipe.spell] = recipe
            exchange.metadata[pattern] = { recipe, nil, 165 }
        end
        exchange.checklist.jobs[165] = job
        view = type(view) == "table" and view.recipes and view or ui.recipeExchange
        view.profession = 165
        view:refresh()
    end
    Fixtures.missingPatterns = missingPatterns
    page("artigianato-ricette", "recipeExchange", { missingPatterns })
    page("artigianato-ricette-ordinate", "recipeExchange", { missingPatterns, "?ABILITÀ" })
    page("artigianato-ricette-gruppi", "recipeExchange", { missingPatterns, "Journeyman · abilità 76-150" })
    page("artigianato-ricette-dettaglio", "recipeExchange", { missingPatterns, "?Pattern: Swift Boots" })
    -- In mio possesso: one pattern in the bags, two in the bank and one in
    -- the inbox, the last two as seen at the last visit.
    local ownBags, ownBank
    local function ownedPatterns()
        missingPatterns()
        local record = ui.core.private:record()
        ownBags, ownBank = record.bags, record.bank
        local at = ui.core.platform:serverTime()
        local function copies(...)
            local owned = {}
            for index, pattern in ipairs({ ... }) do
                owned[index] = { id = pattern, count = 1, bound = false }
            end
            return owned
        end
        record.bags = { complete = true, observedAt = at, containers = { { slots = copies(7453) } } }
        record.bank =
            { complete = true, observedAt = at - 86400, containers = { { slots = copies(8385, 15770) } } }
        record.farmInventory = record.farmInventory or {}
        record.farmInventory.mailbox = { slots = copies(15776), observedAt = at - 3600 }
        ui.recipeExchange:refresh()
    end
    page("artigianato-ricette-borse", "recipeExchange", { "In mio possesso", ownedPatterns })
    list[#list].after = function()
        local record = ui.core.private:record()
        record.bags, record.bank = ownBags, ownBank
    end
    page("artigianato-ricette-richieste", "recipeExchange", { "Richieste" })
    page("artigianato-ricette-disponibili", "recipeExchange", { "Disponibili" })
    page("avventure-spedizioni", "activities")
    -- Each button of the recommended expedition opens its page through the
    -- shell: a missing callback fails the preview, and so scripts/check.sh.
    local function expectPage(name)
        return function()
            assert(ui.page == name, "expected page " .. name .. ", got " .. tostring(ui.page))
        end
    end
    local function expectSameDungeon()
        local expected = ui.activities.selected.dungeonKey
        assert(ui.dungeonLoot.key == expected, "the loot did not open on " .. tostring(expected))
    end
    local function recommended()
        ui:navigate("activities")
        client.settle()
        -- The expedition is read in slices.
        for _ = 1, 40 do
            if ui.activities.selected and ui.activities.strip:IsVisible() then
                break
            end
            client.tick(1)
        end
    end
    -- Maraudon for a level-50 Druid: every quest state, a sure gain, a partial
    -- estimate and an item that serves the other role.
    local liveSnapshot
    local function restoreSnapshot()
        if liveSnapshot then
            ui.activities.core.activities.snapshot, liveSnapshot = liveSnapshot, nil
        end
    end
    page("avventure-spedizioni-maraudon", "activities", {
        recommended,
        function()
            local view = ui.activities
            view.key = "maraudon"
            local service = view.core.activities
            local function useful(id, name, slot, percent, kind, ...)
                local builds = {}
                for _, label in ipairs({ ... }) do
                    builds[#builds + 1] = { label = label }
                end
                return {
                    id = id,
                    name = name,
                    slot = slot,
                    delta = percent,
                    percent = percent,
                    kind = kind,
                    builds = builds,
                }
            end
            local row = {
                id = 104,
                kind = "dungeon",
                name = "Maraudon",
                dungeonKey = "maraudon",
                goal = "gear",
                activity = { id = 104, name = "Maraudon", low = 46, high = 55, mapID = 349 },
                turnIn = { { id = 7066, name = "Seed of Life", xp = 11900 } },
                quests = {
                    {
                        id = 7070,
                        name = "Shadowshard Fragments",
                        objectives = { { text = "4/10 Shadowshard Fragment", have = 4, need = 10 } },
                    },
                    {
                        id = 7067,
                        name = "The Pariah's Instructions",
                        objectives = {
                            { text = "Amulet of Spirits", done = true },
                            { text = "0/1 Amulet of Union", have = 0, need = 1 },
                        },
                    },
                },
                preparation = {
                    {
                        id = 7028,
                        name = "Twisted Evils",
                        npc = "Willow",
                        map = 1443,
                        source = "catalogue",
                        chain = false,
                    },
                },
                loot = {
                    upgrades = {},
                    build = "Gatto e Orso",
                    dual = true,
                    useful = {
                        useful(17751, "Brusslehide Leggings", "LegsSlot", 3.4, "gain", "Gatto"),
                        useful(17713, "Blackstone Ring", "Finger0Slot", 2.1, "gain", "Gatto", "Orso"),
                        useful(17749, "Phytoskin Spaulders", "ShoulderSlot", 1.2, "estimate", "Gatto"),
                        useful(17707, "Gemshard Heart", "NeckSlot", 2.8, "gain", "Orso"),
                    },
                },
            }
            liveSnapshot = service.snapshot
            service.snapshot = function()
                return { dungeons = { row }, hasDungeons = true }, false
            end
            view:refresh()
        end,
    })
    -- The same dungeon with the plan of the catalogue: prequests half done.
    local function planned(taken, done)
        local addon, platform = Fixtures.context.addon, ui.core.platform
        local journal = {
            IsQuestFlaggedCompleted = function(id)
                return done[id] == true
            end,
            IsOnQuest = function(id)
                return taken[id] ~= nil
            end,
            ReadyForTurnIn = function(id)
                return taken[id] == "ready"
            end,
            GetQuestObjectives = function(id)
                return id == 7068
                        and {
                            { text = "4/10 Shadowshard Fragment", numFulfilled = 4, numRequired = 10 },
                        }
                    or { { text = "0/1 Amulet of Union", numFulfilled = 0, numRequired = 1 } }
            end,
        }
        local reader = setmetatable(
            { api = setmetatable({ C_QuestLog = journal }, { __index = platform.api }) },
            { __index = platform }
        )
        local view = ui.activities
        view.selected.plan = addon.DungeonPlan.build(
            reader,
            "maraudon",
            { level = 50, faction = "Horde", class = 11, race = 6 }
        )
        view.quests.given = function()
            return view.selected.plan
        end
        view.quests:read()
        view:chooseChapter("quests")
        view.quests:draw()
    end
    local openMaraudon = list[#list].open
    local states = {
        prequest = function()
            planned(
                { [96018] = "ready", [7067] = "active", [7068] = "active", [7066] = "ready" },
                { [92914] = true, [96010] = true }
            )
        end,
        passi = function()
            planned(
                { [96018] = "ready", [7067] = "active", [7068] = "active", [7066] = "ready" },
                { [92914] = true, [96010] = true }
            )
            local view = ui.activities
            view.quests.table.scroll:SetVerticalScroll(230)
        end,
        pronto = function()
            local taken, done = { [7067] = "active", [7068] = "active", [7028] = "active" }, {}
            for _, id in ipairs({ 7029, 7044, 7046, 7064, 7065, 7066, 96776, 93404 }) do
                done[id] = true
            end
            planned(taken, done)
        end,
    }
    for _, name in ipairs({ "prequest", "passi", "pronto" }) do
        list[#list + 1] = {
            name = "avventure-dungeon-" .. name,
            page = "activities",
            open = function()
                restoreSnapshot()
                openMaraudon()
                states[name]()
            end,
            after = restoreSnapshot,
        }
    end
    page("avventure-spedizioni-bottino", "dungeonLoot", {
        restoreSnapshot,
        recommended,
        function()
            local view = ui.activities
            view:chooseChapter("loot")
            local row = view.details.panels[1].rows[1]
            row:GetScript("OnClick")(row)
        end,
        expectPage("dungeonLoot"),
        expectSameDungeon,
    })
    page("avventure-spedizioni-gruppo", "groups", { recommended, "Cerca compagni", expectPage("groups") })
    local function maraudonLoot()
        ui:navigate("dungeonLoot", nil, { key = "maraudon" })
    end
    -- The path in the bar lists the bosses.
    local function choose(name)
        ui:showPathMenu(ui.crumbs[#ui.path])
        for _, row in ipairs(ui.pathMenu.rows) do
            if row:IsShown() and row:GetText() == name then
                return row:Click()
            end
        end
        error("not in the path menu: " .. name)
    end
    local function theradras()
        choose("Princess Theradras")
        assert(ui.dungeonLoot.source.name == "Princess Theradras")
    end
    page("avventure-bottini", "dungeonLoot", { maraudonLoot })
    page("avventure-bottini-tutti", "dungeonLoot", { maraudonLoot, "Tutti" })
    page("avventure-bottini-boss", "dungeonLoot", { maraudonLoot, "Tutti", theradras })
    -- The first item that improves, or the first one, against the worn item.
    page("avventure-bottini-oggetto", "dungeonLoot", {
        maraudonLoot,
        theradras,
        function()
            local view = ui.dungeonLoot
            for _ = 1, 20 do
                view:refresh()
            end
            local chosen
            for _, line in ipairs(view.lines) do
                chosen = chosen or line.item and view.upgrades.values[line.item.id] and line.item
            end
            view:select(assert(chosen or view.lines[2].item))
        end,
    })
    page("avventure-bottini-scelta", "dungeonLoot", {
        function()
            for _ = 1, 20 do
                ui.dungeonLoot:refresh()
            end
        end,
    })
    page("avventure-dungeon-tutti", "dungeonLoot", { "Tutti" })
    page("avventure-dungeon-incursioni", "dungeonLoot", { "Raid" })
    page("avventure-dungeon-menu", "dungeonLoot", {
        maraudonLoot,
        function()
            ui:showPathMenu(ui.crumbs[2])
        end,
    })
    page("avventure-dungeon-menu-boss", "dungeonGuide", {
        function()
            ui:navigate("dungeonGuide", nil, { key = "blackrockDepths" })
            ui:showPathMenu(ui.crumbs[3])
        end,
    })
    local function hub(key)
        return function()
            ui:navigate("activities", nil, { dungeonKey = key })
            for _ = 1, 30 do
                ui.activities:refresh()
            end
        end
    end
    -- As inside the dungeon, with every button.
    local instanceInfo = ui.core.platform.api.GetInstanceInfo
    page("avventure-dungeon-seguimi", "activities", {
        function()
            ui.core.platform.api.GetInstanceInfo = function()
                return "Alcaz Island Prison", "party", 1, "Normal", 5, 0, false, 2994
            end
        end,
        hub("alcazPrison"),
    })
    list[#list].after = function()
        ui.core.platform.api.GetInstanceInfo = instanceInfo
    end
    page("avventure-dungeon-lungo", "activities", { hub("blackrockDepths") })
    page("avventure-dungeon-due-entrate", "activities", { hub("stratholme") })
    page("avventure-dungeon-incursione", "activities", { hub("onyxiasLair") })
    page("avventure-bottini-cerca", "dungeonLoot", {
        function()
            local view = ui.dungeonLoot
            view.search:SetText("lord")
            for _ = 1, 40 do
                view:refresh()
            end
        end,
    })
    -- The strategy guide: way through, enemies, encounters.
    local function guide(key, name)
        return function()
            ui:navigate("dungeonGuide", nil, { key = key })
            if name then
                choose(name)
                assert(ui.dungeonGuide.chosen.name == name, "no guide of " .. name)
            end
        end
    end
    -- The quests of a dungeon and the page of one.
    local journal
    local function restoreJournal()
        if journal then
            ui.core.platform.api.C_QuestLog, journal = journal, nil
        end
    end
    -- The journal with some quests taken: { [id] = "active" or "ready" }.
    local function takeQuests(taken)
        return function()
            restoreJournal()
            local api = ui.core.platform.api
            journal = api.C_QuestLog
            api.C_QuestLog = setmetatable({
                IsQuestFlaggedCompleted = function(quest)
                    return quest == 7028
                end,
                IsOnQuest = function(quest)
                    return taken ~= nil and taken[quest] ~= nil
                end,
                ReadyForTurnIn = function(quest)
                    return taken ~= nil and taken[quest] == "ready"
                end,
                GetQuestObjectives = function(quest)
                    return quest == 7068
                            and {
                                { text = "Shadowshard Fragment: 4/10", numFulfilled = 4, numRequired = 10 },
                            }
                        or quest == 1048 and {
                            {
                                text = "Houndmaster Loksey slain: 1/1",
                                numFulfilled = 1,
                                numRequired = 1,
                                finished = true,
                            },
                            { text = "Herod slain: 0/1", numFulfilled = 0, numRequired = 1 },
                        }
                        or { { text = "Amulet of Union: 0/1", numFulfilled = 0, numRequired = 1 } }
                end,
            }, { __index = journal })
        end
    end
    local function questPage(key, id, taken, offset)
        return function()
            takeQuests(taken)()
            ui:navigate("dungeonQuests", nil, { key = key, quest = id })
            local view = ui.dungeonQuests
            for _ = 1, 20 do
                view:refresh()
            end
            view:draw()
            view.scroll:SetVerticalScroll(offset or 0)
        end
    end
    local taken = { [7067] = "active", [7068] = "active", [7029] = "ready", [1048] = "active" }
    for _, case in ipairs({
        { "", "maraudon", nil, taken },
        { "-lungo", "blackrockDepths" },
        { "-khan", "maraudon", 7067, taken },
        { "-khan-schema", "maraudon", 7067, taken, 420 },
        { "-raccolta", "maraudon", 7068, taken },
        { "-consegna", "maraudon", 7029, taken },
        { "-boss", "scarletLibrary", 1048, taken },
        { "-prequest", "blackrockDepths", 4003 },
        { "-requisito", "direMaulEast", 5526 },
        { "-requisiti", "direMaulEast" },
        { "-statue", "sunkenTemple", 3447 },
        { "-zona", "maraudon", 7067, nil, 330 },
        { "-dentro", "blackrockDepths", 3982, { [3981] = "ready" }, 330 },
        { "-prequest-fuori", "maraudon", 93404 },
        { "-seguimi", "blackfathomDeeps", 6922, nil, 330 },
        { "-seguimi-due", "wailingCaverns", 914, nil, 560 },
    }) do
        list[#list + 1] = {
            name = "avventure-missioni" .. case[1],
            page = "dungeonQuests",
            open = questPage(case[2], case[3], case[4], case[5]),
            after = restoreJournal,
        }
    end
    page("avventure-guida", "dungeonGuide", { guide("maraudon") })
    page("avventure-guida-nemici", "dungeonGuide", { guide("maraudon", "Nemici") })
    page("avventure-guida-hyjal", "dungeonGuide", { guide("hyjalSummit") })
    for _, small in ipairs({
        "ragefireChasm",
        "stockade",
        "scarletGraveyard",
        "scarletLibrary",
        "scarletArmory",
        "scarletCathedral",
    }) do
        page("avventure-guida-" .. small, "dungeonGuide", { guide(small) })
    end
    page("avventure-guida-boss", "dungeonGuide", { guide("maraudon", "Princess Theradras") })
    page("avventure-guida-ruoli", "dungeonGuide", {
        guide("maraudon", "Princess Theradras"),
        "Gli altri ruoli",
    })
    page("avventure-guida-nuovo", "dungeonGuide", { guide("shapersTerrace", "Direhorn Matriarch") })
    page("avventure-guida-classic", "dungeonGuide", { guide("sunkenTemple", "Gasher") })
    -- A part of a long guide.
    local function down(offset)
        return function()
            ui.dungeonGuide.scroll:SetVerticalScroll(offset)
        end
    end
    page("avventure-guida-mappa", "dungeonGuide", { guide("sunkenTemple"), down(80) })
    page("avventure-guida-mappa-anello", "dungeonGuide", { guide("sunkenTemple"), down(560) })
    page("avventure-guida-mappa-fossa", "dungeonGuide", { guide("sunkenTemple"), down(620) })
    page("avventure-guida-eranikus", "dungeonGuide", { guide("sunkenTemple", "Shade of Eranikus") })
    page("avventure-guida-eranikus-schema", "dungeonGuide", {
        guide("sunkenTemple", "Shade of Eranikus"),
        down(240),
    })
    page("avventure-guida-avatar", "dungeonGuide", { guide("sunkenTemple", "Avatar of Hakkar") })
    page("avventure-guida-jammalan", "dungeonGuide", {
        guide("sunkenTemple", "Jammal'an the Prophet"),
        down(180),
    })
    page("avventure-guida-onyxia", "dungeonGuide", { guide("onyxiasLair", "Onyxia") })
    page("avventure-guida-onyxia-volo", "dungeonGuide", { guide("onyxiasLair", "Onyxia"), down(620) })
    page("avventure-guida-onyxia-finale", "dungeonGuide", { guide("onyxiasLair", "Onyxia"), down(1180) })
    page("avventure-guida-onyxia-percorso", "dungeonGuide", { guide("onyxiasLair") })
    -- The nth drawing of a page at the top of the text.
    local function drawing(index)
        return function()
            local pane = ui.dungeonGuide.blocks.pools.drawing[index]
            local _, _, _, _, y = pane:GetPoint(1)
            ui.dungeonGuide.scroll:SetVerticalScroll(-y - 20)
        end
    end
    page("avventure-guida-hyjal", "dungeonGuide", { guide("hyjalSummit"), drawing(1) })
    page("avventure-guida-hyjal-grotta", "dungeonGuide", { guide("hyjalSummit"), drawing(2) })
    page("avventure-guida-hyjal-discesa", "dungeonGuide", { guide("hyjalSummit"), drawing(3) })
    page("avventure-guida-barrow", "dungeonGuide", { guide("barrowDeeps"), drawing(1) })
    page("avventure-guida-barrow-prigione", "dungeonGuide", { guide("barrowDeeps"), drawing(2) })
    page("avventure-guida-barrow-sonya-mappa", "dungeonGuide", { guide("barrowDeeps"), drawing(3) })
    page("avventure-guida-hyjal-kathris", "dungeonGuide", {
        guide("hyjalSummit", "Kathris the Haunted"),
        drawing(2),
    })
    page("avventure-guida-barrow-sonya", "dungeonGuide", {
        guide("barrowDeeps", "Sonya Darkhallow"),
        drawing(2),
    })
    for index, name in ipairs({ "prigioni", "roccianera", "strada", "garrison", "taverna", "trono" }) do
        page("avventure-guida-" .. (index == 2 and name or "roccianera-" .. name), "dungeonGuide", {
            guide("blackrockDepths"),
            drawing(index),
        })
    end
    -- The road with the quests of the player: { name, dungeon, drawing, journal, way chosen }.
    for _, case in ipairs({
        { "quartiere", "direMaulEast", 1, { [7441] = "active", [7489] = "active" } },
        { "alzzin", "direMaulEast", 3, { [5526] = "active" } },
        { "salto", "direMaulEast", 2, { [7463] = "active" }, "jump" },
        { "corte", "direMaulWest", 1, { [97182] = "ready" } },
        { "balconi", "direMaulWest", 3, { [7461] = "ready" } },
        { "prigione", "direMaulWest", 4, { [7481] = "active", [7505] = "active", [7461] = "active" } },
        { "halls", "direMaulNorth", 2, { [5518] = "active", [5525] = "ready" } },
        { "prigioni", "blackrockDepths", 1, { [3981] = "ready", [4081] = "active" } },
        { "chiave", "blackrockDepths", 2, { [3802] = "active", [4123] = "active" }, "key" },
        { "strada", "blackrockDepths", 3, { [3907] = "active", [4024] = "active" }, "key" },
        { "guarnigioni", "blackrockDepths", 4, { [4132] = "active", [4063] = "active" }, "emperor" },
        { "taverna", "blackrockDepths", 5, { [4134] = "active", [4201] = "active" }, "emperor" },
        { "trono", "blackrockDepths", 6, { [4003] = "active", [4083] = "active" }, "emperor" },
        { "percorso", "blackrockDepths", 1, { [4003] = "active", [4081] = "active" } },
        { "percorso-maul", "direMaulEast", 1, { [7441] = "active", [5526] = "active" }, "jump" },
        { "maraudon", "maraudon", 1, { [7044] = "active", [7068] = "active", [7028] = "active" } },
        { "stratholme", "stratholme", 4, { [5125] = "active", [8945] = "ready", [9017] = "active" } },
        { "spire", "lowerBlackrockSpire", 1, { [4742] = "ready", [4867] = "ready", [4903] = "active" } },
        { "tempio", "sunkenTemple", 1, { [3447] = "active", [3446] = "active" } },
        { "alcaz", "alcazPrison", 3, { [96335] = "ready", [95309] = "active" } },
        { "hyjal", "hyjalSummit", 5, { [93314] = "ready", [99600] = "ready" } },
        { "gnomeregan", "gnomeregan", 1, { [2841] = "active", [2904] = "active", [4602] = "active" } },
        { "gnomeregan-fine", "gnomeregan", 4, { [2841] = "active" } },
        { "shadowfang", "shadowfangKeep", 1, { [1098] = "active", [1013] = "active" } },
        { "thanes", "hallOfThanes", 1, { [96395] = "ready" } },
        { "dalaran", "cityOfDalaran", 2, { [96987] = "active", [96988] = "active" } },
    }) do
        local name, key, index, log, route = unpack(case, 1, 5)
        page("avventure-strada-" .. name, "dungeonGuide", {
            takeQuests(log),
            function()
                ui.dungeonGuide.routes[key] = route
            end,
            guide(key),
            name:find("^percorso") and down(0) or drawing(index),
        })
        list[#list].after = restoreJournal
    end
    for _, wing in ipairs({
        { "direMaulEast", "quartiere", "vasca", "conservatory" },
        { "direMaulWest", "corte", "fantasmi", "balconi", "prigione" },
        { "direMaulNorth", "cortile", "halls", "trono", "tributo" },
    }) do
        for index = 2, #wing do
            page(
                "avventure-guida-maul-" .. wing[index],
                "dungeonGuide",
                { guide(wing[1]), drawing(index - 1) }
            )
        end
    end
    for index, name in ipairs({ "entrata", "sala", "jandice", "aule", "ossario", "ras", "sopra", "sotto" }) do
        page("avventure-guida-scholomance-" .. name, "dungeonGuide", { guide("scholomance"), drawing(index) })
    end
    page("avventure-guida-cratere", "dungeonGuide", { guide("shapersTerrace"), drawing(1) })
    page("avventure-guida-cratere-lago", "dungeonGuide", { guide("shapersTerrace"), drawing(4) })
    for index, name in ipairs({ "entrata", "caverne", "volta", "archaedas" }) do
        page("avventure-guida-uldaman-" .. name, "dungeonGuide", { guide("uldaman"), drawing(index) })
    end
    for index, name in ipairs({ "cava", "villaggio", "cima" }) do
        page(
            "avventure-guida-kroldok-" .. name,
            "dungeonGuide",
            { guide("kroldokStronghold"), drawing(index) }
        )
    end
    page("avventure-guida-drakkisath", "dungeonGuide", {
        guide("upperBlackrockSpire", "General Drakkisath"),
        drawing(1),
    })
    for index, name in ipairs({ "insieme", "valle", "grotta", "fortezza", "bloodmane", "behemoth", "fondo" }) do
        page("avventure-guida-blackmaw-" .. name, "dungeonGuide", { guide("blackmawHold"), drawing(index) })
    end
    page("avventure-guida-blackmaw-varrox", "dungeonGuide", { guide("blackmawHold", "Varrox Bleakhoof") })
    page("avventure-guida-alcaz", "dungeonGuide", { guide("alcazPrison"), drawing(1) })
    page("avventure-guida-alcaz-sotto", "dungeonGuide", { guide("alcazPrison"), drawing(2) })
    page("avventure-guida-alcaz-wrex", "dungeonGuide", { guide("alcazPrison", "Overseer Wrex") })
    page("avventure-guida-incursione", "dungeonGuide", { guide("barrowDeeps", "Umbrinoth") })
    page("avventure-guida-zulfarrak", "dungeonGuide", { guide("zulfarrak"), drawing(1) })
    page("avventure-guida-zulfarrak-piramide", "dungeonGuide", { guide("zulfarrak"), drawing(2) })
    page("avventure-guida-mancante", "dungeonGuide", { guide("zulfarrak", "Dustwraith") })
    page("avventure-spedizioni-guida", "dungeonGuide", {
        restoreSnapshot,
        recommended,
        "Mappa e strada",
        expectPage("dungeonGuide"),
    })
    page("aiuto-chi-puoi-aiutare", "groups", {
        "Chi puoi aiutare",
        function()
            local addon, guids = Fixtures.context.addon, {}
            for _, member in ipairs(ui.core.roster.namedMembers) do
                if member.guid ~= ui.core.character then
                    guids[#guids + 1] = member.guid
                end
            end
            local help = ui.groups.help
            local service = help.service
            service.advance = function()
                return false
            end
            service.done, service.recipes = true, true
            service.found = {
                {
                    kind = "gear",
                    guid = guids[1],
                    slot = "WristSlot",
                    item = 15077,
                    materials = { state = "all" },
                },
                {
                    kind = "kit",
                    guid = guids[2],
                    slots = { "ChestSlot", "LegsSlot" },
                    count = 2,
                    item = 15564,
                    materials = { state = "some", id = 8170, count = 8, others = 0 },
                },
                {
                    kind = "old",
                    guid = guids[2],
                    slot = "HandsSlot",
                    level = 34,
                    item = 8347,
                    materials = { state = "some", id = 4304, count = 6, others = 2 },
                },
                { kind = "enchant", guid = guids[3], slots = { "ChestSlot", "BackSlot" }, count = 2 },
                { kind = "bag", guid = guids[4], worn = 0, item = 10050, materials = { state = "all" } },
            }
            local function offer(slot, delta, id, index)
                return {
                    guid = guids[index],
                    item = id,
                    comparison = { slot = slot, delta = delta, item = { link = "item:" .. id .. ":0" } },
                }
            end
            local bag = offer(nil, 4, 10050, 3)
            bag.comparison.comparisonMetric, bag.comparison.deltaRaw = "capacity", 4
            local crafted = bag.comparison.item
            crafted.bagKind, crafted.family, crafted.transferable = "regular", 0, true
            crafted.capacity, crafted.minLevel = 12, 0
            service.offers = { offer("WristSlot", 14.5, 15077, 3), offer("HandsSlot", 9.9, 8347, 3), bag }
            help.alone = function()
                return {
                    WristSlot = { id = 35, value = 19, place = addon.L.upgradePilotSourceKinds.quest },
                    bags = {
                        id = 11845,
                        special = "durotarBag",
                        value = 2,
                        place = addon.L.upgradePilotSourceKinds.quest,
                    },
                }
            end
            help:refresh()
        end,
    })
    local function nobody(recipes)
        return function()
            local help = ui.groups.help
            help.service.advance = function()
                return false
            end
            help.service.rows = function()
                return {}
            end
            help.service.done, help.service.recipes, help.service.offers = true, recipes, {}
            help:refresh()
        end
    end
    page("aiuto-chi-puoi-aiutare-vuoto", "groups", { "Chi puoi aiutare", nobody(true) })
    page("aiuto-chi-puoi-aiutare-senza-ricette", "groups", { "Chi puoi aiutare", nobody(false) })
    -- How far a member is from the pre-raid list, as the comparison leaves it.
    local function squadFit(index, guid)
        local addon, core = Fixtures.context.addon, ui.core
        local percent = ({ 79, 100, 91, 64, 72, 88, 83, 95 })[index]
        local gaps, left = {}, 100 - (percent or 100)
        for _, slot in ipairs({ "MainHandSlot", "Trinket0Slot", "HeadSlot", "ChestSlot", "Finger0Slot" }) do
            local share = left * 0.42
            left = left - share
            gaps[#gaps + 1] = share > 0.4
                    and {
                        slot = slot,
                        id = addon.PreRaid.piece("warriorFury", slot),
                        second = slot == "MainHandSlot" and 871 or nil,
                        worn = slot ~= "Trinket0Slot" and 17711 or nil,
                        delta = share * 8,
                        percent = share,
                    }
                or nil
        end
        addon.Squads.of(core).fits[guid] = percent
                and {
                    state = "read",
                    at = math.huge,
                    fit = { build = "warriorFury", percent = percent, gaps = gaps },
                }
            or { state = index % 2 == 0 and "level" or "profile", at = math.huge }
    end
    -- The rosters of `contents`, one after the other: most of the guild is in the first
    -- one with its evenings, four ask to come in, some said nothing. `own` is how the
    -- player stands in it: "in", "asked" or nothing.
    local function rosters(contents, own, officer, open)
        return function()
            local addon, core = Fixtures.context.runtime, ui.core
            local Week, Codec = addon.RosterWeek, addon.RosterWire
            local data, at = core.raidRoster:data(true), core.platform:serverTime()
            data.words, data.rosters, data.links = {}, {}, {}
            local today, made = Week.today(at), {}
            for index, content in ipairs(contents) do
                local id = Codec.id(at - (10 - index) * 86400, core.character)
                made[index] = {
                    id = id,
                    changed = at - 86400,
                    content = content,
                    name = ({ onyxiasLair = "Onyxia", dungeon = "Dungeon del martedì" })[content]
                        or "The Barrow Deeps",
                    seats = content == "onyxiasLair" and { T = 2, H = 4, D = 14 } or { T = 2, H = 2, D = 6 },
                    leads = { core.character },
                    state = "o",
                    decisions = {},
                    asks = {},
                    gone = {},
                }
                data.rosters[id] = made[index]
            end
            local roles, place = { "T", "H", "DT", "D", "D", "H", "D", "TD", "D" }, 0
            for _, member in ipairs(core.roster.namedMembers) do
                local me = member.guid == core.character
                place = place + (me and 0 or 1)
                local word = Week.new()
                word.changed, word.week, word.rosters = at - 3600, 0, {}
                word.roles = me and "T" or roles[place % #roles + 1]
                if me or place % 5 ~= 0 then
                    word.usual = place % 3 == 0 and 48 or 112
                    if me and own == "in" or place % 4 ~= 0 and not me then
                        Week.confirm(word, today)
                    end
                    if place % 6 == 1 then
                        word.days[today + 2] = { free = true, from = 44, till = 48 }
                    end
                end
                for index, roster in ipairs(made) do
                    local asks = me and own == "asked" or not me and place > 12 and place < 17
                    local inside = me and own == "in" or not me and not asks and place < 20
                    if index > 1 then
                        asks, inside = false, place % (index + 2) == 0 and not me
                    end
                    if asks then
                        word.rosters[roster.id] = { left = 0, asked = at - 7200 }
                    elseif inside then
                        roster.decisions[member.guid] =
                            { at = at - 7200, inside = true, role = word.roles:sub(1, 1) }
                    end
                end
                data.words[member.guid] = word
            end
            if not own then
                data.words[core.character] = nil
            end
            local view, before = ui:viewOf("goals"), core.policy.displayModerates
            local creates = core.calendar.canCreate
            if officer ~= nil then
                core.policy.displayModerates = function()
                    return officer
                end
                core.calendar.canCreate = function(calendar, kind, guid, preview)
                    if guid == core.character then
                        return officer
                    end
                    return creates(calendar, kind, guid, preview)
                end
            end
            view:choose(nil)
            if open then
                open(view)
            end
            return function()
                data.words, data.rosters = {}, {}
                core.policy.displayModerates, core.calendar.canCreate = before, creates
                if view.form then
                    view.form.frame:Hide()
                end
                if view.week then
                    view.week.open, view.proposals.open = nil, nil
                end
            end
        end
    end
    -- The next raid with who signed up and how close each one is to the list.
    local function squad(officer, known, ten)
        return function()
            local addon, core = Fixtures.context.addon, ui.core
            if known then
                Fixtures.entries(core)
            end
            local at, me = core.platform:serverTime(), core.character
            local event = {
                id = ("c"):rep(16),
                owner = me,
                actor = me,
                kind = "raid",
                title = ten and "The Barrow Deeps" or "Onyxia's Lair",
                location = ten and "The Barrow Deeps" or "Onyxia's Lair",
                description = "",
                created = at - 90000,
                changed = at - 90000,
                revision = 1,
                start = at + 4 * 86400,
                cutoff = at + 4 * 86400,
                duration = 180,
                capacity = ten and 10 or 20,
                minimum = 0,
                maximum = 0,
                tanks = 2,
                healers = ten and 2 or 5,
                damage = ten and 6 or 13,
                cancelled = false,
            }
            local record, index = { origin = event, current = event, responses = {}, decisions = {} }, 0
            for _, member in ipairs(core.roster.namedMembers) do
                index = index + 1
                record.responses[member.guid] = {
                    actor = member.guid,
                    status = "C",
                    role = index == 1 and "T" or index == 2 and "H" or "D",
                    at = at - 3600 + index,
                    revision = 1,
                }
                squadFit(index, member.guid)
            end
            squadFit(1, me)
            local key = addon.CalendarEvent.key(me, event.id)
            core.calendar:data(true)[key] = record
            local policy = core.policy
            policy.displayModerates = function()
                return officer
            end
            local view = ui:viewOf("goals")
            view:choose(nil)
            if ten and view.squadTitle then
                -- The squad is under the roster.
                client.settle()
                local _, _, _, _, top = view.squadTitle:GetPoint(1)
                view.scroll:SetVerticalScroll(-top)
            end
            view.refresh = function() end
            addon.Squads.of(core).fits = {}
            policy.displayModerates = nil
            core.calendar:data(true)[key] = nil
        end
    end
    -- The own road at level 60: some places done, some from a raid already.
    local function road()
        local addon, core = Fixtures.context.addon, ui.core
        local me = core.character
        squadFit(1, me)
        local fit = addon.Squads.of(core).fits[me].fit
        fit.percent, fit.beaten = 79, {}
        local PreRaid = addon.PreRaid
        local worn = { ShoulderSlot = 12927, Trinket0Slot = 11815, BackSlot = 13340 }
        for _, slot in ipairs({ "Head", "Neck", "Chest", "Hands", "Legs", "Finger1", "SecondaryHand" }) do
            worn[slot .. "Slot"] = PreRaid.piece("warriorFury", slot .. "Slot")
        end
        for _, slot in ipairs({ "WristSlot", "FeetSlot" }) do
            worn[slot] = PreRaid.raidPiece("warriorFury", slot)
        end
        local equipment, owned = {}, {}
        for slot, id in pairs(worn) do
            equipment[slot], owned[id] = { id = id }, "worn"
        end
        owned[19107] = "bank"
        fit.gaps = { { slot = "ShoulderSlot", id = PreRaid.piece("warriorFury", "ShoulderSlot") } }
        local read, api = core.profiles.localProfile, core.platform.api
        local count = api.C_Item.GetItemCount
        core.profiles.localProfile = function()
            return { equipment = equipment }
        end
        api.C_Item.GetItemCount = function(id, bank)
            return bank and owned[id] == "bank" and 1 or 0
        end
        core.settings.wishMode = "pre"
        ui.bisRoad:wishesChanged()
        ui.bisRoad:open("gear")
        ui.bisRoad.refresh = function() end
        core.profiles.localProfile, api.C_Item.GetItemCount = read, count
        addon.Squads.of(core).fits = {}
    end
    -- The saved pieces with their real names: some followed, some at rest. The
    -- places come from the catalogues.
    local wished = {
        { 12927, "Dark Warder's Pauldrons", 3 },
        { 11815, "Hand of Justice", 3 },
        { 11726, "Savage Gladiator Chain", 4 },
        { 13164, "Heart of Wyrmthalak", 3 },
        { 12587, "Eye of Rend", 3 },
        { 13965, "Blackhand's Breadth", 3 },
        { 15063, "Devilsaur Gauntlets", 3 },
        { 12640, "Lionheart Helm", 4 },
        { 19325, "Don Julio's Band", 4 },
        { 11784, "Ironfoe", 4 },
        { 13340, "Cape of the Black Baron", 3 },
        { 871, "Flurry Axe", 4 },
        { 13098, "Painweaver Band", 3 },
    }
    local bearNames = {
        [226798] = "Feralheart Pauldrons",
        [226797] = "Feralheart Waistguard",
        [226803] = "Feralheart Treads",
        [16718] = "Wildheart Spaulders",
        [16716] = "Wildheart Belt",
        [16715] = "Wildheart Boots",
    }
    --- `tab` of Percorso BIS with the first `followed` of `count` pieces followed.
    local function wishes(tab, count, followed, after, bare, pad)
        return function()
            local addon, core = Fixtures.context.runtime, ui.core
            local view = pad and ui.bisRoadPad or ui.bisRoad
            local at = core.platform:serverTime()
            local items, owned = {}, addon.ItemSteps.owned
            local name, quality = core.platform.api.C_Item.GetItemNameByID, addon.Theme.itemQuality
            local real = {}
            for index = 1, count do
                local row = wished[index]
                real[row[1]] = row
                items[row[1]] = { at = at - index * 600, followed = index <= followed and index or nil }
            end
            -- `bare`: nothing of the lists is owned, as for a new character.
            local costs = addon.PieceCosts
            local held = costs.held
            addon.ItemSteps.owned = function(owner, id)
                return not bare and not real[id] and owned(owner, id) or nil
            end
            costs.held = bare and function()
                return 0
            end or held
            core.platform.api.C_Item.GetItemNameByID = function(id)
                return bearNames[id] or real[id] and real[id][2] or name and name(id)
            end
            addon.Theme.itemQuality = function(id)
                return real[id] and real[id][3] or quality(id)
            end
            core.settings.wishes = { [core.character] = { items = items, changed = at } }
            local others, shared = {}, {}
            for guid in pairs(core.roster.members) do
                others[#others + 1] = guid ~= core.character and guid or nil
            end
            table.sort(others)
            for index, id in ipairs({ 11815, 13164, 13164 }) do
                shared[others[index]] = { at = at, heard = at, ids = { id } }
            end
            core.guild.wishes = shared
            squadFit(1, core.character)
            view:open(tab)
            view:wishesChanged()
            if after then
                after(core)
            end
            client.settle()
            view.refresh = function() end
            for _, shown in pairs(view.pages or {}) do
                shown.draw = function() end
            end
            core.settings.wishes, core.guild.wishes, core.settings.wishMode = nil, nil, nil
            addon.ItemSteps.owned, addon.Theme.itemQuality = owned, quality
            costs.held = held
            core.platform.api.C_Item.GetItemNameByID = name
            addon.Squads.of(core).fits = {}
        end
    end
    -- A list of the page of the joystick, for a bear of level 60.
    function Fixtures.bearRoad(tab)
        wishes("todo", 0, 0, function(core)
            local member = core.roster.members[core.character]
            local class = member.classID
            member.classID = 11
            ui.bisRoadPad:chooseBuild("feralBear")
            ui.bisRoadPad:choose(tab)
            client.settle()
            member.classID = class
        end, true, true)()
    end
    page("bis-percorso", "bisRoad", { wishes("todo", 13, 9) })
    page("bis-percorso-raid", "bisRoad", {
        wishes("todo", 13, 9, function(core)
            core.settings.wishMode = "raid"
            ui.bisRoad:wishesChanged()
        end),
    })
    page("bis-percorso-vuoto", "bisRoad", { wishes("todo", 0, 0) })
    for name, id in pairs({ catena = 226868, real = 272440 }) do
        page("progressione-equipaggiamento-guida-" .. name, "upgrades", {
            function()
                ui.upgrades:openGuide(id)
                client.settle()
            end,
        }, upgradesReady)
    end
    -- The reward of a chain (Thrall's Resolve): a quest to take inside a
    -- dungeon, one in progress, the last one to hand in.
    for name, state in pairs({
        prendere = { done = 3982 },
        corso = { done = 4002, [4003] = "active" },
        consegna = { done = 4003, [4004] = "ready" },
        -- Penelope's Rose, whose giver shows nothing; then a quest of the world.
        nascosta = { done = 0, item = 15805 },
        svolta = { done = 0, item = 15805, [5382] = "active" },
    }) do
        local saved, owned
        page("progressione-equipaggiamento-guida-missione-" .. name, "upgrades", {
            function()
                local api = ui.core.platform.api
                owned = api.C_Item.GetItemCount
                api.C_Item.GetItemCount = function()
                    return 0
                end
                saved = api.C_QuestLog
                api.C_QuestLog = setmetatable({
                    IsQuestFlaggedCompleted = function(quest)
                        return quest >= 3900 and quest <= state.done
                    end,
                    IsOnQuest = function(quest)
                        return state[quest] ~= nil
                    end,
                    ReadyForTurnIn = function(quest)
                        return state[quest] == "ready"
                    end,
                    GetQuestObjectives = function()
                        return { { type = "event", text = "Speak with Princess Moira Bronzebeard: 0/1" } }
                    end,
                }, { __index = saved })
                ui.upgrades:openGuide(state.item or 12544)
                client.settle()
            end,
        }, upgradesReady)
        list[#list].after = function()
            ui.core.platform.api.C_QuestLog = saved
            ui.core.platform.api.C_Item.GetItemCount = owned
        end
    end
    -- The road of a build that is not in play.
    page("bis-altra-build", "bisRoad", {
        wishes("todo", 0, 0, function(core)
            local member = core.roster.members[core.character]
            local class = member.classID
            member.classID = 11
            ui.bisRoad:chooseBuild("feralBear")
            member.classID = class
        end, true),
    })
    -- At level 56: the levels to reach between what can be done, then a level
    -- before everything and its detail.
    for name, level in pairs({ ordine = 56, sali = 30, ["dettaglio-livello"] = 56 }) do
        page("bis-" .. name, "bisRoad", {
            wishes("todo", 0, 0, function(core)
                local member = core.roster.members[core.character]
                local class, own = member.classID, member.level
                member.classID, member.level = 11, level
                ui.bisRoad:chooseBuild("feralBear")
                if name == "dettaglio-livello" then
                    ui.bisRoad.pages.todo:showDetail("step:level:58")
                end
                client.settle()
                member.classID, member.level = class, own
            end, true),
        })
    end
    -- The detail of a card: a dungeon, the chain, the Real, a reputation.
    for name, key in pairs({
        dungeon = "step:lowerBlackrockSpire",
        passi = "step:lowerBlackrockSpire",
        catena = "errand:chain:",
        real = "errand:reals:",
        reputazione = "errand:standing:529",
    }) do
        page("bis-dettaglio-" .. name, "bisRoad", {
            wishes("todo", 0, 0, function(core)
                local member = core.roster.members[core.character]
                local class = member.classID
                member.classID = 11
                ui.bisRoad:chooseBuild("feralBear")
                member.classID = class
                ui.bisRoad.pages.todo:showDetail(key)
                if name == "passi" then
                    client.settle()
                    ui.bisRoad.pages.todo.detail.scroll:SetVerticalScroll(420)
                end
            end, true),
        })
    end
    -- Below the last level, and without talents.
    for state, name in pairs({ level = "bis-percorso-livello", build = "bis-percorso-senza-build" }) do
        page(name, "bisRoad", {
            wishes("todo", 0, 0, function(core)
                local member = core.roster.members[core.character]
                local level = member.level
                member.level = 46
                Fixtures.context.addon.Squads.of(core).fits[core.character] =
                    { state = state, at = math.huge, build = state == "level" and "warriorFury" or nil }
                ui.bisRoad:wishesChanged()
                member.level = level
            end),
        })
    end
    local one = { "barrowDeeps" }
    Fixtures.goals = {
        dated = rosters({ "onyxiasLair" }, "in", true),
        squad = squad(true),
        ready = squad(true, false, true),
        ten = rosters({ "barrowDeeps" }, "in", true),
        plain = rosters({ "barrowDeeps", "dungeon" }, "in", true),
        none = rosters({}, nil, true),
    }
    for _, view in ipairs({
        { "obiettivi", rosters({}, nil, true) },
        { "obiettivi-nessuno", rosters({}, nil, false) },
        { "obiettivi-roster", rosters(one, nil, false) },
        {
            "obiettivi-roster-ufficiale",
            rosters(one, "in", true, function(view)
                view.proposals.open = true
                view:refresh()
            end),
        },
        {
            "obiettivi-orari",
            rosters(one, "asked", false, function(view)
                view.week.open = true
                view:refresh()
            end),
        },
        { "obiettivi-tre", rosters({ "barrowDeeps", "onyxiasLair", "dungeon" }, "in", true) },
        {
            "obiettivi-nuovo",
            rosters(one, "in", true, function(view)
                view:openForm(nil)
            end),
        },
        {
            "obiettivi-modifica",
            rosters(one, "in", true, function(view)
                view:openForm(view.shown.roster)
            end),
        },
    }) do
        local undo
        page(view[1], "goals", {
            function()
                undo = view[2]()
            end,
        })
        list[#list].after = function()
            undo()
        end
    end
    page("bis-manca", "bisRoad", { road })
    page("obiettivi-squadra", "goals", { rosters({ "onyxiasLair" }, "in", false), squad(false) })
    page("obiettivi-squadra-ufficiale", "goals", { rosters({ "onyxiasLair" }, "in", true), squad(true) })
    page("obiettivi-pronti", "goals", { rosters({ "barrowDeeps" }, "in", true), squad(true, false, true) })
    page("obiettivi-entrata", "goals", { rosters({ "onyxiasLair" }, "in", true), squad(true, true) })
    list[#list].after = Fixtures.noEntries
    -- The board of who leads the guild, with a guild larger than the fixtures'.
    local function quadro(days, change)
        return function()
            local addon, view = Fixtures.context.addon, ui.stage and ui.guildBoardPad or ui.guildBoard
            local function member(name, class, level)
                return { guid = name, target = name, classID = class, level = level }
            end
            local people = {
                member("Tarhan", 11, 45),
                member("Nerisse", 8, 49),
                member("Karnok", 4, 52),
                member("Muzio Visconti", 11, 58),
                member("Thalya", 5, 54),
                member("Zulrin", 3, 60),
                member("Gorzak", 1, 60),
                member("Drazgul", 9, 47),
                member("Mokra", 7, 56),
                member("Sharnak", 1, 51),
            }
            local PreRaid, places = addon.PreRaid, addon.PreRaidData.slots
            local at = Fixtures.context.core and Fixtures.context.core.platform:serverTime()
                or view.core.platform:serverTime()
            local function move(name, class, level, to, from, stay)
                return {
                    guid = name,
                    name = name,
                    class = class,
                    level = level,
                    from = at - from * 86400,
                    to = at - to * 86400,
                    came = stay and { at - (from + stay) * 86400, at - (to + stay) * 86400 } or nil,
                }
            end
            local rows, under = {}, {}
            for index, entry in ipairs({
                { "Ormak", 7, "shamanRestoration", "HEALER", { 1, 2, 5, 6, 7, 12, 15 }, 61 },
                { "Zulrin", 3, "hunterMarksman", "DAMAGER", { 1, 2, 4, 5, 10, 14 }, 66 },
                { "Gorzak", 1, "warriorProtection", "TANK", { 9, 15, 17, 1, 16 }, 72 },
                { "Velna", 5, "priestHoly", "HEALER", { 4, 9, 15, 17 }, 78 },
                { "Skarn", 4, "rogueCombat", "DAMAGER", { 7, 13, 14 }, 84 },
                { "Ismara", 8, "mageFrost", "DAMAGER", { 2 }, 93 },
            }) do
                local gaps = {}
                for place, slot in ipairs(entry[5]) do
                    gaps[place] = {
                        slot = places[slot],
                        id = PreRaid.piece(entry[3], places[slot]),
                        own = place ~= 2 and PreRaid.piece("retribution", places[slot]) or nil,
                        held = ({ "worn", "bags", "bank" })[place % 3 + 1],
                        percent = 9,
                    }
                end
                rows[index] = {
                    member = member(entry[1], entry[2], 60),
                    role = entry[4],
                    percent = entry[6],
                    gaps = gaps,
                    need = #gaps,
                    at = at - index * index * 5000,
                }
            end
            for index, entry in ipairs({
                { 1, 2, 5 },
                { 2, 1, 4 },
                { 8, 0, 4 },
                { 3, 0, 3 },
                { 4, 0, 2, 4 },
                { 9, 0, 0, 3 },
            }) do
                local person = people[entry[1]]
                under[index] = {
                    member = person,
                    level = person.level,
                    empty = entry[2],
                    old = entry[3],
                    taken = entry[4],
                    need = entry[2] + entry[3],
                }
            end
            local data = {
                days = days,
                active = days == 7 and 34 or 51,
                total = 63,
                known = 22,
                runs = { count = days == 7 and 14 or 46, together = days == 7 and 9 or 27 },
                raids = {
                    done = days == 7 and 0 or 3,
                    planned = 2,
                    reset = days == 7 and 1797480000 or nil,
                },
                orders = {
                    delivered = days == 7 and 11 or 38,
                    unassigned = 2,
                    waiting = 2,
                },
                gear = {
                    rows = rows,
                    total = 9,
                    unknown = {
                        { member = member("Grishka", 9, 60), reason = "pvp" },
                        { member = member("Rukthar", 7, 60), reason = "profile" },
                        { member = member("Brukk", 1, 60), reason = "old" },
                    },
                },
                under = under,
                help = view.board:help(rows),
                roles = {
                    { low = 1, high = 39, TANK = 0, HEALER = 1, DAMAGER = 3 },
                    { low = 40, high = 49, TANK = 0, HEALER = 1, DAMAGER = 2 },
                    { low = 50, high = 59, TANK = 1, HEALER = 1, DAMAGER = 4 },
                    { low = 60, high = 60, TANK = 2, HEALER = 4, DAMAGER = 7 },
                },
                crafts = {
                    { id = 333, count = 0, rank = 265, member = people[2] },
                    { id = 202, count = 1, rank = 300, member = people[7] },
                    { id = 164, count = 1, rank = 300, member = people[10] },
                    { id = 171, count = 2, rank = 300, member = people[9] },
                    { id = 197, count = 3, rank = 300, member = people[5] },
                    { id = 165, count = 4, rank = 300, member = people[4] },
                },
                moves = {
                    since = at - 90 * 86400,
                    days = days,
                    new = 7,
                    stayed = 5,
                    came = {
                        move("Gorzak", 1, 60, 1, 1),
                        move("Nerisse", 8, 49, 3, 5),
                        move("Karnok", 4, 52, 6, 6),
                    },
                    left = { move("Vashnik", 9, 41, 2, 4, 12) },
                },
                watch = {
                    { key = "squad", raid = "onyxiasLair", check = "access", count = 14, total = 20 },
                    { key = "orders", count = 2 },
                    { key = "alone", member = people[1] },
                    { key = "away", member = people[8], days = 9 },
                },
            }
            if change then
                change(data, addon)
            end
            view.board.read = function()
                return data
            end
            view.days = days
            view:draw()
        end
    end
    Fixtures.guildState = quadro(7)
    page("quadro", "guildBoard", { quadro(7) })
    page("quadro-entrate", "guildBoard", {
        quadro(7),
        function()
            ui.guildBoard.scroll:SetVerticalScroll(560)
        end,
    })
    page("quadro-mese", "guildBoard", { quadro(30), "Tutti (6)" })
    page("quadro-gildano", "guildBoard", {
        quadro(7),
        function()
            ui.guildBoard.gear.rows[1]:Click()
        end,
    })
    page("quadro-vuoto", "guildBoard", {
        quadro(7, function(data)
            data.gear = { rows = {}, unknown = {}, total = 0 }
            data.under, data.help, data.watch = {}, {}, {}
            for _, craft in ipairs(data.crafts) do
                craft.count, craft.rank, craft.member = 0, 0, nil
            end
        end),
    })
    -- The recruiting campaign, on the guild of the fixtures.
    local function campaign(screen, change)
        return function()
            local stage = Fixtures.recruiting(ui.core, true)
            stage.cases.recruitingPage(stage)
            stage.cases.recruitingPast(stage)
            stage.cases.recruitingYields(stage)
            if change then
                change(ui.core.recruiting, stage)
            end
            local view = ui.recruiting
            view.screen = screen
            view:refresh()
        end
    end
    local function recruitPage(name, screen, change)
        page(name, "recruiting", { campaign(screen, change) })
        list[#list].after = Fixtures.recruitingOver(ui)
    end
    recruitPage("reclutamento-persone", "people")
    recruitPage("reclutamento-contatti", "contacts")
    recruitPage("reclutamento-conversazione", "contacts", function(service)
        for _, contact in pairs(service:contacts()) do
            if contact.lines then
                ui.recruiting.reading = contact
            end
        end
    end)
    recruitPage("reclutamento-numeri", "numbers")
    recruitPage("reclutamento-testi", "texts")
    recruitPage("reclutamento-modifiche", "changes")
    recruitPage("reclutamento-ferma", "contacts", function(service)
        service.campaign, service.joined = nil, nil
        service:table("contacts", true)["korvash"] = nil
    end)
    recruitPage("reclutamento-stile", "people", function(service)
        service.joined = nil
        service:data().edits = nil
        service:resetTexts()
        ui.recruitHud.choosing = "join"
    end)
    local function pastCampaigns(open, screen)
        page(
            screen and "quadro-rendimento" or open and "quadro-campagna" or "quadro-campagne",
            "guildBoard",
            {
                campaign("people"),
                function()
                    ui.guildBoard.screen = "recruiting"
                    ui.guildBoard:draw()
                    local view = ui.guildBoard.recruit
                    view.open = open and ui.core.recruiting:pastList()[1] or nil
                    view.screen = screen or "list"
                    view:refresh()
                end,
            }
        )
        list[#list].after = Fixtures.recruitingOver(ui)
    end
    pastCampaigns(false)
    pastCampaigns(true)
    pastCampaigns(false, "yield")
    local function cerca(text)
        return function()
            local view = ui.search
            view.field:SetText(text)
            view:draw()
            for _ = 1, 60 do
                view.index:advance()
            end
            -- The group finder of the previews knows four dungeons only.
            view.index:expedition("upperBlackrockSpire")
            view.index.expeditions.upperBlackrockSpire = { id = 105, name = "Upper Blackrock Spire" }
            view:draw()
        end
    end
    page("cerca", "search")
    page("cerca-risultati", "search", { cerca("ma") })
    page("cerca-dungeon", "search", { cerca("ubrs") })
    page("cerca-sigla", "search", { cerca("sm") })
    page("cerca-capitolo", "search", { cerca("talenti") })
    page("cerca-nulla", "search", { cerca("qwzx") })
    page("avventure-gruppi", "groups")
    local function scholomance()
        for _, entry in ipairs(ui.core.groups:list("dungeon", ui.core.platform:serverTime())) do
            if not entry.own then
                ui.groups:select(entry.key)
            end
        end
    end
    -- The board as a member of another level sees it, or once they answered.
    local function boardAt(level)
        return function()
            local service = ui.core.groups
            service.level = function()
                return level
            end
            ui.groups:refresh()
            ui.groups.refresh = function() end
            service.level = nil
        end
    end
    page("avventure-gruppi-livello-basso", "groups", { boardAt(16) })
    page("avventure-gruppi-risposto", "groups", {
        function()
            local service, key = ui.core.groups, ui.groups.best.key
            service:setInterest(key, true)
            ui.groups:refresh()
            ui.groups.refresh = function() end
            service:setInterest(key, false)
        end,
    })
    page("avventure-gruppi-dungeon", "groups", { "Dungeon" })
    page("avventure-gruppi-dettaglio", "groups", { "Aiuto per missioni", "Legends of Maraudon" })
    page("avventure-gruppi-dettaglio-dungeon", "groups", { scholomance })
    page("avventure-gruppi-nuova", "groups", { "Crea un gruppo", "Missioni in gruppo" })
    page("avventure-gruppi-nuova-aiuto", "groups", { "Crea un gruppo", "Aiuto per missioni" })
    page("avventure-gruppi-nuova-dungeon", "groups", {
        "Crea un gruppo",
        function()
            local draft = ui.groups.dungeonDraft
            Fixtures.context.addon.DungeonDraftView.select(ui.groups, draft.activities[1])
            ui.groups:refresh()
        end,
    })
    local function chooseQuests()
        ui.groups.input.allDungeons = true
        ui.groups:refresh()
        for _, activity in ipairs(ui.groups.dungeonDraft.activities) do
            if activity.name:find("Maraudon", 1, true) then
                Fixtures.context.addon.DungeonDraftView.select(ui.groups, activity)
                break
            end
        end
        ui.groups:refresh()
        ui.groups:pickQuests()
    end
    page("avventure-gruppi-missioni", "groups", { "Crea un gruppo", chooseQuests })
    page("avventure-gruppi-missioni-cerca", "groups", {
        "Crea un gruppo",
        chooseQuests,
        function()
            ui.groups.questChoice.search:SetText("a")
        end,
    })
    page("avventure-gruppi-missioni-aiuto", "groups", {
        "Crea un gruppo",
        "Aiuto per missioni",
        "Scegli una missione dal diario",
    })
    page("avventure-gruppi-nuova-campi", "groups", { "Crea un gruppo", "Campi di battaglia" })
    page("eventi-calendario", "calendar", { "Mese" })
    page("eventi-calendario-settimana", "calendar", { "Settimana" })
    page("eventi-calendario-agenda", "calendar")
    page("eventi-calendario-dettaglio", "calendar", { "Mese", "Dettagli" })
    page("eventi-calendario-nuovo", "calendar", { "Nuovo evento" })
    page("eventi-calendario-evento", "calendar", { "Riunione di gilda" })
    -- An event led by another member. `roles` has a letter for each member who
    -- comes, and `answer` is the player's own, "CT" for a confirmed tank. Who is
    -- not in the small guild of the previews is made up while the page is drawn.
    local function gathering(changes, roles, answer, show)
        return function()
            local addon, core = Fixtures.context.addon, ui.core
            local at, me = core.platform:serverTime(), core.character
            local named, guests, people = core.roster.members, {}, {}
            for _, member in ipairs(core.roster.namedMembers) do
                people[#people + 1] = member.guid ~= me and member.guid or nil
            end
            for index = #people + 1, #roles do
                local guid = ("Player-1-%08X"):format(0xB0000 + index)
                people[index], guests[index] = guid, guid
                named[guid] = {
                    guid = guid,
                    name = "Ospite",
                    target = "Ospite Numero" .. index,
                    classID = index % 9 + 1,
                }
            end
            local start = addon.CalendarDate.midnight(at) + 8 * 86400 + 20 * 3600
            local event = {
                id = ("d"):rep(16),
                owner = people[3],
                actor = people[3],
                kind = "raid",
                title = "Onyxia's Lair",
                location = "Onyxia's Lair, Dustwallow Marsh",
                description = "Portate pozioni di resistenza al fuoco.",
                created = at - 90000,
                changed = at - 90000,
                revision = 1,
                start = start,
                cutoff = start - 3600,
                duration = 120,
                capacity = 10,
                minimum = 0,
                maximum = 0,
                tanks = 2,
                healers = 3,
                damage = 5,
                cancelled = false,
            }
            for name, value in pairs(changes) do
                event[name] = value
            end
            local record = { origin = event, current = event, responses = {}, decisions = {} }
            local function respond(guid, status, role, since)
                record.responses[guid] =
                    { actor = guid, status = status, role = role, at = at - since, revision = 1 }
            end
            for index = 1, #roles do
                respond(people[index], "C", roles:sub(index, index), 9000 - index)
            end
            if answer then
                respond(me, answer:sub(1, 1), answer:sub(2), 60)
            end
            local key, data = addon.CalendarEvent.key(event.owner, event.id), core.calendar:data(true)
            data[key] = record
            show(key, function()
                data[key] = nil
                for _, guid in pairs(guests) do
                    named[guid] = nil
                end
            end)
        end
    end
    Fixtures.gathering = gathering
    -- Its page, that stays as it is drawn.
    local function opened(key, finish)
        ui.calendar:openEvent(key)
        client.settle()
        ui.calendar:refresh()
        ui.calendar.refresh = function() end
        finish()
    end
    page("evento-raid", "calendar", { gathering({ minimum = 58 }, "THDDDDD", nil, opened) })
    page("evento-raid-risposto", "calendar", { gathering({ minimum = 58 }, "THDDDDD", "CT", opened) })
    page("evento-raid-in-attesa", "calendar", { gathering({}, "THDDDDD", "CD", opened) })
    local full = {
        title = "Hyjal Summit",
        location = "Hyjal Summit",
        capacity = 40,
        tanks = 4,
        healers = 10,
        damage = 26,
    }
    page("evento-raid-da-40", "calendar", { gathering(full, "TTTHHHHHHHDDDDDDDDDDDDDDDDDDD", "UH", opened) })
    -- Its day in the month, with a square for each place.
    page("eventi-calendario-raid-da-40", "calendar", {
        gathering(full, "TTTHHHHHHHDDDDDDDDDDDDDDDDDDD", nil, function(key, finish)
            local view, dates = ui.calendar, Fixtures.context.addon.CalendarDate
            local start = view.core.calendar:data()[key].current.start
            view.mode, view.day = "month", dates.midnight(dates.toRome(start))
            view:refresh()
            view.refresh = function() end
            finish()
        end),
    })
    local party =
        { kind = "social", title = "Festa in taverna", tanks = 0, healers = 0, damage = 0, capacity = 40 }
    page("evento-festa", "calendar", { gathering(party, "DDDDDDDDDD", nil, opened) })
    -- The loot of a raid: who has reserved what, and the rules of who organizes.
    local function reserves(screen, options)
        options = options or {}
        return gathering(
            { title = options.title or "The Barrow Deeps", location = options.title or "The Barrow Deeps" },
            "THHDDDDDD",
            options.answer ~= "" and (options.answer or "CD") or nil,
            function(key, finish)
                local view, core = ui:pageView("calendar"), ui.core
                local at, record = core.platform:serverTime(), core.calendar:data()[key]
                local event, addon = record.current, Fixtures.context.addon
                if options.mine then
                    event.owner, event.actor = core.character, core.character
                end
                if options.near then
                    event.start, event.cutoff = at + 600, at + 300
                    event.changed = at - 90000
                end
                local loot = {}
                record.loot = loot
                if not options.empty then
                    loot.S = {
                        slot = "S",
                        actor = event.owner,
                        at = at - 80000,
                        revision = 1,
                        raid = options.raid or "barrowDeeps",
                    }
                    loot.S.hidden, loot.S.count = options.hidden, options.count
                    local best, people = view:bestPieces(), {}
                    local wanted, others = {}, {}
                    for _, id in ipairs(addon.DungeonCatalogue.lootGroups("barrowDeeps").items) do
                        table.insert(best[id] and best[id] ~= "pre" and wanted or others, id)
                    end
                    for guid in pairs(record.responses) do
                        people[#people + 1] = guid
                    end
                    table.sort(people)
                    for index, guid in ipairs(people) do
                        local items = { wanted[index % 3 + 1] or others[index], others[index * 7] }
                        if index % 4 ~= 0 or guid == core.character then
                            if guid == core.character then
                                items = options.free and {}
                                    or { wanted[1], options.free == nil and others[14] or nil }
                            end
                            loot["V" .. guid] = {
                                slot = "V" .. guid,
                                target = guid,
                                actor = guid,
                                at = at - 7000,
                                revision = 1,
                                items = items,
                            }
                        end
                    end
                    for index, reason in ipairs({ "L", "T" }) do
                        local id = others[#others - index * 3]
                        loot["H" .. id] = {
                            slot = "H" .. id,
                            item = id,
                            reason = reason,
                            actor = event.owner,
                            at = at - 70000,
                            revision = 1,
                        }
                        loot["N" .. id] = index == 2
                                and {
                                    slot = "N" .. id,
                                    piece = id,
                                    heir = people[2],
                                    actor = event.owner,
                                    at = at - 69000,
                                    revision = 1,
                                }
                            or nil
                    end
                end
                view.key = key
                if options.home then
                    -- Made here when no page of the calendar came before.
                    view.pane:Hide()
                    ui.dashboard:refresh(true)
                    ui.dashboard.refresh = function() end
                    return finish()
                end
                view.reserveFor = options.other and event.owner or nil
                view.screen, view.message = screen, nil
                view:refresh()
                if options.filter then
                    view.reserveFilter = options.filter
                end
                client.settle()
                view:refresh()
                if options.after then
                    options.after(view)
                end
                view.refresh = function() end
                finish()
            end
        )
    end
    -- What the evening was, once it is over.
    local function evening(options)
        local title = options.title or "The Barrow Deeps"
        return gathering({ title = title, location = title }, "TTHHHDDDD", "CD", function(key, finish)
            local view = ui:pageView("calendar")
            Fixtures.pastEvening(ui.core, key, options)
            view.key, view.screen, view.message = key, "report", nil
            view:refresh()
            client.settle()
            view:refresh()
            view.refresh = function() end
            Fixtures.noEvening(ui.core)
            finish()
        end)
    end
    page("raid-resoconto", "calendar", { evening({ mine = true }) })
    page("raid-resoconto-assente", "calendar", { evening({ away = true }) })
    page("raid-resoconto-onyxia", "calendar", { evening({ title = "Onyxia's Lair", raid = "onyxiasLair" }) })
    -- Half an hour before: what the player has along, and who comes for who organizes.
    local function before(screen, options)
        local title = "The Barrow Deeps"
        return gathering({ title = title, location = title }, "TTHHHDDDD", "CD", function(key, finish)
            local view = ui:pageView("calendar")
            Fixtures.hourBefore(ui.core, key, options)
            view.key, view.screen, view.message = key, screen, nil
            view:refresh()
            client.settle()
            view:refresh()
            view.refresh = function() end
            Fixtures.noHourBefore(ui.core)
            finish()
        end)
    end
    page("raid-prima", "calendar", { before("detail", {}) })
    page("raid-prima-rotto", "calendar", { before("detail", { broken = true }) })
    page("raid-prima-chi", "calendar", { before("lineup", { mine = true }) })
    page("raid-prima-membro", "calendar", { before("lineup", {}) })
    page("raid-soft-reserve", "calendar", { reserves("reserves", { free = false }) })
    page("raid-soft-reserve-bottino", "calendar", { reserves("reserves", { filter = "all" }) })
    page(
        "raid-soft-reserve-prenotati",
        "calendar",
        { reserves("reserves", { filter = "taken", hidden = true }) }
    )
    page("raid-soft-reserve-chiuse", "calendar", { reserves("reserves", { near = true, filter = "taken" }) })
    page("raid-soft-reserve-nessun-raid", "calendar", { reserves("reserves", { empty = true }) })
    page("raid-soft-reserve-altro", "calendar", { reserves("reserves", { mine = true, other = true }) })
    page("raid-regole", "calendar", { reserves("rules", { mine = true }) })
    page("raid-regole-vuote", "calendar", { reserves("rules", { mine = true, empty = true }) })
    page("raid-evento-con-reserve", "calendar", { reserves("detail", { mine = true }) })
    -- Before the raid, under the answer.
    page("raid-prima-senza-risposta", "calendar", { reserves("detail", { answer = "" }) })
    page("raid-prima-da-scegliere", "calendar", { reserves("detail", { free = true }) })
    page("raid-prima-in-riserva", "calendar", { reserves("detail", { free = true, answer = "RD" }) })
    page("raid-prima-chiuse", "calendar", { reserves("detail", { near = true }) })
    page("raid-prima-onyxia", "calendar", {
        reserves("detail", { free = true, title = "Onyxia's Lair", raid = "onyxiasLair" }),
    })
    page("raid-prima-in-fondo", "calendar", {
        reserves("detail", {
            free = true,
            title = "Onyxia's Lair",
            raid = "onyxiasLair",
            after = function(view)
                view.answerScroll:SetVerticalScroll(300)
            end,
        }),
    })
    page("home-soft-reserve", "overview", { reserves("detail", { free = true, home = true }) })
    page("raid-nuovo-evento", "calendar", {
        function()
            ui.calendar:plan("barrowDeeps")
        end,
    })
    -- The form with a dungeon, and with all that is under "Altre opzioni".
    page("evento-dungeon", "calendar", {
        function()
            ui.calendar:plan("maraudon")
        end,
    })
    page("evento-dungeon-opzioni", "calendar", {
        function()
            ui.calendar:plan("maraudon")
            local form = ui.calendar.form
            form.more, form.patternIndex, form.customCutoff = true, 1, true
            form:refresh()
            form.main.scroll:SetVerticalScroll(260)
        end,
    })
    page("evento-dalla-pagina-del-dungeon", "activities", {
        function()
            ui:navigate("activities", nil, { dungeonKey = "maraudon" })
        end,
    })
    page("evento-sociale", "calendar", {
        function()
            ui.calendar:openForm()
            ui.calendar.form:chooseKind("social")
            ui.calendar.form:refresh()
        end,
    })
    page("evento-annullato", "calendar", { gathering({ cancelled = true }, "THD", "CT", opened) })
    -- The agenda with a raid that needs people, one the player comes to and one
    -- where the seats are over.
    for name, answer in pairs({ rispondi = false, ["ci-sei"] = "CT", ["in-attesa"] = "CD" }) do
        page("eventi-calendario-agenda-" .. name, "calendar", {
            gathering({ minimum = 58 }, "THDDDDD", answer or nil, function(_, finish)
                ui.calendar:refresh()
                ui.calendar.refresh = function() end
                finish()
            end),
        })
    end
    -- Panoramica with all that may wait for the player: a raid that needs people
    -- (the other events have an answer), better pieces in the bags, a version.
    page("home-da-fare", "overview", {
        gathering({ minimum = 58 }, "THDDDDD", nil, function(key, finish)
            local core, home = ui.core, ui.dashboard
            local release, me, answers = core.release, core.character, {}
            for other, record in pairs(core.calendar:data()) do
                if other ~= key and not record.responses[me] then
                    record.responses[me] =
                        { actor = me, status = "C", role = "D", at = record.current.created, revision = 1 }
                    answers[#answers + 1] = record.responses
                end
            end
            local major, minor = release.current.text:match("^(%d+)%.(%d+)")
            local latest = release.latest
            release.latest = Fixtures.context.addon.Release.parse(("%d.%d.0"):format(major, minor + 1))
            home:refresh(true)
            home.refresh = function() end
            release.latest = latest
            for _, responses in ipairs(answers) do
                responses[me] = nil
            end
            finish()
        end),
    })
    -- Panoramica of who follows nothing in a guild where nothing goes on, and
    -- before the first reading has anything to propose.
    local function bareHome(followed, reading)
        return function()
            local core, home = ui.core, ui.dashboard
            local kept = {}
            local function replace(object, key, value)
                kept[#kept + 1] = { object, key, rawget(object, key) }
                object[key] = value
            end
            replace(core.settings, "followed", { [core.character] = followed })
            replace(home, "gather", function()
                return { available = {}, working = 0, events = {}, signals = {}, groups = {}, crafted = {} }
            end)
            replace(core.announcements, "list", function()
                return {}
            end)
            replace(home, "drawWaiting", function(_, _, top)
                for _, row in ipairs(home.waiting or {}) do
                    row:Hide()
                end
                return top
            end)
            if reading then
                replace(home.guides, "advice", function()
                    return {}
                end)
                replace(home.guides, "automatic", function()
                    return {}
                end)
                replace(core.activities, "snapshot", function()
                    return nil, true
                end)
            end
            -- The view before may have stopped the page.
            home.refresh = nil
            home:refresh(true)
            home.refresh = function() end
            for _, entry in ipairs(kept) do
                entry[1][entry[2]] = entry[3]
            end
        end
    end
    page("home-in-lettura", "overview", { bareHome(nil, true) })
    -- A character of level 24 with the addon just installed.
    page("home-primi-passi", "overview", {
        function()
            local core = ui.core
            local record, zone = core.private:record(), 1442
            local snapshot = core.activities:snapshot()
            local inventory, bank = record.farmInventory, record.bank
            local level, snapshotOf = core.groups.level, core.activities.snapshot
            local steps, api = core.settings.firstSteps, core.platform.api
            local unitXP, unitMax = api.UnitXP, api.UnitXPMax
            record.farmInventory, record.bank = nil, nil
            local discord = core.discord
            core.discord = setmetatable({
                ownName = function()
                    return ""
                end,
            }, { __index = discord })
            core.settings.firstSteps = {}
            core.groups.level = function()
                return 24
            end
            api.UnitXP, api.UnitXPMax =
                function()
                    return 70
                end, function()
                    return 100
                end
            local low = setmetatable({
                dungeons = {},
                zones = {
                    {
                        kind = "zone",
                        id = zone,
                        map = zone,
                        name = "Stonetalon Mountains",
                        low = 15,
                        high = 27,
                        potential = 15,
                    },
                },
            }, { __index = snapshot })
            core.activities.snapshot = function()
                return low
            end
            bareHome({})()
            core.activities.snapshot, core.groups.level = snapshotOf, level
            core.discord = discord
            core.settings.firstSteps, api.UnitXP, api.UnitXPMax = steps, unitXP, unitMax
            record.farmInventory, record.bank = inventory, bank
        end,
    })
    page("home-vuota", "overview", { bareHome({}) })
    -- Competizioni and Tornei open the one race in progress first; the list
    -- is one "Indietro" away.
    page("eventi-competizioni", "competitions")
    page("eventi-competizioni-dettaglio", "competitions", { "Gara di pesca d'inverno" })
    page("eventi-competizioni-storico", "competitions", { "Storico gare" })
    page("eventi-competizioni-nascosta", "competitions", { "Caccia nelle Paludi" })
    page("eventi-competizioni-nuova", "competitions", { "Nuova gara" })
    -- The loot of a fishing race: Thunder Bluff before any choice, then the
    -- suggested points where more water means more fish.
    local function fishing(zone, suggested)
        return function()
            local view = ui.competitions
            view:openForm()
            view.formZone = zone
            view:show("fishingLoot")
            if suggested then
                view.fishingLoot:useSuggested()
            end
        end
    end
    page("eventi-pesca-vuota", "competitions", { fishing(1456) })
    page("eventi-pesca-thunder-bluff", "competitions", { fishing(1456, true) })
    page("eventi-pesca-barrens", "competitions", { fishing(1413, true) })
    page("eventi-pesca-senza-dati", "competitions", { fishing(1418) })
    page(
        "eventi-competizioni-nuova-campi",
        "competitions",
        { "?Indietro", "Nuova gara", "Campi di battaglia" }
    )
    page("eventi-competizioni-nuova-zona", "competitions", {
        "?Indietro",
        "Nuova gara",
        function()
            ui.competitions.zoneChoice:Click()
        end,
    })
    page("eventi-competizioni-nuova-punti", "competitions", {
        "?Indietro",
        "Nuova gara",
        function()
            for index, id in ipairs({ 6291, 6303, 6308, 6361, 6358 }) do
                ui.competitions.rules:change(1, id, index * 2)
            end
            ui.competitions:refresh()
        end,
    })
    page("eventi-tornei", "tournaments")
    page("eventi-tornei-elenco", "tournaments", { "?Indietro" })
    page("eventi-tornei-dettaglio", "tournaments", { "?Indietro", "Torneo delle Vipere" })
    page("eventi-tornei-tappa", "tournaments", { "?Indietro", "Torneo delle Vipere", "Pesca a Orgrimmar" })
    page("eventi-tornei-nuovo", "tournaments", { "?Indietro", "Nuovo torneo" })
    page("tesoro", "treasury")
    page("tesoro-registro-vuoto", "awardLog")
    page("notifiche", "notifications")
    page("notifiche-lette", "notifications", { "?Segna tutte come lette", "?Segna lette" })
    page("notifiche-preferenze", "notificationSettings")
    -- This client plays every sound of the game.
    ui.core.platform.api.SOUNDKIT = setmetatable({}, {
        __index = function()
            return 1
        end,
    })
    page("impostazioni-suoni", "sounds")
    page("impostazioni-suoni-spenti", "sounds", {
        function()
            ui.sounds.all:Click()
        end,
    })
    page("impostazioni-opzioni", "options")
    -- The advice on the pieces, with World of Tools beside Viperium after a choice.
    do
        local api, settings = ui.core.platform.api, ui.core.settings
        page("impostazioni-opzioni-pezzi", "options", {
            function()
                api.WorldOfToolsAPI, api.WorldOfToolsCharDB = { version = 1 }, {}
                api.WorldOfToolsDB = { bagsScoreTip = true, bagsScoreRoll = true, gearBisPanel = true }
                Fixtures.context.runtime.ToolsOverlap.choose(ui.core, "gear", "viperium")
                ui.options:refresh()
                client.settle()
                local row = ui.options.toolsRow
                local panel = row:GetParent()
                panel:GetParent():SetVerticalScroll(panel:GetTop() - row:GetTop() - 420)
            end,
        })
        list[#list].after = function()
            Fixtures.context.runtime.ToolsOverlap.undo(ui.core, "gear")
            settings.toolsBefore = nil
            api.WorldOfToolsAPI, api.WorldOfToolsCharDB, api.WorldOfToolsDB = nil, nil, nil
            ui.options:refresh()
        end
    end
    page("impostazioni-opzioni-tasto", "options", {
        function()
            ui.options.shortcut:listen()
        end,
    })
    page("impostazioni-opzioni-tasto-occupato", "options", {
        function()
            local env, control = Fixtures.context.env or _G, ui.options.shortcut
            local action = env.GetBindingAction
            env.GetBindingAction = function()
                return "OPENALLBAGS"
            end
            env.BINDING_NAME_OPENALLBAGS = "Apri tutte le borse"
            control:listen()
            control:press("B")
            env.GetBindingAction = action
        end,
    })
    -- Resizing from the page itself keeps the options on screen.
    page("impostazioni-opzioni-compatta", "options", { "Grande", "Compatta" })
    page("impostazioni-opzioni-grande", "options", { "Compatta", "Grande" })
    page("impostazioni-diagnostica", "diagnostics")
    page("impostazioni-diagnostica-log", "diagnostics", {
        function()
            ui.diagnostics.modes.buttons.log:Click()
        end,
    })
    page("impostazioni-copie", "publicCopies")
    page("impostazioni-amministrazione", "administration")
    -- Equipaggiamento: the first profile chosen by hand scores the catalogue.
    local function chooseProfile(pvp)
        local view = ui.upgrades
        local member = view.core.roster.members[view.core.character]
        local row = view.buildProfiles(member)[1]
        for _, option in ipairs(pvp == true and Fixtures.context.addon.Upgrade.manualProfiles(member) or {}) do
            row = option.pvp and option or row
        end
        if row then
            view:selectPersonalProfile(row)
        end
        for _ = 1, 40 do
            if upgradesReady() then
                break
            end
            client.tick(1)
        end
    end
    -- The mark of the pre-raid list, on a choice still to get and in its row.
    page("progressione-equipaggiamento-bis", "upgrades", {
        function()
            local board = ui.upgrades.board
            local row = board.model.bySlot.BackSlot
            for _, choice in ipairs(row.choices) do
                choice.bis = nil
            end
            row.choices[1].bis, row.choices[3].bis = "raid", "pre"
            board:select("BackSlot")
            board.picked, board.pickedID = row.choices[3].link, row.choices[3].id
            board:render()
        end,
    }, upgradesReady)
    page("progressione-equipaggiamento-profilo", "upgrades", { chooseProfile }, upgradesReady)
    page("progressione-equipaggiamento-pvp", "upgrades", {
        function()
            chooseProfile(true)
        end,
    }, upgradesReady)
    -- The same page when nothing improves, by source and then by slot: every
    -- slot heading starts at the same edge and the empty notice covers none.
    local service, measure
    page("progressione-equipaggiamento-profilo-vuoto", "upgrades", {
        function()
            service = ui.upgrades.core.upgrades
            measure = rawget(service, "measure")
            service.measure = function(self, input, loadout, ...)
                if loadout and loadout.manualSelection then
                    return nil, "upgradeNotComparable"
                end
                return getmetatable(self).__index.measure(self, input, loadout, ...)
            end
        end,
        chooseProfile,
        "Tutte le migliorie",
        "Per slot",
        function()
            local view, headings = ui.upgrades, 0
            -- A new width lays the columns out again over the same rows.
            view.layoutKey = nil
            view:refreshList()
            for index, row in ipairs(view.rows) do
                local entry = view.visible[index]
                if entry and entry.section then
                    headings = headings + 1
                    local _, _, _, left = row.heading:GetPoint(1)
                    assert(left == 12, "slot heading " .. index .. " starts at " .. tostring(left))
                end
            end
            assert(headings > 0, "no slot heading in the empty list")
            assert(not view.vacant:IsShown(), "the empty notice covers the slot headings")
        end,
    }, upgradesReady)
    list[#list].after = function()
        service.measure = measure
    end
    return list
end

-- Avventure, Eventi, Tesoro: the dungeon finder lists a few expeditions in
-- the player's level range, so the Avventure page shows a recommendation.
local adventureActivities = {
    [101] = { "Blackrock Depths", 52, 60 },
    [102] = { "Scholomance", 56, 60 },
    [103] = { "Stratholme", 58, 60 },
    [104] = { "Maraudon", 45, 52 },
}
local baseWorldApi = Fixtures.worldApi
function Fixtures.worldApi(api, level)
    baseWorldApi(api, level)
    api.ChatFrameUtil = api.ChatFrameUtil or { SendTell = function() end }
    api.C_PartyInfo = api.C_PartyInfo or { InviteUnit = function() end }
    -- The offline renderer has no game atlases: role initials are drawn.
    api.C_Texture = api.C_Texture or { GetAtlasInfo = function() end }
    api.C_LFGList = {
        GetAvailableActivities = function()
            return { 101, 102, 103, 104 }
        end,
        GetAvailableActivityGroups = function()
            return {}
        end,
        GetActivityInfoTable = function(id)
            local row = adventureActivities[id]
            return row
                and {
                    shortName = row[1],
                    fullName = row[1],
                    categoryID = 2,
                    minLevel = row[2] - 4,
                    minLevelSuggestion = row[2],
                    maxLevelSuggestion = row[3],
                }
        end,
    }
end

-- Eventi: a hidden competition organized by another member, so the member
-- side of the card and the concealed standings show in the preview.
local basePopulate = Fixtures.populate
function Fixtures.populate(context, core, tick)
    basePopulate(context, core, tick)
    local statuses = context.statuses or {}
    -- Aurelia, a Vicario: only the first two ranks organize races.
    local organizer = context.world.players[2].core
    local at = core.platform:serverTime()
    local ok, status = pcall(function()
        return organizer.competitions:create({
            title = "Caccia nelle Paludi",
            description = "",
            prize = "",
            prizes = { 100, 50, 25 },
            start = at + 5,
            duration = 60,
            kind = 3,
            zone = 1443,
            hidden = true,
            teams = 0,
            minimum = 0,
            maximum = 0,
            rules = { { id = 4351, points = 2 } },
        })
    end)
    statuses[#statuses + 1] = "hidden competition="
        .. tostring(ok and status or "error: " .. tostring(status))
    tick(10)
    context.statuses = statuses
end

-- Progressione (Professioni, Esperienza, Attunement): a Horde character, as
-- the owner's Tauren druid, so the Horde zone planner and the
-- Leatherworking/Skinning guided path show.
local baseProgressionPrepare = Fixtures.prepare
function Fixtures.prepare(world, player, env, addon)
    local context = baseProgressionPrepare(world, player, env, addon)
    env.UnitFactionGroup = function()
        return "Horde", "Orda"
    end
    -- Secondary skills next to the owner's Leatherworking and Skinning.
    player.professionSlots = { [1] = 4, [2] = 9, [3] = 12, [4] = 10, [5] = 11 }
    player.professions[10] = { id = 356, name = "Pesca", rank = 140, maximum = 150 }
    player.professions[11] = { id = 185, name = "Cucina", rank = 180, maximum = 225 }
    player.professions[12] = { id = 129, name = "Primo soccorso", rank = 225, maximum = 300 }
    Fixtures.materials(env)
    Fixtures.context = context
    return context
end

-- Trade goods of the Leatherworking path: real names, white quality, no
-- slot, and the owner-like stock in the bags.
local materials = {
    [4304] = { "Thick Leather", 1, 134256, 96 },
    [4291] = { "Silken Thread", 1, 132912, 12 },
    [8150] = { "Deeprock Salt", 1, 134459, 0 },
    [8167] = { "Turtle Scale", 1, 134303, 0 },
    [8169] = { "Thick Hide", 1, 134358, 0 },
    [8172] = { "Cured Thick Hide", 1, 134359, 0 },
    [8343] = { "Heavy Silken Thread", 1, 132912, 0 },
    [8170] = { "Rugged Leather", 1, 134257, 0 },
    [8193] = { "Nightscape Pants", 2, 134586, 0, "INVTYPE_LEGS", 4, 2 },
    [2934] = { "Ruined Leather Scraps", 0, 134254, 0 },
    [2318] = { "Light Leather", 1, 134252, 0 },
    [3818] = { "Fadeleaf", 1, 134187, 4 },
    [3821] = { "Goldthorn", 1, 134190, 0 },
    [3358] = { "Khadgar's Whisker", 1, 134188, 6 },
    [8365] = { "Raw Mithril Head Trout", 1, 133888, 0 },
    [17062] = { "Recipe: Mithril Head Trout", 1, 134939, 1 },
    -- Ricette: Leatherworking patterns, three of them dungeon drops.
    [2407] = { "Pattern: White Leather Jerkin", 1, 134939, 0 },
    [4293] = { "Pattern: Hillman's Leather Vest", 1, 134939, 0 },
    [7361] = { "Pattern: Herbalist's Gloves", 2, 134939, 0 },
    [7613] = { "Pattern: Green Leather Armor", 1, 134939, 0 },
    [5973] = { "Pattern: Barbaric Leggings", 1, 134939, 0 },
    [7451] = { "Pattern: Green Whelp Bracers", 2, 134939, 0 },
    [7453] = { "Pattern: Swift Boots", 2, 134939, 0 },
    [8385] = { "Pattern: Turtle Scale Gloves", 1, 134939, 0 },
    [8387] = { "Pattern: Turtle Scale Breastplate", 1, 134939, 0 },
    [15770] = { "Pattern: Black Dragonscale Shoulders", 3, 134939, 0 },
    [15776] = { "Pattern: Runic Leather Armor", 2, 134939, 0 },
    -- Attunement: no key and no amulet in the bags yet.
    [277507] = { "Dalaran Sewer Key", 1, 134245, 0 },
    [16309] = { "Drakefire Amulet", 4, 133296, 0 },
}
Fixtures.materialData = materials
Fixtures.patternRanks = {
    [2407] = 60,
    [4293] = 100,
    [7361] = 135,
    [7613] = 155,
    [5973] = 170,
    [7451] = 190,
    [7453] = 200,
    [8385] = 205,
    [8387] = 210,
    [15770] = 270,
    [15776] = 275,
}
function Fixtures.materials(env)
    local qualityColors =
        { [0] = "ff9d9d9d", [1] = "ffffffff", [2] = "ff1eff00", [3] = "ff0070dd", [4] = "ffa335ee" }
    local function id(query)
        local value = type(query) == "number" and query
            or tonumber(tostring(query):match("item:(%d+)") or query)
        return value and materials[value] and value or nil
    end
    local item = env.C_Item
    local function wrap(name, answer)
        local base = item[name]
        item[name] = function(query, ...)
            local key = id(query)
            if key then
                return answer(key, materials[key])
            end
            return base(query, ...)
        end
    end
    local function link(key, row)
        return ("|c%s|Hitem:%d::::::::60:::::::::|h[%s]|h|r"):format(qualityColors[row[2]], key, row[1])
    end
    wrap("GetItemInfo", function(key, row)
        return row[1],
            link(key, row),
            row[2],
            40,
            0,
            nil,
            nil,
            20,
            row[5] or "",
            row[3],
            100,
            row[6] or 7,
            row[7] or 6,
            0
    end)
    wrap("GetItemInfoInstant", function(key, row)
        return key, nil, nil, row[5] or "", row[3], row[6] or 7, row[7] or 6
    end)
    wrap("GetItemNameByID", function(_, row)
        return row[1]
    end)
    wrap("GetItemIconByID", function(_, row)
        return row[3]
    end)
    wrap("GetItemQualityByID", function(_, row)
        return row[2]
    end)
    wrap("GetItemCount", function(_, row)
        return row[4]
    end)
    wrap("GetItemStats", function()
        return {}
    end)
    env.GetItemInfo, env.GetItemIcon, env.GetItemCount =
        item.GetItemInfo, item.GetItemIconByID, item.GetItemCount
end

-- Professioni: the owner's Leatherworking 205 with a captured recipe list
-- (Nightscape Pants for 205-225), the learned recipes in the profile and a
-- bag reading for the guided path.
local baseProgressionPopulate = Fixtures.populate
function Fixtures.populate(context, core, tick)
    baseProgressionPopulate(context, core, tick)
    local addon = context.addon
    local profile = addon.Store.profile(core.db, core.identity.key, core.character, true)
    local at = core.platform:serverTime()
    profile.recipes = profile.recipes or {}
    profile.recipes[165] = {
        name = "Conciatura",
        values = {
            [10548] = {
                name = "Nightscape Pants",
                observedAt = at,
                output = { item = 8193, minimum = 1, maximum = 1 },
            },
            [10650] = {
                name = "Dragonscale Gauntlets",
                observedAt = at,
                output = { item = 8347, minimum = 1, maximum = 1 },
            },
        },
    }
    core.activities.professionOwner = core.character
    core.activities.professionRecipes = {
        [165] = {
            rank = 205,
            maximum = 225,
            recipes = {
                {
                    id = 10548,
                    item = 8193,
                    name = "Nightscape Pants",
                    difficulty = "optimal",
                    skillUpConfirmed = true,
                    gates = "clear",
                    materials = {
                        { quantity = 14, options = { { id = 4304 } } },
                        { quantity = 4, options = { { id = 4291 } } },
                    },
                },
            },
        },
    }
    local record = core.private:record()
    if record then
        record.farmInventory = {
            bags = {
                complete = true,
                observedAt = at,
                containers = {
                    [0] = { slots = { [6] = { id = 4304, count = 96 }, [7] = { id = 4291, count = 12 } } },
                },
            },
        }
        record.farmPending = nil
    end
    tick(1)
end

-- Esperienza: a journal with zone headers, two quests ready to turn in and
-- the real map names, so the Horde zone planner suggests Feralas, Tanaris
-- and The Hinterlands to a level 48 character (the owner's level).
local journal = {
    { header = "Desolace" },
    { 7070, "Shadowshard Fragments", 41, 1443 },
    { 7028, "Twisted Evils", 42, 1443 },
    { 7044, "Legends of Maraudon", 45, 1443 },
    { 7065, "Corruption of Earth and Seed", 47, 1443 },
    { 1365, "Khan Dez'hepah", 38, 1443 },
    { header = "Feralas" },
    { 2973, "A New Cloak's Sheen", 45, 1444, xp = 4350 },
    { 2863, "Alpha Strike", 43, 1444, ready = true, xp = 3450 },
    { header = "Tanaris" },
    { 1691, "More Wastewander Justice", 44, 1446, xp = 4200 },
    { 8365, "Pirate Hats Ahoy!", 45, 1446, ready = true, xp = 4400 },
    { 2605, "The Thirsty Goblin", 49, 1446, xp = 5000 },
    { header = "The Hinterlands" },
    { 7840, "Lard Lost His Lunch", 49, 1425, xp = 5100 },
    { header = "Blackmaw Hold" },
    { 97198, "Blackmaw Magic", 57, 0, ready = true, xp = 16100 },
    { header = "Blackrock Spire" },
    { 4981, "Operative Bijou", 59, 0, ready = true, xp = 11850 },
    { header = "Hillsbrad Foothills" },
    { 544, "Prison Break In", 35, 1424 },
}
local questTitles = {
    [1690] = "Wastewander Justice",
    [1707] = "Water Pouch Bounty",
    [8366] = "Southsea Shakedown",
    [992] = "Gadgetzan Water Survey",
    [82] = "Noxious Lair Investigation",
    [2974] = "A Grim Discovery",
    [79007] = "... and that note you found",
    [98372] = "An Unfortunate End",
    [2822] = "The Mark of Quality",
    [7003] = "Zapped Giants",
    [7721] = "Fuel for the Zapping",
    [7734] = "Improved Quality",
    [3063] = "Vengeance on the Northspring",
    [7842] = "Another Message to the Wildhammer",
    [7843] = "The Final Message to the Wildhammer",
}
local mapNames = {
    [1411] = "Durotar",
    [1413] = "The Barrens",
    [1431] = "Duskwood",
    [1440] = "Ashenvale",
    [1441] = "Thousand Needles",
    [1442] = "Stonetalon Mountains",
    [1447] = "Azshara",
    [2482] = "Mount Hyjal",
    [2548] = "Riverglades",
    [2652] = "Shen'dralas",
    [1416] = "Alterac Mountains",
    [1417] = "Arathi Highlands",
    [1418] = "Badlands",
    [1422] = "Western Plaguelands",
    [1424] = "Hillsbrad Foothills",
    [1425] = "The Hinterlands",
    [1427] = "Searing Gorge",
    [1428] = "Burning Steppes",
    [1434] = "Stranglethorn Vale",
    [1435] = "Swamp of Sorrows",
    [1443] = "Desolace",
    [1444] = "Feralas",
    [1445] = "Dustwallow Marsh",
    [1446] = "Tanaris",
    [1448] = "Felwood",
    [1449] = "Un'Goro Crater",
    [1412] = "Mulgore",
    [1454] = "Orgrimmar",
    [1456] = "Thunder Bluff",
    [1458] = "Undercity",
}
local easternKingdoms = { [1416] = true, [1417] = true, [1418] = true, [1422] = true, [1424] = true }
for _, id in ipairs({ 1425, 1427, 1428, 1434, 1435, 1458 }) do
    easternKingdoms[id] = true
end
local progressionWorldApi = Fixtures.worldApi
function Fixtures.worldApi(api, level)
    progressionWorldApi(api, level)
    api.C_Map.GetMapInfo = function(id)
        local name = mapNames[id] or (id == 1414 and "Kalimdor") or (id == 1415 and "Eastern Kingdoms")
        if not name then
            return { mapID = id, name = "Kalimdor", mapType = 3 }
        end
        local continent = id == 1414 or id == 1415
        return {
            mapID = id,
            name = name,
            mapType = continent and 2 or 3,
            parentMapID = continent and 947 or easternKingdoms[id] and 1415 or 1414,
        }
    end
    api.C_Map.OpenWorldMap = api.C_Map.OpenWorldMap or function() end
    api.QuestMapFrame_OpenToQuestDetails = api.QuestMapFrame_OpenToQuestDetails or function() end
    local log, rows = api.C_QuestLog, {}
    for _, row in ipairs(journal) do
        rows[#rows + 1] = row
    end
    local function find(id)
        for _, row in ipairs(rows) do
            if row[1] == id then
                return row
            end
        end
    end
    log.GetNumQuestLogEntries = function()
        return #rows
    end
    log.GetInfo = function(index)
        local row = rows[index]
        if row and row.header then
            return { title = row.header, isHeader = true }
        end
        return row and { questID = row[1], title = row[2], difficultyLevel = row[3], level = row[3] }
    end
    log.IsOnQuest = function(id)
        return find(id) ~= nil
    end
    log.GetTitleForQuestID = function(id)
        local row = find(id)
        return row and row[2] or questTitles[id]
    end
    log.GetLogIndexForQuestID = function(id)
        for index, row in ipairs(rows) do
            if row[1] == id then
                return index
            end
        end
    end
    log.ReadyForTurnIn = function(id)
        local row = find(id)
        return row ~= nil and row.ready == true
    end
    log.IsQuestFlaggedCompleted = function()
        return false
    end
    local watched = {}
    log.GetQuestWatchType = function(id)
        return watched[id]
    end
    log.AddQuestWatch = function(id)
        watched[id] = 0
    end
    log.GetQuestDifficultyLevel = function(id)
        local row = find(id)
        return row and row[3]
    end
    api.GetQuestUiMapID = function(id)
        local row = find(id)
        return row and row[4] or 0
    end
    api.GetQuestLogRewardXP = function(id)
        local row = find(id)
        return row and row.xp or 0
    end
end

-- Esperienza previews run at the owner's level 48; every other view keeps
-- the level 58 of the fixture character.
local progressionViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = progressionViews(ui, client)
    for _, view in ipairs(list) do
        local open = view.open
        view.open = function()
            local player = Fixtures.context and Fixtures.context.player
            if player then
                player.level = view.name:find("^progressione%-esperienza") and 48 or 58
            end
            return open()
        end
    end
    return list
end

-- Guidami: the follow-along window (default, collapsed, resized) and the
-- Professioni path before the profession window was read and with the
-- route recipe still to learn. Each view restores the shared state after.
local guidamiViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = guidamiViews(ui, client)
    local base
    for _, view in ipairs(list) do
        if view.name == "progressione-professioni-guidami" then
            base = view
        end
    end
    if not base then
        return list
    end
    local core = ui.core
    -- Avventure for a character still below every dungeon.
    local unitLevel, snapshotOf = core.platform.api.UnitLevel, core.activities.snapshot
    -- A search takes the place of the list and of its note, and gives it back.
    for _, query in ipairs({ "", "lord" }) do
        list[#list + 1] = {
            name = "avventure-primo-dungeon" .. (query == "" and "" or "-cerca"),
            page = "dungeonLoot",
            open = function()
                local empty = { dungeons = {}, hasDungeons = true }
                core.platform.api.UnitLevel = function()
                    return 5
                end
                core.roster.members[core.character].raceID = 2
                core.activities.snapshot = function()
                    return empty
                end
                ui:navigate("dungeonLoot")
                ui.dungeonLoot.search:SetText("lord")
                ui.dungeonLoot.picker:filter("suited")
                ui.dungeonLoot:layoutPage()
                ui.dungeonLoot.search:SetText(query)
                client.settle()
            end,
            after = function()
                core.platform.api.UnitLevel, core.activities.snapshot = unitLevel, snapshotOf
                core.roster.members[core.character].raceID = 1
                ui.dungeonLoot.search:SetText("")
                client.settle()
            end,
        }
    end
    local function derived(name, prepare, after, root)
        list[#list + 1] = {
            name = name,
            page = base.page,
            settle = base.settle,
            ready = base.ready,
            root = root,
            open = function()
                base.open()
                prepare()
                client.settle()
            end,
            after = function()
                if after then
                    after()
                end
                client.settle()
            end,
        }
    end
    local function professions()
        return ui.rewardRecipeMaterials
    end
    local function reread()
        local view = professions()
        view:setGuidamiActive(false, false)
        view:refresh(true)
    end
    local savedCapture, savedRecipe
    local function dropRead()
        local captures = core.activities:professionCaptures()
        savedCapture = captures[165]
        captures[165] = nil
        reread()
    end
    local function restoreRead()
        core.activities:professionCaptures()[165] = savedCapture
        local profile = core.profiles:localProfile(core.character)
        if savedRecipe and profile and profile.recipes and profile.recipes[165] then
            profile.recipes[165].values[10548] = savedRecipe
            savedRecipe = nil
        end
        reread()
    end
    derived("progressione-professioni-prezzi", function()
        Fixtures.prices(core, { [4304] = { 1250, 150 }, [4291] = { 612, 900 }, [8170] = { 2400, 500 } })
        reread()
    end, function()
        Fixtures.prices(core)
        reread()
    end)
    derived("progressione-professioni-da-leggere", dropRead, restoreRead)
    -- A character without professions: what to learn and from whom.
    local localProfile = core.profiles.localProfile
    derived("progressione-professioni-da-imparare", function()
        core.profiles.localProfile = function()
            return { professions = { values = {}, observedAt = 1 } }
        end
        professions().selectedSkill = nil
        reread()
    end, function()
        core.profiles.localProfile = localProfile
        reread()
    end)
    -- A learned recipe that costs less than the guide's, still to learn.
    derived("progressione-professioni-economica", function()
        local captures = core.activities:professionCaptures()
        savedCapture = captures[165]
        captures[165] = {
            rank = 205,
            maximum = 225,
            recipes = {
                {
                    id = 10507,
                    item = 8176,
                    name = "Nightscape Headband",
                    difficulty = "medium",
                    skillUpConfirmed = true,
                    gates = "clear",
                    materials = {
                        { quantity = 5, options = { { id = 4304 } } },
                        { quantity = 2, options = { { id = 4291 } } },
                    },
                },
            },
        }
        Fixtures.prices(core, { [4304] = { 502, 900 }, [4291] = { 476, 900 } })
        reread()
    end, function()
        Fixtures.prices(core)
        restoreRead()
    end)
    -- Everything the page can say of a choice: gain, resale, lesson, runner-up.
    local Choice = (Fixtures.context.runtime or Fixtures.context.addon).ProfessionChoice
    local leatherworking = Choice.leatherworking
    derived("progressione-professioni-scelta", function()
        Choice.leatherworking = function(...)
            local route, choice = leatherworking(...)
            local full = setmetatable({
                held = false,
                offers = true,
                cost = -17200,
                points = 5,
                learn = { cost = 12000, points = 20 },
                resale = { total = 54500, auction = 5, vendor = false },
                second = { recipe = { id = 10560, name = "Big Voodoo Pants" }, cost = 840 },
            }, { __index = choice })
            return route, full
        end
        Fixtures.prices(core, { [4304] = { 502, 900 }, [4291] = { 476, 900 } })
        reread()
    end, function()
        Choice.leatherworking = leatherworking
        Fixtures.prices(core)
        reread()
    end)
    local function toLearn()
        local captures = core.activities:professionCaptures()
        savedCapture = captures[165]
        captures[165] = { rank = 205, maximum = 225, recipes = {} }
        local profile = core.profiles:localProfile(core.character)
        local values = profile and profile.recipes and profile.recipes[165] and profile.recipes[165].values
        savedRecipe = values and values[10548]
        if values then
            values[10548] = nil
            profile.recipes = { [165] = { name = profile.recipes[165].name, values = values } }
        end
        reread()
    end
    derived("progressione-professioni-da-imparare", toLearn, restoreRead)
    local function window()
        return ui.guidamiObjective
    end
    local function closeShell(shape)
        return function()
            -- Guidami shows its window once the Viperium window closes.
            ui:toggle()
            local card = ui.guidamiObjective
            local saved = card and card.ui and Fixtures.context.addon.GuidamiFrame.saved(ui)
            if saved and shape then
                shape(saved, card)
            end
            if card then
                ui:refreshGuidamiObjective(professions())
            end
        end
    end
    local function reset()
        local record = core.private:record()
        if record then
            record.guidami = nil
        end
        local view = professions()
        if view then
            view:setGuidamiActive(false)
        end
        ui:show()
    end
    -- A recipe not learned yet that pays for its lesson.
    local function offered()
        local api = core.platform.api
        api.C_TradeSkillUI = api.C_TradeSkillUI or {}
        api.C_TradeSkillUI.GetRecipeInfo = function(id)
            return id == 10552 and { name = "Turtle Scale Helm", learned = false } or nil
        end
        api.C_TradeSkillUI.GetRecipeRequirements = function()
            return {}
        end
        api.C_TradeSkillUI.GetRecipeSchematic = function(id)
            return id == 10552
                    and {
                        recipeID = id,
                        quantityMin = 1,
                        quantityMax = 1,
                        outputItemID = 8191,
                        reagentSlotSchematics = {
                            {
                                required = true,
                                quantityRequired = 8,
                                reagents = { { itemID = 4304 } },
                            },
                        },
                    }
                or nil
        end
        local record = core.private:record()
        record.farmInventory.bags.containers[0].slots = {}
        Fixtures.prices(core, { [4304] = { 502, 900 }, [4291] = { 476, 900 } })
        reread()
    end
    local function withdrawn()
        core.platform.api.C_TradeSkillUI.GetRecipeInfo = nil
        Fixtures.prices(core)
        reread()
    end
    derived("progressione-professioni-offerta", offered, withdrawn)
    derived("guidami-offerta", function()
        offered()
        professions():setGuidamiActive(true, true)
        closeShell()()
    end, function()
        withdrawn()
        reset()
    end, window)
    -- Other professions of this character for one view, and the one shown.
    local function profession(name, skills, shown, recipes, prices, guided, held)
        local profile, saved
        local items, itemCount = core.platform.api.C_Item, nil
        derived(name, function()
            profile = core.profiles:localProfile(core.character)
            saved = profile.professions
            profile.professions = { observedAt = saved.observedAt, values = skills }
            local captures = core.activities:professionCaptures()
            for _, skill in ipairs(skills) do
                captures[skill.id] = recipes
                        and recipes[skill.id]
                        and { rank = skill.rank, maximum = skill.maximum, recipes = recipes[skill.id] }
                    or captures[skill.id]
            end
            itemCount = items.GetItemCount
            if held then
                items.GetItemCount = function(id)
                    return held[id] or 0
                end
            end
            Fixtures.prices(core, prices)
            reread()
            professions():showSkill(shown)
            if guided then
                professions():setGuidamiActive(true, true)
                closeShell()()
            end
        end, function()
            if guided then
                reset()
            end
            profile.professions, items.GetItemCount = saved, itemCount
            for id in pairs(recipes or {}) do
                core.activities:professionCaptures()[id] = nil
            end
            Fixtures.prices(core)
            professions():showSkill(165)
            reread()
        end, guided and window)
    end
    local function food(id, name, item, needs)
        local rows = {}
        for index, row in ipairs(needs) do
            rows[index] = { quantity = row[2], options = { { id = row[1] } } }
        end
        return {
            id = id,
            name = name,
            item = item,
            difficulty = "optimal",
            skillUpConfirmed = true,
            gates = "gated",
            requirementObservation = { listKnown = true, values = { { category = 0, met = false } } },
            materials = rows,
        }
    end
    local meals = {
        [185] = {
            food(15855, "Roast Raptor", 12210, { { 12184, 1 }, { 2692, 1 } }),
            food(20916, "Mithril Head Trout", 8364, { { 8365, 1 } }),
        },
    }
    local markets = { [12184] = { 150, 300 }, [8365] = { 420, 60 } }
    local cooking = { id = 185, name = "Cucina", rank = 180, maximum = 225 }
    profession("progressione-professioni-cucina", { cooking }, 185, meals, markets)
    -- Guidami follows every profession.
    profession("guidami-cucina", { cooking }, 185, meals, markets, true)
    local fishing = { id = 356, name = "Pesca", rank = 190, maximum = 225 }
    profession("guidami-pesca", { fishing }, 356, nil, nil, true)
    local mining = { id = 186, name = "Estrazione", rank = 180, maximum = 225 }
    profession("guidami-estrazione", { mining }, 186, nil, nil, true)
    local full = { id = 182, name = "Erbalismo", rank = 150, maximum = 150 }
    profession("guidami-erbalismo-grado", { full }, 182, nil, nil, true)
    local smith = { id = 164, name = "Forgiatura", rank = 130, maximum = 150 }
    profession("guidami-forgiatura", { smith }, 164, nil, nil, true)
    -- All the materials are here: where the anvil is, and how to light a fire.
    local axes = { [164] = { food(2741, "Bronze Axe", 2849, { { 2841, 7 }, { 2880, 4 }, { 2319, 1 } }) } }
    local bars = { [2841] = 200, [2880] = 200, [2319] = 200 }
    profession("guidami-incudine", { smith }, 164, axes, nil, true, bars)
    local fuel = { [12184] = 60, [2692] = 60, [8365] = 60, [4470] = 3, [4471] = 1 }
    profession("guidami-fuoco", { cooking }, 185, meals, markets, true, fuel)
    -- A crafting profession with the one that gathers for it.
    local miner = { id = 186, name = "Estrazione", rank = 104, maximum = 150 }
    local joined = { { id = 164, name = "Forgiatura", rank = 75, maximum = 150 }, miner }
    local ores = { [2770] = { 40, 900 }, [2771] = { 70, 900 }, [2840] = { 55, 900 } }
    profession("progressione-professioni-forgiatura-estrazione", joined, 164, nil, ores)
    local gears = { { id = 202, name = "Ingegneria", rank = 105, maximum = 150 }, miner }
    profession("progressione-professioni-ingegneria-estrazione", gears, 202, nil, ores)
    local low = {
        { id = 164, name = "Forgiatura", rank = 12, maximum = 75 },
        { id = 186, name = "Estrazione", rank = 12, maximum = 75 },
    }
    profession("progressione-professioni-forgiatura-scelta", low, 164, nil, { [2835] = { 12, 900 } })
    profession("guidami-forgiatura-estrazione", {
        { id = 164, name = "Forgiatura", rank = 1, maximum = 75 },
        { id = 186, name = "Estrazione", rank = 1, maximum = 75 },
    }, 164, nil, ores, true)
    profession("progressione-professioni-alchimia-erbalismo", {
        { id = 171, name = "Alchimia", rank = 20, maximum = 75 },
        { id = 182, name = "Erbalismo", rank = 12, maximum = 75 },
    }, 171)
    profession(
        "progressione-professioni-cucina-pesca",
        { cooking, { id = 356, name = "Pesca", rank = 190, maximum = 225 } },
        185,
        meals,
        markets
    )
    profession(
        "progressione-professioni-cucina-invece-del-pesce",
        { cooking, { id = 356, name = "Pesca", rank = 225, maximum = 225 } },
        185,
        meals,
        markets
    )
    profession(
        "progressione-professioni-erbalismo",
        { { id = 182, name = "Erbalismo", rank = 160, maximum = 225 } },
        182
    )
    -- A recipe chosen by price, with a material the online guides never use.
    local function turtle(after)
        return function()
            local captures = core.activities:professionCaptures()
            savedCapture = captures[165]
            captures[165] = {
                rank = 205,
                maximum = 225,
                recipes = {
                    {
                        id = 10552,
                        item = 8191,
                        name = "Turtle Scale Helm",
                        difficulty = "optimal",
                        skillUpConfirmed = true,
                        gates = "clear",
                        materials = {
                            -- Less leather than in the game: the bags hold enough of it.
                            { quantity = 4, options = { { id = 4304 } } },
                            { quantity = 24, options = { { id = 8167 } } },
                            { quantity = 1, options = { { id = 8343 } } },
                        },
                    },
                },
            }
            Fixtures.prices(core, { [4304] = { 502, 900 }, [8167] = { 1, 900 } })
            reread()
            if after then
                professions():setGuidamiActive(true, true)
                closeShell()()
            end
        end
    end
    derived("progressione-professioni-scaglie", turtle(), function()
        Fixtures.prices(core)
        restoreRead()
    end)
    derived("guidami-scaglie", turtle(true), function()
        Fixtures.prices(core)
        restoreRead()
        reset()
    end, window)
    -- Every kind of step of the guided batch, for a helm that takes a cured
    -- hide: `bags`, `bank` and `mail` are { [item] = count }.
    local function helm(name, bags, prices, bank, vendor, bought)
        local inventory, itemCount, saved, values
        local api = core.platform.api
        derived(name, function()
            local captures = core.activities:professionCaptures()
            savedCapture = captures[165]
            captures[165] = {
                rank = 205,
                maximum = 225,
                recipes = {
                    {
                        id = 10552,
                        item = 8191,
                        name = "Turtle Scale Helm",
                        difficulty = "optimal",
                        skillUpConfirmed = true,
                        gates = "clear",
                        materials = {
                            { quantity = 2, options = { { id = 8172 } } },
                            { quantity = 8, options = { { id = 8167 } } },
                            { quantity = 1, options = { { id = vendor or 8343 } } },
                        },
                    },
                },
            }
            local profile = core.profiles:localProfile(core.character)
            saved, values = profile.recipes, {}
            for id, row in pairs(saved[165].values) do
                values[id] = row
            end
            values[10482] = {
                name = "Cured Thick Hide",
                observedAt = 1,
                output = {
                    item = 8172,
                    minimum = 1,
                    maximum = 1,
                    materials = {
                        { quantity = 1, options = { { id = 8169 } } },
                        { quantity = 1, options = { { id = 8150 } } },
                    },
                },
            }
            profile.recipes = { [165] = { name = saved[165].name, values = values } }
            local at = core.platform:serverTime()
            local function held(units)
                local rows = {}
                for id, count in pairs(units) do
                    rows[#rows + 1] = { id = id, count = count }
                end
                return { complete = true, observedAt = at, containers = { [0] = { slots = rows } } }
            end
            local record = core.private:record()
            inventory = record.farmInventory
            record.farmInventory = { bags = held(bags), bank = bank and held(bank) }
            for id, count in pairs(bought or {}) do
                record.auctionBought = record.auctionBought or {}
                record.auctionBought[id] = { count = count, at = at }
            end
            itemCount = api.C_Item.GetItemCount
            api.C_Item.GetItemCount = function(id, all)
                return (bags[id] or 0) + (all and bank and bank[id] or 0)
            end
            Fixtures.prices(core, prices)
            reread()
            professions():setGuidamiActive(true, true)
            closeShell()()
        end, function()
            api.C_Item.GetItemCount = itemCount
            core.private:record().farmInventory = inventory
            core.private:record().auctionBought = nil
            core.profiles:localProfile(core.character).recipes = saved
            Fixtures.prices(core)
            restoreRead()
            reset()
        end, window)
    end
    local hides = { [8172] = { 1300, 90 }, [8167] = { 150, 900 }, [8343] = { 900, 90 } }
    helm("guidami-crea-materiale", { [8169] = 1, [8150] = 1, [8167] = 200, [8343] = 30 }, hides)
    helm("guidami-asta", { [8167] = 200, [8343] = 30 }, hides)
    helm("guidami-crea", { [8172] = 60, [8167] = 200, [8343] = 30 }, hides)
    helm("guidami-banca", { [8343] = 30 }, hides, { [8172] = 60, [8167] = 200 })
    helm("guidami-asta-comprati", { [8343] = 30 }, hides, nil, nil, { [8172] = 60, [8167] = 20 })
    helm("guidami-posta", { [8343] = 30 }, hides, nil, nil, { [8172] = 60, [8167] = 200 })
    helm("guidami-venditore", { [8172] = 60, [8167] = 200 }, hides, nil, 4291)
    derived("guidami", closeShell(), reset, window)
    -- With the picture of the zone, as the client gives it.
    local artLayers
    derived("guidami-mappa", function()
        local maps = core.platform.api.C_Map
        artLayers = { maps.GetMapArtLayers, maps.GetMapArtLayerTextures }
        maps.GetMapArtLayers = function()
            return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } }
        end
        maps.GetMapArtLayerTextures = function()
            return { 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112 }
        end
        closeShell()()
    end, function()
        local maps = core.platform.api.C_Map
        maps.GetMapArtLayers, maps.GetMapArtLayerTextures = artLayers[1], artLayers[2]
        reset()
    end, window)
    derived("guidami-impara", function()
        toLearn()
        core.private:record().recipeCosts = { [10548] = 4500 }
        local view = professions()
        view:setGuidamiActive(true, true)
        closeShell()()
    end, function()
        core.private:record().recipeCosts = nil
        restoreRead()
        reset()
    end, window)
    -- A pattern of a far merchant: the auction house is named too.
    local itemInfo, savedSkill
    local function toBuy(prices)
        return function()
            local api = core.platform.api
            itemInfo = api.C_Item.GetItemInfo
            api.C_Item.GetItemInfo = function(id, ...)
                if id == 15725 then
                    return "Pattern: Wicked Leather Gauntlets", nil, 2, 47, 0, "", "", 1, "", 1, 1, 9, 1, 2
                end
                return itemInfo(id, ...)
            end
            local skill = core.profiles:localProfile(core.character).professions.values
            for _, row in ipairs(skill) do
                if row.id == 165 then
                    savedSkill = { row, row.rank, row.maximum }
                    row.rank, row.maximum = 239, 300
                end
            end
            local captures = core.activities:professionCaptures()
            savedCapture = captures[165]
            captures[165] = { rank = 239, maximum = 300, recipes = {} }
            Fixtures.prices(core, prices)
            reread()
            professions():setGuidamiActive(true, true)
            closeShell()()
        end
    end
    local function bought()
        core.platform.api.C_Item.GetItemInfo = itemInfo
        savedSkill[1].rank, savedSkill[1].maximum = savedSkill[2], savedSkill[3]
        Fixtures.prices(core)
        restoreRead()
        reset()
    end
    derived("guidami-ricetta-asta", toBuy(), bought, window)
    derived("guidami-ricetta-asta-prezzo", toBuy({ [15725] = { 15000, 1 } }), bought, window)
    derived(
        "guidami-compatto",
        closeShell(function(saved)
            saved.collapsed = true
        end),
        reset,
        window
    )
    derived(
        "guidami-ridimensionato",
        closeShell(function(saved)
            saved.width, saved.height = 420, 150
        end),
        reset,
        window
    )
    return list
end

-- Own auction readings { [item] = { price, units } }, or none.
function Fixtures.prices(core, rows)
    local store = core.prices:store()
    store.items = {}
    for id, row in pairs(rows or {}) do
        core.prices.record(store.items, id, row[1], row[2], core.platform:serverTime())
    end
    core.prices:changed()
end

-- Loading screen and preload (3.0.9): the board "Caricamento" shown while
-- the login preload runs, frozen halfway (three steps done, the fourth
-- under way, one ended partial for the "!" mark).
local loadingViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = loadingViews(ui, client)
    local core, saved = ui.core, nil
    list[#list + 1] = {
        name = "caricamento",
        page = "overview",
        settle = 0,
        open = function()
            saved = core.preload
            local preload = ui.core.preload.new and ui.core.preload.new(core) or saved
            preload.started = core.platform:time()
            for index, step in ipairs(preload.steps) do
                step.state = index <= 2 and "done"
                    or index == 3 and "partial"
                    or index == 4 and "active"
                    or "todo"
            end
            preload.index = 4
            core.preload = preload
            ui.preloadScreenOver, ui.preloadScreenSince = nil, nil
            ui:navigate("overview")
            client.settle()
        end,
        after = function()
            core.preload = saved
            ui.preloadScreenOver = true
            ui:refresh()
            client.settle()
        end,
    }
    return list
end

-- Professioni › Specializzazione: each profession with a choice, at different
-- points of it, and two without.
local specializationViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = specializationViews(ui, client)
    local core = ui.core
    local api = core.platform.api
    -- The names of what the quests ask for, which the client here does not have.
    local itemNames, addon = {}, Fixtures.context.addon
    for id, text in pairs(addon.SpecializationData.materials) do
        itemNames[id] = text
    end
    for _, path in pairs(addon.SpecializationData.paths) do
        for _, group in ipairs({ path, path.plans or {} }) do
            for _, quest in ipairs(group) do
                for _, need in ipairs(quest.needs or {}) do
                    itemNames[need.item] = need.name
                end
            end
        end
    end
    -- `state` = { done = { quest = true }, taken = { quest = true }, held = { item =
    -- count }, spells = { spell = true }, follow = the chosen one, buy = true,
    -- recipes = { spell = true } known, unread = true for recipes never read }.
    local function specialization(name, rows, state)
        local saved = {}
        local view
        list[#list + 1] = {
            name = name,
            page = "rewardRecipeMaterials",
            -- `guided`: the window of Guidami in the place of the page.
            root = state.guided and not state.ranks and function()
                return ui.guidamiObjective
            end or nil,
            open = function()
                if not ui.frame:IsShown() then
                    ui:show()
                end
                ui:navigate("rewardRecipeMaterials")
                view = ui.rewardRecipeMaterials
                local profile = core.profiles:localProfile(core.character)
                saved.professions, saved.log, saved.count, saved.book, saved.settings =
                    profile.professions,
                    api.C_QuestLog,
                    api.C_Item.GetItemCount,
                    api.C_SpellBook,
                    core.settings.specializations
                profile.professions = { values = rows }
                api.C_QuestLog = setmetatable({
                    IsQuestFlaggedCompleted = function(id)
                        return state.done ~= nil and state.done[id] == true
                    end,
                    IsOnQuest = function(id)
                        return state.taken ~= nil and state.taken[id] == true
                    end,
                }, { __index = saved.log })
                saved.name = api.C_Item.GetItemNameByID
                api.C_Item.GetItemNameByID = function(id)
                    return itemNames[id] or saved.name(id)
                end
                api.C_Item.GetItemCount = function(id)
                    return state.held and state.held[id] or 0
                end
                api.C_SpellBook = setmetatable({
                    IsSpellKnown = function(id)
                        return state.spells ~= nil and state.spells[id] == true
                    end,
                }, { __index = saved.book })
                saved.enum = api.Enum
                api.Enum = setmetatable({ SpellBookSpellBank = { Player = 0 } }, { __index = saved.enum })
                core.settings.specializations = { [core.character] = { buy = state.buy } }
                core.recipes.learning = function(_, recipe)
                    if not state.unread then
                        return state.recipes ~= nil and state.recipes[recipe.spell] == true
                    end
                end
                if state.class then
                    local member = core.roster.members[core.character]
                    saved.class, saved.level = member.classID, member.level
                    member.classID, member.level = state.class, state.level
                    core.profiles.scoringProfile = function()
                        return { combat = { role = "TANK" } }
                    end
                end
                if state.follow then
                    addon.Specializations.follow(core, state.follow)
                end
                view:showSkill(rows[1].id)
                view:openChapter(2)
                if state.choosing then
                    view.specialization.choosing = true
                    view:layout()
                end
                if state.guided then
                    view:setGuidamiActive(true, true)
                    if not state.ranks then
                        ui:toggle()
                    end
                end
                if state.ranks then
                    -- As before its first opening, unless a path is followed.
                    core.settings.specializations[core.character].opened = nil
                    view:openChapter(1)
                elseif state.cards then
                    core.settings.specializations[core.character].opened = nil
                    view:openSkill(nil)
                end
                client.settle()
            end,
            after = function()
                core.recipes.learning = nil
                core.profiles:localProfile(core.character).professions = saved.professions
                api.C_QuestLog, api.C_Item.GetItemCount, api.C_SpellBook = saved.log, saved.count, saved.book
                core.settings.specializations = saved.settings
                if state.class then
                    local member = core.roster.members[core.character]
                    member.classID, member.level = saved.class, saved.level
                    core.profiles.scoringProfile = nil
                end
                if state.guided then
                    view:setGuidamiActive(false)
                    ui:show()
                end
                view.specialization.choosing = nil
                api.C_Item.GetItemNameByID, api.Enum = saved.name, saved.enum
                view.selectedSkill, view.chapter = nil, nil
                view:refresh(true)
                client.settle()
            end,
        }
    end
    local function row(id, name, rank)
        return { slot = 1, id = id, name = name, rank = rank, maximum = 300 }
    end
    local smith, tanner = row(164, "Forgiatura", 232), row(165, "Conciatura", 240)
    local taken = { [5302] = true }
    specialization(
        "progressione-professioni-specializzazione",
        { smith },
        { taken = taken, held = { [3853] = 4, [3855] = 1 }, follow = "weaponsmith" }
    )
    specialization(
        "progressione-professioni-specializzazione-ordini",
        { smith },
        { taken = taken, held = { [3853] = 4, [3855] = 1 }, follow = "weaponsmith", buy = true }
    )
    -- A Druid who has done the seven quests before the last one of Tribal.
    local wild = { [2854] = true, [2856] = true, [2857] = true, [2855] = true, [2858] = true }
    wild[2859], wild[2860] = true, true
    local hides = { row(165, "Conciatura", 284), row(393, "Scuoiatura", 300) }
    for name, more in pairs({
        scegli = {},
        scelta = { follow = "tribal" },
        cambia = { follow = "tribal", choosing = true },
        guidami = { follow = "tribal", guided = true },
    }) do
        more.class, more.level, more.done = 11, 57, wild
        specialization("progressione-professioni-specializzazione-" .. name, hides, more)
    end
    -- Guidami with a recipe to get, pieces to make and an enemy to look for.
    for name, state in pairs({
        ricetta = { taken = taken, held = { [3853] = 4, [3855] = 1 }, follow = "weaponsmith" },
        leggi = { taken = taken, follow = "weaponsmith", unread = true },
        crea = {
            taken = taken,
            held = { [3853] = 1, [3859] = 20 },
            follow = "weaponsmith",
            recipes = { [3496] = true },
        },
        -- The chapter of the ranks says what comes first.
        salire = { taken = taken, follow = "weaponsmith", ranks = true },
        ordine = { taken = taken, held = { [3853] = 4, [3855] = 1 }, follow = "weaponsmith", buy = true },
    }) do
        state.guided = true
        specialization("progressione-professioni-specializzazione-guidami-" .. name, { smith }, state)
    end
    specialization(
        "progressione-professioni-specializzazione-guidami-raccogli",
        { smith, row(186, "Estrazione", 250) },
        {
            follow = "armorsmith",
            done = { [2756] = true, [2757] = true, [2760] = true },
            taken = { [2761] = true },
            held = { [3860] = 25 },
            guided = true,
        }
    )
    specialization(
        "progressione-professioni-specializzazione-guidami-nemici",
        { tanner },
        { follow = "elemental", taken = { [5146] = true }, held = { [7077] = 2, [7079] = 1 }, guided = true }
    )
    -- The rank just reached: the chapter blinks, and so does the card.
    specialization("progressione-professioni-specializzazione-sbloccata", hides, { ranks = true })
    specialization("progressione-professioni-specializzazione-sbloccata-elenco", hides, { cards = true })
    -- Nothing begun yet, with a special quest under the choice.
    specialization(
        "progressione-professioni-specializzazione-inizio",
        { smith, row(186, "Estrazione", 250) },
        {}
    )
    -- From one way of the smiths to a mastery of the other.
    specialization(
        "progressione-professioni-specializzazione-cambio",
        { row(164, "Forgiatura", 275) },
        { follow = "weaponsmith", done = { [5301] = true }, spells = { [9788] = true } }
    )
    specialization(
        "progressione-professioni-specializzazione-armature",
        { smith, row(186, "Estrazione", 250) },
        {
            follow = "armorsmith",
            done = { [2756] = true, [2757] = true, [2760] = true, [2761] = true },
            held = { [3860] = 25 },
        }
    )
    specialization(
        "progressione-professioni-specializzazione-maestria",
        { row(164, "Forgiatura", 275) },
        { done = { [5302] = true }, spells = { [9787] = true } }
    )
    specialization(
        "progressione-professioni-specializzazione-cuoio",
        { tanner },
        { follow = "elemental", held = { [7077] = 2, [7079] = 1 } }
    )
    specialization("progressione-professioni-specializzazione-esclusa", { tanner }, {
        follow = "dragonscale",
        done = { [5146] = true },
        spells = { [10658] = true },
    })
    specialization(
        "progressione-professioni-specializzazione-ingegneria",
        { row(202, "Ingegneria", 210) },
        { follow = "gnomish" }
    )
    specialization("progressione-professioni-specializzazione-nessuna", { row(171, "Alchimia", 210) }, {})
    specialization("progressione-professioni-specializzazione-sartoria", { row(197, "Sartoria", 240) }, {})
    return list
end

-- Professioni: the leveling routes of the crafting professions, on a step
-- learned from a trainer, one from a vendor and the disenchanting one.
local routeViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = routeViews(ui, client)
    local core, saved = ui.core, nil
    local function route(name, id, label, rank, maximum, prices)
        list[#list + 1] = {
            name = name,
            page = "rewardRecipeMaterials",
            open = function()
                if not ui.frame:IsShown() then
                    ui:show()
                end
                ui:navigate("rewardRecipeMaterials")
                local profile = core.profiles:localProfile(core.character)
                saved = profile.professions
                profile.professions = {
                    values = {
                        { slot = 1, id = id, name = label, rank = rank, maximum = maximum },
                    },
                }
                local view = ui.rewardRecipeMaterials
                view.selectedSkill = id
                Fixtures.prices(core, prices)
                view:refresh(true)
                client.settle()
            end,
            after = function()
                core.profiles:localProfile(core.character).professions = saved
                Fixtures.prices(core)
                local view = ui.rewardRecipeMaterials
                view.selectedSkill = nil
                view:refresh(true)
                client.settle()
            end,
        }
    end
    route("progressione-professioni-alchimia", 171, "Alchimia", 96, 150)
    route(
        "progressione-professioni-alchimia-prezzi",
        171,
        "Alchimia",
        96,
        150,
        { [785] = { 340, 210 }, [2450] = { 505, 12 }, [3371] = { 60, 400 } }
    )
    route("progressione-professioni-sartoria", 197, "Sartoria", 262, 300)
    -- Everything that a click opens, open.
    route("progressione-professioni-aperta", 197, "Sartoria", 262, 300)
    local opened = list[#list]
    local plain, over = opened.open, opened.after
    local function toggle()
        local board = ui.rewardRecipeMaterials.board
        for _, control in ipairs({ board.steps[1], board.why, board.routeToggle }) do
            control:GetScript("OnClick")(control)
        end
        client.settle()
    end
    opened.open = function()
        plain()
        toggle()
    end
    opened.after = function()
        toggle()
        over()
    end
    route("progressione-professioni-incantamento", 333, "Incantamento", 8, 75)
    return list
end

-- The race window over the game: a public hunt in progress with prizes,
-- its latest gains, and the overtaking banner.
local raceViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = raceViews(ui, client)
    local core, key = ui.core, nil
    local function race(name, root)
        list[#list + 1] = {
            name = name,
            page = "competitions",
            root = root,
            open = function()
                if ui.frame:IsShown() then
                    ui:toggle()
                end
                local at = core.platform:serverTime()
                local me, rivals = core.character, {}
                for guid in pairs(core.roster.members) do
                    if guid ~= me then
                        rivals[#rivals + 1] = guid
                    end
                end
                table.sort(rivals)
                local event = {
                    id = ("a"):rep(16),
                    owner = rivals[1],
                    title = "Caccia nelle Paludi",
                    start = at - 1065,
                    duration = 60,
                    kind = 5,
                    zone = 0,
                    teams = 0,
                    prizes = { 100, 50, 25 },
                    rules = { { id = 1, points = 2 }, { id = 2, points = 1 } },
                }
                local record = {
                    event = event,
                    players = {},
                    ledger = {},
                    index = {},
                    pending = {},
                    duels = {},
                    head = 0,
                }
                key = Fixtures.context.addon.CompetitionModel.key(event)
                local function score(target, delta, rule)
                    local sequence = #record.ledger + 1
                    record.players[target] = record.players[target]
                        or { at = at - 1000, team = 0, revision = 1 }
                    local id = ("%016x"):format(sequence)
                    record.ledger[sequence] = { id = id, target = target, delta = delta, rule = rule }
                    record.index[id], record.head = sequence, sequence
                end
                score(rivals[1], 34, 1)
                score(rivals[2], 21, 1)
                score(me, 19, 1)
                core.guild.competitions[key] = record
                ui.raceHud:tick()
                score(me, 1, 2)
                score(me, 1, 3)
                score(me, 2, 1)
                ui.raceHud:tick()
                client.settle()
            end,
            after = function()
                core.guild.competitions[key] = nil
                ui.raceHud:tick()
                ui:show()
                client.settle()
            end,
        }
    end
    race("gara-riquadro", function()
        return ui.raceHud.card
    end)
    race("gara-sorpasso", function()
        return ui.raceHud.overtaking
    end)
    return list
end

-- The window that follows the group in a dungeon, at the main moments.
local walkViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = walkViews(ui, client)
    local walk, key = ui.dungeonWalk, "sunkenTemple"
    local function moment(name, room, steps, action)
        local dungeon = key
        list[#list + 1] = {
            name = "dungeon-seguimi-" .. name,
            page = "dungeonGuide",
            root = function()
                return walk.card
            end,
            open = function()
                if ui.frame:IsShown() then
                    ui:toggle()
                end
                walk:arrive(dungeon, "")
                for _ = 1, steps do
                    walk:finish()
                end
                walk:arrive(dungeon, room)
                if action then
                    action()
                end
                client.settle()
            end,
            after = function()
                walk:record().dungeonWalk = nil
                walk:saved().collapsed, walk:saved().whole = nil, nil
                walk:saved().width, walk:saved().clear, walk.tunes = nil, nil, nil
                walk:saved().height, walk:saved().unmapped, walk.grown = nil, nil, nil
                walk:leave()
                ui:show()
                client.settle()
            end,
        }
    end
    moment("ingresso", "", 0)
    moment("saltato", "", 0, function()
        walk:skip()
    end)
    moment("su-balcone", "Hall of the Cursed", 0, function()
        walk:tick({ 5714 })
        walk:arrive("sunkenTemple", "The Pit of Sacrifice")
    end)
    moment("statue", "Hall of Serpents", 0, function()
        walk:arrive("sunkenTemple", "The Pit of Refuse")
    end)
    moment("anello", "Hall of the Cursed", 0, function()
        walk:tick({ 5714 })
        walk:tick({ 5713 })
    end)
    moment("sotterraneo", "Hall of Serpents", 0)
    moment("dal-fondo", "Hall of Serpents", 0, function()
        walk:finish()
        walk:arrive("sunkenTemple", "The Pit of Refuse")
    end)
    moment("balcone", "Hall of the Cursed", 2)
    moment("fossa", "The Pit of Sacrifice", 2)
    moment("jammalan", "Lair of the Chosen", 2)
    moment("scontro", "Lair of the Chosen", 2, function()
        walk:pulled(3589)
    end)
    moment("draghi", "The Pit of Sacrifice", 3)
    moment("dopo-difensori", "", 2)
    moment("corridoio", "The Pit of Sacrifice", 4, function()
        walk:arrive("sunkenTemple", "")
    end)
    moment("verso-corridoio", "The Pit of Sacrifice", 4)
    moment("eranikus", "Chamber of the Dreamer", 5)
    moment("finito", "Chamber of the Dreamer", 6)
    moment("ridotta", "The Pit of Sacrifice", 2, function()
        walk:saved().collapsed = true
        walk:refresh()
    end)
    for _, look in ipairs({ { "stretta", 232 }, { "larga", 420 }, { "trasparente", nil, 70 } }) do
        moment(look[1], "Lair of the Chosen", 2, function()
            walk:saved().width, walk:saved().clear = look[2], look[3]
            walk.tunes, walk.view = true, "map"
            walk:refresh()
        end)
    end
    -- The window in the sizes that the player may give it: on the way, at a boss with the
    -- most to say, and with the map put away.
    for _, look in ipairs({
        { "alta", 264 },
        { "larga", 460, 200 },
        { "bassa", 264, 190 },
        { "media", 264, 320 },
        { "minima", 232, 136 },
        { "stesa", 720, 300 },
        { "bassa-mappa", 264, 190, "grown" },
        { "alta-senza", 264, nil, "unmapped" },
    }) do
        local function size()
            walk:resize(look[2], look[3])
            walk:saved().unmapped = look[4] == "unmapped" or nil
            walk.grown = look[4] == "grown" and walk.plan.step or nil
            walk:refresh()
        end
        key = "blackrockDepths"
        moment("misura-strada-" .. look[1], "Detention Block", 0, function()
            walk:choose("emperor")
            size()
        end)
        moment("misura-boss-" .. look[1], "The Imperial Seat", 0, function()
            walk:choose("emperor")
            walk:pulled(2790)
            size()
        end)
        key = "sunkenTemple"
        moment("misura-arrivo-" .. look[1], "Lair of the Chosen", 2, size)
    end
    -- Every step of the Spire, whose floors lie one over the other.
    key = "lowerBlackrockSpire"
    for steps = 0, 6 do
        for _, look in ipairs({ { "larga", 460, 200 }, { "alta" } }) do
            moment(
                ("spire-%d-%s"):format(steps, look[1]),
                steps > 0 and "Hordemar City" or "",
                steps,
                function()
                    walk:resize(look[2], look[3])
                end
            )
        end
    end
    key = "upperBlackrockSpire"
    moment("spire-alta-larga", "", 0, function()
        walk:resize(460, 200)
    end)
    key = "sunkenTemple"
    moment("ingresso-piani", "", 0, function()
        walk.floor = "pit"
        walk:refresh()
    end)
    moment("arrivo-mappa", "Lair of the Chosen", 2, function()
        walk:preview()
    end)
    key = "direMaulEast"
    local function maul(name, steps, whole)
        moment("maul-" .. name, "", 0, function()
            walk:choose("all")
            for _ = 1, steps do
                walk:finish()
            end
            walk:saved().whole = whole
            walk:refresh()
        end)
    end
    for index, name in ipairs({ "pusillin", "lethtendris", "hydrospawn", "zevrim", "ironbark", "alzzin" }) do
        maul(name, index - 1)
    end
    maul("lethtendris-tutta", 1, true)
    for _, wing in ipairs({
        { "maul-west-", "direMaulWest", nil, 10 },
        { "maul-tributo-", "direMaulNorth", "tribute", 7 },
        { "maul-ogre-", "direMaulNorth", "all", 7 },
    }) do
        key = wing[2]
        for index = 1, wing[4] do
            moment(wing[1] .. index, "", 0, function()
                walk:choose(wing[3])
                for _ = 2, index do
                    walk:finish()
                end
            end)
        end
    end
    key = "alcazPrison"
    local below = "Maximum Security"
    moment("alcaz-entrata", "", 0)
    moment("alcaz-boss", "", 0, function()
        walk:preview()
    end)
    moment("alcaz-wrex", "", 1)
    moment("alcaz-altro-piano", "Alcaz Prison", 1, function()
        walk.floor = "lower"
        walk:refresh()
    end)
    moment("alcaz-senza-nome", "Alcaz Prison", 3)
    moment("alcaz-scale", "", 2)
    moment("alcaz-katerina", below, 2)
    moment("alcaz-zarla", below, 3)
    moment("alcaz-scontro", below, 3, function()
        walk:pulled(3409)
    end)
    moment("alcaz-fase", below, 3, function()
        walk:pulled(3409)
        walk.phase = 2
        walk:refresh()
    end)
    moment("alcaz-ritorno", below, 4)
    moment("alcaz-questioner", "", 4)
    moment("alcaz-finito", "", 5)
    for _, case in ipairs({
        { "ragefire", "ragefireChasm", { "Cleft of Shadow", "", "", "" } },
        { "stockade", "stockade", { "", "", "", "", "", "" } },
        {
            "cimitero",
            "scarletGraveyard",
            { "", "Forlorn Cloister" },
        },
        { "biblioteca", "scarletLibrary", { "Huntsman's Cloister", "Huntsman's Cloister", "Athenaeum" } },
        { "armeria", "scarletArmory", { "Training Grounds", "" } },
        { "cattedrale", "scarletCathedral", { "Chapel Gardens" } },
    }) do
        key = case[2]
        for index, room in ipairs(case[3]) do
            moment(case[1] .. "-" .. index, room, index - 1)
        end
    end
    moment("cattedrale-segreta", "Crusader's Chapel", 0, function()
        Fixtures.context.addon.DungeonWalk.go(walk.run, walk.plan.asides[1])
        walk:update()
    end)
    key = "stratholme"
    moment("stratholme-trono", "", 0, function()
        walk:choose("living")
        walk:arrive("stratholme", "The Crimson Throne")
    end)
    for page = 1, 3 do
        moment("wipe-shadowfang-" .. page, "", 0, function()
            walk:arrive("shadowfangKeep", "")
            for _ = 1, 7 do
                walk:finish()
            end
            walk:leave()
            walk:arrive("shadowfangKeep", "")
            for _ = 2, page do
                walk:turn(walk.run.back.page + 1)
            end
        end)
    end
    key = "blackrockDepths"
    local function depths(name, room, route, steps, action)
        moment("roccianera-" .. name, "", 0, function()
            walk:choose(route)
            for _ = 1, steps do
                walk:finish()
            end
            walk:arrive("blackrockDepths", room)
            if action then
                action()
            end
        end)
    end
    depths("uscita-arena", "Ring of the Law", "key", 2)
    depths("garrison-presto", "East Garrison", "all", 2)
    local function wheel(room)
        return function()
            walk.run.done.lock = walk:now()
            walk:arrive("blackrockDepths", room)
            walk:refresh()
        end
    end
    depths("porta-chiusa", "Shadowforge City", "key", 5, wheel("Shadowforge City"))
    depths("porta-chiusa-entrata", "Detention Block", "key", 5, wheel("Detention Block"))
    -- After a wipe: out to the graveyard and back in, with the page of the way back.
    local function wipe(page)
        return function()
            walk:leave()
            walk:arrive("blackrockDepths", "")
            for _ = 2, page do
                walk:turn(walk.run.back.page + 1)
            end
        end
    end
    depths("finito-tappe", "The Imperial Seat", "emperor", 9, function()
        walk.listing = true
        walk:refresh()
        walk.listing = nil
    end)
    depths("wipe-fineous-1", "Hall of Crafting", "key", 2, wipe(1))
    depths("wipe-fineous-2", "Hall of Crafting", "key", 2, wipe(2))
    depths("wipe-fineous-3", "Hall of Crafting", "key", 2, wipe(3))
    depths("wipe-fineous-4", "Hall of Crafting", "key", 2, wipe(4))
    depths("wipe-magmus-1", "The Iron Hall", "emperor", 7, wipe(1))
    depths("wipe-magmus-2", "The Iron Hall", "emperor", 7, wipe(2))
    depths("wipe-magmus-3", "The Iron Hall", "emperor", 7, wipe(3))
    depths("wipe-magmus-4", "The Iron Hall", "emperor", 7, wipe(4))
    -- The journal of the client with these quests in it.
    local function diary(taken)
        return function()
            walk.readOwn = function(self)
                self.held, self.active = {}, taken
                return ""
            end
            walk:refresh()
            walk.readOwn = nil
        end
    end
    depths("scelta", "Detention Block", nil, 0, function()
        walk.readOwn = function(self)
            self.held, self.active = { [11000] = true }, { [3802] = "on" }
            return ""
        end
        walk:refresh()
        walk.readOwn = nil
    end)
    depths("gerstahn", "Detention Block", "key", 0)
    depths("prigionieri", "Detention Block", "key", 1, diary({ [3981] = "ready" }))
    depths("verso-arena", "Detention Block", "key", 1)
    depths("arena", "Ring of the Law", "key", 1)
    depths("arena-scontro", "Ring of the Law", "key", 1, function()
        walk:pulled(230)
    end)
    depths("fineous", "East Garrison", "key", 2, diary({ [3802] = "on" }))
    depths("tappe", "East Garrison", "key", 2, function()
        walk.listing = true
        diary({ [3802] = "on", [4024] = "on" })()
        walk.listing = nil
    end)
    depths("monumento", "Hall of Crafting", "key", 3, diary({ [3802] = "ready" }))
    depths("incendius", "Shadowforge City", "key", 4)
    depths("baelgar", "Dark Iron Highway", "key", 5, diary({ [4024] = "on", [4082] = "on" }))
    depths("cancelli", "Detention Block", "emperor", 0)
    depths("ruota", "East Garrison", "emperor", 0)
    depths("angerforge", "East Garrison", "emperor", 1)
    depths("argelmach", "The Manufactory", "emperor", 2, diary({ [4063] = "on" }))
    depths("taverna", "The Grim Guzzler", "emperor", 3)
    depths("ribbly", "The Grim Guzzler", "emperor", 3, diary({ [4136] = "on" }))
    depths("retro", "The Grim Guzzler", "emperor", 4)
    depths("sette", "Mold Foundry", "emperor", 5)
    depths("bracieri", "The Lyceum", "emperor", 6)
    depths("magmus", "The Iron Hall", "emperor", 7)
    depths("imperatore", "The Iron Hall", "emperor", 8, function()
        walk:preview()
    end)
    depths("scontro", "The Imperial Seat", "emperor", 8, function()
        walk:pulled(2790)
    end)
    depths("finito", "Dark Iron Highway", "key", 7)
    key = "scholomance"
    local function school(name, room, route, dead, action)
        moment("scholomance-" .. name, "", 0, function()
            walk:choose(route)
            for _, id in ipairs(dead) do
                walk:ended(id, nil, true)
            end
            walk:arrive("scholomance", room)
            if action then
                action()
            end
        end)
    end
    local crypt = { 2811, 2808, 2802, 2803 }
    school("scelta", "The Reliquary", nil, {})
    school("entrata", "The Reliquary", "all", {})
    school("atti", "The Reliquary", "gandling", {}, diary({ [5341] = "on", [5384] = "on" }))
    school("sala", "Chamber of Summoning", "gandling", {})
    school("rattlegore", "The Great Ossuary", "gandling", {}, diary({ [5529] = "on" }))
    school("chiave", "The Great Ossuary", "all", { 2811 })
    school("aula", "The Viewing Room", "all", { 2811 }, diary({ [4771] = "on" }))
    school("ras", "The Viewing Room", "all", { 2811, 2809, 2813 })
    school("ras-arrivo", "The Laboratory", "all", { 2811 }, diary({ [5466] = "on" }))
    school("studio", "Headmaster's Study", "gandling", { 2811 })
    school("krastinov", "Hall of Secrets", "gandling", { 2811, 2808 })
    school("di-sotto", "Headmaster's Study", "gandling", crypt)
    school("ravenian", "Barov Family Vault", "gandling", { 2811, 2808, 2802, 2803, 2806, 2807 })
    school("gandling", "Headmaster's Study", "gandling", { 2811, 2808, 2802, 2803, 2806, 2807, 2812 })
    school("scontro", "Headmaster's Study", "gandling", crypt, function()
        walk:pulled(2801)
    end)
    school("finito", "Headmaster's Study", "gandling", { 2811, 2801 })
    key = "hyjalSummit"
    local function hyjal(name, room, route, dead, action)
        moment("hyjal-" .. name, "", 0, function()
            walk:choose(route)
            for _, id in ipairs(dead) do
                walk:ended(id, nil, true)
            end
            walk:arrive("hyjalSummit", room)
            if action then
                action()
            end
        end)
    end
    hyjal("scelta", "", nil, {}, diary({ [99600] = "on" }))
    hyjal("bandalar", "", "north", {})
    hyjal("lago", "The Rootspire", "north", { 3337 })
    hyjal("voragine", "Hyjal Summit", "north", { 3338 })
    hyjal("gharalis", "The Sunken Monolith", "north", { 3338 })
    hyjal("kathris", "The Undergrove", "north", { 3338, 3345 }, diary({ [93314] = "on" }))
    hyjal("risalita", "Burial Chamber", "north", { 3346 })
    hyjal("decay", "Verdant Labyrinth", "east", { 3337 })
    hyjal("battalion", "Verdant Labyrinth", "east", { 3344 })
    hyjal("sylvestris", "Verdant Labyrinth", "east", { 3344, 3339 }, diary({ [93314] = "on" }))
    hyjal("verso-sud", "Verdant Labyrinth", "east", { 3344, 3339, 3340, 3346 })
    hyjal("anara", "Southern Peaks", "south", { 3337 })
    hyjal("minderel", "Southern Peaks", "south", { 3341 })
    hyjal("stillwind", "", "south", { 3341, 3342 })
    hyjal("rampa", "The Rootspire", "last", {}, diary({ [93314] = "ready" }))
    hyjal("council", "Emerald Antechamber", "last", {})
    hyjal("nythus", "Emerald Antechamber", "last", { 3347 })
    hyjal("portale", "Emerald Antechamber", "last", { 3348 }, diary({ [99600] = "ready" }))
    hyjal("re", "Pinnacle of the Dream", "last", { 3348 })
    hyjal("vetta", "The Rootspire", "last", { 3348 }, function()
        walk.floor = "pinnacle"
        walk:refresh()
    end)
    hyjal("tappe", "Burial Chamber", "north", { 3346 }, function()
        walk.listing = true
        walk:refresh()
        walk.listing = nil
    end)
    key = "maraudon"
    local function caves(name, room, route, steps, action)
        moment("maraudon-" .. name, "", 0, function()
            walk:choose(route)
            for _ = 1, steps do
                walk:finish()
            end
            walk:arrive("maraudon", room)
            if action then
                action()
            end
        end)
    end
    caves("scelta", "Foulspore Cavern", nil, 0)
    caves("noxxion", "Foulspore Cavern", "both", 0, diary({ [7044] = "on", [7067] = "on", [7029] = "on" }))
    caves("razorlash", "The Noxious Hollow", "both", 1)
    caves("vyletongue", "The Wicked Grotto", "purple", 0)
    caves("altro-lato", "Poison Falls", "both", 2)
    caves("celebras", "Poison Falls", "both", 3)
    caves("scettro", "", "both", 4, diary({ [7046] = "on" }))
    caves("gizlock", "Earth Song Falls", "scepter", 0)
    caves("landslide", "", "scepter", 1, diary({ [96776] = "on" }))
    caves("theradras", "", "scepter", 2)
    caves("rotgrip", "Zaetar's Grave", "scepter", 3, diary({ [93404] = "on" }))
    key = "lowerBlackrockSpire"
    moment("lbrs-entrata", "Blackrock Spire", 0)
    moment("lbrs-omokk", "Mok'Doom", 0)
    moment("lbrs-ponte", "Mok'Doom", 1)
    moment("lbrs-voshgajin", "Tazz'Alaor", 1)
    moment("lbrs-voone", "Tazz'Alaor", 2)
    moment("lbrs-verso-ragni", "Tazz'Alaor", 3)
    moment("lbrs-ragni", "Skitterweb Tunnels", 3)
    moment("lbrs-zigris", "Hordemar City", 4)
    moment("lbrs-halycon", "Hordemar City", 5)
    moment("lbrs-rampe", "Halycon's Lair", 6)
    moment("lbrs-arena", "", 6)
    moment("lbrs-wyrmthalak", "Chamber of Battle", 6)
    moment("lbrs-finito", "Chamber of Battle", 7)
    key = "wailingCaverns"
    moment("wc-1", "", 0)
    moment("wc-2", "Screaming Gully", 0)
    moment("wc-3", "Pit of Fangs", 1)
    moment("wc-4", "Screaming Gully", 2)
    moment("wc-5", "Winding Chasm", 2)
    moment("wc-6", "Winding Chasm", 3)
    moment("wc-7", "Crag of the Everliving", 4)
    moment("wc-8", "Crag of the Everliving", 5)
    moment("wc-9", "Crag of the Everliving", 6)
    moment("wc-10", "Screaming Gully", 6)
    moment("wc-11", "Dreamer's Rock", 7)
    key = "deadmines"
    moment("dm-1", "", 0)
    moment("dm-2", "", 1)
    moment("dm-3", "Mast Room", 1)
    moment("dm-4", "Goblin Foundry", 2)
    moment("dm-5", "", 3)
    moment("dm-6", "Ironclad Cove", 4)
    moment("dm-7", "Ironclad Cove", 5)
    moment("dm-8", "Ironclad Cove", 6)
    key = "shadowfangKeep"
    moment("sfk-1", "", 0)
    moment("sfk-2", "", 1)
    moment("sfk-3", "", 2)
    moment("sfk-4", "", 3)
    moment("sfk-5", "", 4)
    moment("sfk-6", "", 5)
    moment("sfk-7", "", 6)
    moment("sfk-8", "", 7)
    moment("sfk-9", "", 8)
    key = "razorfenKraul"
    moment("rfk-1", "", 0)
    moment("rfk-2", "", 1)
    moment("rfk-3", "", 2)
    moment("rfk-4", "", 3)
    moment("rfk-5", "", 4)
    moment("rfk-6", "", 5)
    moment("rfk-7", "", 6)
    moment("rfk-8", "", 7)
    key = "hallOfThanes"
    moment("thanes-entrata", "", 0)
    moment("thanes-magmatus", "Anvilmar's Rest", 1)
    moment("thanes-plunder", "Dark Iron Ingress", 2)
    moment("thanes-durgen", "The Hall of Thanes", 3)
    moment("thanes-finito", "Reliquary of Kings", 4)
    key = "ruinsOfLordaeron"
    moment("lordaeron-entrata", "", 0)
    moment("lordaeron-baron", "King's Alley", 1)
    moment("lordaeron-viktor", "Lordamere Overlook", 2, diary({ [92401] = "on" }))
    moment("lordaeron-abandoned", "Lordamere Overlook", 3)
    moment("lordaeron-bjork", "Market Street", 4)
    moment("lordaeron-rathmael", "Market Street", 5, diary({ [92401] = "on", [92422] = "on" }))
    moment("lordaeron-finito", "Lordaeron Graveyard", 6)
    key = "excavationWetlands"
    moment("excavation-entrata", "", 0)
    moment("excavation-shadetooth", "Lost Marsh", 1)
    moment("excavation-guardian", "Stalker's Thicket", 2)
    moment("excavation-scavo", "Lost Dig Site", 2, diary({ [95682] = "on" }))
    key = "cityOfDalaran"
    moment("dalaran-entrata", "Sewer", 0)
    moment("dalaran-uscita", "The Underbelly", 1)
    moment("dalaran-anomaly", "Dalaran", 1)
    moment("dalaran-devourer", "Dalaran", 2)
    moment("dalaran-ancient", "The Violet Hold", 3)
    moment("dalaran-enigma", "Dalaran", 4)
    moment("dalaran-sentinel", "Path of Renewal", 5)
    moment("dalaran-libro", "Dalaran", 6, diary({ [96987] = "on" }))
    moment("dalaran-shade", "The Violet Citadel", 6)

    key = "stratholme"
    local function city(name, room, route, steps, action)
        moment("stratholme-" .. name, "", 0, function()
            walk:choose(route)
            for _ = 1, steps do
                walk:finish()
            end
            walk:arrive("stratholme", room)
            if action then
                action()
            end
        end)
    end
    city("scelta", "King's Square", nil, 0)
    city("timmy", "King's Square", "living", 0, diary({ [5214] = "on", [5243] = "on" }))
    city("malor", "The Scarlet Bastion", "living", 1, diary({ [5122] = "on" }))
    city("willey", "The Hall of Lights", "living", 2)
    city("balnazzar", "The Scarlet Bastion", "living", 4)
    city("barthilas", "Festival Lane", "all", 5)
    city("aurius", "Alonsus Chapel", "all", 6)
    city("cappella", "Elders' Square", "all", 5)
    city("nerubenkan", "Elders' Square", "undead", 0, diary({ [8945] = "on", [5213] = "on" }))
    city("maleki", "The Gauntlet", "undead", 2)
    city("ramstein", "Slaughter Square", "undead", 4, diary({ [6163] = "on" }))
    city("rivendare", "Slaughter Square", "undead", 5, diary({ [5125] = "ready" }))
    key = "shapersTerrace"
    local function terrace(name, room, route, dead, action)
        moment("cratere-" .. name, "", 0, function()
            walk:choose(route)
            for _, id in ipairs(dead) do
                walk:ended(id, nil, true)
            end
            walk:arrive("shapersTerrace", room)
            if action then
                action()
            end
        end)
    end
    local plains, walked = "The Verdant Plains", "Walk of Communion"
    terrace("scelta", plains, nil, {})
    terrace("entrata", plains, "nanaya", {}, diary({ [95928] = "on" }))
    terrace("cinder", "Ruby Spring", "nanaya", {})
    terrace("snowtalon", plains, "nanaya", { 3503 })
    terrace("vitrix", walked, "nanaya", { 3503, 3597 })
    terrace("dopo-vitrix", walked, "nanaya", { 3503, 3597, 3600 })
    terrace("lago", "Shaper's Plateau", "all", { 3503, 3498, 3597, 3600, 3499, 3507 })
    terrace(
        "catrame",
        plains,
        "all",
        { 3503, 3498, 3597, 3600, 3499, 3507, 3500, 3501, 3505 },
        diary({ [95926] = "on" })
    )
    terrace("nanaya", plains, "nanaya", { 3503, 3597, 3600, 3501, 3505 })
    terrace("scontro", "Pillar of Assimilation", "nanaya", { 3503, 3597, 3600, 3501, 3505 }, function()
        walk:pulled(3502)
    end)
    terrace("finito", "Pillar of Assimilation", "nanaya", { 3503, 3597, 3600, 3501, 3505, 3502 })
    key = "upperBlackrockSpire"
    moment("ubrs-rune", "Dragonspire Hall", 0, diary({ [6569] = "on" }))
    moment("ubrs-emberseer", "Dragonspire Hall", 1)
    moment("ubrs-altare", "Hall of Binding", 1)
    moment("ubrs-uova", "The Rookery", 2, diary({ [4735] = "on" }))
    moment("ubrs-rampa", "The Rookery", 2)
    moment("ubrs-salto", "Hall of Blackhand", 2, diary({ [4974] = "on" }))
    moment("ubrs-arena", "Blackrock Stadium", 2)
    moment("ubrs-goraluk", "Hall of Blackhand", 2, diary({ [5127] = "on" }))
    moment("ubrs-beast", "Blackrock Stadium", 3)
    moment("ubrs-furnace", "The Furnace", 3)
    moment("ubrs-trono", "The Furnace", 4)
    moment("ubrs-drakkisath", "Spire Throne", 4)
    moment("ubrs-finito", "Spire Throne", 5)
    key = "zulfarrak"
    local function ruins(name, route, steps, action)
        moment("zulfarrak-" .. name, "", 0, function()
            walk:choose(route)
            for _ = 1, steps do
                walk:finish()
            end
            if action then
                action()
            end
        end)
    end
    ruins("scelta", nil, 0)
    ruins("theka", "all", 0, diary({ [2936] = "on", [3527] = "on", [2865] = "on", [3042] = "on" }))
    ruins("antusul", "all", 1)
    ruins("zumrah", "chief", 1, diary({ [96775] = "on" }))
    ruins("gabbie", "chief", 2)
    ruins("scalinata", "chief", 3)
    ruins("weegli", "chief", 4)
    ruins("bly", "chief", 5, diary({ [2768] = "on" }))
    ruins("velratha", "all", 6)
    ruins("gahzrilla", "all", 7, diary({ [2770] = "on" }))
    ruins("ukorz", "chief", 5)
    ruins("scontro", "chief", 5, function()
        walk:pulled(600)
    end)
    local function trip(dungeon, prefix)
        return function(name, room, route, dead, action)
            key = dungeon
            moment(prefix .. "-" .. name, "", 0, function()
                walk:choose(route)
                for _, id in ipairs(dead) do
                    walk:ended(id, nil, true)
                end
                walk:arrive(dungeon, room)
                if action then
                    action()
                end
            end)
        end
    end
    local titans = trip("uldaman", "uldaman")
    titans("scelta", "Hall of the Keepers", nil, {}, diary({ [1956] = "on" }))
    titans("paladino", "Hall of the Keepers", "all", {}, diary({ [2284] = "on" }))
    titans("nani", "Hall of the Keepers", "all", {}, diary({ [2339] = "on", [2202] = "on" }))
    titans("revelosh", "Dig Two", "all", { 548 })
    titans("bastone", "Map Chamber", "all", { 548, 547 })
    titans("esci", "Map Chamber", "all", { 548, 547, 549 })
    titans("sentinel", "", "all", { 548, 547, 549 }, diary({ [1956] = "on" }))
    titans("sentinel-arrivo", "Echomok Cavern", "back", {})
    titans("annora", "", "annora", {})
    titans("keeper", "Echomok Cavern", "back", { 1887 })
    titans("verso-galgann", "Temple Hall", "back", { 1887, 551 })
    titans("galgann", "", "back", { 1887, 551 }, diary({ [2339] = "on", [2418] = "on" }))
    titans("grimlok", "The Stone Vault", "back", { 552 }, diary({ [2339] = "on" }))
    titans("altare", "Hall of the Crafters", "back", { 552, 553 })
    titans("scendi", "Hall of the Crafters", "back", { 552, 553 }, function()
        walk:finish()
    end)
    titans("archaedas", "Khaz'goroth's Seat", "back", { 552, 553 })
    titans("scontro", "Khaz'goroth's Seat", "back", { 552, 553 }, function()
        walk:pulled(554)
    end)
    titans("finito", "Khaz'goroth's Seat", "back", { 552, 553, 554 })
    local ogres = trip("kroldokStronghold", "kroldok")
    ogres("scelta", "Krol'dok Stronghold", nil, {})
    ogres("grox", "Krol'dok Stronghold", "all", {})
    ogres("zarmok", "Krol'dok Stronghold", "all", { 3450 }, diary({ [94975] = "on" }))
    ogres("ashka", "Krol'dok Stronghold", "all", { 3452 })
    ogres("nargurk", "Krol'dok Stronghold", "all", { 3453 }, diary({ [94972] = "on" }))
    ogres("toof", "Krol'dok Stronghold", "all", { 3449 })
    ogres("cancello", "Krol'dok Stronghold", "key", { 3452 })
    ogres("mugg", "Krol'dok Stronghold", "key", { 3452 }, function()
        walk:finish()
    end)
    ogres("scontro", "Krol'dok Stronghold", "all", { 3449 }, function()
        walk:pulled(3451)
    end)
    key = "blackmawHold"
    local function hold(name, room, route, dead, action)
        moment("blackmaw-" .. name, "", 0, function()
            walk:choose(route)
            for _, id in ipairs(dead) do
                walk:ended(id, nil, true)
            end
            walk:arrive("blackmawHold", room)
            if action then
                action()
            end
        end)
    end
    hold("scelta", "Blackmaw Grove", nil, {})
    hold("impaan", "Blackmaw Grove", "all", {}, diary({ [97327] = "on" }))
    hold("arrivo-impaan", "Defiled Peak", "all", {})
    hold("withermaw", "Defiled Peak", "all", { 3316 })
    hold("grotta", "Festering Grotto", "all", { 3316 }, diary({ [92069] = "on" }))
    hold("uscita-grotta", "Festering Grotto", "all", { 3316, 3315 })
    hold("bonesnout", "Bonesnout's Thicket", "all", { 3316, 3315 }, diary({ [92069] = "on" }))
    hold("ponte", "Bonesnout's Thicket", "all", { 3316, 3315, 3322 })
    hold("spirito", "Blackmaw Hold", "all", { 3316, 3315, 3322 }, diary({ [92343] = "on" }))
    hold("discesa", "Blackmaw Hold", "all", { 3336 })
    local totem = diary({ [92066] = "on", [97198] = "on" })
    hold("bloodmane", "Blackmaw Hold", "all", { 3336 }, function()
        walk:finish()
        totem()
    end)
    hold("uscita-bloodmane", "Blackmaw Hold", "all", { 3336, 3327 })
    hold("behemoth", "Blackmaw Hold", "all", { 3336, 3327 }, function()
        walk:finish()
        totem()
    end)
    hold("varrox", "Blackmaw Hold", "all", { 3336, 3327, 3323 }, diary({ [92065] = "on" }))
    hold("fondo", "Blackmaw Hold", "all", { 3336, 3327, 3323 }, function()
        walk:finish()
    end)
    hold("scontro", "Blackmaw Hold", "all", { 3336, 3327, 3323 }, function()
        walk:pulled(3334)
    end)
    hold("finito", "Blackmaw Hold", "all", { 3336, 3327, 3323, 3334 })
    hold("corsa", "Blackmaw Grove", "varrox", {})
    hold("salto", "Blackmaw Hold", "varrox", {})
    hold("atterraggio", "Blackmaw Hold", "varrox", {}, function()
        walk:finish()
    end)
    -- Every step of the ways of Dire Maul, with the quests it speaks of.
    for _, way in ipairs({
        { "direMaulEast", "all" },
        { "direMaulEast", "jump" },
        { "direMaulWest" },
        { "direMaulNorth", "tribute" },
        { "direMaulNorth", "all" },
    }) do
        local dungeon, route = way[1], way[2]
        local Walk = Fixtures.context.addon.DungeonWalk
        local order = route and Walk.route({ key = dungeon, route = route }).steps or {}
        if not route then
            for _, step in ipairs(Walk.data(dungeon).steps) do
                order[#order + 1] = step.id
            end
        end
        key = dungeon
        for _, id in ipairs(order) do
            moment(dungeon .. "-" .. (route or "tutto") .. "-" .. id, "", 0, function()
                if route then
                    walk:choose(route)
                end
                for _, step in ipairs(Walk.data(dungeon).steps) do
                    if step.id == id then
                        Walk.go(walk.run, step)
                        diary(step.quests and { [step.quests[1][1]] = "on" } or {})()
                    end
                end
            end)
        end
        if route == "all" then
            moment(dungeon .. "-scelta", "", 0)
        end
    end
    local function deeps(name, room, route, steps, action)
        moment("barrow-" .. name, "", 0, function()
            walk:choose(route)
            for _ = 1, steps do
                walk:finish()
            end
            walk:arrive("barrowDeeps", room)
            if action then
                action()
            end
        end)
    end
    key = "barrowDeeps"
    deeps("scelta", "", nil, 0)
    deeps("well", "", "north", 0)
    deeps("khalith", "Fungi Forest", "north", 1)
    deeps("amethrax", "Silken Hollow", "north", 2)
    deeps("chillhowl", "Shimmering Cavern", "north", 3)
    deeps("tangleclaw", "", "south", 0)
    deeps("ritorno", "Lair of the Seer", "south", 1)
    deeps("liberi-finiti", "Fungi Forest", "north", 5)
    deeps("porta", "Shimmering Cavern", "prison", 0)
    deeps("dellynar", "Vor'danaar Prison", "prison", 0)
    deeps("ravus", "Enfeeblement Chamber", "prison", 2)
    deeps("sonya", "Vor'danaar Prison", "prison", 3)
    deeps("sonya-scontro", "Seat of the Raven", "prison", 3, function()
        walk:pulled(3490)
    end)
    deeps("rianima", "Seat of the Raven", "prison", 4)
    deeps("umbrinoth", "The Shadow Expanse", "prison", 5)
    key = "onyxiasLair"
    moment("onyxia-galleria", "", 0)
    moment("onyxia-tana", "", 1)
    moment("onyxia-scontro", "", 1, function()
        walk:pulled(1084)
    end)
    moment("onyxia-finita", "", 2)
    key = "drownedCity"
    moment("sommersa-entrata", "", 0)
    moment("sommersa-vartaka", "Sunken Hollow", 1)
    moment("sommersa-perla", "Deep Archives", 2)
    moment("sommersa-acqua", "Ataal'Byzal", 2)
    moment("sommersa-sotto", "", 3, function()
        walk.floor = "pool"
        walk:refresh()
    end)
    moment("sommersa-dreadrise", "Deep Archives", 3, diary({ [95791] = "on", [95775] = "on" }))
    moment("sommersa-marrow", "Altar of the Serpent", 5)
    moment("sommersa-minloth", "Eternal Amphitheater", 6)
    key = "gnomeregan"
    moment("gnomeregan-entrata", "", 0)
    moment("gnomeregan-salto", "", 1)
    moment("gnomeregan-electrocutioner", "The Hall of Gears", 2, diary({ [4602] = "on" }))
    moment("gnomeregan-clean", "The Clean Zone", 2)
    moment("gnomeregan-pummeler", "Launch Bay", 3)
    moment("gnomeregan-ascensore", "Engineering Labs", 4)
    moment("gnomeregan-tunnel", "", 4, diary({ [2841] = "on" }))
    key = "blackfathomDeeps"
    moment("blackfathom-entrata", "", 0)
    moment("blackfathom-sarevess", "The Pool of Ask'ar", 1)
    moment("blackfathom-gelihast", "The Pool of Ask'ar", 2)
    moment("blackfathom-lorgus", "", 3)
    moment("blackfathom-kelris", "Moonshrine Ruins", 4, diary({ [6561] = "on" }))
    moment("blackfathom-bracieri", "Moonshrine Sanctum", 5)
    moment("blackfathom-akumai", "Moonshrine Sanctum", 6)
    moment("blackfathom-tuffo", "Moonshrine Ruins", 4, function()
        walk.floor = "deep"
        walk:refresh()
    end)
    -- After a wipe: the page of the way back, and the steps already over.
    for _, wiped in ipairs({
        { "gnomeregan", 4, 2 },
        { "blackfathomDeeps", 6, 2 },
        { "razorfenDowns", 2, 1 },
    }) do
        local dungeon, over, page = unpack(wiped)
        key = dungeon
        moment("wipe-" .. dungeon .. "-" .. page, "", over, function()
            walk:leave()
            walk:arrive(dungeon, "")
            for _ = 2, page do
                walk:turn(walk.run.back.page + 1)
            end
        end)
    end
    key = "razorfenDowns"
    moment("downs-entrata", "", 0)
    moment("downs-mordresh", "The Murder Pens", 1)
    moment("downs-plaguemaw", "The Murder Pens", 1, diary({ [3525] = "on" }))
    moment("downs-glutton", "The Bone Pile", 2)
    moment("downs-amnennar", "Spiral of Thorns", 3, diary({ [3341] = "on", [97196] = "on" }))
    return list
end

-- The group search over the game: the player looks for companions for a
-- dungeon and two members want to join; then the proposal card of a search
-- that matters to the player and the one for a member who wants to join.
local groupViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = groupViews(ui, client)
    local core, key = ui.core, nil
    local function floating(name, root, open)
        list[#list + 1] = {
            name = name,
            page = "groups",
            root = root,
            open = function()
                if ui.frame:IsShown() then
                    ui:toggle()
                end
                open()
                client.settle()
            end,
            after = function()
                if ui.groupAlert then
                    ui.groupAlert:finish()
                end
                if key then
                    core.groups:withdraw(key)
                    core.guild.signals[key], key = nil, nil
                end
                ui.pointer:clear()
                ui.groupHud:tick()
                ui:show()
                client.settle()
            end,
        }
    end
    local function search(joined)
        local _, published =
            core.groups:publish({ kind = "dungeon", activity = 101, roles = 4, xp = true, loot = true })
        key = assert(published)
        core.guild.signals[key].created = core.platform:serverTime() - 750
        local fitting = {}
        for guid, member in pairs(core.roster.members) do
            if
                guid ~= core.character
                and member.presence == "memberStatusOnline"
                and (member.level or 0) >= 48
            then
                fitting[#fitting + 1] = guid
            end
        end
        table.sort(fitting)
        for index = 1, joined and math.min(2, #fitting) or 0 do
            local guid = fitting[index]
            core.groups:acceptInterest(key, 1, true, guid)
            core.groups:acceptInterestRoles(key, 1, index, guid)
        end
        ui.groupHud:tick()
        ui.groupHud:toggle(true)
    end
    floating("freccia-destinazione", function()
        return ui.pointer.card
    end, function()
        local api = core.platform.api
        api.UnitPosition = function()
            return 100, 50, 0, 1
        end
        api.GetPlayerFacing = function()
            return 0
        end
        ui.pointer:show({ label = "Karolek", world = { north = 334, west = 60, continent = 1 } })
    end)
    -- A place on another continent: what to take first.
    floating("freccia-viaggio", function()
        return ui.pointer.card
    end, function()
        local api, tower = core.platform.api, Fixtures.context.runtime.JourneyData.crossings[1]
        api.UnitPosition = function()
            return 100, 50, 0, 1
        end
        api.GetPlayerFacing = function()
            return 0.6
        end
        ui.pointer:rehearse("Master Apothecary Faranell", {
            legs = { { kind = tower.kind, from = tower[1], to = tower[2] }, { kind = "walk" } },
        })
    end)
    -- Beside the character window of the game, here an empty box of its size.
    local function beside(name, change, undo)
        local env = core.platform.api
        floating(name, function()
            return ui.gearBeside.panel
        end, function()
            if not env.CharacterFrame then
                local window = client.new("Frame", env.UIParent, { _name = "CharacterFrame" })
                window:SetSize(398, 484)
                window:SetPoint("TOPLEFT", 16, -116)
                env.CharacterFrame = window
                env.PaperDollFrame = client.new("Frame", window, { _name = "PaperDollFrame" })
                env.PaperDollFrame:SetAllPoints()
            end
            env.CharacterFrame:Hide()
            change()
            ui.gearBeside = Fixtures.context.runtime.GearBesideView.attach(ui, ui.gearBeside)
            env.CharacterFrame:Show()
            client.tick(8)
        end)
        local view = list[#list]
        local after = view.after
        view.after = function()
            env.CharacterFrame:Hide()
            undo()
            after()
        end
    end
    -- Under the window of a roll of the game, here an empty box of its size.
    floating("dado-riga", function()
        return ui.rollHintShown
    end, function()
        local runtime = Fixtures.context.runtime
        local texts, panel = runtime.L.rollHint, client.new("Frame", core.platform.api.UIParent, {})
        panel:SetSize(277, 220)
        panel:SetPoint("CENTER")
        for index, line in ipairs({
            { you = texts.you:format("+3,1%"), tone = "gain", bis = true, group = texts.nobody },
            { you = texts.less, tone = "less", group = texts.other:format("Karolek"), gain = "+5,4%" },
        }) do
            local window = client.new("Frame", panel, {})
            window:SetSize(277, 67)
            window:SetPoint("TOP", 0, -(index - 1) * 110)
            local box = runtime.RollHint.box(panel)
            box:SetPoint("TOP", window, "BOTTOM", 0, 2)
            runtime.RollHint.fill(box, line, 261)
        end
        ui.rollHintShown = panel
    end)
    beside("accanto-al-personaggio", function() end, function() end)
    do
        local member, unitLevel = core.roster.members[core.character], core.platform.api.UnitLevel
        local level = member.level
        local function set(value, read, chosen)
            member.level, core.platform.api.UnitLevel = value, read
            core.upgrades.chosenProfile = chosen
            core.upgrades:dirty(true)
        end
        beside("accanto-al-personaggio-60", function()
            set(60, function()
                return 60
            end, {
                owner = core.character,
                classID = member.classID,
                key = "model:warriorFury",
                name = "{Furia|Fury}",
            })
            ui.gearBeside.theirs = function()
                return true
            end
            core.settings.gearBesideShut = false
        end, function()
            set(level, unitLevel, nil)
            ui.gearBeside.theirs = nil
            core.settings.gearBesideShut = nil
        end)
    end
    for name, asked in pairs({ chiave = "scholomance", sottacqua = "drownedCity", gnomeregan = "gnomeregan" }) do
        floating("entrata-" .. name, function()
            return ui.entrance.card.frame
        end, function()
            ui.entrance:show(asked)
        end)
    end
    floating("raid-altro-gruppo", function()
        return ui.raidElsewhere.card
    end, function()
        local at, me = core.platform:serverTime(), core.character
        local event = { start = at + 3 * 86400, owner = me, id = ("c"):rep(16) }
        ui.raidElsewhere:show({
            key = "sample",
            raid = "onyxiasLair",
            event = event,
            record = { current = event, responses = { [me] = { status = "C" } } },
        }, at, true)
    end)
    -- The window of a round: a stop under way, what to leave, where to go next, while
    -- it is not known yet and when there is nowhere to go.
    for name, kind in pairs({
        fermata = "stop",
        lascia = "leave",
        finito = "next",
        ridotto = "small",
        attesa = "wait",
        basta = "over",
        viaggio = "travel",
        volo = "flying",
        prepara = "prepare",
        banca = "bank",
        ["oggetto-banca"] = "stored",
        campo = "field",
        oggetto = "use",
        uccidi = "hunt",
        ["uccidi-bassa"] = "hunt",
        ["oggetto-banca-bassa"] = "stored",
        ["bottino-bassa"] = "drop",
        bottino = "drop",
        ["bottino-stretta"] = "narrow",
        minima = "tiny",
        grande = "large",
        bassa = "low",
    }) do
        floating("giro-" .. name, function()
            return ui.tourCard.frame
        end, function() end)
        local view = list[#list]
        local after = view.after
        -- The round is worked out in slices, after the advice.
        view.settle = 200
        view.ready = function()
            local tours = core.tours
            core.activities:snapshot()
            local zones = tours:zones() or {}
            if not zones[1] then
                return false
            elseif not tours:under() then
                tours:start(zones[1].id)
            end
            local round = tours.round
            if not round then
                return false
            end
            local state = { kind = kind == "small" and "stop" or kind, round = round }
            state.stop, state.following = round.stops[2], round.stops[3]
            if
                kind == "field"
                or kind == "large"
                or kind == "low"
                or kind == "use"
                or kind == "stored"
                or kind == "tiny"
            then
                -- A stop of Tanaris, or of Un'Goro with something to use.
                local use = kind == "use" or kind == "stored"
                local function mission(id, title, xp)
                    return { id = id, name = title, xp = xp, level = 44 }
                end
                local first = use and mission(3786, "Morrowgrain Research", 6600)
                    or mission(1707, "Water Pouch Bounty", 3300)
                local second = mission(1690, "Wastewander Justice", 3100)
                state.kind = "stop"
                state.round = setmetatable({
                    name = use and "Un'Goro Crater" or "Tanaris",
                    zone = use and 1449 or 1446,
                    row = { missions = use and { first } or { first, second } },
                    along = {},
                }, { __index = round })
                state.stop = {
                    number = 3,
                    field = true,
                    x = use and 47 or 62,
                    y = use and 52.9 or 35.5,
                    title = use and "Morrowgrain" or "Wastewander Bandit",
                    lines = {},
                    tags = {},
                    tasks = {
                        {
                            kind = "work",
                            quest = use and 3786 or 1690,
                            index = 1,
                            mission = use and first or second,
                        },
                        not use and { kind = "work", quest = 1707, index = 1, mission = first } or nil,
                    },
                }
                local asked = {
                    [1690] = {
                        { type = "monster", text = "Wastewander Bandit slain", have = 3, need = 10 },
                        { type = "monster", text = "Wastewander Thief slain", have = 0, need = 10 },
                    },
                    [1707] = { { type = "item", text = "Wastewander Water Pouch", have = 2, need = 5 } },
                    [3786] = { { type = "item", text = "Morrowgrain", have = 3, need = 10 } },
                }
                local runtime = Fixtures.context.runtime
                runtime.ActivityReader.objectives = function(_, id)
                    return asked[id]
                end
                -- The simulated client has no pictures of the zones: the ground stays empty.
                runtime.MapArt.read = function()
                    return { width = 1002, height = 668, pieces = {}, complete = true }
                end
            elseif kind == "hunt" or kind == "drop" or kind == "narrow" then
                -- Un'Goro: a quest that wants two creatures dead, the first one done, and
                -- one that wants what they leave.
                local hunt = kind == "hunt"
                local mission = hunt and { id = 4501, name = "Beware of Pterrordax", xp = 5650 }
                    or { id = 4503, name = "Shizzle's Flyer", xp = 4900 }
                state.kind = "stop"
                state.round = setmetatable({
                    name = "Un'Goro Crater",
                    zone = 1449,
                    row = { missions = { mission } },
                    along = {},
                    meanwhile = {},
                }, { __index = round })
                state.stop = {
                    number = 1,
                    field = true,
                    x = 28.4,
                    y = 41.6,
                    title = "Frenzied Pterrordax",
                    lines = {},
                    tags = {},
                    tasks = { { kind = "work", quest = mission.id, index = 2, mission = mission } },
                }
                local runtime = Fixtures.context.runtime
                runtime.NameCatalog.itemName = function(_, id)
                    return id == 11830 and "Webbed Diemetradon Scale" or "Webbed Pterrordax Scale"
                end
                runtime.ActivityReader.objectives = function(_, id)
                    return id == 4501
                            and {
                                {
                                    type = "monster",
                                    text = "Pterrordax slain: 10/10",
                                    have = 10,
                                    need = 10,
                                    done = true,
                                },
                                {
                                    type = "monster",
                                    text = "Frenzied Pterrordax slain: 8/15",
                                    have = 8,
                                    need = 15,
                                },
                            }
                        or id == 4503 and {
                            {
                                type = "item",
                                text = "Webbed Diemetradon Scale: 8/8",
                                have = 8,
                                need = 8,
                                done = true,
                            },
                            { type = "item", text = "Webbed Pterrordax Scale: 3/8", have = 3, need = 8 },
                        }
                        or nil
                end
            elseif kind == "bank" then
                local place = Fixtures.context.addon.JourneyData.banks[6]
                local mission = { id = 3786, name = "Morrowgrain Research" }
                state.kind, state.stop, state.way =
                    "prepare", round.stops[1], { legs = { { kind = "walk" } } }
                state.round = setmetatable({ name = "Un'Goro Crater", zone = 1449 }, { __index = round })
                state.pack = { sign = "passing", kind = "bank", passing = true, place = place }
                state.pack.rows = {
                    {
                        item = 11040,
                        name = "Morrowgrain",
                        state = "bank",
                        have = 0,
                        bank = 12,
                        take = 10,
                        mission = mission,
                    },
                }
            elseif kind == "prepare" then
                local mission = round.stops[1].tasks[1].mission
                state.stop = round.stops[1]
                state.pack = {
                    sign = "",
                    kind = "bank",
                    place = Fixtures.context.addon.JourneyData.banks[3],
                    rows = {
                        {
                            item = 11022,
                            name = "Packet of Tharlendris Seeds",
                            state = "bank",
                            have = 0,
                            bank = 20,
                            mission = mission,
                        },
                        {
                            item = 10561,
                            name = "Mithril Casing",
                            state = "missing",
                            have = 0,
                            bank = 0,
                            left = 1,
                            price = 12000,
                            age = 90000,
                            how = "Si crea con Engineering",
                            mission = mission,
                        },
                        {
                            item = 11020,
                            name = "Evergreen Pouch",
                            state = "have",
                            have = 1,
                            bank = 0,
                            mission = mission,
                        },
                    },
                }
            elseif kind == "leave" then
                state.mission = { id = 544, name = "Prison Break In", xp = 310, full = 3100, share = 0.1 }
                state.count, state.stop = 2, nil
                state.following = { name = "Khan Dez'hepah" }
            elseif kind == "next" then
                state.row, state.stop = zones[2], nil
            elseif kind == "wait" or kind == "over" then
                state.stop, state.following = nil, nil
            elseif kind == "travel" or kind == "flying" then
                local Data = Fixtures.context.addon.JourneyData
                state.kind, state.stop, state.zone = "travel", round.stops[1], round.zone
                state.way = {
                    id = 1,
                    flying = kind == "flying",
                    legs = {
                        { kind = "flight", from = Data.flights[2], to = Data.flights[1] },
                        { kind = "zeppelin", from = Data.crossings[1][1], to = Data.crossings[1][2] },
                        { kind = "walk" },
                    },
                }
            end
            if kind == "stored" then
                local runtime = Fixtures.context.runtime
                runtime.QuestTourPack.banked = function()
                    return 12
                end
                runtime.NameCatalog.itemName = function()
                    return "Morrowgrain"
                end
            end
            local saved = ui.tourCard:saved()
            saved.small = (kind == "small" or kind == "tiny") or nil
            saved.width = (kind == "large" or kind == "low") and 500 or kind == "narrow" and 264 or nil
            -- As tall as it was when it had less to say.
            local low = name:find("%-bassa$") and 200 or nil
            saved.height = kind == "low" and 210 or low
            tours.tick = function()
                return state
            end
            ui.tourCard:tick()
            return true
        end
        local runtime = Fixtures.context.runtime
        local objectives, art = runtime.ActivityReader.objectives, runtime.MapArt.read
        local itemName, banked = runtime.NameCatalog.itemName, runtime.QuestTourPack.banked
        view.after = function()
            runtime.NameCatalog.itemName, runtime.QuestTourPack.banked = itemName, banked
            runtime.ActivityReader.objectives, runtime.MapArt.read = objectives, art
            core.tours.tick = nil
            core.tours:stop()
            ui.tourCard:close()
            after()
        end
    end
    floating("missioni-da-condividere", function()
        return ui.dungeonShare.card.frame
    end, function()
        local share = ui.dungeonShare
        -- The simulated client is in no dungeon: the next reading would close it.
        share.look = function() end
        share.key = "maraudon"
        share.offers = {
            {
                id = 7067,
                name = "The Pariah's Instructions",
                to = { { guid = "Tarmira", name = "Tarmira" }, { guid = "Zulgash", name = "Zulgash" } },
            },
            { id = 7068, name = "Shadowshard Fragments", to = { { guid = "Zulgash", name = "Zulgash" } } },
            {
                id = 7064,
                name = "Corruption of Earth and Seed",
                to = { { guid = "Zulgash", name = "Zulgash" } },
            },
        }
        share.sent = { [7068] = {} }
        core.platform.api.QuestLogPushQuest = function() end
        core.platform.api.C_QuestLog.SetSelectedQuest = function() end
        share:show()
    end)
    -- The recruiting campaign over the game: the three looks and the cards.
    for _, entry in ipairs({
        { "barra", "bar", "recruitTurn" },
        { "riquadro", "box", "recruitTurn" },
        { "tondo", "round", "recruitTurn" },
        { "tondo-attesa", "round", "recruitTurn", 200 },
        { "attesa", "bar", "recruitTurn", 200 },
        { "invito", "bar", "recruitInvite", false, false },
        { "risposta", "bar", "recruitAnswer" },
        { "benvenuto", "bar", "recruitWelcome" },
        { "invita", "bar", "recruitBox" },
        { "parlando", "bar", "recruitAnswer", 0 },
        { "parlando-nuovo", "bar", "recruitAnswer", 1 },
        { "parlando-altri", "bar", "recruitAnswer", 3 },
        { "aiutante", "bar", "recruitHelper", false, false },
        { "ultimo", "bar", "recruitLast" },
    }) do
        local name, style, id, waits, recruiter = unpack(entry, 1, 5)
        local addon = Fixtures.context.addon
        floating("reclutamento-" .. name, function()
            local hud = ui.recruitHud
            return id == "recruitTurn" and hud.shown
                or id == "recruitBox" and hud.lineWindow.frame
                or hud.card.frame
        end, function()
            local stage = Fixtures.recruiting(core, recruiter ~= false)
            stage.ui = ui
            stage.after = function() end
            core.settings.recruiting = { style = style }
            ui.recruitHud = ui.recruitHud or addon.RecruitHud.new(ui)
            addon.Rehearsal.cases[id].run(stage)
            if id == "recruitTurn" then
                local zone = core.recruiting:table("zones", true)[1454]
                zone.at = core.platform:serverTime() - (waits or 301)
            end
            if id == "recruitAnswer" and waits then
                addon.RehearsalCases.recruitingTalk(stage, waits)
            end
            ui.recruitHud:tick()
        end)
        list[#list].after = function()
            core.settings.recruiting = nil
            Fixtures.recruitingOver(ui)()
            ui:show()
            client.settle()
        end
    end
    floating("gruppo-riquadro", function()
        return ui.groupHud.card
    end, function()
        search(true)
    end)
    floating("gruppo-riquadro-attesa", function()
        return ui.groupHud.card
    end, function()
        search(false)
    end)
    -- The search outside the guild: the page in the window, with the invented
    -- finder of the rehearsals, and the last two states of the small window.
    local outsideTexts = Fixtures.context.addon.L.rehearsalTexts
    local function finder(joined, listings)
        local api, outside = core.platform.api, core.outside
        local kept = {}
        local party = {}
        local Finder = Fixtures.context.addon.RehearsalFinder
        local source = { party = party, listings = listings }
        local invented = Finder.new(source, function(...)
            ui:outsideEvent(...)
        end)
        for name, read in pairs(invented:party(api)) do
            kept[name] = rawget(api, name) or false
            rawset(api, name, read)
        end
        kept.C_LFGList = api.C_LFGList
        api.C_LFGList = invented:list(api.C_LFGList)
        outside:reset()
        for index, person in ipairs(core.groups:people(key)) do
            if index > 1 and index <= joined + 1 then
                party[#party + 1] = { guid = person.guid, name = person.name, role = "NONE" }
            end
        end
        outside.members = nil
        return source,
            function()
                for name, read in pairs(kept) do
                    rawset(api, name, read or nil)
                end
                outside:reset()
            end
    end
    local function listed(name, class, role, level, area, note)
        return {
            name = name,
            class = class,
            roles = { [role] = true },
            level = level,
            area = area,
            comment = note,
        }
    end
    local notes = outsideTexts.outsideNotes
    local function outsiders()
        local function group(name, class, area, note, counts, party)
            local row = listed(name, class, "healer", 59, area, note)
            row.counts, row.members = counts, party
            party[1].name, party[1].level, party[1].area = name, 59, area
            return row
        end
        return {
            listed("Kaelis Thorne", "MAGE", "dps", 58, "Blackrock Depths", notes[1]),
            listed("Rokhan Vale", "HUNTER", "dps", 56, "Orgrimmar", notes[2]),
            listed("Mirel Ashdown", "WARLOCK", "dps", 60, "Undercity"),
            listed("Tarn Mossmane", "DRUID", "dps", 55, "Thunder Bluff"),
            listed("Oren Dusk", "PRIEST", "healer", 60, "Orgrimmar", notes[3]),
            group("Harlan Reed", "PALADIN", nil, notes[4], { TANK = 0, HEALER = 1, DAMAGER = 3 }, {
                { class = "PALADIN", role = "HEALER" },
                { class = "MAGE", role = "DAMAGER" },
                { class = "ROGUE", role = "DAMAGER" },
                { class = "HUNTER", role = "DAMAGER" },
            }),
            group("Sefa Windmere", "DRUID", nil, notes[5], { TANK = 0, HEALER = 1, DAMAGER = 2 }, {
                { class = "DRUID", role = "HEALER" },
                { class = "WARLOCK", role = "DAMAGER" },
                { class = "WARRIOR", role = "DAMAGER" },
            }),
        }
    end
    local function outsidePage(name, joined, step)
        local restore
        list[#list + 1] = {
            name = name,
            page = "groups",
            open = function()
                search(true)
                local _, undo = finder(joined, outsiders())
                restore = undo
                ui.groupHud:toggle(false)
                ui:navigate("groups", nil, key)
                core.outside:search(key)
                step(ui.groups.outside, core.outside)
                ui.groups:refresh()
                client.settle()
            end,
            after = function()
                restore()
                core.groups:withdraw(key)
                core.guild.signals[key], key = nil, nil
                ui.groups:open()
                ui.groupHud:tick()
                client.settle()
            end,
        }
    end
    outsidePage("fuori-gilda", 1, function() end)
    outsidePage("fuori-gilda-gruppi", 0, function(view, service)
        view.tab, service.offer = "groups", 1
        service:heard(outsideTexts.outsideFirst, "Oren Dusk")
        local chat = service.chats[1]
        service:say(chat, "Sì, vieni pure.")
        service:heard(outsideTexts.outsideReply, "Oren Dusk")
        view:openChat(chat)
    end)
    outsidePage("fuori-gilda-annuncio", 1, function(view)
        view.publishing = true
    end)
    for _, name in ipairs({ "gruppo-riquadro-fuori", "gruppo-riquadro-pieno" }) do
        local undo
        floating(name, function()
            return ui.groupHud.card
        end, function()
            search(true)
            local source, restore = finder(2)
            undo = restore
            if name == "gruppo-riquadro-pieno" then
                core.outside:tick(core.platform:serverTime())
                for index = 1, 2 do
                    table.insert(source.party, {
                        guid = "Player-9-0000000" .. index,
                        name = index == 1 and "Kaelis Thorne" or "Rokhan Vale",
                        class = index == 1 and "MAGE" or "HUNTER",
                        role = "DAMAGER",
                    })
                end
                core.outside.members = nil
                core.outside:observe("LFG_LIST_ACTIVE_ENTRY_UPDATE")
                core.platform.api.C_LFGList.CreateListing({})
                core.outside:tick(core.platform:serverTime())
            end
            ui.groupHud:tick()
        end)
        local entry = list[#list]
        local after = entry.after
        function entry.after()
            undo()
            after()
        end
    end
    -- The board of a guild where nobody is searching.
    local groups = core.groups
    list[#list + 1] = {
        name = "avventure-gruppi-vuota",
        page = "groups",
        open = function()
            groups.board = function()
                return {}
            end
            ui:navigate("groups")
            ui.groups:open()
            client.settle()
        end,
        after = function()
            groups.board = nil
            ui.groups:refresh()
        end,
    }
    local function proposal(notice, entity, scope, record, position)
        ui.groupAlert = ui.groupAlert or Fixtures.context.addon.GroupAlert.new(ui)
        assert(ui.groupAlert:show(notice, { entity = entity, scope = scope }, record, position))
    end
    -- A search that came during something else.
    local function busy(entity, value)
        for _, offer in ipairs(core.groups:offers(core.platform:serverTime())) do
            if offer.key == entity then
                offer.record.busy = value
            end
        end
    end
    local function quick()
        ui.groupAlert:finish()
        assert(ui.groupQuick:open())
    end
    local function quickCard()
        return ui.groupQuick.card
    end
    floating("gruppo-rapido", quickCard, quick)
    floating("gruppo-rapido-cerca", quickCard, function()
        quick()
        ui.groupQuick.everything = true
        ui.groupQuick:refresh()
        local control = ui.groupQuick.card.rows[2]
        control._scripts.OnClick(control, "LeftButton")
        core.groups:mute(core.platform:serverTime())
        ui.groupQuick:refresh()
    end)
    for index = #list - 1, #list do
        local after = list[index].after
        list[index].after = function()
            core.groups:unmute()
            ui.groupQuick.everything = nil
            ui.groupQuick:close()
            after()
        end
    end
    floating("gruppo-proposta", function()
        return ui.groupAlert.card
    end, function()
        for _, entry in ipairs(core.groups:list("dungeon", core.platform:serverTime())) do
            if not entry.own then
                busy(entry.key, true)
                proposal("noticeSignalDungeonNeeded", entry.key, nil, { busy = true }, "1 di 3")
            end
        end
    end)
    floating("gruppo-proposta-aperta", function()
        return ui.groupAlert.card
    end, function()
        for _, entry in ipairs(core.groups:list("dungeon", core.platform:serverTime())) do
            if not entry.own then
                busy(entry.key, nil)
                proposal("noticeSignalDungeonNeeded", entry.key, nil, {}, "1 di 3")
                ui.groupAlert:expand(true)
            end
        end
    end)
    floating("gruppo-interessato", function()
        return ui.groupAlert.card
    end, function()
        search(true)
        proposal("noticeGroupInterest", key, key .. "/" .. core.groups:people(key)[2].guid)
    end)
    return list
end

-- Recipes known at login (3.3.1): Ricette mancanti before any read of the
-- profession window. Only the bank copies the client could tell are listed;
-- the "Apri <professione>" button reads the window once.
local learnedViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = learnedViews(ui, client)
    local exchange = ui.core.recipes
    list[#list + 1] = {
        name = "artigianato-ricette-da-leggere",
        page = "recipeExchange",
        settle = 0,
        open = function()
            ui:navigate("recipeExchange")
            client.settle()
            local job = { index = 1, pending = {}, missing = {}, resume = 0 }
            job.learnedRevision = exchange.checklist.learnedRevision
            local shown = 0
            for pattern, rank in pairs(Fixtures.patternRanks) do
                local recipe = {
                    item = pattern,
                    spell = 900000 + pattern,
                    name = Fixtures.materialData[pattern][1],
                    profession = 165,
                    professionName = "Conciatura",
                    rank = rank,
                    transferable = true,
                }
                exchange.metadata[pattern] = { recipe, nil, 165 }
                if shown < 2 and rank > 150 then
                    shown = shown + 1
                    job.missing[recipe.spell] = recipe
                else
                    job.pending[#job.pending + 1] = pattern
                end
            end
            exchange.checklist.jobs[165] = job
            exchange.savedLearned = function()
                return nil
            end
            ui.recipeExchange.profession = 165
            ui.recipeExchange:refresh()
            client.settle()
        end,
        after = function()
            exchange.savedLearned = nil
            exchange.checklist.jobs[165] = nil
        end,
    }
    return list
end

-- What the desktop app read from Discord, with two members who declared
-- their name and the answers to the first event.
local prepareDesktop = Fixtures.prepare
function Fixtures.prepare(world, player, env, addon)
    local context = prepareDesktop(world, player, env, addon)
    local at = env.GetServerTime()
    env.ViperiumDesktop = {
        format = 1,
        discord = {
            at = at,
            server = "Gilda",
            online = 9,
            voice = {
                { name = "Taverna", members = { "Muzio", "Cate", "Il Pescatore di Booty Bay" } },
                { name = "Spedizioni", members = { "Tullio99", "Zoé" } },
            },
            others = { "Aldo", "Brina", "Oreste", "Vera" },
        },
    }
    return context
end
local populateDesktop = Fixtures.populate
function Fixtures.populate(context, core, tick)
    populateDesktop(context, core, tick)
    local at = core.platform:serverTime()
    local shared = core.discord:data(true)
    local others = {}
    for guid in pairs(core.roster.members) do
        if guid ~= core.character then
            others[#others + 1] = guid
        end
    end
    table.sort(others)
    shared.identities[core.character] = { name = "Muzio", at = at }
    shared.identities[others[1]] = { name = "Cate", at = at }
    core.discord:setLink("D", "https://discord.gg/esempio")
    core.discord:setLink("T", "https://t.me/+EsempioDiInvito")
    for _, row in ipairs(core.calendar:list(at, at + 30 * 86400)) do
        shared.answers[row.key] = {
            at = at,
            rows = {
                { name = "Muzio", state = "C" },
                { name = "Cate", state = "U" },
                { name = "Vera", state = "N" },
            },
        }
    end
end

-- The invites to Discord and Telegram: to copy, to write, and what the
-- administrator sees before writing them.
local linkViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = linkViews(ui, client)
    local function view(name, action)
        list[#list + 1] = {
            name = name,
            page = "discord",
            open = function()
                if ui.linkWindow then
                    ui.linkWindow.frame:Hide()
                end
                ui:navigate("discord")
                ui.managesLinks = false
                if action then
                    action()
                end
                client.settle()
            end,
            after = function()
                if ui.linkWindow then
                    ui.linkWindow.frame:Hide()
                end
                ui:navigate("overview")
            end,
        }
    end
    local links
    view("link-mancanti", function()
        local data = ui.core.discord:data()
        links, data.links = data.links, { D = { at = 1, code = "" }, T = { at = 1, code = "" } }
        ui:refresh()
    end)
    view("link-discord", function()
        ui.core.discord:data().links = links or ui.core.discord:data().links
        ui:refresh()
        ui.managesLinks = false
        ui:openLink("D")
    end)
    view("link-cambia", function()
        ui.managesLinks = true
        ui:openLink("T")
        ui.linkWindow.change:Click()
    end)
    return list
end

-- What the guild saw against the data: the list and the text of the
-- administrator.
local reportViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = reportViews(ui, client)
    local core = ui.core
    local function view(name, action)
        list[#list + 1] = {
            name = name,
            page = "diagnostics",
            open = function()
                ui:navigate("diagnostics")
                ui.diagnostics.modes.buttons.reports:Click()
                action(ui.diagnostics.reports)
                client.settle()
            end,
        }
    end
    view("differenze-vuoto", function(reports)
        if reports.window then
            reports.window.frame:Hide()
        end
        core.guild.reportInbox, reports.exported, reports.list = nil, nil, nil
        core.dataReports:changed()
        reports:refresh()
    end)
    view("differenze", function(reports)
        local authors = {}
        for guid in pairs(core.roster.members) do
            authors[#authors + 1] = guid
        end
        table.sort(authors)
        for index = 1, 2 do
            core.dataReports:keep({
                id = ("%016x"):format(1),
                at = core.platform:serverTime() - 7000,
                version = "3.17.0",
                kind = "start",
                subject = "quest:25",
                map = 1440,
                x = 610,
                y = 520,
                npc = 777,
                amount = 0,
                text = "Mastok Wrilehiss",
            }, authors[index])
        end
        for index, row in ipairs({
            { kind = "loot", subject = "item:7717", npc = 6487, amount = 0, text = "Arcanist Doan" },
            { kind = "gain", subject = "quest:100361", npc = 2587, amount = 2500, text = "Durotar Supply" },
        }) do
            row.id, row.version = ("%016x"):format(10 + index), "3.17.0"
            row.at = core.platform:serverTime() - 30000 * index
            row.map, row.x, row.y = 0, 0, 0
            core.dataReports:keep(row, authors[1])
        end
        core.fieldData:write("N", { 60, 1411, 520, 430, "Trak'gen" })
        core.fieldData:price("R", 3734, 400, { npc = 60, reaction = 4 })
        core.fieldData:price("P", 2320, 25, { npc = 0, reaction = 4 })
        core.fieldData:write("F", { 1411, 6303, 60 })
        core.fieldData:write("F", { 1411, 6291, 240 })
        reports.list = nil
        reports:refresh()
    end)
    view("differenze-esporta", function(reports)
        reports.copy:Click()
    end)
    view("differenze-esportate", function(reports)
        reports.window.frame:Hide()
    end)
    return list
end

-- A race of three battlegrounds whose time is over while two members still
-- have to play: the page of the organizer and the warning before closing.
local seriesViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = seriesViews(ui, client)
    local core, key, before = ui.core, nil, nil
    local function page(name, after)
        list[#list + 1] = {
            name = name,
            page = "competitions",
            open = function()
                local at = core.platform:serverTime()
                local me, rivals = core.character, {}
                for guid in pairs(core.roster.members) do
                    if guid ~= me then
                        rivals[#rivals + 1] = guid
                    end
                end
                table.sort(rivals)
                local Model = Fixtures.context.addon.CompetitionModel
                local event = {
                    id = ("b"):rep(16),
                    owner = me,
                    title = "Serata campi di battaglia",
                    description = "",
                    prize = "",
                    created = at - 9000,
                    start = at - 7300,
                    duration = 120,
                    kind = Model.battleground,
                    zone = Model.anyBattleground,
                    teams = 0,
                    minimum = 0,
                    maximum = 0,
                    hidden = false,
                    matches = 3,
                    scoring = Model.scoring.best,
                    prizes = { 100, 50, 25 },
                    rules = { { id = 1, points = 1 } },
                }
                local record = {
                    event = event,
                    players = {},
                    ledger = {},
                    index = {},
                    pending = {},
                    duels = {},
                    head = 0,
                }
                local function played(target, results)
                    record.players[target] = { at = at - 8000, team = 0, revision = 1 }
                    for match, honor in ipairs(results) do
                        local sequence = #record.ledger + 1
                        local id = ("%016x"):format(sequence)
                        record.ledger[sequence] = {
                            id = id,
                            target = target,
                            delta = honor,
                            amount = honor,
                            rule = 1,
                            match = match,
                            source = "N",
                            at = at - 600,
                            reason = "",
                        }
                        record.index[id], record.head = sequence, sequence
                    end
                end
                played(me, { 612, 480, 733 })
                played(rivals[1], { 905, 310, 655 })
                played(rivals[2], { 540, 720 })
                played(rivals[3], { 388 })
                key = Model.key(event)
                core.guild.competitions[key] = record
                before =
                    { ui.competitions and ui.competitions.screen, ui.competitions and ui.competitions.key }
                ui:navigate("competitions", nil, key)
                after(ui.competitions)
                client.settle()
            end,
            after = function()
                core.guild.competitions[key] = nil
                core.competitions.archives = nil
                -- Later pages start from the screen they would have found.
                ui.competitions.screen, ui.competitions.key = before[1], before[2]
                client.settle()
            end,
        }
    end
    -- Tesoro › Registro: results given by hand and by the game, a tie
    -- recounted, a deleted race and a race of which only the podium came.
    local function awardLog(name, after)
        local saved
        list[#list + 1] = {
            name = name,
            page = "awardLog",
            open = function()
                local guild, at = core.guild, core.platform:serverTime()
                saved = {
                    guild.competitionResults,
                    guild.pointLedger,
                    guild.competitions,
                    guild.removals,
                    guild.tournaments,
                }
                local me, roll = core.character, {}
                for guid in pairs(core.roster.members) do
                    roll[#roll + 1] = guid
                end
                table.sort(roll)
                guild.awardLog = nil
                guild.competitionResults, guild.pointLedger, guild.competitions = {}, {}, {}
                guild.removals, guild.tournaments = {}, {}
                local function add(index, title, days, scores, prizes, source)
                    local id = roll[2] .. ":" .. ("%016x"):format(index)
                    local result = {
                        id = id,
                        kind = "competition",
                        owner = roll[2],
                        title = title,
                        at = at - days * 86400,
                        hidden = false,
                        participants = {},
                        tournamentScores = scores and {},
                        prizes = prizes,
                        standings = {},
                    }
                    local rows = {}
                    for place, points in ipairs(scores or { 1 }) do
                        local guid = roll[place]
                        if scores then
                            result.tournamentScores[guid] = points
                        end
                        if place <= 3 then
                            result.standings[place] = { rank = place, members = { guid } }
                        end
                        for part = 1, 2 do
                            local entry = ("%08x%08x"):format(place, part)
                            local delta = part == 1 and points - 5 or 5
                            rows[entry] = {
                                id = entry,
                                sequence = place * 2 + part,
                                target = guid,
                                actor = part == 1 and guid or roll[2],
                                delta = delta,
                                originalDelta = delta,
                                source = part == 1 and "N" or source or "M",
                                at = result.at - 600,
                                reason = part == 1 and "" or "Cinghiale contato a mano",
                            }
                        end
                    end
                    guild.competitionResults[id] = result
                    guild.pointLedger[id] = scores and rows
                    if scores then
                        guild.competitions[id] = {
                            event = { owner = roll[2], title = title, teams = 0 },
                            players = {},
                            ledger = {},
                            pending = {},
                            index = {},
                            seal = { actor = roll[3], at = result.at, reason = "" },
                        }
                    end
                    return id
                end
                add(1, "Vecchia gara di duelli", 40, nil, { 60, 0, 0 })
                for index = 2, 9 do
                    add(
                        index,
                        index % 2 == 0 and "Caccia ai cinghiali di Durotar" or "Pesca a Orgrimmar",
                        20 - index,
                        { 40 + index, 30, 25, 10, 5 + index },
                        index % 3 ~= 0 and { 100, 50, 25 } or nil,
                        index % 4 == 0 and "C" or "M"
                    )
                end
                local last = roll[2] .. ":" .. ("%016x"):format(9)
                local gone = add(10, "Gara segnata due volte", 2, { 90, 20 }, { 1500, 0, 0 })
                -- Decided by hand by the guild leader.
                local function hand(index, days, points, scaglie, op)
                    local id = ("%016x"):format(700 + index)
                    guild.adjustments[id] = {
                        id = id,
                        kind = "C",
                        key = last,
                        target = roll[1],
                        actor = roll[3],
                        at = at - days * 86400,
                        points = points,
                        scaglie = scaglie,
                        title = guild.competitionResults[last].title,
                        reason = op and "Era in ritardo" or "Aiuto dato agli altri durante la gara",
                        op = op,
                        team = op and 0,
                        revision = op and 1,
                    }
                end
                guild.adjustments = {}
                hand(1, 12, 0, 0, "J")
                hand(2, 1.2, 20, 50)
                hand(3, 1, 0, -10)
                core.awardLog:sync()
                core.awardLog:keep("C", gone, roll[2], at - 7200)
                guild.competitionResults[gone], guild.pointLedger[gone] = nil, nil
                -- Nothing here is a race of the page list.
                guild.competitions = {}
                ui:navigate("awardLog")
                ui:viewOf("awardLog"):choose(roll[1] or me)
                if after then
                    after(ui:viewOf("awardLog"))
                end
                client.settle()
            end,
            after = function()
                local guild = core.guild
                guild.competitionResults, guild.pointLedger, guild.competitions, guild.removals, guild.tournaments =
                    saved[1], saved[2], saved[3], saved[4], saved[5]
                guild.awardLog, guild.pointTotals, guild.adjustments = nil, nil, nil
                client.settle()
            end,
        }
    end
    awardLog("tesoro-registro")
    Fixtures.awardLog = list[#list]
    awardLog("tesoro-registro-gara", function(view)
        view.moveRows[3]:Click()
    end)
    awardLog("tesoro-registro-mano", function(view)
        view.moveRows[2]:Click()
    end)
    awardLog("tesoro-registro-cerca", function(view)
        view.search:SetText("zzz")
    end)
    -- Scaglie outside every event, from Tesoro.
    local function giving(name, after, logged)
        list[#list + 1] = {
            name = name,
            page = logged and "awardLog" or "treasury",
            open = function()
                local service, others = core.competitions.adjustments, {}
                for guid in pairs(core.roster.members) do
                    others[#others + 1] = guid
                end
                table.sort(others)
                for index, scaglie in ipairs({ 50, 30, -10 }) do
                    local at = core.platform:serverTime() - index * 7200
                    local target = index == 1 and core.character or others[index + 2]
                    local row = service:row(
                        "C",
                        service:directKey(),
                        "Fuori dagli eventi",
                        target,
                        "Aiuto dato in banca di gilda",
                        at
                    )
                    row.scaglie = scaglie
                    service:data(true)[row.id] = row
                end
                ui:navigate("treasury")
                if after then
                    ui.treasury.give:Click()
                    after(ui.treasury.adjustment, others)
                    ui.treasury:refresh()
                end
                if logged then
                    core.guild.awardLog = nil
                    core.awardLog:sync()
                    ui:navigate("awardLog")
                    ui.awardLog:choose(core.character)
                end
                client.settle()
            end,
            after = function()
                core.guild.adjustments, core.guild.awardLog = nil, nil
                ui.treasury.adjusting = nil
                ui.treasury:refresh()
                client.settle()
            end,
        }
    end
    giving("tesoro-movimenti-mano")
    giving("tesoro-registro-fuori", nil, true)
    giving("tesoro-assegna", function(form, others)
        form.target = others[3]
        form.scaglie:SetText("50")
        form.reason:SetText("Aiuto dato in banca di gilda")
    end)
    giving("tesoro-togli", function(form, others)
        form.action, form.target = "take", others[3]
        form.scaglie:SetText("9000")
        form.reason:SetText("Assegnate per errore")
        form.save:Click()
    end)
    page("eventi-competizioni-campi", function(view)
        view:open(key)
    end)
    page("eventi-competizioni-campi-avviso", function(view)
        view:open(key)
        view.seal:Click()
    end)
    local function archived(view, opened)
        local service, participants, rivals = core.competitions, {}, {}
        for guid in pairs(core.roster.members) do
            rivals[#rivals + 1] = guid
        end
        table.sort(rivals)
        for index = 1, 5 do
            participants[rivals[index]] = { team = 0, attended = index < 5, won = index == 2 }
        end
        local at = core.platform:serverTime()
        local races = {
            {
                key = "a",
                result = { at = at - 86400, participants = participants },
                title = "Gara di pesca d'autunno",
                competitionKind = 1,
                teams = 0,
            },
            {
                key = "b",
                result = { at = at - 9 * 86400, participants = participants },
                title = "Duelli davanti a Orgrimmar",
                competitionKind = 4,
                teams = 0,
            },
        }
        function service.archives()
            return races
        end
        view.historyEntry = opened and races[1] or nil
        view:show("history")
    end
    page("eventi-competizioni-storico-elenco", function(view)
        archived(view)
    end)
    page("eventi-competizioni-storico-gara", function(view)
        archived(view, true)
    end)
    page("eventi-competizioni-classifica", function(view)
        view:open(key)
        view.resultsButton:Click()
    end)
    page("eventi-competizioni-registro", function(view)
        view:open(key)
        view.resultsButton:Click()
        view.toggleAudit:Click()
    end)
    page("eventi-competizioni-risultato", function(view)
        view:open(key)
        view:openScore(view.service:get(view.key))
    end)
    -- Points, Scaglie and enrolments by hand.
    local function adjusting(view, action, target)
        view:open(key)
        view.historyEntry = nil
        view:openAdjustment(view.key)
        local form = view.adjustment
        form.action, form.target = action, target
        if action == "give" or action == "take" then
            form.points:SetText("20")
            form.scaglie:SetText("50")
        end
        form.reason:SetText("Aiuto dato agli altri durante la gara")
        view:refresh()
        return form
    end
    page("eventi-competizioni-assegna", function(view)
        adjusting(view, "give", core.character)
    end)
    page("eventi-competizioni-togli", function(view)
        adjusting(view, "take", core.character).save:Click()
    end)
    page("eventi-competizioni-iscrivi", function(view)
        adjusting(view, "enrol", core.character)
    end)
    page("eventi-competizioni-assegna-gildano", function(view)
        adjusting(view, "enrol").member:Click()
    end)
    page("eventi-competizioni-chiusura", function(view)
        view:open(key)
        view:show("final")
    end)
    -- The tournament of the fixtures, with a stage to confirm.
    local function tournament(name, screen)
        list[#list + 1] = {
            name = name,
            page = "tournaments",
            open = function()
                ui:navigate("tournaments")
                client.settle()
                local view = ui.tournaments
                local record = assert(view.service:list()[1])
                -- A third stage, still open, beside the two confirmed ones.
                if #view.service:stages(record, record.header.first, record.header.finish) < 3 then
                    local ranked = {}
                    for guid in pairs(core.roster.members) do
                        ranked[#ranked + 1] = guid
                    end
                    table.sort(ranked)
                    local start = record.header.finish - 86400
                    local _, id = view.service:addStage(record, "Duelli a Orgrimmar", start)
                    record = view.service:list()[1]
                    local scores = {}
                    for place = 1, 6 do
                        scores[ranked[place]] = (place * 21) % 23 + 4
                    end
                    view.service:setScores(record, id, scores)
                    record = view.service:list()[1]
                end
                view:select(record)
                view.stageID = nil
                for id, stage in pairs(record.stages) do
                    if stage.title == "Duelli a Orgrimmar" then
                        view.stageID = id
                    end
                end
                view.memberID = core.character
                if screen == "adjustment" then
                    view:need("adjustment")
                    view.adjustment:open(view.key)
                    view.adjustment.target = core.character
                end
                view:open(screen)
                client.settle()
            end,
            after = function()
                ui.tournaments:open("list")
                client.settle()
            end,
        }
    end
    tournament("eventi-tornei-tappe", "board")
    tournament("eventi-tornei-tappa-provvisoria", "stage")
    tournament("eventi-tornei-assegna", "adjustment")
    tournament("eventi-tornei-gildano", "member")
    tournament("eventi-tornei-gare", "sources")
    tournament("eventi-tornei-punti", "points")
    tournament("eventi-tornei-concludi", "close")
    tournament("eventi-tornei-tappa-nuova", "newStage")
    -- Changing, ending and deleting: the pages of who manages the events.
    list[#list + 1] = {
        name = "eventi-tornei-vuoto",
        page = "tournaments",
        open = function()
            ui:navigate("tournaments")
            client.settle()
            local service, at = ui.tournaments.service, core.platform:serverTime()
            local _, cup = service:create("Test", at - 86400, at + 60)
            ui.tournaments:select(service:get(cup))
            client.settle()
        end,
        after = function()
            ui.tournaments.service:remove(ui.tournaments.key)
            ui.tournaments:open("list")
            client.settle()
        end,
    }
    tournament("eventi-tornei-modifica", "board")
    local editing = list[#list].open
    list[#list].open = function()
        editing()
        ui.tournaments.edit:Click()
        client.settle()
    end
    tournament("eventi-tornei-cancella", "board")
    local deleting = list[#list].open
    list[#list].open = function()
        deleting()
        ui.tournaments.delete:Click()
        client.settle()
    end
    local function live(view)
        local event = core.guild.competitions[key].event
        event.start = core.platform:serverTime() - 1800
        view:open(key)
    end
    page("eventi-competizioni-cancella", function(view)
        live(view)
        view:askRemove(view.key)
    end)
    page("eventi-competizioni-termina", function(view)
        live(view)
        view:askEnd(view.service:get(view.key))
    end)
    page("eventi-competizioni-gara-in-corso", live)
    -- Over and not closed yet: it stays on the board.
    page("eventi-competizioni-finita", function(view)
        local event = core.guild.competitions[key].event
        event.start = core.platform:serverTime() - 4 * 86400
        view:open(key)
    end)
    page("eventi-competizioni-in-corso", function(view)
        live(view)
        view:openForm(view.service:get(view.key).event, view.key)
    end)
    -- An event of the calendar that is going on, in a series.
    list[#list + 1] = {
        name = "eventi-calendario-in-corso",
        page = "calendar",
        open = function()
            ui:navigate("calendar")
            client.settle()
            local at = core.platform:serverTime()
            local _, event = core.calendar:save({
                kind = "social",
                title = "Serata in taverna",
                description = "",
                location = "Orgrimmar",
                start = at + 60,
                cutoff = at + 60,
                duration = 120,
                minimum = 0,
                maximum = 0,
                capacity = 10,
                tanks = 0,
                healers = 0,
                damage = 0,
            }, nil, 3)
            local record = core.calendar:get(event)
            record.current.created, record.current.start = at - 7200, at - 1800
            record.current.cutoff = at - 1800
            ui.calendar:openEvent(event)
            client.settle()
        end,
        after = function()
            local record = core.calendar:get(ui.calendar.key)
            if record then
                core.calendar:remove(record, true)
            end
            ui.calendar:openBoard()
            client.settle()
        end,
    }
    local calendarView = list[#list]
    list[#list + 1] = {
        name = "eventi-calendario-cancella",
        page = "calendar",
        open = function()
            calendarView.open()
            ui.calendar.cancelSeries:Click()
            client.settle()
        end,
        after = calendarView.after,
    }
    return list
end

-- Diagnostica > Prove: the list, the strip and the page window of the
-- rehearsals (tests/rehearsals.lua checks what each one does).
local rehearsedViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = rehearsedViews(ui, client)
    local function open(group)
        ui:navigate("diagnostics")
        ui.diagnostics.mode = "rehearsals"
        ui.diagnostics.rehearsals.group = group
        ui.diagnostics:refresh()
        client.settle()
    end
    local function close()
        ui.diagnostics.rehearsals.rehearsal:finish(true)
        ui.diagnostics.mode = "status"
        client.settle()
    end
    local function dungeonNotice()
        open("notices")
        ui.diagnostics.rehearsals:start("dungeonNeeded")
        -- The notice comes two seconds after the start.
        local stage = ui.diagnostics.rehearsals.rehearsal
        stage.steps[1].at = 0
        stage:tick()
        client.settle()
    end
    for _, group in ipairs({ "notices", "scenes" }) do
        list[#list + 1] = {
            name = "diagnostica-prove-" .. (group == "notices" and "avvisi" or "pagine"),
            page = "diagnostics",
            open = function()
                open(group)
            end,
            after = function()
                ui.diagnostics.mode = "status"
            end,
        }
    end
    list[#list + 1] = {
        name = "prova-riquadro",
        page = "diagnostics",
        root = function()
            return ui.diagnostics.rehearsals.rehearsal.strip
        end,
        open = function()
            dungeonNotice()
            -- The strip comes once the notice is gone.
            local stage = ui.diagnostics.rehearsals.rehearsal
            stage.ui.groupAlert.card:Hide()
            stage.quietSince = 0
            stage:tick()
            client.settle()
        end,
        after = close,
    }
    list[#list + 1] = {
        name = "prova-dungeon",
        page = "diagnostics",
        root = function()
            return ui.diagnostics.rehearsals.rehearsal.ui.groupAlert.card
        end,
        open = dungeonNotice,
        after = close,
    }
    local function scene(name, id, page, frames)
        list[#list + 1] = {
            name = name,
            page = "diagnostics",
            root = function()
                return ui.diagnostics.rehearsals.rehearsal.window
            end,
            open = function()
                open("scenes")
                ui.diagnostics.rehearsals:start(id)
                if page then
                    ui.diagnostics.rehearsals.rehearsal:openPage(page)
                end
                client.settle()
                for _ = 1, frames or 0 do
                    client.settle(1)
                end
            end,
            after = close,
        }
    end
    scene("prova-gilda-piena", "fullGuild")
    for _, page in ipairs({ "tournaments", "groups", "calendar", "announcements", "notifications" }) do
        scene("prova-gilda-piena-" .. page, "fullGuild", page)
    end
    for _, page in ipairs({ "competitions", "tournaments", "groups", "notifications" }) do
        scene("prova-gilda-vuota-" .. page, "emptyGuild", page)
    end
    scene("prova-pezzi-in-borsa", "gearAtHand")
    scene("prova-missioni-pezzo", "questPiece")
    scene("prova-registro", "awardLog")
    scene("prova-fuori-gilda", "outsidePlayers")
    -- Its other states: groups, a conversation, the listing to publish.
    local function outside(name, step)
        scene(name, "outsidePlayers")
        local entry = list[#list]
        local show = entry.open
        function entry.open()
            show()
            local owner = ui.diagnostics.rehearsals.rehearsal.window.views.groups
            step(owner.outside, owner)
            owner:refresh()
            client.settle()
        end
    end
    outside("prova-fuori-gilda-prima", function(view)
        view.service.searched, view.service.listings = nil, {}
    end)
    outside("prova-fuori-gilda-gruppi", function(view)
        view.tab, view.side = "groups", "outside"
        view.service.offer = 1
        local rehearsal = ui.diagnostics.rehearsals.rehearsal
        rehearsal:invent({ listings = rehearsal.invented.listings })
        view.service.members = nil
    end)
    outside("prova-fuori-gilda-messaggi", function(view)
        local chat = view.service.chats[1]
        view.service:say(
            chat,
            "Sì, vieni pure. Partiamo tra cinque minuti, il tempo di arrivare all’ingresso."
        )
        view.service:heard("Perfetto, arrivo.", chat.name)
        view:openChat(chat)
    end)
    outside("prova-fuori-gilda-annuncio", function(view)
        view.publishing = true
    end)
    scene("prova-ritardatari", "lateRace")
    scene("prova-dati-mancanti", "missingData")
    scene("prova-collezione-pezzi", "collection")
    local pieces = list[#list]
    local openCollection = pieces.open
    function pieces.open()
        openCollection()
        ui.diagnostics.rehearsals.rehearsal.window.views.collection:select("disguise")
        client.settle()
    end
    scene("prova-reputazioni", "reputationsLoading", nil, 5)
    return list
end

-- The windows of the loot of a raid, each one from its rehearsal: `moves` are
-- the seconds to let pass and what the player does then.
--- Makes the event `key` one of yesterday, with what the evening was.
function Fixtures.pastEvening(core, key, options)
    local addon, record = Fixtures.context.runtime, core.calendar:data()[key]
    local event, Date = record.current, addon.CalendarDate
    local today = Date.midnight(Date.toRome(core.platform:serverTime()))
    event.start = Date.fromRome(today - Date.day + 21 * 3600)
    event.cutoff = event.start
    if options.mine then
        event.owner, event.actor = core.character, core.character
        core.policy.displayModerates = function()
            return true
        end
    end
    local people = {}
    for guid, answer in pairs(record.responses) do
        answer.at = event.start - 7200
        people[#people + 1] = guid
    end
    table.sort(people)
    -- One of who was coming was not there.
    table.remove(people)
    addon.RehearsalCases.raidEvening(core, key, options.raid or "barrowDeeps", event.start + 240, people)
    if options.away then
        core.guild.lootLog = nil
    end
end

--- Makes the event `key` begin in half an hour, with what each one has said to have.
function Fixtures.hourBefore(core, key, options)
    local record = core.calendar:data()[key]
    local event, at, people = record.current, core.platform:serverTime(), {}
    event.start, event.cutoff = at + 1700, at + 1700
    if options.mine then
        event.owner, event.actor = core.character, core.character
    end
    core.policy.displayModerates = function()
        return options.mine == true
    end
    for guid in pairs(record.responses) do
        people[#people + 1] = guid ~= core.character and guid or nil
    end
    table.sort(people)
    local rows = {}
    for index, guid in ipairs(people) do
        rows[guid] = index ~= 6 and { repair = 100 - index, drinks = true, food = true } or nil
    end
    rows[people[2]].repair = 18
    rows[people[4]].drinks, rows[people[4]].food = false, false
    rows[people[5]].repair, rows[people[5]].drinks, rows[people[5]].food = 0, false, false
    rows[people[7]].food = false
    rows[core.character] = { repair = 34, drinks = false, food = true }
    core.raidCheck:data(true)[key] = rows
    core.raidCheck.reading = nil
    core.raidCheck.sample = options.broken and { repair = 0, broken = 2, drinks = 3, food = 0 }
        or { repair = 34, broken = 0, drinks = 0, food = 12 }
end

function Fixtures.noHourBefore(core)
    core.guild.raidChecks, core.raidCheck.sample, core.raidCheck.reading = nil, nil, nil
    core.policy.displayModerates = nil
end

function Fixtures.noEvening(core)
    core.guild.lootLog, core.guild.raidReports, core.policy.displayModerates = nil, nil, nil
end

local lootNightViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = lootNightViews(ui, client)
    local clock = client.now
    local function loot(name, id, moves, root)
        local shift, platform, time, server = 0, nil, nil, nil
        local function stage()
            return ui.diagnostics.rehearsals.rehearsal
        end
        list[#list + 1] = {
            name = "bottino-" .. name,
            page = "diagnostics",
            root = function()
                local desk = stage().ui.lootDesk
                return root and root(desk) or desk.roll.frame
            end,
            open = function()
                ui:navigate("diagnostics")
                ui.diagnostics.mode = "rehearsals"
                ui.diagnostics:refresh()
                client.settle()
                shift = 0
                ui.diagnostics.rehearsals:start(id)
                platform = stage().core.platform
                time, server = rawget(platform, "time"), rawget(platform, "serverTime")
                function client.now()
                    return clock() + shift
                end
                platform.time = client.now
                function platform.serverTime()
                    return math.floor(getmetatable(platform).__index.serverTime(platform) + shift)
                end
                local function pass(seconds)
                    for _ = 1, seconds * 2 do
                        shift = shift + 0.5
                        stage():tick()
                        stage().ui.lootDesk:refresh()
                    end
                end
                pass(3)
                for _, move in ipairs(moves) do
                    pass(move[1])
                    if move[2] then
                        move[2](stage().ui.lootDesk, stage())
                    end
                    stage().ui.lootDesk:refresh()
                end
                client.settle()
            end,
            after = function()
                platform.time, platform.serverTime, client.now = time, server, clock
                ui.diagnostics.rehearsals.rehearsal:finish(true)
                ui.diagnostics.mode = "status"
                client.settle()
            end,
        }
    end
    local function press(key)
        return function(desk)
            desk.roll.parts[key]:Click()
        end
    end
    local function window(desk)
        return desk.list.frame
    end
    local function strip(desk)
        return desk.roll.strip
    end
    local function start(desk)
        desk.list.rows[1].button:Click()
    end
    loot("elenco", "lootReserved", {}, window)
    loot("elenco-assegna", "lootMaster", {}, window)
    loot("registro", "lootRecord", {}, window)
    loot("registro-prima", "lootRecord", {
        {
            0,
            function(desk)
                desk.list:turn(1)
            end,
        },
    }, window)
    loot("master-loot", "masterLootOff", {}, function(desk)
        return desk.strip
    end)
    loot("tiro-presenta", "lootReserved", { { 4.5 } })
    loot("tiro-prenotato", "lootReserved", { { 8 } })
    loot("tiro-libero", "lootFree", { { 8 } })
    loot("tiro-attesa", "lootReserved", { { 8, press("N") } })
    loot("tiro-dado", "lootReserved", { { 8, press("N") }, { 2 } })
    loot("tiro-numero", "lootReserved", { { 8, press("N") }, { 3.5 } })
    loot("tiro-in-testa", "lootReserved", { { 8, press("N") }, { 6.5 } })
    loot("tiro-vinto", "lootReserved", { { 8, press("N") }, { 13 } })
    loot("tiro-perso", "lootFree", { { 8, press("G") }, { 13 } })
    loot("tiro-altri", "lootWatched", { { 8 } }, strip)
    loot("tiro-consegna", "lootMaster", {
        { 0, start },
        { 16, press("more") },
    })
    loot("tiro-conferma", "lootMaster", {
        { 0, start },
        {
            16,
            function(desk)
                desk.roll.asks = "again"
            end,
        },
    })
    loot("tiro-disconnesso", "lootReserved", {
        { 9 },
        {
            0,
            function(_, stage)
                local night, other = stage.core.lootNight, stage.guests[2]
                night.masterGuid = stage.core.character
                stage:replace(night, "tick", function() end)
                night.roll.giver = night.masterGuid
                night.roll.phase, night.mine = "waiting", { choice = "P", at = 0 }
                night.roll.people[night.masterGuid].choice = "P"
                night.wait = { reason = "gone", guid = other, till = stage.core.platform:time() + 40 }
            end,
        },
    })
    -- Everybody passes on the piece of a row.
    local function unwanted(row)
        return function(desk, stage)
            local night = stage.core.lootNight
            stage:replace(night, "systemLine", function() end)
            desk.list.rows[row].button:Click()
            local signal = night.roll.signal
            function night.roll.signal(roll, guid, at)
                return signal(roll, guid, at, "P", 1)
            end
        end
    end
    loot("tiro-senza-riserve", "lootMaster", { { 0, unwanted(1) }, { 18 } })
    loot("tiro-senza-richieste", "lootMaster", { { 0, unwanted(4) }, { 18 } })
    -- A client that keeps the lines of `/roll` from the addons.
    local function hide(_, stage)
        stage:replace(stage.core.platform.api, "issecretvalue", function(value)
            return type(value) == "string" and value:find(" rolls ", 1, true) ~= nil
        end)
    end
    loot("nascosto-tiro", "lootReserved", { { 0, hide }, { 8, press("N") }, { 6 } })
    loot("nascosto-assegna", "lootMaster", { { 0, hide }, { 0, start }, { 16 } })
    loot("tiro-pari", "lootReserved", {
        { 9 },
        {
            0,
            function(desk, stage)
                local roll = stage.core.lootNight.roll
                roll.tie, roll.kind = true, "T"
                desk.roll.lastRows =
                    { { guid = stage.guests[2], value = 64 }, { guid = stage.core.character, value = 64 } }
                desk.roll.roll = nil
            end,
        },
    })
    loot("a-chi", "lootMaster", {
        {
            0,
            function(desk)
                desk:pick(1)
            end,
        },
    }, function(desk)
        return desk.picker.frame
    end)
    return list
end

-- The notices over the game, one by one and together on the whole screen.
local noticeViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = noticeViews(ui, client)
    local core = ui.core
    local function first(rows, wanted)
        local keys = {}
        for key, row in pairs(rows or {}) do
            if not wanted or wanted(row) then
                keys[#keys + 1] = key
            end
        end
        table.sort(keys)
        return keys[1]
    end
    local function notify(key, page, entity, subject, points, importance)
        local entry = { key = key, page = page, entity = entity, at = core.platform:serverTime() }
        ui:notify(key, subject, points, entry, importance)
    end
    local samples = {
        ["avviso-evento"] = function()
            local key = first(core.guild.calendar)
            local title = core.calendar:get(key).current.title
            notify("noticeCalendar15", "calendar", key, title, nil, "important")
        end,
        ["avviso-annuncio"] = function()
            notify("noticeAnnouncement", "announcements", first(core.guild.announcements))
        end,
        ["avviso-ordine"] = function()
            local data = core.crafting:data(false)
            notify("noticeOrderShipped", "crafting", first(data.shared))
        end,
        ["avviso-ricetta"] = function()
            notify("noticeRecipeWanted", "recipeExchange", nil, "Grorok cerca Formula: Enchant Weapon")
        end,
        ["avviso-gara"] = function()
            local key = first(core.guild.competitions)
            notify("noticeCompetition", "competitions", key, core.competitions:get(key).event.title)
        end,
        ["avviso-punti"] = function()
            notify("noticeCompetitionPoints", nil, nil, "Caccia ai cinghiali", 15)
        end,
        ["avviso-scaglie"] = function()
            notify("noticeScaglieWon", "treasury", nil, "Caccia ai cinghiali", 100)
        end,
        ["avviso-lungo"] = function()
            notify("noticeArtisanIncompatible", "crafting")
        end,
        ["avviso-specializzazione"] = function()
            local profile = core.profiles:localProfile(core.character)
            local saved, row = profile.professions, { slot = 1, id = 165, rank = 225, maximum = 300 }
            profile.professions = { values = { row } }
            notify("noticeSpecialization", "rewardRecipeMaterials", "165", "Leatherworking")
            profile.professions = saved
        end,
    }
    local function add(name, root, open)
        list[#list + 1] = {
            name = name,
            page = "notifications",
            root = root,
            open = function()
                if ui.frame:IsShown() then
                    ui:toggle()
                end
                ui.pendingNotices = nil
                ui:hideNotices()
                open()
                client.settle()
            end,
            after = function()
                ui:hideNotices()
                ui:show()
                client.settle()
            end,
        }
    end
    -- The first opening after an update: Home under the "Novità" window.
    list[#list + 1] = {
        name = "home-novita",
        page = "overview",
        open = function()
            if ui.frame:IsShown() then
                ui:toggle()
            end
            ui.page = "options"
            ui.releaseNotes, ui.releaseNotesPending = Fixtures.context.addon.L.releaseChanges[1], true
            ui:toggle()
            client.settle()
        end,
        after = function()
            ui.frame.newsWindow:Hide()
        end,
    }
    -- After many skipped versions: the notes scroll and the buttons stay.
    list[#list + 1] = {
        name = "home-novita-lunga",
        page = "overview",
        open = function()
            local lines = {}
            for _, entry in ipairs(Fixtures.context.addon.L.releaseChanges) do
                for _, line in ipairs(entry) do
                    lines[#lines + 1] = line
                end
            end
            if ui.frame:IsShown() then
                ui:toggle()
            end
            ui.releaseNotes, ui.releaseNotesPending = lines, true
            ui:toggle()
            client.settle()
        end,
        after = function()
            local news = ui.frame.newsWindow
            local width, height = news.card:GetWidth(), news.card:GetHeight()
            assert(height < width and height < ui.frame:GetHeight() and width < ui.frame:GetWidth())
            news:Hide()
        end,
    }
    local order = {}
    for name in pairs(samples) do
        order[#order + 1] = name
    end
    table.sort(order)
    for _, name in ipairs(order) do
        add(name, function()
            return ui.toasts[1]
        end, samples[name])
    end
    add("avvisi-insieme", function()
        return client.env.UIParent
    end, function()
        samples["avviso-evento"]()
        samples["avviso-annuncio"]()
        for _, entry in ipairs(core.groups:list("dungeon", core.platform:serverTime())) do
            if not entry.own then
                ui.groupAlert = ui.groupAlert or Fixtures.context.addon.GroupAlert.new(ui)
                assert(ui.groupAlert:show("noticeSignalDungeonNeeded", { entity = entry.key }, {}, ""))
                break
            end
        end
    end)
    return list
end

--- Walks every profession through its ranks, five by five, and every cap at three character levels
--- and returns a finding wherever the page or Guidami has nothing to say.
function Fixtures.sweep(ui)
    local core, findings, seen = ui.core, {}, {}
    ui.page = "rewardRecipeMaterials"
    ui:show()
    local view = ui.rewardRecipeMaterials
    local profile = core.profiles:localProfile(core.character)
    local member = core.roster.members[core.character]
    local savedLevel, savedSkills, savedRecipes = member.level, profile.professions, profile.recipes
    local titles = {
        [129] = "Pronto soccorso",
        [164] = "Forgiatura",
        [165] = "Conciatura",
        [171] = "Alchimia",
        [182] = "Erbalismo",
        [185] = "Cucina",
        [186] = "Estrazione",
        [197] = "Sartoria",
        [202] = "Ingegneria",
        [333] = "Incantamento",
        [356] = "Pesca",
        [393] = "Scuoiatura",
    }
    local function note(where, text)
        if not seen[where .. text] then
            seen[where .. text] = true
            findings[#findings + 1] = ("sweep | %s | %s"):format(where, text)
        end
    end
    local cases = {}
    for id in pairs(titles) do
        cases[#cases + 1] = { id }
    end
    cases[#cases + 1] = { 185, 356 }
    cases[#cases + 1] = { 164, 186 }
    cases[#cases + 1] = { 171, 182 }
    cases[#cases + 1] = { 202, 186 }
    -- Every recipe of the route learned, so that it asks for bars.
    local function learned(id)
        local recipes = { name = titles[id], values = {} }
        for rank = 1, 299 do
            local addon = Fixtures.context.runtime or Fixtures.context.addon
            local step = addon.ProfessionRoutes.step({ id = id, rank = rank, maximum = 300 }, "Horde")
            recipes.values[step.recipe.id] = {}
        end
        return recipes
    end
    local smithing, engineering = learned(164), learned(202)
    -- Mining read, with the smelts that the two use.
    local smelts = { name = "Estrazione", values = {} }
    for recipe, bar in pairs({ [2657] = { 2840, 2770 }, [3304] = { 3576, 2771 }, [3307] = { 3575, 2772 } }) do
        smelts.values[recipe] = {
            output = {
                item = bar[1],
                minimum = 1,
                maximum = 1,
                materials = { { quantity = 1, options = { { id = bar[2] } } } },
            },
        }
    end
    table.sort(cases, function(a, b)
        return (a[1] * 1000 + (a[2] or 0)) < (b[1] * 1000 + (b[2] or 0))
    end)
    profile.recipes = {}
    for _, case in ipairs(cases) do
        profile.recipes = case[2] == 186 and { [164] = smithing, [186] = smelts, [202] = engineering } or {}
        for _, level in ipairs({ 5, 30, 60 }) do
            member.level = level
            for _, maximum in ipairs({ 75, 150, 225, 300 }) do
                for step = maximum == 300 and 20 or 16, 0, -1 do
                    local rank = math.max(1, maximum - step * 5)
                    local values = {}
                    for index, id in ipairs(case) do
                        values[index] = { id = id, name = titles[id], rank = rank, maximum = maximum }
                    end
                    profile.professions = { observedAt = 1, values = values }
                    local where = ("%s%s"):format(titles[case[1]], case[2] and " + " .. titles[case[2]] or "")
                    local ok, problem = pcall(function()
                        view:setGuidamiActive(false)
                        view:showSkill(case[1])
                        view:setGuidamiActive(true, true)
                    end)
                    local state = view.guidamiState
                    if not ok then
                        note(where, "error " .. tostring(problem))
                    elseif state and state.fault then
                        note(where, ("a fault at %d/%d"):format(rank, maximum))
                    elseif rank == 300 then
                        if state and state.path then
                            note(where, "a step at 300: " .. tostring(state.title))
                        end
                    elseif not state then
                        note(where, ("no step at %d/%d"):format(rank, maximum))
                    elseif state.path then
                        if not state.title or state.title == "" or state.title:find("#%d") then
                            note(where, "title " .. tostring(state.title))
                        elseif not (state.map or state.facts or state.openProfession) then
                            note(where, ("nowhere to go at %d/%d: %s"):format(rank, maximum, state.title))
                        elseif
                            not (
                                state.map
                                or state.lines and state.lines[1]
                                or state.facts and state.facts[1]
                            )
                            and not state.title:find("^Livello %d")
                        then
                            note(where, ("a bare title at %d/%d: %s"):format(rank, maximum, state.title))
                        end
                    end
                end
            end
        end
    end
    view:setGuidamiActive(false)
    member.level, profile.professions, profile.recipes = savedLevel, savedSkills, savedRecipes
    view:showSkill(165)
    return findings
end

-- "Dove farmare": the whole window for Herbalism, the small one for Mining
-- with an area to reach, and Skinning, which has levels instead of a lap.
local gatheringViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = gatheringViews(ui, client)
    local core = ui.core
    local function gathering(name, skill, rank, level, request, after)
        local values, kept, was
        list[#list + 1] = {
            name = name,
            page = "rewardRecipeMaterials",
            root = function()
                return ui.gatheringMap.frame
            end,
            open = function()
                if ui.frame:IsShown() then
                    ui:toggle()
                end
                values = core.profiles:localProfile(core.character).professions.values
                kept, was = Fixtures.context.addon.copy(values), core.roster.members[core.character].level
                values[#values + 1] = { slot = 5, id = skill, name = "", rank = rank, maximum = 300 }
                core.roster.members[core.character].level = level
                core.private:record().gatherMap = after and { small = true } or nil
                request.skill = skill
                assert(ui:openGathering(request), name .. " opens")
                if after then
                    ui.gatheringMap:reach(2)
                end
                client.settle()
            end,
            after = function()
                for index = #values, #kept + 1, -1 do
                    values[index] = nil
                end
                core.roster.members[core.character].level = was
                core.private:record().gatherMap = nil
                ui.gatheringMap.frame:Hide()
                ui:show()
                client.settle()
            end,
        }
    end
    gathering("dove-farmare", 182, 170, 36, {})
    gathering("dove-farmare-mappa", 186, 150, 34, {}, true)
    gathering("dove-farmare-scuoiatura", 393, 277, 47, {})
    return list
end

-- The class guide, for a level 51 Druid who plays the Cat with points of the
-- Bear among them. The icons are the client's: here only their spell ID.
local classGuideViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = classGuideViews(ui, client)
    local core, addon = ui.core, Fixtures.context.addon
    local missionKept
    -- `classID`: of another class, without points spent.
    local function guide(name, section, build, after, classID)
        local member, profile, kept, api
        list[#list + 1] = {
            name = name,
            page = "classGuide",
            open = function()
                member, api = core.roster.members[core.character], core.platform.api
                profile = core.profiles:localProfile(core.character)
                kept = {
                    classID = member.classID,
                    level = member.level,
                    talents = profile.talents,
                    snapshot = core.profiles.buildSnapshot,
                    spells = api.C_Spell,
                }
                member.classID, member.level = classID or 11, 51
                local ranks = classID and {} or addon.ClassGuide.parse(11, "05-50230032123012125000-05")
                local values = {}
                for spell, rank in pairs(ranks) do
                    values[#values + 1] = { spellID = spell, rank = rank, entryID = spell }
                end
                profile.talents = { values = values, observedAt = 1 }
                core.profiles.buildSnapshot = { talents = profile.talents, combat = profile.combat }
                api.C_Spell = {
                    GetSpellName = function() end,
                    GetSpellTexture = function(id)
                        return "Interface\\Icons\\spell_" .. id
                    end,
                }
                if ui.classGuide then
                    ui.classGuide.pane:Hide()
                    ui.activeView = ui.activeView ~= ui.classGuide and ui.activeView or nil
                    ui.classGuide = nil
                end
                ui:navigate("classGuide")
                assert(ui.page == "classGuide", "the class guide opens")
                client.settle()
                ui.classGuide:open(section, build)
                if after then
                    after(ui.classGuide)
                end
                client.settle()
            end,
            after = function()
                member.classID, member.level = kept.classID, kept.level
                profile.talents, api.C_Spell = kept.talents, kept.spells
                core.profiles.buildSnapshot = kept.snapshot
            end,
        }
    end
    local function down(offset)
        return function(view)
            client.settle()
            view.scroll:SetVerticalScroll(offset)
        end
    end
    -- The rotation standing at a moment.
    local function at(time)
        return function(view)
            view.player:setPaused(true)
            view.player:show(time)
        end
    end
    guide("guida-classe", "overview")
    guide("guida-classe-livelli", "overview", nil, down(420))
    guide("guida-classe-gatto", "overview", "feralCat")
    guide("guida-classe-talenti", "talents")
    guide("guida-classe-talenti-perche", "talents", nil, down(420))
    guide("guida-classe-talenti-60", "talents", "druidBalance")
    guide("guida-classe-statistiche", "gear", "feralCat")
    guide("guida-classe-statistiche-orso", "gear", "feralBear")
    guide("guida-classe-rotazione", "rotation", "feralCat", at(7.6))
    -- The controls and the meters, in sight at the minimum size too.
    guide("guida-classe-rotazione-comandi", "rotation", "feralCat", down(200))
    guide("guida-classe-rotazione-orso", "rotation", "feralBear", at(15.5))
    guide("guida-classe-rotazione-equilibrio", "rotation", "druidBalance", at(5))
    guide("guida-classe-rotazione-cura", "rotation", "druidRestoration", at(6))
    guide("guida-classe-situazioni", "play")
    guide("guida-classe-situazioni-gatto", "play", "feralCat")
    guide("guida-classe-consumabili", "gear", "feralCat")
    guide("guida-classe-errori", "overview", "feralCat")
    -- The class quests: `taken` are done (true) or in the journal ("active").
    local function missions(name, classID, race, level, quest, taken, offset, way, step)
        guide(name, "overview", nil, function(view)
            local log, member = core.platform.api.C_QuestLog, core.roster.members[core.character]
            missionKept = {
                race = member.raceID,
                count = core.platform.api.C_Item.GetItemCount,
                IsQuestFlaggedCompleted = log.IsQuestFlaggedCompleted,
                IsOnQuest = log.IsOnQuest,
                GetQuestObjectives = log.GetQuestObjectives,
                GetTitleForQuestID = log.GetTitleForQuestID,
            }
            core.platform.api.C_Item.GetItemCount = function()
                return 0
            end
            log.IsQuestFlaggedCompleted = function(id)
                return taken[id] == true
            end
            log.IsOnQuest = function(id)
                return taken[id] == "active"
            end
            log.GetQuestObjectives = function()
                return { { type = "monster", text = "0/1", finished = false } }
            end
            log.GetTitleForQuestID = function() end
            member.raceID, member.level = race, level
            view:refresh()
            view:openQuest(quest)
            if way or step then
                view:chooseQuest(view.quest, way, step)
            end
            client.settle()
            if offset then
                view.scroll:SetVerticalScroll(offset)
            end
        end, classID)
        local case, clean = list[#list], list[#list].after
        case.after = function()
            local log = core.platform.api.C_QuestLog
            core.platform.api.C_Item.GetItemCount = missionKept.count
            for key, value in pairs(missionKept) do
                if key ~= "race" and key ~= "count" then
                    log[key] = value
                end
            end
            for _, key in ipairs({ "GetTitleForQuestID", "GetQuestObjectives" }) do
                log[key] = missionKept[key]
            end
            core.roster.members[core.character].raceID = missionKept.race
            clean()
        end
    end
    missions("missioni-classe", 1, 2, 12, 1498, { [1505] = true, [1498] = "active" })
    missions("missioni-classe-mappa", 1, 2, 12, 1498, { [1505] = true, [1498] = "active" }, 190)
    -- Another step open in place of the current one.
    missions("missioni-classe-passi", 1, 2, 12, 1498, { [1505] = true, [1498] = "active" }, 0, nil, 4)
    missions("missioni-classe-druido", 11, 6, 17, 30, { [27] = true, [28] = true, [30] = "active" })
    missions(
        "missioni-classe-druido-mappa",
        11,
        6,
        17,
        30,
        { [27] = true, [28] = true, [30] = "active" },
        250
    )
    missions("missioni-classe-luoghi", 11, 6, 45, 81924, { [81924] = "active" }, 560)
    missions("missioni-classe-nomi", 11, 6, 45, 81924, { [81924] = "active" }, 150)
    missions("missioni-classe-strade", 9, 5, 20, 1472, {})
    -- A long one far ahead opens on its step, a long name in the small window.
    local far = {}
    for _, id in ipairs({ 1825, 1838, 1848, 1839, 1842, 1843, 1840 }) do
        far[id] = true
    end
    far[1844] = "active"
    missions("missioni-classe-avanti", 1, 2, 22, 1844, far)
    missions("missioni-classe-garona", 4, 2, 60, 7498, { [7498] = "active" })
    -- The book to get comes first, and what to bring says from where.
    missions("missioni-classe-libro", 5, 5, 60, 7504, {})
    missions("missioni-classe-materiali", 2, 5, 60, 97179, { [97179] = "active" }, 0)
    missions(
        "missioni-classe-dungeon",
        7,
        2,
        52,
        8413,
        { [8410] = true, [8412] = true, [8413] = "active" },
        700
    )
    guide("guida-classe-pvp", "overview", "pvpCat")
    guide("guida-classe-pvp-statistiche", "gear", "pvpCat")
    guide("guida-classe-pvp-rotazione", "rotation", "pvpCat", at(4.5))
    guide("guida-classe-pvp-bandiera", "play", "pvpCarrier")
    guide("guida-classe-pvp-equilibrio", "play", "pvpBalance")
    guide("guida-classe-pvp-cura", "play", "pvpRestoration")
    guide("guida-classe-pvp-classi", "versus", "pvpCat")
    guide("guida-classe-pvp-oggetti", "gear", "pvpCat")
    -- The other classes: the page of a build, its rotation, its situations
    -- and, against players, what to do against each class.
    for _, row in ipairs({
        { 1, "guerriero", "warriorArms", "pvpArms" },
        { 2, "paladino", "retribution", "pvpRetribution" },
        { 3, "cacciatore", "hunterBeast", "pvpHunterMarksman" },
        { 4, "ladro", "rogueCombat", "pvpRogueSubtlety" },
        { 5, "sacerdote", "priestShadow", "pvpPriestDiscipline" },
        { 7, "sciamano", "shamanEnhancement", "pvpShamanElemental" },
        { 8, "mago", "mageFire", "pvpMageFrost" },
        { 9, "stregone", "warlockDemonology", "pvpWarlockAffliction" },
    }) do
        local name = "guida-" .. row[2]
        guide(name, "overview", nil, nil, row[1])
        guide(name .. "-rotazione", "rotation", row[3], at(9), row[1])
        guide(name .. "-situazioni", "play", row[3], nil, row[1])
        guide(name .. "-pvp-situazioni", "play", row[4], nil, row[1])
        guide(name .. "-pvp-classi", "versus", row[4], nil, row[1])
    end
    -- The second build of each class against players.
    for _, row in ipairs({
        { 1, "furia", "pvpWarriorFury" },
        { 2, "protezione", "pvpPaladinProtection" },
        { 3, "bestie", "pvpHunterBeast" },
        { 4, "combattimento", "pvpRogueCombat" },
        { 5, "sacro", "pvpPriestHoly" },
        { 8, "fuoco", "pvpMageFire" },
        { 9, "distruzione", "pvpWarlockDestruction" },
    }) do
        local name = "guida-pvp-" .. row[2]
        guide(name, "overview", row[3], nil, row[1])
        guide(name .. "-statistiche", "gear", row[3], nil, row[1])
        guide(name .. "-rotazione", "rotation", row[3], at(9), row[1])
        guide(name .. "-situazioni", "play", row[3], nil, row[1])
    end
    return list
end

-- The guides of the game's events, on the days they run.
local gameEventViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = gameEventViews(ui, client)
    local platform = ui.core.platform
    -- On another day the invented guild's records would expire for good, and
    -- the views that follow would miss them.
    local function keepRecords(kept)
        for _, service in ipairs({ ui.core.calendar, ui.core.competitions, ui.core.announcements }) do
            service.prune = kept and function() end or nil
        end
    end
    local function at(name, page, moment, open)
        list[#list + 1] = {
            name = name,
            page = page,
            open = function()
                keepRecords(true)
                platform.serverTime = function()
                    return moment
                end
                ui:navigate(page)
                open(page == "overview" and ui.dashboard or ui.worldEvents)
                client.settle()
            end,
            after = function()
                platform.serverTime = nil
                keepRecords(false)
                ui:navigate("overview")
                client.settle()
            end,
        }
    end
    local function section(key, index)
        return function(view)
            view:open(key)
            view.section = index
            view:refresh(true)
        end
    end
    local boxing, sunday = 1798286400, 1798380000 -- 26 December 13:00, 27 December 15:00.
    at("eventi-mondo", "worldEvents", boxing, section("winterVeil", 0))
    at("eventi-mondo-missioni", "worldEvents", boxing, section("winterVeil", 1))
    at("eventi-mondo-fiera-breve", "worldEvents", 1799150400, section("darkmoonFaire", 0))
    at("eventi-mondo-pesca-breve", "worldEvents", sunday, section("fishingContest", 0))
    at("eventi-mondo-luna-breve", "worldEvents", 1801742400, section("lunarFestival", 0))
    at("eventi-mondo-amore-breve", "worldEvents", 1802520000, section("loveInTheAir", 0))
    at("eventi-mondo-presi", "worldEvents", boxing, function(view)
        section("winterVeil", 0)(view)
        view.ownedOpen = true
        view:refresh(true)
        client.settle()
        view.scroll:SetVerticalScroll(300)
    end)
    at("eventi-mondo-regali", "worldEvents", boxing, section("winterVeil", 2))
    at("eventi-mondo-ricette", "worldEvents", boxing, section("winterVeil", 3))
    at("eventi-mondo-pesca", "worldEvents", sunday, section("fishingContest", 1))
    at("eventi-mondo-fiera", "worldEvents", 1799150400, section("darkmoonFaire", 1))
    at("eventi-mondo-luna", "worldEvents", 1801742400, section("lunarFestival", 2))
    at("eventi-mondo-amore", "worldEvents", 1802520000, section("loveInTheAir", 2))
    at("home-evento", "overview", boxing, function(home)
        home:refresh(true)
    end)
    return list
end

-- Artigianato of a registered artisan: orders that can be made, one taken,
-- and the register of the delivered ones.
local artisanViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = artisanViews(ui, client)
    local core = ui.core
    local function page(name, after)
        list[#list + 1] = {
            name = name,
            page = "crafting",
            settle = 0,
            open = function()
                local crafting, me = core.crafting, core.character
                local at = core.platform:serverTime()
                local others = {}
                for guid in pairs(core.roster.members) do
                    if guid ~= me then
                        others[#others + 1] = guid
                    end
                end
                table.sort(others)
                crafting:setRegistration(165, true)
                local shared = crafting:data(true).shared
                local function order(index, fields)
                    local row = {
                        id = ("%016x"):format(0xA0 + index),
                        owner = others[index],
                        item = 8193,
                        recipe = 10548,
                        profession = 165,
                        quantity = 1,
                        status = "open",
                        method = 2,
                        notes = "",
                        reason = "",
                        created = at - index * 3600,
                        updated = at - index * 3600,
                        expires = at + index * 86400,
                        revision = 1,
                        sent = 0,
                        received = 0,
                        deliveries = {},
                        materials = {},
                    }
                    for key, value in pairs(fields) do
                        row[key] = value
                    end
                    shared[Fixtures.context.addon.Order.key(row.owner, row.id)] = row
                end
                local function material(item, needed, promised, received)
                    return {
                        item = item,
                        needed = needed,
                        promised = promised,
                        received = received or 0,
                        returned = 0,
                    }
                end
                order(1, {
                    notes = "Mi servono per Maraudon di sabato. I materiali li spedisco io.",
                    materials = { material(4304, 14, 14), material(4291, 4, 4) },
                })
                order(2, { item = 8347, recipe = 10650, materials = { material(4304, 6, 0) } })
                order(3, {
                    assignee = me,
                    status = "assigned",
                    materials = { material(4304, 14, 14, 10), material(4291, 4, 4, 4) },
                })
                crafting:touch()
                crafting.listCache = nil
                ui:navigate("crafting")
                after(ui.crafting)
                client.settle()
            end,
            after = function()
                local shared = core.crafting:data(true).shared
                for key, row in pairs(shared) do
                    if row.id:sub(1, 14) == ("0"):rep(14) then
                        shared[key] = nil
                    end
                end
                core.crafting.listCache = nil
                core.crafting:setRegistration(165, false)
            end,
        }
    end
    page("artigianato-da-fare", function(view)
        view.filter = "forMe"
        view:show("board")
    end)
    page("artigianato-da-fare-aperto", function(view)
        view.filter = "forMe"
        view:show("board")
        view.board:toggle(view.board.table.entries[1])
    end)
    page("artigianato-profilo-artigiano", function(view)
        view:openShellTab("registration")
    end)
    return list
end

-- What the client refused, and the list that takes the place of its menus
-- with the gamepad interface.
local blockedViews = Fixtures.views
function Fixtures.views(ui, client)
    local list = blockedViews(ui, client)
    local addon, core = Fixtures.context.runtime or Fixtures.context.addon, ui.core
    local api = core.platform.api
    local function gamepad(on)
        api.Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
        api.C_InputInterfaceStyle = {
            GetCurrentStyle = function()
                return on and 1 or 0
            end,
        }
    end
    list[#list + 1] = {
        name = "diagnostica-blocchi",
        page = "diagnostics",
        open = function()
            ui:navigate("diagnostics")
            local at = core.platform:serverTime()
            core.settings.blockedActions = {
                {
                    event = "marked",
                    method = "currentCoreBindingActive",
                    page = "dungeonLoot",
                    after = "whisper",
                    gamepad = true,
                    at = at - 9000,
                    count = 1,
                },
                {
                    event = "forbidden",
                    method = "SetPreferredGamepadInteractTarget",
                    page = "rewardExperience",
                    after = "map",
                    gamepad = true,
                    at = at - 7000,
                    count = 2882,
                },
            }
            local view = ui.diagnostics
            view.blocked.sweep = {
                rows = {
                    { name = "Pagina Dungeon e Raid", state = "ok", marks = {} },
                    { name = "Mappa", state = "error", marks = { "focusedFrame", "isUIFocused" } },
                    { name = "Missione nel diario", state = "skipped", marks = {} },
                },
            }
            view.modes.buttons.blocked:Click()
            client.settle()
        end,
        after = function()
            core.settings.blockedActions, ui.diagnostics.blocked.sweep = nil, nil
            ui.diagnostics.modes.buttons.status:Click()
        end,
    }
    for _, name in ipairs({ "joystick-sussurro", "joystick-frasi", "joystick-scrivi" }) do
        list[#list + 1] = {
            name = name,
            page = "diagnostics",
            open = function()
                local window, whole = addon.WhisperWindow, name == "joystick-sussurro"
                gamepad(true)
                addon.GameWindows.core = core
                ui:navigate("diagnostics")
                local about = { kind = "group", place = "Scholomance", role = "DPS" }
                window.open(
                    core.platform,
                    core.roster.namedMembers[2].target,
                    nil,
                    whole and { kind = "reply", text = "Ciao, stasera vieni a Scholomance con noi?" } or about
                )
                if name == "joystick-scrivi" then
                    window.write("Ciao, per Scho")
                end
                client.settle()
                addon.GamepadWheel.ui = ui
                addon.GamepadWheel.take(nil, addon.GamepadBoards.host(ui, { frame = window.frame }))
                client.settle()
            end,
            root = function()
                return (Fixtures.context.env or _G).UIParent
            end,
            after = function()
                addon.GamepadWheel.release()
                addon.WhisperWindow.frame:Hide()
                gamepad(false)
            end,
        }
    end
    list[#list + 1] = {
        name = "joystick-elenco",
        page = "diagnostics",
        open = function()
            gamepad(true)
            addon.GameWindows.core = core
            ui:navigate("diagnostics")
            ui.diagnostics.modes.buttons.log:Click()
            ui.diagnostics.characterMenu:SetMenuOpen(true)
            -- The list does not come back with a window closed over it.
            ui.frame:Hide()
            ui.frame:Show()
            assert(not addon.ChoiceList.screen:IsShown(), "the list came back with the window")
            ui.diagnostics.characterMenu:SetMenuOpen(true)
            assert(addon.ChoiceList.screen:IsShown(), "the list does not open")
            client.settle()
        end,
        after = function()
            addon.ChoiceList.close()
            gamepad(false)
            ui.diagnostics.modes.buttons.status:Click()
        end,
    }
    local wheel = addon.GamepadWheel
    for index, name in ipairs({ "1", "2", "bassa" }) do
        local face = index == 2 and 2 or 1
        local available = addon.pageAvailable
        list[#list + 1] = {
            name = "joystick-ruota-" .. name,
            page = "home",
            open = function()
                gamepad(true)
                ui:navigate("home")
                wheel.ui = ui
                if name == "bassa" then
                    addon.pageAvailable = function(page)
                        return page ~= "bisRoad" and available(page)
                    end
                end
                wheel.open()
                addon.pageAvailable = available
                if face == 2 then
                    wheel.press("PADRSHOULDER")
                end
                wheel.press(face == 1 and "PADDRIGHT" or "PADDDOWN")
                client.settle()
            end,
            -- What stands around the wheel goes out of its frame.
            root = function()
                local env = Fixtures.context.env or _G
                local stand = wheel.frame.stand or env.CreateFrame("Frame", nil, env.UIParent)
                wheel.frame.stand = stand
                stand:SetSize(1240, 760)
                stand:SetPoint("CENTER")
                stand:Show()
                wheel.frame:SetParent(stand)
                wheel.frame:ClearAllPoints()
                wheel.frame:SetPoint("CENTER", stand)
                client.settle()
                return stand
            end,
            after = function()
                wheel.release()
                wheel.frame.stand:Hide()
                gamepad(false)
            end,
        }
    end
    list[#list + 1] = {
        name = "joystick-codice",
        page = "home",
        open = function()
            gamepad(true)
            addon.GameWindows.core, wheel.ui = core, ui
            ui:navigate("home")
            ui.linkWindow = ui.linkWindow or addon.LinkWindow.new(ui.frame)
            ui.linkWindow:open("D", "https://discord.gg/esempio")
            client.settle()
            wheel.take()
            client.settle()
        end,
        root = function()
            return (Fixtures.context.env or _G).UIParent
        end,
        after = function()
            ui.linkWindow.frame:Hide()
            wheel.release()
            gamepad(false)
        end,
    }
    list[#list + 1] = {
        name = "joystick-tasti",
        page = "release",
        open = function()
            gamepad(true)
            wheel.ui = ui
            ui:navigate("release")
            wheel.active, wheel.complete = true, true
            addon.GamepadLesson.open(core.platform, ui.frame)
            client.settle()
            wheel.take()
            client.settle()
        end,
        root = function()
            return (Fixtures.context.env or _G).UIParent
        end,
        after = function()
            addon.GamepadLesson.close()
            wheel.active, wheel.complete = nil, nil
            wheel.release()
            gamepad(false)
        end,
    }
    -- What stands over the game with the window closed.
    for _, name in ipairs({ "avviso", "risposta", "seguimi" }) do
        list[#list + 1] = {
            name = "joystick-" .. name,
            page = "home",
            open = function()
                gamepad(true)
                addon.GameWindows.ui, wheel.ui = ui, ui
                if ui.frame:IsShown() then
                    ui:toggle()
                end
                if name == "seguimi" then
                    ui:hideNotices()
                    ui.dungeonWalk:arrive("sunkenTemple", "")
                    ui.dungeonWalk:finish()
                    ui.dungeonWalk:arrive("sunkenTemple", "The Pit of Sacrifice")
                end
                client.settle()
                if name == "avviso" then
                    wheel.complete = true
                    addon.GamepadBoards.tick(ui, true, true)
                else
                    wheel.answer()
                    addon.GamepadPage.tick(1)
                end
                client.settle()
            end,
            root = function()
                return (Fixtures.context.env or _G).UIParent
            end,
            after = function()
                wheel.release()
                addon.GamepadBoards.tick(ui, false)
                ui.dungeonWalk:record().dungeonWalk = nil
                ui.dungeonWalk:leave()
                gamepad(false)
                ui:show()
                client.settle()
            end,
        }
    end
    -- Pages in the hands of the joystick: where they open and what is pressed.
    local pages = {
        { "panoramica", "overview", "PADDDOWN" },
        { "panoramica-stretta", "overview", wide = 907 },
        { "panoramica-evento", "overview", waits = true },
        {
            "panoramica-traguardi",
            "overview",
            "PADDDOWN",
            "PADDDOWN",
            "PADDDOWN",
            "PADDDOWN",
            "PADDDOWN",
            "PADDDOWN",
            form = "milestones",
        },
        { "panoramica-sotto", "overview", "PADDDOWN", "PADDDOWN", "PADDDOWN" },
        { "pagina", "members", "PADDDOWN" },
        { "altro", "members", "PADDDOWN", "PAD4" },
        { "equipaggiamento", "upgrades" },
        { "equipaggiamento-scelta", "upgrades", "PADDLEFT", "PADDLEFT" },
        { "equipaggiamento-sotto", "upgrades", "PADDDOWN", "PADDDOWN", "PADDDOWN" },
        { "bis", "bisRoad", bis = "todo" },
        { "bis-frattempo", "bisRoad", bis = "meanwhile" },
        { "bis-manca", "bisRoad", bis = "gear" },
        { "bis-dettaglio", "bisRoad", bis = "detail" },
        { "missioni", "rewardExperience", form = "tour" },
        { "missioni-fermata", "rewardExperience", form = "tourStop" },
        { "missioni-zone", "rewardExperience", form = "tourZones" },
        { "missioni-gruppo", "rewardExperience", form = "tourGroup" },
        { "missioni-tutte", "rewardExperience", "PADDDOWN", form = "tourAll" },
        { "missioni-spazio", "rewardExperience", form = "tourSpace" },
        { "missioni-spazio-chiedi", "rewardExperience", "PAD1", form = "tourSpace" },
        { "classe", "classGuide" },
        { "classe-rotazione", "classGuide", form = "rotation" },
        { "professioni", "rewardRecipeMaterials" },
        { "professione", "rewardRecipeMaterials", "PAD1" },
        { "professione-passo", "rewardRecipeMaterials", form = "professionStep" },
        { "professione-passi", "rewardRecipeMaterials", form = "professionSteps" },
        { "professioni-sbloccata", "rewardRecipeMaterials", form = "pathsUnlocked" },
        { "professione-sbloccata", "rewardRecipeMaterials", form = "pathsUnlockedInside" },
        { "artigianato", "crafting", order = "all" },
        { "artigianato-miei", "crafting", "PAD4", order = "mine" },
        { "artigianato-registro", "crafting", order = "audit" },
        { "artigianato-ordine", "crafting", "PAD1", order = "all" },
        { "artigianato-ricette", "crafting", "PADDDOWN", order = "catalog" },
        { "artigianato-ricetta", "crafting", "PAD1", order = "catalog" },
        { "artigianato-modulo", "crafting", "PAD3", order = "catalog" },
        { "artigianato-profilo", "crafting", form = "artisanProfile" },
        { "scoperte", "collection" },
        { "scoperta", "collection", "PADDRIGHT", "PAD1" },
        { "reputazioni", "reputations" },
        { "gare", "competitions" },
        { "tornei", "tournaments" },
        { "scaglie", "treasury" },
        { "scaglie-come", "treasury", list = "ways" },
        { "scaglie-bottega", "treasury", list = "shop" },
        { "registro", "treasury", form = "log" },
        { "registro-persona", "treasury", form = "logPerson" },
        { "registro-dettaglio", "treasury", form = "logFacts" },
        { "quadro", "guildBoard" },
        { "quadro-sessanta", "guildBoard", list = "gear" },
        { "quadro-sotto", "guildBoard", list = "under" },
        { "quadro-aiutare", "guildBoard", list = "help" },
        { "quadro-ruoli", "guildBoard", list = "roles" },
        { "quadro-occhio", "guildBoard", list = "watch" },
        { "quadro-entrate", "guildBoard", list = "moves" },
        { "annunci", "announcements" },
        { "reclutamento-ferma", "recruiting" },
        { "reclutamento", "recruiting", form = "recruit" },
        { "reclutamento-contatti", "recruiting", form = "recruitContacts" },
        { "reclutamento-numeri", "recruiting", form = "recruitNumbers" },
        { "reclutamento-testi", "recruiting", form = "recruitTexts" },
        { "reclutamento-modulo", "recruiting", form = "recruitForm" },
        { "reclutamento-tasto", "recruiting", form = "recruitLook" },
        { "discord", "discord" },
        { "discord-canali", "discord", form = "discordChannels" },
        { "accessi-chiave", "rewardAccess", form = "accessKey" },
        { "notifiche", "notifications" },
        { "cerca", "search" },
        { "cerca-trovati", "search", "PADDDOWN", found = "mar" },
        { "opzioni", "options" },
        { "opzioni-tasti", "options", "PADDDOWN", "PADDDOWN", "PAD1", form = "joystickKeys" },
        { "suoni", "sounds" },
        { "avvisi", "notificationSettings" },
        { "festa", "worldEvents", form = "feast" },
        { "missione-dungeon", "dungeonQuests", form = "dungeonQuest" },
        { "copie", "publicCopies" },
        { "amministrazione", "administration" },
        { "quadro-campagne", "guildBoard", form = "pastCampaigns" },
        { "quadro-rendimento", "guildBoard", form = "pastYield" },
        { "obiettivi", "goals", form = "goalsRaids" },
        { "obiettivi-nessuno", "goals", form = "goalsNone" },
        { "obiettivi-roster-scelto", "goals", form = "goalsRosters" },
        { "obiettivi-mie-sere", "goals", form = "goalsMine" },
        { "obiettivi-sere", "goals", form = "goalsEvenings" },
        { "obiettivi-proposte", "goals", form = "goalsProposals" },
        { "obiettivi-nuovo", "goals", form = "goalsForm" },
        { "obiettivi-modifica", "goals", form = "goalsChange" },
        { "obiettivi-orari", "goals", form = "goalsHours" },
        { "obiettivi-roster", "goals", form = "goalsRoster" },
        { "obiettivi-squadra", "goals", form = "goalsSquad" },
        { "obiettivi-pronti", "goals", form = "goalsReady" },
        { "accessi", "rewardAccess" },
        { "accessi-gilda", "rewardAccess", form = "accessGuild" },
        { "ricette", "recipeExchange", form = "recipes" },
        { "ricette-gilda", "recipeExchange", form = "recipesAsked" },
        { "calendario", "calendar", "PADDDOWN" },
        { "compagni", "groups", "PADDDOWN" },
        { "compagni-dettaglio", "groups", "PADDDOWN", "PAD1" },
        { "compagni-mia", "groups", "PADDDOWN", "PAD1", mine = true },
        { "compagni-gruppo", "groups", "PADDDOWN", "PAD1", mine = "dungeon" },
        { "calendario-dettaglio", "calendar", "PADDDOWN", "PADDDOWN", "PAD1" },
        { "raid", "calendar", event = { { minimum = 58 }, "THDDDDD" } },
        { "raid-risposto", "calendar", event = { { minimum = 58 }, "THDDDDD", "CT" } },
        { "raid-risposte", "calendar", "PADRSHOULDER", "PADDDOWN", event = { {}, "THDDDDD", "CD" } },
        { "raid-altro", "calendar", "PAD4", event = { {}, "THDDDDD", "CD" } },
        { "raid-riserve", "calendar", "PADRSHOULDER", "PADRSHOULDER", event = { {}, "THDDDDD", "CD" } },
        { "raid-regole", "calendar", "PADLSHOULDER", event = { {}, "THDDDDD", "CD" } },
        { "profilo", "members", "PADDDOWN", "PAD1" },
        { "profilo-proprio", "members", member = true },
        { "profilo-equip", "members", "PADRSHOULDER", member = true },
        { "reputazione", "reputations", "PADDDOWN", "PADDDOWN", reputation = 576 },
        { "boss", "dungeonLoot", guide = { "blackrockDepths", "Phalanx" } },
        { "boss-abilita", "dungeonLoot", "PADRSHOULDER", guide = { "blackrockDepths", "Phalanx" } },
        { "boss-bottino", "dungeonLoot", "PADLSHOULDER", guide = { "blackrockDepths", "Phalanx" } },
        { "boss-fasi", "dungeonLoot", "PADRSHOULDER", guide = { "onyxiasLair", "Onyxia" } },
        { "boss-percorso", "dungeonLoot", guide = { "blackrockDepths", "" } },
        { "boss-mappe", "dungeonLoot", "PADRSHOULDER", guide = { "blackrockDepths", "" } },
        { "boss-mappe-tappa", "dungeonLoot", "PADRSHOULDER", guide = { "direMaulWest", "" } },
        { "boss-mappe-semplici", "dungeonLoot", "PADRSHOULDER", guide = { "sunkenTemple", "" } },
        { "equipaggiamento-anello", "upgrades", form = "pair" },
        { "dungeons", "dungeonLoot", "PADDRIGHT" },
        { "dungeon", "dungeonLoot", dungeon = { dungeonKey = "blackrockDepths" } },
        { "dungeon-bottino", "dungeonLoot", dungeon = { dungeonKey = "blackrockDepths", chapter = "loot" } },
        { "dungeon-missioni", "dungeonLoot", dungeon = { dungeonKey = "maraudon", chapter = "quests" } },
        { "evento-modulo", "calendar", form = "event" },
        { "evento-modulo-elenco", "calendar", "PAD1", form = "event" },
        { "evento-modulo-raid", "calendar", "PAD1", form = "raid" },
        { "gruppo-modulo", "groups", form = "group" },
        { "gruppo-modulo-aiuto", "groups", form = "help" },
        { "gruppo-modulo-ruoli", "groups", "PADDDOWN", "PAD1", form = "groupDungeon" },
        {
            "ordine-modulo",
            "crafting",
            "PAD3",
            "PADDDOWN",
            "PADDDOWN",
            "PADDDOWN",
            "PADDDOWN",
            "PADDDOWN",
            "PADDRIGHT",
            "PADDRIGHT",
            "PADDDOWN",
            order = "catalog",
        },
        { "ordine-modulo-chi", "crafting", "PAD3", "PADDDOWN", "PAD1", order = "catalog" },
        { "annunci-modulo", "announcements", form = "announcement" },
        {
            "raid-riserve-persone",
            "calendar",
            event = { {}, "THDDDDD", "CD" },
            form = "reservesPeople",
        },
        { "raid-riserve-mie", "calendar", event = { {}, "THDDDDD", "CD" }, form = "reservesMine" },
        { "raid-riserve-bottino", "calendar", event = { {}, "THDDDDD", "CD" }, form = "reserves" },
        { "dove-farmare", "calendar", form = "farm" },
        { "dove-trovarlo", "calendar", form = "spots" },
        {
            "raid-resoconto",
            "calendar",
            event = { { title = "The Barrow Deeps", location = "The Barrow Deeps" }, "TTHHHDDDD", "CD" },
            form = "report",
        },
        {
            "raid-prima",
            "calendar",
            event = { { title = "The Barrow Deeps", location = "The Barrow Deeps" }, "TTHHHDDDD", "CD" },
            form = "before",
        },
        {
            "raid-prima-chi",
            "calendar",
            event = { { title = "The Barrow Deeps", location = "The Barrow Deeps" }, "TTHHHDDDD", "CD" },
            form = "beforeWho",
        },
        { "raid-regole-scelte", "calendar", event = { {}, "THDDDDD", "CD" }, form = "rules" },
        { "torneo", "tournaments", form = "cup" },
        { "torneo-tappe", "tournaments", form = "cupStages" },
        { "torneo-tappa", "tournaments", form = "cupStage" },
        { "torneo-punti", "tournaments", form = "cupPoints" },
        { "torneo-modulo", "tournaments", form = "cupForm" },
        { "gare", "competitions", form = "races" },
        { "gara", "competitions", form = "race" },
        { "gara-classifica", "competitions", form = "raceResults" },
        { "gara-registro", "competitions", form = "raceAudit" },
        { "gara-risultato", "competitions", form = "raceScore" },
        { "gara-mancano", "competitions", form = "raceWaiting" },
        { "gara-chiusura", "competitions", form = "raceFinal" },
        { "gara-modulo", "competitions", form = "raceForm" },
        { "gara-modulo-punti", "competitions", form = "raceFish" },
        { "gara-bottino", "competitions", form = "raceLoot" },
        { "lettere", "search", typed = "Ma" },
        { "campo", "groups", typed = "gra" },
        { "note", "groups", typed = "Puntuali.", notes = true },
    }
    for _, step in ipairs(pages) do
        list[#list + 1] = {
            name = "joystick-" .. step[1],
            page = step[2],
            open = function()
                gamepad(true)
                addon.GameWindows.ui = ui
                -- The window there is scaled to the screen; here at its own size.
                step.screen = { client.screenWidth, client.screenHeight }
                client.screenWidth, client.screenHeight = step.wide or 1209, 680
                ui.core.settings.joystickTaught = true
                if step.waits then
                    step.restore = select(2, Fixtures.waitingEvent(addon, ui.core))
                end
                ui.frame:Hide()
                ui:openTab(step[2])
                if step.reputation then
                    ui.reputations:select(step.reputation)
                end
                client.settle()
                wheel.ui = ui
                wheel.take()
                client.settle()
                if step.order == "catalog" then
                    ui:openTab("crafting#catalog")
                    for _ = 1, 40 do
                        ui.craftingPad.catalog.nextStep = 0
                        ui.craftingPad.catalog:advance()
                    end
                elseif step.order then
                    ui.craftingPad.filter = step.order
                end
                if step.order then
                    ui.craftingPad:refresh()
                    addon.GamepadPage.read()
                    client.settle()
                end
                if step[2] == "guildBoard" or step[2] == "treasury" or step.found then
                    local view, movements = ui[step[2] .. "Pad"], addon.Scaglie.movements
                    view.listed = step.list or view.listed
                    if step.found then
                        addon.Letters.close()
                        view.field:SetText(step.found)
                        for _ = 1, 200 do
                            view.nextStep, view.nextDraw = 0, 0
                            view:step()
                        end
                    elseif step[2] == "guildBoard" then
                        Fixtures.guildState()
                    else
                        local at = ui.core.platform:serverTime()
                        addon.Scaglie.movements = function()
                            return {
                                {
                                    id = "a",
                                    at = at - 7200,
                                    amount = 50,
                                    direct = true,
                                    reason = "Aiuto dato in banca",
                                },
                                {
                                    id = "b",
                                    at = at - 90000,
                                    amount = 150,
                                    title = "Caccia nelle Paludi",
                                    place = 1,
                                },
                                {
                                    id = "c",
                                    at = at - 900000,
                                    amount = 75,
                                    kind = "tournament",
                                    title = "Torneo delle Vipere",
                                    place = 3,
                                },
                                {
                                    id = "d",
                                    at = at - 990000,
                                    amount = -20,
                                    direct = true,
                                    reason = "Date per errore",
                                },
                            }
                        end
                        view:refresh()
                    end
                    addon.GamepadPage.read()
                    client.settle()
                    step.restore = function()
                        addon.Scaglie.movements = movements
                    end
                end
                if step.guide then
                    local found
                    for _, stop in ipairs((addon.DungeonRoute.stops(step.guide[1]))) do
                        if step.guide[2] ~= "" then
                            found = stop.name:find(step.guide[2], 1, true) and stop or found
                        end
                    end
                    ui:navigate("dungeonGuide", nil, { key = step.guide[1], group = found and found.group })
                    for _ = 1, 30 do
                        ui.dungeonGuidePad:refresh()
                    end
                    addon.GamepadPage.read()
                    client.settle()
                end
                if step.member then
                    ui:openMember(ui.core.character)
                    addon.GamepadPage.read()
                    client.settle()
                end
                if step.mine then
                    step.restore = Fixtures.ownSearch(ui.groupsPad, step.mine == "dungeon")
                end
                if step.event then
                    Fixtures.gathering(step.event[1], step.event[2], step.event[3], function(key, finish)
                        step.restore = finish
                        ui.calendarPad:openEvent(key)
                    end)()
                    addon.GamepadPage.read()
                    client.settle()
                end
                if step.form then
                    Fixtures.padForms[step.form](ui, step, addon, client)
                    addon.GamepadPage.read()
                    client.settle()
                end
                if step.dungeon then
                    ui:navigate("activities", nil, step.dungeon)
                    for _ = 1, 30 do
                        ui.activitiesPad.upgrades:measure(
                            addon.DungeonCatalogue.equipment(step.dungeon.dungeonKey)
                        )
                        ui.activitiesPad:refresh()
                    end
                    addon.GamepadPage.read()
                    client.settle()
                end
                if step.bis then
                    ui.bisRoadPad.refresh = nil
                    Fixtures.bearRoad(step.bis)
                    addon.GamepadPage.read()
                    client.settle()
                end
                if step[2] == "upgrades" then
                    for _ = 1, 30 do
                        ui.upgrades:refresh()
                    end
                    addon.GamepadPage.read()
                    client.settle()
                end
                for index = 3, #step do
                    wheel.press(step[index])
                    addon.GamepadPage.release(step[index])
                    client.settle()
                end
                if step.typed then
                    local letters = addon.Letters
                    if not letters.field then
                        local field = addon.Theme.textField(ui.frame, 200, "Note", 120)
                        field.notes = step.notes and addon.L.letters.eventNotes or nil
                        addon.GamepadPage.write(field)
                    end
                    letters.write(letters.field, step.typed)
                    letters.refresh()
                    wheel.press("PADDRIGHT")
                end
                Fixtures.reached(addon, step[1])
                for _ = 1, step[2] == "upgrades" and 3 or 1 do
                    addon.GamepadPage.tick(1)
                    client.settle()
                end
            end,
            root = function()
                return (Fixtures.context.env or _G).UIParent
            end,
            after = function()
                wheel.release()
                gamepad(false)
                -- The next view begins in the window of the mouse.
                addon.GamepadPage.restore()
                if step[1] == "scoperta" or step[1] == "reputazione" then
                    ui[step[2]]:select(nil)
                elseif step[1] == "professione" then
                    ui.rewardRecipeMaterials:showCards()
                end
                for _, name in ipairs({ "calendarPad", "groupsPad", "craftingPad" }) do
                    if ui[name] then
                        ui[name].screen = "board"
                    end
                end
                client.screenWidth, client.screenHeight = unpack(step.screen)
                if step.restore then
                    step.restore()
                end
            end,
        }
    end
    return list
end

--- How each form of the joystick is opened.
Fixtures.padForms = {
    -- The wheel as it runs in the game, with the window opened by other keys.
    joystickKeys = function(ui, step, addon)
        local wheel, settings = addon.GamepadWheel, ui.core.settings
        settings.joystickGreeted = true
        wheel.tick(ui)
        wheel.choose("take", "PADRTRIGGER+PADRSTICK")
        ui:viewOf("options"):refresh()
        addon.GamepadPage.said = nil
        step.restore = function()
            settings.joystickKeys, settings.joystickGreeted = nil, nil
            wheel.stop()
        end
    end,
    log = function(ui, step)
        Fixtures.awardLog.open()
        step.restore = Fixtures.awardLog.after
        ui:viewOf("awardLog"):go()
    end,
    logPerson = function(_, step)
        Fixtures.awardLog.open()
        step.restore = Fixtures.awardLog.after
    end,
    logFacts = function(ui, step)
        Fixtures.awardLog.open()
        step.restore = Fixtures.awardLog.after
        local view = ui:viewOf("awardLog")
        view:go(view.guid, view.list.entries[3].key)
    end,
    recipes = function(ui)
        Fixtures.missingPatterns(ui:viewOf("recipeExchange"))
    end,
    recipesAsked = function(ui)
        local view = ui:viewOf("recipeExchange")
        view:turn("O")
        view:refresh()
    end,
    accessKey = function(ui)
        ui:viewOf("rewardAccess"):choose("scholomance")
    end,
    accessGuild = function(ui, step)
        Fixtures.entries(ui.core)
        step.restore = Fixtures.noEntries
        ui:viewOf("rewardAccess"):choose("onyxia")
        ui:viewOf("rewardAccess"):refresh(true)
        ui:viewOf("rewardAccess").list:point("guild:here")
        ui:viewOf("rewardAccess"):refresh(true)
    end,
    discordChannels = function(ui)
        local view = ui:viewOf("discord")
        view.listed = "channels"
        view:refresh()
    end,
    announcement = function(ui)
        ui.announcementsPad:compose()
        Fixtures.context.addon.Letters.write(
            ui.announcementsPad.text,
            "Stasera alle 21 Onyxia: portate le pozioni."
        )
    end,
    farm = function(ui)
        local core = ui.core
        local values = core.profiles:localProfile(core.character).professions.values
        values[#values + 1] = { slot = 5, id = 182, name = "", rank = 170, maximum = 300 }
        ui:openGathering({ skill = 182 })
        values[#values] = nil
    end,
    spots = function(_, _, addon)
        local points = {}
        for index = 1, 40 do
            points[index] = { 0.3 + (index * 37 % 50) / 130, 0.25 + (index * 53 % 60) / 110 }
        end
        local places = { { map = 1434, points = points }, { map = 1446, points = { { 0.4, 0.6 } } } }
        addon.PadMap.source("Tunica di seta", {}, places, 1434, function() end)
    end,
    reserves = function(ui, _, _, list)
        local view = ui.calendarPad
        view:openChapter("rules")
        view:changeRules({ raid = "onyxiasLair" })
        view:changeRules({ count = 2 })
        view:openChapter("reserves")
        local pieces = view:reserveEntries(view.reserveBoard, "all")
        view:book(pieces[3].id)
        view.reserveFilter = list or "all"
        view:refresh()
    end,
    report = function(ui, step)
        local view, core = ui.calendarPad, ui.core
        Fixtures.pastEvening(core, view.key, { mine = true })
        view:openChapter("report")
        step.restore = function()
            Fixtures.noEvening(core)
        end
    end,
    before = function(ui, step)
        Fixtures.hourBefore(ui.core, ui.calendarPad.key, {})
        ui.calendarPad:refresh()
        step.restore = function()
            Fixtures.noHourBefore(ui.core)
        end
    end,
    beforeWho = function(ui, step)
        Fixtures.hourBefore(ui.core, ui.calendarPad.key, { mine = true })
        ui.calendarPad:openChapter("lineup")
        step.restore = function()
            Fixtures.noHourBefore(ui.core)
        end
    end,
    reservesMine = function(ui)
        Fixtures.padForms.reserves(ui, nil, nil, "mine")
    end,
    reservesPeople = function(ui)
        Fixtures.padForms.reserves(ui, nil, nil, "people")
    end,
    rules = function(ui)
        ui.calendarPad:openChapter("rules")
        ui.calendarPad:changeRules({ raid = "onyxiasLair" })
    end,
    group = function(ui)
        ui.groupsPad:begin("dungeon")
    end,
    help = function(ui)
        ui.groupsPad:begin("help")
        ui.groupsPad.input.planned = true
        ui.groupsPad:refresh()
    end,
    groupDungeon = function(ui)
        local view = ui.groupsPad
        view:begin("dungeon")
        local found = {}
        for _, entry in ipairs(view:dungeonChoices(0)) do
            found[#found + 1] = entry.activity
        end
        view:begin("dungeon", found[1])
    end,
    event = function(ui)
        ui.calendarPad:openForm()
    end,
    raid = function(ui)
        ui.calendarPad:plan("barrowDeeps")
    end,
}

-- A race of three battlegrounds: begun when `live`, otherwise over with two members
-- who still have to play, as in `seriesViews`.
function Fixtures.seriesRace(ui, live)
    local core, Model = ui.core, Fixtures.context.addon.CompetitionModel
    local at, people = core.platform:serverTime(), {}
    for guid in pairs(core.roster.members) do
        if guid ~= core.character then
            people[#people + 1] = guid
        end
    end
    table.sort(people)
    table.insert(people, 1, core.character)
    local event = {
        id = (live and "c" or "d"):rep(16),
        owner = core.character,
        title = live and "Onore della settimana" or "Serata campi di battaglia",
        description = "Si gioca anche in gruppo.",
        prize = "",
        created = at - 9000,
        start = at - 7300,
        duration = live and 240 or 120,
        kind = Model.battleground,
        zone = Model.anyBattleground,
        teams = 0,
        minimum = 0,
        maximum = 0,
        hidden = false,
        matches = 3,
        scoring = Model.scoring.best,
        prizes = { 100, 50, 25 },
        rules = { { id = 1, points = 1 }, { id = 2, points = 25 } },
    }
    local record =
        { event = event, players = {}, ledger = {}, index = {}, pending = {}, duels = {}, head = 0 }
    for place, results in ipairs({ { 612, 480, 733 }, { 905, 310, 655 }, { 540, 720 }, { 388 } }) do
        record.players[people[place]] = { at = at - 8000, team = 0, revision = 1 }
        for match, honor in ipairs(results) do
            local sequence = #record.ledger + 1
            local id = ("%016x"):format(sequence)
            record.ledger[sequence] = {
                id = id,
                target = people[place],
                delta = honor,
                amount = honor,
                rule = 1,
                match = match,
                source = "N",
                at = at - 600,
                reason = "",
            }
            record.index[id], record.head = sequence, sequence
        end
    end
    local key = Model.key(event)
    core.guild.competitions[key] = record
    return key,
        function()
            core.guild.competitions[key] = nil
            core.competitions.archives = nil
        end
end

-- The pages of a race, each from `show(view, key)`.
for name, show in pairs({
    races = function(view)
        view:show("board")
    end,
    race = function(view, key)
        view:open(key)
    end,
    raceResults = function(view, key)
        view:open(key)
        view:show("results")
    end,
    raceAudit = function(view, key)
        view:open(key)
        view.audit = true
        view:show("results")
    end,
    raceScore = function(view, key)
        view:open(key)
        view:openScore(view.service:get(key))
    end,
    raceWaiting = function(view, key)
        view:open(key)
        view:beginClosing(view.service:get(key))
    end,
    raceFinal = function(view, key)
        view:open(key)
        view:beginClosing(view.service:get(key))
        view:show("final")
    end,
    raceForm = function(view)
        view:openForm()
    end,
    raceFish = function(view)
        view:openForm()
        for index, id in ipairs({ 6291, 6303, 6289, 6358 }) do
            view.rules:change(1, id, index * 2)
        end
        view.formFields.title:SetText("Pesca del venerdì")
        view:refresh()
        view:refresh()
        view.raceForms.form.sheet.scroll:SetVerticalScroll(420)
    end,
    raceLoot = function(view)
        view:openForm()
        view.kind = 2
        for _, id in ipairs({ 2589, 2592, 2770 }) do
            view.rules:change(2, id, 2)
        end
        view:refresh()
        view:chooseLoot()
    end,
}) do
    Fixtures.padForms[name] = function(ui, step)
        local live = name ~= "raceWaiting" and name ~= "raceFinal"
        local key, finish = Fixtures.seriesRace(ui, live)
        step.restore = finish
        ui.competitionsPad.audit = nil
        show(ui.competitionsPad, key)
    end
end

-- Missioni, once the advice and the round of the zone are worked out.
for name, chapter in pairs({
    tour = "tour",
    tourStop = "tour",
    tourZones = "tour",
    tourGroup = "group",
    tourAll = "all",
    tourSpace = "space",
}) do
    Fixtures.padForms[name] = function(ui, _, _, client)
        local view, advice = ui.rewardExperiencePad, ui.core.activities
        for _ = 1, 200 do
            advice:snapshot()
            local done = advice.result and advice.result.tours and not advice.job
            local zone = done and view.tour:current()
            if zone and ui.core.tours:read(zone) then
                break
            end
            client.tick(0.5)
        end
        view.chapter, view.tour.picking = chapter, name == "tourZones"
        view.tour.selected = name == "tourStop" and 8 or nil
        view:refresh(true)
    end
end

-- Reclutamento with a campaign on, each list, the form of the texts and the looks.
for name, listed in pairs({
    recruit = "campaign",
    recruitContacts = "contacts",
    recruitNumbers = "numbers",
    recruitTexts = "texts",
    recruitForm = "texts",
    recruitLook = "campaign",
}) do
    Fixtures.padForms[name] = function(ui, step)
        local stage, view = Fixtures.recruiting(ui.core, true), ui.recruitingPad
        stage.cases.recruitingPage(stage)
        step.restore = Fixtures.recruitingOver(ui)
        view.listed, view.composing = listed, nil
        if name == "recruitContacts" then
            for _, contact in pairs(ui.core.recruiting:contacts()) do
                if contact.lines then
                    view.list:point("contact:" .. contact.name)
                end
            end
        elseif name == "recruitLook" then
            ui.core.recruiting.joined = nil
            ui.recruitHud.choosing = "join"
        end
        view:refresh()
        if name == "recruitForm" then
            view:compose("1")
        end
    end
end

-- The pages of the tournament of the guild, each from `show(view, record)`.
for name, show in pairs({
    cup = function() end,
    cupStages = function(view)
        view.listed = "stages"
        view:redraw()
    end,
    cupStage = function(view, record)
        view.stageID = view.service:stages(record, record.header.first, record.header.finish)[1].id
        view:open("stage")
    end,
    cupPoints = function(view, record)
        local stage = view.service:stages(record, record.header.first, record.header.finish)[1]
        view.stageID = stage.id
        view:openPoints(stage)
    end,
    cupForm = function(view)
        view:addEditor("create")
    end,
}) do
    Fixtures.padForms[name] = function(ui)
        local view = ui.tournamentsPad
        local record = view.service:list()[1]
        view:select(record)
        show(view, record)
    end
end

--- The searches are of the character, and the others of the guild answered, or of
--- another for a `dungeon`. Returns what puts all back.
function Fixtures.ownSearch(view, dungeon)
    local service, guild = view.service, view.core.roster.namedMembers
    local me, get = view.core.character, service.get
    service.people = function()
        local people = {}
        for index = 1, 5 do
            local member = guild[index]
            people[index] = {
                guid = member.guid,
                member = member,
                name = member.target,
                roles = ({ 1, 2, 4, 4, 6 })[index],
                own = member.guid == me,
                online = index < 5,
            }
        end
        return people
    end
    service.get = function(...)
        local row = setmetatable({}, { __index = get(...) })
        row.owner, row.quests = dungeon and row.owner or me, row.quests
        row.kind = dungeon and "dungeon" or "help"
        row.low, row.high = 40, 50
        return row
    end
    return function()
        service.people, service.get = nil, nil
    end
end

--- An event of the calendar that the character has not answered, on Panoramica.
function Fixtures.waitingEvent(addon, core)
    local found
    for key, record in pairs(core.calendar:data()) do
        found = record.current.kind == "dungeon" and key or found
    end
    local Waiting, record = addon.HomeWaiting, core.calendar:get(found)
    local event, list = Waiting.event, Waiting.list
    Waiting.event = function()
        return record, found
    end
    Waiting.list = function()
        return { { page = "calendar", target = found, icon = "calendar", title = record.current.title } }
    end
    return record, function()
        Waiting.event, Waiting.list = event, list
    end
end

-- Raid di gilda with a roster and the next raid, on one of its lists.
function Fixtures.padForms.milestones(ui, step)
    Fixtures.milestones()
    ui.dashboardPad:refresh(true)
    step.restore = function()
        ui.core.guild.diary = nil
    end
end

-- { list, with a date, what opens over it }.
for name, scene in pairs({
    goalsNone = { "raids", "none" },
    goalsRaids = { "raids", "dated" },
    goalsRosters = { "raids", "plain" },
    goalsMine = { "mine", "plain" },
    goalsEvenings = { "evenings", "plain" },
    goalsProposals = { "proposals", "plain" },
    goalsRoster = { "roster", "plain" },
    goalsSquad = { "squad", "dated" },
    goalsReady = { "squad", "ten" },
    goalsForm = {
        "raids",
        "plain",
        function(view)
            view:openForm(nil)
        end,
    },
    goalsChange = {
        "raids",
        "plain",
        function(view)
            view:openForm(view.shown.roster)
        end,
    },
    goalsHours = {
        "mine",
        "plain",
        function(view)
            view:openHours(nil)
        end,
    },
}) do
    Fixtures.padForms[name] = function(ui, step)
        local view = ui:viewOf("goals")
        local undo = Fixtures.goals[scene[2]]()
        view.choose = function()
            view.listed = scene[1]
            view:refresh()
        end
        if scene[2] == "dated" then
            Fixtures.goals.squad()
        elseif scene[2] == "ten" then
            Fixtures.goals.ready()
        else
            view:choose()
        end
        if scene[3] then
            scene[3](view)
        end
        step.restore = function()
            view.refresh, view.choose = nil, nil
            view:close()
            undo()
        end
    end
end

-- Every thing to press is on the way of the cross. What stands outside a scrolled part
-- is not looked at while there is one: it comes near only as that scrolls, and it is in
-- «Altro» too.
function Fixtures.reached(addon, name)
    local Page, Stops = addon.GamepadPage, addon.GamepadStops
    local found = Page.found
    local first = found and Stops.first(found)
    if not first then
        return
    end
    local got, queue = { [first] = true }, { first }
    while queue[1] do
        local stop = table.remove(queue)
        for _, way in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
            local other = Stops.next(found.stops, stop, way[1], way[2])
            if other and not got[other] then
                got[other] = true
                queue[#queue + 1] = other
            end
        end
    end
    for _, stop in ipairs(found.stops) do
        if not got[stop] and (stop.scroll or not found.scrolls[1]) then
            error(name .. ": the cross does not reach " .. tostring(Page.caption(stop.control) or stop.entry))
        end
    end
end

-- A profession that has just reached its specializations: its card, or its chapter.
for name, inside in pairs({ pathsUnlocked = false, pathsUnlockedInside = true }) do
    Fixtures.padForms[name] = function(ui, step, _, client)
        local core = ui.core
        local profile = core.profiles:localProfile(core.character)
        local saved, settings = profile.professions, core.settings.specializations
        profile.professions = {
            values = {
                { slot = 1, id = 165, name = "Conciatura", rank = 232, maximum = 300 },
                { slot = 2, id = 393, name = "Scuoiatura", rank = 300, maximum = 300 },
                { slot = 3, id = 129, name = "Primo soccorso", rank = 225, maximum = 300 },
            },
        }
        core.settings.specializations = nil
        local view = ui.rewardRecipeMaterials
        step.restore = function()
            profile.professions, core.settings.specializations = saved, settings
            view:showCards()
        end
        view:refresh(true)
        if inside then
            view:showSkill(165)
        end
        ui.rewardRecipeMaterialsPad:settle()
        client.settle()
    end
end

-- The guide of a profession, standing at a step with its buttons.
for name, all in pairs({ professionStep = false, professionSteps = true }) do
    Fixtures.padForms[name] = function(ui, step, _, client)
        local profile = ui.core.profiles:localProfile(ui.core.character)
        local saved = profile.professions
        profile.professions = {
            values = {
                { slot = 1, id = 202, name = "Ingegneria", rank = 75, maximum = 150 },
                { slot = 2, id = 186, name = "Estrazione", rank = 60, maximum = 75 },
            },
        }
        local view = ui.rewardRecipeMaterials
        step.restore = function()
            profile.professions = saved
            view:showCards()
        end
        view:refresh(true)
        view:showSkill(202)
        client.settle()
        if all then
            local board = view.board
            for _, control in ipairs({ board.why, board.routeToggle }) do
                control:GetScript("OnClick")(control)
            end
        end
        ui.rewardRecipeMaterialsPad:settle()
        client.settle()
    end
end

-- The rotation of a Rogue who plays Scaltrezza, standing at its second phase.
-- The stronger of two rings, and the dungeons with more than one piece.
function Fixtures.padForms.pair(ui, step, _, client)
    local board = ui.upgrades.board
    local rows, pieces = board.model.bySlot, {}
    local one, two = rows.Finger0Slot, rows.Finger1Slot
    local kept = { one.choices, one.better, two.choices, board.model.dungeons, board.slot }
    for _, row in ipairs(board.model.slots) do
        pieces[#pieces + 1] = #pieces < 3 and row.choices[1] or nil
        if #two.choices == 0 then
            two.choices = row.choices
        end
    end
    one.choices, one.better = {}, two.slot
    board.model.dungeons = {}
    for index, key in ipairs({ "maraudon", "blackrockDepths", "sunkenTemple" }) do
        board.model.dungeons[index] = { key = key, items = pieces }
    end
    step.restore = function()
        one.choices, one.better, two.choices, board.model.dungeons, board.slot = unpack(kept, 1, 5)
    end
    board:select(one.slot)
    client.settle()
end

function Fixtures.padForms.rotation(ui, step, _, client)
    local member, api = ui.core.roster.members[ui.core.character], ui.core.platform.api
    local kept = { classID = member.classID, level = member.level, spells = api.C_Spell }
    member.classID, member.level = 4, 60
    api.C_Spell = {
        GetSpellName = function() end,
        GetSpellTexture = function(id)
            return "Interface\\Icons\\spell_" .. id
        end,
    }
    for _, name in ipairs({ "classGuide", "classGuidePad" }) do
        if ui[name] then
            ui[name].pane:Hide()
            ui.activeView, ui[name] = nil, nil
        end
    end
    step.restore = function()
        member.classID, member.level, api.C_Spell = kept.classID, kept.level, kept.spells
    end
    ui:navigate("classGuide")
    client.settle()
    ui.classGuide:open("rotation", "rogueSubtlety")
    ui.classGuidePad:settle()
    client.settle()
    ui.classGuide.player:setPaused(true)
    ui.classGuide.player:show(4)
end

function Fixtures.padForms.feast(ui, step)
    local platform = ui.core.platform
    platform.serverTime = function()
        return 1798286400 -- 26 December 13:00.
    end
    step.restore = function()
        platform.serverTime = nil
    end
    ui:navigate("worldEvents", nil, "winterVeil")
end

function Fixtures.padForms.dungeonQuest(ui)
    ui:navigate("dungeonQuests", nil, { key = "maraudon", quest = 7067 })
    for _ = 1, 20 do
        ui.dungeonQuestsPad:refresh()
    end
end

function Fixtures.padForms.artisanProfile(ui)
    ui:openTab("crafting#registration")
end

for name, listed in pairs({ pastCampaigns = "list", pastYield = "zone" }) do
    Fixtures.padForms[name] = function(ui, step)
        local stage, view = Fixtures.recruiting(ui.core, true), ui.guildBoardPad
        stage.cases.recruitingPage(stage)
        stage.cases.recruitingPast(stage)
        stage.cases.recruitingYields(stage)
        local over = Fixtures.recruitingOver(ui)
        step.restore = function()
            view.screen = "guild"
            over()
        end
        view:show("recruiting")
        view.recruit.listed = listed
        view.recruit:refresh()
    end
end

return Fixtures
