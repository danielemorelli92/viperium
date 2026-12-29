local _, addon = ...
-- Dates without the clock of the PC: seconds of UTC, the civil time of Rome
-- with its two changes in a year, and the dates of a series.
local Date = { day = 86400 }
addon.CalendarDate = Date

local lengths = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

-- The days from the epoch to the first of January of each year.
local starts = {}

local function beforeYear(year)
    local days = starts[year]
    if not days then
        local previous = year - 1
        local leaps = math.floor(previous / 4) - math.floor(previous / 100) + math.floor(previous / 400)
        days = 365 * (year - 1970) + leaps - 477
        starts[year] = days
    end
    return days
end

function Date.days(year, month)
    if month == 2 and year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0) then
        return 29
    end
    return lengths[month]
end

function Date.timestamp(year, month, day, hour, minute)
    if
        not addon.isInteger(year, 1970, 2106)
        or not addon.isInteger(month, 1, 12)
        or not addon.isInteger(day, 1, Date.days(year, month))
        or not addon.isInteger(hour, 0, 23)
        or not addon.isInteger(minute, 0, 59)
    then
        return nil
    end
    local days = beforeYear(year) + day - 1
    for current = 1, month - 1 do
        days = days + Date.days(year, current)
    end
    local at = days * Date.day + hour * 3600 + minute * 60
    return at <= 4294967295 and at or nil
end

function Date.parts(at)
    local days, remainder = math.floor(at / Date.day), at % Date.day
    local weekday = (days + 3) % 7 + 1 -- Monday is 1, and the epoch was a Thursday.
    local year, month = math.floor(days / 365.2425) + 1970, 1
    if days < beforeYear(year) then
        year = year - 1
    elseif days >= beforeYear(year + 1) then
        year = year + 1
    end
    days = days - beforeYear(year)
    local length = Date.days(year, month)
    while days >= length do
        days, month = days - length, month + 1
        length = Date.days(year, month)
    end
    return year, month, days + 1, math.floor(remainder / 3600), math.floor(remainder / 60) % 60, weekday
end

function Date.parse(text)
    local day, month, year, hour, minute = text:match("^%s*(%d%d)/(%d%d)/(%d%d%d%d)%s+(%d%d):(%d%d)%s*$")
    return Date.timestamp(tonumber(year), tonumber(month), tonumber(day), tonumber(hour), tonumber(minute))
end

function Date.format(at)
    local year, month, day, hour, minute = Date.parts(at)
    return ("%02d/%02d/%04d %02d:%02d"):format(day, month, year, hour, minute)
end

function Date.midnight(at)
    return at - at % Date.day
end

function Date.week(at)
    local _, _, _, _, _, weekday = Date.parts(at)
    return Date.midnight(at) - (weekday - 1) * Date.day
end

function Date.month(at, offset)
    local year, month = Date.parts(at)
    local relative = month - 1 + offset
    return Date.timestamp(year + math.floor(relative / 12), relative % 12 + 1, 1, 0, 0)
end

-- Rome follows the current EU rule: the last Sundays of March and October,
-- both at 01:00 UTC. Keep these conversions at the UI and recurrence boundary.
-- The year asked last answers at once: nearly every date of a page is in it.
local transitions, season = {}, nil

local function seasonOf(year)
    local function lastSunday(month)
        local last = Date.timestamp(year, month, 31, 1, 0)
        if not last then
            return math.huge
        end
        local _, _, _, _, _, weekday = Date.parts(last)
        return last - weekday % 7 * Date.day
    end
    return {
        first = beforeYear(year) * Date.day,
        last = beforeYear(year + 1) * Date.day,
        start = lastSunday(3),
        finish = lastSunday(10),
    }
end

local function romeOffset(at)
    if not season or at < season.first or at >= season.last then
        local year = Date.parts(at)
        season = transitions[year] or seasonOf(year)
        transitions[year] = season
    end
    return at >= season.start and at < season.finish and 7200 or 3600
end

function Date.toRome(at)
    return at + romeOffset(at)
end

function Date.fromRome(civil, reference)
    local summer, winter = civil - 7200, civil - 3600
    local hasSummer = romeOffset(summer) == 7200
    local hasWinter = romeOffset(winter) == 3600
    if hasWinter and (not hasSummer or (reference and romeOffset(reference) == 3600)) then
        return winter
    end
    return hasSummer and summer or nil
end

function Date.parseRome(text, reference)
    local civil = Date.parse(text)
    local utc = civil and Date.fromRome(civil, reference)
    return utc and utc >= 0 and utc or nil
end

function Date.formatRome(at)
    return Date.format(Date.toRome(at))
end

--- How long ago, in words within the hour, else the hour in Rome.
function Date.ago(at, now)
    local minutes = math.max(0, math.floor((now - at) / 60))
    if minutes < 1 then
        return addon.L.noticeNow
    elseif minutes < 60 then
        return addon.L.noticeMinutesAgo:format(minutes)
    end
    local _, _, _, hour, minute = Date.parts(Date.toRome(at))
    return ("%d:%02d"):format(hour, minute)
end

-- A civil time in the spring clock gap moves forward by one hour. An
-- ambiguous autumn time follows the offset of the reference instant.
function Date.fromRomeForward(civil, reference)
    return Date.fromRome(civil, reference) or Date.fromRome(civil + 3600, reference)
end

function Date.addRomeDays(at, days)
    return Date.fromRomeForward(Date.toRome(at) + days * Date.day, at)
end

--- The weekday (Monday is 1) and its ordinal in the civil month: 1 to 4, or
--- 5 for a date from the 29th, which is always the last such weekday.
function Date.weekdayOrdinal(civil)
    local _, _, day, _, _, weekday = Date.parts(civil)
    return weekday, day >= 29 and 5 or math.ceil(day / 7)
end

--- The same weekday of the month (first to fourth, or last) `months` later at
--- the same Rome civil time.
function Date.addRomeMonths(at, months)
    local civil = Date.toRome(at)
    local year, month, _, hour, minute = Date.parts(civil)
    local weekday, ordinal = Date.weekdayOrdinal(civil)
    local relative = month - 1 + months
    year, month = year + math.floor(relative / 12), relative % 12 + 1
    local first = Date.timestamp(year, month, 1, 0, 0)
    if not first then
        return nil
    end
    local _, _, _, _, _, firstWeekday = Date.parts(first)
    local day = 1 + (weekday - firstWeekday) % 7 + 7 * (ordinal - 1)
    if day > Date.days(year, month) then
        day = day - 7
    end
    local target = Date.timestamp(year, month, day, hour, minute)
    return target and Date.fromRomeForward(target, at)
end

local stride = { daily = 1, weekly = 7, biweekly = 14 }

function Date.recurs(pattern)
    return stride[pattern] ~= nil or pattern == "monthly"
end

--- The `index`-th occurrence (0 is `at` itself) of a recurrence pattern.
function Date.recur(at, pattern, index)
    if pattern == "monthly" then
        return Date.addRomeMonths(at, index)
    end
    return stride[pattern] and Date.addRomeDays(at, stride[pattern] * index)
end
