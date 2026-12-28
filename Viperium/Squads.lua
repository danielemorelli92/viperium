local _, addon = ...
local Profile = addon.Profile
-- The goal of the guild: the next raid in the calendar, how ready its squad is
-- and what each member still has to do. The squad is the event itself: who
-- signs up is in it. A member who signed up shares four yes/no answers with
-- the profile (Profile.readiness), never pieces, bags or numbers behind them.
local Squads = {}
Squads.__index = Squads
addon.Squads = Squads

local GUIDE_PIECES = 12
-- A worn piece of this item level or more suits the raids open on Forever.
Squads.gearLevel = 55
Squads.gearPieces = GUIDE_PIECES
Squads.supplies = 5
Squads.level = 60
Squads.checks = { "access", "gear", "supplies", "guide" }
local bits = { access = 1, gear = 2, supplies = 4, guide = 8 }
Squads.bits = bits

-- The order is the one of the shared answers (Profile.readinessRaids).
-- `supplies`: any of these counts, the first one names the check.
Squads.raids = {
    onyxiasLair = { access = "onyxia", supplies = { 13457, 6049 }, fire = true },
    barrowDeeps = { access = "barrow", supplies = { 13446, 3928 } },
    hyjalSummit = { supplies = { 13446, 3928 } },
}
Squads.order = Profile.readinessRaids

local wornSlots = {}
for _, slot in ipairs(addon.EquipmentChoices.slots) do
    wornSlots[#wornSlots + 1] = slot
end

function Squads.of(core)
    if not core.squads then
        core.squads = setmetatable({ core = core }, Squads)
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

local function store(self)
    local record = self.core.private and self.core.private:record()
    if not record then
        return nil
    end
    if type(record.guidesRead) ~= "table" then
        record.guidesRead = {}
    end
    return record.guidesRead
end

--- The player opened the guide of a raid.
function Squads:guideOpened(key)
    if not Squads.raids[key] then
        return
    end
    local read, at = store(self), self.core.platform:serverTime()
    if read and at then
        read[key] = at
        self.nextShare = nil
    end
end

local function supplies(core, raid)
    local api, held = core.platform.api, 0
    local count = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    for _, id in ipairs(raid.supplies) do
        local amount = core.platform:read(count, id, true)
        held = held + (addon.isInteger(amount, 0, 10000000) and amount or 0)
    end
    return held
end

local function gear(core)
    local profile = core.profiles:localProfile(core.character)
    local worn, total, twoHand = 0, #wornSlots, false
    for _, slot in ipairs(wornSlots) do
        local row = profile and profile.equipment and profile.equipment[slot]
        local item = type(row) == "table" and row.link and core.upgrades:resolve(row.link, true)
        if item then
            twoHand = twoHand or slot == "MainHandSlot" and item.invType == "INVTYPE_2HWEAPON"
            worn = worn + ((item.itemLevel or 0) >= Squads.gearLevel and 1 or 0)
        end
    end
    return worn, twoHand and total - 1 or total
end

--- What the player still has to prepare for a raid, in the order of the page:
--- { { key, done, ... } } with the numbers only the player sees.
function Squads:preparation(key)
    local core, raid = self.core, Squads.raids[key]
    if not raid then
        return {}
    end
    local rows = {}
    if raid.access then
        local guide = addon.Guides.of(core):read(addon.Guides.id("access", raid.access))
        rows[1] = {
            key = "access",
            done = guide ~= nil and guide.finished == true,
            steps = guide and guide.done or 0,
            total = guide and guide.total or 0,
            target = raid.access,
        }
    end
    local worn, total = gear(core)
    rows[#rows + 1] = { key = "gear", done = worn >= Squads.gearPieces, count = worn, total = total }
    local held = supplies(core, raid)
    rows[#rows + 1] = {
        key = "supplies",
        done = held >= Squads.supplies,
        count = held,
        total = Squads.supplies,
        item = raid.supplies[1],
        fire = raid.fire,
    }
    local read = (store(self) or {})[key]
    rows[#rows + 1] = { key = "guide", done = read ~= nil, at = read, target = key }
    return rows
end

--- The four answers as one number; a raid without an access has that one.
function Squads:mask(key)
    local mask = Squads.raids[key].access and 0 or bits.access
    for _, row in ipairs(self:preparation(key)) do
        mask = mask + (row.done and bits[row.key] or 0)
    end
    return mask
end

function Squads.has(mask, check)
    return math.floor(mask / bits[check]) % 2 == 1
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

--- Shares the answers for the raids the player signed up to, and forgets the
--- others. True when something changed.
function Squads:share()
    local core = self.core
    local at = core.platform:serverTime()
    local profile = at and core.profiles:localProfile(core.character)
    local combat = profile and profile.combat
    if type(combat) ~= "table" or not combat.observedAt then
        return false
    end
    local wanted = {}
    for _, row in ipairs(self:joined(at)) do
        wanted[row.raid] = wanted[row.raid] or self:mask(row.raid)
    end
    local held = type(combat.readiness) == "table" and combat.readiness or {}
    local changed = false
    for _, key in ipairs(Squads.order) do
        changed = changed or held[key] ~= wanted[key]
    end
    if not changed then
        return false
    end
    combat.readiness = next(wanted) and wanted or nil
    -- The newer date is what makes the others take the new answers.
    combat.observedAt = math.max(at, combat.observedAt + 1)
    core.profiles:announceChange()
    return true
end

--- A look every two minutes, out of combat: bags and pieces change often, the
--- answers rarely.
function Squads:tick(now)
    if now < (self.nextShare or 0) or not self.core:verified() or self.core.platform:inCombat() then
        return
    end
    self.nextShare = now + 120
    self:share()
end

--- The squad of a raid: { rows, seats, ready, close, behind, unknown, checks,
--- roles }. Only who confirmed counts; `rows` carry the answers, which the
--- page shows to officers alone.
function Squads:team(entry, at)
    local core, event = self.core, entry.event
    local team = {
        rows = {},
        seats = event.capacity,
        ready = 0,
        close = 0,
        behind = 0,
        unknown = 0,
        checks = { access = 0, gear = 0, supplies = 0, guide = 0 },
        roles = { T = 0, H = 0, D = 0 },
        quotas = { T = event.tanks, H = event.healers, D = event.damage },
    }
    for _, seat in ipairs(core.calendar:lineup(entry.record, at)) do
        local member = core.roster.members[seat.guid]
        if member and seat.status == "C" then
            local mask
            if seat.guid == core.character then
                mask = self:mask(entry.raid)
            else
                local profile = core.profiles:memberProfile(seat.guid)
                local combat = profile and profile.combat
                mask = type(combat) == "table" and combat.readiness and combat.readiness[entry.raid]
            end
            local row = { guid = seat.guid, member = member, role = seat.role, mask = mask }
            if mask then
                row.done = 0
                for _, check in ipairs(Squads.checks) do
                    if Squads.has(mask, check) then
                        row.done = row.done + 1
                        team.checks[check] = team.checks[check] + 1
                    end
                end
            end
            row.state = not mask and "unknown"
                or row.done == 4 and "ready"
                or row.done == 3 and "close"
                or "behind"
            team[row.state] = team[row.state] + 1
            team.roles[seat.role] = (team.roles[seat.role] or 0) + 1
            team.rows[#team.rows + 1] = row
        end
    end
    local place = { behind = 1, close = 2, unknown = 3, ready = 4 }
    table.sort(team.rows, function(a, b)
        if a.state ~= b.state then
            return place[a.state] < place[b.state]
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
            and (not row.mask or core.profiles.stale[row.guid])
            and row.member.presence ~= "memberStatusOffline"
        then
            core.profiles:requestMemberProfile(row.guid, true)
        end
    end
end

-- Professions whose top rank the whole guild gains from.
local crafts = { 333, 171, 164, 165, 197, 202 }

--- Goals the shared profiles show by themselves: enough members at the level
--- of the raids, and a craft nobody has brought to the top yet.
function Squads:others(seats)
    local core, rows = self.core, {}
    local high, best = 0, {}
    for _, member in ipairs(core.roster.namedMembers) do
        high = high + ((member.level or 0) >= Squads.level and 1 or 0)
        local profile = core.profiles:memberProfile(member.guid)
        for _, skill in ipairs(profile and profile.professions and profile.professions.values or {}) do
            if not best[skill.id] or skill.rank > best[skill.id].rank then
                best[skill.id] = { rank = skill.rank, member = member, name = skill.name }
            end
        end
    end
    seats = seats or 20
    if high < seats then
        rows[1] = { key = "level", count = high, total = seats }
    end
    local missing = {}
    for _, id in ipairs(crafts) do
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
