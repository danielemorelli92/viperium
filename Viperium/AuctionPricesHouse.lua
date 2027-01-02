local _, addon = ...
-- How the prices are read: every answer of the auction house, Viperium's own
-- search, the merchants and what Auctionator says.
local Prices = addon.AuctionPrices
local isPrice = Prices.isPrice

local DAY = 86400
-- Zones of the neutral auction houses, a market apart from the faction's.
local neutralZones = { [1434] = true, [1446] = true, [1452] = true }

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
            if isPrice(price) and addon.isInteger(quantity, 1, Prices.mostUnits) then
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

--- The supplies that merchants turned out not to sell, against the data:
--- { [creature] = { [item] = true } }.
function Prices:absentSupplies()
    local store = self:store()
    return store and store.absent or {}
end

-- Compares the stock of a merchant, read whole, with the data: whoever lacks a
-- supply is not advised for it any more, and the administrator is told. Sold
-- out items stay in the window; a window without any of the supplies of the
-- merchant (a filter, a stock that opens with a reputation) proves nothing.
function Prices:compareStock(store, npc, sold)
    local absent, some = {}, false
    for _, item in ipairs(addon.RewardRecipeMaterials.merchantStock(npc)) do
        if sold[item] then
            some = true
        else
            absent[item] = true
        end
    end
    if not some then
        return false
    end
    local before = store.absent[npc] or {}
    store.absent[npc] = next(absent) and absent or nil
    local changed = false
    for item in pairs(before) do
        changed = changed or not absent[item]
    end
    for item in pairs(absent) do
        if not before[item] then
            changed = true
            self.core.dataReports:stock(npc, item)
        end
    end
    return changed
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
    local sold, whole = {}, true
    for index = 1, count do
        local id = self.platform:read(api.GetMerchantItemID, index)
        if id then
            sold[id] = true
        else
            whole = false
        end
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
    if whole and speaker and self:compareStock(store, speaker.npc, sold) then
        found = true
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
