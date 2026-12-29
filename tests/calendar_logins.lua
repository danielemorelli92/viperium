-- Who logs in learns the events, whatever is lost, late or too much at once.
local addon, World, equal, test = ...
local Event, Codec = addon.CalendarEvent, addon.CalendarWire
local calendar = assert(loadfile("tests/calendar_world.lua"))(addon, World, equal)
local draft, create, statuses, noticeCount, guild =
    calendar.draft, calendar.create, calendar.statuses, calendar.noticeCount, calendar.guild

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
