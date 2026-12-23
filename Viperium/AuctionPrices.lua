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
    for _, field in ipairs({ "items", "vendors", "patterns" }) do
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

-- Sources -------------------------------------------------------------------

-- World of Tools 1.3.6 keeps its readings in its SavedVariables, by server,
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
    local now = self.platform:serverTime()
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

function Prices:vendor(id)
    local store = self:store()
    local price = store and store.vendors[id]
    if isPrice(price) then
        return price
    end
    local api = self:auctionatorAPI()
    price = api and self.platform:read(api.GetVendorPriceByItemID, "Viperium", id)
    return isPrice(price) and price or nil
end

-- What a merchant asked for a recipe pattern, or nil when never seen.
function Prices:pattern(id)
    local store = self:store()
    local price = store and store.patterns[id]
    return isPrice(price) and price or nil
end

-- What one unit costs: the vendor when it asks no more than the auctions.
function Prices:unit(id)
    local auction, vendor = self:auction(id), self:vendor(id)
    if vendor and (not auction or vendor <= auction.price) then
        return { price = vendor, source = "vendor" }
    end
    return auction
end

-- Costs ---------------------------------------------------------------------

-- What is left to buy for `crafts` crafts of { id, need, have } reagents.
-- `known` is false while a missing reagent has no price; an unread bag count
-- counts as nothing owned.
function Prices:cost(reagents, crafts)
    local result = { total = 0, known = true, priced = 0, unpriced = 0, sources = {} }
    for _, reagent in ipairs(reagents or {}) do
        local missing = math.max(0, reagent.need * crafts - (reagent.have or 0))
        if missing > 0 then
            local unit = self:unit(reagent.id)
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

-- Average crafts for a point by recipe colour; orange always gives one. The
-- yellow and green chances are estimates, as elsewhere in the guides.
local craftsPerPoint = { optimal = 1, medium = 1.5, easy = 4 }
local POINTS = 5

-- The learned recipe that costs least for the next points, among those that
-- still give points, can be made now and have every price. Owned materials
-- are free. `cost` is copper per point.
function Prices:cheapest(capture, stock)
    local best, compared, costs, counts = nil, 0, {}, {}
    for index = 1, math.min(60, #(capture and capture.recipes or {})) do
        local recipe = capture.recipes[index]
        local rate = craftsPerPoint[recipe.difficulty]
        if rate and recipe.skillUpConfirmed and recipe.gates == "clear" and recipe.materials then
            local needs, order, valid = {}, {}, #recipe.materials > 0
            for _, slot in ipairs(recipe.materials) do
                local option = slot.options and #slot.options == 1 and slot.options[1]
                if option and not option.currency and addon.isInteger(slot.quantity, 1, 65535) then
                    if not needs[option.id] then
                        order[#order + 1] = option.id
                    end
                    needs[option.id] = (needs[option.id] or 0) + slot.quantity
                else
                    valid = false
                end
            end
            local reagents = {}
            for _, id in ipairs(valid and order or {}) do
                if counts[id] == nil then
                    local count = stock(id)
                    counts[id] = addon.isInteger(count, 0, 10000000) and count or 0
                end
                reagents[#reagents + 1] = { id = id, need = needs[id], have = counts[id] }
            end
            local cost = valid and self:cost(reagents, math.ceil(POINTS * rate))
            if cost and cost.known then
                local perPoint = math.floor(cost.total / POINTS + 0.5)
                compared, costs[recipe.id] = compared + 1, perPoint
                if
                    not best
                    or perPoint < best.cost
                    or (perPoint == best.cost and recipe.id < best.recipe.id)
                then
                    best = { recipe = recipe, cost = perPoint }
                end
            end
        end
    end
    if best then
        best.compared, best.costs = compared, costs
    end
    return best
end

-- Texts ---------------------------------------------------------------------

-- Copper as the client writes money, or in letters without that function.
-- From one gold up the copper is dropped: these are estimates.
function Prices:money(copper)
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

-- "Costo di ciò che manca" with where and when the prices were read. Nil when
-- nothing is missing.
function Prices:costLines(cost)
    local L = addon.L
    if cost.priced == 0 then
        return cost.unpriced > 0 and { L.priceNone } or nil
    end
    local lines = {
        (cost.known and L.priceTotal or L.pricePartial):format(self:money(cost.total), cost.unpriced),
    }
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
        lines[2] = L.priceRead:format(table.concat(names, ", "), when)
    end
    return lines
end

-- The cheapest recipe against the suggested one; nil without a comparison.
function Prices:cheapestLine(best, suggested)
    if not best or (best.compared < 2 and best.recipe.id == suggested) then
        return nil
    end
    local L, name = addon.L, addon.Widgets.display(addon.GameNames.recipe(best.recipe.name))
    local current = best.costs[suggested]
    if best.recipe.id == suggested or current == best.cost then
        return L.priceCheapestThis:format(self:money(best.cost))
    elseif current then
        return L.priceCheapestOther:format(name, self:money(best.cost), self:money(current))
    end
    return L.priceCheapest:format(name, self:money(best.cost))
end

-- Reading -------------------------------------------------------------------

-- The materials worth a price: every guided route plus the recipes this
-- character has shown in the profession window.
function Prices:tracked()
    local ids = {}
    addon.ProfessionRoutes.materials(ids)
    addon.RewardRecipeMaterials.trackedMaterials(ids)
    local activities = self.core.activities
    local captures = activities and activities:professionCaptures()
    for _, capture in pairs(captures or {}) do
        for _, recipe in ipairs(type(capture) == "table" and capture.recipes or {}) do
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
    self.isOpen, self.wanted = true, self:tracked()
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
    local patterns = addon.RewardRecipeMaterials.vendorPatterns()
    for index = 1, count do
        local id = self.platform:read(api.GetMerchantItemID, index)
        if id and (wanted[id] or patterns[id]) then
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
            if patterns[id] then
                -- Bought once, so limited stock does not matter.
                if isPrice(price) and stack == 1 and not extended then
                    store.patterns[id], found = price, true
                end
            elseif
                isPrice(price)
                and addon.isInteger(stack, 1, 1000)
                and available == -1
                and not extended
            then
                store.vendors[id], found = math.ceil(price / stack), true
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
