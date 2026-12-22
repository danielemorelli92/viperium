local _, addon = ...
local Dalaran = {}
addon.RewardDalaran = Dalaran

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
        guide = "accessDalaranHordeStart",
        quests = {
            { id = 544, title = "Prison Break In" },
            { id = 93680, title = "Key to the City" },
            { id = 545, title = "Dalaran Patrols" },
            { id = 92434, title = "Blood in the Streets" },
            { id = 96984, title = "Heart of Disruption" },
        },
    },
}

local keyID = 277507

function Dalaran.assess(faction, keyCount, active, turnIn)
    local result = {
        status = "verify",
        accessScope = "unknown",
        keyID = keyID,
        keyCount = addon.isInteger(keyCount, 0, 10000000) and keyCount or nil,
        activeQuests = {},
        journal = active,
        faction = faction,
    }
    local route = routes[faction]
    if route then
        result.guide = route.guide
        for _, quest in ipairs(route.quests) do
            if active and active[quest.id] == true then
                result.activeQuests[#result.activeQuests + 1] = {
                    id = quest.id,
                    title = quest.title,
                    turnIn = turnIn and turnIn[quest.id] == true or false,
                }
            end
        end
    end
    return result
end

-- An on-demand character snapshot. Never infer party readiness from a carried
-- key, a character quest, or something completed on another character.
function Dalaran.read(platform, overview)
    local api = platform.api
    local items = api.C_Item
    local keyCount =
        platform:read(items and items.GetItemCount or api.GetItemCount, keyID, false, false, false, false)
    if overview and keyCount ~= 0 then
        return Dalaran.assess(nil, keyCount)
    end
    local faction = platform:read(api.UnitFactionGroup, "player")
    local route, log, active, turnIn = routes[faction], api.C_QuestLog, {}, {}
    if route and log and log.IsOnQuest then
        for _, quest in ipairs(route.quests) do
            active[quest.id] = platform:read(log.IsOnQuest, quest.id)
            if not overview and active[quest.id] == true then
                turnIn[quest.id] = platform:read(log.ReadyForTurnIn, quest.id) == true
            end
        end
    end
    return Dalaran.assess(faction, keyCount, active, turnIn)
end
