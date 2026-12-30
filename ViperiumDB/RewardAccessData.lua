local _, addon = ...
-- The attunement quests of Onyxia, read by RewardAccess.lua.

-- Confirmed directions, not an asserted server dependency graph.
local routes = {
    Alliance = {
        { id = 4182, title = "Dragonkin Menace", guide = "accessOnyxiaAllianceStart" },
        -- Observed in the journal only; no prerequisite or availability claim.
        { id = 4282, title = "A Shred of Hope" },
        { id = 4322, title = "Jail Break!" },
        { id = 6502, title = "Drakefire Amulet" },
    },
    Horde = {
        { id = 98325, title = "Blood and Thunder", guide = "accessOnyxiaHordeStart" },
        { id = 4903, title = "Warlord's Command", guide = "accessOnyxiaHordeNext" },
        { id = 6569, title = "Oculus Illusions" },
        { id = 6602, title = "Blood of the Black Dragon Champion" },
    },
}

addon.RewardAccessData = {
    routes = routes,
}
