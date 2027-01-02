-- The guild on the wire and the saved data: identity, versions, packets, who is
-- online, and what a login wave costs.
local addon, World, equal, test, copy = ...

test("SHA-256 normalizes ASCII and matches published vectors", function()
    equal(addon.sha256(""), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
    equal(
        addon.Auth.nameDigest(" \tABC\r\n"),
        "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    )
    equal(
        addon.sha256("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"),
        "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
    )
    equal(addon.Auth.nameDigest("À  Casa"), addon.sha256("À  casa"))
    equal(addon.Auth.nameDigest(" "), nil)
end)

test("schema migration retains data and future or malformed roots are kept untouched", function()
    local v1 = {
        schemaVersion = 1,
        preferences = { noticeMode = "off", statistics = { minutes = 42 } },
        guilds = {},
    }
    local world, saved = World.new(), copy(v1)
    local player = world:player("Alpha", 6)
    local core = world:connect(player, saved)
    world:step(1)
    equal(saved.schemaVersion, 1)
    equal(core.db.schemaVersion, 2)
    equal(core.db.migration.from, 1)
    equal(core.settings.statistics.minutes, 42)
    local future = { schemaVersion = 17, changed = "fixture" }
    local locked = world:connect(player, future, false)
    world:step(10)
    equal(locked.reason, "future")
    equal(future.changed, "fixture")
    local invalid, reason = addon.Store.open({ schemaVersion = 2, ["local"] = {}, guilds = { {} } })
    equal(invalid, nil)
    equal(reason, "invalid")
    local tolerant = addon.Store.open({
        schemaVersion = 2,
        ["local"] = {},
        guilds = { ["1:3:x"] = { members = {}, signals = { broken = { kind = "?" } } } },
    })
    assert(tolerant)
    equal(next(tolerant.guilds["1:3:x"].signals), nil)
    local rejected = addon.Store.open({
        schemaVersion = 2,
        ["local"] = {},
        guilds = { ["1:3:x"] = { members = { bad = 1 }, signals = { broken = { kind = "?" } } } },
    })
    equal(rejected, nil)
end)

test("an uninitialized login cannot send or erase a known guild partition", function()
    local world = World.new()
    local player = world:player("Alpha", 4)
    local core = world:connect(player)
    world:step(1)
    local key = core.identity.key
    local saved = copy(core.db)
    player.initialized, player.guild = false, nil
    core = world:connect(player, saved, false)
    world:step(18)
    equal(core.state, "unknown")
    equal(core.policy:can("participate"), false)
    assert(core.db.guilds[key].members[player.guid])
    equal(#world.traffic, 0)
end)

test(
    "repeated equipment changes read only affected slots and publish at most one notice every five minutes",
    function()
        local world = World.new()
        local owner, peer = world:player("Owner", 1), world:player("Peer", 6)
        owner.equipment = { HeadSlot = { id = 44, link = "|Hitem:44:1|h[Fixture]|h" } }
        local core, other = world:connect(owner), world:connect(peer)
        world:step(5)
        local reads, slot = 0, 1
        local read = core.platform.api.GetInventoryItemID
        core.platform.api.GetInventoryItemID = function(unit, index)
            reads = reads + 1
            equal(index, slot)
            return read(unit, index)
        end
        local function notices()
            local times = {}
            for _, packet in ipairs(world.traffic) do
                if
                    packet.from == owner
                    and packet.prefix == addon.ProfileSync.prefix
                    and packet.message == "I"
                then
                    times[#times + 1] = packet.at
                end
            end
            return times
        end
        owner.combat = true
        for index = 1, 36 do
            local id = 44 + index % 2
            owner.equipment.HeadSlot = { id = id, link = ("|Hitem:%d:1|h[Fixture]|h"):format(id) }
            core.profiles:equipmentChanged(slot)
            core.profiles:equipmentChanged(slot)
            world:step(0.5)
        end
        equal(reads, 36)
        equal(#notices(), 0)
        equal(core.profiles:localProfile(owner.guid).equipment.HeadSlot.id, 44)

        owner.combat = false
        core.profiles:equipmentCombatEnded()
        world:step(5)
        local first = assert(notices()[1])
        equal(#notices(), 1)
        owner.equipment.HeadSlot = { id = 46, link = "|Hitem:46:2|h[Updated]|h" }
        core.profiles:equipmentChanged(slot)
        world:step(1)
        -- An unchanged read still retires held comparisons (2.31 line) but
        -- publishes nothing: the notice count below stays at one.
        local revision = core.upgrades.revision
        core.profiles:equipmentChanged(slot)
        core.profiles:equipmentChanged(slot)
        equal(core.upgrades.revision, revision + 1)
        world:step(1)
        equal(core.upgrades.revision, revision + 2)
        equal(#notices(), 1)
        equal(core.profiles:localProfile(owner.guid).equipment.HeadSlot.id, 46)

        other.profiles:requestMemberProfile(owner.guid)
        world:step(16)
        equal(other.profiles:memberProfile(owner.guid).equipment.HeadSlot.id, 46)
        equal(#notices(), 1)
        world:step(310)
        local sent = notices()
        equal(#sent, 2)
        assert(sent[2] - first >= 300)
        core.profiles:announceChange()
        world:step(20)
        equal(#notices(), 3)
    end
)

test("unreadable combat equipment is retained and reread once combat ends", function()
    local world = World.new()
    local owner = world:player("Owner", 1)
    owner.equipment = { HeadSlot = { id = 44, link = "|Hitem:44:1|h[Fixture]|h" } }
    local core = world:connect(owner)
    world:step(5)
    owner.combat = true
    world.secret = {}
    owner.equipment.HeadSlot.id = world.secret
    core.profiles:equipmentChanged(1)
    world:step(2)
    equal(core.profiles:localProfile(owner.guid).equipment.HeadSlot.id, 44)
    owner.combat = false
    owner.equipment.HeadSlot = { id = 45, link = "|Hitem:45:1|h[Fixture]|h" }
    core.profiles:equipmentCombatEnded()
    world:step(1)
    equal(core.profiles:localProfile(owner.guid).equipment.HeadSlot.id, 45)
end)

test("equipment that cannot be read out of combat is tried again, for a while", function()
    local world = World.new()
    local owner, peer = world:player("Owner", 1), world:player("Peer", 6)
    owner.equipment = { HeadSlot = { id = 44, link = "|Hitem:44:1|h[Fixture]|h" } }
    local core = world:connect(owner)
    world:connect(peer)
    world:step(5)
    local api, broken = core.platform.api, true
    local read = api.GetInventoryItemID
    api.GetInventoryItemID = function(...)
        assert(not broken, "not ready")
        return read(...)
    end
    owner.equipment.HeadSlot = { id = 45, link = "|Hitem:45:1|h[Fixture]|h" }
    core.profiles:equipmentChanged(1)
    world:step(1)
    assert(core.profiles.equipmentComparisonPending)
    broken = false
    local from = world.now
    world:step(3)
    equal(core.profiles.equipmentComparisonPending, nil)
    equal(core.profiles:localProfile(owner.guid).equipment.HeadSlot.id, 45)
    world:step(10)
    -- The guild hears of a change that only the second reading found.
    equal(
        world:count(from, function(packet)
            return packet.from == owner and packet.message == "I"
        end),
        1
    )
    local Reader, readings = addon.ProfileReader, 0
    local equipment = Reader.equipment
    Reader.equipment = function(...)
        readings = readings + 1
        return equipment(...)
    end
    broken = true
    core.profiles:equipmentChanged(1)
    world:step(1800)
    Reader.equipment = equipment
    equal(readings, 11)
end)

test("private bag scans coalesce bursts across combat while bank work stays independent", function()
    local world = World.new()
    local owner = world:player("Owner", 1)
    local core = world:connect(owner)
    world:step(4)
    local private, count = core.private, { bags = 0, bank = 0 }
    private.scan = function(_, _, category)
        count[category] = count[category] + 1
    end
    private:enter()
    owner.combat = true
    private:bank(true)
    for _ = 1, 15 do
        private:dirty("bags")
        world.now = world.now + 0.5
        private:tick()
    end
    equal(count.bags, 0)
    equal(count.bank, 1)
    owner.combat = false
    private:tick()
    equal(count.bags, 1)
    for _ = 1, 4 do
        private:dirty("bags")
        world.now = world.now + 0.5
        private:tick()
    end
    equal(count.bags, 2)
end)

test(
    "local profile snapshots preserve partial data and retain dates across alts with verified guild membership",
    function()
        local world = World.new()
        local player, alt = world:player("Owner", 1), world:player("Alt", 6)
        local rosterOnly = world:player("Roster Only", 6)
        local head = { id = 44, link = "|Hitem:44:1|h[Known helm]|h" }
        player.equipment = { HeadSlot = head }
        player.professionSlots = { [1] = 4, [3] = 8 }
        player.professions = {
            [4] = { id = 171, name = "Alchemy", rank = 20, maximum = 75 },
            [8] = { id = 356, name = "Fishing", rank = 10, maximum = 75 },
        }
        local core = world:connect(player)
        world:step(1)
        local snapshot = core.profiles:localProfile(player.guid)
        local firstSeen = snapshot.equipment.HeadSlot.observedAt
        equal(snapshot.equipment.HeadSlot.link, head.link)
        equal(snapshot.equipment.NeckSlot.id, false)
        equal(#snapshot.professions.values, 2)
        local originalProfessions = snapshot.professions.observedAt

        world.secret = {}
        player.equipment.HeadSlot = { id = world.secret }
        player.professions[8] = nil
        core.profiles:markProfileDirty("equipment")
        core.profiles:markProfileDirty("professions")
        world:step(1)
        equal(snapshot.equipment.HeadSlot.link, head.link)
        equal(snapshot.equipment.HeadSlot.observedAt, firstSeen)
        assert(snapshot.professions.observedAt > originalProfessions)
        equal(#snapshot.professions.values, 2)
        equal(snapshot.professions.values[2].observedAt, originalProfessions)
        local partialProfessions = snapshot.professions.observedAt

        player.equipment.HeadSlot = { id = head.id }
        core.profiles:markProfileDirty("equipment")
        world:step(1)
        equal(snapshot.equipment.HeadSlot.linkObservedAt, firstSeen)
        assert(snapshot.equipment.HeadSlot.observedAt > firstSeen)
        assert(snapshot.equipment.HeadSlot.pendingLink)
        player.equipment.HeadSlot = { id = head.id, link = "|Hitem:44:2|h[Known helm]|h" }
        core.profiles:itemInfoUpdated(head.id)
        world:step(1)
        equal(snapshot.equipment.HeadSlot.link, player.equipment.HeadSlot.link)
        equal(snapshot.equipment.HeadSlot.pendingLink, nil)
        local lastSeen = snapshot.equipment.HeadSlot.observedAt

        local saved, key = copy(core.db), core.identity.key
        player.core, player.equipment, player.professionSlots = nil, nil, nil
        alt.equipment = { HeadSlot = { id = 35 } }
        local alternate = world:connect(alt, saved, false)
        world:step(1)
        equal(alternate.profiles:localProfile(alt.guid).equipment.HeadSlot.id, 35)
        local cached = alternate.profiles:localProfile(player.guid)
        equal(cached.equipment.HeadSlot.id, 44)
        equal(cached.equipment.HeadSlot.observedAt, lastSeen)
        equal(cached.professions.observedAt, partialProfessions)
        equal(alternate.profiles:localProfile(rosterOnly.guid), nil)
        local visible = alternate:visibleMembers()
        equal(#visible, 2)
        equal(visible[2].guid, player.guid)

        player.guild = nil
        alternate:invalidate(false)
        equal(alternate.profiles:localProfile(player.guid), nil)
        world:step(1)
        equal(alternate.profiles:localProfile(player.guid), nil)
        equal(#alternate:visibleMembers(), 1)
        assert(addon.Store.profile(saved, key, player.guid, false))
        player.guild = 17
        alt.core = nil
        core = world:connect(player, saved, false)
        world:step(1)
        snapshot = core.profiles:localProfile(player.guid)
        equal(snapshot.equipment.HeadSlot.id, 44)
        equal(snapshot.professions.observedAt, partialProfessions)
        equal(snapshot.professions.values[2].observedAt, originalProfessions)

        player.equipment = {}
        core.profiles:markProfileDirty("equipment")
        world:step(1)
        equal(snapshot.equipment.HeadSlot.id, false)
        equal(snapshot.equipment.HeadSlot.link, nil)
        player.guild = nil
        core:invalidate(true)
        world:step(10)
        equal(core.profiles:localProfile(player.guid), nil)
        equal(addon.Store.profile(saved, key, player.guid, false), nil)
        equal(addon.Store.profile(saved, key, alt.guid, false).equipment.HeadSlot.id, 35)
        for _, packet in ipairs(world.traffic) do
            assert(not packet.message:find("Alchemy", 1, true))
            assert(not packet.message:find("item:", 1, true))
        end
    end
)

test(
    "confirmed departure removes the current character and preserves the authorized alt and private settings",
    function()
        local world = World.new()
        local alice = world:player("Alpha", 5)
        local alt = world:player("Alt", 6)
        local a = world:connect(alice)
        world:step(1)
        local key = a.identity.key
        local b = world:connect(alt, a.db, false)
        world:step(1)
        assert(b.db.guilds[key].members[alt.guid])
        a.settings.statistics = { minutes = 42 }
        alice.guild = nil
        a:invalidate(true)
        assert(not a:transportReady())
        world:step(4)
        assert(a.db.guilds[key].members[alice.guid])
        -- A pause while the client reports no guild is not a fault.
        local function accessLogged()
            for _, entry in ipairs(addon.TechnicalLog.list(a.settings, alice.guid, a.platform:serverTime())) do
                if entry.kind == "access" then
                    return true
                end
            end
            return false
        end
        equal(accessLogged(), false)
        world:step(5)
        equal(a.reason, "noGuild")
        -- The departure is: once, whatever is read afterwards.
        world:step(200)
        local log = addon.TechnicalLog.list(a.settings, alice.guid, a.platform:serverTime())
        equal(#log, 1)
        equal(log[1].kind, "access")
        equal(log[1].count or 1, 1)
        local lines = addon.TechnicalLog.lines(a.settings, alice.guid, a.platform:serverTime())
        equal(lines[1], addon.L.technicalLogHeadingOne)
        equal(a.db.guilds[key].members[alice.guid], nil)
        assert(a.db.guilds[key].members[alt.guid])
        equal(a.settings.statistics.minutes, 42)

        local reloaded = copy(a.db)
        alice.core = nil
        b = world:connect(alt, reloaded, false)
        world:step(2)
        assert(b.policy:can("participate"))
        alt.guild = nil
        b:invalidate(true)
        world:step(9)
        equal(b.db.guilds[key], nil)
        equal(b.settings.statistics.minutes, 42)
    end
)
test("a departed organizer's open tournaments leave the saved data, the awarded ones stay", function()
    local world = World.new()
    local alice, alt = world:player("Alpha", 5), world:player("Alt", 6)
    local a = world:connect(alice)
    world:step(1)
    local key, guild = a.identity.key, a.guild
    guild.members[alt.guid] = guild.members[alt.guid] or {}
    guild.tournaments = {
        open = { header = { owner = alice.guid }, stages = {} },
        closed = { header = { owner = alice.guid, closed = 5 }, stages = {} },
        other = { header = { owner = alt.guid }, stages = {} },
    }
    addon.Store.retire(a.db, alice.guid, nil, a.identity.region)
    equal(a.db.guilds[key], guild)
    equal(guild.tournaments.open, nil)
    assert(guild.tournaments.closed and guild.tournaments.other)
end)
test("a character that leaves takes its own data out of every part of the guild", function()
    local world = World.new()
    local alice, alt = world:player("Alpha", 5), world:player("Alt", 6)
    local a = world:connect(alice)
    world:step(1)
    local key, me, other = a.identity.key, alice.guid, alt.guid
    -- One row of the character that leaves and one of the other.
    local function both(make)
        return { [me] = make(me), [other] = make(other) }
    end
    local function rows(make)
        return { mine = make(me), theirs = make(other) }
    end
    local function own(guid)
        return { owner = guid }
    end
    local function acted(guid)
        return { actor = guid }
    end
    local function mark()
        return { at = 1 }
    end
    local settings = a.settings
    local guild = {
        members = both(function()
            return true
        end),
        outbound = both(mark),
        crafting = {
            personal = both(mark),
            artisans = both(mark),
            prepared = both(mark),
            intents = both(mark),
            observations = both(mark),
            closedPersonal = both(mark),
            incompatible = both(mark),
            closed = rows(own),
            shared = rows(own),
        },
        recipeExchange = both(mark),
        recipeArchive = both(mark),
        calendar = rows(function(guid)
            return { current = own(guid), responses = both(mark), decisions = rows(acted) }
        end),
        signals = rows(own),
        groups = rows(function(guid)
            return { current = own(guid), applications = both(mark), decisions = both(mark) }
        end),
        competitions = rows(function(guid)
            return {
                event = own(guid),
                personalGains = both(mark),
                honorRuns = both(mark),
                personalMatches = both(mark),
                matchesPlayed = both(mark),
                pending = rows(acted),
                receipts = rows(acted),
            }
        end),
        announcements = rows(own),
        discord = { identities = both(mark), alts = both(mark) },
        privateFinalizations = both(mark),
        finalizationBackfill = both(mark),
        audit = { acted(me), acted(other), acted(me) },
        characterLinks = { main = other, alts = { [me] = true } },
    }
    a.db.guilds[key] = guild
    settings.profiles = { [key] = both(mark) }
    settings.noticeSessions, settings.eventBoundaries = { [me] = { [key] = 5 } }, { [me] = { [key] = 5 } }
    settings.notices = { [me] = { { key = "a", guild = key }, { key = "b", guild = "another" } } }
    addon.Store.retire(a.db, me, nil, a.identity.region)

    -- Where the character that left is still named, as a key or as a value.
    local left = {}
    local function look(value, path)
        if value == me then
            left[#left + 1] = path
        end
        for name, child in pairs(type(value) == "table" and value or {}) do
            if name == me then
                left[#left + 1] = path .. "." .. tostring(name)
            end
            look(child, path .. "." .. tostring(name))
        end
    end
    look(guild, "guild")
    look(settings.profiles, "profiles")
    equal(table.concat(left, " "), "")
    equal(a.db.guilds[key], guild)
    -- What the other one has done is all there.
    for _, part in ipairs({ "calendar", "groups", "competitions", "signals", "announcements" }) do
        assert(guild[part].theirs, part)
        equal(guild[part].mine, nil)
    end
    assert(guild.calendar.theirs.responses[other] and guild.calendar.theirs.decisions.theirs)
    assert(guild.competitions.theirs.pending.theirs and guild.competitions.theirs.receipts.theirs)
    assert(guild.competitions.theirs.matchesPlayed[other] and guild.groups.theirs.applications[other])
    for _, part in ipairs({ "personal", "artisans", "prepared", "intents", "observations", "closedPersonal" }) do
        assert(guild.crafting[part][other], part)
    end
    assert(guild.crafting.shared.theirs and guild.crafting.closed.theirs)
    assert(guild.discord.identities[other] and guild.recipeArchive[other] and settings.profiles[key][other])
    equal(#guild.audit, 1)
    equal(guild.characterLinks.main, other)
    equal(settings.noticeSessions[me][key], nil)
    equal(settings.eventBoundaries[me][key], nil)
    equal(#settings.notices[me], 1)
    equal(settings.notices[me][1].key, "b")

    -- The last character takes the whole partition away.
    addon.Store.retire(a.db, other, nil, a.identity.region)
    equal(a.db.guilds[key], nil)
    equal(settings.profiles[key], nil)
end)
test("a login that reports no guild keeps guild data until absence is confirmed", function()
    local world = World.new()
    local alice = world:player("Alpha", 5)
    local a = world:connect(alice)
    world:step(1)
    local key = a.identity.key
    assert(a.db.guilds[key].members[alice.guid])

    -- Relog while the client briefly reports no guild with clubs not yet loaded.
    alice.guild = nil
    alice.core = nil
    local relog = world:connect(alice, a.db, false)
    world:step(60)
    equal(relog.state, "unknown")
    assert(relog.db.guilds[key].members[alice.guid])

    -- The guild appears: nothing was lost.
    alice.guild = 17
    relog:invalidate(true)
    world:step(2)
    equal(relog.state, "authorized")
    assert(relog.db.guilds[key].members[alice.guid])

    -- A login without a guild after the club list loaded waits the shorter window.
    alice.guild = nil
    alice.core = nil
    local late = world:connect(alice, relog.db, false)
    late.clubsLoaded = true
    world:step(25)
    assert(late.db.guilds[key].members[alice.guid])
    world:step(10)
    equal(late.reason, "noGuild")
    equal(late.db.guilds[key], nil)
end)

test("a loading screen after which the client names no guild for a while deletes nothing", function()
    local world = World.new()
    local alice = world:player("Alpha", 5)
    local a = world:connect(alice)
    a.clubsLoaded = true
    world:step(20)
    local key, guild = a.identity.key, a.guild
    guild.competitionResults = { race = { points = 30 } }
    alice.unnamed = true
    a:enter()
    world:step(12)
    equal(a:ready(), false)
    equal(a.db.guilds[key], guild)
    alice.unnamed = nil
    a:invalidate(true)
    world:step(2)
    equal(a:ready(), true)
    equal(a.guild, guild)
    equal(guild.competitionResults.race.points, 30)
    assert(guild.members[alice.guid])
    -- A departure seen while playing still counts after some seconds.
    alice.guild = nil
    a:invalidate(true)
    world:step(12)
    equal(a.reason, "noGuild")
    equal(a.db.guilds[key], nil)
end)

test(
    "talent scans retain committed snapshots across staged or incomplete reads and follow the active group",
    function()
        local world = World.new()
        local player = world:player("Talent", 1)
        local learned = { ID = 10, activeRank = 1, activeEntry = { entryID = 110 } }
        local normal =
            { nodeIDs = { 10, 20 }, nodes = { [10] = learned, [20] = { ID = 20, activeRank = 0 } } }
        player.talentGroup = 1
        player.talentConfigs =
            { normal, { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
        local core = world:connect(player)
        world:step(1)
        local profile = core.profiles:localProfile(player.guid)
        equal(profile.talents.values[1].rank, 1)
        equal(#profile.talents.values, 1)
        local original = profile.talents

        normal.staged, learned.activeRank = true, 2
        core.profiles:markProfileDirty("talents")
        world:step(1)
        equal(profile.talents, original)

        local inactive = normal.nodes[20]
        normal.staged, normal.nodes[20] = false, nil
        core.profiles:markProfileDirty("talents")
        world:step(1)
        equal(profile.talents, original)

        normal.nodes[20] = inactive
        core.profiles:markProfileDirty("talents")
        world:step(1)
        equal(profile.talents.values[1].rank, 2)
        assert(profile.talents.observedAt > original.observedAt)

        player.talentGroup = 2
        core.profiles:markProfileDirty("talents")
        world:step(1)
        equal(profile.talents.group, 2)
        equal(#profile.talents.values, 0)
    end
)

test("local talent reader rejects staged, changing and incomplete captures", function()
    local function fixture()
        local world = World.new()
        local player = world:player("Reader", 1)
        player.combatRole, player.talentGroup = "DAMAGER", 1
        local node = { ID = 10, activeRank = 1, activeEntry = { entryID = 110 } }
        player.talentConfigs = {
            { nodeIDs = { 10 }, nodes = { [10] = node } },
            { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } },
        }
        local api = world:api(player)
        return addon.Platform.new(api), player, node
    end
    local function rejected(platform, expected)
        local snapshot, reason = addon.ProfileReader.talents(platform, 42)
        equal(snapshot, nil)
        equal(reason, expected)
    end
    local platform, player, node = fixture()
    local snapshot, status = addon.ProfileReader.talents(platform, 42)
    equal(status, "committed")
    equal(snapshot.configID, 101)
    equal(snapshot.specialization, 1)
    equal(snapshot.values[1].rank, 1)
    equal(snapshot.observedAt, 42)
    player.talentConfigs[1].staged = true
    rejected(platform, "staged")
    player.talentConfigs[1].staged = false
    node.entryIDsWithCommittedRanks = { 999 }
    rejected(platform, "incomplete")
    for _, change in ipairs({ "group", "config", "spec", "staged", "rank", "missing" }) do
        platform, player, node = fixture()
        local traits, specs = platform.api.C_Traits, platform.api.C_SpecializationInfo
        local read = traits.GetNodeInfo
        traits.GetNodeInfo = function(configID, nodeID)
            local result = copy(read(configID, nodeID))
            if change == "group" then
                player.talentGroup = 2
            elseif change == "config" then
                specs.GetCombatConfigIDForSpecGroup = function()
                    return 102
                end
            elseif change == "spec" then
                specs.GetSpecializationInfo = function()
                    return 2
                end
            elseif change == "staged" then
                player.talentConfigs[1].staged = true
            elseif change == "rank" then
                node.activeRank = 2
            elseif change == "missing" then
                return nil
            end
            return result
        end
        rejected(platform, change == "missing" and "incomplete" or "changed")
    end
    platform, player, node = fixture()
    player.combatRole, node.activeRank = nil, 0
    snapshot, status = addon.ProfileReader.talents(platform, 42)
    equal(status, "unknown-specialization")
    equal(#snapshot.values, 0)
    -- Before level 10 the plain build is known, whatever the client says of it.
    local function silent() end
    for answer, later in pairs({
        nothing = "unknown-specialization",
        zero = "unknown-specialization",
        nameless = "unknown-specialization",
        config = "unknown-config",
        tree = "incomplete",
    }) do
        platform, player, node = fixture()
        player.combatRole, node.activeRank = nil, 0
        local specs = platform.api.C_SpecializationInfo
        if answer == "zero" or answer == "nameless" then
            specs.GetSpecialization = function()
                return answer == "zero" and 0 or 4
            end
            specs.GetSpecializationInfo = function()
                return 0
            end
        elseif answer == "config" then
            specs.GetCombatConfigIDForSpecGroup = silent
        elseif answer == "tree" then
            platform.api.C_Traits.GetConfigInfo = silent
        end
        for level, expected in pairs({ [9] = "committed", [10] = later }) do
            platform.api.UnitLevel = function()
                return level
            end
            snapshot, status = addon.ProfileReader.talents(platform, 42)
            equal(status, expected, answer .. " " .. level)
            equal(level == 10 or #snapshot.values == 0 and snapshot.specialization == nil, true)
        end
    end
    -- The Legacy tree gives the first talent a little earlier: it counts.
    platform, player = fixture()
    player.combatRole = nil
    platform.api.UnitLevel = function()
        return 8
    end
    snapshot, status = addon.ProfileReader.talents(platform, 42)
    equal(status, "committed")
    equal(#snapshot.values, 1)
    platform, player, node = fixture()
    platform.api.C_SpecializationInfo.GetSpecialization = nil
    rejected(platform, "unknown-specialization")
    platform.api.C_Traits = nil
    rejected(platform, "unavailable")
end)

test(
    "a piece is put on only out of combat, in the slot asked for, by a client that lets addons do it",
    function()
        local world = World.new()
        local player = world:player("Wearer", 1)
        player.equipment = {}
        local api = world:api(player)
        local platform, asked = addon.Platform.new(api), {}
        local function equip(...)
            asked[#asked + 1] = { select("#", ...), ... }
        end
        -- No function, on a client that took it away from addons.
        equal(platform:canWear(), false)
        equal(platform:wear(1500, "HeadSlot"), false)
        api.C_Item = { EquipItemByName = equip }
        equal(platform:canWear(), true)
        equal(platform:wear("item:1500", "Finger1Slot"), true)
        equal(asked[1][2], "item:1500")
        equal(addon.Profile.slots[asked[1][3]], "Finger1Slot")
        -- Without a slot the client finds the place.
        equal(platform:wear(1500), true)
        equal(asked[2][3], nil)
        -- A slot this client does not know is not left to it.
        equal(platform:wear(1500, "BagSlot"), false)
        equal(platform:wear(nil, "HeadSlot"), false)
        player.combat = true
        equal(platform:wear(1500, "HeadSlot"), false)
        player.combat = false
        equal(#asked, 2)
        -- An error of the client stays there.
        api.C_Item.EquipItemByName = function()
            error("blocked")
        end
        equal(platform:wear(1500, "HeadSlot"), false)
        -- Older clients have it among the globals.
        api.C_Item, api.EquipItemByName = nil, equip
        equal(platform:canWear(), true)
        equal(platform:wear(1500, "HeadSlot"), true)
        equal(#asked, 3)
    end
)

test("main and alt links require explicit local ownership and support promotion and departure", function()
    local world = World.new()
    local main, alt, outsider = world:player("Main", 1), world:player("Alt", 6), world:player("Outsider", 6)
    main.equipment, alt.equipment = {}, {}
    local owner = world:connect(main)
    world:step(1)
    equal(owner.profiles:characterLink(main.guid), nil)
    equal(owner.profiles:setMainCharacter(outsider.guid), false)
    assert(owner.profiles:setMainCharacter(main.guid))
    main.core = nil
    local alternate = world:connect(alt, owner.db, false)
    world:step(1)
    equal(alternate.profiles:characterLink(alt.guid), nil)
    assert(alternate.profiles:setMainCharacter(main.guid))
    equal(alternate.profiles:characterLink(alt.guid), "alt")
    assert(alternate.profiles:setMainCharacter(alt.guid))
    equal(alternate.profiles:characterLink(alt.guid), "main")
    local role, linked = alternate.profiles:characterLink(main.guid)
    equal(role, "alt")
    equal(linked.guid, alt.guid)
    equal(alternate.profiles:setMainCharacter(false), false)
    alt.guild = nil
    alternate:invalidate(true)
    world:step(10)
    owner = world:connect(main, owner.db, false)
    world:step(1)
    equal(owner.profiles:characterLink(main.guid), nil)
end)

test("recipe observations require an owned profession pane and retain omitted entries", function()
    local world = World.new()
    local player = world:player("Crafter", 1)
    local core = world:connect(player)
    world:step(1)
    local pane = {
        profession = { professionID = 164, professionName = "Smithing" },
        ids = { 1, 2, 3 },
        known = {
            [1] = { name = "Learned", learned = true },
            [2] = { name = "Unlearned", learned = false },
            [3] = { name = "Other skill", learned = true },
        },
        owners = { [3] = { professionID = 165 } },
        linked = true,
    }
    player.recipePane = pane
    core.profiles:setRecipePane(true)
    world:step(1)
    equal(core.profiles:localProfile(player.guid), nil)
    pane.linked = false
    core.profiles:markProfileDirty("recipes")
    world:step(1)
    local profile = core.profiles:localProfile(player.guid)
    local first = profile.recipes[164].values[1].observedAt
    equal(profile.recipes[164].values[2], nil)
    equal(profile.recipes[164].values[3], nil)

    pane.ids, pane.known[2].learned = { 2 }, true
    core.profiles:markProfileDirty("recipes")
    world:step(1)
    equal(profile.recipes[164].values[1].observedAt, first)
    assert(profile.recipes[164].values[2].observedAt > first)

    local saved = profile.recipes
    core.profiles:markProfileDirty("recipes")
    core.profiles:setRecipePane(false)
    world:step(1)
    equal(profile.recipes, saved)
end)

test("private bag, bank, and play statistics retain partial data and remain per character", function()
    local world = World.new()
    local player = world:player("Private", 6)
    local api, settings = world:api(player), {}
    api.Enum.BagIndex = {
        Backpack = 0,
        Bag_1 = 1,
        Bag_2 = 2,
        Bag_3 = 3,
        Bag_4 = 4,
        CharacterBankTab_1 = 6,
        CharacterBankTab_9 = 14,
    }
    api.Enum.BankType = { Character = 0 }
    api.UnitLevel = function()
        return 31
    end
    local bankReadable, itemCount = true, 12
    api.C_Bank = {
        CanViewBank = function()
            return bankReadable
        end,
        FetchPurchasedBankTabIDs = function()
            return { 6 }
        end,
    }
    api.C_Container = {
        GetContainerNumSlots = function(id)
            return (id == 0 or id == 6) and 1 or 0
        end,
        GetContainerItemInfo = function(id)
            return { itemID = id + 99, stackCount = itemCount }
        end,
    }
    local private = addon.Private.new(addon.Platform.new(api), settings)
    private:enter()
    world.now = 1
    private:tick()
    local record = private:record()
    assert(record.bags.complete)
    equal(record.bags.containers[0].slots[1].count, 12)
    equal(record.bank, nil)
    private:bank(true)
    world.now = 2
    private:tick()
    local observed = record.bank.observedAt
    equal(record.bank.containers[6].slots[1].id, 105)
    bankReadable = false
    private:dirty("bank")
    world.now = 3
    private:tick()
    equal(record.bank.complete, false)
    equal(record.bank.observedAt, observed)
    equal(record.bank.containers[6].slots[1].count, 12)

    private:bank(false)
    bankReadable, itemCount = true, 14
    private:dirty("bank")
    private:played(500, 20)
    private:played(500, 20)
    world.now = 40
    private:tick()
    equal(record.bank.containers[6].slots[1].count, 12)
    equal(record.playedByLevel[31], 20)
    equal(record.sessionSeconds, 40)
    local reloaded = addon.Private.new(addon.Platform.new(api), settings)
    reloaded:enter()
    reloaded:checkpoint(50)
    local sessions, played = reloaded:totals()
    equal(sessions, 50)
    equal(played, 500)
end)

test("played time is read once per login without the native chat line", function()
    local timers, requests = {}, 0
    local function window(registered)
        return {
            registered = registered,
            IsEventRegistered = function(self)
                return self.registered
            end,
            RegisterEvent = function(self)
                self.registered = true
            end,
            UnregisterEvent = function(self)
                self.registered = false
            end,
        }
    end
    local api = {
        NUM_CHAT_WINDOWS = 2,
        ChatFrame1 = window(true),
        ChatFrame2 = window(false),
        RequestTimePlayed = function()
            requests = requests + 1
        end,
        C_Timer = {
            After = function(delay, run)
                timers[#timers + 1] = { delay = delay, run = run }
            end,
        },
    }
    local reader = addon.PlayedTime.new(addon.Platform.new(api))
    reader:enter()
    reader:enter()
    equal(#timers, 1)
    timers[1].run()
    equal(requests, 1)
    equal(api.ChatFrame1.registered, false)
    equal(reader:request(), false)
    reader:answered()
    equal(timers[3].delay, 0)
    timers[3].run()
    -- Only the window that listened listens again.
    equal(api.ChatFrame1.registered, true)
    equal(api.ChatFrame2.registered, false)
    -- A lost answer gives the chat back too.
    assert(reader:request())
    equal(api.ChatFrame1.registered, false)
    timers[#timers].run()
    equal(api.ChatFrame1.registered, true)
    api.RequestTimePlayed = nil
    equal(reader:request(), false)
    equal(api.ChatFrame1.registered, true)
end)

test("a level up closes the played time of the level just finished", function()
    local world = World.new()
    local player = world:player("Private", 6)
    local api, level = world:api(player), 31
    api.UnitLevel = function()
        return level
    end
    local private = addon.Private.new(addon.Platform.new(api), {})
    private:enter()
    private:leveled(32)
    equal(private:record().playedByLevel, nil)
    world.now = 10
    private:played(500, 20)
    world.now = 70
    level = 32
    private:leveled(32)
    equal(private:record().playedByLevel[31], 80)
    world.now = 100
    private:leveled(33)
    equal(private:record().playedByLevel[32], 30)
    -- A skipped level proves nothing about the one before.
    private:leveled(35)
    equal(private:record().playedByLevel[34], nil)
    equal(private:record().playedByLevel[33], nil)
end)

test("profile whispers retry lost chunks and relay original observations through a local alt", function()
    local world = World.new()
    local owner, alt = world:player("Owner", 1), world:player("Local Alt", 6)
    local reader, late = world:player("Reader", 6), world:player("Late", 6)
    owner.presence, alt.presence, reader.presence, late.presence = 1, 1, 1, 1
    owner.equipment = { HeadSlot = { id = 44, link = "|Hitem:44|h[Épée 100% ~]|h" } }
    owner.professionSlots = { [1] = 4 }
    owner.professions = { [4] = { id = 171, name = "Alchimie", rank = 9, maximum = 75 } }
    owner.combatRole = "DAMAGER"
    owner.weaponSkills =
        { [43] = { skillID = 43, name = "Spade", rank = 150, maxRank = 155, isHeader = false } }
    local a, b = world:connect(owner), world:connect(reader)
    world:step(24)
    local observed = a.profiles:localProfile(owner.guid).equipment.HeadSlot.observedAt
    local traffic = #world.traffic
    equal(a:sendAddon("profile fixture", nil, addon.ProfileSync.prefix), "dropped")
    equal(#world.traffic, traffic)
    assert(a.profiles:setPreferredRoles(3))
    owner.recipePane = {
        profession = { professionID = 171, professionName = "Alchimie" },
        ids = { 101 },
        known = { [101] = { name = "Potion", learned = true } },
        outputs = {
            [101] = {
                recipeID = 101,
                quantityMin = 1,
                quantityMax = 2,
                outputItemID = 123,
                reagentSlotSchematics = {
                    { required = true, quantityRequired = 2, reagents = { { itemID = 456 } } },
                },
            },
        },
        requirements = { [101] = { { type = 0, name = "Exigence, épreuve" } } },
    }
    a.profiles:setRecipePane(true)
    world:step(1)
    a.settings.privateCharacters = { fixture = { marker = "PRIVATE BANK MARKER" } }
    local lost = false
    world.drop = function(packet)
        if not lost and packet.prefix == addon.ProfileSync.prefix and packet.message:find("^D|[^|]+|2|") then
            lost = true
            return true
        end
    end
    b.profiles:requestMemberProfile(owner.guid)
    world:step(7)
    assert(lost)
    equal(b.profiles:memberProfile(owner.guid), nil)
    world:step(60)
    local received = b.profiles:memberProfile(owner.guid)
    equal(received.equipment.HeadSlot.link, owner.equipment.HeadSlot.link)
    equal(received.equipment.HeadSlot.observedAt, observed)
    equal(received.equipment.HeadSlot.direct, true)
    assert(received.syncedAt > observed)
    equal(received.professions.values[1].rank, 9)
    equal(received.combat.role, "DAMAGER")
    equal(received.combat.preferred, "TANK")
    equal(received.combat.preferredRoles, 3)
    equal(received.combat.skills[43].rank, 150)
    equal(received.recipes[171].values[101].output.item, 123)
    equal(received.recipes[171].values[101].output.materials[1].options[1].id, 456)
    equal(received.recipes[171].values[101].output.requirements[1].name, "Exigence, épreuve")

    a.profiles:recordLogout()
    owner.core, owner.presence = nil, 3
    alt.equipment = {}
    local relay, fresh = world:connect(alt, copy(a.db), false), world:connect(late)
    world:step(32)
    assert(relay.profiles:localProfile(owner.guid))
    assert(relay.profiles:setMainCharacter(owner.guid))
    fresh.profiles:requestMemberProfile(alt.guid)
    world:step(25)
    equal(fresh.profiles.sources[owner.guid], alt.guid)
    local listed = false
    for _, member in ipairs(fresh:visibleMembers()) do
        listed = listed or member.guid == owner.guid
    end
    assert(listed)
    fresh.profiles:requestMemberProfile(owner.guid)
    world:step(25)
    received = fresh.profiles:memberProfile(owner.guid)
    equal(received.equipment.HeadSlot.observedAt, observed)
    equal(received.equipment.HeadSlot.direct, false)
    equal(received.lastLogoutAt, a.profiles:localProfile(owner.guid).lastLogoutAt)
    equal(fresh.profiles:memberProfile(alt.guid).link.main, owner.guid)
    equal(received.link.main, owner.guid)
    owner.guild = nil
    fresh.profiles:forgetRosterMember(owner.index)
    equal(fresh.guild.remoteProfiles[owner.guid], nil)
    fresh:invalidate(false)
    world:step(1)
    equal(fresh.profiles:memberProfile(owner.guid), nil)
    for _, packet in ipairs(world.traffic) do
        if packet.prefix == addon.ProfileSync.prefix then
            -- The guild hears only that a profile changed.
            equal(packet.channel, packet.message == "I" and "GUILD" or "WHISPER")
            assert(#packet.message <= addon.Wire.maxBytes)
            assert(not packet.message:find("PRIVATE BANK MARKER", 1, true))
        end
    end
end)

test("the profile of who left while the player was away goes after a week", function()
    local world = World.new()
    local reader, member = world:player("Reader", 1), world:player("Member", 5)
    reader.presence, member.presence, member.equipment = 1, 1, {}
    local core = world:connect(reader)
    world:connect(member)
    world:step(20)
    core.profiles:requestMemberProfile(member.guid)
    world:step(60)
    assert(core.guild.remoteProfiles[member.guid])
    local function relog(days)
        world:logout(reader)
        world.now = world.now + days * 86400
        reader.presence = 1
        core = world:connect(reader, core.db, false)
        world:step(20)
        return core.guild.remoteProfiles[member.guid]
    end
    member.core, member.guild = nil, nil
    -- One roster without a member proves nothing yet.
    assert(relog(0))
    member.guild = 17
    equal(relog(2).missingAt, nil)
    member.guild = nil
    assert(relog(1))
    assert(relog(5))
    equal(relog(3), nil)
end)

test("profession replacement removes old recipes while a partial read preserves them", function()
    local at = 1800000000
    local previous = { slot = 1, id = 197, observedAt = at }
    local current = {
        professions = { observedAt = at, values = { previous } },
        recipes = { [197] = { name = "Tailoring", values = { [1] = { name = "Thread", observedAt = at } } } },
    }
    local other = { slot = 2, id = 164, observedAt = at + 1 }
    addon.Profile.merge(current, {
        professions = { observedAt = at + 1, values = { other } },
    }, true, at + 1)
    assert(current.recipes[197])
    local retired = current.recipes[197]
    addon.Profile.merge(current, {
        professions = {
            observedAt = at + 2,
            values = {
                { slot = 1, id = 165, observedAt = at + 2 },
                { slot = 2, id = 164, observedAt = at + 2 },
            },
        },
        recipes = { [197] = retired },
    }, true, at + 2)
    equal(current.recipes[197], nil)
end)

test("a complete remote recipe read clears requirements that no longer apply", function()
    local at = 1800000000
    local function recipe(observedAt, output)
        return {
            [171] = {
                name = "Alchemy",
                values = { [5] = { name = "Elixir", observedAt = observedAt, output = output } },
            },
        }
    end
    local current = {
        recipes = recipe(
            at,
            { item = 9, requirements = { { name = "Alchemy Lab" } }, requirementsKnown = true }
        ),
    }
    addon.Profile.merge(
        current,
        { recipes = recipe(at + 1, { item = 9, requirementsKnown = true }) },
        false,
        at + 1
    )
    equal(current.recipes[171].values[5].output.requirements, nil)
    addon.Profile.merge(current, {
        recipes = recipe(
            at + 2,
            { item = 9, requirements = { { name = "Alchemy Lab" } }, requirementsKnown = true }
        ),
    }, false, at + 2)
    addon.Profile.merge(current, { recipes = recipe(at + 3, { item = 9 }) }, false, at + 3)
    equal(current.recipes[171].values[5].output.requirements[1].name, "Alchemy Lab")
end)

test("large recipe catalogs retain every observation across bounded profile pages", function()
    local codec, now = addon.ProfileCodec, 1800000000
    local profile, values = { recipes = {} }, {}
    profile.recipes[164] = { name = "Fixture skill", values = values }
    for id = 1, 500 do
        values[id] = { name = string.rep("é", 75) .. id, observedAt = now - id }
    end
    local function roundTrip()
        local received, offset, pages, bytes = {}, nil, 0, 0
        repeat
            local body = assert(codec.encode(profile, nil, offset, nil))
            assert(#body <= codec.maxBytes)
            local packet = assert(codec.decode(body, now))
            assert(not packet.nextOffset or packet.nextOffset > (offset or 0))
            offset, packet.nextOffset = packet.nextOffset, nil
            addon.Profile.merge(received, packet, true, now + pages)
            pages, bytes = pages + 1, bytes + #body
        until not offset or pages >= 16
        assert(pages > 1 and not offset)
        equal(received.recipes[164].name, profile.recipes[164].name)
        for id, old in pairs(values) do
            local actual = received.recipes[164].values[id]
            equal(actual.name, old.name)
            equal(actual.observedAt, old.observedAt)
        end
        return bytes
    end
    roundTrip()
    equal(codec.decode("B|1800000000|LEADER|-|", now), nil)
    -- The pre-3.0 uncompressed recipe row is no longer part of the format.
    equal(codec.decode("R|164|1|1800000000|X|Y|7|1|2|1:a9||0", now), nil)
    equal(codec.decode("r|1||Unknown", now), nil)
end)

test("profile transport retries the V request and ignores pre-3.0 requests", function()
    local world = World.new()
    local a = world:connect(world:player("First", 1))
    local b = world:connect(world:player("Second", 6))
    world:step(4)
    local at = a.platform:serverTime()
    local profile = addon.Store.profile(a.db, a.identity.key, a.character, true)
    profile.recipes = {
        [164] = {
            name = "Blacksmithing",
            values = {
                [1] = { name = "Fixture recipe", observedAt = at },
            },
        },
    }
    local requests = {}
    world.drop = function(packet)
        local mode = packet.prefix == addon.ProfileSync.prefix and packet.message:match("^(%u)|%x+|")
        if mode and mode ~= "D" and mode ~= "B" then
            requests[#requests + 1] = mode
            -- Lose the first request: the requester retries with the same format.
            return #requests == 1
        end
    end
    b.profiles:requestMemberProfile(a.character)
    world:step(50)
    equal(table.concat(requests, ","), "V,V")
    local remote = assert(b.profiles:memberProfile(a.character))
    equal(remote.recipes[164].values[1].name, "Fixture recipe")
    -- A `Q` or `C` request from a client older than the minimum gets no reply.
    local sync, sent = a.profiles.transport, 0
    local send = sync.callbacks.send
    sync.callbacks.send = function(...)
        sent = sent + 1
        return send(...)
    end
    local now = a.platform:time()
    sync:receive(("Q|%s|%s|0"):format(string.rep("a", 16), a.character), b.character, now)
    sync:receive(("C|%s|%s|0"):format(string.rep("b", 16), a.character), b.character, now)
    equal(#sync.replies, 0)
    equal(sync.outgoing, nil)
    equal(sent, 0)
    sync.callbacks.send = send
end)

test("a rejected hash or renamed guild blocks data while preserving the current native partition", function()
    local world = World.new()
    local player = world:player("Alpha", 6)
    local core = world:connect(player, nil, false)
    world:step(1)
    equal(core.reason, "needsHash")
    assert(not next(core.db.guilds))
    core.settings.guildHash = core:hash()
    core:invalidate(true)
    world:step(1)
    local key = core.identity.key
    world.guildName = "Renamed Fixture"
    core:invalidate(true)
    world:step(1)
    equal(core.reason, "hashMismatch")
    assert(core.db.guilds[key].members[player.guid])
    assert(not core:transportReady())
end)

test("roster loading and prefix enum failures recover without a visible chat fallback", function()
    local world = World.new()
    local player = world:player("Alpha", 6)
    player.rosterDelayed = true
    player.registerCode = 2
    local core = world:connect(player)
    world:step(2)
    equal(core.state, "authorized")
    equal(core:ready(), false)
    assert(player.rosterRequests > 0)
    player.rosterDelayed = false
    core:invalidate(false)
    world:step(2)
    assert(core:ready())
    equal(core.registered, false)
    equal(#world.traffic, 0)
    player.registerCode, player.alreadyRegistered = 1, true
    world:step(34)
    assert(core:transportReady())
    assert(#world.traffic > 0)
end)

test("the roster tells the zone of who is online, and a new zone is no new roster", function()
    local world = World.new()
    local player, mate, gone = world:player("Alpha", 1), world:player("Beta", 6), world:player("Gone", 6)
    player.presence, mate.presence, gone.presence = 1, 4, 3
    player.zone, mate.zone, gone.zone = "Orgrimmar", "Tanaris", "Durotar"
    local core = world:connect(player)
    world:step(2)
    local roster, revision = core.roster, core.upgrades.revision
    local function zones(expected)
        core:rosterChanged(false)
        world:step(1)
        local found = {}
        for index, row in ipairs({ player, mate, gone }) do
            found[index] = tostring(core.roster.members[row.guid].zone)
        end
        equal(table.concat(found, ", "), expected)
        equal(core.roster, roster)
        equal(core.upgrades.revision, revision)
    end
    zones("Orgrimmar, Tanaris, nil")
    mate.zone = "Winterspring"
    zones("Orgrimmar, Winterspring, nil")
    -- What the client hides, or what is no name, is no zone.
    world.secret = {}
    mate.zone = world.secret
    zones("Orgrimmar, nil, nil")
    player.zone, mate.zone = 14, ""
    zones("nil, nil, nil")
    -- The older list answers when the community one names no zone at all.
    local old = { { "Tanaris", mate }, { "Durotar", gone }, { "Orgrimmar", player } }
    core.platform.api.GetGuildRosterInfo = function(index)
        local zone, row = old[index][1], old[index][2]
        return row.name,
            "Rank",
            5,
            60,
            "Class",
            zone,
            nil,
            nil,
            true,
            0,
            "CLASS",
            0,
            0,
            false,
            false,
            4,
            row.guid
    end
    zones("Orgrimmar, Tanaris, nil")
    core.platform.api.GetGuildRosterInfo = function()
        error("refused")
    end
    zones("nil, nil, nil")
end)

test("the guild list is asked for once in the seconds given", function()
    local world = World.new()
    local player = world:player("Alpha", 1)
    local core = world:connect(player)
    world:step(2)
    local asked = player.rosterRequests or 0
    for _, now in ipairs({ 5000, 5010, 5029, 5030, 5031 }) do
        core:askRoster(now, 30)
    end
    equal(player.rosterRequests, asked + 2)
end)

test("normal roster events keep the active session and precise authority updates", function()
    local world = World.new()
    world:connect(world:player("Leader", 1))
    local officer = world:player("Officer", 3)
    local core = world:connect(officer)
    world:step(2)
    local session, roster = core.sync, core.roster
    core:rosterChanged()
    core:rosterChanged()
    equal(core.roster, roster)
    assert(core.policy:can("moderatePublic"))
    equal(core.sync, session)
    officer.order = 6
    core:rosterChanged()
    equal(core.policy:can("moderatePublic"), false)
    equal(core.sync, session)
end)

test("feature publications survive reload and drain fairly under mixed traffic", function()
    local world = World.new()
    local player = world:player("Sender", 1)
    local core = world:connect(player)
    local receiver = world:connect(world:player("Peer", 6))
    world:step(3)
    local calendar, groups = core.calendar.transport, core.groups.transport
    local calendarPrefix, groupsPrefix = calendar.codec.prefix, groups.codec.prefix
    for index = 1, 12 do
        assert(calendar:enqueue({ "fixture:" .. index }))
        assert(groups:enqueue({ "fixture:" .. index }))
    end
    local saved = core.db
    world:connect(player, saved)
    world:step(25)
    local seen, first = {}, {}
    for index, row in ipairs(world.traffic) do
        if row.from == player and row.message:match("^fixture:") then
            seen[row.prefix] = (seen[row.prefix] or 0) + 1
            first[row.prefix] = first[row.prefix] or index
        end
    end
    equal(seen[calendarPrefix], 12)
    equal(seen[groupsPrefix], 12)
    assert(math.abs(first[calendarPrefix] - first[groupsPrefix]) < 10)
    assert(receiver:transportReady())
end)

test("Forever verifies the roster and discovers peers with an empty normalized realm", function()
    local world = World.new()
    local first, second = world:player("Alpha", 1), world:player("Beta", 6)
    local a, b = world:connect(first), world:connect(second)
    world:step(32)
    assert(a:ready() and b:ready())
    equal(a.policy:manage(), nil)
    equal(a.sync.peerCount, 1)
    equal(b.sync.peerCount, 1)
    equal(addon.RosterReader.resolve(a.roster, "Beta"), nil)
end)

test("chat sender resolution rejects outsiders, ambiguous short names and hidden values", function()
    local world = World.new()
    local p = world:player("Alpha", 6)
    local localMember = world:player("Beta Fixture", 5)
    local remoteMember = world:player("Beta Other", 6)
    local core = world:connect(p)
    world:step(1)
    equal(addon.RosterReader.resolve(core.roster, "Beta"), nil)
    equal(addon.RosterReader.resolve(core.roster, "bETA-fixture").guid, localMember.guid)
    equal(addon.RosterReader.resolve(core.roster, "Beta-Other").guid, remoteMember.guid)
    world.secret = {}
    equal(core.platform:plain(world.secret), nil)
    core:receive(
        addon.prefix,
        core.release:encode(addon.Wire.encode("H", "aabbccddeeff0000")),
        "GUILD",
        "Outsider"
    )
    equal(core.sync.heard, 0)
    world:player("Beta-Fixture", 6)
    core:invalidate(false)
    world:step(1)
    equal(addon.RosterReader.resolve(core.roster, "Beta Fixture"), nil)
    equal(core.roster.members[localMember.guid].target, nil)
end)

test("shared fragment assembly handles sender limits, duplicates, integrity and idle expiry", function()
    local buffer = addon.FragmentBuffer.new(2, 1)
    local digest = addon.sha256("AB"):sub(1, 16)
    local wrong = addon.sha256("XY"):sub(1, 16)
    equal(buffer:push("one", "alice", digest, 2, 2, "B", 0), nil)
    equal(buffer:push("two", "alice", digest, 1, 2, "A", 1), nil)
    equal(buffer:push("three", "bob", digest, 1, 2, "A", 1), nil)
    equal(buffer:push("four", "carol", digest, 1, 2, "A", 1), nil)
    equal(buffer:push("one", "alice", wrong, 1, 2, "A", 2), nil)
    equal(buffer:push("one", "alice", digest, 1, 2, "A", 3), "AB")
    equal(buffer:push("two", "alice", digest, 2, 2, "B", 4), nil)
    equal(buffer:push("four", "carol", digest, 2, 2, "B", 4), nil)
    equal(buffer:push("three", "bob", digest, 2, 2, "X", 5), nil)
    equal(buffer:push("four", "carol", digest, 2, 2, "B", 5), nil)
    equal(buffer:push("four", "carol", digest, 1, 2, "A", 6), "AB")
    equal(buffer:push("two", "alice", digest, 2, 2, "B", 48), nil)
    equal(buffer:push("two", "alice", digest, 1, 2, "A", 49), nil)
    equal(buffer:push("two", "alice", digest, 2, 2, "B", 50), "AB")
end)

test("strict wire rejects truncated, oversized, private-channel and incompatible packets", function()
    local Wire = addon.Wire
    local nonce = "0123456789abcdef"
    local policy = assert(Wire.packPolicy({
        kind = "A",
        revision = 4294967295,
        at = 4294967295,
        ranks = {
            string.rep("a", 16),
            string.rep("b", 16),
            string.rep("c", 16),
            string.rep("d", 16),
            string.rep("e", 16),
        },
        caps = "335453",
    }))
    assert(#Wire.encode("W", nonce, policy.raw) <= Wire.maxBytes)
    for _, sample in ipairs({
        { Wire.encode("W", nonce), "GUILD" },
        { Wire.encode("P", nil, policy.raw), "WHISPER" },
        { Wire.encode("H", nonce, policy.raw), "GUILD" },
        { "1|2|O|" .. nonce, "GUILD" },
        { "1|2|D|" .. nonce, "WHISPER" },
        { "1|2|P|M|1|1800000000|-|-,-,-,-,-|335453", "GUILD" },
        { "1|2|H|" .. nonce .. "|trailer", "GUILD" },
        { "1|2|H|" .. nonce:sub(2), "GUILD" },
        { "1|2|H|" .. nonce .. "\0", "GUILD" },
        { string.rep("x", Wire.maxBytes + 1), "GUILD" },
        { "1|2|P|A|00|1800000000|-|-,-,-,-,-|335453", "GUILD" },
        { "1|2|P|A|1|1800000000|-|-,-,-,-,-|999999", "GUILD" },
        { "1|2|P|A|1|1800000000|Player-1-00000001|-,-,-,-,-|335453", "GUILD" },
    }) do
        local kind, why = Wire.decode(unpack(sample))
        equal(kind, nil)
        equal(why, "invalid")
    end
    local kind, why = Wire.decode("2|2|H|" .. nonce, "GUILD")
    equal(kind, nil)
    equal(why, "incompatible")
    equal(Wire.decode(Wire.encode("W", nonce, policy.raw), "WHISPER"), "W")
    equal(Wire.decode(Wire.encode("B", nonce), "GUILD"), "B")
end)

test("three ordinary clients discover each other with bounded traffic and no officer", function()
    local world = World.new()
    world:player("Leader", 1)
    local clients = {}
    for i = 1, 3 do
        clients[i] = world:connect(world:player("Member" .. i, 6))
    end
    world:step(48)
    for _, core in ipairs(clients) do
        equal(core.sync.peerCount, 2)
        assert(core.policy.record == nil and not core.policy:can("managePolicy"))
    end
    local hellos, others = 0, 0
    for _, packet in ipairs(world.traffic) do
        assert(not packet.message:find("Player", 1, true))
        assert(not packet.message:find("Fixture", 1, true))
        if packet.prefix == addon.prefix and packet.message:find("|H|", 1, true) then
            hellos = hellos + 1
        elseif packet.prefix == addon.prefix and not packet.message:find("|W|", 1, true) then
            others = others + 1
        end
    end
    equal(hellos, 3)
    equal(others, 0)
end)

test("the read-only roster limits native-only rows to the administrator", function()
    local world = World.new()
    local chief = world:player("Zeno Chief", 1)
    local capt = world:player("Livia Captain", 3)
    local recruit = world:player("Aldo Recruit", 6)
    local officer = world:connect(capt)
    local regular = world:connect(recruit)
    chief.presence, capt.presence, recruit.presence = 3, 4, 2
    world:step(1)
    -- A Capitano without administrator powers sees only detected clients.
    local _, officerFull = officer:visibleMembers()
    equal(officerFull, false)
    equal(officer.policy:can("guildDiagnostics"), false)
    world:administrator(capt)
    officer:invalidate(false)
    world:step(1)

    local all, full = officer:visibleMembers()
    equal(full, true)
    equal(#all, 3)
    equal(all[1].target, recruit.name)
    equal(all[1].presence, "memberStatusMobile")
    equal(all[2].rankLabel, "Native officer")
    equal(all[2].presence, "memberStatusOnline")
    equal(all[3].presence, "memberStatusOffline")

    local limited, hasFull = regular:visibleMembers()
    equal(hasFull, false)
    equal(#limited, 1)
    equal(limited[1].guid, recruit.guid)
    regular.sync:seen(capt.guid, world.now)
    limited = regular:visibleMembers()
    equal(#limited, 2)
    equal(limited[2].guid, capt.guid)
    capt.presence = 99
    officer:invalidate(false)
    world:step(1)
    all = officer:visibleMembers()
    equal(all[2].presence, "memberStatusUnknown")

    addon.administratorName = "Someone Else"
    officer:invalidate(false)
    equal(officer:visibleMembers(), nil)
    world:step(1)
    local after, hasFullAfter = officer:visibleMembers()
    equal(hasFullAfter, false)
    for _, member in ipairs(after) do
        assert(member.guid ~= chief.guid)
    end

    recruit.guild = nil
    equal(regular:visibleMembers(), nil)
end)

test(
    "relative last online uses the largest known unit and respects presence and restricted values",
    function()
        local world = World.new()
        local leader = world:connect(world:administrator(world:player("Leader", 1)))
        local older = world:player("Aldo Old", 6)
        older.presence, older.lastOnlineYear, older.lastOnlineDay, older.lastOnlineHour = 3, 0, 2, 5
        local recent = world:player("Bea Recent", 6)
        recent.presence, recent.lastOnlineYear, recent.lastOnlineHour = 3, 0, 0
        local unknown = world:player("Cora Missing", 6)
        unknown.presence, unknown.lastOnlineHour = 3, 1
        local online = world:player("Dario Online", 6)
        online.presence, online.lastOnlineYear, online.lastOnlineHour = 1, 0, 2
        world.secret = {}
        local hidden = world:player("Eva Hidden", 6)
        hidden.presence, hidden.lastOnlineYear, hidden.lastOnlineDay, hidden.lastOnlineHour =
            3, 0, world.secret, 3
        world:step(1)
        local rows = leader:visibleMembers()
        equal(rows[1].lastOnline.unit, "days")
        equal(rows[1].lastOnline.value, 2)
        equal(rows[2].lastOnline.unit, "recent")
        equal(rows[3].lastOnline, nil)
        equal(rows[4].lastOnline, nil)
        equal(rows[5].lastOnline, nil)
    end
)

test("six verified native ranks grant default roles before a policy is saved", function()
    local world = World.new()
    local players, clients = {}, {}
    for order = 1, 6 do
        players[order] = world:player("Member" .. order, order)
        clients[order] = world:connect(players[order])
    end
    world:step(2)
    for order, core in ipairs(clients) do
        equal(core.policy:role(), order)
        equal(core.policy.record, nil)
        equal(core.policy:can("createEvent"), order <= 5)
        equal(core.policy:can("moderatePublic"), order <= 3)
        -- Diagnostics and configuration belong to the administrator alone.
        equal(core.policy:can("guildDiagnostics"), false)
        equal(core.policy:manage(), nil)
    end
    players[3].order = 6
    clients[3]:invalidate(false)
    world:step(1)
    equal(clients[3].policy:role(), 6)
    equal(clients[3].policy:can("moderatePublic"), false)

    players[5].rankCount = 7
    clients[5]:invalidate(false)
    world:step(1)
    equal(clients[5].policy:role(), 6)
    equal(clients[5].policy:can("createEvent"), false)

    equal(clients[1].policy:mapRank(5, 0), "policyInvalid")
    equal(clients[2].policy:defaultRanks(), "policyInvalid")
end)

test("only the administrator configures permissions and may widen or narrow them", function()
    local world = World.new()
    local pAdmin = world:administrator(world:player("Muzio Visconti", 3))
    local pMaster = world:player("Leader", 1)
    local pMember = world:player("Member", 6)
    local pAlt = world:player("Muzio Visconte", 6)
    local admin, leader = world:connect(pAdmin), world:connect(pMaster)
    local member, alt = world:connect(pMember), world:connect(pAlt)
    world:step(2)
    equal(admin.policy:manage(), "administrator")
    equal(leader.policy:manage(), nil)
    equal(member.policy:defaultRanks(), "policyInvalid")
    equal(leader.policy:defaultRanks(), "policyInvalid")
    equal(alt.policy:changeCapability("createEvent", 6), "policyInvalid")
    equal(admin.policy:defaultRanks(), "policySaved")
    world:step(4)
    assert(member.policy.record.revision >= 1)
    equal(member.policy:can("createEvent"), false)
    -- Widening past the defaults is an administrator power.
    equal(admin.policy:changeCapability("createEvent", 6), "policySaved")
    equal(admin.policy:changeCapability("moderatePublic", 1), "policySaved")
    equal(admin.policy:changeCapability("guildDiagnostics", 6), "policyInvalid")
    equal(admin.policy:changeCapability("createEvent", 7), "policyInvalid")
    equal(admin.policy:changeCapability("unknown", 3), "policyInvalid")
    world:step(6)
    for _, core in ipairs({ admin, leader, member, alt }) do
        assert(core.policy.record.revision >= 3)
        equal(core.policy.record.caps, "036251")
        equal(core.policy:source(), "administrator")
    end
    assert(member.policy:can("createEvent"))
    equal(admin.policy:can("moderatePublic"), false)
    assert(leader.policy:can("moderatePublic"))
    assert(admin.policy:can("guildDiagnostics"))
    equal(leader.policy:can("guildDiagnostics"), false)

    -- A forwarded record or one authored by the leader or an alt is rejected.
    member:receive(
        addon.prefix,
        leader.release:encode(addon.Wire.encode("P", nil, admin.policy.record.raw)),
        "GUILD",
        "Leader-Fixture"
    )
    equal(member.sync.rejected, 1)
    local forged = assert(addon.Wire.packPolicy({
        kind = "A",
        revision = 9,
        at = admin.policy.record.at,
        ranks = admin.policy.record.ranks,
        caps = "066666",
    }))
    equal(member.policy:apply(pAlt.guid, forged), "rejected")
    equal(member.policy:apply(pMaster.guid, forged), "rejected")
    equal(member.policy:apply(pAdmin.guid, admin.policy.record), "stale")
    assert(member.policy.record.revision >= 3)

    -- Without the administrator in the roster the policy in force stays and nobody edits it.
    pAdmin.guild = nil
    member:invalidate(false)
    leader:invalidate(false)
    world:step(2)
    assert(member.policy:can("createEvent"))
    assert(member.policy.record.revision >= 3)
    equal(leader.policy:changeCapability("createEvent", 1), "policyInvalid")
    equal(member.policy:apply(pAdmin.guid, forged), "rejected")
end)

test(
    "what the administrator decides after a new installation holds for who has the older decisions",
    function()
        local world = World.new()
        local muzio = world:administrator(world:player("Muzio Visconti", 3))
        local leader, member = world:player("Leader", 1), world:player("Member", 5)
        local admin = world:connect(muzio)
        world:connect(leader)
        world:connect(member)
        world:step(20)
        for rank = 2, 5 do
            equal(admin.policy:changeCapability("createEvent", rank), "policySaved")
            world:step(6)
        end
        equal(member.core.policy.record.caps, admin.policy.record.caps)
        world:logout(muzio)
        world:step(60)
        muzio.presence = 1
        admin = world:connect(muzio)
        world:step(60)
        equal(admin.policy:changeCapability("createEvent", 3), "policySaved")
        world:step(20)
        equal(member.core.policy.record.caps, admin.policy.record.caps)
        equal(member.core.policy:can("createEvent"), false)
    end
)

test("the debug role picker is opt-in and never replaces native policy authorities", function()
    local world = World.new()
    local leader = world:connect(world:player("Leader", 1))
    local player = world:player("Muzio Visconti", 2)
    local tester = world:connect(player)
    local observer = world:connect(world:player("Observer", 6))
    world:step(3)
    equal(leader.policy:manage(), nil)
    equal(tester.policy:role(), 2)
    equal(tester.policy:manage(), "administrator")
    if not addon.DebugRole then
        return
    end
    local Debug = addon.DebugRole
    local page = addon.AdminView.new(tester)
    equal(page:refreshAccess(), true)
    equal(Debug.set(observer, 1), false)
    equal(Debug.set(tester, 1), true)
    equal(tester.policy:role(), 1)
    -- The administration page is hidden during a role preview.
    equal(page:refreshAccess(), false)
    -- A preview shows an ordinary member's view; real authority is unchanged.
    equal(tester.policy:displayCan("managePolicy"), false)
    equal(tester.policy:can("managePolicy"), true)
    equal(observer.policy.record, nil)
    equal(Debug.set(tester, 6), true)
    equal(tester.policy:displayCan("createEvent"), false)
    equal(Debug.set(tester, 0), true)
    equal(tester.policy:role(), 2)
    equal(Debug.set(tester, 1), true)
    local debugBuild = addon.debugBuild
    addon.debugBuild = false
    equal(tester.policy:role(), 2)
    equal(Debug.set(tester, 1), false)
    addon.debugBuild = debugBuild
    world:player("Muzio-Visconti", 6)
    tester:rosterChanged()
    world:step(2)
    equal(Debug.get(tester), nil)
    equal(Debug.set(tester, 1), false)
    -- An ambiguous administrator name grants nothing.
    equal(tester.policy:manage(), nil)
end)

test("stored native leader records are discarded and only administrator records apply", function()
    local world = World.new()
    local leaderPlayer = world:player("Leader", 1)
    local observerPlayer = world:player("Observer", 6)
    local adminPlayer = world:administrator(world:player("Muzio Visconti", 4))
    local observer = world:connect(observerPlayer)
    world:step(2)
    local at = observer.platform:serverTime()
    local ranks = observer.roster.automaticRanks
    -- A leader record saved by a development build of the previous major.
    local db = copy(observer.db)
    for _, guild in pairs(db.guilds) do
        guild.master = {
            actor = leaderPlayer.guid,
            raw = "M|2|" .. at .. "|-|" .. table.concat(ranks, ",") .. "|335443",
        }
        guild.deputy = { actor = leaderPlayer.guid, raw = "V|1|1|-|-|000000" }
    end
    observer = world:connect(observerPlayer, db, false)
    world:step(2)
    for _, guild in pairs(observer.db.guilds) do
        equal(guild.master, nil)
        equal(guild.deputy, nil)
    end
    equal(observer.policy:source(), "defaults")
    equal(observer.policy:caps(), addon.Permissions.defaultCaps)
    equal(addon.Wire.unpackPolicy("M|2|" .. at .. "|-|" .. table.concat(ranks, ",") .. "|335443"), nil)

    local admin = world:connect(adminPlayer, nil)
    world:step(2)
    equal(admin.policy:changeCapability("createEvent", 6), "policySaved")
    equal(admin.policy.record.caps, "036253")
    world:step(6)
    equal(observer.policy:source(), "administrator")
    assert(observer.policy:can("createEvent"))
    local future = assert(addon.Wire.packPolicy({
        kind = "A",
        revision = 9,
        at = at + 900,
        ranks = ranks,
        caps = "000000",
    }))
    equal(observer.policy:apply(adminPlayer.guid, future), "rejected")
end)

test("an offline member restores policy from its author and preserves it across reload", function()
    local world = World.new()
    local native = world:administrator(world:player("Muzio Visconti", 1))
    local delayed = world:player("Regular", 5)
    local leader = world:connect(native)
    world:step(2)
    equal(leader.policy:defaultRanks(), "policySaved")
    world:step(27)
    local regular = world:connect(delayed)
    world:step(48)
    assert(regular.policy.record.revision >= 1)
    assert(regular.policy:can("createEvent") and not regular.policy:can("createRestrictedEvent"))
    assert(regular.sync.peerCount > 0)
    native.core = nil
    regular = world:connect(delayed, copy(regular.db), false)
    world:step(3)
    assert(regular.policy.record.revision >= 1)
    assert(regular.policy:can("createEvent"))
end)

test("throttling uses a bounded backoff and membership loss cancels queued outbound work", function()
    local world = World.new()
    local p = world:player("Alpha", 6)
    local blocks = 0
    world.sendResult = function(packet)
        if packet.prefix == addon.prefix then
            blocks = blocks + 1
            return blocks <= 2 and 3 or 0
        end
    end
    local core = world:connect(p)
    world:step(22)
    equal(blocks, 3)
    local sent = 0
    for _, packet in ipairs(world.traffic) do
        if packet.prefix == addon.prefix then
            sent = sent + 1
        end
    end
    equal(sent, 1)
    local traffic = #world.traffic
    core:discover()
    p.guild = nil
    world:step(45)
    equal(#world.traffic, traffic)
    equal(core.state, "denied")
    equal(core.sync, nil)
end)

test("normal builds show every page and Diagnostics only to the administrator", function()
    local debugBuild, active = addon.debugBuild, addon.activeCore
    addon.debugBuild = false
    for _, page in ipairs({ "crafting", "upgrades", "overview", "notifications" }) do
        equal(addon.pageAvailable(page), true)
    end
    local admin = false
    addon.activeCore = {
        localAdministrator = function()
            return admin
        end,
    }
    equal(addon.pageAvailable("diagnostics"), false)
    admin = true
    equal(addon.pageAvailable("diagnostics"), true)
    addon.activeCore = nil
    equal(addon.pageAvailable("diagnostics"), false)
    addon.debugBuild = true
    equal(addon.pageAvailable("diagnostics"), true)
    addon.debugBuild, addon.activeCore = debugBuild, active
    -- Before the roster loads, the character's own name decides.
    local name = "Muzio Visconti"
    local core = setmetatable({
        platform = {
            api = {
                UnitName = function()
                    return name
                end,
            },
            read = function(_, method, ...)
                return method(...)
            end,
        },
    }, { __index = addon.Core })
    local previous = addon.administratorName
    addon.administratorName = "Muzio Visconti"
    equal(core:localAdministrator(), true)
    name = "Altro Giocatore"
    equal(core:localAdministrator(), false)
    addon.administratorName = previous
end)

test("technical faults stay in a per-character log outside the notification center", function()
    local settings = {}
    local log, notify = addon.TechnicalLog, addon.Notifications
    local guid = "Player-100-00000001"
    assert(log.record(settings, guid, "chat", 100))
    assert(log.record(settings, guid, "chat", 110))
    equal(#log.list(settings, guid, 110), 1)
    equal(log.list(settings, guid, 110)[1].count, 2)
    equal(#log.list(settings, "Player-100-00000002", 110), 0)
    assert(log.record(settings, guid, "send", 130))
    assert(log.record(settings, guid, "chat", 140))
    equal(#log.list(settings, guid, 140), 3)
    -- Past the merge window the same fault adds a row.
    assert(log.record(settings, guid, "chat", 140 + log.merge))
    equal(#log.list(settings, guid, 140 + log.merge), 4)
    equal(log.record(settings, guid, "unknown", 500), false)
    equal(notify.list(settings, guid, 500)[1], nil)
    local lines = log.lines(settings, guid, 500)
    equal(lines[1], addon.L.technicalLogHeading:format(4))
    assert(lines[2]:find(addon.L.technicalLogKinds.chat, 1, true))
    assert(lines[5]:find(addon.L.technicalLogKinds.chat .. " (×2)", 1, true))
    for i = 1, log.limit + 5 do
        log.record(settings, guid, i % 2 == 0 and "send" or "access", 1000 + i)
    end
    equal(#settings.technicalLog[guid], log.limit)
    equal(#log.list(settings, guid, 1000 + log.retention + log.limit + 6), 0)
    equal(log.lines({}, guid, 500)[2], addon.L.technicalLogEmpty)
    -- Retired technical notices are dropped from saved history.
    settings.notices = { [guid] = { { key = "noticeAccess", at = 400 }, { key = "noticeEvent", at = 400 } } }
    notify.migrate(settings, 500)
    equal(#settings.notices[guid], 1)
    equal(settings.notices[guid][1].key, "noticeEvent")
end)

test("100 simulated guild members stay within queue limits during simultaneous login", function()
    local world = World.new()
    for i = 1, 100 do
        world:connect(world:player("Member" .. i, 6))
    end
    world:step(65)
    local hellos, beacons, withPeers = 0, 0, 0
    for _, packet in ipairs(world.traffic) do
        if packet.message:find("|H|", 1, true) then
            hellos = hellos + 1
        elseif packet.prefix == addon.prefix and packet.message:find("|B|", 1, true) then
            beacons = beacons + 1
        end
    end
    for _, player in ipairs(world.players) do
        if player.core.sync.peerCount > 0 then
            withPeers = withPeers + 1
        end
    end
    equal(hellos, 100)
    print(
        ("SIM 100 clients: %d HELLO, %d beacons, %d packets, %d clients confirmed a peer, max queue %d"):format(
            hellos,
            beacons,
            #world.traffic,
            withPeers,
            world.maxQueue
        )
    )
    assert(beacons <= hellos * 3)
    assert(world.maxQueue <= 40)
    assert(withPeers >= 90)
    world:step(115)
    local burst, mark = #world.traffic, world.now
    world:step(600)
    local idle = world:count(mark)
    local late = world:player("Late", 6)
    world:setPresence(late, 1)
    world:connect(late)
    mark = world.now
    world:step(60)
    local login = world:count(mark)
    equal(late.core.sync.peerCount, 100)
    print(
        ("SIM 100 clients: login wave %d packets, idle %d packets in 10 min, one late login %d packets"):format(
            burst,
            idle,
            login
        )
    )
    equal(idle, 0)
    -- One question for each service that was away, "Lo voglio" and the evenings of the raids
    -- included.
    assert(login <= 113)
end)

test("sparse bank changes invalidate negative observations without discarding known items", function()
    local world = World.new()
    local core = world:connect(world:player("Collector", 1))
    world:step(2)
    local private = core.private
    private:enter()
    local record = private.sessionRecord
    local observedAt = core.platform:serverTime()
    local containers = { [8] = { slots = { [1] = { id = 13, count = 2 } } } }
    local old = { containers = containers, complete = true, observedAt = observedAt }
    record.bank = old
    private:bank(true)
    private:dirty("bank")
    private:bank(false)
    assert(record.bank ~= old)
    equal(record.bank.complete, false)
    equal(record.bank.containers, containers)
    equal(record.bank.observedAt, observedAt)
end)

test("failed refresh retains the verified view and pauses authority until the roster returns", function()
    local world = World.new()
    local player = world:administrator(world:player("Officer", 1))
    local core = world:connect(player)
    world:step(3)
    local roster, session = core.roster, core.sync
    player.rosterDelayed = true
    core:rosterChanged(false)
    world:step(2)
    equal(core.roster, roster)
    equal(core.sync, session)
    equal(core:verified(), true)
    equal(core:transportReady(), false)
    equal(core.policy:manage(), nil)
    assert(core:visibleMembers())
    player.rosterDelayed = false
    core:rosterChanged(false)
    world:step(2)
    equal(core.rosterStaleAt, nil)
    equal(core.sync, session)
    equal(core.policy:manage(), "administrator")
end)

test("unlearned professions require coherent evidence, then stay retired across compact sync", function()
    local world = World.new()
    local player = world:player("Artisan", 1)
    local core = world:connect(player)
    world:step(3)
    local at = core.platform:serverTime()
    local profession = { slot = 1, id = 171, name = "Alchemy", rank = 25, maximum = 75, observedAt = at - 5 }
    local previous = { observedAt = at - 5, values = { profession } }
    player.professionSlots = {}
    local api = core.platform.api
    api.C_SkillInfo.GetSkillLineInfoByID = function()
        return nil
    end
    equal(addon.ProfileReader.professions(core.platform, at, previous), nil)
    api.C_SkillInfo.GetSkillLineInfoByID = function(id)
        return { skillID = id, isHeader = false, rank = 0, maxRank = 0 }
    end
    local removed = assert(addon.ProfileReader.professions(core.platform, at, previous))
    local wire = addon.ProfileCodec.encode({
        professions = removed,
        combat = { observedAt = at, primary = 2, armor = { [8737] = true } },
    }, nil, 0, nil, true)
    local incoming = assert(addon.ProfileCodec.decode(wire, at))
    equal(incoming.combat.primary, 2)
    equal(incoming.combat.armor[8737], true)
    local profile = { professions = previous, recipes = { [171] = { values = {} } } }
    addon.Profile.merge(profile, incoming, true, at)
    equal(#profile.professions.values, 0)
    equal(profile.recipes[171], nil)
    equal(profile.retiredProfessions[171], at)
end)

test("queued profile replies extend the requester wait and preserve the original recipe page", function()
    local hits = {}
    local at = 1800000000
    local profile = { recipes = { [171] = { name = "Alchemy", values = {} } } }
    for id = 1, 1500 do
        profile.recipes[171].values[id] = { name = string.rep("a", 115), observedAt = at }
    end
    local owner, first, second = "Player-1-A", "Player-1-B", "Player-1-C"
    local firstTicket, secondTicket = string.rep("a", 16), string.rep("b", 16)
    local server = addon.ProfileSync.new({
        readLocal = function()
            return profile
        end,
        send = function(message, peer)
            hits[#hits + 1] = { peer, message }
            return "sent"
        end,
    })
    local requester = addon.ProfileSync.new({})
    local request = { peer = owner, ticket = secondTicket, count = 0, expires = 15, requestedAt = 0 }
    requester.requests = { request }
    server:reply(firstTicket, owner, 0, first, 0, true)
    server:reply(secondTicket, owner, 0, second, 0, true)
    server:tick(1, true)
    equal(hits[1][1], second)
    equal(hits[1][2], "B|" .. secondTicket)
    requester:receive(hits[1][2], owner, 1)
    assert(request.expires > 15)
    profile.recipes[171].values[1] = nil
    equal(server.sessions[first].profile.recipes[171].values[1].observedAt, at)
    for now = 2, 650 do
        server:tick(now, true)
    end
    local delivered = false
    for _, row in ipairs(hits) do
        if row[1] == second and row[2]:find("^D|" .. secondTicket) then
            delivered = true
        end
    end
    assert(delivered)
end)

test("the order and record queues share send turns and skip offline whispers", function()
    local now, sent = 1, {}
    local member = { presence = "memberStatusOffline" }
    local core = {
        guild = {},
        character = "Player-1-A",
        roster = { members = { ["Player-1-B"] = member } },
        platform = {
            serverTime = function()
                return 1800000000 + now
            end,
        },
        sendAddon = function(_, packet)
            sent[#sent + 1] = packet
            return "sent"
        end,
    }
    local box = addon.Outbox.new(core, "FIXTURE")
    assert(box:enqueue({ "private durable" }, "Player-1-B", "scoped"))
    assert(box:enqueue({ "publish 1", "publish 2" }, nil, "public"))
    local queue = { { packets = { "reply 1", "reply 2" }, position = 1 } }
    for tick = 1, 4 do
        now = tick
        assert(box:drain(queue, now))
    end
    equal(table.concat(sent, ","), "publish 1,reply 1,publish 2,reply 2")
    equal(#box.rows, 1)
    member.presence = "memberStatusOnline"
    now = 5
    assert(box:drain(queue, now))
    equal(sent[5], "private durable")
    equal(#box.rows, 0)
end)
