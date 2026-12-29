local addon, World, equal, test = ...
local Field, fishing = addon.FieldData, addon.FishingLoot

local function guild(names)
    local world, cores = World.new(), {}
    for index, name in ipairs(names) do
        local player = world:player(name, index == 1 and 1 or 6)
        player.presence = 1
        cores[index] = world:connect(player)
    end
    world:step(60)
    return world, cores
end

local function packets(world, from, kind)
    return world:count(from, function(packet)
        return packet.prefix == Field.prefix and (not kind or packet.message:sub(1, 1) == kind)
    end)
end

local full, honored = { npc = 0, reaction = 4 }, { npc = 0, reaction = 6 }

test("what a member sees reaches the guild once, and a later login catches up", function()
    local world, cores = guild({ "Alpha", "Beta" })
    local late = world:player("Gamma", 6)
    late.presence = 3
    local a, b = cores[1].fieldData, cores[2].fieldData
    a:price("P", 3371, 20, full)
    for _ = 1, 12 do
        a:catch(1412, 6291)
    end
    equal(b:seen("P", 3371), nil)
    world:step(150)
    equal(b:seen("P", 3371).price, 20)
    equal(b:seen("P", 3371).mine, false)
    equal(cores[2].prices:vendor(3371), 20)
    equal(b:fishing(1412).total, 12)
    -- The same rows again, and more catches: the count is the author's, not a sum.
    a:catch(1412, 6291)
    b:catch(1412, 6291)
    world:step(150)
    equal(b:fishing(1412).items[6291], 14)
    equal(a:fishing(1412).items[6291], 14)
    equal(a:fishing(1412).others, true)
    late.presence = 1
    cores[1]:rosterChanged()
    cores[2]:rosterChanged()
    local core = world:connect(late)
    world:step(90)
    equal(core.fieldData:fishing(1412).items[6291], 14)
    equal(core.fieldData:seen("P", 3371).price, 20)
    -- After a reload nothing is asked again, and then the guild is silent.
    local at, saved = world.now, core.db
    core = world:connect(late, saved)
    world:step(90)
    equal(core.fieldData:fishing(1412).items[6291], 14)
    equal(packets(world, at, "Q"), 0)
    equal(packets(world, at, "D"), 0)
    at = world.now
    world:step(600)
    equal(packets(world, at), 0)
end)

test("a lost packet and a long history are asked for again", function()
    local world, cores = guild({ "Alpha", "Beta" })
    local a, b = cores[1].fieldData, cores[2].fieldData
    a:price("P", 1, 10, full)
    world:step(150)
    world.drop = function(packet)
        return packet.prefix == Field.prefix and packet.message:sub(1, 2) == "D|"
    end
    a:price("P", 2, 20, full)
    world:step(150)
    world.drop = nil
    equal(b:seen("P", 2), nil)
    for item = 3, 400 do
        a:price("P", item, item, full)
    end
    world:step(700)
    for item = 1, 400 do
        assert(b:seen("P", item), "item " .. item)
    end
    equal(cores[2].guild.fieldData[cores[1].character].seq, a:own().seq)
    -- A fresh start of the author replaces what the peer had.
    cores[1].guild.fieldData = nil
    a:reset()
    a:start(world.now)
    world:step(5)
    a:price("P", 9, 90, full)
    world:step(200)
    equal(b:seen("P", 9).price, 90)
    equal(b:seen("P", 1), nil)
end)

test("the full price wins over a discount, and a character keeps its own", function()
    local world, cores = guild({ "Alpha", "Beta", "Gamma" })
    local a, b, c = cores[1].fieldData, cores[2].fieldData, cores[3].fieldData
    a:price("P", 50, 90, honored)
    world:step(1)
    b:price("P", 50, 100, full)
    world:step(200)
    equal(c:seen("P", 50).price, 100)
    equal(a:seen("P", 50).price, 90)
    equal(a:seen("P", 50).mine, true)
    -- A much newer price holds, whatever the reputation.
    local rows = cores[3].guild.fieldData[cores[2].character].rows
    rows.P[50][0][4] = rows.P[50][0][4] - Field.freshDays - 1
    c:touch()
    equal(c:seen("P", 50).price, 90)
    -- Seen again at the same price: nothing to send.
    local seq = a:own().seq
    a:price("P", 50, 90, honored)
    equal(a:own().seq, seq)
end)

test("one member cannot decide for the guild", function()
    local world, cores = guild({ "Alpha", "Beta", "Gamma", "Delta" })
    local liar, reader = cores[1].fieldData, cores[4].fieldData
    liar:price("P", 60, 90000, full)
    cores[2].fieldData:price("P", 60, 90, honored)
    cores[3].fieldData:price("P", 60, 100, { npc = 0, reaction = 5 })
    liar:write("F", { 1412, 6291, 100000 })
    world:step(150)
    equal(reader:seen("P", 60).price, 100)
    equal(reader:fishing(1412).total, Field.memberCatches)
    equal(reader:fishing(1412).others, false)
    equal(fishing.source({}, 1412, reader:fishing(1412)) == "guild", false)
end)

test("damaged or foreign rows are refused whole", function()
    local world, cores = guild({ "Alpha", "Beta" })
    local b, author = cores[2].fieldData, cores[1].character
    local at = cores[2].platform:serverTime()
    local function pack(value)
        local digits, text = "0123456789abcdefghijklmnopqrstuvwxyz", ""
        repeat
            local digit = value % 36
            text, value = digits:sub(digit + 1, digit + 1) .. text, (value - digit) / 36
        until value == 0
        return text
    end
    local head = "D|" .. pack(at) .. "|0|1|"
    for _, body in ipairs({
        "",
        "Z1.2",
        "P1",
        "P1.0.4.fz.0",
        "P1.zzzzzzz.4.fz.0",
        "P1.2.9.fz.0",
        "P1.2.3.fz.0",
        "P1.2.4.fz.0;F1.1",
        "P1.2.4.fz.0.7",
        "N1.0.0.0.%0A",
        "F1.2.-3",
        "F1.2.zzzz",
        "P1.2.4.zzz.0",
        "N1.0.0.0.%7CTx%7Ct",
        -- A creature with a highest level and no lowest one, and the two the other way round.
        "M3bm.13l.ij.5.0.15.0",
        "M3bm.13l.ij.5.15.14.0",
    }) do
        b:receive(head .. body, "GUILD", author, world.now)
        equal(b:authors()[author] and b:authors()[author].seq or 0, 0)
    end
    b:receive("D|zzzzzzz|0|1|P1.2.4.fz.0", "GUILD", author, world.now)
    b:receive("S|", "GUILD", author, world.now)
    b:receive("D||||", "GUILD", author, world.now)
    b:receive(head .. "P1.2.4.fz.0;M3bm.13l.ij.5.14.15.0", "GUILD", author, world.now)
    equal(b:seen("P", 1).price, 2)
    equal(b:places(4306)[1].low, 40)
    equal(b:places(4306)[1].high, 41)
end)

test("a guild fishing for half an hour stays within a small traffic", function()
    local names = {}
    for index = 1, 40 do
        names[index] = "Member" .. index
    end
    local world, cores = guild(names)
    world:step(60)
    local at = world.now
    for _ = 1, 30 do
        for index, core in ipairs(cores) do
            core.fieldData:catch(1413, 6000 + index % 9)
            core.fieldData:catch(1413, 6100 + index % 4)
        end
        world:step(60)
    end
    world:step(300)
    local sent = packets(world, at)
    print(("SIM field data, 40 anglers for 30 minutes: %d packets"):format(sent))
    assert(sent <= 40 * 17, sent)
    for _, core in ipairs(cores) do
        equal(core.fieldData:fishing(1413).total, 40 * 60)
    end
end)

test("a login wave asks once for each peer's rows and then goes quiet", function()
    local names = {}
    for index = 1, 30 do
        names[index] = "Member" .. index
    end
    local world, cores = guild(names)
    for index, core in ipairs(cores) do
        core.fieldData:price("P", index, 10, full)
    end
    world:step(200)
    local at, saved = world.now, {}
    for index, player in ipairs(world.players) do
        saved[index] = player.core.db
    end
    for index, player in ipairs(world.players) do
        world:connect(player, saved[index])
    end
    world:step(120)
    local sent = packets(world, at)
    print(("SIM field data, 30 logins at once: %d packets"):format(sent))
    assert(sent <= 90, sent)
    equal(packets(world, at, "D"), 0)
end)

test("the guild's catches replace the published shares once they weigh enough", function()
    local function caught(first, second)
        return { others = true, total = first + second, items = { [6289] = first, [6291] = second } }
    end
    equal(
        fishing.source({}, 1456, caught(100, 50)),
        addon.FishingData.zones[1456].forever and "forever" or "classic"
    )
    local zone, published
    for id, data in pairs(addon.FishingData.zones) do
        if data.forever and (data.catches or 0) > 1000 then
            zone, published = id, data.catches
        end
    end
    assert(published)
    equal(fishing.source({}, zone, caught(600, 300)), "forever")
    local source, total = fishing.source({}, zone, caught(900, 300))
    equal(source, "guild")
    equal(total, 1200)
    for _, entry in ipairs(fishing.entries({}, zone, caught(900, 300))) do
        if entry.id == 6289 then
            equal(entry.percent, 75)
        elseif entry.id == 6291 then
            equal(entry.percent, 25)
        end
    end
    -- Only this character fished there: its own rule holds.
    local mine = caught(900, 300)
    mine.others = false
    equal(fishing.source({}, zone, mine), "forever")
end)

test("catches counted before the exchange are shared by one character only", function()
    local world = World.new()
    local player, alt = world:player("Alpha", 1), world:player("Beta", 6)
    local settings = { fishingCounts = { { zone = 1412, total = 30, items = { [6291] = 30 } } } }
    local db = { schemaVersion = 2, ["local"] = settings, guilds = {} }
    local core = world:connect(player, db)
    world:step(30)
    equal(core.fieldData:fishing(1412).total, 30)
    player.core = nil
    core = world:connect(alt, core.db)
    world:step(30)
    core.fieldData:catch(1412, 6291)
    equal(core.fieldData:fishing(1412).total, 31)
end)

local function client(core, extra)
    local api = core.platform.api
    for key, value in pairs(extra) do
        api[key] = value
    end
    return api
end

test("an open merchant tells its prices, its place and how it sees the player", function()
    local world, cores = guild({ "Alpha", "Beta" })
    local a, b = cores[1], cores[2]
    local reward
    for item in pairs(addon.ReputationPrices.tracked()) do
        reward = math.min(reward or item, item)
    end
    local ware = {
        { 3371, { price = 100, stackCount = 5, numAvailable = -1, hasExtendedCost = false } },
        { reward, { price = 777, stackCount = 1, numAvailable = -1, hasExtendedCost = false } },
        { 15725, { price = 12000, stackCount = 1, numAvailable = 1, hasExtendedCost = false } },
    }
    local guid = a.platform.api.UnitGUID()
    client(a, {
        UnitGUID = function(unit)
            return unit == "npc" and "Creature-0-1-2-3-3548-00000000AB" or guid
        end,
        UnitName = function()
            return "Selina Weston"
        end,
        UnitReaction = function()
            return 5
        end,
        UnitFactionGroup = function()
            return "Horde"
        end,
        C_Map = {
            GetBestMapForUnit = function()
                return 1420
            end,
            GetPlayerMapPosition = function()
                return {
                    GetXY = function()
                        return 0.618, 0.5
                    end,
                }
            end,
        },
        GetMerchantNumItems = function()
            return #ware
        end,
        GetMerchantItemID = function(index)
            return ware[index][1]
        end,
        C_MerchantFrame = {
            GetItemInfo = function(index)
                return ware[index][2]
            end,
        },
    })
    a.prices:merchant()
    world:step(150)
    local seen = b.fieldData:seen("P", 3371)
    equal(seen.price, 20)
    equal(seen.npc, 3548)
    local npc = b.fieldData:npc(3548)
    equal(npc.name, "Selina Weston")
    equal(npc.map, 1420)
    equal(npc.x, 61.8)
    equal(npc.y, 50)
    local copper, observed = addon.ReputationPrices.money(b.prices, reward)
    equal(copper, 777)
    equal(observed, true)
    equal(b.prices:pattern(15725), 12000)
    assert(table.concat(b:report(), "\n"):find("Prezzi: 3", 1, true))
end)

local function looting(core, state)
    local guid = core.platform.api.UnitGUID()
    client(core, {
        UnitGUID = function(unit)
            return unit == "player" and guid or unit == "target" and state.source or nil
        end,
        UnitName = function()
            return state.name
        end,
        UnitLevel = function(unit)
            return unit == "target" and state.level or 60
        end,
        GetNumLootItems = function()
            return 1
        end,
        GetLootSlotLink = function()
            return ("|Hitem:%d:0|h[Fixture]|h"):format(state.item)
        end,
        GetLootSourceInfo = function()
            return state.source, 1
        end,
        C_Map = {
            GetBestMapForUnit = function()
                return state.map
            end,
        },
    })
end

test("looted materials correct the documented creatures and fill the gaps", function()
    local world, cores = guild({ "Alpha", "Beta" })
    local a, b = cores[1], cores[2]
    local places = addon.GatheringPlaces
    local state = { name = "Skullsplitter Warrior", item = 4306, map = 1425 }
    looting(a, state)
    local documented = places.material(4306, 60, {})
    equal(documented.name, "Skullsplitter Warrior")
    for index = 1, Field.movedHits do
        state.source, state.level = ("Creature-0-1-2-3-667-%010X"):format(index), 41 + index % 2
        a.fieldData:loot(false)
        a.fieldData:loot(false) -- the same corpse again
    end
    equal(a.fieldData:places(4306)[1].hits, Field.movedHits)
    world:step(150)
    -- One member corrects the levels; the zone takes a second one.
    equal(places.material(4306, 60, {}, b.fieldData).maps[1], documented.maps[1])
    looting(b, state)
    for index = 1, Field.memberHits do
        state.source, state.level = ("Creature-0-1-2-3-667-%010X"):format(100 + index), 41
        b.fieldData:loot(false)
    end
    local place = places.material(4306, 60, {}, b.fieldData)
    equal(place.low, 41)
    equal(place.high, 42)
    equal(place.maps[1], 1425)
    equal(places.material(4306, 60, {}).maps[1], documented.maps[1])
    -- A material nobody documented, skinned.
    a.fieldData.interest.items[999001] = true
    state.item, state.name, state.map = 999001, "Saltwater Turtle", 1446
    for index = 1, Field.minimumHits do
        state.source, state.level = ("Creature-0-1-2-3-9000-%010X"):format(index), 44
        a.fieldData:cast(8613)
        a.fieldData:loot(false)
    end
    world:step(150)
    equal(places.material(999001, 60, {}, b.fieldData), nil)
    place = places.material(999001, 60, { [393] = 225 }, b.fieldData)
    equal(place.kind, "skin")
    equal(place.name, "Saltwater Turtle")
    equal(place.maps[1], 1446)
    equal(places.material(999001, 30, { [393] = 225 }, b.fieldData), nil)
end)

test("the name of a creature is told once in the guild, and its loots until they count", function()
    local world, cores = guild({ "Alpha", "Beta" })
    local a, b = cores[1], cores[2]
    local state = { name = "Skullsplitter Warrior", item = 4306, map = 1425, level = 41 }
    local function loot(core, index)
        state.source = ("Creature-0-1-2-3-667-%010X"):format(index)
        core.fieldData:loot(false)
    end
    looting(a, state)
    loot(a, 1)
    world:step(150)
    looting(b, state)
    loot(b, 2)
    -- The second member knows the name from the first: only the loot is its own.
    equal(b.fieldData:npc(667).name, "Skullsplitter Warrior")
    equal(b.fieldData:own().sizes.N, nil)
    equal(b.fieldData:own().sizes.M, 1)
    for index = 3, Field.memberHits + 1 do
        loot(b, index)
    end
    local seq, own = b.fieldData:own().seq, b.fieldData:own()
    equal(b.fieldData:places(4306)[1].hits, Field.memberHits + 1)
    -- For the others the next ones weigh nothing: this client alone goes on counting.
    for index = 11, 15 do
        loot(b, index)
    end
    equal(own.seq, seq)
    equal(b.fieldData:places(4306)[1].hits, Field.memberHits + 6)
    -- A new level does, and carries the whole count.
    state.level = 43
    loot(b, 16)
    equal(own.seq, seq + 1)
    world:step(150)
    local place = a.fieldData:places(4306)[1]
    equal(place.hits, 1 + Field.memberHits)
    equal(place.high, 43)
end)

test("a gathered vein adds a zone the documents do not name", function()
    local world, cores = guild({ "Alpha" })
    local a = cores[1]
    local state = { item = 2770, map = 1440 }
    looting(a, state)
    for index = 1, Field.movedHits do
        state.source = ("GameObject-0-1-2-3-1731-%010X"):format(index)
        a.fieldData:loot(false)
    end
    world:step(1)
    local maps = addon.GatheringPlaces.material(2770, 60, { [186] = 1 }, a.fieldData).maps
    equal(maps[#maps], 1440)
    equal(#addon.GatheringPlaces.material(2770, 60, { [186] = 1 }).maps, #maps - 1)
end)

test("a price from another member's trainer replaces the published one", function()
    local world, cores = guild({ "Alpha", "Beta" })
    local spell = addon.TrainerRecipes[165][1][1]
    cores[1].fieldData:price("T", spell, 4321, full)
    world:step(150)
    local cost, seen = cores[2].private:learningCost(spell)
    equal(cost, 4321)
    equal(seen, true)
end)
