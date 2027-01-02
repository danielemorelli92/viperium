local _, addon = ...
-- Who is ready for a raid of ten: the level of the raids, what opens the raid and
-- equipment that is enough, not perfect (owner, 2027-01-02). One rule for every page.
-- Whether the week is already taken is another question (EntryShare.state).
local Ready = {}
addon.RaidReady = Ready

local L, Squads = addon.L, addon.Squads
-- The size of the raids the rule was decided for.
Ready.size = 10

--- The share of the pre-raid list that is enough for a build, nil without a list.
function Ready.enough(build)
    return addon.PreRaidData.enough[build]
end

-- Whether the equipment read by Squads is enough: nil while it is not known.
local function geared(fit)
    local enough = fit and Ready.enough(fit.build)
    if not enough or not fit.percent then
        return nil
    end
    return fit.percent >= enough
end

--- { state, lacks, unknown, percent, enough } of a member for a raid. `state`:
---   ready    nothing is missing
---   short    something is: `lacks` has "level", "access", "gear", in this order
---   unknown  nothing is known to be missing, but `unknown` was not told
--- What is not known is never held against a member.
function Ready.of(core, guid, raid)
    local member = core.roster.members[guid]
    local result = { lacks = {}, unknown = {} }
    local function note(what, fine)
        local list = fine == nil and result.unknown or not fine and result.lacks or nil
        if list then
            list[#list + 1] = what
        end
    end
    local high = member and (member.level or 0) >= Squads.level or false
    note("level", high)
    local opens = addon.EntryShare.opens(core, guid, raid)
    note("access", opens)
    -- Below the level of the raids the pieces still change: they say nothing.
    if high then
        local fit = Squads.of(core):fit(guid).fit
        result.percent, result.enough = fit and fit.percent, fit and Ready.enough(fit.build)
        note("gear", geared(fit))
    end
    result.state = result.lacks[1] and "short" or result.unknown[1] and "unknown" or "ready"
    return result
end

--- Of these members ({ guid }), how many are in each state: { ready, short, unknown,
--- total } and `byGuid`.
function Ready.tally(core, rows, raid)
    local tally = { ready = 0, short = 0, unknown = 0, total = #rows, byGuid = {} }
    for _, row in ipairs(rows) do
        local found = Ready.of(core, row.guid, raid)
        tally[found.state] = tally[found.state] + 1
        tally.byGuid[row.guid] = found
    end
    return tally
end

--- The same for the squad of an event (Squads:team), nil for a raid of more people:
--- the rule is the one of a raid of ten.
function Ready.team(core, entry, team)
    if not team or entry.event.capacity > Ready.size then
        return nil
    end
    return Ready.tally(core, team.rows, entry.raid)
end

--- "Pronti: 6 su 8, non noti: 1".
function Ready.count(tally)
    local words = L.raidPrepared
    local text = words.count:format(tally.ready, tally.total)
    return tally.unknown > 0 and addon.joined(text, words.unknown:format(tally.unknown)) or text
end

--- Of one member: ready, what is missing or what was not told.
function Ready.line(found)
    local words, names = L.raidPrepared, {}
    if found.state == "ready" then
        return words.ready
    end
    for index, what in ipairs(found.lacks[1] and found.lacks or found.unknown) do
        names[index] = words.parts[what]
    end
    return (found.lacks[1] and words.lacks or words.untold):format(table.concat(names, ", "))
end
