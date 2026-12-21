local _, addon = ...
if not addon.debugBuild then
    return
end

local DebugRole = {}
addon.DebugRole = DebugRole

function DebugRole.coordinator(core)
    local name = addon.configuredDebugCoordinator
    if type(name) == "string" and name ~= "" and core.roster then
        return addon.RosterReader.resolve(core.roster, name)
    end
end

local function owner(core)
    local roster, identity = core.roster, core.identity
    if
        addon.debugBuild
        and roster
        and identity
        and core:ready()
        and not core.rosterStaleAt
        and core.platform:matches(identity)
    then
        local member = DebugRole.coordinator(core)
        return member and member.guid == identity.guid and identity.guid or nil
    end
end

function DebugRole.get(core)
    local guid = owner(core)
    return guid and core.debugRoleOwner == guid and core.debugRole or nil
end

function DebugRole.set(core, role)
    if role == 0 then
        core.debugRole, core.debugRoleOwner = nil, nil
        return true
    end
    local guid = owner(core)
    if guid and addon.isInteger(role, 1, 6) then
        core.debugRole, core.debugRoleOwner = role, guid
        return true
    end
    return false
end

function DebugRole.refresh(control, parent, core, redraw)
    local allowed = owner(core)
    if not allowed or not addon.NamePicker then
        if control then
            control:Hide()
        end
        return control
    end
    local L = addon.L
    local function caption(role)
        return L.debugRole:format(L.rankNames[role] or L.debugRoleNative)
    end
    if not control then
        control = addon.NamePicker.dropdown(parent, caption(0), 192, 0, 0, function(_, menu)
            for role = 0, 6 do
                menu:CreateRadio(L.rankNames[role] or L.debugRoleNative, function()
                    return (DebugRole.get(core) or 0) == role
                end, function()
                    if DebugRole.set(core, role) then
                        redraw()
                    end
                end)
            end
        end)
        control:ClearAllPoints()
        control:SetPoint("RIGHT", parent, "RIGHT", -82, 0)
    end
    addon.NamePicker.caption(control, caption(DebugRole.get(core) or 0))
    control:Show()
    return control
end
