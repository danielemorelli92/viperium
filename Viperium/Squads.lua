local _, addon = ...
local PreRaid = addon.PreRaid
-- The goal of the guild: the next raid in the calendar and how close the
-- equipment of its squad is to the best one available before the raids
-- (PreRaid). The squad is the event itself: who signs up is in it. The best
-- owned pieces count, as each addon says in the profile (GearShare); of who has
-- an earlier version the worn ones are compared here.
local Squads = {}
Squads.__index = Squads
addon.Squads = Squads

Squads.level = 60
Squads.order = { "onyxiasLair", "barrowDeeps", "hyjalSummit" }
Squads.raids = {}
for _, key in ipairs(Squads.order) do
    Squads.raids[key] = true
end
-- Professions whose top rank the whole guild gains from.
Squads.crafts = { 333, 171, 164, 165, 197, 202 }
-- Seconds before a comparison that changed is made again: while the client
-- loads items every one that arrives makes the earlier results old.
Squads.pause = 5

function Squads.of(core)
    -- A rehearsal reads through to the real core: it needs its own.
    if not core.squads or core.squads.core ~= core then
        core.squads = setmetatable({ core = core, fits = {}, chosen = {} }, Squads)
    end
    return core.squads
end

local function plain(text)
    return (addon.asciiLower(text or ""):gsub("[^%w]", ""))
end

--- The raid an event names in its place or its title, nil for none.
function Squads.raidOf(event)
    if event.kind ~= "raid" then
        return nil
    end
    local place, title = plain(event.location), plain(event.title)
    for _, key in ipairs(Squads.order) do
        local instance = addon.DungeonData.instances[key]
        for _, name in ipairs(instance and instance.names or {}) do
            local wanted = plain(name)
            if place:find(wanted, 1, true) or title:find(wanted, 1, true) then
                return key
            end
        end
    end
end

--- The raids still to come, the soonest first: { key, event, record, raid }.
function Squads:upcoming(at)
    local core, rows = self.core, {}
    for key, record in pairs(core.calendar:data() or {}) do
        local event = record.current
        if
            event.kind == "raid"
            and not event.cancelled
            and event.start + event.duration * 60 > at
            and core.roster.members[event.owner]
        then
            local raid = Squads.raidOf(event)
            if raid then
                rows[#rows + 1] = { key = key, event = event, record = record, raid = raid }
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.event.start ~= b.event.start then
            return a.event.start < b.event.start
        end
        return a.key < b.key
    end)
    return rows
end

-- The scales of comparison each role of an event stands for.
local scales = {
    T = { TANK = true, feralBear = true },
    H = { HEALER = true },
}
local modes = { T = { "TANK" }, H = { "HEALER" }, D = { "physical", "caster" } }

local function plays(loadout, role)
    local scale = loadout and loadout.context and loadout.context.scale
    if not scale then
        return false
    elseif scales[role] then
        return scales[role][scale] == true
    end
    return not scales.T[scale] and not scales.H[scale]
end

--- The player's own equipment for a role of the raid: the best owned pieces
--- (OwnedGear) for the build in play, for the second one, or for the role
--- alone. Without a role, or when the class cannot play it, the build in play.
local function ownLoadout(core, member, role)
    local upgrades = core.upgrades
    local loadout = upgrades:loadoutOwned(member)
    if not role or not loadout or not loadout.context or plays(loadout, role) then
        return loadout
    end
    local second = addon.DungeonLoot.second(upgrades, member, loadout)
    if second and plays(second.loadout, role) then
        return second.loadout
    end
    for _, mode in ipairs(modes[role] or {}) do
        for _, known in ipairs(addon.UpgradeSuggestions.roleModes[member.classID] or {}) do
            local other = known == mode and upgrades:loadoutOwned(member, mode)
            if other and other.context and PreRaid.of(other.context) then
                return other
            end
        end
    end
    return loadout
end

-- What the addon of another member says of its best owned pieces (GearShare):
-- a result as compute gives it, nil from an earlier version.
local function shared(core, member)
    local profile = member.guid ~= core.character and core.profiles:memberProfile(member.guid)
    local gear = profile and type(profile.combat) == "table" and profile.combat.gear
    if type(gear) ~= "table" then
        return nil
    elseif gear.state == "pvp" then
        return { state = "build" }
    elseif gear.state == "full" then
        return { state = "read", fit = { percent = gear.percent, build = gear.build, gaps = gear.gaps } }
    end
end

local function compute(self, member, role)
    if (member.level or 0) < Squads.level then
        -- The own road shows where it leads before the last level too.
        local own = member.guid == self.core.character and ownLoadout(self.core, member, role)
        return { state = "level", build = own and PreRaid.of(own.context) or nil }
    end
    local told = shared(self.core, member)
    if told then
        return told
    end
    local loadout
    if member.guid == self.core.character then
        loadout = ownLoadout(self.core, member, role)
    else
        loadout = self.core.upgrades:loadout(member)
    end
    if not loadout or not loadout.equipment or not next(loadout.equipment) then
        return { state = loadout and loadout.pending and "reading" or "profile" }
    elseif not loadout.context or not PreRaid.of(loadout.context) then
        return { state = "build" }
    end
    local fit = PreRaid.fit(self.core.upgrades, loadout, PreRaid.lacks(self.core, member.guid))
    return { state = fit and "read" or "reading", fit = fit, pending = not fit or fit.pending }
end

--- The role the player signed up with for the next raid, nil without one.
function Squads:ownRole()
    local at = self.core.platform:serverTime()
    local entry = at and self:joined(at)[1]
    return entry and entry.record.responses[self.core.character].role or nil
end

--- The equipment of a member against the pre-raid list: { state, fit }.
--- "read" has the `fit` of PreRaid; "level" is below the level of the raids,
--- "profile" shares nothing, "build" cannot be told, "reading" is on its way.
function Squads:fit(guid)
    return self.fits[guid] or { state = "reading" }
end

--- The player's own equipment against the list of a build chosen by hand
--- (Upgrade.manualProfiles), whatever the one in play: like `fit`, with `worn`,
--- the best owned piece of each place for that build. Read again when something
--- changed, at most every few seconds.
function Squads:fitOf(build, now)
    local core = self.core
    local member, known = core.roster.members[core.character], self.chosen[build]
    local revision = core.upgrades.revision
    if known and known.owner == core.character then
        local fresh = known.revision == revision and not known.pending
        if fresh or now >= known.at and now < known.at + Squads.pause then
            return known
        end
    end
    if not member then
        return { state = "reading" }
    end
    local loadout = core.upgrades:loadoutOwned(member, nil, nil, nil, {
        owner = core.character,
        classID = member.classID,
        key = "model:" .. build,
        name = PreRaid.buildName(build),
    })
    local result = { state = "reading", build = build, pending = true, worn = {} }
    if loadout and loadout.equipment and loadout.context then
        for slot, piece in pairs(loadout.equipment) do
            result.worn[slot] = type(piece) == "table" and piece.id or nil
        end
        local fit
        if (member.level or 0) < Squads.level then
            result.state, result.pending = "level", loadout.pending
        else
            fit = PreRaid.fit(core.upgrades, loadout, PreRaid.lacks(core, core.character))
            result.state, result.fit = fit and "read" or "reading", fit
            result.pending = not fit or fit.pending
        end
    end
    result.owner, result.revision, result.at = core.character, revision, now
    self.chosen[build] = result
    return result
end

--- Compares one of these members, the first that needs it. True when a result
--- changed.
function Squads:advance(guids, now)
    local core = self.core
    -- The page asks several times a second: the calendar is read now and then.
    if not self.roleAt or now >= self.roleAt + 1 or now < self.roleAt then
        self.roleAt, self.role = now, self:ownRole()
    end
    local role = self.role
    for _, guid in ipairs(guids) do
        local member, known = core.roster.members[guid], self.fits[guid]
        local revision = core.upgrades.revision
        local own = guid == core.character and role or nil
        local due = not known
            or known.role ~= own
            or (known.revision ~= revision or known.pending) and now >= known.at + Squads.pause
        if member and due then
            local result = compute(self, member, own)
            result.revision, result.at, result.role = revision, now, own
            self.fits[guid] = result
            return not known
                or known.state ~= result.state
                or known.build ~= result.build
                or known.pending ~= result.pending
                or (known.fit and known.fit.percent) ~= (result.fit and result.fit.percent)
                or #(known.fit and known.fit.gaps or {}) ~= #(result.fit and result.fit.gaps or {})
        end
    end
    return false
end

local function answered(response)
    return response and (response.status == "C" or response.status == "U" or response.status == "R")
end

--- The raids to come the player signed up to.
function Squads:joined(at)
    local rows = {}
    for _, row in ipairs(self:upcoming(at)) do
        if answered(row.record.responses[self.core.character]) then
            rows[#rows + 1] = row
        end
    end
    return rows
end

--- The squad of a raid: { rows, seats, average, read, slots, roles, quotas }.
--- Only who confirmed counts; `rows` say how each one is, which the page shows
--- to officers alone. `slots` are the places where most members can gain much:
--- { name, count }.
function Squads:team(entry, at)
    local core, event = self.core, entry.event
    local team = {
        rows = {},
        guids = {},
        seats = event.capacity,
        read = 0,
        slots = {},
        roles = { T = 0, H = 0, D = 0 },
        quotas = addon.CalendarEvent.quotas(event),
    }
    local sum, byName = 0, {}
    for _, seat in ipairs(core.calendar:lineup(entry.record, at)) do
        local member = core.roster.members[seat.guid]
        if member and seat.status == "C" then
            local known = self:fit(seat.guid)
            local fit = known.state == "read" and known.fit or nil
            local row =
                { guid = seat.guid, member = member, role = seat.role, state = known.state, fit = fit }
            if fit then
                sum, team.read = sum + fit.percent, team.read + 1
                local seen = {}
                for _, gap in ipairs(fit.gaps) do
                    local name = addon.L.goalsSlots[gap.slot] or addon.L.equipmentSlots[gap.slot]
                    if gap.percent >= addon.EquipmentChoices.much and not seen[name] then
                        seen[name] = true
                        if not byName[name] then
                            byName[name] = { name = name, count = 0, order = #team.slots }
                            team.slots[#team.slots + 1] = byName[name]
                        end
                        byName[name].count = byName[name].count + 1
                    end
                end
            end
            team.roles[seat.role] = (team.roles[seat.role] or 0) + 1
            team.rows[#team.rows + 1] = row
            team.guids[#team.guids + 1] = seat.guid
        end
    end
    team.average = team.read > 0 and math.floor(sum / team.read) or nil
    table.sort(team.slots, function(a, b)
        return a.count > b.count or a.count == b.count and a.order < b.order
    end)
    -- Who has the most to improve first, then who cannot be compared.
    table.sort(team.rows, function(a, b)
        local first, second = a.fit and a.fit.percent or 101, b.fit and b.fit.percent or 101
        if first ~= second then
            return first < second
        end
        return a.guid < b.guid
    end)
    return team
end

--- Asks for the profiles of the squad that never arrived or are out of date.
function Squads:request(team)
    local core = self.core
    for _, row in ipairs(team.rows) do
        if
            row.guid ~= core.character
            and (row.state == "profile" or core.profiles.stale[row.guid])
            and row.member.presence ~= "memberStatusOffline"
        then
            core.profiles:requestMemberProfile(row.guid, true)
        end
    end
end

--- Goals the shared profiles show by themselves: enough members at the level
--- of the raids, and a craft nobody has brought to the top yet.
function Squads:others(seats)
    local core, rows = self.core, {}
    local high, best = 0, {}
    for _, member in ipairs(core.roster.namedMembers) do
        high = high + ((member.level or 0) >= Squads.level and 1 or 0)
        local profile = core.profiles:memberProfile(member.guid)
        for _, skill in ipairs(profile and profile.professions and profile.professions.values or {}) do
            if skill.rank and (not best[skill.id] or skill.rank > best[skill.id].rank) then
                best[skill.id] = { rank = skill.rank, member = member, name = skill.name }
            end
        end
    end
    seats = seats or 20
    if high < seats then
        rows[1] = { key = "level", count = high, total = seats }
    end
    local missing = {}
    for _, id in ipairs(Squads.crafts) do
        local row = best[id]
        if row and row.rank < 300 then
            missing[#missing + 1] = {
                key = "craft",
                id = id,
                name = row.name,
                member = row.member,
                count = row.rank,
                total = 300,
            }
        end
    end
    table.sort(missing, function(a, b)
        return a.count > b.count or a.count == b.count and a.id < b.id
    end)
    for index = 1, math.min(3, #missing) do
        rows[#rows + 1] = missing[index]
    end
    return rows
end
