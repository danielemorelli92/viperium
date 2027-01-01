local addon, World, equal, test = ...
local Model, Wire = addon.TournamentModel, addon.TournamentWire
local Competition = addon.CompetitionModel

local tools = assert(loadfile("tests/competition_tools.lua"))(addon, World, equal)
local changes, collect = tools.changed, tools.collect

local function notices(core, key)
    return #tools.notices(core, key)
end

local function draft(at, values)
    local row = {
        title = "PvP collegato",
        description = "",
        prize = "",
        start = at + 600,
        duration = 5,
        kind = 5,
        zone = 41,
        hidden = false,
        teams = 0,
        minimum = 0,
        maximum = 0,
        rules = { { id = 1, points = 10 } },
    }
    for key, value in pairs(values or {}) do
        row[key] = value
    end
    return row
end

-- The tournament organizer (Leader), a different competition organizer
-- (Vice) and a member who scored in a manual stage but does not enter the
-- linked competition.
local function setup(competition)
    local world = World.new()
    local leader, vice, member = world:player("Leader", 1), world:player("Vice", 2), world:player("Member", 6)
    local entrant = world:player("Entrant", 6)
    local a, b, c = world:connect(leader), world:connect(vice), world:connect(member)
    local d = world:connect(entrant)
    world:step(6)
    local service = a.competitions.tournaments
    local at = a.platform:serverTime()
    local first, finish = at - 86400, at + 31 * 86400
    local _, key = service:create("Torneo", first, finish)
    local tournament = assert(service:get(key))
    local _, manual = service:addStage(tournament, "Pesca", at - 1)
    equal(service:setScores(tournament, manual, { [member.guid] = 10 }), "tournamentSaved")
    equal(service:confirm(tournament, manual), "tournamentSaved")
    local status, source = b.competitions:create(draft(at, competition))
    equal(status, "competitionSaved")
    world:step(20)
    local linked, id = service:addStage(tournament, nil, nil, source)
    equal(linked, "tournamentSaved")
    world:step(30)
    return {
        world = world,
        leader = leader,
        vice = vice,
        member = member,
        a = a,
        b = b,
        c = c,
        d = d,
        entrant = entrant,
        key = key,
        source = source,
        id = id,
        manual = manual,
        first = first,
        finish = finish,
    }
end

local function edit(t, values)
    local record = assert(t.b.competitions:get(t.source))
    equal(t.b.competitions:edit(record, changes(record.event, values)), "competitionEdited")
end

local function stageOf(core, t)
    local record = assert(core.competitions.tournaments:get(t.key))
    return record.stages[t.id], record
end

test("a linked stage follows the date and title of a competition edited by another organizer", function()
    local t = setup()
    local stage = assert(stageOf(t.c, t))
    local before = stage.revision
    local moved = t.b.platform:serverTime() + 2 * 86400
    edit(t, { start = moved, title = "PvP spostato" })
    t.world:step(40)
    local own = stageOf(t.a, t)
    equal(own.start, moved)
    equal(own.title, "PvP spostato")
    assert(own.revision > before)
    local replica = stageOf(t.c, t)
    equal(replica.start, moved)
    equal(replica.title, "PvP spostato")
    equal(replica.revision, own.revision)
    equal(notices(t.c, "noticeTournamentStageMoved"), 1)
    equal(notices(t.a, "noticeTournamentStageMoved"), 0)
    equal(notices(t.b, "noticeTournamentStageMoved"), 0)

    -- A title-only edit renames the stage without a date notice.
    edit(t, { title = "PvP finale" })
    t.world:step(40)
    equal(stageOf(t.c, t).title, "PvP finale")
    equal(notices(t.c, "noticeTournamentStageMoved"), 1)
end)

test(
    "a stage moved while the player is on another character waits in the center of the participant",
    function()
        local t = setup()
        local world, saved, guid = t.world, t.c.db, t.member.guid
        world:logout(t.member)
        world:step(4)
        local other = world:connect(world:player("Other", 6), saved)
        t.a:rosterChanged()
        t.b:rosterChanged()
        world:step(90)
        edit(t, { start = t.b.platform:serverTime() + 2 * 86400 })
        world:step(40)
        equal(notices(other, "noticeTournamentStageMoved"), 0)
        local found = 0
        for _, entry in ipairs(addon.Notifications.list(other.settings, guid, other.platform:serverTime())) do
            if entry.key == "noticeTournamentStageMoved" then
                found = found + 1
                equal(entry.offline, true)
                equal(entry.entity, t.key)
            end
        end
        equal(found, 1)
    end
)

test("a linked stage outside the tournament dates scores nothing until it returns", function()
    local t = setup()
    local record = assert(t.b.competitions:get(t.source))
    local original = record.event.start
    edit(t, { start = t.finish + 3600 })
    t.world:step(40)
    local stage, tournament = stageOf(t.c, t)
    equal(stage.void, "outside")
    equal(stage.start, original)
    local rows = t.c.competitions.tournaments:stages(tournament, t.first, t.finish)
    equal(#rows, 2)
    edit(t, { start = original + 3600 })
    t.world:step(40)
    stage = stageOf(t.c, t)
    equal(stage.void, nil)
    equal(stage.start, original + 3600)
end)

test("a linked hidden competition takes only its public totals at the seal", function()
    local t = setup()
    local entrant, d = t.entrant, t.d
    edit(t, { hidden = true })
    t.world:step(40)
    local stage = stageOf(t.c, t)
    equal(stage.hidden, true)
    local live = assert(d.competitions:get(t.source))
    equal(d.competitions:join(live, 0), "competitionJoined")
    t.world:step(20)
    local record = assert(t.b.competitions:get(t.source))
    t.world.now = t.world.now + record.event.start - t.b.platform:serverTime() + 1
    equal(
        t.b.competitions:score(record, entrant.guid, 1, 3, "Risultato", t.b.platform:serverTime(), 41),
        "competitionSaved"
    )
    t.world:step(5)
    local service = t.c.competitions.tournaments
    equal(next(service:points(stageOf(t.c, t))), nil)
    equal(next(t.a.competitions.tournaments:points(stageOf(t.a, t))), nil)
    t.world.now = t.world.now
        + Competition.finish(record.event)
        + Competition.reconciliation
        - t.b.platform:serverTime()
    -- No private request: the tournament organizer confirms the stage from
    -- the ledger the competition organizer publishes with the seal.
    t.world.drop = function(packet)
        return packet.message:match("^I|") ~= nil
    end
    equal(t.b.competitions:finalize(record, nil, ""), "competitionFinalized")
    t.world:step(60)
    t.world.drop = nil
    local own = stageOf(t.a, t)
    assert(own.confirmed)
    equal(own.scores[entrant.guid], 30)
    local replica = stageOf(t.c, t)
    assert(replica.confirmed)
    equal(service:points(replica)[entrant.guid], 30)
    -- The seal made the totals public (owner, 2026-12-22): every client
    -- holds them, the tournament organizer took them from the public
    -- outcome, and the organizer answers any request for them.
    for _, client in ipairs({ t.a, t.c, t.d }) do
        local outcome = assert(client.guild.competitionResults[t.source])
        equal(outcome.hidden, false)
        equal(outcome.tournamentScores[entrant.guid], 30)
    end
    local queue = t.b.competitions.transport.queue
    local row, later = { owner = t.vice.guid, id = t.source:match(":(%x+)$") }, t.b.platform:time() + 60
    local sent = #queue
    t.b.competitions.tournaments:recoverSource(row, t.member.guid, later)
    assert(#queue > sent)
end)

test(
    "a cancelled linked competition voids its stage, scores nothing and lets the tournament close",
    function()
        local t = setup()
        local live = assert(t.c.competitions:get(t.source))
        equal(t.c.competitions:join(live, 0), "competitionJoined")
        t.world:step(10)
        equal(t.b.competitions:cancel(assert(t.b.competitions:get(t.source))), "competitionCancelled")
        t.world:step(40)
        local service = t.a.competitions.tournaments
        local own, tournament = stageOf(t.a, t)
        equal(own.void, "cancelled")
        equal(next(own.scores), nil)
        local replica = stageOf(t.c, t)
        equal(replica.void, "cancelled")
        equal(next(t.c.competitions.tournaments:points(replica)), nil)
        equal(service:close(tournament), "tournamentClosed")
        t.world:step(40)
        local copy = assert(t.c.competitions.tournaments:get(t.key))
        assert(copy.header.closed)
        equal(select(2, Model.stages(copy, t.first, t.finish)), true)
        equal(
            Model.board(Model.stages(copy, t.first, t.finish), function(stage)
                return t.c.competitions.tournaments:points(stage)
            end)[1].total,
            10
        )
    end
)

test("a cancelled stage may be removed by the tournament organizer", function()
    local t = setup()
    equal(t.b.competitions:cancel(assert(t.b.competitions:get(t.source))), "competitionCancelled")
    t.world:step(40)
    local service = t.a.competitions.tournaments
    local _, tournament = stageOf(t.a, t)
    equal(service:removeStage(tournament, t.id), "tournamentSaved")
    t.world:step(30)
    local _, copy = stageOf(t.c, t)
    equal(copy.header.stages[t.id], nil)
end)

test("linked stages converge after the tournament organizer reconnects", function()
    local t = setup()
    local saved = t.a.db
    t.world:logout(t.leader)
    t.world:step(5)
    local moved = t.b.platform:serverTime() + 3 * 86400
    edit(t, { start = moved })
    t.world:step(20)
    -- The member already shows the derived date from the competition it holds.
    local stored, tournament = stageOf(t.c, t)
    assert(stored.start ~= moved)
    equal(t.c.competitions.tournaments:view(tournament, stored).start, moved)
    t.leader.presence = 1
    t.a = t.world:connect(t.leader, saved)
    t.b:rosterChanged()
    t.c:rosterChanged()
    t.world:step(90)
    equal(stageOf(t.a, t).start, moved)
    equal(stageOf(t.c, t).start, moved)
end)

test("a stage that the last to change a tournament misses comes from another manager", function()
    local t = setup()
    local own = t.b.competitions.tournaments
    for _, core in ipairs({ t.b, t.c }) do
        stageOf(core, t)
        core.competitions.tournaments:get(t.key).stages[t.manual] = nil
    end
    equal(own:addStage(own:get(t.key), "Pesca", t.first), "tournamentSyncing")
    equal(own:setDouble(own:get(t.key), t.id, true), "tournamentSaved")
    t.world:step(10)
    local tournaments, asked = t.c.competitions.tournaments, 0
    local held = tournaments:get(t.key)
    equal(held.editor, t.vice.guid)
    for _ = 1, 20 do
        if not held.stages[t.manual] then
            asked = asked + (tournaments:request(held, t.c.platform:time()) and 1 or 0)
        end
        t.world:step(5)
    end
    equal(held.stages[t.manual].scores[t.member.guid], 10)
    equal(asked, 2)
end)

test("who changes a stage without having the last change of it gives theirs to everybody", function()
    local t = setup()
    local first, second = t.a.competitions.tournaments, t.b.competitions.tournaments
    local before = addon.copy(second:get(t.key).stages[t.manual])
    equal(first:setDouble(first:get(t.key), t.manual, true), "tournamentSaved")
    t.world:step(20)
    -- The change is announced, and its stage never came.
    second:get(t.key).stages[t.manual] = before
    equal(second:confirm(second:get(t.key), t.manual), "tournamentSaved")
    t.world:step(20)
    for _, core in ipairs({ t.a, t.b, t.c, t.d }) do
        local _, held = stageOf(core, t)
        local stage = held.stages[t.manual]
        equal(stage.revision, held.header.stages[t.manual])
        equal(tostring(stage.confirmed) .. " " .. tostring(stage.double), "false nil")
    end
end)

test("two people change two stages in the same moment and both changes stay", function()
    local t = setup()
    local first, second = t.a.competitions.tournaments, t.b.competitions.tournaments
    equal(first:setDouble(first:get(t.key), t.id, true), "tournamentSaved")
    -- Two changes, so that the version of the vice wins.
    for _, double in ipairs({ true, false }) do
        equal(second:setDouble(second:get(t.key), t.manual, double), "tournamentSaved")
    end
    t.world:step(60)
    for _, core in ipairs({ t.a, t.b, t.c, t.d }) do
        local stage, held = stageOf(core, t)
        equal(stage and stage.revision, held.header.stages[t.id])
        equal(stage.double, true)
        equal(held.stages[t.manual].revision, held.header.stages[t.manual])
    end
end)

for _, case in ipairs({
    { "the organizer asks for the stage that another changed in the same moment", "id", "manual" },
    { "a linked stage waits for the change of another before it follows its race", "manual", "id" },
}) do
    test(case[1], function()
        local t = setup()
        local own, other = t[case[2]], t[case[3]]
        local first, second = t.a.competitions.tournaments, t.b.competitions.tournaments
        equal(first:setDouble(first:get(t.key), own, true), "tournamentSaved")
        for _, double in ipairs({ true, false, true }) do
            equal(second:setDouble(second:get(t.key), other, double), "tournamentSaved")
        end
        -- The version of the vice arrives, its stage does not.
        local lost = {}
        for _, packet in ipairs(Wire.stage(second:get(t.key).stages[other])) do
            lost[packet] = true
        end
        t.world.drop = function(packet)
            return packet.channel == "GUILD" and lost[packet.message]
        end
        edit(t, { title = "PvP con un altro nome" })
        t.world:step(60)
        for _, core in ipairs({ t.a, t.b }) do
            local linked, held = stageOf(core, t)
            equal(linked.title, "PvP con un altro nome")
            for _, id in ipairs({ own, other }) do
                equal(held.stages[id].revision, held.header.stages[id])
                equal(held.stages[id].double, true)
            end
        end
    end)
end

-- Two people change a stage while one of them is not heard, and then the guild has one version
-- and that person the other, under the same number.
local function clash(id, quiet, heard, unheard)
    local t = setup()
    local a = unheard == "b" and t.b or t.a
    local b = a == t.a and t.b or t.a
    local first, second = a.competitions.tournaments, b.competitions.tournaments
    t.world.drop = function(packet)
        return packet.from.core == a
    end
    quiet(t, first, first:get(t.key))
    t.world:step(15)
    t.world.drop = nil
    heard(t, second, second:get(t.key))
    t.world:step(90)
    local held = first:get(t.key)
    for _, core in ipairs({ t.a, t.b, t.c, t.d }) do
        local _, record = stageOf(core, t)
        equal(record.header.revision, held.header.revision)
        for stage, revision in pairs(held.header.stages) do
            equal(record.stages[stage].revision, revision)
            equal(Wire.stageBody(record.stages[stage]), Wire.stageBody(held.stages[stage]))
        end
    end
    return held.stages[t[id]]
end

local function double(id)
    return function(t, service, record)
        equal(service:setDouble(record, t[id], true), "tournamentSaved")
    end
end

local function reopen(t, service, record)
    equal(service:confirm(record, t.manual), "tournamentSaved")
end

local function close(t, service, record)
    local linked = record.stages[t.id]
    service:confirmLinked(record, linked, { [t.member.guid] = 10 }, linked.start)
end

for _, unheard in ipairs({ "a", "b" }) do
    local who = unheard == "a" and "the organizer" or "another manager"
    test("two versions of a stage with the same number become one: " .. who .. " was not heard", function()
        clash("manual", double("manual"), reopen, unheard)
        clash("manual", reopen, double("manual"), unheard)
    end)

    test("a stage made double stays so when its results close then: " .. who .. " was not heard", function()
        equal(clash("id", close, double("id"), unheard).double, true)
        equal(clash("id", double("id"), close, unheard).double, true)
    end)
end

test("stage records carry their void state and visibility on the wire", function()
    local at = 1800000000
    local row = {
        packet = "U",
        owner = ("Player-12345-%019x"):format(1),
        id = ("b"):rep(16),
        tournament = ("c"):rep(16),
        revision = 3,
        start = at,
        title = "Tappa",
        confirmed = false,
        scores = {},
        source = ("Player-12345-%019x:%s"):format(2, ("d"):rep(16)),
        void = "cancelled",
        hidden = true,
    }
    local decoded = assert(addon.CompetitionWire.unpack(collect(Wire.stage(row)), at))
    equal(decoded.void, "cancelled")
    equal(decoded.hidden, true)
    row.void, row.hidden = "outside", nil
    decoded = assert(addon.CompetitionWire.unpack(collect(Wire.stage(row)), at))
    equal(decoded.void, "outside")
    equal(decoded.hidden, nil)
    row.confirmed, row.void = true, "cancelled"
    equal(Model.validStage(row), false)
    row.confirmed, row.void, row.source = false, nil, nil
    row.hidden = true
    equal(Model.validStage(row), false)
end)
