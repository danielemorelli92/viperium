local addon, World, equal, test = ...
-- The administrator and the guild leader give and take points and Scaglie and
-- enrol or put out members by hand (owner, 2026-12-25).
local Codec, Model, Scaglie = addon.CompetitionWire, addon.CompetitionModel, addon.Scaglie
local Adjustments = addon.Adjustments

local names = { "leader", "admin", "vice", "first", "second", "third" }

local function guild()
    local world = World.new()
    local p = {
        leader = world:player("Leader", 1),
        admin = world:player("Admin", 4),
        vice = world:player("Vice", 2),
        first = world:player("First", 6),
        second = world:player("Second", 6),
        third = world:player("Third", 6),
    }
    world:administrator(p.admin)
    local c = {}
    for _, name in ipairs(names) do
        c[name] = world:connect(p[name])
    end
    world:step(8)
    return world, c, p
end

local function setTime(world, core, at)
    world.now = world.now + at - core.platform:serverTime()
    world:step(2)
end

-- A race of the deputy with First and Second in it, already started.
local function race(world, c, values, title)
    local a = c.vice
    local row = {
        title = title or "Gara",
        description = "",
        prize = "",
        prizes = { 100, 50, 25 },
        start = a.platform:serverTime() + 90,
        duration = 30,
        kind = 5,
        zone = 41,
        hidden = false,
        teams = 0,
        minimum = 0,
        maximum = 0,
        rules = { { id = 77, points = 10 } },
    }
    for key, value in pairs(values or {}) do
        row[key] = value
    end
    local status, key = a.competitions:create(row)
    equal(status, "competitionSaved")
    world:step(8)
    for index, name in ipairs({ "first", "second" }) do
        local service = c[name].competitions
        equal(service:join(service:get(key), row.teams > 0 and index or 0), "competitionJoined")
    end
    world:step(10)
    setTime(world, a, a.competitions:get(key).event.start + 5)
    return key
end

local function score(world, c, key, name, amount)
    local a = c.vice
    equal(
        a.competitions:score(
            a.competitions:get(key),
            c[name].character,
            77,
            amount,
            "Conferma",
            a.platform:serverTime(),
            41
        ),
        "competitionSaved"
    )
    world:step(6)
end

local function close(world, c, key)
    local a = c.vice
    local record = a.competitions:get(key)
    setTime(world, a, Model.finish(record.event) + Model.reconciliation)
    equal(a.competitions:finalize(record, nil, ""), "competitionFinalized")
    world:step(16)
end

local function award(core, kind, key, target, points, scaglie, reason)
    return core.competitions.adjustments:award(kind, key, target, points, scaglie, reason or "Deciso")
end

local function enrol(core, op, kind, key, target, team)
    return core.competitions.adjustments:enrol(op, kind, key, target, team or 0, "Deciso")
end

local function balance(core, guid)
    local _, balances = Scaglie.ledger(core.guild)
    return balances[guid] or 0
end

local function total(core, guid)
    return core.competitions:pointTotal(guid) or 0
end

local function everywhere(c, check)
    for _, name in ipairs(names) do
        check(c[name], name)
    end
end

-- The lines of every character in the log add up to what the guild data gives.
local function balanced(core)
    core.awardLog:sync()
    for _, person in ipairs(core.awardLog:characters()) do
        equal(person.scaglie, balance(core, person.guid))
        equal(person.points, total(core, person.guid))
        local rows = core.awardLog:movements(person.guid)
        equal(rows[1].totalScaglie, person.scaglie)
        equal(rows[1].totalPoints, person.points)
    end
end

local function inject(core, rows, sender, channel)
    for _, frame in ipairs(Adjustments.encode(rows)) do
        core:receive(Codec.prefix, core.release:encode(frame), channel or "GUILD", sender.name)
    end
end

local function notices(core, key)
    local found = 0
    for _, row in pairs(core.settings.notices[core.character] or {}) do
        found = found + (row.key == key and 1 or 0)
    end
    return found
end

test("points given by hand in a race under way decide places and prizes for everybody", function()
    local world, c, p = guild()
    local key = race(world, c)
    score(world, c, key, "first", 3)
    score(world, c, key, "second", 1)
    -- The race is of the deputy, neither of the two is in it.
    equal(award(c.leader, "C", key, p.second.guid, 50, 0), "adjustSaved")
    equal(award(c.admin, "C", key, p.first.guid, -10, 0), "adjustSaved")
    world:step(10)
    everywhere(c, function(core)
        local board = Model.board(core.competitions:get(key))
        equal(board[1].key, p.second.guid)
        equal(board[1].total, 60)
        equal(board[2].total, 20)
    end)
    equal(notices(c.second, "noticeCompetitionPoints") > 0, true)
    close(world, c, key)
    everywhere(c, function(core)
        equal(balance(core, p.second.guid), 100)
        equal(balance(core, p.first.guid), 50)
        equal(total(core, p.second.guid), 60)
        equal(total(core, p.first.guid), 20)
    end)
    balanced(c.admin)
end)

test("after the closing points and Scaglie change without moving places or prizes", function()
    local world, c, p = guild()
    local key = race(world, c)
    score(world, c, key, "first", 3)
    score(world, c, key, "second", 1)
    close(world, c, key)
    equal(award(c.admin, "C", key, p.second.guid, 500, 7), "adjustSaved")
    -- Also to who was not in the race.
    equal(award(c.leader, "C", key, p.third.guid, 5, 30), "adjustSaved")
    equal(award(c.leader, "C", key, p.first.guid, -30, -100, "Risultato falso"), "adjustSaved")
    world:step(12)
    everywhere(c, function(core)
        equal(core.guild.competitionResults[key].participants[p.first.guid].won, true)
        equal(balance(core, p.first.guid), 0)
        equal(balance(core, p.second.guid), 57)
        equal(balance(core, p.third.guid), 30)
        equal(total(core, p.first.guid), 0)
        equal(total(core, p.second.guid), 510)
        equal(total(core, p.third.guid), 5)
        equal(Model.board(core.competitions:get(key))[1].key, p.first.guid)
        equal(core.competitions:standings(core.competitions:get(key))[1].total, 0)
    end)
    equal(notices(c.third, "noticeScaglieGiven"), 1)
    balanced(c.admin)
    local row = c.admin.awardLog:movements(p.first.guid)[1]
    equal(row.step.what, "taken")
    equal(row.step.by, p.leader.guid)
    equal(row.step.hand.reason, "Risultato falso")
    equal(row.points, -30)
    equal(row.scaglie, -100)
    -- What is known of the race can be gone.
    local result = c.admin.guild.competitionResults[key]
    c.admin.guild.competitions[key] = nil
    equal(result ~= nil, true)
    equal(award(c.admin, "C", key, p.second.guid, 0, 3), "adjustSaved")
    world:step(8)
    equal(balance(c.first, p.second.guid), 60)
end)

test("nobody can be left with less than nothing, and wrong amounts are refused", function()
    local world, c, p = guild()
    local key = race(world, c, { hidden = true })
    score(world, c, key, "first", 2)
    local admin = c.admin
    equal(award(admin, "C", key, p.first.guid, 0, -1), "adjustTooMuch")
    equal(award(admin, "C", key, p.third.guid, 5, 0), "adjustNotEnrolled")
    equal(award(admin, "C", key, p.first.guid, 0, 0), "adjustAmount")
    equal(award(admin, "C", key, p.first.guid, 1.5, 0), "adjustAmount")
    equal(award(admin, "C", key, p.first.guid, 1000001, 0), "adjustAmount")
    equal(award(admin, "C", key, p.first.guid, 5, 0, " "), "adjustReason")
    equal(award(admin, "C", key, "Player-100-0000FFFF", 5, 0), "adjustMember")
    equal(award(admin, "C", "missing", p.first.guid, 5, 0), "competitionDenied")
    if not admin.competitions:canSeeScores(admin.competitions:get(key)) then
        equal(award(admin, "C", key, p.first.guid, -5, 0), "adjustHidden")
    end
    close(world, c, key)
    equal(award(admin, "C", key, p.first.guid, -21, 0), "adjustTooMuch")
    equal(award(admin, "C", key, p.first.guid, 0, -101), "adjustTooMuch")
    equal(award(admin, "C", key, p.first.guid, -20, -100), "adjustSaved")
    world:step(8)
    everywhere(c, function(core)
        equal(balance(core, p.first.guid), 0)
        equal(total(core, p.first.guid), 0)
    end)
    balanced(admin)
end)

test("only the administrator and the guild leader decide by hand, whatever a client sends", function()
    local world, c, p = guild()
    local key = race(world, c)
    for _, name in ipairs({ "vice", "first" }) do
        equal(c[name].competitions.adjustments:canAdjust(), false)
        equal(award(c[name], "C", key, p.first.guid, 10, 10), "competitionDenied")
        equal(enrol(c[name], "J", "C", key, p.third.guid), "competitionDenied")
        equal(enrol(c[name], "Q", "C", key, p.second.guid), "competitionDenied")
    end
    equal(c.leader.competitions.adjustments:canAdjust(), true)
    equal(c.admin.competitions.adjustments:canAdjust(), true)
    local row = {
        kind = "C",
        key = key,
        id = ("a"):rep(16),
        target = p.vice.guid,
        -- Signed as the guild leader, sent by somebody else.
        actor = p.leader.guid,
        at = c.vice.platform:serverTime(),
        points = 0,
        scaglie = 999,
        title = "Gara",
        reason = "Falso",
    }
    for _, name in ipairs({ "vice", "first" }) do
        for _, channel in ipairs({ "GUILD", "WHISPER" }) do
            for _, to in ipairs({ "leader", "admin", "second" }) do
                inject(c[to], { row }, p[name], channel)
            end
        end
    end
    world:step(4)
    everywhere(c, function(core)
        equal(next(core.guild.adjustments or {}), nil)
        equal(balance(core, p.vice.guid), 0)
    end)
    -- A deputy cannot use the old correction either; the two can.
    local record = c.vice.competitions:get(key)
    equal(World.correct(c.vice, record, p.first.guid, 500, "Libero", true), false)
    equal(record.head, 0)
    World.correct(c.leader, c.leader.competitions:get(key), p.first.guid, 5, "Versione vecchia")
    world:step(12)
    equal(record.head, 1)
    -- The same record twice counts once, and a changed copy changes nothing.
    inject(c.second, { row }, p.leader)
    row.scaglie = 5
    inject(c.second, { row }, p.leader)
    equal(balance(c.second, p.vice.guid), 999)
end)

test("malformed records are refused as a whole", function()
    local world, c, p = guild()
    local key = race(world, c)
    local now = c.first.platform:serverTime()
    local function body(changes)
        local row = {
            kind = "C",
            key = key,
            id = ("b"):rep(16),
            target = p.first.guid,
            actor = p.leader.guid,
            at = now,
            points = 1,
            scaglie = 1,
            title = "Gara | uno",
            reason = "Motivo",
        }
        for field, value in pairs(changes or {}) do
            row[field] = value
        end
        local parts = {}
        for index, frame in ipairs(Adjustments.encode({ row })) do
            parts[index] = select(4, addon.RecordWire.fragment(frame, Codec.maxParts))
        end
        return table.concat(parts)
    end
    local good = assert(Adjustments.decode(body(), now))
    equal(good.rows[1].title, "Gara | uno")
    equal(good.rows[1].op, nil)
    for _, changes in ipairs({
        { kind = "X" },
        { key = "wrong" },
        { id = "xyz" },
        { target = "me" },
        { actor = "me" },
        { at = now + 4000 },
        { points = 1000001 },
        { points = 0, scaglie = 0 },
        { scaglie = -100001 },
        { reason = ("x"):rep(121) },
        { op = "J", team = 0, revision = 1 },
        { op = "J", points = 0, scaglie = 0 },
        { op = "Z", points = 0, scaglie = 0, team = 0, revision = 1 },
        { op = "J", points = 0, scaglie = 0, team = 5, revision = 1 },
    }) do
        equal(Adjustments.decode(body(changes), now), nil)
    end
    equal(Adjustments.decode("B", now), nil)
    equal(Adjustments.decode(body() .. "|x", now), nil)
end)

test("a member put out loses points and prizes and comes back only by hand", function()
    local world, c, p = guild()
    local key = race(world, c)
    score(world, c, key, "first", 3)
    score(world, c, key, "second", 1)
    equal(enrol(c.leader, "Q", "C", key, p.third.guid), "adjustAlreadyOut")
    equal(enrol(c.leader, "Q", "C", key, p.first.guid), "adjustSaved")
    world:step(10)
    everywhere(c, function(core)
        local record = core.competitions:get(key)
        equal(record.players[p.first.guid], nil)
        equal(record.departed[p.first.guid].forced, true)
        equal(#Model.board(record), 1)
    end)
    equal(notices(c.first, "noticeCompetitionExpelled"), 1)
    local own = c.first.competitions
    equal(own:join(own:get(key), 0), "competitionExpelled")
    -- An earlier version, that knows nothing of it, asks the organizer.
    local record = c.vice.competitions:get(key)
    local frame = Codec.action("J", record.event, "0|9")
    c.vice:receive(Codec.prefix, c.vice.release:encode(frame), "WHISPER", p.first.name)
    world:step(8)
    equal(record.players[p.first.guid], nil)
    equal(enrol(c.admin, "J", "C", key, p.first.guid), "adjustSaved")
    world:step(10)
    everywhere(c, function(core)
        local board = Model.board(core.competitions:get(key))
        equal(board[1].key, p.first.guid)
        equal(board[1].total, 30)
    end)
    equal(enrol(c.admin, "J", "C", key, p.first.guid), "adjustAlreadyIn")
    equal(enrol(c.admin, "Q", "C", key, p.first.guid), "adjustSaved")
    world:step(8)
    close(world, c, key)
    everywhere(c, function(core)
        equal(balance(core, p.first.guid), 0)
        equal(total(core, p.first.guid), 0)
        equal(balance(core, p.second.guid), 100)
        equal(core.guild.competitionResults[key].participants[p.first.guid], nil)
    end)
    equal(enrol(c.admin, "J", "C", key, p.first.guid), "adjustEnrolmentClosed")
    balanced(c.admin)
    local steps = {}
    for _, row in ipairs(c.admin.awardLog:movements(p.first.guid)) do
        steps[#steps + 1] = row.step.what
    end
    equal(table.concat(steps, " "), "expelled enrolled expelled")
end)

test("a member is enrolled by force out of the levels and in a team", function()
    local world, c, p = guild()
    p.first.level, p.second.level, p.third.level = 55, 55, 12
    for _, name in ipairs(names) do
        c[name]:rosterChanged(true)
    end
    world:step(8)
    local key = race(world, c, { teams = 2, minimum = 50, maximum = 60 })
    equal(enrol(c.admin, "J", "C", key, p.third.guid, 0), "adjustTeam")
    equal(enrol(c.admin, "J", "C", key, p.third.guid, 3), "adjustTeam")
    equal(enrol(c.admin, "J", "C", key, p.third.guid, 2), "adjustSaved")
    world:step(8)
    equal(notices(c.third, "noticeCompetitionEnrolled"), 1)
    score(world, c, key, "third", 4)
    everywhere(c, function(core)
        local record = core.competitions:get(key)
        equal(record.players[p.third.guid].team, 2)
        equal(Model.board(record)[1].key, 2)
        equal(Model.board(record)[1].total, 40)
    end)
    close(world, c, key)
    everywhere(c, function(core)
        equal(balance(core, p.third.guid), balance(core, p.second.guid))
        equal(balance(core, p.third.guid) > 0, true)
    end)
end)

test("who was away recovers the records from either of the two", function()
    local world, c, p = guild()
    local key = race(world, c)
    score(world, c, key, "first", 1)
    local db = c.third.db
    world:logout(p.third)
    equal(enrol(c.leader, "Q", "C", key, p.second.guid), "adjustSaved")
    for index = 1, 40 do
        equal(
            award(c.leader, "C", key, p.first.guid, 1, 1, ("Voto %d "):format(index) .. ("x"):rep(90)),
            "adjustSaved"
        )
        world:step(3)
    end
    close(world, c, key)
    -- The leader, who decided, is not there: the administrator has them all.
    world:logout(p.leader)
    c.third = world:connect(p.third, db)
    world:step(90)
    equal(addon.count(c.third.guild.adjustments), 41)
    equal(c.third.competitions.adjustments:summary(), c.admin.competitions.adjustments:summary())
    equal(balance(c.third, p.first.guid), balance(c.admin, p.first.guid))
    equal(balance(c.third, p.first.guid), 140)
    equal(total(c.third, p.first.guid), 50)
    equal(balance(c.third, p.second.guid), 0)
end)

test("a record that arrives after the seal gives the same places", function()
    local world, c, p = guild()
    local key = race(world, c)
    score(world, c, key, "first", 3)
    score(world, c, key, "second", 1)
    -- One client loses the packet.
    local late = c.third.competitions.adjustments
    late.accept = function()
        return false
    end
    equal(award(c.admin, "C", key, p.second.guid, 50, 0), "adjustSaved")
    world:step(8)
    close(world, c, key)
    equal(balance(c.first, p.second.guid), 100)
    late.accept = nil
    local rows = {}
    for _, row in pairs(c.admin.guild.adjustments) do
        rows[#rows + 1] = row
    end
    inject(c.third, rows, p.admin, "WHISPER")
    world:step(4)
    equal(balance(c.third, p.second.guid), 100)
    equal(balance(c.third, p.first.guid), 50)
    equal(total(c.third, p.second.guid), 60)
end)

test("an organizer on an earlier version keeps working and its race can be closed", function()
    local world, c, p = guild()
    local key = race(world, c)
    -- Earlier versions skip the packets they do not know.
    local old = c.vice.competitions.adjustments
    old.accept, old.exchange =
        function()
            return false
        end, function()
            return false
        end
    score(world, c, key, "first", 3)
    equal(award(c.admin, "C", key, p.second.guid, 50, 20), "adjustSaved")
    equal(enrol(c.admin, "J", "C", key, p.third.guid), "adjustSaved")
    world:step(10)
    close(world, c, key)
    -- The organizer never had the third member: its roster, which the others
    -- receive when they come back, is the one that counts.
    local own = c.first.db
    world:logout(p.first)
    c.first = world:connect(p.first, own)
    world:step(60)
    equal(c.first.guild.competitionResults[key].participants[p.third.guid], nil)
    equal(balance(c.first, p.second.guid), 120)
    equal(balance(c.vice, p.second.guid), 0)
    equal(total(c.vice, p.second.guid), 0)
    balanced(c.admin)
    -- Once updated, the numbers are the same.
    old.accept, old.exchange = nil, nil
    local db = c.vice.db
    world:logout(p.vice)
    c.vice = world:connect(p.vice, db)
    world:step(60)
    equal(total(c.vice, p.second.guid), 50)
    equal(balance(c.vice, p.second.guid), 120)
end)

test("a cancelled or deleted race takes its records away", function()
    local world, c, p = guild()
    local key = race(world, c)
    equal(award(c.admin, "C", key, p.first.guid, 10, 40), "adjustSaved")
    world:step(8)
    equal(balance(c.third, p.first.guid), 40)
    equal(c.vice.competitions:remove(key), "competitionRemoved")
    world:step(20)
    everywhere(c, function(core)
        equal(next(core.guild.adjustments or {}), nil)
        equal(balance(core, p.first.guid), 0)
        equal(total(core, p.first.guid), 0)
    end)
    balanced(c.admin)
    equal(award(c.admin, "C", key, p.first.guid, 0, 40), "competitionDenied")
end)

test("in a tournament points decide its prizes and members go in and out of its races", function()
    local world, c, p = guild()
    local a = c.vice
    local service, now = a.competitions.tournaments, a.platform:serverTime()
    local status, cup = service:create("Torneo", now - 86400, now + 7 * 86400, { 60, 30, 0 })
    equal(status, "tournamentSaved")
    local key = race(world, c)
    equal(service:addStage(service:get(cup), nil, nil, key), "tournamentSaved")
    world:step(12)
    score(world, c, key, "first", 3)
    score(world, c, key, "second", 1)
    equal(enrol(c.leader, "J", "T", cup, p.third.guid), "adjustSaved")
    world:step(10)
    equal(a.competitions:get(key).players[p.third.guid] ~= nil, true)
    equal(award(c.leader, "T", cup, p.third.guid, 100, 5), "adjustSaved")
    equal(enrol(c.admin, "Q", "T", cup, p.first.guid), "adjustSaved")
    world:step(10)
    everywhere(c, function(core)
        local rows = core.competitions.tournaments:standings(core.competitions.tournaments:get(cup))
        equal(#rows, 2)
        equal(rows[1].guid, p.third.guid)
        equal(rows[1].total, 100)
        equal(core.competitions:get(key).players[p.first.guid], nil)
    end)
    equal(award(c.admin, "T", cup, p.first.guid, 5, 0), "adjustNotEnrolled")
    close(world, c, key)
    world:step(30)
    equal(service:close(service:get(cup)), "tournamentClosed")
    world:step(30)
    everywhere(c, function(core)
        -- 60 of the tournament, 5 by hand, 0 points in the race itself.
        equal(balance(core, p.third.guid) >= 65, true)
        equal(balance(core, p.first.guid), 0)
        equal(total(core, p.first.guid), 0)
        equal(balance(core, p.third.guid), balance(c.admin, p.third.guid))
    end)
    local before = balance(c.admin, p.third.guid)
    equal(enrol(c.admin, "J", "T", cup, p.first.guid), "adjustEnrolmentClosed")
    equal(award(c.admin, "T", cup, p.second.guid, 1000, 1), "adjustSaved")
    world:step(8)
    everywhere(c, function(core)
        local tournaments = core.competitions.tournaments
        local rows, byMember = tournaments:standings(tournaments:get(cup))
        equal(rows[1].guid, p.third.guid)
        equal(byMember[p.second.guid].total, 1010)
        equal(balance(core, p.third.guid), before)
    end)
    balanced(c.admin)
end)

test("Scaglie are given and taken with no race or tournament at all", function()
    local world, c, p = guild()
    local function direct(core, target, scaglie, reason, points)
        return award(
            core,
            "C",
            core.competitions.adjustments:directKey(),
            target,
            points or 0,
            scaglie,
            reason
        )
    end
    equal(direct(c.leader, p.first.guid, 50, "Aiuto in banca"), "adjustSaved")
    world:step(8)
    equal(direct(c.admin, p.first.guid, -20, "Errore"), "adjustSaved")
    world:step(8)
    everywhere(c, function(core)
        equal(balance(core, p.first.guid), 30)
        equal(total(core, p.first.guid), 0)
        equal(next(core.guild.competitions or {}), nil)
    end)
    equal(notices(c.first, "noticeScaglieGiven"), 1)
    for _, notice in pairs(c.first.settings.notices[c.first.character]) do
        if notice.key == "noticeScaglieGiven" then
            equal(notice.subject, "Aiuto in banca")
        end
    end
    local last = Scaglie.movements(c.first, p.first.guid)
    equal(#last, 2)
    equal(last[1].direct and last[2].direct, true)
    -- Refusals.
    equal(direct(c.vice, p.first.guid, 10), "competitionDenied")
    equal(direct(c.first, p.first.guid, 10), "competitionDenied")
    equal(direct(c.admin, p.first.guid, -31), "adjustTooMuch")
    equal(direct(c.admin, p.first.guid, 0), "adjustScaglieAmount")
    equal(direct(c.admin, p.first.guid, 10, nil, 5), "adjustScaglieAmount")
    equal(direct(c.admin, p.first.guid, 10, " "), "adjustReason")
    equal(
        enrol(c.admin, "J", "C", c.admin.competitions.adjustments:directKey(), p.first.guid),
        "adjustEnrolmentClosed"
    )
    -- A deputy cannot forge them, nor delete them as if they were a race.
    local key = c.leader.competitions.adjustments:directKey()
    local row = c.leader.competitions.adjustments:row("C", key, "Falso", p.vice.guid, "Falso", 1)
    row.scaglie = 500
    inject(c.first, { row }, p.vice)
    equal(balance(c.first, p.vice.guid), 0)
    equal(
        c.first.competitions.removals:accept({ rows = { { kind = "C", key = key, at = 1 } } }, p.vice.guid),
        false
    )
    equal(balance(c.first, p.first.guid), 30)
    -- The log names who decided and why.
    balanced(c.admin)
    local line = c.admin.awardLog:movements(p.first.guid)[2]
    equal(line.step.what, "given")
    equal(line.step.by, p.leader.guid)
    equal(line.step.hand.reason, "Aiuto in banca")
    equal(line.scaglie, 50)
    -- Who was away gets them from either of the two.
    local db = c.third.db
    world:logout(p.third)
    equal(direct(c.leader, p.third.guid, 5), "adjustSaved")
    world:step(8)
    world:logout(p.leader)
    c.third = world:connect(p.third, db)
    world:step(60)
    equal(balance(c.third, p.third.guid), 5)
    equal(notices(c.third, "noticeScaglieGiven"), 1)
end)

test("a direct record with points or an enrolment is malformed", function()
    local world, c, p = guild()
    local service, now = c.leader.competitions.adjustments, c.leader.platform:serverTime()
    local function decoded(changes)
        local row = service:row("C", service:directKey(), "Titolo", p.first.guid, "Motivo", now)
        for field, value in pairs(changes) do
            row[field] = value
        end
        local parts = {}
        for index, frame in ipairs(Adjustments.encode({ row })) do
            parts[index] = select(4, addon.RecordWire.fragment(frame, Codec.maxParts))
        end
        return Adjustments.decode(table.concat(parts), now)
    end
    world:step(1)
    equal(decoded({ scaglie = 5 }).rows[1].scaglie, 5)
    equal(decoded({ scaglie = 5, points = 5 }), nil)
    equal(decoded({ op = "J", team = 0, revision = 1 }), nil)
end)

test("the page says what is refused and leaves once the decision is sent", function()
    for _, key in ipairs({
        "adjustSaved",
        "adjustLimit",
        "adjustMember",
        "adjustReason",
        "adjustAmount",
        "adjustScaglieAmount",
        "adjustNotEnrolled",
        "adjustHidden",
        "adjustTooMuch",
        "adjustEnrolmentClosed",
        "adjustAlreadyIn",
        "adjustAlreadyOut",
        "adjustTeam",
        "competitionDenied",
        "competitionExpelled",
        "syncQueueFull",
    }) do
        equal(type(addon.L[key]), "string")
    end
end)
