local _, addon = ...
-- The points that the closed races give in the guild: every result as
-- evidence, what a rule is worth after a change, the total of each member.
local Model = addon.CompetitionModel
local Service, count = addon.Competitions, addon.count

local function samePointRows(a, b)
    if type(a) ~= "table" or count(a) ~= count(b) then
        return false
    end
    for id, row in pairs(b) do
        local previous = a[id]
        if type(previous) ~= "table" or count(previous) ~= count(row) then
            return false
        end
        for field, value in pairs(row) do
            if previous[field] ~= value then
                return false
            end
        end
    end
    return true
end

function Service:persistPointEvidence(record)
    local event, seal = record.event, record.seal
    local int, max = addon.isInteger, 4294967295
    if
        not seal
        or record.cancelled
        or not self:canSeeScores(record)
        or seal.owner ~= event.owner
        or seal.id ~= event.id
        or not int(seal.at, Model.finish(event), max)
        or not int(seal.sequence, 0, Model.maximumLedger)
        or record.head ~= seal.sequence
        or count(record.ledger) ~= seal.sequence
        or count(record.players) ~= seal.players
        or Model.rosterDigest(record.players) ~= seal.roster
    then
        return nil
    end

    local key, rows = Model.key(event), {}
    for sequence = 1, seal.sequence do
        local entry = record.ledger[sequence]
        if
            type(entry) ~= "table"
            or entry.sequence ~= sequence
            or not addon.isHex(entry.id, 16)
            or record.index[entry.id] ~= sequence
            or rows[entry.id]
            or not addon.isGUID(entry.actor)
            or not addon.isGUID(entry.target)
            or (entry.opponent and not addon.isGUID(entry.opponent))
            or not int(entry.at, 1, seal.at)
            or not int(entry.observed, 1, entry.at)
            or not int(entry.zone, 0, max)
            or not int(entry.rule, 0, max)
            or not int(entry.amount, 0, 1000)
            or not int(entry.delta, -1000000, 1000000)
            or (entry.source ~= "N" and entry.source ~= "D" and entry.source ~= "M" and entry.source ~= "C")
            or not addon.CalendarEvent.validText(
                entry.reason,
                (entry.source == "N" or entry.source == "D") and 0 or 1,
                120
            )
            or not Model.validScore(record, entry, true)
        then
            return nil
        end
        -- Who is out of the race when it closes keeps nothing of it.
        rows[entry.id] = record.players[entry.target]
                and {
                    eventKey = key,
                    id = entry.id,
                    sequence = sequence,
                    actor = entry.actor,
                    target = entry.target,
                    rule = entry.rule,
                    amount = entry.amount,
                    revision = 1,
                    delta = entry.delta,
                    originalDelta = entry.delta,
                    source = entry.source,
                    zone = entry.zone,
                    observed = entry.observed,
                    at = entry.at,
                    reason = entry.reason,
                    opponent = entry.opponent,
                    match = entry.match,
                }
            or nil
    end

    -- A sealed hidden competition is public (owner, 2026-12-22). The
    -- organizer-only `privatePointLedger` holds only hidden outcomes of earlier versions.
    local guild = self.core.guild
    local ledger = guild.pointLedger
    if ledger == nil then
        guild.pointTotals = nil
        guild.pointLedger = { [key] = rows }
    elseif type(ledger) ~= "table" then
        return false
    elseif ledger[key] ~= nil then
        return samePointRows(ledger[key], rows)
    else
        guild.pointTotals = nil
        ledger[key] = rows
    end
    return true
end

-- Joins the results of the game of a race that is no longer here: one row for
-- each member, rule and battleground, with their sums and how many there are.
-- The totals, their changes and the award log need nothing else.
function Service:compactPoints(key)
    local guild = self.core.guild
    local rows = (guild.pointLedger or {})[key]
    local history = (guild.pointRevisions or {})[key] or {}
    local current, groups = history[#history], {}
    for _, entry in pairs(rows or {}) do
        if entry.source == "N" or entry.source == "D" then
            local name = table.concat({ entry.target, entry.source, entry.rule, entry.match or 0 }, "|")
            groups[name] = groups[name] or {}
            table.insert(groups[name], entry)
        end
    end
    for _, group in pairs(groups) do
        table.sort(group, function(a, b)
            return a.sequence < b.sequence
        end)
        local first, sums = group[1], { count = 0, amount = 0, delta = 0, originalDelta = 0 }
        local worth = 0
        for _, entry in ipairs(group) do
            worth = worth + (current and current.deltas[entry.id] or entry.originalDelta)
            sums.count = sums.count + (entry.count or 1)
            for _, field in ipairs({ "amount", "delta", "originalDelta" }) do
                sums[field] = sums[field] + entry[field]
            end
            if entry ~= first then
                rows[entry.id] = nil
                if current then
                    current.deltas[entry.id] = nil
                end
            end
        end
        if #group > 1 then
            for field, sum in pairs(sums) do
                first[field] = sum
            end
            if current then
                current.deltas[first.id] = worth
            end
        end
    end
    -- Only the last change says what the results are worth.
    for index = 1, #history - 1 do
        history[index].deltas = nil
    end
end

function Service:pointTotal(target)
    if not self:ready() or not addon.isGUID(target) then
        return nil
    end

    local guild = self.core.guild

    if type(guild.pointTotals) ~= "table" then
        local totals = {}

        for key, rows in pairs(guild.pointLedger or {}) do
            local result = (guild.competitionResults or {})[key]

            if result and result.hidden == false then
                local history = (guild.pointRevisions or {})[key]
                local current = history and history[#history]

                local points = Model.tally(result, rows, function(id, entry)
                    return current and current.deltas[id] or entry.originalDelta
                end)

                for guid, own in pairs(points) do
                    totals[guid] = (totals[guid] or 0) + own
                end
            end
        end
        for _, row in pairs(guild.adjustments or {}) do
            local result = row.kind == "C" and (guild.competitionResults or {})[row.key]
            if result and result.hidden == false and addon.Adjustments.counts(result, row) then
                totals[row.target] = (totals[row.target] or 0) + row.points
            end
        end

        guild.pointTotals = totals
    end

    return guild.pointTotals[target] or 0
end

function Service:pointHistoryAvailable()
    if not self:ready() then
        return false
    end

    local guild = self.core.guild
    local ledger = guild.pointLedger

    if type(ledger) ~= "table" then
        return false
    end

    local available = false

    for key, result in pairs(guild.competitionResults or {}) do
        if result.hidden ~= true then
            if type(ledger[key]) ~= "table" then
                return false
            end
            if result.hidden == false then
                available = true
            end
        end
    end

    return available
end

function Service:pointRepriceOptions(key)
    if not self:ready() then
        return nil
    end

    local guild, me = self.core.guild, self.core.character
    local result = (guild.competitionResults or {})[key]
    local rows = (guild.pointLedger or {})[key]

    if not result or result.hidden ~= false or type(rows) ~= "table" or not self:managesRaces(me) then
        return nil
    end

    local rules = {}

    for _, entry in pairs(rows) do
        if entry.source ~= "C" and not (entry.match and entry.rule == 0) then
            if
                not addon.isInteger(entry.amount, 1, 1000 * (entry.count or 1))
                or not addon.isInteger(entry.rule, 1, 4294967295)
            then
                return nil
            end

            local points = entry.originalDelta / entry.amount

            if
                not addon.isInteger(points, 1, Model.maximumRulePoints)
                or (rules[entry.rule] and rules[entry.rule] ~= points)
            then
                return nil
            end

            rules[entry.rule] = points
        end
    end

    local history = (guild.pointRevisions or {})[key] or {}
    local revision = 1

    for _, change in ipairs(history) do
        if
            change.revision ~= revision + 1
            or not rules[change.rule]
            or not addon.isInteger(change.points, 1, Model.maximumRulePoints)
        then
            return nil
        end

        rules[change.rule] = change.points
        revision = change.revision
    end

    local options = {}

    for rule, points in pairs(rules) do
        options[#options + 1] = {
            rule = rule,
            points = points,
        }
    end

    table.sort(options, function(a, b)
        return a.rule < b.rule
    end)

    if #options == 0 then
        return nil
    end

    return options, revision
end

function Service:repricePoints(key, rule, points, revision)
    if
        not self:ready()
        or not addon.isInteger(rule, 1, 4294967295)
        or not addon.isInteger(points, 1, Model.maximumRulePoints)
        or not addon.isInteger(revision, 2, 4294967295)
    then
        return false
    end

    local guild, me = self.core.guild, self.core.character
    local result = (guild.competitionResults or {})[key]
    local rows = (guild.pointLedger or {})[key]

    if not result or result.hidden ~= false or not rows or not self:managesRaces(me) then
        return false
    end

    local revisions = guild.pointRevisions or {}
    local history = revisions[key] or {}
    local previous = history[#history]
    local current = previous and previous.revision or 1

    if revision == current and previous then
        return previous.rule == rule and previous.points == points and previous.actor == me
    end

    if revision ~= current + 1 then
        return false
    end

    local at = self.platform:serverTime()
    if not at then
        return false
    end

    local deltas, matched = {}, false

    for id, entry in pairs(rows) do
        if entry.source ~= "C" and entry.rule == rule then
            deltas[id] = entry.amount * points
            matched = true
        elseif entry.source == "C" then
            deltas[id] = entry.originalDelta
        elseif previous then
            deltas[id] = previous.deltas[id]
        else
            deltas[id] = entry.originalDelta
        end
    end

    if not matched then
        return false
    end

    local change = {
        eventKey = key,
        revision = revision,
        actor = me,
        at = at,
        rule = rule,
        points = points,
        deltas = deltas,
    }

    guild.pointTotals = nil
    history[#history + 1] = change
    revisions[key] = history
    guild.pointRevisions = revisions
    addon.AwardLog.touch(self.core)

    return true
end
