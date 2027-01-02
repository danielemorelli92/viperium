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
-- tells that some of it is done out of it, `loose` is something missing that has
-- no place, or only the zone.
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
                asks = place.kind,
                creature = place.kind == "monster" or place.kind == "item",
                objective = row.objective,
                mission = mission,
            }
        elseif place.map and place.map ~= zone then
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

-- What is scattered all over the zone is done meanwhile, as long as there is other
-- work that does not wait for it: then its places are no stops, and it is handed
-- in after that work. Alone it is a stop as the others, and so is the one of now.
local function scatter(tasks, solid, row, hand, under)
    local other, own = {}, {}
    for _, task in ipairs(row.tasks) do
        if under[Stops.key(task)] then
            return false
        end
    end
    for _, task in ipairs(solid) do
        if not hand or not waits(task, hand) then
            other[#other + 1] = task
        end
    end
    if #other < 2 then
        return false
    end
    for _, task in ipairs(row.tasks) do
        own[task] = true
    end
    for index = #tasks, 1, -1 do
        if own[tasks[index]] then
            table.remove(tasks, index)
        end
    end
    if hand then
        for _, task in ipairs(hand.after) do
            if not own[task] then
                other[#other + 1] = task
            end
        end
        hand.after = other
    end
    return true
end

-- Whether a quest cannot be taken yet, whatever is handed in here: one of those it
-- follows is not.
local function early(before, stages, hands)
    local one = before.any[1] == nil
    for _, id in ipairs(before.any) do
        one = one or stages[id] == "done" or hands[id] ~= nil
    end
    for _, id in ipairs(before.all) do
        one = one and (stages[id] == "done" or hands[id] ~= nil)
    end
    return not one
end

-- A quest is taken after those it follows. When they are not handed in here it is
-- out, and with it what follows it.
local function follow(tasks, missions, stages, first, hands)
    local out, more = {}, true
    while more do
        more = false
        for _, mission in ipairs(missions) do
            local id, before = mission.id, mission.before
            if first[id] and before and not out[id] and early(before, stages, hands) then
                out[id], hands[id], more = true, nil, true
            end
        end
    end
    for index = #tasks, 1, -1 do
        if out[tasks[index].quest] then
            table.remove(tasks, index)
        end
    end
    for _, mission in ipairs(missions) do
        local take = mission.before and not out[mission.id] and first[mission.id]
        for _, list in ipairs(take and { mission.before.any, mission.before.all } or {}) do
            for _, id in ipairs(list) do
                take.after[#take.after + 1] = hands[id]
            end
        end
    end
    return out
end

--- The tasks of a round and the quests of the journal done on the way. `missions`
--- are those of the round, `stages` how each stands (nil not taken, "active",
--- "ready", "done"), `late` the quests to leave for last, `under` the keys of the
--- tasks of the stop of now.
function Stops.tasks(platform, zone, missions, stages, late, under)
    local tasks, along, hands, first = {}, {}, {}, {}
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
                    add(task, { unpack(after) })
                end
                local facts = Facts.read(id)
                -- Something is missing and nobody knows where: it is not handed in yet.
                local unknown = loose ~= nil or stage == "active" and #all == 0
                if #all > 0 and facts and facts.spread then
                    along[#along + 1] = {
                        mission = mission,
                        tasks = all,
                        target = all[1].target,
                        objective = all[1].objective,
                    }
                elseif stage == "active" and unknown and not elsewhere then
                    local name = loose and facts and facts.names[loose.index]
                    along[#along + 1] = {
                        mission = mission,
                        tasks = {},
                        target = name ~= "" and name or nil,
                        objective = loose and loose.objective,
                    }
                end
                if taker and not elsewhere and not unknown then
                    local hand = { quest = id, kind = "hand", x = taker.x, y = taker.y, npc = taker.npc }
                    hand.mission = mission
                    local done = #all > 0 and all or after
                    hands[id] = add(hand, { unpack(done) })
                end
            end
        end
    end
    local out = follow(tasks, missions, stages, first, hands)
    local scattered, solid, meanwhile = {}, {}, {}
    for _, row in ipairs(along) do
        for _, task in ipairs(row.tasks) do
            scattered[task] = true
        end
    end
    for _, task in ipairs(tasks) do
        if task.kind == "work" and not scattered[task] then
            solid[#solid + 1] = task
        end
    end
    for _, row in ipairs(along) do
        local id = row.mission.id
        local aside = not out[id] and (not row.tasks[1] or scatter(tasks, solid, row, hands[id], under or {}))
        -- One not taken yet is done meanwhile too, but there is nothing to say of it.
        if aside and stages[id] then
            meanwhile[#meanwhile + 1] = row
        end
    end
    -- What was skipped comes after all that does not wait for it, until its turn has
    -- come.
    for _, task in ipairs(tasks) do
        if late[task.quest] and not (under and under[Stops.key(task)]) then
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
    local L = addon.L.tours
    local names = distinct(stop.tasks, stop.field and "target" or "npc")
    if stop.field then
        for index, name in ipairs(names) do
            names[index] = addon.GameNames.npc(name, true) or name
        end
        return names[1] and joined(names) or stop.tasks[1].mission.name or L.place
    end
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

--- A stop out of the round, in another zone: quests to hand in there. `places` are
--- { mission, x, y, npc } near each other.
function Stops.away(platform, zone, places)
    local stop = { zone = zone, x = places[1].x, y = places[1].y, tasks = {}, tags = {} }
    for index, place in ipairs(places) do
        stop.tasks[index] = {
            quest = place.mission.id,
            kind = "hand",
            x = place.x,
            y = place.y,
            npc = place.npc,
            mission = place.mission,
        }
    end
    stop.title, stop.lines = title(platform, zone, stop), lines(stop)
    return stop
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
