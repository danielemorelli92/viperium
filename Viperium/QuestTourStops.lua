local _, addon = ...
-- The round of a zone as the player reads it: the quests of QuestTourPlan as
-- tasks (take, do, hand in), the stops QuestRoute makes of them, and for each
-- stop its name, its lines and what it serves.
local Facts, Places, Route, Plan = addon.QuestFacts, addon.QuestPlaces, addon.QuestRoute, addon.QuestTourPlan
local Stops = {
    -- Lines of a stop before the quests are only counted.
    lines = 3,
}
addon.QuestTourStops = Stops

--- What names a task through the changes of a round.
function Stops.key(task)
    return ("%s:%d:%d"):format(task.kind, task.quest, task.index or 0)
end

-- Tasks ---------------------------------------------------------------------

local function person(id, role, zone)
    local place = Plan.person(id, role, zone)
    return place and place.map == zone and place.x and place or nil
end

-- The places where a quest is still done in the zone, as tasks; `elsewhere`
-- tells that some of it is done out of it.
local function works(platform, mission, zone, taken)
    local id, tasks, elsewhere, loose = mission.id, {}, false, nil
    local objectives = taken and addon.ActivityReader.objectives(platform, id) or nil
    local facts = Facts.read(id)
    for _, row in ipairs(Places.left(id, objectives)) do
        local place = row.place
        if place.map == zone and place.x then
            local name = facts and facts.names[row.index]
            tasks[#tasks + 1] = {
                quest = id,
                kind = "work",
                index = row.index,
                x = place.x,
                y = place.y,
                target = name ~= "" and name or nil,
                creature = place.kind == "monster" or place.kind == "item",
                objective = row.objective,
                mission = mission,
            }
        elseif place.map then
            elsewhere = true
        else
            loose = loose or row
        end
    end
    if #tasks == 0 and not elsewhere and taken then
        -- Only the client may know where it is done.
        local place = addon.Navigation.questPlace(platform, id)
        if place and place.map == zone and place.x and not place.inside then
            tasks[1] = {
                quest = id,
                kind = "work",
                x = place.x,
                y = place.y,
                objective = loose and loose.objective,
                mission = mission,
            }
        end
    end
    return tasks, elsewhere, loose
end

-- Whether a task waits, near or far, for another one.
local function waits(task, other)
    for _, first in ipairs(task.after) do
        if first == other or waits(first, other) then
            return true
        end
    end
    return false
end

--- The tasks of a round and the quests done on the way. `missions` are those of
--- the round, `stages` how each stands (nil not taken, "active", "ready",
--- "done"), `late` the quests to leave for last.
function Stops.tasks(platform, zone, missions, stages, late)
    local tasks, meanwhile, hands, first = {}, {}, {}, {}
    local function add(task, after)
        task.after = after
        tasks[#tasks + 1] = task
        return task
    end
    for _, mission in ipairs(missions) do
        local id = mission.id
        local stage = stages[id]
        if stage ~= "done" then
            local taker, giver = person(id, "finish", zone), person(id, "start", zone)
            local after, all = {}, {}
            if not stage and giver then
                local take = { quest = id, kind = "take", x = giver.x, y = giver.y, npc = giver.npc }
                take.mission = mission
                first[id] = add(take, {})
                after = { take }
            end
            if stage or giver then
                local elsewhere, loose
                if stage ~= "ready" then
                    all, elsewhere, loose = works(platform, mission, zone, stage ~= nil)
                end
                for _, task in ipairs(all) do
                    add(task, after)
                end
                local facts = Facts.read(id)
                local scattered = #all > 0 and facts and facts.spread
                if scattered or stage == "active" and #all == 0 and not elsewhere then
                    meanwhile[#meanwhile + 1] = {
                        mission = mission,
                        tasks = all,
                        target = all[1] and all[1].target,
                        objective = all[1] and all[1].objective or loose and loose.objective,
                    }
                end
                if taker and not elsewhere then
                    local hand = { quest = id, kind = "hand", x = taker.x, y = taker.y, npc = taker.npc }
                    hand.mission = mission
                    local done = #all > 0 and all or after
                    hands[id] = add(hand, { unpack(done) })
                end
            end
        end
    end
    -- A quest comes after those it follows.
    for id, take in pairs(first) do
        for _, before in ipairs(take.mission.before or {}) do
            if hands[before] and before ~= id then
                take.after[#take.after + 1] = hands[before]
            end
        end
    end
    -- What is scattered is done meanwhile, as long as there is something else to
    -- do: it is handed in after that.
    local solid, scattered = {}, {}
    for _, row in ipairs(meanwhile) do
        for _, task in ipairs(row.tasks) do
            scattered[task] = true
        end
    end
    for _, task in ipairs(tasks) do
        if task.kind == "work" and not scattered[task] then
            solid[#solid + 1] = task
        end
    end
    if #solid > 1 then
        for index = #tasks, 1, -1 do
            local task = tasks[index]
            if scattered[task] then
                table.remove(tasks, index)
            else
                for place = #task.after, 1, -1 do
                    if scattered[task.after[place]] then
                        table.remove(task.after, place)
                    end
                end
            end
        end
        for _, row in ipairs(meanwhile) do
            local hand = hands[row.mission.id]
            if hand and #row.tasks > 0 then
                for _, task in ipairs(solid) do
                    if not waits(task, hand) then
                        hand.after[#hand.after + 1] = task
                    end
                end
            end
        end
    else
        for index = #meanwhile, 1, -1 do
            if #meanwhile[index].tasks > 0 then
                table.remove(meanwhile, index)
            end
        end
    end
    -- What was skipped comes after all that does not wait for it.
    for _, task in ipairs(tasks) do
        if late[task.quest] then
            for _, other in ipairs(tasks) do
                if not late[other.quest] and not waits(other, task) and not waits(task, other) then
                    task.after[#task.after + 1] = other
                end
            end
        end
    end
    return tasks, meanwhile
end

-- Names ---------------------------------------------------------------------

-- The flight masters of a zone, whose names are those of the towns: read once.
local towns = {}
local function townsOf(platform, zone)
    if towns[zone] then
        return towns[zone]
    end
    local result, api = {}, platform.api.C_TaxiMap
    local rows = type(api) == "table" and platform:read(api.GetTaxiNodesForMap, zone) or nil
    for index = 1, type(rows) == "table" and math.min(#rows, 64) or 0 do
        local town = platform:read(function()
            local node = rows[index]
            local x, y = node.position:GetXY()
            return {
                name = platform:plain(node.name),
                x = platform:plain(x) * 100,
                y = platform:plain(y) * 100,
                faction = platform:plain(node.faction),
            }
        end)
        -- 2 is the Alliance.
        if town and addon.Profile.validText(town.name, 120) and town.faction ~= 2 then
            town.name = town.name:match("^([^,]+)") or town.name
            result[#result + 1] = town
        end
    end
    if type(rows) == "table" then
        towns[zone] = result
    end
    return result
end

function Stops.forget()
    towns = {}
end

local function joined(names)
    if #names > 2 then
        return addon.L.tours.more:format(names[1], #names - 1)
    end
    return table.concat(names, addon.L.tours.both)
end

-- The distinct names in the tasks of a stop.
local function distinct(tasks, field)
    local names, seen = {}, {}
    for _, task in ipairs(tasks) do
        local name = task[field]
        if name and not seen[name] then
            seen[name] = true
            names[#names + 1] = name
        end
    end
    return names
end

local function title(platform, zone, stop)
    local L, names = addon.L.tours, nil
    if stop.field then
        names = distinct(stop.tasks, "target")
        for index, name in ipairs(names) do
            names[index] = addon.GameNames.npc(name, true) or name
        end
        return names[1] and joined(names) or stop.tasks[1].mission.name or L.place
    end
    names = distinct(stop.tasks, "npc")
    if #names > 1 then
        local best, away
        for _, town in ipairs(townsOf(platform, zone)) do
            local far = Route.distance(town, stop)
            if far <= Route.people * 1.5 and (not away or far < away) then
                best, away = town.name, far
            end
        end
        if best then
            return best
        end
    end
    for index, name in ipairs(names) do
        names[index] = addon.GameNames.npc(name) or name
    end
    return names[1] and joined(names) or stop.tasks[1].mission.name or L.place
end

-- Lines ---------------------------------------------------------------------

--- "3/8", nil for what is not counted.
function Stops.progress(objective)
    return objective and objective.need and ("%d/%d"):format(objective.have or 0, objective.need) or nil
end

-- What a stop says: one line for each quest. Two tasks of a quest at the same
-- stop are one line.
local function lines(stop)
    local result, seen = {}, {}
    for _, kind in ipairs({ "hand", "take", "work" }) do
        for _, task in ipairs(stop.tasks) do
            local key = kind .. task.quest
            if task.kind == kind and not seen[key] then
                seen[key] = true
                result[#result + 1] = {
                    kind = kind,
                    quest = task.quest,
                    name = task.mission.name,
                    count = Stops.progress(task.objective),
                    mission = task.mission,
                }
            end
        end
    end
    return result
end

-- What a stop serves, the most telling first: { kind, text or item }.
local function tags(stop, row)
    local result, seen = {}, {}
    local function add(kind, value, name)
        local key = kind .. tostring(value)
        if value and not seen[key] then
            seen[key] = true
            result[#result + 1] = { kind = kind, value = value, name = name }
        end
    end
    for _, task in ipairs(stop.tasks) do
        local mission = task.mission
        if task.kind == "hand" and mission.piece then
            add("piece", mission.piece.id, mission.piece.name)
        end
        if mission.followed and task.kind ~= "work" then
            add("dungeon", mission.dungeon)
        end
    end
    if stop.field and row.skins then
        for _, task in ipairs(stop.tasks) do
            if task.creature and Plan.skins(task.quest, row.id) then
                add("skins", true)
            end
        end
    end
    return result
end

--- What a round is made of, as text: the same text, the same way.
function Stops.sign(tasks, meanwhile)
    local keys = {}
    for index, task in ipairs(tasks) do
        keys[index] = Stops.key(task)
    end
    for _, row in ipairs(meanwhile) do
        keys[#keys + 1] = "while" .. row.mission.id
    end
    return table.concat(keys, " ")
end

--- Puts the counts of `tasks`, just read, in a round made before.
function Stops.recount(round, tasks, meanwhile)
    local fresh = {}
    for _, task in ipairs(tasks) do
        fresh[Stops.key(task)] = task.objective or false
    end
    for _, stop in ipairs(round.stops) do
        for _, task in ipairs(stop.tasks) do
            task.objective = fresh[Stops.key(task)] or nil
        end
        stop.lines = lines(stop)
    end
    round.meanwhile = meanwhile
end

--- The round of a zone: { zone, name, stops, meanwhile, done, total, xp, row }.
--- A stop is { number, x, y, field, title, lines, tags, tasks }. Call it from a
--- job of Slices: a long round takes a few frames.
function Stops.read(platform, row, tasks, meanwhile, options)
    local first
    for _, task in ipairs(tasks) do
        first = first or options.under and options.under[Stops.key(task)] and task or nil
    end
    local done, xp = options.done or 0, 0
    local stops = Route.plan(tasks, options.from, first)
    for index, stop in ipairs(stops) do
        stop.number = done + index
        stop.title = title(platform, row.id, stop)
        stop.lines = lines(stop)
        stop.tags = tags(stop, row)
        for _, line in ipairs(stop.lines) do
            xp = xp + (line.kind == "hand" and line.mission.xp or 0)
        end
        addon.breathe()
    end
    return {
        zone = row.id,
        name = row.name,
        row = row,
        stops = stops,
        meanwhile = meanwhile,
        done = done,
        total = done + #stops,
        xp = xp,
    }
end
