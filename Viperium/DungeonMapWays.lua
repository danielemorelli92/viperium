local _, addon = ...
-- What the maps of a dungeon guide show over the floor: the road of the way chosen,
-- the order of its stops, and for the quests of the player the detours and the places
-- where one is taken, done or handed in. The roads are those of Seguimi (DungeonWalk).
local Walk, Plans = addon.DungeonWalk, addon.DungeonPlans
local Ways = {}
addon.DungeonMapWays = Ways

-- { quest, level, x, y, kind } in pixels of the floor, where no stop of the road is it.
local spots = {
    blackrockDepths = {
        { 3981, "prison", 498, 581, "hand", "Consegnala a Commander Gor'shak: ti dà la prossima" },
        { 3982, "prison", 498, 581, "take" },
        { 4001, "prison", 526, 546, "work" },
    },
}

local function base(drawing)
    local meta = getmetatable(drawing)
    return meta and meta.__index or drawing
end

local function levelOf(data, drawing)
    for id, level in pairs(data.levels) do
        if base(level) == base(drawing) then
            return id, level
        end
    end
end

--- `active` is { [quest] = "on", "ready" or "offer" }.
function Ways.of(key, drawing, route, active)
    local data = Walk.data(key)
    local id, level = levelOf(data or { levels = {} }, drawing)
    if not id then
        return
    end
    local result = { roads = {}, detours = {}, numbers = {}, marks = {}, quests = {}, notes = {} }
    local number = 0
    for _, entry in ipairs(Walk.steps({ key = key, route = route, done = {}, skipped = {} }, active)) do
        local step = entry.step
        local mine = {}
        for _, quest in ipairs(step.quests or {}) do
            if active[quest[1]] then
                mine[#mine + 1] = quest
            end
        end
        if not entry.optional then
            local extra = step.needs or step.optional
            number = number + (extra and 0 or 1)
            if step.level == id then
                local path = step.path and step.path[1]
                if path then
                    table.insert(extra and result.detours or result.roads, path)
                end
                for _, token in ipairs(level.tokens) do
                    for index, boss in ipairs(step.bosses) do
                        if index == 1 and (token.task or token[1]) == boss[1] then
                            if not extra then
                                result.numbers[token.task or token[1]] = number
                            end
                            for _, quest in ipairs(mine) do
                                result.marks[#result.marks + 1] = { quest[3] and "hand" or "work", token[2], token[3] }
                            end
                        end
                    end
                end
                for _, quest in ipairs(mine) do
                    result.quests[#result.quests + 1] = { quest[1], quest[2], quest[3] and "hand" or "work" }
                end
            end
        end
    end
    for _, spot in ipairs(spots[key] or {}) do
        if spot[2] == id and active[spot[1]] then
            local at = Plans.path(base(level), { spot[3], spot[4] })
            result.marks[#result.marks + 1] = { spot[5], at[1], at[2] }
            result.quests[#result.quests + 1] = { spot[1], spot[6], spot[5] }
        end
    end
    for _, quest in ipairs(result.quests) do
        quest[4] = Ways.counts and Ways.counts[quest[1]]
    end
    if key == "blackrockDepths" then
        result.notes = { Garrison = "serve la chiave", Cancelli = "serve la chiave" }
    end
    return result
end
