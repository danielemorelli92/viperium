local _, addon = ...
-- What the form of an event writes by itself once the dungeon or the raid is
-- chosen: name, place, level, seats, how long and when. Nothing of it is saved
-- apart: it comes from the catalogue and from the events of the calendar.
local Catalogue, Date, Event = addon.DungeonCatalogue, addon.CalendarDate, addon.CalendarEvent
local NameCatalog = addon.NameCatalog
local Plan = {}
addon.CalendarPlan = Plan

Plan.shown = 5 -- dungeons offered without opening the list
local party = 5
local usualHour = 21 * 3600

-- Seats of each raid as in our guides: all, Tank, Healer, DPS.
local raidSeats = {
    barrowDeeps = { 10, 2, 2, 6 },
    hyjalSummit = { 20, 2, 5, 13 },
    onyxiasLair = { 40, 4, 8, 28 },
}

--- Whether an event of this kind happens in a place of the catalogue.
function Plan.hasPlace(kind)
    return kind == "dungeon" or kind == "raid"
end

local function entryOf(key)
    for _, entry in ipairs(Catalogue.journal()) do
        if entry.key == key then
            return entry
        end
    end
end
Plan.entry = entryOf

--- The kind of event for a place, nil for one that is not in the catalogue.
function Plan.kindOf(key)
    local entry = entryOf(key)
    return entry and (entry.raid and "raid" or "dungeon")
end

--- Whether this character can create an event for a place.
function Plan.allowed(core, key)
    local kind = Plan.kindOf(key)
    return kind ~= nil and core.calendar:canCreate(kind, core.character, true)
end

-- Every name of a place, as the search compares them.
local function namesOf(platform, key)
    local names = { [NameCatalog.key(Catalogue.name(platform, key))] = true }
    for _, name in ipairs(Catalogue.names(key)) do
        names[NameCatalog.key(name)] = true
    end
    return names
end

--- The place whose name is in the title of an event, the longest name first
--- ("Lower Blackrock Spire" is not "Blackrock Spire"); nil when there is none.
--- `names` keeps the names between one event and the next.
function Plan.named(platform, kind, title, names)
    title, names = NameCatalog.key(title), names or {}
    local found, length = nil, 0
    for _, entry in ipairs(Catalogue.journal()) do
        if entry.raid == (kind == "raid") then
            names[entry.key] = names[entry.key] or namesOf(platform, entry.key)
            for name in pairs(names[entry.key]) do
                if #name > length and title:find(name, 1, true) then
                    found, length = entry.key, #name
                end
            end
        end
    end
    return found
end

-- The events of a kind whose place is known, the last one created first:
-- { key, event }. `except` is the one being changed.
local function past(core, kind, except)
    local rows, names, at = {}, {}, core.platform:serverTime() or 0
    for _, row in ipairs(core.calendar:list(0, math.huge)) do
        local event = row.record.current
        if event.kind == kind and not event.cancelled and row.record ~= except then
            local key = kind == "raid" and addon.RaidReserves.rules(row.record, at).raid
                or Plan.named(core.platform, kind, event.title, names)
            if key then
                rows[#rows + 1] = { key = key, event = event }
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.event.created ~= b.event.created then
            return a.event.created > b.event.created
        end
        return Event.key(a.event.owner, a.event.id) < Event.key(b.event.owner, b.event.id)
    end)
    return rows
end

--- The dungeons to offer first: those of the last events of the guild, then the
--- ones that suit the level of who organizes.
function Plan.shortcuts(core, level)
    local keys, seen = {}, {}
    local function add(key)
        if #keys < Plan.shown and not seen[key] then
            keys[#keys + 1], seen[key] = key, true
        end
    end
    for _, row in ipairs(past(core, "dungeon")) do
        add(row.key)
    end
    for _, key in ipairs(Catalogue.byLevel(level)) do
        add(key)
    end
    return keys
end

--- The form before a place is chosen.
function Plan.blank(kind)
    local raid = kind == "raid"
    return {
        title = "",
        location = "",
        minimum = 0,
        duration = raid and 180 or kind == "dungeon" and 120 or 60,
        capacity = raid and Event.raidSizes[1] or party,
        tanks = 0,
        healers = 0,
        damage = 0,
    }
end

--- What a place brings. A raid has the seats of the last one like it, unless
--- that one reserved none by role.
function Plan.fill(core, key, except)
    local kind, platform, entry = Plan.kindOf(key), core.platform, entryOf(key)
    local values, last = Plan.blank(kind), nil
    for _, row in ipairs(past(core, kind, except)) do
        last = last or row.key == key and row.event or nil
    end
    values.title = Catalogue.name(platform, key)
    values.location = NameCatalog.zoneName(platform, entry.zone) or values.title
    values.minimum = entry.low
    values.duration = last and last.duration or values.duration
    local seats = { party, 1, 1, 3 }
    if kind == "raid" then
        seats = last and Event.reserved(last) > 0 and { last.capacity, last.tanks, last.healers, last.damage }
            or raidSeats[key]
    end
    values.capacity, values.tanks, values.healers, values.damage = unpack(seats)
    return values
end

--- Whether the title and the place of an event are those its choice writes, also
--- with the names of another language; older versions wrote the name as place.
function Plan.usual(platform, key, event)
    local names = namesOf(platform, key)
    local zone = NameCatalog.zoneName(platform, entryOf(key).zone)
    local location = NameCatalog.key(event.location)
    return names[NameCatalog.key(event.title)] == true,
        names[location] == true or zone ~= nil and location == NameCatalog.key(zone)
end

--- When a new event starts: at the hour of the last one this character created,
--- else at 21:00, today while an hour is left, else tomorrow. `day` is the day
--- open in the calendar (its midnight).
function Plan.start(core, at, day)
    local civil = Date.toRome(at)
    local today, clock, newest = Date.midnight(civil), usualHour, 0
    for _, row in ipairs(core.calendar:list(0, math.huge)) do
        local event = row.record.current
        if event.owner == core.character and event.created > newest then
            newest, clock = event.created, Date.toRome(event.start) % Date.day
        end
    end
    if day and day > today then
        today = day
    elseif today + clock - civil < 3600 then
        today = today + Date.day
    end
    return Date.fromRomeForward(today + clock, at)
end
