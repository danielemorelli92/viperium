local _, addon = ...
-- What the game tells of fishing, gathering and hunting: the catches of this
-- character in each race, added up and sent as a few results.
local Model = addon.CompetitionModel
local Service, count = addon.Competitions, addon.count

function Service:tracksCreatureDrops()
    local me = self.core.character
    local zone, at
    for _, record in pairs(self:data() or {}) do
        local event = record.event
        local player = record.players[me]
        if event.creatureDrops and player and not record.cancelled and not record.seal then
            if not at then
                zone, at = self:zone(), self.platform:serverTime()
                if not zone or not at then
                    return false
                end
            end
            if
                self:within(event.zone, zone)
                and at >= player.at
                and at >= event.start
                and at < Model.finish(event)
            then
                return true
            end
        end
    end
    return false
end

function Service:nativeScore(kind, item, amount, zone, at, evidence, creatureDrop)
    local me = self.core.character
    if not at or not zone or not self:ready() or not addon.isInteger(amount, 1, 1000) then
        return false
    end
    local accepted = false
    for _, record in pairs(self:data() or {}) do
        local row = record.event
        if
            row.kind == kind
            and Model.rule(row, item)
            and (not creatureDrop or row.creatureDrops)
            and record.players[me]
            and not record.cancelled
            and not record.seal
            and self:within(row.zone, zone)
            and at >= row.start
            and at < Model.finish(row)
        then
            local applied
            if kind <= 2 or row.totals then
                applied = self:addCatch(record, item, amount, at, evidence, creatureDrop)
            else
                applied = self:submitNative(record, item, amount, at, evidence, creatureDrop)
            end
            accepted = accepted or applied
        end
    end
    return accepted
end

function Service:lootScore(kind, item, amount, zone, at, evidence, creatureDrop)
    if kind == 1 and not creatureDrop or kind == 2 then
        return self:nativeScore(kind, item, amount, zone, at, evidence, creatureDrop)
    end
end

function Service:hunt(source, creature)
    if source ~= self.core.character or type(creature) ~= "string" or #creature > 64 then
        return
    end
    local npc = tonumber(creature:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-[%x]+$"))
    if npc then
        self:nativeScore(3, npc, 1, self:zone(), self.platform:serverTime(), creature)
    end
end

-- Fishing, gathering and hunting. A race accepts a limited number of results, and
-- every result costs the organizer two or three messages, so catches are not
-- sent one by one: each client adds them up by item in a run kept per
-- competition and character, and sends the totals now and then. All clients
-- share the race's budget of results in the same way, from the number of
-- participants and the duration, so nobody needs to coordinate. Hunts created
-- by versions up to 3.11 have no `totals` and still take one result per kill.
Service.catchBudget, Service.catchSeconds, Service.catchInterval = 448, 4, 30
Service.recentCatches = 10
-- One spell can kill many creatures at once, and a kill may be told twice.
Service.recentKills = 40

local function catchKinds(run)
    return count(run.items)
end

--- How many results this participant may have sent by `at`. The last totals,
--- sent when the race ends, always keep their place.
function Service:catchAllowance(record, run, at)
    local row = record.event
    local length = row.duration * 60
    local budget = math.min(self.catchBudget, math.floor(length / self.catchSeconds))
    local share = math.floor(budget / math.max(1, count(record.players)))
    local kinds = count(run.kinds)
    if share < 2 * kinds then
        return 0
    end
    local elapsed = math.max(0, math.min(1, (at - row.start) / length))
    return kinds + math.floor((share - 2 * kinds) * elapsed)
end

function Service:addCatch(record, item, amount, at, evidence, creatureDrop)
    local me = self.core.character
    record.catchRuns = record.catchRuns or {}
    local run = record.catchRuns[me]
    if not run then
        run = { items = {}, kinds = {}, recent = {}, sent = {}, used = 0, serial = 0, total = 0 }
        record.catchRuns[me] = run
    end
    for _, seen in ipairs(run.recent) do
        if seen.evidence == evidence then
            return false
        end
    end
    if not self.resumed[run] then
        -- What waited at the last save goes alone, always with the same
        -- identifiers: a crash can bring it back after it was sent.
        self.resumed[run] = true
        self:flushCatches(record, at, true)
    end
    local key = (creatureDrop and "D" or "N") .. item
    local row = run.items[key] or { rule = item, amount = 0, drop = creatureDrop and true or nil }
    row.amount, row.at = row.amount + amount, at
    run.items[key], run.kinds[key] = row, true
    run.total = run.total + 1
    local points = Model.rule(record.event, item) * amount
    table.insert(run.recent, { evidence = evidence, id = "catch" .. run.total, rule = item, points = points })
    if #run.recent > (record.event.kind == 3 and self.recentKills or self.recentCatches) then
        table.remove(run.recent, 1)
    end
    self:flushCatches(record, at)
    return true
end

--- Sends the totals of the open run when the race's budget allows it, or
--- always with `final`.
function Service:flushCatches(record, at, final)
    local run = record.catchRuns and record.catchRuns[self.core.character]
    if not run or not next(run.items) then
        return false
    end
    if
        not final
        and (
            (run.flushed and at - run.flushed < self.catchInterval)
            or run.used + catchKinds(run) > self:catchAllowance(record, run, at)
        )
    then
        return false
    end
    local event, me = record.event, self.core.character
    run.serial = run.serial + 1
    for key, row in pairs(run.items) do
        local chunk = 0
        while row.amount > 0 do
            chunk = chunk + 1
            local amount = math.min(row.amount, 1000)
            -- With the time of the last catch, because a crash takes `serial`
            -- back and other catches follow.
            local evidence = ("catches:%d:%s:%d:%d"):format(run.serial, key, chunk, row.at)
            local id = self:nativeID(event, evidence)
            run.sent[id] = amount * (Model.rule(event, row.rule) or 0)
            if not self:submitNative(record, row.rule, amount, row.at, evidence, row.drop) then
                run.sent[id] = nil
                if event.owner ~= me and count(record.pending) >= 64 then
                    -- No room to wait for the organizer: keep the rest.
                    return false
                end
            end
            row.amount = row.amount - amount
            run.used = run.used + 1
        end
        run.items[key] = nil
    end
    run.flushed = at
    return true
end

function Service:maintainCatches(at)
    local me = self.core.character
    self.catchFinish = nil
    for _, record in pairs(self:data() or {}) do
        local run = record.catchRuns and record.catchRuns[me]
        if run and next(run.items) then
            local finish = Model.finish(record.event)
            if record.cancelled or record.seal then
                run.items = {}
            elseif not self:flushCatches(record, at, at >= finish) and at < finish then
                -- After the end, what is left goes with the ordinary retries.
                self.catchFinish = math.min(self.catchFinish or finish, finish)
            end
        end
    end
end

--- Points of this character's catches that are not in the standings yet:
--- the open run and the results on their way to the organizer.
function Service:waitingPoints(record)
    local me = self.core.character
    local run = record.catchRuns and record.catchRuns[me]
    if not run then
        return 0
    end
    local told = record.personalGains and record.personalGains[me] or {}
    local total = 0
    for _, row in pairs(run.items) do
        total = total + row.amount * (Model.rule(record.event, row.rule) or 0)
    end
    for id, points in pairs(run.sent) do
        local receipt = record.receipts and record.receipts[id]
        if not record.index[id] and not told[id] and not (receipt and receipt.outcome == "R") then
            total = total + points
        end
    end
    return total
end
