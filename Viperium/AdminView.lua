local _, addon = ...
local L = addon.L
local display = addon.Widgets.display
local AdminView = {}
AdminView.__index = AdminView
addon.AdminView = AdminView

function AdminView.new(core)
    return setmetatable({ core = core }, AdminView)
end

local function mappingLines(core, lines)
    local mapping = addon.Permissions.rankMapping(core.roster, core.policy.master)
    local byKey = {}
    for order = 2, 32 do
        local rank = core.roster.ranks[order]
        if rank then
            byKey[rank.key] = display(rank.label)
        end
    end
    for role = 2, 6 do
        local key = mapping and mapping[role - 1]
        lines[#lines + 1] = L.mapLine:format(role, L.rankNames[role], key and byKey[key] or L.none)
    end
    return mapping
end

local function capabilityLines(core, lines)
    local caps = core.policy:caps()
    for i, definition in ipairs(addon.Permissions.capabilities) do
        if definition.administrator then
            lines[#lines + 1] = L.capAdministratorLine:format(L[definition.label])
        else
            local level = tonumber(caps:sub(i, i))
            lines[#lines + 1] = L.capLine:format(
                L[definition.label],
                L.capabilityCodes[definition.key],
                L.rankNames[level] or L.off
            )
        end
    end
end

-- Every verified member reads the effective permissions. Only the
-- administrator's own character sees the commands.
local function adminLines(core, authority)
    local policy = core.policy
    local administrator = addon.Permissions.administrator(core.roster)
    local lines = {}
    if authority == "administrator" then
        lines[1] = L.adminAuthority
    elseif administrator then
        lines[1] = L.adminReadOnly:format(display(addon.administratorName))
    else
        lines[1] = L.adminAbsent:format(display(addon.administratorName))
    end
    local source = policy:source()
    local mapping = addon.Permissions.rankMapping(core.roster, policy.master)
    lines[#lines + 1] = source == "administrator" and L.rankMappingSaved
        or source == "legacy" and L.rankMappingLegacy
        or mapping and L.rankMappingAutomatic
        or L.rankMappingUnavailable
    if authority == "administrator" then
        lines[#lines + 1] = L.mapCommand
        local native = {}
        for order = 2, 32 do
            local rank = core.roster.ranks[order]
            if rank then
                native[#native + 1] = ("%d %s"):format(order, display(rank.label))
            end
        end
        lines[#lines + 1] = L.nativeRanks:format(#native > 0 and table.concat(native, ", ") or L.none)
    end
    mappingLines(core, lines)
    if authority == "administrator" then
        lines[#lines + 1] = L.capCommand
    end
    capabilityLines(core, lines)
    local release = core.release
    local record = release.record
    lines[#lines + 1] = L.releaseFloorStatus:format(
        release.required and release.required.text or L.none,
        record and record.revision or 0
    )
    if authority == "administrator" then
        lines[#lines + 1] = L.releaseFloorCommand
    end
    return lines
end

function AdminView:refreshAccess()
    local core = self.core
    local authority = core.policy:manage()
    if core:verified() and not core.roster.readOnly then
        authority = authority or "reader"
    end
    -- A role preview shows the page as an ordinary member sees it.
    if authority and addon.DebugRole and addon.DebugRole.get(core) then
        authority = "reader"
    end
    local identity, previous = core.identity, self.identity
    local sameIdentity = identity
        and previous
        and identity.key == previous.key
        and identity.guid == previous.guid
    if not sameIdentity then
        self.details = nil
    end
    -- Retain the last verified display during refreshes. The core still
    -- requires fresh authority for edits.
    local awaitingRoster = not authority
        and core.state == "authorized"
        and (not core.roster or core.rosterStaleAt)
        and sameIdentity
        and core.platform:matches(identity)
    if authority then
        self.identity = identity
    elseif not awaitingRoster then
        self.identity, self.details = nil, nil
    end
    return self.identity ~= nil, authority
end

function AdminView:content(authority)
    local core = self.core
    if authority then
        local lines, label = adminLines(core, authority)
        local automatic = core.roster.automaticRanks
        local effective = core.policy.master
        if
            authority == "administrator"
            and automatic
            and effective
            and table.concat(effective.ranks, ",") ~= table.concat(automatic, ",")
        then
            label = L.defaultRanks
        end
        local preview = addon.DebugRole and addon.DebugRole.get(core)
        if preview then
            table.insert(lines, 1, L.debugRolePreview:format(L.rankNames[preview]))
            label = nil
        end
        self.details = { lines = lines, label = label }
        return lines, label
    elseif self.details then
        return self.details.lines, self.details.label
    else
        return {}
    end
end
