local _, addon = ...
local Model = {}
addon.CompetitionModel = Model

Model.kinds = { "fishing", "gathering", "hunting", "duel", "custom", "battleground" }
Model.battleground = 6
-- A battleground competition covers every battleground instance or one
-- battleground. Its zone field holds this marker for every battleground, or
-- the instance ID that GetInstanceInfo() reports for the chosen one (the
-- client's Map.ID, not a uiMapID), so the wire format keeps a single integer
-- zone.
Model.anyBattleground = 4294967295
-- Battlegrounds a competition may be limited to, in the form's order:
-- Warsong Gulch, Arathi Basin, Darkspear Islands, Alterac Valley. 2997 comes
-- from a client data export, not yet from an in-game reading (see
-- docs/research/guild/competitions/battleground-honor.md).
Model.battlegroundMaps = { 489, 529, 2997, 30 }
local battlegroundMap = {}
for _, id in ipairs(Model.battlegroundMaps) do
    battlegroundMap[id] = true
end

--- Whether `zone` is a valid zone for a battleground competition: every
--- battleground or one known battleground instance.
function Model.battlegroundZone(zone)
    return zone == Model.anyBattleground or battlegroundMap[zone] == true
end
-- Battleground scoring rules: points per Honor point, per battleground won
-- and per honorable kill, all observed by the participant's own client.
Model.battlegroundRules = { honor = 1, win = 2, kill = 3 }
-- A battleground competition may ask for a number of battlegrounds
-- (`matches`) and a way to turn them into one score (`scoring`). Without
-- `matches` every battleground inside the time counts and the points add up.
-- With it each member plays that many, the race goes on after its time until
-- the organizer closes it, and a battleground not played is worth 0.
Model.maximumMatches = 10
Model.scoring = { best = 1, average = 2, sum = 3 }
-- After the time a race with a number of battlegrounds still takes results
-- for this long, so a forgotten one does not stay open.
Model.overtime = 86400
-- Only a race ended early (Competitions.endNow) may be shorter.
Model.minimumDuration = 5
Model.maximumPlayers = 64
-- Results of one race. Clients before 3.5 stop at 512; catches are added up
-- before they are sent (Competitions.addCatch), so races stay well below it.
Model.maximumLedger = 1024
Model.maximumRules = 50
Model.maximumRulePoints = 1000
Model.reconciliation = 30
Model.retention = 14 * 86400
Model.horizon = 90 * 86400
local maximum = 4294967295

function Model.key(row)
    return row.owner .. ":" .. row.id
end

function Model.valid(row, now)
    local int, text = addon.isInteger, addon.CalendarEvent.validText
    if
        not addon.isGUID(row.owner)
        or not addon.isHex(row.id, 16)
        or not int(row.kind, 1, #Model.kinds)
        or not int(row.created, 1, now + 120)
        or not int(row.start, row.created, row.created + Model.horizon)
        or not int(row.duration, row.revision and 1 or Model.minimumDuration, 1440)
        or row.start + row.duration * 60 < now - Model.retention
        or not int(row.zone, 1, maximum)
        or (row.kind == Model.battleground and not Model.battlegroundZone(row.zone))
        or (row.kind ~= Model.battleground and row.zone == Model.anyBattleground)
        or not int(row.teams, 0, 4)
        or row.teams == 1
        or not int(row.minimum, 0, 255)
        or not int(row.maximum, 0, 255)
        or (row.maximum > 0 and row.maximum < row.minimum)
        or type(row.hidden) ~= "boolean"
        or (row.creatureDrops ~= nil and (type(row.creatureDrops) ~= "boolean" or row.kind ~= 2))
        -- A hunt whose kills are sent as totals (Competitions.addCatch).
        or (row.totals ~= nil and (row.totals ~= true or row.kind ~= 3))
        or not text(row.title, 1, 60)
        or not text(row.description, 0, 200)
        or not text(row.prize, 0, 80)
        or not addon.Scaglie.valid(row.prizes)
        or not Model.validRules(row.rules, row.kind)
        or not Model.validSeries(row.matches, row.scoring, row.kind)
    then
        return false
    end
    return true
end

function Model.validSeries(matches, scoring, kind)
    if matches == nil then
        return scoring == nil
    end
    return (kind == nil or kind == Model.battleground)
        and addon.isInteger(matches, 1, Model.maximumMatches)
        and addon.isInteger(scoring, Model.scoring.best, Model.scoring.sum)
end

function Model.validRules(rules, kind)
    if type(rules) ~= "table" or #rules < 1 or #rules > Model.maximumRules then
        return false
    end
    local seen = {}
    for _, rule in ipairs(rules) do
        if
            type(rule) ~= "table"
            or not addon.isInteger(rule.id, 1, maximum)
            or not addon.isInteger(rule.points, 1, Model.maximumRulePoints)
            or seen[rule.id]
            or (kind == 4 and rule.id ~= 1)
            or (kind == Model.battleground and rule.id > 3)
        then
            return false
        end
        seen[rule.id] = true
    end
    return true
end

-- Fields the organizer may change after creation. Kind and the creation time
-- stay fixed. Teams and the level range change only before the start and
-- only when every enrolled member keeps a valid team and level.
Model.editable = {
    "start",
    "duration",
    "zone",
    "hidden",
    "creatureDrops",
    "title",
    "description",
    "prize",
    "prizes",
    "rules",
    "teams",
    "minimum",
    "maximum",
    "matches",
    "scoring",
}

local function sameRules(first, second)
    if #first ~= #second then
        return false
    end
    for index, rule in ipairs(first) do
        if rule.id ~= second[index].id or rule.points ~= second[index].points then
            return false
        end
    end
    return true
end

-- Returns a copy of event with the editable fields of a revision applied.
function Model.revise(event, revision)
    local row = {}
    for key, value in pairs(event) do
        row[key] = value
    end
    for _, key in ipairs(Model.editable) do
        row[key] = revision[key]
    end
    row.revision, row.edited = revision.revision, revision.edited
    return row
end

local function sameSeries(event, row)
    return event.matches == row.matches and event.scoring == row.scoring
end

local function enrolment(event, row)
    return event.teams ~= row.teams or event.minimum ~= row.minimum or event.maximum ~= row.maximum
end

-- What members enrol for: the teams, the levels, the start, the zone and what
-- gives points.
local function plan(event, row)
    return enrolment(event, row)
        or event.start ~= row.start
        or event.zone ~= row.zone
        or (event.creatureDrops == true) ~= (row.creatureDrops == true)
        or not sameSeries(event, row)
        or not sameRules(event.rules, row.rules)
end

-- What a race in progress cannot change: it would alter the points already
-- made or leave out somebody who plays.
function Model.locked(event, row)
    return plan(event, row) or event.hidden ~= row.hidden
end

-- What participants are told: the plan, the end and the Scaglie prizes.
function Model.meaningful(event, row)
    return plan(event, row)
        or event.duration ~= row.duration
        or not addon.Scaglie.same(event.prizes, row.prizes)
end

function Model.changed(event, row)
    return Model.meaningful(event, row)
        or event.hidden ~= row.hidden
        or event.title ~= row.title
        or event.description ~= row.description
        or event.prize ~= row.prize
end

-- Whether an accepted score is worth the same under the definition `row`.
local function keeps(entry, row)
    if entry.source == "C" then
        return true
    end
    local points = entry.rule == 0 and 0 or Model.rule(row, entry.rule)
    return points ~= nil
        and entry.delta == points * entry.amount
        and entry.zone == row.zone
        and (entry.match ~= nil) == (row.matches ~= nil)
end

-- Whether a revision edited at `edited` may replace the stored event. Before
-- the start every editable field may change. From the start the rules, the
-- zone, the teams and the like are locked (Model.locked); the title and the
-- texts may change, and while the race is on also its Scaglie and its
-- duration, whose new end is never before the edit, so no result falls out.
-- `consecutive` is false when intermediate revisions were missed: the stored
-- event then cannot judge the edit, and only accepted scores freeze it. A
-- score can arrive before the revision it was made under, so it freezes only
-- what would change its points.
function Model.revisionAllowed(record, row, edited, consecutive)
    local event = record.event
    if not consecutive or Model.locked(event, row) then
        if consecutive and (edited >= row.start or edited >= event.start) then
            return false
        end
        for _, entry in pairs(record.ledger) do
            if not keeps(entry, row) then
                return false
            end
        end
        return true
    end
    if edited < event.start then
        return true
    end
    if event.duration ~= row.duration and Model.finish(row) < edited then
        return false
    end
    return edited < Model.finish(event)
        or (event.duration == row.duration and addon.Scaglie.same(event.prizes, row.prizes))
end

-- Whether every enrolled member keeps a valid team and, when the roster
-- knows their level, stays inside the new level range. A member already
-- outside the previous range does not block the edit. `members` maps a GUID
-- to a roster row with a level.
function Model.enrolmentKept(record, row, members)
    local event = record.event
    if not enrolment(event, row) then
        return true
    end
    for guid, player in pairs(record.players) do
        if
            row.teams == 0 and player.team ~= 0
            or row.teams > 0 and (player.team < 1 or player.team > row.teams)
        then
            return false
        end
        local member = members and members[guid]
        if
            member
            and addon.isInteger(member.level, 1, 255)
            and addon.CalendarEvent.eligible(event, member.level)
            and not addon.CalendarEvent.eligible(row, member.level)
        then
            return false
        end
    end
    return true
end

function Model.finish(row)
    return row.start + row.duration * 60
end

--- Whether who closed the race at `at` had not heard of this version of it: it was made
--- later, or it ends later.
function Model.unheard(event, at)
    return (event.edited or 0) >= at or Model.finish(event) > at
end

--- Until when results count and members may leave: the end of the time, or
--- the overtime of a race that waits for everybody to play its battlegrounds.
function Model.limit(row)
    return Model.finish(row) + (row.matches and Model.overtime or 0)
end

--- Points of each member from ledger entries: the sum of the entries, or for
--- a race with a number of battlegrounds the best, the average or the sum of
--- the member's battlegrounds. Corrections are added to the result.
--- `points` optionally replaces the points of an entry.
function Model.tally(row, entries, points)
    local totals, played = {}, {}
    for id, entry in pairs(entries) do
        local delta = points and points(id, entry) or entry.delta
        if row.matches and entry.match then
            local own = played[entry.target] or {}
            played[entry.target] = own
            own[entry.match] = (own[entry.match] or 0) + delta
        else
            totals[entry.target] = (totals[entry.target] or 0) + delta
        end
    end
    for target, own in pairs(played) do
        local best, sum = 0, 0
        for _, value in pairs(own) do
            best, sum = math.max(best, value), sum + value
        end
        local score = sum
        if row.scoring == Model.scoring.best then
            score = best
        elseif row.scoring == Model.scoring.average then
            -- Points are whole numbers everywhere, so the average is rounded.
            score = math.floor(sum / row.matches + 0.5)
        end
        totals[target] = (totals[target] or 0) + score
    end
    return totals
end

--- Points of each member in a race this client holds: the ledger and what was
--- given or taken by hand before the closing (Adjustments.apply).
function Model.totals(record)
    local totals = Model.tally(record.event, record.ledger)
    for guid, points in pairs(record.adjusted or {}) do
        totals[guid] = (totals[guid] or 0) + points
    end
    return totals
end

--- The points of each battleground a member has played, by its number, and
--- how many there are.
function Model.matchPoints(record, guid)
    local points, count = {}, 0
    for _, entry in pairs(record.ledger) do
        if entry.target == guid and entry.match then
            if not points[entry.match] then
                points[entry.match], count = 0, count + 1
            end
            points[entry.match] = points[entry.match] + entry.delta
        end
    end
    return points, count
end

--- Enrolled members who still have battlegrounds to play, as
--- { guid, played, left }, the furthest behind first.
function Model.unfinished(record)
    local rows, matches = {}, record.event.matches
    if not matches then
        return rows
    end
    -- The results are read once, not once for each member.
    local seen, counts = {}, {}
    for _, entry in pairs(record.ledger) do
        if entry.match then
            local own = seen[entry.target] or {}
            seen[entry.target] = own
            if not own[entry.match] then
                own[entry.match], counts[entry.target] = true, (counts[entry.target] or 0) + 1
            end
        end
    end
    for guid in pairs(record.players) do
        local played = counts[guid] or 0
        if played < matches then
            rows[#rows + 1] = { guid = guid, played = played, left = matches - played }
        end
    end
    table.sort(rows, function(a, b)
        return a.left > b.left or (a.left == b.left and a.guid < b.guid)
    end)
    return rows
end

--- Whether the reconciliation window has passed since the end of the time
--- and, for a race that waits, since the last result received.
function Model.settled(record, at)
    local since = Model.finish(record.event)
    if record.event.matches then
        for _, entry in pairs(record.ledger) do
            since = math.max(since, entry.at)
        end
    end
    return at >= since + Model.reconciliation
end

function Model.eligible(row, member)
    return member and addon.CalendarEvent.eligible(row, member.level)
end

function Model.rule(row, id)
    for _, rule in ipairs(row.rules) do
        if rule.id == id then
            return rule.points
        end
    end
end

--- Whether an automatic result says how many it adds up, or is always one.
function Model.sendsAmount(event)
    return event.kind <= 2 or event.kind == Model.battleground or event.totals == true
end

--- Whether a result fits the race. `accepted` by the organizer, who alone
--- judges the time: somebody else can have moved or shortened the race before
--- the organizer knew, and a result it accepted by then stays, or nobody
--- could rebuild the ledger of the seal.
function Model.validScore(record, entry, accepted)
    local row = record.event
    local inside = accepted or (entry.observed >= row.start and entry.observed < Model.limit(row))
    if entry.source == "C" then
        return not entry.opponent
            and entry.delta ~= 0
            and entry.rule == 0
            and entry.amount == 0
            and entry.zone == 0
            and not entry.match
            and entry.observed >= row.created
    end
    if
        (entry.match ~= nil) ~= (row.matches ~= nil)
        or (entry.match and not addon.isInteger(entry.match, 1, row.matches))
    then
        return false
    end
    -- A battleground played without points leaves an entry worth 0.
    if entry.rule == 0 then
        return entry.match ~= nil
            and entry.source == "N"
            and entry.actor == entry.target
            and not entry.opponent
            and entry.amount == 0
            and entry.delta == 0
            and entry.zone == row.zone
            and inside
    end
    if row.kind == 4 then
        if not Model.duelKey(entry.target, entry.opponent) or entry.amount ~= 1 or entry.source ~= "M" then
            return false
        end
    elseif entry.opponent then
        return false
    end
    if entry.source == "D" and (row.kind ~= 2 or not row.creatureDrops or entry.actor ~= entry.target) then
        return false
    end
    local points = Model.rule(row, entry.rule)
    return points
        and entry.zone == row.zone
        and inside
        and entry.amount > 0
        and entry.delta == points * entry.amount
        and (
            entry.source ~= "N"
            or (
                entry.actor == entry.target
                and (Model.sendsAmount(row) or (row.kind == 3 and entry.amount == 1))
            )
        )
end

--- Gives a place to the rows, already in the order of their `total`: equal
--- totals share it, and the next one counts them all (1, 1, 3).
function Model.rank(rows)
    local rank, before
    for index, row in ipairs(rows) do
        if before ~= row.total then
            rank, before = index, row.total
        end
        row.rank = rank
    end
    return rows
end

--- The place of each member from the points of each, shared in the same way:
--- no points, no place.
function Model.places(points)
    local order, places = {}, {}
    for guid, total in pairs(points) do
        if total > 0 then
            order[#order + 1] = guid
        end
    end
    table.sort(order, function(a, b)
        return points[a] > points[b]
    end)
    for index, guid in ipairs(order) do
        local above = order[index - 1]
        places[guid] = above and points[above] == points[guid] and places[above] or index
    end
    return places
end

function Model.board(record, individual)
    local scores, result = {}, {}
    local teamMode = record.event.teams > 0 and not individual
    for guid, player in pairs(record.players) do
        local target = teamMode and player.team or guid
        if not scores[target] then
            scores[target] = { key = target, team = player.team, count = 0, total = 0 }
            result[#result + 1] = scores[target]
        end
        scores[target].count = scores[target].count + 1
    end
    for guid, points in pairs(Model.totals(record)) do
        -- A member who left after the start keeps the points already earned
        -- for the team but no longer has an individual standing.
        local player = record.players[guid] or (teamMode and record.departed and record.departed[guid])
        local target = player and player.team and (teamMode and player.team or guid)
        if scores[target] then
            scores[target].total = scores[target].total + points
        end
    end
    table.sort(result, function(a, b)
        return a.total > b.total or (a.total == b.total and a.key < b.key)
    end)
    return Model.rank(result)
end

function Model.duelKey(first, second)
    if not addon.isGUID(first) or not addon.isGUID(second) or first == second then
        return nil
    end
    if first < second then
        return first .. ":" .. second
    end
    return second .. ":" .. first
end

function Model.nextOpponent(record, player)
    local nextPlayer
    local own = record.players[player]
    if own then
        for candidate, participant in pairs(record.players) do
            local key = Model.duelKey(player, candidate)
            if
                key
                and not record.duels[key]
                and (record.event.teams == 0 or participant.team ~= own.team)
                and (not nextPlayer or candidate < nextPlayer)
            then
                nextPlayer = candidate
            end
        end
    end
    return nextPlayer
end

function Model.rosterDigest(players)
    local rows = {}
    for guid, row in pairs(players) do
        rows[#rows + 1] = ("%s:%d:%d:%d"):format(guid, row.team, row.at, row.revision)
    end
    table.sort(rows)
    return addon.sha256(table.concat(rows, "|")):sub(1, 16)
end

function Model.winners(record, tieWinner)
    local winners = {}
    local board = Model.board(record)
    if not board[1] or board[1].total <= 0 then
        return tieWinner == nil and winners or nil
    end
    if tieWinner and (not board[2] or board[2].rank ~= 1) then
        return nil
    end
    for _, row in ipairs(board) do
        if row.rank == 1 and (not tieWinner or tostring(row.key) == tieWinner) then
            winners[row.key] = true
        end
    end
    if tieWinner and not next(winners) then
        return nil
    end
    return winners
end
