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
local function race(changes, points, teams, cancel, prepare)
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
    if prepare then
        prepare(a, clients, players, rec)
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
    equal(a.competitions:create(draft(a, { hidden = true, prizes = { 10, 0, 0 } })), "competitionSaved")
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
    equal(Codec.unpack(body(Codec.revision(revision)), at).prizes[1], 5)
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

test("prizes change until the race ends and reach the other clients", function()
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
    equal(a.competitions:edit(rec, changes), "competitionEdited")
    world:step(10)
    equal(b.competitions:get(key).event.prizes[1], 80)
    setTime(world, a, Model.finish(rec.event) + 1)
    changes.prizes = { 1, 0, 0 }
    equal(a.competitions:edit(rec, changes), "competitionEditLocked")
    equal(rec.event.prizes[1], 80)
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

test("a hidden competition credits its prizes on every client once the seal reveals it", function()
    local hiddenTotals
    local world, a, clients, players, _, sealed = race(
        { hidden = true, prizes = { 100, 50, 0 } },
        { 3, 1, 0 },
        nil,
        nil,
        function(_, others, _, rec)
            -- During the race nobody but the organizer holds the standings.
            hiddenTotals = 0
            for _, client in ipairs(others) do
                local copy = client.competitions:get(Model.key(rec.event))
                equal(copy.head, 0)
                equal(client.competitions:canSeeScores(copy), false)
                for _, row in ipairs(Model.board(copy)) do
                    hiddenTotals = hiddenTotals + row.total
                end
            end
        end
    )
    equal(sealed, "competitionFinalized")
    equal(hiddenTotals, 0)
    world:step(14)
    for _, client in ipairs(clients) do
        equal(Scaglie.balance(client, players[1].guid), 100)
        equal(Scaglie.balance(client, players[2].guid), 50)
        equal(Scaglie.balance(client, players[3].guid), 0)
    end
    equal(Scaglie.balance(a, players[1].guid), 100)
    equal(notices(clients[1])[1].points, 100)
    -- Editing a prized competition to hidden is allowed before the start.
    local other = create(a, { prizes = { 10, 0, 0 } })
    local record = a.competitions:get(other)
    local changes = {}
    for _, field in ipairs(Model.editable) do
        changes[field] = record.event[field]
    end
    changes.hidden = true
    equal(a.competitions:edit(record, changes), "competitionEdited")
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
    equal(Scaglie.tournamentStandings(partial), nil)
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

-- Ties on points: more Scaglie held before the race rank higher.

local ids = { "Player-1-0000000A", "Player-1-0000000B", "Player-1-0000000C", "Player-1-0000000D" }
local A, B, C, D = ids[1], ids[2], ids[3], ids[4]

-- An archived competition result with prizes and prize standings.
local function result(id, at, prizes, standings)
    local participants = {}
    for _, entry in ipairs(standings) do
        for _, guid in ipairs(entry.members) do
            participants[guid] = { team = entry.team or 0, won = entry.rank == 1 }
        end
    end
    return {
        id = A .. ":" .. id,
        owner = A,
        kind = "competition",
        competitionKind = 5,
        teams = standings[1].team and 2 or 0,
        at = at,
        title = "Gara " .. id,
        hidden = false,
        participants = participants,
        prizes = prizes,
        standings = standings,
    }
end

local function guildOf(rows)
    local guild = { competitionResults = {} }
    for _, row in ipairs(rows) do
        guild.competitionResults[row.id] = row
    end
    return guild
end

local function awardsOf(guild, id)
    return Scaglie.raceAwards({ guild = guild }, "c:" .. A .. ":" .. id)
end

local hexA, hexB, hexC = ("a"):rep(16), ("b"):rep(16), ("c"):rep(16)

test("a tie on points goes to the entry with more Scaglie from earlier races", function()
    local guild = guildOf({
        result(hexA, 100, { 40, 0, 0 }, { { rank = 1, members = { B } } }),
        result(hexB, 200, { 100, 50, 25 }, {
            { rank = 1, members = { A } },
            { rank = 1, members = { B } },
            { rank = 3, members = { C } },
        }),
    })
    local awards = awardsOf(guild, hexB)
    equal(awards[B].place, 1)
    equal(awards[B].amount, 100)
    equal(awards[A].place, 2)
    equal(awards[A].amount, 50)
    equal(awards[C].place, 3)
    equal(Scaglie.balance({ guild = guild }, B), 140)
    equal(Scaglie.balance({ guild = guild }, A), 50)
    -- A prize of the shared second place reaches the loser of a tie there.
    local second = guildOf({
        result(hexA, 100, { 40, 0, 0 }, { { rank = 1, members = { C } } }),
        result(hexB, 200, { 0, 0, 25 }, {
            { rank = 1, members = { A } },
            { rank = 2, members = { B } },
            { rank = 2, members = { C } },
        }),
    })
    equal(awardsOf(second, hexB)[B].amount, 25)
    equal(awardsOf(second, hexB)[C], nil)
end)

test("equal Scaglie before the race still share the place", function()
    local guild = guildOf({
        result(hexA, 100, { 30, 0, 0 }, { { rank = 1, members = { A } }, { rank = 1, members = { B } } }),
        result(hexB, 200, { 100, 50, 25 }, {
            { rank = 1, members = { A } },
            { rank = 1, members = { B } },
            { rank = 3, members = { C } },
        }),
    })
    local awards = awardsOf(guild, hexB)
    equal(awards[A].place, 1)
    equal(awards[B].place, 1)
    equal(awards[B].amount, 100)
    equal(awards[C].place, 3)
    equal(Scaglie.balance({ guild = guild }, A), 130)
    -- Three tied entries, one ahead: 1, then 2 and 2 for the other two.
    local three = guildOf({
        result(hexA, 100, { 10, 0, 0 }, { { rank = 1, members = { C } } }),
        result(hexB, 200, { 100, 50, 25 }, {
            { rank = 1, members = { A } },
            { rank = 1, members = { B } },
            { rank = 1, members = { C } },
        }),
    })
    local placed = awardsOf(three, hexB)
    equal(placed[C].place, 1)
    equal(placed[A].place, 2)
    equal(placed[B].place, 2)
    equal(placed[B].amount, 50)
end)

test("a team tie compares the sum of its members' Scaglie", function()
    local guild = guildOf({
        result(hexA, 100, { 6, 5, 0 }, { { rank = 1, members = { A } }, { rank = 2, members = { B } } }),
        result(hexB, 150, { 8, 0, 0 }, { { rank = 1, members = { C } } }),
        result(hexC, 200, { 60, 30, 0 }, {
            { rank = 1, team = 1, members = { A, B } },
            { rank = 1, team = 2, members = { C, D } },
        }),
    })
    -- Team 1 held 6 + 5 = 11, team 2 held 8 + 0.
    local awards = awardsOf(guild, hexC)
    equal(awards[A].place, 1)
    equal(awards[B].amount, 60)
    equal(awards[C].place, 2)
    equal(awards[D].amount, 30)
end)

test("races finalized at the same time count in race id order", function()
    local function tie(firstId, secondId)
        local guild = guildOf({
            result(firstId, 100, { 40, 0, 0 }, { { rank = 1, members = { B } } }),
            result(
                secondId,
                100,
                { 100, 50, 0 },
                { { rank = 1, members = { A } }, { rank = 1, members = { B } } }
            ),
        })
        return awardsOf(guild, secondId)
    end
    -- The prize race comes before the tie in id order: B is ahead.
    equal(tie(hexA, hexB)[B].place, 1)
    equal(tie(hexA, hexB)[A].place, 2)
    -- It comes after: nobody held anything at the tie, so they share.
    equal(tie(hexB, hexA)[B].place, 1)
    equal(tie(hexB, hexA)[A].place, 1)
    -- A tournament closed at the same time: "c:" sorts before "t:".
    local guild = guildOf({
        result(hexA, 100, { 100, 50, 0 }, { { rank = 1, members = { A } }, { rank = 1, members = { B } } }),
    })
    local first = "Player-1-0000000E"
    guild.tournaments = {
        [B .. ":" .. hexA] = {
            header = {
                closed = 100,
                first = 1,
                finish = 99,
                prizes = { 40, 0, 0 },
                title = "Coppa",
                stages = {},
            },
            stages = {},
        },
    }
    local original = addon.TournamentModel.stages
    addon.TournamentModel.stages = function()
        return { { id = "s", confirmed = true, scores = { [B] = 5, [first] = 1 } } }, true
    end
    local ok, err = pcall(function()
        equal(awardsOf(guild, hexA)[A].place, 1)
        equal(awardsOf(guild, hexA)[B].place, 1)
        equal(Scaglie.raceAwards({ guild = guild }, "t:" .. B .. ":" .. hexA)[B].amount, 40)
        equal(Scaglie.balance({ guild = guild }, B), 140)
    end)
    addon.TournamentModel.stages = original
    assert(ok, err)
end)

test("every client derives the same places whatever order it learnt the races in", function()
    local rows = {
        result(hexA, 100, { 40, 20, 0 }, { { rank = 1, members = { C } }, { rank = 2, members = { D } } }),
        result(hexB, 200, { 100, 50, 25 }, {
            { rank = 1, members = { A } },
            { rank = 1, members = { C } },
            { rank = 1, members = { D } },
        }),
        result(hexC, 300, { 10, 5, 0 }, { { rank = 1, members = { A } }, { rank = 1, members = { D } } }),
    }
    local forward = guildOf(rows)
    local backward = guildOf({ rows[3], rows[1], rows[2] })
    local _, left = Scaglie.ledger(forward)
    local _, right = Scaglie.ledger(backward)
    for _, guid in ipairs(ids) do
        equal(left[guid], right[guid])
    end
    -- C (40) beats D (20); then D (20 + 50) beats A (25).
    equal(left[C], 140)
    equal(left[D], 80)
    equal(left[A], 30)
    local again = guildOf(rows)
    equal(Scaglie.balance({ guild = again }, D), 80)
end)

test("the archive carries prizes and prize standings and receivers derive the same places", function()
    local row = result(hexB, 200, { 100, 50, 25 }, {
        { rank = 1, team = 1, members = { A, B } },
        { rank = 1, team = 2, members = { C } },
        { rank = 3, team = 3, members = {} },
    })
    row.teams = 3
    row.participants[D] = { team = 3, won = false }
    local text = body(Codec.archive(row))
    local now = 1000
    local unpacked = assert(Codec.unpack(text, now))
    equal(unpacked.prizes[1], 100)
    equal(#unpacked.standings, 3)
    equal(unpacked.standings[1].members[2], B)
    equal(#unpacked.standings[3].members, 0)
    local earlier = result(hexA, 100, { 9, 0, 0 }, { { rank = 1, members = { C } } })
    local sender = guildOf({ earlier, row })
    local receiver = guildOf({ earlier, unpacked })
    local sent, got = awardsOf(sender, hexB), awardsOf(receiver, hexB)
    for _, guid in ipairs(ids) do
        equal(got[guid] and got[guid].amount, sent[guid] and sent[guid].amount)
    end
    equal(got[C].place, 1)
    equal(got[A].place, 2)
    -- Without prizes the archive keeps the earlier eight fields.
    row.prizes, row.standings = nil, nil
    local plain = body(Codec.archive(row))
    assert(not plain:find("|S", 1, true))
    equal(assert(Codec.unpack(plain, now)).standings, nil)
    -- Malformed standings make the packet invalid.
    local head = text:match("^(.*|S100,50,25|)")
    for _, bad in ipairs({ "2:1", "1:9", "1:1+1", "1:1,3:2", "4:1", "1:0", "", "1:x" }) do
        equal(Codec.unpack(head .. bad, now), nil)
    end
    equal(Codec.unpack(head:gsub("S100,50,25", "S0,0,0") .. "1:1", now), nil)
    equal(Codec.unpack(text:match("^(.*)|[^|]*$"), now), nil)
    assert(Codec.unpack(head .. "1:1,1:2,3:3", now))
end)

test("a sealed tie on points credits the member with more Scaglie on every client", function()
    local earlier
    local world, a, clients, players, key = race(
        { prizes = { 100, 50, 25 } },
        { 3, 3, 1 },
        nil,
        nil,
        function(owner, cores, members)
            earlier = result(hexA, owner.platform:serverTime() - 3600, { 40, 0, 0 }, {
                { rank = 1, members = { members[2].guid } },
            })
            earlier.id, earlier.owner = owner.character .. ":" .. hexA, owner.character
            for _, core in ipairs(cores) do
                core.guild.competitionResults = core.guild.competitionResults or {}
                core.guild.competitionResults[earlier.id] = earlier
            end
            owner.guild.competitionResults = owner.guild.competitionResults or {}
            owner.guild.competitionResults[earlier.id] = earlier
        end
    )
    for _, core in ipairs({ a, clients[1], clients[2], clients[3] }) do
        equal(Scaglie.balance(core, players[2].guid), 140)
        equal(Scaglie.balance(core, players[1].guid), 50)
        equal(Scaglie.balance(core, players[3].guid), 25)
    end
    equal(Scaglie.movements(clients[1], players[1].guid)[1].place, 2)
    equal(notices(clients[1])[1].points, 50)
    -- The stored outcome keeps the standings, not the places.
    local stored = a.guild.competitionResults[key]
    equal(stored.standings[1].rank, 1)
    equal(stored.standings[2].rank, 1)
    -- The archive round trip gives the same places.
    local unpacked = assert(Codec.unpack(body(Codec.archive(stored)), a.platform:serverTime()))
    local receiver = guildOf({ earlier, unpacked })
    local awards = Scaglie.raceAwards({ guild = receiver }, "c:" .. key)
    equal(awards[players[2].guid].place, 1)
    equal(awards[players[1].guid].place, 2)
    equal(world ~= nil, true)
end)

test("the administrator reads the latest prizes by race and place, with their sign", function()
    local now, reads = 1000, 0
    local guild = guildOf({
        result(hexA, 100, { 40, 20, 0 }, { { rank = 1, members = { D } }, { rank = 2, members = { A } } }),
        result(hexB, 200, { 100, 50, 25 }, {
            { rank = 1, members = { C } },
            { rank = 2, members = { B } },
            { rank = 3, members = { A } },
        }),
    })
    local page = addon.AdminView.new({
        guild = guild,
        platform = {
            serverTime = function()
                return now
            end,
        },
    })
    local ledger = Scaglie.ledger
    Scaglie.ledger = function(...)
        reads = reads + 1
        return ledger(...)
    end
    local function latest()
        local rows = {}
        for index, row in ipairs(page:latestAwards()) do
            rows[index] = row.guid:sub(-1) .. row.amount
        end
        return table.concat(rows, " ")
    end
    local ok, err = pcall(function()
        equal(latest(), "C100 B50 A25 D40")
        -- Taken by hand after the races; the ledger is read again in a while.
        guild.adjustments = {
            [hexC] = {
                kind = "C",
                key = A .. ":" .. ("0"):rep(16),
                title = "x",
                target = D,
                at = 300,
                points = 0,
                scaglie = -30,
            },
        }
        now = now + 4
        equal(latest(), "C100 B50 A25 D40")
        equal(reads, 1)
        now = now + 1
        equal(latest(), "D-30 C100 B50 A25")
        equal(reads, 2)
        -- Another guild is another ledger.
        page.core.guild = guildOf({})
        equal(latest(), "")
    end)
    Scaglie.ledger = ledger
    assert(ok, err)
end)
