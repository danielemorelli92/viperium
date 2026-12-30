local _, addon = ...
-- The game's own calendar: the events of its days, read only.
local Native = {}
addon.CalendarNative = Native

function Native.open(platform)
    local api = platform.api.C_Calendar
    if
        not api
        or type(api.OpenCalendar) ~= "function"
        or type(api.GetMonthInfo) ~= "function"
        or type(api.GetDayEvent) ~= "function"
        or type(api.GetNumDayEvents) ~= "function"
    then
        return false
    end
    return pcall(api.OpenCalendar)
end

function Native.day(platform, civil)
    local api = platform.api.C_Calendar
    if api and platform:read(api.IsActionPending) == true then
        return nil, false, true
    end
    local current = api and platform:read(api.GetMonthInfo, 0)
    if type(current) ~= "table" then
        return nil
    end
    local month, year = platform:plain(current.month), platform:plain(current.year)
    if not addon.isInteger(month, 1, 12) or not addon.isInteger(year, 1970, 2106) then
        return nil
    end
    local wantedYear, wantedMonth, day = addon.CalendarDate.parts(civil)
    local offset = (wantedYear - year) * 12 + wantedMonth - month
    if not addon.isInteger(offset, -12, 12) then
        return nil
    end
    local count = platform:read(api.GetNumDayEvents, offset, day)
    if not addon.isInteger(count, 0, 1000) then
        return nil
    end
    local rows = {}
    for index = 1, math.min(count, 40) do
        local row = platform:read(api.GetDayEvent, offset, day, index)
        if type(row) == "table" then
            local name, clock = platform:plain(row.title), platform:plain(row.startTime)
            if addon.Profile.validText(name, 180) and type(clock) == "table" then
                local hour, minute = platform:plain(clock.hour), platform:plain(clock.minute)
                if addon.isInteger(hour, 0, 23) and addon.isInteger(minute, 0, 59) then
                    rows[#rows + 1] = { title = name, hour = hour, minute = minute }
                end
            end
        end
    end
    if count > 0 and #rows == 0 then
        return nil
    end
    return rows, #rows < count
end
