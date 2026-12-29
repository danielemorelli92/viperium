local _, addon = ...
-- Auction and vendor prices of the profession materials.
--
-- A price comes from the auction addon the player already has (World of Tools,
-- Auctionator), whichever read it last, or from Viperium's own readings, made
-- only while the auction house is open:
-- * every browse answer the client receives, whoever asked for it;
-- * when no auction addon keeps prices, one search per visit for the
--   materials of the leveling routes and of the player's recipes.
-- Viperium never buys, posts or bids. Prices are kept account-wide per realm
-- and faction in `settings.auctionPrices` and are never sent to the guild.
local Prices = {
    openDelay = 2, -- seconds, so an auction addon's own scan starts first
    timeout = 12, -- seconds without an answer before a search is given up
    chunk = 100, -- item keys per search; more can disconnect the client
    rescan = 900, -- seconds between two own searches
    historyDays = 14,
    maxAge = 30 * 86400,
}
Prices.__index = Prices
addon.AuctionPrices = Prices

local DAY = 86400
local MAX_PRICE = 9007199254740991
local MAX_COUNT = 1000000000
-- Zones of the neutral auction houses, a market apart from the faction's.
local neutralZones = { [1434] = true, [1446] = true, [1452] = true }

local function isPrice(value)
    return addon.isInteger(value, 1, MAX_PRICE)
end

function Prices.new(core)
    return setmetatable({ core = core, platform = core.platform, revision = 0 }, Prices)
end

-- Storage -------------------------------------------------------------------

function Prices:clock()
    return self.platform:serverTime()
end

function Prices:server()
    local guid = self.platform:read(self.platform.api.UnitGUID, "player")
    return type(guid) == "string" and guid:match("^Player%-(%d+)%-%x+$") or nil
end

function Prices:store()
    local settings, server = self.core.settings, self:server()
    local faction = self.platform:read(self.platform.api.UnitFactionGroup, "player")
    if type(settings) ~= "table" or not server or (faction ~= "Horde" and faction ~= "Alliance") then
        return nil
    end
    if type(settings.auctionPrices) ~= "table" then
        settings.auctionPrices = {}
    end
    local key = server .. "-" .. faction
    local store = settings.auctionPrices[key]
    if type(store) ~= "table" then
        store = {}
        settings.auctionPrices[key] = store
    end
    for _, field in ipairs({ "items", "vendors", "patterns", "recipes", "rewards" }) do
        if type(store[field]) ~= "table" then
            store[field] = {}
        end
    end
    return store
end

-- One reading: the lowest unit price and the units on sale (0 = none). The
-- lowest price of each day is kept to recognise a bait price.
function Prices.record(items, id, price, quantity, now)
    local row = type(items[id]) == "table" and items[id] or {}
    row.q, row.t = quantity, now
    if isPrice(price) and quantity > 0 then
        local day = math.floor(now / DAY)
        local days = {}
        for _, entry in ipairs(type(row.days) == "table" and row.days or {}) do
            if
                type(entry) == "table"
                and isPrice(entry[2])
                and addon.isInteger(entry[1], day - Prices.historyDays + 1, day - 1)
            then
                days[#days + 1] = entry
            end
        end
        days[#days + 1] = { day, price }
        row.p, row.days = price, days
    end
    items[id] = row.p and row or nil
end

-- The price to expect. A lowest price under half of the usual one is a bait
-- or a mistake of a few units: the usual one (median of at least three
-- earlier days) is used instead.
function Prices.expected(row, now)
    if type(row) ~= "table" or not isPrice(row.p) then
        return nil
    end
    local today = math.floor(now / DAY)
    local past = {}
    for _, entry in ipairs(type(row.days) == "table" and row.days or {}) do
        if
            type(entry) == "table"
            and isPrice(entry[2])
            and addon.isInteger(entry[1], today - Prices.historyDays, today - 1)
        then
            past[#past + 1] = entry[2]
        end
    end
    if #past >= 3 then
        table.sort(past)
        local middle = math.floor((#past + 1) / 2)
        local usual = #past % 2 == 1 and past[middle]
            or math.floor((past[middle] + past[middle + 1]) / 2 + 0.5)
        if row.p * 2 < usual then
            return usual
        end
    end
    return row.p
end

-- The same prices for one computation: each is looked up once, where a choice
-- of recipe asks for them thousands of times. A view is thrown away with the
-- computation it was made for.
local Snapshot = {}

function Prices:snapshot()
    return setmetatable({ origin = self.origin or self, held = {} }, {
        __index = function(view, name)
            local value = Snapshot[name] or self[name]
            if type(value) == "function" then
                rawset(view, name, value)
            end
            return value
        end,
    })
end

-- `owner`: "origin" for what keeps notes on the prices object itself.
local function hold(name, owner)
    Snapshot[name] = function(self, id)
        local held = self.held[name]
        if not held then
            held = {}
            self.held[name] = held
        end
        local key = id == nil and 0 or id
        if held[key] == nil then
            local value = self.origin[name](owner == "origin" and self.origin or self, id)
            held[key] = value == nil and Snapshot or value
        end
        if held[key] ~= Snapshot then
            return held[key]
        end
    end
end

-- Sources -------------------------------------------------------------------

-- World of Tools (1.3.6 to 1.3.9) keeps its readings in its SavedVariables, by server,
-- faction and game mode: p lowest unit price, a average of the cheapest
-- units, n units on sale, t and at their times. There is no public function,
-- so every value is checked and an unknown layout simply gives no price.
function Prices:worldOfToolsStore()
    local api = self.platform.api
    local root = type(api.WorldOfToolsDB) == "table" and api.WorldOfToolsDB.auctionData
    local server = self:server()
    local faction = self.platform:read(api.UnitFactionGroup, "player")
    if type(root) ~= "table" or not server or type(faction) ~= "string" then
        return nil
    end
    local key = server .. "-" .. faction
    local mode = api.C_GameRules and self.platform:read(api.C_GameRules.GetCurrentGameModeRecordID)
    local store = addon.isInteger(mode, 1, 4294967295) and root[key .. "@" .. mode] or root[key]
    return type(store) == "table" and type(store.items) == "table" and store or nil
end

function Prices:worldOfTools(id, now)
    local store = self:worldOfToolsStore()
    local row = store and store.items[id]
    if type(row) ~= "table" or not isPrice(row.p) or not addon.isInteger(row.t, 1, now + DAY) then
        return nil
    end
    local price = row.p
    if isPrice(row.a) and row.a > price and addon.isInteger(row.at, row.t - DAY, now + DAY) then
        price = row.a
    end
    return {
        price = price,
        quantity = addon.isInteger(row.n, 0, MAX_COUNT) and row.n or nil,
        age = math.max(0, now - row.t),
        source = "worldOfTools",
    }
end

function Prices:auctionatorAPI()
    local root = self.platform.api.Auctionator
    local api = type(root) == "table" and type(root.API) == "table" and root.API.v1
    return type(api) == "table" and type(api.GetAuctionPriceByItemID) == "function" and api or nil
end

-- Auctionator's public functions for other addons. The age is in whole days,
-- nil when it is unknown or older than 21 days.
function Prices:auctionator(id)
    local api = self:auctionatorAPI()
    local price = api and self.platform:read(api.GetAuctionPriceByItemID, "Viperium", id)
    if not isPrice(price) then
        return nil
    end
    local days = self.platform:read(api.GetAuctionAgeByItemID, "Viperium", id)
    return {
        price = price,
        age = (addon.isInteger(days, 0, 10000) and days or 22) * DAY,
        source = "auctionator",
    }
end

function Prices:own(id, now)
    local store = self:store()
    local row = store and store.items[id]
    local price = Prices.expected(row, now)
    if price and addon.isInteger(row.t, 1, now + DAY) and now - row.t <= Prices.maxAge then
        return {
            price = price,
            quantity = addon.isInteger(row.q, 0, MAX_COUNT) and row.q or nil,
            age = math.max(0, now - row.t),
            source = "own",
        }
    end
end

-- The auction price read last. Auctionator only knows whole days, so sources
-- of the same day rank by this order.
function Prices:auction(id)
    local now = self:clock()
    if not now or not addon.Profile.id(id) then
        return nil
    end
    local best
    for _, source in ipairs({ "worldOfTools", "auctionator", "own" }) do
        local row = self[source](self, id, now)
        if row and (not best or math.floor(row.age / DAY) < math.floor(best.age / DAY)) then
            best = row
        end
    end
    return best
end

-- What a merchant asked somebody else of the guild (FieldData).
function Prices:heard(kind, id)
    local field = self.core.fieldData
    local seen = field and field:seen(kind, id)
    return seen and seen.price or nil
end

function Prices:vendor(id)
    local store = self:store()
    local price = store and store.vendors[id]
    if isPrice(price) then
        return price
    end
    local api = self:auctionatorAPI()
    price = api and self.platform:read(api.GetVendorPriceByItemID, "Viperium", id)
    price = isPrice(price) and price or self:heard("P", id)
    -- Merchants nobody visited: the documented price, or a thread counts at what
    -- somebody asks for it in the auction house.
    return isPrice(price) and price or addon.ProfessionCosts and addon.ProfessionCosts.supply(id) or nil
end

-- What a merchant asked for a recipe pattern, this player or somebody else of
-- the guild; nil when never seen.
function Prices:pattern(id)
    local store = self:store()
    local price = store and store.patterns[id]
    return isPrice(price) and price or self:heard("R", id)
end

-- The patterns only other members saw, as `soldPatterns`: the client tells
-- what they teach, once it has loaded them.
function Prices:heardPatterns()
    local field, reader = self.core.fieldData, addon.RecipeItemReader
    local result = {}
    if not field or not reader then
        return result
    end
    self.heardRecipes = self.heardRecipes or {}
    local documented
    for item in pairs(field:items("R")) do
        if self.heardRecipes[item] == nil then
            documented = documented or addon.RewardRecipeMaterials.vendorPatterns()
            local recipe = not documented[item] and reader.read(self.platform, item)
            if documented[item] or recipe and recipe.restricted then
                self.heardRecipes[item] = false
            elseif recipe and recipe.rank then
                self.heardRecipes[item] = recipe
            end
        end
        local recipe = self.heardRecipes[item]
        local seen = recipe and field:seen("R", item)
        if seen then
            local npc = field:npc(seen.npc)
            result[item] = {
                spell = recipe.spell,
                skill = recipe.profession,
                rank = recipe.rank,
                npc = npc and npc.name,
                map = npc and npc.map,
            }
        end
    end
    return result
end

-- What a merchant asked for one piece of a reputation reward, this player or
-- somebody else of the guild.
function Prices:reward(id)
    local store = self:store()
    local price = store and store.rewards[id]
    return isPrice(price) and price or self:heard("P", id)
end

--- The patterns seen at merchants besides the documented ones: { [item] =
--- { spell, skill, rank, npc, map } }.
function Prices:soldPatterns()
    local store = self:store()
    local result = self:heardPatterns()
    for item, row in pairs(store and store.recipes or {}) do
        -- Up to 3.42.0 a pattern was kept without the rank while the item loaded.
        if row.rank then
            result[item] = row
        end
    end
    return result
end

-- What one unit costs: the vendor when it asks no more than the auctions, or
-- when nobody sells the item there any more.
function Prices:unit(id)
    local auction, vendor = self:auction(id), self:vendor(id)
    if vendor and (not auction or auction.quantity == 0 or vendor <= auction.price) then
        return { price = vendor, source = "vendor" }
    end
    return auction
end

--- Where `quantity` units are bought, as `unit`: from the merchant, who has any
--- number, when the auction house had fewer on sale. The second result is true
--- when nobody has enough: the rest cannot be bought at that price.
function Prices:purchase(id, quantity)
    local unit = self:unit(id)
    if not unit or not unit.quantity or unit.quantity >= quantity then
        return unit, false
    end
    local vendor = self:vendor(id)
    if vendor then
        return { price = vendor, source = "vendor" }, false
    end
    return unit, true
end

for _, name in ipairs({ "clock", "server", "store", "worldOfToolsStore", "auctionatorAPI" }) do
    hold(name)
end
for _, name in ipairs({ "auction", "vendor", "unit", "pattern" }) do
    hold(name)
end
hold("soldPatterns", "origin")

-- Costs ---------------------------------------------------------------------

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

-- Average crafts for a point by recipe colour, for a recipe whose grey rank
-- the client does not tell.
local craftsPerPoint = { optimal = 1, medium = 1.5, easy = 4 }
-- Usual ranks from yellow to grey, when only the grey one is known.
local SPAN = 30
local POINTS = 5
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
--- { [item] = { quantity, materials } }. `values` are the saved recipes.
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
            makes[item] = materials and { quantity = output.minimum, materials = materials } or nil
        end
    end
    return makes
end

-- Whether the recipe can be made: an anvil or a fire is a place to go to, but
-- a missing tool or a wrong area is not solved by the materials.
local function usable(recipe, stations)
    if recipe.gates == "clear" then
        return true
    end
    local observation = recipe.requirementObservation
    if not stations or recipe.gates ~= "gated" or not observation or not observation.listKnown then
        return false
    end
    for _, requirement in ipairs(observation.values) do
        -- Enum.RecipeRequirementType.SpellFocus = 0
        if requirement.category ~= 0 and requirement.met ~= true then
            return false
        end
    end
    return true
end

--- Points the comparison looks at: five, fewer before the cap.
function Prices.points(rank, maximum)
    return rank and maximum and math.max(1, math.min(POINTS, maximum - rank)) or POINTS
end

-- The yellow and grey ranks of a recipe seen with this colour at this rank,
-- nil when the grey one is unknown. The grey rank is the client's, else the
-- documented one. The yellow rank is not readable: the documented one when the
-- colour agrees, else the likeliest for the colour, as green starts halfway
-- from yellow to grey.
local function thresholds(recipe, rank)
    local model, slice = addon.RewardRecipeMaterials, addon.FarmLeatherworkingSlice
    local colour = recipe.difficulty
    local offers = addon.RecipeOffers
    local documented, last = nil, nil
    if offers then
        documented, last = offers.ranks(recipe.id)
    end
    local grey, yellow = recipe.grey, recipe.yellow or model and model.orangeEnd(recipe.id) or documented
    if not addon.isInteger(grey, rank + 1, 1000) then
        grey = slice and slice.firstGray and slice.firstGray[recipe.id] or last
        -- A colour that denies the documented ranks: they changed since.
        local denied = yellow and (yellow > rank) ~= (colour == "optimal")
        if not grey or grey <= rank or denied then
            return nil
        end
    end
    local left = grey - rank
    if yellow and yellow < grey and (yellow > rank) == (colour == "optimal") then
        return yellow, grey
    elseif colour == "optimal" then
        return math.min(grey, math.max(rank + 1, grey - SPAN)), grey
    elseif colour == "medium" then
        return rank - left / 2, grey
    end
    return grey - math.max(SPAN, 2 * left), grey
end

--- A recipe read at rank `from` as it will be at rank `rank`: its colour comes
--- from the yellow and grey ranks. Nil once grey, or when they are unknown.
function Prices.recolour(recipe, from, rank)
    local yellow, grey = thresholds(recipe, from)
    if not grey or rank >= grey then
        return nil
    end
    local result = addon.copy(recipe)
    result.yellow, result.grey = yellow, grey
    result.difficulty = rank < yellow and "optimal" or rank < (yellow + grey) / 2 and "medium" or "easy"
    return result
end

--- Average crafts of a recipe for the next points, and the points it can
--- still give: fewer when it turns grey first. Orange always gives a point;
--- from the yellow rank the chance falls in a straight line to zero at the
--- grey one. Players saw it in Forever: Embossed Leather Gloves (70 and 100)
--- give 93% at 72, 90% at 73 and 87% at 74 (https://gitm.gg/guides/wow-forever-leatherworking-1-150/).
function Prices.crafts(recipe, rank, points)
    local gains = addon.isInteger(recipe.gains, 2, 10) and recipe.gains or 1
    local yellow, grey
    if rank then
        yellow, grey = thresholds(recipe, rank)
    end
    if not grey then
        return points * craftsPerPoint[recipe.difficulty] / gains, points
    end
    local crafts, reached = 0, math.min(points, grey - rank)
    for at = rank, rank + reached - 1 do
        crafts = crafts + (at < yellow and 1 or (grey - yellow) / (grey - at))
    end
    return crafts / gains, reached
end

-- What selling the crafts brings back. A merchant buys any number; in the
-- auction house a pile of the same piece does not sell at the lowest price, so
-- only a few count there, fewer when some are already owned.
Prices.auctionCut = 0.05 -- kept by a faction house on a sale
local RESALE_PIECES = 3
local RESALE_AGE = 7 * DAY

--- What a merchant pays for one unit; nil while the client loads the item.
function Prices:sellPrice(item)
    local items = self.platform.api.C_Item
    if not items or type(items.GetItemInfo) ~= "function" then
        return 0
    end
    local ok, name, _, _, _, _, _, _, _, _, _, price = pcall(items.GetItemInfo, item)
    if ok and self.platform:plain(name) then
        price = self.platform:plain(price)
        return isPrice(price) and price or 0
    end
    self.awaited = self.awaited or {}
    self.awaited[item] = true
    self.platform:read(items.RequestLoadItemDataByID, item)
    return nil
end

hold("sellPrice", "origin")

--- Whether another player can sell an item: not when it binds on pickup or to
--- a quest; nil while the client loads the item.
function Prices:tradeable(item)
    local items, kinds = self.platform.api.C_Item, (self.platform.api.Enum or {}).ItemBind
    local name, _, bind = addon.DeliveryReader.itemInfo(self.platform, item)
    if kinds and name and type(bind) == "number" then
        return bind == kinds.None or bind == kinds.OnEquip or bind == kinds.OnUse
    end
    if items and not name then
        self.awaited = self.awaited or {}
        if not self.awaited[item] then
            self.awaited[item] = true
            self.platform:read(items.RequestLoadItemDataByID, item)
        end
    end
    return nil
end

--- Seconds since the auction house was last searched for a pattern, whether
--- or not somebody sold it; nil when it never was.
function Prices:looked(item)
    local row, store, now = self:auction(item), self:store(), self:clock()
    local age = row and row.age
    -- Our search asks for every pattern, and keeps no row of what is missing.
    if store and now and addon.isInteger(store.at, 1, now) then
        age = math.min(age or math.huge, now - store.at)
    end
    return age
end

--- The client has loaded an item: its sell price may change the choice, or
--- its pattern be one to look for in the auction house. The patterns of an open
--- merchant are read once they are all there.
function Prices:itemChanged(item)
    if self.awaited and self.awaited[item] then
        self.awaited[item] = nil
        self:changed()
    end
    if self.unread and self.unread[item] then
        self.unread[item] = nil
        if not next(self.unread) then
            self:merchant()
        end
    end
end

--- The better income of `units` pieces: all to a merchant, or a few in the
--- auction house and the others to a merchant. `worth` is what the materials
--- cost: the auction part never counts for more, so one absurd listing cannot
--- make a recipe look free. Returns { total, merchant = what a merchant
--- pays for all of them, auction = pieces sold there,
--- vendor = whether a merchant buys the others }.
function Prices:resale(item, units, owned, worth)
    local vendor = self:sellPrice(item) or 0
    local result = { total = vendor * units, merchant = vendor * units, auction = 0, vendor = vendor > 0 }
    local row = self:auction(item)
    if not row or row.age > RESALE_AGE or row.quantity == 0 then
        return result
    end
    local pieces = math.max(RESALE_PIECES, math.floor((row.quantity or 0) / 10))
    pieces = math.min(units, math.max(0, pieces - (owned or 0)))
    local income = pieces * row.price * (1 - Prices.auctionCut)
    income = worth and math.min(income, worth) or income
    if income > vendor * pieces then
        result.total = income + vendor * (units - pieces)
        result.auction = pieces
        result.vendor = vendor > 0 and units > pieces
    end
    return result
end

--- Whether `a` is the better recipe for the next points: { cost, crafts, easy,
--- scarce, sure }, cost and average crafts for each point, `sure` the cost with
--- only what a merchant pays taken off. In order:
--- 1. A green recipe comes last: its chance is under one in two and falling.
--- 2. Then a recipe whose materials are not all on sale (`scarce`): its cost
---    counts units nobody sells.
--- 3. The lower cost. A recipe that pays for itself costs zero, no less: its
---    income grows with every failed craft, so the gain must not reward the
---    recipe that needs more of them.
--- 4. Fewer crafts, then the larger gain without the auction house: an income
---    from there grows with what the materials are worth and is only hoped for.
function Prices.better(a, b)
    if (a.easy or false) ~= (b.easy or false) then
        return not a.easy
    elseif (a.scarce or false) ~= (b.scarce or false) then
        return not a.scarce
    end
    local costA, costB = math.max(0, a.cost), math.max(0, b.cost)
    if costA ~= costB then
        return costA < costB
    elseif a.crafts ~= b.crafts then
        return a.crafts < b.crafts
    elseif a.sure and b.sure and a.sure ~= b.sure then
        return a.sure < b.sure
    end
    return a.cost < b.cost
end

--- The recipe that costs least for the next points, among those that still
--- give points, can be made one after another (no cooldown of days) and have
--- every price. Owned materials are free and
--- what the crafts sell for is taken off (`resale`), so a cost can be negative
--- (`better` has the order); between equal ones the one whose materials are
--- worth less wins. `cost` and `costs` are copper per point, unrounded,
--- `resales` the income by recipe. `options`: `makes` (Prices.makes),
--- `noResale`, `stations`, to admit recipes that need an anvil or a fire, and
--- `offers`, recipes still to learn (RecipeOffers.list): the price of learning
--- is shared by the points it can give. One of them wins only when it saves
--- Prices.trip of the best learned one's cost. `guide` only breaks a full tie.
--- The second result counts the recipes left out for a missing price.
Prices.trip = 0.1
function Prices:cheapest(capture, stock, options)
    options = options or {}
    local best, learned, compared, costs, counts = nil, nil, 0, {}, {}
    local skipped = 0
    local resales, entries = {}, {}
    local makes, stations = options.makes, options.stations
    local rank = capture and capture.rank
    local points = Prices.points(rank, capture and capture.maximum)
    local function count(id)
        if counts[id] == nil then
            counts[id] = stock(id) or false
        end
        return counts[id] or nil
    end
    local function ahead(entry, other)
        return not other
            or Prices.better(entry, other)
            or not Prices.better(other, entry)
                and (entry.worth < other.worth or entry.worth == other.worth and other.recipe.id ~= options.guide and (entry.recipe.id == options.guide or entry.recipe.id < other.recipe.id))
    end
    local slow = addon.RecipeOffers and addon.RecipeOffers.cooldowns or {}
    local function compare(recipe)
        local materials = craftsPerPoint[recipe.difficulty]
            and recipe.skillUpConfirmed
            and not slow[recipe.id]
            and usable(recipe, stations)
            and Prices.materials(recipe.materials)
        if not materials then
            return
        end
        local crafts, reached = Prices.crafts(recipe, rank, points)
        local total, known, scarce = self:spend(materials, crafts, count, makes)
        if not known then
            skipped = skipped + 1
            return
        end
        local worth = self:spend(materials, crafts, nil, makes)
        local item = not options.noResale and recipe.item
        local resale = item
            and self:resale(item, crafts * math.max(1, recipe.outputMinimum or 1), count(item), worth)
        local cost = (total - (resale and resale.total or 0)) / reached
        if recipe.learn then
            cost = cost + recipe.learn.cost / recipe.learn.points
        end
        resales[recipe.id] = resale or nil
        compared, costs[recipe.id] = compared + 1, cost
        local entry = {
            recipe = recipe,
            cost = cost,
            crafts = crafts / reached,
            lot = crafts,
            points = reached,
            worth = worth / reached,
            easy = recipe.difficulty == "easy",
            scarce = scarce,
            sure = (total - (resale and resale.merchant or 0)) / reached,
        }
        entries[recipe.id] = entry
        best = ahead(entry, best) and entry or best
        if not recipe.learn then
            learned = ahead(entry, learned) and entry or learned
        end
    end
    for _, recipe in ipairs(capture and capture.recipes or {}) do
        compare(recipe)
        addon.breathe()
    end
    for _, recipe in ipairs(options.offers or {}) do
        compare(recipe)
        addon.breathe()
    end
    -- A trip for a few coppers is not worth it.
    if
        best
        and best.recipe.learn
        and learned
        and best.easy == learned.easy
        and best.scarce == learned.scarce
        and best.cost > math.max(0, learned.cost) * (1 - Prices.trip)
    then
        best = learned
    end
    if best then
        best.compared, best.costs = compared, costs
        best.resales, best.entries = resales, entries
    end
    return best, skipped
end

-- Texts ---------------------------------------------------------------------

-- Copper as the client writes money, or in letters without that function.
-- From one gold up the copper is dropped: these are estimates.
function Prices:money(copper)
    copper = math.floor(copper + 0.5)
    if copper >= 10000 then
        copper = math.floor(copper / 100 + 0.5) * 100
    end
    local api = self.platform.api
    local format = api.C_CurrencyInfo and api.C_CurrencyInfo.GetCoinTextureString or api.GetCoinTextureString
    local text = self.platform:read(format, copper)
    if type(text) == "string" and text ~= "" then
        return text
    end
    local L, parts = addon.L, {}
    for _, part in ipairs({
        { math.floor(copper / 10000), L.priceGold },
        { math.floor(copper / 100) % 100, L.priceSilver },
        { copper % 100, L.priceCopper },
    }) do
        if part[1] > 0 then
            parts[#parts + 1] = part[2]:format(part[1])
        end
    end
    return parts[1] and table.concat(parts, " ") or L.priceCopper:format(0)
end

-- What the missing materials cost, with where and when the prices were read
-- (list of Facts). Empty when nothing is missing.
function Prices:costFacts(cost)
    local L = addon.L
    if cost.priced == 0 then
        return cost.unpriced > 0 and { L.priceNone } or {}
    end
    local facts = { { L.priceFacts.total, self:money(cost.total) } }
    if cost.age then
        local names = {}
        for _, source in ipairs({ "worldOfTools", "auctionator", "own" }) do
            if cost.sources[source] then
                names[#names + 1] = L.priceSources[source]
            end
        end
        local days = math.floor(cost.age / DAY)
        local when = days == 0 and L.priceToday
            or days == 1 and L.priceYesterday
            or days > 21 and L.priceOld
            or L.priceDays:format(days)
        facts[2] = { L.priceFacts.read, when, detail = table.concat(names, ", ") }
    end
    if not cost.known then
        facts[#facts + 1] = L.pricePartial:format(cost.unpriced)
    end
    return facts
end

-- Reading -------------------------------------------------------------------

-- The items worth a price: the materials of every guided route, plus the
-- materials and products of the recipes this character has shown in the
-- profession window.
function Prices:tracked()
    local ids = {}
    addon.ProfessionRoutes.materials(ids)
    addon.RewardRecipeMaterials.trackedMaterials(ids)
    if addon.RecipeOffers then
        addon.RecipeOffers.patterns(ids)
    end
    for item in pairs(self:soldPatterns()) do
        ids[item] = true
    end
    local activities = self.core.activities
    local captures = activities and activities:professionCaptures()
    for _, capture in pairs(captures or {}) do
        for _, recipe in ipairs(type(capture) == "table" and capture.recipes or {}) do
            if addon.Profile.id(recipe.item) then
                ids[recipe.item] = true
            end
            for _, slot in ipairs(recipe.materials or {}) do
                for _, option in ipairs(slot.options or {}) do
                    if not option.currency and addon.Profile.id(option.id) then
                        ids[option.id] = true
                    end
                end
            end
        end
    end
    return ids
end

-- In the auction house also every pattern of the professions this character
-- can still raise: somebody may sell one that pays (RecipeOffers).
function Prices:searched()
    local ids = self:tracked()
    local profiles = self.core.profiles
    local profile = profiles
        and type(profiles.localProfile) == "function"
        and profiles:localProfile(self.core.character)
    local professions = profile and profile.professions
    for _, skill in ipairs(professions and professions.values or {}) do
        if addon.isInteger(skill.rank, 1, 299) then
            for _, item in ipairs((addon.RecipeItems or {})[skill.id] or {}) do
                ids[item] = true
            end
        end
    end
    return ids
end

function Prices:neutralHouse()
    local maps = self.platform.api.C_Map
    local map = maps and self.platform:read(maps.GetBestMapForUnit, "player")
    for _ = 1, 5 do
        if not addon.isInteger(map, 1, 4294967295) then
            return false
        elseif neutralZones[map] then
            return true
        end
        local info = self.platform:read(maps.GetMapInfo, map)
        map = type(info) == "table" and self.platform:plain(info.parentMapID) or nil
    end
    return false
end

function Prices:changed()
    self.revision = self.revision + 1
    self.core.guidamiInputsChanged = true
end

-- Browse rows, from any search of the player, of another addon or our own.
function Prices:observe(rows)
    local store, now = self:store(), self.platform:serverTime()
    if not self.wanted or not store or not now or type(rows) ~= "table" then
        return
    end
    local lowest = {}
    for _, row in ipairs(rows) do
        local key = type(row) == "table" and self.platform:plain(row.itemKey)
        local id = type(key) == "table" and self.platform:plain(key.itemID)
        if id and self.wanted[id] then
            local price = self.platform:plain(row.minPrice)
            local quantity = self.platform:plain(row.totalQuantity)
            if isPrice(price) and addon.isInteger(quantity, 1, MAX_COUNT) then
                local seen = lowest[id]
                if seen then
                    seen[1], seen[2] = math.min(seen[1], price), seen[2] + quantity
                else
                    lowest[id] = { price, quantity }
                end
            end
        end
    end
    for id, seen in pairs(lowest) do
        Prices.record(store.items, id, seen[1], seen[2], now)
        if self.search then
            self.search.found[id] = true
        end
    end
    if next(lowest) then
        self:changed()
    end
end

-- An auction addon that keeps its own prices: Viperium leaves the searches to
-- it, because two searches at once replace each other's results.
function Prices:external()
    if self:auctionatorAPI() then
        return true
    end
    local store, now = self:worldOfToolsStore(), self.platform:serverTime()
    for _, field in ipairs({ "quickInfo", "scanInfo" }) do
        local info = store and store[field]
        if type(info) == "table" and now and addon.isInteger(info.at, now - 7 * DAY, now + DAY) then
            return true
        end
    end
    return false
end

-- A search of the player or of another addon stops ours, so the remaining
-- requests never replace the list they are looking at.
function Prices:watchSearches()
    local api = self.platform.api
    if self.hooked or type(api.hooksecurefunc) ~= "function" then
        return
    end
    self.hooked = true
    for _, name in ipairs({ "SendBrowseQuery", "SearchForItemKeys" }) do
        if type(api.C_AuctionHouse[name]) == "function" then
            self.platform:read(api.hooksecurefunc, api.C_AuctionHouse, name, function()
                if not self.sending then
                    self.search, self.visitUsed = nil, true
                end
            end)
        end
    end
end

function Prices:opened()
    local api = self.platform.api
    self.search, self.visitUsed, self.wanted = nil, nil, nil
    if type(api.C_AuctionHouse) ~= "table" or self:neutralHouse() then
        return
    end
    self.isOpen, self.wanted = true, self:searched()
    self:watchSearches()
    self:listenAuctionator()
    local timer = api.C_Timer
    if self:external() or type(timer) ~= "table" or type(timer.After) ~= "function" then
        return
    end
    self.visit = (self.visit or 0) + 1
    local visit = self.visit
    timer.After(Prices.openDelay, function()
        if self.isOpen and self.visit == visit and not self.visitUsed and not addon.releaseBlocked then
            self:start()
        end
    end)
end

function Prices:closed()
    if self.isOpen then
        self.isOpen, self.search, self.wanted = nil, nil, nil
        -- The other addons may have new prices too.
        self:changed()
    end
end

function Prices:start()
    local api, house = self.platform.api, self.platform.api.C_AuctionHouse
    local store, now = self:store(), self.platform:serverTime()
    local sorts = type(api.Enum) == "table" and api.Enum.AuctionHouseSortOrder
    if
        not store
        or not now
        or type(house.SearchForItemKeys) ~= "function"
        or type(house.MakeItemKey) ~= "function"
        or type(sorts) ~= "table"
        or (addon.isInteger(store.at, 1, now) and now - store.at < Prices.rescan)
    then
        return
    end
    local ids = {}
    for id in pairs(self.wanted) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    self.search = {
        ids = ids,
        first = 1,
        found = {},
        sorts = {
            { sortOrder = sorts.Price, reverseSort = false },
            { sortOrder = sorts.Name, reverseSort = false },
        },
    }
    self:send()
end

function Prices:send()
    local search, house = self.search, self.platform.api.C_AuctionHouse
    if not search or search.waiting then
        return
    end
    -- AUCTION_HOUSE_THROTTLED_SYSTEM_READY calls again.
    if
        house.IsThrottledMessageSystemReady and not self.platform:read(house.IsThrottledMessageSystemReady)
    then
        return
    end
    local keys = {}
    for index = search.first, math.min(#search.ids, search.first + Prices.chunk - 1) do
        keys[#keys + 1] = self.platform:read(house.MakeItemKey, search.ids[index])
    end
    if #keys == 0 then
        self.search = nil
        return
    end
    search.waiting = true
    self.sending = true
    local ok = pcall(house.SearchForItemKeys, keys, search.sorts)
    self.sending = nil
    if not ok then
        self.search = nil
        return
    end
    local first = search.first
    self.platform.api.C_Timer.After(Prices.timeout, function()
        if self.search == search and search.waiting and search.first == first then
            self.search = nil
        end
    end)
end

-- Whether a list answers our search: the favourites the client asks for when
-- the auction house opens can arrive first.
function Prices:answers(rows, search, last)
    local asked = {}
    for index = search.first, last do
        asked[search.ids[index]] = true
    end
    for _, row in ipairs(rows) do
        local key = type(row) == "table" and self.platform:plain(row.itemKey)
        local id = type(key) == "table" and self.platform:plain(key.itemID)
        if not id or not asked[id] then
            return false
        end
    end
    return true
end

-- AUCTION_HOUSE_BROWSE_RESULTS_UPDATED: a new list, the answer to our search
-- when one is waiting.
function Prices:results()
    local house = self.platform.api.C_AuctionHouse
    if not self.isOpen or type(house) ~= "table" then
        return
    end
    local rows = self.platform:read(house.GetBrowseResults)
    rows = type(rows) == "table" and rows or {}
    local search = self.search
    local last = search and math.min(#search.ids, search.first + Prices.chunk - 1)
    local answered = search and search.waiting and self:answers(rows, search, last)
    self:observe(rows)
    if not answered then
        return
    end
    local store, now = self:store(), self.platform:serverTime()
    if not store or not now then
        self.search = nil
        return
    end
    -- Asked and not answered: nobody sells it now. An empty list proves nothing.
    if rows[1] and self.platform:read(house.HasFullBrowseResults) == true then
        for index = search.first, last do
            local id = search.ids[index]
            if not search.found[id] and store.items[id] then
                Prices.record(store.items, id, nil, 0, now)
            end
        end
    end
    search.first, search.waiting = last + 1, nil
    if search.first > #search.ids then
        self.search, store.at = nil, now
        self:changed()
    else
        self:send()
    end
end

-- The prices of an open merchant for the materials we price. Limited stock
-- and items paid with other currencies are left out.
function Prices:merchant()
    local api, store = self.platform.api, self:store()
    local count = self.platform:read(api.GetMerchantNumItems)
    if not store or not addon.isInteger(count, 1, 500) or type(api.GetMerchantItemID) ~= "function" then
        return
    end
    local wanted, found = self:tracked(), false
    local field = self.core.fieldData
    local speaker = field and field:speaker()
    local rewards = addon.ReputationPrices.tracked()
    local reader = addon.RecipeItemReader
    local patterns = addon.RewardRecipeMaterials.vendorPatterns()
    for id, row in pairs(store.recipes) do
        patterns[id] = row.rank ~= nil or patterns[id]
    end
    -- What somebody else of the guild saw is read again here.
    local heard = self:heardPatterns()
    self.unread = {}
    for index = 1, count do
        local id = self.platform:read(api.GetMerchantItemID, index)
        local recipe = id
            and reader
            and (not wanted[id] or heard[id])
            and not patterns[id]
            and reader.read(self.platform, id)
        if recipe and not recipe.rank then
            -- The client is still loading it (itemChanged).
            self.unread[id] = true
        elseif recipe and recipe.restricted then
            store.recipes[id] = nil
        elseif recipe then
            local maps = api.C_Map
            local npc = self.platform:read(api.UnitName, "npc")
            local map = maps and self.platform:read(maps.GetBestMapForUnit, "player")
            store.recipes[id] = {
                spell = recipe.spell,
                skill = recipe.profession,
                rank = recipe.rank,
                npc = addon.Profile.validText(npc, 160) and npc or nil,
                map = addon.isInteger(map, 1, 100000) and map or nil,
            }
            patterns[id] = true
        end
        if id and (wanted[id] or patterns[id] or rewards[id]) then
            local price, stack, available, extended
            if api.C_MerchantFrame and type(api.C_MerchantFrame.GetItemInfo) == "function" then
                local info = self.platform:read(api.C_MerchantFrame.GetItemInfo, index)
                if type(info) == "table" then
                    price, stack = self.platform:plain(info.price), self.platform:plain(info.stackCount)
                    available = self.platform:plain(info.numAvailable)
                    extended = self.platform:plain(info.hasExtendedCost)
                end
            elseif type(api.GetMerchantItemInfo) == "function" then
                local ok, _, _, cost, size, left, _, _, special = pcall(api.GetMerchantItemInfo, index)
                if ok then
                    price, stack = self.platform:plain(cost), self.platform:plain(size)
                    available, extended = self.platform:plain(left), self.platform:plain(special)
                end
            end
            if rewards[id] and isPrice(price) and addon.isInteger(stack, 1, 1000) and not extended then
                store.rewards[id], found = math.ceil(price / stack), true
                if field then
                    field:price("P", id, store.rewards[id], speaker)
                end
            end
            if patterns[id] then
                if store.recipes[id] and (extended or available == 0) then
                    store.recipes[id] = nil
                end
                -- Bought once, so limited stock does not matter.
                if isPrice(price) and stack == 1 and not extended then
                    store.patterns[id], found = price, true
                    if field then
                        field:price("R", id, price, speaker)
                    end
                end
            elseif
                wanted[id]
                and isPrice(price)
                and addon.isInteger(stack, 1, 1000)
                and available == -1
                and not extended
            then
                store.vendors[id], found = math.ceil(price / stack), true
                if field then
                    field:price("P", id, store.vendors[id], speaker)
                end
            end
        end
    end
    if found then
        self:changed()
    end
end

-- Auctionator tells when its scan has new prices.
function Prices:listenAuctionator()
    local api = self:auctionatorAPI()
    if api and not self.listening and type(api.RegisterForDBUpdate) == "function" then
        self.listening = pcall(api.RegisterForDBUpdate, "Viperium", function()
            self:changed()
        end)
    end
end
