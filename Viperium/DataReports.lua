local _, addon = ...
local Records = addon.RecordWire

-- Differences between the published data and the game that only the client of
-- the member who meets them can see: the place of a quest, the loot of a boss,
-- the reputation a quest gives (DataWatch) and what a merchant lacks. The addon
-- finds them by itself and nobody writes anything. They wait on that client
-- until the administrator is online, go to that character alone and are kept
-- there until it takes them out. What FieldData shares with the whole guild
-- is compared by DataCheck instead.
--
--   Q|id,...    whisper   what a member has seen: does the administrator know?
--   K|id,...    whisper   known: nothing to send, now or ever
--   W|id,...    whisper   not known: send it
--   D|...       whisper   one report, in the fragments of RecordWire
--
-- A difference has the same id on every client, made of what it is about and
-- of the published value, so it is sent once and by one member only. A new
-- published value that is wrong too makes a new difference.
--
-- The author is always the sender the transport verified, never a field of
-- the message.
local Reports = { prefix = "VIPERIUMV1" }
Reports.__index = Reports
addon.DataReports = Reports

local DAY = 86400
Reports.maxParts = 3
Reports.maximumText = 60 -- bytes of a name
-- Waiting on one client, and kept by the administrator from one member and
-- from everybody.
Reports.waiting, Reports.member, Reports.total = 100, 100, 1000
Reports.lifetime = 90 * DAY
-- A quest giver this far from the published place, in hundredths of the map,
-- is elsewhere: the player stands some steps away and some of them walk.
Reports.questDistance = 4
-- What was dealt with is remembered, far beyond what can wait at once.
local maxDone, maxTold, maxQueue = 5000, 2000, 60
local maxAsked = 12 -- ids in one packet
local retries = { 300, 900, 1800, 3600 }
-- This traffic is the least important of the addon, so it is slow on purpose.
-- Seconds between two messages of one client; before asking about something
-- new, to ask once about all of it; at most before the first question to the
-- administrator who is back, so that a guild does not ask all together. And
-- how many reports the administrator wants from one member at a time.
Reports.pace, Reports.settle, Reports.spread, Reports.wanted = 5, 30, 300, 4

-- What each kind is about, and whether it has a place.
--   start, finish  who gives a quest and who takes it back
--   loot           an item of a boss that the data gives to another or to none
--   gain           the reputation a quest gave
--   stock          a supply that a merchant of the data does not sell
--   blocked        something of the addon that the client refused
--                  (GameWindows.lua): `subject` is the build of the client,
--                  `amount` how often and `npc` the state, see `blocked` below
local kinds = {
    start = { subject = "quest", place = true },
    finish = { subject = "quest", place = true },
    loot = { subject = "item" },
    gain = { subject = "quest", amount = 100000 },
    stock = { subject = "item" },
    blocked = { subject = "build", amount = 100000, text = 160 },
}

--- { id, at, mark, version, kind, subject, map, x, y, npc, amount, text }: the
--- position in thousandths of the map, the creature or, for `gain`, the
--- faction, the points earned and the name of the creature or faction. What a
--- kind does not have is 0. `mark` stands for the published value and `id` is
--- made from the row by whoever reads it, never sent.
local function valid(row, at)
    local spec = kinds[row.kind]
    local limit = spec and spec.place and 1000 or 0
    return spec ~= nil
        and addon.isHex(row.mark, 8)
        and addon.isInteger(row.at, at - Reports.lifetime, at + 120)
        and type(row.version) == "string"
        and #row.version <= 24
        and row.version:find("^[%w%.%-]+$") ~= nil
        and type(row.subject) == "string"
        and addon.isInteger(
            tonumber(row.subject:match("^" .. spec.subject .. ":(%d%d?%d?%d?%d?%d?%d?)$")),
            1,
            9999999
        )
        and addon.isInteger(row.map, spec.place and 1 or 0, spec.place and 1000000 or 0)
        and addon.isInteger(row.x, 0, limit)
        and addon.isInteger(row.y, 0, limit)
        and addon.isInteger(row.amount, 0, spec.amount or 0)
        and addon.isInteger(row.npc, 1, 100000000)
        and addon.Profile.validText(row.text, spec.text or Reports.maximumText)
        and not row.text:find("|", 1, true)
end

function Reports.pack(row)
    return Records.frames(
        table.concat({
            row.mark,
            row.at,
            row.version,
            row.kind,
            row.subject,
            row.map,
            row.x,
            row.y,
            row.npc,
            row.amount,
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
        mark = fields[1],
        at = Records.number(fields[2]),
        version = fields[3],
        kind = fields[4],
        subject = fields[5],
        map = Records.number(fields[6]),
        x = Records.number(fields[7]),
        y = Records.number(fields[8]),
        npc = Records.number(fields[9]),
        amount = Records.number(fields[10]),
        text = Records.clean(Records.unescape(fields[11])),
    }
    if not row.text or not valid(row, at) then
        return nil
    end
    row.id = Reports.identity(row)
    return row
end

function Reports.new(core)
    return setmetatable({ core = core, revision = 0 }, Reports)
end

function Reports:reset()
    self.registered, self.queue, self.fragments, self.tries = nil, nil, nil, 0
    self.nextSend, self.nextLook = nil, nil
    self.finishing, self.earning, self.expected = nil, nil, nil
end

--- What the characters of this account have to tell and what they already
--- told: { rows, told = { [id] = time } }.
function Reports:own(create)
    local guild = self.core.guild
    local own = guild and guild.dataReports
    if type(own) == "table" and type(own.rows) == "table" and type(own.told) == "table" then
        return own
    elseif not guild or not create then
        return nil
    end
    own = { rows = {}, told = {} }
    guild.dataReports = own
    return own
end

--- What the administrator gathered: rows[id] = report, with everybody who saw
--- it in `seen`, and the ids already dealt with, which nobody sends again.
function Reports:inbox()
    local guild = self.core.guild
    if not guild or not self.core:localAdministrator() then
        return nil
    end
    local inbox = guild.reportInbox
    if type(inbox) ~= "table" or type(inbox.rows) ~= "table" or type(inbox.done) ~= "table" then
        inbox = { rows = {}, done = {} }
        guild.reportInbox = inbox
    end
    return inbox
end

function Reports:changed()
    self.revision = self.revision + 1
end

--- The id of a difference: what it is about and the published value. Neither
--- the exact place nor the points, which change a little for each member.
function Reports.identity(row)
    return addon.sha256(table.concat({ row.kind, row.subject, row.map, row.npc, row.mark }, "|")):sub(1, 16)
end

-- Remembers an id, and forgets the oldest ones beyond `limit`.
local function remember(list, id, at, limit)
    list[id] = at
    while addon.count(list) > limit do
        local oldest
        for key, when in pairs(list) do
            oldest = (not oldest or when < list[oldest]) and key or oldest
        end
        list[oldest] = nil
    end
end

-- Keeps a report of `author`. Returns whether it needs no other message: a
-- member with too many, or a full list, is refused until there is room.
function Reports:keep(row, author)
    local inbox = self:inbox()
    if not inbox then
        return false
    elseif self:known(row.id, author) then
        return true
    elseif Reports.corrected(self.core.platform, row) then
        remember(inbox.done, row.id, row.at, maxDone)
        return true
    end
    local mine, all = 0, 0
    for _, other in pairs(inbox.rows) do
        all, mine = all + 1, mine + (other.author == author and 1 or 0)
    end
    if mine >= Reports.member or all >= Reports.total then
        return false
    end
    row.author, row.seen = author, { [author] = true }
    inbox.rows[row.id] = row
    self:changed()
    return true
end

--- Whether the administrator knows a difference; `author` saw it as well.
function Reports:known(id, author)
    local inbox = self:inbox()
    local row = inbox and inbox.rows[id]
    if row and not row.seen[author] and addon.count(row.seen) < Reports.total then
        row.seen[author] = true
        self:changed()
    end
    return row ~= nil or inbox ~= nil and inbox.done[id] ~= nil
end

--- Stores a difference and has it sent, unless this account already told it.
--- The administrator's own go straight in.
function Reports:file(row)
    local core = self.core
    local at = core.platform:serverTime()
    if not at or not core:ready() then
        return false
    end
    row.at, row.version = at, addon.version
    row.map, row.x, row.y, row.amount = row.map or 0, row.x or 0, row.y or 0, row.amount or 0
    row.mark = addon.sha256(Reports.mark(row)):sub(1, 8)
    if not valid(row, at) then
        return false
    end
    row.id = Reports.identity(row)
    if core:localAdministrator() then
        return self:keep(row, core.character)
    end
    local own = self:own(true)
    if own.told[row.id] then
        return false
    end
    if #own.rows >= Reports.waiting then
        -- Not told after all: whoever meets it again tells it.
        own.told[table.remove(own.rows, 1).id] = nil
    end
    own.rows[#own.rows + 1] = row
    remember(own.told, row.id, at, maxTold)
    self:soon()
    self:changed()
    return true
end

--- One refusal of the client, from GameWindows.lua. The text has no name of a
--- player: event, function, page, what was done before and the marked values.
--- `npc` is 1, 2 more with the gamepad interface and 4 more in combat.
function Reports:blocked(row)
    local build = tonumber(self.core.build and self.core.build.build)
    local text = table.concat({ row.event, row.method, row.page, row.after }, " ")
    if row.marks ~= "" then
        text = text .. " " .. row.marks
    end
    if row.events and row.events ~= "" then
        text = text .. " " .. row.events
    end
    if row.from and row.from ~= "" then
        text = text .. " " .. row.from
    end
    return self:file({
        kind = "blocked",
        subject = "build:" .. (build or 1),
        npc = 1 + (row.gamepad and 2 or 0) + (row.combat and 4 or 0),
        amount = row.count,
        text = text:sub(1, kinds.blocked.text),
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
    local map, x, y = addon.FieldData.whereabouts(platform)
    if not x or not addon.Profile.validText(name, Reports.maximumText) then
        return
    end
    local here = { map = map, x = math.floor(x * 1000 + 0.5), y = math.floor(y * 1000 + 0.5), npc = entry }
    if Reports.matches(platform, id, role, here) then
        return
    end
    self:file({
        kind = role,
        subject = "quest:" .. id,
        map = here.map,
        x = here.x,
        y = here.y,
        npc = entry,
        text = Records.clean(name),
    })
end

--- A merchant (creature ID) whose window lacks a supply that the data gives it.
function Reports:stock(npc, item)
    local platform = self.core.platform
    local name = platform:read(platform.api.UnitName, "npc")
    if addon.Profile.validText(name, Reports.maximumText) then
        self:file({ kind = "stock", subject = "item:" .. item, npc = npc, text = Records.clean(name) })
    end
end

--- The published places of a quest, by "start" or "finish": one for each
--- character who gives it or takes it back.
function Reports.published(id, role)
    local places = {}
    for _, place in ipairs(addon.QuestPlaces.ends(id, role)) do
        if place.map and place.x then
            places[#places + 1] = place
        end
    end
    return places
end

--- Whether a place in thousandths agrees with one of the published ones. Who
--- walks is met as far from it as the way goes, and a point on another map (a
--- zone beside, or the continent) is the same when it is there on this one.
function Reports.matches(platform, id, role, here)
    local reach = Reports.questDistance + (addon.QuestWalkers[here.npc] or 0)
    for _, place in ipairs(Reports.published(id, role)) do
        if addon.DataCheck.near(platform, place, here.map, here.x / 10, here.y / 10, reach) then
            return true
        end
    end
    return false
end

--- The published value a report disagrees with, as text; "none" without one.
function Reports.mark(row)
    -- Each refusal is one report for each version: a later one that still has
    -- it is news.
    if row.kind == "blocked" then
        return row.version .. " " .. row.text
    end
    local id = tonumber(row.subject:match("%d+"))
    if row.kind == "loot" then
        local creatures = addon.DataWatch.droppedBy(id)
        return creatures[1] and table.concat(creatures, ",") or "none"
    elseif row.kind == "gain" then
        return tostring(addon.DataWatch.gains(id)[row.npc].gain)
    elseif row.kind == "stock" then
        return "sold"
    end
    local places = {}
    for index, place in ipairs(Reports.published(id, row.kind)) do
        places[index] = ("%d %s %s"):format(place.map, place.x, place.y)
    end
    return places[1] and table.concat(places, ",") or "none"
end

--- Whether the data of this version agrees with a report.
function Reports.corrected(platform, row)
    if row.kind == "blocked" then
        return false
    end
    local id = tonumber(row.subject:match("%d+"))
    if row.kind == "loot" then
        return addon.DataWatch.drops({ row.npc }, id) ~= false
    elseif row.kind == "gain" then
        local quest = (addon.DataWatch.gains(id) or {})[row.npc]
        return not quest or addon.DataWatch.agrees(quest.gain, row.amount)
    elseif row.kind == "stock" then
        return not addon.contains(addon.RewardRecipeMaterials.merchantStock(row.npc), id)
    end
    return Reports.matches(platform, id, row.kind, row)
end

--- The reports of the inbox, the newest first. Those that the data of this
--- version already corrects are taken out.
function Reports:list()
    local inbox, result, at = self:inbox(), {}, self.core.platform:serverTime()
    for id, row in pairs(inbox and inbox.rows or {}) do
        if at and Reports.corrected(self.core.platform, row) then
            inbox.rows[id] = nil
            remember(inbox.done, id, at, maxDone)
        else
            result[#result + 1] = row
        end
    end
    table.sort(result, function(a, b)
        return a.at > b.at or a.at == b.at and a.id < b.id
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
        inbox.rows[key] = nil
        inbox.done[key] = at
    end
    -- Counted once for all the keys, not once for each.
    local excess = addon.count(inbox.done) - maxDone
    if excess > 0 then
        local ids = {}
        for id in pairs(inbox.done) do
            ids[#ids + 1] = id
        end
        table.sort(ids, function(a, b)
            local left, right = inbox.done[a], inbox.done[b]
            return left < right or left == right and a < b
        end)
        for index = 1, excess do
            inbox.done[ids[index]] = nil
        end
    end
    self:changed()
end

-- Exchange ------------------------------------------------------------------

function Reports:start(now)
    if self.registered or not self.core.platform:register(Reports.prefix) then
        return
    end
    self.registered = true
    self.queue, self.tries, self.expected = {}, 0, {}
    self.fragments = addon.FragmentBuffer.new(36, 6)
    self.nextLook, self.away = now + 20, true
    self:gather()
end

-- What this account's other characters saw: they can never be online together
-- with the administrator, and their reports are already here.
function Reports:gather()
    local core = self.core
    local own, at = self:own(), core.platform:serverTime()
    if not own or not at or not core:localAdministrator() then
        return
    end
    local left = {}
    for _, row in ipairs(own.rows) do
        if valid(row, at) and not self:keep(row, core.character) then
            left[#left + 1] = row
        end
    end
    own.rows = left
end

-- The ids of a packet, or nil when one is not an id.
local function ids(message)
    local result = addon.fields(message:sub(3), ",")
    for _, id in ipairs(result) do
        if not addon.isHex(id, 16) then
            return nil
        end
    end
    return #result <= maxAsked and result or nil
end

-- Asks shortly, not at every single event.
function Reports:soon()
    self.nextLook, self.tries = (self.core.platform:time() or 0) + Reports.settle, 0
end

-- Queues ids for somebody, together with those of the same kind that already
-- wait for the same member. Returns whether there was room.
function Reports:push(kind, list, recipient)
    if not list[1] then
        return true
    end
    for _, packet in ipairs(self.queue) do
        if packet.kind == kind and packet.recipient == recipient and packet.size + #list <= maxAsked then
            packet.message = packet.message .. "," .. table.concat(list, ",")
            packet.size = packet.size + #list
            return true
        end
    end
    if #self.queue >= maxQueue then
        return false
    end
    self.queue[#self.queue + 1] = {
        message = kind .. "|" .. table.concat(list, ","),
        recipient = recipient,
        kind = kind,
        size = #list,
    }
    return true
end

-- The administrator's answer: what is known is over, what is wanted leaves.
function Reports:answered(kind, list, sender, at)
    local own, answer = self:own(), {}
    for _, id in ipairs(list) do
        answer[id] = true
    end
    for index = own and #own.rows or 0, 1, -1 do
        local row = own.rows[index]
        if answer[row.id] and kind == "K" then
            table.remove(own.rows, index)
            self:soon()
            self:changed()
        elseif answer[row.id] and valid(row, at) and #self.queue < maxQueue then
            for _, frame in ipairs(Reports.pack(row) or {}) do
                self.queue[#self.queue + 1] = { message = frame, recipient = sender }
            end
        end
    end
end

function Reports:receive(message, channel, sender, now)
    local at = self.core.platform:serverTime()
    if channel ~= "WHISPER" or not at or not Records.packet(message) then
        return
    end
    local core = self.core
    local kind = message:match("^([QKW])|")
    local list = kind and ids(message)
    if list and kind ~= "Q" then
        if addon.Permissions.isAdministrator(core.roster, sender) then
            self:answered(kind, list, sender, at)
        end
        return
    end
    if kind and not list or not core:localAdministrator() then
        return
    end
    if list then
        for id, till in pairs(self.expected) do
            if now >= till then
                self.expected[id] = nil
            end
        end
        local known, wanted, room = {}, {}, addon.count(self:inbox().rows) < Reports.total
        for _, id in ipairs(list) do
            if self:known(id, sender) then
                known[#known + 1] = id
            elseif room and #wanted < Reports.wanted and now >= (self.expected[id] or 0) then
                wanted[#wanted + 1] = id
            end
        end
        self:push("K", known, sender)
        if self:push("W", wanted, sender) then
            -- One member sends it; the others ask again and it is known.
            for _, id in ipairs(wanted) do
                self.expected[id] = now + 120
            end
        end
        return
    end
    local digest, index, total, part = Records.fragment(message, Reports.maxParts)
    local body = digest
        and self.fragments:push(sender .. ":" .. digest, sender, digest, index, total, part, now)
    local row = body and Reports.unpack(body, at)
    if row and self:keep(row, sender) then
        self.expected[row.id] = nil
        self:push("K", { row.id }, sender)
    end
end

-- Asks the administrator, online with the addon, what it does not know yet.
-- Without an answer it asks again, ever more rarely.
function Reports:look(now)
    self.nextLook = now + 10
    local core = self.core
    if core:localAdministrator() then
        return
    end
    local member = addon.Permissions.administrator(core.roster)
    if not member or not core.sync or not core.sync.peers[member.guid] then
        self.tries, self.away = 0, true
        return
    end
    if self.away then
        -- The administrator is back: everybody asks, one after the other.
        self.away = nil
        self.nextLook = now + core.platform.jitter() / 4 * Reports.spread
        return
    end
    local own = self:own()
    if not own or #own.rows == 0 or #self.queue > 0 then
        return
    end
    -- A version with other data may agree now, or be wrong in another way.
    local at, list = core.platform:serverTime(), {}
    for index = #own.rows, 1, -1 do
        local row = own.rows[index]
        if not at or not valid(row, at) or Reports.corrected(core.platform, row) then
            table.remove(own.rows, index)
            -- Waited too long: whoever meets it again tells it again.
            own.told[row.id] = nil
        elseif row.version ~= addon.version then
            row.version = addon.version
            row.mark = addon.sha256(Reports.mark(row)):sub(1, 8)
            row.id = Reports.identity(row)
            remember(own.told, row.id, at, maxTold)
        end
    end
    for index = 1, math.min(#own.rows, maxAsked) do
        list[index] = own.rows[index].id
    end
    self:push("Q", list, member.guid)
    self.tries = math.min(self.tries + 1, #retries)
    -- Many wait for the same administrator: not all at the same second.
    self.nextLook = now + retries[self.tries] + 4 * core.platform.jitter()
end

-- In a fight, a dungeon or a battleground nothing is asked, sent or answered:
-- whoever waits asks again later.
function Reports:paused()
    local platform = self.core.platform
    return platform:inCombat() or platform:read(platform.api.IsInInstance) == true
end

function Reports:tick(now, allowed)
    if not self.registered then
        return false
    end
    addon.DataWatch.tick(self, now)
    if self:paused() then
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
    self.nextSend = now + (result == "throttled" and 30 or Reports.pace)
    if result ~= "throttled" then
        table.remove(self.queue, 1)
    end
    return true
end
