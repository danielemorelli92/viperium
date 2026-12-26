local _, addon = ...
-- The quests of the City of Dalaran key, read by RewardDalaran.lua.

-- Blizzard's dungeon overview documents the starters. QuestV2 (71346)
-- confirms the candidate IDs, not edges, key timing, or party eligibility.
local routes = {
    Alliance = {
        guide = "accessDalaranAllianceStart",
        quests = {
            { id = 92432, title = "An Alarming Request" },
            { id = 92458, title = "Heart of Disruption" },
        },
    },
    Horde = {
        quests = {
            { id = 544, title = "Prison Break In" },
            { id = 93680, title = "Key to the City" },
            { id = 545, title = "Dalaran Patrols" },
            { id = 92434, title = "Blood in the Streets" },
            { id = 96984, title = "Heart of Disruption" },
        },
    },
}

addon.RewardDalaranData = {
    routes = routes,
}
