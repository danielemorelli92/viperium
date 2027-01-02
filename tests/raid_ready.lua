-- Who is ready for a raid of ten (RaidReady): level, access and enough equipment.
local addon, _, equal, test = ...
local Ready, Data = addon.RaidReady, addon.PreRaidData

-- A core with the members as { level, opens, build, percent }.
local function guild(members)
    local core = { roster = { members = {} } }
    local squads = addon.Squads.of(core)
    for guid, row in pairs(members) do
        core.roster.members[guid] = { guid = guid, level = row[1] }
        squads.fits[guid] = row[3]
                and { state = "read", fit = { build = row[3], percent = row[4], gaps = {} } }
            or { state = "profile" }
    end
    return core, function(_, guid)
        return members[guid] and members[guid][2]
    end
end

local function with(opens, run)
    local share = addon.EntryShare
    local kept = share.opens
    share.opens = opens
    local ok, problem = pcall(run)
    share.opens = kept
    assert(ok, problem)
end

test("raid ready: every build of the pre-raid lists has what is enough, never all of it", function()
    for build in pairs(Data.lists) do
        local enough = Ready.enough(build)
        assert(enough and enough >= 30 and enough <= 90, build)
    end
    for build in pairs(Data.enough) do
        assert(Data.lists[build], build)
    end
end)

test("raid ready: level, access and equipment, and what is not known is not missing", function()
    local enough = Ready.enough("warriorFury")
    local core, opens = guild({
        fine = { 60, true, "warriorFury", enough },
        bare = { 60, true, "warriorFury", enough - 1 },
        shut = { 60, false, "warriorFury", 100 },
        young = { 58, false },
        silent = { 60, true },
        quiet = { 60, nil, "warriorFury", 100 },
        both = { 60, nil, "warriorFury", 10 },
        odd = { 60, true, "nobody", 90 },
    })
    with(opens, function()
        local function seen(guid)
            local found = Ready.of(core, guid, "onyxiasLair")
            return found.state
                .. ":"
                .. table.concat(found.lacks, ",")
                .. ":"
                .. table.concat(found.unknown, ",")
        end
        equal(seen("fine"), "ready::")
        equal(seen("bare"), "short:gear:")
        equal(seen("shut"), "short:access:")
        equal(seen("young"), "short:level,access:")
        equal(seen("silent"), "unknown::gear")
        equal(seen("quiet"), "unknown::access")
        equal(seen("both"), "short:gear:access")
        equal(seen("odd"), "unknown::gear")
        equal(seen("gone"), "short:level:access")
        local found = Ready.of(core, "bare", "onyxiasLair")
        equal(found.percent, enough - 1)
        equal(found.enough, enough)
        local tally =
            Ready.tally(core, { { guid = "fine" }, { guid = "bare" }, { guid = "quiet" } }, "onyxiasLair")
        equal(tally.ready, 1)
        equal(tally.short, 1)
        equal(tally.unknown, 1)
        equal(tally.byGuid.bare.lacks[1], "gear")
        -- In words, and only for the raids the rule was decided for.
        local words = addon.L.raidPrepared
        equal(Ready.line(tally.byGuid.fine), words.ready)
        equal(Ready.line(tally.byGuid.bare), "Manca: equipaggiamento")
        equal(Ready.line(tally.byGuid.quiet), "Non noto: accesso")
        equal(Ready.line(Ready.of(core, "young", "onyxiasLair")), "Manca: livello 60, accesso")
        equal(Ready.count(tally), "Pronti: 1 su 3 · non noti: 1")
        local team = { rows = { { guid = "fine" } } }
        local entry = { raid = "barrowDeeps", event = { capacity = 10 } }
        equal(Ready.count(Ready.team(core, entry, team)), "Pronti: 1 su 1")
        entry.event.capacity = 20
        equal(Ready.team(core, entry, team), nil)
        equal(Ready.team(core, entry, nil), nil)
    end)
end)
