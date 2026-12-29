-- What the tests of the calendar share: a guild, a draft, an event and what is known of it.
local addon, World, equal = ...
local Codec = addon.CalendarWire
local Calendar = {}

function Calendar.draft(core, changes)
    local at = core.platform:serverTime()
    local event = {
        kind = "dungeon",
        title = "Spedizione di prova",
        description = "Descrizione con accenti è % e |",
        location = "Ingresso",
        start = at + 7200,
        cutoff = at + 6600,
        duration = 90,
        capacity = 2,
        minimum = 0,
        maximum = 0,
        tanks = 0,
        healers = 0,
        damage = 0,
    }
    for key, value in pairs(changes or {}) do
        event[key] = value
    end
    return event
end

function Calendar.create(core, changes, count, pattern)
    local status, key = core.calendar:save(Calendar.draft(core, changes), nil, count or 1, nil, pattern)
    equal(status, "calendarSaved")
    return assert(key)
end

-- Edit only the title of one occurrence, keeping its date and assistant.
function Calendar.retitle(core, key, title)
    local record = core.calendar:get(key)
    local current = record.current
    local changes = { title = title, start = current.start, cutoff = current.cutoff }
    local input = Calendar.draft(core, changes)
    input.assistant = current.assistant
    return core.calendar:save(input, record, 1)
end

function Calendar.inject(core, event, player)
    for _, frame in ipairs(Codec.fragments(event)) do
        core:receive(Codec.prefix, core.release:encode(frame), "GUILD", player.name)
    end
end

function Calendar.statuses(core, key)
    local list, seats = core.calendar:lineup(assert(core.calendar:get(key)))
    local map = {}
    for _, row in ipairs(list) do
        map[row.guid] = row.status
    end
    return map, seats
end

function Calendar.noticeCount(core, key)
    local count = 0
    for _, entry in
        ipairs(addon.Notifications.list(core.settings, core.character, core.platform:serverTime()))
    do
        if entry.key == key then
            count = count + 1
        end
    end
    return count
end

function Calendar.guild(names)
    local world, players = World.new(), {}
    for index, row in ipairs(names) do
        players[index] = world:player(row[1], row[2])
        players[index].classID, players[index].level = 1, 60
    end
    return world, players
end

return Calendar
