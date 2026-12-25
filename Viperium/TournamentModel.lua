local _, addon = ...
local Model = { maximumStages = 24, maximumTournaments = 64, maximumPoints = 512000000 }
addon.TournamentModel = Model

-- Tournament points of the first places of a stage; every later place with
-- competition points earns 1 (owner, 2026-12-24).
Model.awards = { 10, 8, 6, 5, 4, 3, 2, 1 }

local int, text = addon.isInteger, addon.CalendarEvent.validText
local maximum = 4294967295

function Model.key(row)
    return row.owner .. ":" .. row.id
end

function Model.source(key)
    if type(key) ~= "string" then
        return nil
    end
    local owner, id = key:match("^([^:]+):([^:]+)$")
    if addon.isGUID(owner) and addon.isHex(id, 16) then
        return owner, id
    end
end

function Model.validHeader(row, now)
    if
        not addon.isGUID(row.owner)
        or not addon.isHex(row.id, 16)
        or not int(row.revision, 1, maximum)
        or not int(row.first, 1, maximum - 1)
        or not int(row.finish, row.first + 1, maximum)
        or not text(row.title, 1, 60)
        or type(row.stages) ~= "table"
        or not addon.Scaglie.valid(row.prizes)
        or (row.placement ~= nil and row.placement ~= true)
        or (row.closed and not int(row.closed, row.first, now + 120))
    then
        return false
    end
    local count = 0
    for id, revision in pairs(row.stages) do
        count = count + 1
        if count > Model.maximumStages or not addon.isHex(id, 16) or not int(revision, 1, maximum) then
            return false
        end
    end
    return not row.closed or count > 0
end

function Model.validScores(scores)
    if type(scores) ~= "table" then
        return false
    end
    local count = 0
    for guid, points in pairs(scores) do
        count = count + 1
        if
            count > addon.CompetitionModel.maximumPlayers
            or not addon.isGUID(guid)
            or not int(points, -Model.maximumPoints, Model.maximumPoints)
        then
            return false
        end
    end
    return true
end

--- Whether `places` are valid team places for `scores`: nil, or a place from
--- 1 to 4 for some of the scored members.
function Model.validPlaces(places, scores)
    if places == nil then
        return true
    end
    if type(places) ~= "table" then
        return false
    end
    for guid, place in pairs(places) do
        if scores[guid] == nil or not int(place, 1, 4) then
            return false
        end
    end
    return true
end

-- A linked stage becomes void when its competition is cancelled or moves
-- outside the tournament dates. A void stage contributes no points and the
-- organizer may remove it.
Model.voids = { cancelled = 2, outside = 3 }

function Model.validStage(row)
    return addon.isGUID(row.owner)
        and addon.isHex(row.id, 16)
        and addon.isHex(row.tournament, 16)
        and int(row.revision, 1, maximum)
        and int(row.start, 1, maximum)
        and text(row.title, 1, 60)
        and (not row.source or Model.source(row.source))
        and type(row.confirmed) == "boolean"
        and Model.validScores(row.scores)
        and (not row.source or row.confirmed or not next(row.scores))
        and Model.validPlaces(row.places, row.scores)
        and (row.places == nil or row.source ~= nil)
        and (row.double == nil or row.double == true)
        and (row.void == nil or (Model.voids[row.void] and row.source and not row.confirmed))
        and (not row.hidden or row.source ~= nil)
end

-- The date, title, visibility and state a linked stage takes from the current
-- revision of its competition. A competition outside the tournament dates
-- keeps the stage on its last valid day, marked as outside.
function Model.derive(header, stage, event, cancelled)
    local inside = event.start >= header.first and event.start < header.finish
    local void = cancelled and "cancelled" or (not inside and "outside") or nil
    return {
        start = inside and event.start or stage.start,
        title = event.title,
        hidden = event.hidden == true,
        void = void,
    }
end

-- Whether a stage already carries the derived fields.
function Model.sameDerived(stage, derived)
    return stage.start == derived.start
        and stage.title == derived.title
        and (stage.hidden == true) == derived.hidden
        and stage.void == derived.void
end

function Model.scoreTotals(record)
    local scores = {}
    for guid in pairs(record.players) do
        scores[guid] = 0
    end
    for guid, points in pairs(addon.CompetitionModel.totals(record)) do
        if scores[guid] then
            scores[guid] = points
        end
    end
    return scores
end

--- The team's place of each member of a team competition, or nil for an
--- individual one. Members of a team without points are left out.
function Model.teamPlaces(record)
    if record.event.teams == 0 then
        return nil
    end
    local byTeam, places = {}, {}
    for _, row in ipairs(addon.CompetitionModel.board(record)) do
        byTeam[row.key] = row.total > 0 and row.rank or nil
    end
    for guid, player in pairs(record.players) do
        places[guid] = byTeam[player.team]
    end
    return places
end

--- Tournament points of a stage, from its competition points. A tournament
--- with `placement` gives points by place, twice as many for a double stage:
--- equal scores share the place, no points earn nothing and every member of a
--- team takes the team's place. Earlier tournaments add the competition
--- points. Returns the points and, with placement, the places by member.
function Model.award(header, stage, scores, places)
    if not header.placement then
        return scores
    end
    local order, points, ranks = {}, {}, {}
    if places then
        ranks = places
    else
        for guid, total in pairs(scores) do
            if total > 0 then
                order[#order + 1] = guid
            end
        end
        table.sort(order, function(a, b)
            return scores[a] > scores[b]
        end)
        for index, guid in ipairs(order) do
            local above = order[index - 1]
            ranks[guid] = above and scores[above] == scores[guid] and ranks[above] or index
        end
    end
    for guid in pairs(scores) do
        local rank = ranks[guid]
        points[guid] = rank and (Model.awards[rank] or 1) * (stage.double and 2 or 1) or 0
    end
    return points, ranks
end

-- `view` optionally maps a stored stage to the values shown, such as the
-- fields derived from a newer revision of the linked competition.
function Model.stages(record, first, finish, view)
    local rows, complete = {}, true
    for id, revision in pairs(record.header.stages) do
        local stage = record.stages[id]
        if stage and stage.revision == revision and view then
            stage = view(stage)
        end
        if not stage or stage.revision ~= revision then
            complete = false
        elseif stage.start >= first and stage.start < finish then
            rows[#rows + 1] = stage
        end
    end
    table.sort(rows, function(a, b)
        return a.start < b.start or (a.start == b.start and a.id < b.id)
    end)
    return rows, complete
end

--- Standings of the stages. `adjusted` is what was decided by hand in the
--- tournament (Adjustments.apply): points, who is in and who is out.
function Model.board(stages, points, adjusted)
    local byMember, rows = {}, {}
    local out = adjusted and adjusted.out or {}
    local function member(guid)
        local row = byMember[guid]
        if not row then
            row = { guid = guid, total = 0, stages = {} }
            byMember[guid], rows[#rows + 1] = row, row
        end
        return row
    end
    for _, stage in ipairs(stages) do
        for guid, total in pairs(points(stage)) do
            if not out[guid] then
                local row = member(guid)
                row.total = row.total + total
                row.stages[stage.id] = total
            end
        end
    end
    for guid in pairs(adjusted and adjusted.enrolled or {}) do
        member(guid)
    end
    for guid, total in pairs(adjusted and adjusted.points or {}) do
        if not out[guid] then
            local row = member(guid)
            row.total, row.adjusted = row.total + total, total
        end
    end
    table.sort(rows, function(a, b)
        return a.total > b.total or (a.total == b.total and a.guid < b.guid)
    end)
    local rank, last
    for index, row in ipairs(rows) do
        if row.total ~= last then
            rank, last = index, row.total
        end
        row.rank = rank
    end
    return rows, byMember
end
