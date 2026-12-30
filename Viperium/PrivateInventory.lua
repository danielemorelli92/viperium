local _, addon = ...
-- What the character has in the bags, in the bank and in the mail, each as it was
-- last read: the client shows the bank and the mail only while they are open.
local ContainerReader = addon.ContainerReader
local Purchases = addon.AuctionPurchases
local Private = addon.Private

local farmSources = { "bags", "bank", "mailbox" }

-- The export sees only the status of reads already attempted in this session.
function Private:farmDiagnosticStates()
    local states, record = {}, self.sessionRecord
    local inventory = record and record.farmInventory
    local pending = record and record.farmPending
    local incomplete = self.farmReadRecord == record and self.farmIncomplete or {}
    for _, source in ipairs(farmSources) do
        local snapshot = inventory and inventory[source]
        if not record then
            states[source] = "unverified"
        elseif
            incomplete[source]
            or (pending and pending[source])
            or (snapshot and snapshot.complete == false)
        then
            states[source] = "partial"
        elseif snapshot then
            states[source] = "complete"
        else
            states[source] = "first-read"
        end
    end
    return states, record
end

function Private:farmPending(source)
    local record = self:record()
    if record and record.farmInventory and record.farmInventory[source] then
        record.farmPending = record.farmPending or {}
        record.farmPending[source] = true
    end
end

function Private:farmDirty()
    local now = self.settings and self.platform:time()
    if now then
        self.farmDue = now + 0.5
    end
end

function Private:mailbox(event)
    if event == "MAIL_SHOW" then
        self.mailOpen, self.mailReady = true, false
    elseif event == "MAIL_CLOSED" then
        self.mailOpen, self.mailReady = nil, nil
        self.mailClosedAt = self.platform:time()
    elseif self.mailOpen and (event == "MAIL_INBOX_UPDATE" or event == "MAIL_PICKUP_ATTEMPT") then
        if event == "MAIL_INBOX_UPDATE" then
            self.mailReady = true
        end
        self:farmPending("mailbox")
        self:farmDirty()
    end
end

-- Compares what waits in the mail with the last count: pages plan again only
-- when it changed.
function Private:mailChanged()
    local record = self:record()
    local before, index = self.mailIndex, nil
    if record then
        index = {
            record = record,
            mail = record.farmInventory and record.farmInventory.mailbox,
            counts = Purchases.waiting(record, self.platform:serverTime()),
        }
    end
    self.mailIndex = index
    local old, new = before and before.counts or {}, index and index.counts or {}
    for id, count in pairs(new) do
        if (old[id] or 0) ~= count then
            return self:learningChanged()
        end
    end
    for id, count in pairs(old) do
        if (new[id] or 0) ~= count then
            return self:learningChanged()
        end
    end
end

--- The units of an item that wait in the mail, as a function of the item and
--- of its units in the bags now. Between a pickup and the next read of the bags
--- the units just taken are in both: they count once.
function Private:mailStock()
    local record = self:record()
    if not record then
        return nil
    end
    local inventory = type(record.farmInventory) == "table" and record.farmInventory or {}
    local index = self.mailIndex
    if not index or index.record ~= record or index.mail ~= inventory.mailbox then
        index = {
            record = record,
            mail = inventory.mailbox,
            counts = Purchases.waiting(record, self.platform:serverTime()),
        }
        self.mailIndex = index
    end
    if not next(index.counts) then
        return nil
    end
    local touched = self.mailTouched and inventory.bags
    if touched and index.bags ~= touched then
        index.bags, index.inBags = touched, Purchases.counts(touched.containers)
    end
    return function(item, bags)
        local count = index.counts[item] or 0
        if count > 0 and touched and bags then
            count = math.max(0, count - math.max(0, bags - (index.inBags[item] or 0)))
        end
        return count
    end
end

--- A purchase the auction house confirmed.
function Private:purchased(item, count)
    if Purchases.add(self:record(), item, count, self.platform:serverTime()) then
        self:mailChanged()
    end
end

local function readContainers(platform, category, at)
    local ids = ContainerReader.indices(platform, category)
    local containers = {}
    for _, id in ipairs(ids or {}) do
        local bag = ContainerReader.read(platform, id, category == "bags" and id ~= ids[1], at)
        containers[id] = bag
    end
    return containers, ids
end

function Private:farmWithdrawal(record)
    local inventory = record and record.farmInventory
    local observed = self.farmCohort
    if
        inventory
        and observed
        and observed.bags == inventory.bags
        and observed.snapshot == inventory[observed.source]
    then
        return observed
    end
end

function Private:scanFarm(record, at, sampled)
    if self.farmReadRecord ~= record then
        self.farmReadRecord, self.farmIncomplete = record, {}
    end
    local incomplete = self.farmIncomplete
    local inventory = type(record.farmInventory) == "table" and record.farmInventory or {}
    local pending = record.farmPending or {}
    local fresh = {}
    local function read(source)
        local snapshot = sampled[source]
        if snapshot then
            return snapshot.complete and snapshot or nil
        end
        local containers, ids = readContainers(self.platform, source, at)
        if not ids then
            return nil
        end
        for _, id in ipairs(ids) do
            if not containers[id] then
                return nil
            end
        end
        return { containers = containers, observedAt = at, complete = true }
    end
    fresh.bags = read("bags")
    if not fresh.bags then
        incomplete.bags = true
        if inventory.bags then
            pending.bags = true
            record.farmPending = pending
        end
        return
    end
    if self.bankOpen then
        fresh.bank = read("bank")
    end
    if self.mailOpen and self.mailReady then
        fresh.mailbox = ContainerReader.mailbox(self.platform, at)
    end
    -- A complete bag read is usable on its own. A closed or partial source
    -- keeps its previous snapshot and pending flag until actually reread.
    for source, attempted in pairs({ bank = self.bankOpen, mailbox = self.mailOpen and self.mailReady }) do
        if attempted and not fresh[source] then
            incomplete[source] = true
            if inventory[source] then
                pending[source] = true
            end
        end
    end
    Purchases.settle(record, {
        before = inventory.bags,
        after = fresh.bags,
        known = inventory.mailbox,
        fresh = fresh.mailbox,
        touched = self.mailTouched,
    }, at)
    self.mailTouched = nil
    for source, snapshot in pairs(fresh) do
        inventory[source] = snapshot
        pending[source], incomplete[source] = nil, nil
    end
    record.farmInventory, record.farmPending = inventory, pending
    self:mailChanged()
    -- Only one reserve is credited, and only from this in-session read.
    local source = fresh.bank and not fresh.mailbox and "bank"
        or fresh.mailbox and not fresh.bank and "mailbox"
    self.farmCohort = source
            and {
                source = source,
                bags = fresh.bags,
                snapshot = fresh[source],
            }
        or nil
end

function Private:bank(open)
    self.bankOpen = open
    if open then
        self:dirty("bank")
    elseif self.due.bank then
        self.due.bank = nil
        local record = self.sessionRecord or self:record()
        local cached = record and record.bank
        if type(cached) == "table" and cached.complete then
            record.bank = { containers = cached.containers, observedAt = cached.observedAt, complete = false }
        end
    end
end

function Private:scan(record, category, observedAt)
    if category == "bank" and not self.bankOpen then
        return
    end
    local updated, ids = readContainers(self.platform, category, observedAt)
    local previous = type(record[category]) == "table" and record[category] or {}
    local known = type(previous.containers) == "table" and previous.containers or {}
    local full = ids ~= nil
    for _, id in ipairs(ids or {}) do
        full = full and updated[id] ~= nil
    end
    if not full then
        for id, bag in pairs(known) do
            updated[id] = updated[id] or bag
        end
    end
    record[category] = {
        containers = updated,
        complete = full,
        observedAt = full and observedAt or previous.observedAt,
    }
    if category == "bank" and addon.LiveSurfaceChecks then
        self.bankScan = { snapshot = record[category], enumerated = ids ~= nil }
    end
end
