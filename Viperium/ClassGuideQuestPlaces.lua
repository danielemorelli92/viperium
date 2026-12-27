local _, addon = ...
-- The places a step of a class quest names: who gives and takes the quest, the
-- pins of the step, and every enemy, object and town of its sentences. The page
-- makes each name a link to the map and marks the same places on its own.
local Quests = addon.ClassGuideQuests

local near = 1.5
local lines
local steps = setmetatable({}, { __mode = "k" })

-- { name, line } of ClassQuestPlaceData; a line is read when a step needs it.
local function entries()
    if not lines then
        lines = {}
        for name, line in addon.ClassQuestPlaceData:gmatch("\n([^|\n]+)|([^\n]+)") do
            lines[#lines + 1] = { name = name, line = line }
        end
    end
    return lines
end

-- The place of a name in the first of `maps` that has it, else where most are.
local function known(line, maps)
    local first
    for map, x, y, mark in line:gmatch("(%d+) ([%d.]+) ([%d.]+) ?(%a?)") do
        local place = {
            map = tonumber(map),
            x = tonumber(x),
            y = tonumber(y),
            town = mark == "t",
            dungeon = mark == "d",
        }
        if maps[place.map] then
            return place
        end
        first = first or place
    end
    return first
end

local function letter(text, at)
    local byte = at >= 1 and text:byte(at)
    return byte and (byte >= 128 or text:sub(at, at):match("%w") ~= nil) or false
end

-- Where a name stands in a text as a whole word, after `from`.
local function find(text, name, from)
    local first, last = text:find(name, from or 1, true)
    while first and (letter(text, first - 1) or letter(text, last + 1)) do
        first, last = text:find(name, last + 1, true)
    end
    return first, last
end

-- "Gordunni Warlock, livello 43-44" is about "Gordunni Warlock", and
-- "Ragni: Plague Lurker" about both: the longest one the text says.
local function subject(pin, text)
    local best
    local position = 0
    for piece in pin:gmatch("[^,:]+") do
        position = position + 1
        piece = piece:match("^%s*(.-)%s*$")
        if #piece >= 4 and (position == 1 or piece:match("^%u")) and (not best or #piece > #best) then
            if find(text, piece:lower()) then
                best = piece
            end
        end
    end
    return best
end

local function same(place, other)
    if place.map ~= other.map then
        return false
    end
    local x, y = place.x - other.x, place.y - other.y
    return x * x + y * y < near * near
end

local function sentences(step)
    local all = { step[3] }
    for _, part in ipairs(Quests.parts(step)) do
        all[#all + 1] = part[1]
    end
    return all
end

-- What the page adds to the sentences: its names are links too, but they do
-- not put a place on the map.
local function notes(step)
    local all = {}
    local function read(row)
        for _, answer in ipairs(Quests.answers) do
            all[#all + 1] = row[answer]
        end
    end
    read(step)
    for _, part in ipairs(Quests.parts(step)) do
        read(part)
    end
    all[#all + 1] = step.warn
    all[#all + 1] = step.lost
    return all
end

-- What the names of a step mean: { name, place } with the longest first.
local function names(step)
    local rows, taken, maps = {}, {}, {}
    local function add(name, place, fold)
        if place and place.map and place.x and not taken[name:lower()] then
            taken[name:lower()] = true
            rows[#rows + 1] = { name = name, place = place, fold = fold }
        end
    end
    local all = sentences(step)
    for _, note in ipairs(notes(step)) do
        all[#all + 1] = note
    end
    local text = table.concat(all, "\n")
    local lower = text:lower()
    for _, pin in ipairs(step.pins or {}) do
        maps[pin[1]] = true
        local name = subject(pin[4], lower)
        if name then
            add(name, { map = pin[1], x = pin[2], y = pin[3], pin = pin }, true)
        end
    end
    local people = {}
    for _, id in ipairs(Quests.ids(step)) do
        local places = addon.QuestPlaces.all(id)
        for _, place in ipairs(places and { places.start or {}, places.finish or {} } or {}) do
            if place.map then
                maps[place.map] = true
                people[#people + 1] = place.npc and place or nil
            end
        end
        for _, place in ipairs(places and places.work or {}) do
            if place.map then
                maps[place.map] = true
            end
        end
    end
    for _, person in ipairs(people) do
        add(person.npc, { map = person.map, x = person.x, y = person.y, person = true })
    end
    for _, row in ipairs(entries()) do
        if text:find(row.name, 1, true) then
            add(row.name, known(row.line, maps))
        end
    end
    -- The guides call people by the short name: "Turak", "Bath'rah", "Lydros".
    for _, person in ipairs(people) do
        local first, rest = person.npc:match("^(%S+) (.+)$")
        for _, short in ipairs(first and { first, rest } or {}) do
            local alone = not short:find(" ") and (not rest:find(" ") or short:find("'"))
            if alone and #short >= 4 then
                add(short, { map = person.map, x = person.x, y = person.y, person = true })
            end
        end
    end
    table.sort(rows, function(a, b)
        if #a.name ~= #b.name then
            return #a.name > #b.name
        end
        return a.name < b.name
    end)
    return rows
end

local function read(step)
    local row = steps[step]
    if not row then
        row = { names = names(step) }
        steps[step] = row
    end
    return row
end

--- The names of a sentence of the step that have a place, in order:
--- { first, last, name, place }.
function Quests.named(step, text)
    local found, lower = {}, text:lower()
    for _, row in ipairs(read(step).names) do
        local source, name = row.fold and lower or text, row.fold and row.name:lower() or row.name
        local first, last = find(source, name)
        while first do
            local free = true
            for _, other in ipairs(found) do
                free = free and (last < other.first or first > other.last)
            end
            if free then
                found[#found + 1] =
                    { first = first, last = last, name = text:sub(first, last), place = row.place }
            end
            first, last = find(source, name, last + 1)
        end
    end
    table.sort(found, function(a, b)
        return a.first < b.first
    end)
    return found
end

local function build(step)
    local rows = {}
    local function add(kind, place, name)
        for _, row in ipairs(rows) do
            if row.map == place.map and row.x == place.x and row.y == place.y then
                return row
            end
        end
        rows[#rows + 1] =
            { kind = kind, map = place.map, x = place.x, y = place.y, name = name, dungeon = place.dungeon }
        return rows[#rows]
    end
    local work, last = {}, {}
    for index, id in ipairs(Quests.ids(step)) do
        local places = addon.QuestPlaces.all(id)
        local start, finish = places and places.start, places and places.finish
        -- Letters and books of the same step lie everywhere: the first is enough.
        if start and start.map and start.x and (start.npc or index == 1) then
            add("start", start, start.npc)
        end
        if finish and finish.map and finish.x then
            last[#last + 1] = finish
        end
        for _, place in ipairs(places and places.work or {}) do
            if place.map and place.x then
                work[#work + 1] = place
            end
        end
    end
    local people, pinned = #rows, {}
    for _, pin in ipairs(step.pins or {}) do
        pinned[#pinned + 1] = { map = pin[1], x = pin[2], y = pin[3] }
    end
    local function met(place)
        for _, other in ipairs(rows) do
            if same(place, other) then
                return true
            end
        end
        for _, other in ipairs(last) do
            if other.x and same(place, other) then
                return true
            end
        end
        for _, other in ipairs(not place.pin and pinned or {}) do
            if same(place, other) then
                return true
            end
        end
        return false
    end
    local placed = {}
    for _, sentence in ipairs(sentences(step)) do
        for _, link in ipairs(Quests.named(step, sentence)) do
            local place = link.place
            if place.pin then
                if not placed[place.pin] then
                    placed[place.pin] = true
                    add("work", place, place.pin[4])
                end
            elseif not place.town and not place.person and not met(place) then
                add("work", place, link.name)
            end
        end
    end
    for index, pin in ipairs(step.pins or {}) do
        if not placed[pin] then
            add("work", pinned[index], pin[4])
        end
    end
    if #rows == people and not step.pins then
        for _, place in ipairs(work) do
            add("work", place, place.npc)
        end
    end
    for _, place in ipairs(last) do
        local row = add("finish", place, place.npc)
        row.kind = row.kind == "start" and "both" or row.kind
    end
    return rows
end

--- The places of a step in the order they are met: { kind, map, x, y, name,
--- dungeon }. The kind is "start", "work", "finish" or "both" (who gives the
--- quest also takes it back); `dungeon` leads to an entrance.
function Quests.places(step)
    local row = read(step)
    row.places = row.places or build(step)
    return row.places
end
