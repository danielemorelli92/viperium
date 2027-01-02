local _, addon = ...
-- What the clients tell each other of the rosters, one record for each message:
--   W|…  a member's own word: the evenings, and the rosters asked for or left
--   R|…  a roster with what the officers decided on each member
--   L|…  which roster each raid of the calendar belongs to
-- and, from the version with one roster for all, S| and O|, which are still read.
-- A roster of forty needs short rows: a member is the last eight digits of the
-- GUID and a moment counts from when the roster was made, in base 36.
-- What follows the last field of a message, or of one of its rows, is of a version to
-- come: it is left aside, so that who has not updated yet reads the rest.
local Records, Week = addon.RecordWire, addon.RosterWeek
local Codec = { prefix = "VIPERIUMRR1", maxParts = 8 }
addon.RosterWire = Codec

-- Rosters one member may say something of, raids one message may place, members an
-- older officer's record could name, letters of a name and who leads.
Codec.mostRosters, Codec.mostLinks, Codec.mostDecided = 12, 12, 40
Codec.longestName, Codec.mostLeads = 40, 3
Codec.kinds = { onyxiasLair = true, barrowDeeps = true, hyjalSummit = true, dungeon = true }
-- Open, closed to new proposals, over.
Codec.states = { o = true, s = true, x = true }
Codec.mostSeats = 40

local digits = "0123456789abcdefghijklmnopqrstuvwxyz"

local function base36(value)
    local text = ""
    repeat
        local rest = value % 36
        text = digits:sub(rest + 1, rest + 1) .. text
        value = math.floor(value / 36)
    until value == 0
    return text
end

local function from36(text)
    return text and #text <= 7 and text:match("^[0-9a-z]+$") and tonumber(text, 36) or nil
end

--- The name of a roster made at a moment by a member: nobody makes two in a second.
function Codec.id(at, guid)
    return base36(at) .. "-" .. Codec.short(guid)
end

--- When a roster was made, nil for what is not the name of one.
function Codec.born(id)
    local at, maker = tostring(id or ""):match("^([0-9a-z]+)%-(%x+)$")
    return maker and #maker == 8 and from36(at) or nil
end

function Codec.short(guid)
    return guid:match("%x+$"):sub(-8):upper()
end

function Codec.validRoles(roles)
    if type(roles) ~= "string" or #roles > 3 or roles:find("[^THD]") then
        return false
    end
    for index = 2, #roles do
        if roles:sub(1, index - 1):find(roles:sub(index, index), 1, true) then
            return false
        end
    end
    return true
end

local function each(list)
    return (list .. ","):gmatch("([^,]*),")
end

-- The fields of a message, or of a row, whatever follows them.
local function fields(text, mark, pattern)
    return (text .. mark):match(pattern .. mark)
end

local function moments(now)
    return function(value)
        return value and value >= 0 and value <= now + 120 and value or nil
    end
end

-- A member's word --------------------------------------------------------------------

-- W|changed|roles|usual|from|till|sure|day,…|roster,…
--   day     20089+  20090-  20091+42:46
--   roster  <id>:<left>:<asked>, both in base 36, 0 for never

function Codec.word(word)
    local days, rosters = {}, {}
    for day, own in pairs(word.days) do
        days[#days + 1] = ("%d%s%s"):format(
            day,
            own.free and "+" or "-",
            own.from and ("%d:%d"):format(own.from, own.till) or ""
        )
    end
    for id, row in pairs(word.rosters) do
        rosters[#rosters + 1] = table.concat({ id, base36(row.left), base36(row.asked) }, ":")
    end
    table.sort(days)
    table.sort(rosters)
    return table.concat({
        "W",
        ("%d"):format(word.changed),
        word.roles,
        ("%d"):format(word.usual),
        ("%d"):format(word.from),
        ("%d"):format(word.till),
        ("%d"):format(word.sure),
        table.concat(days, ","),
        table.concat(rosters, ","),
    }, "|")
end

local function unpackDays(text, today)
    local days, count = {}, 0
    for part in each(text) do
        if part ~= "" then
            local day, sign, hours = part:match("^(%d+)([+-])(.*)$")
            day, count = Records.number(day), count + 1
            if not day or count > 14 or days[day] or day < today - 30 or day > today + 30 then
                return nil
            end
            local own = { free = sign == "+" }
            if hours ~= "" then
                local from, till = hours:match("^(%d%d?):(%d%d?)$")
                own.from, own.till = tonumber(from), tonumber(till)
                if not own.free or not Week.validHours(own.from, own.till) then
                    return nil
                end
            end
            days[day] = own
        end
    end
    return days
end

local function unpackRosters(text, moment)
    local rosters, count = {}, 0
    for part in each(text) do
        if part ~= "" then
            local id, left, asked = fields(part, ":", "^([%w%-]+):(%w+):(%w+)")
            left, asked, count = moment(from36(left)), moment(from36(asked)), count + 1
            if not left or not asked or not Codec.born(id) or count > Codec.mostRosters or rosters[id] then
                return nil
            end
            rosters[id] = { left = left, asked = asked }
        end
    end
    return rosters
end

local function unpackWord(body, now)
    local moment, today = moments(now), Week.today(now)
    local changed, roles, usual, from, till, sure, days, rosters =
        fields(body, "|", "^W|(%d+)|(%a*)|(%d+)|(%d+)|(%d+)|(%d+)|([^|]*)|([^|]*)")
    changed = moment(Records.number(changed))
    usual, from, till, sure =
        Records.number(usual), Records.number(from), Records.number(till), Records.number(sure)
    if
        not changed
        or changed < 1
        or not Codec.validRoles(roles)
        or not addon.isInteger(usual, 0, 127)
        or not Week.validHours(from, till)
        or not addon.isInteger(sure, 0, today + 30)
    then
        return nil
    end
    days, rosters = unpackDays(days, today), unpackRosters(rosters, moment)
    return days
        and rosters
        and {
            kind = "W",
            changed = changed,
            roles = roles,
            usual = usual,
            from = from,
            till = till,
            sure = sure,
            days = days,
            rosters = rosters,
        }
end

-- A roster ---------------------------------------------------------------------------

-- R|id|changed|kind|T:H:D|state|leads|name|rows
--   row  <eight digits><sign><seconds from the birth>: + T H D let in, with the
--        role when it is known; - set aside; ? t h d asked to come in; x left, or took
--        it back

--- What a roster is, without its members: of two at the same moment the same one is
--- kept by everybody.
function Codec.definition(roster)
    local leads = {}
    for index, guid in ipairs(roster.leads) do
        leads[index] = Codec.short(guid)
    end
    return table.concat({
        roster.kind,
        ("%d:%d:%d"):format(roster.seats.T, roster.seats.H, roster.seats.D),
        roster.state,
        table.concat(leads, ","),
        Records.escape(roster.name),
    }, "|")
end

-- The rows in the order they are given up where there is no room: first who is in.
local function rowsOf(roster)
    local born, rows = Codec.born(roster.id), {}
    for guid, row in pairs(roster.decisions) do
        rows[#rows + 1] = {
            rank = row.inside and 1 or 3,
            at = row.at,
            guid = guid,
            sign = row.inside and (row.role or "+") or "-",
        }
    end
    for guid, row in pairs(roster.asks) do
        rows[#rows + 1] = { rank = 2, at = row.at, guid = guid, sign = row.role and row.role:lower() or "?" }
    end
    for guid, at in pairs(roster.gone) do
        rows[#rows + 1] = { rank = 4, at = at, guid = guid, sign = "x" }
    end
    table.sort(rows, function(a, b)
        if a.rank ~= b.rank then
            return a.rank < b.rank
        elseif a.at ~= b.at then
            return a.at > b.at
        end
        return a.guid < b.guid
    end)
    for index, row in ipairs(rows) do
        rows[index] = Codec.short(row.guid) .. row.sign .. base36(math.max(0, row.at - born))
    end
    return rows
end

--- { id, changed, kind, seats, state, leads, name, decisions, asks, gone } as a message.
function Codec.roster(roster)
    local head = ("R|%s|%s|%s|"):format(roster.id, base36(roster.changed), Codec.definition(roster))
    local room, rows, kept = Codec.maxParts * Records.partSize - #head, rowsOf(roster), {}
    for index, row in ipairs(rows) do
        room = room - #row - 1
        if room < 0 then
            break
        end
        kept[index] = row
    end
    return head .. table.concat(kept, ",")
end

local function unpackSeats(text)
    local tanks, healers, damage = text:match("^(%d%d?):(%d%d?):(%d%d?)$")
    local seats = { T = tonumber(tanks), H = tonumber(healers), D = tonumber(damage) }
    local total = tanks and seats.T + seats.H + seats.D or 0
    return total >= 1 and total <= Codec.mostSeats and seats or nil
end

function Codec.validName(name)
    return addon.CalendarEvent.validText(name, 1, Codec.longestName)
end

local function unpackRoster(body, now)
    local moment = moments(now)
    local id, changed, kind, seats, state, leads, name, rows =
        fields(body, "|", "^R|([%w%-]+)|(%w+)|(%a+)|([%d:]+)|(%a)|([%x,]*)|([^|]+)|([%w,:+?%-]*)")
    local born = moment(Codec.born(id))
    changed, seats = moment(from36(changed)), seats and unpackSeats(seats)
    name = name and Records.unescape(name)
    name = name and Records.clean(name)
    if
        not born
        or not changed
        or changed < born
        or not seats
        or not Codec.kinds[kind]
        or not Codec.states[state]
        or not Codec.validName(name)
    then
        return nil
    end
    local result = {
        kind = "R",
        id = id,
        changed = changed,
        content = kind,
        seats = seats,
        state = state,
        name = name,
        leads = {},
        decisions = {},
        asks = {},
        gone = {},
    }
    for short in each(leads) do
        if short ~= "" then
            if #short ~= 8 or #result.leads >= Codec.mostLeads then
                return nil
            end
            result.leads[#result.leads + 1] = short
        end
    end
    for part in each(rows) do
        if part ~= "" then
            local short, sign, at = fields(part, ":", "^(%x%x%x%x%x%x%x%x)([+THDthdx?%-])(%w+)")
            at = from36(at)
            at = at and moment(born + at)
            if not at then
                return nil
            end
            if sign == "x" then
                result.gone[short] = at
            elseif sign:find("[thd?]") then
                result.asks[short] = { at = at, role = sign ~= "?" and sign:upper() or nil }
            else
                result.decisions[short] =
                    { at = at, inside = sign ~= "-", role = sign:find("[THD]") and sign or nil }
            end
        end
    end
    return result
end

-- The raids of the calendar ------------------------------------------------------------

-- L|<event>=<roster>@<at>,…

function Codec.links(rows)
    local parts = {}
    for index, row in ipairs(rows) do
        if index > Codec.mostLinks then
            break
        end
        parts[index] = ("%s=%s@%s"):format(row.key, row.id, base36(row.at))
    end
    return "L|" .. table.concat(parts, ",")
end

local function unpackLinks(body, now)
    local moment, rows = moments(now), {}
    for part in each(fields(body, "|", "^L|([^|]*)")) do
        local key, id, at = fields(part, ":", "^([%w%-:]+)=([%w%-]+)@(%w+)")
        at = moment(from36(at))
        if not at or #key > 64 or not Codec.born(id) or #rows >= Codec.mostLinks then
            return nil
        end
        rows[#rows + 1] = { key = key, id = id, at = at }
    end
    return { kind = "L", rows = rows }
end

-- The version with one roster -------------------------------------------------------------

local function unpackEvenings(body, now)
    local moment = moments(now)
    local at, changed, evenings, roles = body:match("^S|(%d+)|(%d+)|(%d)|(%a*)$")
    at, changed = moment(Records.number(at)), moment(Records.number(changed))
    evenings = tonumber(evenings)
    if at and at > 0 and changed and changed >= at and evenings <= 7 and Codec.validRoles(roles) then
        return { kind = "S", at = at, changed = changed, evenings = evenings, roles = roles }
    end
end

local function unpackDecisions(body, now)
    local moment, rows = moments(now), {}
    for part in each(body:sub(3)) do
        local target, when, sign, role = part:match("^([^:]+):(%d+):([+-]):([THD]?)$")
        when = moment(Records.number(when))
        if not when or when < 1 or not addon.isGUID(target) or #rows >= Codec.mostDecided then
            return nil
        end
        rows[#rows + 1] =
            { target = target, at = when, inside = sign == "+", role = role ~= "" and role or nil }
    end
    return { kind = "O", rows = rows }
end

local readers = { W = unpackWord, R = unpackRoster, L = unpackLinks, S = unpackEvenings, O = unpackDecisions }

function Codec.unpack(body, now)
    local reader = readers[body:match("^(%a)|") or ""]
    return reader and reader(body, now) or nil
end
