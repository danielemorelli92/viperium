local _, addon = ...
local L = addon.L
local display = addon.Widgets.display
local AdminView = {}
AdminView.__index = AdminView
addon.AdminView = AdminView

function AdminView.new(core)
    return setmetatable({ core = core }, AdminView)
end

local function adminLines(core, authority)
    local master = core.policy.master
    local lines = {}
    if authority == "master" then
        local mapping = addon.Permissions.rankMapping(core.roster, master)
        lines = {
            master and L.rankMappingSaved or mapping and L.rankMappingAutomatic or L.rankMappingUnavailable,
            L.mapCommand,
            L.delegateCommand,
        }
        local native, byKey = {}, {}
        for order = 2, 32 do
            local rank = core.roster.ranks[order]
            if rank then
                local label = display(rank.label)
                native[#native + 1] = ("%d %s"):format(order, label)
                byKey[rank.key] = label
            end
        end
        lines[#lines + 1] = L.nativeRanks:format(#native > 0 and table.concat(native, ", ") or L.none)
        for role = 2, 6 do
            local key = mapping and mapping[role - 1]
            lines[#lines + 1] = L.mapLine:format(role, L.rankNames[role], key and byKey[key] or L.none)
        end
        local member = master and master.delegate and core.roster.members[master.delegate]
        local active = member and addon.Permissions.canManage(core.roster, master, member.guid) == "deputy"
        lines[#lines + 1] =
            L.delegateStatus:format(active and member.target and display(member.target) or L.none)
    end
    lines[#lines + 1] = L.capCommand
    local caps = core.policy.deputy and core.policy.deputy.caps
        or master and master.caps
        or addon.Permissions.defaultCaps
    for i, definition in ipairs(addon.Permissions.capabilities) do
        local level = tonumber(caps:sub(i, i))
        lines[#lines + 1] = L.capLine:format(
            L[definition.label],
            L.capabilityCodes[definition.key],
            L.rankNames[level] or L.off
        )
    end
    return lines
end

function AdminView:refreshAccess()
    local core = self.core
    local authority = core.policy:manage()
    local preview = addon.DebugRole and addon.DebugRole.get(core)
    if preview then
        authority = preview == 1 and "master" or preview == 2 and "deputy" or nil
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
        if
            authority == "master"
            and automatic
            and core.policy.master
            and table.concat(core.policy.master.ranks, ",") ~= table.concat(automatic, ",")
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
