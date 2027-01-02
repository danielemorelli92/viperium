local _, addon = ...
local Keys = {}
addon.RewardKeys = Keys

-- The facts are in ViperiumDB/RewardKeysData.lua.
local Data = addon.RewardKeysData
Keys.routes = Data.routes

local function every(list, test)
    for _, id in ipairs(list or {}) do
        if not test(id) then
            return false
        end
    end
    return list ~= nil
end

--- The route of `target` with the state of each step for this character:
--- done, current (a quest of the step is in the log) or todo. Unreadable
--- facts stay todo. No steps when the chain is not verified for the faction.
function Keys.read(platform, target)
    local route = Keys.routes[target]
    local api = platform.api
    local log = api.C_QuestLog or {}
    local function count(id, bank)
        local value = platform:read(
            api.C_Item and api.C_Item.GetItemCount or api.GetItemCount,
            id,
            bank == true,
            false,
            false,
            false
        )
        return addon.isInteger(value, 0, 10000000) and value or nil
    end
    local function carried(id)
        return (count(id) or 0) > 0
    end
    local function completed(id)
        return platform:read(log.IsQuestFlaggedCompleted, id) == true
    end
    local function active(id)
        return platform:read(log.IsOnQuest, id) == true
    end
    local result = { keyCount = count(route.item), steps = {} }
    result.hasKey = (result.keyCount or 0) > 0
    -- Left in the bank it opens nothing, but there is no other to get.
    result.inBank = result.keyCount == 0 and (count(route.item, true) or 0) > 0
    if route.faction and platform:read(api.UnitFactionGroup, "player") ~= route.faction then
        return result
    end
    -- From the last step back: a finished quest implies the steps before it;
    -- carried items only finish their own step.
    local passed = result.hasKey or result.inBank
    for index = #route.steps, 1, -1 do
        local step = route.steps[index]
        passed = passed
            or every(step.quests, completed)
            or step.ready ~= nil
                and (completed(step.ready) or platform:read(log.ReadyForTurnIn, step.ready) == true)
        local done = passed or every(step.items, carried) or step.taken ~= nil and active(step.taken)
        local current
        if not done then
            for _, id in ipairs(step.quests or { step.ready }) do
                current = current or active(id) and id or nil
            end
        end
        result.steps[index] = {
            state = done and "done" or current and "current" or "todo",
            map = step.map,
            quest = current,
        }
    end
    -- One quest can span two steps: only the first of them is current.
    local current = false
    for index, step in ipairs(result.steps) do
        if step.state ~= "done" then
            result.next = result.next or index
            if step.state == "current" then
                step.state = current and "todo" or "current"
                current = true
            end
        end
    end
    -- The quest to take for the next step, when none of its own is in the log.
    local ahead = result.next and not result.steps[result.next].quest and route.steps[result.next]
    for _, id in ipairs(ahead and ahead.quests or {}) do
        if not completed(id) then
            result.steps[result.next].offer = id
            break
        end
    end
    return result
end
