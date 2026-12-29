local _, addon = ...
-- The next points with the recipes read in the profession window: which one, what
-- of it is in the bags and, where the guides say it, how many crafts.
local RecipeMaterials = addon.RewardRecipeMaterials
local Data = addon.RewardRecipeMaterialsData
local leatherworking = Data.leatherworking
local leatherworkingAlternative = Data.leatherworkingAlternative
local leatherworkingYellow = Data.leatherworkingYellow
local cookingBands = Data.cookingBands
local cookingYellow = Data.cookingYellow
local leatherworkingEstimates = Data.leatherworkingEstimates
local firstAidBatches = Data.firstAidBatches

local tiers = { optimal = 3, medium = 2, easy = 1 }

local stockEvidence = { covered = 3, short = 2, unknown = 1 }

-- This checks one craft, not a series or a guaranteed skill point. Bound
-- both rows and distinct item count reads; no scan of bags or recipe panels.
function RecipeMaterials.nextPoints(skill, capture, stock, preferredRecipe)
    if not skill or skill.rank >= skill.maximum then
        return nil
    end
    local result = { target = math.min(skill.rank + 5, skill.maximum), state = "uncaptured" }
    if not capture or capture.rank ~= skill.rank or capture.maximum ~= skill.maximum then
        return result
    end
    local gated, counts, reads = false, {}, 0
    local function materialState(slots)
        if not slots or #slots > 6 then
            return "unknown"
        end
        local totals = {}
        local ids = {}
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
            if counts[id] == nil and reads < 12 then
                reads = reads + 1
                local count = stock(id)
                counts[id] = addon.isInteger(count, 0, 10000000) and count or false
            end
            local count = counts[id]
            unknown = unknown or not count
            if count and count < totals[id] then
                shortages = shortages or {}
                shortages[id] = totals[id] - count
            end
        end
        return shortages and "short" or unknown and "unknown" or "covered", shortages, unknown, totals
    end
    local bestTier, bestPriority, bestStock, bestTotals = 0, 0, 0, nil
    local preferCookable = skill.id == 185
    local rows = capture.recipes or {}
    for i = 1, math.min(24, #rows) do
        local recipe = rows[i]
        local tier = tiers[recipe.difficulty]
        if recipe.skillUpConfirmed and recipe.gates == "gated" then
            gated = true
        elseif
            recipe.skillUpConfirmed
            and recipe.gates == "clear"
            and tier
            and (preferCookable or tier >= bestTier)
        then
            local materials, shortages, stockIncomplete, totals = materialState(recipe.materials)
            local evidence = stockEvidence[materials]
            local priority = tier + (preferCookable and materials == "covered" and 3 or 0)
            if
                priority > bestPriority
                or (
                    priority == bestPriority
                    and (
                        evidence > bestStock
                        or (
                            evidence == bestStock
                            and (
                                recipe.id == preferredRecipe
                                or (result.recipe.id ~= preferredRecipe and recipe.id < result.recipe.id)
                            )
                        )
                    )
                )
            then
                result.recipe, result.state, result.shortages = recipe, materials, shortages
                result.stockIncomplete = stockIncomplete
                bestTier, bestPriority, bestStock, bestTotals = tier, priority, evidence, totals
            end
        end
    end
    if not result.recipe then
        result.state = gated and "gated" or "unconfirmed"
    end

    if result.state == "short" then
        local alternativeTier = 0

        for i = 1, math.min(24, #rows) do
            local recipe = rows[i]
            local tier = tiers[recipe.difficulty]

            if
                recipe.skillUpConfirmed
                and recipe.gates == "clear"
                and tier
                and tier < bestTier
                and tier >= alternativeTier
                and materialState(recipe.materials) == "covered"
                and (tier > alternativeTier or recipe.id < result.coveredAlternative.id)
            then
                result.coveredAlternative = recipe
                alternativeTier = tier
            end
        end
    end

    if bestTotals then
        result.reagents = {}
        for id, quantity in pairs(bestTotals) do
            result.reagents[#result.reagents + 1] = { id = id, need = quantity, have = counts[id] or nil }
        end
        table.sort(result.reagents, function(a, b)
            return a.id < b.id
        end)
    end

    local firstAidBatch = skill.id == 129 and firstAidBatches[skill.rank]
    if
        firstAidBatch
        and skill.maximum >= firstAidBatch[1]
        and result.recipe
        and result.recipe.id == firstAidBatch[2]
        and bestTotals
        and #result.reagents == 1
        and bestTotals[firstAidBatch[3]] == firstAidBatch[4]
    then
        result.target, result.craftCount, result.estimatedCraftCount =
            firstAidBatch[1], firstAidBatch[5], true
    end

    if
        skill.id == 185
        and skill.rank == 175
        and skill.maximum >= 225
        and result.recipe
        and result.recipe.id == 15855
        and bestTotals
        and #result.reagents == 2
        and bestTotals[12184] == 1
        and bestTotals[2692] == 1
    then
        -- The Forever guide estimates 55 Roast Raptors for the full 175–225 interval.
        -- https://www.wow-professions.com/forever/cooking-leveling-guide
        result.target, result.craftCount, result.estimatedCraftCount = 225, 55, true
    elseif skill.id == 185 and result.recipe and bestTotals and result.recipe.difficulty == "optimal" then
        for index, band in ipairs(cookingBands) do
            local nextBand = cookingBands[index + 1]
            local target = math.min(skill.maximum, nextBand and nextBand[1] or 300, cookingYellow[band[2]])
            if skill.rank >= band[1] and skill.rank < target and result.recipe.id == band[2] then
                result.target, result.craftCount = target, target - skill.rank
                break
            end
        end
    end

    if skill.id == 165 and result.recipe and skill.rank < 300 then
        local band, bandTarget
        for index = #leatherworking, 1, -1 do
            if skill.rank >= leatherworking[index][1] then
                band = leatherworking[index]
                local nextBand = leatherworking[index + 1]
                bandTarget = math.min(skill.maximum, nextBand and nextBand[1] or 300)
                break
            end
        end
        local recipe = result.recipe
        if band and band[2] == recipe.id and recipe.difficulty == "medium" then
            local estimate = leatherworkingEstimates[recipe.id]
            if estimate and skill.rank == estimate.start and bandTarget == estimate.target then
                result.target, result.craftCount, result.estimatedCraftCount =
                    estimate.target, estimate.crafts, true
            end
        elseif band and recipe.difficulty == "optimal" and bestTotals and #result.reagents > 0 then
            -- nextPoints only gets here for the current learned, eligible recipe at the observed rank.
            -- Use its difficulty, not the identity or color of the suggested route recipe.
            local alternate = leatherworkingAlternative[recipe.id]
            local match = true
            if alternate then
                local expectedCount = 0
                for item, quantity in pairs(alternate.materials) do
                    expectedCount = expectedCount + 1
                    if bestTotals[item] ~= quantity then
                        match = false
                    end
                end
                match = match and expectedCount == #result.reagents
            end
            if match then
                local yellow = leatherworkingYellow[recipe.id] or (alternate and alternate.yellow)
                if yellow and skill.rank < yellow then
                    result.target = math.min(bandTarget, yellow)
                    result.craftCount = result.target - skill.rank
                    result.estimatedCraftCount = band[2] ~= recipe.id or nil
                    result.orangeBatch = true
                else
                    -- A current orange read supports the next craft only, not a future color.
                    result.target, result.craftCount = skill.rank + 1, 1
                    result.orangeBatch, result.orangeSingleCraft = true, true
                end
            end
        end
    end

    if skill.id == 165 and bestTotals then
        result.leatherworkingStock = {
            thick = bestTotals[4304] and { have = counts[4304] or nil, need = bestTotals[4304] },
            silken = bestTotals[4291] and { have = counts[4291] or nil, need = bestTotals[4291] },
        }
    end
    return result
end

-- Use only the current character's learned schematic and the documented
-- orange interval. Saved conditions and bag quantities are never evidence.
function RecipeMaterials.savedGuardianBatch(skill, progress, recipes, live, stock)
    if
        skill.id ~= 165
        or not progress.recipe
        or progress.recipe.id ~= 7156
        or (live.state ~= "uncaptured" and not (live.recipe and live.recipe.id == 7156 and not live.reagents))
    then
        return nil
    end
    local group = recipes and recipes[165]
    local learned = group and group.values and group.values[7156]
    local output = learned and learned.output
    local target = math.min(skill.maximum, leatherworkingYellow[7156])
    if
        skill.rank >= target
        or not output
        or output.item ~= 5966
        or not addon.RecipeReader.guardianMaterials(output.materials)
    then
        return nil
    end
    local reagents = {}
    for _, slot in ipairs(output.materials) do
        local id = slot.options[1].id
        local have = stock(id)
        reagents[#reagents + 1] = {
            id = id,
            need = slot.quantity,
            have = addon.isInteger(have, 0, 10000000) and have or nil,
        }
    end
    table.sort(reagents, function(a, b)
        return a.id < b.id
    end)
    return {
        state = "savedBatch",
        target = target,
        craftCount = target - skill.rank,
        reagents = reagents,
        recipe = {
            id = 7156,
            name = progress.recipe.name,
            item = output.item,
            outputMinimum = output.minimum,
            outputMaximum = output.maximum,
        },
    }
end
