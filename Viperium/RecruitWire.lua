local _, addon = ...
local Records = addon.RecordWire
-- The packets of the recruiting campaign (Recruiting.lua).
--
-- To the guild: "B" says that a member takes part, where they are, what they
-- sent and what came of it; "X" that they leave; "S" that a recruiter wrote
-- without a campaign; "H", from who may write the
-- texts, asks the others who may for what changed meanwhile. By whisper: "C" is
-- a player who answered, "M" the line they wrote. Texts and past campaigns are
-- longer and travel in the fragments of RecordWire.
local Wire = { prefix = "VIPERIUMRC1", maxParts = 14, versions = 5, sends = 3 }
addon.RecruitWire = Wire

local latest = 4294967295
local none = "-"

local function whole(text, minimum, maximum)
    local value = Records.number(text)
    return addon.isInteger(value, minimum or 0, maximum or latest) and value or nil
end

local function guid(text)
    return addon.isGUID(text) and text or nil
end

--- The parts of a packet, exactly `count` of them, or nil.
local function split(text, count, separator)
    local parts, from = {}, 1
    while true do
        local at = text:find(separator or "|", from, true)
        parts[#parts + 1] = text:sub(from, at and at - 1 or nil)
        if not at then
            break
        end
        from = at + 1
    end
    if not count or #parts == count then
        return parts
    end
end

function Wire.packCounts(counts)
    local result = {}
    for index = 1, Wire.versions do
        result[index] = tostring(math.min(9999, counts and counts[index] or 0))
    end
    return table.concat(result, ".")
end

function Wire.unpackCounts(text)
    local parts, result = split(text, Wire.versions, "."), {}
    for index, part in ipairs(parts or {}) do
        result[index] = whole(part, 0, 9999)
        if not result[index] then
            return nil
        end
    end
    return parts and result
end

--- person = { recruiter, away, idle, map, joined, sent, replies, invited,
--- entered, sends = { { map, version, at, wait }, ... } }, the last one first.
function Wire.beacon(campaign, person, stamp, asks)
    local flags = (person.recruiter and "R" or "")
        .. (person.away and "A" or "")
        .. (person.idle and "I" or "")
        .. (asks and "Q" or "")
    local sends = {}
    for index = 1, math.min(Wire.sends, #person.sends) do
        local send = person.sends[index]
        sends[index] = ("%d.%d.%d.%d"):format(send.map, send.version, send.at, send.wait)
    end
    return table.concat({
        "B",
        campaign.start,
        campaign.starter,
        flags == "" and none or flags,
        person.map or 0,
        person.joined,
        math.min(9999, person.sent),
        Wire.packCounts(person.replies),
        math.min(9999, person.invited),
        math.min(9999, person.entered),
        stamp,
        #sends > 0 and table.concat(sends, ",") or none,
    }, "|")
end

--- A message sent without a campaign, for the waits of the zones; nil only asks
--- the others for theirs. `writer`: who sent it, when who tells it is another.
function Wire.single(send, asks, writer)
    local text = ("S|%s|%s"):format(
        send and ("%d.%d.%d.%d"):format(send.map, send.version, send.at, send.wait) or none,
        asks and "Q" or none
    )
    return writer and text .. "|" .. writer or text
end

local function unpackSends(text)
    local result = {}
    if text == none then
        return result
    end
    for index, part in ipairs(split(text, nil, ",")) do
        local fields = split(part, 4, ".")
        local map, version =
            whole(fields and fields[1], 1, 1000000), whole(fields and fields[2], 1, Wire.versions)
        local at, wait = whole(fields and fields[3], 1), whole(fields and fields[4], 60, 7200)
        if index > Wire.sends or not (map and version and at and wait) then
            return nil
        end
        result[index] = { map = map, version = version, at = at, wait = wait }
    end
    return result
end

local readers = {}

function readers.B(parts)
    if #parts ~= 12 then
        return nil
    end
    local flags, stamp = parts[4], parts[11]
    local record = {
        kind = "B",
        start = whole(parts[2], 1),
        starter = guid(parts[3]),
        map = whole(parts[5], 0, 1000000),
        joined = whole(parts[6], 1),
        sent = whole(parts[7], 0, 9999),
        replies = Wire.unpackCounts(parts[8]),
        invited = whole(parts[9], 0, 9999),
        entered = whole(parts[10], 0, 9999),
        stamp = addon.isHex(stamp, 6) and stamp or nil,
        sends = unpackSends(parts[12]),
    }
    if not flags:match("^[RAIQ%-]+$") or addon.count(record) ~= 11 then
        return nil
    end
    record.recruiter = flags:find("R", 1, true) ~= nil
    record.away = flags:find("A", 1, true) ~= nil
    record.idle = flags:find("I", 1, true) ~= nil
    record.asks = flags:find("Q", 1, true) ~= nil
    return record
end

function readers.S(parts)
    local writer = guid(parts[4])
    local sends = #parts == (writer and 4 or 3) and unpackSends(parts[2])
    return sends and #sends <= 1 and { kind = "S", send = sends[1], asks = parts[3] == "Q", writer = writer }
        or nil
end

function Wire.leave(campaign)
    return ("X|%d|%s"):format(campaign.start, campaign.starter)
end

function readers.X(parts)
    local start, starter = whole(parts[2], 1), guid(parts[3])
    return #parts == 3 and start and starter and { kind = "X", start = start, starter = starter } or nil
end

function Wire.hello(stamp)
    return "H|" .. stamp
end

function readers.H(parts)
    return #parts == 2 and addon.isHex(parts[2], 6) and { kind = "H", stamp = parts[2] } or nil
end

-- What became of who answered. The place in the list is what travels: a new state goes
-- at the end.
Wire.states = { "open", "taken", "written", "invited", "otherGuild", "refused", "entered", "thinking" }
local codes = {}
for code, state in ipairs(Wire.states) do
    codes[state] = code
end
-- The order in which it goes on: of two words of the same second the higher holds.
local ranks = {}
for rank, state in ipairs({
    "open",
    "taken",
    "written",
    "thinking",
    "invited",
    "otherGuild",
    "refused",
    "entered",
}) do
    ranks[state] = rank
end
Wire.ranks = ranks

--- contact = { name, guid, state, by, from, version, map, at, changed }.
function Wire.contact(contact)
    local name = Records.escape(contact.name)
    if #name > 72 then
        return nil
    end
    return table.concat({
        "C",
        contact.changed,
        codes[contact.state],
        contact.by or none,
        contact.from,
        contact.version,
        contact.map,
        contact.at,
        contact.guid or none,
        name,
    }, "|")
end

function Wire.contactName(text)
    local name = Records.unescape(text)
    return name and name ~= "" and #name <= 64 and not name:find("[%c|]") and name or nil
end

function readers.C(parts)
    if #parts ~= 10 then
        return nil
    end
    local by, who = parts[4], parts[9]
    local record = {
        kind = "C",
        changed = whole(parts[2], 1),
        state = Wire.states[whole(parts[3], 1, #Wire.states) or 0],
        from = guid(parts[5]),
        version = whole(parts[6], 1, Wire.versions),
        map = whole(parts[7], 0, 1000000),
        at = whole(parts[8], 1),
        name = Wire.contactName(parts[10]),
    }
    if addon.count(record) ~= 8 or (by ~= none and not guid(by)) or (who ~= none and not guid(who)) then
        return nil
    end
    record.by, record.guid = guid(by), guid(who)
    if (record.state == "open") == (record.by ~= nil) then
        return nil
    end
    return record
end

--- The line that a contact wrote, cut to one packet.
function Wire.line(contact)
    local lead = "M|" .. Records.escape(contact.name) .. "|"
    local room = addon.Wire.maxBytes - #lead
    local text = contact.text
    local sent = Records.escape(text)
    while #sent > room do
        text = addon.OutsideModel.plainText(text, #text - 1) or ""
        sent = Records.escape(text .. "...")
    end
    return lead .. sent
end

function readers.M(parts)
    local name = #parts == 3 and Wire.contactName(parts[2])
    local text = name and Records.unescape(parts[3])
    text = text and addon.OutsideModel.plainText(text)
    return text and text ~= "" and { kind = "M", name = name, text = text } or nil
end

function Wire.unpack(message)
    if not Records.packet(message) then
        return nil
    end
    local parts = split(message)
    local reader = readers[parts[1]]
    return reader and reader(parts)
end

-- What may change of the campaign: the five texts, the two phrases for who
-- answers, the welcome in the chat of the guild ("b") and by whisper ("d"), and the waits.
Wire.keys = { "1", "2", "3", "4", "5", "h", "g", "w", "b", "d" }
local keys = {}
for _, key in ipairs(Wire.keys) do
    keys[key] = true
end
Wire.maxText = 255

--- Minutes in cities and elsewhere, from "5.15".
function Wire.waits(text)
    local city, other = text:match("^(%d%d?)%.(%d%d?)$")
    city, other = tonumber(city), tonumber(other)
    if addon.isInteger(city, 1, 60) and addon.isInteger(other, 1, 60) then
        return { city = city, other = other }
    end
end

--- Whether a text can be kept under a key. The five texts may be empty, the
--- phrases cannot.
function Wire.allows(key, text)
    if not keys[key] or type(text) ~= "string" or #text > Wire.maxText or text:find("[%c|]") then
        return false
    elseif key == "w" then
        return Wire.waits(text) ~= nil
    end
    return text == "" and key:find("%d") ~= nil or text ~= "" and addon.trim(text) == text
end

--- One change: { key, at, actor, text }.
function Wire.packEdit(edit)
    return ("E|%s|%d|%s|%s"):format(edit.key, edit.at, edit.actor, Records.escape(edit.text))
end

function Wire.unpackEdit(body)
    local parts = split(body, 5)
    local at, actor = whole(parts and parts[3], 1), guid(parts and parts[4])
    local text = parts and parts[1] == "E" and at and actor and Records.unescape(parts[5])
    if text and Wire.allows(parts[2], text) then
        return { key = parts[2], at = at, actor = actor, text = text }
    end
end

--- A campaign that is over: { start, starter, stop, maps = { [map] = messages },
--- people = { [guid] = { recruiter, joined, left, sent, replies, invited,
--- entered } }, joined = { [guid] = true } }: `joined` are the members who
--- came with it, `solo` marks who recruited without a campaign. People past the room are left out, who did least first.
function Wire.packPast(row)
    local maps, list = {}, {}
    for map, count in pairs(row.maps) do
        maps[#maps + 1] = ("%d.%d"):format(map, count)
    end
    table.sort(maps)
    for who, person in pairs(row.people) do
        list[#list + 1] = { who = who, person = person }
    end
    table.sort(list, function(left, right)
        local first, second = left.person, right.person
        if first.sent ~= second.sent then
            return first.sent > second.sent
        elseif first.recruiter ~= second.recruiter then
            return first.recruiter == true
        end
        return left.who < right.who
    end)
    local came = {}
    for who in pairs(row.joined) do
        came[#came + 1] = who
    end
    table.sort(came)
    local body = ("%s|%d|%s|%d|%s|%s"):format(
        row.solo and "O" or "P",
        row.start,
        row.starter,
        row.stop,
        #maps > 0 and table.concat(maps, ",", 1, math.min(#maps, 30)) or none,
        #came > 0 and table.concat(came, ",", 1, math.min(#came, 20)) or none
    )
    for _, entry in ipairs(list) do
        local person = entry.person
        local text = table.concat({
            "",
            entry.who,
            person.recruiter and 1 or 0,
            person.joined,
            person.left,
            person.sent,
            Wire.packCounts(person.replies),
            person.invited,
            person.entered,
        }, "|")
        if #body + #text > Records.partSize * Wire.maxParts then
            break
        end
        body = body .. text
    end
    return body
end

function Wire.unpackPast(body)
    local parts = split(body)
    local row = {
        start = whole(parts[2], 1),
        starter = guid(parts[3]),
        stop = whole(parts[4], 1),
        maps = {},
        people = {},
        joined = {},
        solo = parts[1] == "O" or nil,
    }
    if
        parts[1] ~= "P" and parts[1] ~= "O"
        or not (row.start and row.starter and row.stop)
        or #parts < 14
        or (#parts - 6) % 8 ~= 0
    then
        return nil
    end
    for _, text in ipairs(parts[5] ~= none and split(parts[5], nil, ",") or {}) do
        local fields = split(text, 2, ".")
        local map, count = whole(fields and fields[1], 1, 1000000), whole(fields and fields[2], 1, 9999)
        if not (map and count) then
            return nil
        end
        row.maps[map] = count
    end
    for _, text in ipairs(parts[6] ~= none and split(parts[6], nil, ",") or {}) do
        if not guid(text) then
            return nil
        end
        row.joined[text] = true
    end
    for index = 7, #parts, 8 do
        local who = guid(parts[index])
        local person = {
            joined = whole(parts[index + 2], 1),
            left = whole(parts[index + 3], 1),
            sent = whole(parts[index + 4], 0, 9999),
            replies = Wire.unpackCounts(parts[index + 5]),
            invited = whole(parts[index + 6], 0, 9999),
            entered = whole(parts[index + 7], 0, 9999),
        }
        if not who or addon.count(person) ~= 6 then
            return nil
        end
        person.recruiter = parts[index + 1] == "1"
        row.people[who] = person
    end
    return next(row.people) and row.stop >= row.start and row or nil
end

-- What was said with a contact, the oldest first. `by` is the member who wrote, nil
-- for the contact.
Wire.talkLines = 60

--- lines = { { at, by, text }, ... }. The oldest are left out past the room.
function Wire.packTalk(name, lines)
    local authors, order, items = {}, {}, {}
    for index, line in ipairs(lines) do
        local author = 0
        if line.by then
            if not authors[line.by] and #order < 9 then
                order[#order + 1] = line.by
                authors[line.by] = #order
            end
            author = authors[line.by] or 1
        end
        items[index] = ("%d.%d.%s"):format(author, line.at, Records.escape(line.text))
    end
    local lead = ("T|%s|%s"):format(Records.escape(name), #order > 0 and table.concat(order, ",") or none)
    local first, room = #items + 1, Records.partSize * Wire.maxParts - #lead
    while first > 1 and room >= #items[first - 1] + 1 do
        first = first - 1
        room = room - #items[first] - 1
    end
    return first <= #items and lead .. "|" .. table.concat(items, "|", first) or nil
end

function Wire.unpackTalk(body)
    local parts = split(body)
    local name = parts[1] == "T" and #parts >= 4 and Wire.contactName(parts[2])
    if not name or #parts > Wire.talkLines + 3 then
        return nil
    end
    local authors = parts[3] ~= none and split(parts[3], nil, ",") or {}
    for _, author in ipairs(authors) do
        if not guid(author) then
            return nil
        end
    end
    local lines = {}
    for index = 4, #parts do
        local author, at, text = parts[index]:match("^(%d)%.(%d+)%.(.+)$")
        author, at, text = tonumber(author), whole(at, 1), text and Records.unescape(text)
        text = text and addon.OutsideModel.plainText(text)
        if not at or not text or text == "" or author > #authors then
            return nil
        end
        lines[#lines + 1] = { at = at, by = authors[author], text = text }
    end
    return { name = name, lines = lines }
end
