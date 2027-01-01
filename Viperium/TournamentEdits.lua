local _, addon = ...
-- What a manager does with a tournament: creates, changes, closes and deletes
-- it, adds its stages and writes their scores. Every change leaves with the
-- next revision.
local Model, Codec = addon.TournamentModel, addon.TournamentWire
local Service, copy, count = addon.Tournaments, addon.copy, addon.count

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

--- Changes the title, the dates and the prizes of an open tournament. Every
--- stage stays inside the dates.
function Service:edit(record, title, first, finish, prizes)
    local at = self.core.platform:serverTime()
    if not at or not self:canEdit(record) then
        return "competitionDenied"
    end
    prizes = addon.Scaglie.normalize(prizes)
    if not addon.Scaglie.valid(prizes) then
        return "scagliePrizeInvalid"
    end
    local header = record.header
    local fields = { title = title, first = first, finish = finish, prizes = prizes }
    local candidate = copy(header)
    candidate.title, candidate.first, candidate.finish, candidate.prizes = title, first, finish, prizes
    if not Model.validHeader(candidate, at) then
        return "tournamentInvalidDates"
    end
    if
        header.title == title
        and header.first == first
        and header.finish == finish
        and addon.Scaglie.same(header.prizes, prizes)
    then
        return "tournamentSaved"
    end
    if not select(2, Model.stages(record, header.first, header.finish)) then
        return "tournamentSyncing"
    end
    for id in pairs(header.stages) do
        local stage = record.stages[id]
        if stage.start < first or stage.start >= finish then
            return "tournamentStagesOutside"
        end
    end
    return self:change(record, nil, nil, nil, fields)
end

function Service:addStage(record, title, start, source)
    if not self:canEdit(record) then
        return "competitionDenied"
    end
    local header = record.header
    if count(header.stages) >= Model.maximumStages then
        return "tournamentLimit"
    end
    -- A race already in it could be among the stages that are not here yet.
    if not select(2, Model.stages(record, header.first, header.finish)) then
        return "tournamentSyncing"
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

function Service:removeStage(record, id)
    if not self:canEdit(record) or not record.header.stages[id] then
        return "competitionDenied"
    end
    return self:change(record, nil, id)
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

--- Closes the tournament. With `early` the stages without a confirmed result
--- leave it and the others make the final standings.
function Service:close(record, early)
    local at = self.core.platform:serverTime()
    if not at or not self:canEdit(record) then
        return "competitionDenied"
    end
    -- The organizer's client does it by itself; another one does it now.
    self:settle(record)
    local stages, complete = Model.stages(record, record.header.first, record.header.finish)
    if not complete or #stages == 0 then
        return "tournamentStageNotReady"
    end
    local waiting, ready = self:unready(record, at)
    if #waiting > 0 and (not early or ready == 0) then
        return "tournamentStageNotReady"
    end
    if at < record.header.first then
        return "tournamentStageNotReady"
    end
    local dropped = {}
    for index, stage in ipairs(waiting) do
        dropped[index] = stage.id
    end
    -- With all its stages, for who missed a change of one of them.
    record.publication = record.publication or { stages = {} }
    for id in pairs(record.header.stages) do
        record.publication.stages[id] = true
    end
    self:change(record, nil, dropped, at)
    addon.AwardLog.touch(self.core)
    if addon.DebugLog then
        addon.DebugLog.event("tournament_finalized")
    end
    return "tournamentClosed"
end

--- Deletes a tournament, open or closed, for the whole guild. Its races stay.
function Service:remove(key)
    local removed, reason = self.competitions.removals:remove("T", { key })
    return removed and "tournamentRemoved" or reason or "competitionDenied"
end

-- `removed` is the id of a stage or a list of them; `fields` replaces the
-- title, the dates and the prizes.
function Service:change(record, stage, removed, closed, fields)
    local header = copy(record.header)
    header.stages, header.revision = copy(header.stages), header.revision + 1
    header.closed = closed
    removed = type(removed) == "string" and { removed } or removed or {}
    if stage then
        -- Another manager's change of this stage may be announced and not here yet: with the
        -- same revision, half the guild would keep theirs for ever.
        stage.revision = math.max(stage.revision, (header.stages[stage.id] or 0) + 1)
        header.stages[stage.id] = stage.revision
    end
    for _, id in ipairs(removed) do
        header.stages[id] = nil
    end
    if fields then
        header.title, header.first, header.finish = fields.title, fields.first, fields.finish
        header.prizes = fields.prizes
    end
    record.header = header
    if closed then
        self.competitions.adjustments:apply("T", Model.key(header))
    end
    local me = self.core.character
    record.editor = me ~= header.owner and me or nil
    local pending = record.publication or { stages = {} }
    pending.header, record.publication = true, pending
    if stage then
        record.stages[stage.id], pending.stages[stage.id] = stage, true
    end
    for _, id in ipairs(removed) do
        record.stages[id], pending.stages[id] = nil, nil
    end
    self:publish(record)
    return "tournamentSaved"
end

function Service:publish(record)
    local pending = record.publication
    if not pending or not self.competitions:ready() or not self:manages(self.core.character) then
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
