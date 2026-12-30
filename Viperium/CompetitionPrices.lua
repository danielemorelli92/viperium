local _, addon = ...
-- "Cambia i punti": what a rule of a closed race is worth after the
-- administrator or the guild leader changes it, for the whole guild (owner,
-- 2026-12-29). Only the total points change, never the places or the prizes.
--
-- Saved as `guild.pointPrices`, id -> row:
--   { id, kind = "C", key, rule, points, at, actor }
-- with one row for each rule of a race: the latest change. The id says all of
-- the row, so two clients with the same ids hold the same prices. Who was away
-- receives them as the decisions of Adjustments.lua, with letters of their own
-- because earlier versions refuse what they do not know in those packets.
local Record, Model, Adjustments = addon.RecordWire, addon.CompetitionModel, addon.Adjustments
local Prices = setmetatable({}, { __index = Adjustments })
Prices.__index = Prices
addon.CompetitionPrices = Prices

Prices.field, Prices.summaryLead, Prices.requestLead = "pointPrices", "V", "W"

local int, max = addon.isInteger, 4294967295

function Prices.new(competitions)
    return setmetatable(Adjustments.new(competitions), Prices)
end

--- What changed in a race: the points of each rule and the latest change, or
--- nil when nothing did.
function Prices.of(guild, key)
    local points, latest
    for _, row in pairs(guild and guild.pointPrices or {}) do
        if row.key == key then
            points = points or {}
            points[row.rule] = row.points
            if not latest or row.at > latest.at then
                latest = row
            end
        end
    end
    return points, latest
end

--- The points of a result with the prices of its race, from `Prices.of`.
--- What was written out of the rules stays as it is.
function Prices.worth(points, entry)
    local own = points and entry.source ~= "C" and points[entry.rule]
    return own and entry.amount * own or entry.originalDelta
end

-- Wire: "H" and 5 fields for each price.
local fieldCount = 5

function Prices.encodeRow(row)
    return table.concat({ row.key, row.rule, row.points, row.at, row.actor }, "|")
end

local function identify(row)
    row.kind, row.id = "C", addon.sha256(Prices.encodeRow(row)):sub(1, 16)
    return row
end

function Prices.encode(rows)
    local parts = { "H" }
    for index, row in ipairs(rows) do
        parts[index + 1] = Prices.encodeRow(row)
    end
    return Record.frames(table.concat(parts, "|"), addon.CompetitionWire.maxParts)
end

function Prices.decode(body, now)
    local f, rows = addon.fields(body, "|"), {}
    if #f == 1 or (#f - 1) % fieldCount ~= 0 then
        return nil
    end
    for first = 1, #f - 1, fieldCount do
        local row = {
            key = f[first + 1],
            rule = Record.number(f[first + 2]),
            points = Record.number(f[first + 3]),
            at = Record.number(f[first + 4]),
            actor = f[first + 5],
        }
        if
            not addon.TournamentModel.source(row.key)
            or not int(row.rule, 1, max)
            or not int(row.points, 1, Model.maximumRulePoints)
            or not int(row.at, 1, now + 120)
            or not addon.isGUID(row.actor)
        then
            return nil
        end
        rows[#rows + 1] = identify(row)
    end
    return { packet = "H", rows = rows }
end

-- Everybody keeps the same one of two changes made in the same second.
local function newer(a, b)
    return a.at > b.at or (a.at == b.at and a.id > b.id)
end

function Prices:latest(key, rule)
    for _, row in pairs(self:data() or {}) do
        if row.key == key and row.rule == rule then
            return row
        end
    end
end

--- Keeps a price unless a later one is here. Returns whether it did.
function Prices:store(row)
    local held = self:latest(row.key, row.rule)
    if held and not newer(row, held) then
        return false
    end
    local rows = self:data(true)
    if held then
        rows[held.id] = nil
    elseif addon.count(rows) >= Prices.limit then
        return false
    end
    rows[row.id] = row
    self.sum, self.core.guild.pointTotals = nil, nil
    return true
end

--- Takes the prices sent by `actor`, live or in answer to a request.
function Prices:accept(packet, actor, channel)
    if not self.competitions:ready() or not self:allows(actor) then
        return false
    end
    local accepted = false
    for _, row in ipairs(packet.rows) do
        if not self:refuses(row) and self:store(row) then
            accepted = true
        end
    end
    if accepted then
        addon.AwardLog.touch(self.core)
    end
    if channel == "WHISPER" then
        self:pulled(actor, #packet.rows)
    end
    return accepted
end

--- Changes a price for the guild. Returns whether it was saved.
function Prices:change(key, rule, points)
    local at, _, latest = self.core.platform:serverTime(), Prices.of(self.core.guild, key)
    local transport = self.competitions.transport
    if not at or not transport.outbox:canEnqueue(1) then
        return false
    end
    -- After every change of before, also with a clock a little behind.
    at = latest and math.max(at, latest.at + 1) or at
    local row = identify({ key = key, rule = rule, points = points, at = at, actor = self.core.character })
    if not self:accept({ rows = { row } }, self.core.character, "GUILD") then
        return false
    end
    transport:enqueue(Prices.encode({ row }))
    return true
end

--- Until 3.45 a change stayed on the computer of who made it. Those of who may
--- still make one become changes for the guild, the others are dropped.
function Prices:migrate()
    local guild = self.core.guild
    for key, history in pairs(guild.pointRevisions or {}) do
        for _, change in ipairs(history) do
            local row = {
                key = key,
                rule = change.rule,
                points = change.points,
                at = change.at,
                actor = change.actor,
            }
            if self:allows(row.actor) and not self:refuses({ kind = "C", key = key }) then
                self:store(identify(row))
            end
        end
    end
    if guild.pointRevisions then
        guild.pointRevisions, guild.pointTotals = nil, nil
        addon.AwardLog.touch(self.core)
    end
end
