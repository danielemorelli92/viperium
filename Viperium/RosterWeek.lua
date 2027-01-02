local _, addon = ...
-- When a member can raid. Each one says it once, for every roster: the usual
-- evenings, the days that differ this week and the hours. From what everybody said,
-- the evenings when most of a roster is there. Nothing of it reads the game.
local Date = addon.CalendarDate
local Week = {
    -- The days shown and asked, from today.
    days = 7,
    -- Hours are half hours from midnight; one after midnight goes on counting.
    half = 1800,
    from = 42,
    till = 48,
    earliest = 16,
    latest = 46,
    last = 54,
}
addon.RosterWeek = Week
Week.roles = { "T", "H", "D" }

--- The day of a moment in Rome, as a number that grows by one each day.
function Week.today(at)
    return Date.midnight(Date.toRome(at)) / Date.day
end

--- The weekday of a day (Monday is 1).
function Week.weekday(day)
    return (select(6, Date.parts(day * Date.day)))
end

--- The moment of a half hour of a day.
function Week.moment(day, half, at)
    return Date.fromRomeForward(day * Date.day + half * Week.half, at)
end

--- "21", "21:30", "24", "1:30".
function Week.hour(half)
    local hour, rest = math.floor(half / 2), half % 2
    if hour > 24 or hour == 24 and rest == 1 then
        hour = hour - 24
    end
    return rest == 1 and hour .. ":30" or tostring(hour)
end

-- One member ------------------------------------------------------------------------

--- What nobody has said yet.
function Week.new()
    return { usual = 0, from = Week.from, till = Week.till, sure = 0, days = {} }
end

local function bitOf(day)
    return 2 ^ (Week.weekday(day) - 1)
end

local function isUsual(week, day)
    return math.floor(week.usual / bitOf(day)) % 2 == 1
end

local function setUsual(week, day, free)
    if isUsual(week, day) ~= free then
        week.usual = week.usual + (free and 1 or -1) * bitOf(day)
    end
end

--- Whether a member is free on a day, then from and till when:
---   can     said for this day
---   usual   one of the usual evenings
---   no      cannot
---   unsaid  never said anything about it: it is not a no
function Week.read(week, day)
    local own = week.days[day]
    if own then
        return own.free and "can" or "no", own.from or week.from, own.till or week.till
    end
    local free = isUsual(week, day)
    local state = free and "usual" or "no"
    if day <= week.sure then
        state = free and "can" or "no"
    elseif week.usual == 0 then
        state = "unsaid"
    end
    return state, week.from, week.till
end

function Week.free(week, day)
    local state = Week.read(week, day)
    return state == "can" or state == "usual"
end

--- Until the first confirmation the clicks choose the usual evenings.
function Week.choosing(week)
    return week.sure == 0
end

--- Whether the evenings of these days still wait for a word of the member.
function Week.waits(week, today)
    return week.sure < today
end

--- Whether these days differ from the usual ones.
function Week.differs(week, today)
    for day = today, today + Week.days - 1 do
        local own = week.days[day]
        if own and (own.free ~= isUsual(week, day) or own.from) then
            return true
        end
    end
    return false
end

-- The days gone by say nothing any more.
function Week.forget(week, today)
    for day in pairs(week.days) do
        if day < today then
            week.days[day] = nil
        end
    end
end

--- A click on a day: for that day only, or as a usual one before the first
--- confirmation.
function Week.toggle(week, day)
    local free = not Week.free(week, day)
    if Week.choosing(week) then
        setUsual(week, day, free)
        return
    end
    week.days[day] = { free = free }
    if day <= week.sure and free == isUsual(week, day) then
        week.days[day] = nil
    end
end

function Week.confirm(week, today)
    week.sure = today + Week.days - 1
end

--- The evenings of these seven days become the usual ones.
function Week.always(week, today)
    for day = today, today + Week.days - 1 do
        setUsual(week, day, Week.free(week, day))
        local own = week.days[day]
        if own and own.from then
            own.free = true
        else
            week.days[day] = nil
        end
    end
    Week.confirm(week, today)
end

function Week.validHours(from, till)
    return addon.isInteger(from, Week.earliest, Week.latest) and addon.isInteger(till, from + 1, Week.last)
end

--- The hours of every evening or, with a day, of that one alone.
function Week.hours(week, from, till, day)
    if not Week.validHours(from, till) then
        return false
    elseif not day then
        week.from, week.till = from, till
    elseif from == week.from and till == week.till then
        week.days[day] = { free = true }
    else
        week.days[day] = { free = true, from = from, till = till }
    end
    return true
end

-- A roster ---------------------------------------------------------------------------

-- Gives every member one role: first who has only one, then the others where the
-- largest part of the seats is still free, so that the two Tanks come before the
-- sixth DPS.
function Week.seat(people, seats)
    local counts = { T = 0, H = 0, D = 0 }
    local function free(role)
        return seats[role] > 0 and math.max(0, seats[role] - counts[role]) / seats[role] or 0
    end
    for size = 1, 3 do
        for _, row in ipairs(people) do
            if #row.roles == size then
                local best = row.roles:sub(1, 1)
                for index = 2, size do
                    local role = row.roles:sub(index, index)
                    if free(role) > free(best) then
                        best = role
                    end
                end
                counts[best] = counts[best] + 1
            end
        end
    end
    return counts
end

-- How a member stands for an evening that starts at `start`.
local function standing(row, day, start, length, taken)
    local state, from, till = Week.read(row.week, day)
    if state == "no" or state == "unsaid" then
        return { state = state }
    end
    local other = taken and taken(row.guid, day, start, length)
    if other then
        return { state = other.state or "busy", name = other.name, til = other.til }
    elseif from > start then
        return { state = "from", hour = from }
    elseif till < start + length then
        return { state = "until", hour = till }
    end
    return { state = state }
end

--- An evening of a roster. `people` are its members ({ guid, roles, ready, week });
--- `length` is how long it lasts in half hours; `taken(guid, day, start, length)` says
--- what else a member does then. Who cannot be there all the time does not count.
--- { day, start, total, usual, counts, lacks, states, worth }: the start is the one
--- that fills most seats, the earliest when they are equal. With `now` only one still to
--- come: nil when the evening has none left.
function Week.evening(people, seats, day, length, taken, now)
    local starts, seen = {}, {}
    local function add(start)
        seen[start] = true
        if not now or Week.moment(day, start, now) > now then
            starts[#starts + 1] = start
        end
    end
    for _, row in ipairs(people) do
        local state, from = Week.read(row.week, day)
        if row.ready and (state == "can" or state == "usual") and not seen[from] then
            add(from)
        end
    end
    if not next(seen) then
        add(Week.from)
    end
    table.sort(starts)
    local best
    for _, start in ipairs(starts) do
        local evening = { day = day, start = start, total = 0, usual = 0, lacks = {}, states = {} }
        local here, filled = {}, 0
        for _, row in ipairs(people) do
            local found = standing(row, day, start, length, taken)
            evening.states[row.guid] = found
            if row.ready and (found.state == "can" or found.state == "usual") then
                here[#here + 1] = row
                evening.usual = evening.usual + (found.state == "usual" and 1 or 0)
            end
        end
        evening.total, evening.counts = #here, Week.seat(here, seats)
        for _, role in ipairs(Week.roles) do
            evening.lacks[role] = math.max(0, seats[role] - evening.counts[role])
            filled = filled + math.min(seats[role], evening.counts[role])
        end
        evening.worth = filled * 1000 + #here
        if not best or evening.worth > best.worth then
            best = evening
        end
    end
    return best
end

--- The seven evenings from `today`, by day, and the best ones, at most three: where
--- most seats are taken, then where more people are, then the nearest. None when
--- nobody can; with `now` the one of today is there until it can begin.
function Week.evenings(people, seats, today, length, taken, now)
    local byDay, best = {}, {}
    for day = today, today + Week.days - 1 do
        local evening = Week.evening(people, seats, day, length, taken, now)
        byDay[day] = evening
        if evening and evening.total > 0 then
            best[#best + 1] = evening
        end
    end
    table.sort(best, function(a, b)
        if a.worth ~= b.worth then
            return a.worth > b.worth
        end
        return a.day < b.day
    end)
    return byDay, { best[1], best[2], best[3] }
end
