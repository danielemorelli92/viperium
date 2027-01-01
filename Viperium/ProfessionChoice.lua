local _, addon = ...
-- The one recipe the addon recommends for the next skill points. Home, the
-- profession cards, the guide page and Guidami all ask here, so they never
-- name different recipes. The addon works it out from the character: rank,
-- learned recipes, bags and bank, prices, income of the crafts, recipes still
-- to learn with the price of learning them (RecipeOffers). The recipe of the
-- online guides (`guide`) is one candidate like the others. It is followed
-- only when nothing can be worked out, and the page then says so.
--
-- This file knows what the character has and can make of it, ProfessionChoiceCompare
-- chooses, ProfessionChoiceAdvice says it to each page.
local Choice = {}
addon.ProfessionChoice = Choice

local Pairs, MINING = addon.ProfessionPairs, 186

--- Count of an item in the bags; the bank is not at hand while crafting. `all`,
--- when known, is the count with the bank: what is nowhere is not asked twice.
function Choice.bagCount(platform, id, all)
    if all == 0 then
        return 0
    end
    local api = platform.api
    return platform:read(
        api.C_Item and api.C_Item.GetItemCount or api.GetItemCount,
        id,
        false,
        false,
        false,
        false
    )
end

--- The same as a function of the item, for the comparisons and the plans.
function Choice.bagStock(platform)
    return function(id, all)
        return Choice.bagCount(platform, id, all)
    end
end

--- Whether a recipe is learned: the open profession window first, then the
--- recipes saved in the profile. Nil when nothing says it.
function Choice.learned(platform, recipes, skillID, recipeID)
    local group = recipes and recipes[skillID] and recipes[skillID].values
    local learned = addon.RecipeReader and addon.RecipeReader.learnedState(platform, skillID, recipeID)
    if learned == nil and group and group[recipeID] then
        return true
    end
    return learned
end

-- The colours of a read made at another rank no longer hold.
function Choice.current(skill, capture)
    return skill and capture and capture.rank == skill.rank and capture.maximum == skill.maximum
end

-- The row of a recipe in a reading of the profession window.
function Choice.captured(capture, id)
    for _, recipe in ipairs(capture and capture.recipes or {}) do
        if recipe.id == id then
            return recipe
        end
    end
end

-- What waits in the mail, bought in the auction house or sent by others.
function Choice.mailOf(prices)
    local private = prices.core and prices.core.private
    return private and type(private.mailStock) == "function" and private:mailStock() or nil
end

-- Bags, bank and mail together: what is there is not to be bought again. The
-- second result are the units in the mail. `stock` may know of more than the
-- client counts (the fish caught on the way), so it is always asked.
function Choice.ownedStock(platform, stock, mail)
    local api = platform and platform.api
    local count = api and (api.C_Item and api.C_Item.GetItemCount or api.GetItemCount)
    return function(id)
        local all = count and platform:read(count, id, true)
        all = addon.isInteger(all, 0, 10000000) and all or nil
        local bags = stock(id, all)
        bags = addon.isInteger(bags, 0, 10000000) and bags or nil
        local held = bags and all and math.max(bags, all) or bags or all
        local waiting = held and mail and mail(id, bags) or 0
        return held and held + waiting, waiting
    end
end

-- The saved profile of this character.
function Choice.profile(prices)
    local profiles = prices.core and prices.core.profiles
    return profiles
            and type(profiles.localProfile) == "function"
            and profiles:localProfile(prices.core.character)
        or nil
end

-- The saved recipes of this character's profession: { [recipe] = { output } }.
function Choice.savedRecipes(prices, skillID)
    local profile = Choice.profile(prices)
    local group = profile and profile.recipes and profile.recipes[skillID]
    return group and group.values or nil
end

-- Three lesser essences for a greater one and back, by using them: no
-- profession needed. Item pages of https://db.icy-veins.com/wow-forever/items/
-- 10939, 11174 and 16202. Shards do not combine (10978).
local essences = { { 10938, 10939 }, { 10998, 11082 }, { 11134, 11135 }, { 11174, 11175 }, { 16202, 16203 } }

-- What this character can make of its materials: the recipes of the profession,
-- those of its other ones (Mining smelts for Blacksmithing), the essences.
function Choice.makes(prices, skillID, saved)
    local result = {}
    for item, make in pairs(prices.makes(skillID, saved)) do
        result[item] = make
    end
    local profile = Choice.profile(prices)
    for _, row in ipairs(profile and profile.professions and profile.professions.values or {}) do
        local group = row.id ~= skillID and profile.recipes and profile.recipes[row.id]
        for item, make in pairs(group and prices.makes(row.id, group.values) or {}) do
            if not result[item] then
                result[item] = {
                    quantity = make.quantity,
                    materials = make.materials,
                    skill = row.id,
                    recipe = make.recipe,
                }
            end
        end
        if row.id == MINING and skillID ~= MINING then
            Pairs.smelts(row.rank, result)
        end
    end
    for _, pair in ipairs(essences) do
        local lesser, greater = pair[1], pair[2]
        result[greater] = result[greater] or { quantity = 1, materials = { { lesser, 3 } }, swap = true }
        result[lesser] = result[lesser] or { quantity = 3, materials = { { greater, 1 } }, swap = true }
    end
    return result
end

--- What the learned recipes can turn into the materials of the guided batch,
--- and where the others come from: { makes, worth(item, make), vendor(item, units),
--- place(item) }. `worth` is false when selling the materials and buying the
--- result costs less. A missing price refuses nothing. `part` says for how many
--- crafts buying the materials that lack pays (AuctionPrices.worthMaking), `bank`
--- counts what the client remembers of a bank never read. `vendor` is true for what
--- a merchant sells at the best price, or alone in that number, `place` is the
--- caller's: { map, text } of a material to gather.
function Choice.conversion(prices, skillID, place)
    if not prices then
        return { place = place }
    end
    local platform = prices.platform
    return {
        place = place,
        part = function(item, make, crafts, owned)
            -- What the player gathers is not made of bought materials.
            local gathered = addon.GatheringAdvisor and addon.GatheringAdvisor.source(item) ~= nil
            return prices:worthMaking(item, make, crafts, owned, not gathered)
        end,
        bank = function(item)
            local count = platform.api.C_Item and platform.api.C_Item.GetItemCount
                or platform.api.GetItemCount
            local bags, all = Choice.bagCount(platform, item), count and platform:read(count, item, true)
            if addon.isInteger(bags, 0, 10000000) and addon.isInteger(all, bags, 10000000) then
                return all - bags
            end
        end,
        vendor = function(item, units)
            local unit = prices:purchase(item, units)
            return unit and unit.source == "vendor" or false
        end,
        makes = prices.makes(skillID, Choice.savedRecipes(prices, skillID)),
        worth = function(item, make)
            local result, value = prices:unit(item), 0
            -- Nobody sells it: there is nothing to buy instead.
            if not result or result.quantity == 0 then
                return true
            end
            for _, row in ipairs(make.materials) do
                value = value + prices:value(row[1]) * row[2]
            end
            return value <= result.price * make.quantity
        end,
    }
end

--- { { item, quantity } } of a step with `reagents`.
function Choice.rows(result)
    local rows = {}
    for index, reagent in ipairs(result and result.reagents or {}) do
        rows[index] = { reagent.id, reagent.need }
    end
    return rows
end

-- Marks as `own` the bars whose ore this character can dig, and for a pair also
-- the parts that the crafting profession makes of what is dug: they are made, not
-- looked for or bought finished. True when the item needs no auction.
local function markOwn(prices, makes, place, item, depth, paired)
    local make = depth > 0 and makes[item]
    local part = make and paired and not make.skill and not make.swap
    if not make or make.skill ~= MINING and not part then
        local unit = prices:unit(item)
        return unit and unit.source == "vendor" or place(item) ~= nil
    end
    local own = true
    for _, row in ipairs(make.materials) do
        own = markOwn(prices, makes, place, row[1], depth - 1, paired) and own
    end
    if part then
        -- Those of the profession are kept for every plan (AuctionPrices.makes).
        make = addon.copy(make)
        makes[item] = make
    end
    make.own = own or nil
    return own
end

-- Whether the character also has the profession that gathers for this one.
local function paired(prices, skillID)
    local profile, gatherer = Choice.profile(prices), Pairs.gatherer[skillID]
    for _, row in ipairs(gatherer and profile and profile.professions and profile.professions.values or {}) do
        if row.id == gatherer then
            return true
        end
    end
    return false
end

--- What is left to do for a batch of { { item, quantity } }: the
--- AuctionPrices.plan with bags, bank and mail, plus `bank` and `mail` =
--- { [item] = units to take from there } and `sources` = { [item] = "vendor" | "gather" |
--- "auction" }. `place(item)` says whether a material can be gathered and
--- `bought(item)`, when given, whether the player chose to buy it all the same
--- (`chosen` = { [item] = true }).
function Choice.plan(prices, skillID, materials, crafts, stock, place, bought)
    local owned = Choice.ownedStock(prices.platform, stock, Choice.mailOf(prices))
    local makes = Choice.makes(prices, skillID, Choice.savedRecipes(prices, skillID))
    local chosen, pair = {}, paired(prices, skillID)
    for _, row in ipairs(materials) do
        if bought and bought(row[1]) then
            chosen[row[1]], makes[row[1]] = true, nil
        elseif makes[row[1]] then
            markOwn(prices, makes, place, row[1], 3, pair)
        end
    end
    local plan = prices:plan(materials, crafts, owned, makes)
    plan.bank, plan.mail, plan.sources, plan.chosen = {}, {}, {}, chosen
    for id, units in pairs(plan.used) do
        local bags = stock(id)
        if addon.isInteger(bags, 0, units - 1) then
            local all, waiting = owned(id)
            local mail = math.max(0, units - (all - waiting))
            plan.mail[id] = mail > 0 and mail or nil
            plan.bank[id] = units - mail > bags and units - mail - bags or nil
        end
    end
    for _, row in ipairs(plan.missing) do
        local unit = prices:purchase(row[1], row[2])
        plan.sources[row[1]] = unit and unit.source == "vendor" and "vendor"
            or not chosen[row[1]] and place(row[1]) and "gather"
            or "auction"
    end
    return plan
end
