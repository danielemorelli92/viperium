local _, addon = ...
-- What the materials of a recipe cost: what is owned, what is bought and what
-- is better made with the recipes this character has.
local Prices = addon.AuctionPrices

-- What is left to buy for `crafts` crafts of { id, need, have } reagents.
-- `known` is false while a missing reagent has no price; an unread bag count
-- counts as nothing owned.
function Prices:cost(reagents, crafts)
    local result = { total = 0, known = true, priced = 0, unpriced = 0, sources = {} }
    for _, reagent in ipairs(reagents or {}) do
        local missing = math.max(0, reagent.need * crafts - (reagent.have or 0))
        if missing > 0 then
            local unit = self:purchase(reagent.id, missing)
            if unit then
                result.total = result.total + unit.price * missing
                result.priced = result.priced + 1
                if unit.source ~= "vendor" then
                    result.age = math.max(result.age or 0, unit.age)
                    result.sources[unit.source] = true
                end
            else
                result.unpriced, result.known = result.unpriced + 1, false
            end
        end
    end
    return result
end

-- Materials a player makes only once every few days are never "made".
local cooldowns = { [14342] = true } -- Mooncloth

local ALCHEMY = 171 -- its intermediate products are transmutes, on a cooldown

-- In how many crafts a missing material may be made best, the rest bought when
-- it has a price (`unit`): all of them (`times`), those for which one of its
-- materials is all owned, those that the units on sale do not cover (`onSale`,
-- when they are too few) and those for which enough of its materials is owned
-- or on sale. `have(owned, id)` is below zero for units bought already.
local function splits(prices, make, times, unit, onSale, have, owned)
    local result = { times }
    if not unit then
        return result
    end
    local ready, enough = 0, times
    for _, row in ipairs(make.materials) do
        local count = have(owned, row[1])
        ready = math.max(ready, math.floor(count / row[2]))
        local material = prices:unit(row[1])
        if material and material.quantity and not prices:vendor(row[1]) then
            enough = math.min(enough, math.floor((count + material.quantity) / row[2]))
        end
    end
    local rest = onSale and times - math.floor(onSale / make.quantity) or 0
    for _, crafts in ipairs({ ready, rest, enough }) do
        if crafts > 0 and crafts < times then
            result[#result + 1] = crafts
        end
    end
    return result
end

-- Whether to have a material in one way rather than in another: first the one
-- for which everything is on sale (not `few`), then the cheaper one.
local function preferred(cost, few, other, otherFew)
    if not cost or not other or few ~= otherFew then
        return cost ~= nil and (not other or otherFew)
    end
    return cost < other
end

--- What it takes to have `crafts` crafts of { { item, quantity } }: owned units
--- are free and used once, the rest is bought, or made with `makes` when that
--- costs less. `crafts` may be an average, not a whole number. Returns the
--- copper and whether every price is known; without one, the copper is a floor.
--- The third result is true when the auction house had fewer units than needed:
--- the rest cannot be bought at that price.
function Prices:spend(materials, crafts, stock, makes)
    local take
    -- The units left, below zero those bought: they are no longer on sale.
    local function have(owned, id)
        if owned[id] == nil then
            local count = stock and stock(id)
            owned[id] = addon.isInteger(count, -10000000, 10000000) and count or 0
        end
        return owned[id]
    end
    -- The cost of `times` crafts of a material, and what is left after them.
    -- What is swapped is not made of what it becomes.
    local function produce(make, times, owned, depth)
        local left, total, short = addon.copy(owned), 0, false
        for _, row in ipairs(make.materials) do
            local part, few = take(row[1], row[2] * times, left, make.swap and 0 or depth - 1)
            total, short = part and total and total + part or nil, short or few
        end
        return total, short, left
    end
    function take(id, quantity, owned, depth)
        local held = have(owned, id)
        local used = math.min(math.max(0, held), quantity)
        held, quantity = held - used, quantity - used
        owned[id] = held
        if quantity <= 0 then
            return 0, false
        end
        local unit, short = self:purchase(id, quantity - held)
        local cost, left = unit and unit.price * quantity, nil
        local make = depth > 0 and makes and makes[id]
        if make then
            local all, onSale = quantity / make.quantity, short and unit.quantity + held
            for _, times in ipairs(splits(self, make, all, unit, onSale, have, owned)) do
                local total, few, after = produce(make, times, owned, depth)
                if total and times < all then
                    local rest = quantity - times * make.quantity
                    total, after[id] = total + unit.price * rest, after[id] - rest
                    few = few or unit.quantity ~= nil and unit.quantity < rest - held
                end
                if preferred(total, few, cost, short) then
                    cost, short, left = total, few, after
                end
            end
        end
        if left then
            for item, count in pairs(left) do
                owned[item] = count
            end
        else
            owned[id] = held - quantity
        end
        return cost, short
    end
    local owned, total, known, scarce = {}, 0, true, false
    for _, row in ipairs(materials) do
        local part, few = take(row[1], row[2] * crafts, owned, 3)
        total, known, scarce = total + (part or 0), known and part ~= nil, scarce or few
    end
    return total, known, scarce
end

-- What an owned unit is worth: the merchant's price, or a sale at the auction.
function Prices:value(id)
    local vendor, auction = self:vendor(id), self:auction(id)
    return vendor or auction and auction.price * (1 - Prices.auctionCut) or 0
end

--- For how many of `crafts` crafts a missing material is better made than
--- bought, when some of its own materials have to be bought: `owned(item)` are
--- the units at hand, worth what they would sell for. With `bought` also the
--- crafts for which every material is bought, if they save enough. The second
--- result are the materials without a price, or not on sale, that stopped it.
function Prices:worthMaking(id, make, crafts, owned, bought)
    local unit, few = self:purchase(id, crafts * make.quantity)
    local limit = unit and unit.price * make.quantity
    -- The first ones that what is on sale does not cover have nothing to compare.
    local alone = few and crafts - math.floor(unit.quantity / make.quantity) or 0
    for craft = 1, crafts do
        local cost, whole, lacking = 0, false, {}
        for _, row in ipairs(make.materials) do
            local item, quantity = row[1], row[2]
            local have = math.max(0, math.min(quantity, owned(item) - (craft - 1) * quantity))
            local short, price = quantity - have, nil
            whole = whole or short == 0
            if short > 0 then
                local lacks
                price, lacks = self:purchase(item, craft * quantity - owned(item))
                if not price or lacks then
                    lacking[#lacking + 1] = { id = item, quantity = short }
                    price = nil
                end
            end
            cost = cost + have * self:value(item) + (price and price.price * short or 0)
        end
        if not whole and not bought then
            return craft - 1
        elseif lacking[1] then
            return craft - 1, whole and lacking or nil
        elseif limit and craft > alone and cost >= (whole and limit or limit * (1 - Prices.trip)) then
            return craft - 1
        end
    end
    return crafts
end

--- What to do for `crafts` whole crafts, by the same rule as `spend`: units
--- owned first, then made when that costs less, else bought or gathered.
--- Returns { used = { [item] = units }, missing = { { item, quantity } },
--- made = { { item, quantity, crafts, make } } }, `made` in the order to follow.
--- Something nobody sells is made, but a swap back and forth (`make.swap`)
--- only with known prices.
function Prices:plan(materials, crafts, stock, makes)
    local result = { used = {}, missing = {}, made = {} }
    local owned, lacking, leftover = {}, {}, {}
    local function count(id)
        if owned[id] == nil then
            local units = stock and stock(id)
            owned[id] = addon.isInteger(units, 0, 10000000) and units or 0
        end
        return owned[id]
    end
    -- As in `spend`: below zero the units to buy already counted.
    local function left(id)
        return count(id) > 0 and count(id) or lacking[id] and -lacking[id][2] or 0
    end
    local function have(_, id)
        return left(id)
    end
    -- The crafts of a missing material that come before buying it, if any.
    local function making(id, quantity, make)
        local times = math.ceil(quantity / make.quantity)
        -- What the character gathers is not to be bought finished.
        if make.own then
            return times
        end
        local bought = lacking[id] and lacking[id][2] or 0
        local unit, short = self:purchase(id, quantity + bought)
        local cost, best = unit and unit.price * quantity, nil
        local onSale = short and unit.quantity - bought
        for _, tried in ipairs(splits(self, make, times, unit, onSale, have)) do
            local total, known, few = self:spend(make.materials, tried, left, not make.swap and makes or nil)
            local rest = quantity - tried * make.quantity
            if known and rest > 0 then
                total = total + unit.price * rest
                few = few or unit.quantity ~= nil and unit.quantity < rest + bought
            end
            if known and preferred(total, few, cost, short) then
                cost, short, best = total, few, tried
            end
        end
        local sold = unit and unit.quantity ~= 0
        return best or not sold and not make.swap and times or nil
    end
    local function need(id, quantity, depth)
        local taken = math.min(count(id), quantity)
        owned[id], quantity = owned[id] - taken, quantity - taken
        if taken > 0 and not leftover[id] then
            result.used[id] = (result.used[id] or 0) + taken
        end
        if quantity <= 0 then
            return
        end
        local make = depth > 0 and makes and makes[id]
        local times = make and making(id, quantity, make)
        if times then
            for _, row in ipairs(make.materials) do
                need(row[1], row[2] * times, make.swap and 0 or depth - 1)
            end
            local units = times * make.quantity
            local spent = math.min(units, quantity)
            -- The owned units went first: from here on these are left over.
            owned[id], quantity, leftover[id] = count(id) + units - spent, quantity - spent, true
            result.made[#result.made + 1] = { item = id, quantity = units, crafts = times, make = make }
            if quantity <= 0 then
                return
            end
        end
        if not lacking[id] then
            lacking[id] = { id, 0 }
            result.missing[#result.missing + 1] = lacking[id]
        end
        lacking[id][2] = lacking[id][2] + quantity
    end
    for _, row in ipairs(materials) do
        need(row[1], math.ceil(row[2] * crafts), 3)
    end
    return result
end

-- { { item, quantity } } of a recipe with exactly one item for each slot.
function Prices.materials(slots)
    local rows, byItem = {}, {}
    for _, slot in ipairs(slots or {}) do
        local option = slot.options and #slot.options == 1 and slot.options[1]
        if not option or option.currency or not addon.isInteger(slot.quantity, 1, 65535) then
            return nil
        end
        if not byItem[option.id] then
            byItem[option.id] = { option.id, 0 }
            rows[#rows + 1] = byItem[option.id]
        end
        byItem[option.id][2] = byItem[option.id][2] + slot.quantity
    end
    return rows[1] and rows or nil
end

-- Kept for each saved list: a new reading of the profession is a new table.
local madeBy = setmetatable({}, { __mode = "k" })

--- The items the learned recipes of a profession make, for its other recipes:
--- { [item] = { quantity, materials, recipe } }. `values` are the saved recipes.
function Prices.makes(skillID, values)
    if skillID == ALCHEMY or not values then
        return {}
    elseif madeBy[values] then
        return madeBy[values]
    end
    local makes = {}
    madeBy[values] = makes
    local ids = {}
    for id in pairs(values) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local output = type(values[id]) == "table" and values[id].output
        local item = output and output.item
        if item and not makes[item] and not cooldowns[item] and addon.isInteger(output.minimum, 1, 65535) then
            local materials = Prices.materials(output.materials)
            makes[item] = materials and { quantity = output.minimum, materials = materials, recipe = id }
                or nil
        end
    end
    return makes
end
