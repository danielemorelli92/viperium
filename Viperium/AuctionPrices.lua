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
    mostUnits = 1000000000, -- on sale at once: more is a mistake
}
Prices.__index = Prices
addon.AuctionPrices = Prices

local DAY = 86400
local MAX_PRICE = 9007199254740991
function Prices.isPrice(value)
    return addon.isInteger(value, 1, MAX_PRICE)
end

local isPrice = Prices.isPrice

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
    for _, field in ipairs({ "items", "vendors", "patterns", "recipes", "rewards", "absent" }) do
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

-- Looks an answer up once for each view. `owner`: "origin" for what keeps notes
-- on the prices object itself.
function Prices.hold(name, owner)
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

-- World of Tools (1.3.6 to 1.4.2) keeps its readings in its SavedVariables, by server,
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
        quantity = addon.isInteger(row.n, 0, Prices.mostUnits) and row.n or nil,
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
            quantity = addon.isInteger(row.q, 0, Prices.mostUnits) and row.q or nil,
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
    -- A merchant of a feast is gone with it, whatever price was seen.
    local sale = addon.WorldEvents.sale(self.platform, id)
    if sale and not sale.finish then
        return nil
    end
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
    Prices.hold(name)
end
for _, name in ipairs({ "auction", "vendor", "unit", "pattern" }) do
    Prices.hold(name)
end
Prices.hold("soldPatterns", "origin")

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

--- How long ago a price was read, in words.
function Prices.when(age)
    local L, days = addon.L, math.floor(age / DAY)
    return days == 0 and L.priceToday
        or days == 1 and L.priceYesterday
        or days > 21 and L.priceOld
        or L.priceDays:format(days)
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
        facts[2] = { L.priceFacts.read, Prices.when(cost.age), detail = table.concat(names, ", ") }
    end
    if not cost.known then
        facts[#facts + 1] = L.pricePartial:format(cost.unpriced)
    end
    return facts
end
