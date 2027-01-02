local _, addon = ...
-- The attunement quests of Onyxia, read by RewardAccess.lua.

-- Confirmed directions, not an asserted server dependency graph.
--   map      zone of the step
--   dungeon  where it is done, for who looks for a group
local routes = {
    Alliance = {
        { id = 4182, title = "Dragonkin Menace", guide = "accessOnyxiaAllianceStart", map = 1428 },
        -- Observed in the journal only; no prerequisite or availability claim.
        { id = 4282, title = "A Shred of Hope" },
        { id = 4322, title = "Jail Break!" },
        { id = 6502, title = "Drakefire Amulet" },
    },
    Horde = {
        { id = 98325, title = "Blood and Thunder", guide = "accessOnyxiaHordeStart", map = 1418 },
        {
            id = 4903,
            title = "Warlord's Command",
            guide = "accessOnyxiaHordeNext",
            map = 1428,
            dungeon = "lowerBlackrockSpire",
        },
        { id = 6569, title = "Oculus Illusions", map = 1428, dungeon = "upperBlackrockSpire" },
        {
            id = 6602,
            title = "Blood of the Black Dragon Champion",
            map = 1428,
            dungeon = "upperBlackrockSpire",
        },
    },
}

addon.RewardAccessData = {
    routes = routes,
}
