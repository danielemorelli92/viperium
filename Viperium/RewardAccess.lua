local _, addon = ...
local Access = {}
addon.RewardAccess = Access

-- The facts are in ViperiumDB/RewardAccessData.lua.
local Data = addon.RewardAccessData
local routes = Data.routes

--- Where the attunement stands: `passed` quests of the route are behind, `step`
--- is the one in the log and `guide` the documented direction to give, if any.
function Access.onyxia(level, amulets, faction, quests)
    local result = { level = level, minimum = 60, amulets = amulets, status = "verify", passed = 0 }
    if addon.isInteger(level, 1, 100) and type(amulets) == "number" and amulets > 0 then
        result.status = level >= result.minimum and "ready" or "locked"
        return result
    end
    local route = routes[faction]
    if not route then
        return result
    end
    -- A finished quest implies the ones before it, as for the dungeon keys.
    for index, step in ipairs(route) do
        if quests[step.id] and quests[step.id].done == true then
            result.passed = index
        end
    end
    if amulets == 0 and result.passed == #route then
        result.status = "locked"
        result.guide = "accessOnyxiaFindAmulet"
        return result
    end
    for i = #route, 1, -1 do
        local step = route[i]
        if quests[step.id] and quests[step.id].active == true then
            result.status = amulets == 0 and "active" or "verify"
            result.step = step.title
            result.turnIn = quests[step.id].turnIn == true
            return result
        end
    end
    if amulets ~= 0 then
        return result
    end
    -- A false or absent flag cannot prove this player has not bypassed a step.
    -- Offer documented directions without asserting that the quest is available.
    local following = route[result.passed + 1]
    if following and quests[following.id] and quests[following.id].done == false then
        result.guide = following.guide
    end
    return result
end

--- The quest to do now on the way to `id`: itself, or the first of those before it
--- that is not behind, as the data of the dungeon quests tie them.
function Access.toward(platform, id)
    local log = platform.api.C_QuestLog or {}
    local function before(quest, depth)
        local known = depth < 20 and addon.DungeonCatalogue.quest(quest)
        for _, first in ipairs(known and known.all or {}) do
            if platform:read(log.IsQuestFlaggedCompleted, first) == false then
                return before(first, depth + 1)
            end
        end
        return quest
    end
    return before(id, 0)
end

function Access.readOnyxia(platform, includeTurnIn)
    local api = platform.api
    local playerLevel = platform:read(api.UnitLevel, "player")
    local level = addon.isInteger(playerLevel, 1, 100) and playerLevel or nil
    local items = api.C_Item
    -- Count only carried items, never the character or account bank.
    local raw =
        platform:read(items and items.GetItemCount or api.GetItemCount, 16309, false, false, false, false)
    local amulets = addon.isInteger(raw, 0, 10000000) and raw or nil
    if amulets ~= 0 and (amulets ~= nil or includeTurnIn ~= true) then
        return Access.onyxia(level, amulets, nil, {})
    end
    local faction = platform:read(api.UnitFactionGroup, "player")
    local log, quests = api.C_QuestLog or {}, {}
    for _, step in ipairs(routes[faction] or {}) do
        local active = platform:read(log.IsOnQuest, step.id)
        quests[step.id] = {
            done = amulets == 0 and platform:read(log.IsQuestFlaggedCompleted, step.id),
            active = active,
            turnIn = includeTurnIn == true
                and active == true
                and platform:read(log.ReadyForTurnIn, step.id) == true,
        }
    end
    return Access.onyxia(level, amulets, faction, quests)
end
