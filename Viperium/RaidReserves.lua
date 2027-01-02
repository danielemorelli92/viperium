local _, addon = ...
-- The loot of a raid that is spoken for: what each member reserves (soft
-- reserve) and what the guild keeps (hard reserve). It belongs to an event of
-- the calendar, in `record.loot`, one row for each thing said:
--   "S"          the raid and the rules, by who organizes
--   "H" .. item  a piece the guild keeps, by who organizes
--   "N" .. item  who has a piece the guild keeps, by who organizes
--   "V" .. guid  the pieces of a member, by the member or by who organizes
-- Every client works out the rest from these rows, the same everywhere.
local Reserves = {}
addon.RaidReserves = Reserves

local Event = addon.CalendarEvent
local number = addon.RecordWire.number

Reserves.maximum = 5 -- pieces for each member
Reserves.lead = 900 -- seconds between the closing and the start
Reserves.maxHard = 12
Reserves.maxRows = 2 * Event.maxParticipants
-- Who gets a piece the guild keeps: who organizes, the officers, a Tank, a
-- healer, the bank. A letter of a later version reads as the first.
Reserves.reasons = { "O", "L", "T", "H", "B" }

-- What a member may reserve ------------------------------------------------------

-- Beside equipment and recipes: pieces for one member that the game counts
-- among the rest. Mounts, toys, collections and the shards of The Barrow Deeps
-- are left out.
local single = {}
for _, id in ipairs({
    -- The pieces to hand in for the sets.
    279024,
    279025,
    279026,
    279028,
    279029,
    279030,
    279031,
    279032,
    279033,
    279034,
    279035,
    279036,
    279037,
    279038,
    279039,
    279040,
    279041,
    279042,
    -- Books of a class.
    16665,
    17414,
    17683,
    22393,
    22890,
    22891,
    -- Of a quest: the heads of Onyxia, the sinew, Draconic for Dummies.
    18422,
    18423,
    18705,
    21108,
    17966, -- Onyxia Hide Backpack
}) do
    single[id] = true
end

local personal = {}
local function personalOf(raid)
    local set = personal[raid]
    if not set then
        set = {}
        for _, id in ipairs(addon.DungeonCatalogue.equipment(raid) or {}) do
            set[id] = true
        end
        for _, ids in pairs(addon.RecipeItems or {}) do
            for _, id in ipairs(ids) do
                set[id] = true
            end
        end
        personal[raid] = set
    end
    return set
end

--- Whether a piece of the raid may be reserved: equipment, recipes and what is
--- for one member, or everything when the administrator says so.
function Reserves.bookable(core, raid, id)
    return single[id] or personalOf(raid)[id] or core.discord:allLoot()
end

-- How a row travels, after the event, the revision and the time -----------------

--- The place of somebody of another guild in the list, from the name; nil when
--- it is not one. It stands for the GUID, which nobody of us knows.
function Reserves.outside(name)
    name = type(name) == "string" and addon.trim(name):gsub("%s+", " ") or nil
    local key = name and #name <= 60 and not name:find("[|%d<>%[%]]") and addon.OutsideModel.nameKey(name)
    return key and #key >= 2 and "O" .. key or nil
end

function Reserves.pack(row)
    local lead = row.slot:sub(1, 1)
    if lead == "S" then
        return table.concat({
            "S",
            row.raid or "-",
            row.count or "-",
            row.hidden and "1" or "0",
            row.manual and "1" or "0",
            row.closed or 0,
        }, "|")
    elseif lead == "H" then
        return ("H|%d|%s"):format(row.item, row.reason or "-")
    elseif lead == "N" then
        local name = row.outsider and "|" .. addon.RecordWire.escape(row.outsider) or ""
        return ("N|%d|%s"):format(row.piece, row.outsider and "O" or row.heir or "-") .. name
    end
    local items = #row.items > 0 and table.concat(row.items, ",") or "-"
    if lead == "O" then
        return table.concat({ "O", addon.RecordWire.escape(row.name), items }, "|")
    end
    return table.concat({ "V", row.target, items, row.final and "1" or "0" }, "|")
end

local readers = {}

function readers.S(row, text)
    local raid, count, hidden, manual, closed = text:match("^([%w%-]+)|([%d%-]+)|([01])|([01])|(%d+)$")
    closed = number(closed)
    if not raid or #raid > 40 or not closed or closed > row.at then
        return false
    end
    row.slot, row.raid = "S", raid ~= "-" and raid or nil
    row.count = count ~= "-" and number(count) or nil
    row.hidden, row.manual, row.closed = hidden == "1", manual == "1", closed > 0 and closed or nil
    return count == "-" or addon.isInteger(row.count, 0, Reserves.maximum)
end

function readers.H(row, text)
    local item, reason = text:match("^(%d+)|([%u%-])$")
    row.item = number(item)
    if not addon.isInteger(row.item, 1, 9999999) then
        return false
    end
    row.slot, row.reason = ("H%d"):format(row.item), reason ~= "-" and reason or nil
    return true
end

-- A version before this one ignores it and shows the reason alone. The fields are
-- not those of a choice: a member does not write who has a piece.
function readers.N(row, text)
    local item, heir, name = text:match("^(%d+)|([^|]+)|?([^|]*)$")
    row.piece = number(item)
    if not addon.isInteger(row.piece, 1, 9999999) then
        return false
    end
    row.slot = ("N%d"):format(row.piece)
    if heir == "O" then
        row.outsider = addon.RecordWire.unescape(name)
        row.heir = Reserves.outside(row.outsider)
        return row.heir ~= nil
    end
    row.heir = heir ~= "-" and heir or nil
    return name == "" and (heir == "-" or addon.isGUID(heir))
end

local function readItems(row, items)
    row.items = {}
    local seen = {}
    for part in (items == "-" and "" or items):gmatch("[^,]+") do
        local id = number(part)
        if not addon.isInteger(id, 1, 9999999) or seen[id] or #row.items >= Reserves.maximum then
            return false
        end
        seen[id], row.items[#row.items + 1] = true, id
    end
    return true
end

function readers.V(row, text)
    local target, items, final = text:match("^([^|]+)|([%d,%-]+)|([01])$")
    if not addon.isGUID(target) then
        return false
    end
    row.slot, row.target, row.final = "V" .. target, target, final == "1" or nil
    return readItems(row, items)
end

-- Of another guild: chosen by who organizes.
function readers.O(row, text)
    local name, items = text:match("^([^|]+)|([%d,%-]+)$")
    name = name and addon.RecordWire.unescape(name)
    row.slot, row.name = Reserves.outside(name), name
    return row.slot ~= nil and readItems(row, items)
end

--- Reads into `row` what `pack` wrote; false when it is not valid.
function Reserves.unpack(row, text)
    local lead, rest = text:match("^([SHNVO])|(.+)$")
    return lead ~= nil and readers[lead](row, rest)
end

--- The rows written by `actor`, the rules first.
function Reserves.written(record, actor)
    local rows = {}
    for _, held in ipairs({ record.loot or {}, record.spare or {} }) do
        for _, row in pairs(held) do
            if row.actor == actor then
                rows[#rows + 1] = row
            end
        end
    end
    table.sort(rows, function(a, b)
        if (a.slot == "S") ~= (b.slot == "S") then
            return a.slot == "S"
        end
        return a.slot < b.slot
    end)
    return rows
end

-- The rules ----------------------------------------------------------------------

--- How many pieces each member may reserve in a raid until who organizes says
--- otherwise: one where a single boss has all the loot, else two.
function Reserves.advised(raid)
    local loot = addon.DungeonCatalogue.lootGroups(raid)
    local bosses = 0
    for _, group in ipairs(loot and loot.groups or {}) do
        bosses = bosses + (group.index and 1 or 0)
    end
    return bosses == 1 and 1 or 2
end

--- When the choices close, nil while only who organizes can tell. A raid moved
--- closer, or a rule changed late, never makes void what was chosen before.
local function closing(event, rules)
    if rules and rules.closed then
        return rules.closed
    elseif rules and rules.manual then
        return nil
    end
    return math.max(event.start - Reserves.lead, event.changed, rules and rules.at or 0)
end

--- The rules of an event: { raid, count, advised, set, hidden, manual, closes,
--- closed }. `raid` is nil until who organizes has chosen it, and `set` says
--- whether the count was chosen by hand.
function Reserves.rules(record, at)
    local row, event = record.loot and record.loot.S, record.current
    local raid = row and row.raid and addon.Squads.raids[row.raid] and row.raid or nil
    local advised = raid and Reserves.advised(raid) or 0
    local closes = closing(event, row)
    return {
        raid = raid,
        advised = advised,
        count = raid and (row.count or advised) or 0,
        set = row ~= nil and row.count ~= nil,
        hidden = row ~= nil and row.hidden or false,
        manual = row ~= nil and row.manual or false,
        closes = closes,
        closed = not Event.live(event, at) or closes ~= nil and at >= closes,
    }
end

--- Whether the choices are secret now: only how many there are is told.
function Reserves.secret(rules)
    return rules.hidden and not rules.closed
end

-- Whether a member wrote this choice after the closing: it does not count, and
-- the list who organizes sends with the closing takes its place.
local function late(record, row)
    local closes = closing(record.current, record.loot.S)
    return row.actor == row.target and closes ~= nil and row.at > closes
end

-- What everybody chose -------------------------------------------------------------

-- Who a piece the guild keeps goes to, nil when it is not written or has left.
local function heirOf(row, roster)
    local heir = row and row.heir
    if heir and row.outsider then
        return { guid = heir, member = { target = row.outsider }, outside = true, key = heir:sub(2) }
    end
    return heir and roster[heir] and { guid = heir, member = roster[heir] } or nil
end

local coming = { C = true, W = true, R = true }

--- The loot of the raid as it stands:
---   members = { { guid, member, row, items = { { id, state } }, valid } }, who
---     may reserve, by name; the state of a piece is "ok", "extra" beyond the
---     count, "hard" when the guild keeps it now, "kind" when it is not of those
---     one reserves, or "gone" when the raid does not drop it;
---   byGuid, the same by GUID; byItem = { [id] = { member rows } }, the choices
---   that count; hard = { [id] = reason }; heirs = { [id] = { guid, member, outside,
---   key } }, who has a piece the guild keeps, when it is known; chosen and missing, how many have a
---   choice that counts and how many have not.
function Reserves.read(core, record, at)
    local rules = Reserves.rules(record, at)
    local board = {
        rules = rules,
        members = {},
        byGuid = {},
        byItem = {},
        hard = {},
        heirs = {},
        chosen = 0,
        missing = 0,
    }
    local loot, roster = record.loot or {}, core.roster.members
    -- What the guild kept in another raid stays written, for who goes back to it.
    for _, row in pairs(loot) do
        if
            row.item
            and row.reason
            and rules.raid
            and #addon.DungeonCatalogue.sources(rules.raid, row.item) > 0
        then
            board.hard[row.item] = Reserves.reason(row.reason)
            board.heirs[row.item] = heirOf(loot["N" .. row.item], roster)
        end
    end
    local function enter(guid, member, row)
        local entry = { guid = guid, member = member, row = row, items = {}, valid = 0 }
        for _, id in ipairs(row and row.items or {}) do
            local state = "ok"
            if not rules.raid or #addon.DungeonCatalogue.sources(rules.raid, id) == 0 then
                state = "gone"
            elseif board.hard[id] then
                state = "hard"
            elseif not Reserves.bookable(core, rules.raid, id) then
                state = "kind"
            elseif entry.valid >= rules.count then
                state = "extra"
            end
            if state == "ok" then
                entry.valid = entry.valid + 1
                board.byItem[id] = board.byItem[id] or {}
                table.insert(board.byItem[id], entry)
            end
            entry.items[#entry.items + 1] = { id = id, state = state }
        end
        board.chosen = board.chosen + (entry.valid > 0 and 1 or 0)
        board.missing = board.missing + (entry.valid == 0 and 1 or 0)
        board.members[#board.members + 1], board.byGuid[guid] = entry, entry
        return entry
    end
    local function add(guid)
        local member, row = roster[guid], loot["V" .. guid]
        if not member or board.byGuid[guid] then
            return
        end
        enter(guid, member, row and not late(record, row) and row or nil)
    end
    for _, seat in ipairs(core.calendar:lineup(record, at)) do
        if coming[seat.status] then
            add(seat.guid)
        end
    end
    -- Who has no addon does not answer: who organizes chooses for them.
    for _, row in pairs(loot) do
        if row.target and #row.items > 0 and row.actor ~= row.target and not record.responses[row.target] then
            add(row.target)
        elseif row.name and #row.items > 0 then
            local entry = enter(row.slot, { target = row.name }, row)
            entry.outside, entry.key = true, row.slot:sub(2)
        end
    end
    local function name(entry)
        return addon.asciiLower(entry.member.target or "")
    end
    local function byName(a, b)
        local first, second = name(a), name(b)
        return first < second or first == second and a.guid < b.guid
    end
    table.sort(board.members, byName)
    for _, rows in pairs(board.byItem) do
        table.sort(rows, byName)
    end
    return board
end

--- The letter of a reason this version knows.
function Reserves.reason(letter)
    for _, known in ipairs(Reserves.reasons) do
        if letter == known then
            return letter
        end
    end
    return Reserves.reasons[1]
end

--- Whether a member may reserve in this raid: who comes or is on the bench.
function Reserves.enrolled(record, guid)
    local response = record.responses[guid]
    return response ~= nil and (response.status == "C" or response.status == "R")
end

--- The raid whose loot matters to the player now: the one going on, else the
--- next one the player comes to with its raid chosen. { key, record, rules }.
function Reserves.next(core, at)
    local best
    for key, record in pairs(core.calendar:data() or {}) do
        local event = record.current
        if
            event.kind == "raid"
            and Event.live(event, at)
            and record.loot
            and record.loot.S
            and record.loot.S.raid
            and Reserves.enrolled(record, core.character)
            and (not best or event.start < best.record.current.start)
        then
            best = { key = key, record = record }
        end
    end
    return best
end

-- What arrives ------------------------------------------------------------------

local Calendar = addon.Calendar

-- The two choices for one member, what they wrote and what who organizes wrote for them,
-- may come in any order, and before or after the rules that say when the choices closed.
-- So both are kept, the one that counts in `record.loot` and the other in `record.spare`:
-- every client with the same rows shows the same.

-- Whether the member wrote the row about themselves.
local function byMember(row)
    return row.target ~= nil and row.actor == row.target
end

--- The rows that take the place of `row` or that it replaces: its table and slot.
function Reserves.place(record, row)
    local held, spare = record.loot and record.loot[row.slot], record.spare and record.spare[row.slot]
    if spare and byMember(spare) == byMember(row) or held and byMember(held) ~= byMember(row) then
        record.spare = record.spare or {}
        return record.spare, row.slot
    end
    record.loot = record.loot or {}
    return record.loot, row.slot
end

-- Puts in `record.loot` the choice that counts for a slot.
local function elect(record, slot)
    local held, spare = record.loot[slot], record.spare and record.spare[slot]
    if not spare then
        return
    end
    local own, other = held, spare
    if not held or not byMember(held) then
        own, other = spare, held
    end
    local counts = not other and own or (late(record, own) or Event.newer(other, own)) and other or own
    record.loot[slot] = counts
    if counts == own then
        -- Nil after the copy of the other was forgotten.
        record.spare[slot] = other
    else
        record.spare[slot] = own
    end
end

--- Chooses again what counts, after the rules or the dates of the event changed.
function Reserves.elect(record)
    for slot in pairs(record.spare or {}) do
        elect(record, slot)
    end
end

--- The highest revision written about a slot.
function Reserves.revision(record, slot)
    local held, spare = record.loot and record.loot[slot], record.spare and record.spare[slot]
    return math.max(held and held.revision or 0, spare and spare.revision or 0)
end

--- Stores a row of a raid if its author may write it and it is newer. The
--- caller has already checked the event and its dates. Returns whether it counts.
function Calendar:acceptLoot(record, row, copied)
    local event, actor = record.current, row.actor
    local members = self.core.roster.members
    if event.kind ~= "raid" or (row.target and not members[row.target]) then
        return false
    elseif not byMember(row) and not self:mayManage(event, actor) then
        return false
    end
    local rows, slot = Reserves.place(record, row)
    local held = rows[slot]
    local previous = held
    if held and held.actor == actor and held.copied and not copied then
        previous = held.base
    end
    if not Event.newer(row, previous) then
        return false
    end
    if not held then
        local count = 0
        for _ in pairs(rows) do
            count = count + 1
        end
        if count >= Reserves.maxRows then
            return false
        end
    end
    row.copied = copied or nil
    row.base = copied and held and (held.copied and held.base or not held.copied and held) or nil
    rows[slot] = row
    if slot == "S" then
        Reserves.elect(record)
    else
        elect(record, slot)
    end
    return record.loot[slot] == row and not (byMember(row) and late(record, row))
end
