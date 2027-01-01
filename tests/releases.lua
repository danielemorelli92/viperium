local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()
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
    equal(core.sync.sessions[tester.guid], nil)
    core:receive(addon.prefix, "~D2.54.9|" .. hello, "GUILD", tester.name)
    -- This sender has yet to appear in the receiver's roster.
    equal(core.sync.sessions[tester.guid], nil)
    core:rosterChanged()
    core:receive(addon.prefix, "~D2.54.9|" .. hello, "GUILD", tester.name)
    assert(core.sync.sessions[tester.guid])
end)

test("only the administrator sets the release floor, raising or lowering it", function()
    local world = World.new()
    local master = world:player("Leader", 1)
    local muzio = world:administrator(world:player("Muzio Visconti", 3))
    local member = world:player("Tester", 6)
    local alt = world:player("Muzio Visconte", 6)
    local leader = connect(world, master, "2.34.8", "2.0.0", false)
    local admin = connect(world, muzio, "2.34.6", "2.0.0", false)
    local tester = connect(world, member, "2.33.3", "2.0.0", true)
    world:step(28)
    equal(tester.release.latest.text, "2.34.6")
    equal(tester.release.record.revision, 1)
    equal(tester.release.blocked, nil)
    -- Diagnostics belong to the administrator only.
    equal(tester.release:debugReports(), nil)
    equal(leader.release:debugReports(), nil)
    equal(admin.release:debugReports()[1].name, member.name)
    for _, packet in ipairs(world.traffic) do
        assert(packet.prefix ~= Release.prefix or packet.from == muzio)
    end
    -- Presence from the leader, an alt or a whisper carries no authority.
    tester:receive(Release.prefix, "V2|P|2.40.0|2.40.0|9|1", "GUILD", master.name)
    tester:receive(Release.prefix, "V2|P|2.40.0|2.40.0|9|1", "GUILD", alt.name)
    tester:receive(Release.prefix, "V2|P|2.40.0|2.40.0|9|1", "WHISPER", muzio.name)
    equal(tester.release.required.text, "2.0.0")
    equal(tester.release.latest.text, "2.34.6")
    equal(leader.release:setFloor("2.34.0"), "releaseFloorInvalid")
    equal(admin.release:setFloor("2.35.0"), "releaseFloorInvalid")
    equal(admin.release:setFloor("1.0.0"), "releaseFloorInvalid")

    local blocked
    tester.onReleaseBlocked = function(required)
        blocked = required
    end
    equal(admin.release:setFloor("2.33.0"), "releaseFloorSaved")
    world:step(20)
    equal(tester.release.required.text, "2.33.0")
    assert(leader.release.record.revision >= 2)
    equal(blocked, nil)
    -- A lower decision wins over an earlier higher one.
    equal(admin.release:setFloor("2.20.0"), "releaseFloorSaved")
    world:step(40)
    equal(tester.release.required.text, "2.20.0")
    assert(tester.release.record.revision >= 3)
    -- A stale revision is ignored.
    tester:receive(Release.prefix, "V2|P|2.34.6|2.34.0|2|1", "GUILD", muzio.name)
    equal(tester.release.required.text, "2.20.0")

    -- A new build with a higher compiled floor publishes a new revision.
    admin = connect(world, muzio, "2.34.7", "2.34.7", false, admin.db)
    world:step(20)
    equal(blocked, "2.34.7")
    equal(tester:ready(), false)
    equal(tester:sendAddon("ignored"), "dropped")
    equal(leader.release.required.text, "2.34.7")
    assert(leader.release.record.revision >= 4)
    muzio.core = nil
    tester = connect(world, member, "2.33.3", "2.0.0", true, tester.db)
    world:step(2)
    equal(tester.release.blocked.text, "2.34.7")
    tester = connect(world, member, "2.34.7", "2.34.7", true, tester.db)
    world:step(2)
    equal(tester.release.blocked, nil)
    assert(tester:ready())
    -- Reconnecting the same build does not publish again.
    admin = connect(world, muzio, "2.34.7", "2.34.7", false, admin.db)
    world:step(20)
    assert(admin.release.record.revision >= 4)
    connect(world, muzio, "3.5.1", "3.0.0", false, admin.db)
    world:step(20)
    equal(tester.release.blocked.text, "3.0.0")
end)

test("a suspended client hears only the administrator lowering the floor again", function()
    local world = World.new()
    local muzio = world:administrator(world:player("Muzio Visconti", 3))
    local member = world:player("Tester", 6)
    local admin = connect(world, muzio, "2.34.6", "2.0.0", false)
    local tester = connect(world, member, "2.33.3", "2.0.0", false)
    world:step(28)
    equal(admin.release:setFloor("2.34.0"), "releaseFloorSaved")
    world:step(40)
    equal(tester.release.blocked.text, "2.34.0")
    -- Also when the suspension comes from the saved policy of a new login.
    tester = connect(world, member, "2.33.3", "2.0.0", false, tester.db)
    local restored = 0
    tester.onReleaseRestored = function()
        restored = restored + 1
    end
    world:step(4)
    equal(tester.release.blocked.text, "2.34.0")
    tester:receive(Release.prefix, "V2|P|2.34.6|2.0.0|9|1", "GUILD", member.name)
    tester:receive(Release.prefix, "V2|P|2.34.6|2.0.0|9|1", "WHISPER", muzio.name)
    -- Older than the decision in force.
    tester:receive(Release.prefix, "V2|P|2.34.6|2.0.0|1|1", "GUILD", muzio.name)
    equal(restored, 0)
    local sent = #world.traffic
    equal(admin.release:setFloor("2.33.0"), "releaseFloorSaved")
    world:step(40)
    equal(restored, 1)
    -- Still suspended until the reload, and silent all along.
    assert(tester.release.blocked and not tester:ready())
    for index = sent + 1, #world.traffic do
        assert(world.traffic[index].sender ~= member.name)
    end
    tester = connect(world, member, "2.33.3", "2.0.0", false, tester.db)
    world:step(4)
    equal(tester.release.blocked, nil)
    assert(tester:ready())
end)

test("a stored floor without an administrator revision is discarded", function()
    local world = World.new()
    local muzio = world:administrator(world:player("Muzio Visconti", 3))
    local member = world:player("Tester", 6)
    local tester = connect(world, member, "2.33.3", "2.0.0", false)
    world:step(2)
    tester.guild.releasePolicy = { latest = "2.33.3", required = "2.33.0" }
    tester = connect(world, member, "2.33.3", "2.0.0", false, tester.db)
    world:step(2)
    equal(tester.release.required.text, "2.0.0")
    equal(tester.release.record, nil)
    local admin = connect(world, muzio, "2.33.3", "2.0.0", false)
    world:step(30)
    equal(admin.release.record.revision, 1)
    equal(tester.release.record.revision, 1)
    equal(tester.release.required.text, "2.0.0")
    equal(tester.guild.releasePolicy.revision, 1)
end)

test("operational change notes reflect only newly installed versions", function()
    local world = World.new()
    local player = world:player("Leader", 1)
    local release = connect(world, player, "3.65.0", "3.0.0", false).release
    assert(#release:notesSince(nil) > 0)
    equal(release:notesSince("3.65.0"), nil)
    -- A first install shows only the newest entry up to the build; an upgrade
    -- across a major version shows only that major's notes.
    local newest, before = addon.L.releaseChanges[1], addon.L.releaseChanges[2]
    equal(newest.version, addon.version)
    local major, count = addon.version:match("^%d+"), 0
    for _, entry in ipairs(addon.L.releaseChanges) do
        count = count + (entry.version:match("^%d+") == major and #entry or 0)
    end
    release = connect(world, player, newest.version, major .. ".0.0", false).release
    equal(#release:notesSince(nil), #newest)
    local upgrade = release:notesSince("2.16.0")
    equal(#upgrade, count)
    equal(upgrade[1], newest[1])
    equal(#release:notesSince(before.version), #newest)
    equal(release:notesSince(newest.version), nil)
    release = connect(world, player, "3.65.0", "3.0.0", true).release
    equal(release:notesSince(nil), nil)
end)

test("every release note names its page, what it is and the thing, in few words", function()
    local L, groupOf = addon.L, Game.start(addon, World, { guild = true }).runtime.Shell.groupOf
    for _, entry in ipairs(L.releaseChanges) do
        assert(Release.parse(entry.version) and #entry > 0, entry.version)
        for _, note in ipairs(entry) do
            local page, kind, title, detail = unpack(note)
            local where = entry.version .. ": " .. tostring(title)
            assert(groupOf(page) or L.releaseAreas[page], where)
            assert(L.releaseKinds[kind], where)
            assert(#title <= 50 and not title:find("%.$"), where)
            assert(#detail <= 200 and detail:find("%.$"), where)
            -- Who reads the notes has already done what the update asked.
            for _, text in ipairs({ title, detail }) do
                assert(not text:find("/reload") and not text:lower():find("riapri il gioco"), where)
            end
        end
    end
end)

test("the notes stand by entry of the menu and lead to their page", function()
    local game = Game.start(addon, World, { guild = true })
    local ui, News = game.ui, game.runtime.ReleaseNews
    local notes = {
        { "app", "new", "App", "A." },
        { "calendar", "fixed", "Terza", "A." },
        { "groups#help", "better", "Aiuto", "A." },
        { "calendar", "new", "Prima", "A." },
        { "calendar", "new", "Seconda", "A." },
    }
    local areas, counts = News.digest(notes)
    equal(#areas, 3)
    equal(areas[1].title, addon.L.navigationNames.help)
    equal(areas[2].title, addon.L.navigationNames.events)
    equal(areas[3].title, addon.L.releaseAreas.app)
    equal(areas[2].notes[1][3] .. areas[2].notes[2][3] .. areas[2].notes[3][3], "PrimaSecondaTerza")
    equal(counts.new, 3)
    equal(areas[2].icon, "calendar")
    equal(News.digest({ { "options", "new", "Opzione", "A." } })[1].icon, "options")
    equal(News.digest({ { "overview", "new", "Casa", "A." } })[1].icon, "overview")

    ui:show()
    News.show(ui, notes, "3.120.0")
    local shade = ui.frame.newsWindow
    local function row(title)
        for _, region in ipairs(shade.pools.note) do
            if region:IsShown() and region.title:GetText() == title then
                return region
            end
        end
    end
    equal(row("App").arrow:IsShown(), false)
    row("Aiuto"):GetScript("OnClick")()
    equal(shade:IsShown(), false)
    equal(ui.page, "groups")

    -- After many versions an area opens on a click, and closes with the window.
    notes = {}
    for index = 1, 13 do
        notes[index] = { "calendar", "new", "Nota " .. index, "A." }
    end
    News.show(ui, notes, "3.120.0")
    assert(row("Nota 3") and not row("Nota 4") and not row("App"))
    local more = shade.pools.more[1]
    equal(more.label:GetText(), addon.L.releaseMore:format(10))
    more:GetScript("OnClick")(more)
    assert(row("Nota 13") and not more:IsShown())
    News.show(ui, notes, "3.120.0")
    assert(not row("Nota 4") and more:IsShown())

    -- After a click on a note Opzioni opens the whole update again.
    ui.releaseNotes = notes
    row("Nota 1"):GetScript("OnClick")()
    equal(shade:IsShown(), false)
    ui:navigate("options")
    assert(ui.options.news:IsShown())
    ui.options.news:GetScript("OnClick")(ui.options.news)
    assert(shade:IsShown())
    equal(shade.total, 13)
    shade:Hide()

    -- What this member cannot open is not told; with nothing left, no window.
    ui.tabs.recruiting.available = false
    local hidden = { "recruiting", "new", "Nascosta", "A." }
    News.show(ui, { hidden, { "addon", "new", "Ovunque", "A." } }, "3.120.0")
    equal(shade.total, 1)
    assert(row("Ovunque") and not row("Nascosta"))
    shade:Hide()
    News.show(ui, { hidden }, "3.120.0")
    equal(shade:IsShown(), false)
    ui.releaseNotes = { hidden }
    equal(News.available(ui), nil)
end)

test("an update never opens the window: its notes wait for the player", function()
    local world = World.new()
    local player = world:player("Leader", 1)
    local core = connect(world, player, "3.65.0", "3.0.0", false)
    world:step(2)
    local displayed = 0
    local function login()
        local ui = setmetatable({
            core = core,
            page = "overview",
            show = function(self)
                displayed = displayed + 1
                self.frame = {
                    IsShown = function()
                        return self.opened
                    end,
                }
            end,
        }, addon.UI)
        ui:releaseNotices()
        return ui
    end
    local ui = login()
    assert(ui.releaseNotes)
    equal(displayed, 0)
    equal(ui.page, "overview")
    -- Not opened in that session: still waiting at the next login.
    ui = login()
    assert(ui.releaseNotes)
    local shownNotes
    local news = addon.ReleaseNews
    addon.ReleaseNews = {
        showUpdate = function(_, lines)
            shownNotes = lines
        end,
    }
    -- A window that could not open keeps the notes for the next time.
    ui:toggle()
    equal(displayed, 1)
    equal(shownNotes, nil)
    equal(core.settings.lastOperationalVersion, nil)
    -- Opened: Home, whatever page was left behind, with the notes on top.
    ui.page, ui.opened = "groups", true
    ui.frame = nil
    ui:toggle()
    equal(ui.page, "overview")
    equal(shownNotes, ui.releaseNotes)
    equal(core.settings.lastOperationalVersion, "3.65.0")
    -- Once only: the next opening stays on the page the player left.
    ui.page, ui.frame, shownNotes = "groups", nil, nil
    ui:toggle()
    equal(ui.page, "groups")
    equal(shownNotes, nil)
    addon.ReleaseNews = news
    equal(login().releaseNotes, nil)
    core.settings.lastOperationalVersion = nil
    core.settings.hideReleaseNotes = true
    equal(login().releaseNotes, nil)
    equal(core.settings.lastOperationalVersion, "3.65.0")
    equal(displayed, 3)
end)

test("only the administrator sends release presence, once and again for an older member", function()
    local world = World.new()
    local master = world:player("Leader", 1)
    local muzio = world:administrator(world:player("Muzio Visconti", 6))
    local older = world:player("Older", 6)
    connect(world, master, "2.40.0", "2.0.0", false)
    connect(world, muzio, "2.40.0", "2.0.0", false)
    world:step(600)
    local function presences(from)
        return world:count(from, function(packet)
            return packet.prefix == Release.prefix
        end)
    end
    equal(presences(-1), 1)
    for _, packet in ipairs(world.traffic) do
        assert(packet.prefix ~= Release.prefix or packet.from == muzio)
    end
    local mark = world.now
    local tester = connect(world, older, "2.39.0", "2.0.0", false)
    world:step(60)
    equal(presences(mark), 1)
    equal(tester.release.latest.text, "2.40.0")
    mark = world.now
    world:step(600)
    equal(presences(mark), 0)
    -- An unknown presence format is ignored.
    muzio.core:receive(Release.prefix, "V1|P|2.39.0|2.0.0", "GUILD", older.name)
    world:step(60)
    equal(presences(mark), 0)
end)

test("an administrator who leads the guild sends a single presence", function()
    local world = World.new()
    local muzio = world:administrator(world:player("Muzio Visconti", 1))
    connect(world, muzio, "2.40.0", "2.0.0", false)
    world:step(60)
    local kinds = {}
    for _, packet in ipairs(world.traffic) do
        if packet.prefix == Release.prefix then
            kinds[#kinds + 1] = packet.message:sub(1, 2)
        end
    end
    equal(table.concat(kinds, ","), "V2")
end)

test("a new version of the administrator reaches who already knows its record", function()
    local world = World.new()
    local muzio = world:administrator(world:player("Muzio Visconti", 3))
    local member = world:player("Member", 6)
    local admin = connect(world, muzio, "2.40.0", "2.0.0", false)
    local tester = connect(world, member, "2.40.0", "2.0.0", false)
    world:step(60)
    local revision = tester.release.record.revision
    equal(tester.release.latest.text, "2.40.0")
    muzio.core = nil
    admin = connect(world, muzio, "2.41.0", "2.0.0", false, admin.db)
    world:step(60)
    equal(tester.release.latest.text, "2.41.0")
    equal(tester.release.record.revision, revision)
    -- It is still known after a new login.
    tester = connect(world, member, "2.40.0", "2.0.0", false, tester.db)
    world:step(1)
    equal(tester.release.latest.text, "2.41.0")
    -- The minimum chosen after a new installation of the administrator holds too.
    for _, floor in ipairs({ "2.38.0", "2.39.0" }) do
        equal(admin.release:setFloor(floor), "releaseFloorSaved")
        world:step(30)
    end
    equal(tester.release.required.text, "2.39.0")
    muzio.core = nil
    admin = connect(world, muzio, "2.41.0", "2.0.0", false)
    world:step(60)
    equal(admin.release:setFloor("2.37.0"), "releaseFloorSaved")
    world:step(30)
    equal(tester.release.required.text, "2.37.0")
end)
