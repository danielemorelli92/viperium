local addon, World, equal, test, LegacySync = ...
local Sync = addon.Sync

local function onlineWorld(count, leader)
    local world = World.new()
    local players = {}
    for i = 1, count do
        players[i] = world:player("Member" .. i, (leader and i == 1) and 1 or 6)
        players[i].presence = 1
    end
    for _, player in ipairs(players) do
        world:connect(player)
    end
    return world, players
end

local function stubSync(policy)
    local sent = {}
    local callbacks = {
        nonce = function(serial)
            return ("%016x"):format(serial)
        end,
        jitter = function()
            return 1
        end,
        policy = function()
            return policy
        end,
        apply = function()
            return "applied"
        end,
        send = function(message, target)
            sent[#sent + 1] = { message = message, target = target }
            return "sent"
        end,
        failed = function() end,
    }
    return Sync.new(callbacks, 0, 10), sent
end

local function tagged(serial)
    return Sync.tag .. ("%012x"):format(serial)
end

test("presence replies once per session, after the own announce and with a shared beacon", function()
    local sync, sent = stubSync()
    sync:hello("Player-1-00000001", tagged(1), 0)
    equal(next(sync.pending), nil)
    sync:tick(1)
    equal(#sent, 1)
    assert(sent[1].message:find("|H|" .. Sync.tag, 1, true) and not sent[1].target)
    assert(sync.announced)

    sync:hello("Player-1-00000002", tagged(2), 2)
    sync:hello("Player-1-00000002", tagged(2), 2.5)
    sync:tick(3.5)
    equal(#sent, 2)
    equal(sent[2].target, "Player-1-00000002")
    assert(sent[2].message:find("|W|" .. tagged(2), 1, true))
    sync:hello("Player-1-00000002", tagged(2), 10)
    sync:hello("Player-1-00000002", tagged(3), 11)
    sync:tick(20)
    equal(#sent, 2)
    sync:hello("Player-1-00000002", tagged(4), 40)
    sync:tick(45)
    equal(#sent, 3)

    for i = 5, 8 do
        sync:hello(("Player-1-%08X"):format(i), tagged(i), 50)
    end
    sync:tick(52)
    equal(#sent, 4)
    equal(sent[4].target, nil)
    assert(sent[4].message:find("|O|" .. sync.announced, 1, true))
    equal(sync.pendingCount, 0)
    sync:tick(80)
    equal(#sent, 4)
end)

test("the policy author attaches its record to a welcome and a stale welcome is ignored", function()
    local world, players = onlineWorld(1, true)
    world:administrator(players[1])
    local leader = players[1].core
    world:step(2)
    equal(leader.policy:defaultRanks(), "policySaved")
    local policy = leader.policy:authoredPolicy()
    local sync = stubSync(policy)
    sync:tick(1)
    sync:hello("Player-1-00000009", tagged(9), 2)
    sync:tick(3)
    local applied = {}
    local receiver = stubSync()
    receiver.callbacks.apply = function(actor, operation)
        applied[#applied + 1] = actor .. operation.kind
        return "applied"
    end
    receiver:tick(1)
    local message = addon.Wire.encode("W", receiver.outbound.nonce, policy)
    receiver:receive(message, "WHISPER", "Player-1-00000001", 2)
    equal(applied[1], "Player-1-00000001A")
    receiver:receive(addon.Wire.encode("W", tagged(77), policy), "WHISPER", "Player-1-00000001", 3)
    equal(#applied, 1)
    receiver:receive(message, "WHISPER", "Player-1-00000001", 200)
    equal(#applied, 1)
    equal(select(2, addon.Wire.decode(addon.Wire.encode("W", tagged(1), policy), "GUILD")), "invalid")
end)

test("an idle guild sends nothing once every client has announced", function()
    local world, players = onlineWorld(8, true)
    -- Login work includes the bounded group copy queries that end near 115 s.
    world:step(180)
    for _, player in ipairs(players) do
        equal(player.core.sync.peerCount, 7)
    end
    local mark = world.now
    world:step(900)
    equal(world:count(mark), 0)
end)

test("the native roster retires an offline peer locally and a return is announced once", function()
    local world, players = onlineWorld(5)
    world:step(180)
    local leaving = players[2]
    local mark = world.now
    world:logout(leaving)
    world:step(3)
    for _, player in ipairs(players) do
        if player.core then
            equal(player.core.sync.peers[leaving.guid], nil)
            equal(player.core.sync.peerCount, 3)
        end
    end
    equal(world:count(mark), 0)

    mark = world.now
    world:connect(leaving)
    world:setPresence(leaving, 1)
    world:step(60)
    equal(leaving.core.sync.peerCount, 4)
    for _, player in ipairs(players) do
        assert(player == leaving or player.core.sync.peers[leaving.guid])
    end
    local hellos = world:count(mark, function(packet)
        return packet.prefix == addon.prefix and packet.message:find("|H|", 1, true) ~= nil
    end)
    local welcomes = world:count(mark, function(packet)
        return packet.target == leaving.name and packet.message:find("|W|", 1, true) ~= nil
    end)
    equal(hellos, 1)
    equal(welcomes, 4)
    world:step(120)
    mark = world.now
    world:step(600)
    equal(world:count(mark), 0)
end)

test("a HELLO before the roster shows its sender online survives the grace period", function()
    local world, players = onlineWorld(2)
    world:step(60)
    local late = world:player("Late", 6)
    world:setPresence(late, 3)
    world:connect(late)
    world:step(20)
    local core = players[1].core
    assert(core.sync.peers[late.guid])
    core:rosterChanged(false)
    world:step(1)
    assert(core.sync.peers[late.guid])
    world:setPresence(late, 1)
    world:step(1)
    world:setPresence(late, 3)
    world:step(1)
    equal(core.sync.peers[late.guid], nil)
end)

-- A 2.14 leader's record, stored before the upgrade, keeps flowing while no
-- administrator record exists.
local function seedLegacyPolicy(core, player)
    local operation = assert(addon.Wire.packPolicy({
        kind = "M",
        revision = 1,
        at = core.platform:serverTime(),
        ranks = core.roster.automaticRanks,
        caps = addon.Permissions.defaultCaps,
    }))
    core.guild.master = { actor = player.guid, raw = operation.raw }
    core.policy:readRoster()
end

test("new and 2.14 clients exchange presence and policy in both directions", function()
    local world = World.new()
    local native = world:player("Leader", 1)
    local member = world:player("Old Member", 6)
    local leader = world:connect(native)
    world:step(2)
    seedLegacyPolicy(leader, native)
    world:step(10)
    local old = world:connect(member)
    world:step(0.5)
    LegacySync.adopt(old)
    world:step(150)
    equal(old.policy.master.revision, 1)
    assert(old.sync.peers[native.guid] and leader.sync.peers[member.guid])

    world = World.new()
    native = world:player("Leader", 1)
    member = world:player("New Member", 6)
    leader = world:connect(native)
    world:step(0.5)
    LegacySync.adopt(leader)
    world:step(2)
    seedLegacyPolicy(leader, native)
    world:step(10)
    local new = world:connect(member)
    world:step(60)
    equal(new.policy.master.revision, 1)
    equal(new.policy:source(), "legacy")
    assert(new.sync.peers[native.guid])
end)

test("an administrator record never reaches a 2.14 client in a DATA reply", function()
    local world = World.new()
    local muzio = world:administrator(world:player("Muzio Visconti", 3))
    local member = world:player("Old Member", 6)
    local admin = world:connect(muzio)
    world:step(2)
    equal(admin.policy:changeCapability("createEvent", 4), "policySaved")
    world:step(10)
    local old = world:connect(member)
    world:step(0.5)
    LegacySync.adopt(old)
    world:step(150)
    local data = 0
    for _, packet in ipairs(world.traffic) do
        if packet.from == muzio and packet.message:find("|D|", 1, true) then
            data = data + 1
            assert(not packet.message:find("|A|", 1, true))
        end
    end
    assert(data > 0)
    assert(old.sync.peers[muzio.guid] and admin.sync.peers[member.guid])
end)

test("an artisan answers a crafting HELLO once per continuous presence", function()
    local world, players = onlineWorld(2)
    world:step(60)
    local artisan, newcomer = players[1].core, players[2]
    artisan.guild.crafting = {
        shared = {},
        personal = {},
        artisans = { [artisan.character] = { [171] = { revision = 3, active = true } } },
        intents = {},
    }
    local queue = artisan.crafting.transport.queue
    local now = world.now
    artisan.crafting:reply(newcomer.guid, now)
    equal(#queue, 1)
    artisan.crafting:reply(newcomer.guid, now + 120)
    equal(#queue, 1)
    artisan.sync:forget(newcomer.guid)
    artisan.sync:seen(newcomer.guid, now + 130)
    artisan.crafting:reply(newcomer.guid, now + 130)
    equal(#queue, 2)
    artisan.crafting:reply(newcomer.guid, now + 800)
    equal(#queue, 3)
end)
