local _, addon = ...
-- The closing of a race: the seal, the outcome that every client makes from
-- it, the standings, and the results of a hidden race, told only then.
local Model, Codec = addon.CompetitionModel, addon.CompetitionWire
local Service, count = addon.Competitions, addon.count

function Service:finalize(record, winner, reason)
    local at = self.platform:serverTime()
    if
        not at
        or not record
        or not self:ready()
        or record.cancelled
        or record.seal
        or at < Model.finish(record.event)
        or not next(record.players)
    then
        return "competitionDenied"
    end
    if not Model.settled(record, at) then
        return "competitionReconciling"
    end
    if not self:canSeal(record, self.core.character, at) then
        return "competitionDenied"
    end
    self:flushCatches(record, at, true)
    -- Another member seals only a ledger it holds without gaps, so every
    -- client can rebuild the same outcome from it.
    if record.event.owner ~= self.core.character and count(record.ledger) ~= record.head then
        return "competitionLedgerIncomplete"
    end
    local row = record.event
    if
        not Model.winners(record, winner) or not addon.CalendarEvent.validText(reason, winner and 1 or 0, 120)
    then
        return "competitionInvalidTie"
    end
    local seal = {
        packet = "F",
        owner = row.owner,
        id = row.id,
        sequence = record.head,
        players = count(record.players),
        winner = winner,
        reason = reason,
        at = at,
        roster = Model.rosterDigest(record.players),
    }
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    if self:acceptSnapshot(seal, self.core.character, at, "GUILD") then
        self.transport:enqueue(Codec.final(row, seal))
        for sequence = (record.short or seal.sequence) + 1, seal.sequence do
            record.unsent = record.unsent or {}
            record.unsent[sequence] = true
        end
        record.short = nil
        if row.hidden and seal.sequence > 0 then
            record.publishing = 1
            self:publishLedger(record)
        end
        if addon.DebugLog then
            addon.DebugLog.event("competition_finalized")
        end
        return "competitionFinalized"
    end
    return "competitionDenied"
end

-- An edit made on a race that was already closed, or that made it last past its closing:
-- who closed it had not heard of it, and neither had the others. Nobody who knows of the
-- closing takes it (see `revise`), and it must not refuse the seal. The race as the
-- organizer has it is asked for.
local function editUnheard(self, record, row, actor)
    local event = record.event
    return actor ~= self.core.character
        and event.edited ~= nil
        and Model.unheard(event, row.at)
        and row.at >= event.created
        and (actor == event.owner or self:managesRaces(actor))
end

-- The organizer's own race as it was at the closing.
local function takeBack(self, record, at)
    for _, event in ipairs(record.event.owner == self.core.character and record.before or {}) do
        if not Model.unheard(event, at) then
            record.event = event
            return true
        end
    end
    return false
end

local function earlier(row, actor, seal)
    return row.at < seal.at or (row.at == seal.at and actor < seal.actor)
end

-- A seal for a race already sealed here. The same one comes with the roster
-- again: a row that arrived late must not keep the place of a right one. One
-- with more results takes the place of one with fewer, because only the
-- organizer adds results: who closed first had not received them all. Of two
-- with the same results the first one made stays, for everybody: who closed
-- again had not heard of it, and could break a tie in another way.
function Service:sealedBefore(record, row, actor)
    local seal, key, guild = record.seal, Model.key(record.event), self.core.guild
    if not seal or record.cancelled then
        return false
    end
    if seal.actor == actor and seal.at == row.at and seal.roster == row.roster then
        if not (guild.competitionResults or {})[key] then
            record.sealedPlayers = {}
        end
        return true
    end
    local same = row.sequence == seal.sequence
    if
        (row.sequence > seal.sequence or (same and earlier(row, actor, seal)))
        and (
            editUnheard(self, record, row, actor)
            or (row.at >= Model.finish(record.event) and self:canSeal(record, actor, row.at))
        )
    then
        self:reopen(record)
        -- The same results: nothing new to tell.
        record.told = same or nil
    end
    return false
end

-- Takes back a seal and the outcome made from it: other results follow.
function Service:reopen(record)
    local key, guild = Model.key(record.event), self.core.guild
    for _, field in ipairs({ "competitionResults", "pointLedger" }) do
        if guild[field] then
            guild[field][key] = nil
        end
    end
    guild.pointTotals, self.history = nil, nil
    record.seal, record.sealedPlayers, record.publishing = nil, nil, nil
end

-- Somebody closed the race of this organizer without its last results. Who
-- took that seal refuses them: they go again after the organizer's own.
function Service:closedShort(record, row, actor)
    if
        row.owner == self.core.character
        and actor ~= row.owner
        and not record.seal
        and not record.cancelled
        and row.sequence < record.head
        and self:canSeal(record, actor, row.at)
    then
        record.short = math.min(record.short or row.sequence, row.sequence)
        return true
    end
end

--- Takes the seal of the race, which makes its outcome.
function Service:acceptSeal(record, row, actor)
    if self:sealedBefore(record, row, actor) then
        return true
    end
    local late = editUnheard(self, record, row, actor)
    if
        self:closedShort(record, row, actor)
        or record.seal
        or record.cancelled
        or (row.at < Model.finish(record.event) and not late)
        or (row.sequence < record.head and actor ~= row.owner)
        or not (late or self:canSeal(record, actor, row.at))
    then
        return false
    end
    if late and not takeBack(self, record, row.at) then
        record.lost = true
        self:askUnknown(Model.key(record.event))
    end
    if row.sequence < record.head then
        -- The organizer lost some results in a crash and this client did
        -- not hear it: no number here is sure, and all is asked again.
        for sequence = record.head, 1, -1 do
            if record.ledger[sequence] then
                self:displace(record, sequence)
            end
        end
    end
    -- Cancellation is final: a seal never revives a cancelled competition.
    row.actor = actor
    record.seal, record.sealedPlayers, record.before = row, {}, nil
    self.adjustments:apply("C", Model.key(row))
    self:storeOutcome(record)
    return true
end

function Service:storeOutcome(record)
    local seal = record.seal
    if
        not seal
        or record.cancelled
        or not self:canSeeScores(record)
        or count(record.players) ~= seal.players
        or count(record.ledger) ~= seal.sequence
        or Model.rosterDigest(record.players) ~= seal.roster
    then
        return nil
    end
    -- Points decided just before the closing can arrive after it, and leave no
    -- tie to break.
    local winners = Model.winners(record, seal.winner) or (record.adjusted and Model.winners(record))
    if not winners then
        return nil
    end
    local key = Model.key(record.event)
    local guild = self.core.guild
    guild.competitionResults = guild.competitionResults or {}
    local result = guild.competitionResults[key]
    if not result then
        local participants, attended = {}, {}
        for _, entry in pairs(record.ledger) do
            if entry.source == "N" or entry.source == "D" or entry.source == "M" then
                attended[entry.target] = true
                if entry.opponent then
                    attended[entry.opponent] = true
                end
            end
        end
        for guid, player in pairs(record.players) do
            local subject = record.event.teams > 0 and player.team or guid
            participants[guid] =
                { won = winners[subject] == true, team = player.team, attended = attended[guid] == true }
        end
        result = { id = key, kind = "competition", at = seal.at, participants = participants }
        guild.competitionResults[key] = result
        if not record.told then
            self.core:notify("noticeCompetitionResult", false, record.event.title, key, "competitions")
        end
        record.told = nil
    end
    if result.owner == nil then
        local row = record.event
        result.owner, result.title, result.competitionKind = row.owner, row.title, row.kind
        -- Every new outcome is public: a hidden competition's standings
        -- become public at the seal (owner, 2026-12-22). `hidden == true`
        -- marks only organizer-only outcomes kept from earlier versions.
        result.teams, result.hidden = row.teams, false
        self.history = nil
    end
    -- How the battlegrounds make the score, for the points of the guild.
    result.matches, result.scoring = record.event.matches, record.event.scoring
    -- Scaglie: the prizes and the prize standings from the sealed roster and
    -- ledger. The places themselves come from the ledger, which breaks ties
    -- with the Scaglie held before the race.
    if result.prizes == nil and record.event.prizes then
        result.prizes = record.event.prizes
        result.standings = addon.Scaglie.competitionStandings(record)
        addon.Scaglie.notify(self.core)
    end
    if result.hidden == false and not result.tournamentScores then
        result.start = record.event.start
        result.tournamentScores = addon.TournamentModel.scoreTotals(record)
        result.tournamentPlaces = addon.TournamentModel.teamPlaces(record)
    end
    addon.Finalizations.competition(self.core, result)
    for _, entry in pairs(record.ledger) do
        if entry.source == "C" then
            addon.Finalizations.correction(self.core, result, entry)
        end
    end
    addon.AwardLog.touch(self.core)
    local ok, persisted = pcall(self.persistPointEvidence, self, record)
    if not ok then
        return result, false
    end
    return result, persisted
end

--- The outcome again, with points decided before the closing that arrived
--- after it.
function Service:restoreOutcome(record)
    local result = (self.core.guild.competitionResults or {})[Model.key(record.event)]
    if not result then
        self:storeOutcome(record)
        return
    end
    if result.hidden ~= false or type(result.participants) ~= "table" then
        return
    end
    local winners = Model.winners(record, record.seal.winner) or Model.winners(record) or {}
    for guid, row in pairs(result.participants) do
        row.won = winners[record.event.teams > 0 and row.team or guid] == true
    end
    result.prizes, result.standings = nil, nil
    result.tournamentScores, result.tournamentPlaces = nil, nil
    self:storeOutcome(record)
end

function Service:voidOutcome(record)
    local key = Model.key(record.event)
    local results = self.core.guild.competitionResults
    local result = results and results[key]
    record.seal, record.sealedPlayers = nil, nil
    if result then
        results[key] = nil
        self.history = nil
        addon.Finalizations.competitionVoided(self.core, result, record.cancelled)
        addon.AwardLog.touch(self.core)
    end
end

--- The standings as shown: the places of the race, with the points given or
--- taken after the closing in the totals.
function Service.standings(_, record, individual)
    local board, later = Model.board(record, individual), record.adjustedLater
    if later then
        local teamMode = record.event.teams > 0 and not individual
        for _, row in ipairs(board) do
            for guid, points in pairs(later) do
                local player = record.players[guid]
                if row.key == guid or (teamMode and player and player.team == row.key) then
                    row.total = row.total + points
                end
            end
        end
    end
    return board
end

-- After sealing a hidden competition the organizer broadcasts its ledger,
-- the same entries a public competition sends during the race, a few at a
-- time so the durable outbox keeps room for other records. `publishing` is
-- the next sequence to send and survives a reload.
Service.publishBatch, Service.publishRoom = 24, 64

function Service:publishLedger(record)
    local seal, sequence = record.seal, record.publishing
    if not sequence or not seal or record.cancelled or record.event.owner ~= self.core.character then
        record.publishing = nil
        return
    end
    local outbox, sent = self.transport.outbox, 0
    -- Nobody takes these results before the seal, which goes again after a
    -- while when it does not leave.
    local final = Codec.final(record.event, seal)[1]
    for _, row in ipairs(outbox.rows or {}) do
        if row.packets[1] == final then
            self.nextRetry = (self.platform:time() or 0) + 1
            return
        end
    end
    while sequence <= seal.sequence and sent < Service.publishBatch do
        local entry = record.ledger[sequence]
        if entry then
            if
                #(outbox.rows or {}) >= Service.publishRoom
                or not self.transport:enqueue(Codec.entry(record.event, entry))
            then
                break
            end
            sent = sent + 1
        end
        sequence = sequence + 1
    end
    record.publishing = sequence <= seal.sequence and sequence or nil
end
