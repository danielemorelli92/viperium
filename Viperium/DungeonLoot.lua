local _, addon = ...
-- What the loot of a dungeon is worth for a character: for the build in play, for the
-- second one or for the other role, the best first. DungeonUpgrades keeps the answers.
local Loot = {}
addon.DungeonLoot = Loot

local function better(a, b)
    return a.delta > b.delta or (a.delta == b.delta and a.id < b.id)
end

function Loot.evaluate(items, measure, step, retainAlternatives)
    if not items then
        return
    end
    local best = {}
    local result = { upgrades = {} }
    for _, id in ipairs(items) do
        local comparison, name, problem = measure(id)
        local slot = comparison and comparison.slot
        if slot and name and addon.Upgrade.isRecommendation(comparison) then
            local choice = {
                id = id,
                name = name,
                comparisonResult = comparison.contractVersion and comparison or nil,
                delta = comparison.delta,
                metric = comparison.metric,
                partial = comparison.partial,
                previous = comparison.previous,
                slot = slot,
            }
            local discarded = choice
            if not best[slot] or better(choice, best[slot]) then
                discarded, best[slot] = best[slot], choice
            end
            local evidence = discarded and discarded.comparisonResult
            if
                retainAlternatives
                and evidence
                and evidence.dataConfidence == "observed"
                and evidence.comparisonMetric == "score"
                and not evidence.partial
            then
                result.alternatives = result.alternatives or {}
                result.alternatives[#result.alternatives + 1] = discarded
            end
        elseif problem == "upgradeLoading" then
            result.pending = true
        elseif problem == "upgradeNoEquipment" then
            result.noEquipment = true
        end
        step()
    end
    for _, choice in pairs(best) do
        result.upgrades[#result.upgrades + 1] = choice
    end
    table.sort(result.upgrades, better)
    return result
end

-- The other role the same talents and armor serve: a Cat also tanks as a
-- Bear, a damage caster also heals.
local roleOf = { feralBear = "TANK", feralCat = "physical", retribution = "physical" }
local companions = { TANK = "physical", physical = "TANK", caster = "HEALER", HEALER = "caster" }

local function roleLabel(classID, mode)
    local L = addon.L
    return (classID == 11 and L.upgradeRoleDruid or L.upgradeRoleShort)[mode]
end

local function buildLabel(member, context)
    local names = addon.L.upgradeManualModelNames
    if context.modelId and names[context.modelId] then
        return names[context.modelId]
    end
    return roleLabel(member.classID, roleOf[context.scale] or context.scale)
end

-- The role an item may be good for beside the one played: another role the
-- member declared, else the usual companion.
local function companionMode(service, member, mode)
    local Profile = addon.Profile
    local profiles = service.core and service.core.profiles
    local profile = profiles and profiles:memberProfile(member.guid)
    local combat = profile and type(profile.combat) == "table" and profile.combat
    local declared = combat and Profile.rolesOf(Profile.declaredRoles(combat)) or {}
    local played = (mode == "TANK" or mode == "HEALER") and mode or "DAMAGER"
    local available = {}
    for _, other in ipairs(addon.UpgradeSuggestions.roleModes[member.classID] or {}) do
        available[other] = true
    end
    for _, role in ipairs(#declared > 1 and declared or {}) do
        local other = role == "DAMAGER" and companions[mode] or role
        if role ~= played and available[other] then
            return other
        end
    end
    return available[companions[mode]] and companions[mode] or nil
end

--- The second talent group beside the active `loadout`: `{ loadout, label }`
--- and the label of the active build. Nil without a second build, or when both
--- are valued alike.
function Loot.second(service, member, loadout)
    local profiles = service.core and service.core.profiles
    local build = profiles and profiles.buildSnapshot and profiles.otherBuild
    local context = loadout and loadout.context
    if not build or not context then
        return nil
    end
    local paired = service:loadoutOwned(member, nil, nil, nil, nil, build)
    if not paired or not paired.context then
        return nil
    end
    local active, label = buildLabel(member, context), buildLabel(member, paired.context)
    if label == active then
        -- Two damage trees of one class: only their names differ.
        local combat = profiles.buildSnapshot.combat
        active, label = combat and combat.name, build.combat.name
        if not active or not label or active == label then
            return nil
        end
    end
    return { loadout = paired, label = label }, active
end

--- The builds an item is valued for. With two talent groups (dual
--- specialization): the active build and the second one. Otherwise the
--- profile chosen in Equipaggiamento › Per me, else the active build and
--- another role of the player (companionMode).
---
--- Returns `active` (loadout), `label`, and when known `second` or `other`
--- (`{ loadout, label }`), or `selection` with its `loadout`.
function Loot.builds(service, member)
    local loadout = service:loadoutOwned(member)
    local second, active = Loot.second(service, member, loadout)
    local selection = not second and service.chosenProfile
    if selection and selection.owner == member.guid and selection.classID == member.classID then
        local chosen = service:loadoutOwned(member, nil, nil, nil, selection)
        if chosen and chosen.context then
            return { selection = selection, loadout = chosen, label = selection.name }
        end
    end
    local context = loadout and loadout.context
    if not context then
        return {}
    end
    local builds = { active = loadout, second = second, label = active or buildLabel(member, context) }
    -- Two builds valued alike (a Druid with two Feral groups) say nothing on
    -- the other role, which stays marked as such.
    if not builds.second then
        local mode = roleOf[context.scale] or context.scale
        local other = companionMode(service, member, mode)
        local companion = other and service:loadoutOwned(member, other)
        if companion and companion.context then
            builds.other = { loadout = companion, label = roleLabel(member.classID, other) }
        end
    end
    return builds
end

--- The builds in words: "Gatto e Cura", or the only one.
function Loot.caption(builds)
    if builds.label and builds.second then
        return addon.L.activityLootBoth:format(builds.label, builds.second.label)
    end
    return builds.label
end

local ranks = { gain = 1, estimate = 2, role = 3 }

--- Whether the gain of a row is not sure: an estimate, or for the companion role.
function Loot.soft(row)
    return row.kind == "estimate" or row.kind == "role"
end

local function moreUseful(a, b)
    if ranks[a.kind] ~= ranks[b.kind] then
        return ranks[a.kind] < ranks[b.kind]
    elseif (a.percent or 0) ~= (b.percent or 0) then
        return (a.percent or 0) > (b.percent or 0)
    elseif a.delta ~= b.delta then
        return a.delta > b.delta
    end
    return (a.id or 0) < (b.id or 0)
end

local function gainKind(result)
    if result and result.slot and addon.Upgrade.isRecommendation(result) then
        return result.partial and "estimate" or "gain"
    elseif addon.UpgradeSuggestions.likelyGain(result) then
        return "estimate"
    end
end

-- A rich expedition would otherwise list every item of a weak slot.
local perSlot = 2

--- The best rows first, at most two per slot and build.
function Loot.fewPerSlot(rows)
    table.sort(rows, moreUseful)
    local shown, counts = {}, {}
    for _, row in ipairs(rows) do
        local fits = false
        for _, gain in ipairs(row.builds) do
            local key = gain.slot .. "|" .. tostring(gain.label)
            counts[key] = (counts[key] or 0) + 1
            fits = fits or counts[key] <= perSlot
        end
        if fits then
            shown[#shown + 1] = row
        end
    end
    return shown
end

--- The items worth getting, up to two per slot and build: sure gains, then
--- partial estimates, then gains for the companion role. `measure` answers
--- comparison, name and problem for the active build, already made by
--- Loot.evaluate, so only new comparisons take a step.
---
--- Each row has `builds`: one entry per build the item improves, the sure gains
--- first and then the build in play, as in Equipaggiamento (Service:pairBuilds),
--- so that a piece has one percentage everywhere (`{ label, kind, delta, percent, slot, comparisonResult }`). The
--- row repeats the values of the first.
function Loot.useful(items, service, builds, measure, step)
    local rows = {}
    local pending = false
    for _, id in ipairs(items or {}) do
        local name
        local gains = {}
        local function add(label, kind, result)
            if kind and result.slot then
                gains[#gains + 1] = {
                    label = label,
                    kind = kind,
                    slot = result.slot,
                    delta = result.delta,
                    percent = result.gainPercent,
                    comparisonResult = result,
                }
            end
        end
        local function compare(loadout)
            local result, problem, candidate = service:measure(id, loadout)
            step()
            name = name or candidate and candidate.name
            pending = pending or problem == "upgradeLoading"
            return result
        end
        if builds.selection then
            local result = compare(builds.loadout)
            if addon.UpgradeSuggestions.positive(service, result, builds.selection, true) then
                add(builds.label, result.deltaPartial and "estimate" or "gain", result)
            end
        else
            local result, known, problem = measure(id)
            name, pending = known, pending or problem == "upgradeLoading"
            add(builds.label, gainKind(result), result)
            -- A bag is worth the same whatever the build.
            local capacity = result and result.comparisonMetric == "capacity"
            if builds.second and not capacity and problem ~= "upgradeLoading" then
                local paired = compare(builds.second.loadout)
                add(builds.second.label, gainKind(paired), paired)
            elseif
                #gains == 0
                and result
                and result.item
                and builds.other
                and addon.Upgrade.recommendsArmor(result.item, builds.other.loadout.context)
            then
                local loadout = builds.other.loadout
                local other =
                    addon.Upgrade.compare(result.item, loadout.equipment, loadout.context, nil, nil, true)
                step()
                if other and other.delta > 0 and not other.deltaPartial then
                    add(builds.other.label, "role", other)
                end
            end
        end
        if name and gains[1] then
            if gains[2] and ranks[gains[2].kind] < ranks[gains[1].kind] then
                gains[1], gains[2] = gains[2], gains[1]
            end
            local best = gains[1]
            rows[#rows + 1] = {
                id = id,
                name = name,
                kind = best.kind,
                role = best.kind == "role" and best.label or nil,
                slot = best.slot,
                delta = best.delta,
                percent = best.percent,
                comparisonResult = best.comparisonResult,
                builds = gains,
            }
        end
    end
    return Loot.fewPerSlot(rows), pending
end

--- What to write beside the gain of a row of Loot.useful: the build it serves
--- when the character has two, the companion role.
function Loot.note(row, dual)
    local L = addon.L
    local parts = {}
    if row.kind == "role" then
        return L.activityLootRole:format(row.role)
    end
    if dual and row.builds and row.builds[1].label then
        local first, second = row.builds[1].label, row.builds[2] and row.builds[2].label
        parts[1] = second and L.activityLootBoth:format(first, second) or first
    end
    return parts[1] and table.concat(parts, " · ") or nil
end

local function noStep() end

--- What one item is worth for the builds of Loot.builds: its row of
--- Loot.useful, or nil when it does not improve. The second value is true
--- while the client still loads the item.
function Loot.value(id, service, builds)
    local rows, pending = Loot.useful({ id }, service, builds, function()
        local result, problem, candidate = service:measure(id, builds.active)
        return result, candidate and candidate.name, problem
    end, noStep)
    return rows[1], pending
end
