-- What the calendar tells the player: reminders, changes, seats, events that are gone.
local addon, World, equal, test = ...
local Date = addon.CalendarDate
local calendar = assert(loadfile("tests/calendar_world.lua"))(addon, World, equal)
local draft, create, retitle, noticeCount, guild =
    calendar.draft, calendar.create, calendar.retitle, calendar.noticeCount, calendar.guild

test("calendar reminders only reach enrolled characters at the configured delivered thresholds", function()
    local world = World.new()
    local owner = world:player("Owner", 1)
    local joiner = world:player("Joiner", 6)
    local spectator = world:player("Spectator", 6)
    local a, b, c = world:connect(owner), world:connect(joiner), world:connect(spectator)
    world:step(8)
    local start = a.platform:serverTime() + Date.day + 1800
    local key = create(a, { start = start, cutoff = start - 60 })
    world:step(8)
    b.calendar:cycleReminders()
    equal(b.calendar:reminderMode(), "center")
    equal(b.calendar:respond(b.calendar:get(key), "U", "D"), "calendarResponseSaved")
    local function advance(left)
        world.now = world.now + start - a.platform:serverTime() - left
        world:step(12)
    end
    advance(86400)
    equal(noticeCount(b, "noticeCalendarDay"), 1)
    equal(noticeCount(c, "noticeCalendarDay"), 0)
    local saved = b.db
    b = world:connect(joiner, saved)
    world:step(12)
    equal(noticeCount(b, "noticeCalendarDay"), 1)
    advance(3600)
    equal(noticeCount(b, "noticeCalendar60"), 1)
    advance(900)
    equal(noticeCount(b, "noticeCalendar15"), 1)
    equal(a.calendar:cancel(a.calendar:get(key)), "calendarCancelled")
    world:step(8)
    equal(noticeCount(b, "noticeCalendarChanged"), 1)
    equal(noticeCount(c, "noticeCalendarChanged"), 0)
end)

test("a cancellation reaches enrolled members and the organizer per their notice preference", function()
    local world = World.new()
    local owner = world:player("Owner", 1)
    local moderator = world:player("Moderator", 2)
    local quiet = world:player("Quiet", 6)
    local loud = world:player("Loud", 6)
    local a, m = world:connect(owner), world:connect(moderator)
    local q, l = world:connect(quiet), world:connect(loud)
    world:step(8)
    local toasts = {}
    for _, core in ipairs({ a, m, q, l }) do
        toasts[core] = {}
        core.toast = function(key)
            local list = toasts[core]
            list[#list + 1] = key
        end
    end
    -- Calendar notices OFF for one member (category preference), ON (default
    -- popup) for the other.
    addon.Notifications.preferences(q.settings, true).calendar = "off"
    local start = a.platform:serverTime() + Date.day + 1800
    local key = create(a, { start = start, cutoff = start - 60 })
    world:step(8)
    for _, core in ipairs({ a, q, l }) do
        equal(core.calendar:respond(core.calendar:get(key), "C", "D"), "calendarResponseSaved")
    end
    world:step(8)
    -- Member side: the organizer cancels.
    equal(a.calendar:cancel(a.calendar:get(key)), "calendarCancelled")
    world:step(8)
    assert(q.calendar:get(key).current.cancelled and l.calendar:get(key).current.cancelled)
    equal(noticeCount(q, "noticeCalendarChanged"), 0)
    equal(#toasts[q], 0)
    equal(noticeCount(l, "noticeCalendarChanged"), 1)
    equal(toasts[l][1], "noticeCalendarChanged")
    equal(#toasts[l], 1)
    -- The organizer is not told about their own cancellation.
    equal(noticeCount(a, "noticeCalendarChanged"), 0)
    equal(#toasts[a], 0)

    -- Organizer side: an officer cancels the organizer's next event.
    local second = create(a, { start = start + 3600, cutoff = start + 3500, title = "Seconda serata" })
    world:step(8)
    equal(a.calendar:respond(a.calendar:get(second), "C", "D"), "calendarResponseSaved")
    world:step(8)
    equal(m.calendar:cancel(m.calendar:get(second)), "calendarCancelled")
    world:step(8)
    assert(a.calendar:get(second).current.cancelled)
    equal(noticeCount(a, "noticeCalendarChanged"), 1)
    equal(toasts[a][1], "noticeCalendarChanged")
    -- With the organizer's calendar notices OFF, a later cancellation is silent.
    addon.Notifications.preferences(a.settings, true).calendar = "off"
    local third = create(a, { start = start + 7200, cutoff = start + 7100, title = "Terza serata" })
    world:step(8)
    equal(a.calendar:respond(a.calendar:get(third), "C", "D"), "calendarResponseSaved")
    world:step(8)
    equal(m.calendar:cancel(m.calendar:get(third)), "calendarCancelled")
    world:step(8)
    assert(a.calendar:get(third).current.cancelled)
    equal(noticeCount(a, "noticeCalendarChanged"), 1)
    equal(#toasts[a], 1)
end)

test("event and competition boundaries notify enrolled members once across reload", function()
    local world = World.new()
    local owner, joiner, viewer =
        world:player("Owner", 1), world:player("Joiner", 6), world:player("Viewer", 6)
    local a, b, c = world:connect(owner), world:connect(joiner), world:connect(viewer)
    world:step(8)
    local start = a.platform:serverTime() + 90
    equal(a.calendar:save(draft(a, { duration = 0 }), nil, 1), "calendarInvalid")
    local calendarKey = create(a, { start = start, cutoff = start - 20, duration = 1 })
    local status, competitionKey = a.competitions:create({
        title = "Raccolta di prova",
        description = "",
        prize = "",
        start = start,
        duration = 5,
        zone = 41,
        kind = 2,
        teams = 0,
        hidden = false,
        minimum = 0,
        maximum = 0,
        rules = { { id = 2770, points = 1 } },
    })
    equal(status, "competitionSaved")
    world:step(24)
    local shortEvent = assert(b.calendar:get(calendarKey))
    equal(shortEvent.current.duration, 1)
    equal(b.calendar:respond(shortEvent, "C", "D"), "calendarResponseSaved")
    equal(b.competitions:join(b.competitions:get(competitionKey), 0), "competitionJoined")
    local function advance(to)
        world.now = world.now + to - a.platform:serverTime()
        world:step(13)
    end
    advance(start)
    equal(noticeCount(b, "noticeCalendarStart"), 1)
    equal(noticeCount(b, "noticeCompetitionStart"), 1)
    equal(noticeCount(c, "noticeCalendarStart"), 0)
    equal(noticeCount(c, "noticeCompetitionStart"), 0)
    b = world:connect(joiner, b.db)
    world:step(15)
    equal(noticeCount(b, "noticeCalendarStart"), 1)
    equal(noticeCount(b, "noticeCompetitionStart"), 1)
    equal(noticeCount(b, "noticeCalendarEnd"), 0)
    advance(start + 60)
    equal(noticeCount(b, "noticeCalendarEnd"), 1)
    equal(noticeCount(c, "noticeCalendarEnd"), 0)
    equal(noticeCount(b, "noticeCompetitionEnd"), 0)
    advance(start + 300)
    equal(noticeCount(b, "noticeCompetitionEnd"), 1)
    equal(noticeCount(c, "noticeCompetitionEnd"), 0)
    for _, entry in ipairs(addon.Notifications.list(b.settings, b.character, b.platform:serverTime())) do
        if entry.key == "noticeCompetitionEnd" or entry.key == "noticeCalendarEnd" then
            assert(addon.Notifications.visible(b, entry))
        end
    end
end)

test(
    "calendar departure retires the character's signup and event notices for a surviving authorized alt",
    function()
        local world = World.new()
        local owner = world:player("Owner", 1)
        local member = world:player("Member", 6)
        local alt = world:player("Alt", 6)
        local a, b = world:connect(owner), world:connect(member)
        world:step(8)
        local key = create(a)
        world:step(8)
        equal(b.calendar:respond(b.calendar:get(key), "C", "D"), "calendarResponseSaved")
        b:notify("noticeCalendar60", true, b.calendar:get(key).current.title)
        equal(noticeCount(b, "noticeCalendar60"), 1)
        local c = world:connect(alt, b.db)
        world:step(12)
        assert(c.calendar:get(key).responses[member.guid])
        member.guild = nil
        b:invalidate(true)
        world:step(16)
        equal(b:verified(), false)
        equal(noticeCount(b, "noticeCalendar60"), 0)
        assert(c.calendar:get(key))
        equal(c.calendar:get(key).responses[member.guid], nil)
    end
)

test("calendar reminders and change notices distinguish events with the same title", function()
    local world = World.new()
    local a = world:connect(world:player("Owner", 1))
    local b = world:connect(world:player("Participant", 6))
    world:step(8)
    local start = a.platform:serverTime() + 3700
    local one = create(a, { start = start, cutoff = start })
    local two = create(a, { start = start + 8, cutoff = start + 8 })
    world:step(10)
    equal(b.calendar:respond(b.calendar:get(one), "C", "D"), "calendarResponseSaved")
    equal(b.calendar:respond(b.calendar:get(two), "C", "D"), "calendarResponseSaved")
    world:step(10)
    equal(noticeCount(b, "noticeCalendarDay"), 2)
    world.now = world.now + start - a.platform:serverTime() - 3580
    world:step(12)
    equal(noticeCount(b, "noticeCalendar60"), 2)
    world:step(12)
    equal(noticeCount(b, "noticeCalendar60"), 2)
    equal(a.calendar:cancel(a.calendar:get(one)), "calendarCancelled")
    equal(a.calendar:cancel(a.calendar:get(two)), "calendarCancelled")
    world:step(8)
    equal(noticeCount(b, "noticeCalendarChanged"), 2)
end)

test(
    "calendar reminders reach every response except unavailable and skip members who never answered",
    function()
        local world = World.new()
        local owner = world:player("Owner", 1)
        local reserve, unsure, declined, silent =
            world:player("Reserve", 6),
            world:player("Unsure", 6),
            world:player("Declined", 6),
            world:player("Silent", 6)
        local a, b, c, d, e =
            world:connect(owner),
            world:connect(reserve),
            world:connect(unsure),
            world:connect(declined),
            world:connect(silent)
        world:step(12)
        local start = a.platform:serverTime() + 3000
        local key = create(a, { start = start, cutoff = start - 60 })
        world:step(16)
        equal(b.calendar:respond(b.calendar:get(key), "R", "D"), "calendarResponseSaved")
        equal(c.calendar:respond(c.calendar:get(key), "U", "D"), "calendarResponseSaved")
        equal(d.calendar:respond(d.calendar:get(key), "N", "D"), "calendarResponseSaved")
        world:step(12)
        equal(noticeCount(b, "noticeCalendar60"), 1)
        equal(noticeCount(c, "noticeCalendar60"), 1)
        equal(noticeCount(d, "noticeCalendar60"), 0)
        equal(noticeCount(e, "noticeCalendar60"), 0)
    end
)

test("changes made while a member was offline are listed on the calendar page, not notified", function()
    local world = World.new()
    local owner, member = world:player("Owner", 1), world:player("Member", 6)
    local a, b = world:connect(owner), world:connect(member)
    world:step(8)
    local keys = {}
    for index, title in ipairs({ "Primo", "Secondo", "Terzo", "Altro" }) do
        local start = a.platform:serverTime() + 7200 + index * 600
        keys[index] = create(a, { title = title, start = start, cutoff = start })
    end
    local one, two, three, other = keys[1], keys[2], keys[3], keys[4]
    world:step(10)
    for _, key in ipairs({ one, two, three }) do
        equal(b.calendar:respond(b.calendar:get(key), "C", "D"), "calendarResponseSaved")
    end
    world:step(8)
    addon.NoticeSession.checkpoint(b, b.platform:serverTime(), true)
    local saved = b.db
    member.core = nil
    world.now = world.now + 180
    equal(retitle(a, one, "Primo spostato"), "calendarSaved")
    equal(retitle(a, two, "Secondo spostato"), "calendarSaved")
    equal(a.calendar:cancel(a.calendar:get(three)), "calendarCancelled")
    equal(retitle(a, other, "Altro spostato"), "calendarSaved")
    world:step(5)
    b = world:connect(member, saved)
    local toasts = {}
    b.toast = function(key)
        toasts[#toasts + 1] = key
    end
    world:step(80)
    equal(b.calendar:get(one).current.title, "Primo spostato")
    equal(noticeCount(b, "noticeCalendarChanged"), 0)
    equal(#toasts, 0)
    equal(addon.Notifications.known("noticeCalendarRecap"), false)
    -- Only answered events are listed, in start order, cancellations included.
    local rows = b.calendar:offlineChanges()
    equal(#rows, 3)
    equal(rows[1].key, one)
    equal(rows[2].key, two)
    equal(rows[3].key, three)
    assert(rows[3].event.cancelled)

    -- The list survives a reload; opening one entry removes only that entry.
    saved = b.db
    member.core = nil
    world.now = world.now + 180
    equal(retitle(a, one, "Solo uno"), "calendarSaved")
    world:step(5)
    b = world:connect(member, saved)
    world:step(80)
    equal(noticeCount(b, "noticeCalendarChanged"), 0)
    rows = b.calendar:offlineChanges()
    equal(#rows, 3)
    equal(rows[1].event.title, "Solo uno")
    b.calendar:dismissOffline(two)
    equal(#b.calendar:offlineChanges(), 2)
    b.calendar:dismissOffline()
    equal(#b.calendar:offlineChanges(), 0)

    -- A change received while online keeps its ordinary notice.
    equal(retitle(a, one, "Di nuovo"), "calendarSaved")
    world:step(10)
    equal(noticeCount(b, "noticeCalendarChanged"), 1)
    equal(#b.calendar:offlineChanges(), 0)
end)

local function removedNotices(core)
    local rows = {}
    for _, entry in
        ipairs(addon.Notifications.list(core.settings, core.character, core.platform:serverTime()))
    do
        if entry.key == "noticeCalendarRemoved" then
            rows[#rows + 1] = entry
        end
    end
    return rows
end

test("the notice of a deleted event stays in the center, also for who was away", function()
    local world, players = guild({ { "Owner", 1 }, { "Member", 6 } })
    local owner, member = world:connect(players[1]), world:connect(players[2])
    world:step(20)
    local one, two = create(owner, { title = "Prima" }), create(owner, { title = "Seconda" })
    world:step(12)
    for _, key in ipairs({ one, two }) do
        equal(member.calendar:respond(member.calendar:get(key), "C", "D"), "calendarResponseSaved")
    end
    world:step(10)
    equal(owner.calendar:remove(owner.calendar:get(one)), "calendarRemoved")
    world:step(15)
    local rows = removedNotices(member)
    equal(#rows, 1)
    equal(addon.Notifications.visible(member, rows[1]) and true, true)
    addon.NoticeSession.checkpoint(member, member.platform:serverTime(), true)
    local saved = member.db
    world:logout(players[2])
    world.now = world.now + 300
    equal(owner.calendar:remove(owner.calendar:get(two)), "calendarRemoved")
    world:step(20)
    world:setPresence(players[2], 1)
    member = world:connect(players[2], saved)
    world:step(90)
    rows = removedNotices(member)
    equal(#rows, 2)
    for _, entry in ipairs(rows) do
        equal(addon.Notifications.visible(member, entry) and true, true)
    end
end)

test("changes made while the player was on another character are told to the enrolled one", function()
    local world, players = guild({ { "Owner", 1 }, { "Main", 6 }, { "Alt", 2 } })
    local owner, main = world:connect(players[1]), world:connect(players[2])
    world:step(20)
    local moved, deleted = create(owner, { title = "Spostata" }), create(owner, { title = "Cancellata" })
    local own = create(owner, { title = "Cambiata da me" })
    world:step(12)
    for _, key in ipairs({ moved, deleted, own }) do
        equal(main.calendar:respond(main.calendar:get(key), "C", "D"), "calendarResponseSaved")
    end
    world:step(10)
    addon.NoticeSession.checkpoint(main, main.platform:serverTime(), true)
    local saved = main.db
    world:logout(players[2])
    world:step(4)
    local alt = world:connect(players[3], saved)
    world:step(120)
    equal(retitle(owner, moved, "Spostata più tardi"), "calendarSaved")
    equal(owner.calendar:remove(owner.calendar:get(deleted)), "calendarRemoved")
    -- What the player changes with the other character is no news for the first.
    equal(retitle(alt, own, "La mia"), "calendarSaved")
    world:step(20)
    equal(#removedNotices(alt), 0)
    equal(#alt.calendar:offlineChanges(), 0)
    addon.NoticeSession.checkpoint(alt, alt.platform:serverTime(), true)
    world:logout(players[3])
    world:step(4)
    world:setPresence(players[2], 1)
    main = world:connect(players[2], alt.db)
    local popups = {}
    main.toast = function(key)
        popups[key] = (popups[key] or 0) + 1
    end
    world:step(60)
    local rows = removedNotices(main)
    equal(#rows, 1)
    equal(rows[1].subject, "Cancellata")
    equal(rows[1].offline, true)
    equal(popups.noticeCalendarRemoved, nil)
    local box = main.calendar:offlineChanges()
    equal(#box, 1)
    equal(box[1].event.title, "Spostata più tardi")
end)

test("who logs in shortly before an event they signed up for sees the reminder", function()
    local world, players = guild({ { "Owner", 1 }, { "Member", 6 } })
    local owner, member = world:connect(players[1]), world:connect(players[2])
    world:step(12)
    local start = owner.platform:serverTime() + 5 * 3600
    local key = create(owner, { start = start, cutoff = start - 60 })
    world:step(12)
    equal(member.calendar:respond(member.calendar:get(key), "C", "D"), "calendarResponseSaved")
    world:step(20)
    addon.NoticeSession.checkpoint(member, member.platform:serverTime(), true)
    local saved = member.db
    world:logout(players[2])
    world.now = world.now + start - 1800 - owner.platform:serverTime()
    member = world:connect(players[2], saved)
    world:setPresence(players[2], 1)
    local popups = {}
    member.toast = function(name)
        popups[#popups + 1] = name
    end
    world:step(60)
    equal(#popups, 1)
    equal(popups[1], "noticeCalendar60")
end)
