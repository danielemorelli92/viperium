local _, addon = ...
-- Which recipe gives the next points for the least: how many crafts a point
-- takes, what selling them brings back, and the comparison itself.
local Prices = addon.AuctionPrices
local isPrice = Prices.isPrice

-- Average crafts for a point by recipe colour, for a recipe whose grey rank
-- the client does not tell.
local craftsPerPoint = { optimal = 1, medium = 1.5, easy = 4 }

-- Usual ranks from yellow to grey, when only the grey one is known.
local SPAN = 30

local POINTS = 5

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

--- The points that a whole number of crafts gives on average, at least one, and
--- never past `maximum` or the grey rank.
function Prices.reach(recipe, rank, crafts, maximum)
    local points = 1
    while rank + points < maximum do
        local needed, reached = Prices.crafts(recipe, rank, points + 1)
        if needed > crafts or reached <= points then
            break
        end
        points = points + 1
    end
    return points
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

local RESALE_AGE = 7 * 86400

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

Prices.hold("sellPrice", "origin")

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
---    Then one whose materials were gathered and wait (`ready`, food only).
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
    elseif (a.ready or false) ~= (b.ready or false) then
        return a.ready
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
--- every price. Owned materials are free and what the crafts sell for is taken
--- off (`resale`), so a cost can be negative (`better` has the order); between
--- equal ones the one whose materials are worth less wins. `cost` and `costs`
--- are copper per point, unrounded, `resales` the income by recipe.
--- `options`: `makes` (Prices.makes),
--- `noResale`, `stations`, to admit recipes that need an anvil or a fire, and
--- `offers`, recipes still to learn (RecipeOffers.list): the price of learning
--- is shared by the points it can give. One of them wins only when it saves
--- Prices.trip of the best learned one's cost. `guide` only breaks a full tie.
--- `only` { enough = function(materials, stock) } leaves the other recipes out: it
--- tells how many crafts one can go on for, all these points at least, and
--- whether it is `ready` to be made. `open`, the recipe under way, goes on with
--- what is left of its materials (`most`), also for a single craft.
--- The second result counts the recipes left out for a missing price, the third
--- has them by id, with what is known of their cost.
Prices.trip = 0.1

function Prices:cheapest(capture, stock, options)
    options = options or {}
    local best, learned, compared, costs, counts = nil, nil, 0, {}, {}
    local skipped = 0
    local resales, entries, unpriced = {}, {}, {}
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
        local most, ready
        if options.only then
            most, ready = options.only.enough(materials, count)
            if most < (recipe.id == options.open and 1 or crafts) then
                return
            elseif most < crafts then
                crafts, reached = most, Prices.reach(recipe, rank, most, rank + reached)
            end
        end
        local total, known, scarce = self:spend(materials, crafts, count, makes)
        local worth = self:spend(materials, crafts, nil, makes)
        local item = not options.noResale and recipe.item
        local resale = item
            and self:resale(item, crafts * math.max(1, recipe.outputMinimum or 1), count(item), worth)
        local cost = (total - (resale and resale.total or 0)) / reached
        if recipe.learn then
            cost = cost + recipe.learn.cost / recipe.learn.points
        end
        local entry = {
            recipe = recipe,
            cost = cost,
            crafts = crafts / reached,
            lot = crafts,
            points = reached,
            worth = worth / reached,
            easy = recipe.difficulty == "easy",
            scarce = scarce,
            ready = ready and not recipe.learn or nil,
            most = most,
            sure = (total - (resale and resale.merchant or 0)) / reached,
        }
        if not known then
            skipped, unpriced[recipe.id] = skipped + 1, entry
            return
        end
        resales[recipe.id] = resale or nil
        compared, costs[recipe.id] = compared + 1, cost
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
    return best, skipped, unpriced
end
