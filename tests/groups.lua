-- The searches for companions: what each kind asks, how they travel, who may close them
-- and whom they are told to.
local addon, World, equal, test = ...
local Model, Codec = addon.SignalModel, addon.SignalWire
local groups = assert(loadfile("tests/groups_world.lua"))(addon, equal)
local player, publish, noticeCount, boardEntry =
    groups.player, groups.publish, groups.noticeCount, groups.boardEntry

test(
    "questing only advertises after opt-in and matches shared quests, same-zone questing or similar level",
    function()
        local world = World.new()
        local a, author = player(world, "Author", 1, 21, 10, { 8, 3 })
        local same = player(world, "Same", 6, 40, 20, { 3 })
        local nearby = player(world, "Nearby", 6, 20, 10, { 11 }, 11)
        local idle = player(world, "Idle", 6, 24, 10, {})
        local other = player(world, "Other", 6, 40, 20, { 11 }, 11)
        world:step(4)
        -- Shared quest notices start disabled; only opted-in members record them.
        addon.Notifications.preferences(same.settings, true).quests = "center"
        addon.Notifications.preferences(other.settings, true).quests = "popup"
        equal(#a.groups:list(nil, a.platform:serverTime()), 0)
        local key = publish(a, { kind = "questing" })
        world:step(22)
        equal(boardEntry(same, key).reason, "signalSharedQuest")
        equal(boardEntry(nearby, key).reason, "signalSharedZone")
        equal(boardEntry(idle, key).reason, "signalSimilarLevel")
        equal(boardEntry(idle, key).dashboard, true)
        equal(boardEntry(other, key).dashboard, false)
        equal(noticeCount(a, "noticeSignalQuesting"), 0)
        equal(noticeCount(same, "noticeSignalQuesting"), 1)
        equal(noticeCount(nearby, "noticeSignalQuesting"), 0)
        equal(noticeCount(idle, "noticeSignalQuesting"), 0)
        equal(noticeCount(other, "noticeSignalQuesting"), 0)
        equal(#a.groups:get(key).questNames, 0)
        author.zone, author.quests = 20, { 11 }
        world:step(42)
        equal(boardEntry(other, key).row.zone, 20)
        equal(noticeCount(other, "noticeSignalQuesting"), 1)
        equal(noticeCount(nearby, "noticeSignalQuesting"), 0)
        equal(a.groups:withdraw(key), "signalWithdrawn")
        world:step(6)
        equal(other.groups:get(key), nil)
    end
)

test("help uses the quest requirement and carries the quest name to members without the quest", function()
    local world = World.new()
    local a, author = player(world, "Author", 1, 20, 10, { 81 })
    local b = player(world, "Helper", 6, 14)
    local c = player(world, "Too low", 6, 9)
    author.questLevels = { [81] = 18 }
    a.platform.api.LibQuestieDB = {
        Quest = {
            requiredLevel = function(id)
                return id == 81 and 10
            end,
        },
    }
    world:step(4)
    equal(a.groups:publish({ kind = "help", quests = { 7 } }), "signalSelectHelpQuest")
    local key = publish(a, { kind = "help", minimum = 1, quests = { 81 } })
    world:step(7)
    equal(b.groups:label(b.groups:get(key)), "Missione 81")
    equal(b.groups:get(key).minimum, 10)
    equal(noticeCount(b, "noticeSignalHelp"), 1)
    equal(noticeCount(c, "noticeSignalHelp"), 0)
    equal(boardEntry(c, key).dashboard, false)
    a.groups:questTurnedIn(80)
    assert(a.groups:get(key))
    a.groups:questTurnedIn(81)
    world:step(5)
    equal(b.groups:get(key), nil)
end)

test("help falls back to quest difficulty and keeps unreadable requirements on the board", function()
    local world = World.new()
    local a, author = player(world, "Author", 1, 20, 10, { 82, 83 })
    local b = player(world, "Helper", 6, 20)
    local c = player(world, "Too low", 6, 19)
    author.questLevels = { [82] = 22 }
    world:step(4)
    local known = publish(a, { kind = "help", quests = { 82 } })
    local unknown = publish(a, { kind = "help", quests = { 83 } })
    world:step(15)
    equal(b.groups:get(known).minimum, 20)
    equal(b.groups:get(unknown).minimum, 0)
    equal(boardEntry(c, unknown).dashboard, true)
    equal(noticeCount(b, "noticeSignalHelp"), 1)
    equal(noticeCount(c, "noticeSignalHelp"), 0)
end)

test("dungeon goals, offered roles and optional schedules travel without booking state", function()
    local world = World.new()
    local a = player(world, "Author", 1, 20, 10, { 8, 3 })
    local b = player(world, "Nearby", 6, 24)
    local high = player(world, "High", 6, 37)
    local low = player(world, "Low", 6, 11)
    local entry = player(world, "Entry", 6, 13)
    world:step(5)
    local start = a.platform:serverTime() + 6 * 3600
    local input = {
        kind = "dungeon",
        activity = 81,
        start = start,
        quests = { 8, 3 },
        xp = true,
        loot = true,
        roles = 5,
    }
    local key = publish(a, input)
    world:step(18)
    local offer = b.groups:get(key)
    equal(offer.minimum, 12)
    equal(offer.xp, true)
    equal(offer.loot, true)
    equal(offer.roles, 5)
    equal(Model.hasRole(offer.roles, 1), true)
    equal(Model.hasRole(offer.roles, 2), false)
    equal(offer.quests[1], 3)
    equal(offer.questNames[2], "Missione 8")
    equal(offer.start, start)
    equal(
        b.groups:timing(offer, b.platform:serverTime()),
        addon.L.signalScheduled:format(addon.CalendarWords.shortMoment(start, b.platform:serverTime()))
    )
    equal(noticeCount(b, "noticeSignalDungeon"), 1)
    equal(noticeCount(high, "noticeSignalDungeon"), 0)
    equal(noticeCount(entry, "noticeSignalDungeon"), 0)
    equal(boardEntry(high, key).reason, "signalXpMismatch")
    equal(boardEntry(high, key).dashboard, true)
    equal(boardEntry(entry, key).dashboard, true)
    equal(boardEntry(low, key).dashboard, false)
    equal(low.groups:setInterest(key, true), "signalUnavailable")
    equal(b.groups:setInterest(key, true), "signalInterestAdded")
    world:step(7)
    local names = a.groups:interestRoster(key)
    equal(#names, 1)
    equal(names[1], world.players[2].name)
    equal(b.groups:setInterest(key, false), "signalInterestRemoved")
    world:step(7)
    equal(#a.groups:interestRoster(key), 0)
    equal(a.groups:acceptInterest(key, 1, true, b.character), false)
    equal(a.groups.apply, nil)
    equal(a.groups.invite, nil)
    equal(Model.active(offer, start + 7199), true)
    equal(Model.active(offer, start + 7200), false)
end)

test("Forever specific and generic PvP brackets handle edge levels and no open world PvP", function()
    local pvp = Model.pvp
    equal(Model.category({ kind = "pvp", activity = pvp.alterac }), "battleground")
    equal(pvp.world, nil)
    equal(Model.bracket(pvp.warsong, 9), nil)
    equal(Model.bracket(pvp.arathi, 19), nil)
    equal(Model.bracket(pvp.darkspear, 29), nil)
    equal(Model.bracket(pvp.alterac, 50), nil)
    local low, high = Model.bracket(pvp.alterac, 60)
    equal(low, 51)
    equal(high, 60)
    low, high = Model.bracket(pvp.battleground, 60)
    equal(low, 60)
    equal(high, 60)
    low, high = Model.bracket(pvp.warsong, 49)
    equal(low, 40)
    equal(high, 49)
    local generic = { activity = pvp.battleground, level = 55, low = 50, high = 59 }
    local matching, exception = Model.pvpCompatible(generic, 60)
    equal(matching, true)
    equal(exception, true)
    equal(Model.pvpCompatible(generic, 49), false)

    local world = World.new()
    local a = player(world, "Author", 1, 55)
    local compatible = player(world, "Compatible", 6, 60)
    local wrong, viewer = player(world, "Wrong", 6, 49)
    local _, fixtureAlt = player(world, "Alt", 6, 55)
    local lowbie = player(world, "Lowbie", 6, 6)
    world:step(6)
    wrong.roster.members[fixtureAlt.guid].level = 55
    wrong.guild.characterLinks = { main = viewer.guid, alts = { [fixtureAlt.guid] = true } }
    wrong.profiles.characterLink = function()
        return "main", wrong.roster.members[viewer.guid]
    end
    wrong.profiles.localProfile = function()
        return {}
    end
    local key = publish(a, { kind = "pvp", activity = pvp.alterac })
    world:step(18)
    equal(noticeCount(compatible, "noticeSignalBattleground"), 1)
    equal(noticeCount(wrong, "noticeSignalBattleground"), 0)
    equal(boardEntry(wrong, key).reason, "signalPvpMismatch")
    wrong.roster.members[fixtureAlt.guid].level = 55
    equal(#wrong.groups:altNames(boardEntry(wrong, key).row), 1)
    equal(boardEntry(lowbie, key).dashboard, false)
    -- Open world PvP is gone: not published, and refused from older versions.
    equal(a.groups:publish({ kind = "pvp", activity = 6 }), "signalSelectActivity")
    local old = {}
    for field, value in pairs(a.groups:get(key)) do
        old[field] = value
    end
    old.id, old.activity, old.zone = ("c"):rep(16), 6, 10
    old.minimum, old.low, old.high = 0, 0, 0
    equal(Model.valid(old, a.platform:serverTime()), false)
    equal(lowbie.groups:acceptSnapshot(old, a.character, a.platform:serverTime()), false)
end)

test("signals recover in an author whisper, reject impersonation and keep withdrawal tombstones", function()
    local world = World.new()
    local a, author = player(world, "Author", 1, 37)
    local b, other = player(world, "Other", 6, 31)
    world:step(5)
    local key = publish(a, { kind = "pvp", activity = Model.pvp.arathi })
    local original = a.groups:get(key)
    local at = b.platform:serverTime()
    equal(b.groups:acceptSnapshot(original, other.guid, at), false)
    world:step(6)
    local c = player(world, "Late", 6, 35)
    a:rosterChanged()
    b:rosterChanged()
    world:step(20)
    assert(c.groups:get(key))
    equal(a.groups:withdraw(key), "signalWithdrawn")
    world:step(6)
    equal(c.groups:get(key), nil)
    equal(c.groups:acceptSnapshot(original, author.guid, c.platform:serverTime()), false)
end)

test("the administrator, Signore and Vicario can withdraw any signal with traced moderation", function()
    local world = World.new()
    local a = player(world, "Author", 5, 37)
    local o, officer = player(world, "Officer", 3, 40)
    local d, deputy = player(world, "Deputy", 2, 40)
    local m, muzio = player(world, "Muzio Visconti", 6, 40)
    player(world, "Leader", 1, 60)
    world:administrator(muzio)
    world:step(6)
    local first = publish(a, { kind = "pvp", activity = Model.pvp.arathi })
    world:step(6)
    assert(o.groups:get(first) and d.groups:get(first) and m.groups:get(first))
    equal(o.groups:canModerate(officer.guid), false)
    equal(d.groups:canModerate(deputy.guid), true)
    equal(m.groups:canModerate(muzio.guid), true)
    equal(o.groups:moderate(first), "signalUnavailable")
    -- A forged moderation from a Capitano is refused by receivers.
    local row = a.groups:get(first)
    local forged = Codec.moderation(row.owner, row.id, o.platform:serverTime())
    equal(
        d.groups:acceptModeration(first, o.platform:serverTime(), officer.guid, d.platform:serverTime()),
        false
    )
    equal(Codec.decodeModeration(forged), first)
    equal(d.groups:moderate(first), "signalModerated")
    world:step(6)
    for _, core in ipairs({ a, o, d, m }) do
        equal(core.groups:get(first), nil)
        local stored = core.groups:data()[first]
        equal(stored.closed, true)
    end
    equal(o.groups:data()[first].moderator, deputy.guid)
    assert(o.groups:data()[first].moderatedAt)
    -- The author cannot reopen it, and the administrator moderates too.
    local second = publish(a, { kind = "pvp", activity = Model.pvp.arathi })
    world:step(6)
    equal(m.groups:moderate(second), "signalModerated")
    world:step(6)
    equal(a.groups:get(second), nil)
    equal(a.groups:data()[second].moderator, muzio.guid)
    -- A late client learns the closure from the author's republished snapshot
    -- and the moderation from the moderator's recovery.
    local late = player(world, "Late", 6, 35)
    for _, core in ipairs({ a, o, d, m }) do
        core:rosterChanged()
    end
    world:step(20)
    equal(late.groups:get(first), nil)
    equal(late.groups:get(second), nil)
    equal(late.groups:data()[second].moderator, muzio.guid)
end)

test("signal packets validate role flags, brackets, intent fields and display text", function()
    local at = 1800000000
    local row = {
        owner = "Player-100-00000001",
        id = "0123456789abcdef",
        revision = 1,
        kind = "dungeon",
        level = 30,
        created = at,
        changed = at,
        start = 0,
        activity = 149,
        activityName = "Spedizione",
        zone = 0,
        minimum = 10,
        low = 15,
        high = 25,
        xp = false,
        loot = false,
        closed = false,
        roles = 5,
        quests = { 123 },
        questNames = { "Città di prova % |" },
    }
    local function frames(value)
        local body = {}
        for _, packet in ipairs(assert(Codec.fragments(value))) do
            local _, _, _, part = addon.RecordWire.fragment(packet, Codec.maxParts)
            body[#body + 1] = part
        end
        return Codec.unpack(table.concat(body), at)
    end
    local decoded = assert(frames(row))
    equal(decoded.questNames[1], row.questNames[1])
    equal(decoded.roles, 5)
    row.roles = 8
    equal(frames(row), nil)
    row.roles, row.start = 7, at - 1
    equal(frames(row), nil)
    row.start, row.quests = 0, { 123, 123 }
    equal(frames(row), nil)
    row.quests, row.questNames = { 123 }, {}
    equal(frames(row), nil)
    row.kind, row.activity, row.roles, row.activityName = "pvp", Model.pvp.alterac, 0, ""
    row.quests, row.questNames, row.minimum, row.low, row.high = {}, {}, 30, 30, 39
    equal(frames(row), nil)
end)

test("a late client can see a scheduled signal relayed from one peer while its author is offline", function()
    local world = World.new()
    local a, author = player(world, "Author", 1, 35)
    local b = player(world, "Peer", 6, 34)
    local c, late = player(world, "Late", 6, 39)
    late.core, late.presence = nil, 3
    world:step(25)
    local start = a.platform:serverTime() + 7200
    local key = publish(a, { kind = "pvp", activity = Model.pvp.arathi, start = start })
    world:step(15)
    assert(b.groups:get(key))
    author.core, author.presence = nil, 3
    late.core, late.presence = c, 1
    b:rosterChanged()
    c:rosterChanged()
    world:step(65)
    local recovered = assert(c.groups:get(key))
    equal(recovered.copy, b.character)
    equal(recovered.start, start)
    equal(noticeCount(c, "noticeSignalBattleground"), 0)
    equal(c.groups:data() and c.groups:data()[key], nil)
    author.presence = 1
    c:rosterChanged()
    world:step(2)
    assert(c.groups:acceptSnapshot(a.groups:get(key), author.guid, c.platform:serverTime(), "WHISPER"))
    equal(c.groups:get(key).copy, nil)
end)

test("members who log in together ask different members for the planned signals", function()
    local world, players = World.new(), {}
    for index = 1, 18 do
        local fixture = world:player("Member" .. string.char(64 + index), index == 1 and 1 or 6)
        -- Far from each other, as in the game.
        fixture.guid = ("Player-4467-%08X"):format(index * 48271 * 48271 % 2147483647)
        fixture.presence, players[index] = 3, fixture
    end
    for index = 1, 8 do
        world:connect(players[index])
        world:setPresence(players[index], 1)
    end
    world:step(60)
    local first, asked = {}, {}
    for index = 9, 18 do
        world:connect(players[index])
        world:setPresence(players[index], 1)
        world:step(1)
    end
    world:step(60)
    for _, packet in ipairs(world.traffic) do
        if packet.from.index > 8 and packet.prefix == Codec.prefix and packet.message == "K" then
            first[packet.from] = first[packet.from] or packet.target
        end
    end
    equal(addon.count(first), 10)
    for _, target in pairs(first) do
        asked[target] = true
    end
    -- Each answers one member in ten seconds: with the same one for all, nine go without.
    assert(addon.count(asked) >= 5, "only " .. addon.count(asked) .. " members are asked")
end)

test("who has many searches tells all of them to everybody who logs in", function()
    local world = World.new()
    local a = player(world, "Author", 1, 20)
    world:step(20)
    local at, keys = a.platform:serverTime(), {}
    for hour = 1, 14 do
        keys[hour] = publish(a, { kind = "dungeon", activity = 81, start = at + 3600 * hour, xp = true })
    end
    world:step(20)
    local late = {}
    for index = 1, 12 do
        late[index] = player(world, "Member" .. string.char(64 + index), 6, 20)
    end
    a:rosterChanged()
    world:step(150)
    for index, core in ipairs(late) do
        for hour, key in ipairs(keys) do
            assert(core.groups:get(key), ("member %d misses search %d"):format(index, hour))
        end
    end
end)

test("an answer to a search known only from a copy waits for its author", function()
    local world = World.new()
    local a, author = player(world, "Author", 1, 20)
    local b = player(world, "Peer", 6, 20)
    local c = player(world, "Late", 6, 20)
    world:step(6)
    local at = a.platform:serverTime()
    local key = publish(a, { kind = "dungeon", activity = 81, start = at + 7200, xp = true, roles = 1 })
    world:step(6)
    local row = a.groups:get(key)
    -- C logged in later and has the search from another member.
    local copied = {}
    for field, value in pairs(row) do
        copied[field] = value
    end
    copied.copy = b.character
    c.groups:data()[key], c.groups.copies.rows[key], c.groups.listCache = nil, copied, nil
    equal(c.groups:get(key).copy, b.character)
    equal(b.groups:setInterest(key, true, 4), "signalInterestAdded")
    world:step(6)
    equal(#c.groups:interestRoster(key), 0)
    assert(c.groups:acceptSnapshot(row, author.guid, c.platform:serverTime(), "WHISPER"))
    equal(#c.groups:interestRoster(key), 1)
    equal(c.groups:people(key)[2].roles, 4)
end)

-- Recommendations as Activities:snapshot gives them, for activity 81.
local function recommend(core, row)
    row.id, row.quests, row.preparation = 81, row.quests or {}, row.preparation or {}
    core.activities.snapshot = function()
        return not row.reading and { dungeons = { row } } or nil, row.reading == true
    end
end

local function lastNotice(core, key)
    local found
    for _, entry in
        ipairs(addon.Notifications.list(core.settings, core.character, core.platform:serverTime()))
    do
        found = entry.key == key and entry or found
    end
    return found
end

test("a dungeon search tells everybody of the level and says why it matters to who needs it", function()
    local world = World.new()
    local a = player(world, "Author", 1, 20)
    local plain = player(world, "Plain", 6, 22)
    local quests = player(world, "Quests", 6, 23)
    local loot = player(world, "Loot", 6, 24)
    local role = player(world, "Role", 6, 24)
    local low = player(world, "Low", 6, 11)
    recommend(plain, {})
    recommend(quests, {
        quests = { { id = 8, name = "Missione 8" } },
        preparation = { { id = 9, name = "Prima" }, { id = 10, name = "Catena", chain = true } },
    })
    recommend(loot, { loot = { useful = { { id = 1, kind = "gain" }, { id = 2, kind = "gain" } } } })
    -- An item only good for the other role of the class is no reason to go.
    recommend(role, { loot = { useful = { { id = 1, kind = "role", role = "Tank" } } } })
    recommend(low, { quests = { { id = 8, name = "Missione 8" } } })
    world:step(5)
    local key = publish(a, { kind = "dungeon", activity = 81, xp = true, roles = 1 })
    world:step(25)
    for _, core in ipairs({ plain, role }) do
        equal(noticeCount(core, "noticeSignalDungeon"), 1)
        equal(noticeCount(core, "noticeSignalDungeonNeeded"), 0)
    end
    for _, core in ipairs({ quests, loot }) do
        equal(noticeCount(core, "noticeSignalDungeon"), 0)
        equal(noticeCount(core, "noticeSignalDungeonNeeded"), 1)
    end
    equal(noticeCount(low, "noticeSignalDungeon") + noticeCount(low, "noticeSignalDungeonNeeded"), 0)
    local subject = lastNotice(quests, "noticeSignalDungeonNeeded").subject
    assert(subject:find(addon.L.groupNeedsQuestOne, 1, true))
    assert(subject:find(addon.L.groupNeedsPickupOne, 1, true))
    subject = lastNotice(loot, "noticeSignalDungeonNeeded").subject
    assert(subject:find(addon.L.groupNeedsItems:format(2), 1, true))
    -- Nothing about the reasons leaves the reader's client.
    equal(a.groups:get(key).needs, nil)
    -- The author hears nothing about the own search.
    equal(noticeCount(a, "noticeSignalDungeon"), 0)
    equal(a.groups:audience(a.groups:get(key)), 4)
end)

test("a notice waits for recommendations still being read, but not for ever", function()
    local world = World.new()
    local a = player(world, "Author", 1, 20)
    local slow = player(world, "Slow", 6, 22)
    local stuck = player(world, "Stuck", 6, 22)
    recommend(slow, { reading = true })
    recommend(stuck, { reading = true })
    world:step(5)
    publish(a, { kind = "dungeon", activity = 81, xp = true })
    world:step(8)
    equal(noticeCount(slow, "noticeSignalDungeon"), 0)
    recommend(slow, { quests = { { id = 8, name = "Missione 8" } } })
    world:step(6)
    equal(noticeCount(slow, "noticeSignalDungeonNeeded"), 1)
    equal(noticeCount(slow, "noticeSignalDungeon"), 0)
    world:step(25)
    equal(noticeCount(stuck, "noticeSignalDungeon"), 1)
    equal(noticeCount(stuck, "noticeSignalDungeonNeeded"), 0)
end)

test("an answer carries the roles, tells the author once and stays readable for older versions", function()
    local world = World.new()
    local a = player(world, "Author", 1, 20)
    local b = player(world, "Healer", 6, 22)
    world:step(5)
    local key = publish(a, { kind = "dungeon", activity = 81, xp = true, roles = 1 })
    world:step(18)
    b.groups:chooseRoles(6)
    equal(b.groups:myRoles(), 6)
    equal(b.groups:setInterest(key, true), "signalInterestAdded")
    world:step(8)
    local people = a.groups:people(key)
    equal(#people, 2)
    equal(people[1].author, true)
    equal(people[2].roles, 6)
    equal(noticeCount(a, "noticeGroupInterest"), 1)
    assert(lastNotice(a, "noticeGroupInterest").subject:find(addon.L.calendarRoles.H, 1, true))
    -- Changing role updates the group without a second notice.
    equal(b.groups:setInterest(key, true, 2), "signalInterestAdded")
    world:step(8)
    equal(a.groups:people(key)[2].roles, 2)
    equal(noticeCount(a, "noticeGroupInterest"), 1)
    equal(b.groups:setInterest(key, false), "signalInterestRemoved")
    world:step(8)
    equal(#a.groups:people(key), 1)
    -- The roles travel apart: the interest packet is the one older versions read.
    local owner, id = key:match("^(.*):(%x+)$")
    local packet = Codec.interestRoles(owner, id, 3, 5)
    local decoded, revision, roles = Codec.decodeInterestRoles(packet)
    equal(decoded, key)
    equal(revision, 3)
    equal(roles, 5)
    equal(Codec.decodeInterestRoles(packet:gsub("5$", "8")), nil)
    equal(Codec.decodeInterestRoles(packet .. "|x"), nil)
    -- Roles without a matching interest are refused.
    equal(a.groups:acceptInterestRoles(key, 9, 1, b.character), false)
end)
