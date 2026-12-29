local addon, World, equal, test = ...
local Date, Event, Codec = addon.CalendarDate, addon.CalendarEvent, addon.CalendarWire

local function draft(core, changes)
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

local function create(core, changes, count, pattern)
    local status, key = core.calendar:save(draft(core, changes), nil, count or 1, nil, pattern)
    equal(status, "calendarSaved")
    return assert(key)
end

-- Edit only the title of one occurrence, keeping its date and assistant.
local function retitle(core, key, title)
    local record = core.calendar:get(key)
    local current = record.current
    local changes = { title = title, start = current.start, cutoff = current.cutoff }
    local input = draft(core, changes)
    input.assistant = current.assistant
    return core.calendar:save(input, record, 1)
end

local function inject(core, event, player)
    for _, frame in ipairs(Codec.fragments(event)) do
        core:receive(Codec.prefix, core.release:encode(frame), "GUILD", player.name)
    end
end

local function statuses(core, key)
    local list, seats = core.calendar:lineup(assert(core.calendar:get(key)))
    local map = {}
    for _, row in ipairs(list) do
        map[row.guid] = row.status
    end
    return map, seats
end

local function noticeCount(core, key)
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

test("calendar creator permissions and restricted titles apply locally and to direct messages", function()
    local world = World.new()
    local leader = world:administrator(world:player("Leader", 1))
    local knight = world:player("Knight", 4)
    local regular = world:player("Regular", 5)
    local novice = world:player("Novice", 6)
    local a, b, c, d =
        world:connect(leader), world:connect(knight), world:connect(regular), world:connect(novice)
    world:step(9)
    equal(c.calendar:save(draft(c, { kind = "raid" }), nil, 1), "calendarDenied")
    equal(b.calendar:save(draft(b, { kind = "competition" }), nil, 1), "calendarDenied")
    equal(d.calendar:save(draft(d), nil, 1), "calendarDenied")
    equal(
        c.calendar:save(draft(c, { kind = "custom", title = "Serata RAID" }), nil, 1),
        "calendarRestrictedName"
    )
    local social = create(c, { kind = "social", description = "Parliamo del raid di ieri" })
    local key = create(c, { kind = "progression" })
    local valid = c.calendar:get(key).current
    local forged = draft(d)
    for _, field in ipairs({ "revision", "created", "changed" }) do
        forged[field] = valid[field]
    end
    forged.owner, forged.id, forged.cancelled = novice.guid, string.rep("a", 16), false
    inject(a, forged, novice)
    equal(a.calendar:get(Event.key(novice.guid, forged.id)), nil)
    world:step(7)
    assert(a.calendar:get(key), "ordinary event did not synchronize")
    assert(a.calendar:get(social), "social event with an incidental raid reference did not synchronize")
    equal(a.policy:changeCapability("createEvent", 4), "policySaved")
    world:step(20)
    equal(c.calendar:save(draft(c), nil, 1), "calendarDenied")
end)

test(
    "officers and the administrator organize raids, a lower rank cannot, also with a forged packet",
    function()
        local world = World.new()
        local captain = world:player("Captain", 3)
        local knight = world:player("Knight", 4)
        local admin = world:administrator(world:player("Admin", 5))
        world:player("Leader", 1)
        local a, b, c = world:connect(captain), world:connect(knight), world:connect(admin)
        world:step(9)
        local values = { kind = "raid", title = "Barrow Deeps", capacity = 40, tanks = 4, healers = 10 }
        local key = create(a, values)
        local own = create(c, values)
        equal(b.calendar:save(draft(b, values), nil, 1), "calendarDenied")
        equal(b.calendar:canCreate("raid", knight.guid, true), false)
        equal(a.calendar:canCreate("raid", captain.guid, true), true)
        local forged = addon.copy(a.calendar:get(key).current)
        forged.owner, forged.id = knight.guid, string.rep("a", 16)
        inject(a, forged, knight)
        equal(a.calendar:get(Event.key(knight.guid, forged.id)), nil)
        world:step(12)
        equal(b.calendar:get(key).current.capacity, 40)
        assert(b.calendar:get(own))
        equal(b.calendar:respond(b.calendar:get(key), "C", "H"), "calendarResponseSaved")
        world:step(6)
        equal(statuses(a, key)[knight.guid], "C")
    end
)

test("a full send queue refuses an answer instead of keeping it from the guild", function()
    local world = World.new()
    local owner, member = world:player("Owner", 1), world:player("Member", 6)
    local a, b = world:connect(owner), world:connect(member)
    world:step(9)
    local key = create(a)
    world:step(9)
    local record = b.calendar:get(key)
    b.calendar.transport.outbox.canEnqueue = function()
        return false
    end
    equal(b.calendar:respond(record, "C", "D"), "syncQueueFull")
    equal(record.responses[member.guid], nil)
    b.calendar.transport.outbox.canEnqueue = nil
    equal(b.calendar:respond(record, "C", "D"), "calendarResponseSaved")
end)

test("calendar quotas reserve seats until the signup deadline and promotion stays deterministic", function()
    local world = World.new()
    local owner = world:player("Owner", 1)
    local first = world:player("First", 6)
    local second = world:player("Second", 6)
    local third = world:player("Third", 6)
    owner.level, first.level, second.level, third.level = 50, 40, 40, 40
    local a, b, c, d = world:connect(owner), world:connect(first), world:connect(second), world:connect(third)
    world:step(8)
    local key = create(a, { minimum = 30, healers = 1 })
    world:step(8)
    equal(b.calendar:respond(b.calendar:get(key), "C", "D"), "calendarResponseSaved")
    world.now = world.now + 2
    equal(c.calendar:respond(c.calendar:get(key), "C", "D"), "calendarResponseSaved")
    world.now = world.now + 2
    equal(d.calendar:respond(d.calendar:get(key), "C", "H"), "calendarResponseSaved")
    world:step(9)
    -- The healer seat is reserved: the second damage dealer waits although
    -- they signed up before the healer.
    for _, core in ipairs({ a, b, c, d }) do
        local state, seats = statuses(core, key)
        equal(seats, 2)
        equal(state[first.guid], "C")
        equal(state[second.guid], "W")
        equal(state[third.guid], "C")
    end
    equal(a.calendar:decide(a.calendar:get(key), second.guid, "P"), "calendarLineupSaved")
    world:step(7)
    equal(statuses(b, key)[first.guid], "W")
    equal(statuses(d, key)[second.guid], "C")
    -- The healer withdraws: the reserved seat stays empty until the deadline.
    equal(d.calendar:respond(d.calendar:get(key), "N", "H"), "calendarResponseSaved")
    world:step(8)
    local state, seats = statuses(b, key)
    equal(seats, 1)
    equal(state[first.guid], "W")
    local seated = noticeCount(b, "noticeCalendarSeated")
    local event = a.calendar:get(key).current
    world.now = world.now + event.cutoff - a.platform:serverTime() + 1
    world:step(12)
    -- After the deadline the unfilled reserved seat goes to the queue.
    for _, core in ipairs({ a, b, c, d }) do
        state, seats = statuses(core, key)
        equal(seats, 2)
        equal(state[first.guid], "C")
        equal(state[second.guid], "C")
    end
    equal(noticeCount(b, "noticeCalendarSeated"), seated + 1)
    equal(b.calendar:respond(b.calendar:get(key), "R", "D"), "calendarClosed")
    equal(c.calendar:respond(c.calendar:get(key), "N", "D"), "calendarResponseSaved")
    world:step(8)
    equal(statuses(a, key)[first.guid], "C")
    equal(statuses(d, key)[second.guid], "N")
end)

test("reserved seats keep filled reservations after the deadline and allow overflow", function()
    local members, responses = {}, {}
    local event = {
        capacity = 3,
        tanks = 1,
        healers = 1,
        damage = 0,
        minimum = 0,
        maximum = 0,
        created = 100,
        cutoff = 1000,
    }
    local function sign(guid, at, role, status)
        members[guid] = { level = 20 }
        responses[guid] = { at = at, status = status or "C", role = role, revision = 1 }
    end
    sign("Player-100-00000001", 200, "D")
    sign("Player-100-00000002", 210, "D")
    sign("Player-100-00000003", 220, "T")
    sign("Player-100-00000004", 230, "T")
    local function map(at)
        local rows, seats = Event.lineup(event, responses, {}, members, at)
        local result = {}
        for _, row in ipairs(rows) do
            result[row.guid] = row.status
        end
        return result, seats
    end
    -- Before the deadline: one free seat, one tank seat, one healer seat.
    local state, seats = map(500)
    equal(seats, 2)
    equal(state["Player-100-00000001"], "C")
    equal(state["Player-100-00000002"], "W")
    equal(state["Player-100-00000003"], "C")
    equal(state["Player-100-00000004"], "W")
    equal(Event.reserving(event, 1000), true)
    equal(Event.reserving(event, 1001), false)
    -- After it the seated tank keeps the reservation and the healer seat goes
    -- to the next in queue, whatever the role.
    state, seats = map(1001)
    equal(seats, 3)
    equal(state["Player-100-00000002"], "C")
    equal(state["Player-100-00000003"], "C")
    equal(state["Player-100-00000004"], "W")
    -- A role may use free seats beyond its reservation.
    responses["Player-100-00000001"].role = "T"
    state = map(500)
    equal(state["Player-100-00000001"], "C")
    equal(state["Player-100-00000003"], "W")
    -- Without quotas the queue order alone decides, before and after.
    event.tanks, event.healers = 0, 0
    state, seats = map(500)
    equal(seats, 3)
    equal(state["Player-100-00000004"], "W")
end)

test("reserved seats cannot exceed the capacity of a new event", function()
    local world = World.new()
    local owner = world:player("Owner", 1)
    local a = world:connect(owner)
    world:step(8)
    local status = a.calendar:save(draft(a, { capacity = 2, tanks = 1, healers = 1, damage = 1 }), nil, 1)
    equal(status, "calendarQuotaTooMany")
    assert(addon.L.calendarQuotaTooMany)
end)

test("confirming after an uncertain answer starts the queue at the confirmation", function()
    local world = World.new()
    local owner = world:player("Owner", 1)
    local first, second = world:player("First", 6), world:player("Second", 6)
    local a, b, c = world:connect(owner), world:connect(first), world:connect(second)
    world:step(8)
    local key = create(a, { capacity = 1 })
    world:step(8)
    equal(b.calendar:respond(b.calendar:get(key), "U", "D"), "calendarResponseSaved")
    local uncertain = b.platform:serverTime()
    world.now = world.now + 5
    equal(c.calendar:respond(c.calendar:get(key), "C", "D"), "calendarResponseSaved")
    world.now = world.now + 5
    equal(b.calendar:respond(b.calendar:get(key), "C", "D"), "calendarResponseSaved")
    local confirmed = b.platform:serverTime()
    world:step(9)
    assert(confirmed > uncertain)
    for _, core in ipairs({ a, b, c }) do
        equal(core.calendar:get(key).responses[first.guid].at, confirmed)
        local state = statuses(core, key)
        equal(state[second.guid], "C")
        equal(state[first.guid], "W")
    end
    -- Switching between confirmed and reserve keeps the signup time.
    local signed = c.calendar:get(key).responses[second.guid].at
    world.now = world.now + 5
    equal(c.calendar:respond(c.calendar:get(key), "R", "D"), "calendarResponseSaved")
    world.now = world.now + 5
    equal(c.calendar:respond(c.calendar:get(key), "C", "D"), "calendarResponseSaved")
    world:step(9)
    equal(a.calendar:get(key).responses[second.guid].at, signed)
    equal(statuses(a, key)[second.guid], "C")
    -- Going back to uncertain keeps the time, but confirming again restarts it.
    world.now = world.now + 5
    equal(b.calendar:respond(b.calendar:get(key), "U", "D"), "calendarResponseSaved")
    equal(b.calendar:get(key).responses[first.guid].at, confirmed)
    world.now = world.now + 5
    equal(b.calendar:respond(b.calendar:get(key), "C", "D"), "calendarResponseSaved")
    assert(b.calendar:get(key).responses[first.guid].at > confirmed)
end)

test(
    "calendar levels, named assistants, officer moderation, and recurring occurrences stay scoped",
    function()
        local world = World.new()
        local owner = world:player("Owner", 5)
        local assistant = world:player("Assistant", 5)
        local unrelated = world:player("Unrelated", 5)
        local officer = world:player("Officer", 3)
        local leader = world:player("Leader", 1)
        owner.level, assistant.level, unrelated.level = 50, 50, 12
        local a, b, c, d =
            world:connect(owner), world:connect(assistant), world:connect(unrelated), world:connect(officer)
        world:connect(leader)
        world:step(9)
        local key = create(a, { assistant = assistant.guid, minimum = 30 }, 3)
        world:step(15)
        local at = a.platform:serverTime()
        local all = a.calendar:list(at, at + 28 * Date.day)
        equal(#all, 3)
        equal(all[2].record.current.start - all[1].record.current.start, 7 * Date.day)
        equal(all[2].record.current.series, all[1].record.current.series)
        equal(c.calendar:respond(c.calendar:get(key), "C", "D"), "calendarLevelDenied")
        local changes = draft(c, { title = "Titolo non autorizzato", assistant = assistant.guid })
        equal(c.calendar:save(changes, c.calendar:get(key), 1), "calendarDenied")
        equal(b.calendar:save(changes, b.calendar:get(key), 1), "calendarSaved")
        world:step(9)
        equal(a.calendar:get(key).current.title, changes.title)
        equal(a.calendar:get(all[2].key).current.title, "Spedizione di prova")
        equal(d.calendar:cancel(d.calendar:get(key)), "calendarCancelled")
        world:step(8)
        local previous = a.calendar:get(key).current
        equal(previous.cancelled, true)
        local replay = {}
        for field, value in pairs(previous) do
            replay[field] = value
        end
        replay.revision, replay.cancelled = 100, false
        inject(a, replay, assistant)
        equal(a.calendar:get(key).current.cancelled, true)
        equal(a.calendar:get(all[2].key).current.cancelled, false)
    end
)

test(
    "calendar fragmented recovery handles a missing fragment, offline signups, and malformed senders",
    function()
        local world = World.new()
        local owner = world:player("Owner", 1)
        local joiner = world:player("Joiner", 6)
        local a, b = world:connect(owner), world:connect(joiner)
        -- The questions of the login are over: nothing repairs the loss alone.
        world:step(60)
        local dropped
        world.drop = function(packet)
            if
                packet.prefix == Codec.prefix
                and packet.channel == "GUILD"
                and packet.message:match("^D|")
                and not dropped
            then
                dropped = true
                return true
            end
        end
        local key = create(a, { description = string.rep("è", 120) })
        world:step(12)
        equal(b.calendar:get(key), nil)
        b.calendar:touch()
        world:step(15)
        assert(b.calendar:get(key), "calendar recovery did not assemble all fragments")
        local event = b.calendar:get(key).current
        equal(event.description, string.rep("è", 120))
        local fake = Codec.action(
            "R",
            event,
            { revision = 999, at = b.platform:serverTime(), status = "C", role = "D" }
        )
        a:receive(Codec.prefix, fake, "PARTY", joiner.name)
        a:receive(Codec.prefix, fake, "GUILD", "Missing Person")
        equal(a.calendar:get(key).responses[joiner.guid], nil)
        local original = a.db
        owner.core = nil
        equal(b.calendar:respond(b.calendar:get(key), "C", "D"), "calendarResponseSaved")
        world:step(8)
        a = world:connect(owner, original)
        world:step(25)
        equal(statuses(a, key)[joiner.guid], "C")
        for _, packet in ipairs(world.traffic) do
            if packet.prefix == Codec.prefix then
                assert(#packet.message <= addon.Wire.maxBytes)
            end
        end
    end
)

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
    "calendar assisted invite uses a verified confirmed name and requires an explicit permitted action",
    function()
        local world = World.new()
        local owner = world:player("Owner", 1)
        local joiner = world:player("Joiner", 6)
        joiner.presence = 1
        local a, b = world:connect(owner), world:connect(joiner)
        local called = {}
        a.platform.api.C_PartyInfo = {
            InviteUnit = function(name)
                called[#called + 1] = name
            end,
        }
        world:step(7)
        local key = create(a)
        world:step(8)
        equal(a.calendar:invite(a.calendar:get(key), joiner.guid), "calendarInviteUnavailable")
        equal(b.calendar:respond(b.calendar:get(key), "C", "D"), "calendarResponseSaved")
        world:step(8)
        equal(#called, 0)
        equal(a.calendar:invite(a.calendar:get(key), joiner.guid), "calendarInviteRequested")
        equal(called[1], joiner.name)
        owner.combat = true
        equal(a.calendar:invite(a.calendar:get(key), joiner.guid), "calendarInviteUnavailable")
        equal(#called, 1)
    end
)

test("inviting to an event with more seats than a party forms a raid first", function()
    local invited, converted, inRaid, count, leads, assists = 0, 0, false, 5, true, false
    local platform = addon.Platform.new({
        IsInGroup = function()
            return true
        end,
        IsInRaid = function()
            return inRaid
        end,
        GetNumGroupMembers = function()
            return count
        end,
        UnitIsGroupLeader = function()
            return leads
        end,
        UnitIsGroupAssistant = function()
            return assists
        end,
        C_PartyInfo = {
            InviteUnit = function()
                invited = invited + 1
            end,
            ConvertToRaid = function()
                converted = converted + 1
            end,
        },
    })
    local function result(seats)
        return select(2, platform:inviteToParty("Joiner Fixture", seats))
    end
    equal(result(5), "calendarInviteGroup")
    equal(result(20), "calendarRaidFormed")
    equal(converted, 1)
    equal(invited, 0)
    inRaid = true
    equal(platform:inviteToParty("Joiner Fixture", 20), true)
    leads, assists = false, true
    equal(platform:inviteToParty("Joiner Fixture", 20), true)
    assists = false
    equal(result(20), "calendarInviteRaid")
    leads, count = true, 20
    equal(result(20), "calendarInviteRaid")
    equal(result(5), "calendarInviteGroup")
    equal(invited, 2)
end)

test("raid seats follow the sizes of the game", function()
    equal(Event.stepCapacity("raid", 10, 1, 0), 20)
    equal(Event.stepCapacity("raid", 20, 1, 0), 40)
    equal(Event.stepCapacity("raid", 40, 1, 0), 40)
    equal(Event.stepCapacity("raid", 40, -1, 12), 20)
    equal(Event.stepCapacity("raid", 20, -1, 12), 20)
    equal(Event.stepCapacity("raid", 15, -1, 0), 10)
    equal(Event.stepCapacity("dungeon", 5, 1, 0), 6)
    equal(Event.stepCapacity("dungeon", 1, -1, 0), 1)
    equal(Event.stepCapacity("dungeon", 39, 1, 50), 40)
end)

test(
    "calendar concurrent revisions converge by timestamp and cancellation survives replay before creation",
    function()
        local world = World.new()
        local organizer = world:player("Organizer", 5)
        local moderator = world:player("Moderator", 3)
        local observer = world:player("Observer", 6)
        local leader = world:player("Leader", 1)
        local a, b, c = world:connect(organizer), world:connect(moderator), world:connect(observer)
        world:connect(leader)
        world:step(8)
        local key = create(a)
        world:step(8)
        local root = a.calendar:get(key).origin
        local first, second, cancelled = {}, {}, {}
        for field, value in pairs(root) do
            first[field], second[field], cancelled[field] = value, value, value
        end
        first.title, first.revision, first.changed = "Prima revisione", 2, root.created + 30
        second.title, second.revision, second.changed = "Revisione successiva", 2, root.created + 330
        cancelled.revision, cancelled.changed, cancelled.cancelled = 3, root.created + 400, true
        world.now = world.now + 400
        inject(b, first, organizer)
        inject(b, second, leader)
        inject(c, second, leader)
        inject(c, first, organizer)
        equal(b.calendar:get(key).current.title, second.title)
        equal(c.calendar:get(key).current.title, second.title)

        local latePlayer = world:player("Late", 6)
        local late = world:connect(latePlayer)
        world:step(5)
        inject(late, cancelled, moderator)
        equal(late.calendar:get(key), nil)
        inject(late, root, organizer)
        equal(late.calendar:get(key).current.cancelled, true)
        inject(late, second, leader)
        equal(late.calendar:get(key).current.cancelled, true)
    end
)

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

test("calendar forms reject edits submitted after a newer snapshot arrives", function()
    local world = World.new()
    local owner = world:player("Owner", 1)
    local core = world:connect(owner)
    world:step(8)
    local key = create(core)
    local record = core.calendar:get(key)
    local opened = record.current
    equal(core.calendar:save(draft(core, { title = "Nuovo titolo" }), record, 1, opened), "calendarSaved")
    equal(
        core.calendar:save(draft(core, { title = "Modulo precedente" }), record, 1, opened),
        "calendarEditConflict"
    )
    equal(record.current.title, "Nuovo titolo")
end)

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

test("calendar organizers can move a reserve to the waitlist and later promote or restore it", function()
    local world = World.new()
    local owner, member = world:player("Owner", 1), world:player("Reserve", 6)
    local a, b = world:connect(owner), world:connect(member)
    world:step(8)
    local key = create(a)
    world:step(8)
    equal(b.calendar:respond(b.calendar:get(key), "R", "H"), "calendarResponseSaved")
    world:step(8)
    local record = a.calendar:get(key)
    equal(a.calendar:decide(record, member.guid, "W"), "calendarLineupSaved")
    world:step(8)
    local lineup, seats = statuses(b, key)
    equal(lineup[member.guid], "W")
    equal(seats, 0)
    equal(record.responses[member.guid].status, "R")
    equal(a.calendar:decide(record, member.guid, "P"), "calendarLineupSaved")
    world:step(8)
    equal(statuses(b, key)[member.guid], "C")
    equal(a.calendar:decide(record, member.guid, "A"), "calendarLineupSaved")
    world:step(8)
    equal(statuses(b, key)[member.guid], "R")
end)

test("a saturated publications outbox refuses an entire calendar series before writing", function()
    local world = World.new()
    local core = world:connect(world:player("Organizer", 1))
    world:step(4)
    local outbox = core.calendar.transport.outbox
    for index = 1, 127 do
        assert(outbox:enqueue({ "fixture:" .. index }))
    end
    equal(core.calendar:save(draft(core), nil, 2), "syncQueueFull")
    equal(next(core.calendar:data() or {}), nil)
    equal(#outbox.rows, 127)
    local status, key = core.calendar:save(draft(core), nil, 1)
    equal(status, "calendarSaved")
    assert(core.calendar:get(key))
    equal(#outbox.rows, 128)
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

test("calendar seats keep the first signup time and notify waitlist promotions and demotions", function()
    local world = World.new()
    local owner = world:player("Owner", 1)
    local first, second, third, fourth, late =
        world:player("First", 6),
        world:player("Second", 6),
        world:player("Third", 6),
        world:player("Fourth", 6),
        world:player("Late", 6)
    local a, b, c, d, e, f =
        world:connect(owner),
        world:connect(first),
        world:connect(second),
        world:connect(third),
        world:connect(fourth),
        world:connect(late)
    world:step(12)
    local key = create(a)
    world:step(16)
    equal(b.calendar:respond(b.calendar:get(key), "C", "D"), "calendarResponseSaved")
    world.now = world.now + 5
    equal(c.calendar:respond(c.calendar:get(key), "C", "D"), "calendarResponseSaved")
    world.now = world.now + 5
    equal(d.calendar:respond(d.calendar:get(key), "C", "D"), "calendarResponseSaved")
    equal(e.calendar:respond(e.calendar:get(key), "R", "D"), "calendarResponseSaved")
    world:step(12)
    local signed = b.calendar:get(key).responses[first.guid].at
    world.now = world.now + 30
    equal(b.calendar:respond(b.calendar:get(key), "C", "H"), "calendarResponseSaved")
    world:step(12)
    for _, core in ipairs({ a, b, c, d }) do
        local state = statuses(core, key)
        equal(state[first.guid], "C")
        equal(state[second.guid], "C")
        equal(state[third.guid], "W")
        equal(core.calendar:get(key).responses[first.guid].at, signed)
        equal(core.calendar:get(key).responses[first.guid].role, "H")
    end
    local event = a.calendar:get(key).current
    world.now = world.now + event.cutoff - a.platform:serverTime() + 1
    world:step(12)
    equal(c.calendar:respond(c.calendar:get(key), "C", "T"), "calendarResponseSaved")
    equal(e.calendar:respond(e.calendar:get(key), "C", "D"), "calendarClosed")
    equal(f.calendar:respond(f.calendar:get(key), "C", "D"), "calendarClosed")
    world:step(12)
    equal(statuses(a, key)[second.guid], "C")
    equal(statuses(d, key)[second.guid], "C")
    equal(noticeCount(d, "noticeCalendarSeated"), 0)
    equal(b.calendar:respond(b.calendar:get(key), "N", "H"), "calendarResponseSaved")
    world:step(12)
    equal(statuses(d, key)[third.guid], "C")
    equal(noticeCount(d, "noticeCalendarSeated"), 1)
    equal(noticeCount(c, "noticeCalendarSeated"), 0)
    equal(noticeCount(b, "noticeCalendarUnseated"), 0)
    equal(a.calendar:decide(a.calendar:get(key), fourth.guid, "P"), "calendarLineupSaved")
    world:step(12)
    equal(statuses(d, key)[third.guid], "W")
    equal(noticeCount(d, "noticeCalendarUnseated"), 1)
    equal(noticeCount(e, "noticeCalendarSeated"), 1)
    world:step(24)
    equal(noticeCount(d, "noticeCalendarSeated"), 1)
    equal(noticeCount(d, "noticeCalendarUnseated"), 1)
end)

-- Receivers cannot require the kept signup time: a peer that missed a
-- withdrawal and a new signup sees a signed-up member with a later time.
test("a later signup time in a revision is accepted and orders the member by that time", function()
    local world = World.new()
    local owner, first, second = world:player("Owner", 1), world:player("First", 6), world:player("Second", 6)
    local a, b, c = world:connect(owner), world:connect(first), world:connect(second)
    world:step(8)
    local key = create(a, { capacity = 1 })
    world:step(8)
    equal(b.calendar:respond(b.calendar:get(key), "C", "D"), "calendarResponseSaved")
    world.now = world.now + 5
    equal(c.calendar:respond(c.calendar:get(key), "C", "D"), "calendarResponseSaved")
    world:step(12)
    equal(statuses(a, key)[first.guid], "C")
    local event, previous = a.calendar:get(key).current, a.calendar:get(key).responses[first.guid]
    local later = Codec.action("R", event, {
        revision = previous.revision + 1,
        at = a.platform:serverTime(),
        status = "C",
        role = "H",
    })
    for _, core in ipairs({ a, c }) do
        core:receive(Codec.prefix, core.release:encode(later), "GUILD", first.name)
        equal(statuses(core, key)[first.guid], "W")
        equal(statuses(core, key)[second.guid], "C")
    end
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

local function guild(names)
    local world, players = World.new(), {}
    for index, row in ipairs(names) do
        players[index] = world:player(row[1], row[2])
        players[index].classID, players[index].level = 1, 60
    end
    return world, players
end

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

test("members who log in together all receive the events of who is online", function()
    local names = { { "Owner", 1 } }
    for index = 1, 6 do
        names[index + 1] = { "Member" .. string.char(64 + index), 5 }
    end
    local world, players = guild(names)
    local owner = world:connect(players[1])
    world:step(20)
    local key = create(owner)
    equal(owner.announcements:save("Stasera alle 21", 24), "announcementSaved")
    world:step(30)
    for index = 2, #players do
        world:connect(players[index])
        world:step(0.5)
    end
    world:step(120)
    for index = 2, #players do
        local core = players[index].core
        assert(core.calendar:get(key), "no event for " .. names[index][1])
        equal(#core.announcements:list(core.platform:serverTime()), 1)
    end
end)

test("an author with many announcements tells all of them to who logs in", function()
    local world, players = guild({ { "Owner", 1 }, { "First", 5 }, { "Second", 5 } })
    local owner = world:connect(players[1])
    world:step(20)
    for index = 1, 12 do
        equal(owner.announcements:save("Annuncio " .. index, 168), "announcementSaved")
    end
    world:step(20)
    local first, second = world:connect(players[2]), world:connect(players[3])
    world:step(60)
    local at = owner.platform:serverTime()
    equal(#first.announcements:list(at), 12)
    equal(#second.announcements:list(at), 12)
end)

test("who organizes many events tells all of them to everybody who logs in", function()
    local names = { { "Owner", 1 } }
    for index = 1, 7 do
        names[index + 1] = { "Member" .. string.char(64 + index), 5 }
    end
    local world, players = guild(names)
    local owner = world:connect(players[1])
    world:step(20)
    create(owner, nil, 6, "daily")
    create(owner, { kind = "custom" }, 6, "daily")
    for _, record in pairs(owner.calendar:data()) do
        equal(owner.calendar:respond(record, "C", "D"), "calendarResponseSaved")
    end
    world:step(60)
    for index = 2, #players do
        world:connect(players[index])
        world:step(1)
    end
    world:step(240)
    for index = 2, #players do
        local events, answers = 0, 0
        for _, record in pairs(players[index].core.calendar:data() or {}) do
            events = events + 1
            answers = answers + addon.count(record.responses)
        end
        equal(names[index][1] .. " " .. events .. " " .. answers, names[index][1] .. " 12 12")
    end
end)

test("members who wait together are answered once, on the channel of the guild", function()
    local names = { { "Owner", 1 }, { "Present", 5 } }
    for index = 1, 8 do
        names[index + 2] = { "Member" .. string.char(64 + index), 5 }
    end
    local world, players = guild(names)
    local owner, present = world:connect(players[1]), world:connect(players[2])
    world:step(20)
    create(owner, nil, 6, "daily")
    for _, record in pairs(owner.calendar:data()) do
        equal(owner.calendar:respond(record, "C", "D"), "calendarResponseSaved")
    end
    world:step(60)
    local once, notices = 0, noticeCount(present, "noticeEvent")
    for _, row in ipairs(owner.calendar:statement(owner.platform:serverTime())) do
        once = once + #owner.calendar.packets(row)
    end
    local from = world.now
    for index = 3, #players do
        world:connect(players[index])
        world:step(0.5)
    end
    world:step(120)
    for index = 3, #players do
        local events, answers = 0, 0
        for _, record in pairs(players[index].core.calendar:data() or {}) do
            events, answers = events + 1, answers + addon.count(record.responses)
        end
        equal(names[index][1] .. " " .. events .. " " .. answers, names[index][1] .. " 6 6")
    end
    local sent = world:count(from, function(packet)
        return packet.from == players[1] and packet.prefix == Codec.prefix
    end)
    -- The first one by whisper, then all the others.
    assert(sent <= 3 * once, ("%d packets, one answer has %d"):format(sent, once))
    equal(noticeCount(present, "noticeEvent"), notices)
end)

test("an answer longer than the queue goes on until its end", function()
    local names = { { "Owner", 1 }, { "Member", 5 } }
    for index = 1, 12 do
        names[index + 2] = { "Reserve" .. string.char(64 + index), 5 }
    end
    local world, players = guild(names)
    local owner = world:connect(players[1])
    world:step(20)
    create(owner, nil, 6, "daily")
    create(owner, { kind = "custom" }, 6, "daily")
    local at = owner.platform:serverTime()
    for _, record in pairs(owner.calendar:data()) do
        for index = 3, #players do
            local guid, me = players[index].guid, players[1].guid
            record.decisions[guid] =
                { actor = me, target = guid, choice = "W", revision = 1, response = 1, at = at }
        end
    end
    world:step(20)
    local member = world:connect(players[2])
    world:step(150)
    local events, choices = 0, 0
    for _, record in pairs(member.calendar:data() or {}) do
        events, choices = events + 1, choices + addon.count(record.decisions)
    end
    equal(events .. " " .. choices, "12 144")
    equal(next(owner.calendar.transport.turns.waiting), nil)
end)

test("the answer of a busy organizer is written a few packets at a time, and only once", function()
    local world, players = guild({ { "Owner", 1 }, { "First", 5 }, { "Second", 5 } })
    local owner = world:connect(players[1])
    world:step(20)
    create(owner, nil, 8, "daily")
    create(owner, { kind = "custom" }, 8, "daily")
    world:step(60)
    -- As after a /reload: the events come from the disk.
    for _, record in pairs(owner.calendar:data()) do
        local event = addon.copy(record.current)
        record.origin, record.current, record.authored = event, event, nil
    end
    local sha256, written, most = addon.sha256, 0, 0
    addon.sha256 = function(text)
        written = written + (text:find(players[1].guid, 1, true) == 1 and 1 or 0)
        return sha256(text)
    end
    local function login(player)
        local core, before = world:connect(player), written
        for _ = 1, 160 do
            local from = written
            world:step(0.5)
            most = math.max(most, written - from)
        end
        equal(addon.count(core.calendar:data()), 16)
        return written - before
    end
    local ok, problem = pcall(function()
        -- The members check what they receive: only the first login has to write.
        local first, second = login(players[2]), login(players[3])
        equal(first - second, 16)
    end)
    addon.sha256 = sha256
    assert(ok, problem)
    assert(most <= 8, most .. " events written or read in half a second")
end)

test("the board leaves out the raids of an organizer who left the guild", function()
    local world, players = guild({ { "Leader", 1 }, { "Captain", 2 }, { "Member", 5 } })
    local leader, captain = world:connect(players[1]), world:connect(players[2])
    world:step(20)
    create(captain, { kind = "raid", capacity = Event.raidSizes[1] })
    world:step(12)
    local board, at = addon.GuildBoard.new(leader), leader.platform:serverTime()
    equal(board:read(at, 7).raids.planned, 1)
    leader.roster.members[players[2].guid] = nil
    equal(#leader.calendar:list(at, at + 86400), 0)
    equal(board:read(at, 7).raids.planned, 0)
end)

test("an answer that waited for its event is judged with the last deadline", function()
    for run = 1, 12 do
        local world, players = guild({ { "Owner", 1 }, { "Deputy", 2 }, { "Member", 5 }, { "Late", 5 } })
        local late = world:connect(players[4])
        world:step(6)
        local at, id = late.platform:serverTime(), ("%016x"):format(run * 7919)
        local function event(changes)
            local row = draft(late, {
                owner = players[1].guid,
                id = id,
                revision = 1,
                created = at - 7200,
                changed = at - 7200,
                start = at + 7200,
                cutoff = at - 3600,
                cancelled = false,
            })
            for key, value in pairs(changes or {}) do
                row[key] = value
            end
            return row
        end
        local answer =
            { owner = players[1].guid, id = id, at = at - 1800, revision = 1, status = "C", role = "D" }
        late.calendar:acceptAction("R", answer, players[3].guid, at)
        late.calendar:acceptSnapshot(
            event({ revision = 2, changed = at - 3700, cutoff = at + 3600 }),
            players[2].guid,
            at
        )
        late.calendar:acceptSnapshot(event(), players[1].guid, at)
        local record = assert(late.calendar:get(Event.key(players[1].guid, id)))
        equal(record.current.revision, 2)
        assert(record.responses[players[3].guid], "the answer was lost, id " .. id)
    end
end)

test("an answer that waited too long can be sent again", function()
    local world, players = guild({ { "Owner", 1 }, { "Member", 5 }, { "Late", 5 } })
    local late = world:connect(players[3])
    world:step(6)
    local id, sent = ("%016x"):format(77), late.platform:serverTime()
    local function answer()
        return { owner = players[1].guid, id = id, at = sent, revision = 1, status = "C", role = "D" }
    end
    late.calendar:acceptAction("R", answer(), players[2].guid, sent)
    world:step(610)
    local at = late.platform:serverTime()
    late.calendar:acceptAction("R", answer(), players[2].guid, at)
    late.calendar:acceptSnapshot(
        draft(late, {
            owner = players[1].guid,
            id = id,
            revision = 1,
            created = sent - 60,
            changed = sent - 60,
            cancelled = false,
        }),
        players[1].guid,
        at
    )
    assert(late.calendar:get(Event.key(players[1].guid, id)).responses[players[2].guid])
end)

test("the answers of a whole raid wait for the events of a slow organizer", function()
    local names = { { "Owner", 1 }, { "Late", 5 } }
    for index = 1, 20 do
        names[index + 2] = { "Member" .. string.char(64 + index), 5 }
    end
    local world, players = guild(names)
    local late = world:connect(players[2])
    world:step(6)
    local sent, owner = late.platform:serverTime(), players[1].guid
    for number = 1, 10 do
        for index = 3, #players do
            late.calendar:acceptAction("R", {
                owner = owner,
                id = ("%016x"):format(number),
                at = sent,
                revision = 1,
                status = "C",
                role = "D",
            }, players[index].guid, sent)
        end
    end
    world:step(300)
    local at, answers = late.platform:serverTime(), 0
    for number = 1, 10 do
        local event = draft(late, {
            owner = owner,
            id = ("%016x"):format(number),
            revision = 1,
            created = sent - 60,
            changed = sent - 60,
            cancelled = false,
        })
        assert(late.calendar:acceptSnapshot(event, owner, at))
        answers = answers + addon.count(late.calendar:get(Event.key(owner, event.id)).responses)
    end
    equal(answers, 200)
    equal(next(late.calendar.pending), nil)
end)

test("a series that is gone is not reported as cancelled", function()
    local world, players = guild({ { "Owner", 1 } })
    local owner = world:connect(players[1])
    world:step(10)
    equal(owner.calendar:cancelFollowing(nil), "calendarDenied")
    local key = create(owner, nil, 3)
    equal(owner.calendar:cancelFollowing(owner.calendar:get(key)), "calendarSeriesCancelled")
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
