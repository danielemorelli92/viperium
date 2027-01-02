local addon, World, equal, test = ...
-- Editing, ending and deleting the events of the guild by who organizes them
-- and by the high ranks.
local Model, Codec, Removals = addon.CompetitionModel, addon.CompetitionWire, addon.Removals
local Tournament = addon.TournamentModel
local maximum = 4294967295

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

local function inject(core, frames, sender, channel)
    for _, frame in ipairs(frames) do
        core:receive(Codec.prefix, core.release:encode(frame), channel or "GUILD", sender.name)
    end
end

-- An organizer and an officer (both Vicario, who organize races), a member
-- and the guild master.
local function setup()
    local world = World.new()
    local p = {
        owner = world:player("Organizer", 2),
        officer = world:player("Officer", 2),
        member = world:player("Member", 6),
        leader = world:player("Leader", 1),
    }
    local c = {}
    for _, name in ipairs({ "owner", "officer", "member", "leader" }) do
        c[name] = world:connect(p[name])
    end
    world:step(8)
    return world, p, c
end

local function reconnect(world, c, player, saved)
    player.presence = 1
    local core = world:connect(player, saved)
    for _, other in pairs(c) do
        if other ~= core and other.guild then
            other:rosterChanged()
        end
    end
    return core
end

local function race(core, values)
    local at = core.platform:serverTime()
    local row = {
        title = "Gara",
        description = "",
        prize = "",
        prizes = { 30, 20, 10 },
        start = at + 90,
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
    local status, key = core.competitions:create(row)
    equal(status, "competitionSaved")
    return key
end

-- A race with one result of the member, in progress.
local function running(world, p, c, values)
    local key = race(c.owner, values)
    world:step(8)
    equal(c.member.competitions:join(c.member.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    local record = c.owner.competitions:get(key)
    setTime(world, c.owner, record.event.start + 1)
    equal(
        c.owner.competitions:score(
            record,
            p.member.guid,
            77,
            3,
            "Conferma",
            c.owner.platform:serverTime(),
            41
        ),
        "competitionSaved"
    )
    world:step(8)
    return key, record
end

local function finish(world, core, key)
    local record = core.competitions:get(key)
    setTime(world, core, Model.finish(record.event) + Model.reconciliation)
    equal(core.competitions:finalize(record, nil, ""), "competitionFinalized")
    world:step(12)
end

test("an officer deletes a race in progress for everybody, an ordinary member cannot", function()
    local world, p, c = setup()
    local key, record = running(world, p, c)
    equal(c.member.competitions.removals:canRemove("C", key), false)
    equal(c.member.competitions:remove(key), "competitionDenied")
    -- A forged deletion from a member is refused by who receives it.
    local forged = Removals.encode({ { kind = "C", key = key, at = c.member.platform:serverTime() } })
    inject(c.officer, forged, p.member)
    assert(c.officer.competitions:get(key))
    equal(c.officer.competitions.removals:canRemove("C", key), true)
    equal(c.officer.competitions:remove(key), "competitionRemoved")
    world:step(12)
    for _, core in pairs(c) do
        equal(core.competitions:get(key), nil)
        equal(#core.competitions:list(0, maximum), 0)
    end
    equal(notices(c.member, "noticeCompetitionRemoved"), 1)
    equal(notices(c.leader, "noticeCompetitionRemoved"), 0)
    -- Neither the race nor its results come back when sent again.
    inject(c.member, Codec.event(record.event), p.owner)
    world:step(8)
    equal(c.member.competitions:get(key), nil)
end)

test("a deletion reaches who was offline, organizer included, and nothing brings the race back", function()
    local world, p, c = setup()
    local key = running(world, p, c)
    local owner, member = c.owner.db, c.member.db
    world:logout(p.owner)
    world:logout(p.member)
    world:step(4)
    equal(c.officer.competitions:remove(key), "competitionRemoved")
    world:step(12)
    -- The member comes back while the organizer, who still has it, is there.
    c.owner = reconnect(world, c, p.owner, owner)
    c.member = reconnect(world, c, p.member, member)
    world:step(60)
    for _, core in pairs(c) do
        equal(core.competitions:get(key), nil)
        assert(core.competitions.removals:has("C", key))
    end
    -- A member who never saw the race does not learn it from anybody.
    local late = world:connect(world:player("Late", 6))
    late.competitions:touch()
    world:step(30)
    equal(late.competitions:get(key), nil)
end)

test("deleting a finished race withdraws its points and Scaglie and tells the winner", function()
    local world, p, c = setup()
    local key = running(world, p, c)
    finish(world, c.owner, key)
    equal(addon.Scaglie.balance(c.member, p.member.guid), 30)
    equal(c.member.competitions:pointTotal(p.member.guid), 30)
    equal(c.leader.competitions:remove(key), "competitionRemoved")
    world:step(12)
    for _, core in pairs(c) do
        equal(addon.Scaglie.balance(core, p.member.guid), 0)
        equal(core.competitions:pointTotal(p.member.guid), 0)
        equal(#core.competitions:archives(), 0)
        assert(core.guild.finalizations["competitionWinVoided/" .. key .. "/" .. p.member.guid])
    end
    equal(notices(c.member, "noticeCompetitionRemoved"), 1)
    -- The archive of the organizer cannot restore it.
    c.member.competitions:touchArchive()
    world:step(20)
    equal(#c.member.competitions:archives(), 0)
end)

test("a race kept only in the history can be deleted", function()
    local world, p, c = setup()
    local key = running(world, p, c)
    finish(world, c.owner, key)
    world.now = world.now + Model.retention + 86400
    for _, core in pairs(c) do
        core.competitions:prune(core.platform:serverTime())
        equal(core.competitions:get(key), nil)
        equal(#core.competitions:archives(), 1)
    end
    equal(c.officer.competitions:remove(key), "competitionRemoved")
    world:step(12)
    for _, core in pairs(c) do
        equal(#core.competitions:archives(), 0)
        equal(addon.Scaglie.balance(core, p.member.guid), 0)
    end
end)

test("ending a race early keeps its results and an officer closes it without the organizer", function()
    local world, p, c = setup()
    local key = running(world, p, c)
    equal(c.member.competitions:endNow(c.member.competitions:get(key)), "competitionDenied")
    equal(c.officer.competitions:endNow(c.officer.competitions:get(key)), "competitionEnding")
    world:step(10)
    local event = c.owner.competitions:get(key).event
    assert(Model.finish(event) - c.owner.platform:serverTime() <= 120)
    equal(notices(c.member, "noticeCompetitionChanged"), 1)
    world:logout(p.owner)
    world:step(4)
    -- Who joins the guild's network later gets the new end too.
    setTime(world, c.officer, Model.finish(event) + Model.reconciliation)
    local record = c.officer.competitions:get(key)
    equal(c.member.competitions:finalize(c.member.competitions:get(key), nil, ""), "competitionDenied")
    equal(c.officer.competitions:finalize(record, nil, ""), "competitionFinalized")
    world:step(12)
    equal(addon.Scaglie.balance(c.member, p.member.guid), 30)
    equal(c.member.competitions:get(key).seal.actor, p.officer.guid)
end)

test("a race ended in its first minutes still reaches who connects later", function()
    local world, p, c = setup()
    local key = running(world, p, c)
    equal(c.owner.competitions:endNow(c.owner.competitions:get(key)), "competitionEnding")
    local duration = c.owner.competitions:get(key).event.duration
    assert(duration < Model.minimumDuration)
    world:step(6)
    local late = world:connect(world:player("Late", 6))
    c.owner:rosterChanged()
    world:step(6)
    late.competitions:touch()
    world:step(30)
    equal(late.competitions:get(key).event.duration, duration)
end)

test("an edit made while the organizer was offline reaches it and simultaneous edits converge", function()
    local world, p, c = setup()
    local key = running(world, p, c)
    local function edit(core, values)
        local record, row = core.competitions:get(key), {}
        for _, field in ipairs(Model.editable) do
            row[field] = record.event[field]
        end
        for field, value in pairs(values) do
            row[field] = value
        end
        equal(core.competitions:edit(record, row), "competitionEdited")
    end
    local saved = c.owner.db
    world:logout(p.owner)
    world:step(4)
    edit(c.officer, { title = "Titolo nuovo", duration = 45 })
    world:step(8)
    c.owner = reconnect(world, c, p.owner, saved)
    world:step(40)
    equal(c.owner.competitions:get(key).event.title, "Titolo nuovo")
    equal(c.owner.competitions:get(key).event.duration, 45)
    -- The same revision number from two people, before they hear each other.
    edit(c.owner, { title = "Da chi organizza" })
    edit(c.officer, { title = "Da un ufficiale" })
    world:step(15)
    local title = c.owner.competitions:get(key).event.title
    for _, core in pairs(c) do
        equal(core.competitions:get(key).event.title, title)
    end
end)

local function tournament(core, stages)
    local service, at = core.competitions.tournaments, core.platform:serverTime()
    local status, key = service:create("Torneo", at - 86400, at + 7 * 86400, { 50, 0, 0 })
    equal(status, "tournamentSaved")
    local ids = {}
    for index = 1, stages or 0 do
        local _, id = service:addStage(service:get(key), "Tappa " .. index, at - 100 + index)
        ids[index] = assert(id)
    end
    return key, ids
end

test("an empty tournament can be deleted and disappears for the guild", function()
    local world, p, c = setup()
    local key = tournament(c.owner)
    world:step(12)
    assert(c.member.competitions.tournaments:get(key))
    equal(c.member.competitions.tournaments:remove(key), "competitionDenied")
    equal(
        c.owner.competitions.tournaments:close(c.owner.competitions.tournaments:get(key), true),
        "tournamentStageNotReady"
    )
    local saved = c.member.db
    world:logout(p.member)
    world:step(4)
    equal(c.owner.competitions.tournaments:remove(key), "tournamentRemoved")
    world:step(12)
    c.member = reconnect(world, c, p.member, saved)
    world:step(40)
    for _, core in pairs(c) do
        equal(core.competitions.tournaments:get(key), nil)
        equal(#core.competitions.tournaments:list(), 0)
    end
end)

test("what happens to a character's races while the player is on another one waits in its center", function()
    local world, p, c = setup()
    local at = c.owner.platform:serverTime()
    local moved = race(c.owner, { title = "Spostata", start = at + 7200 })
    local deleted = race(c.owner, { title = "Cancellata", start = at + 7200 })
    local played = race(c.owner, { title = "Giocata" })
    world:step(8)
    for _, key in ipairs({ moved, deleted, played }) do
        equal(c.member.competitions:join(c.member.competitions:get(key), 0), "competitionJoined")
    end
    local tournaments = c.owner.competitions.tournaments
    local changed, stages = tournament(c.owner, 1)
    local removed, others = tournament(c.owner, 1)
    for key, id in pairs({ [changed] = stages[1], [removed] = others[1] }) do
        equal(tournaments:setScores(tournaments:get(key), id, { [p.member.guid] = 5 }), "tournamentSaved")
        equal(tournaments:confirm(tournaments:get(key), id), "tournamentSaved")
    end
    world:step(100)
    equal(notices(c.member, "noticeCompetitionPoints"), 0)

    local saved = c.member.db
    world:logout(p.member)
    world:step(4)
    local other = world:player("Other", 6)
    c.other, c.member = reconnect(world, c, other, saved), nil
    world:step(120)
    local record, row = c.owner.competitions:get(moved), {}
    for _, field in ipairs(Model.editable) do
        row[field] = record.event[field]
    end
    row.start = row.start + 7200
    equal(c.owner.competitions:edit(record, row), "competitionEdited")
    equal(c.owner.competitions:remove(deleted), "competitionRemoved")
    record = c.owner.competitions:get(played)
    equal(
        c.owner.competitions:score(
            record,
            p.member.guid,
            77,
            3,
            "Conferma",
            c.owner.platform:serverTime(),
            41
        ),
        "competitionSaved"
    )
    equal(c.leader.competitions.adjustments:award("C", played, p.member.guid, 7, 0, "Deciso"), "adjustSaved")
    local header = tournaments:get(changed).header
    equal(
        tournaments:edit(
            tournaments:get(changed),
            "Torneo d'inverno",
            header.first,
            header.finish,
            header.prizes
        ),
        "tournamentSaved"
    )
    equal(tournaments:remove(removed), "tournamentRemoved")
    world:step(20)
    local told = {
        noticeCompetitionChanged = 1,
        noticeCompetitionRemoved = 2,
        noticeCompetitionPoints = 2,
        noticeTournamentChanged = 1,
    }
    for key in pairs(told) do
        equal(notices(c.other, key), 0)
    end

    addon.NoticeSession.checkpoint(c.other, c.other.platform:serverTime(), true)
    saved = c.other.db
    world:logout(other)
    world:step(4)
    c.other = nil
    c.member = reconnect(world, c, p.member, saved)
    local popups = {}
    c.member.toast = function(key)
        popups[key] = true
    end
    world:step(40)
    for key, amount in pairs(told) do
        equal(notices(c.member, key), amount)
        equal(popups[key], nil)
    end
end)

test("an officer edits and closes a tournament early while its organizer is offline", function()
    local world, p, c = setup()
    local key, ids = tournament(c.owner, 2)
    local owned = c.owner.competitions.tournaments
    equal(owned:setScores(owned:get(key), ids[1], { [p.member.guid] = 5 }), "tournamentSaved")
    equal(owned:confirm(owned:get(key), ids[1]), "tournamentSaved")
    world:step(30)
    local saved = c.owner.db
    world:logout(p.owner)
    world:step(4)
    local service = c.officer.competitions.tournaments
    local record = service:get(key)
    local header = record.header
    equal(service:canEdit(record), true)
    equal(c.member.competitions.tournaments:canEdit(c.member.competitions.tournaments:get(key)), false)
    -- A stage never falls outside the dates.
    equal(
        service:edit(record, "Torneo", header.finish - 86400, header.finish, header.prizes),
        "tournamentStagesOutside"
    )
    equal(service:edit(record, "", header.first, header.finish, header.prizes), "tournamentInvalidDates")
    equal(
        service:edit(record, "Torneo d'inverno", header.first, header.finish + 86400, { 80, 0, 0 }),
        "tournamentSaved"
    )
    world:step(20)
    equal(c.member.competitions.tournaments:get(key).header.title, "Torneo d'inverno")
    equal(notices(c.member, "noticeTournamentChanged"), 1)
    -- One stage has no result: closing early leaves it out.
    equal(service:close(record), "tournamentStageNotReady")
    equal(service:close(record, true), "tournamentClosed")
    world:step(20)
    c.owner = reconnect(world, c, p.owner, saved)
    world:step(90)
    for _, core in pairs(c) do
        local copy = core.competitions.tournaments:get(key)
        assert(copy.header.closed)
        equal(copy.header.title, "Torneo d'inverno")
        local stages, complete = Tournament.stages(copy, 0, maximum)
        equal(complete, true)
        equal(#stages, 1)
        equal(addon.Scaglie.balance(core, p.member.guid), 80)
    end
    -- Deleting it takes the Scaglie back.
    equal(service:remove(key), "tournamentRemoved")
    world:step(12)
    equal(addon.Scaglie.balance(c.member, p.member.guid), 0)
end)

test("simultaneous changes of a tournament converge and a closed one wins", function()
    local world, p, c = setup()
    local key, ids = tournament(c.owner, 1)
    local owned, service = c.owner.competitions.tournaments, c.officer.competitions.tournaments
    equal(owned:setScores(owned:get(key), ids[1], { [p.member.guid] = 5 }), "tournamentSaved")
    equal(owned:confirm(owned:get(key), ids[1]), "tournamentSaved")
    world:step(30)
    local at = c.owner.platform:serverTime()
    equal(owned:addStage(owned:get(key), "A", at - 10), "tournamentSaved")
    equal(service:addStage(service:get(key), "B", at - 20), "tournamentSaved")
    world:step(30)
    local revision, stages = nil, nil
    for _, core in pairs(c) do
        local record = core.competitions.tournaments:get(key)
        local body = addon.TournamentWire.headerBody(record.header)
        equal(select(2, Tournament.stages(record, 0, maximum)), true)
        stages, revision = stages or body, record.header.revision
        equal(body, stages)
    end
    assert(revision)
    equal(service:close(service:get(key), true), "tournamentClosed")
    local open = owned:get(key)
    for index = 1, 3 do
        equal(owned:addStage(open, "Dopo " .. index, at - 30 - index), "tournamentSaved")
    end
    world:step(40)
    for _, core in pairs(c) do
        local record = core.competitions.tournaments:get(key)
        assert(record.header.closed)
        equal(select(2, Tournament.stages(record, 0, maximum)), true)
    end
end)

test("a deleted race leaves the open tournaments and a closed one keeps its standings", function()
    local world, p, c = setup()
    local key, record = running(world, p, c)
    local at = c.leader.platform:serverTime()
    local service = c.leader.competitions.tournaments
    local keys = {}
    for index = 1, 2 do
        local _, id = service:create("Torneo " .. index, at - 86400, at + 86400)
        equal(service:addStage(service:get(id), nil, nil, key), "tournamentSaved")
        keys[index] = id
    end
    equal(service:addStage(service:get(keys[2]), "Altra", at - 5), "tournamentSaved")
    finish(world, c.owner, key)
    world:step(40)
    assert(record.seal)
    equal(service:close(service:get(keys[1])), "tournamentClosed")
    world:step(20)
    equal(c.officer.competitions:remove(key), "competitionRemoved")
    world:step(40)
    for _, core in pairs(c) do
        local tournaments = core.competitions.tournaments
        equal(#(tournaments:stages(tournaments:get(keys[1]), 0, maximum)), 1)
        local rows, complete = Tournament.stages(tournaments:get(keys[2]), 0, maximum)
        equal(complete, true)
        equal(#rows, 1)
        equal(rows[1].title, "Altra")
    end
end)

local function event(core, repeats)
    local at = core.platform:serverTime()
    local status, key = core.calendar:save({
        kind = "custom",
        title = "Serata",
        description = "",
        location = "",
        start = at + 600,
        cutoff = at + 500,
        duration = 120,
        minimum = 0,
        maximum = 0,
        capacity = 10,
        tanks = 0,
        healers = 0,
        damage = 0,
    }, nil, repeats or 1)
    equal(status, "calendarSaved")
    return key
end

test("an officer ends and deletes a calendar event in progress and a whole series", function()
    local world, p, c = setup()
    local key = event(c.owner)
    world:step(10)
    equal(c.member.calendar:respond(c.member.calendar:get(key), "C", "D"), "calendarResponseSaved")
    world:step(8)
    local officer = c.officer.calendar
    equal(officer:endNow(officer:get(key)), "calendarDenied")
    setTime(world, c.officer, officer:get(key).current.start + 610)
    equal(c.member.calendar:endNow(c.member.calendar:get(key)), "calendarDenied")
    equal(officer:endNow(officer:get(key)), "calendarEnded")
    world:step(10)
    local current = c.member.calendar:get(key).current
    assert(current.start + current.duration * 60 <= c.member.platform:serverTime())
    equal(c.member.calendar:remove(c.member.calendar:get(key)), "calendarDenied")
    local saved = c.owner.db
    world:logout(p.owner)
    world:step(4)
    equal(officer:remove(officer:get(key)), "calendarRemoved")
    world:step(10)
    c.owner = reconnect(world, c, p.owner, saved)
    world:step(40)
    for _, core in pairs(c) do
        equal(core.calendar:get(key), nil)
    end

    local series = event(c.owner, 3)
    world:step(20)
    equal(c.member.calendar:respond(c.member.calendar:get(series), "C", "D"), "calendarResponseSaved")
    world:step(8)
    officer = c.officer.calendar
    equal(officer:remove(officer:get(series), true), "calendarRemoved")
    world:step(15)
    for _, core in pairs(c) do
        equal(#core.calendar:list(0, maximum), 0)
    end
    equal(notices(c.member, "noticeCalendarRemoved"), 1)
    equal(notices(c.member, "noticeCalendarChanged"), 1)
end)

test("the administrator manages the events of the guild whatever the rank", function()
    local world, p, c = setup()
    local muzio = world:administrator(world:player("Muzio Visconti", 6))
    c.muzio = world:connect(muzio)
    for _, core in pairs(c) do
        core:rosterChanged()
    end
    world:step(10)
    local key = running(world, p, c)
    local calendar, cup = event(c.owner), tournament(c.owner)
    world:step(15)
    equal(c.muzio.competitions:endNow(c.muzio.competitions:get(key)), "competitionEnding")
    equal(c.muzio.competitions:remove(key), "competitionRemoved")
    equal(c.muzio.competitions.tournaments:remove(cup), "tournamentRemoved")
    equal(c.muzio.calendar:remove(c.muzio.calendar:get(calendar)), "calendarRemoved")
    world:step(20)
    for _, core in pairs(c) do
        equal(core.competitions:get(key), nil)
        equal(core.competitions.tournaments:get(cup), nil)
        equal(core.calendar:get(calendar), nil)
    end
end)

test("deletion records are bounded, survive the wire and malformed ones are refused", function()
    local _, p, c = setup()
    local at = c.owner.platform:serverTime()
    local rows = {}
    for index = 1, Removals.batch do
        rows[index] = {
            kind = "T",
            key = ("Player-12345-%019x:%016x"):format(index, index),
            at = maximum,
        }
    end
    local function body(frames)
        local parts = {}
        for index, frame in ipairs(frames) do
            parts[index] = select(4, addon.RecordWire.fragment(frame, Codec.maxParts))
        end
        return table.concat(parts)
    end
    local text = body(assert(Removals.encode(rows)))
    equal(#Codec.unpack(text, maximum).rows, Removals.batch)
    equal(Codec.unpack(text .. "," .. text:sub(3, 60), maximum), nil)
    local key = p.owner.guid .. ":" .. ("a"):rep(16)
    for _, wrong in ipairs({ "X:" .. key .. ":1", "C:" .. key, "C:" .. key .. ":" .. at + 999, "" }) do
        equal(Codec.unpack("W|" .. wrong, at), nil)
    end
    local removals = c.owner.competitions.removals
    for index = 1, Removals.limit + 5 do
        removals:store("C", ("%s:%016x"):format(p.owner.guid, index), p.officer.guid, index)
    end
    local total = 0
    for _ in pairs(removals:data()) do
        total = total + 1
    end
    equal(total, Removals.limit)
    equal(removals:has("C", ("%s:%016x"):format(p.owner.guid, 1)), false)
end)

-- Who deleted the event is never in the game together with who was away at the
-- deletion, until it logs in again.
test("a deletion reaches who came back while its author was away", function()
    local world, p, c = setup()
    local at = c.owner.platform:serverTime()
    local input = {
        kind = "dungeon",
        title = "Da cancellare",
        description = "",
        location = "",
        start = at + 90000,
        cutoff = at + 90000,
        duration = 60,
        capacity = 5,
        minimum = 0,
        maximum = 0,
        tanks = 0,
        healers = 0,
        damage = 0,
    }
    local status, key = c.owner.calendar:save(input, nil, 1)
    equal(status, "calendarSaved")
    world:step(4)
    local saved = { member = c.member.db, officer = nil }
    world:logout(p.member)
    world:logout(p.leader)
    world:logout(p.owner)
    equal(c.officer.calendar:remove(c.officer.calendar:get(key)), "calendarRemoved")
    world:step(10)
    saved.officer = c.officer.db
    world:logout(p.officer)
    c.member = reconnect(world, {}, p.member, saved.member)
    world:step(60)
    assert(c.member.calendar:get(key))
    c.officer = reconnect(world, { c.member }, p.officer, saved.officer)
    local before = world.now
    world:step(60)
    equal(c.member.calendar:get(key), nil)
    -- One packet, and only to the guild.
    equal(
        world:count(before, function(packet)
            return packet.from == p.officer and packet.message:find("|W|", 1, true) ~= nil
        end),
        1
    )
end)

test("a deletion reaches all who log in together, not only the first", function()
    local world, p, c = setup()
    local at = c.owner.platform:serverTime()
    c.owner.competitions.removals:store("E", p.owner.guid .. ":0123456789abcdef", p.owner.guid, at)
    world:step(60)
    local heard = world.now
    c.owner.calendar.transport.turns:ask(p.member.guid, world.now, at)
    c.owner.calendar.transport.turns:ask(p.officer.guid, world.now, at)
    c.owner.calendar.transport.turns:ask(p.leader.guid, world.now, at)
    world:step(60)
    assert(world:count(heard, function(packet)
        return packet.channel == "GUILD" and packet.message:find("|W|E:", 1, true) ~= nil
    end) > 0)
    for _, name in ipairs({ "member", "officer", "leader" }) do
        equal(c[name].competitions.removals:has("E", p.owner.guid .. ":0123456789abcdef"), true)
    end
end)
