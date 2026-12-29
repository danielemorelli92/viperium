local _, addon = ...
-- Progressione › Equipaggiamento, one class in several files that load in the
-- order of Viperium.toc: the names of the builds (this one), the texts of a
-- row, the list kept for the next login, the pages of the lists, the reading of
-- the character, the layout and the drawing of a list, the actions, the first
-- look and the page itself. `View.ui` holds the helpers that they share.
local L, Suggestions = addon.L, addon.UpgradeSuggestions

local View = { pageSize = 6, maxRows = 16, grouping = "source" }
View.__index = View
addon.UpgradeView = View

local function manualName(row)
    if row.kind == "model" then
        return L.upgradeManualModelNames[row.id] or row.id
    end
    return L.upgradeManualGeneric:format(L.upgradeModes[row.id])
end

-- The role each specific model plays, for its menu icon and its order.
local modelRoles = { feralBear = "TANK", feralCat = "physical", retribution = "physical" }
for _, specs in pairs(addon.ClassSpecs.list) do
    for _, spec in ipairs(specs) do
        modelRoles[spec.id] = spec.mode
    end
end
for _, rows in pairs(addon.PvpWeights.list) do
    for _, row in ipairs(rows) do
        modelRoles[row.id] = modelRoles[row.base]
    end
end

local function personalMember(core)
    local members = core.roster and core.roster.members
    return members and core.character and members[core.character]
end

function View:activeBuildName()
    local core = self.core
    if not core:verified() then
        return
    end
    local member = personalMember(core)
    local profiles = core.profiles
    if not member or not profiles then
        return
    end
    local snapshot = profiles.buildSnapshot
    local profile = member
        and snapshot
        and not profiles.buildTransition
        and profiles:localProfile(core.character)
    if not profile then
        return
    end
    local scoring = profiles:scoringProfile(core.character, profile)
    if scoring.buildStatus ~= "committed" then
        return
    end
    if
        self.autoSnapshot ~= snapshot
        or self.autoClass ~= member.classID
        or self.autoOwner ~= core.character
    then
        self.autoSnapshot, self.autoClass, self.autoOwner = snapshot, member.classID, core.character
        local build = addon.Upgrade.resolveBuild(member, scoring)
        self.autoName = build.supported
                and build.variant
                and (L.upgradeManualModelNames[build.variant] or build.variant)
            or nil
    end
    return self.autoName
end

-- The damage kind of the classes with one.
local damageKinds = addon.Upgrade.damageKinds

local roleOrder = { TANK = 1, physical = 2, caster = 3, HEALER = 4 }

-- A role as the item detail names it (Druid: Orso, Gatto, Equilibrio, Cura).
local function roleLabel(classID, role)
    return classID == 11 and L.upgradeRoleDruid[role] or L.upgradeModes[role]
end

-- The short name of a resolved build: its model's role, or the role the
-- character declares when no model covers it.
function View.buildLabel(member, build)
    if build.supported and build.variant then
        local role = modelRoles[build.variant]
        return member.classID == 11 and role and L.upgradeRoleDruid[role]
            or L.upgradeManualModelNames[build.variant]
            or build.variant
    end
    local role = build.role == "DAMAGER" and damageKinds[member.classID] or build.role
    return role and roleOrder[role] and roleLabel(member.classID, role) or nil
end

-- The profiles a player chooses between: the class models and, for the
-- roles no model covers, the generic profile of that role. A class with
-- no role table gets the generic profile of its damage kind.
function View.buildProfiles(member)
    local available, rows, covered = {}, {}, {}
    for _, row in ipairs(member and addon.Upgrade.manualProfiles(member) or {}) do
        available[row.key] = row
        if row.kind == "model" and not row.pvp then
            local role = modelRoles[row.id]
            if role then
                covered[role] = true
            end
            rows[#rows + 1] = {
                key = row.key,
                id = row.id,
                kind = row.kind,
                role = role,
                order = #rows,
                label = role and member.classID == 11 and L.upgradeRoleDruid[role] or manualName(row),
            }
        end
    end
    local wanted = Suggestions.roleModes[member and member.classID]
        or { member and damageKinds[member.classID] or "physical" }
    for _, role in ipairs(wanted) do
        local row = available["generic:" .. role]
        if row and not covered[role] then
            rows[#rows + 1] = {
                key = row.key,
                id = row.id,
                kind = row.kind,
                role = role,
                label = roleLabel(member.classID, role),
            }
        end
    end
    table.sort(rows, function(a, b)
        local x, y = roleOrder[a.role] or 9, roleOrder[b.role] or 9
        if x ~= y then
            return x < y
        elseif a.order and b.order then
            return a.order < b.order
        end
        return a.key < b.key
    end)
    return rows
end

-- The active build's short name for Diagnostica (no view needed).
function View.activeBuildLabel(core)
    local member = core:verified() and personalMember(core)
    local profiles = core.profiles
    local profile = member
        and profiles
        and profiles.buildSnapshot
        and not profiles.buildTransition
        and profiles:localProfile(core.character)
    if not profile then
        return nil
    end
    local scoring = profiles:scoringProfile(core.character, profile)
    if scoring.buildStatus ~= "committed" then
        return nil
    end
    return View.buildLabel(member, addon.Upgrade.resolveBuild(member, scoring))
end

-- The build of the second talent group, when the client gave it.
function View.secondBuildLabel(core)
    local member = core:verified() and personalMember(core)
    local other = member and core.profiles and core.profiles.otherBuild
    return other and View.buildLabel(member, addon.Upgrade.resolveBuild(member, other)) or nil
end

function View:automaticCaption()
    local name = self:activeBuildName()
    return name and L.upgradeAutomaticNamed:format(name) or L.upgradeAutomaticBuildUnknown
end

function View:manualCaption()
    local selection = self.manualSelection
    if selection then
        -- Only a hand can choose a build against players: its name says it.
        return selection.pvp and selection.name or L.upgradeManualNamed:format(selection.name)
    end
    return self:automaticCaption()
end

View.ui = {
    damageKinds = damageKinds,
    manualName = manualName,
    modelRoles = modelRoles,
    personalMember = personalMember,
}
