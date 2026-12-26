local _, addon = ...
local Keys = {}
addon.RewardKeys = Keys

-- How a player gets each dungeon key for themselves. Steps follow
-- L.accessKeyRoutes by position; sources in REFERENCES.md.
--   quests  every quest of the step must be turned in
--   items   or all of these are carried
--   ready   or this quest only waits for its turn-in
--   taken   or this quest, which the step starts, is in the log
--   map     zone of the step
-- `faction` marks a chain verified for that faction only.
Keys.routes = {
    dalaran = {
        item = 277507,
        faction = "Horde",
        steps = {
            { quests = { 544, 93680 }, map = 1424 },
            { quests = { 545 }, map = 1424 },
            { quests = { 92434 }, map = 1421 },
            { quests = { 96984 }, map = 1421 },
        },
    },
    scholomance = {
        item = 13704,
        faction = "Horde",
        steps = {
            { quests = { 5096 }, map = 1420 },
            { quests = { 5098 }, map = 1422 },
            { quests = { 838, 964 }, map = 1422 },
            { quests = { 5514 }, map = 1446 },
            { quests = { 5802 }, map = 1449 },
            { quests = { 5804 }, map = 1422 },
            { quests = { 5511 }, map = 1420 },
        },
    },
    ubrs = {
        item = 12344,
        steps = {
            { items = { 12219 }, map = 1428 },
            { items = { 12335, 12336, 12337 }, map = 1428 },
            { quests = { 4742 }, map = 1428 },
            { ready = 4743, map = 1445 },
            { quests = { 4743 }, map = 1428 },
        },
    },
    -- The five shards combine into the Corrupted Gemstone, which starts 96265.
    barrow = {
        item = 277136,
        steps = {
            { items = { 277154 }, taken = 96265 },
            { quests = { 96265 }, map = 1452 },
            { items = { 277153 }, map = 1452 },
            { quests = { 96266 }, map = 1452 },
        },
    },
}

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
    local function count(id)
        local value = platform:read(
            api.C_Item and api.C_Item.GetItemCount or api.GetItemCount,
            id,
            false,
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
    if route.faction and platform:read(api.UnitFactionGroup, "player") ~= route.faction then
        return result
    end
    -- From the last step back: a finished quest implies the steps before it;
    -- carried items only finish their own step.
    local passed = result.hasKey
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
    return result
end
