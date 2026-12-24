local _, addon = ...
local Model, Record = addon.TournamentModel, addon.RecordWire
local Codec = {}
addon.TournamentWire = Codec

local function fields(body)
    local result = {}
    for value in (body .. "|"):gmatch("([^|]*)|") do
        result[#result + 1] = value
    end
    return result
end

local function packMap(map)
    local entries = {}
    for key, value in pairs(map) do
        entries[#entries + 1] = ("%s:%d"):format(key, value)
    end
    table.sort(entries)
    return table.concat(entries, ",")
end

local function unpackMap(body)
    local map = {}
    if body ~= "" then
        for entry in (body .. ","):gmatch("([^,]*),") do
            local key, number = entry:match("^([^:]+):(-?%d+)$")
            if not key or #number > 10 or map[key] then
                return nil
            end
            map[key] = tonumber(number)
        end
    end
    return map
end

-- Team places as one digit per scored member, in member order; 0 is none.
local function packPlaces(places, scores)
    local order, digits = {}, {}
    for guid in pairs(scores) do
        order[#order + 1] = guid
    end
    table.sort(order)
    for index, guid in ipairs(order) do
        digits[index] = places[guid] or 0
    end
    return table.concat(digits)
end

local function unpackPlaces(body, scores)
    local order, places = {}, {}
    for guid in pairs(scores) do
        order[#order + 1] = guid
    end
    table.sort(order)
    if #body ~= #order or not body:match("^[0-4]+$") then
        return nil
    end
    for index, guid in ipairs(order) do
        local place = tonumber(body:sub(index, index))
        places[guid] = place > 0 and place or nil
    end
    return places
end

-- A header may end with the optional Scaglie prizes of the first places and
-- "P" when stages give points by place.
function Codec.headerBody(row)
    local parts = {
        "T",
        row.owner,
        row.id,
        row.revision,
        row.first,
        row.finish,
        row.closed or 0,
        Record.escape(row.title),
        packMap(row.stages),
    }
    parts[#parts + 1] = addon.Scaglie.encode(row.prizes)
    if row.placement then
        parts[#parts + 1] = "P"
    end
    return table.concat(parts, "|")
end

function Codec.header(row)
    return Record.frames(Codec.headerBody(row), addon.CompetitionWire.maxParts)
end

-- A stage that counts double or holds team places ends with one more field:
-- "1" or "2", then the places.
function Codec.stageBody(row)
    local parts = {
        "U",
        row.owner,
        row.id,
        row.tournament,
        row.revision,
        row.start,
        row.confirmed and 1 or Model.voids[row.void] or 0,
        Record.escape(row.title),
        row.source or "-",
        packMap(row.scores),
        row.hidden and 1 or 0,
    }
    if row.double or row.places then
        parts[#parts + 1] = (row.double and "2" or "1")
            .. (row.places and packPlaces(row.places, row.scores) or "")
    end
    return table.concat(parts, "|")
end

function Codec.stage(row)
    return Record.frames(Codec.stageBody(row), addon.CompetitionWire.maxParts)
end

function Codec.archive(row)
    local parts = { "I", row.id, row.start, packMap(row.tournamentScores) }
    if row.tournamentPlaces then
        parts[#parts + 1] = packPlaces(row.tournamentPlaces, row.tournamentScores)
    end
    return Record.frames(table.concat(parts, "|"), addon.CompetitionWire.maxParts)
end

function Codec.unpack(body, now)
    local f, n = fields(body), Record.number
    if f[1] == "I" and (#f == 4 or #f == 5) then
        local owner, id = Model.source(f[2])
        local start, scores = n(f[3]), unpackMap(f[4])
        if owner and addon.isInteger(start, 1, now) and Model.validScores(scores) then
            local places = f[5] and unpackPlaces(f[5], scores)
            if f[5] and not places then
                return nil
            end
            return {
                packet = "I",
                owner = owner,
                id = id,
                start = start,
                scores = scores,
                places = places,
            }
        end
    elseif f[1] == "T" and #f >= 9 and #f <= 11 then
        local closed = n(f[7])
        local placement = #f > 9 and f[#f] == "P" or nil
        if placement then
            f[#f] = nil
        end
        if #f == 11 then
            return nil
        end
        local prizes = f[10] and addon.Scaglie.decode(f[10])
        if prizes == false then
            return nil
        end
        local row = {
            packet = "T",
            owner = f[2],
            id = f[3],
            revision = n(f[4]),
            first = n(f[5]),
            finish = n(f[6]),
            closed = closed ~= 0 and closed or nil,
            title = Record.unescape(f[8]),
            stages = unpackMap(f[9]),
            prizes = prizes or nil,
            placement = placement,
        }
        return closed and Model.validHeader(row, now) and row or nil
    elseif
        f[1] == "U"
        and (#f == 11 or #f == 12)
        and f[7]:match("^[0-3]$")
        and (f[11] == "0" or f[11] == "1")
    then
        local void, places
        local scores, extra = unpackMap(f[10]), f[12]
        if extra then
            -- "1" alone says nothing: senders omit it.
            if not Model.validScores(scores) or not extra:match("^[12]") or extra == "1" then
                return nil
            end
            if #extra > 1 then
                places = unpackPlaces(extra:sub(2), scores)
                if not places then
                    return nil
                end
            end
        end
        for name, digit in pairs(Model.voids) do
            if f[7] == tostring(digit) then
                void = name
            end
        end
        local row = {
            packet = "U",
            owner = f[2],
            id = f[3],
            tournament = f[4],
            revision = n(f[5]),
            start = n(f[6]),
            confirmed = f[7] == "1",
            title = Record.unescape(f[8]),
            source = f[9] ~= "-" and f[9] or nil,
            scores = scores,
            places = places,
            double = extra and extra:sub(1, 1) == "2" or nil,
            void = void,
            hidden = f[11] == "1" or nil,
        }
        return Model.validStage(row) and row or nil
    end
end
