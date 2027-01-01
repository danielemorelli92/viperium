local _, addon = ...

-- Where a quest is taken, done and handed in, from QuestPlaceData. The data is
-- one string, and a line is read only when somebody asks for that quest.
-- Navigation.questPlace is the only caller of the pages.
local Places = {}
addon.QuestPlaces = Places

local kinds = { m = "monster", o = "object", i = "item", e = "event" }
local read = {}

local function parse(line)
    local record = { work = {}, givers = {}, takers = {} }
    for field in line:gmatch("([^|]+)") do
        local letter = field:sub(1, 1)
        local map, x, y, npc = field:match("^.(%d*) ?(%S*) ?(%S*) ?(.*)$")
        local place = {
            map = tonumber(map),
            x = tonumber(x),
            y = tonumber(y),
            npc = npc ~= "" and npc or nil,
        }
        if letter == "S" then
            record.start = place
        elseif letter == "E" then
            record.finish = place.map and place or record.start
        elseif letter == "A" or letter == "B" then
            table.insert(letter == "A" and record.givers or record.takers, place)
        else
            place.kind = kinds[letter]
            record.work[#record.work + 1] = place
        end
    end
    return record
end

local function find(id)
    if read[id] == nil then
        local _, last = addon.QuestPlaceData:find("\n" .. id .. "|", 1, true)
        read[id] = last and parse(addon.QuestPlaceData:match("[^\n]*", last + 1)) or false
    end
    return read[id] or nil
end

--- Who gives the quest and who takes it back: { map, x, y, npc? } or nil.
function Places.start(id)
    local record = find(id)
    return record and record.start
end

function Places.finish(id)
    local record = find(id)
    return record and record.finish
end

--- Everybody who gives the quest ("start") or takes it back ("finish"), the
--- one of `start` and `finish` first.
function Places.ends(id, role)
    local record, result = find(id), {}
    if record then
        result[1] = record[role]
        for _, place in ipairs(role == "start" and record.givers or record.takers) do
            result[#result + 1] = place
        end
    end
    return result
end

--- The one of them in the zone where the player is, or nil.
function Places.here(platform, id, role)
    local places = Places.ends(id, role)
    local maps = #places > 1 and platform.api.C_Map
    local map = maps and platform:read(maps.GetBestMapForUnit, "player")
    for _, place in ipairs(map and places or {}) do
        if place.map == map then
            return place
        end
    end
end

--- Where the first unfinished objective is done, or nil when it has no place
--- of its own. `objectives` is what the client lists, or what ActivityReader
--- makes of it; the table keeps the objectives of each kind in the same order.
function Places.work(id, objectives)
    local record = find(id)
    if not record then
        return nil
    end
    local missing
    if #record.work > 1 then
        local seen = {}
        for _, objective in ipairs(type(objectives) == "table" and objectives or {}) do
            local kind = type(objective) == "table" and objective.type
            if type(kind) == "string" then
                local finished = objective.finished == true or objective.done == true
                seen[kind] = (seen[kind] or 0) + 1
                local index = 0
                for _, place in ipairs(record.work) do
                    index = index + (place.kind == kind and 1 or 0)
                    if place.kind == kind and index == seen[kind] and not finished then
                        if place.map then
                            return place
                        end
                        missing = true
                    end
                end
            end
        end
    end
    if missing then
        return nil
    end
    for _, place in ipairs(record.work) do
        if place.map then
            return place
        end
    end
end

--- What is still to do of a quest, in the order of the table: { index, place =
--- { map?, x?, y?, kind? }, objective? (the one the client lists for it) }.
function Places.left(id, objectives)
    local record, byKind, result = find(id), {}, {}
    local open, listed = false, type(objectives) == "table" and objectives or {}
    for _, objective in ipairs(listed) do
        if type(objective) == "table" then
            local finished = objective.finished == true or objective.done == true
            open = open or not finished
            local kind = type(objective.type) == "string" and objective.type or ""
            byKind[kind] = byKind[kind] or {}
            table.insert(byKind[kind], { objective = objective, finished = finished })
        end
    end
    if not record or #listed > 0 and not open then
        return result
    end
    local seen = {}
    for index, place in ipairs(record.work) do
        local kind = place.kind
        local entry
        if kind then
            seen[kind] = (seen[kind] or 0) + 1
            entry = byKind[kind] and byKind[kind][seen[kind]]
        end
        -- One place may stand for more objectives: it lasts until all are done.
        if not entry or not entry.finished then
            result[#result + 1] = { index = index, place = place, objective = entry and entry.objective }
        end
    end
    return result
end

--- Whether every objective with a place passes `test`; false without any.
function Places.workIs(id, test)
    local record, found = find(id), false
    for _, place in ipairs(record and record.work or {}) do
        if place.map then
            found = true
            if not test(place) then
                return false
            end
        end
    end
    return found
end

--- Every place of a quest: { start, finish, work = { ... } }, or nil.
function Places.all(id)
    return find(id)
end
