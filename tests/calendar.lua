-- The events of the guild: who may make them, their seats and what a newer edit does.
local addon, World, equal, test = ...
local Date, Event, Codec = addon.CalendarDate, addon.CalendarEvent, addon.CalendarWire
local calendar = assert(loadfile("tests/calendar_world.lua"))(addon, World, equal)
local draft, create, inject, statuses, noticeCount, guild =
    calendar.draft, calendar.create, calendar.inject, calendar.statuses, calendar.noticeCount, calendar.guild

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
