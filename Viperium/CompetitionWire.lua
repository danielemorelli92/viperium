local _, addon = ...
local Record, Model = addon.RecordWire, addon.CompetitionModel
local Codec = { prefix = "VIPERIUMX1" }
addon.CompetitionWire = Codec
local n, escape, unescape = Record.number, Record.escape, Record.unescape
local max = 4294967295

local function fields(text, separator)
    local values = {}
    for value in (text .. separator):gmatch("([^" .. separator .. "]*)" .. separator) do
        values[#values + 1] = value
    end
    return values
end

function Codec.event(row)
    local rules = {}
    for index, rule in ipairs(row.rules) do
        rules[index] = rule.id .. ":" .. rule.points
    end
    return Record.frames(table.concat({
        "E",
        row.owner,
        row.id,
        row.kind,
        row.created,
        row.start,
        row.duration,
        row.zone,
        row.teams,
        row.minimum,
        row.maximum,
        row.hidden and "1" or "0",
        escape(row.title),
        escape(row.description),
        escape(row.prize),
        table.concat(rules, ","),
    }, "|"))
end

function Codec.entry(row, entry, request)
    return Record.frames(table.concat({
        request and "M" or "L",
        row.owner,
        row.id,
        entry.sequence or 0,
        entry.id,
        entry.actor,
        entry.target,
        entry.at,
        entry.observed,
        entry.zone,
        entry.rule,
        entry.amount,
        entry.delta,
        entry.source,
        escape(entry.reason),
        entry.opponent or "-",
    }, "|"))
end

function Codec.final(row, seal)
    return Record.frames(table.concat({
        "F",
        row.owner,
        row.id,
        seal.at,
        seal.sequence,
        seal.players,
        seal.roster,
        (not row.hidden and seal.winner) or "-",
        escape(row.hidden and "" or seal.reason),
    }, "|"))
end

local function unpackEvent(f, now)
    if #f ~= 16 or (f[12] ~= "0" and f[12] ~= "1") then
        return nil
    end
    local rules = {}
    for _, rule in ipairs(fields(f[16], ",")) do
        local id, points = rule:match("^(%d+):(%d+)$")
        rules[#rules + 1] = { id = n(id), points = n(points) }
    end
    local row = {
        packet = "E",
        owner = f[2],
        id = f[3],
        kind = n(f[4]),
        created = n(f[5]),
        start = n(f[6]),
        duration = n(f[7]),
        zone = n(f[8]),
        teams = n(f[9]),
        minimum = n(f[10]),
        maximum = n(f[11]),
        hidden = f[12] == "1",
        title = unescape(f[13]),
        description = unescape(f[14]),
        prize = unescape(f[15]),
        rules = rules,
    }
    return Model.valid(row, now) and row or nil
end

local function unpackEntry(f, now)
    if #f ~= 16 or (f[16] ~= "-" and not addon.isGUID(f[16])) then
        return nil
    end
    local int = addon.isInteger
    local seq, at, observed, zone, rule = n(f[4]), n(f[8]), n(f[9]), n(f[10]), n(f[11])
    local amount, delta = n(f[12]), #f[13] <= 9 and f[13]:match("^%-?%d+$") and tonumber(f[13])
    local reason = unescape(f[15])
    if
        not int(seq, f[1] == "M" and 0 or 1, f[1] == "M" and 0 or Model.maximumLedger)
        or not addon.isHex(f[5], 16)
        or not addon.isGUID(f[6])
        or not addon.isGUID(f[7])
        or not int(at, 1, now + 120)
        or not int(observed, 1, at)
        or not int(zone, 0, max)
        or not int(rule, 0, max)
        or not int(amount, 0, 1000)
        or not int(delta, -1000000, 1000000)
        or not (f[14] == "N" or f[14] == "M" or f[14] == "C")
        or not addon.CalendarEvent.validText(reason, f[14] == "N" and 0 or 1, 120)
    then
        return nil
    end
    return {
        packet = f[1],
        owner = f[2],
        competition = f[3],
        sequence = seq,
        id = f[5],
        actor = f[6],
        target = f[7],
        at = at,
        observed = observed,
        zone = zone,
        rule = rule,
        amount = amount,
        delta = delta,
        source = f[14],
        reason = reason,
        opponent = f[16] ~= "-" and f[16] or nil,
    }
end

function Codec.unpack(body, now)
    if #body > Record.partSize * Record.maxParts then
        return nil
    end
    local f = fields(body, "|")
    if not addon.isGUID(f[2]) or not addon.isHex(f[3], 16) then
        return nil
    end
    if f[1] == "E" then
        return unpackEvent(f, now)
    elseif f[1] == "L" or f[1] == "M" then
        return unpackEntry(f, now)
    elseif f[1] == "F" and #f == 9 then
        local at, sequence, players, reason = n(f[4]), n(f[5]), n(f[6]), unescape(f[9])
        local winner = f[8] ~= "-" and f[8] or nil
        if
            addon.isInteger(at, 1, now + 120)
            and addon.isInteger(sequence, 0, Model.maximumLedger)
            and addon.isInteger(players, 1, Model.maximumPlayers)
            and addon.isHex(f[7], 16)
            and (not winner or addon.isGUID(winner) or winner:match("^[1-4]$"))
            and addon.CalendarEvent.validText(reason, winner and 1 or 0, 120)
        then
            return {
                packet = "F",
                owner = f[2],
                id = f[3],
                at = at,
                sequence = sequence,
                players = players,
                roster = f[7],
                winner = winner,
                reason = reason,
            }
        end
    end
end

function Codec.action(lead, row, suffix)
    return lead .. "|" .. row.owner .. "|" .. row.id .. "|" .. suffix
end

function Codec.decodeAction(text, now)
    local lead, owner, id, payload = text:match("^([JPNARX])|([^|]+)|([^|]+)|(.+)$")
    if not addon.isGUID(owner) or not addon.isHex(id, 16) then
        return nil
    end
    local row = { owner = owner, id = id }
    if lead == "J" or lead == "P" then
        if lead == "P" then
            row.target, payload = payload:match("^([^|]+)|(.+)$")
            if not addon.isGUID(row.target) then
                return nil
            end
        end
        local team, stamp, revision = payload:match("^(%d)|(%d+)|(%d+)$")
        row.team, row.at, row.revision = n(team), n(stamp), n(revision)
        if
            not addon.isInteger(row.team, 0, 4)
            or not addon.isInteger(row.at, 1, now + 120)
            or not addon.isInteger(row.revision, 1, max)
        then
            return nil
        end
    elseif lead == "X" then
        row.at = n(payload)
        if not addon.isInteger(row.at, 1, now + 120) then
            return nil
        end
    elseif lead == "A" or lead == "R" then
        if not addon.isHex(payload, 16) then
            return nil
        end
        row.entry = payload
    elseif lead == "N" then
        local key, target, zone, stamp = payload:match("^([^|]+)|(%d+)|(%d+)|(%d+)$")
        row.entry, row.rule, row.zone, row.at = key, n(target), n(zone), n(stamp)
        if
            not addon.isHex(key, 16)
            or not addon.isInteger(row.rule, 1, max)
            or not addon.isInteger(row.zone, 1, max)
            or not addon.isInteger(row.at, 1, now + 120)
        then
            return nil
        end
    end
    return lead, row
end
