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
        local values = { orders = 5, online = 2, calendar = 1 }
        local shown = Dashboard.rank(layout, values, 1800000000)
        equal(shown[1], "calendar")
        equal(shown[2], "online")
        for _, row in ipairs(shown) do
            assert(row ~= "orders")
        end
        equal(#Dashboard.visibleCards(shown, layout, values), 2)
        layout.manual = false
        layout.visibility = { orders = "activity", help = "always", online = "hidden" }
        local order = Dashboard.rank(layout, values, 1800000000)
        shown = Dashboard.visibleCards(order, layout, values)
        equal(shown[1], "orders")
        equal(shown[2], "calendar")
        equal(shown[3], "help")
        equal(#shown, 3)
        values.calendar, values.recipes = 0, 2
        shown = Dashboard.visibleCards(order, layout, values)
        equal(shown[1], "orders")
        equal(shown[2], "recipes")
        equal(shown[3], "help")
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

test("the inbox reconstructs dated updates delivered after an authorized character reconnects", function()
    local world = World.new()
    local author, reader = world:player("Publisher", 1), world:player("Returning member", 6)
    local a, b = world:connect(author), world:connect(reader)
    world:step(7)
    local first = b.platform:serverTime()
    addon.NoticeSession.checkpoint(b, first, true)
    local saved = b.db
    reader.core = nil
    world.now = world.now + 180
    equal(a.announcements:save("Published during absence", 2), "announcementSaved")
    world:step(5)
    b = world:connect(reader, saved)
    local toast = 0
    b.toast = function()
        toast = toast + 1
    end
    world:step(5)
    b.announcements:touch()
    world:step(8)
    local notices = addon.Notifications.list(b.settings, b.character, b.platform:serverTime())
    equal(#notices, 1)
    equal(notices[1].key, "noticeAnnouncement")
    equal(notices[1].offline, true)
    assert(notices[1].occurredAt > first and notices[1].occurredAt < b.noticeSession.entered)
    equal(toast, 0)
    equal(a.announcements:save("Published while connected", 2), "announcementSaved")
    world:step(7)
    notices = addon.Notifications.list(b.settings, b.character, b.platform:serverTime())
    equal(#notices, 2)
    equal(notices[2].offline, nil)
    equal(toast, 1)
    notices[1].read = true
    local second = world:connect(reader, b.db)
    world:step(3)
    equal(second.noticeSession.last, nil)
    equal(addon.Notifications.list(second.settings, reader.guid, second.platform:serverTime())[1].read, true)
end)

test("archived finalizations backfill after reload and isolate personal and hidden sources", function()
    local world = World.new()
    local player, artisan, alt =
        world:player("Original", 1), world:player("Artisan", 4), world:player("Alt", 6)
    local a = world:connect(player)
    world:step(4)
    local at = a.platform:serverTime() - 2
    local db, guild, me = a.db, a.guild, a.character
    local public = me .. "/1234567890abcdef"
    local personal = me .. "/abcdef1234567890"
    local other = me .. "/1234567890ababab"
    local function closed(state)
        return { owner = me, artisan = artisan.guid, at = at, state = state }
    end
    guild.crafting = {
        shared = {},
        personal = {},
        artisans = {},
        closed = { [public] = closed("completed"), [other] = closed("cancelled") },
        closedPersonal = { [me] = { [personal] = closed("completed") } },
    }
    local function result(id, hidden)
        return {
            id = id,
            owner = me,
            hidden = hidden,
            at = at,
            participants = { [artisan.guid] = { attended = true, won = true } },
        }
    end
    local privateCompetition = me .. ":1234567890abcdef"
    local publicCompetition = me .. ":abcdef1234567890"
    guild.competitionResults = {
        [privateCompetition] = result(privateCompetition, true),
        [publicCompetition] = result(publicCompetition, false),
    }
    guild.finalizationBackfill = nil
    a = world:connect(player, db)
    world:step(5)
    local function id(kind, entity)
        return kind .. "/" .. entity .. "/" .. artisan.guid
    end
    local ledger, private = a.guild.finalizations, a.guild.privateFinalizations[me]
    assert(ledger[id("orderCompleted", public)] and ledger[id("competitionWin", publicCompetition)])
    equal(ledger[id("orderCompleted", other)], nil)
    equal(ledger[id("competitionWin", privateCompetition)], nil)
    assert(private[id("orderCompleted", personal)] and private[id("competitionWin", privateCompetition)])
    equal(a.guild.finalizationBackfill[me], 1)
    local b = world:connect(alt, db)
    world:step(5)
    equal(b.guild.privateFinalizations[b.character], nil)
    equal(b.guild.finalizations[id("orderCompleted", personal)], nil)
    equal(b.guild.finalizationBackfill[b.character], 1)
end)

test(
    "public copies reach a third client while the author is offline and remain outside ordinary stores",
    function()
        local world = World.new()
        local author = world:player("Origin", 1)
        local intermediary = world:player("Cache", 3)
        local reader = world:player("Reader", 6)
        local a, b = world:connect(author), world:connect(intermediary)
        world:step(15)
        local text = ("à"):rep(85)
        equal(a.announcements:save(text, 24), "announcementSaved")
        world:step(12)
        local at = b.platform:serverTime()
        local direct = assert(b.announcements:list(at)[1])
        author.core, author.presence = nil, 3
        local c = world:connect(reader)
        b:rosterChanged()
        world:step(40)
        assert(c.sync.peers[b.character] and b.sync.peers[c.character])
        local prefix = addon.PublicRelay.prefix
        local lost, fragments = false, 0
        world.drop = function(packet)
            if packet.prefix == prefix and packet.message:match("^S|") then
                fragments = fragments + 1
                assert(
                    packet.from == intermediary
                        and packet.target == reader.name
                        and #packet.message <= addon.Wire.maxBytes
                )
                if not lost then
                    lost = true
                    return true
                end
            end
            return false
        end
        equal(c.publicRelay:query("A"), "relayWaiting")
        world:step(45)
        at = c.platform:serverTime()
        local copy = assert(c.publicRelay:list("A", at)[1])
        equal(copy.label, text)
        equal(copy.observedAt, direct.changed)
        equal(copy.owner, author.guid)
        equal(copy.relay, intermediary.guid)
        assert(not c.announcements:data())
        equal(c.guild.finalizations, nil)
        assert(lost and fragments >= 4)
        assert(c.publicRelay.status == "relayReceived")
        world.drop = function(packet)
            return packet.prefix == addon.Announcements.prefix and packet.from == intermediary
        end
        equal(b.announcements:save("", nil, direct, true), "announcementRemoved")
        world:step(3)
        equal(c.publicRelay:query("A"), "relayWaiting")
        world:step(12)
        equal(#c.publicRelay:list("A", c.platform:serverTime()), 0)
        assert(not c.announcements:data())
        c.publicRelay:store({ kind = "A", peer = b.character, received = 0 }, addon.RelayRecords.pack(copy))
        equal(#c.publicRelay:list("A", c.platform:serverTime()), 0)
    end
)

test("relay selection excludes personal orders and hidden competition results", function()
    local source, reader, at = "Player-1-A", "Player-1-B", 1800000000
    local id = "0123456789abcdef"
    local function order(target)
        return {
            owner = source,
            id = id,
            revision = 1,
            changed = at,
            expires = at + 600,
            created = at,
            status = "open",
            item = 50,
            quantity = 1,
            target = target,
            sent = 0,
            received = 0,
        }
    end
    local core = {
        roster = { leader = source, members = { [source] = { presence = "memberStatusOffline" } } },
        policy = {},
        guild = {
            crafting = {
                shared = { public = order(), invalidShared = order(reader) },
                personal = { [reader] = { secret = order(reader) } },
            },
            competitionResults = {
                [source .. ":" .. id] = { owner = source, title = "Hidden", hidden = true, at = at },
                [source .. ":ffffffffffffffff"] = {
                    owner = source,
                    title = "Public",
                    hidden = false,
                    at = at,
                },
            },
        },
    }
    local function collect(kind)
        local rows = {}
        local worker = coroutine.create(function()
            addon.RelayRecords.visit(core, kind, at, function(row)
                rows[#rows + 1] = row
            end, 1)
        end)
        while coroutine.status(worker) ~= "dead" do
            assert(coroutine.resume(worker))
        end
        return rows
    end
    local orders = collect("O")
    equal(#orders, 1)
    equal(orders[1].label, "50:1")
    local results = collect("F")
    equal(#results, 1)
    equal(results[1].label, "Public")
end)

test("late moderation preserves the help event and records a stable reversal", function()
    local owner, officer = "Player-1-A", "Player-1-B"
    local entity = owner .. ":1234567890abcdef"
    local first, second = { guild = {}, character = owner }, { guild = {}, character = officer }
    local source = {
        current = { owner = owner, id = "1234567890abcdef", changed = 1800000001, kind = "help", state = "F" },
    }
    addon.Finalizations.help(first, source)
    source.moderated = { actor = officer, at = 1800000000 }
    addon.Finalizations.help(first, source)
    addon.Finalizations.help(second, source)
    local id = "helpVoided/" .. entity .. "/" .. owner
    local original = "helpConfirmed/" .. entity .. "/" .. owner
    local confirmed, reversed = first.guild.finalizations[original], first.guild.finalizations[id]
    equal(confirmed.at, reversed.at)
    equal(reversed.supersedes, original)
    equal(second.guild.finalizations[id].supersedes, original)
end)

test(
    "relay previews allow newer recipe wishes to reopen and preserve terminal announcement withdrawals",
    function()
        local world = World.new()
        local owner = world:player("Origin", 1)
        local peer = world:player("Relay", 6)
        local c = world:connect(world:player("Receiver", 6))
        owner.presence = 3
        c:rosterChanged()
        world:step(4)
        local at = c.platform:serverTime()
        local function stage(kind, id, revision, time, active, label)
            local payload = addon.RelayRecords.pack({
                owner = owner.guid,
                id = id,
                revision = revision,
                observedAt = time,
                expires = at + 100,
                active = active,
                label = label,
            })
            c.publicRelay:store({ kind = kind, peer = peer.guid, received = 0 }, payload)
        end
        stage("R", "W:37", 1, at - 2, true, "81:1")
        stage("R", "W:37", 2, at - 1, false, "")
        equal(#c.publicRelay:list("R", at), 0)
        stage("R", "W:37", 3, at, true, "81:1")
        equal(#c.publicRelay:list("R", at), 1)
        stage("A", "1234567890abcdef", 2, at - 1, true, "Edited")
        stage("A", "1234567890abcdef", 1, at - 2, false, "")
        stage("A", "1234567890abcdef", 2, at - 1, true, "Edited")
        equal(#c.publicRelay:list("A", at), 0)
    end
)

test("a demoted author can still withdraw their own announcement", function()
    local world = World.new()
    local leader, officer = world:player("Leader", 1), world:player("Officer", 3)
    local a, b = world:connect(leader), world:connect(officer)
    world:step(4)
    equal(b.announcements:save("Ritrovo stasera", 24), "announcementSaved")
    world:step(8)
    equal(#a.announcements:list(a.platform:serverTime()), 1)
    officer.order = 5
    a:rosterChanged(true)
    b:rosterChanged(true)
    world:step(12)
    local own = b.announcements:list(b.platform:serverTime())[1]
    equal(b.announcements:save("Modifica", nil, own), "announcementDenied")
    equal(b.announcements:save("", nil, own, true), "announcementRemoved")
    world:step(8)
    equal(#a.announcements:list(a.platform:serverTime()), 0)
end)

test(
    "automatic overview weights follow the specification and artisans always see available orders",
    function()
        local Dashboard = addon.Dashboard
        local weights = Dashboard.weights
        equal(weights.action, 0.30)
        equal(weights.frequency, 0.25)
        equal(weights.recent, 0.20)
        equal(weights.relevance, 0.15)
        equal(weights.urgency, 0.10)
        local values = { orders = 0, online = 2 }
        local layout = {}
        local order = Dashboard.rank(layout, values, 1800000000)
        local function shows(rows)
            for _, id in ipairs(rows) do
                if id == "orders" then
                    return true
                end
            end
            return false
        end
        equal(shows(Dashboard.visibleCards(order, layout, values, false)), false)
        equal(shows(Dashboard.visibleCards(order, layout, values, true)), true)
        layout.visibility = { orders = "activity" }
        equal(shows(Dashboard.visibleCards(order, layout, values, true)), false)
        layout.visibility = nil
        layout.manual = true
        equal(shows(Dashboard.visibleCards(order, layout, values, true)), false)
        layout.manual, layout.hidden = nil, { orders = true }
        equal(
            shows(Dashboard.visibleCards(Dashboard.rank(layout, values, 1800000000), layout, values, true)),
            false
        )
    end
)
