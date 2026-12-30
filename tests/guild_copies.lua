local addon, World, equal, test = ...
-- The guild's public records reach everybody whoever is online: a new member,
-- a member who was away and a member who never meets the author.
local Event = addon.CalendarEvent
local Copies, CalendarWire = addon.GuildCopies, addon.CalendarWire
local CompetitionWire, Wire = addon.CompetitionWire, addon.RecordWire

local function event(core, changes)
    local at = core.platform:serverTime()
    local row = {
        kind = "dungeon",
        title = "Serata di prova",
        description = "",
        location = "Ingresso",
        start = at + 7200,
        cutoff = at + 6600,
        duration = 90,
        capacity = 5,
        minimum = 0,
        maximum = 0,
        tanks = 0,
        healers = 0,
        damage = 0,
    }
    for key, value in pairs(changes or {}) do
        row[key] = value
    end
    local status, key = core.calendar:save(row, nil, 1)
    equal(status, "calendarSaved")
    return key
end

local function race(core, changes)
    local row = {
        title = "Gara di prova",
        description = "",
        prize = "",
        start = core.platform:serverTime() + 7200,
        duration = 60,
        kind = 5,
        zone = 41,
        hidden = false,
        teams = 0,
        minimum = 0,
        maximum = 0,
        rules = { { id = 77, points = 10 } },
    }
    for key, value in pairs(changes or {}) do
        row[key] = value
    end
    local status, key = core.competitions:create(row)
    equal(status, "competitionSaved")
    return key
end

local function online(world, player, saved)
    local core = world:connect(player, saved)
    world:setPresence(player, 1)
    return core
end

local function notices(core, key)
    local total = 0
    for _, entry in
        ipairs(addon.Notifications.list(core.settings, core.character, core.platform:serverTime()))
    do
        total = total + (entry.key == key and 1 or 0)
    end
    return total
end

-- An author, a witness who receives everything directly, and a reader who
-- comes when the author is gone.
local function setup()
    local world = World.new()
    local p = {
        author = world:player("Author", 1),
        witness = world:player("Witness", 6),
        reader = world:player("Reader", 6),
    }
    world:setPresence(p.reader, 3)
    local author, witness = online(world, p.author), online(world, p.witness)
    world:step(60)
    return world, p, author, witness
end

-- Delivers a forged packet of the copies protocol to `core`.
local function forge(core, from, kind, actor, body)
    for _, frame in ipairs(Wire.frames(table.concat({ "C", kind, actor, body }, "|"), 18)) do
        core:receive(Copies.prefix, core.release:encode(frame), "WHISPER", from.name)
    end
end

test("a member who logs in with an empty store receives the live records without opening a page", function()
    local world, p, author = setup()
    local key, contest = event(author), race(author)
    equal(author.announcements:save("Benvenuti", 24), "announcementSaved")
    world:step(20)
    local reader = online(world, p.reader)
    world:step(25)
    assert(reader.calendar:get(key) and not reader.calendar:get(key).unconfirmed)
    assert(reader.competitions:get(contest) and not reader.competitions:get(contest).copied)
    equal(#reader.announcements:list(reader.platform:serverTime()), 1)
end)

test("who is only in the companion app is away for the addon, like who is offline", function()
    local world, p, author, witness = setup()
    local key = event(author)
    world:step(20)
    local saved = author.db
    world:logout(p.author)
    world:setPresence(p.author, 2)
    world:step(5)
    -- What waits for the author does not leave until the author plays again.
    witness.crafting:tick(world.now)
    assert(witness.crafting.transport.outbox:enqueue({ "X" }, p.author.guid, "for the author"))
    local mark = world.now
    local function sent()
        return world:count(mark, function(packet)
            return packet.target ~= nil and packet.target:find("^Author") ~= nil
        end)
    end
    world:step(60)
    equal(sent(), 0)
    -- Meanwhile the others hand over what the author published.
    local reader = online(world, p.reader)
    world:step(150)
    equal(assert(reader.calendar:get(key)).unconfirmed[p.author.guid], true)
    equal(sent(), 0)
    online(world, p.author, saved)
    world:step(20)
    local waiting = world:count(mark, function(packet)
        return packet.prefix == addon.OrderWire.prefix and packet.message == "X"
    end)
    equal(waiting, 1)
end)

test(
    "records of an author who is offline arrive as copies, can be used, and the author confirms them",
    function()
        local world, p, author, witness = setup()
        local key, contest = event(author), race(author)
        equal(author.announcements:save("Prova generale", 24), "announcementSaved")
        local status, tournament = author.competitions.tournaments:create(
            "Torneo di prova",
            author.platform:serverTime() + 3600,
            author.platform:serverTime() + 5 * 86400
        )
        equal(status, "tournamentSaved")
        world:step(30)
        equal(witness.calendar:respond(witness.calendar:get(key), "C", "D"), "calendarResponseSaved")
        world:step(10)
        local saved = author.db
        world:logout(p.author)
        world:step(5)
        local reader = online(world, p.reader)
        world:step(150)

        local record = assert(reader.calendar:get(key), "the event did not reach the reader")
        equal(record.unconfirmed[p.author.guid], true)
        equal(record.responses[p.witness.guid].status, "C")
        equal(reader.competitions:get(contest).copied, true)
        equal(reader.competitions.tournaments:get(tournament).copied, true)
        local at = reader.platform:serverTime()
        equal(reader.announcements:list(at)[1].text, "Prova generale")
        equal(notices(reader, "noticeEvent"), 1)

        equal(reader.calendar:respond(record, "C", "H"), "calendarResponseSaved")
        equal(reader.competitions:join(reader.competitions:get(contest), 0), "competitionJoined")
        world:step(10)
        author = online(world, p.author, saved)
        world:step(120)
        equal(record.unconfirmed, nil)
        equal(reader.calendar:get(key), record)
        equal(record.responses[reader.character].status, "C")
        equal(reader.competitions:get(contest).copied, nil)
        assert(reader.competitions:get(contest).players[reader.character])
        equal(reader.competitions.tournaments:get(tournament).copied, nil)
        equal(reader.announcements:list(at)[1].copied, nil)
        -- The author heard the answers given while away; nobody is told twice.
        equal(author.calendar:get(key).responses[reader.character].status, "C")
        assert(author.competitions:get(contest).players[reader.character])
        equal(notices(reader, "noticeEvent"), 1)
        equal(notices(reader, "noticeCompetition"), 1)
        equal(notices(reader, "noticeAnnouncement"), 1)
    end
)

test("an author who comes back tells who came while they were away", function()
    local world, p, author = setup()
    -- Nobody hears the author: the witness is away too.
    world:logout(p.witness)
    world:step(5)
    local key, contest = event(author), race(author)
    world:step(20)
    local saved = author.db
    world:logout(p.author)
    world:step(120)
    local reader = online(world, p.reader)
    world:step(100)
    equal(reader.calendar:get(key), nil)
    online(world, p.author, saved)
    world:step(70)
    assert(reader.calendar:get(key), "the event did not reach who was already online")
    assert(reader.competitions:get(contest), "the race did not reach who was already online")
    equal(reader.calendar:get(key).unconfirmed, nil)
end)

test(
    "a changed or cancelled event reaches who knew the earlier version, without touching it for good",
    function()
        local world, p, author, witness = setup()
        local reader = online(world, p.reader)
        local second = online(world, world:player("Second", 6))
        world:step(60)
        local key, contest = event(author), race(author)
        world:step(20)
        local original = reader.calendar:get(key).current
        local saved = reader.db
        world:logout(p.reader)
        world:step(100)
        local input = addon.copy(original)
        input.title = "Serata spostata"
        equal(author.calendar:save(input, author.calendar:get(key), 1), "calendarSaved")
        equal(author.competitions:cancel(author.competitions:get(contest)), "competitionCancelled")
        world:step(20)
        world:logout(p.author)
        world:step(5)
        reader = online(world, p.reader, saved)
        world:step(120)
        local record = reader.calendar:get(key)
        assert(second.calendar:get(key))
        equal(record.current.title, "Serata spostata")
        equal(record.base.current.title, original.title)
        equal(reader.competitions:get(contest).cancelled.copied, true)
        -- What the author never confirms goes, and the direct version is back.
        addon.GuildCopyRecords.forget(reader, p.author.guid)
        equal(record.current.title, original.title)
        equal(record.unconfirmed, nil)
        equal(reader.competitions:get(contest).cancelled, nil)
        assert(witness.calendar:get(key).current.title == "Serata spostata")
    end
)

test("nobody speaks for a member who is online, and unasked copies are refused", function()
    local world, p, author, witness = setup()
    local key = event(author)
    world:step(20)
    local reader = online(world, p.reader)
    world:step(60)
    local fake = addon.copy(author.calendar:get(key).current)
    fake.id, fake.title = ("b"):rep(16), "Falso"
    local fakeKey = Event.key(fake.owner, fake.id)
    -- Asked, but the author is online.
    reader.guildCopies.expected[p.witness.guid] = world.now + 100
    forge(reader, p.witness, "E", p.author.guid, CalendarWire.pack(fake))
    equal(reader.calendar:get(fakeKey), nil)
    world:logout(p.author)
    world:step(5)
    -- Not asked.
    reader.guildCopies.expected[p.witness.guid] = nil
    forge(reader, p.witness, "E", p.author.guid, CalendarWire.pack(fake))
    equal(reader.calendar:get(fakeKey), nil)
    -- A member who may not organize a race cannot be given one, and results,
    -- seals and points never travel as copies.
    reader.guildCopies.expected[p.witness.guid] = world.now + 100
    local seal = { at = 1, sequence = 0, players = 0, roster = ("0"):rep(16), reason = "" }
    local final = CompetitionWire.final({ owner = p.author.guid, id = ("c"):rep(16) }, seal)
    forge(reader, p.witness, "C", p.author.guid, final[1]:match("^D|%x+|%d+|%d+|(.*)$"))
    equal(next(reader.competitions:data() or {}), nil)
    -- One's own records are never taken from somebody else.
    fake.owner = p.reader.guid
    forge(reader, p.witness, "E", p.reader.guid, CalendarWire.pack(fake))
    equal(reader.calendar:get(Event.key(fake.owner, fake.id)), nil)
    assert(witness)
end)

test("one member cannot change what this client knows, two must agree", function()
    local world, p, author = setup()
    local second = world:player("Second", 6)
    online(world, second)
    local key = event(author)
    world:step(20)
    local reader = online(world, p.reader)
    world:step(60)
    local saved = author.db
    world:logout(p.author)
    world:step(100)
    local altered = addon.copy(reader.calendar:get(key).current)
    altered.title, altered.revision, altered.changed = "Alterato", 900, altered.changed + 1
    local copies = reader.guildCopies
    copies.expected[p.witness.guid], copies.expected[second.guid] = world.now + 200, world.now + 200
    forge(reader, p.witness, "E", p.author.guid, CalendarWire.pack(altered))
    forge(reader, p.witness, "E", p.author.guid, CalendarWire.pack(altered))
    world:step(60)
    equal(reader.calendar:get(key).current.title, "Serata di prova")
    -- Two members who agree are believed until the author is back.
    forge(reader, second, "E", p.author.guid, CalendarWire.pack(altered))
    equal(reader.calendar:get(key).current.title, "Alterato")
    online(world, p.author, saved)
    world:step(120)
    equal(reader.calendar:get(key).current.title, "Serata di prova")
    equal(reader.calendar:get(key).unconfirmed, nil)
end)

test("whatever a member already holds is recognized in a copy of any kind", function()
    local world, p, author, witness = setup()
    local at = author.platform:serverTime()
    local key = event(author)
    race(author)
    equal(author.announcements:save("Avviso", 24), "announcementSaved")
    local tournaments = author.competitions.tournaments
    equal(tournaments:create("Torneo", at + 3600, at + 5 * 86400), "tournamentSaved")
    local wish = { kind = "W", state = "open", item = 50, spell = 60, profession = 197 }
    wish.revision, wish.changed, wish.expires = 1, at, 0
    assert(author.recipes:store(p.author.guid, wish))
    author.recipes:enqueue(wish)
    local order = {
        owner = p.author.guid,
        id = ("a"):rep(16),
        revision = 1,
        generation = 0,
        status = "open",
        profession = 197,
        recipe = 12,
        item = 123,
        quantity = 1,
        method = 0,
        created = at,
        changed = at,
        expires = at + 86400,
        sent = 0,
        received = 0,
        reason = "Quest",
        notes = "",
        materials = {},
    }
    assert(author.crafting:save(order))
    author.crafting:publish(order)
    world:step(20)
    equal(author.calendar:respond(author.calendar:get(key), "C", "D"), "calendarResponseSaved")
    world:step(20)
    local elsewhere = World.new()
    local empty = online(elsewhere, elsewhere:player("Empty", 6))
    elsewhere:step(5)
    local kinds = {}
    local Records = addon.GuildCopyRecords
    local function away()
        return true
    end
    Records.each(witness, at, nil, function(item)
        for _, row in ipairs(item.bodies(away)) do
            for _, text in ipairs(Records.split(row[1], row[3])) do
                kinds[row[1]] = true
                local subject, known = Records.subject(witness, row[1], row[2], text)
                equal(known, true)
                local same, held = Records.subject(empty, row[1], row[2], text)
                equal(same, subject)
                equal(held, false)
            end
        end
    end)
    for _, kind in ipairs({ "E", "B", "A", "C", "O", "W" }) do
        assert(kinds[kind], "no copy of kind " .. kind)
    end
end)

test("a new record told in two ways is not stored, and a forged one is not passed on and goes", function()
    local world, p, author, witness = setup()
    local second = world:player("Second", 6)
    online(world, second)
    local key = event(author)
    world:step(20)
    local reader = online(world, p.reader)
    world:step(60)
    local saved = author.db
    world:logout(p.author)
    world:step(100)
    local function fake(id, title)
        local row = addon.copy(reader.calendar:get(key).current)
        row.id, row.title = id:rep(16), title
        return row, Event.key(row.owner, row.id)
    end
    local copies = reader.guildCopies
    copies.expected[p.witness.guid], copies.expected[second.guid] = world.now + 200, world.now + 200
    local one, contested = fake("c", "Uno")
    forge(reader, p.witness, "E", p.author.guid, CalendarWire.pack(one))
    forge(reader, second, "E", p.author.guid, CalendarWire.pack((fake("c", "Due"))))
    local forged, alone = fake("b", "Falso")
    forge(reader, p.witness, "E", p.author.guid, CalendarWire.pack(forged))
    equal(reader.calendar:get(alone), nil)
    world:step(60)
    equal(reader.calendar:get(contested), nil)
    -- Nobody contradicts it: it stays here until the author is back.
    assert(reader.calendar:get(alone).unconfirmed)
    local late = online(world, world:player("Late", 6))
    world:step(150)
    assert(late.calendar:get(key))
    equal(late.calendar:get(alone), nil)
    equal(witness.calendar:get(alone), nil)
    online(world, p.author, saved)
    world:step(520)
    equal(reader.calendar:get(alone), nil)
    assert(reader.calendar:get(key))
end)

test("a deleted event does not come back as a copy", function()
    local world, p, author, witness = setup()
    local reader = online(world, p.reader)
    world:step(60)
    local key = event(author)
    world:step(20)
    local saved = witness.db
    world:logout(p.witness)
    world:step(5)
    equal(author.calendar:remove(author.calendar:get(key)), "calendarRemoved")
    world:step(20)
    equal(reader.calendar:get(key), nil)
    world:logout(p.author)
    world:step(100)
    -- The witness missed the deletion and still holds the event.
    witness = online(world, p.witness, saved)
    world:step(150)
    assert(witness.calendar:get(key))
    equal(reader.calendar:get(key), nil)
end)

test("copies stay light: nothing in a quiet guild, and a bounded answer", function()
    local world, p, author = setup()
    for index = 1, 12 do
        event(author, { title = "Serata " .. index, description = ("x"):rep(200) })
    end
    world:step(60)
    world:logout(p.author)
    world:step(5)
    local mark = world.now
    local reader = online(world, p.reader)
    world:step(200)
    local count = world:count(mark, function(packet)
        return packet.prefix == Copies.prefix
    end)
    assert(count <= Copies.maxPackets + 20, "too many packets: " .. count)
    assert(next(reader.calendar:data()))
    mark = world.now
    world:step(600)
    equal(
        world:count(mark, function(packet)
            return packet.prefix == Copies.prefix
        end),
        0
    )
end)

test("public orders and recipe requests of an offline member arrive, personal orders do not", function()
    local world, p, author = setup()
    local at = author.platform:serverTime()
    local function order(id, target)
        return {
            owner = p.author.guid,
            id = id:rep(16),
            revision = 1,
            generation = 0,
            status = "open",
            profession = 197,
            recipe = 12,
            item = 123,
            quantity = 1,
            method = 0,
            created = at,
            changed = at,
            expires = at + 86400,
            sent = 0,
            received = 0,
            reason = "Quest",
            notes = "",
            materials = {},
            target = target,
        }
    end
    for _, row in ipairs({ order("a"), order("b", p.witness.guid) }) do
        assert(author.crafting:save(row))
        author.crafting:publish(row)
    end
    local wish = {
        kind = "W",
        state = "open",
        item = 50,
        spell = 60,
        profession = 197,
        revision = 1,
        changed = at,
        expires = 0,
    }
    assert(author.recipes:store(p.author.guid, wish))
    author.recipes:enqueue(wish)
    world:step(30)
    local saved = author.db
    world:logout(p.author)
    world:step(5)
    local reader = online(world, p.reader)
    world:step(90)
    local copy = assert(reader.crafting:get(p.author.guid, ("a"):rep(16)))
    equal(copy.copied, true)
    equal(reader.crafting:get(p.author.guid, ("b"):rep(16)), nil)
    equal(reader.recipes:row(p.author.guid, "W:60").copied, true)
    -- A claim sent while the requester is away stays when the copy is confirmed.
    reader.crafting.pending[addon.Order.key(p.author.guid, copy.id)] = {
        id = copy.id,
        owner = p.author.guid,
        packet = addon.OrderWire.action(copy.id, 1, "claim", { quantity = 0, row = 0 }, at),
        at = reader.platform:serverTime(),
        action = "claim",
        revision = 1,
    }
    online(world, p.author, saved)
    world:step(120)
    equal(reader.crafting:get(p.author.guid, copy.id).copied, nil)
    assert(reader.crafting:pendingFor(copy))
    equal(reader.recipes:row(p.author.guid, "W:60").copied, nil)
end)

test(
    "a changed answer and a changed recipe request reach who knew the earlier ones, when two agree",
    function()
        local world, p, author, witness = setup()
        online(world, world:player("Second", 6))
        local reader = online(world, p.reader)
        world:step(60)
        local key = event(author)
        local at = witness.platform:serverTime()
        local wish = { kind = "W", state = "open", item = 50, spell = 60, profession = 197 }
        wish.revision, wish.changed, wish.expires = 1, at, 0
        assert(witness.recipes:store(p.witness.guid, wish))
        witness.recipes:enqueue(wish)
        world:step(20)
        equal(witness.calendar:respond(witness.calendar:get(key), "C", "D"), "calendarResponseSaved")
        world:step(20)
        equal(reader.recipes:row(p.witness.guid, "W:60").revision, 1)
        local saved = reader.db
        world:logout(p.reader)
        world:step(100)
        equal(witness.calendar:respond(witness.calendar:get(key), "N", "D"), "calendarResponseSaved")
        wish = addon.copy(wish)
        wish.revision, wish.changed = 2, witness.platform:serverTime()
        assert(witness.recipes:store(p.witness.guid, wish))
        witness.recipes:enqueue(wish)
        world:step(20)
        world:logout(p.witness)
        world:step(5)
        reader = online(world, p.reader, saved)
        world:step(150)
        local answers = reader.calendar:get(key).responses
        local answer = answers[p.witness.guid]
        equal(answer.status, "N")
        equal(answer.copied, true)
        equal(answer.base.status, "C")
        equal(reader.recipes:row(p.witness.guid, "W:60").revision, 2)
        equal(reader.recipes:row(p.witness.guid, "W:60").copied, true)
        -- What the member does not confirm goes, and what was heard directly is back.
        addon.GuildCopyRecords.forget(reader, p.witness.guid)
        equal(answers[p.witness.guid].status, "C")
        equal(reader.recipes:row(p.witness.guid, "W:60").revision, 1)
        -- One member alone changes neither.
        reader.guildCopies.held, reader.guildCopies.order = {}, {}
        reader.guildCopies.expected[p.author.guid] = world.now + 200
        local where = p.author.guid .. "," .. reader.calendar:get(key).current.id
        local changed = ("R,%s,%d,%d,N,D"):format(p.witness.guid, answer.revision, answer.at)
        forge(reader, p.author, "B", p.author.guid, where .. ";" .. changed)
        forge(reader, p.author, "W", p.witness.guid, "W;" .. addon.RecipeExchangeModel.encode(wish))
        equal(#reader.guildCopies.order, 2)
        world:step(60)
        equal(reader.guildCopies.unsettled, false)
        equal(answers[p.witness.guid].status, "C")
        equal(reader.recipes:row(p.witness.guid, "W:60").revision, 1)
    end
)

test("a decision that its author never confirms is found among the direct ones", function()
    local world, p, author = setup()
    local reader = online(world, p.reader)
    local members = {}
    for index = 1, 6 do
        members[index] = world:player("Member" .. string.char(64 + index), 6)
        online(world, members[index])
    end
    world:step(60)
    local key = event(author, { capacity = 7 })
    world:step(20)
    for _, player in ipairs(members) do
        equal(player.core.calendar:respond(player.core.calendar:get(key), "C", "D"), "calendarResponseSaved")
    end
    world:step(20)
    for _, player in ipairs(members) do
        equal(author.calendar:decide(author.calendar:get(key), player.guid, "P"), "calendarLineupSaved")
    end
    world:step(20)
    local decisions = reader.calendar:get(key).decisions
    -- Whatever the order in which the table is read, one of them comes before the last.
    for _, player in ipairs(members) do
        local row = assert(decisions[player.guid])
        row.copied = true
        local found = false
        addon.GuildCopyRecords.each(reader, reader.platform:serverTime(), nil, function(item)
            found = found or item.kind == "B" and item.waiting[p.author.guid] or false
        end)
        equal(found, true)
        row.copied = nil
    end
end)
