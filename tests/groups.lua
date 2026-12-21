local addon, World, equal, test = ...
local Model, Codec = addon.SignalModel, addon.SignalWire

local function player(world, name, order, level, zone, quests, mapped)
    local fixture = world:player(name, order)
    local core = world:connect(fixture)
    fixture.level, fixture.presence = level, 1
    local api = core.platform.api
    api.UnitLevel = function()
        return fixture.level
    end
    api.C_Map = {
        GetBestMapForUnit = function()
            return fixture.zone
        end,
        GetMapInfo = function(id)
            return { name = id == 10 and "Mulgore" or "Durotar", mapType = 3 }
        end,
    }
    api.C_QuestLog = {
        GetNumQuestLogEntries = function()
            return #fixture.quests
        end,
        GetInfo = function(index)
            local id = fixture.quests[index]
            return {
                questID = id,
                title = "Missione " .. id,
                difficultyLevel = fixture.questLevels and fixture.questLevels[id],
            }
        end,
        IsOnQuest = function(id)
            for _, active in ipairs(fixture.quests) do
                if active == id then
                    return true
                end
            end
            return false
        end,
        GetQuestsOnMap = function(zoneId)
            return zoneId == fixture.zone and fixture.mapped and { { questID = fixture.mapped } } or {}
        end,
    }
    api.C_LFGList = {
        GetActivityInfoTable = function(id)
            if id == 81 then
                return {
                    categoryID = 2,
                    fullName = "Spedizione",
                    minLevel = 12,
                    minLevelSuggestion = 15,
                    maxLevelSuggestion = 25,
                }
            end
        end,
    }
    fixture.zone, fixture.quests, fixture.mapped = zone or 10, quests or {}, mapped
    return core, fixture
end

local function publish(core, input)
    local status, key = core.groups:publish(input)
    equal(status, "signalPublished")
    return assert(key)
end

local function noticeCount(core, key)
    local count = 0
    for _, entry in
        ipairs(addon.Notifications.list(core.settings, core.character, core.platform:serverTime()))
    do
        if entry.key == key then
            count = count + 1
        end
    end
    return count
end

local function boardEntry(core, key)
    for _, entry in ipairs(core.groups:list(nil, core.platform:serverTime())) do
        if entry.key == key then
            return entry
        end
    end
end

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

test(
    "the native dungeon catalogue includes grouped activities, deduplicates entries and prefers short names",
    function()
        local world = World.new()
        local a = player(world, "Author", 1, 20)
        local api = a.platform.api.C_LFGList
        local getActivity = api.GetActivityInfoTable
        api.GetAvailableActivityGroups = function(category)
            equal(category, 2)
            return { 400, 401 }
        end
        api.GetAvailableActivities = function(category, group)
            equal(category, 2)
            return ({ [0] = {}, [400] = { 81 }, [401] = { 81, 82 } })[group]
        end
        api.GetActivityInfoTable = function(id)
            if id == 82 then
                return {
                    categoryID = 2,
                    shortName = "Bastioni",
                    fullName = "Spedizione dei Bastioni",
                    minLevel = 24,
                    minLevelSuggestion = 30,
                    maxLevelSuggestion = 40,
                }
            end
            return getActivity(id)
        end
        local suitable = assert(addon.SignalReader.dungeons(a.platform, 20))
        equal(#suitable, 1)
        equal(suitable[1].id, 81)
        local rows = assert(addon.SignalReader.dungeons(a.platform, 20, true))
        equal(#rows, 2)
        equal(rows[1].id, 81)
        equal(rows[1].recommended, true)
        equal(rows[2].name, "Bastioni")
        api.GetAvailableActivities = function()
            return {}
        end
        equal(#assert(addon.SignalReader.dungeons(a.platform, 20)), 0)
        api.GetAvailableActivityGroups = nil
        equal(addon.SignalReader.dungeons(a.platform, 20), nil)
    end
)

test("dungeon defaults use the active quest section or dungeon map", function()
    local world = World.new()
    local a = player(world, "Author", 1, 20)
    local api = a.platform.api
    local journal = {
        { title = "Bastioni", isHeader = true },
        { title = "Prima incursione", questID = 900010 },
        { title = "Da consegnare", questID = 900011 },
        { title = "Non attiva", questID = 900012 },
        { title = "Bastioni superiori", isHeader = true },
        { title = "Altra ala", questID = 900013 },
        { title = "Spedizione dei Bastioni", isHeader = true },
        { title = "Avanguardia", questID = 900014 },
        { isHeader = true },
        { title = "Non eredita la sezione precedente", questID = 900015 },
        { title = "Piano inferiore", questID = 900016 },
        { title = "Un altro obiettivo al piano inferiore", questID = 900017 },
        { title = "Sulla strada", questID = 900018 },
    }
    api.C_QuestLog.GetNumQuestLogEntries = function()
        return #journal
    end
    api.C_QuestLog.GetInfo = function(index)
        return journal[index]
    end
    api.C_QuestLog.IsOnQuest = function(id)
        return id ~= 900012
    end
    api.C_QuestLog.ReadyForTurnIn = function(id)
        return id == 900011
    end
    api.GetQuestUiMapID = function(id, ignoreWaypoints)
        equal(ignoreWaypoints, true)
        return ({ [900016] = 100, [900017] = 100, [900018] = 200 })[id]
    end
    api.Enum = { UIMapType = { Dungeon = 4, Micro = 5 } }
    local maps = {
        [100] = { name = "Piano inferiore", mapType = 4, parentMapID = 101 },
        [101] = { name = "Bastioni", mapType = 4 },
        [200] = { name = "Bastioni", mapType = 3 },
    }
    local reads = 0
    api.C_Map.GetMapInfo = function(id)
        reads = reads + 1
        return maps[id]
    end
    local activity = { name = "Bastioni", fullName = "Spedizione dei Bastioni" }
    local ids, names = addon.SignalReader.dungeonQuests(a.platform, activity)
    equal(table.concat(ids, ","), "900010,900014,900016,900017")
    equal(names[900014], "Avanguardia")
    equal(reads, 3)
    journal[#journal + 1] = { title = "Bastioni", isHeader = true }
    for id = 900100, 900110 do
        journal[#journal + 1] = { title = "Missione " .. id, questID = id }
    end
    ids = addon.SignalReader.dungeonQuests(a.platform, activity)
    equal(#ids, Model.maxSelected)
    api.C_QuestLog = nil
    ids, names = addon.SignalReader.dungeonQuests(a.platform, activity)
    equal(#ids, 0)
    equal(next(names), nil)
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
    assert(
        b.groups:timing(offer, b.platform:serverTime()):find(addon.CalendarDate.formatRome(start), 1, true)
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

test("Forever specific and generic PvP brackets handle edge levels and unrestricted world PvP", function()
    local pvp = Model.pvp
    equal(Model.category({ kind = "pvp", activity = pvp.alterac }), "battleground")
    equal(Model.category({ kind = "pvp", activity = pvp.world }), "world")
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
    local alt, fixtureAlt = player(world, "Alt", 6, 55)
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
    local free = publish(a, { kind = "pvp", activity = pvp.world, zone = 10 })
    world:step(12)
    equal(boardEntry(lowbie, free).dashboard, true)
    equal(lowbie.groups:get(free).zone, 10)
    equal(noticeCount(lowbie, "noticeSignalWorldPvp"), 1)
    equal(noticeCount(alt, "noticeSignalBattleground"), 1)
    equal(noticeCount(alt, "noticeSignalWorldPvp"), 1)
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
