local addon, World, equal, test = ...
local Model, Wire = addon.TournamentModel, addon.TournamentWire
local Competition = addon.CompetitionModel

local function guid(index)
    return ("Player-12345-%019x"):format(index)
end

local function collect(frames)
    local body = {}
    for i, frame in ipairs(frames) do
        body[i] = select(4, addon.RecordWire.fragment(frame, addon.CompetitionWire.maxParts))
    end
    return table.concat(body)
end

test("stages give points by place with ties, a floor of one and a double value", function()
    local header, scores = { placement = true }, {}
    for index = 1, 10 do
        scores[guid(index)] = 1000 - index
    end
    scores[guid(11)], scores[guid(12)] = 0, -5
    local points, places = Model.award(header, {}, scores)
    for index, expected in ipairs({ 10, 8, 6, 5, 4, 3, 2, 1, 1, 1, 0, 0 }) do
        equal(points[guid(index)], expected)
    end
    equal(places[guid(10)], 10)
    equal(places[guid(11)], nil)
    -- A rare catch changes the winner's score and nobody's points.
    scores[guid(1)] = 500000
    equal(Model.award(header, {}, scores)[guid(2)], 8)
    -- Equal scores share the place and the next one is skipped.
    points = Model.award(header, { double = true }, { [guid(1)] = 9, [guid(2)] = 9, [guid(3)] = 4 })
    equal(points[guid(1)], 20)
    equal(points[guid(2)], 20)
    equal(points[guid(3)], 12)
    -- A tournament from an earlier version keeps adding competition points.
    equal(Model.award({}, {}, scores)[guid(1)], 500000)
end)

test("placement, double stages and team places survive the wire and malformed fields do not", function()
    local at = 1800000000
    local header = {
        packet = "T",
        owner = guid(1),
        id = ("a"):rep(16),
        revision = 1,
        first = at - 86400,
        finish = at + 86400,
        title = "Torneo",
        stages = {},
    }
    for _, prizes in ipairs({ false, { 30, 20, 10 } }) do
        header.prizes = prizes or nil
        for _, placement in ipairs({ false, true }) do
            header.placement = placement or nil
            local body = collect(Wire.header(header))
            local decoded = assert(addon.CompetitionWire.unpack(body, at))
            equal(decoded.placement, header.placement)
            assert(addon.Scaglie.same(decoded.prizes, header.prizes))
            equal(addon.CompetitionWire.unpack(body .. "|X", at), nil)
            if placement then
                equal(addon.CompetitionWire.unpack(body .. "|P", at), nil)
            end
        end
    end

    local scores, places = {}, {}
    for index = 1, Competition.maximumPlayers do
        scores[guid(index)] = -Model.maximumPoints
        places[guid(index)] = index % 5 > 0 and index % 5 or nil
    end
    local stage = {
        packet = "U",
        owner = guid(1),
        id = ("b"):rep(16),
        tournament = ("c"):rep(16),
        revision = 4294967295,
        start = 4294967295,
        title = ("è"):rep(30),
        confirmed = true,
        scores = scores,
        places = places,
        double = true,
        source = guid(1) .. ":" .. ("d"):rep(16),
    }
    local body = collect(assert(Wire.stage(stage)))
    local decoded = assert(addon.CompetitionWire.unpack(body, at))
    equal(decoded.double, true)
    for index = 1, Competition.maximumPlayers do
        equal(decoded.places[guid(index)], places[guid(index)])
    end
    equal(addon.CompetitionWire.unpack(body .. "1", at), nil)
    equal(addon.CompetitionWire.unpack(body:sub(1, -2) .. "7", at), nil)
    stage.double = nil
    decoded = assert(addon.CompetitionWire.unpack(collect(Wire.stage(stage)), at))
    equal(decoded.double, nil)
    equal(decoded.places[guid(1)], 1)
    stage.places = nil
    body = collect(Wire.stage(stage))
    assert(addon.CompetitionWire.unpack(body, at))
    equal(addon.CompetitionWire.unpack(body .. "|1", at), nil)

    local answer = { id = stage.source, start = at - 10, tournamentScores = { [guid(2)] = 5, [guid(3)] = 0 } }
    answer.tournamentPlaces = { [guid(2)] = 1, [guid(3)] = 1 }
    decoded = assert(addon.CompetitionWire.unpack(collect(Wire.archive(answer)), at))
    equal(decoded.places[guid(3)], 1)
end)

test("a tournament ranks a team stage by team and converges on every client", function()
    local world = World.new()
    local leader, second, third =
        world:player("Leader", 1), world:player("Second", 6), world:player("Third", 6)
    local a, b, c = world:connect(leader), world:connect(second), world:connect(third)
    world:step(6)
    local service, at = a.competitions.tournaments, a.platform:serverTime()
    local first, finish = at - 86400, at + 86400
    local _, key = service:create("Torneo", first, finish, { 100, 50, 25 })
    local tournament = assert(service:get(key))
    equal(tournament.header.placement, true)
    local _, fishing = service:addStage(tournament, "Pesca", at - 1)
    service:setScores(tournament, fishing, { [leader.guid] = 900, [second.guid] = 20, [third.guid] = 10 })
    equal(service:confirm(tournament, fishing), "tournamentSaved")
    equal(
        b.competitions.tournaments:setDouble(b.competitions.tournaments:get(key), fishing, true),
        "competitionDenied"
    )

    local _, source = a.competitions:create({
        title = "A squadre",
        description = "",
        prize = "",
        start = at + 90,
        duration = 5,
        kind = 5,
        zone = 41,
        hidden = false,
        teams = 2,
        minimum = 0,
        maximum = 0,
        rules = { { id = 1, points = 10 } },
    })
    local record = assert(a.competitions:get(source))
    equal(a.competitions:join(record, 1), "competitionJoined")
    world:step(15)
    equal(b.competitions:join(assert(b.competitions:get(source)), 2), "competitionJoined")
    equal(c.competitions:join(assert(c.competitions:get(source)), 2), "competitionJoined")
    world:step(15)
    local _, id = service:addStage(tournament, nil, nil, source)
    equal(service:setDouble(tournament, id, true), "tournamentSaved")
    world.now = world.now + record.event.start - a.platform:serverTime() + 1
    local observed = a.platform:serverTime()
    equal(a.competitions:score(record, leader.guid, 1, 2, "Risultato", observed, 41), "competitionSaved")
    equal(a.competitions:score(record, second.guid, 1, 3, "Risultato", observed, 41), "competitionSaved")
    world:step(20)

    local function totals(client)
        local tournaments = client.competitions.tournaments
        local row = assert(tournaments:get(key))
        local _, members = Model.board(tournaments:stages(row, first, finish), function(stage)
            return (tournaments:awarded(row, stage))
        end)
        return members[leader.guid].total, members[second.guid].total, members[third.guid].total
    end
    -- The winning team's members take 10 x 2 each, also the one without points.
    local function check(client)
        local one, two, three = totals(client)
        equal(one, 10 + 16)
        equal(two, 8 + 20)
        equal(three, 6 + 20)
    end
    check(a)
    check(c)
    world.now = world.now
        + Competition.finish(record.event)
        + Competition.reconciliation
        - a.platform:serverTime()
    equal(a.competitions:finalize(record, nil, ""), "competitionFinalized")
    world:step(45)
    assert(tournament.stages[id].confirmed)
    equal(tournament.stages[id].double, true)
    equal(service:close(tournament), "tournamentClosed")
    equal(service:setDouble(tournament, id, false), "competitionDenied")
    world:step(35)
    check(a)
    check(b)
    check(c)
    -- The Scaglie follow the tournament points: tied members share the place.
    equal(addon.Scaglie.balance(c, second.guid), 100)
    equal(addon.Scaglie.balance(c, leader.guid), 50)
    equal(addon.Scaglie.balance(c, third.guid), 50)
end)
