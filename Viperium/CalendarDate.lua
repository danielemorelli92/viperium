local _, addon = ...
local Date = { day = 86400 }
addon.CalendarDate = Date

local lengths = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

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
    local days = day - 1
    for current = 1970, year - 1 do
        days = days + 337 + Date.days(current, 2)
    end
    for current = 1, month - 1 do
        days = days + Date.days(year, current)
    end
    local at = days * Date.day + hour * 3600 + minute * 60
    return at <= 4294967295 and at or nil
end

function Date.parts(at)
    local days, remainder = math.floor(at / Date.day), at % Date.day
    local weekday = (days + 3) % 7 + 1 -- Monday is 1, and the epoch was a Thursday.
    local year, month = 1970, 1
    while days >= 337 + Date.days(year, 2) do
        days, year = days - 337 - Date.days(year, 2), year + 1
    end
    while days >= Date.days(year, month) do
        days, month = days - Date.days(year, month), month + 1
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
