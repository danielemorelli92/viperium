-- An event in words, and the seats it still has (CalendarWords, CalendarEvent).
local addon, _, equal, test = ...
local Date, Event, Words = addon.CalendarDate, addon.CalendarEvent, addon.CalendarWords

local function moment(year, month, day, hour, minute)
    return Date.fromRome(Date.timestamp(year, month, day, hour, minute))
end

local function event(changes)
    local row = {
        kind = "raid",
        capacity = 10,
        tanks = 2,
        healers = 3,
        damage = 5,
        minimum = 0,
        maximum = 0,
        start = 7200,
        cutoff = 3600,
        duration = 60,
        cancelled = false,
    }
    for key, value in pairs(changes or {}) do
        row[key] = value
    end
    return row
end

local function seats(tanks, healers, damage)
    return { counts = { T = tanks, H = healers, D = damage }, seated = tanks + healers + damage }
end

test("a date reads as people say it", function()
    local at = moment(2027, 1, 23, 21, 2)
    equal(Words.moment(at), "sabato 23 gennaio, 21:02")
    equal(Words.sentence(Words.day(at)), "Sabato 23 gennaio")
    equal(Words.shortDay(at) .. " " .. Words.hour(at), "sab 23 gen 21:02")
    equal(Words.hour(moment(2027, 7, 4, 9, 5)), "09:05")
    equal(Words.dayMonth(at), "23 gen")
    -- The year is said when it is another one.
    equal(Words.shortDate(Date.toRome(at), at), "sab 23 gen")
    equal(Words.shortDate(Date.toRome(at), moment(2026, 12, 29, 20, 0)), "sab 23 gen 2027")
end)

test("a moment with little room says yesterday, today or its day", function()
    local now = moment(2027, 1, 23, 21, 2)
    for _, case in ipairs({
        { moment(2027, 1, 22, 23, 59), "ieri 23:59" },
        { moment(2027, 1, 23, 0, 0), "oggi 00:00" },
        { moment(2027, 1, 24, 9, 5), "domani 09:05" },
        { moment(2027, 1, 21, 21, 2), "gio 21 gen 21:02" },
        { moment(2026, 7, 4, 0, 30), "sab 4 lug 2026 00:30" },
    }) do
        equal(Words.shortMoment(case[1], now), case[2])
    end
    -- A text that is kept never says "oggi": tomorrow it would be wrong.
    equal(Words.shortMoment(now), "sab 23 gen 21:02")
    equal(Words.dayMonth(moment(2026, 7, 4, 0, 30), now), "4 lug 2026")
end)

test("the distance of an event counts the days, not the hours", function()
    local at = moment(2027, 1, 23, 23, 50)
    for _, case in ipairs({
        { moment(2027, 1, 23, 23, 55), "oggi" },
        { moment(2027, 1, 24, 0, 10), "domani" },
        { moment(2027, 1, 31, 21, 0), "tra 8 giorni" },
        { moment(2027, 1, 22, 21, 0), nil },
    }) do
        equal(Words.away(case[1], at), case[2])
    end
    -- The night when the clock moves is still one day.
    equal(Words.away(moment(2027, 3, 28, 12, 0), moment(2027, 3, 27, 12, 0)), "domani")
end)

test("a duration has hours and minutes", function()
    for minutes, text in pairs({
        [1] = "1 minuto",
        [45] = "45 minuti",
        [60] = "1 ora",
        [90] = "1 ora e 30 minuti",
        [120] = "2 ore",
        [181] = "3 ore e 1 minuto",
    }) do
        equal(Words.lasting(minutes), text)
    end
end)

test("the levels of an event read as a sentence, and say nothing when all may come", function()
    for _, case in ipairs({
        { 0, 0, nil },
        { 1, 60, nil },
        { 58, 0, "dal 58 in su" },
        { 50, 60, "dal 50 in su" },
        { 0, 40, "fino al 40" },
        { 30, 40, "dal 30 al 40" },
        { 40, 40, "solo 40" },
        { 60, 0, "solo 60" },
    }) do
        equal(Words.levels(event({ minimum = case[1], maximum = case[2] })), case[3])
    end
end)

test("who is missing is counted by role while the seats are reserved", function()
    local raid = event()
    equal(Words.missing(raid, seats(1, 1, 5), 0), "Mancano 1 Tank e 2 Healer")
    equal(Words.missing(raid, seats(2, 2, 5), 0), "Manca 1 Healer")
    equal(Words.missing(raid, seats(0, 0, 0), 0), "Mancano 2 Tank, 3 Healer e 5 DPS")
    equal(Words.missing(raid, seats(2, 3, 5), 0), nil)
    -- After the deadline the seats go to who is waiting.
    equal(Words.missing(raid, seats(1, 1, 5), 3601), nil)
    equal(Words.missing(event({ cancelled = true }), seats(1, 1, 5), 0), nil)
    equal(Words.missing(event({ tanks = 0, healers = 0, damage = 0 }), seats(0, 0, 0), 0), nil)
end)

test("the free seats are those of the roles, then the ones open to all", function()
    local function free(row, taken)
        local places, open = Event.freeSeats(row, taken)
        return ("%d %d %d %d"):format(places.T, places.H, places.D, open)
    end
    equal(free(event(), seats(1, 1, 5)), "1 2 0 0")
    equal(free(event({ damage = 3 }), seats(1, 1, 4)), "1 2 0 1")
    equal(free(event({ tanks = 0, healers = 0, damage = 0 }), seats(1, 0, 3)), "0 0 0 6")
    -- Who was waiting took them once the deadline had passed.
    equal(free(event(), seats(1, 1, 8)), "0 0 0 0")
    equal(free(event(), seats(1, 1, 7)), "1 0 0 0")
end)

test("the answer of the player says the role only where it matters", function()
    local raid, party = event(), event({ kind = "social", tanks = 0, healers = 0, damage = 0 })
    equal(Words.answer(raid, "C", "H"), "Ci sei, come Healer")
    equal(Words.answer(raid, "C", "H", true), "Ci sei, Healer")
    equal(Words.answer(raid, "W", "H"), "In lista d’attesa")
    equal(Words.answer(raid, "N", "H"), "Non vieni")
    equal(Words.answer(raid, nil, nil), nil)
    equal(Words.answer(party, "C", "D"), "Ci sei")
    equal(Event.asksRole(event({ kind = "social" })), true)
end)

test("a day known only to lie between two is said as such", function()
    local day = 86400
    local at = addon.CalendarDate.fromRome(addon.CalendarDate.timestamp(2027, 1, 2, 12, 0))
    equal(Words.between(at, at + 3600, at), "il 2 gen")
    equal(Words.between(at, at + 2 * day, at), "tra il 2 e il 4 gen")
    equal(Words.between(at - day, at + 6 * day, at), "tra l’1 e l’8 gen")
    equal(Words.between(at - 3 * day, at, at), "tra il 30 dic 2026 e il 2 gen")
end)
