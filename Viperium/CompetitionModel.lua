local _, addon = ...
local Model = {}
addon.CompetitionModel = Model

Model.kinds = { "fishing", "gathering", "hunting", "duel", "custom" }
Model.maximumPlayers = 64
Model.maximumLedger = 512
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
        or not int(row.duration, 5, 1440)
        or row.start + row.duration * 60 < now - Model.retention
        or not int(row.zone, 1, maximum)
        or not int(row.teams, 0, 4)
        or row.teams == 1
        or not int(row.minimum, 0, 255)
        or not int(row.maximum, 0, 255)
        or (row.maximum > 0 and row.maximum < row.minimum)
        or type(row.hidden) ~= "boolean"
        or (row.creatureDrops ~= nil and (type(row.creatureDrops) ~= "boolean" or row.kind ~= 2))
        or not text(row.title, 1, 60)
        or not text(row.description, 0, 200)
        or not text(row.prize, 0, 80)
        or not Model.validRules(row.rules, row.kind)
    then
        return false
    end
    return true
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
        then
            return false
        end
        seen[rule.id] = true
    end
    return true
end

function Model.finish(row)
    return row.start + row.duration * 60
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
    for _, entry in pairs(record.ledger) do
        local player = record.players[entry.target]
        local target = player and (teamMode and player.team or entry.target)
        if scores[target] then
            scores[target].total = scores[target].total + entry.delta
        end
    end
    table.sort(result, function(a, b)
        return a.total > b.total or (a.total == b.total and a.key < b.key)
    end)
    local rank, before
    for index, row in ipairs(result) do
        if before ~= row.total then
            rank, before = index, row.total
        end
        row.rank = rank
    end
    return result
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

local function comparePointContent(a, b)
    for _, field in ipairs({ "actor", "at", "rule", "points" }) do
        if a[field] ~= b[field] then
            return a[field] < b[field] and -1 or 1
        end
    end

    local ak, bk = {}, {}

    for id in pairs(a.deltas) do
        ak[#ak + 1] = id
    end

    for id in pairs(b.deltas) do
        bk[#bk + 1] = id
    end

    table.sort(ak)
    table.sort(bk)

    for i = 1, math.min(#ak, #bk) do
        local x, y = ak[i], bk[i]

        if x ~= y then
            return x < y and -1 or 1
        end

        if a.deltas[x] ~= b.deltas[y] then
            return a.deltas[x] < b.deltas[y] and -1 or 1
        end
    end

    if #ak ~= #bk then
        return #ak < #bk and -1 or 1
    end

    return 0
end

function Model.comparePointRevisions(a, b)
    if a.eventKey ~= b.eventKey or a.revision ~= b.revision then
        return "notComparable"
    end

    local order = comparePointContent(a, b)

    if order == 0 then
        return "duplicate"
    end

    local first, second = a, b

    if order > 0 then
        first, second = b, a
    end

    return "conflict", {
        eventKey = a.eventKey,
        revision = a.revision,
        candidates = { first, second },
    }
end
