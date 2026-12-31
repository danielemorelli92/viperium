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
    equal(cores[2].lootNight.mine.secret, world.secret)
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
    world:step(1)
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

test("a raid with reserves without Master Loot is told to who can put it right", function()
    local world, _, cores = Loot.start({ "Muzio", "Zunji" }, { [2] = { a } })
    equal(cores[1].lootNight:problem(), nil)
    world.freeLoot = true
    world:step(1)
    local kind, lead = cores[1].lootNight:problem()
    equal(kind, "off")
    equal(lead, true)
    equal(cores[2].lootNight:problem(), nil)
    addon.LootGroup.askMaster(cores[1].platform)
    world:step(1)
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
    local target = addon.RaidReserves.outside("Ospite Lontano")
    equal(cores[1].calendar:toggleReserve(record, a, target, "Ospite Lontano"), "reservesSaved")
    local guest = { guid = "Player-9-0000000A", name = "Ospite Lontano", classID = 4 }
    world.group[4] = guest
    world:step(8)
    Loot.kill(world, cores, { a })
    local row = piece(cores[1], a)
    equal(#row.holders, 2)
    equal(cores[1].lootNight:startRoll(row.id), nil)
    world:step(12)
    world:roll(guest, 90)
    cores[2].lootNight:press("P")
    world:step(4)
    equal(piece(cores[1], a).target, guest.guid)
    equal((cores[2].lootNight:nameOf(guest.guid)), "Ospite Lontano")
    equal(players[2].guid ~= guest.guid, true)
end)
