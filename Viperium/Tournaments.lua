local _, addon = ...
-- The tournaments of the guild: what this client holds of them, their stages
-- with the points of the races, and the standings. The rest of the service is
-- in TournamentEdits (what a manager does), TournamentPackets (what arrives)
-- and TournamentRecovery (what it does by itself).
local Model = addon.TournamentModel
local copy = addon.copy

local Service = {}
Service.__index = Service
addon.Tournaments = Service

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
