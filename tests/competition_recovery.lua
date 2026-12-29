local addon, World, equal, test = ...
local Model, Codec = addon.CompetitionModel, addon.CompetitionWire

-- Clients that missed something, clocks that differ, games that crashed,
-- managers who close too early: at the end everybody has the same race.

local tools = assert(loadfile("tests/competition_tools.lua"))(addon, World, equal)
local copy, guild, away, back, unheard = tools.copy, tools.guild, tools.away, tools.back, tools.unheard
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

test("the results that an organizer loses in a crash come back from who made them", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    catch(p[3], 1)
    world:step(4)
    local db = away(world, p[1])
    back(world, p[1], db)
    world:step(12)
    local saved = copy(p[1].core.db)
    catch(p[3], 5)
    catch(p[4], 9)
    world:step(8)
    equal(service(p[3]):get(key).head, 3)
    world:logout(p[1])
    world:step(4)
    back(world, p[1], saved)
    -- A new result takes a number that the others already hold.
    world:step(1)
    catch(p[4], 1)
    world:step(40)
    agree(p, key)
    equal(service(p[1]):get(key).head, 4)
    close(world, p[1], key)
    equal(closedBy(p, key).participants[p[4].guid].won, true)
end)

test("a result written by a deputy comes back after a crash of the organizer", function()
    local world, p = guild(4)
    local key = create(world, p[1], { kind = 5, rules = { { id = 77, points = 10 } } })
    begin(world, key, { p[3], p[4] })
    local saved = copy(p[1].core.db)
    local own = service(p[2])
    equal(own:score(own:get(key), p[4].guid, 77, 2, "Prova", at(p[2]), 41), "competitionSubmitted")
    world:step(14)
    equal(service(p[1]):get(key).head, 1)
    equal(service(p[3]):get(key).head, 1)
    world:logout(p[1])
    world:step(4)
    back(world, p[1], saved)
    world:step(0.5)
    equal(service(p[1]):get(key).head, 0)
    world:step(40)
    equal(service(p[1]):get(key).head, 1)
    equal(next(own:get(key).pending), nil)
    close(world, p[1], key)
    equal(closedBy(p, key).participants[p[4].guid].won, true)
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

test("the catches of who comes back after a crash are all counted", function()
    local world, p = guild(3)
    local key = create(world, p[1])
    begin(world, key, { p[3] })
    local saved = copy(p[3].core.db)
    catch(p[3], 5)
    world:step(4)
    world:logout(p[3])
    world:step(4)
    back(world, p[3], saved)
    world:step(12)
    catch(p[3], 7)
    world:step(8)
    equal(service(p[1]):standings(service(p[1]):get(key))[1].total, 12)
    close(world, p[1], key)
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

test("the results of who was away during the crash of the organizer come back too", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    catch(p[4], 1)
    world:step(4)
    local db = away(world, p[1])
    back(world, p[1], db)
    world:step(12)
    local saved = copy(p[1].core.db)
    catch(p[3], 5)
    world:step(2)
    catch(p[3], 4)
    world:step(8)
    equal(service(p[1]):get(key).head, 3)
    local own = away(world, p[3])
    world:logout(p[1])
    world:step(4)
    back(world, p[1], saved)
    world:step(20)
    equal(service(p[1]):get(key).head, 1)
    back(world, p[3], own)
    world:step(20)
    equal(service(p[1]):get(key).head, 3)
    agree(p, key)
    close(world, p[1], key)
    equal(closedBy(p, key).participants[p[3].guid].won, true)
end)

test("a result with a lower number after a crash does not leave the old last one behind", function()
    local world, p = guild(5)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4], p[5] })
    catch(p[4], 1)
    world:step(4)
    local db = away(world, p[1])
    back(world, p[1], db)
    world:step(12)
    local saved = copy(p[1].core.db)
    catch(p[5], 2)
    world:step(3)
    catch(p[4], 9)
    world:step(4)
    equal(service(p[3]):get(key).head, 3)
    -- Carla, who made the second result, does not come back.
    away(world, p[5])
    world:logout(p[1])
    world:step(4)
    -- Anna does not hear that the organizer has fewer results.
    unheard(world, p[3], function()
        back(world, p[1], saved)
        world:step(4)
    end)
    -- Bruno sends his again: it gets the number of Carla's.
    world:step(20)
    equal(service(p[1]):get(key).head, 2)
    close(world, p[1], key)
    world:step(90)
    closedBy({ p[1], p[2], p[3], p[4] }, key)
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

test("catches saved before a reload are counted once also when the game then crashes", function()
    local world, p = guild(3)
    local key = create(world, p[1])
    begin(world, key, { p[3] })
    -- Three fish not sent yet when the interface is loaded again.
    service(p[3]).catchInterval = 30
    catch(p[3], 1)
    world:step(4)
    service(p[3]).catchAllowance = function()
        return 0
    end
    catch(p[3], 3)
    world:step(4)
    equal(service(p[1]):standings(service(p[1]):get(key))[1].total, 1)
    local saved = copy(p[3].core.db)
    world:logout(p[3])
    back(world, p[3], copy(saved))
    world:step(20)
    catch(p[3], 2)
    world:step(14)
    equal(service(p[1]):standings(service(p[1]):get(key))[1].total, 6)
    world:logout(p[3])
    world:step(4)
    back(world, p[3], saved)
    world:step(20)
    catch(p[3], 4)
    world:step(14)
    equal(service(p[1]):standings(service(p[1]):get(key))[1].total, 10)
    close(world, p[1], key)
    closedBy(p, key)
end)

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
    equal(sent(world, before, p[4], "."), 1)
    local db = away(world, p[4])
    local key = create(world, p[1])
    begin(world, key, { p[1], p[3] })
    fill(p[1], key, p[3], 200)
    world:step(4)
    before = world.now
    back(world, p[4], db)
    world:step(160)
    equal(sent(world, before, p[4], "."), 1)
    equal(addon.count(service(p[4]):get(key).ledger), 200)
    -- Who has everything says so and costs the organizer nothing.
    db = away(world, p[4])
    before = world.now
    back(world, p[4], db)
    world:step(20)
    equal(sent(world, before, p[4], "."), 2)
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

-- After a crash the organizer gives the same numbers to other results: who did
-- not hear it holds another race with as many results.

-- Three results, and what the organizer had saved after the first.
local function threeResults()
    local world, p = guild(5)
    local key = create(world, p[1])
    begin(world, key, { p[3], p[4] })
    catch(p[3], 1)
    world:step(4)
    local saved = copy(p[1].core.db)
    catch(p[3], 5)
    world:step(4)
    catch(p[4], 3)
    world:step(4)
    equal(service(p[5]):get(key).head, 3)
    return world, p, key, saved
end

local function crash(world, player, saved)
    world:logout(player)
    world:step(4)
    back(world, player, saved)
    world:step(30)
end

test("a race closed after a crash of its organizer replaces what a member away held of it", function()
    local world, p, key, saved = threeResults()
    local bruno, carla = away(world, p[4]), away(world, p[5])
    crash(world, p[1], saved)
    catch(p[3], 7)
    world:step(8)
    equal(service(p[1]):get(key).head, 3)
    close(world, p[1], key)
    back(world, p[5], carla)
    world:step(40)
    closedBy({ p[1], p[2], p[3], p[5] }, key)
    back(world, p[4], bruno)
    world:step(40)
    closedBy(p, key)
    equal(service(p[5]):pointTotal(p[3].guid), 13)
end)

test("who seals the race of an organizer who is away puts right another ledger too", function()
    local world, p, key, saved = threeResults()
    away(world, p[4])
    local carla = away(world, p[5])
    crash(world, p[1], saved)
    catch(p[3], 7)
    world:step(8)
    away(world, p[1])
    close(world, p[2], key)
    back(world, p[5], carla)
    world:step(40)
    closedBy({ p[2], p[3], p[5] }, key)
    equal(service(p[5]):pointTotal(p[3].guid), 13)
end)

test("a wrong result under the right seal is put right at the next greeting", function()
    local world, p, key, saved = threeResults()
    away(world, p[4])
    -- Carla hears neither the organizer who comes back nor the first result
    -- after it, but the one after that and the closing.
    unheard(world, p[5], function()
        crash(world, p[1], saved)
        catch(p[3], 7)
        world:step(4)
    end)
    catch(p[3], 9)
    world:step(8)
    close(world, p[1], key)
    assert(p[5].core.guild.competitionResults[key])
    ask(world, p[5])
    world:step(30)
    closedBy({ p[1], p[2], p[3], p[5] }, key)
    equal(service(p[5]):pointTotal(p[3].guid), 22)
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

-- An edit that the organizer loses in a crash: the managers who have it give
-- it back, otherwise its older version is the race for everybody.

-- A race and what its organizer had saved, also after an edit; `change` then
-- edits it twice.
local function editedTwice(others)
    local world, p = guild(4)
    local key = create(world, p[1])
    if others then
        edit(p[1], key, { title = "Gara di prima" })
        world:step(4)
    end
    local saved = copy(p[1].core.db)
    local function change()
        edit(p[1], key, { prizes = { 1, 51, 15 } })
        world:step(4)
        edit(p[1], key, { prizes = { 7, 5, 3 }, duration = 12 })
        world:step(4)
    end
    return world, p, key, saved, change
end

local function prizes(player, key)
    return table.concat(service(player):get(key).event.prizes or {}, "/")
end

for _, before in ipairs({ false, true }) do
    test(
        ("the prizes changed before a crash of the organizer are the old ones for everybody (%s)"):format(
            before and "edited before" or "as created"
        ),
        function()
            local world, p, key, saved, change = editedTwice(before)
            local deputy = away(world, p[2])
            change()
            local bruno = away(world, p[4])
            crash(world, p[1], saved)
            equal(prizes(p[1], key), "100/50/25")
            back(world, p[2], deputy)
            ask(world, p[3])
            equal(prizes(p[3], key), "100/50/25")
            -- Who was away when the organizer came back.
            back(world, p[4], bruno)
            world:step(20)
            equal(prizes(p[4], key), "100/50/25")
            begin(world, key, { p[3], p[4] })
            catch(p[3], 5)
            catch(p[4], 3)
            world:step(8)
            close(world, p[1], key)
            closedBy(p, key)
        end
    )
end

test("the organizer who changes the race again after a crash is heard by everybody", function()
    local world, p, key, saved, change = editedTwice()
    change()
    -- Nobody gives the lost edits back: both have the numbers 1 and 2.
    local deputy, bruno = away(world, p[2]), away(world, p[4])
    crash(world, p[1], saved)
    edit(p[1], key, { prizes = { 9, 8, 7 } })
    world:step(6)
    equal(service(p[1]):get(key).event.revision, 1)
    equal(prizes(p[3], key), "9/8/7")
    -- Neither a member nor a deputy who comes back later says otherwise.
    back(world, p[2], deputy)
    back(world, p[4], bruno)
    world:step(20)
    ask(world, p[1])
    for _, player in ipairs(p) do
        equal(prizes(player, key), "9/8/7")
    end
end)

test("a race closed with the prizes of before a crash gives the same Scaglie to everybody", function()
    local world, p, key, saved, change = editedTwice(true)
    away(world, p[2])
    begin(world, key, { p[3], p[4] })
    change()
    local bruno = away(world, p[4])
    crash(world, p[1], saved)
    catch(p[3], 5)
    world:step(8)
    close(world, p[1], key)
    back(world, p[4], bruno)
    world:step(40)
    ask(world, p[3])
    closedBy({ p[1], p[3], p[4] }, key)
end)

test("an edit of a deputy is not undone by an organizer who has not heard it", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    local leader = away(world, p[1])
    edit(p[2], key, { prizes = { 7, 5, 3 } })
    world:step(4)
    local deputy = away(world, p[2])
    back(world, p[1], leader)
    world:step(20)
    ask(world, p[3])
    equal(prizes(p[1], key), "100/50/25")
    equal(prizes(p[3], key), "7/5/3")
    back(world, p[2], deputy)
    world:step(20)
    ask(world, p[1])
    equal(prizes(p[1], key), "7/5/3")
    equal(prizes(p[3], key), "7/5/3")
end)

test("a deputy gives an edit back to the organizer who lost it, and nobody goes back", function()
    local world, p, key, saved, change = editedTwice()
    change()
    crash(world, p[1], saved)
    ask(world, p[3])
    for _, player in ipairs(p) do
        equal(prizes(player, key), "7/5/3")
        equal(service(player):get(key).event.duration, 12)
    end
end)

test("an edit that a deputy lost in a crash, not heard by the organizer, is taken back", function()
    local world, p = guild(4)
    local key = create(world, p[1])
    local deputy = copy(p[2].core.db)
    local leader = away(world, p[1])
    edit(p[2], key, { prizes = { 7, 5, 3 } })
    world:step(4)
    crash(world, p[2], deputy)
    equal(prizes(p[3], key), "7/5/3")
    back(world, p[1], leader)
    world:step(20)
    ask(world, p[3])
    ask(world, p[4])
    for _, player in ipairs(p) do
        equal(prizes(player, key), "100/50/25")
    end
end)
