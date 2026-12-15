local _, addon = ...
local Access = {}
addon.RewardAccess = Access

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

function Access.onyxia(level, amulets, faction, quests)
    local result = { level = level, minimum = 60, amulets = amulets, status = "verify" }
    if addon.isInteger(level, 1, 100) and type(amulets) == "number" and amulets > 0 then
        result.status = level >= result.minimum and "ready" or "locked"
        return result
    end
    local route = routes[faction]
    if not route then
        return result
    end
    local last = quests[route[#route].id]
    if amulets == 0 and last and last.done == true then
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
    if
        faction == "Horde"
        and quests[98325]
        and quests[98325].done == true
        and quests[4903]
        and quests[4903].done == false
    then
        result.guide = route[2].guide
    elseif quests[route[1].id] and quests[route[1].id].done == false then
        result.guide = route[1].guide
    end
    return result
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
