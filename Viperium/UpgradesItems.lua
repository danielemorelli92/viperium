local _, addon = ...
-- The items the comparisons read: kept, asked to the client a few at a time,
-- and read again when the client tells of a change.
local Reader = addon.UpgradeReader
local Service = addon.Upgrades

-- Item metadata cache: two generations, so a full young generation retires
-- only the entries that were not used since the previous turnover. A
-- generation holds the Per me catalogue of a level (each item under its ID
-- and its link), so a pass or a profile switch never reads it again.
local cacheGeneration = 1024

-- Item data requests allowed per second when a caller sets no pass budget.
local requestRate = 8

-- Item arrivals are folded into one revision change per interval.
local arrivalInterval = 1

-- Seconds the Per me scan waits for an item it asked the client for. An item
-- still unreadable after that (never sent, or known with no stats) is set
-- aside for the session: the scan stops waiting for it and the list settles.
-- An arrival that makes it readable brings it back.
local itemWait = 10

Service.itemWait = itemWait

--- Whether the active character can use an item (C_PlayerInfo.CanUseItem),
--- kept with the saved read of the item for this level until eligibility
--- changes (a trained skill, talents, a level).
function Service:usable(item)
    local id = item.id
    local saved = item.savedRead and addon.ReadCache.usable(self.core, id)
    if saved ~= nil and saved ~= false then
        return saved
    end
    local platform = self.core.platform
    local player = platform.api.C_PlayerInfo
    local usable = player and platform:read(player.CanUseItem, id)
    -- Only a yes is kept: a no may only mean the client had not loaded
    -- the item yet, and is asked again.
    if usable == true then
        addon.ReadCache.rememberUsable(self.core, id, usable)
    end
    return usable
end

function Service:invalidateEligibility()
    self.items, self.olderItems, self.itemAliases, self.cachedCount = {}, {}, {}, 0
    -- Saved reads go too: a tooltip requirement (a skill, a reputation) or
    -- CanUseItem may answer differently now.
    addon.ReadCache.forgetItems(self.core, nil, function()
        return true
    end)
    self:setRatingFactors(nil, nil)
    self:dirty(true)
end

function Service:remember(query, item)
    if (self.cachedCount or 0) >= cacheGeneration then
        -- The retired generation leaves the per-item alias index as well.
        for key, retired in pairs(self.olderItems) do
            local aliases = retired.id and self.itemAliases[retired.id]
            if aliases then
                aliases[key] = nil
                if not next(aliases) then
                    self.itemAliases[retired.id] = nil
                end
            end
        end
        self.olderItems, self.items, self.cachedCount = self.items, {}, 0
    end
    self.items[query] = item
    self.cachedCount = (self.cachedCount or 0) + 1
    if item.id then
        local aliases = self.itemAliases[item.id] or {}
        aliases[query] = true
        self.itemAliases[item.id] = aliases
    end
end

function Service:requestAllowed(now)
    if self.budget then
        return self.budget > 0
    end
    local window = self.requestWindow
    if not window or now >= window.at + 1 or now < window.at then
        window = { at = now, count = 0 }
        self.requestWindow = window
    end
    return window.count < requestRate
end

function Service:spendRequest()
    if self.budget then
        self.budget = self.budget - 1
    elseif self.requestWindow then
        self.requestWindow.count = self.requestWindow.count + 1
    end
end

function Service:resolve(query, request)
    if addon.Profile.id(query) then
        query = tostring(query)
    end
    local cached = self.items[query]
    if cached then
        return cached
    end
    cached = self.olderItems and self.olderItems[query]
    if cached then
        self.olderItems[query] = nil
        self:remember(query, cached)
        return cached
    end
    -- A plain item ID read in an earlier session (same character, level,
    -- addon version and client build) is not asked of the client again.
    local plainID = addon.Profile.id(tonumber(query))
    local saved = plainID and tostring(plainID) == query and addon.ReadCache.item(self.core, plainID)
    if not plainID and type(query) == "string" then
        -- The default link of a saved item is the same read.
        local linked = addon.Profile.id((addon.Order.item(query)))
        saved = linked and addon.ReadCache.item(self.core, linked)
        if saved and saved.link ~= query then
            saved = nil
        end
    end
    if saved then
        self:remember(query, saved)
        return saved
    end
    local item, errorKey, id = Reader.item(self.core.platform, query)
    if item and plainID and tostring(plainID) == query then
        addon.ReadCache.rememberItem(self.core, plainID, item)
    end
    local pending = self.inventoryPendingReads
    if item and id then
        self.askedAt[id], self.unavailable[id] = nil, nil
    elseif pending and errorKey == "upgradeLoading" and id then
        -- The Per me scan waits a bounded time for an item, from the first
        -- read that found it loading: past it, the item is no longer
        -- loading for the scan (Service.itemWait).
        local asked, now = self.askedAt[id], self.core.platform:time()
        if self.unavailable[id] or (asked and now and now - asked >= itemWait) then
            self.unavailable[id] = true
            return nil, "upgradeItemUnreadable"
        end
        self.askedAt[id] = asked or now
    end
    if pending and not item and errorKey == "upgradeLoading" and id then
        pending.waiting[id] = true
        -- Every item a Per me pass found loading, across its passes: only
        -- their arrivals start a follow-up pass (Service:itemChanged).
        self.personalWaits[id] = true
        if #pending < 4 and not pending.seen[id] then
            pending.seen[id] = true
            pending[#pending + 1] = query
        end
    end
    if item then
        self:remember(query, item)
    elseif request and id then
        local platform = self.core.platform
        local now = platform:time()
        if now and now >= (self.requests[id] or 0) and self:requestAllowed(now) then
            local items = platform.api.C_Item
            if items then
                self.requests[id] = now + 20
                self:spendRequest()
                platform:read(items.RequestLoadItemDataByID, id)
            end
        end
    end
    return item, errorKey
end

-- What a comparison reads from an item, as one string: an arrival whose read
-- gives the same string changed nothing.
local function fingerprint(item)
    if type(item) ~= "table" then
        return ""
    end
    local parts = {
        tostring(item.name),
        tostring(item.link),
        tostring(item.invType),
        tostring(item.minLevel),
        tostring(item.itemLevel),
        tostring(item.setID),
        tostring(item.unique),
        tostring(item.partial),
        tostring(item.tooltipComplete),
        tostring(item.requirementsRead),
        tostring(#(item.effects or {})),
        tostring(item.speed),
        tostring(item.limit),
        tostring(item.category),
        tostring(item.uniqueAlone),
        tostring(item.blocked),
    }
    local keys = {}
    for key in pairs(item.stats or {}) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    for _, key in ipairs(keys) do
        parts[#parts + 1] = key .. "=" .. tostring(item.stats[key])
    end
    return table.concat(parts, "|")
end

-- An item arrival never retires comparisons by itself. The client fires it
-- for every request, also for items it already knew (tooltips and other
-- addons ask all the time), so a cached item is read again and kept when
-- nothing changed. A changed or newly arrived item is announced through
-- `arrivalRevision` and `rereadAt`: the Per me scan reads it in a follow-up
-- pass and keeps its list meanwhile. `revision` changes once per interval
-- so pages refresh.
function Service:itemChanged(id)
    if not addon.Profile.id(id) then
        return
    end
    local observed = self.inventoryItemObservation
    local waiting = observed and observed.pendingReads and observed.pendingReads.waiting
    local relevant = self.requests[id] ~= nil or waiting and waiting[id] == true
    local returned = false
    local awaited = self.personalWaits[id] or waiting and waiting[id] == true
    if self.unavailable[id] then
        awaited = false
        -- An item set aside counts only once it can be read: the client
        -- also fires the event for items it answers without the data.
        relevant = false
        if Reader.item(self.core.platform, tostring(id)) then
            self.unavailable[id], self.askedAt[id] = nil, nil
            relevant, returned = true, true
        end
    end
    local personal = awaited or returned
    relevant = relevant or personal
    self.personalWaits[id] = nil
    if waiting then
        waiting[id] = nil
    end
    self.requests[id] = nil
    local aliases, changed = self.itemAliases[id], false
    for key in pairs(aliases or {}) do
        local cached = self.items[key] or self.olderItems[key]
        if cached then
            local fresh = Reader.item(self.core.platform, key)
            if fresh and fingerprint(fresh) ~= fingerprint(cached) then
                changed = true
            end
        end
    end
    if changed then
        addon.ReadCache.forgetItems(self.core, id)
        for key in pairs(aliases) do
            if self.items[key] then
                self.items[key] = nil
                self.cachedCount = math.max(0, (self.cachedCount or 0) - 1)
            end
            self.olderItems[key] = nil
        end
        self.itemAliases[id] = nil
    end
    if relevant or changed then
        self.arrivalRevision = (self.arrivalRevision or 0) + 1
        self.lastArrivalAt = self.core.platform:time()
        if changed or returned then
            -- Comparisons made with the earlier read are made again.
            self.rereadAt = self.rereadAt or {}
            self.rereadAt[id] = self.arrivalRevision
            self.rereadRevision = self.arrivalRevision
        end
        self.arrived = true
    end
    -- What the Per me scan waits on: an item it found loading, one it had
    -- set aside, or a changed read. Other reads (recipes, reputation
    -- rewards, tooltips) bump `arrivalRevision` only, and never start a
    -- follow-up pass of Per me.
    if personal or changed then
        self.personalArrivals = (self.personalArrivals or 0) + 1
        self.lastPersonalArrivalAt = self.core.platform:time()
    end
    if self.core:verified() then
        local now = self.core.platform:serverTime()
        local ready = {}
        for guid, job in pairs(self.waitingCrafts) do
            if not now or now > job.at + 30 then
                self.waitingCrafts[guid] = nil
            elseif job.id == id then
                self.waitingCrafts[guid] = nil
                ready[guid] = job
            end
        end
        for guid, job in pairs(ready) do
            self:keepCraft(guid, job)
        end
    end
end

-- Applies item arrivals as one revision change, at most once per interval.
function Service:flushArrivals(now)
    if self.arrived and now >= (self.nextArrivalAt or 0) then
        self.arrived, self.nextArrivalAt = nil, now + arrivalInterval
        self:dirty()
    end
end
