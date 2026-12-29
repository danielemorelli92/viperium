local addon, World, equal, test = ...
local Model, Wire = addon.TournamentModel, addon.TournamentWire
local Competition = addon.CompetitionModel

local function score(record, service, first, finish)
    local stages, complete = Model.stages(record, first, finish)
    assert(complete)
    local rows, byMember = Model.board(stages, function(stage)
        return service:points(stage)
    end)
    return rows, byMember
end

local function collect(frames)
    local body = {}
    for i, frame in ipairs(frames) do
        local _, index, total, part = addon.RecordWire.fragment(frame, addon.CompetitionWire.maxParts)
        equal(index, i)
        equal(total, #frames)
        body[i] = part
    end
    return table.concat(body)
end

test(
    "tournaments combine past manual and linked results, respect date boundaries and survive archive and reload",
    function()
        local world = World.new()
        local player = world:player("Organizer", 1)
        local peer = world:player("Member", 6)
        local owner, other = world:connect(player), world:connect(peer)
        world:step(4)
        local competitions = owner.competitions
        local service = competitions.tournaments
        local now = owner.platform:serverTime()
        local first, finish = now - 7 * 86400, now + 86400
        local status, key = service:create("Torneo di prova", first, finish)
        equal(status, "tournamentSaved")
        equal(other.competitions.tournaments:create("No", first, finish), "competitionDenied")
        local tournament = assert(service:get(key))
        equal(service:addStage(tournament, "Troppo presto", first - 1), "tournamentInvalidStage")
        equal(service:addStage(tournament, "Troppo tardi", finish), "tournamentInvalidStage")
        local added, firstStage = service:addStage(tournament, "Pesca", first)
        equal(added, "tournamentSaved")
        equal(
            service:setScores(tournament, firstStage, { [player.guid] = 20, [peer.guid] = 10 }),
            "tournamentSaved"
        )
        local revision = tournament.header.revision
        equal(
            service:setScores(tournament, firstStage, { [player.guid] = 999, ["wrong"] = 23 }),
            "tournamentInvalidScore"
        )
        equal(tournament.header.revision, revision)
        equal(service:setScores(tournament, firstStage, { [player.guid] = 20 }), "tournamentSaved")
        equal(tournament.header.revision, revision)
        equal(service:confirm(tournament, firstStage), "tournamentSaved")

        local draft = {
            title = "PvP",
            description = "",
            prize = "",
            start = now + 90,
            duration = 5,
            kind = 5,
            zone = 41,
            hidden = false,
            teams = 2,
            minimum = 0,
            maximum = 0,
            rules = { { id = 1, points = 10 } },
        }
        local _, contestKey = competitions:create(draft)
        assert(contestKey)
        local record = assert(competitions:get(contestKey))
        equal(competitions:join(record, 1), "competitionJoined")
        world:step(15)
        equal(other.competitions:join(assert(other.competitions:get(contestKey)), 1), "competitionJoined")
        world:step(10)
        local linked, secondStage = service:addStage(tournament, nil, nil, contestKey)
        equal(linked, "tournamentSaved")
        equal(service:addStage(tournament, nil, nil, contestKey), "tournamentInvalidStage")
        equal(service:close(tournament), "tournamentStageNotReady")
        local hidden = {}
        for field, value in pairs(draft) do
            hidden[field] = value
        end
        hidden.hidden = true
        local _, hiddenKey = competitions:create(hidden)
        assert(hiddenKey)
        equal(service:addStage(tournament, nil, nil, hiddenKey), "tournamentInvalidStage")
        world.now = world.now + 75
        local observed = owner.platform:serverTime()
        equal(competitions:score(record, player.guid, 1, 1, "Risultato", observed, 41), "competitionSaved")
        equal(competitions:score(record, peer.guid, 1, 3, "Risultato", observed, 41), "competitionSaved")
        local provisional = score(tournament, service, first, finish)
        equal(provisional[1].guid, peer.guid)
        equal(provisional[1].total, 40)
        world.now = world.now
            + Competition.finish(record.event)
            + Competition.reconciliation
            - owner.platform:serverTime()
        equal(competitions:finalize(record, nil, ""), "competitionFinalized")
        world:step(45)
        assert(tournament.stages[secondStage].confirmed)
        local _, onlyFirst = score(tournament, service, first, draft.start)
        equal(onlyFirst[player.guid].total, 20)
        equal(onlyFirst[peer.guid].stages[secondStage], nil)
        local rows, total = score(tournament, service, first, finish)
        equal(rows[1].guid, peer.guid)
        equal(rows[1].rank, 1)
        equal(total[peer.guid].stages[firstStage], 10)
        equal(total[peer.guid].stages[secondStage], 30)
        equal(total[player.guid].total, 30)
        equal(service:close(tournament), "tournamentClosed")
        assert(tournament.header.closed < finish)
        equal(service:removeStage(tournament, secondStage), "competitionDenied")
        world:step(35)
        local replica = assert(other.competitions.tournaments:get(key))
        assert(replica.header.closed)
        equal(score(replica, other.competitions.tournaments, first, finish)[1].total, 40)

        world.now = world.now + Competition.retention + 86400
        competitions:prune(owner.platform:serverTime())
        equal(competitions:get(contestKey), nil)
        owner = world:connect(player, owner.db)
        world:step(4)
        service = owner.competitions.tournaments
        equal(score(assert(service:get(key)), service, first, finish)[1].total, 40)

        local late = world:connect(world:player("Late member", 6))
        owner:rosterChanged()
        world:step(4)
        local lateService = late.competitions.tournaments
        lateService:discover(late.platform:time())
        world:step(15)
        local recovered = assert(lateService:get(key))
        assert(recovered.header.closed)
        -- Its stages arrive too, without its page: the prizes need them.
        world:step(45)
        equal(select(2, Model.stages(recovered, first, finish)), true)
        equal(score(recovered, lateService, first, finish)[1].total, 40)
    end
)

test(
    "tournament snapshots reject forged, replayed and removed stages and bound full score packets",
    function()
        local world = World.new()
        local player, guest = world:player("Organizer", 1), world:player("Guest", 6)
        local a, b = world:connect(player), world:connect(guest)
        world:step(5)
        local service, remote = a.competitions.tournaments, b.competitions.tournaments
        local at = a.platform:serverTime()
        local _, key = service:create("Torneo | accenti è", at - 86400, at + 86400)
        local record = assert(service:get(key))
        local _, id = service:addStage(record, "Tappa", at - 1)
        local stale = record.header
        local stage = record.stages[id]
        world:step(30)
        local copy = assert(remote:get(key))
        equal(remote:accept(stage, guest.guid), false)
        equal(remote:accept(stage, player.guid), false)
        equal(service:removeStage(record, id), "tournamentSaved")
        world:step(30)
        equal(remote:accept(stale, player.guid), false)
        equal(remote:accept(stage, player.guid), false)
        equal(next(copy.stages), nil)

        local scores = {}
        for i = 1, Competition.maximumPlayers do
            local guid = ("Player-12345-%019x"):format(i)
            scores[guid] = -Model.maximumPoints
        end
        local saturated = {
            packet = "U",
            owner = ("Player-12345-%019x"):format(1),
            id = ("b"):rep(16),
            tournament = ("c"):rep(16),
            revision = 4294967295,
            start = 4294967295,
            title = ("è"):rep(30),
            confirmed = true,
            scores = scores,
            source = ("Player-12345-%019x:%s"):format(1, ("d"):rep(16)),
        }
        assert(Model.validStage(saturated))
        local body = collect(assert(Wire.stage(saturated)))
        local decoded = assert(addon.CompetitionWire.unpack(body, at))
        for guid, points in pairs(scores) do
            equal(decoded.scores[guid], points)
        end
        equal(addon.CompetitionWire.unpack(body .. ",Player-12345-12:0", at), nil)
        equal(addon.CompetitionWire.unpack(body .. "," .. next(scores) .. ":0", at), nil)
    end
)

test(
    "a tournament organizer recovers a linked score from a different organizer after its ledger expires",
    function()
        local world = World.new()
        local leader, vice = world:player("Leader", 1), world:player("Vice", 2)
        local a, b = world:connect(leader), world:connect(vice)
        world:step(5)
        local service = a.competitions.tournaments
        local at = a.platform:serverTime()
        local _, key = service:create("Torneo", at - 86400, at + 31 * 86400)
        local tournament = assert(service:get(key))
        local status, source = b.competitions:create({
            title = "PvP pubblico",
            description = "",
            prize = "",
            start = at + 90,
            duration = 5,
            kind = 5,
            zone = 41,
            hidden = false,
            teams = 0,
            minimum = 0,
            maximum = 0,
            rules = { { id = 1, points = 10 } },
        })
        equal(status, "competitionSaved")
        local record = assert(b.competitions:get(source))
        equal(b.competitions:join(record, 0), "competitionJoined")
        world:step(20)
        local linked, id = service:addStage(tournament, nil, nil, source)
        equal(linked, "tournamentSaved")
        local saved = a.db
        leader.core = nil
        world.now = world.now + record.event.start - b.platform:serverTime() + 1
        equal(
            b.competitions:score(record, vice.guid, 1, 4, "Risultato", b.platform:serverTime(), 41),
            "competitionSaved"
        )
        world.now = world.now
            + Competition.finish(record.event)
            + Competition.reconciliation
            - b.platform:serverTime()
        equal(b.competitions:finalize(record, nil, ""), "competitionFinalized")
        world:step(15)
        world.now = world.now + Competition.retention + 86400
        b.competitions:prune(b.platform:serverTime())
        equal(b.competitions:get(source), nil)
        a = world:connect(leader, saved)
        world:step(80)
        service = a.competitions.tournaments
        tournament = assert(service:get(key))
        local stage = assert(tournament.stages[id])
        assert(stage.confirmed)
        equal(stage.scores[vice.guid], 40)
        equal(service:close(tournament), "tournamentClosed")
    end
)
