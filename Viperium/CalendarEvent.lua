local _, addon = ...
-- What an event is: its limits and checks, which of two edits is the newer one
-- and who has a seat, the same on every client.
local Event = {}
addon.CalendarEvent = Event

local Date = addon.CalendarDate
local day = Date.day
local max = 4294967295
Event.retention = 14 * day
Event.horizon = 180 * day
Event.maxEvents = 384
Event.maxPerOwner = 32
Event.maxParticipants = 100
Event.maxDuration = 720
Event.maxRepeats = 8
Event.patterns = { "daily", "weekly", "biweekly", "monthly" }
Event.roles = { "T", "H", "D" }
Event.rsvps = { "C", "U", "R", "N" }
-- Players of the raids open on Forever: Barrow Deeps, Hyjal Summit and
-- Onyxia's Lair (REFERENCES.md).
Event.raidSizes = { 10, 20, 40 }
Event.kindOrder = { "dungeon", "pvp", "progression", "social", "custom", "raid", "competition" }
Event.kinds = {
    dungeon = "createEvent",
    pvp = "createEvent",
    progression = "createEvent",
    social = "createEvent",
    custom = "createEvent",
    -- A raid gives no points: who moderates the calendar organizes it.
    raid = "moderatePublic",
    competition = "createRestrictedEvent",
}

local restrictedWords = {
    raid = true,
    raids = true,
    incursione = true,
    incursioni = true,
    competition = true,
    competizione = true,
    competizioni = true,
    torneo = true,
    tornei = true,
    tournament = true,
}

function Event.key(owner, id)
    return owner .. ":" .. id
end

--- The second in which an event ends.
function Event.finish(event)
    return event.start + event.duration * 60
end

--- Whether an event is still on: neither cancelled nor over.
function Event.live(event, at)
    return not event.cancelled and at < Event.finish(event)
end

function Event.validText(text, minimum, limit)
    return type(text) == "string"
        and #text <= limit
        and not text:find("%c")
        and not text:find("|[HhTtAaCcRr]")
        and #addon.trim(text) >= minimum
end

function Event.restrictedText(text)
    for word in addon.asciiLower(text):gmatch("[%w]+") do
        if restrictedWords[word] then
            return true
        end
    end
    return false
end

function Event.valid(event, at)
    return addon.isGUID(event.owner)
        and addon.isHex(event.id, 16)
        and Event.kinds[event.kind] ~= nil
        and Event.validText(event.title, 1, 70)
        and Event.validText(event.description, 0, 240)
        and Event.validText(event.location, 0, 70)
        and addon.isInteger(event.revision, 1, max)
        and addon.isInteger(event.created, 1, max)
        and addon.isInteger(event.changed, event.created, at + 120)
        and addon.isInteger(event.start, event.created, math.min(max, event.changed + Event.horizon))
        and addon.isInteger(event.duration, 1, Event.maxDuration)
        and Event.finish(event) <= max
        and Event.finish(event) >= at - Event.retention
        and addon.isInteger(event.cutoff, event.created, event.start)
        and addon.isInteger(event.minimum, 0, 255)
        and addon.isInteger(event.maximum, 0, 255)
        and (event.maximum == 0 or event.maximum >= event.minimum)
        and addon.isInteger(event.capacity, 1, 40)
        and addon.isInteger(event.tanks, 0, event.capacity)
        and addon.isInteger(event.healers, 0, event.capacity)
        and addon.isInteger(event.damage, 0, event.capacity)
        and (event.assistant == nil or (event.assistant ~= event.owner and addon.isGUID(event.assistant)))
        and (event.series == nil or addon.isHex(event.series, 16))
        and type(event.cancelled) == "boolean"
end

--- The next number of seats one step up or down, with at least `reserved`:
--- a raid only has the sizes of the game, unless its roles need others.
function Event.stepCapacity(kind, capacity, delta, reserved)
    local floor = math.max(1, reserved)
    if kind ~= "raid" then
        return math.min(40, math.max(floor, capacity + delta))
    end
    local best
    for _, size in ipairs(Event.raidSizes) do
        local beyond = delta > 0 and size > capacity or delta < 0 and size < capacity
        if
            beyond
            and size >= floor
            and (not best or math.abs(size - capacity) < math.abs(best - capacity))
        then
            best = size
        end
    end
    return best or capacity
end

--- Starts and signup deadlines of a recurring series, first occurrence
--- included. Every occurrence keeps the civil start time in Rome and the
--- civil lead of the signup deadline before its own start. Returns nil for
--- an unknown pattern, a count outside 1..maxRepeats or an unreachable date.
function Event.occurrences(start, cutoff, pattern, count)
    if
        not Date.recurs(pattern)
        or not addon.isInteger(count, 1, Event.maxRepeats)
        or not addon.isInteger(start, 0, max)
        or not addon.isInteger(cutoff, 0, start)
    then
        return nil
    end
    local lead = Date.toRome(start) - Date.toRome(cutoff)
    local rows = { { start = start, cutoff = cutoff } }
    for index = 1, count - 1 do
        local at = Date.recur(start, pattern, index)
        local limit = at and Date.fromRomeForward(Date.toRome(at) - lead, at)
        if not at or not limit or at > max then
            return nil
        end
        rows[#rows + 1] = { start = at, cutoff = math.min(at, limit) }
    end
    return rows
end

function Event.eligible(event, level)
    return (event.minimum == 0 and event.maximum == 0)
        or (
            addon.isInteger(level, 1, 255)
            and level >= event.minimum
            and (event.maximum == 0 or level <= event.maximum)
        )
end

function Event.newer(record, previous)
    if not previous or record.revision ~= previous.revision then
        return not previous or record.revision > previous.revision
    end
    local changed, before = record.changed or record.at, previous.changed or previous.at
    if changed ~= before then
        return changed > before
    end
    if record.actor ~= previous.actor then
        return record.actor > previous.actor
    end
    return false
end

--- The seats reserved for each role.
function Event.quotas(event)
    return { T = event.tanks, H = event.healers, D = event.damage }
end

--- The seats reserved for a role, all together.
function Event.reserved(event)
    return event.tanks + event.healers + event.damage
end

--- Whether it matters as what one comes: not at a party, unless its seats are
--- reserved by role.
function Event.asksRole(event)
    return event.kind ~= "social" or Event.reserved(event) > 0
end

--- The seats still free, given the ones taken (Calendar:seating): those
--- reserved for each role, then how many are open to every role.
function Event.freeSeats(event, seats)
    local free, left = {}, math.max(0, event.capacity - seats.seated)
    local quotas = Event.quotas(event)
    for _, role in ipairs(Event.roles) do
        free[role] = math.min(left, math.max(0, quotas[role] - seats.counts[role]))
        left = left - free[role]
    end
    return free, left
end

--- Whether the role quotas still reserve seats at `at`. Reservations hold
--- while signups are open and lapse once the signup deadline has passed.
function Event.reserving(event, at)
    return Event.reserved(event) > 0 and not (at and at > event.cutoff)
end

--- Seats the queue. Role quotas are seats reserved for that role until the
--- signup deadline: a member of another role cannot take one, while the
--- role itself may also use any unreserved seat. After the deadline unfilled
--- reserved seats are free for anyone in queue order; seats already taken
--- under the reservation stay. A quota of 0 reserves nothing. Every client
--- derives the lineup from the same data and its own server time, so clients
--- evaluating it around the deadline may briefly differ (owner, 2026-12-21).
function Event.lineup(event, responses, decisions, members, at)
    local rows, seatable = {}, {}
    for guid, response in pairs(responses) do
        local member = members[guid]
        if member then
            local decision = decisions[guid]
            local choice = decision and decision.response == response.revision and decision.choice
            local row = {
                guid = guid,
                status = response.status,
                role = response.role,
                at = response.at,
                promoted = choice == "P",
            }
            local eligible = Event.eligible(event, member.level)
                and response.at <= event.cutoff
                and response.at >= event.created
            if response.status ~= "N" and not eligible then
                row.status = "I"
            elseif choice == "W" and (response.status == "C" or response.status == "R") then
                row.status = "W"
            elseif response.status == "C" or (choice == "P" and response.status == "R") then
                row.status = "W"
                seatable[#seatable + 1] = row
            end
            rows[#rows + 1] = row
        end
    end
    table.sort(seatable, function(a, b)
        if a.promoted ~= b.promoted then
            return a.promoted
        end
        return a.at < b.at or (a.at == b.at and a.guid < b.guid)
    end)
    local seated, counts = 0, { T = 0, H = 0, D = 0 }
    local quotas = Event.quotas(event)
    -- Seats still reserved for roles other than `role`.
    local function heldFor(role)
        local held = 0
        for other, quota in pairs(quotas) do
            if other ~= role and counts[other] < quota then
                held = held + quota - counts[other]
            end
        end
        return held
    end
    for _, row in ipairs(seatable) do
        local role = row.role
        if
            seated < event.capacity
            and (counts[role] < quotas[role] or event.capacity - seated - 1 >= heldFor(role))
        then
            row.status = "C"
            seated, counts[role] = seated + 1, counts[role] + 1
        end
    end
    if not Event.reserving(event, at) then
        for _, row in ipairs(seatable) do
            if seated < event.capacity and row.status == "W" then
                row.status = "C"
                seated = seated + 1
            end
        end
    end
    local order = { C = 1, W = 2, R = 3, U = 4, N = 5, I = 6 }
    table.sort(rows, function(a, b)
        if a.status ~= b.status then
            return order[a.status] < order[b.status]
        end
        if a.at ~= b.at then
            return a.at < b.at
        end
        return a.guid < b.guid
    end)
    return rows, seated
end
