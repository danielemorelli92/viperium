-- What each one says of its accesses and of the raids begun this week (EntryShare,
-- RaidWeek), how it travels with the profile and who can enter a raid.
local addon, World, equal, test = ...
local Share, Week, Codec = addon.EntryShare, addon.RaidWeek, addon.ProfileCodec
local day = 86400

local function guild(count)
    local world, cores = World.new(), {}
    for index = 1, count or 1 do
        local player = world:player("Member" .. index, index)
        player.classID, player.level = 1, 60
        cores[index] = world:connect(player)
    end
    world:step(4)
    return cores[1], cores, world
end

-- The client's list of the raids begun: name, seconds left, whether it holds.
local function saved(core, rows)
    local api = core.platform.api
    api.GetNumSavedInstances = function()
        return #rows
    end
    api.GetSavedInstanceInfo = function(index)
        local row = rows[index]
        return row[1],
            index,
            row[2],
            9,
            row[3] ~= false,
            false,
            0,
            row.raid ~= false,
            40,
            "40",
            1,
            row[4] or 1
    end
end

local function through(entry, at)
    local body = Codec.encode({ combat = { observedAt = at, role = "TANK", entry = entry } })
    return assert(Codec.decode(body, at)).combat.entry
end

test("raid week: only what holds and is a raid of ours counts", function()
    local core = guild()
    local platform, at = core.platform, core.platform:serverTime()
    equal(Week.read(platform, at), nil)
    saved(core, {
        { "Onyxia's Lair", 3 * day },
        { "The Barrow Deeps", 2 * day, false },
        { "Hyjal Summit", 0 },
        { "Scholomance", day },
        { "Onyxia's Lair", 2 * day },
    })
    local weeks = Week.read(platform, at)
    equal(weeks.onyxiasLair.til, at + 3 * day)
    equal(weeks.onyxiasLair.lock, 1)
    equal(weeks.barrowDeeps, nil)
    equal(weeks.hyjalSummit, nil)
    saved(core, { { "Onyxia's Lair", 3 * day, raid = false } })
    equal(next(Week.read(platform, at)), nil)
    -- The client may hide a value, or the whole call.
    platform.api.GetSavedInstanceInfo = function()
        error("refused")
    end
    equal(next(Week.read(platform, at)), nil)
end)

test("raid week: nothing is known before the server answers, then the end stays still", function()
    local core = guild()
    local at = core.platform:serverTime()
    saved(core, {})
    equal(Week.own(core, nil, at), nil)
    -- What was said before holds meanwhile, until it expires.
    local known = { onyxiasLair = { til = at + day, lock = 77 }, hyjalSummit = { til = at - 1 } }
    equal(Week.own(core, known, at).onyxiasLair.til, at + day)
    equal(Week.own(core, known, at).onyxiasLair.lock, 77)
    equal(Week.own(core, known, at).hyjalSummit, nil)
    Week.arrived(core)
    equal(next(Week.own(core, known, at)), nil)
    saved(core, { { "Onyxia's Lair", day + 40 } })
    equal(Week.own(core, known, at).onyxiasLair.til, at + day)
    equal(Week.own(core, nil, at).onyxiasLair.til, at + day + 40)
end)

test("raid week: a raid begun with the guild is the one that goes on", function()
    local core = guild()
    local at, kept = core.platform:serverTime(), {}
    core.private = {
        record = function()
            return kept
        end,
    }
    saved(core, { { "The Barrow Deeps", 3 * day } })
    Week.arrived(core)
    equal(Week.own(core, nil, at).barrowDeeps.guild, nil)
    Week.mark(core, "barrowDeeps", at - 3600)
    equal(Week.own(core, nil, at).barrowDeeps.guild, true)
    -- The one of the week before says nothing of this one.
    Week.mark(core, "barrowDeeps", at - 5 * day)
    equal(Week.own(core, nil, at).barrowDeeps.guild, nil)
end)

test("raid week: what begins now ends on Wednesday morning, unless the client says it", function()
    local core = guild()
    local platform, Date = core.platform, addon.CalendarDate
    local at = platform:serverTime()
    local stop = Week.ends(platform, at)
    equal(stop > at and stop <= at + 7 * day, true)
    equal(select(6, Date.parts(Date.toRome(stop))), 3)
    equal(Week.ends(platform, stop) - stop, 7 * day)
    platform.api.C_DateAndTime = {
        GetSecondsUntilWeeklyReset = function()
            return 500
        end,
    }
    equal(Week.ends(platform, at), at + 500)
end)

test("entry share: the wire says yes or no, the steps and until when", function()
    local core = guild()
    local at = core.platform:serverTime()
    local entry = through({
        access = {
            onyxia = { done = 2, total = 4, step = 3, has = false },
            ubrs = { done = 5, total = 5, step = 0, has = true },
            dalaran = { done = 0, total = 0, step = 0 },
        },
        weeks = {
            barrowDeeps = { til = at + 9000, down = 4, guild = true },
            hyjalSummit = { til = at + 50, down = 1, lock = 4294967290 },
        },
    }, at)
    equal(entry.access.onyxia.done .. entry.access.onyxia.total .. entry.access.onyxia.step, "243")
    equal(entry.access.onyxia.has, false)
    equal(entry.access.ubrs.has, true)
    equal(entry.access.dalaran.has, nil)
    equal(entry.weeks.barrowDeeps.til, at + 9000)
    equal(entry.weeks.barrowDeeps.guild, true)
    -- The number of the raid begun, when the client gives it.
    equal(entry.weeks.barrowDeeps.lock, nil)
    equal(entry.weeks.hyjalSummit.lock, 4294967290)
    equal(entry.weeks.hyjalSummit.til, at + 50)
    equal(entry.weeks.onyxiasLair, nil)
    -- Without the answer of the client the week is not known, which is not "free".
    equal(through({ access = {} }, at).weeks, nil)
    equal(next(through({ access = {}, weeks = {} }, at).weeks), nil)
    equal(through(nil, at), nil)
end)

test("entry share: a forged or a newer row is left out, the profile is kept", function()
    local at = 1700000000
    local entry = Share.head(1)
    Share.add(entry, 9, 4, "onyxia:0:1", at)
    Share.add(entry, 1, 400, "onyxia:0:1", at)
    Share.add(entry, 1, 4, "moon:0:1", at)
    Share.add(entry, 1, 4, "onyxia:2:1", at)
    Share.add(entry, 0, 1, "stratholme:" .. at + 5, at)
    Share.add(entry, 0, 1, "onyxiasLair:" .. at + 90 * day, at)
    Share.add(entry, nil, 1, "onyxiasLair:" .. at + 5, at)
    Share.add(nil, 1, 4, "onyxia:0:1", at)
    equal(next(entry.access), nil)
    equal(next(entry.weeks), nil)
    -- A later version may say more of a raid begun.
    Share.add(entry, 0, 1, "onyxiasLair:" .. at + 5 .. ":12:more", at)
    Share.add(entry, 0, 1, "hyjalSummit:" .. at + 5 .. ":0", at)
    equal(entry.weeks.onyxiasLair.lock, 12)
    equal(entry.weeks.hyjalSummit.lock, nil)
    Share.add(entry, 1, 4, "onyxia:0:99", at)
    Share.add(entry, 2, 4, "onyxia:1:1", at)
    equal(entry.access.onyxia.done, 1)
    equal(entry.access.onyxia.step, 4)
    -- An older version skips these lines, as it skips every skill it does not know.
    local body = Codec.encode({ combat = { observedAt = at, entry = { access = {} } } })
    assert(Codec.decode(body:gsub("|entry", "|later"), at))
end)

test("entry share: the bank counts, and what changes is said once", function()
    local core = guild()
    local api, at = core.platform.api, core.platform:serverTime()
    local bags, bank = {}, { [16309] = 1 }
    api.C_Item = api.C_Item or {}
    api.C_Item.GetItemCount = function(item, withBank)
        return (bags[item] or 0) + (withBank and bank[item] or 0)
    end
    local owned, along = Share.owned(core.platform, "onyxia")
    equal(owned, true)
    equal(along, false)
    equal(Share.owned(core.platform, "ubrs"), false)
    bags[12344] = 1
    equal(select(2, Share.owned(core.platform, "ubrs")), true)
    api.C_Item.GetItemCount = function()
        return nil
    end
    equal(Share.owned(core.platform, "ubrs"), nil)
    api.C_Item.GetItemCount = function()
        return 0
    end
    local combat = { observedAt = at - 50 }
    core.profiles.localProfile = function()
        return { combat = combat }
    end
    local said = 0
    core.profiles.publishCombat = function()
        said = said + 1
    end
    local now = 1000
    core.entryShare = nil
    Share.tick(core, now)
    equal(combat.entry, nil)
    Share.tick(core, now + Share.first)
    equal(combat.entry.access.onyxia.has, false)
    equal(said, 1)
    Share.tick(core, now + Share.first + Share.every)
    equal(said, 1)
    bags = {}
    api.C_Item.GetItemCount = function(item)
        return item == 16309 and 1 or 0
    end
    Share.tick(core, now + Share.first + 2 * Share.every)
    equal(combat.entry.access.onyxia.has, true)
    -- Not before the pause.
    equal(said, 1)
    Share.tick(core, now + Share.first + Share.pause)
    equal(said, 2)
end)

-- What a member has said, in place of its profile.
local function told(core, entries)
    core.profiles.memberProfile = function(_, guid)
        return entries[guid] and { combat = { observedAt = 1, entry = entries[guid] } }
    end
end

test("entry share: who can enter a raid, and who is not known", function()
    local core, cores = guild(6)
    local start = core.platform:serverTime() + 2 * day
    local function onyxia(has, til, together)
        return {
            access = { onyxia = { done = has and 4 or 3, total = 4, step = 4, has = has } },
            weeks = { onyxiasLair = til and { til = til, guild = together } or nil },
        }
    end
    local entries, rows = {}, {}
    for index, entry in ipairs({
        onyxia(true),
        onyxia(false),
        onyxia(true, start + 60),
        onyxia(true, start - 60),
        onyxia(true, start + 60, true),
    }) do
        entries[cores[index].character] = entry
    end
    for index, other in ipairs(cores) do
        rows[index] = { guid = other.character }
    end
    told(core, entries)
    local function state(index, raid)
        return Share.state(core, cores[index].character, raid or "onyxiasLair", start).state
    end
    equal(
        state(1) .. state(2) .. state(3) .. state(4) .. state(5) .. state(6),
        "freelacksbusyfreefreeunknown"
    )
    -- Elsewhere the amulet does not matter.
    equal(state(2, "hyjalSummit"), "free")
    local answers = { [cores[1].character] = { status = "N" }, [cores[2].character] = { status = "C" } }
    local tally = Share.tally(core, rows, "onyxiasLair", start, answers)
    equal(tally.free .. tally.lacks .. tally.busy .. tally.unknown .. tally.no .. tally.total, "211116")
    equal(tally.items, nil)
    equal(tally.byGuid[cores[2].character].done, 3)
    entries[cores[1].character].access.barrow = { done = 4, total = 4, step = 0, has = true }
    equal(Share.tally(core, rows, "barrowDeeps", start).items, 1)
end)

test("entry share: who walks the same road", function()
    local core, cores = guild(6)
    local function onyxia(done, has)
        return { access = { onyxia = { done = done, total = 4, step = has and 0 or done + 1, has = has } } }
    end
    told(core, {
        [core.character] = onyxia(2, false),
        [cores[2].character] = onyxia(2, false),
        [cores[3].character] = onyxia(3, false),
        [cores[4].character] = onyxia(4, true),
        [cores[5].character] = onyxia(0, false),
    })
    core.roster.members[cores[5].character].level = 40
    local company = Share.companies(core, { onyxia = 60 }).onyxia
    equal(#company.here .. #company.others .. #company.owners, "111")
    equal(company.here[1].guid, cores[2].character)
    equal(company.steps[3] .. company.steps[4], "11")
end)

test("entry share: what opens a raid is said apart from the week", function()
    local core = guild()
    local at, said = core.platform:serverTime(), nil
    core.profiles.memberProfile = function()
        return said and { combat = { entry = said } } or nil
    end
    equal(Share.opens(core, core.character, "barrowDeeps"), true)
    equal(Share.opens(core, core.character, "onyxiasLair"), nil)
    said = { access = {}, weeks = { onyxiasLair = { til = at + day } } }
    equal(Share.opens(core, core.character, "onyxiasLair"), nil)
    said.access.onyxia = { done = 2, total = 4, has = false }
    local has, done, total = Share.opens(core, core.character, "onyxiasLair")
    equal(has, false)
    equal(done .. "/" .. total, "2/4")
    said.access.onyxia.has = true
    equal(Share.opens(core, core.character, "onyxiasLair"), true)
end)
