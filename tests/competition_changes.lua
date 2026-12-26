local addon, World, equal, test = ...
local Model, Codec = addon.CompetitionModel, addon.CompetitionWire

local function draft(core, changes)
    local row = {
        title = "Gara di prova",
        description = "Regole iniziali",
        prize = "Premio manuale",
        start = core.platform:serverTime() + 90,
        duration = 5,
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
    return row
end

local function create(core, changes)
    local status, key = core.competitions:create(draft(core, changes))
    equal(status, "competitionSaved")
    return assert(key)
end

local function changes(event, values)
    local row = {}
    for _, key in ipairs(Model.editable) do
        row[key] = event[key]
    end
    for key, value in pairs(values or {}) do
        row[key] = value
    end
    return row
end

local function setTime(world, core, at)
    world.now = world.now + at - core.platform:serverTime()
    world:step(2)
end

local function notices(core, key)
    local total = 0
    for _, entry in
        ipairs(addon.Notifications.list(core.settings, core.character, core.platform:serverTime()))
    do
        if entry.key == key then
            total = total + 1
        end
    end
    return total
end

local function inject(core, packet, sender)
    core:receive(Codec.prefix, core.release:encode(packet), "GUILD", sender.name)
end

local function injectFrames(core, frames, sender)
    for _, frame in ipairs(frames) do
        inject(core, frame, sender)
    end
end

local function setup(count)
    local world = World.new()
    local names = { "Organizer", "Participant", "Observer", "Moderator" }
    local orders = { 1, 6, 6, 2 }
    local players, cores = {}, {}
    for index = 1, count do
        players[index] = world:player(names[index], orders[index])
        cores[index] = world:connect(players[index])
    end
    world:step(8)
    return world, players, cores
end

test("a participant withdraws before the start, converges everywhere and may join again", function()
    local world, p, c = setup(3)
    local a, b, o = c[1], c[2], c[3]
    local key = create(a)
    world:step(8)
    equal(b.competitions:leave(b.competitions:get(key)), "competitionDenied")
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    assert(a.competitions:get(key).players[p[2].guid])
    equal(b.competitions:leave(b.competitions:get(key)), "competitionLeft")
    world:step(8)
    for _, core in ipairs({ a, b, o }) do
        local record = core.competitions:get(key)
        equal(record.players[p[2].guid], nil)
        equal(record.departed[p[2].guid].revision, 2)
    end
    -- A replay of the original enrolment cannot undo the withdrawal.
    inject(
        a,
        Codec.action("J", a.competitions:get(key).event, ("0|%d|1"):format(a.platform:serverTime())),
        p[2]
    )
    equal(a.competitions:get(key).players[p[2].guid], nil)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    for _, core in ipairs({ a, b, o }) do
        local record = core.competitions:get(key)
        equal(record.players[p[2].guid].revision, 3)
        equal(record.departed[p[2].guid], nil)
    end
end)

test("a departure after the start is final, keeps entries and leaves the final standings", function()
    local world, p, c = setup(3)
    local a, b, o = c[1], c[2], c[3]
    local key = create(a)
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    equal(o.competitions:join(o.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    local rec = a.competitions:get(key)
    setTime(world, a, rec.event.start + 1)
    local now = a.platform:serverTime()
    equal(a.competitions:score(rec, p[2].guid, 77, 3, "Conferma", now, 41), "competitionSaved")
    equal(a.competitions:score(rec, p[3].guid, 77, 1, "Conferma", now, 41), "competitionSaved")
    world:step(8)
    equal(b.competitions:leave(b.competitions:get(key)), "competitionLeft")
    world:step(8)
    for _, core in ipairs({ a, b, o }) do
        local record = core.competitions:get(key)
        equal(record.head, 2)
        equal(record.players[p[2].guid], nil)
        local board = Model.board(record)
        equal(#board, 1)
        equal(board[1].key, p[3].guid)
    end
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionDenied")
    inject(a, Codec.action("J", rec.event, ("0|%d|9"):format(a.platform:serverTime())), p[2])
    equal(rec.players[p[2].guid], nil)
    now = a.platform:serverTime()
    equal(a.competitions:score(rec, p[2].guid, 77, 1, "Dopo l'abbandono", now, 41), "competitionDenied")
    setTime(world, a, Model.finish(rec.event) + Model.reconciliation)
    equal(a.competitions:finalize(rec, nil, ""), "competitionFinalized")
    world:step(10)
    for _, core in ipairs({ a, b, o }) do
        local result = assert(core.guild.competitionResults[key])
        equal(result.participants[p[2].guid], nil)
        assert(result.participants[p[3].guid].won)
    end
end)

test("team points earned before a late departure stay with the team", function()
    local world, p, c = setup(3)
    local a, b, o = c[1], c[2], c[3]
    local key = create(a, { teams = 2 })
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 1), "competitionJoined")
    equal(o.competitions:join(o.competitions:get(key), 1), "competitionJoined")
    equal(a.competitions:join(a.competitions:get(key), 2), "competitionJoined")
    world:step(8)
    local rec = a.competitions:get(key)
    setTime(world, a, rec.event.start + 1)
    local now = a.platform:serverTime()
    equal(a.competitions:score(rec, p[2].guid, 77, 2, "Conferma", now, 41), "competitionSaved")
    equal(a.competitions:score(rec, p[1].guid, 77, 1, "Conferma", now, 41), "competitionSaved")
    world:step(8)
    equal(b.competitions:leave(b.competitions:get(key)), "competitionLeft")
    world:step(8)
    local board = Model.board(o.competitions:get(key))
    equal(board[1].key, 1)
    equal(board[1].total, 20)
    equal(board[1].count, 1)
    equal(#Model.board(o.competitions:get(key), true), 2)
end)

test("only the member or the organizer can record a departure and recovery repairs a missed one", function()
    local world, p, c = setup(3)
    -- The questions of the login are over: nothing repairs a loss alone.
    world:step(60)
    local a, b, o = c[1], c[2], c[3]
    local key = create(a)
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    local event = a.competitions:get(key).event
    local forged = Codec.action("Q", event, ("%s|%d|5"):format(p[2].guid, a.platform:serverTime()))
    inject(a, forged, p[3])
    assert(a.competitions:get(key).players[p[2].guid])
    world.drop = function(packet)
        return packet.prefix == Codec.prefix and packet.message:match("^Q|") and packet.channel == "GUILD"
    end
    equal(b.competitions:leave(b.competitions:get(key)), "competitionLeft")
    world:step(4)
    world.drop = nil
    -- The organizer missed the guild packet; the participant's recovery reply
    -- repairs it, and the organizer then relays it to the observer.
    assert(a.competitions:get(key).players[p[2].guid])
    a.competitions:touch()
    world:step(10)
    equal(a.competitions:get(key).players[p[2].guid], nil)
    assert(o.competitions:get(key).players[p[2].guid])
    o.competitions:touch()
    world:step(10)
    equal(o.competitions:get(key).players[p[2].guid], nil)
    -- A stale organizer relay with an old revision is ignored.
    inject(o, Codec.action("P", event, ("%s|0|%d|1"):format(p[2].guid, event.created + 1)), p[1])
    equal(o.competitions:get(key).players[p[2].guid], nil)
end)

test("the organizer edits a competition before the start and participants are told", function()
    local world, _, c = setup(3)
    local a, b, o = c[1], c[2], c[3]
    local key = create(a)
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    local rec = a.competitions:get(key)
    local start = rec.event.start + 600
    equal(a.competitions:edit(rec, changes(rec.event)), "competitionUnchanged")
    equal(
        a.competitions:edit(rec, changes(rec.event, { start = a.platform:serverTime() - 1 })),
        "competitionInvalid"
    )
    equal(
        a.competitions:edit(
            rec,
            changes(rec.event, {
                title = "Gara rinviata",
                start = start,
                duration = 30,
                zone = 42,
                rules = { { id = 77, points = 5 }, { id = 78, points = 2 } },
            })
        ),
        "competitionEdited"
    )
    world:step(10)
    for _, core in ipairs({ a, b, o }) do
        local event = core.competitions:get(key).event
        equal(event.revision, 1)
        equal(event.title, "Gara rinviata")
        equal(event.start, start)
        equal(event.duration, 30)
        equal(event.zone, 42)
        equal(Model.rule(event, 78), 2)
        equal(event.kind, 5)
        local rows = core.competitions:calendarRows(0, 4294967295)
        equal(rows[1].record.current.title, "Gara rinviata")
        equal(rows[1].record.current.start, start)
    end
    equal(notices(b, "noticeCompetitionChanged"), 1)
    equal(notices(o, "noticeCompetitionChanged"), 0)
    equal(notices(a, "noticeCompetitionChanged"), 0)
    equal(a.competitions:edit(rec, changes(rec.event, { description = "Solo testo" })), "competitionEdited")
    world:step(10)
    equal(b.competitions:get(key).event.description, "Solo testo")
    equal(b.competitions:get(key).event.revision, 2)
    equal(notices(b, "noticeCompetitionChanged"), 1)
end)

test("teams and the level range change before the start without excluding enrolled members", function()
    local world, p, c = setup(3)
    local a, b, o = c[1], c[2], c[3]
    local function level(player, value)
        player.level = value
        for _, core in ipairs(c) do
            core.roster.members[player.guid].level = value
        end
    end
    level(p[2], 30)
    level(p[3], 15)
    local key = create(a, { teams = 2, minimum = 10, maximum = 40 })
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 2), "competitionJoined")
    world:step(8)
    local rec = a.competitions:get(key)
    -- Fewer teams would orphan the member's team 2; individual play too.
    equal(a.competitions:edit(rec, changes(rec.event, { teams = 0 })), "competitionEnrolmentKept")
    -- A range that leaves the member's level out is refused.
    equal(a.competitions:edit(rec, changes(rec.event, { minimum = 35 })), "competitionEnrolmentKept")
    equal(a.competitions:edit(rec, changes(rec.event, { maximum = 25 })), "competitionEnrolmentKept")
    -- Invalid combinations follow the creation rules.
    equal(a.competitions:edit(rec, changes(rec.event, { teams = 1 })), "competitionInvalid")
    equal(a.competitions:edit(rec, changes(rec.event, { minimum = 50, maximum = 40 })), "competitionInvalid")
    equal(
        a.competitions:edit(rec, changes(rec.event, { teams = 3, minimum = 20, maximum = 0 })),
        "competitionEdited"
    )
    world:step(10)
    for _, core in ipairs({ a, b, o }) do
        local event = core.competitions:get(key).event
        equal(event.teams, 3)
        equal(event.minimum, 20)
        equal(event.maximum, 0)
    end
    equal(notices(b, "noticeCompetitionChanged"), 1)
    -- An observer below the new minimum can no longer join.
    equal(o.competitions:join(o.competitions:get(key), 3), "competitionDenied")
    -- From the start teams and levels are locked.
    setTime(world, a, rec.event.start + 1)
    equal(a.competitions:edit(rec, changes(rec.event, { teams = 4 })), "competitionEditLocked")
    equal(a.competitions:edit(rec, changes(rec.event, { maximum = 60 })), "competitionEditLocked")
end)

test("after the start the rules are locked and the title, the texts and the duration can change", function()
    local world, p, c = setup(3)
    local a, b = c[1], c[2]
    local key = create(a)
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    local rec = a.competitions:get(key)
    setTime(world, a, rec.event.start + 1)
    equal(
        a.competitions:score(rec, p[2].guid, 77, 1, "Conferma", a.platform:serverTime(), 41),
        "competitionSaved"
    )
    world:step(6)
    for _, values in ipairs({
        { rules = { { id = 77, points = 50 } } },
        { zone = 42 },
        { teams = 2 },
        { maximum = 60 },
        { hidden = true },
        { start = a.platform:serverTime() + 600 },
    }) do
        equal(a.competitions:edit(rec, changes(rec.event, values)), "competitionEditLocked")
    end
    equal(
        a.competitions:edit(rec, changes(rec.event, { description = "Nuove note", prize = "Due premi" })),
        "competitionEdited"
    )
    world:step(10)
    local remote = b.competitions:get(key).event
    equal(remote.prize, "Due premi")
    equal(remote.description, "Nuove note")
    equal(notices(b, "noticeCompetitionChanged"), 0)
    -- A new end before the results on their way is refused; a longer race is
    -- told to who plays.
    equal(a.competitions:edit(rec, changes(rec.event, { duration = 1 })), "competitionInvalid")
    equal(
        a.competitions:edit(rec, changes(rec.event, { duration = 8, title = "Altro titolo" })),
        "competitionEdited"
    )
    world:step(10)
    equal(b.competitions:get(key).event.duration, 8)
    equal(b.competitions:get(key).event.title, "Altro titolo")
    equal(notices(b, "noticeCompetitionChanged"), 1)
    -- A forged structural revision after the start is refused on receipt.
    local forged = Model.revise(rec.event, changes(rec.event, { rules = { { id = 77, points = 99 } } }))
    forged.revision, forged.edited = rec.event.revision + 1, a.platform:serverTime()
    injectFrames(b, Codec.revision(forged), p[1])
    equal(Model.rule(b.competitions:get(key).event, 77), 10)
    setTime(world, a, Model.finish(rec.event) + Model.reconciliation)
    -- Once the time is over the end and the Scaglie are fixed too.
    equal(a.competitions:edit(rec, changes(rec.event, { duration = 60 })), "competitionEditLocked")
    equal(a.competitions:edit(rec, changes(rec.event, { prizes = { 9, 0, 0 } })), "competitionEditLocked")
    equal(a.competitions:finalize(rec, nil, ""), "competitionFinalized")
    equal(a.competitions:edit(rec, changes(rec.event, { prize = "Tardi" })), "competitionDenied")
end)

test("the newest revision wins and only the organizer or a moderator may edit", function()
    local world, p, c = setup(4)
    world:step(60)
    local a, b, o, m = c[1], c[2], c[3], c[4]
    local key = create(a)
    world:step(8)
    local held = {}
    world.drop = function(packet)
        if packet.prefix == Codec.prefix and packet.message:match("^D|") and packet.from == p[1] then
            held[#held + 1] = packet.message
            return true
        end
    end
    local rec = a.competitions:get(key)
    equal(a.competitions:edit(rec, changes(rec.event, { title = "Prima" })), "competitionEdited")
    world:step(6)
    local first = held
    held = {}
    equal(a.competitions:edit(rec, changes(rec.event, { title = "Seconda" })), "competitionEdited")
    world:step(6)
    world.drop = nil
    assert(#first > 0 and #held > 0)
    injectFrames(b, held, p[1])
    injectFrames(b, first, p[1])
    equal(b.competitions:get(key).event.title, "Seconda")
    equal(b.competitions:get(key).event.revision, 2)
    -- A revision from an ordinary member is ignored.
    local forged = Model.revise(rec.event, changes(rec.event, { title = "Falsa" }))
    forged.revision, forged.edited = 9, a.platform:serverTime()
    injectFrames(o, Codec.revision(forged), p[2])
    equal(o.competitions:get(key).event.title, "Gara di prova")
    equal(
        o.competitions:edit(o.competitions:get(key), changes(rec.event, { title = "Falsa" })),
        "competitionDenied"
    )
    m.competitions:touch()
    world:step(10)
    equal(
        m.competitions:edit(m.competitions:get(key), changes(rec.event, { title = "Moderata" })),
        "competitionEdited"
    )
    world:step(8)
    equal(rec.event.title, "Moderata")
    equal(o.competitions:get(key).event.title, "Moderata")
    equal(m.competitions:cancel(m.competitions:get(key)), "competitionCancelled")
    world:step(8)
    assert(a.competitions:get(key).cancelled)
    equal(a.competitions:edit(rec, changes(rec.event, { title = "Dopo" })), "competitionDenied")
    -- A revision issued after the cancellation is refused on receipt.
    forged.edited, forged.owner = a.platform:serverTime() + 1, p[1].guid
    injectFrames(o, Codec.revision(forged), p[1])
    equal(o.competitions:get(key).event.title, "Moderata")
end)

test("a late client receives the current revision and a missed intermediate one", function()
    local world = World.new()
    local organizer, late = world:player("Organizer", 1), world:player("Late", 6)
    local a = world:connect(organizer)
    world:step(8)
    local key = create(a)
    local rec = a.competitions:get(key)
    equal(
        a.competitions:edit(rec, changes(rec.event, { start = rec.event.start + 3600 })),
        "competitionEdited"
    )
    equal(a.competitions:edit(rec, changes(rec.event, { duration = 45 })), "competitionEdited")
    world:step(4)
    local b = world:connect(late)
    world:step(8)
    b.competitions:touch()
    world:step(12)
    local event = assert(b.competitions:get(key)).event
    equal(event.start, rec.event.start)
    equal(event.duration, 45)
    equal(event.revision, 2)
end)

test("revision and departure packets round-trip and malformed ones are refused", function()
    local _, p, c = setup(1)
    local a = c[1]
    local key = create(a)
    local rec = a.competitions:get(key)
    local row = Model.revise(rec.event, changes(rec.event, { title = "A | b %", prize = "" }))
    row.revision, row.edited = 3, a.platform:serverTime()
    local frames = Codec.revision(row)
    equal(#frames, 1)
    local body = assert(frames[1]:match("^D|[^|]+|%d+|%d+|(.*)$"))
    local now = a.platform:serverTime()
    local decoded = assert(Codec.unpack(body, now))
    equal(decoded.packet, "V")
    equal(decoded.title, "A | b %")
    equal(decoded.revision, 3)
    equal(decoded.rules[1].id, 77)
    equal(decoded.teams, 0)
    equal(decoded.minimum, 0)
    equal(decoded.maximum, 0)
    equal(Codec.unpack(body:gsub("|0|0|0$", "|1|0|0"), now), nil)
    equal(Codec.unpack(body:gsub("|0|0|0$", "|2|50|40"), now), nil)
    equal(Codec.unpack(body:gsub("|0|0|0$", ""), now), nil)
    equal(Codec.unpack(body:gsub("^V|", "V|x"), now), nil)
    equal(Codec.unpack(body .. "|extra", now), nil)
    local lead, action =
        Codec.decodeAction(Codec.action("Q", rec.event, ("%s|%d|4"):format(p[1].guid, now)), now)
    equal(lead, "Q")
    equal(action.target, p[1].guid)
    equal(action.revision, 4)
    equal(Codec.decodeAction(Codec.action("Q", rec.event, ("nobody|%d|4"):format(now)), now), nil)
    equal(Codec.decodeAction(Codec.action("Q", rec.event, ("%s|%d|0"):format(p[1].guid, now)), now), nil)
end)

test("the administrator seals a public competition its organizer left or never sealed", function()
    local world = World.new()
    local leader = world:player("Leader", 1)
    local organizer = world:player("Organizer", 2)
    local member = world:player("Participant", 6)
    local observer = world:player("Observer", 6)
    local muzio = world:administrator(world:player("Muzio Visconti", 6))
    local l, a, b, o, m =
        world:connect(leader),
        world:connect(organizer),
        world:connect(member),
        world:connect(observer),
        world:connect(muzio)
    world:step(8)
    local key = create(a)
    local hidden = create(a, { hidden = true, title = "Gara nascosta" })
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    equal(b.competitions:join(b.competitions:get(hidden), 0), "competitionJoined")
    world:step(8)
    local rec = a.competitions:get(key)
    setTime(world, a, rec.event.start + 1)
    local now = a.platform:serverTime()
    equal(a.competitions:score(rec, member.guid, 77, 2, "Conferma", now, 41), "competitionSaved")
    world:step(8)
    equal(m.competitions:get(key).head, 1)
    -- The organizer leaves the guild before sealing.
    organizer.guild = nil
    a:invalidate(true)
    for _, core in ipairs({ l, b, o, m }) do
        core:rosterChanged(true)
    end
    world:step(16)
    setTime(world, m, Model.finish(rec.event) + 1)
    local record = assert(m.competitions:get(key))
    equal(m.competitions:finalize(record, nil, ""), "competitionReconciling")
    setTime(world, m, Model.finish(rec.event) + Model.reconciliation)
    -- Only the administrator may seal for the organizer, and a forged seal
    -- from another member is refused.
    equal(o.competitions:finalize(o.competitions:get(key), nil, ""), "competitionDenied")
    local forged = {
        packet = "F",
        sequence = 1,
        players = 1,
        roster = Model.rosterDigest(record.players),
        at = m.platform:serverTime(),
        reason = "",
    }
    injectFrames(b, Codec.final(record.event, forged), observer)
    equal(b.competitions:get(key).seal, nil)
    -- A hidden ledger stays with the organizer until the seal, so the
    -- administrator cannot seal it (owner, 2026-12-22), and receivers refuse
    -- such a seal from him.
    local secret = assert(m.competitions:get(hidden))
    equal(m.competitions:finalize(secret, nil, ""), "competitionDenied")
    injectFrames(
        b,
        Codec.final(secret.event, {
            sequence = 0,
            players = 1,
            roster = Model.rosterDigest(secret.players),
            at = m.platform:serverTime(),
            reason = "",
        }),
        muzio
    )
    equal(b.competitions:get(hidden).seal, nil)
    -- The observer is offline during the seal and recovers it from Muzio.
    local saved = o.db
    world:logout(observer)
    world:step(4)
    equal(m.competitions:finalize(record, nil, ""), "competitionFinalized")
    world:step(10)
    observer.presence = 1
    o = world:connect(observer, saved)
    world:step(40)
    for _, core in ipairs({ l, b, o, m }) do
        local sealed = core.competitions:get(key)
        equal(sealed.seal.actor, muzio.guid)
        local result = assert(core.guild.competitionResults[key])
        assert(result.participants[member.guid].won)
    end
    -- Cancellation stays final: one issued before the end voids the seal.
    local cancel = Codec.action("X", record.event, tostring(Model.finish(record.event) - 1))
    inject(b, cancel, leader)
    assert(b.competitions:get(key).cancelled)
    equal(b.competitions:get(key).seal, nil)
    equal(b.guild.competitionResults[key], nil)
end)

test("the administrator may also seal when the organizer stays but never seals", function()
    local world = World.new()
    world:connect(world:player("Leader", 1))
    local organizer = world:player("Organizer", 2)
    local member = world:player("Participant", 6)
    local muzio = world:administrator(world:player("Muzio Visconti", 6))
    local a, b, m = world:connect(organizer), world:connect(member), world:connect(muzio)
    world:step(8)
    local key = create(a)
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    local rec = a.competitions:get(key)
    setTime(world, a, Model.finish(rec.event) + Model.reconciliation)
    equal(m.competitions:finalize(m.competitions:get(key), nil, ""), "competitionFinalized")
    world:step(10)
    equal(a.competitions:get(key).seal.actor, muzio.guid)
    equal(a.competitions:finalize(rec, nil, ""), "competitionDenied")
    assert(a.guild.competitionResults[key])
end)

test("results sent after a final departure are refused once instead of being sent forever", function()
    local world, p, c = setup(2)
    local a, b = c[1], c[2]
    local key = create(a, { kind = 3 })
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    local rec = a.competitions:get(key)
    setTime(world, a, rec.event.start + 20)
    local mine = b.competitions:get(key)
    -- The departure reaches the organizer before the last result.
    local at = b.platform:serverTime()
    equal(b.competitions:leave(mine), "competitionLeft")
    world:step(8)
    assert(b.competitions:submitNative(mine, 77, 1, at, "late"))
    world:step(40)
    equal(rec.head, 0)
    equal(rec.players[p[2].guid], nil)
    equal(next(mine.pending), nil)
    local pending, accepted, rejected = b.competitions:submissionStatus(mine)
    equal(pending + accepted, 0)
    equal(rejected, 1)
end)

test("a result waits for an offline organizer and slows down when nobody answers", function()
    local world, p, c = setup(2)
    local a, b = c[1], c[2]
    local key = create(a, { kind = 3, duration = 120 })
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    setTime(world, a, a.competitions:get(key).event.start + 20)
    local mine, sent = b.competitions:get(key), 0
    local transport = b.competitions.transport
    local enqueue = transport.enqueue
    transport.enqueue = function(self, frames, recipient, ...)
        if recipient == p[1].guid and frames[1]:sub(1, 1) == "N" then
            sent = sent + 1
            return true
        end
        return enqueue(self, frames, recipient, ...)
    end
    local at = b.platform:serverTime()
    assert(b.competitions:submitNative(mine, 77, 1, at, "waiting"))
    local organizer = b.roster.members[p[1].guid]
    local presence = organizer.presence
    organizer.presence = "memberStatusOffline"
    b.competitions:retryPending(at)
    equal(sent, 0)
    organizer.presence = presence
    -- Without an answer: five close tries, then farther and farther apart.
    for second = 0, 600 do
        b.competitions:retryPending(at + second)
    end
    assert(sent >= 8 and sent <= 12, sent)
    -- The organizer's addon starts: the next try is close again.
    local before = sent
    b.competitions:recover(p[1].guid, b.platform:time(), at + 600)
    b.competitions:retryPending(at + 612)
    equal(sent, before + 1)
    transport.enqueue = enqueue
end)
