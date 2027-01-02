local _, addon = ...
-- An event in words, the same on every page: when it is and for how long, for
-- which levels, who is still missing and what the player answered.
local L, Date, Event = addon.L, addon.CalendarDate, addon.CalendarEvent
local Words = {}
addon.CalendarWords = Words

-- Nobody goes beyond this level.
local lastLevel = 60

local function counted(count, one, many)
    return count == 1 and one or many:format(count)
end

--- The same text with a capital, to start a sentence.
function Words.sentence(text)
    return (text:gsub("^%l", string.upper))
end

--- "1 Tank, 2 Healer e 3 DPS".
function Words.list(parts)
    local last = #parts
    if last < 2 then
        return parts[1] or ""
    end
    return table.concat(parts, ", ", 1, last - 1) .. L.calendarAnd .. parts[last]
end

-- When ---------------------------------------------------------------------

--- A day of the calendar (its midnight, as Date.toRome gives it): "sabato 23
--- gennaio".
function Words.date(civil)
    local _, month, day, _, _, weekday = Date.parts(civil)
    return L.calendarDate:format(L.calendarWeekdayNames[weekday], day, L.calendarMonths[month]:lower())
end

--- The day of a moment in Rome: "sabato 23 gennaio".
function Words.day(at)
    return Words.date(Date.toRome(at))
end

--- A day of the calendar where there is little room: "sab 23 gen", with the year
--- when it is not the one of `now`.
function Words.shortDate(civil, now)
    local year, month, day, _, _, weekday = Date.parts(civil)
    local text = ("%s %d %s"):format(
        L.calendarWeekdays[weekday]:lower(),
        day,
        L.calendarMonths[month]:sub(1, 3):lower()
    )
    if now and Date.parts(Date.toRome(now)) ~= year then
        text = text .. " " .. year
    end
    return text
end

--- The same for a moment in Rome.
function Words.shortDay(at, now)
    return Words.shortDate(Date.midnight(Date.toRome(at)), now)
end

--- Without the weekday, in a list of days gone by: "23 gen", with the year when
--- it is not the one of `now`.
function Words.dayMonth(at, now)
    local year, month, day = Date.parts(Date.toRome(at))
    local text = ("%d %s"):format(day, L.calendarMonths[month]:sub(1, 3):lower())
    if now and Date.parts(Date.toRome(now)) ~= year then
        text = text .. " " .. year
    end
    return text
end

-- "il 4", "l’8".
local function theDay(day)
    return (L.calendarElided[day] and L.calendarThe[2] or L.calendarThe[1]) .. day
end

--- When something happened that is known only to lie between two moments: "il 4
--- gen", "tra il 2 e il 4 gen", "tra il 30 dic e il 2 gen".
function Words.between(from, to, now)
    local first, last = Words.dayMonth(from, now), Words.dayMonth(to, now)
    local day, rest = last:match("^(%d+)(.*)$")
    local finish = theDay(tonumber(day)) .. rest
    if first == last then
        return finish
    end
    local start, other = first:match("^(%d+)(.*)$")
    return L.calendarBetween:format(theDay(tonumber(start)) .. (other ~= rest and other or ""), finish)
end

--- "21:02".
function Words.hour(at)
    local _, _, _, hour, minute = Date.parts(Date.toRome(at))
    return ("%02d:%02d"):format(hour, minute)
end

--- "sabato 23 gennaio, 21:02".
function Words.moment(at)
    return L.calendarMoment:format(Words.day(at), Words.hour(at))
end

--- The same where there is little room, given today: "oggi 21:02", "ieri
--- 21:02", "sab 23 gen 21:02". Without today, for a text that is kept, the day
--- is never "oggi".
function Words.shortMoment(at, now)
    local away = now and (Date.midnight(Date.toRome(at)) - Date.midnight(Date.toRome(now))) / Date.day
    return (away and L.calendarAway[away] or Words.shortDay(at, now)) .. " " .. Words.hour(at)
end

--- The shortest way to say a moment of the next days: "oggi 20:45", "sab 20:45",
--- and from a week on "23 gen 20:45".
function Words.nearMoment(at, now)
    local day = Date.midnight(Date.toRome(at))
    local away = (day - Date.midnight(Date.toRome(now))) / Date.day
    local _, _, _, _, _, weekday = Date.parts(day)
    local name = L.calendarAway[away]
        or away > 0 and away < 7 and L.calendarWeekdays[weekday]:lower()
        or Words.dayMonth(at, now)
    return name .. " " .. Words.hour(at)
end

--- How far the day of `start` is from today: "oggi", "domani", "tra 8 giorni".
--- Nil for a day gone by.
function Words.away(start, at)
    local days = (Date.midnight(Date.toRome(start)) - Date.midnight(Date.toRome(at))) / Date.day
    if days >= 0 then
        return L.calendarAway[days] or L.calendarAwayDays:format(days)
    end
end

--- "2 ore", "1 ora e 30 minuti", "45 minuti".
function Words.lasting(minutes)
    local hours, rest, parts = math.floor(minutes / 60), minutes % 60, {}
    if hours > 0 then
        parts[1] = counted(hours, L.calendarHour, L.calendarHours)
    end
    if rest > 0 then
        parts[#parts + 1] = counted(rest, L.calendarMinute, L.calendarMinutes)
    end
    return Words.list(parts)
end

-- Who ----------------------------------------------------------------------

--- The levels an event asks for: "dal 58 in su", "fino al 40", "dal 50 al 60".
--- Nil when everybody may come.
function Words.levels(event)
    local low, high = event.minimum, event.maximum
    if low <= 1 and (high == 0 or high >= lastLevel) then
        return nil
    elseif low >= lastLevel or low == high then
        return L.calendarLevelOnly:format(low)
    elseif high == 0 or high >= lastLevel then
        return L.calendarLevelFrom:format(low)
    elseif low <= 1 then
        return L.calendarLevelTo:format(high)
    end
    return L.calendarLevelBetween:format(low, high)
end

--- The people that these places wait for (a number for each role): "1 Tank e 2
--- Healer", and how many they are.
function Words.people(places)
    local parts, total = {}, 0
    for _, role in ipairs(Event.roles) do
        local count = places[role] or 0
        if count > 0 then
            parts[#parts + 1] = counted(count, L.calendarPerson[role], L.calendarPeople[role])
            total = total + count
        end
    end
    return Words.list(parts), total
end

--- "Mancano 1 Tank e 2 Healer", given the seats taken (Calendar:seating).
--- Nil when no seat waits for a role.
function Words.missing(event, seats, at)
    if event.cancelled or not Event.reserving(event, at) then
        return nil
    end
    local people, total = Words.people((Event.freeSeats(event, seats)))
    if total > 0 then
        return (total == 1 and L.calendarMissingOne or L.calendarMissing):format(people)
    end
end

--- What the player answered, from the place in the lineup (`mine` of
--- Calendar:seating): "Ci sei, come Tank", "In lista d’attesa", "Forse".
--- `short` for a small button: "Ci sei, Tank".
function Words.answer(event, mine, role, short)
    if mine == "C" and role and Event.asksRole(event) then
        return (short and L.calendarInShort or L.calendarIn):format(L.calendarRoles[role])
    end
    return mine and L.calendarOwn[mine]
end
