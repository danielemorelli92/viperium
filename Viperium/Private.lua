local _, addon = ...
local Private = {}
Private.__index = Private
addon.Private = Private

function Private.new(platform, settings)
    return setmetatable({ platform = platform, settings = settings, due = {} }, Private)
end

function Private:record()
    if not self.settings then
        return nil
    end
    local api = self.platform.api
    local guid = self.platform:read(api.UnitGUID, "player")
    local region = self.platform:read(api.GetCurrentRegion)
    if not addon.isGUID(guid) or not addon.isInteger(region, 1, 100) then
        return nil
    end
    local records = self.settings.privateCharacters
    if type(records) ~= "table" then
        records = {}
        self.settings.privateCharacters = records
    end
    local key = ("%d:%s"):format(region, guid)
    if type(records[key]) ~= "table" then
        records[key] = {}
    end
    return records[key]
end

function Private:dirty(category)
    if self.settings and (category ~= "bank" or self.bankOpen) then
        local now = self.platform:time()
        if now and not self.due[category] then
            self.due[category] = now + 0.5
        end
    end
end

function Private:bank(open)
    self.bankOpen = open
    if open then
        self:dirty("bank")
    else
        self.due.bank = nil
    end
end

local function containers(platform, category)
    local api, enum = platform.api, platform.api.Enum
    local indices = enum and enum.BagIndex
    if not indices then
        return nil
    end
    if category == "bags" then
        local ids = {}
        for _, key in ipairs({ "Backpack", "Bag_1", "Bag_2", "Bag_3", "Bag_4", "ReagentBag" }) do
            if addon.isInteger(indices[key], 0, 255) then
                ids[#ids + 1] = indices[key]
            elseif key ~= "ReagentBag" then
                return nil
            end
        end
        return ids
    end
    local bank, bankType = api.C_Bank, enum.BankType and enum.BankType.Character
    if
        not bank
        or not addon.isInteger(bankType, 0, 255)
        or platform:read(bank.CanViewBank, bankType) ~= true
    then
        return nil
    end
    local ids = platform:read(bank.FetchPurchasedBankTabIDs, bankType)
    local first, last = indices.CharacterBankTab_1, indices.CharacterBankTab_9
    if
        type(ids) ~= "table"
        or #ids < 1
        or #ids > 9
        or not addon.isInteger(first, 0, 255)
        or not addon.isInteger(last, first, 255)
    then
        return nil
    end
    for i = 1, #ids do
        if not addon.isInteger(platform:plain(ids[i]), first, last) then
            return nil
        end
    end
    return ids
end

local function readContainer(platform, id, allowEmpty, observedAt)
    local api, slots = platform.api, {}
    local container = api.C_Container
    if not container or type(container.GetContainerItemInfo) ~= "function" then
        return nil
    end
    local count = platform:read(container.GetContainerNumSlots, id)
    if not addon.isInteger(count, allowEmpty and 0 or 1, 128) then
        return nil
    end
    for slot = 1, count do
        local ok, item = pcall(container.GetContainerItemInfo, id, slot)
        if not ok or (api.issecretvalue and api.issecretvalue(item)) then
            return nil
        end
        if item ~= nil then
            if type(item) ~= "table" then
                return nil
            end
            local itemID, stack = platform:plain(item.itemID), platform:plain(item.stackCount)
            if not addon.isInteger(itemID, 1, 4294967295) or not addon.isInteger(stack, 1, 4294967295) then
                return nil
            end
            local link = platform:plain(item.hyperlink)
            slots[slot] = {
                id = itemID,
                count = stack,
                link = type(link) == "string" and #link <= 1024 and link or nil,
            }
        elseif type(container.GetContainerItemID) == "function" then
            local idOK, stillPresent = pcall(container.GetContainerItemID, id, slot)
            if not idOK or (api.issecretvalue and api.issecretvalue(stillPresent)) or stillPresent ~= nil then
                return nil
            end
        end
    end
    return { slots = slots, size = count, observedAt = observedAt }
end

function Private:scan(record, category, observedAt)
    if category == "bank" and not self.bankOpen then
        return
    end
    local ids = containers(self.platform, category)
    local previous = type(record[category]) == "table" and record[category] or {}
    local known = type(previous.containers) == "table" and previous.containers or {}
    local updated, full = {}, ids ~= nil
    for _, id in ipairs(ids or {}) do
        local bag = readContainer(self.platform, id, category == "bags" and id ~= ids[1], observedAt)
        updated[id] = bag or known[id]
        full = full and bag ~= nil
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
end

function Private:enter()
    self.entered = true
    local record, now = self:record(), self.platform:time()
    if record and now and self.sessionRecord ~= record then
        self.sessionRecord, self.sessionAt, self.sessionSeconds, self.sessionBase = record, now, 0, 0
        if addon.isInteger(record.sessionSeconds, 0, 4294967295) then
            self.sessionBase = record.sessionSeconds
        end
        self:dirty("bags")
    end
end

function Private:checkpoint(now)
    if self.sessionRecord and now and now >= self.sessionAt then
        local duration = math.floor(now - self.sessionAt)
        self.sessionRecord.sessionSeconds = self.sessionBase + duration
        self.sessionRecord.lastSessionSeconds = duration
        self.sessionSeconds = duration
    end
end

function Private:played(total, levelTime)
    if not addon.isInteger(total, 0, 4294967295) or not addon.isInteger(levelTime, 0, total) then
        return
    end
    local record = self:record()
    if record then
        record.playedSeconds = total
        local level = self.platform:read(self.platform.api.UnitLevel, "player")
        if addon.isInteger(level, 1, 255) then
            record.playedByLevel = type(record.playedByLevel) == "table" and record.playedByLevel or {}
            record.playedByLevel[level] = levelTime
        end
    end
end

function Private:totals()
    local sessions, played = 0, 0
    local records = self.settings and self.settings.privateCharacters
    if type(records) == "table" then
        for _, record in pairs(records) do
            if type(record) == "table" then
                sessions = sessions + (tonumber(record.sessionSeconds) or 0)
                played = played + (tonumber(record.playedSeconds) or 0)
            end
        end
    end
    return sessions, played
end

function Private:tick()
    if self.entered and self.settings and not self.sessionRecord then
        self:enter()
    end
    local now = self.platform:time()
    if not now or not self.sessionRecord then
        return
    end
    if now - self.sessionAt >= self.sessionSeconds + 30 then
        self:checkpoint(now)
    end
    for category, due in pairs(self.due) do
        if now >= due then
            self.due[category] = nil
            local observedAt, record = self.platform:serverTime(), self:record()
            if observedAt and record then
                self:scan(record, category, observedAt)
            end
        end
    end
end
