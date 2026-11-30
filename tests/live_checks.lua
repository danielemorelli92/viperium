local addon, World, equal, test = ...
local Network, Checks = addon.LiveCheckNetwork, addon.LiveChecks

test("every bundled debug model check runs successfully in the same manifest as the addon", function()
    local results = {}
    local cases = addon.LiveCheckModels.cases
    for _ = 1, #cases do
        addon.LiveCheckModels.step(results)
    end
    for _, case in ipairs(cases) do
        assert(results[case.key] == true, case.key)
        assert(addon.L.liveChecksModelNames[case.key], case.key)
    end
end)

local function start(core, symbol)
    local report = {
        ticket = string.rep(symbol, 16),
        started = core.platform:serverTime(),
        network = {},
        version = addon.version,
        counts = {},
    }
    core.liveCheckNetwork:start(report)
    return report.network, report
end

test("three opted-in clients recover a fragmented synthetic record with its author offline", function()
    local world = World.new()
    local first, second, third = world:player("Origin", 6), world:player("Cache", 6), world:player("Check", 6)
    local bystander = world:player("Inactive", 6)
    local a, b, c = world:connect(first), world:connect(second), world:connect(third)
    local other = world:connect(bystander)
    world:step(4)
    local an, savedReport = start(a, "a")
    local bn, cn = start(b, "b"), start(c, "c")
    world:step(45)
    equal(an.role, 1)
    equal(bn.role, 2)
    equal(cn.role, 3)
    equal(an.peers, 2)
    equal(bn.peers, 2)
    equal(cn.peers, 2)
    assert(an.ready and bn.cached and cn.cacheReady)
    equal(cn.recovered, nil)
    equal(cn.sourceOffline, nil)
    equal(other.liveCheckNetwork.report, nil)

    local group = c.liveCheckNetwork.group
    for _, packet in ipairs(group.frames) do
        local forged = "L|" .. group.id .. "|" .. packet
        c:receive(Network.prefix, forged, "WHISPER", bystander.name)
        c:receive(Network.prefix, forged, "WHISPER", first.name)
        c:receive(Network.prefix, forged, "GUILD", second.name)
    end
    equal(next(group.parts), nil)
    equal(cn.recovered, nil)

    local lost, tainted = false, false
    world.drop = function(packet)
        if packet.prefix == Network.prefix and packet.message:match("^L|") then
            assert(packet.from == second and packet.target == third.name)
            assert(addon.RecordWire.packet(packet.message))
            if not lost then
                lost = true
                return true
            elseif not tainted then
                tainted = true
                local changed = packet.message:sub(1, -2) .. "!"
                c:receive(Network.prefix, changed, "WHISPER", second.name)
            end
        end
        return false
    end
    first.core, first.presence = nil, 3
    for _, core in ipairs({ b, c }) do
        core:rosterChanged()
    end
    world:step(45)
    assert(lost and tainted)
    assert(cn.sourceOffline and cn.recovered)
    assert(bn.relaySent and bn.delivered)
    equal(an.recovered, nil)
    equal(b.crafting:data(false), nil)
    equal(c.calendar:data(), nil)
    local sends = 0
    for _, packet in ipairs(world.traffic) do
        if packet.prefix == Network.prefix then
            sends = sends + 1
            if packet.from == first and packet.message:match("^F|") then
                equal(packet.target, second.name)
            end
            assert(packet.from ~= bystander)
        end
    end
    assert(sends < 80)
    local since = #world.traffic
    first.presence = 1
    a = world:connect(first, a.db)
    local restored = assert(Checks.attach(savedReport))
    a.liveCheckNetwork:start(restored)
    world:step(32)
    equal(restored.network.role, 1)
    equal(restored.network.ready, true)
    for index = since + 1, #world.traffic do
        local packet = world.traffic[index]
        assert(packet.prefix ~= Network.prefix or packet.from ~= first)
    end
end)

test("the test prefix remains idle without opt-in and stops on expiry or guild access loss", function()
    local world = World.new()
    local first = world:player("Opted in", 1)
    local a = world:connect(first)
    world:step(3)
    local state = start(a, "a")
    world:step(5)
    assert(state.prefix)
    assert(#world.traffic > 0)
    local function probes()
        local count = 0
        for _, packet in ipairs(world.traffic) do
            if packet.prefix == Network.prefix then
                count = count + 1
            end
        end
        return count
    end
    local previous = probes()
    world.now = world.now + Checks.duration + 1
    world:step(35)
    equal(probes(), previous)
    start(a, "b")
    first.guild = nil
    a:invalidate(true)
    world:step(35)
    equal(probes(), previous)
end)

test("test report restores only known localized results and anonymous timings", function()
    local stored = {
        version = addon.version,
        started = 1800000001,
        ticket = string.rep("a", 16),
        counts = { trade_complete = 2, ["Private event or member"] = 17 },
        timeline = {
            { code = "trade_complete", elapsed = 2, player = "Private player" },
            { code = "private", elapsed = 5 },
        },
        models = { access = false, profile = true, unknown = "private" },
        network = { role = 3, recovered = true, peers = 2, name = "Private member", delivered = 1 },
    }
    local report = assert(Checks.attach(stored))
    equal(report.models.access, false)
    equal(report.models.profile, true)
    equal(report.models.unknown, nil)
    equal(report.network.role, 3)
    equal(report.network.name, nil)
    equal(report.network.delivered, nil)
    equal(report.counts.trade_complete, 2)
    equal(report.counts["Private event or member"], nil)
    equal(#report.timeline, 1)
    equal(report.timeline[1].player, nil)
end)
