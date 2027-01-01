local _, addon = ...
local Journey = {}
addon.ReputationJourney = Journey

-- The facts are in ViperiumDB/ReputationJourneyData.lua.
local Data = addon.ReputationJourneyData
local journeys = Data.journeys

Journey.all = journeys

function Journey.get(id)
    return journeys[id]
end

--- The ID the character takes at `level`: quests with versions have one for
--- each range of levels.
function Journey.questId(quest, level)
    local id, best = quest.id, 0
    for from, version in pairs(quest.versions or {}) do
        if from <= level and from > best then
            id, best = version, from
        end
    end
    return id
end

local function done(quest, completed)
    if completed(quest.id) or quest.other and completed(quest.other) then
        return true
    end
    for _, version in pairs(quest.versions or {}) do
        if completed(version) then
            return true
        end
    end
    return false
end

-- "done", "open", "locked" (level or reaction) or "unknown" for a quest the
-- client cannot be asked about.
function Journey.questState(quest, rank, context)
    local completed = context.completed
    if quest.id and completed and done(quest, completed) then
        return "done"
    elseif
        context.level < (quest.level or 1)
        or rank < (quest.from or 1)
        or quest.id and context.waits and context.waits(quest.id)
    then
        return "locked"
    end
    return quest.id and "open" or "unknown"
end

--- The quests of a reputation in numbers: `done` and `count` of those the
--- client can answer for, `points` still to earn from those not done, and how
--- many can be taken now without a group (`solo`, `soloPoints`). With `rows`,
--- each one is added there with its state: { quest, state, index }.
function Journey.totals(id, rank, context, rows)
    local journey = journeys[id]
    local totals = { done = 0, count = 0, points = 0, solo = 0, soloPoints = 0 }
    for index, quest in ipairs(journey and journey.quests or {}) do
        local state = Journey.questState(quest, rank, context)
        if rows then
            rows[index] = { quest = quest, state = state, index = index }
        end
        if quest.id then
            totals.count = totals.count + 1
            if state == "done" then
                totals.done = totals.done + 1
            else
                totals.points = totals.points + (quest.gain or 0)
            end
        end
        if state == "open" and not quest.group then
            totals.solo = totals.solo + 1
            totals.soloPoints = totals.soloPoints + (quest.gain or 0)
        end
    end
    return totals
end

--- The quests of a reputation with their state, what can be taken first, and
--- their totals.
function Journey.quests(id, rank, context)
    local rows = {}
    local totals = Journey.totals(id, rank, context, rows)
    local order = { open = 1, unknown = 2, locked = 3, done = 4 }
    table.sort(rows, function(a, b)
        if a.state ~= b.state then
            return order[a.state] < order[b.state]
        end
        return a.index < b.index
    end)
    return rows, totals
end

-- How much of a phase is behind, 0-1. A reputation that starts inside the
-- first one, such as Barkskin Burrow, counts from there.
local function phasePart(status, phase)
    local floors, initial = addon.ReputationGuide.floors, status.faction.initial
    local first, last = floors[phase.from], floors[phase.to]
    if initial and initial.standing < last then
        first = math.max(first, initial.standing)
    end
    return math.max(0, math.min(1, (status.standing - first) / (last - first)))
end

--- The phases with their state for a status of ReputationGuide.status:
--- "done", "now" (with the `part` of it already behind) or "ahead".
function Journey.phases(status)
    local rows = {}
    local journey = journeys[status.faction.id]
    for index, phase in ipairs(journey and journey.phases or {}) do
        local state = status.rank >= phase.to and "done" or status.rank >= phase.from and "now" or "ahead"
        rows[index] = { index = index, phase = phase, state = state }
    end
    -- A character below or beyond the listed stretches still has a next one.
    if rows[1] and rows[1].state == "ahead" then
        rows[1].state = "now"
    end
    for _, row in ipairs(rows) do
        row.part = row.state == "now" and phasePart(status, row.phase) or nil
    end
    return rows
end

--- "done" when the source gives nothing more, "locked" when it does not give
--- anything yet, or "open".
function Journey.sourceState(source, rank, context)
    if source.upTo and rank >= source.upTo then
        return "done"
    elseif rank < (source.from or 1) or context.level < (source.level or 1) then
        return "locked"
    end
    return "open"
end

--- Completions of a source from the current standing (or the start of the
--- phase, when that is still ahead) to the end of the phase, and the items
--- they take. nil without a published gain or when nothing is left.
function Journey.completions(source, status, phase)
    if not source.gain or source.once then
        return nil
    end
    local floors = addon.ReputationGuide.floors
    local starts = math.max(status.standing, floors[math.max(phase.from, source.from or 1)])
    local ends = math.min(floors[phase.to], source.upTo and floors[source.upTo] or floors[phase.to])
    if ends <= starts then
        return nil
    end
    local count = math.ceil((ends - starts) / source.gain)
    return count, source.need and count * source.need or nil
end
