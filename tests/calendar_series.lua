-- The dates of the calendar and the events that repeat.
local addon, World, equal, test = ...
local Date, Event, Codec = addon.CalendarDate, addon.CalendarEvent, addon.CalendarWire
local calendar = assert(loadfile("tests/calendar_world.lua"))(addon, World, equal)
local draft, create, retitle, guild = calendar.draft, calendar.create, calendar.retitle, calendar.guild

test("calendar dates round trip in UTC at leap years, days, weeks, and year transitions", function()
    equal(Date.parse("29/02/2027 19:30"), nil)
    equal(Date.parse("29/02/2100 19:30"), nil)
    equal(Date.parse("21/03/2027 24:00"), nil)
    equal(Date.timestamp(1970, 1, 1, 0, 0), 0)
    equal(Date.timestamp(2000, 1, 1, 0, 0), 946684800)
    local at = assert(Date.parse("29/02/2028 19:30"))
    equal(Date.format(at), "29/02/2028 19:30")
    equal(Date.format(Date.week(at)), "28/02/2028 00:00")
    equal(Date.format(Date.month(Date.parse("31/12/2028 23:59"), 1)), "01/01/2029 00:00")
    equal(Date.format(at + 60 * 60 * 24 * 7), "07/03/2028 19:30")
end)

test("Rome calendar inputs, local midnight and weekly events respect daylight saving", function()
    equal(Date.format(Date.parseRome("29/03/2026 01:55")), "29/03/2026 00:55")
    equal(Date.parseRome("29/03/2026 02:30"), nil)
    equal(Date.format(Date.parseRome("29/03/2026 03:05")), "29/03/2026 01:05")
    equal(Date.format(Date.parseRome("25/10/2026 02:30")), "25/10/2026 00:30")
    local repeated = Date.parse("25/10/2026 01:30")
    equal(Date.parseRome(Date.formatRome(repeated), repeated), repeated)
    equal(Date.formatRome(Date.addRomeDays(Date.parseRome("22/03/2026 02:30"), 7)), "29/03/2026 03:30")
    local left = Date.parseRome("29/03/2026 00:00")
    local right = Date.parseRome("30/03/2026 00:00")
    equal(right - left, 23 * 3600)
    local springDefault = addon.DatePicker.upcoming(Date.parseRome("29/03/2026 01:55"))
    equal(Date.formatRome(springDefault), "29/03/2026 03:00")
    local late = Date.parseRome("31/12/2026 23:59") + 30
    equal(Date.formatRome(addon.DatePicker.upcoming(late)), "31/12/2026 23:59")

    local world = World.new()
    local core = world:connect(world:player("Owner", 1))
    world:step(2)
    local first = Date.parseRome("28/03/2027 20:00")
    local start = Date.addRomeDays(first, -7)
    create(core, { start = start, cutoff = start - 1800 }, 2)
    local pair = core.calendar:list(start, first + 1)
    equal(#pair, 2)
    equal(pair[2].record.current.start, first)
    equal(Date.formatRome(pair[2].record.current.cutoff), "28/03/2027 19:30")
end)

test("a refused weekly occurrence publishes no part of the series", function()
    local world = World.new()
    local owner = world:player("Owner", 1)
    local core = world:connect(owner)
    world:step(45)
    local accept, calls = core.calendar.acceptSnapshot, 0
    core.calendar.acceptSnapshot = function(self, ...)
        calls = calls + 1
        if calls == 3 then
            return false
        end
        return accept(self, ...)
    end
    local traffic = #world.traffic
    equal(core.calendar:save(draft(core), nil, 4), "calendarDenied")
    core.calendar.acceptSnapshot = accept
    equal(next(core.calendar:data() or {}), nil)
    world:step(4)
    for index = traffic + 1, #world.traffic do
        assert(world.traffic[index].prefix ~= Codec.prefix)
    end
end)

local function romeDates(rows)
    local dates = {}
    for index, row in ipairs(rows) do
        dates[index] = Date.formatRome(row.start)
    end
    return table.concat(dates, ", ")
end

test("daily, weekly and biweekly occurrences keep the Rome civil time across both clock changes", function()
    local spring = assert(Date.parseRome("28/03/2026 21:00"))
    local daily = assert(Event.occurrences(spring, spring, "daily", 3))
    equal(romeDates(daily), "28/03/2026 21:00, 29/03/2026 21:00, 30/03/2026 21:00")
    equal(daily[2].start - daily[1].start, 23 * 3600)
    local gap = assert(Date.parseRome("28/03/2026 02:30"))
    equal(
        romeDates(assert(Event.occurrences(gap, gap, "daily", 3))),
        "28/03/2026 02:30, 29/03/2026 03:30, 30/03/2026 02:30"
    )
    local autumn = assert(Date.parseRome("18/10/2026 20:00"))
    local weekly = assert(Event.occurrences(autumn, autumn, "weekly", 2))
    equal(romeDates(weekly), "18/10/2026 20:00, 25/10/2026 20:00")
    equal(weekly[2].start - weekly[1].start, 7 * Date.day + 3600)
    -- An ambiguous autumn time follows the first (summer) occurrence.
    local repeated =
        assert(Event.occurrences(Date.parseRome("24/10/2026 02:30"), autumn - Date.day * 7, "daily", 2))
    equal(repeated[2].start, Date.parse("25/10/2026 00:30"))
    local biweekly = assert(Date.parseRome("14/10/2026 21:00"))
    equal(
        romeDates(assert(Event.occurrences(biweekly, biweekly, "biweekly", 3))),
        "14/10/2026 21:00, 28/10/2026 21:00, 11/11/2026 21:00"
    )
end)

test("monthly occurrences repeat the weekday of the month and keep the last weekday at month end", function()
    local second = assert(Date.parseRome("10/03/2026 21:00"))
    equal(
        romeDates(assert(Event.occurrences(second, second, "monthly", 3))),
        "10/03/2026 21:00, 14/04/2026 21:00, 12/05/2026 21:00"
    )
    local autumn = assert(Date.parseRome("08/10/2026 21:00"))
    local rows = assert(Event.occurrences(autumn, autumn, "monthly", 3))
    equal(romeDates(rows), "08/10/2026 21:00, 12/11/2026 21:00, 10/12/2026 21:00")
    local last = assert(Date.parseRome("31/03/2026 20:30"))
    equal(
        romeDates(assert(Event.occurrences(last, last, "monthly", 4))),
        "31/03/2026 20:30, 28/04/2026 20:30, 26/05/2026 20:30, 30/06/2026 20:30"
    )
    local fifth = assert(Date.parseRome("29/01/2027 21:00"))
    equal(
        romeDates(assert(Event.occurrences(fifth, fifth, "monthly", 3))),
        "29/01/2027 21:00, 26/02/2027 21:00, 26/03/2027 21:00"
    )
    local fourth = assert(Date.parseRome("26/02/2027 21:00"))
    equal(Date.formatRome(Date.recur(fourth, "monthly", 3)), "28/05/2027 21:00")
    equal(Date.formatRome(Date.recur(Date.parseRome("15/12/2026 21:00"), "monthly", 1)), "19/01/2027 21:00")
end)

test("series signup deadlines keep their civil lead and invalid patterns or counts are refused", function()
    local start = assert(Date.parseRome("21/03/2027 20:00"))
    local cutoff = assert(Date.parseRome("20/03/2027 18:00"))
    local rows = assert(Event.occurrences(start, cutoff, "weekly", 2))
    equal(Date.formatRome(rows[2].cutoff), "27/03/2027 18:00")
    equal(Date.formatRome(rows[2].start), "28/03/2027 20:00")
    local gap = assert(Event.occurrences(start, Date.parseRome("21/03/2027 02:30"), "weekly", 2))
    equal(Date.formatRome(gap[2].cutoff), "28/03/2027 03:30")
    equal(Event.occurrences(start, cutoff, "yearly", 2), nil)
    equal(Event.occurrences(start, cutoff, "weekly", 9), nil)
    equal(Event.occurrences(start, start + 60, "weekly", 2), nil)
    equal(#assert(Event.occurrences(start, cutoff, "monthly", 1)), 1)
end)

test("a monthly series saves every occurrence in one series and refuses dates beyond the horizon", function()
    local world = World.new()
    local a = world:connect(world:player("Owner", 1))
    local b = world:connect(world:player("Viewer", 6))
    world:step(8)
    local start = assert(Date.parseRome("09/02/2027 21:00"))
    local status = a.calendar:save(draft(a, { start = start, cutoff = start - 3600 }), nil, 3, nil, "yearly")
    equal(status, "calendarInvalid")
    equal(
        a.calendar:save(draft(a, { start = start, cutoff = start }), nil, 8, nil, "monthly"),
        "calendarInvalid"
    )
    equal(next(a.calendar:data() or {}), nil)
    local key = create(a, { start = start, cutoff = start - 3600 }, 3, "monthly")
    world:step(10)
    local rows = b.calendar:list(start, start + 120 * Date.day)
    equal(#rows, 3)
    equal(Date.formatRome(rows[2].record.current.start), "09/03/2027 21:00")
    equal(Date.formatRome(rows[3].record.current.start), "13/04/2027 21:00")
    equal(Date.formatRome(rows[3].record.current.cutoff), "13/04/2027 20:00")
    for _, row in ipairs(rows) do
        equal(row.record.current.series, a.calendar:get(key).current.series)
    end
    local daily = create(a, {}, 4, "daily")
    local first = a.calendar:get(daily).current
    equal(#a.calendar:list(first.start, first.start + 4 * Date.day), 4)
end)

test("an organizer cancels this and the following occurrences of a series all at once", function()
    local world = World.new()
    local owner, assistant = world:player("Owner", 5), world:player("Assistant", 5)
    local outsider, leader = world:player("Outsider", 5), world:player("Leader", 1)
    local a, b, c = world:connect(owner), world:connect(assistant), world:connect(outsider)
    world:connect(leader)
    world:step(9)
    local key = create(a, { assistant = assistant.guid }, 4)
    world:step(12)
    local at = a.platform:serverTime()
    local all = a.calendar:list(at, at + 40 * Date.day)
    equal(#all, 4)
    local second = a.calendar:get(all[2].key)
    equal(#a.calendar:following(second, at), 3)
    equal(#a.calendar:following(a.calendar:get(key), at), 4)
    equal(c.calendar:cancelFollowing(c.calendar:get(all[2].key)), "calendarDenied")
    -- An edit stays on one occurrence and a later edit does not move it out of the series.
    equal(retitle(b, all[3].key, "Solo questa"), "calendarSaved")
    world:step(9)
    equal(a.calendar:get(all[4].key).current.title, "Spedizione di prova")
    equal(b.calendar:cancelFollowing(b.calendar:get(all[2].key)), "calendarSeriesCancelled")
    world:step(12)
    for _, core in ipairs({ a, b, c }) do
        equal(core.calendar:get(all[1].key).current.cancelled, false)
        for index = 2, 4 do
            equal(core.calendar:get(all[index].key).current.cancelled, true)
        end
    end
    equal(b.calendar:cancelFollowing(b.calendar:get(all[2].key)), "calendarDenied")
    local single = create(a)
    equal(a.calendar:cancelFollowing(a.calendar:get(single)), "calendarDenied")
    equal(a.calendar:cancelFollowing(a.calendar:get(key)), "calendarSeriesCancelled")
    equal(a.calendar:get(key).current.cancelled, true)
end)

test("cancelling the following occurrences is all or nothing and respects the outbox", function()
    local world = World.new()
    local core = world:connect(world:player("Organizer", 1))
    world:step(4)
    local key = create(core, {}, 3)
    world:step(6)
    local record = core.calendar:get(key)
    local outbox = core.calendar.transport.outbox
    local fillers = 0
    while outbox:canEnqueue(3) do
        fillers = fillers + 1
        assert(outbox:enqueue({ "fixture:" .. fillers }))
    end
    equal(core.calendar:cancelFollowing(record), "syncQueueFull")
    outbox.rows = {}
    local accept, calls = core.calendar.acceptSnapshot, 0
    core.calendar.acceptSnapshot = function(self, ...)
        calls = calls + 1
        if calls == 3 then
            return false
        end
        return accept(self, ...)
    end
    equal(core.calendar:cancelFollowing(record), "calendarDenied")
    core.calendar.acceptSnapshot = accept
    local at = core.platform:serverTime()
    for _, row in ipairs(core.calendar:list(at, at + 30 * Date.day)) do
        equal(row.record.current.cancelled, false)
        equal(row.record.current.revision, 1)
    end
end)

test("the series form previews the generated dates and names the monthly rule", function()
    local Form, L = addon.CalendarForm, addon.L
    local start = assert(Date.parseRome("09/02/2027 21:00"))
    local at = start - Date.day
    equal(Form.patternLabel("monthly", start), "Ogni mese, 2° martedì")
    equal(Form.patternLabel("monthly", Date.parseRome("30/03/2027 21:00")), "Ogni mese, ultimo martedì")
    equal(Form.patternLabel("monthly", Date.parseRome("14/02/2027 21:00")), "Ogni mese, 2ª domenica")
    equal(Form.patternLabel("monthly", Date.parseRome("30/05/2027 21:00")), "Ogni mese, ultima domenica")
    equal(Form.patternLabel("biweekly", start), L.calendarPatterns.biweekly)
    local function preview(first, pattern, count)
        local dates = {}
        for index, row in ipairs(Form.previewDates(first, first, pattern, count, at) or {}) do
            dates[index] = Date.formatRome(row.start)
        end
        return table.concat(dates, ", ")
    end
    equal(preview(start, "monthly", 3), "09/02/2027 21:00, 09/03/2027 21:00, 13/04/2027 21:00")
    equal(preview(start, "daily", 2), "09/02/2027 21:00, 10/02/2027 21:00")
    equal(preview(start, "monthly", 8), "")
    equal(preview(start, "weekly", nil), "")
    equal(preview(nil, "weekly", 2), "")
end)

test("a series that is gone is not reported as cancelled", function()
    local world, players = guild({ { "Owner", 1 } })
    local owner = world:connect(players[1])
    world:step(10)
    equal(owner.calendar:cancelFollowing(nil), "calendarDenied")
    local key = create(owner, nil, 3)
    equal(owner.calendar:cancelFollowing(owner.calendar:get(key)), "calendarSeriesCancelled")
end)
