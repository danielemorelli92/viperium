local addon, World, equal, test = ...
local Model, Codec = addon.CompetitionModel, addon.CompetitionWire

-- Clients that missed something, clocks that differ, managers who close too
-- early: at the end everybody has the same race.

local tools = assert(loadfile("tests/competition_tools.lua"))(addon, World, equal)
local guild, away, back, unheard = tools.guild, tools.away, tools.back, tools.unheard
local service, at, jump, create, begin = tools.service, tools.at, tools.jump, tools.create, tools.begin
local catch, edit, close, ask, send = tools.catch, tools.edit, tools.close, tools.ask, tools.send
local agree, closedBy = tools.agree, tools.closedBy

test("a member whose clock is ahead does not keep the others from the outcome", function()
    local world, p = guild(4)
    p[3].core.platform.api.GetServerTime = function()
        return 1800000002 + math.floor(world.now)
    end
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    equal(catch(p[3], 5), true)
    equal(catch(p[4], 3), true)
    world:step(8)
    close(world, p[1], key)
    closedBy(p, key)
    equal(service(p[1]):pointTotal(p[3].guid), 5)
end)

test("a race closed without its last results follows the organizer who has them all", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    catch(p[3], 5)
    world:step(4)
    unheard(world, p[2], function()
        catch(p[4], 9)
        world:step(4)
    end)
    local db = away(world, p[1])
    close(world, p[2], key)
    equal(service(p[2]):get(key).head, 1)
    -- The others hold more than the deputy closed: it is not the outcome.
    equal(service(p[3]):get(key).seal, nil)
    back(world, p[1], db)
    world:step(20)
    equal(service(p[1]):get(key).seal, nil)
    close(world, p[1], key)
    local result = closedBy(p, key)
    equal(result.participants[p[4].guid].won, true)
end)

test("who logs in after a departure knows the team that keeps the points", function()
    local world, p = guild(6, 5)
    local key = create(world, p[1], { teams = 2 })
    begin(world, key, { p[3], p[4], p[5] }, { 1, 2, 1 })
    catch(p[3], 10)
    catch(p[4], 6)
    catch(p[5], 1)
    world:step(6)
    equal(service(p[3]):leave(service(p[3]):get(key)), "competitionLeft")
    world:step(4)
    back(world, p[6])
    world:step(24)
    agree(p, key)
    equal(service(p[6]):standings(service(p[6]):get(key))[1].total, 11)
    close(world, p[1], key)
    local result = closedBy(p, key)
    equal(result.participants[p[5].guid].won, true)
end)

test("the loser of a duel who leaves does not take its points away", function()
    local world, p = guild(4)
    local key = create(world, p[1], { kind = 4, rules = { { id = 1, points = 5 } } })
    begin(world, key, { p[2], p[3], p[4] })
    local own = service(p[1])
    local function duel(winner, loser)
        equal(
            own:score(own:get(key), winner.guid, 1, 1, "Duello", at(p[1]), 41, loser.guid),
            "competitionSaved"
        )
    end
    duel(p[3], p[4])
    duel(p[2], p[3])
    world:step(4)
    equal(service(p[4]):leave(service(p[4]):get(key)), "competitionLeft")
    world:step(4)
    close(world, p[1], key)
    closedBy(p, key)
    equal(service(p[4]):pointTotal(p[3].guid), 5)
end)

test("who logs in after the closing has the points of the race also when somebody had left", function()
    local world, p = guild(6, 5)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4], p[5] })
    catch(p[3], 10)
    catch(p[4], 6)
    catch(p[5], 1)
    world:step(6)
    equal(service(p[3]):leave(service(p[3]):get(key)), "competitionLeft")
    world:step(4)
    close(world, p[1], key)
    back(world, p[6])
    world:step(24)
    closedBy(p, key)
    equal(service(p[6]):pointTotal(p[4].guid), 6)
end)

-- Who was away while somebody left, and comes back after the closing.
for _, gone in ipairs({ false, true }) do
    local who = gone and " and the organizer has left the guild" or ""
    test("a race closed while a member was away has the same winner for them" .. who, function()
        local world, p = guild(6)
        local key = create(world, p[2], { teams = 2 })
        begin(world, key, { p[3], p[4], p[5] }, { 1, 2, 1 })
        catch(p[3], 10)
        catch(p[4], 6)
        catch(p[5], 1)
        world:step(6)
        local db = away(world, p[6])
        equal(service(p[3]):leave(service(p[3]):get(key)), "competitionLeft")
        world:step(4)
        local finish = Model.finish(service(p[2]):get(key).event)
        if gone then
            away(world, p[2])
            p[2].guild = nil
            table.remove(p, 2)
            for _, player in ipairs(p) do
                if player.core then
                    player.core:rosterChanged(true)
                end
            end
            world:step(4)
        end
        jump(world, p[1], finish + 1)
        close(world, gone and p[1] or p[2], key)
        back(world, p[#p], db)
        world:step(12)
        local result = closedBy(p, key)
        equal(result.participants[p[#p - 1].guid].won, true)
    end)
end

test("members who log in together all receive the race within half a minute", function()
    local world, p = guild(8)
    local saved = {}
    for index = 2, 8 do
        saved[index] = away(world, p[index])
    end
    local key = create(world, p[1])
    equal(service(p[1]):join(service(p[1]):get(key), 0), "competitionJoined")
    world:step(4)
    for index = 2, 8 do
        back(world, p[index], saved[index])
        world:step(0.5)
    end
    world:step(26)
    for index = 2, 8 do
        assert(next(service(p[index]):get(key).players), p[index].name .. " waits")
    end
end)

test("prizes changed before the closing and heard after it reach the Scaglie", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    unheard(world, p[3], function()
        edit(p[1], key, { prizes = { 300, 200, 100 } })
        world:step(4)
    end)
    catch(p[3], 5)
    catch(p[4], 3)
    world:step(4)
    close(world, p[1], key)
    equal(p[3].core.guild.competitionResults[key].prizes[1], 100)
    ask(world, p[3])
    closedBy(p, key)
    equal(select(2, addon.Scaglie.ledger(p[3].core.guild))[p[3].guid], 300)
end)

test("a result missed in a loading screen arrives without opening the page", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    unheard(world, p[3], function()
        catch(p[4], 9)
        world:step(4)
    end)
    catch(p[4], 2)
    world:step(4)
    local record = service(p[3]):get(key)
    equal(record.head, 2)
    equal(record.ledger[1], nil)
    world:step(90)
    agree(p, key)
    -- The same for the closing.
    unheard(world, p[3], function()
        close(world, p[1], key)
    end)
    equal(record.seal, nil)
    ask(world, p[3])
    closedBy(p, key)
end)

test("a new definition is taken also by who already holds results of the race", function()
    local world, p = guild(4)
    local key = create(world, p[1], { start = at(p[1]) + 600 })
    for index = 3, 4 do
        equal(service(p[index]):join(service(p[index]):get(key), 0), "competitionJoined")
    end
    world:step(4)
    local db = away(world, p[4])
    edit(p[1], key, { start = service(p[1]):get(key).event.start + 600, prizes = { 300, 200, 100 } })
    world:step(4)
    jump(world, p[1], service(p[1]):get(key).event.start + 5)
    -- A result reaches Bruno before the answer to his greeting.
    back(world, p[4], db)
    catch(p[3], 5)
    world:step(1.5)
    equal(service(p[4]):get(key).head, 1)
    equal(service(p[4]):get(key).event.revision, nil)
    world:step(16)
    equal(service(p[4]):get(key).event.start, service(p[1]):get(key).event.start)
    catch(p[4], 9)
    world:step(4)
    close(world, p[1], key)
    closedBy(p, key)
end)

test("a race made longer while a member was away is known to them after a later edit too", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    catch(p[4], 3)
    world:step(4)
    local db = away(world, p[4])
    edit(p[1], key, { duration = 14 })
    local event = service(p[1]):get(key).event
    jump(world, p[1], event.start + 12 * 60)
    catch(p[3], 9)
    world:step(4)
    jump(world, p[1], Model.finish(event) + 5)
    edit(p[1], key, { title = "Gara di pesca al lago" })
    close(world, p[1], key)
    back(world, p[4], db)
    world:step(24)
    equal(service(p[4]):get(key).event.title, "Gara di pesca al lago")
    closedBy(p, key)
end)

test("a race ended early keeps what its organizer accepted before knowing it", function()
    local world, p = guild(3)
    local key = create(world, p[1], { duration = 60 })
    begin(world, key, p)
    catch(p[3], 9)
    world:step(4)
    unheard(world, p[1], function()
        equal(service(p[2]):endNow(service(p[2]):get(key)), "competitionEnding")
        world:step(4)
    end)
    jump(world, p[1], Model.finish(service(p[2]):get(key).event) + 5)
    catch(p[1], 2)
    world:step(4)
    ask(world, p[1])
    equal(Model.finish(service(p[1]):get(key).event), Model.finish(service(p[2]):get(key).event))
    close(world, p[1], key)
    closedBy(p, key)
    equal(service(p[3]):get(key).head, 2)
end)

test("an old enrolment heard after the closing does not take the place of a right one", function()
    local world, p = guild(6, 5)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4], p[5] })
    catch(p[3], 5)
    catch(p[4], 3)
    world:step(4)
    local record = service(p[1]):get(key)
    local gone = record.players[p[5].guid]
    local organizer = p[1]
    equal(service(organizer).adjustments:enrol("Q", "C", key, p[5].guid, nil, "Assente"), "adjustSaved")
    world:step(4)
    close(world, organizer, key)
    -- Dario hears the answers by hand: the organizer is away.
    local seal, event = record.seal, record.event
    away(world, organizer)
    back(world, p[6])
    world:step(4)
    local function enrolment(guid, player)
        send(p[6], {
            Codec.action("P", event, ("%s|%d|%d|%d"):format(guid, player.team, player.at, player.revision)),
        }, organizer, "WHISPER")
    end
    send(p[6], Codec.event(event), organizer, "WHISPER")
    send(p[6], Codec.final(event, seal), organizer, "WHISPER")
    enrolment(p[5].guid, gone)
    for sequence = 1, record.head do
        send(p[6], Codec.entry(event, record.ledger[sequence]), organizer, "WHISPER")
    end
    for guid, player in pairs(record.players) do
        enrolment(guid, player)
    end
    equal((p[6].core.guild.competitionResults or {})[key], nil)
    -- The answer to the next greeting.
    send(p[6], Codec.final(event, seal), organizer, "WHISPER")
    for guid, player in pairs(record.players) do
        enrolment(guid, player)
    end
    equal(p[6].core.guild.competitionResults[key].participants[p[3].guid].won, true)
end)

test("the results of a hidden race wait for a seal that did not leave at once", function()
    local world, p = guild(4)
    local key = create(world, p[1], { kind = 5, hidden = true })
    begin(world, key, { p[3], p[4] })
    local own, failures = service(p[1]), 0
    for amount = 1, 4 do
        local target = p[3 + amount % 2]
        equal(own:score(own:get(key), target.guid, 77, amount, "Prova", at(p[1]), 41), "competitionSaved")
    end
    world:step(4)
    world.sendResult = function(packet)
        if failures == 0 and packet.message:match("^D|%x+|1|%d+|F|") then
            failures = 1
            return 9
        end
    end
    close(world, p[1], key)
    equal(failures, 1)
    world:step(40)
    closedBy(p, key)
end)

test("points given before the closing and heard after it can break its tie", function()
    local world, p = guild(5)
    local admin = world:administrator(p[5])
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    catch(p[3], 50)
    catch(p[4], 30)
    world:step(4)
    local late
    unheard(world, p[2], function()
        equal(service(admin).adjustments:award("C", key, p[4].guid, 20, 0, "Recupero"), "adjustSaved")
        world:step(4)
        for _, packet in ipairs(world.traffic) do
            late = packet.message:find("|B|C|", 1, true) and packet or late
        end
    end)
    close(world, p[1], key, p[4].guid)
    equal((p[2].core.guild.competitionResults or {})[key], nil)
    send(p[2], { late.message }, admin)
    closedBy(p, key)
end)

test("a decision by hand lost on the way is told again two minutes later", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    unheard(world, p[3], function()
        equal(service(p[1]).adjustments:award("C", key, p[4].guid, 8, 0, "Recupero"), "adjustSaved")
        world:step(2)
        ask(world, p[3])
    end)
    equal(service(p[3]):get(key).adjusted, nil)
    world:step(112)
    ask(world, p[3])
    agree(p, key)
    equal(service(p[3]):get(key).adjusted[p[4].guid], 8)
end)

test(
    "a race closed while a member and then its organizer were away is known once the organizer is back",
    function()
        local world, p = guild(4)
        local key = create(world, p[1])
        begin(world, key, { p[3], p[4] })
        catch(p[3], 5)
        world:step(4)
        local db = away(world, p[3])
        close(world, p[1], key)
        local own = away(world, p[1])
        back(world, p[3], db)
        world:step(60)
        equal(service(p[3]):get(key).seal, nil)
        back(world, p[1], own)
        world:step(60)
        closedBy(p, key)
    end
)

test("who holds another edit with the same number takes the race as the organizer has it", function()
    local world, p = guild(4)
    local key = create(world, p[1], { start = at(p[1]) + 600 })
    for index = 3, 4 do
        equal(service(p[index]):join(service(p[index]):get(key), 0), "competitionJoined")
    end
    world:step(4)
    -- The deputy does not hear the first edit and makes another one.
    unheard(world, p[2], function()
        edit(p[1], key, { prizes = { 60, 40, 20 } })
        world:step(4)
    end)
    local db = away(world, p[4])
    edit(p[2], key, { start = service(p[2]):get(key).event.start + 60 })
    world:step(4)
    jump(world, p[1], service(p[1]):get(key).event.start + 5)
    edit(p[1], key, { prizes = { 300, 200, 100 } })
    world:step(4)
    back(world, p[4], db)
    world:step(20)
    catch(p[4], 5)
    world:step(4)
    close(world, p[1], key)
    closedBy(p, key)
    equal(select(2, addon.Scaglie.ledger(p[4].core.guild))[p[4].guid], 300)
end)

-- Results in the ledger of the organizer, as if they had come during the race.
local function fill(player, key, target, size)
    local record = service(player):get(key)
    for sequence = 1, size do
        local time = record.event.start + 1
        local entry = {
            sequence = sequence,
            id = addon.sha256(key .. sequence):sub(1, 16),
            actor = target.guid,
            target = target.guid,
            at = time,
            observed = time,
            zone = 41,
            rule = 77,
            amount = 1,
            delta = 1,
            source = "N",
            reason = "",
        }
        record.ledger[sequence], record.index[entry.id], record.head = entry, sequence, sequence
    end
end

local function sent(world, from, player, pattern)
    return world:count(from, function(packet)
        return packet.from == player and packet.prefix == Codec.prefix and packet.message:find(pattern) ~= nil
    end)
end

test("a login without races costs one packet, and a long race comes with one question", function()
    local world, p = guild(4, 3)
    local before = world.now
    back(world, p[4])
    world:step(20)
    equal(sent(world, before, p[4], "^[^K]"), 1)
    -- And one for the tournaments: who never had one could miss the first.
    equal(sent(world, before, p[4], "^K$"), 1)
    local db = away(world, p[4])
    local key = create(world, p[1])
    begin(world, key, { p[1], p[3] })
    fill(p[1], key, p[3], 200)
    world:step(4)
    before = world.now
    back(world, p[4], db)
    world:step(160)
    equal(sent(world, before, p[4], "^[^K]"), 1)
    equal(addon.count(service(p[4]):get(key).ledger), 200)
    -- Who has everything says so and costs the organizer nothing.
    db = away(world, p[4])
    before = world.now
    back(world, p[4], db)
    world:step(20)
    equal(sent(world, before, p[4], "^[^K]"), 2)
    equal(sent(world, before, p[1], "."), 0)
end)

test("an older version gets a part of a long answer for each question", function()
    local world, p = guild(4, 3)
    local key = create(world, p[1])
    begin(world, key, { p[1], p[3] })
    fill(p[1], key, p[3], 200)
    world:step(4)
    local before = world.now
    back(world, p[4])
    p[4].core.release.encode = function(_, message)
        return "~P3.42.0|" .. message
    end
    world:step(200)
    local record, limit = service(p[4]):get(key), addon.Competitions.replyLimit
    local first = sent(world, before, p[1], ".")
    assert(first >= limit and first < limit + addon.Competitions.replyBatch, first)
    assert(record.head < 200)
    -- The next question goes on from there.
    ask(world, p[4])
    world:step(60)
    equal(addon.count(record.ledger), 200)
end)

test("a client asks a few times and not for ever for a result that nobody sends", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    world.drop = function(packet)
        return packet.message:match("^D|%x+|1|%d+|L|[^|]+|%x+|1|") ~= nil
    end
    catch(p[3], 5)
    world:step(4)
    catch(p[4], 3)
    world:step(4)
    equal(service(p[4]):get(key).head, 2)
    equal(service(p[4]):get(key).ledger[1], nil)
    local before = world.now
    for _ = 1, 400 do
        world.now = world.now + 30
        world:step(1)
    end
    equal(sent(world, before, p[4], "^H$"), addon.Competitions.maximumAsks)
    world.drop = nil
    ask(world, p[4])
    equal(service(p[4]):get(key).ledger[1].amount, 5)
end)

test("what a member has of a race fits in one packet", function()
    local row = { owner = "Player-9999-0FFFFFFF", id = ("f"):rep(16) }
    local held = {
        at = 4294967295,
        edited = 4294967295,
        sealed = 4294967295,
        roster = ("f"):rep(16),
        head = Model.maximumLedger,
        sum = 4294967295,
        holes = {},
    }
    for index = 1, addon.Competitions.maximumHoles do
        held.holes[index] = { first = 1000 + index, last = 1000 + index }
    end
    local packet = Codec.holding(row, held)
    assert(#packet <= addon.Wire.maxBytes, #packet)
    local lead, decoded = Codec.decodeAction(packet, 1)
    equal(lead, "C")
    equal(decoded.sum, 4294967295)
    equal(#decoded.holes, addon.Competitions.maximumHoles)
    equal(decoded.holes[12].last, 1012)
end)

test("a last result missed on a loading screen is asked for once the organizer speaks", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    catch(p[3], 2)
    world:step(4)
    unheard(world, p[4], function()
        catch(p[3], 9)
        world:step(4)
    end)
    equal(service(p[4]):get(key).head, 1)
    ask(world, p[1])
    world:step(90)
    agree(p, key)
    equal(service(p[4]):get(key).head, 2)
end)

test("a tournament reaches who was away when it was made and never had one", function()
    local world, p = guild(3, 2)
    local time = at(p[1])
    local status, key = service(p[1]).tournaments:create("Torneo", time - 60, time + 86400)
    equal(status, "tournamentSaved")
    world:step(4)
    back(world, p[3])
    world:step(30)
    assert(service(p[3]).tournaments:get(key))
end)

test("a race closed while who was away is back is asked for, with its Scaglie", function()
    local world, p = guild(4, 3)
    local key = create(world, p[1])
    begin(world, key, { p[3] })
    catch(p[3], 5)
    world:step(4)
    local db = away(world, p[1])
    jump(world, p[2], service(p[2]):get(key).event.start + 660)
    -- Comes for the first time while the organizer is away: nobody tells a race that ended.
    back(world, p[4])
    world:step(60)
    equal(service(p[4]):get(key), nil)
    back(world, p[1], db)
    world:step(60)
    equal(service(p[1]):finalize(service(p[1]):get(key), nil, ""), "competitionFinalized")
    world:step(90)
    closedBy(p, key)
end)

-- Two managers close the same race, each while the other is away.
test("a race closed twice has the first closing for everybody, without the later edit", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    catch(p[3], 5)
    catch(p[4], 5)
    world:step(4)
    jump(world, p[1], Model.finish(service(p[1]):get(key).event) + Model.reconciliation)
    world:step(14)
    local deputy = away(world, p[2])
    equal(service(p[1]):finalize(service(p[1]):get(key), p[3].guid, "Spareggio"), "competitionFinalized")
    world:step(4)
    local db = away(world, p[1])
    world:step(30)
    unheard(world, p[2], function()
        back(world, p[2], deputy)
        world:step(4)
        edit(p[2], key, { title = "Cambiata tardi" })
        equal(service(p[2]):finalize(service(p[2]):get(key), p[4].guid, "Spareggio"), "competitionFinalized")
        world:step(4)
    end)
    back(world, p[1], db)
    world:step(120)
    local result = closedBy(p, key)
    equal(result.participants[p[3].guid].won, true)
    equal(result.participants[p[4].guid].won, false)
    for _, player in ipairs(p) do
        equal(service(player):get(key).event.title, "Gara di pesca")
    end
end)

test("the organizer's edit of a race already closed by another is taken back", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    catch(p[3], 5)
    catch(p[4], 5)
    world:step(4)
    jump(world, p[1], Model.finish(service(p[1]):get(key).event) + Model.reconciliation)
    world:step(14)
    local db = away(world, p[1])
    equal(service(p[2]):finalize(service(p[2]):get(key), p[3].guid, "Spareggio"), "competitionFinalized")
    world:step(30)
    unheard(world, p[1], function()
        back(world, p[1], db)
        world:step(4)
        edit(p[1], key, { title = "Cambiata tardi" })
        world:step(4)
        edit(p[1], key, { title = "Cambiata ancora" })
        world:step(4)
    end)
    world:step(120)
    ask(world, p[1])
    world:step(60)
    closedBy(p, key)
    for _, player in ipairs(p) do
        equal(service(player):get(key).event.title, "Gara di pesca")
    end
end)

test("the late edit of a manager is taken back to the race as it was at the closing", function()
    local world, p = guild(5)
    p[3].order = 2
    for _, player in ipairs(p) do
        player.core:rosterChanged(true)
    end
    world:step(4)
    local key = create(world, p[1])
    begin(world, key, { p[4], p[5] })
    catch(p[4], 5)
    catch(p[5], 5)
    edit(p[1], key, { title = "Cambiata in tempo" })
    world:step(6)
    jump(world, p[1], Model.finish(service(p[1]):get(key).event) + Model.reconciliation)
    world:step(14)
    p[1].silenced, p[3].silenced = true, true
    equal(service(p[2]):finalize(service(p[2]):get(key), p[4].guid, "Spareggio"), "competitionFinalized")
    world:step(30)
    p[1].silenced, p[3].silenced = nil, nil
    edit(p[3], key, { title = "Cambiata tardi" })
    world:step(6)
    equal(service(p[1]):get(key).event.title, "Cambiata tardi")
    world:step(120)
    ask(world, p[1])
    ask(world, p[3])
    world:step(60)
    closedBy(p, key)
    for _, player in ipairs(p) do
        equal(service(player):get(key).event.title, "Cambiata in tempo")
    end
end)

test("a race stays closed for everybody when who closed it had not heard that it got longer", function()
    for editor = 1, 2 do
        local world, p = guild(4)
        local closer = p[3 - editor]
        local key = create(world, p[1])
        begin(world, key, { p[3], p[4] })
        catch(p[3], 5)
        world:step(4)
        local finish = Model.finish(service(closer):get(key).event)
        jump(world, p[1], finish - 20)
        closer.silenced = true
        edit(p[editor], key, { duration = 20 })
        jump(world, p[1], finish + Model.reconciliation)
        world:step(14)
        equal(service(closer):finalize(service(closer):get(key), nil, ""), "competitionFinalized")
        world:step(4)
        closer.silenced = nil
        world:step(60)
        for _, player in ipairs(p) do
            ask(world, player)
        end
        world:step(120)
        closedBy(p, key)
        for _, player in ipairs(p) do
            equal(service(player):get(key).event.duration, 10)
        end
    end
end)

test("a late edit stays void while its author does not know of the closing", function()
    local world, p = guild(5)
    p[3].order = 2
    for _, player in ipairs(p) do
        player.core:rosterChanged(true)
    end
    world:step(4)
    local key = create(world, p[1])
    begin(world, key, { p[4] })
    catch(p[4], 5)
    world:step(4)
    jump(world, p[1], Model.finish(service(p[1]):get(key).event) + Model.reconciliation)
    world:step(14)
    p[2].silenced, p[3].silenced = true, true
    equal(service(p[1]):finalize(service(p[1]):get(key), nil, ""), "competitionFinalized")
    world:step(4)
    p[2].silenced, p[3].silenced = nil, nil
    edit(p[2], key, { title = "Cambiata tardi" })
    world:step(4)
    local late, own = service(p[2]), service(p[3])
    equal(own:get(key).event.title, "Cambiata tardi")
    equal(own:acceptSeal(own:get(key), tools.copy(service(p[1]):get(key).seal), p[1].guid), true)
    -- Its author says what it has, before the organizer answers.
    own:hearVersion(own:get(key), late:holding(key, late:get(key)), p[2].guid)
    world:step(120)
    closedBy(p, key)
    for _, player in ipairs(p) do
        equal(service(player):get(key).event.title, "Gara di pesca")
    end
end)

test("a race cancelled by who had not heard that it got shorter is cancelled for everybody", function()
    local world, p = guild(4)
    local key = create(world, p[1], { duration = 20 })
    begin(world, key, { p[3], p[4] })
    world:step(4)
    p[1].silenced = true
    edit(p[2], key, { duration = 10 })
    world:step(4)
    equal(service(p[1]):get(key).event.duration, 20)
    jump(world, p[1], Model.finish(service(p[2]):get(key).event) + 5)
    equal(service(p[1]):cancel(service(p[1]):get(key)), "competitionCancelled")
    world:step(4)
    p[1].silenced = nil
    for _ = 1, 2 do
        for _, player in ipairs(p) do
            ask(world, player)
        end
        world:step(60)
    end
    for _, player in ipairs(p) do
        equal(service(player):get(key).cancelled ~= nil, true)
    end
end)

test("a race closed by who had not heard that a member left ends the same for everybody", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    catch(p[3], 5)
    catch(p[4], 2)
    world:step(4)
    p[2].silenced = true
    equal(service(p[4]):leave(service(p[4]):get(key)), "competitionLeft")
    world:step(4)
    p[2].silenced = nil
    jump(world, p[1], Model.finish(service(p[1]):get(key).event) + Model.reconciliation)
    world:step(14)
    -- The question of who closes crosses the closing: the organizer, who cannot make its
    -- outcome, answers.
    service(p[2]).nextProbe = 0
    service(p[2]):touch()
    equal(service(p[2]):finalize(service(p[2]):get(key), nil, ""), "competitionFinalized")
    world:step(60)
    for _ = 1, 2 do
        for _, player in ipairs(p) do
            ask(world, player)
        end
        world:step(60)
    end
    closedBy(p, key)
    for _, player in ipairs(p) do
        local result = player.core.guild.competitionResults[key]
        equal(result.participants[p[3].guid].won, true)
        equal(result.participants[p[4].guid].won, false)
    end
end)

test("who enrols without knowing that the race has ended is not in it for anybody", function()
    local world, p = guild(4)
    local key = create(world, p[1], { duration = 60 })
    begin(world, key, { p[3] })
    unheard(world, p[4], function()
        equal(service(p[1]):endNow(service(p[1]):get(key)), "competitionEnding")
        world:step(4)
    end)
    jump(world, p[1], Model.finish(service(p[1]):get(key).event) + 5)
    equal(service(p[4]):join(service(p[4]):get(key), 0), "competitionJoined")
    catch(p[4], 1)
    world:step(4)
    equal(service(p[1]):get(key).players[p[4].guid], nil)
    ask(world, p[4])
    equal(service(p[4]):get(key).players[p[4].guid], nil)
    -- Its results no longer leave again and again for nothing.
    equal(next(service(p[4]):get(key).pending), nil)
    close(world, p[1], key)
    closedBy(p, key)
end)
