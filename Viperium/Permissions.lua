local _, addon = ...
local Permissions = {}
addon.Permissions = Permissions

-- A closed list: each entry owns one digit of a policy record, in this order.
-- A digit is the lowest role (1 Signore ... 6 Novizio) holding the capability;
-- 0 disables it. Guild diagnostics keep their digit for wire compatibility but
-- belong to the addon administrator alone, so a policy cannot grant them.
Permissions.capabilities = {
    { key = "guildDiagnostics", label = "capDiagnostics", minimum = 3, administrator = true },
    { key = "publishAnnouncement", label = "capAnnouncements", minimum = 3 },
    { key = "createEvent", label = "capCreateEvents", minimum = 5 },
    { key = "createRestrictedEvent", label = "capRestrictedEvents", minimum = 4 },
    { key = "manageOwnEvent", label = "capManageOwn", minimum = 5 },
    { key = "moderatePublic", label = "capModerate", minimum = 3 },
}

local defaults = {}
for i, definition in ipairs(Permissions.capabilities) do
    defaults[i] = definition.minimum
end
Permissions.defaultCaps = table.concat(defaults)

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

local function masterRole(roster, guid)
    return roster and roster.leader == guid and roster.members[guid] ~= nil
end

function Permissions.rankMapping(roster, master)
    return master and master.ranks or roster.automaticRanks
end

function Permissions.roleFor(roster, master, guid)
    local member = roster and roster.members[guid]
    if not member then
        return nil
    end
    if masterRole(roster, guid) then
        return 1
    end
    local ranks = Permissions.rankMapping(roster, master)
    if ranks and member.rankKey then
        for i, key in ipairs(ranks) do
            if key == member.rankKey then
                return i + 1
            end
        end
    end
    return 6
end

local function isDelegate(master, roster, guid)
    return master and master.delegate == guid and Permissions.roleFor(roster, master, guid) == 2
end

local function withinLimit(caps, baseline)
    for i = 1, #Permissions.capabilities do
        if caps:byte(i) > baseline:byte(i) then
            return false
        end
    end
    return true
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

local function fingerprint(operation)
    return addon.sha256(operation.raw):sub(1, 16)
end

local function hasParent(master, operation)
    return master and master.actor == operation.parentActor and master.id == operation.parent
end

-- Returns the effective record, a legacy deputy amendment and the stored
-- administrator record. The administrator's record replaces the policy of the
-- native leader (2.14 and earlier), which stays effective until it exists.
function Permissions.current(guild, roster)
    local admin = guild and stored(guild.admin)
    if admin and admin.kind == "A" then
        return admin, nil, admin
    end
    local master = guild and stored(guild.master)
    if
        not master
        or master.kind ~= "M"
        or not masterRole(roster, master.actor)
        or not withinLimit(master.caps, Permissions.defaultCaps)
    then
        return nil, nil, nil
    end
    master.id = fingerprint(master)
    local deputy = stored(guild.deputy)
    if
        deputy
        and deputy.kind == "V"
        and hasParent(master, deputy)
        and isDelegate(master, roster, deputy.actor)
        and withinLimit(deputy.caps, master.caps)
    then
        return master, deputy, nil
    end
    return master, nil, nil
end

function Permissions.canManage(roster, _, guid)
    if roster and not roster.readOnly and Permissions.isAdministrator(roster, guid) then
        return "administrator"
    end
end

function Permissions.can(roster, master, deputy, guid, capability, previewRole)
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
    local caps = deputy and deputy.caps or master and master.caps or Permissions.defaultCaps
    local role = previewRole or Permissions.roleFor(roster, master, guid)
    for i, definition in ipairs(Permissions.capabilities) do
        if capability == definition.key then
            return role <= tonumber(caps:sub(i, i))
        end
    end
    return false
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

function Permissions.apply(guild, roster, master, deputy, actor, policy, serverTime)
    if
        not roster
        or roster.readOnly
        or not roster.members[actor]
        or not serverTime
        or policy.at > serverTime + 300
    then
        return "rejected"
    end
    local admin = stored(guild.admin)
    admin = admin and admin.kind == "A" and admin or nil
    if policy.kind == "A" then
        if not Permissions.isAdministrator(roster, actor) then
            return "rejected"
        end
        if admin and not newer(policy, admin) then
            return "stale"
        end
        guild.admin = { actor = actor, raw = policy.raw }
    elseif admin then
        -- Once the administrator has published, legacy leader records are ignored.
        return "stale"
    elseif policy.kind == "M" then
        if
            not masterRole(roster, actor)
            or policy.delegate == actor
            or not withinLimit(policy.caps, Permissions.defaultCaps)
        then
            return "rejected"
        end
        if not newer(policy, master) then
            return "stale"
        end
        guild.master = { actor = actor, raw = policy.raw }
        guild.deputy = nil
    else
        if not hasParent(master, policy) then
            -- Unknown lineage is held temporarily and verified again when a master update arrives.
            if not masterRole(roster, policy.parentActor) or actor == policy.parentActor then
                return "rejected"
            end
            return "waiting"
        end
        if not isDelegate(master, roster, actor) or not withinLimit(policy.caps, master.caps) then
            return "rejected"
        end
        if not newer(policy, deputy) then
            return "stale"
        end
        guild.deputy = { actor = actor, raw = policy.raw }
    end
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
