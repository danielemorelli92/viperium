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

function Codec.header(row)
    return Record.frames(
        table.concat({
            "T",
            row.owner,
            row.id,
            row.revision,
            row.first,
            row.finish,
            row.closed or 0,
            Record.escape(row.title),
            packMap(row.stages),
        }, "|"),
        addon.CompetitionWire.maxParts
    )
end

function Codec.stage(row)
    return Record.frames(
        table.concat({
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
        }, "|"),
        addon.CompetitionWire.maxParts
    )
end

function Codec.archive(row)
    return Record.frames(
        table.concat({ "I", row.id, row.start, packMap(row.tournamentScores) }, "|"),
        addon.CompetitionWire.maxParts
    )
end

function Codec.unpack(body, now)
    local f, n = fields(body), Record.number
    if f[1] == "I" and #f == 4 then
        local owner, id = Model.source(f[2])
        local start, scores = n(f[3]), unpackMap(f[4])
        if owner and addon.isInteger(start, 1, now) and Model.validScores(scores) then
            return { packet = "I", owner = owner, id = id, start = start, scores = scores }
        end
    elseif f[1] == "T" and #f == 9 then
        local closed = n(f[7])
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
        }
        return closed and Model.validHeader(row, now) and row or nil
    elseif f[1] == "U" and #f == 11 and f[7]:match("^[0-3]$") and (f[11] == "0" or f[11] == "1") then
        local void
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
            scores = unpackMap(f[10]),
            void = void,
            hidden = f[11] == "1" or nil,
        }
        return Model.validStage(row) and row or nil
    end
end
