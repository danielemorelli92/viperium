local _, addon = ...
local Records, Date = addon.RecordWire, addon.CalendarDate
local Wire, Service = addon.RecruitWire, addon.Recruiting
-- What the messages yield by zone, hour and weekday (owner, 2026-12-31): who sent
-- the message counts, not who then invited. Each client counts its own: the messages
-- it sent, the whispers it received and the members who came with its recruiter, with
-- their level. One record for each day in Rome and each member, in campaigns and
-- alone. Only counts, and no name of who answered.
--
-- A record is whole and has one author, so the last one holds. Who leads the guild
-- receives them through the durable outbox.

-- Seconds between two records of the same day to who reads them.
local EVERY = 120
local LIMIT = 4000
Wire.band = 3

--- The day of a moment in Rome, since 1970-01-01, and its band of three hours, 0 to 7.
function Service.slot(at)
    local rome = Date.toRome(at)
    return math.floor(rome / 86400), math.floor(rome % 86400 / (Wire.band * 3600))
end

--- { [day:guid] = { day, author, at, cells = { [map.band] = { sent, replies,
--- entered, levels = { ... } } } } }
function Service:yields(create)
    return self:table("yields", create) or {}
end

local function keep(yields, key, row)
    if not yields[key] and addon.count(yields) >= LIMIT then
        local oldest
        for other, entry in pairs(yields) do
            if not oldest or entry.day < yields[oldest].day then
                oldest = other
            end
        end
        yields[oldest] = nil
    end
    yields[key] = row
end

--- Counts `amount` of one kind ("sent", "replies" or "entered") for a message sent
--- in `map` around `at`. `level` is the one of who entered.
function Service:tally(kind, map, at, amount, level)
    local now, author = self.core.platform:serverTime(), self.core.character
    if not now or not addon.isInteger(map, 1, 1000000) then
        return
    end
    local day, band = Service.slot(at)
    local yields, key = self:yields(true), day .. ":" .. author
    local row = yields[key]
    if not row then
        row = { day = day, author = author, at = now, cells = {} }
        keep(yields, key, row)
    end
    local place = map .. "." .. band
    local cell = row.cells[place] or { sent = 0, replies = 0, entered = 0, levels = {} }
    row.cells[place] = cell
    cell[kind] = math.max(0, cell[kind] + amount)
    if level then
        cell.levels[#cell.levels + 1] = level
    end
    -- Two changes in one second: the later one must be newer.
    row.at, row.due = math.max(now, row.at + 1), true
end

function Wire.packYield(row)
    local parts = {}
    for place, cell in pairs(row.cells) do
        parts[#parts + 1] = ("%s.%d.%d.%d.%s"):format(
            place,
            math.min(9999, cell.sent),
            math.min(9999, cell.replies),
            math.min(9999, cell.entered),
            #cell.levels > 0 and table.concat(cell.levels, "-") or "-"
        )
    end
    table.sort(parts)
    return ("Y|%d|%s|%d|%s"):format(row.day, row.author, row.at, table.concat(parts, "|"))
end

local function number(text, minimum, maximum)
    local value = Records.number(text)
    return addon.isInteger(value, minimum, maximum) and value or nil
end

function Wire.unpackYield(body)
    local day, author, at, rest = body:match("^Y|(%d+)|([^|]+)|(%d+)|(.+)$")
    local row = { day = number(day, 1, 60000), at = number(at, 1, 4294967295), cells = {} }
    if not row.day or not row.at or not addon.isGUID(author) then
        return nil
    end
    row.author = author
    for part in (rest .. "|"):gmatch("([^|]*)|") do
        local map, band, sent, replies, entered, list =
            part:match("^(%d+)%.(%d)%.(%d+)%.(%d+)%.(%d+)%.([%d%-]+)$")
        map, band = number(map, 1, 1000000), number(band, 0, 7)
        local cell = {
            sent = number(sent, 0, 9999),
            replies = number(replies, 0, 9999),
            entered = number(entered, 0, 9999),
            levels = {},
        }
        if not map or not band or not cell.sent or not cell.replies or not cell.entered then
            return nil
        end
        for text in list:gmatch("%d+") do
            local level = number(text, 1, 255)
            if not level or #cell.levels >= cell.entered then
                return nil
            end
            cell.levels[#cell.levels + 1] = level
        end
        row.cells[map .. "." .. band] = cell
    end
    return row
end

--- A record of its own author, for who leads the guild.
function Service:acceptYield(row, sender)
    local at = self.core.platform:serverTime()
    if not row or not at or row.author ~= sender or not self:directs() or row.at > at + 300 then
        return
    end
    local yields, key = self:yields(true), row.day .. ":" .. sender
    if not yields[key] or yields[key].at < row.at then
        keep(yields, key, row)
    end
end

function Service:tickYields(now)
    if now < (self.yieldAt or 0) then
        return
    end
    self.yieldAt = now + EVERY
    for key, row in pairs(self:yields()) do
        if row.due and row.author == self.core.character then
            row.due = nil
            local frames = Records.frames(Wire.packYield(row), Wire.maxParts)
            for guid in pairs(self.core.roster.members) do
                if guid ~= self.core.character and self:directs(guid) then
                    self.outbox:enqueue(frames, guid, "yield" .. key)
                end
            end
        end
    end
end
