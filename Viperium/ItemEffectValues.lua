local _, addon = ...
-- What ItemEffects makes of the effects of each known item, for a client that
-- gives no readable text of them (not loaded yet, or in another language).
local Values = {}
addon.ItemEffectValues = Values

local items
--- The values of the effects of an item with this trigger, nil when unknown.
function Values.read(id, trigger)
    if not items then
        items = {}
        for key, name, stats in addon.ItemEffectValuesData:gmatch("(%d+) (%a+) ([^\n]*)\n") do
            items[key .. name] = stats
        end
        addon.ItemEffectValuesData = nil
    end
    local stats = items[tostring(id) .. tostring(trigger)]
    if not stats then
        return nil
    end
    local values = {}
    for stat, value in stats:gmatch("(%a+)=(%-?[%d%.]+)") do
        values[stat] = tonumber(value)
    end
    return values
end
