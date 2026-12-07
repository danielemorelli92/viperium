local _, addon = ...
local ContainerReader, TrainingReader = addon.ContainerReader, addon.TrainingReader
local Private = {}
Private.__index = Private
addon.Private = Private

function Private.new(platform, settings)
    return setmetatable({ platform = platform, settings = settings, due = {} }, Private)
end

function Private:record(guid)
    if not self.settings then
        return nil
    end
    local api = self.platform.api
    local current = guid == nil
    guid = guid or self.platform:read(api.UnitGUID, "player")
    local region = self.platform:read(api.GetCurrentRegion)
    if not addon.isGUID(guid) or not addon.isInteger(region, 1, 100) then
        return nil
    end
    local records = self.settings.privateCharacters
    if type(records) ~= "table" then
        if not current then
            return nil
        end
        records = {}
        self.settings.privateCharacters = records
    end
    local key = ("%d:%s"):format(region, guid)
    if type(records[key]) ~= "table" then
        if not current then
            return nil
        end
        records[key] = {}
    end
    return records[key]
end

function Private:progression(guid)
    local record = self:record(guid)
    return record and type(record.progression) == "table" and record.progression or nil
end

function Private:trainer(open)
    self.trainerOpen = open
    if open then
        self:dirty("trainer")
    end
end

function Private:observeProgression(record, category, at)
    local value
    if category == "money" then
        value = TrainingReader.money(self.platform)
    elseif category == "spells" then
        value = TrainingReader.spells(self.platform)
    elseif category == "reputation" then
        local previous = self:progression()
        value = addon.ReputationReader.read(
            self.platform,
            at,
            previous and previous.reputation and previous.reputation.value
        )
    elseif self.trainerOpen then
        value = TrainingReader.trainer(self.platform, at)
    end
    if value ~= nil then
        local progression = type(record.progression) == "table" and record.progression or {}
        progression[category] = { value = value, observedAt = at }
        record.progression = progression
    end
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
    local ids = ContainerReader.indices(self.platform, category)
    local previous = type(record[category]) == "table" and record[category] or {}
    local known = type(previous.containers) == "table" and previous.containers or {}
    local updated, full = {}, ids ~= nil
    for _, id in ipairs(ids or {}) do
        local bag = ContainerReader.read(self.platform, id, category == "bags" and id ~= ids[1], observedAt)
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
    if category == "bank" and addon.LiveSurfaceChecks then
        self.bankScan = { snapshot = record[category], enumerated = ids ~= nil }
    end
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
        self:dirty("money")
        self:dirty("spells")
        self:dirty("reputation")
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
        if
            now >= due
            and (category ~= "bags" or (now >= (self.nextBagScan or 0) and not self.platform:inCombat()))
        then
            self.due[category] = nil
            local observedAt, record = self.platform:serverTime(), self:record()
            if observedAt and record then
                if category == "bags" or category == "bank" then
                    self:scan(record, category, observedAt)
                else
                    self:observeProgression(record, category, observedAt)
                end
                if category == "bags" then
                    self.nextBagScan = now + 2
                end
            end
        end
    end
end
