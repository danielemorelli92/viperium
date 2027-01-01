-- The loot of an evening on several clients (LootNight): the list of a boss, the
-- roll, who has the piece, the hand-over and the record.
local addon, World, equal, test = ...
local Loot = assert(loadfile("tests/loot_world.lua"))(addon, World, equal)
local Wire = addon.LootWire
local a, b, c, d = Loot.items[1], Loot.items[2], Loot.items[3], Loot.items[4]

local function piece(core, item)
    for _, row in ipairs(core.lootNight:pieces()) do
        if row.item == item then
            return row
        end
    end
end

local function said(world, part)
    local count = 0
    for _, line in ipairs(world.said) do
        count = count + (line.text:find(part, 1, true) and 1 or 0)
    end
    return count
end

-- A client that reloads: the same saved values, and nothing of what was going on.
local function reload(world, player)
    local db = player.core.db
    player.core = nil
    return world:connect(player, db)
end

test("the messages of the loot come back whole and malformed ones are refused", function()
    local guid = "Player-1-0000ABCD"
    local function round(kind, row)
        local back, read = Wire.read(Wire.pack(kind, row))
        equal(back, kind)
        return read
    end
    local boss = round("B", { night = 5, id = 1, raid = Loot.raid, at = 9, name = "È una 100%" })
    equal(boss.name, "È una 100%")
    local row = {
        night = 5,
        id = 3,
        revision = 2,
        boss = 1,
        item = 77,
        state = "W",
        kind = "S",
        how = "S",
        value = 87,
        at = 9,
        target = guid,
    }
    local read = round("I", row)
    for name, value in pairs(row) do
        equal(read[name], value, name)
    end
    local people = {}
    for index = 1, 14 do
        people[index] = ("Player-4455-%08X"):format(index)
    end
    local roll = { night = 5, piece = 3, roll = 8, mode = "S", copies = 1, people = people }
    equal(#round("P", roll).people, 6)
    equal(#Wire.others(roll), 2)
    local rows = {}
    for index = 1, 10 do
        rows[index] = { guid = people[index], choice = "N", value = 100, mark = "-" }
    end
    equal(#round("E", { roll = 8, code = "W", rows = rows }).rows, 6)
    for _, message in ipairs({
        "",
        "Z|1",
        "B|5|1|0|nowhere|9|Boss",
        "B|5|0|0|-|9|Boss",
        "I|5|3|2|1|77|WSS-|87|9|-|-|0",
        "I|5|3|2|1|77|NSS-|101|9|-|-|0",
        "I|5|3|2|1|77|NSS-|0|9|-|nobody|0",
        "P|5|3|8|S|0|-",
        "G|8|61",
        "K|8|X|0",
        "W|8|why|5|-",
        "E|8|W|0|" .. guid .. ":NW101",
    }) do
        equal(Wire.read(message), nil, message)
    end
end)

test("the body of a boss is listed once for everybody, with who has a reserve", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro", "Brakka" }, {
        [2] = { a },
        [3] = { a },
        [4] = { b },
    }, { [c] = "L" })
    Loot.kill(world, cores, { a, b, c, d })
    cores[1].lootNight:opened()
    cores[1].lootNight:closed()
    cores[1].lootNight:opened()
    world:step(3)
    for _, core in ipairs(cores) do
        equal(#core.lootNight:pieces(), 4)
        equal(piece(core, a).kind, "S")
        equal(#piece(core, a).holders, 2)
        equal(piece(core, b).holders[1], players[4].guid)
        equal(piece(core, c).kind, "H")
        equal(piece(core, c).reason, "L")
        equal(piece(core, d).kind, "F")
        equal(core.lootNight:lastBoss().id, 1)
        assert(core.lootNight.popup)
    end
    equal(cores[1].lootNight:next(piece(cores[1], a)), "roll")
    equal(cores[1].lootNight:next(piece(cores[1], b)), "give")
    -- Everybody has the addon: the chat stays quiet.
    equal(#world.said, 0)
end)

test("who has the soft reserve rolls, the highest wins and everybody reads it", function()
    local world, players, cores = Loot.start(
        { "Muzio", "Zunji", "Kuro", "Brakka" },
        { [2] = { a }, [3] = { a } }
    )
    Loot.kill(world, cores, { a })
    local giver = cores[1].lootNight
    equal(cores[2].lootNight:startRoll(1), "lootNotYou")
    equal(giver:startRoll(1), nil)
    equal(giver:startRoll(1), "lootBusy")
    world:step(1)
    equal(cores[2].lootNight:playing(), true)
    equal(cores[4].lootNight:playing(), false)
    equal(cores[2].lootNight:press("N"), false)
    world:step(6)
    equal(giver.roll.phase, "open")
    equal(giver.roll.seconds, 10)
    world.numbers = { 42, 87 }
    equal(cores[2].lootNight:press("G"), true)
    equal(cores[2].lootNight:press("N"), false)
    equal(cores[3].lootNight:press("N"), true)
    -- Somebody without the reserve is not counted.
    world:roll(players[4], 100)
    world:step(3)
    for _, core in ipairs(cores) do
        local night = core.lootNight
        equal(night.outcome.code, "W")
        equal(night.outcome.winners[1], players[3].guid)
        equal(night.outcome.rows[1].value, 87)
        equal(night.outcome.ignored, 1)
        equal(piece(core, a).state, "W")
        equal(piece(core, a).target, players[3].guid)
        equal(piece(core, a).value, 87)
    end
    equal(giver:handOver(1), "body")
    world:step(2)
    equal(world.handed.to, players[3])
    equal(piece(cores[4], a).state, "D")
    -- The reserve of who won is used: the other one is alone the next time.
    Loot.kill(world, cores, { a }, "Another")
    equal(#cores[1].lootNight:pieces(2)[1].holders, 1)
    equal(cores[1].lootNight:pieces(2)[1].holders[1], players[2].guid)
end)

test("on a free piece Need beats Greed and nobody is waited for without reason", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" })
    Loot.kill(world, cores, { d })
    cores[1].lootNight:startRoll(1)
    world:step(6)
    world.numbers = { 95, 31 }
    cores[2].lootNight:press("G")
    cores[3].lootNight:press("N")
    cores[1].lootNight:press("P")
    world:step(2)
    equal(cores[2].lootNight.outcome.winners[1], players[3].guid)
    equal(piece(cores[2], d).how, "N")
end)

test("who is equal rolls again, only between them", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro", "Brakka" })
    Loot.kill(world, cores, { d })
    cores[1].lootNight:startRoll(1)
    world:step(6)
    world.numbers = { 64, 64, 20 }
    cores[2].lootNight:press("N")
    cores[3].lootNight:press("N")
    cores[4].lootNight:press("N")
    cores[1].lootNight:press("P")
    world:step(2)
    equal(cores[3].lootNight.outcome.code, "T")
    world:step(4)
    equal(cores[3].lootNight.roll.tie, true)
    equal(cores[3].lootNight.roll.phase, "open")
    equal(cores[4].lootNight:playing(), false)
    world.numbers = { 10, 11 }
    cores[2].lootNight:press("N")
    cores[3].lootNight:press("N")
    world:step(2)
    equal(piece(cores[4], d).target, players[3].guid)
    equal(piece(cores[4], d).how, "N")
end)

test("the same piece twice is one roll for two", function()
    local world, players, cores = Loot.start(
        { "Muzio", "Zunji", "Kuro", "Brakka" },
        { [2] = { a }, [3] = { a }, [4] = { a } }
    )
    Loot.kill(world, cores, { a, a })
    cores[1].lootNight:startRoll(1)
    world:step(6)
    world.numbers = { 10, 60, 90 }
    for index = 2, 4 do
        cores[index].lootNight:press("N")
    end
    world:step(2)
    local given = {}
    for _, row in ipairs(cores[2].lootNight:pieces()) do
        given[row.target] = row.value
    end
    equal(given[players[4].guid], 90)
    equal(given[players[3].guid], 60)
end)

test("of two equal pieces one already handed over keeps the result of both", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro", "Brakka" })
    Loot.kill(world, cores, { d, d })
    local night = cores[1].lootNight
    night:startRoll(1)
    world:step(6)
    world.numbers = { 60, 90, 20 }
    for index = 2, 4 do
        cores[index].lootNight:press("N")
    end
    night:press("P")
    world:step(2)
    -- Another one by hand for the first piece: the second keeps its owner.
    equal(night:choose(1, players[4].guid), nil)
    world:step(2)
    local winners = {}
    for _, guid in ipairs(cores[2].lootNight.outcome.winners) do
        winners[guid] = true
    end
    equal(winners[players[4].guid] and winners[players[2].guid], true)
    equal(winners[players[3].guid], nil)
    world.body = { d, d }
    night:opened()
    night:handOver(2)
    world:step(2)
    equal(night:repeatRoll(), "lootHanded")
    equal(night:judge("turn", players[2].guid), "lootHanded")
    world:step(2)
    for _, core in ipairs(cores) do
        local first, second = unpack(core.lootNight:pieces())
        equal(first.state .. second.state, "WD")
        equal(first.target, players[4].guid)
        equal(second.target, players[2].guid)
    end
end)

test("a late number that makes two equal gives the piece back until they have rolled", function()
    local world, players, cores = Loot.start(
        { "Muzio", "Zunji", "Kuro", "Brakka" },
        { [2] = { a }, [4] = { a } },
        nil,
        1
    )
    Loot.kill(world, cores, { a })
    local night = cores[1].lootNight
    night:startRoll(1)
    world:step(6)
    world.numbers = { 70 }
    cores[2].lootNight:press("N")
    world:step(night.roll.seconds + 1)
    equal(piece(cores[3], a).target, players[2].guid)
    -- Who has no addon writes `/roll` when it is over.
    world:roll(players[4], 70)
    night:judge("accept", players[4].guid)
    world:step(2)
    for _, core in ipairs(cores) do
        equal(core.lootNight.outcome.code, "T")
        equal(piece(core, a).state, "N")
        equal(piece(core, a).target, nil)
    end
    world:step(3)
    equal(cores[3].lootNight.roll.tie, true)
    equal(cores[3].lootNight.roll.count, 2)
end)

test("a reserved piece nobody rolls for becomes free, a free one goes to the bank", function()
    local world, _, cores = Loot.start({ "Muzio", "Zunji", "Kuro" }, { [2] = { a }, [3] = { a } })
    Loot.kill(world, cores, { a })
    cores[1].lootNight:startRoll(1)
    world:step(6)
    cores[2].lootNight:press("P")
    cores[3].lootNight:press("P")
    world:step(2)
    equal(cores[2].lootNight.outcome.code, "N")
    equal(piece(cores[2], a).kind, "F")
    cores[1].lootNight:startRoll(1)
    world:step(6)
    for _, core in ipairs(cores) do
        core.lootNight:press("P")
    end
    world:step(2)
    equal(piece(cores[2], a).how, "X")
    cores[1].lootNight:toBank(1)
    world:step(2)
    equal(piece(cores[2], a).state, "B")
end)

test("who has no addon reads the chat, rolls there and has more time", function()
    local world, players, cores = Loot.start(
        { "Muzio", "Zunji", "Kuro" },
        { [2] = { a }, [3] = { a } },
        nil,
        1
    )
    Loot.kill(world, cores, { a, d })
    world:step(2)
    equal(said(world, "soft reserve: "), 1)
    equal(said(world, "libero"), 1)
    cores[1].lootNight:startRoll(1)
    world:step(6)
    equal(cores[1].lootNight.roll.seconds, 15)
    equal(world.said[#world.said].channel, "RAID_WARNING")
    equal(said(world, "/roll adesso! 15 secondi"), 1)
    world.numbers = { 40 }
    cores[2].lootNight:press("N")
    world:roll(players[3], 70)
    world:step(2)
    equal(piece(cores[2], a).target, players[3].guid)
    -- The winner is told at the click that hands the piece over, once.
    equal(said(world, "con 70"), 0)
    cores[1].lootNight:handOver(1)
    cores[1].lootNight:handOver(1)
    equal(said(world, "con 70"), 1)
end)

test("numbers hidden by the client: who gives the loot chooses by hand", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" }, { [2] = { a }, [3] = { a } })
    world.secret, world.hide = "hidden line", true
    Loot.kill(world, cores, { a })
    cores[1].lootNight:startRoll(1)
    world:step(6)
    cores[2].lootNight:press("N")
    cores[3].lootNight:press("N")
    world:step(2)
    equal(cores[1].lootNight.outcome.code, "H")
    equal(cores[2].lootNight.outcome.code, "H")
    equal(cores[2].lootNight.mine.hidden, true)
    -- Both lines are there to be written, whoever they are of.
    equal(#cores[1].lootNight.lines, 2)
    equal(piece(cores[1], a).state, "N")
    cores[1].lootNight:choose(1, players[2].guid)
    world:step(2)
    equal(piece(cores[3], a).target, players[2].guid)
    equal(piece(cores[3], a).how, "M")
    equal(cores[3].lootNight.outcome.code, "W")
end)

test("the result can be called off and rolled again, until it is handed over", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" }, { [2] = { a }, [3] = { a } })
    Loot.kill(world, cores, { a })
    cores[1].lootNight:startRoll(1)
    world:step(6)
    world.numbers = { 40, 30 }
    cores[2].lootNight:press("N")
    cores[3].lootNight:press("N")
    world:step(2)
    equal(cores[1].lootNight:repeatRoll(), nil)
    world:step(1)
    equal(cores[2].lootNight.outcome, nil)
    equal(cores[2].lootNight.roll.phase, "shown")
    equal(#piece(cores[2], a).holders, 2)
    world:step(6)
    world.numbers = { 10, 30 }
    cores[2].lootNight:press("N")
    cores[3].lootNight:press("N")
    world:step(2)
    equal(piece(cores[2], a).target, players[3].guid)
    -- Another one by hand, and then it leaves.
    cores[1].lootNight:choose(1, players[2].guid)
    cores[1].lootNight:handOver(1)
    world:step(2)
    equal(cores[1].lootNight:repeatRoll(), "lootHanded")
end)

test("who is far has the piece later, with a trade", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji" }, { [2] = { a } })
    Loot.kill(world, cores, { a })
    local night = cores[1].lootNight
    night:award(piece(cores[1], a), players[2].guid, "O")
    world.refuse = true
    night:handOver(1)
    world:step(6)
    equal(night.refused, 1)
    equal(piece(cores[2], a).state, "W")
    equal(#night:toHand(), 1)
    night:closed()
    players[1].partner, players[1].offers = players[2], a
    night:tradeEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    night:tradeEvent("TRADE_CLOSED")
    night:tradeEvent("UI_INFO_MESSAGE", 231)
    world:step(2)
    equal(piece(cores[2], a).state, "D")
end)

test("a boss that begins stops the roll and another member can go on with the loot", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" }, { [2] = { a }, [3] = { a } })
    Loot.kill(world, cores, { a, d })
    cores[1].lootNight:startRoll(1)
    world:step(6)
    for _, core in ipairs(cores) do
        core.lootNight:fight()
    end
    equal(cores[1].lootNight.interrupted, 1)
    equal(cores[2].lootNight.roll, nil)
    world.giver = 2
    world:step(3)
    equal(cores[1].lootNight:startRoll(1), "lootNotYou")
    equal(cores[2].lootNight:startRoll(1), nil)
    world:step(6)
    world.numbers = { 40, 30 }
    cores[2].lootNight:press("N")
    cores[3].lootNight:press("N")
    world:step(2)
    equal(piece(cores[1], a).target, players[2].guid)
end)

test("who takes over the loot is believed, also when they missed the last word", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" })
    Loot.kill(world, cores, { d })
    local missed = addon.copy(piece(cores[2], d))
    cores[1].lootNight:choose(missed.id, players[1].guid)
    world:step(2)
    equal(piece(cores[2], d).target, players[1].guid)
    cores[2].lootNight:data().pieces[missed.id] = missed
    world.giver = 2
    world:step(3)
    cores[2].lootNight:choose(missed.id, players[3].guid)
    world:step(2)
    for _, core in ipairs(cores) do
        equal(piece(core, d).target, players[3].guid)
    end
end)

test("who takes over the loot without the boss can still tell a roll to who comes back", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" }, { [2] = { a }, [3] = { a } })
    Loot.kill(world, cores, { a })
    cores[2].lootNight:data().bosses[1] = nil
    world.giver = 2
    world:step(3)
    equal(cores[2].lootNight:startRoll(1), nil)
    world:step(7)
    local back = reload(world, players[3])
    world:step(4)
    equal(back.lootNight:canPress(), true)
end)

test("only who gives the loot is believed, and only from the group", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" })
    Loot.kill(world, cores, { a })
    local night = cores[3].lootNight
    local forged = Wire.pack("I", {
        night = night:data().id,
        id = 1,
        revision = 90,
        boss = 1,
        item = a,
        state = "W",
        kind = "F",
        how = "M",
        at = night:data().at,
        target = players[2].guid,
    })
    local function hear(from)
        cores[3]:receive(Wire.prefix, cores[3].release:encode(forged), "RAID", players[from].name)
    end
    hear(2)
    equal(piece(cores[3], a).state, "N")
    players[1].grouped = nil
    table.remove(world.group, 1)
    world:step(2)
    hear(1)
    equal(piece(cores[3], a).state, "N")
end)

test("who arrives later asks once for what the evening gave", function()
    local world, _, cores = Loot.start({ "Muzio", "Zunji", "Kuro" })
    Loot.kill(world, cores, { a, b })
    cores[3].guild.lootNight = nil
    cores[3].lootNight.masterGuid, cores[3].lootNight.asked = nil, nil
    world:step(4)
    equal(#cores[3].lootNight:pieces(), 2)
end)

test("more people than one message can name all take part, on every client", function()
    local names = { "Muzio", "Zunji", "Kuro", "Brakka", "Tarma", "Vezka", "Rokhan", "Sela", "Murga" }
    local wanted, numbers = {}, {}
    for index = 2, #names do
        wanted[index], numbers[index - 1] = { a }, index * 10 - 1
    end
    assert(#names - 1 > Wire.maxNames)
    local world, players, cores = Loot.start(names, wanted)
    Loot.kill(world, cores, { a })
    cores[1].lootNight:startRoll(1)
    world:step(6)
    for index = 2, #names do
        equal(cores[index].lootNight:playing(), true)
        equal(cores[index].lootNight.roll.count, #names - 1)
    end
    world.numbers = numbers
    for index = 2, #names do
        equal(cores[index].lootNight:press("N"), true)
    end
    world:step(3)
    for _, core in ipairs(cores) do
        equal(piece(core, a).target, players[#names].guid)
    end
end)

test("everybody reads who is waited for, and the roll ends without them", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" }, { [2] = { a }, [3] = { a } })
    Loot.kill(world, cores, { a })
    cores[1].lootNight:startRoll(1)
    world:step(6)
    world.numbers = { 12 }
    cores[2].lootNight:press("N")
    players[3].dropped = true
    world:step(cores[1].lootNight.roll.seconds + 2)
    for index = 1, 2 do
        local night = cores[index].lootNight
        equal(night.wait.reason, "gone")
        equal(night.wait.guid, players[3].guid)
        equal(night.wait.till > night.platform:time(), true)
    end
    world:step(addon.LootRoll.absence + 2)
    equal(piece(cores[2], a).target, players[2].guid)
end)

test("who reloads in the middle of a roll finds the window again and rolls", function()
    local world, players, cores = Loot.start(
        { "Muzio", "Zunji", "Kuro", "Brakka" },
        { [2] = { a }, [3] = { a } }
    )
    Loot.kill(world, cores, { a })
    cores[1].lootNight:startRoll(1)
    world:step(7)
    local roll = cores[3].lootNight.roll
    local back = reload(world, players[2])
    world:step(4)
    equal(back.lootNight:canPress(), true)
    -- The time already gone counts, and the others notice nothing.
    equal(math.floor(back.platform:time() - back.lootNight.roll.startedAt + 0.5) >= 5, true)
    equal(cores[3].lootNight.roll, roll)
    world.numbers = { 60, 90 }
    cores[3].lootNight:press("N")
    back.lootNight:press("N")
    world:step(3)
    equal(piece(cores[4], a).target, players[2].guid)
    equal(back.lootNight.outcome.winners[1], players[2].guid)
end)

test("who had rolled before a reload does not see the buttons again", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" }, { [2] = { a }, [3] = { a } })
    Loot.kill(world, cores, { a })
    cores[1].lootNight:startRoll(1)
    world:step(6)
    world.numbers = { 87 }
    cores[2].lootNight:press("N")
    world:step(1)
    local back = reload(world, players[2])
    world:step(4)
    equal(back.lootNight.roll.piece, 1)
    equal(back.lootNight:canPress(), false)
    cores[3].lootNight:press("P")
    world:step(3)
    equal(piece(back, a).target, players[2].guid)
    equal(piece(back, a).value, 87)
end)

test("everybody who asks has the evening, also just after another one", function()
    local world, _, cores = Loot.start({ "Muzio", "Zunji", "Kuro", "Brakka" })
    Loot.kill(world, cores, { a, b })
    local function lose(core)
        core.guild.lootNight = nil
        core.lootNight.masterGuid, core.lootNight.asked = nil, nil
    end
    lose(cores[3])
    world:step(5)
    lose(cores[4])
    world:step(25)
    equal(#cores[3].lootNight:pieces(), 2)
    equal(#cores[4].lootNight:pieces(), 2)
    -- A roll for a piece never heard of: it is asked for at once.
    cores[4].guild.lootNight = nil
    cores[1].lootNight:startRoll(1)
    world:step(7)
    equal(cores[4].lootNight:canPress(), true)
end)

test("the reserves count for the whole raid, also after the end of its event", function()
    local world, players, cores, key = Loot.start(
        { "Muzio", "Zunji", "Kuro" },
        { [2] = { a }, [3] = { a } },
        { [c] = "T" }
    )
    local event = cores[1].calendar:get(key).current
    world:step(event.start + event.duration * 60 + 60 - cores[1].platform:serverTime())
    Loot.kill(world, cores, { a, c })
    equal(piece(cores[1], a).kind, "S")
    equal(#piece(cores[1], a).holders, 2)
    equal(piece(cores[1], c).kind, "H")
    -- Given by hand, it is still a hard reserve in the record.
    cores[1].lootNight:choose(piece(cores[1], c).id, players[2].guid)
    world:step(1)
    equal(piece(cores[3], c).how, "H")
end)

test("a hard reserve with a name goes to who is written, once and when they are here", function()
    local world, players, cores, key = Loot.start({ "Muzio", "Zunji", "Kuro" }, {}, { [c] = "T", [d] = "B" })
    local lead = cores[1].calendar
    equal(lead:keepPieceFor(lead:get(key), c, players[2].guid), "reservesSaved")
    equal(
        lead:keepPieceFor(lead:get(key), d, addon.RaidReserves.outside("Ospite"), "Ospite"),
        "reservesSaved"
    )
    world:step(10)
    Loot.kill(world, cores, { c, c, d })
    local night = cores[1].lootNight
    local what, who = night:next(piece(cores[1], c))
    equal(what, "give")
    equal(who[1], players[2].guid)
    equal(#who, 1)
    equal(piece(cores[3], c).holders[1], players[2].guid, "the others read it too")
    -- Who is not here leaves the choice to who gives the loot.
    what, who = night:next(piece(cores[1], d))
    equal(what, "give")
    equal(#who, 0)
    equal(night:absent(piece(cores[1], d))[1], "Ospite")
    night:award(piece(cores[1], c), players[2].guid, "H")
    night:review()
    world:step(2)
    local left
    for _, other in ipairs(night:pieces()) do
        left = other.item == c and other.state == "N" and other or left
    end
    equal(left.kind, "H")
    equal(#left.holders, 0, "the second copy is chosen by hand")
end)

test("the evenings gone by stay in the record, the names of who left the guild too", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" }, { [2] = { a } })
    Loot.kill(world, cores, { a, c })
    local first = cores[1].lootNight
    first:award(piece(cores[1], a), players[2].guid, "O")
    world:step(2)
    local before = first:data().id
    for _, core in ipairs(cores) do
        equal(#core.lootNight:evenings(), 1)
    end
    world:step(addon.LootNight.rest + 60)
    Loot.kill(world, cores, { b })
    for _, core in ipairs(cores) do
        local evenings = core.lootNight:evenings()
        -- Nothing is given yet tonight: only the one before is there.
        equal(#evenings, 1)
        equal(evenings[1].id, before)
        equal(#core.lootNight:pieces(nil, evenings[1]), 1, "what nobody had is not kept")
        equal(core.lootNight.raidOf(evenings[1]), "barrowDeeps")
        core.roster.members[players[2].guid] = nil
        core.lootNight.members = { byGuid = {}, byKey = {}, hidden = 0 }
        equal((core.lootNight:nameOf(players[2].guid, evenings[1])), players[2].name)
    end
    -- No more than the last ones.
    for index = 1, 15 do
        first:data().id = before + index * 30000
        for _, one in pairs(first:data().pieces) do
            one.state, one.how = "B", "B"
        end
        first:archive()
    end
    equal(#cores[1].guild.lootLog, addon.LootNight.maxEvenings)
    equal(cores[1].guild.lootLog[1].id, before + 15 * 30000)
end)

test("an evening gone by is not told again, and told in part it stays whole", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" }, {})
    Loot.kill(world, cores, { a, c })
    local first, second = cores[1].lootNight, cores[2].lootNight
    first:award(piece(cores[1], a), players[2].guid, "M")
    first:award(piece(cores[1], c), players[3].guid, "M")
    world:step(2)
    local before = first:data()
    local evening = before.id
    world:step(addon.LootNight.rest + 60)
    Loot.kill(world, cores, { b })
    first:award(piece(cores[1], b), players[3].guid, "M")
    world:step(2)
    local tonight = first:data().id
    -- Who was away when this evening began takes over the loot.
    cores[2].guild.lootNight = before
    world.giver = 2
    world:step(40)
    equal(second:data().id, evening)
    equal(first:data().id, tonight, "the evening of before does not come back")
    equal(#first:evenings(), 2)
    -- A copy with one piece only does not take the other from the archive.
    first.core.guild.lootNight = { id = evening, at = before.at, bosses = {}, pieces = { before.pieces[1] } }
    first:archive()
    local kept = first.core.guild.lootLog[#first.core.guild.lootLog]
    equal(kept.id, evening)
    equal(#first:pieces(nil, kept), 2)
    equal(kept.names[players[3].guid].name, players[3].name)
end)

test("another evening forgets the last roll, whose pieces are no longer there", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" })
    Loot.kill(world, cores, { a, b, c })
    local night = cores[1].lootNight
    night:startRoll(3)
    world:step(6)
    world.numbers = { 70 }
    cores[2].lootNight:press("N")
    cores[1].lootNight:press("P")
    cores[3].lootNight:press("P")
    world:step(20)
    equal(night.outcome.winners[1], players[2].guid)
    world:step(addon.LootNight.rest + 60)
    Loot.kill(world, cores, { d })
    for _, core in ipairs(cores) do
        equal(core.lootNight.outcome, nil)
    end
    equal(night:repeatRoll(), "lootGone")
end)

test("who was not there when the boss fell learns that the roll is not theirs", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro", "Brakka" })
    local late = table.remove(world.group)
    players[4].grouped = nil
    world:step(3)
    for index = 1, 3 do
        cores[index].lootNight:won("Sonya Darkhallow")
    end
    world.body = { d }
    cores[1].lootNight:opened()
    world:step(3)
    world.group[4], players[4].grouped = late, true
    world:step(5)
    -- Heard at once, although who gives the loot has not looked at the group yet.
    equal(#cores[4].lootNight:pieces(), 1)
    cores[1].lootNight:startRoll(1)
    world:step(6)
    equal(cores[4].lootNight.roll.phase, "open")
    equal(cores[4].lootNight.roll.count, 3)
    equal(cores[4].lootNight:playing(), false)
    equal(cores[4].lootNight:press("N"), false)
    equal(cores[2].lootNight:canPress(), true)
end)

test("who lost the connection in the fight keeps the reserve", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" }, { [2] = { a } })
    players[2].dropped = true
    Loot.kill(world, cores, { a })
    equal(piece(cores[1], a).holders[1], players[2].guid)
end)

test("on a free piece nobody waits for who was already offline", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro", "Brakka" })
    Loot.kill(world, cores, { d })
    players[4].dropped, players[4].core = true, nil
    world:step(5)
    cores[1].lootNight:startRoll(1)
    world:step(6)
    equal(cores[1].lootNight.roll.seconds, 10)
    world.numbers = { 20, 30 }
    cores[1].lootNight:press("P")
    cores[2].lootNight:press("N")
    cores[3].lootNight:press("N")
    world:step(2)
    equal(cores[1].lootNight.outcome.winners[1], players[3].guid)
end)

test("a piece for the bank leaves the roll of another one alone", function()
    local world, _, cores = Loot.start({ "Muzio", "Zunji", "Kuro" })
    Loot.kill(world, cores, { d, b })
    cores[1].lootNight:startRoll(1)
    world:step(6)
    cores[1].lootNight:toBank(2)
    equal(cores[1].lootNight.roll.phase, "open")
    -- And the one of the same piece ends for everybody.
    cores[1].lootNight:toBank(1)
    world:step(1)
    equal(cores[1].lootNight.roll, nil)
    equal(cores[2].lootNight.roll, nil)
end)

test("two equal pieces given together reach one each, also when the client is slow", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji", "Kuro" }, { [2] = { a }, [3] = { a } })
    Loot.kill(world, cores, { a, a })
    local night = cores[1].lootNight
    world.refuse = true
    night:award(night:pieces()[1], players[2].guid, "O")
    night:award(night:pieces()[2], players[3].guid, "O")
    night:handOver(1)
    equal(world.handed.to, players[2])
    night:handOver(1)
    equal(world.handed.to, players[2])
    night:handOver(2)
    equal(world.handed.to, players[3])
    -- Only the first one arrives.
    night:slotCleared(1)
    world:step(6)
    equal(night:pieces()[1].state, "D")
    equal(night:pieces()[2].state, "W")
    equal(night.refused, 2)
end)

test("a trade counts also when who gives the loot accepts first", function()
    local world, players, cores = Loot.start({ "Muzio", "Zunji" }, { [2] = { a } })
    Loot.kill(world, cores, { a })
    local night = cores[1].lootNight
    night:award(piece(cores[1], a), players[2].guid, "O")
    night:closed()
    players[1].partner, players[1].offers = players[2], a
    night:tradeEvent("TRADE_ACCEPT_UPDATE", 1, 0)
    night:tradeEvent("TRADE_CLOSED")
    night:tradeEvent("UI_INFO_MESSAGE", 231)
    equal(piece(cores[1], a).state, "D")
end)

test("a raid with reserves without Master Loot is told to who can put it right", function()
    local world, _, cores = Loot.start({ "Muzio", "Zunji" }, { [2] = { a } })
    equal(cores[1].lootNight:problem(), nil)
    world.freeLoot = true
    world:step(2)
    local kind, lead = cores[1].lootNight:problem()
    equal(kind, "off")
    equal(lead, true)
    equal(cores[2].lootNight:problem(), nil)
    addon.LootGroup.askMaster(cores[1].platform)
    world:step(2)
    equal(cores[1].lootNight:problem(), nil)
end)

test("the line of a roll is read in any language of the client", function()
    local platform = { api = { RANDOM_ROLL_RESULT = "%1$s würfelt. Ergebnis: %2$d (%3$d-%4$d)" } }
    local read = addon.LootGroup.readRoll(platform, "Zunji Fixture würfelt. Ergebnis: 87 (1-100)")
    equal(read.name, "Zunji Fixture")
    equal(read.value, 87)
    equal(read.high, 100)
    equal(addon.LootGroup.readRoll({ api = {} }, "Zunji joins the party."), nil)
end)

test("somebody of another guild rolls for the piece reserved in their name", function()
    local world, players, cores, key = Loot.start({ "Capo", "Uno", "Due" }, { [2] = { a } })
    local record = cores[1].calendar:get(key)
    -- With accents and only the first name, as one may write it.
    local target = addon.RaidReserves.outside(" Ospité ")
    equal(cores[1].calendar:toggleReserve(record, a, target, " Ospité "), "reservesSaved")
    local guest = { guid = "Player-9-0000000A", name = "Ospité Lontano", classID = 4 }
    world.group[4] = guest
    world:step(8)
    equal(cores[2].calendar:get(key).loot[target].items[1], a)
    Loot.kill(world, cores, { a })
    local row = piece(cores[1], a)
    equal(#row.holders, 2)
    equal(cores[1].lootNight:startRoll(row.id), nil)
    world:step(12)
    world:roll(guest, 90)
    cores[2].lootNight:press("P")
    world:step(4)
    equal(piece(cores[1], a).target, guest.guid)
    equal((cores[2].lootNight:nameOf(guest.guid)), "Ospité Lontano")
    equal(players[2].guid ~= guest.guid, true)
end)

test("who gives the loot chooses the seconds, and the others follow", function()
    local world, _, cores = Loot.start({ "Capo", "Uno", "Due" })
    Loot.kill(world, cores, { a })
    equal(cores[1].lootNight:seconds(), 10)
    cores[1].lootNight:changeSeconds()
    cores[1].lootNight:changeSeconds()
    cores[1].lootNight:startRoll(piece(cores[1], a).id)
    world:step(12)
    equal(cores[1].lootNight.roll.seconds, 20)
    equal(cores[2].lootNight.roll.seconds, 20)
end)

test("a body opened by another member is listed by who gives the loot", function()
    local world, players, cores = Loot.start({ "Capo", "Uno", "Due" })
    -- Without a boss beaten nobody is believed.
    cores[1].lootNight:receive(Wire.pack("L", { items = { a } }), nil, players[2].guid, 1)
    equal(#cores[1].lootNight:pieces(), 0)
    for _, core in pairs(cores) do
        core.lootNight:won("Sonya Darkhallow")
    end
    world.body = { a, b }
    cores[2].lootNight:opened()
    world:step(4)
    equal(#cores[1].lootNight:pieces(), 2)
    equal(#cores[3].lootNight:pieces(), 2)
    cores[1].lootNight:opened()
    world:step(4)
    equal(#cores[3].lootNight:pieces(), 2)
    -- A piece that this raid does not give.
    cores[1].lootNight:receive(Wire.pack("L", { items = { 25 } }), nil, players[2].guid, 1)
    equal(#cores[1].lootNight:pieces(), 2)
end)

test("a piece reserved by who is not in the group says so", function()
    local world, _, cores = Loot.start({ "Capo", "Uno", "Due", "Tre" }, { [4] = { a } })
    world.group[4] = nil
    world:step(8)
    Loot.kill(world, cores, { a })
    equal(piece(cores[1], a).kind, "F")
    equal(cores[1].lootNight:absent(piece(cores[1], a))[1], "Tre Fixture")
end)

test("a piece of two bosses goes to the one just beaten", function()
    local world, _, cores = Loot.start({ "Capo", "Uno" })
    local of = {}
    for _, group in ipairs(addon.DungeonCatalogue.lootGroups(Loot.raid).groups) do
        for _, item in ipairs(group.kind == "boss" and group.items or {}) do
            of[item] = of[item] or {}
            table.insert(of[item], group.name)
        end
    end
    local shared
    for item, names in pairs(of) do
        shared = #names == 2 and item or shared
    end
    assert(shared)
    for _, name in ipairs(of[shared]) do
        Loot.kill(world, cores, { shared }, name)
        local pieces = cores[1].lootNight:pieces()
        equal(cores[1].lootNight:data().bosses[pieces[#pieces].boss].name, name)
        world:step(700)
    end
end)
