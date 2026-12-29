local _, addon = ...
-- The variants of a slot of Equipaggiamento with all their ways: the same piece
-- of many lists becomes one choice, measured once, the easiest way first.
local Rewards = {}
addon.RewardEquipment = Rewards

local order = { ready = 1, locked = 2, unknown = 3 }
local effortOrder = { low = 1, moderate = 2, high = 3, unknown = 4 }
local sourceKinds = {
    bags = true,
    bank = true,
    dungeon = true,
    quest = true,
    craft = true,
    reputation = true,
    event = true,
    recipe = true,
    vendor = true,
    world = true,
    pvp = true,
}

local function byKey(a, b)
    return a.key < b.key
end

local function easierSource(a, b)
    if a.state ~= b.state then
        return order[a.state] < order[b.state]
    end
    if a.effort ~= b.effort then
        return effortOrder[a.effort] < effortOrder[b.effort]
    end
    return byKey(a, b)
end

local function better(a, b)
    if a.state ~= b.state then
        return order[a.state] < order[b.state]
    end
    if a.effort ~= b.effort then
        return effortOrder[a.effort] < effortOrder[b.effort]
    end
    if a.comparison.delta ~= b.comparison.delta then
        return a.comparison.delta > b.comparison.delta
    end
    return byKey(a, b)
end

-- A way to get a variant, joined to the same way of another list. What two
-- lists say differently is not known.
local function addSource(sources, source)
    local kind = sourceKinds[source.kind] and source.kind or nil
    local state = order[source.state] and source.state or "unknown"
    -- A tier without a player-facing reason is not an estimate.
    local reason = type(source.effortReason) == "string" and source.effortReason ~= "" and source.effortReason
    local effort = reason and effortOrder[source.effort] and source.effort or "unknown"
    local previous = sources[source.key]
    if not previous then
        sources[source.key] = {
            key = source.key,
            kind = kind,
            state = state,
            effort = effort,
            effortReason = effort ~= "unknown" and reason or nil,
            data = source,
        }
        return
    end
    if previous.kind ~= kind then
        previous.kind = nil
    end
    if previous.state ~= state then
        previous.state = "unknown"
    end
    if previous.effort ~= effort or (effort ~= "unknown" and previous.effortReason ~= reason) then
        previous.effort, previous.effortReason = "unknown", nil
    end
end

-- The variants of the rows by key, each with its ways, and the keys in order.
local function variantsOf(rows)
    local variants, keys = {}, {}
    for _, row in ipairs(rows) do
        local source = row.source
        if type(row.key) == "string" and row.item ~= nil and source and type(source.key) == "string" then
            local variant = variants[row.key]
            if not variant then
                variant = { key = row.key, item = row.item, name = row.name, sources = {} }
                variants[row.key] = variant
                keys[#keys + 1] = row.key
            end
            addSource(variant.sources, source)
        end
    end
    table.sort(keys)
    return variants, keys
end

local function observed(comparison)
    return comparison.dataConfidence == "observed" and not comparison.partial and not comparison.deltaPartial
end

-- Measure each resolved variant once for the current profile. A profile
-- chosen by hand passes accept: its estimates are never observed, and accept
-- alone says which are listed, partial ones included.
function Rewards.buildCache(rows, measure, current, accept)
    local cache = {}
    local variants, keys = variantsOf(rows)
    for _, key in ipairs(keys) do
        local variant = variants[key]
        local comparison, notApplicable = measure(variant.item)
        local sure = comparison and current(comparison) and (accept or observed)(comparison)
        if not sure then
            variant.verify = not notApplicable
        elseif
            comparison.slot
            and comparison.comparisonMetric == "score"
            and (accept or addon.Upgrade.isRecommendation(comparison))
        then
            variant.comparison = comparison
        end
        if variant.verify or variant.comparison then
            local sources = {}
            for _, source in pairs(variant.sources) do
                sources[#sources + 1] = source
            end
            table.sort(sources, easierSource)
            variant.sources = sources
            cache[#cache + 1] = variant
        end
    end
    return cache
end

-- A nil kind selects all routes. Cached route records and comparisons are read-only.
function Rewards.project(cache, kind)
    local result = { slots = {}, verify = {} }
    for _, variant in ipairs(cache) do
        local sources = {}
        for _, source in ipairs(variant.sources) do
            if kind == nil or source.kind == kind then
                sources[#sources + 1] = source
            end
        end
        local bestSource = sources[1]
        if bestSource then
            local view = {
                key = variant.key,
                item = variant.item,
                name = variant.name,
                sources = sources,
                bestSource = bestSource,
                state = bestSource.state,
                effort = bestSource.effort,
                comparison = variant.comparison,
            }
            if variant.verify or view.state == "unknown" then
                result.verify[#result.verify + 1] = view
            else
                local slot = view.comparison.slot
                local choices = result.slots[slot] or {}
                choices[#choices + 1] = view
                result.slots[slot] = choices
            end
        end
    end
    for _, choices in pairs(result.slots) do
        table.sort(choices, better)
    end
    return result
end
