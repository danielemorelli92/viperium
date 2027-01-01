local _, addon = ...
-- What some pieces ask for besides money, reviewed by hand (REFERENCES.md,
-- "What a piece asks for"). Read by PieceCosts.lua.
local Data = {}
addon.PieceCostData = Data

-- Pix Xizzix takes only Tarnished Undermine Real: one for each boss of these
-- dungeons, once a day. `dungeons` = how many a whole run gives.
Data.reals = {
    npc = 227853,
    currency = 3469,
    item = 226404,
    most = 165,
    level = 55,
    quest = 83934,
    questName = "Show Me the Money!",
    dungeons = {
        scholomance = 13,
        stratholme = 15,
        lowerBlackrockSpire = 10,
        upperBlackrockSpire = 6,
        blackrockDepths = 10,
        shapersTerrace = 10,
        blackmawHold = 7,
        direMaulEast = 5,
        direMaulWest = 5,
        direMaulNorth = 3,
    },
    prices = {
        [125] = { 272437, 272438, 272439, 272440 },
        [100] = {
            272393,
            272394,
            272395,
            272396,
            272397,
            272398,
            272399,
            272401,
            272402,
            272403,
            272404,
            272405,
            272410,
        },
        [75] = { 272406, 272407, 272408, 272409, 272411, 272413, 272414, 272415 },
        [50] = {
            272427,
            272428,
            272429,
            272430,
            272431,
            272432,
            272433,
            272434,
            272435,
            272436,
        },
        [15] = { 228175, 228176 },
    },
}

-- The dungeons whose enemies raise a reputation some pieces ask for.
Data.raising = { [529] = { scholomance = true, stratholme = true } }

-- The second dungeon set: a chain of quests from Mokvar. Four of them take the
-- piece of the first set and give the one of the build chosen; the merchant
-- sells the versions of the other builds only when the chain is over.
Data.chain = {
    npc = 230317,
    level = 58,
    faction = 529,
    factionName = "Argent Dawn",
    rank = 6,
    -- The quests in order; one completed quest of a row is enough. `byClass` is
    -- a hand-in of a part.
    quests = {
        {
            name = "An Earnest Proposition",
            part = 1,
            byClass = {
                [11] = 84155,
                [3] = 84156,
                [8] = 84157,
                [5] = 84158,
                [4] = 84159,
                [7] = 84160,
                [9] = 84161,
                [1] = 84162,
                [2] = 97411,
            },
        },
        { name = "A Supernatural Device", ids = { 8923 } },
        { name = "The Ectoplasmic Distiller", ids = { 8921 } },
        { name = "Hunting for Ectoplasm", ids = { 8924 } },
        { name = "A Portable Power Source", ids = { 8925 } },
        { name = "A Shifty Merchant", ids = { 8928 } },
        { name = "Return to Mokvar", ids = { 8978 } },
        {
            name = "Just Compensation",
            part = 2,
            byClass = {
                [11] = 84171,
                [3] = 84172,
                [8] = 84173,
                [5] = 84174,
                [4] = 84175,
                [7] = 84176,
                [9] = 84177,
                [1] = 84178,
                [2] = 97412,
            },
        },
        { name = "In Search of Anthion", ids = { 8930 } },
        { name = "Dead Man's Plea", ids = { 8945 }, dungeon = "stratholme" },
        { name = "Proof of Life", ids = { 8946 } },
        { name = "Anthion's Strange Request", ids = { 8947 } },
        { name = "Anthion's Old Friend", ids = { 8948 }, dungeon = "direMaulNorth" },
        { name = "Falrin's Vendetta", ids = { 8949 } },
        { name = "The Instigator's Enchantment", ids = { 8950 }, dungeon = "direMaulWest" },
        { name = "The Challenge", ids = { 9015 }, dungeon = "blackrockDepths" },
        {
            name = "Anthion's Parting Words",
            part = 3,
            byClass = {
                [11] = 84187,
                [3] = 84188,
                [8] = 84189,
                [5] = 84190,
                [4] = 84191,
                [7] = 84192,
                [9] = 84193,
                [1] = 84194,
                [2] = 97413,
            },
        },
        { name = "Bodley's Unfortunate Fate", ids = { 8960, 9032 } },
        { name = "Three Kings of Flame", ids = { 8961 }, dungeon = "upperBlackrockSpire", standing = true },
        { name = "Components of Importance", ids = { 8962, 8963, 8964, 8965 } },
        { name = "The Left Piece of Lord Valthalak's Amulet", ids = { 8966, 8967, 8968, 8969 } },
        { name = "I See Alcaz Island In Your Future...", ids = { 8970 } },
        { name = "More Components of Importance", ids = { 8985, 8986, 8987, 8988 } },
        { name = "The Right Piece of Lord Valthalak's Amulet", ids = { 8989, 8990, 8991, 8992 } },
        { name = "Final Preparations", ids = { 8994 } },
        { name = "Mea Culpa, Lord Valthalak", ids = { 8995 }, dungeon = "upperBlackrockSpire" },
        { name = "Return to Bodley", ids = { 8996 } },
        { name = "Back to the Beginning", ids = { 8998 } },
        {
            name = "Saving the Best for Last",
            part = 4,
            byClass = {
                [11] = 84203,
                [3] = 84204,
                [8] = 84205,
                [5] = 84206,
                [4] = 84207,
                [7] = 84208,
                [9] = 84209,
                [1] = 84210,
                [2] = 97414,
            },
        },
    },
    -- The part that gives each slot.
    parts = {
        WristSlot = 1,
        WaistSlot = 2,
        HandsSlot = 2,
        FeetSlot = 3,
        LegsSlot = 3,
        ShoulderSlot = 3,
        HeadSlot = 4,
        ChestSlot = 4,
    },
    -- The first set of each class, in the order of `slots`.
    slots = {
        "WristSlot",
        "WaistSlot",
        "HandsSlot",
        "FeetSlot",
        "LegsSlot",
        "ShoulderSlot",
        "HeadSlot",
        "ChestSlot",
    },
    first = {
        [1] = { 16735, 16736, 16737, 16734, 16732, 16733, 16731, 16730 },
        [2] = { 16722, 16723, 16724, 16725, 16728, 16729, 16727, 16726 },
        [3] = { 16681, 16680, 16676, 16675, 16678, 16679, 16677, 16674 },
        [4] = { 16710, 16713, 16712, 16711, 16709, 16708, 16707, 16721 },
        [5] = { 16697, 16696, 16692, 16691, 16694, 16695, 16693, 16690 },
        [7] = { 16671, 16673, 16672, 16670, 16668, 16669, 16667, 16666 },
        [8] = { 16683, 16685, 16684, 16682, 16687, 16689, 16686, 16688 },
        [9] = { 16703, 16702, 16705, 16704, 16699, 16701, 16698, 16700 },
        [11] = { 16714, 16716, 16717, 16715, 16719, 16718, 16720, 16706 },
    },
}

-- What a quest asks for that its chain does not say: `item` and how many,
-- `dungeon` where the way goes, `effort` when the quest alone looks shorter
-- than it is, `currency` the same thing where the client keeps it as a currency,
-- `event` the only days it can be handed in (WorldEvents), `note`
-- a text of L.pieceNotes.
local function classBook(item, name)
    return { item = item, name = name, count = 1, dungeon = "direMaulNorth", note = "book" }
end
local function deck(item, name)
    return { item = item, name = name, count = 1, effort = "long", event = "darkmoonFaire", note = "deck" }
end
local function tickets()
    return {
        item = 19182,
        currency = 515,
        name = "Darkmoon Faire Prize Ticket",
        count = 1200,
        effort = "long",
        event = "darkmoonFaire",
        note = "tickets",
    }
end
Data.quests = {
    [7498] = classBook(18356, "Garona: A Study on Stealth and Treachery"),
    [7499] = classBook(18357, "Codex of Defense"),
    [7500] = classBook(18358, "The Arcanist's Cookbook"),
    [7501] = classBook(18359, "The Light and How to Swing It"),
    [7502] = classBook(18360, "Harnessing Shadows"),
    [7503] = classBook(18361, "The Greatest Race of Hunters"),
    [7504] = classBook(18362, "Holy Bologna: What the Light Won't Tell You"),
    [7505] = classBook(18363, "Frost Shock and You"),
    [7506] = classBook(18364, "The Emerald Dream"),
    [7907] = deck(19228, "Beasts Deck"),
    [7927] = deck(19277, "Portals Deck"),
    [7928] = deck(19257, "Warlords Deck"),
    [7929] = deck(19267, "Elementals Deck"),
    [7940] = tickets(),
    [7981] = tickets(),
    -- The princess is in Blackrock Depths, wherever the chain begins.
    [4004] = { dungeon = "blackrockDepths" },
    [5944] = { note = "dreams" },
    [7181] = { note = "korrak" },
}
