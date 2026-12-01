local addon, World, equal, test = ...
local Model, Codec = addon.GroupModel, addon.GroupWire

local function input(changes)
    local row = {
        kind = "dungeon",
        title = "Spedizione di prova",
        description = "Descrizione è % |",
        zone = 0,
        minimum = 15,
        maximum = 40,
        capacity = 3,
        roles = "THD",
        auto = false,
        quests = { 80 },
        duration = 1800,
    }
    for key, value in pairs(changes or {}) do
        row[key] = value
    end
    return row
end

local function create(core, changes)
    local status, key = core.groups:save(input(changes))
    equal(status, "groupSaved")
    return assert(key)
end

local function observe(core, player)
    local api = core.platform.api
    local unitGUID = api.UnitGUID
    api.UnitGUID = function(unit)
        return unit == "player" and unitGUID(unit) or player.joined and player.joined[unit]
    end
    api.IsInGroup = function()
        return player.size and player.size > 1 or false
    end
    api.IsInRaid = function()
        return false
    end
    api.GetNumGroupMembers = function()
        return player.size or 0
    end
    api.UnitIsGroupLeader = function()
        return player.leads == true
    end
    api.C_Map = {
        GetBestMapForUnit = function()
            return player.zone
        end,
    }
    api.C_QuestLog = {
        IsOnQuest = function(id)
            return player.active and player.active[id] == true or false
        end,
        IsQuestFlaggedCompleted = function(id)
            return player.completed and player.completed[id] == true or false
        end,
    }
    return api
end

test(
    "quest sharing is explicit, limited to selected active quests and independent of group listings",
    function()
        local world = World.new()
        local one, two, three = world:player("One", 1), world:player("Two", 6), world:player("Three", 6)
        one.presence, two.presence, three.presence = 1, 1, 1
        local a, b, c = world:connect(one), world:connect(two), world:connect(three)
        one.active, two.active, three.active = { [80] = true, [82] = true }, { [80] = true }, { [80] = true }
        observe(a, one)
        observe(b, two)
        observe(c, three)
        world:step(10)
        local aShare, bShare, cShare = a.groups.questShare, b.groups.questShare, c.groups.questShare
        equal(aShare:select("999"), "groupQuestShareInvalid")
        equal(aShare:select("|Hquest:80:23|h[Selected quest]|h"), "groupQuestShareOn")
        equal(bShare:select("80"), "groupQuestShareOn")
        world:step(10)
        equal(#a.groups:list("all", a.platform:serverTime()), 0)
        equal(aShare:matches(a.platform:serverTime())[1].member.guid, two.guid)
        equal(bShare:matches(b.platform:serverTime())[1].member.guid, one.guid)
        equal(#cShare:matches(c.platform:serverTime()), 0)
        for _, packet in ipairs(world.traffic) do
            if packet.prefix == Codec.prefix and packet.message:match("^Q|") then
                equal(packet.channel, "GUILD")
                equal(packet.message:match("|([^|]+)$"), "80")
            end
        end
        equal(bShare:stop(), "groupQuestShareOff")
        world:step(10)
        equal(#aShare:matches(a.platform:serverTime()), 0)
        a.groups:receive("Q|" .. a.platform:serverTime() .. "|80", "WHISPER", three.guid, world.now)
        equal(#aShare:matches(a.platform:serverTime()), 0)
    end
)

test("novices can publish and apply, while only the owner can decide or invite", function()
    local world = World.new()
    local novice, candidate, other =
        world:player("Novice", 6), world:player("Applicant", 6), world:player("Leader", 1)
    novice.level, candidate.level, candidate.presence = 20, 20, 1
    local a, b, c = world:connect(novice), world:connect(candidate), world:connect(other)
    local api = observe(a, novice)
    local invited = {}
    api.C_PartyInfo = {
        InviteUnit = function(name)
            invited[#invited + 1] = name
        end,
    }
    world:step(8)
    local key = create(a)
    world:step(9)
    local entry = b.groups:get(key)
    equal(b.groups:apply(entry, "H"), "groupApplicationSaved")
    world:step(9)
    local record = a.groups:get(key)
    equal(Model.status(record, candidate.guid), "P")
    equal(c.groups:decide(c.groups:get(key), candidate.guid, true), "groupDenied")
    equal(c.groups:invite(c.groups:get(key), candidate.guid), "calendarInviteUnavailable")
    equal(a.groups:invite(record, candidate.guid), "calendarInviteUnavailable")
    equal(a.groups:decide(record, candidate.guid, true), "groupDecisionSaved")
    world:step(8)
    equal(Model.status(entry, candidate.guid), "A")
    equal(#invited, 0)
    equal(a.groups:invite(record, candidate.guid), "calendarInviteRequested")
    equal(invited[1], candidate.name)
    novice.combat = true
    equal(a.groups:invite(record, candidate.guid), "calendarInviteUnavailable")
    equal(#invited, 1)
    equal(b.groups:apply(entry, "H", true), "groupApplicationSaved")
    world:step(8)
    equal(Model.status(record, candidate.guid), "W")
end)

test(
    "automatic approvals obey capacity, roles and levels without double-counting native party members",
    function()
        local world = World.new()
        local owner, first, second, outsider =
            world:player("Owner", 1),
            world:player("First", 6),
            world:player("Second", 6),
            world:player("Low", 6)
        first.level, second.level, outsider.level = 25, 25, 3
        local a, b, c, d =
            world:connect(owner), world:connect(first), world:connect(second), world:connect(outsider)
        local api = observe(a, owner)
        local invites = 0
        api.C_PartyInfo = {
            InviteUnit = function()
                invites = invites + 1
            end,
        }
        world:step(8)
        local key = create(a, { capacity = 2, roles = "H", auto = true })
        world:step(8)
        equal(d.groups:apply(d.groups:get(key), "H"), "groupDenied")
        equal(b.groups:apply(b.groups:get(key), "D"), "groupDenied")
        equal(b.groups:apply(b.groups:get(key), "H"), "groupApplicationSaved")
        equal(c.groups:apply(c.groups:get(key), "H"), "groupApplicationSaved")
        world:step(16)
        local rec = a.groups:get(key)
        equal(Model.status(rec, first.guid), "A")
        equal(Model.status(rec, second.guid), "P")
        equal(rec.current.reserved, 1)
        owner.size, owner.joined, owner.leads = 2, { party1 = first.guid }, true
        world:step(12)
        equal(rec.current.size, 2)
        equal(rec.current.reserved, 0)
        equal(b.groups:get(key).current.reserved, 0)
        equal(a.groups:available(rec), 0)
        equal(a.groups:decide(rec, second.guid, true), "groupFull")
        equal(invites, 0)
    end
)

test("help survives requester logout and recovers a candidature on return", function()
    local world = World.new()
    local owner, candidate = world:player("Owner", 1), world:player("Applicant", 6)
    candidate.level = 20
    local a, b = world:connect(owner), world:connect(candidate)
    world:step(8)
    local key = create(a, { kind = "help", duration = 43200 })
    world:step(9)
    local saved = a.db
    owner.core = nil
    local list = b.groups:list("help", b.platform:serverTime())
    equal(#list, 1)
    equal(list[1].key, key)
    equal(b.groups:apply(list[1].record, "D"), "groupApplicationSaved")
    world:step(20)
    a = world:connect(owner, saved)
    world:step(20)
    equal(Model.status(a.groups:get(key), candidate.guid), "P")
    equal(a.groups:close(a.groups:get(key), true), "groupClosed")
    world:step(9)
    equal(b.groups:get(key).current.state, "F")
end)

test("quest help completes on witnessed quest turn-in or a newly verified completion only", function()
    local world = World.new()
    local owner, spectator = world:player("Owner", 1), world:player("Spectator", 6)
    local a, b = world:connect(owner), world:connect(spectator)
    observe(a, owner)
    owner.active, owner.completed = { [80] = true, [83] = true }, { [82] = true }
    world:step(8)
    local key = create(a, { kind = "help", duration = 43200, quests = { 80, 83 } })
    local old = create(a, { kind = "help", duration = 43200, quests = { 82 } })
    world:step(12)
    a.groups:questTurnedIn(80)
    world:step(8)
    equal(a.groups:get(key).current.state, "O")
    owner.completed[83] = true
    world:step(15)
    equal(a.groups:get(key).current.state, "F")
    equal(b.groups:get(key).current.state, "F")
    equal(a.groups:get(old).current.state, "O")
    for _, packet in ipairs(world.traffic) do
        if packet.prefix == Codec.prefix then
            assert(#packet.message <= addon.Wire.maxBytes)
            assert(not packet.message:find("questEvidence", 1, true))
        end
    end
end)

test(
    "group suggestions prioritize active associated quests and only an explicitly shared help zone",
    function()
        local world = World.new()
        local owner, candidate = world:player("Owner", 1), world:player("Applicant", 6)
        candidate.level, candidate.zone, candidate.active = 25, 41, { [80] = true }
        local a, b = world:connect(owner), world:connect(candidate)
        observe(b, candidate)
        world:step(8)
        local matching = create(a)
        local unrelated = create(a, { quests = { 90 }, roles = "D" })
        local localHelp = create(a, { kind = "help", duration = 43200, zone = 41, quests = {} })
        equal(a.groups:save(input({ title = "Serata RAID" })), "groupInvalid")
        world:step(10)
        addon.Store.profile(b.db, b.identity.key, candidate.guid, true).combat = { preferred = "HEALER" }
        local list = b.groups:list("all", b.platform:serverTime())
        equal(list[1].key, matching)
        equal(list[2].key, localHelp)
        equal(list[3].key, unrelated)
        equal(list[3].score, 0)
    end
)

test("group moderation, expiry and sender scoping reject unauthorized replay", function()
    local world = World.new()
    local owner, novice, officer, leader =
        world:player("Owner", 5),
        world:player("Novice", 6),
        world:player("Officer", 3),
        world:player("Leader", 1)
    local a, b, c = world:connect(owner), world:connect(novice), world:connect(officer)
    world:connect(leader)
    world:step(8)
    local key = create(a, { duration = 900 })
    local expire = create(a, { duration = 900 })
    world:step(9)
    equal(b.groups:close(b.groups:get(key), false), "groupDenied")
    local row = a.groups:get(key).current
    local action = Codec.action("M", row, { at = a.platform:serverTime(), revision = 1 })
    a:receive(Codec.prefix, action, "GUILD", novice.name)
    equal(a.groups:get(key).moderated, nil)
    equal(c.groups:close(c.groups:get(key), false), "groupClosed")
    world:step(8)
    assert(a.groups:get(key).moderated)
    for _, packet in ipairs(Codec.fragments(row)) do
        b:receive(Codec.prefix, packet, "GUILD", owner.name)
    end
    assert(b.groups:get(key).moderated)
    world.now = world.now + 900
    world:step(5)
    equal(b.groups:apply(b.groups:get(expire), "D"), "groupClosed")
end)

test("a joining client recovers a moderator's closure without accepting a forged owner snapshot", function()
    local world = World.new()
    local owner, leader = world:player("Owner", 5), world:player("Leader", 1)
    local late = world:player("Late", 6)
    local a, b = world:connect(owner), world:connect(leader)
    world:step(8)
    local key = create(a)
    world:step(8)
    equal(b.groups:close(b.groups:get(key), false), "groupClosed")
    local c = world:connect(late)
    world:step(8)
    c.groups:touch()
    world:step(16)
    local entry = assert(c.groups:get(key))
    assert(entry.moderated)
    for _, packet in ipairs(Codec.fragments(entry.current)) do
        c:receive(Codec.prefix, packet, "GUILD", leader.name)
    end
    equal(entry.current.owner, owner.guid)
    assert(not Model.active(entry, c.platform:serverTime()))
end)

test("live party changes gate decisions and preserve an open content edit", function()
    local world = World.new()
    local owner, candidate = world:player("Owner", 1), world:player("Candidate", 6)
    candidate.level, candidate.presence = 20, 1
    local a, b = world:connect(owner), world:connect(candidate)
    local api = observe(a, owner)
    local invites = 0
    api.C_PartyInfo = {
        InviteUnit = function()
            invites = invites + 1
        end,
    }
    world:step(8)
    local key = create(a, { capacity = 2 })
    world:step(8)
    equal(b.groups:apply(b.groups:get(key), "H"), "groupApplicationSaved")
    world:step(8)
    local record = a.groups:get(key)
    local opened = record.current
    owner.size, owner.leads = 2, true
    equal(a.groups:decide(record, candidate.guid, true), "groupFull")
    world:step(8)
    equal(record.current.size, 2)
    equal(a.groups:save(input({ title = "Titolo aggiornato", capacity = 2 }), opened), "groupSaved")
    equal(a.groups:save(input({ title = "Modulo vecchio", capacity = 2 }), opened), "groupConflict")
    owner.size = 1
    equal(a.groups:decide(record, candidate.guid, true), "groupDecisionSaved")
    owner.size, owner.joined = 2, { party1 = candidate.guid }
    equal(a.groups:invite(record, candidate.guid), "groupAlreadyInParty")
    equal(invites, 0)
end)

test("a delayed valid application remains visible when requirements change before it arrives", function()
    local world = World.new()
    local owner, novice, observer =
        world:player("Owner", 1), world:player("Candidate", 6), world:player("Observer", 6)
    novice.level = 20
    local a, b, c = world:connect(owner), world:connect(novice), world:connect(observer)
    world:step(8)
    local key = create(a, { roles = "H" })
    world:step(8)
    local app
    world.drop = function(packet)
        if packet.prefix == Codec.prefix and packet.from == novice and packet.message:match("^R|") then
            app = packet.message
            return true
        end
    end
    equal(b.groups:apply(b.groups:get(key), "H"), "groupApplicationSaved")
    world:step(8)
    assert(app)
    equal(a.groups:save(input({ roles = "D" }), a.groups:get(key).current), "groupSaved")
    world:step(8)
    for _, core in ipairs({ a, c }) do
        core:receive(Codec.prefix, app, "GUILD", novice.name)
        local record = core.groups:get(key)
        equal(Model.status(record, novice.guid, core.roster.members[novice.guid]), "I")
        assert(record.applications[novice.guid])
    end
    equal(a.groups:save(input({ roles = "H" }), a.groups:get(key).current), "groupSaved")
    world:step(8)
    for _, core in ipairs({ a, c }) do
        equal(Model.status(core.groups:get(key), novice.guid, core.roster.members[novice.guid]), "P")
    end
end)

test("completion and moderation converge regardless of terminal packet arrival order", function()
    local world = World.new()
    local owner, officer, leader =
        world:player("Owner", 5), world:player("Officer", 3), world:player("Leader", 1)
    local first, second = world:player("First", 6), world:player("Second", 6)
    local a, b, c = world:connect(owner), world:connect(first), world:connect(second)
    world:connect(officer)
    world:connect(leader)
    world:step(8)
    local one, two = create(a), create(a)
    world:step(8)
    local now = a.platform:serverTime()
    local function deliver(key, moderationAt, expects)
        local row = a.groups:get(key).current
        local done = {}
        for keyField, value in pairs(row) do
            done[keyField] = value
        end
        done.state, done.changed, done.revision = "F", now, 2
        local packet = Codec.action("M", row, { at = moderationAt, revision = 1 })
        local function complete(core)
            for _, fragment in ipairs(Codec.fragments(done)) do
                core:receive(Codec.prefix, fragment, "GUILD", owner.name)
            end
        end
        complete(b)
        b:receive(Codec.prefix, packet, "GUILD", officer.name)
        c:receive(Codec.prefix, packet, "GUILD", officer.name)
        complete(c)
        equal(Model.state(b.groups:get(key), now), expects)
        equal(Model.state(c.groups:get(key), now), expects)
    end
    deliver(one, now - 1, "X")
    deliver(two, now + 1, "F")
end)
