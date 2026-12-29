local _, addon = ...
local Model, Codec = addon.TournamentModel, addon.TournamentWire
local Service = {}
Service.__index = Service
addon.Tournaments = Service

local copy = addon.copy

local count = addon.count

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

-- Whether `actor` may publish any tournament: who may create one, or the
-- addon administrator (owner, 2026-12-24).
function Service:manages(actor)
    local comp = self.competitions
    return comp:managesRaces(actor)
end

function Service:canEdit(record, preview)
    local comp, me = self.competitions, self.core.character
    if not record or record.header.closed or not comp:ready() or not self:manages(me) then
        return false
    end
    return not preview or record.header.owner == me or self.core.policy:displayManagesRaces()
end

-- Two people may change a tournament at the same time, so every client needs
-- the same order: a closed tournament wins over an open one, then the higher
-- revision, then a fixed order of the contents.
local function supersedes(row, before)
    if (row.closed ~= nil) ~= (before.closed ~= nil) then
        return row.closed ~= nil
    end
    if row.revision ~= before.revision then
        return row.revision > before.revision
    end
    return Codec.headerBody(row) > Codec.headerBody(before)
end

-- A header from whoever wrote the copied one replaces what a third member
-- handed over.
function Service.unwrap(record, actor)
    local base = record.base
    if (not record.copied and not base) or (actor ~= record.header.owner and actor ~= record.editor) then
        return
    end
    record.header, record.stages = base and base.header or nil, base and base.stages or {}
    record.editor = base and base.editor or nil
    record.copied, record.base, record.publication = nil, nil, nil
end

--- Forgets the copies of the tournaments of `actor`, who did not confirm them.
function Service:forgetCopies(actor)
    local data = self:data() or {}
    for key, record in pairs(data) do
        if (record.copied or record.base) and (record.editor or record.header.owner) == actor then
            Service.unwrap(record, actor)
            if not record.header then
                data[key] = nil
            end
        end
    end
end

-- Two people can change a stage at the same time, and a member can miss one of
-- the two: a closed tournament has the stages of who closed it. They follow
-- the closing; who does not get them asks later (`maintain`).
function Service:verify(record)
    local waiting = {}
    for id in pairs(record.header.stages) do
        waiting[id] = true
    end
    record.verify = next(waiting) and waiting or nil
    self.asked = self.asked or {}
    self.asked[Model.key(record.header)] = (self.core.platform:time() or 0) + 30
end

-- Whether a stage comes from who gave the closing, and is then the right one.
function Service.verified(record, id, actor)
    if not record.verify or actor ~= (record.editor or record.header.owner) then
        return false
    end
    record.verify[id] = nil
    if not next(record.verify) then
        record.verify = nil
    end
    return true
end

--- Takes a tournament (T) or one of its stages (U) from who may manage them.
--- `copied` when a third member hands it over for its organizer.
function Service:accept(row, actor, copied)
    if not self.competitions:ready() or not self:manages(actor) then
        return false
    elseif row.packet == "T" then
        return self:acceptHeader(row, actor, copied)
    end
    return self:acceptStage(row, actor, copied)
end

function Service:acceptHeader(row, actor, copied)
    local comp = self.competitions
    local key = Model.key(row)
    local data = self:data(true)
    local record = data[key]
    if copied and row.closed then
        return false
    elseif copied and record and not record.copied and not record.base then
        if supersedes(row, record.header) then
            record.base = { header = record.header, stages = copy(record.stages), editor = record.editor }
        end
    elseif record and actor == self.core.character then
        -- This client now answers for the whole tournament.
        record.copied, record.base = nil, nil
    elseif record and not copied then
        Service.unwrap(record, actor)
        if not record.header then
            record.header = row
            record.editor = actor ~= row.owner and actor or nil
            comp.adjustments:apply("T", key)
            return true
        end
    end
    if record then
        local before = record.header
        if row.placement ~= before.placement or not supersedes(row, before) then
            return false
        end
        for id in pairs(before.stages) do
            if not row.stages[id] then
                record.stages[id] = nil
            end
        end
        record.header = row
        -- What this client was about to send belongs to the old header.
        record.publication = nil
        self:changed(record, before, actor)
    elseif count(data) < Model.maximumTournaments then
        record = { header = row, stages = {}, copied = copied or nil }
        data[key] = record
    else
        return false
    end
    -- Who has the change besides the organizer, who may be offline.
    record.editor = actor ~= row.owner and actor or nil
    comp.adjustments:apply("T", key)
    if row.closed then
        if actor ~= self.core.character then
            self:verify(record)
        end
        addon.Scaglie.notify(self.core)
        addon.AwardLog.touch(self.core)
    end
    return true
end

function Service:acceptStage(row, actor, copied)
    local record = self:get(row.owner .. ":" .. row.tournament)
    if copied and not (record and (record.copied or record.base)) then
        return false
    end
    if
        not record
        or record.header.stages[row.id] ~= row.revision
        or row.start < record.header.first
        or row.start >= record.header.finish
        or (
            record.header.closed
            and ((not row.confirmed and not row.void) or row.start > record.header.closed)
        )
    then
        return false
    end
    local own, verified = record.stages[row.id], Service.verified(record, row.id, actor)
    if own and own.revision == row.revision then
        local mine, theirs = Codec.stageBody(own), Codec.stageBody(row)
        if mine == theirs or (not verified and (record.header.closed or mine > theirs)) then
            return false
        end
    end
    for id, stage in pairs(record.stages) do
        if id ~= row.id and row.source and stage.source == row.source and record.header.stages[id] then
            return false
        end
    end
    record.stages[row.id] = row
    self:moved(record, own, row)
    if record.header.closed then
        addon.Scaglie.notify(self.core)
        addon.AwardLog.touch(self.core)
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
    local rows, complete = Model.stages(record, first, finish, function(stage)
        return self:view(record, stage)
    end)
    if not record.header.closed then
        -- The stage of a deleted race goes at once, before the header follows.
        for index = #rows, 1, -1 do
            if self:orphan(rows[index]) then
                table.remove(rows, index)
            end
        end
    end
    return rows, complete
end

--- The standings of the whole tournament. `display` adds the points given or
--- taken after it was closed, which move neither places nor prizes.
function Service:standings(record, stages, display)
    local header, adjusted = record.header, record.adjusted
    local rows, byMember = Model.board(
        stages or (self:stages(record, header.first, header.finish)),
        function(stage)
            return (self:awarded(record, stage))
        end,
        adjusted
    )
    for guid, points in pairs(display ~= false and adjusted and adjusted.later or {}) do
        local row = byMember[guid]
        if not row then
            row = { guid = guid, total = 0, stages = {}, rank = #rows + 1 }
            byMember[guid], rows[#rows + 1] = row, row
        end
        row.total, row.adjusted = row.total + points, (row.adjusted or 0) + points
    end
    return rows, byMember
end

--- The races of an open tournament that are not closed yet, by their key.
function Service:openRaces(record)
    local races = {}
    for id in pairs(record.header.stages) do
        local stage = record.stages[id]
        local live = stage and not stage.void and self:linked(stage)
        if live and not live.cancelled and not live.seal then
            races[stage.source] = live
        end
    end
    return races
end

--- Whether a member has an enrolment or a result in one of the stages.
function Service:enlists(record, guid)
    for id in pairs(record.header.stages) do
        local stage = record.stages[id]
        local live = stage and self:linked(stage)
        if stage and ((live and live.players[guid]) or self:points(stage)[guid]) then
            return true
        end
    end
    return false
end

-- Whether the race of a linked stage was deleted from the guild.
function Service:orphan(stage)
    return stage.source ~= nil and self.competitions.removals:has("C", stage.source)
end

-- Whether a tournament still open has this race among its stages.
function Service:links(source)
    for _, record in pairs(self:data() or {}) do
        for id in pairs(record.header.closed and {} or record.header.stages) do
            if record.stages[id] and record.stages[id].source == source then
                return true
            end
        end
    end
    return false
end

-- Tells a participant that the dates, the title or the prizes changed.
function Service:changed(record, before, actor)
    local header = record.header
    if
        header.closed
        or (
            header.first == before.first
            and header.finish == before.finish
            and header.title == before.title
            and addon.Scaglie.same(header.prizes, before.prizes)
        )
    then
        return
    end
    local key = Model.key(header)
    self.core:notifyCharacters(actor, function(guid)
        return self:participates(record, guid)
    end, "noticeTournamentChanged", header.title, key .. ":" .. header.revision, "tournaments", key)
end

-- Whether a character takes part in the tournament: points in a stage or an
-- enrolment in one of its linked competitions.
function Service:participates(record, guid)
    for id in pairs(record.header.stages) do
        local stage = record.stages[id]
        if stage then
            local live = stage.source and self.competitions:get(stage.source)
            if (live and live.players[guid]) or (self:points(stage)[guid] or 0) ~= 0 then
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
    local key = Model.key(record.header)
    self.core:notifyCharacters(
        nil,
        function(guid)
            return not (live and live.players[guid]) and self:participates(record, guid)
        end,
        "noticeTournamentStageMoved",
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

-- `removed` is the id of a stage or a list of them; `fields` replaces the
-- title, the dates and the prizes.
function Service:change(record, stage, removed, closed, fields)
    local header = copy(record.header)
    header.stages, header.revision = copy(header.stages), header.revision + 1
    header.closed = closed
    removed = type(removed) == "string" and { removed } or removed or {}
    if stage then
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

--- Deletes a tournament, open or closed, for the whole guild. Its races stay.
function Service:remove(key)
    local removed, reason = self.competitions.removals:remove("T", { key })
    return removed and "tournamentRemoved" or reason or "competitionDenied"
end

--- The stages that would not count if the tournament closed now, and how
--- many would.
function Service:unready(record, at)
    local rows, ready = {}, 0
    for _, stage in ipairs(self:stages(record, record.header.first, record.header.finish)) do
        if not stage.void and (not stage.confirmed or stage.start > at) then
            rows[#rows + 1] = stage
        elseif stage.confirmed then
            ready = ready + 1
        end
    end
    return rows, ready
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

-- Brings the linked stages of an open tournament up to date with their
-- races: dates and titles, final results, deleted races. With `at` it also
-- asks for the results that are missing.
function Service:settle(record, at)
    local linked, orphans = {}, {}
    for id in pairs(record.header.stages) do
        local stage = record.stages[id]
        if stage and self:orphan(stage) then
            orphans[#orphans + 1] = id
        elseif stage and stage.source and not stage.confirmed then
            linked[#linked + 1] = stage
        end
    end
    if #orphans > 0 then
        self:change(record, nil, orphans)
    end
    for _, stage in ipairs(linked) do
        stage = self:follow(record, stage)
        if stage.void ~= "cancelled" then
            local scores, places = self:sourceScores(stage.source)
            local archive = scores and self.core.guild.competitionResults[stage.source]
            if scores then
                self:confirmLinked(record, stage, scores, archive.start, places)
            elseif at then
                self:requestSource(stage, at)
            end
        end
    end
end

-- Somebody else may have changed a tournament while this client was away: it
-- asks first, and touches its own tournaments once the answers had time.
Service.settleDelay = 25

function Service:start(now)
    if next(self:data() or {}) then
        self.probe, self.settleAt = now + self.core.platform.jitter(), now + Service.settleDelay
    end
end

function Service:maintain(at, now)
    local me = self.core.character
    if self.probe and now and now >= self.probe and self:discover(now) then
        self.probe = nil
    end
    if self.settleAt and now and now < self.settleAt then
        return
    end
    self.settleAt = nil
    for _, record in pairs(self:data() or {}) do
        local header = record.header
        if header.owner == me and not header.closed and self:canEdit(record) then
            if record.editor and not select(2, Model.stages(record, header.first, header.finish)) then
                self:request(record, now)
            else
                self:settle(record, at)
            end
        end
        self:publish(record)
        -- The prizes of a closed tournament need its stages, also when nobody
        -- opens its page.
        local key = Model.key(header)
        self.asked = self.asked or {}
        if
            header.closed
            and not record.copied
            and now
            and now >= (self.asked[key] or 0)
            and (record.verify or not select(2, Model.stages(record, header.first, header.finish)))
            and self:request(record, now)
        then
            self.asked[key] = now + 1800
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
    if not now or now < (self.requests[key] or 0) then
        return
    end
    -- The last to change it, then the organizer.
    for _, guid in ipairs({ record.editor or header.owner, header.owner }) do
        local member = self.core.roster.members[guid]
        if guid ~= me and member and member.presence ~= "memberStatusOffline" then
            if self.competitions.transport:enqueue({ "K|" .. key }, guid) then
                self.requests[key] = now + 30
                return true
            end
            return
        end
    end
end

function Service:recover(row, recipient, now, channel)
    local me, transport = self.core.character, self.competitions.transport
    if
        (row and (channel ~= "WHISPER" or not self:manages(me)))
        or (not row and (channel ~= "GUILD" or not self:manages(me)))
    then
        return
    end
    local record = row and self:get(Model.key(row))
    self.replies = self.replies or {}
    local slot = recipient .. (row and "|" .. Model.key(row) or "")
    if (row and not record) or now < (self.replies[slot] or 0) or #transport.queue >= 90 then
        return
    end
    self.replies[slot] = now + 8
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
            -- A manager also hands out what somebody changed for the organizer.
            if item.header.owner == me or (item.editor and self.competitions:managesRaces(me)) then
                transport:enqueue(Codec.header(item.header), recipient)
            end
        end
    end
end
