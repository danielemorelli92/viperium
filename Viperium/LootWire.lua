local _, addon = ...
-- How the loot of a raid travels, on the channel of the group: who else is in
-- the group may read it, so it holds only pieces, characters and rolls.
--   B  a boss           I  a piece as it stands       Q  asks for all of them
--   A  the addon is here  L  what a body holds, for who gives the loot
--   P  a roll is coming  U  more of who takes part    G  it starts
--   K  who rolls: still here, or what was chosen
--   W  who is waited for                              E  how it ended
-- All but A, K, L and Q are heard only from who gives the loot.
local Wire = { prefix = "ViperiumLOOT", maxNames = 6, maxRows = 6, maxItems = 16 }
addon.LootWire = Wire

local number = addon.RecordWire.number
local escape, unescape = addon.RecordWire.escape, addon.RecordWire.unescape

local function join(...)
    return table.concat({ ... }, "|")
end

local function guids(text, limit)
    local list = {}
    for guid in (text == "-" and "" or text):gmatch("[^,]+") do
        if not addon.isGUID(guid) or #list >= limit then
            return nil
        end
        list[#list + 1] = guid
    end
    return list
end

local function names(list)
    return list and #list > 0 and table.concat(list, ",") or "-"
end

local pack, read = {}, {}

function pack.B(row)
    -- A name cut in the middle of an escape would not come back.
    local name = escape(row.name:sub(1, 60)):sub(1, 150):gsub("%%%x?$", "")
    return join("B", row.night, row.id, row.quiet and 1 or 0, row.raid or "-", row.at, name)
end

function read.B(f)
    local row = {
        night = number(f[2]),
        id = number(f[3]),
        quiet = f[4] == "1" or nil,
        raid = f[5] ~= "-" and f[5] or nil,
        at = number(f[6]),
        name = addon.RecordWire.clean(unescape(f[7] or "")),
    }
    return row.night
        and addon.isInteger(row.id, 1, 99)
        and row.at
        and (not row.raid or addon.DungeonCatalogue.lootGroups(row.raid))
        and row.name
        and addon.Profile.validText(row.name, 60)
        and row
end

--- state: "N" to give, "W" given and to hand over, "D" handed over, "B" bank.
--- kind: "S" soft reserve, "H" hard reserve, "F" free.
--- how: "O" the only soft reserve, "S" soft reserve, "H" hard reserve, "N" Need,
--- "G" Greed, "M" chosen by hand, "B" bank, "-" not yet; "X" nobody wants it.
function pack.I(row)
    local held = {}
    for index = 1, math.min(Wire.maxNames, #(row.holders or {})) do
        held[index] = row.holders[index]
    end
    return join(
        "I",
        row.night,
        row.id,
        row.revision,
        row.boss,
        row.item,
        row.state .. row.kind .. (row.how or "-") .. (row.reason or "-"),
        row.value or 0,
        row.at,
        row.target or "-",
        row.state == "N" and names(held) or "-",
        row.state == "N" and #(row.holders or {}) or 0
    )
end

function read.I(f)
    local state, kind, how, reason = (f[7] or ""):match("^([NWDB])([SHF])([OSHNGMBX%-])([%u%-])$")
    local row = {
        night = number(f[2]),
        id = number(f[3]),
        revision = number(f[4]),
        boss = number(f[5]),
        item = number(f[6]),
        state = state,
        kind = kind,
        how = how ~= "-" and how or nil,
        reason = reason ~= "-" and reason or nil,
        value = number(f[8]),
        at = number(f[9]),
        target = f[10] ~= "-" and f[10] or nil,
        holders = guids(f[11] or "", Wire.maxNames),
        held = number(f[12]),
    }
    if
        not state
        or not (row.night and row.revision and row.at and row.holders)
        or not addon.isInteger(row.id, 1, 999)
        or not addon.isInteger(row.boss, 1, 99)
        or not addon.isInteger(row.item, 1, 9999999)
        or not addon.isInteger(row.value, 0, 100)
        or not addon.isInteger(row.held, 0, 40)
        or row.target and not addon.isGUID(row.target)
        or (state == "W" or state == "D") ~= (row.target ~= nil)
    then
        return nil
    end
    row.value = row.value > 0 and row.value or nil
    return row
end

--- mode: "S" who has the soft reserve, "F" everybody, "T" who is equal.
function pack.P(row)
    local first = {}
    for index = 1, math.min(Wire.maxNames, #row.people) do
        first[index] = row.people[index]
    end
    return join("P", row.night, row.piece, row.roll, row.mode, row.copies, names(first))
end

function read.P(f)
    local row = {
        night = number(f[2]),
        piece = number(f[3]),
        roll = number(f[4]),
        mode = (f[5] or ""):match("^[SFT]$"),
        copies = number(f[6]),
        people = guids(f[7] or "", Wire.maxNames),
    }
    return row.night
        and row.piece
        and row.roll
        and row.mode
        and addon.isInteger(row.copies, 1, 20)
        and row.people
        and row
end

--- Who takes part beyond the first ones, in as many messages as it takes.
function Wire.others(row)
    local list = {}
    for from = Wire.maxNames + 1, #row.people, Wire.maxNames do
        local part = {}
        for index = from, math.min(from + Wire.maxNames - 1, #row.people) do
            part[#part + 1] = row.people[index]
        end
        list[#list + 1] = join("U", row.roll, names(part))
    end
    return list
end

function read.U(f)
    local row = { roll = number(f[2]), people = guids(f[3] or "", Wire.maxNames) }
    return row.roll and row.people and row
end

--- passed: the seconds already gone, for who comes back in the middle.
function pack.G(row)
    return join("G", row.roll, row.seconds, row.passed or 0)
end

function read.G(f)
    local row = { roll = number(f[2]), seconds = number(f[3]), passed = number(f[4]) }
    return row.roll and addon.isInteger(row.seconds, 1, 60) and addon.isInteger(row.passed, 0, 600) and row
end

function pack.K(row)
    return join("K", row.roll, row.choice or ".", row.after or 0)
end

function read.K(f)
    local row = { roll = number(f[2]), choice = (f[3] or ""):match("^[%.NGP]$"), after = number(f[4]) }
    if not (row.roll and row.choice and addon.isInteger(row.after, 0, 600)) then
        return nil
    end
    row.choice = row.choice ~= "." and row.choice or nil
    return row
end

--- reason: "slow" or "gone", "still" while the clock stands, "out" for who does
--- not take part.
function pack.W(row)
    return join("W", row.roll, row.reason, row.seconds, row.guid or "-")
end

function read.W(f)
    local row = {
        roll = number(f[2]),
        reason = f[3],
        seconds = number(f[4]),
        guid = f[5] ~= "-" and f[5] or nil,
    }
    return row.roll
        and (row.reason == "slow" or row.reason == "gone" or row.reason == "still" or row.reason == "out" and row.guid)
        and addon.isInteger(row.seconds, 0, 90)
        and (not row.guid or addon.isGUID(row.guid))
        and row
end

--- code: "W" somebody won, "T" who is equal rolls again, "N" nobody rolled, "H" the
--- numbers cannot be read and who gives the loot chooses, "X" called off.
--- rows: { guid, choice, value, mark }, mark "W" won, "T" equal, "L" late, "-".
function pack.E(row)
    local rows = {}
    for index = 1, math.min(Wire.maxRows, #row.rows) do
        local entry = row.rows[index]
        rows[index] = entry.guid .. ":" .. entry.choice .. entry.mark .. entry.value
    end
    return join("E", row.roll, row.code, row.ignored or 0, #rows > 0 and table.concat(rows, ",") or "-")
end

function read.E(f)
    local row =
        { roll = number(f[2]), code = (f[3] or ""):match("^[WTNHX]$"), ignored = number(f[4]), rows = {} }
    if not (row.roll and row.code and addon.isInteger(row.ignored, 0, 999) and f[5]) then
        return nil
    end
    for part in (f[5] == "-" and "" or f[5]):gmatch("[^,]+") do
        local guid, choice, mark, value = part:match("^([^:]+):([NG])([WTL%-])(%d+)$")
        value = number(value)
        if not addon.isGUID(guid) or not addon.isInteger(value, 1, 100) or #row.rows >= Wire.maxRows then
            return nil
        end
        row.rows[#row.rows + 1] = { guid = guid, choice = choice, value = value, mark = mark }
    end
    return row
end

function pack.Q(row)
    return join("Q", row.night or 0)
end

function read.Q(f)
    local night = number(f[2])
    return night and { night = night }
end

function pack.L(row)
    return join("L", table.concat(row.items, ","))
end

function read.L(f)
    local items = {}
    for part in (f[2] or ""):gmatch("[^,]+") do
        local id = number(part)
        if not addon.isInteger(id, 1, 9999999) or #items >= Wire.maxItems then
            return nil
        end
        items[#items + 1] = id
    end
    return #items > 0 and { items = items }
end

function pack.A()
    return "A"
end

function read.A()
    return {}
end

function Wire.pack(kind, row)
    return pack[kind](row)
end

--- The kind and the values of a message, nil when it is not valid.
function Wire.read(message)
    if type(message) ~= "string" or #message > addon.Wire.maxBytes or message:find("[^ -~]") then
        return nil
    end
    local fields = addon.fields(message, "|")
    local reader = read[fields[1]]
    local row = reader and reader(fields)
    if row then
        return fields[1], row
    end
end
