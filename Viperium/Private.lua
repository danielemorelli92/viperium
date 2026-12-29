local _, addon = ...
-- What belongs to one character of this account and never leaves the computer:
-- money, spells, reputations, time played, bags and bank. Here are the record of
-- the character and when each part is read again.
local TrainingReader = addon.TrainingReader
local Private = {}
-- What is taken just before closing the mailbox reaches the bags after it.
local MAIL_TAIL = 3
Private.__index = Private
addon.Private = Private

function Private.new(platform, settings, field)
    return setmetatable({ platform = platform, settings = settings, field = field, due = {} }, Private)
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
        self:observeTrainer(record)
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
        if category == "bank" or category == "bags" then
            self:farmPending(category)
        end
        if category == "bags" and self.mailOpen then
            self:farmPending("mailbox")
        end
        if
            category == "bags"
            and (self.mailOpen or now and self.mailClosedAt and now - self.mailClosedAt < MAIL_TAIL)
        then
            self.mailTouched = true
        end
        if category == "bags" or category == "bank" then
            self:farmDirty()
        end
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
            self.levelPlayed =
                { record = record, level = level, seconds = levelTime, at = self.platform:time() }
        end
    end
end

-- Closes the time of the level just finished: the last native value plus the
-- time since it was read. Unknown when no value was read at that level.
function Private:leveled(level)
    local last, now = self.levelPlayed, self.platform:time()
    self.levelPlayed = nil
    if
        last
        and last.at
        and now
        and now >= last.at
        and last.record == self:record()
        and level == last.level + 1
    then
        last.record.playedByLevel[last.level] = last.seconds + math.floor(now - last.at)
        self.levelPlayed = { record = last.record, level = level, seconds = 0, at = now }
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
    local sampled = {}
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
                    sampled[category] = record[category]
                else
                    self:observeProgression(record, category, observedAt)
                end
                if category == "bags" then
                    self.nextBagScan = now + 2
                end
            end
        end
    end
    local learning = self.learningDue
    self.learningDue = nil
    if self.farmDue and now >= self.farmDue and not self.due.bags and not self.platform:inCombat() then
        self.farmDue = nil
        local record, at = self:record(), self.platform:serverTime()
        if record and at then
            self:scanFarm(record, at, sampled)
            return true
        end
    end
    return learning
end
