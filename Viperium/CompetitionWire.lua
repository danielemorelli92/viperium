local _, addon = ...
local Record, Model = addon.RecordWire, addon.CompetitionModel
local Codec = { prefix = "VIPERIUMX1", maxParts = 18 }
Codec.appliedEvent = "competition_sync_applied"
addon.CompetitionWire = Codec
local n, escape, unescape = Record.number, Record.escape, Record.unescape
local max = 4294967295
local Scaglie = addon.Scaglie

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
    local body = table.concat({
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
    }, "|")
    body = row.creatureDrops and body .. "|D" or body
    local prizes = Scaglie.encode(row.prizes)
    return Record.frames(prizes and body .. "|" .. prizes or body, Codec.maxParts)
end

-- An organizer revision ("V") carries only the editable fields and a revision
-- number, with the teams and the level range at the end, followed by the
-- optional Scaglie prizes.
function Codec.revision(row)
    local rules = {}
    for index, rule in ipairs(row.rules) do
        rules[index] = rule.id .. ":" .. rule.points
    end
    local parts = {
        "V",
        row.owner,
        row.id,
        row.revision,
        row.edited,
        row.start,
        row.duration,
        row.zone,
        row.hidden and "1" or "0",
        row.creatureDrops and "1" or "0",
        escape(row.title),
        escape(row.description),
        escape(row.prize),
        table.concat(rules, ","),
        row.teams,
        row.minimum,
        row.maximum,
    }
    parts[#parts + 1] = Scaglie.encode(row.prizes)
    return Record.frames(table.concat(parts, "|"), Codec.maxParts)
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

function Codec.archive(result)
    local rows = {}
    for guid, member in pairs(result.participants) do
        local presence = member.attended == nil and "?" or (member.attended and "1" or "0")
        rows[#rows + 1] = ("%s:%d%d%s"):format(guid, member.team, member.won and 1 or 0, presence)
    end
    table.sort(rows)
    local id = result.id:match(":(%x+)$")
    local parts = {
        "Z",
        result.owner,
        id,
        result.at,
        result.competitionKind,
        result.teams,
        escape(result.title),
        table.concat(rows, ","),
    }
    -- Optional Scaglie awards: GUID, place and amount of each credited member.
    local awards = {}
    for guid, award in pairs(result.scaglie or {}) do
        awards[#awards + 1] = ("%s:%d:%d"):format(guid, award.place, award.amount)
    end
    if #awards > 0 then
        table.sort(awards)
        parts[#parts + 1] = table.concat(awards, ",")
    end
    return Record.frames(table.concat(parts, "|"), Codec.maxParts)
end

local function unpackAwards(text, participants)
    local awards = {}
    for _, entry in ipairs(fields(text, ",")) do
        local guid, place, amount = entry:match("^([^:]+):(%d):(%d+)$")
        place, amount = tonumber(place), amount and #amount <= 5 and tonumber(amount)
        if
            not guid
            or not participants[guid]
            or awards[guid]
            or not addon.isInteger(place, 1, Scaglie.places)
            or not addon.isInteger(amount, 1, Scaglie.maximum)
        then
            return nil
        end
        awards[guid] = { place = place, amount = amount }
    end
    return awards
end

local function unpackArchive(f, now)
    local at, kind, teams, title = n(f[4]), n(f[5]), n(f[6]), unescape(f[7])
    local int = addon.isInteger
    if
        not int(at, 1, now + 120)
        or not int(kind, 1, #Model.kinds)
        or not int(teams, 0, 4)
        or teams == 1
        or not addon.CalendarEvent.validText(title, 1, 60)
    then
        return nil
    end
    local participants, count = {}, 0
    for _, entry in ipairs(fields(f[8], ",")) do
        local guid, team, won, presence = entry:match("^([^:]+):(%d)([01])([01?])$")
        team = tonumber(team)
        count = count + 1
        if
            not addon.isGUID(guid)
            or participants[guid]
            or count > Model.maximumPlayers
            or not int(team, teams > 0 and 1 or 0, teams)
        then
            return nil
        end
        participants[guid] = { team = team, won = won == "1" }
        if presence ~= "?" then
            participants[guid].attended = presence == "1"
        end
    end
    local awards = f[9] and unpackAwards(f[9], participants)
    if f[9] and not awards then
        return nil
    end
    return {
        packet = "Z",
        owner = f[2],
        id = f[2] .. ":" .. f[3],
        at = at,
        kind = "competition",
        competitionKind = kind,
        title = title,
        hidden = false,
        teams = teams,
        participants = participants,
        scaglie = awards,
    }
end

-- Optional trailing fields of an event after the rules: "D" (creature drops)
-- and then the Scaglie prizes. Returns the drop flag and the prizes, or false.
local function eventTail(f)
    local index, drops, prizes = 17, nil, nil
    if f[index] == "D" then
        drops, index = true, index + 1
    end
    if f[index] then
        prizes, index = Scaglie.decode(f[index]), index + 1
        if not prizes then
            return false
        end
    end
    if f[index] then
        return false
    end
    return true, drops, prizes
end

local function unpackEvent(f, now)
    local ok, drops, prizes = eventTail(f)
    if #f < 16 or not ok or (f[12] ~= "0" and f[12] ~= "1") then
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
        creatureDrops = drops,
        title = unescape(f[13]),
        description = unescape(f[14]),
        prize = unescape(f[15]),
        prizes = prizes,
        rules = rules,
    }
    return Model.valid(row, now) and row or nil
end

local function unpackRevision(f, now)
    local int = addon.isInteger
    local revision, edited, start, duration, zone = n(f[4]), n(f[5]), n(f[6]), n(f[7]), n(f[8])
    local teams, minimum, maximum = n(f[15]), n(f[16]), n(f[17])
    local prizes = f[18] and Scaglie.decode(f[18])
    if
        (#f ~= 17 and #f ~= 18)
        or prizes == false
        or not int(teams, 0, 4)
        or teams == 1
        or not int(minimum, 0, 255)
        or not int(maximum, 0, 255)
        or (maximum > 0 and maximum < minimum)
        or not int(revision, 1, max)
        or not int(edited, 1, now + 120)
        or not int(start, 1, max)
        or not int(duration, 5, 1440)
        or not int(zone, 1, max)
        or (f[9] ~= "0" and f[9] ~= "1")
        or (f[10] ~= "0" and f[10] ~= "1")
    then
        return nil
    end
    local rules = {}
    for _, rule in ipairs(fields(f[14], ",")) do
        local id, points = rule:match("^(%d+):(%d+)$")
        rules[#rules + 1] = { id = n(id), points = n(points) }
    end
    local row = {
        packet = "V",
        owner = f[2],
        id = f[3],
        revision = revision,
        edited = edited,
        start = start,
        duration = duration,
        zone = zone,
        hidden = f[9] == "1",
        creatureDrops = f[10] == "1" or nil,
        title = unescape(f[11]),
        description = unescape(f[12]),
        prize = unescape(f[13]),
        rules = rules,
        teams = teams,
        minimum = minimum,
        maximum = maximum,
        prizes = prizes or nil,
    }
    local text = addon.CalendarEvent.validText
    if
        not text(row.title, 1, 60)
        or not text(row.description, 0, 200)
        or not text(row.prize, 0, 80)
        or (row.hidden and row.prizes)
        or not Model.validRules(rules, nil)
    then
        return nil
    end
    return row
end

local function unpackEntry(f, now)
    if #f ~= 16 or (f[16] ~= "-" and not addon.isGUID(f[16])) then
        return nil
    end
    local int = addon.isInteger
    local seq, at, observed, zone, rule = n(f[4]), n(f[8]), n(f[9]), n(f[10]), n(f[11])
    local amount, delta = n(f[12]), #f[13] <= 9 and f[13]:match("^%-?%d+$") and tonumber(f[13])
    local reason = unescape(f[15])
    local native = f[14] == "N" or f[14] == "D"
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
        or not (native or f[14] == "M" or f[14] == "C")
        or not addon.CalendarEvent.validText(reason, native and 0 or 1, 120)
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
    if #body > Record.partSize * Codec.maxParts then
        return nil
    end
    local marker = body:sub(1, 2)
    if marker == "T|" or marker == "U|" or marker == "I|" then
        return addon.TournamentWire.unpack(body, now)
    end
    local f = fields(body, "|")
    if not addon.isGUID(f[2]) or not addon.isHex(f[3], 16) then
        return nil
    end
    if f[1] == "E" then
        return unpackEvent(f, now)
    elseif f[1] == "V" then
        return unpackRevision(f, now)
    elseif f[1] == "Z" and (#f == 8 or #f == 9) then
        return unpackArchive(f, now)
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

function Codec.gain(row, entry)
    return Codec.action("G", row, ("%s|%s|%d|%d"):format(entry.id, entry.target, entry.at, entry.delta))
end

function Codec.decodeAction(text, now)
    if text == "Y" then
        return "Y"
    end
    if text == "K" then
        return "K"
    elseif text:sub(1, 2) == "K|" or text:sub(1, 2) == "I|" then
        local owner, id = addon.TournamentModel.source(text:sub(3))
        if owner then
            return text:sub(1, 1), { owner = owner, id = id }
        end
        return nil
    end
    local lead, owner, id, payload = text:match("^([JPNARXGQ])|([^|]+)|([^|]+)|(.+)$")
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
    elseif lead == "Q" then
        -- A departure: sent by the member, or relayed by the organizer.
        local target, stamp, revision = payload:match("^([^|]+)|(%d+)|(%d+)$")
        row.target, row.at, row.revision = target, n(stamp), n(revision)
        if
            not addon.isGUID(target)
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
    elseif lead == "G" then
        local entry, target, stamp, points = payload:match("^([^|]+)|([^|]+)|(%d+)|(%d+)$")
        row.entry, row.target, row.at, row.points = entry, target, n(stamp), n(points)
        if
            not addon.isHex(entry, 16)
            or not addon.isGUID(target)
            or not addon.isInteger(row.at, 1, now + 120)
            or not addon.isInteger(row.points, 1, 1000000)
        then
            return nil
        end
    elseif lead == "N" then
        if payload:sub(-2) == "|D" then
            row.creatureDrop, payload = true, payload:sub(1, -3)
        end
        local key, target, zone, stamp = payload:match("^([^|]+)|(%d+)|(%d+)|(%d+)$")
        local amount
        if not key then
            key, target, zone, stamp, amount = payload:match("^([^|]+)|(%d+)|(%d+)|(%d+)|(%d+)$")
        end
        row.entry, row.rule, row.zone, row.at = key, n(target), n(zone), n(stamp)
        row.amount = amount and n(amount)
        if
            not addon.isHex(key, 16)
            or not addon.isInteger(row.rule, 1, max)
            or not addon.isInteger(row.zone, 1, max)
            or not addon.isInteger(row.at, 1, now + 120)
            or (amount and not addon.isInteger(row.amount, 1, 1000))
            or (row.creatureDrop and not row.amount)
        then
            return nil
        end
    end
    return lead, row
end
