local addon, World, equal, test = ...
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
    return ("%016x"):format(serial)
end

test("presence replies once per session, after the own announce and with a shared beacon", function()
    local sync, sent = stubSync()
    sync:greet("Player-1-00000001", tagged(1), 0)
    equal(next(sync.pending), nil)
    sync:tick(1)
    equal(#sent, 1)
    assert(sent[1].message:find("|H|", 1, true) and not sent[1].target)
    assert(sync.announced)

    sync:greet("Player-1-00000002", tagged(2), 2)
    sync:greet("Player-1-00000002", tagged(2), 2.5)
    sync:tick(3.5)
    equal(#sent, 2)
    equal(sent[2].target, "Player-1-00000002")
    assert(sent[2].message:find("|W|" .. tagged(2), 1, true))
    sync:greet("Player-1-00000002", tagged(2), 10)
    sync:greet("Player-1-00000002", tagged(3), 11)
    sync:tick(20)
    equal(#sent, 2)
    sync:greet("Player-1-00000002", tagged(4), 40)
    sync:tick(45)
    equal(#sent, 3)

    for i = 5, 8 do
        sync:greet(("Player-1-%08X"):format(i), tagged(i), 50)
    end
    sync:tick(52)
    equal(#sent, 4)
    equal(sent[4].target, nil)
    assert(sent[4].message:find("|B|" .. sync.announced, 1, true))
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
    sync:greet("Player-1-00000009", tagged(9), 2)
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
    -- Until the packets of its login are over.
    world:step(60)
    world:setPresence(late, 3)
    world:step(1)
    equal(core.sync.peers[late.guid], nil)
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

test("a loading screen that names no guild for a moment leaves the session and sends nothing", function()
    local world, players = onlineWorld(8, true)
    world:step(200)
    local player, mark = players[8], world.now
    local core = player.core
    local session = core.sync
    player.unnamed = true
    core:enter()
    world:step(1)
    equal(core:ready(), false)
    player.unnamed = nil
    world:step(60)
    equal(core:ready(), true)
    equal(core.sync, session)
    equal(core.sync.peerCount, 7)
    equal(world:count(mark), 0)
    -- After a longer time the session ends, and the return is announced again.
    player.unnamed = true
    core:enter()
    world:step(32)
    equal(core.sync, nil)
    player.unnamed = nil
    core:invalidate(true)
    world:step(20)
    assert(core.sync ~= session)
    equal(core.sync.peerCount, 7)
end)

test("what arrives while the roster waits to be read again is not lost", function()
    local world, players = onlineWorld(3, true)
    world:step(120)
    local author, reader = players[1].core, players[3].core
    for index, disturb in ipairs({
        function() -- Somebody leaves the guild (Main, CLUB_MEMBER_REMOVED).
            reader:invalidate(false)
        end,
        function() -- A loading screen.
            reader:enter()
        end,
    }) do
        equal(author.announcements:save("Avviso " .. index, 24), "announcementSaved")
        for _ = 1, 60 do
            world.now = world.now + 0.5
            for _, player in ipairs(players) do
                player.core:tick()
            end
            if #world.messages > 0 then
                disturb()
            end
            world:deliver()
        end
        equal(#reader.announcements:list(reader.platform:serverTime()), index)
    end
end)

test("a permission changed while the client throttles reaches who is online", function()
    local world = World.new()
    local muzio = world:administrator(world:player("Muzio Visconti", 2))
    local leader, peer = world:player("Leader", 1), world:player("Peer", 5)
    muzio.presence, leader.presence, peer.presence = 1, 1, 1
    local admin = world:connect(muzio)
    world:connect(leader)
    local core = world:connect(peer)
    world:step(60)
    equal(admin.policy:changeCapability("publishAnnouncement", 4), "policySaved")
    world:step(20)
    equal(core.policy:can("publishAnnouncement"), false)
    local untilAt = world.now + 10
    world.sendResult = function(packet)
        return packet.from == muzio and world.now < untilAt and 3 or 0
    end
    equal(admin.policy:changeCapability("publishAnnouncement", 5), "policySaved")
    world:step(90)
    equal(core.policy.record.revision, admin.policy.record.revision)
    equal(core.policy:can("publishAnnouncement"), true)
end)
