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
