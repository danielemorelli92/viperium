local _, addon = ...
local Profile = {}
addon.Profile = Profile

Profile.slots = {
    "HeadSlot",
    "NeckSlot",
    "ShoulderSlot",
    "BackSlot",
    "ChestSlot",
    "ShirtSlot",
    "TabardSlot",
    "WristSlot",
    "HandsSlot",
    "WaistSlot",
    "LegsSlot",
    "FeetSlot",
    "Finger0Slot",
    "Finger1Slot",
    "Trinket0Slot",
    "Trinket1Slot",
    "MainHandSlot",
    "SecondaryHandSlot",
    "RangedSlot",
}

Profile.armorProficiencies = { Cloth = 9078, Leather = 9077, Mail = 8737, Plate = 750, Shield = 9116 }
Profile.professionSpecializations = {
    [9787] = 164,
    [9788] = 164,
    [17039] = 164,
    [17040] = 164,
    [17041] = 164,
    [10656] = 165,
    [10658] = 165,
    [10660] = 165,
    [20219] = 202,
    [20222] = 202,
}
Profile.combatRoles = { TANK = true, HEALER = true, DAMAGER = true }
-- A choice of roles is a mask, with the bits of SignalModel.roles.
Profile.roleOrder = { "TANK", "HEALER", "DAMAGER" }
Profile.roleBits = { TANK = 1, HEALER = 2, DAMAGER = 4 }
-- Forever weapon skill lines; 473 is Fist Weapons and 3014 is Feral Combat.
Profile.weaponSkillIDs = { 43, 44, 45, 46, 54, 55, 136, 160, 162, 172, 173, 176, 226, 228, 229, 473, 3014 }
Profile.weaponSkills = {}
for _, id in ipairs(Profile.weaponSkillIDs) do
    Profile.weaponSkills[id] = true
end

local function hasBit(mask, bit)
    return math.floor(mask / bit) % 2 == 1
end

-- The finished dungeons a member shares (GuildRuns), as `combat.runs`: a list
-- of { key, at, mates }, the newest first, and `since`.
Profile.runLimit = 16

--- The roles a member declared, as a mask; 0 when the choice is automatic.
--- `preferredRoles` exists only next to a `preferred` role it contains: an
--- earlier version that changes `preferred` alone wins over an old mask.
function Profile.declaredRoles(combat)
    local bit = Profile.roleBits[combat.preferred]
    local mask = combat.preferredRoles
    if bit and addon.isInteger(mask, 1, 7) and hasBit(mask, bit) then
        return mask
    end
    return bit or 0
end

--- The one role that values equipment, among the declared ones: the role of
--- the active build when the member declared it, else the first declared.
--- Nil when the choice is automatic.
function Profile.playedRole(combat)
    local observed = Profile.roleBits[combat.role]
    if observed and hasBit(Profile.declaredRoles(combat), observed) then
        return combat.role
    end
    return combat.preferred
end

--- The roles of a mask, in the order they are shown.
function Profile.rolesOf(mask)
    local roles = {}
    for _, role in ipairs(Profile.roleOrder) do
        if hasBit(mask, Profile.roleBits[role]) then
            roles[#roles + 1] = role
        end
    end
    return roles
end

function Profile.validText(value, limit)
    return type(value) == "string" and #value > 0 and #value <= limit and not value:find("%c")
end

function Profile.id(value)
    return addon.isInteger(value, 1, 4294967295) and value or nil
end

function Profile.observeEquipment(profile, observations, at)
    local equipment = type(profile.equipment) == "table" and profile.equipment or {}
    local changed = false
    for slot, item in pairs(observations) do
        local previous = equipment[slot]
        previous = type(previous) == "table" and previous or nil
        if item.link then
            item.linkObservedAt = at
        elseif item.id then
            item.pendingLink = true
            if type(previous) == "table" and previous.id == item.id then
                item.link, item.linkObservedAt = previous.link, previous.linkObservedAt
            end
        end
        if
            not previous
            or previous.id ~= item.id
            or previous.link ~= item.link
            or previous.pendingLink ~= item.pendingLink
        then
            changed = true
        end
        equipment[slot] = item
    end
    profile.equipment = equipment
    return changed
end

--- Whether two readings hold the same professions with the same ranks: most
--- skill events are about weapons and defense, and change none of them.
function Profile.sameProfessions(former, current)
    if type(former) ~= "table" or type(former.values) ~= "table" or #former.values ~= #current.values then
        return false
    end
    for index, row in ipairs(current.values) do
        local old = former.values[index]
        for _, field in ipairs({ "slot", "id", "name", "rank", "maximum" }) do
            if type(old) ~= "table" or old[field] ~= row[field] then
                return false
            end
        end
    end
    local gone = type(former.removed) == "table" and former.removed or {}
    for id in pairs(current.removed or {}) do
        if not gone[id] then
            return false
        end
    end
    return true
end

function Profile.retireReplacedProfessions(profile, current)
    local former = profile.professions
    if not current or (former and current.observedAt <= former.observedAt) then
        return
    end
    local retired
    local function retire(id, newlyRetired)
        if newlyRetired then
            retired = retired or {}
            retired[id] = true
        end
        profile.retiredProfessions = profile.retiredProfessions or {}
        profile.retiredProfessions[id] = current.observedAt
        if profile.recipes then
            profile.recipes[id] = nil
        end
    end
    for id in pairs(current.removed or {}) do
        retire(id, not (former and former.removed and former.removed[id]))
    end
    local first, second
    for _, skill in ipairs(current.values) do
        if skill.observedAt == current.observedAt then
            if skill.slot == 1 then
                first = skill.id
            elseif skill.slot == 2 then
                second = skill.id
            end
        end
    end
    if former and first and second then
        for _, old in ipairs(former.values) do
            if old.slot <= 2 and old.id ~= first and old.id ~= second then
                retire(old.id, true)
            end
        end
    end
    return retired
end

function Profile.merge(current, incoming, direct, now)
    local function newer(old, new)
        return not old
            or new.observedAt > old.observedAt
            or (new.observedAt == old.observedAt and direct and not old.direct)
    end
    current.syncedAt = now
    if incoming.lastLogoutAt and incoming.lastLogoutAt > (current.lastLogoutAt or 0) then
        current.lastLogoutAt = incoming.lastLogoutAt
    end
    for _, key in ipairs({ "professions", "talents", "combat", "link" }) do
        local category = incoming[key]
        if category and newer(current[key], category) then
            category.direct = direct
            if key == "professions" then
                Profile.retireReplacedProfessions(current, category)
                local slots, ids = {}, {}
                for _, skill in ipairs(category.values) do
                    slots[skill.slot], ids[skill.id] = true, true
                end
                for _, old in ipairs(current[key] and current[key].values or {}) do
                    if
                        not slots[old.slot]
                        and not ids[old.id]
                        and not (category.removed and category.removed[old.id])
                    then
                        category.values[#category.values + 1] = old
                    end
                end
                table.sort(category.values, function(a, b)
                    return a.slot < b.slot
                end)
            elseif key == "combat" and current[key] and current[key].skills then
                category.skills = category.skills or {}
                for id, skill in pairs(current[key].skills) do
                    local selected = category.skills[id]
                    if not selected or selected.observedAt < skill.observedAt then
                        category.skills[id] = skill
                    end
                end
            end
            current[key] = category
        end
    end
    if incoming.equipment then
        current.equipment = current.equipment or {}
        for slot, item in pairs(incoming.equipment) do
            local old = current.equipment[slot]
            if newer(old, item) then
                item.direct = direct
                if not item.link and old and old.id == item.id then
                    item.link, item.linkObservedAt = old.link, old.linkObservedAt
                end
                current.equipment[slot] = item
            end
        end
    end
    if incoming.recipes then
        current.recipes = current.recipes or {}
        local groups = 0
        for _ in pairs(current.recipes) do
            groups = groups + 1
        end
        for skill, group in pairs(incoming.recipes) do
            if not current.recipes[skill] and groups >= 16 then
                incoming.recipes[skill] = nil
            else
                groups = groups + (current.recipes[skill] and 0 or 1)
                local old = current.recipes[skill] or { name = group.name, values = {} }
                -- Replace the table so an open recipe view refreshes after a merge.
                local values = {}
                local count = 0
                for id, recipe in pairs(old.values) do
                    values[id] = recipe
                    count = count + 1
                end
                for id, recipe in pairs(group.values) do
                    local retired = current.retiredProfessions and current.retiredProfessions[skill]
                    if
                        (not retired or recipe.observedAt > retired)
                        and newer(values[id], recipe)
                        and (values[id] or count < 1024)
                    then
                        local previous = values[id] and values[id].output
                        if previous and recipe.output then
                            recipe.output.materials = recipe.output.materials or previous.materials
                            -- A complete native read with no requirements clears old ones.
                            if not recipe.output.requirementsKnown then
                                recipe.output.requirements = recipe.output.requirements
                                    or previous.requirements
                            end
                        end
                        recipe.output = recipe.output or previous
                        recipe.direct = direct
                        count = count + (values[id] and 0 or 1)
                        values[id] = recipe
                    end
                end
                incoming.recipes[skill] = next(values) and { name = group.name, values = values } or nil
            end
        end
        for skill, group in pairs(current.recipes) do
            incoming.recipes[skill] = incoming.recipes[skill] or group
        end
        current.recipes = incoming.recipes
    end
end
