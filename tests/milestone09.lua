local addon, World, equal, test = ...

test("announcements enforce authority, converge after edit and moderation, and do not replay", function()
    local world = World.new()
    local owner, officer, newcomer =
        world:player("Owner", 1), world:player("Officer", 3), world:player("Newcomer", 6)
    local a, b, c = world:connect(owner), world:connect(officer), world:connect(newcomer)
    world:step(4)
    equal(c.announcements:save("Unauthorized", 24), "announcementDenied")
    equal(a.announcements:save("Fixture | % prima versione", 24), "announcementSaved")
    world:step(8)
    local at = c.platform:serverTime()
    local rows = c.announcements:list(at)
    equal(#rows, 1)
    equal(rows[1].text, "Fixture | % prima versione")
    local initial = a.announcements:list(at)[1]
    equal(a.announcements:save("Aggiornato", nil, initial), "announcementSaved")
    equal(a.announcements:save("Conflitto", nil, initial), "announcementConflict")
    world:step(8)
    local own = a.announcements:list(a.platform:serverTime())[1]
    local selected = b.announcements:list(b.platform:serverTime())[1]
    equal(selected.text, "Aggiornato")
    equal(b.announcements:save("Edit of another author", nil, selected), "announcementDenied")
    equal(b.announcements:save("", nil, selected, true), "announcementRemoved")
    world:step(8)
    equal(#c.announcements:list(c.platform:serverTime()), 0)
    equal(c.announcements:acceptSnapshot(own, owner.guid, c.platform:serverTime()), false)
    local key = own.owner .. ":" .. own.id
    equal(c.announcements:data()[key].actor, officer.guid)
    local notices = addon.Notifications.list(c.settings, c.character, c.platform:serverTime())
    for _, row in ipairs(notices) do
        if row.key == "noticeAnnouncement" then
            equal(addon.Notifications.visible(c, row), false)
        end
    end
end)

test(
    "manual dashboard layout persists visibility and pinning, while automatic mode prioritizes compatible orders",
    function()
        local Dashboard = addon.Dashboard
        local layout = {
            manual = true,
            order = { "online", "calendar", "orders", "online" },
            pinned = { calendar = true },
            hidden = { orders = true },
        }
        local shown = Dashboard.rank(layout, { orders = 5 }, 1800000000)
        equal(shown[1], "calendar")
        equal(shown[2], "online")
        for _, row in ipairs(shown) do
            assert(row ~= "orders")
        end
        layout.manual = false
        equal(Dashboard.rank(layout, { orders = 1 }, 1800000000)[1], "orders")
        local service = setmetatable({ core = { settings = {}, character = "Player-1-A" } }, Dashboard)
        local shared, root = service:layout()
        shared.manual = true
        root.perCharacter = true
        local individual = service:layout()
        equal(individual.manual, nil)
        individual.manual = true
        service.core.character = "Player-1-B"
        equal(service:layout().manual, nil)
        root.perCharacter = false
        equal(service:layout(), shared)
    end
)

test("notification category overrides keep private read state and outbound policy separate", function()
    local N = addon.Notifications
    local me, other, at = "Player-1-A", "Player-1-B", 1800000000
    local settings = { noticeMode = "popup", noticePreferences = { orders = "off", calendar = "center" } }
    equal(N.add(settings, me, "noticeOrder", at), false)
    equal(
        N.add(settings, me, "noticeCalendarDay", at, "Fixture", "test", "calendar", "entry", "guild-a"),
        false
    )
    equal(#N.list(settings, me, at), 1)
    equal(#N.list(settings, other, at), 0)
    local notice = N.list(settings, me, at)[1]
    notice.read = true
    equal(N.list(settings, me, at)[1].read, true)
    equal(notice.entity, "entry")
end)

test(
    "finalizations are stable across replays and keep personal transactions local to participants",
    function()
        local core = { guild = {}, character = "Player-1-A" }
        local row = {
            owner = core.character,
            assignee = "Player-1-B",
            id = "0123456789abcdef",
            changed = 1800000001,
            status = "completed",
            target = "Player-1-B",
        }
        addon.Finalizations.order(core, row)
        addon.Finalizations.order(core, row)
        equal(core.guild.finalizations, nil)
        local ledger = core.guild.privateFinalizations[core.character]
        local id = next(ledger)
        assert(id)
        equal(next(ledger, id), nil)
        equal(ledger[id].subject, row.assignee)
        core.character = "Player-1-C"
        addon.Finalizations.order(core, row)
        equal(core.guild.privateFinalizations[core.character], nil)
        local result = {
            owner = core.character,
            id = "competition-test",
            hidden = false,
            at = row.changed,
            participants = {
                [row.assignee] = { attended = true, won = true },
                [row.owner] = { attended = false },
            },
        }
        addon.Finalizations.competition(core, result)
        equal(core.guild.finalizations["competitionWin/competition-test/Player-1-B"].subject, row.assignee)
        equal(core.guild.finalizations["competitionAttendance/competition-test/Player-1-A"], nil)
    end
)

test("announcements recover from their author on demand and expire with their notification", function()
    local world = World.new()
    local a = world:connect(world:player("Publisher", 1))
    world:step(4)
    equal(a.announcements:save("Short notice", 1), "announcementSaved")
    world:step(4)
    local b = world:connect(world:player("Late joiner", 6))
    a:rosterChanged()
    world:step(4)
    local at = b.platform:serverTime()
    equal(#b.announcements:list(at), 0)
    b.announcements:touch()
    world:step(8)
    at = b.platform:serverTime()
    local row = assert(b.announcements:list(at)[1])
    equal(row.text, "Short notice")
    equal(#b.announcements:list(row.expires), 0)
end)

test("dashboard counts a 100-member recipe board in bounded roster slices", function()
    local at = 1800000000
    local roster, rows, reads = {}, {}, 0
    for index = 1, 100 do
        roster[index] = { guid = "Player-1-" .. index }
    end
    for index = 1, 128 do
        rows[index] = { state = "open", expires = at + 3600 }
    end
    local dashboard = setmetatable({
        core = {
            roster = { namedMembers = roster },
            recipes = {
                rows = function()
                    reads = reads + 1
                    return rows
                end,
            },
        },
    }, addon.Dashboard)
    for index = 1, 20 do
        dashboard:scanRecipes(at)
        equal(reads, index * 5)
    end
    equal(dashboard.recipeCount, 12800)
    dashboard:scanRecipes(at + 1)
    equal(reads, 100)
end)
