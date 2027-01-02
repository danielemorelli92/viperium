-- The squad of the next raid (Squads): which event it is, whose equipment can be
-- compared with the pre-raid list and how the totals are counted.
local addon, World, equal, test = ...
local Squads = addon.Squads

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

test("squads: totals count who confirmed and can be compared", function()
    local core, cores = guild()
    local squads = Squads.of(core)
    local record = raid(core)
    answer(core, record, core.character, "T", "N")
    answer(core, record, cores[2].character, "H")
    answer(core, record, cores[3].character, "D")
    local function fit(percent, gaps)
        return { state = "read", fit = { percent = percent, gaps = gaps } }
    end
    local at = core.platform:serverTime()
    local entry = squads:upcoming(at)[1]
    equal(squads:team(entry, at).average, nil)
    equal(squads:team(entry, at).rows[1].state, "reading")
    squads.fits[cores[2].character] = fit(95, { { slot = "HeadSlot", percent = 1.9 } })
    squads.fits[cores[3].character] = fit(70, {
        { slot = "Finger0Slot", percent = 9 },
        { slot = "Finger1Slot", percent = 8 },
        { slot = "HeadSlot", percent = 2 },
    })
    local team = squads:team(entry, at)
    equal(#team.rows, 2)
    equal(team.average, 82)
    equal(team.read, 2)
    equal(team.roles.T, 0)
    -- The lowest first; two rings of one member are one place to improve.
    equal(team.rows[1].guid, cores[3].character)
    equal(#team.slots, 2)
    equal(team.slots[1].name, addon.L.goalsSlots.Finger0Slot)
    equal(team.slots[1].count, 1)
    squads.fits[cores[2].character] = { state = "level" }
    team = squads:team(entry, at)
    equal(team.average, 70)
    equal(team.rows[2].state, "level")
end)

test("squads: one member at a time, again only after a change and a pause", function()
    local core, cores = guild()
    local squads, calls = Squads.of(core), 0
    local other = cores[2].character
    core.roster.members[other].level = 59
    core.upgrades.loadout = function()
        calls = calls + 1
        return { equipment = {} }
    end
    local guids = { core.character, other }
    equal(squads:advance(guids, 100), true)
    equal(squads:fit(core.character).state, "profile")
    equal(squads:fit(other).state, "reading")
    equal(squads:advance(guids, 100), true)
    equal(squads:fit(other).state, "level")
    equal(squads:advance(guids, 100), false)
    equal(calls, 1)
    core.upgrades.revision = core.upgrades.revision + 1
    equal(squads:advance(guids, 100 + Squads.pause - 1), false)
    equal(calls, 1)
    equal(squads:advance(guids, 100 + Squads.pause), false)
    equal(calls, 2)
end)

test("squads: the own equipment is read for the role signed up with", function()
    local core = guild()
    local squads, me = Squads.of(core), core.character
    equal(squads:ownRole(), nil)
    local asked = {}
    core.upgrades.loadoutOwned = function(_, _, mode)
        asked[#asked + 1] = mode or "active"
        return { equipment = {}, context = { scale = mode or "feralBear" } }
    end
    squads:advance({ me }, 100)
    equal(table.concat(asked, ","), "active")
    local record = raid(core)
    answer(core, record, me, "H")
    equal(squads:ownRole(), "H")
    asked = {}
    squads:advance({ me }, 102)
    equal(squads.fits[me].role, "H")
    assert(table.concat(asked, ","):find("HEALER", 1, true))
    -- Signed up as the build in play: nothing else to look for.
    asked = {}
    answer(core, record, me, "T")
    squads:advance({ me }, 104)
    equal(table.concat(asked, ","), "active")
end)

test("squads: the equipment a member shares counts before the worn pieces", function()
    local core, cores = guild()
    local squads, other = Squads.of(core), cores[2].character
    local profile = addon.Store.remoteProfile(core.guild, other, true)
    local asked = 0
    core.upgrades.loadout = function()
        asked = asked + 1
        return { equipment = {} }
    end
    local gaps = { { slot = "HeadSlot", id = 7, held = "bank", percent = 5 } }
    profile.combat = {
        observedAt = core.platform:serverTime(),
        gear = { state = "full", percent = 88, build = "feralBear", gaps = gaps },
    }
    equal(squads:advance({ other }, 100), true)
    equal(squads:fit(other).fit.percent, 88)
    equal(#squads:fit(other).fit.gaps, 1)
    profile.combat.gear = { state = "pvp" }
    core.upgrades.revision = core.upgrades.revision + 1
    squads:advance({ other }, 200)
    equal(squads:fit(other).state, "build")
    equal(asked, 0)
    -- An earlier version shares nothing: the worn pieces are compared here.
    profile.combat.gear = nil
    core.upgrades.revision = core.upgrades.revision + 1
    squads:advance({ other }, 300)
    equal(squads:fit(other).state, "profile")
    equal(asked, 1)
end)
