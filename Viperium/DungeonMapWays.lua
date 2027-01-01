local _, addon = ...
-- What a map of a dungeon guide shows over its floor: the road of the way chosen with
-- the order of its stops, and for the quests of the player the detours and the places
-- where one is taken, done or handed in. The roads are those of Seguimi (DungeonWalk),
-- what they do not say is in DungeonMapMarks (ViperiumDB).
local Walk, Plans, Plan = addon.DungeonWalk, addon.DungeonPlans, addon.DungeonPlan
local Ways = {}
addon.DungeonMapWays = Ways

-- In the units of a drawing: the space between two arrows, and how far a way may start
-- from the road to be joined to it.
local units, gap, reach = 530, 18, 90
-- Which sign wins where several quests share a place.
local first = { hand = 1, take = 2, work = 3 }

--- Whether the maps of a dungeon show the road and the quests. One with `waiting` is
--- ready but not shown yet.
function Ways.offered(key)
    local marks = addon.DungeonMapMarks[key]
    return marks ~= nil and not marks.waiting and Walk.data(key) ~= nil
end

--- The maps of a dungeon whose guide has none of its own, those of Seguimi: { name, draw }.
function Ways.maps(key)
    local data, list = Walk.data(key), {}
    for _, floor in ipairs(data.floors or {}) do
        list[#list + 1] = { floor[2], draw = data.levels[floor[1]] }
    end
    if #list == 0 then
        local _, level = next(data.levels)
        list[1] = { draw = level }
    end
    return list
end

local function source(drawing)
    local meta = getmetatable(drawing)
    return meta and meta.__index or drawing
end

-- The level of a drawing. Where the guide has its own drawing of the same floor, the
-- marks say which one it is.
local function levelOf(key, data, drawing)
    for index, id in pairs(addon.DungeonMapMarks[key].parts or {}) do
        if addon.DungeonGuide.get(key).parts[index].draw == drawing then
            return id, data.levels[id]
        end
    end
    for id, level in pairs(data.levels) do
        if source(level) == source(drawing) then
            return id, level
        end
    end
end

-- The places of a quest by its state; those of the steps when it has none of its own.
local function shown(kind, state)
    if kind == "take" then
        return state == "offer"
    elseif kind == "work" then
        return state == "on"
    elseif kind == "hand" then
        return state == "ready"
    end
    return state == "on" or state == "ready"
end

-- { [quest] = its rows of DungeonMapMarks }. They replace what the steps say of it, but
-- rows that only say where it is taken or handed in (`steps`) leave them what to do.
local function marksOf(key)
    local result = {}
    for _, row in ipairs(addon.DungeonMapMarks[key].quests or {}) do
        result[row[1]] = result[row[1]] or {}
        table.insert(result[row[1]], row)
    end
    for _, rows in pairs(result) do
        rows.steps = true
        for _, row in ipairs(rows) do
            rows.steps = rows.steps and row[5] ~= "work" and row[5] ~= "bring"
        end
    end
    return result
end

-- What a step asks for a quest of the player, or nil: "work" or "hand".
local function asked(quest, marks, active)
    local state, own = active[quest[1]], marks[quest[1]]
    if quest[3] then
        return not own and (state == "on" or state == "ready") and "hand" or nil
    end
    return state == "on" and (not own or own.steps) and "work" or nil
end

-- The quests that still ask something in here: one complete only if it is handed in
-- inside. A detour is for these.
local function asking(data, marks, active)
    local result = {}
    for id, rows in pairs(marks) do
        for _, row in ipairs(rows) do
            result[id] = result[id] or shown(row[5], active[id]) and active[id] or nil
        end
    end
    for _, step in ipairs(data.steps) do
        for _, quest in ipairs(step.quests or {}) do
            if asked(quest, marks, active) then
                result[quest[1]] = active[quest[1]]
            end
        end
    end
    return result
end

-- Each way of a step on a level. On the map of the step only the one from the step
-- before; on another floor those of its rooms.
local function paths(step, id)
    local list, seen = {}, {}
    local function add(path)
        if path and not seen[path] then
            seen[path], list[#list + 1] = true, path
        end
    end
    if step.level == id then
        add(step.path and step.path[1])
    end
    for room, level in pairs(step.floors or {}) do
        if level == id and level ~= step.level then
            add(step.path and step.path[room])
        end
    end
    table.sort(list, function(a, b)
        return a[1] == b[1] and a[2] < b[2] or a[1] < b[1]
    end)
    return list
end

local function levels(step)
    local result = { [step.level] = true }
    for _, level in pairs(step.floors or {}) do
        result[level] = true
    end
    return result
end

-- The order of the stops: { [level] = { [token] = number } }. What no map shows has none,
-- and neither a detour nor many bosses in one stop, which have their own order.
local function numbersOf(data, entries)
    local result, number = {}, 0
    for _, entry in ipairs(entries) do
        local found = false
        for id in pairs((entry.detour or #entry.step.bosses > 4) and {} or levels(entry.step)) do
            result[id] = result[id] or {}
            for _, token in ipairs(data.levels[id].tokens) do
                local name = token.task or token[1]
                for _, boss in ipairs(entry.step.bosses) do
                    if boss[1] == name and not result[id][name] then
                        result[id][name], found = number + 1, true
                    end
                end
            end
        end
        number = number + (found and 1 or 0)
    end
    return result
end

-- Places at one distance along the ways, each with the turn of an arrow that points
-- where one goes (0 is up, then to the left). A stretch walked again has them once, as
-- the first time; a way that starts beside the road is joined to it.
function Ways.dots(ways, height)
    local dots = {}
    local function near(x, y)
        local best, far
        for _, dot in ipairs(dots) do
            local dx, dy = dot.x - x, dot.y - y
            local distance = dx * dx + dy * dy
            if not far or distance < far then
                best, far = dot, distance
            end
        end
        return best, far
    end
    for _, way in ipairs(ways) do
        local points, rest = {}, gap / 2
        for index = 1, #way.path, 2 do
            points[#points + 1] = { way.path[index] * units, way.path[index + 1] * height }
        end
        local start, far = near(points[1][1], points[1][2])
        if start and far > gap * gap and far < reach * reach then
            table.insert(points, 1, { start.x, start.y })
        end
        for index = 1, #points - 1 do
            local x, y = points[index][1], points[index][2]
            local dx, dy = points[index + 1][1] - x, points[index + 1][2] - y
            local length, turn = math.sqrt(dx * dx + dy * dy), math.atan2(-dx, -dy)
            while rest < length do
                local px, py = x + dx * rest / length, y + dy * rest / length
                local _, distance = near(px, py)
                if not distance or distance >= gap * gap * 0.72 then
                    dots[#dots + 1] = { x = px, y = py, turn = turn, detour = way.detour }
                end
                rest = rest + gap
            end
            rest = rest - length
        end
    end
    for _, dot in ipairs(dots) do
        dot.x, dot.y = dot.x / units, dot.y / height
    end
    return dots
end

-- What a level has for the quests, as rows { id, kind, text, x?, y?, name? }, each once.
local function questsOf(data, entries, marks, active, id)
    local rows, seen = {}, {}
    local function add(row)
        local once = row.id .. row.kind .. row.text
        if not seen[once] then
            seen[once], rows[#rows + 1] = true, row
        end
    end
    for _, entry in ipairs(entries) do
        local step = entry.step
        local token
        for _, candidate in ipairs(levels(step)[id] and data.levels[id].tokens or {}) do
            for _, boss in ipairs(step.bosses) do
                token = token or (candidate.task or candidate[1]) == boss[1] and candidate or nil
            end
        end
        for _, quest in ipairs((token or step.level == id) and step.quests or {}) do
            local kind = asked(quest, marks, active)
            if kind then
                add({
                    id = quest[1],
                    kind = kind,
                    text = quest[2],
                    x = token and token[2],
                    y = token and token[3],
                })
            end
        end
    end
    local level, placed = source(data.levels[id]), {}
    for quest, own in pairs(marks) do
        for _, row in ipairs(own) do
            if row[2] == id and shown(row[5], active[quest]) then
                placed[#placed + 1] = row
            end
        end
    end
    table.sort(placed, function(a, b)
        return a[1] < b[1]
    end)
    for _, row in ipairs(placed) do
        local at = Plans.path(level, { row[3], row[4] })
        add({
            id = row[1],
            kind = row[5] == "bring" and "hand" or row[5],
            text = row[6],
            x = at[1],
            y = at[2],
            name = row[7],
        })
    end
    return rows
end

-- The tokens of a step on a level, { [name] = true }, or nil.
local function tokensOf(data, step, id)
    local found
    for _, token in ipairs(data.levels[id].tokens) do
        local name = token.task or token[1]
        for _, boss in ipairs(step.bosses) do
            if boss[1] == name then
                found = found or {}
                found[name] = true
            end
        end
    end
    return found
end

-- The steps of the walk that have their place on a level, in order: { at, step, detour,
-- number, tokens = { [name] = true } }. The level is that of the step, or the floor where
-- its boss is drawn.
local function stopsOf(data, entries, numbers, id)
    local stops = {}
    for at, entry in ipairs(entries) do
        local step = entry.step
        local own = step.level == id or levels(step)[id] and not tokensOf(data, step, step.level)
        local tokens = own and tokensOf(data, step, id)
        if tokens then
            stops[#stops + 1] = {
                at = at,
                step = step,
                detour = entry.detour,
                number = numbers[next(tokens)],
                tokens = tokens,
            }
        end
    end
    return stops
end

-- One sign for each place, with the quests it stands for.
local function signsOf(quests)
    local signs, at = {}, {}
    for _, quest in ipairs(quests) do
        if quest.x then
            local place = ("%.3f %.3f"):format(quest.x, quest.y)
            local sign = at[place]
            if not sign then
                sign = { x = quest.x, y = quest.y, kind = quest.kind, name = quest.name, quests = {} }
                at[place], signs[#signs + 1] = sign, sign
            end
            sign.kind = first[quest.kind] < first[sign.kind] and quest.kind or sign.kind
            sign.quests[#sign.quests + 1] = quest
        end
    end
    return signs
end

--- What the map `drawing` of a dungeon shows, or nil when no road is on it: { dots,
--- detours, numbers, stops, quests, signs, doors }. `route` is the way chosen where there is
--- more than one, `active` = { [quest] = "offer", "on" or "ready" }, `held` the keys.
function Ways.of(key, drawing, route, active, held)
    local data = Walk.data(key)
    local id, level = levelOf(key, data, drawing)
    if not id then
        return
    end
    local marks, chosen = marksOf(key), nil
    local wanted = asking(data, marks, active)
    for _, entry in ipairs(data.routes or {}) do
        chosen = entry.id == route and entry or chosen
    end
    local entries, ways, detours = {}, {}, {}
    local run = { key = key, route = route, done = {}, skipped = {} }
    for _, entry in ipairs(Walk.steps(run, wanted)) do
        if not entry.optional then
            local step = entry.step
            local detour = step.optional
                or step.needs ~= nil
                or chosen ~= nil and addon.contains(chosen.detours, step.id)
            entries[#entries + 1] = { step = step, detour = detour }
            for _, path in ipairs(paths(step, id)) do
                table.insert(detour and detours or ways, { path = path, detour = detour })
            end
        end
    end
    -- A map between two stops: the road of the way back is the only one on it.
    for _, road in ipairs(#ways + #detours == 0 and data.back and data.back.roads or {}) do
        if road[1] == id then
            ways[#ways + 1] = { path = road[2] }
        end
    end
    local result = { road = #ways > 0, detours = #detours > 0, doors = {} }
    for _, way in ipairs(detours) do
        ways[#ways + 1] = way
    end
    result.dots = Ways.dots(ways, level.height)
    result.numbers = numbersOf(data, entries)[id] or {}
    result.stops = stopsOf(data, entries, result.numbers, id)
    result.quests = questsOf(data, entries, marks, active, id)
    result.signs = signsOf(result.quests)
    for _, door in ipairs(addon.DungeonMapMarks[key].doors or {}) do
        if door[1] == id and held[door[3]] == false then
            result.doors[door[2]] = true
        end
    end
    return result
end

local function visits(run, active, quest, rows)
    for _, entry in ipairs(Walk.steps(run, active)) do
        local floors = levels(entry.step)
        for _, row in ipairs(rows or {}) do
            if floors[row[2]] and shown(row[5], active[quest]) then
                return true
            end
        end
        for _, own in ipairs(not rows and entry.step.quests or {}) do
            if own[1] == quest then
                return true
            end
        end
    end
    return false
end

--- The quests of the player that still ask something in the dungeon, by what a way does
--- with them: on it, left out.
function Ways.missions(key, route, active)
    local data, marks, on, out = Walk.data(key), marksOf(key), {}, {}
    local run = { key = key, route = route, done = {}, skipped = {} }
    local wanted = asking(data, marks, active)
    for id, state in pairs(wanted) do
        if state ~= "offer" then
            table.insert(visits(run, wanted, id, marks[id]) and on or out, id)
        end
    end
    table.sort(on)
    table.sort(out)
    return on, out
end

--- The quests of the player that the maps of a dungeon speak of and the keys of its
--- doors and ways: active, held, counts = { [quest] = "4/10" }, and a text that changes with them.
function Ways.read(core, key)
    local platform = core.platform
    local api, active, held, counts, sign = platform.api, {}, {}, {}, {}
    local log, marks = api.C_QuestLog, marksOf(key)
    local ids = Walk.questIDs(key)
    for id in pairs(marks) do
        if not addon.contains(ids, id) then
            ids[#ids + 1] = id
        end
    end
    for _, id in ipairs(log and ids or {}) do
        if platform:read(log.IsOnQuest, id) == true then
            active[id] = platform:read(log.ReadyForTurnIn, id) == true and "ready" or "on"
            local have, need = 0, 0
            for _, row in ipairs(addon.ActivityReader.objectives(platform, id) or {}) do
                have, need = have + (row.have or 0), need + (row.need or 0)
            end
            counts[id] = active[id] == "on" and need > 1 and ("%d/%d"):format(have, need) or nil
        end
    end
    local who = addon.DungeonQuests.character(core)
    for _, id in ipairs(log and who and Plan.takeable(platform, key, who) or {}) do
        active[id] = active[id] or marks[id] and "offer" or nil
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        if active[id] then
            sign[#sign + 1] = id .. active[id] .. (counts[id] or "")
        end
    end
    local count = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    local keys = {}
    for _, door in ipairs(addon.DungeonMapMarks[key].doors or {}) do
        keys[#keys + 1] = door[3]
    end
    for _, route in ipairs(Walk.data(key).routes or {}) do
        keys[#keys + 1] = route.item
    end
    for _, item in ipairs(keys) do
        local number = count and held[item] == nil and platform:read(count, item)
        if type(number) == "number" then
            held[item] = number > 0
            sign[#sign + 1] = item .. tostring(held[item])
        end
    end
    return active, held, counts, table.concat(sign, " ")
end
