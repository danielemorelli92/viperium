local _, addon = ...
local Model, Codec = addon.TournamentModel, addon.TournamentWire
local Service = {}
Service.__index = Service
addon.Tournaments = Service

local function copy(row)
    local result = {}
    for key, value in pairs(row) do
        result[key] = value
    end
    return result
end

local function count(rows)
    local result = 0
    for _ in pairs(rows) do
        result = result + 1
    end
    return result
end

function Service.new(competitions)
    return setmetatable({ competitions = competitions, core = competitions.core }, Service)
end

function Service:data(create)
    local guild = self.core.guild
    if not guild then
        return nil
    end
    if create and not guild.tournaments then
        guild.tournaments = {}
    end
    return guild.tournaments
end

function Service:get(key)
    local row = self.competitions:ready() and (self:data() or {})[key]
    return row and self.core.roster.members[row.header.owner] and row or nil
end

function Service:list()
    local rows = {}
    if self.competitions:ready() then
        for key in pairs(self:data() or {}) do
            local record = self:get(key)
            if record then
                rows[#rows + 1] = record
            end
        end
    end
    table.sort(rows, function(a, b)
        local left, right = a.header, b.header
        return left.first > right.first or (left.first == right.first and Model.key(left) < Model.key(right))
    end)
    return rows
end

function Service:canEdit(record)
    return record
        and not record.header.closed
        and record.header.owner == self.core.character
        and self.competitions:canCreate()
end

function Service:accept(row, actor)
    local comp = self.competitions
    if not comp:ready() or actor ~= row.owner or not comp:can(actor, "createRestrictedEvent") then
        return false
    end
    if row.packet == "T" then
        local key = Model.key(row)
        local data = self:data(true)
        local record = data[key]
        if record then
            local before = record.header
            if
                before.closed
                or row.revision <= before.revision
                or row.first ~= before.first
                or row.finish ~= before.finish
                or row.title ~= before.title
                or not addon.Scaglie.same(row.prizes, before.prizes)
                or row.placement ~= before.placement
            then
                return false
            end
            for id, revision in pairs(row.stages) do
                if before.stages[id] and revision < before.stages[id] then
                    return false
                end
            end
            for id in pairs(before.stages) do
                if not row.stages[id] then
                    record.stages[id] = nil
                end
            end
            record.header = row
        elseif count(data) < Model.maximumTournaments then
            data[key] = { header = row, stages = {} }
        else
            return false
        end
        if row.closed then
            addon.Scaglie.notify(self.core)
        end
        return true
    end

    local record = self:get(row.owner .. ":" .. row.tournament)
    if
        not record
        or record.header.stages[row.id] ~= row.revision
        or (record.stages[row.id] and record.stages[row.id].revision >= row.revision)
        or row.start < record.header.first
        or row.start >= record.header.finish
        or (
            record.header.closed
            and ((not row.confirmed and not row.void) or row.start > record.header.closed)
        )
    then
        return false
    end
    for id, stage in pairs(record.stages) do
        if id ~= row.id and row.source and stage.source == row.source and record.header.stages[id] then
            return false
        end
    end
    local before = record.stages[row.id]
    record.stages[row.id] = row
    self:moved(record, before, row)
    if record.header.closed then
        addon.Scaglie.notify(self.core)
    end
    return true
end

-- The live competition a stage links, while its scores are not confirmed.
function Service:linked(stage)
    return stage.source and not stage.confirmed and self.competitions:get(stage.source) or nil
end

-- The stage as shown: an unconfirmed linked stage follows the competition
-- revision this client holds, which may be newer than the stage record.
function Service:view(record, stage)
    local live = self:linked(stage)
    if not live then
        return stage
    end
    local derived = Model.derive(record.header, stage, live.event, live.cancelled ~= nil)
    if Model.sameDerived(stage, derived) then
        return stage
    end
    local row = copy(stage)
    row.start, row.title, row.void = derived.start, derived.title, derived.void
    row.hidden = derived.hidden or nil
    return row
end

function Service:stages(record, first, finish)
    return Model.stages(record, first, finish, function(stage)
        return self:view(record, stage)
    end)
end

-- Whether this character takes part in the tournament: points in a stage or
-- an enrolment in one of its linked competitions.
function Service:participates(record)
    local me = self.core.character
    for id in pairs(record.header.stages) do
        local stage = record.stages[id]
        if stage then
            local live = stage.source and self.competitions:get(stage.source)
            if (live and live.players[me]) or (self:points(stage)[me] or 0) ~= 0 then
                return true
            end
        end
    end
    return false
end

-- Tells a participant that a stage moved. Members enrolled in the linked
-- competition already receive the competition's own change notice.
function Service:moved(record, before, after)
    if not before or before.start == after.start or after.void then
        return
    end
    local live = after.source and self.competitions:get(after.source)
    if (live and live.players[self.core.character]) or not self:participates(record) then
        return
    end
    local key = Model.key(record.header)
    self.core:notify(
        "noticeTournamentStageMoved",
        false,
        after.title,
        key .. ":" .. after.id .. ":" .. after.revision,
        "tournaments",
        key
    )
end

--- `prizes` optionally holds the Scaglie of the first three places; they are
--- fixed with the title and the dates.
function Service:create(title, first, finish, prizes)
    local comp, at = self.competitions, self.core.platform:serverTime()
    if not at or not comp:canCreate() then
        return "competitionDenied"
    end
    local header = {
        packet = "T",
        owner = self.core.character,
        id = comp:id(),
        revision = 1,
        title = title,
        first = first,
        finish = finish,
        stages = {},
        prizes = addon.Scaglie.normalize(prizes),
        placement = true,
    }
    if not addon.Scaglie.valid(header.prizes) then
        return "scagliePrizeInvalid"
    end
    if not Model.validHeader(header, at) then
        return "tournamentInvalidDates"
    end
    if not self:accept(header, header.owner) then
        return "tournamentLimit"
    end
    local key = Model.key(header)
    self:data()[key].publication = { header = true, stages = {} }
    self:publish(self:data()[key])
    if addon.DebugLog then
        addon.DebugLog.event("tournament_saved")
    end
    return "tournamentSaved", key
end

function Service:publish(record)
    local pending = record.publication
    if not pending or not self.competitions:canCreate() or record.header.owner ~= self.core.character then
        return
    end
    local transport = self.competitions.transport
    local key = Model.key(record.header)
    if pending.header then
        if not transport:enqueue(Codec.header(record.header), nil, "T:" .. key) then
            return
        end
        pending.header = nil
    end
    for id in pairs(pending.stages) do
        if not transport:enqueue(Codec.stage(record.stages[id]), nil, "U:" .. key .. ":" .. id) then
            return
        end
        pending.stages[id] = nil
    end
    record.publication = nil
end

function Service:change(record, stage, removed, closed)
    local header = copy(record.header)
    header.stages, header.revision = copy(header.stages), header.revision + 1
    header.closed = closed
    if stage then
        header.stages[stage.id] = stage.revision
    elseif removed then
        header.stages[removed] = nil
    end
    record.header = header
    local pending = record.publication or { stages = {} }
    pending.header, record.publication = true, pending
    if stage then
        record.stages[stage.id], pending.stages[stage.id] = stage, true
    elseif removed then
        record.stages[removed], pending.stages[removed] = nil, nil
    end
    self:publish(record)
    return "tournamentSaved"
end

-- Sealed totals of a competition. Every sealed outcome is public, a hidden
-- competition's included (owner, 2026-12-22); outcomes kept hidden by
-- earlier versions give nothing.
function Service:sourceScores(key)
    local archive = self.core.guild.competitionResults
    local row = archive and archive[key]
    if row and row.hidden == false and row.tournamentScores then
        return row.tournamentScores, row.tournamentPlaces
    end
end

function Service:sources(tournament)
    local header, rows, used = tournament.header, {}, {}
    for _, stage in pairs(tournament.stages) do
        if stage.source then
            used[stage.source] = true
        end
    end
    for _, entry in ipairs(self.competitions:list(header.first, header.finish)) do
        local event = entry.record.event
        -- A hidden competition becomes a candidate once its seal makes it
        -- public, through its archived outcome below.
        if not event.hidden and not entry.record.cancelled and not used[entry.key] then
            rows[#rows + 1] = { key = entry.key, start = event.start, title = event.title, kind = event.kind }
            used[entry.key] = true
        end
    end
    for key, row in pairs(self.core.guild.competitionResults or {}) do
        if
            row.hidden == false
            and row.tournamentScores
            and not used[key]
            and row.start >= header.first
            and row.start < header.finish
        then
            rows[#rows + 1] = { key = key, start = row.start, title = row.title, kind = row.competitionKind }
        end
    end
    table.sort(rows, function(a, b)
        return a.start < b.start or (a.start == b.start and a.key < b.key)
    end)
    return rows
end

function Service:addStage(record, title, start, source)
    if not self:canEdit(record) then
        return "competitionDenied"
    end
    local header = record.header
    if count(header.stages) >= Model.maximumStages then
        return "tournamentLimit"
    end
    if source then
        local candidate
        for _, row in ipairs(self:sources(record)) do
            if row.key == source then
                candidate = row
                break
            end
        end
        if not candidate then
            return "tournamentInvalidStage"
        end
        title, start = candidate.title, candidate.start
    end
    local scores, places
    if source then
        scores, places = self:sourceScores(source)
    end
    local stage = {
        packet = "U",
        owner = header.owner,
        id = self.competitions:id(),
        tournament = header.id,
        revision = 1,
        title = title,
        start = start,
        source = source,
        confirmed = scores ~= nil,
        scores = scores or {},
        places = places,
    }
    if not Model.validStage(stage) or start < header.first or start >= header.finish then
        return "tournamentInvalidStage"
    end
    return self:change(record, stage), stage.id
end

function Service:setScores(record, id, scores)
    local stage = record and record.stages[id]
    if not self:canEdit(record) or not stage or stage.source or stage.confirmed then
        return "competitionDenied"
    end
    stage = copy(stage)
    stage.scores, stage.revision = copy(stage.scores), stage.revision + 1
    local changed = false
    for guid, points in pairs(scores) do
        if
            not self.core.roster.members[guid]
            or (points ~= false and not addon.isInteger(points, -Model.maximumPoints, Model.maximumPoints))
        then
            return "tournamentInvalidScore"
        end
        points = points ~= false and points or nil
        changed = changed or stage.scores[guid] ~= points
        stage.scores[guid] = points
    end
    if not changed then
        return "tournamentSaved"
    end
    if not Model.validStage(stage) then
        return "tournamentLimit"
    end
    return self:change(record, stage)
end

function Service:confirm(record, id)
    local stage = record and record.stages[id]
    local at = self.core.platform:serverTime()
    if not at or not self:canEdit(record) or not stage or stage.source then
        return "competitionDenied"
    end
    if not stage.confirmed and (at < stage.start or not next(stage.scores)) then
        return "tournamentStageNotReady"
    end
    stage = copy(stage)
    stage.confirmed, stage.revision = not stage.confirmed, stage.revision + 1
    return self:change(record, stage)
end

--- Makes a stage count double, or normally again, while the tournament is
--- open.
function Service:setDouble(record, id, double)
    local stage = record and record.stages[id]
    if not self:canEdit(record) or not stage or not record.header.placement then
        return "competitionDenied"
    end
    if (stage.double == true) == (double == true) then
        return "tournamentSaved"
    end
    stage = copy(stage)
    stage.double, stage.revision = double and true or nil, stage.revision + 1
    return self:change(record, stage)
end

function Service:removeStage(record, id)
    if not self:canEdit(record) or not record.header.stages[id] then
        return "competitionDenied"
    end
    return self:change(record, nil, id)
end

function Service:close(record)
    local at = self.core.platform:serverTime()
    if not at or not self:canEdit(record) then
        return "competitionDenied"
    end
    local stages, complete = Model.stages(record, record.header.first, record.header.finish)
    if not complete or #stages == 0 then
        return "tournamentStageNotReady"
    end
    for _, stage in ipairs(stages) do
        if not stage.void and (not stage.confirmed or stage.start > at) then
            return "tournamentStageNotReady"
        end
    end
    self:change(record, nil, nil, at)
    if addon.DebugLog then
        addon.DebugLog.event("tournament_finalized")
    end
    return "tournamentClosed"
end

--- Tournament points of a stage and, in a tournament by placement, the places
--- by member. A live competition gives its current places.
function Service:awarded(record, stage)
    local places
    if stage.confirmed or not stage.source then
        places = stage.places
    else
        local live = self.competitions:get(stage.source)
        if live and not live.event.hidden then
            places = Model.teamPlaces(live)
        else
            places = select(2, self:sourceScores(stage.source))
        end
    end
    return Model.award(record.header, stage, self:points(stage), places)
end

-- Competition points of a stage. They are recomputed from the linked competition's current state: a
-- cancelled or outside stage scores nothing, a hidden competition shows only
-- its final totals, public from the seal.
function Service:points(stage)
    if stage.confirmed or not stage.source then
        return stage.scores
    end
    local record = self.competitions:get(stage.source)
    if stage.void or (record and record.cancelled) then
        return {}
    end
    if record and not record.event.hidden then
        return Model.scoreTotals(record)
    end
    return self:sourceScores(stage.source) or {}
end

-- Confirms a linked stage with the sealed totals. The sealed start is final,
-- so the stage takes it unless it lies outside the tournament.
function Service:confirmLinked(record, stage, scores, start, places)
    local header, updated = record.header, copy(stage)
    if start and (start < header.first or start >= header.finish) then
        if stage.void == "outside" then
            return
        end
        updated.void, updated.scores = "outside", {}
    else
        updated.start, updated.void = start or stage.start, nil
        updated.scores, updated.places, updated.confirmed = scores, places, true
    end
    updated.revision = stage.revision + 1
    self:change(record, updated)
    self:moved(record, stage, updated)
end

-- The tournament organizer's client republishes a linked stage when the
-- competition's date, title, visibility or state changes.
function Service:follow(record, stage)
    local live = self.competitions:get(stage.source)
    if not live then
        return stage
    end
    local derived = Model.derive(record.header, stage, live.event, live.cancelled ~= nil)
    if Model.sameDerived(stage, derived) then
        return stage
    end
    local updated = copy(stage)
    updated.start, updated.title, updated.void = derived.start, derived.title, derived.void
    updated.hidden, updated.revision = derived.hidden or nil, stage.revision + 1
    self:change(record, updated)
    self:moved(record, stage, updated)
    return updated
end

-- A tournament organizer who has no sealed totals for an ended linked stage
-- (offline at the seal, or the ledger did not arrive) asks the competition
-- organizer for them (`I`). The answer carries the public final totals.
function Service:requestSource(stage, at)
    if stage.start > at or (self.nextSourceRequest or 0) > at then
        return
    end
    local sourceOwner = Model.source(stage.source)
    local owner = self.core.roster.members[sourceOwner]
    if sourceOwner == self.core.character or not owner or owner.presence == "memberStatusOffline" then
        return
    end
    local live = self.competitions:get(stage.source)
    if live and (live.cancelled or addon.CompetitionModel.finish(live.event) > at) then
        return
    end
    self.sourceRequests = self.sourceRequests or {}
    if
        at >= (self.sourceRequests[stage.source] or 0)
        and self.competitions.transport:enqueue({ "I|" .. stage.source }, sourceOwner)
    then
        self.sourceRequests[stage.source], self.nextSourceRequest = at + 120, at + 12
    end
end

function Service:acceptSource(row, actor)
    local source = Model.key(row)
    if
        actor ~= row.owner
        or not self.competitions:canCreate()
        or not self.sourceRequests
        or not self.sourceRequests[source]
    then
        return false
    end
    local accepted = false
    for _, record in pairs(self:data() or {}) do
        if self:canEdit(record) then
            for _, stage in pairs(record.stages) do
                if stage.source == source and not stage.confirmed and stage.void ~= "cancelled" then
                    self:confirmLinked(record, stage, row.scores, row.start, row.places)
                    accepted = true
                end
            end
        end
    end
    return accepted
end

function Service:recoverSource(row, actor, now)
    if row.owner ~= self.core.character or #self.competitions.transport.queue >= 24 then
        return
    end
    self.sourceReplies = self.sourceReplies or {}
    if now < (self.sourceReplies[actor] or 0) then
        return
    end
    local source = Model.key(row)
    if self:sourceScores(source) then
        self.competitions.transport:enqueue(Codec.archive(self.core.guild.competitionResults[source]), actor)
        self.sourceReplies[actor] = now + 8
    end
end

function Service:maintain(at)
    local me = self.core.character
    if not self.competitions:canCreate() then
        return
    end
    for _, record in pairs(self:data() or {}) do
        if record.header.owner == me then
            if not record.header.closed then
                local linked = {}
                for _, stage in pairs(record.stages) do
                    if stage.source and not stage.confirmed then
                        linked[#linked + 1] = stage
                    end
                end
                for _, stage in ipairs(linked) do
                    stage = self:follow(record, stage)
                    if stage.void ~= "cancelled" then
                        local scores, places = self:sourceScores(stage.source)
                        local archive = scores and self.core.guild.competitionResults[stage.source]
                        if scores then
                            self:confirmLinked(record, stage, scores, archive.start, places)
                        else
                            self:requestSource(stage, at)
                        end
                    end
                end
            end
            self:publish(record)
        end
    end
end

function Service:discover(now)
    if not now then
        return false
    end
    if now < (self.nextDiscover or 0) then
        return true
    end
    if self.competitions.transport:enqueue({ "K" }, nil, false) then
        self.nextDiscover = now + 45
        return true
    end
end

function Service:request(record, now)
    local header = record.header
    local key, me = Model.key(header), self.core.character
    self.requests = self.requests or {}
    local owner = self.core.roster.members[header.owner]
    if
        now
        and header.owner ~= me
        and owner
        and owner.presence ~= "memberStatusOffline"
        and now >= (self.requests[key] or 0)
        and self.competitions.transport:enqueue({ "K|" .. key }, header.owner)
    then
        self.requests[key] = now + 30
    end
end

function Service:recover(row, recipient, now, channel)
    local me, transport = self.core.character, self.competitions.transport
    if
        not self.competitions:canCreate()
        or (row and (channel ~= "WHISPER" or row.owner ~= me))
        or (not row and channel ~= "GUILD")
    then
        return
    end
    local record = row and self:get(Model.key(row))
    self.replies = self.replies or {}
    if (row and not record) or now < (self.replies[recipient] or 0) or #transport.queue >= 24 then
        return
    end
    self.replies[recipient] = now + 8
    if record then
        transport:enqueue(Codec.header(record.header), recipient)
        for id, revision in pairs(record.header.stages) do
            local stage = record.stages[id]
            if stage and stage.revision == revision then
                transport:enqueue(Codec.stage(stage), recipient)
            end
        end
    else
        for _, item in ipairs(self:list()) do
            if item.header.owner == me then
                transport:enqueue(Codec.header(item.header), recipient)
            end
        end
    end
end
