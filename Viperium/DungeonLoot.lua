local _, addon = ...
local Loot = {}
addon.DungeonLoot = Loot

local function better(a, b)
    return a.delta > b.delta or (a.delta == b.delta and a.id < b.id)
end

function Loot.evaluate(bosses, measure, step)
    if not bosses then
        return
    end
    local best, seen = {}, {}
    local result = { upgrades = {} }
    for _, items in pairs(bosses) do
        for _, id in ipairs(items) do
            if not seen[id] then
                seen[id] = true
                local comparison, name, problem = measure(id)
                local slot = comparison and comparison.slot
                if slot and name and comparison.delta > 0 then
                    local choice = {
                        id = id,
                        name = name,
                        delta = comparison.delta,
                        metric = comparison.metric,
                        partial = comparison.partial,
                        previous = comparison.previous,
                        slot = slot,
                    }
                    if not best[slot] or better(choice, best[slot]) then
                        best[slot] = choice
                    end
                elseif problem == "upgradeLoading" then
                    result.pending = true
                elseif problem == "upgradeNoEquipment" then
                    result.noEquipment = true
                end
                step()
            end
        end
    end
    for _, choice in pairs(best) do
        result.upgrades[#result.upgrades + 1] = choice
    end
    table.sort(result.upgrades, better)
    return result
end
