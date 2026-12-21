local addon, World, equal, test = ...
local Release = addon.Release

local function connect(world, player, version, minimum, debugBuild, db)
    local previousVersion, previousFloor, previousMode = addon.version, addon.minimumVersion, addon.debugBuild
    addon.version, addon.minimumVersion, addon.debugBuild = version, minimum, debugBuild
    local core = world:connect(player, db)
    addon.version, addon.minimumVersion, addon.debugBuild = previousVersion, previousFloor, previousMode
    return core
end

test("release envelope keeps same-major peers compatible above the compiled floor", function()
    local world = World.new()
    local leader = world:player("Leader", 1)
    local core = connect(world, leader, "2.54.67", "2.54.9", true)
    local release = core.release
    local nonce = "abcdef1234567890"
    local hello = addon.Wire.encode("H", nonce)
    equal(release:accept(hello, "GUILD"), nil)
    equal(release:accept("~D2.54.8|" .. hello, "GUILD"), nil)
    equal(release:accept("~D02.54.67|" .. hello, "GUILD"), nil)
    equal(release:accept("~D2.54.67|" .. hello, "PARTY"), nil)
    equal(release:accept("~D3.0.0|" .. hello, "GUILD"), nil)
    equal(release:accept("~P2.54.9|" .. hello, "GUILD"), hello)
    equal(release:accept("~P2.55.1|" .. hello, "WHISPER"), hello)
    equal(release:accept(release:encode(hello), "GUILD"), hello)
    equal(release:accept("~D2.54.67|" .. string.rep("a", 225), "GUILD"), nil)
    equal(Release.parse("1.0.0-rc.28"), nil)
    world:step(4)
    local tester = world:player("Tester", 6)
    core:receive(addon.prefix, "~D2.54.8|" .. hello, "GUILD", tester.name)
    equal(core.sync.inbound[tester.guid], nil)
    core:receive(addon.prefix, "~D2.54.9|" .. hello, "GUILD", tester.name)
    -- This sender has yet to appear in the receiver's roster.
    equal(core.sync.inbound[tester.guid], nil)
    core:rosterChanged()
    core:receive(addon.prefix, "~D2.54.9|" .. hello, "GUILD", tester.name)
    assert(core.sync.inbound[tester.guid])
end)

test("only the native leader raises trusted release policy and the floor survives reload", function()
    local world = World.new()
    local master = world:player("Leader", 1)
    local deputy = world:player("Deputy", 2)
    local member = world:player("Tester", 6)
    local leader = connect(world, master, "2.34.6", "2.0.0", false)
    local vice = connect(world, deputy, "2.33.3", "2.0.0", false)
    local tester = connect(world, member, "2.33.3", "2.0.0", true)
    world:step(28)
    equal(tester.release.latest.text, "2.34.6")
    equal(tester.release.blocked, nil)
    equal(vice.release.latest.text, "2.34.6")
    equal(tester.release:debugReports(), nil)
    equal(leader.release:debugReports()[1].name, member.name)
    equal(vice.release:debugReports()[1].version, "2.33.3")
    tester:receive(Release.prefix, "V1|D|9.0.0|9.0.0", "GUILD", deputy.name)
    tester:receive(Release.prefix, "V1|D|8.0.0|8.0.0", "WHISPER", master.name)
    equal(tester.release.latest.text, "2.34.6")
    local blocked
    tester.onReleaseBlocked = function(required)
        blocked = required
    end
    leader = connect(world, master, "2.34.7", "2.34.7", false, leader.db)
    world:step(20)
    equal(blocked, "2.34.7")
    equal(tester:ready(), false)
    equal(tester:sendAddon("ignored"), "dropped")
    equal(vice.release.blocked.text, "2.34.7")
    master.core = nil
    tester = connect(world, member, "2.33.3", "2.0.0", true, tester.db)
    world:step(2)
    equal(tester.release.blocked.text, "2.34.7")
    tester = connect(world, member, "2.34.7", "2.34.7", true, tester.db)
    world:step(2)
    equal(tester.release.blocked, nil)
    assert(tester:ready())
    connect(world, master, "3.5.1", "3.0.0", false, leader.db)
    world:step(20)
    equal(tester.release.blocked.text, "3.0.0")
end)

test("operational change notes reflect only newly installed versions", function()
    local world = World.new()
    local player = world:player("Leader", 1)
    local release = connect(world, player, "2.0.0", "2.0.0", false).release
    assert(#release:notesSince(nil) > 0)
    equal(release:notesSince("2.0.0"), nil)
    release = connect(world, player, "2.0.0", "2.0.0", true).release
    equal(release:notesSince(nil), nil)
end)

test("the first operational login shows release notes once and honors the preference", function()
    local world = World.new()
    local player = world:player("Leader", 1)
    local core = connect(world, player, "2.0.0", "2.0.0", false)
    world:step(2)
    local displayed = 0
    local function login()
        local ui = {
            core = core,
            show = function()
                displayed = displayed + 1
            end,
        }
        addon.UI.releaseNotices(ui)
        return ui
    end
    assert(login().releaseNotes)
    equal(displayed, 1)
    equal(login().releaseNotes, nil)
    equal(displayed, 1)
    core.settings.lastOperationalVersion = nil
    core.settings.hideReleaseNotes = true
    equal(login().releaseNotes, nil)
    equal(displayed, 1)
    equal(core.settings.lastOperationalVersion, "2.0.0")
end)

test("only the native leader sends release presence, once and again for an older member", function()
    local world = World.new()
    local master = world:player("Leader", 1)
    local member = world:player("Member", 6)
    local older = world:player("Older", 6)
    connect(world, master, "2.40.0", "2.0.0", false)
    connect(world, member, "2.40.0", "2.0.0", false)
    world:step(600)
    local function presences(from)
        return world:count(from, function(packet)
            return packet.prefix == Release.prefix
        end)
    end
    equal(presences(-1), 1)
    for _, packet in ipairs(world.traffic) do
        assert(packet.prefix ~= Release.prefix or packet.from == master)
    end
    local mark = world.now
    local tester = connect(world, older, "2.39.0", "2.0.0", false)
    world:step(60)
    equal(presences(mark), 1)
    equal(tester.release.latest.text, "2.40.0")
    mark = world.now
    world:step(600)
    equal(presences(mark), 0)
    -- A V1 from a 2.14 client prompts the leader once per release value.
    master.core:receive(Release.prefix, "V1|P|2.39.0|2.0.0", "GUILD", older.name)
    world:step(60)
    equal(presences(mark), 0)
end)
