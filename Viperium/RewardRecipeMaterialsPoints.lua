local _, addon = ...
-- The next points with the recipes read in the profession window: which one, what
-- of it is in the bags and, where the guides say it, how many crafts.
local RecipeMaterials = addon.RewardRecipeMaterials
local Data = addon.RewardRecipeMaterialsData
local cookingBands = Data.cookingBands
local cookingYellow = Data.cookingYellow
local firstAidBatches = Data.firstAidBatches

local FIRST_AID, COOKING = 129, 185
local tiers = { optimal = 3, medium = 2, easy = 1 }
local stockEvidence = { covered = 3, short = 2, unknown = 1 }
-- Bounds on the rows and on the different items counted: no scan of the bags.
local MOST_RECIPES, MOST_ITEMS = 24, 12

-- One craft against the bags: "covered", "short" or "unknown", the units that
-- are missing, whether a count could not be read, and the units it takes.
local function materialState(bags, slots)
    if not slots or #slots > 6 then
        return "unknown"
    end
    local totals, ids = {}, {}
    for _, slot in ipairs(slots) do
        local reagent = slot.options and #slot.options == 1 and slot.options[1]
        if
            not reagent
            or reagent.currency
            or not addon.Profile.id(reagent.id)
            or not addon.isInteger(slot.quantity, 1, 65535)
        then
            return "unknown"
        end
        if totals[reagent.id] == nil then
            ids[#ids + 1] = reagent.id
        end
        totals[reagent.id] = (totals[reagent.id] or 0) + slot.quantity
    end
    local unknown, shortages = false, nil
    for _, id in ipairs(ids) do
        if bags.counts[id] == nil and bags.reads < MOST_ITEMS then
            bags.reads = bags.reads + 1
            local count = bags.stock(id)
            bags.counts[id] = addon.isInteger(count, 0, 10000000) and count or false
        end
        local count = bags.counts[id]
        unknown = unknown or not count
        if count and count < totals[id] then
            shortages = shortages or {}
            shortages[id] = totals[id] - count
        end
    end
    return shortages and "short" or unknown and "unknown" or "covered", shortages, unknown, totals
end

-- Whether a recipe comes before the best one so far: colour, for Cooking what
-- can be cooked now above all, then what the bags hold, then the guides.
local function before(entry, best, preferred)
    if not best or entry.priority ~= best.priority then
        return not best or entry.priority > best.priority
    elseif entry.evidence ~= best.evidence then
        return entry.evidence > best.evidence
    end
    return entry.recipe.id == preferred or best.recipe.id ~= preferred and entry.recipe.id < best.recipe.id
end

-- The best of the recipes sure to give points: { recipe, tier, state, shortages,
-- unread, totals }. The second result is true when one of them waits for
-- something else than its materials, as a fire.
local function bestRecipe(rows, bags, cooking, preferred)
    local best, gated = nil, false
    for index = 1, math.min(MOST_RECIPES, #rows) do
        local recipe = rows[index]
        local tier = tiers[recipe.difficulty]
        if recipe.skillUpConfirmed and recipe.gates == "gated" then
            gated = true
        elseif
            recipe.skillUpConfirmed
            and recipe.gates == "clear"
            and tier
            and (cooking or not best or tier >= best.tier)
        then
            local state, shortages, unread, totals = materialState(bags, recipe.materials)
            local entry = {
                recipe = recipe,
                tier = tier,
                priority = tier + (cooking and state == "covered" and 3 or 0),
                evidence = stockEvidence[state],
                state = state,
                shortages = shortages,
                unread = unread,
                totals = totals,
            }
            best = before(entry, best, preferred) and entry or best
        end
    end
    return best, gated
end

-- While something of the best recipe is missing: the best of the easier ones
-- with every material in the bags.
local function coveredAlternative(rows, bags, best)
    local found, foundTier = nil, 0
    for index = 1, math.min(MOST_RECIPES, #rows) do
        local recipe = rows[index]
        local tier = tiers[recipe.difficulty]
        if
            recipe.skillUpConfirmed
            and recipe.gates == "clear"
            and tier
            and tier < best.tier
            and tier >= foundTier
            and materialState(bags, recipe.materials) == "covered"
            and (tier > foundTier or recipe.id < found.id)
        then
            found, foundTier = recipe, tier
        end
    end
    return found
end

local function reagentRows(totals, counts)
    local rows = {}
    for id, quantity in pairs(totals) do
        rows[#rows + 1] = { id = id, need = quantity, have = counts[id] or nil }
    end
    table.sort(rows, function(a, b)
        return a.id < b.id
    end)
    return rows
end

-- How many crafts the guides give for the stretch that starts at this rank, by
-- profession. `totals` is nil for a recipe whose materials are not readable.
local lots = {}

lots[FIRST_AID] = function(result, skill, totals)
    local batch = firstAidBatches[skill.rank]
    if
        batch
        and totals
        and skill.maximum >= batch[1]
        and result.recipe.id == batch[2]
        and #result.reagents == 1
        and totals[batch[3]] == batch[4]
    then
        result.target, result.craftCount, result.estimatedCraftCount = batch[1], batch[5], true
    end
end

lots[COOKING] = function(result, skill, totals)
    local recipe = result.recipe
    if not totals then
        return
    elseif
        skill.rank == 175
        and skill.maximum >= 225
        and recipe.id == 15855
        and #result.reagents == 2
        and totals[12184] == 1
        and totals[2692] == 1
    then
        -- The Forever guide estimates 55 Roast Raptors for the full 175–225 interval.
        -- https://www.wow-professions.com/forever/cooking-leveling-guide
        result.target, result.craftCount, result.estimatedCraftCount = 225, 55, true
    elseif recipe.difficulty == "optimal" then
        for index, band in ipairs(cookingBands) do
            local nextBand = cookingBands[index + 1]
            local target = math.min(skill.maximum, nextBand and nextBand[1] or 300, cookingYellow[band[2]])
            if skill.rank >= band[1] and skill.rank < target and recipe.id == band[2] then
                result.target, result.craftCount = target, target - skill.rank
                break
            end
        end
    end
end

--- The recipe for the next points among those read in the profession window at
--- this rank, with one craft of it against the bags: not a series, nor a point
--- for sure. `preferredRecipe` is the documented one, taken when all else is equal.
function RecipeMaterials.nextPoints(skill, capture, stock, preferredRecipe)
    if not skill or skill.rank >= skill.maximum then
        return nil
    end
    local result = { target = math.min(skill.rank + 5, skill.maximum), state = "uncaptured" }
    if not capture or capture.rank ~= skill.rank or capture.maximum ~= skill.maximum then
        return result
    end
    local rows, bags = capture.recipes or {}, { stock = stock, counts = {}, reads = 0 }
    local best, gated = bestRecipe(rows, bags, skill.id == COOKING, preferredRecipe)
    if not best then
        result.state = gated and "gated" or "unconfirmed"
        return result
    end
    local totals = best.totals
    result.recipe, result.state = best.recipe, best.state
    result.shortages, result.stockIncomplete = best.shortages, best.unread
    result.coveredAlternative = best.state == "short" and coveredAlternative(rows, bags, best) or nil
    result.reagents = totals and reagentRows(totals, bags.counts)
    local lot = lots[skill.id]
    if lot then
        lot(result, skill, totals)
    end
    return result
end
