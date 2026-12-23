local _, addon = ...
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

--- The builds the loot of an expedition is valued for: the profile chosen in
--- Equipaggiamento › Per me, else the active build and its companion role.
function Loot.builds(service, member)
    local selection = service.chosenProfile
    if selection and selection.owner == member.guid and selection.classID == member.classID then
        local loadout = service:loadout(member, nil, nil, nil, selection)
        if loadout and loadout.context then
            return { selection = selection, loadout = loadout, label = selection.name }
        end
    end
    local loadout = service:loadout(member)
    local context = loadout and loadout.context
    if not context then
        return {}
    end
    local mode = roleOf[context.scale] or context.scale
    local builds = { active = loadout, label = roleLabel(member.classID, mode) }
    local modes = addon.UpgradeSuggestions.roleModes[member.classID]
    for _, other in ipairs(modes or {}) do
        if other == companions[mode] then
            local companion = service:loadout(member, other)
            if companion and companion.context then
                builds.other = { loadout = companion, label = roleLabel(member.classID, other) }
            end
        end
    end
    return builds
end

local ranks = { gain = 1, estimate = 2, role = 3 }

local function moreUseful(a, b)
    if ranks[a.kind] ~= ranks[b.kind] then
        return ranks[a.kind] < ranks[b.kind]
    elseif (a.percent or 0) ~= (b.percent or 0) then
        return (a.percent or 0) > (b.percent or 0)
    elseif a.delta ~= b.delta then
        return a.delta > b.delta
    end
    return a.id < b.id
end

-- A rich expedition would otherwise list every item of a weak slot.
local perSlot = 2

--- The items worth getting, up to two per slot: sure gains, then
--- partial estimates, then gains for the companion role. `measure` answers
--- comparison, name and problem for the active build, already made by
--- Loot.evaluate, so only new comparisons take a step.
function Loot.useful(items, service, builds, measure, step)
    local Suggestions = addon.UpgradeSuggestions
    local rows = {}
    local pending = false
    for _, id in ipairs(items or {}) do
        local result, name, problem, kind, label
        if builds.selection then
            local candidate
            result, problem, candidate = service:measure(id, builds.loadout)
            step()
            name = candidate and candidate.name
            if Suggestions.positive(service, result, builds.selection, true) then
                kind = result.deltaPartial and "estimate" or "gain"
            end
        else
            result, name, problem = measure(id)
            if result and result.slot and addon.Upgrade.isRecommendation(result) then
                kind = result.partial and "estimate" or "gain"
            elseif Suggestions.likelyGain(result) then
                kind = "estimate"
            elseif result and result.item and builds.other then
                local loadout = builds.other.loadout
                local other = addon.Upgrade.compare(
                    result.item,
                    loadout.equipment,
                    loadout.context,
                    nil,
                    nil,
                    nil,
                    true
                )
                step()
                if other and other.slot and other.delta > 0 and not other.deltaPartial then
                    result, kind, label = other, "role", builds.other.label
                end
            end
        end
        pending = pending or problem == "upgradeLoading"
        if kind and name and result.slot then
            rows[#rows + 1] = {
                id = id,
                name = name,
                kind = kind,
                role = label,
                slot = result.slot,
                delta = result.delta,
                percent = result.gainPercent,
                comparisonResult = result,
            }
        end
    end
    table.sort(rows, moreUseful)
    local shown, slots = {}, {}
    for _, row in ipairs(rows) do
        slots[row.slot] = (slots[row.slot] or 0) + 1
        if slots[row.slot] <= perSlot then
            shown[#shown + 1] = row
        end
    end
    return shown, pending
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
