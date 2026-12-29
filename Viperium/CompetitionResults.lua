local _, addon = ...
-- The results of a race, in the order of their life: from the member who makes
-- one to the organizer, who numbers it, from there to everybody, and the
-- answer to who made it. A result that finds no answer is sent again.
local Model, Codec = addon.CompetitionModel, addon.CompetitionWire
local Service, count = addon.Competitions, addon.count

-- An automatic result as it travels to the organizer.
local function nativeFrames(event, entry)
    local suffix = ("%s|%d|%d|%d"):format(entry.id, entry.rule, event.zone, entry.observed)
    if Model.sendsAmount(event) then
        suffix = suffix .. "|" .. entry.amount
    end
    if entry.source == "D" then
        suffix = suffix .. "|D"
    end
    if entry.match then
        suffix = suffix .. "|B" .. entry.match
    end
    return { Codec.action("N", event, suffix) }
end

function Service:nativeID(event, evidence)
    return addon.sha256(event.id .. ":" .. self.core.character .. ":" .. evidence):sub(1, 16)
end

-- Submits one native observation to a single competition: the organizer
-- commits it, a participant queues it for the organizer. `evidence` names the
-- observation, so a repeated callback maps to the same entry and is dropped.
-- `match` is the number of the battleground, in a race that counts them; with
-- rule 0 the entry only says that it was played.
function Service:submitNative(record, rule, amount, at, evidence, creatureDrop, match)
    local row, me = record.event, self.core.character
    local points = match and rule == 0 and 0 or Model.rule(row, rule)
    local id = self:nativeID(row, evidence)
    if not points or record.pending[id] or record.index[id] or (record.receipts and record.receipts[id]) then
        return false
    end
    if row.owner == me then
        return self:commitEntry(record, {
            id = id,
            actor = me,
            target = me,
            observed = at,
            at = at,
            zone = row.zone,
            rule = rule,
            delta = points * amount,
            amount = amount,
            source = creatureDrop and "D" or "N",
            reason = "",
            match = match,
        }, me)
    elseif count(record.pending) < 64 then
        local entry = { id = id, rule = rule, observed = at, amount = amount, match = match }
        entry.source = creatureDrop and "D" or "N"
        record.pending[id] = { actor = me, frames = nativeFrames(row, entry) }
        self.nextRetry = 0
        return true
    end
    return false
end

--- Takes a result of the game, for the organizer.
function Service:acceptObservation(record, row, actor, at)
    local event = record.event
    if
        (row.amount ~= nil) ~= Model.sendsAmount(event)
        or (event.kind > 3 and event.kind ~= Model.battleground)
        or (row.creatureDrop and not (event.kind == 2 and event.creatureDrops))
    then
        return false
    end
    local points = row.match and row.rule == 0 and 0 or Model.rule(event, row.rule)
    if not points then
        return false
    end
    local amount = row.amount or 1
    return self:commitEntry(record, {
        id = row.entry,
        actor = actor,
        target = actor,
        observed = row.at,
        at = at,
        zone = row.zone,
        rule = row.rule,
        delta = points * amount,
        amount = amount,
        source = row.creatureDrop and "D" or "N",
        reason = "",
        match = row.match,
    }, actor)
end

--- Records a result of the race by hand. `match` is the battleground it
--- belongs to, in a race that counts them.
function Service:score(record, target, rule, amount, reason, observed, zone, opponent, match)
    local at = self.platform:serverTime()
    if
        not at
        or not record
        or not self:ready()
        or record.cancelled
        or record.seal
        or not self:canRecord(record)
        or (record.departed and record.departed[target] and not record.players[target])
    then
        return "competitionDenied"
    elseif not record.players[target] then
        return "adjustNotEnrolled"
    elseif not addon.CalendarEvent.validText(reason, 1, 120) then
        return "adjustReason"
    end
    local row, me = record.event, self.core.character
    local points = Model.rule(row, rule)
    if not addon.isInteger(amount, 1, 1000) or not points then
        return "competitionInvalidScore"
    end
    local entry = {
        id = self:id(),
        actor = me,
        target = target,
        at = at,
        observed = observed,
        zone = zone,
        rule = rule,
        amount = amount,
        delta = amount * points,
        reason = reason,
        source = "M",
        opponent = opponent,
        match = row.matches and match or nil,
    }
    if not addon.isInteger(entry.observed, 1, at) or not Model.validScore(record, entry) then
        return "competitionInvalidScore"
    end
    -- What the organizer's client would drop without an answer (commitEntry).
    local player, other = record.players[target], opponent and record.players[opponent]
    if entry.observed < math.max(player.at, other and other.at or 0) then
        return "competitionBeforeEnrolment"
    end
    local duel = Model.duelKey(entry.target, entry.opponent)
    if duel and record.duels[duel] then
        return "competitionDuelRecorded"
    end
    if opponent and (not other or (row.teams > 0 and other.team == player.team)) then
        return "competitionInvalidScore"
    end
    if row.owner == me then
        return self:commitEntry(record, entry, me) and "competitionSaved" or "competitionLimit"
    end
    if count(record.pending) >= 64 then
        return "competitionLimit"
    end
    record.pending[entry.id] = { actor = me, frames = Codec.entry(row, entry, true) }
    self.nextRetry = 0
    return "competitionSubmitted"
end

-- Catches made before leaving a team race still count for the team, even
-- when they reach the organizer after the departure.
local function departedCatch(record, entry)
    local departed = record.departed and record.departed[entry.target]
    return record.event.teams > 0
        and departed ~= nil
        and departed.team ~= nil
        and (entry.source == "N" or entry.source == "D")
        and entry.observed <= departed.at
end

function Service:commitEntry(record, entry, submitter)
    if record.event.owner ~= self.core.character then
        return false
    end
    local accepted = record.index[entry.id]
    if accepted then
        if record.ledger[accepted].actor ~= submitter then
            return false
        end
    else
        local duel = Model.duelKey(entry.target, entry.opponent)
        -- A departure during the race is final: the member must not send the
        -- same results again until the race is forgotten.
        local departed = record.departed and record.departed[entry.target]
        if
            record.cancelled
            or record.seal
            -- Points out of the rules: a decision by hand (Adjustments.lua),
            -- which earlier versions send as a correction.
            or (entry.source == "C" and not self.adjustments:allows(submitter))
            or record.head >= Model.maximumLedger
            or (duel and record.duels[duel])
            or (
                departed
                and departed.at >= record.event.start
                and not record.players[entry.target]
                and not departedCatch(record, entry)
            )
        then
            if submitter ~= self.core.character then
                self.transport:enqueue({ Codec.action("R", record.event, entry.id) }, submitter)
            end
            return false
        end
        -- The organizer's clock says when a result enters the race, also one
        -- that another manager wrote before (see `rewind`): the one of a member
        -- can be ahead, and nobody takes a result seen after it was recorded.
        entry.at = self.platform:serverTime() or entry.at
        entry.observed = math.min(entry.observed, entry.at)
        local player = record.players[entry.target]
        local opponent = entry.opponent and record.players[entry.opponent]
        if
            entry.opponent
            and (
                not opponent
                or entry.observed < opponent.at
                or (record.event.teams > 0 and player and opponent.team == player.team)
            )
        then
            return false
        end
        if
            (not player and not departedCatch(record, entry))
            or (player and entry.source ~= "C" and entry.observed < player.at)
            or not Model.validScore(record, entry)
        then
            return false
        end
        entry.sequence = record.head + 1
        if not self:mergeEntry(record, entry) then
            return false
        end
        if not record.event.hidden then
            self:broadcastEntry(record, entry)
        elseif entry.target ~= self.core.character and entry.delta > 0 then
            if not self.transport.outbox:enqueue({ Codec.gain(record.event, entry) }, entry.target) then
                record.pendingGains = record.pendingGains or {}
                record.pendingGains[entry.id] = true
            end
        end
    end
    if submitter ~= self.core.character then
        self.transport:enqueue({ Codec.action("A", record.event, entry.id) }, submitter)
    end
    return true
end

-- Sends an accepted entry to the guild. A full outbox drops nothing: the
-- entry waits in `unsent` and `publishUnsent` sends it when there is room,
-- so many results at the end of a race still reach everybody.
function Service:broadcastEntry(record, entry)
    if
        #(self.transport.outbox.rows or {}) >= Service.publishRoom
        or not self.transport:enqueue(Codec.entry(record.event, entry))
    then
        record.unsent = record.unsent or {}
        record.unsent[entry.sequence] = true
    end
end

function Service:publishUnsent(record)
    local waiting = {}
    for sequence in pairs(record.unsent) do
        waiting[#waiting + 1] = sequence
    end
    table.sort(waiting)
    for index = 1, math.min(#waiting, Service.publishBatch) do
        local entry = record.ledger[waiting[index]]
        if #(self.transport.outbox.rows or {}) >= Service.publishRoom then
            return
        elseif
            entry
            and not record.cancelled
            and not self.transport:enqueue(Codec.entry(record.event, entry))
        then
            return
        end
        record.unsent[waiting[index]] = nil
    end
    if not next(record.unsent) then
        record.unsent = nil
    end
end

-- Takes a result out of this copy of the ledger. The head is then the last one
-- left: a seal with fewer results than the head is refused.
local function withdraw(record, sequence)
    local entry = record.ledger[sequence]
    local duel = Model.duelKey(entry.target, entry.opponent)
    record.ledger[sequence], record.index[entry.id] = nil, nil
    if duel then
        record.duels[duel] = nil
    end
    while record.head > 0 and not record.ledger[record.head] do
        record.head = record.head - 1
    end
    return entry
end

function Service:mergeEntry(record, entry)
    local duel = Model.duelKey(entry.target, entry.opponent)
    local taken, known = record.ledger[entry.sequence], record.index[entry.id]
    local other = duel and record.duels[duel]
    if
        known == entry.sequence
        -- Until the seal the numbers of the organizer rule: after a crash it
        -- gives them again (see `rewind`).
        or ((taken or known) and (record.seal or record.event.owner == self.core.character))
        or (other and other ~= entry.sequence and other ~= known)
        or (record.seal and (entry.sequence > record.seal.sequence or entry.at > record.seal.at))
        or not Model.validScore(record, entry, true)
    then
        return false
    end
    if known then
        withdraw(record, known)
    end
    if taken then
        self:displace(record, entry.sequence)
    end
    record.ledger[entry.sequence], record.index[entry.id] = entry, entry.sequence
    if duel then
        record.duels[duel] = entry.sequence
    end
    record.head = math.max(record.head, entry.sequence)
    if entry.actor == self.core.character then
        self:recordReceipt(record, entry.id, "A", entry.at)
    end
    local told = record.personalGains and record.personalGains[entry.target]
    -- A hidden ledger published at the seal repeats gains already whispered.
    if entry.delta > 0 and not (told and told[entry.id]) then
        self:notifyGain(record.event, entry.target, entry.id, entry.delta, entry.at)
    end
    self:storeOutcome(record)
    return true
end

--- Takes a result with its number: from the organizer, or from who sealed the
--- race. A hidden ledger is published only with the seal.
function Service:acceptResult(record, row, actor)
    local seal = record.seal
    if
        record.cancelled
        or (record.event.hidden and not seal)
        or (actor ~= row.owner and not (seal and seal.actor == actor))
    then
        return false
    end
    return self:mergeEntry(record, row)
end

-- Withdraws a result that the organizer lost. One of this character goes to
-- the organizer again, with the same identifier.
function Service:displace(record, sequence)
    local entry, me = withdraw(record, sequence), self.core.character
    if entry.actor == me and entry.source ~= "C" then
        if record.receipts then
            record.receipts[entry.id] = nil
        end
        local event = record.event
        record.pending[entry.id] = {
            actor = me,
            frames = entry.source == "M" and Codec.entry(event, entry, true) or nativeFrames(event, entry),
        }
        self.nextRetry = 0
    end
end

function Service:recordReceipt(record, id, outcome, at)
    local pending = record.pending[id]
    if not pending or pending.actor ~= self.core.character then
        return false
    end
    record.pending[id] = nil
    record.receipts = record.receipts or {}
    if count(record.receipts) >= Model.maximumLedger then
        local oldestID, oldest
        for key, receipt in pairs(record.receipts) do
            if not oldest or receipt.at < oldest.at or (receipt.at == oldest.at and key < oldestID) then
                oldestID, oldest = key, receipt
            end
        end
        record.receipts[oldestID] = nil
    end
    record.receipts[id] = { actor = pending.actor, outcome = outcome, at = at }
    return true
end

--- Takes the answer of the organizer to a result: accepted (A) or not (R).
function Service:acceptReceipt(record, row, _, at, lead)
    return self:recordReceipt(record, row.entry, lead, at)
end

function Service:submissionStatus(record)
    local pending, accepted, rejected, legacy = 0, 0, 0, 0
    local me = self.core.character
    for _, row in pairs(record.pending) do
        if row.actor == me then
            pending = pending + 1
        elseif row.actor == nil then
            legacy = legacy + 1
        end
    end
    for _, row in pairs(record.receipts or {}) do
        if row.actor == me then
            if row.outcome == "A" then
                accepted = accepted + 1
            else
                rejected = rejected + 1
            end
        end
    end
    return pending, accepted, rejected, legacy
end

-- Seconds before a result without an answer is sent again: the first tries are
-- close, then they slow down for an organizer whose addon does not answer.
local function retryDelay(tries)
    return math.min(120, 12 * 2 ^ math.max(0, (tries or 0) - 5))
end

function Service:retryPending(at)
    -- Also while many answers wait in the queue: the outbox has its own turn.
    for _, record in pairs(self:data() or {}) do
        if record.publishing then
            self:publishLedger(record)
        end
        if record.unsent then
            self:publishUnsent(record)
        end
    end
    if #self.transport.queue >= 20 then
        return
    end
    local work, me = {}, self.core.character
    local queuedGains = 0
    for _, record in pairs(self:data() or {}) do
        if record.event.owner == me and record.pendingGains then
            for id in pairs(record.pendingGains) do
                if queuedGains >= 6 then
                    break
                end
                local entry = record.ledger[record.index[id]]
                if not entry or not self.core.roster.members[entry.target] then
                    record.pendingGains[id] = nil
                elseif self.transport.outbox:enqueue({ Codec.gain(record.event, entry) }, entry.target) then
                    record.pendingGains[id] = nil
                    queuedGains = queuedGains + 1
                else
                    queuedGains = 6
                end
            end
        end
        local organizer = self.core.roster.members[record.event.owner]
        if organizer and organizer.presence ~= "memberStatusOffline" then
            for id, pending in pairs(record.pending) do
                if
                    pending.actor == me
                    and (not pending.lastTry or at - pending.lastTry >= retryDelay(pending.tries))
                then
                    work[#work + 1] = { id = id, owner = record.event.owner, pending = pending }
                end
            end
        end
    end
    table.sort(work, function(a, b)
        local left, right = a.pending.lastTry or 0, b.pending.lastTry or 0
        return left < right or (left == right and a.id < b.id)
    end)
    for index = 1, math.min(#work, 12) do
        local row = work[index]
        if self.transport:enqueue(row.pending.frames, row.owner) then
            row.pending.lastTry, row.pending.tries = at, (row.pending.tries or 0) + 1
        end
    end
end

function Service:notifyGain(event, target, entryID, points, at)
    local key = Model.key(event)
    self.core:notifyCharacters(nil, function(guid)
        return guid == target
    end, "noticeCompetitionPoints", event.title, key .. ":" .. entryID, "competitions", key, at, points)
end

function Service:receiveGain(record, row)
    if
        not record.event.hidden
        or row.at < record.event.created
        or (record.seal and row.at > record.seal.at)
        or (record.cancelled and row.at > record.cancelled.at)
    then
        return false
    end
    local me = self.core.character
    record.personalGains = record.personalGains or {}
    local gains = record.personalGains[me] or {}
    if gains[row.entry] or count(gains) >= Model.maximumLedger then
        return false
    end
    if (row.match ~= nil) ~= (record.event.matches ~= nil) then
        return false
    end
    gains[row.entry], record.personalGains[me] = row.points, gains
    if row.match then
        record.personalMatches = record.personalMatches or {}
        record.personalMatches[me] = record.personalMatches[me] or {}
        record.personalMatches[me][row.entry] = row.match
    end
    self:notifyGain(record.event, me, row.entry, row.points, row.at)
    return true
end
