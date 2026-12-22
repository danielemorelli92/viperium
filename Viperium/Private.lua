local _, addon = ...
local ContainerReader, TrainingReader = addon.ContainerReader, addon.TrainingReader
local Private = {}
local farmSources = { "bags", "bank", "mailbox" }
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

-- Within a character record, the plan is a consultation snapshot only.
-- The installed version also identifies the catalog used by the planner.
function Private:rememberLeatherworkingPlan(skill, batch)
    if
        skill.id ~= 165
        or not batch
        or (batch.evidence ~= "exact" and batch.evidence ~= "estimate")
        or not addon.isInteger(batch.recipe, 1, 4294967295)
        or not addon.isInteger(batch.craftCount, 1, 65535)
        or not addon.isInteger(batch.target, skill.rank + 1, skill.maximum)
    then
        return false
    end
    local record, at = self:record(), self.platform:serverTime()
    if not record or not addon.isInteger(at, 1, 4294967295) then
        return false
    end
    local reagents = {}
    for _, row in ipairs(batch.materials or {}) do
        reagents[#reagents + 1] = { id = row.id, total = row.total }
    end
    if #reagents == 0 then
        return false
    end
    record.leatherworkingPlan = {
        version = addon.version,
        rank = skill.rank,
        cap = skill.maximum,
        recipe = batch.recipe,
        count = batch.craftCount,
        target = batch.target,
        reagents = reagents,
        at = at,
        estimated = batch.evidence == "estimate",
    }
    return true
end

function Private:lastLeatherworkingPlan(skill, recipe)
    local record = self:record()
    local saved = record and record.leatherworkingPlan
    if
        skill.id ~= 165
        or type(saved) ~= "table"
        or saved.version ~= addon.version
        or saved.rank ~= skill.rank
        or saved.cap ~= skill.maximum
        or saved.recipe ~= recipe
        or not addon.isInteger(saved.count, 1, 65535)
        or not addon.isInteger(saved.target, skill.rank + 1, skill.maximum)
        or not addon.isInteger(saved.at, 1, 4294967295)
        or type(saved.estimated) ~= "boolean"
        or type(saved.reagents) ~= "table"
        or #saved.reagents < 1
        or #saved.reagents > 16
    then
        return nil
    end
    for _, row in ipairs(saved.reagents) do
        if
            type(row) ~= "table"
            or not addon.Profile.id(row.id)
            or not addon.isInteger(row.total, 1, 10000000)
        then
            return nil
        end
    end
    return saved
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
        if category == "bank" or category == "bags" then
            self:farmPending(category)
        end
        if category == "bags" and self.mailOpen then
            self:farmPending("mailbox")
        end
        if category == "bags" or category == "bank" then
            self:farmDirty()
        end
    end
end

function Private:farmMissing()
    local record = self:record()
    local inventory = record and record.farmInventory
    local missing = {}
    for _, source in ipairs(farmSources) do
        if type(inventory) ~= "table" or type(inventory[source]) ~= "table" then
            missing[#missing + 1] = source
        end
    end
    return table.concat(missing, ",")
end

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
    elseif self.mailOpen and (event == "MAIL_INBOX_UPDATE" or event == "MAIL_PICKUP_ATTEMPT") then
        if event == "MAIL_INBOX_UPDATE" then
            self.mailReady = true
        end
        self:farmPending("mailbox")
        self:farmDirty()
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
    for source, snapshot in pairs(fresh) do
        inventory[source] = snapshot
        pending[source], incomplete[source] = nil, nil
    end
    record.farmInventory, record.farmPending = inventory, pending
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
    if self.farmDue and now >= self.farmDue and not self.due.bags and not self.platform:inCombat() then
        self.farmDue = nil
        local record, at = self:record(), self.platform:serverTime()
        if record and at then
            self:scanFarm(record, at, sampled)
            return true
        end
    end
end
