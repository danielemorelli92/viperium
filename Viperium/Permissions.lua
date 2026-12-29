local _, addon = ...
local Permissions = {}
addon.Permissions = Permissions

-- A closed list: each entry owns one digit of a policy record, in this order.
-- A digit is the lowest role (1 Signore ... 6 Novizio) holding the capability;
-- 0 disables it. Guild diagnostics keep a digit so the record layout stays
-- fixed, but belong to the addon administrator alone; a policy cannot grant them.
-- `ceiling` is the lowest role a policy can reach: races and tournaments give
-- points and Scaglie, so only Signore and Vicario hold them, also under a
-- policy saved with a wider value (owner, 2026-12-24).
Permissions.capabilities = {
    { key = "guildDiagnostics", label = "capDiagnostics", minimum = 3, administrator = true },
    { key = "publishAnnouncement", label = "capAnnouncements", minimum = 3 },
    { key = "createEvent", label = "capCreateEvents", minimum = 5 },
    { key = "createRestrictedEvent", label = "capRestrictedEvents", minimum = 2, ceiling = 2 },
    { key = "manageOwnEvent", label = "capManageOwn", minimum = 5 },
    { key = "moderatePublic", label = "capModerate", minimum = 3 },
}

local defaults = {}
for i, definition in ipairs(Permissions.capabilities) do
    defaults[i] = definition.minimum
end
Permissions.defaultCaps = table.concat(defaults)

--- The digits in force for a record: a value past its ceiling counts as the
--- ceiling.
function Permissions.effective(caps)
    for i, definition in ipairs(Permissions.capabilities) do
        local ceiling = definition.ceiling
        if ceiling and tonumber(caps:sub(i, i)) > ceiling then
            caps = caps:sub(1, i - 1) .. ceiling .. caps:sub(i + 1)
        end
    end
    return caps
end

-- The administrator is one exact character name resolved through the verified
-- native roster. Alts, ambiguous names and absent characters hold no power.
function Permissions.administrator(roster)
    local name = addon.administratorName
    if roster and roster.byName and type(name) == "string" then
        return addon.RosterReader.resolve(roster, name)
    end
end

function Permissions.isAdministrator(roster, guid)
    local member = guid and Permissions.administrator(roster)
    return member ~= nil and member.guid == guid
end

local function leads(roster, guid)
    return roster and roster.leader == guid and roster.members[guid] ~= nil
end

--- Whether `guid` may give and take points and Scaglie by hand, and enrol or
--- put out a member, in any race or tournament: the addon administrator and
--- the guild leader, whatever the policy says (owner, 2026-12-25).
function Permissions.adjusts(roster, guid, previewRole)
    if not roster or roster.readOnly or not guid then
        return false
    elseif previewRole then
        return previewRole == 1
    end
    return leads(roster, guid) or Permissions.isAdministrator(roster, guid)
end

--- Whether `guid` writes the texts of the recruiting campaigns and reads the
--- past ones: the guild leader, the deputies and the addon administrator
--- (owner, 2026-12-29).
function Permissions.directs(roster, policy, guid, previewRole)
    if not roster or roster.readOnly or not guid or not roster.members[guid] then
        return false
    end
    return (previewRole or Permissions.roleFor(roster, policy, guid)) <= 2
        or not previewRole and Permissions.isAdministrator(roster, guid)
end

-- `policy` is the administrator's record in force, or nil for the defaults.
function Permissions.rankMapping(roster, policy)
    return policy and policy.ranks or roster.automaticRanks
end

function Permissions.roleFor(roster, policy, guid)
    local member = roster and roster.members[guid]
    if not member then
        return nil
    end
    if leads(roster, guid) then
        return 1
    end
    local ranks = Permissions.rankMapping(roster, policy)
    if ranks and member.rankKey then
        for i, key in ipairs(ranks) do
            if key == member.rankKey then
                return i + 1
            end
        end
    end
    return 6
end

local function stored(entry)
    if type(entry) ~= "table" or not addon.isGUID(entry.actor) then
        return nil
    end
    local operation = addon.Wire.unpackPolicy(entry.raw)
    if operation then
        operation.actor = entry.actor
    end
    return operation
end

-- Returns the administrator's stored record, the only policy authority.
function Permissions.current(guild)
    return guild and stored(guild.admin) or nil
end

function Permissions.canManage(roster, guid)
    if roster and not roster.readOnly and Permissions.isAdministrator(roster, guid) then
        return "administrator"
    end
end

function Permissions.can(roster, policy, guid, capability, previewRole)
    local member = roster and roster.members[guid]
    if not member then
        return false
    end
    if capability == "participate" then
        return true
    end
    if roster.readOnly then
        return false
    end
    if capability == "managePolicy" or capability == "guildDiagnostics" then
        -- A role preview shows what an ordinary member of that rank sees.
        return not previewRole and Permissions.isAdministrator(roster, guid)
    end
    local caps = policy and policy.caps or Permissions.defaultCaps
    local role = previewRole or Permissions.roleFor(roster, policy, guid)
    for i, definition in ipairs(Permissions.capabilities) do
        if capability == definition.key then
            return role <= math.min(tonumber(caps:sub(i, i)), definition.ceiling or 6)
        end
    end
    return false
end

local function canOrAdministers(roster, policy, guid, capability, previewRole)
    if Permissions.can(roster, policy, guid, capability, previewRole) then
        return true
    end
    return not previewRole
        and roster ~= nil
        and not roster.readOnly
        and Permissions.isAdministrator(roster, guid)
end

--- Whether `guid` may edit, end or delete the calendar events of the whole
--- guild: the roles with "moderatePublic" and the addon administrator (owner,
--- 2026-12-24).
function Permissions.moderates(roster, policy, guid, previewRole)
    return canOrAdministers(roster, policy, guid, "moderatePublic", previewRole)
end

--- Whether `guid` may manage every race and tournament and their results: the
--- roles that create them and the addon administrator (owner, 2026-12-24).
function Permissions.managesRaces(roster, policy, guid, previewRole)
    return canOrAdministers(roster, policy, guid, "createRestrictedEvent", previewRole)
end

local function newer(candidate, previous)
    if not previous then
        return true
    end
    if candidate.revision ~= previous.revision then
        return candidate.revision > previous.revision
    end
    if candidate.at ~= previous.at then
        return candidate.at > previous.at
    end
    return candidate.raw > previous.raw
end

function Permissions.apply(guild, roster, actor, policy, serverTime)
    if
        not roster
        or roster.readOnly
        or not roster.members[actor]
        or not serverTime
        or policy.kind ~= "A"
        or policy.at > serverTime + 300
        or not Permissions.isAdministrator(roster, actor)
    then
        return "rejected"
    end
    if not newer(policy, stored(guild.admin)) then
        return "stale"
    end
    guild.admin = { actor = actor, raw = policy.raw }
    if type(guild.audit) ~= "table" then
        guild.audit = {}
    end
    table.insert(
        guild.audit,
        { actor = actor, kind = policy.kind, revision = policy.revision, at = policy.at }
    )
    while #guild.audit > 20 do
        table.remove(guild.audit, 1)
    end
    return "applied"
end
