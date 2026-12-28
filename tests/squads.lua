-- The squad of the next raid (Squads): which event it is, what the player still
-- has to prepare, what is shared and how the totals are counted.
local addon, World, equal, test = ...
local Squads, Codec = addon.Squads, addon.ProfileCodec

local function guild()
    local world, cores = World.new(), {}
    for index, name in ipairs({ "Leader", "Healer", "Fighter" }) do
        local player = world:player(name, index)
        player.classID, player.level = 11, 60
        cores[index] = world:connect(player)
    end
    world:step(4)
    return cores[1], cores
end

local function raid(core, changes)
    local at, me = core.platform:serverTime(), core.character
    local event = {
        id = ("d"):rep(16),
        owner = me,
        actor = me,
        kind = "raid",
        title = "Prima uscita",
        location = "Onyxia's Lair",
        description = "",
        created = at - 1000,
        changed = at - 1000,
        revision = 1,
        start = at + 86400,
        cutoff = at + 86400,
        duration = 180,
        capacity = 20,
        minimum = 0,
        maximum = 0,
        tanks = 1,
        healers = 1,
        damage = 0,
        cancelled = false,
    }
    for key, value in pairs(changes or {}) do
        event[key] = value
    end
    local record = { current = event, responses = {}, decisions = {} }
    core.calendar:data(true)[addon.CalendarEvent.key(me, event.id)] = record
    return record
end

local function answer(core, record, guid, role, status)
    record.responses[guid] = {
        actor = guid,
        status = status or "C",
        role = role,
        at = core.platform:serverTime() - 100,
        revision = 1,
    }
end

local function profileOf(core)
    local profile = addon.Store.profile(core.db, core.identity.key, core.character, true)
    profile.combat = profile.combat or { observedAt = core.platform:serverTime() }
    return profile
end

test("squads: the goal is the next raid with a known place, by title or place", function()
    local core = guild()
    local squads, at = Squads.of(core), core.platform:serverTime()
    raid(core, { id = ("a"):rep(16), title = "Serata", location = "Orgrimmar" })
    equal(#squads:upcoming(at), 0)
    raid(core, { id = ("b"):rep(16), title = "The Barrow Deeps!", location = "", start = at + 500000 })
    raid(core)
    raid(core, { id = ("e"):rep(16), cancelled = true, start = at + 50 })
    raid(core, { id = ("f"):rep(16), kind = "dungeon", start = at + 60 })
    local rows = squads:upcoming(at)
    equal(#rows, 2)
    equal(rows[1].raid, "onyxiasLair")
    equal(rows[2].raid, "barrowDeeps")
end)

test("squads: the answers leave only with a signup and are forgotten after it", function()
    local core = guild()
    local squads, combat = Squads.of(core), profileOf(core).combat
    local record = raid(core)
    equal(squads:share(), false)
    equal(combat.readiness, nil)
    answer(core, record, core.character, "T", "N")
    equal(squads:share(), false)
    answer(core, record, core.character, "T", "U")
    local before = combat.observedAt
    equal(squads:share(), true)
    assert(combat.observedAt > before)
    equal(combat.readiness.onyxiasLair, 0)
    equal(combat.readiness.barrowDeeps, nil)
    -- Nothing new: nothing to send.
    equal(squads:share(), false)
    squads:guideOpened("onyxiasLair")
    equal(squads:share(), true)
    equal(combat.readiness.onyxiasLair, Squads.bits.guide)
    record.current.cancelled = true
    equal(squads:share(), true)
    equal(combat.readiness, nil)
end)

test("squads: potions count from five and pieces from the level of the raids", function()
    local core = guild()
    local squads, held, level = Squads.of(core), 4, 54
    local api = core.platform.api
    api.C_Item = api.C_Item or {}
    api.C_Item.GetItemCount = function(id)
        return id == 13457 and held or 0
    end
    local profile = profileOf(core)
    profile.equipment = {}
    for index = 1, 13 do
        profile.equipment[addon.EquipmentChoices.slots[index]] = { id = index, link = "item:" .. index }
    end
    core.upgrades.resolve = function()
        return { itemLevel = level, invType = "INVTYPE_HEAD" }
    end
    local function done()
        local result = {}
        for _, row in ipairs(squads:preparation("onyxiasLair")) do
            result[row.key] = row.done
        end
        return result
    end
    equal(done().supplies, false)
    equal(done().gear, false)
    held, level = 5, 55
    equal(done().supplies, true)
    equal(done().gear, true)
    -- Without an access to unlock that answer is always yes.
    equal(#squads:preparation("hyjalSummit"), 3)
    equal(Squads.has(squads:mask("hyjalSummit"), "access"), true)
end)

test("squads: the answers survive the wire", function()
    local core = guild()
    local combat = profileOf(core).combat
    combat.role = "TANK"
    combat.readiness = { onyxiasLair = 11, hyjalSummit = 0 }
    local at = core.platform:serverTime()
    local decoded = assert(Codec.decode(Codec.encode({ combat = combat }), at))
    equal(decoded.combat.readiness.onyxiasLair, 11)
    equal(decoded.combat.readiness.barrowDeeps, nil)
    equal(decoded.combat.readiness.hyjalSummit, 0)
end)

test("squads: totals count who confirmed, by missing answers", function()
    local core, cores = guild()
    local squads = Squads.of(core)
    local record = raid(core)
    answer(core, record, core.character, "T", "N")
    answer(core, record, cores[2].character, "H")
    answer(core, record, cores[3].character, "D")
    local function remote(index, mask)
        local profile = addon.Store.remoteProfile(core.guild, cores[index].character, true)
        profile.combat = { observedAt = 1, readiness = mask and { onyxiasLair = mask } or nil }
    end
    remote(2, 15)
    remote(3, 7)
    local at = core.platform:serverTime()
    local entry = squads:upcoming(at)[1]
    local team = squads:team(entry, at)
    equal(#team.rows, 2)
    equal(team.ready, 1)
    equal(team.close, 1)
    equal(team.checks.guide, 1)
    equal(team.checks.access, 2)
    equal(team.roles.T, 0)
    equal(team.rows[1].guid, cores[3].character)
    remote(3, 3)
    equal(squads:team(entry, at).behind, 1)
    remote(3, nil)
    equal(squads:team(entry, at).unknown, 1)
end)
