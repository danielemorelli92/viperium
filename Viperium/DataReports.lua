local _, addon = ...
local Records = addon.RecordWire

-- Reports of published data that does not match the game, gathered by the
-- addon administrator. A member writes one from a page; the addon writes one
-- by itself for what only the member's client can see (the place of a quest).
-- They wait on the member's client until the administrator is online, go to
-- that character alone and are kept there until it takes them out.
--
--   D|...       whisper   one report, in the fragments of RecordWire
--   A|id        whisper   the administrator has it
--
-- The author is always the sender the transport verified, never a field of
-- the message.
local Reports = { prefix = "VIPERIUMV1" }
Reports.__index = Reports
addon.DataReports = Reports

local DAY = 86400
Reports.maxParts = 5
Reports.minimumText, Reports.maximumText = 3, 240 -- bytes
-- Waiting on one client, and kept by the administrator from one member and
-- from everybody: written by hand, and found by the addon.
Reports.waiting = { hand = 40, seen = 100 }
Reports.member = { hand = 40, seen = 100 }
Reports.total = { hand = 400, seen = 800 }
Reports.lifetime = 90 * DAY
-- A quest giver this far from the published place, in hundredths of the map,
-- is elsewhere: the player stands some steps away and some of them walk.
Reports.questDistance = 4
local maxDone, maxTold, maxQueue = 2000, 600, 60
local retries = { 60, 300, 1800 }

-- What can be wrong, as the player chooses it; then what the addon finds.
Reports.reasons = { "place", "numbers", "missing", "absent", "name", "other" }
local reasons = { start = "seen", finish = "seen" }
for _, reason in ipairs(Reports.reasons) do
    reasons[reason] = "hand"
end

--- { id, at, version, page, reason, subject, map, x, y, npc, text }: the map
--- and the position in thousandths are 0 when unknown.
local function valid(row, at)
    return addon.isHex(row.id, 16)
        and addon.isInteger(row.at, at - Reports.lifetime, at + 120)
        and type(row.version) == "string"
        and #row.version <= 24
        and row.version:find("^[%w%.%-]+$") ~= nil
        and addon.DataSubjects.reportable(row.page)
        and reasons[row.reason] ~= nil
        and addon.DataSubjects.valid(row.subject)
        and (reasons[row.reason] == "hand" or row.subject:find("^quest:%d+$") ~= nil and row.map > 0)
        and addon.isInteger(row.map, 0, 1000000)
        and addon.isInteger(row.x, 0, 1000)
        and addon.isInteger(row.y, 0, 1000)
        and addon.isInteger(row.npc, 0, 100000000)
        and addon.Profile.validText(row.text, Reports.maximumText)
        and #row.text >= Reports.minimumText
        and not row.text:find("|", 1, true)
end

function Reports.pack(row)
    return Records.frames(
        table.concat({
            row.id,
            row.at,
            row.version,
            row.page,
            row.reason,
            row.subject,
            row.map,
            row.x,
            row.y,
            row.npc,
            Records.escape(row.text),
        }, "|"),
        Reports.maxParts
    )
end

function Reports.unpack(body, at)
    local fields = addon.fields(body, "|")
    if #fields ~= 11 then
        return nil
    end
    local row = {
        id = fields[1],
        at = Records.number(fields[2]),
        version = fields[3],
        page = fields[4],
        reason = fields[5],
        subject = fields[6],
        map = Records.number(fields[7]),
        x = Records.number(fields[8]),
        y = Records.number(fields[9]),
        npc = Records.number(fields[10]),
        text = Records.clean(Records.unescape(fields[11])),
    }
    return row.map and row.text and valid(row, at) and row or nil
end

function Reports.new(core)
    return setmetatable({ core = core, revision = 0 }, Reports)
end

function Reports:reset()
    self.registered, self.queue, self.fragments, self.tries = nil, nil, nil, nil
    self.nextSend, self.nextLook = nil, nil
end

--- This character's reports not yet with the administrator, oldest first, and
--- what the addon already told by itself.
function Reports:own(create)
    local core = self.core
    local guild, me = core.guild, core.character
    if not guild or not me then
        return nil
    end
    local all = type(guild.dataReports) == "table" and guild.dataReports
    local own = all and all[me]
    if type(own) == "table" and type(own.rows) == "table" and type(own.told) == "table" then
        return own
    elseif not create then
        return nil
    end
    guild.dataReports = all or {}
    own = { rows = {}, told = {} }
    guild.dataReports[me] = own
    return own
end

--- What the administrator gathered: rows[author:id] = report, and the reports
--- taken out, so that a repeated message does not bring them back.
function Reports:inbox()
    local guild = self.core.guild
    if not guild or not self.core:localAdministrator() then
        return nil
    end
    local inbox = guild.reportInbox
    if type(inbox) ~= "table" or type(inbox.rows) ~= "table" or type(inbox.done) ~= "table" then
        inbox = { rows = {}, done = {}, unread = 0 }
        guild.reportInbox = inbox
    end
    return inbox
end

function Reports:changed()
    self.revision = self.revision + 1
end

local function count(rows, group, author)
    local size, oldest = 0, nil
    for key, row in pairs(rows) do
        if reasons[row.reason] == group and (not author or row.author == author) then
            size = size + 1
            if not oldest or row.at < rows[oldest].at then
                oldest = key
            end
        end
    end
    return size, oldest
end

-- Keeps a report of `author`. A member with too many loses its own oldest one;
-- with no room at all the report is refused and waits on the member's client.
function Reports:keep(row, author)
    local inbox = self:inbox()
    if not inbox then
        return false
    end
    local key, rows = author .. ":" .. row.id, inbox.rows
    if inbox.done[key] or rows[key] then
        return true
    end
    local group = reasons[row.reason]
    if group == "seen" then
        -- The same member about the same thing: the last word.
        for other, known in pairs(rows) do
            if known.author == author and known.subject == row.subject and known.reason == row.reason then
                rows[other] = nil
                break
            end
        end
    end
    local size, oldest = count(rows, group, author)
    if size >= Reports.member[group] then
        rows[oldest] = nil
    elseif count(rows, group) >= Reports.total[group] then
        return false
    end
    row.author = author
    rows[key] = row
    if group == "hand" then
        inbox.unread = (tonumber(inbox.unread) or 0) + 1
    end
    self:changed()
    return true
end

local function append(rows, row, group)
    local size, oldest = 0, nil
    for index, known in ipairs(rows) do
        if reasons[known.reason] == group then
            size, oldest = size + 1, oldest or index
        end
    end
    if size >= Reports.waiting[group] then
        if group == "hand" then
            return false
        end
        table.remove(rows, oldest)
    end
    rows[#rows + 1] = row
    return true
end

--- Where the player is and the creature it has as target: { map, x, y, npc,
--- name }, 0 for what the client does not tell.
function Reports:context()
    local platform = self.core.platform
    local api = platform.api
    local maps = api.C_Map
    local map = maps and platform:read(maps.GetBestMapForUnit, "player")
    map = addon.isInteger(map, 1, 1000000) and map or 0
    local x, y = nil, nil
    if map > 0 then
        x, y = addon.FieldData.standing(platform, map)
    end
    local entry, name = addon.FieldData.creature(platform, "target"), nil
    if entry then
        name = platform:read(api.UnitName, "target")
    end
    return {
        map = map,
        x = math.floor((x or 0) * 1000 + 0.5),
        y = math.floor((y or 0) * 1000 + 0.5),
        npc = entry or 0,
        name = addon.Profile.validText(name, 160) and name or nil,
    }
end

-- Stores a report and has it sent. The administrator's own go straight in.
function Reports:file(row)
    local core = self.core
    local at = core.platform:serverTime()
    if not at or not core:ready() then
        return "reportUnavailable"
    end
    row.id = core.platform:nonce(core.character)
    row.at, row.version = at, addon.version
    if not valid(row, at) then
        return "reportInvalid"
    end
    if core:localAdministrator() then
        return self:keep(row, core.character) and "reportKept" or "reportFull"
    end
    if not append(self:own(true).rows, row, reasons[row.reason]) then
        return "reportFull"
    end
    self.nextLook = nil
    self:changed()
    return "reportSaved"
end

--- A report written by hand: { page, subject, reason, text }, with the
--- `context` that was on screen. Returns the key of its message.
function Reports:submit(report, context)
    local text = (report.text or ""):gsub("%c+", " ")
    text = addon.trim(Records.clean(text):gsub("|", ""))
    if #text < Reports.minimumText then
        return "reportShort"
    elseif #text > Reports.maximumText then
        return "reportLong"
    end
    context = context or {}
    local placed = report.reason == "place"
    return self:file({
        page = report.page,
        reason = report.reason,
        subject = report.subject or "",
        map = placed and context.map or 0,
        x = placed and context.x or 0,
        y = placed and context.y or 0,
        npc = context.npc or 0,
        text = text,
    })
end

--- QUEST_DETAIL ("start") and QUEST_COMPLETE ("finish"): whoever gives or
--- takes back a quest stands somewhere else than published.
function Reports:quest(role)
    local core = self.core
    local platform = core.platform
    local api = platform.api
    local id = platform:read(api.GetQuestID)
    local entry = addon.Profile.id(id) and core:ready() and addon.FieldData.creature(platform, "npc")
    if not entry or platform:read(api.IsInInstance) == true then
        return
    end
    local name = platform:read(api.UnitName, "npc")
    local here = self:context()
    if here.map == 0 or here.x + here.y == 0 or not addon.Profile.validText(name, 60) or #name < 3 then
        return
    end
    if Reports.matches(id, role, here) then
        return
    end
    -- Told once, and again only after the published place has changed.
    local place = Reports.published(id, role)
    local mark = place and ("%d %s %s"):format(place.map, place.x, place.y) or "none"
    local own, key = self:own(true), role .. id
    if own.told[key] == mark or not own.told[key] and addon.count(own.told) >= maxTold then
        return
    end
    local status = self:file({
        page = "rewardExperience",
        reason = role,
        subject = "quest:" .. id,
        map = here.map,
        x = here.x,
        y = here.y,
        npc = entry,
        text = Records.clean(name),
    })
    if status == "reportSaved" or status == "reportKept" then
        own.told[key] = mark
    end
end

--- The published place of a quest, by "start" or "finish".
function Reports.published(id, role)
    local place = addon.QuestPlaces[role](id)
    return place and place.map and place.x and place or nil
end

--- Whether a place in thousandths agrees with the published one.
function Reports.matches(id, role, here)
    local place = Reports.published(id, role)
    return place ~= nil
        and place.map == here.map
        and math.abs(place.x - here.x / 10) <= Reports.questDistance
        and math.abs(place.y - here.y / 10) <= Reports.questDistance
end

function Reports.byHand(row)
    return reasons[row.reason] == "hand"
end

--- The reports of the inbox as { key, row }, the newest first. Those of the
--- addon that the data of this version already corrects are taken out.
function Reports:list(group)
    local inbox, result = self:inbox(), {}
    for key, row in pairs(inbox and inbox.rows or {}) do
        if reasons[row.reason] == group then
            if group == "seen" and Reports.matches(tonumber(row.subject:match("%d+")), row.reason, row) then
                inbox.rows[key] = nil
            else
                result[#result + 1] = { key = key, row = row }
            end
        end
    end
    table.sort(result, function(a, b)
        return a.row.at > b.row.at or a.row.at == b.row.at and a.key < b.key
    end)
    return result
end

--- Takes reports out for good, and the differences of DataCheck by their key.
function Reports:remove(keys)
    local inbox, at = self:inbox(), self.core.platform:serverTime()
    if not inbox or not at then
        return
    end
    for _, key in ipairs(keys) do
        inbox.rows[key], inbox.done[key] = nil, at
    end
    while addon.count(inbox.done) > maxDone do
        local oldest
        for key, when in pairs(inbox.done) do
            oldest = (not oldest or when < inbox.done[oldest]) and key or oldest
        end
        inbox.done[oldest] = nil
    end
    self:changed()
end

--- The reports by hand that arrived since the list was last open.
function Reports:unread()
    local inbox = self:inbox()
    return inbox and tonumber(inbox.unread) or 0
end

function Reports:read()
    local inbox = self:inbox()
    if inbox then
        inbox.unread = 0
    end
end

-- Exchange ------------------------------------------------------------------

function Reports:start(now)
    if self.registered or not self.core.platform:register(Reports.prefix) then
        return
    end
    self.registered = true
    self.queue, self.tries = {}, {}
    self.fragments = addon.FragmentBuffer.new(36, 6)
    self.nextLook = now + 20
    self:gather()
end

-- The other characters of this account can never be online together with the
-- administrator: their reports are already here.
function Reports:gather()
    local core = self.core
    local all, at = core.guild and core.guild.dataReports, core.platform:serverTime()
    if type(all) ~= "table" or not at or not core:localAdministrator() then
        return
    end
    for author, own in pairs(all) do
        local left = {}
        for _, row in ipairs(type(own) == "table" and type(own.rows) == "table" and own.rows or {}) do
            if valid(row, at) and not self:keep(row, author) then
                left[#left + 1] = row
            end
        end
        if type(own) == "table" then
            own.rows = left
        end
    end
end

function Reports:receive(message, channel, sender, now)
    local at = self.core.platform:serverTime()
    if channel ~= "WHISPER" or not at or not Records.packet(message) then
        return
    end
    local core = self.core
    local id = message:match("^A|(%x+)$")
    if id then
        local own = addon.Permissions.isAdministrator(core.roster, sender) and self:own()
        for index, row in ipairs(own and own.rows or {}) do
            if row.id == id then
                table.remove(own.rows, index)
                self:changed()
                break
            end
        end
        return
    end
    if not core:localAdministrator() then
        return
    end
    local digest, index, total, part = Records.fragment(message, Reports.maxParts)
    local body = digest
        and self.fragments:push(sender .. ":" .. digest, sender, digest, index, total, part, now)
    local row = body and Reports.unpack(body, at)
    if row and self:keep(row, sender) and #self.queue < maxQueue then
        self.queue[#self.queue + 1] = { message = "A|" .. row.id, recipient = sender }
    end
end

-- Queues the oldest report whose turn has come, while the administrator is
-- online with the addon. Without an answer it goes again, ever more rarely.
function Reports:look(now)
    self.nextLook = now + 10
    local core = self.core
    local own = self:own()
    if not own or #own.rows == 0 or #self.queue > 0 or core:localAdministrator() then
        return
    end
    local member = addon.Permissions.administrator(core.roster)
    if not member or not core.sync or not core.sync.peers[member.guid] then
        return
    end
    local at = core.platform:serverTime()
    for index = #own.rows, 1, -1 do
        if not at or not valid(own.rows[index], at) then
            table.remove(own.rows, index)
        end
    end
    for _, row in ipairs(own.rows) do
        local try = self.tries[row.id] or { count = 0, at = now }
        if now >= try.at then
            self.tries[row.id] = try
            try.count = math.min(try.count + 1, #retries)
            try.at = now + retries[try.count]
            for _, frame in ipairs(Reports.pack(row) or {}) do
                self.queue[#self.queue + 1] = { message = frame, recipient = member.guid }
            end
            self.nextLook = now + 2
            return
        end
    end
end

function Reports:tick(now, allowed)
    if not self.registered then
        return false
    end
    if self.nextLook == nil or now >= self.nextLook then
        self:look(now)
    end
    local packet = self.queue[1]
    if not allowed or not packet or now < (self.nextSend or 0) then
        return false
    end
    local result = self.core:sendAddon(packet.message, packet.recipient, Reports.prefix)
    self.nextSend = now + (result == "throttled" and 3 or 1)
    if result ~= "throttled" then
        table.remove(self.queue, 1)
    end
    return true
end
