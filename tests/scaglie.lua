local addon, World, equal, test = ...
local Model, Codec, Scaglie = addon.CompetitionModel, addon.CompetitionWire, addon.Scaglie
local Tournament, TournamentWire = addon.TournamentModel, addon.TournamentWire

local function draft(core, changes)
    local row = {
        title = "Gara a premi",
        description = "",
        prize = "",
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

local function setTime(world, core, at)
    world.now = world.now + at - core.platform:serverTime()
    world:step(2)
end

local function body(frames, parts)
    local result = {}
    for i, frame in ipairs(frames) do
        local _, _, _, part = addon.RecordWire.fragment(frame, parts or Codec.maxParts)
        result[i] = part
    end
    return table.concat(result)
end

local function notices(core)
    local rows = {}
    for _, entry in
        ipairs(addon.Notifications.list(core.settings, core.character, core.platform:serverTime()))
    do
        if entry.key == "noticeScaglieWon" then
            rows[#rows + 1] = entry
        end
    end
    return rows
end

-- A sealed competition with one client per player. `points` gives each
-- player's score in order; `teams` optionally assigns teams.
local function race(changes, points, teams, cancel)
    local world = World.new()
    local owner = world:player("Owner", 1)
    local a = world:connect(owner)
    local players, clients = {}, {}
    for index = 1, #points do
        players[index] = world:player("Player" .. index, 6)
        clients[index] = world:connect(players[index])
    end
    world:step(8)
    local key = create(a, changes)
    world:step(8)
    for index, client in ipairs(clients) do
        equal(
            client.competitions:join(client.competitions:get(key), teams and teams[index] or 0),
            "competitionJoined"
        )
    end
    world:step(10)
    local rec = a.competitions:get(key)
    setTime(world, a, rec.event.start + 5)
    local now = a.platform:serverTime()
    for index, amount in ipairs(points) do
        if amount > 0 then
            equal(
                a.competitions:score(rec, players[index].guid, 77, amount, "Conferma", now, 41),
                "competitionSaved"
            )
        end
    end
    world:step(10)
    for _, client in ipairs(clients) do
        equal(Scaglie.balance(client, client.character), 0)
    end
    if cancel then
        equal(a.competitions:cancel(rec), "competitionCancelled")
    end
    setTime(world, a, Model.finish(rec.event) + Model.reconciliation)
    local sealed = a.competitions:finalize(rec, nil, "")
    world:step(14)
    return world, a, clients, players, key, sealed
end

test("Scaglie prizes default to none and only valid values pass the model", function()
    equal(Scaglie.normalize({}), nil)
    equal(Scaglie.normalize({ 0, nil, 0 }), nil)
    local prizes = Scaglie.normalize({ 100, nil, 25 })
    equal(prizes[2], 0)
    assert(Scaglie.valid(prizes))
    equal(Scaglie.valid({ -1, 0, 0 }), false)
    equal(Scaglie.valid({ Scaglie.maximum + 1, 0, 0 }), false)
    equal(Scaglie.valid({ 1.5, 0, 0 }), false)
    equal(Scaglie.valid({ 0, 0, 0 }), false)
    equal(Scaglie.decode("S0,0,0"), false)
    equal(Scaglie.decode("S10001,0,0"), false)
    equal(Scaglie.decode("S-1,0,0"), false)
    equal(Scaglie.decode("S1,2"), false)
    equal(Scaglie.decode("S1,2,3")[3], 3)

    local world = World.new()
    local a = world:connect(world:player("Owner", 1))
    world:step(4)
    local plain = create(a)
    equal(a.competitions:get(plain).event.prizes, nil)
    assert(not body(Codec.event(a.competitions:get(plain).event)):find("|S", 1, true))
    for _, bad in ipairs({ { -1, 0, 0 }, { Scaglie.maximum + 1, 0, 0 }, { 0, 0, 0 } }) do
        equal(a.competitions:create(draft(a, { prizes = bad })), "competitionInvalid")
    end
    equal(a.competitions:create(draft(a, { hidden = true, prizes = { 10, 0, 0 } })), "competitionInvalid")
end)

test("competition and revision packets carry the prizes and receivers validate them", function()
    local world = World.new()
    local a = world:connect(world:player("Owner", 1))
    world:step(4)
    local key = create(
        a,
        { kind = 2, creatureDrops = true, prizes = { 100, 50, 0 }, rules = { { id = 2770, points = 1 } } }
    )
    local event = a.competitions:get(key).event
    local at = a.platform:serverTime()
    local text = body(Codec.event(event))
    assert(text:sub(-12) == "|D|S100,50,0")
    local row = assert(Codec.unpack(text, at))
    equal(row.prizes[1], 100)
    equal(row.prizes[2], 50)
    equal(row.creatureDrops, true)
    equal(Codec.unpack(text:gsub("S100,50,0$", "S100,50,-1"), at), nil)
    equal(Codec.unpack(text:gsub("S100,50,0$", "S10001,0,0"), at), nil)
    equal(Codec.unpack(text .. "|S1,0,0", at), nil)
    local revision = {}
    for field, value in pairs(event) do
        revision[field] = value
    end
    revision.revision, revision.edited = 1, at
    local v = assert(Codec.unpack(body(Codec.revision(revision)), at))
    equal(v.prizes[1], 100)
    revision.prizes = nil
    equal(Codec.unpack(body(Codec.revision(revision)), at).prizes, nil)
    revision.prizes, revision.hidden = { 5, 0, 0 }, true
    equal(Codec.unpack(body(Codec.revision(revision)), at), nil)
    local header = {
        owner = event.owner,
        id = event.id,
        revision = 1,
        first = at - 100,
        finish = at + 100,
        title = "Coppa",
        stages = {},
        prizes = { 300, 150, 75 },
    }
    local unpacked = assert(TournamentWire.unpack(body(TournamentWire.header(header)), at))
    equal(unpacked.prizes[3], 75)
    header.prizes = nil
    equal(TournamentWire.unpack(body(TournamentWire.header(header)), at).prizes, nil)
    local bad = body(TournamentWire.header(header)) .. "|S0,0,0"
    equal(TournamentWire.unpack(bad, at), nil)
end)

test("prizes change only before the start and reach the other clients", function()
    local world = World.new()
    local owner, player = world:player("Owner", 1), world:player("Player", 6)
    local a, b = world:connect(owner), world:connect(player)
    world:step(8)
    local key = create(a)
    world:step(8)
    local rec = a.competitions:get(key)
    local changes = {}
    for _, field in ipairs(Model.editable) do
        changes[field] = rec.event[field]
    end
    changes.prizes = { 40, 20, 10 }
    equal(a.competitions:edit(rec, changes), "competitionEdited")
    world:step(10)
    equal(b.competitions:get(key).event.prizes[1], 40)
    setTime(world, a, rec.event.start + 5)
    changes.prizes = { 80, 20, 10 }
    equal(a.competitions:edit(rec, changes), "competitionEditLocked")
    equal(rec.event.prizes[1], 40)
end)

test("Scaglie are credited only at the seal, ties share a place and a team splits nothing", function()
    local world, a, clients, players, key, sealed = race({ prizes = { 100, 50, 25 } }, { 3, 3, 2, 1, 0 })
    equal(sealed, "competitionFinalized")
    -- Two tied first places, then third place: no second prize.
    equal(Scaglie.balance(clients[1], players[1].guid), 100)
    equal(Scaglie.balance(clients[2], players[2].guid), 100)
    equal(Scaglie.balance(clients[3], players[3].guid), 25)
    equal(Scaglie.balance(clients[4], players[4].guid), 0)
    equal(Scaglie.balance(clients[5], players[5].guid), 0)
    -- Every client derives the same ledger.
    equal(Scaglie.balance(a, players[3].guid), 25)
    equal(Scaglie.balance(clients[4], players[1].guid), 100)
    local movement = Scaglie.movements(clients[3], players[3].guid)[1]
    equal(movement.place, 3)
    equal(movement.amount, 25)
    equal(movement.title, "Gara a premi")
    -- One notice per credit, not repeated on reload.
    equal(#notices(clients[1]), 1)
    equal(notices(clients[1])[1].points, 100)
    equal(#notices(clients[4]), 0)
    local again = world:connect(players[1], clients[1].db)
    world:step(8)
    addon.Scaglie.notify(again)
    equal(#notices(again), 1)
    -- The archive carries the awards to a client that missed the race.
    world.now = world.now + Model.retention + 120
    world:step(14)
    equal(a.competitions:get(key), nil)
    equal(Scaglie.balance(a, players[1].guid), 100)
    local fresh = world:connect(world:player("Fresh", 6))
    a:rosterChanged()
    world:step(5)
    fresh.competitions:touchArchive()
    world:step(18)
    equal(Scaglie.balance(fresh, players[2].guid), 100)
    equal(Scaglie.balance(fresh, players[3].guid), 25)
end)

test("team competitions credit each member of a placed team", function()
    local _, _, clients, players = race({ teams = 2, prizes = { 60, 30, 0 } }, { 1, 2, 4, 0 }, { 1, 1, 2, 2 })
    equal(Scaglie.balance(clients[1], players[3].guid), 60)
    equal(Scaglie.balance(clients[1], players[4].guid), 60)
    equal(Scaglie.balance(clients[1], players[1].guid), 30)
    equal(Scaglie.balance(clients[1], players[2].guid), 30)
end)

test("cancelled competitions and races without points award nothing", function()
    local _, _, clients, players, _, sealed = race({ prizes = { 100, 50, 25 } }, { 3, 2 }, nil, true)
    equal(sealed, "competitionDenied")
    equal(Scaglie.balance(clients[1], players[1].guid), 0)
    local _, _, others, members = race({ prizes = { 100, 50, 25 } }, { 0, 0 })
    equal(Scaglie.balance(others[1], members[1].guid), 0)
    equal(#notices(others[1]), 0)
end)

test("hidden competitions cannot carry prizes, so their seal credits nothing", function()
    local world = World.new()
    local a = world:connect(world:player("Owner", 1))
    world:step(4)
    local rec =
        { event = { hidden = true, prizes = { 10, 0, 0 }, teams = 0 }, seal = {}, players = {}, ledger = {} }
    equal(Scaglie.competitionAwards(rec), nil)
    local key = create(a, { prizes = { 10, 0, 0 } })
    local record = a.competitions:get(key)
    local changes = {}
    for _, field in ipairs(Model.editable) do
        changes[field] = record.event[field]
    end
    changes.hidden = true
    equal(a.competitions:edit(record, changes), "competitionInvalid")
end)

test("a concluded tournament credits its standings once every stage is held", function()
    local world = World.new()
    local organizer, first, second, third =
        world:player("Organizer", 1),
        world:player("First", 6),
        world:player("Second", 6),
        world:player("Third", 6)
    local owner, b = world:connect(organizer), world:connect(first)
    world:connect(second)
    world:step(6)
    local service = owner.competitions.tournaments
    local now = owner.platform:serverTime()
    equal(service:create("Coppa", now - 86400, now + 86400, { -5, 0, 0 }), "scagliePrizeInvalid")
    local status, key = service:create("Coppa", now - 86400, now + 86400, { 300, 150, 75 })
    equal(status, "tournamentSaved")
    local tournament = assert(service:get(key))
    local _, stage = service:addStage(tournament, "Pesca", now - 3600)
    equal(
        service:setScores(tournament, stage, { [first.guid] = 30, [second.guid] = 20, [third.guid] = 20 }),
        "tournamentSaved"
    )
    equal(service:confirm(tournament, stage), "tournamentSaved")
    world:step(20)
    equal(Scaglie.balance(b, first.guid), 0)
    local replica = assert(b.competitions.tournaments:get(key))
    equal(replica.header.prizes[1], 300)
    equal(service:close(tournament), "tournamentClosed")
    world:step(20)
    equal(Scaglie.balance(b, first.guid), 300)
    equal(Scaglie.balance(b, second.guid), 150)
    equal(Scaglie.balance(b, third.guid), 150)
    equal(Scaglie.balance(owner, third.guid), 150)
    equal(Scaglie.movements(b, first.guid)[1].kind, "tournament")
    equal(#notices(b), 1)
    equal(notices(b)[1].points, 300)
    -- A replica without the stages of the closing header credits nothing yet.
    local partial = { header = replica.header, stages = {} }
    equal(Scaglie.tournamentAwards(partial), nil)
    equal(
        Tournament.validHeader({
            owner = organizer.guid,
            id = tournament.header.id,
            revision = 1,
            first = 1,
            finish = 2,
            title = "x",
            stages = {},
            prizes = { 1, 2 },
        }, now),
        false
    )
end)
