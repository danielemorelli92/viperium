-- The report of a raid evening (RaidReport): what the fights say, how two stories become
-- one and who hears them.
local addon, World, equal, test = ...
local calendar = assert(loadfile("tests/calendar_world.lua"))(addon, World, equal)
local Group = assert(loadfile("tests/raid_group.lua"))()
local Report, Wire = addon.RaidReport, addon.RecordWire
local Codec = Report.codec
local well, khalith = 259866, 259902
local day = 86400

-- Members in the game and, with `start` seconds to go, a raid of the first one.
local function guild(names, start)
    local rows = {}
    for index, name in ipairs(names) do
        rows[index] = { name, index == 1 and 1 or index + 2 }
    end
    local world, players = calendar.guild(rows)
    for _, player in ipairs(players) do
        world:connect(player)
    end
    world:step(20)
    local at = players[1].core.platform:serverTime()
    local key = calendar.create(players[1].core, {
        kind = "raid",
        title = "The Barrow Deeps",
        location = "The Barrow Deeps",
        capacity = 10,
        duration = 180,
        start = at + start,
        cutoff = at + start,
    })
    world:step(70)
    local group = Group.new(world, "The Barrow Deeps")
    for _, player in ipairs(players) do
        group:attach(player)
    end
    return world, players, key, group
end

local function body(key, report)
    return Codec.encode(key, report)
end

local function story(packet)
    return packet.prefix == Report.prefix and packet.message:find("D|", 1, true) == 1
end

local function sample(at)
    return {
        raid = "barrowDeeps",
        from = at,
        to = at + 3600,
        outside = 2,
        bosses = { [well] = { tries = 3, killedAt = at + 600 }, [khalith] = { tries = 2 } },
        present = { ["Player-1-00000002"] = true, ["Player-12-0ABC0003"] = true },
    }
end

test("raid report: the wire says only what the rules allow", function()
    local at, key = 1700000000, "Player-1-00000001:" .. ("a"):rep(16)
    local text = body(key, sample(at))
    local row = Codec.unpack(text, at + 9999)
    equal(body(row.key, row), text)
    equal(row.bosses[well].killedAt, at + 600)
    equal(row.bosses[khalith].killedAt, nil)
    equal(row.present["Player-12-0ABC0003"], true)
    local good = "R|" .. key .. "|barrowDeeps|" .. at .. "|3600|2|%s|%s"
    for _, parts in ipairs({
        { "259866:0:-", "1=02" },
        { "259866:51:-", "1=02" },
        { "259866:1:3601", "1=02" },
        { "259866:1:-,259866:1:-", "1=02" },
        { "259866:1:x", "1=02" },
        { "259866:1:-", "1=" },
        { "259866:1:-", "1=02..03" },
        { "259866:1:-", "x=02" },
        { "", "1=02" },
    }) do
        equal(Codec.unpack(good:format(parts[1], parts[2]), at + 9999), nil)
    end
    assert(Codec.unpack(good:format("259866:1:-", "1=02"), at + 9999))
    -- From the future, another place, another key, too long.
    equal(Codec.unpack(text, at), nil)
    equal(Codec.unpack(text:gsub("barrowDeeps", "stockade"), at + 9999), nil)
    equal(Codec.unpack(text:gsub("aaaa|", "zzzz|"), at + 9999), nil)
    equal(Codec.unpack(text:gsub("|3600|", "|99999|"), at + 999999), nil)
    -- The largest evening fits in its packets.
    local full = { raid = "hyjalSummit", from = at, to = at + 36000, outside = 40, bosses = {}, present = {} }
    for index = 1, 20 do
        full.bosses[250000 + index] = { tries = 50, killedAt = at + 35000 }
    end
    for index = 1, Report.present do
        full.present[("Player-%d-%08X"):format(4000 + index % 3, index)] = true
    end
    local frames = assert(Wire.frames(body(key, full), Codec.maxParts))
    for _, frame in ipairs(frames) do
        equal(#frame <= 224, true)
    end
    equal(body(key, Codec.unpack(body(key, full), at + 99999)), body(key, full))
    full.present["Player-1-FF"] = true
    equal(Codec.unpack(body(key, full), at + 99999), nil)
end)

test("raid report: two stories become one, in whatever order they come", function()
    local at = 1700000000
    local function other()
        return {
            raid = "barrowDeeps",
            from = at - 300,
            to = at + 1800,
            outside = 3,
            bosses = { [well] = { tries = 1, killedAt = at + 598 }, [khalith] = { tries = 4 } },
            present = { ["Player-1-00000005"] = true },
        }
    end
    local first, second = sample(at), other()
    equal(Report.merge(first, other()), true)
    equal(Report.merge(second, sample(at)), true)
    equal(body("", first), body("", second))
    equal(first.bosses[well].tries, 3)
    equal(first.bosses[well].killedAt, at + 598)
    equal(first.bosses[khalith].tries, 4)
    equal(first.outside, 3)
    equal(Report.merge(first, sample(at)), false)
end)

test("raid report: the fights of the evening, told once out of the raid", function()
    local world, players, key, group = guild({ "Muzio", "Beta", "Gamma", "Delta" }, 1800)
    local stays = players[4].core.raidReport
    for index = 1, 3 do
        group.inside[players[index]] = true
    end
    group.strangers = 1
    world:step(30)
    group:pull(3483)
    world:step(60)
    group:finish(3483, nil, false)
    world:step(60)
    -- The client hides who they are and the number of the fight, not its name.
    group.hides = true
    group:pull(nil, "Well of Sorrow")
    world:step(60)
    group:finish(nil, "Well of Sorrow", true)
    group.hides = nil
    world:step(60)
    group:pull(3489)
    world:step(40)
    group:finish(3489, nil, false)
    world:step(120)
    local report = players[2].core.raidReport:of(key)
    equal(report.bosses[well].tries, 2)
    equal(report.bosses[well].killedAt ~= nil, true)
    equal(report.bosses[khalith].tries, 1)
    equal(report.bosses[khalith].killedAt, nil)
    equal(report.outside, 1)
    equal(report.present[players[3].guid], true)
    -- Nothing is told from inside.
    equal(stays:of(key), nil)
    group.inside = {}
    local before = world.now
    world:step(120)
    for _, player in ipairs(players) do
        equal(body(key, player.core.raidReport:of(key)), body(key, report))
    end
    -- One has spoken for all of them.
    local told = {}
    world:count(before, function(packet)
        if story(packet) then
            told[packet.from] = true
        end
    end)
    equal(next(told) ~= nil and next(told, next(told)) == nil, true)
end)

test("raid report: who logs in later asks, and hears only what it does not know", function()
    local world, players, key, group = guild({ "Muzio", "Beta", "Gamma" }, 600)
    group.inside[players[1]], group.inside[players[2]] = true, true
    world:step(20)
    group:pull(3483)
    world:step(30)
    group:finish(3483, nil, true)
    group.inside = {}
    world:step(120)
    local late = world:player("Omega", 6)
    world:connect(late)
    world:setPresence(late, nil)
    world:step(150)
    equal(body(key, late.core.raidReport:of(key)), body(key, players[1].core.raidReport:of(key)))
    -- The one who knows it already is answered by nobody.
    local before = world.now
    players[3].core.raidReport:again(world.now)
    world:step(60)
    equal(world:count(before, story), 0)
end)

test("raid report: only an evening of the guild, for an event of the same raid", function()
    local world, players, key, group = guild({ "Muzio", "Beta", "Gamma" }, 9000)
    local own = players[1].core.raidReport
    for _, player in ipairs(players) do
        group.inside[player] = true
    end
    local function fights()
        group:pull(3483)
        world:step(20)
        group:finish(3483, nil, true)
        world:step(20)
        local data = own:data()
        return data ~= nil and next(data) ~= nil
    end
    equal(fights(), false, "two hours and a half before")
    world.now = world.now + 7000
    group.name = "Hyjal Summit"
    equal(fights(), false, "another raid")
    group.name, group.strangers = "The Barrow Deeps", 4
    equal(fights(), false, "more strangers than members")
    equal(players[1].core.raidReport:of(key), nil)
    group.strangers = 3
    equal(fights(), true)
    equal(own:of(key).outside, 3)
end)

test("raid report: a story is heard only from who was there", function()
    local world, players, key = guild({ "Muzio", "Beta", "Gamma" }, 60)
    world:step(600)
    local at = players[1].core.platform:serverTime()
    local told = sample(at - 400)
    told.to = at - 10
    told.bosses[well].killedAt = at - 100
    told.present = { [players[2].guid] = true }
    local own = players[1].core.raidReport
    local function hear(actor, change)
        local row = Codec.unpack(body(key, told), at)
        for name, value in pairs(change or {}) do
            row[name] = value
        end
        return own:acceptSnapshot(row, actor)
    end
    equal(hear(players[3].guid), false)
    equal(hear("Player-9-00000009"), false)
    equal(hear(players[2].guid, { key = "Player-1-00000001:" .. ("b"):rep(16) }), false)
    equal(hear(players[2].guid, { raid = "onyxiasLair" }), false)
    equal(hear(players[2].guid, { from = at - 2 * day }), false)
    equal(hear(players[2].guid), true)
    equal(hear(players[2].guid), false)
    equal(own:of(key).key, nil)
end)

test("raid report: a boss known only by its body, a reload in the middle of a fight", function()
    local world, players, key, group = guild({ "Muzio", "Beta" }, 300)
    group.inside[players[1]], group.inside[players[2]] = true, true
    world:step(20)
    local own = players[1].core.raidReport
    own:looted({ [well] = true, [1234] = true })
    equal(own:of(key).bosses[well].tries, 1)
    equal(own:of(key).bosses[well].killedAt ~= nil, true)
    equal(own:of(key).bosses[1234], nil)
    -- The pull was heard before the reload, the end after it.
    own:pulled(3489)
    world:step(30)
    world:connect(players[1], players[1].core.db)
    group:attach(players[1])
    world:step(40)
    own = players[1].core.raidReport
    own:ended(3489, nil, false)
    equal(own:of(key).bosses[khalith].tries, 1)
    -- The end alone counts as one more.
    world:step(60)
    own:ended(3489, nil, false)
    equal(own:of(key).bosses[khalith].tries, 2)
    -- It is told although the addon started again in between.
    group.inside = {}
    world:step(150)
    equal(body(key, players[2].core.raidReport:of(key)), body(key, own:of(key)))
end)

test("raid report: twelve evenings are kept, the damaged ones go", function()
    local world, players = guild({ "Muzio" }, 300)
    local own = players[1].core.raidReport
    local data, at = own:data(true), players[1].core.platform:serverTime()
    for index = 1, 15 do
        data["evening" .. index] = sample(at - index * day)
    end
    data.broken = { raid = "barrowDeeps" }
    own:prune()
    local many = 0
    for _ in pairs(data) do
        many = many + 1
    end
    equal(many, Report.kept)
    equal(data.evening1 ~= nil and data.evening13 == nil and data.broken == nil, true)
    world:step(1)
end)
