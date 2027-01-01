local _, addon = ...
local Wire = addon.RecordWire
-- "Lo voglio": the pieces a character saved to get them one day, and the ones
-- among them that are being followed (WishRoad makes the way out of those). The
-- list is private data of the character; the guild hears only the IDs, unless
-- the option is off, so that members see who else looks for a piece.
local Wishes = {}
Wishes.__index = Wishes
addon.Wishes = Wishes
-- Hidden for now (owner, 2026-12-31): nothing of the list is shown, changed,
-- sent or heard, and what was saved stays where it is. `true` brings it all
-- back, with the key to put again in Bindings.xml (see DECISIONS.md).
Wishes.enabled = false

local Codec = { prefix = "VIPERIUMWI1", maxParts = 3 }
Wishes.prefix, Wishes.codec = Codec.prefix, Codec
-- Pieces followed together, and saved in all.
Wishes.limit = 12
Wishes.capacity = 200
-- IDs told to the guild, the newest first.
Wishes.shared = 60
-- A list nobody confirmed for this long is dropped.
Wishes.lifetime = 30 * 86400
-- Seconds between a change and the message: several changes make one.
Wishes.delay = 20

function Wishes.new(core)
    return setmetatable({ core = core, revision = 0 }, Wishes)
end

function Wishes:reset()
    self.transport, self.shareAt, self.probed, self.nextReply = nil, nil, nil, nil
    self.checkAt, self.kept = nil, nil
end

local function valid(id)
    return addon.isInteger(id, 1, 9999999)
end

-- The list ---------------------------------------------------------------------

--- { items = { [id] = { at, followed } }, changed } of this character.
function Wishes:own(create)
    local settings, owner = self.core.settings, self.core.character
    if not Wishes.enabled then
        return nil
    end
    if type(settings) ~= "table" or not owner then
        return nil
    end
    if type(settings.wishes) ~= "table" then
        if not create then
            return nil
        end
        settings.wishes = {}
    end
    local own = settings.wishes[owner]
    if type(own) ~= "table" or type(own.items) ~= "table" then
        if not create then
            return nil
        end
        own = { items = {} }
        settings.wishes[owner] = own
    end
    return own
end

--- The saved pieces, the newest first: { id, at, followed }.
function Wishes:list()
    local own, rows = self:own(), {}
    for id, row in pairs(own and own.items or {}) do
        if valid(id) and type(row) == "table" and type(row.at) == "number" then
            rows[#rows + 1] = { id = id, at = row.at, followed = row.followed }
        end
    end
    table.sort(rows, function(a, b)
        if a.at ~= b.at then
            return a.at > b.at
        end
        return a.id > b.id
    end)
    return rows
end

--- The IDs of the followed pieces, in the order they were chosen.
function Wishes:followed()
    local rows, ids = {}, {}
    for _, row in ipairs(self:list()) do
        if row.followed then
            rows[#rows + 1] = row
        end
    end
    table.sort(rows, function(a, b)
        if a.followed ~= b.followed then
            return a.followed < b.followed
        end
        return a.id < b.id
    end)
    for index, row in ipairs(rows) do
        ids[index] = row.id
    end
    return ids
end

--- How many followed pieces were found since the list was last empty.
function Wishes:got()
    local own = self:own()
    return own and addon.isInteger(own.got, 0, 10001) and own.got or 0
end

--- The saved row of a piece, nil when it is not in the list.
function Wishes:get(id)
    local own = self:own()
    return own and own.items[id] or nil
end

local function count(own)
    local total = 0
    for _ in pairs(own.items) do
        total = total + 1
    end
    return total
end

-- The time of a change always grows: the guild keeps the newest list.
local function changed(self, own, at)
    own.changed = math.max(at, (own.changed or 0) + 1)
    self.revision = self.revision + 1
    self.shareAt = (self.core.platform:time() or 0) + Wishes.delay
end

--- Saves a piece: "saved", "known", "owned", "full" or "unavailable".
function Wishes:add(id)
    local core = self.core
    local at = valid(id) and core.platform:serverTime()
    local own = at and self:own(true)
    if not own then
        return "unavailable"
    elseif own.items[id] then
        return "known"
    elseif addon.ItemSteps.owned(core, id) then
        return "owned"
    elseif count(own) >= Wishes.capacity then
        return "full"
    end
    if next(own.items) == nil then
        own.got = nil
    end
    own.items[id] = { at = at }
    changed(self, own, at)
    return "saved"
end

function Wishes:remove(id)
    local own, at = self:own(), self.core.platform:serverTime()
    if not own or not at or not own.items[id] then
        return false
    end
    own.items[id] = nil
    changed(self, own, at)
    return true
end

--- Follows or pauses a saved piece. False when twelve are followed already.
function Wishes:follow(id, on)
    local own, row = self:own(), self:get(id)
    if not row then
        return false
    end
    if not on then
        row.followed = nil
    elseif not row.followed then
        local ids = self:followed()
        if #ids >= Wishes.limit then
            return false
        end
        local last = ids[#ids]
        row.followed = (last and own.items[last].followed or 0) + 1
    end
    self.revision = self.revision + 1
    return true
end

--- Pieces that were found leave the list; `ui` hears of each one.
function Wishes:collect()
    for _, row in ipairs(self:list()) do
        if addon.ItemSteps.owned(self.core, row.id) then
            local own = self:own()
            if self:remove(row.id) and row.followed then
                own.got = (addon.isInteger(own.got, 0, 10000) and own.got or 0) + 1
            end
            if self.core.wishFound then
                self.core.wishFound(row.id)
            end
        end
    end
end

--- Bags or equipment changed: the list is compared with them in a moment.
function Wishes:dirty()
    self.checkAt = self.checkAt or (self.core.platform:time() or 0) + 1
end

-- The guild ----------------------------------------------------------------------

function Wishes:start()
    if Wishes.enabled and not self.transport and self.core.platform:register(Codec.prefix) then
        self.transport = addon.RecordTransport.new(self.core, self, Codec)
        self:dirty()
    end
end

function Wishes:data(create)
    local guild = self.core.guild
    if guild and type(guild.wishes) ~= "table" and create then
        guild.wishes = {}
    end
    return guild and type(guild.wishes) == "table" and guild.wishes or nil
end

function Wishes:visible()
    return self.core.settings.wishesShared ~= false
end

--- The option in Opzioni: the guild hears of the change, an empty list too.
function Wishes:setVisible(on)
    self.core.settings.wishesShared = on and true or false
    local at, own = self.core.platform:serverTime(), self:own()
    if at and own then
        changed(self, own, at)
    end
end

function Codec.pack(at, ids)
    return ("W|%d|%s"):format(at, table.concat(ids, ","))
end

function Codec.unpack(body, at)
    local moment, list = body:match("^W|(%d+)|([%d,]*)$")
    moment = Wire.number(moment)
    if not moment or moment < 1 or moment > at + 120 then
        return nil
    end
    local ids, seen = {}, {}
    for part in list:gmatch("[^,]+") do
        local id = tonumber(part)
        if not valid(id) or seen[id] or #ids >= Wishes.shared then
            return nil
        end
        ids[#ids + 1], seen[id] = id, true
    end
    return { at = moment, ids = ids }
end

-- What the guild hears of the own list; nil when it never had anything.
function Wishes:packets()
    local own = self:own()
    if not own or not own.changed then
        return nil
    end
    local ids = {}
    for _, row in ipairs(self:visible() and self:list() or {}) do
        if #ids < Wishes.shared then
            ids[#ids + 1] = row.id
        end
    end
    return Wire.frames(Codec.pack(own.changed, ids), Codec.maxParts)
end

--- A list of the guild. The transport knows who sent it: it is always theirs.
function Wishes:acceptSnapshot(row, actor, at)
    local core = self.core
    if not core:verified() or not core.roster.members[actor] or actor == core.character then
        return false
    end
    local data = self:data(true)
    local previous = data[actor]
    if type(previous) == "table" and previous.at >= row.at then
        previous.heard = previous.at == row.at and at or previous.heard
        return false
    end
    data[actor] = { at = row.at, heard = at, ids = row.ids }
    self.revision = self.revision + 1
    return true
end

function Wishes:recover(recipient, now)
    if now < (self.nextReply or 0) then
        return false
    end
    self.nextReply = now + 5
    self.transport:enqueue(self:packets(), recipient)
end

-- Members gone, lists nobody confirmed and damaged rows.
function Wishes:prune(at)
    local members = self.core.roster and self.core.roster.members
    for guid, row in pairs(members and self:data() or {}) do
        local sound = type(row) == "table"
            and type(row.at) == "number"
            and type(row.ids) == "table"
            and type(row.heard) == "number"
        if not sound or not members[guid] or at - row.heard > Wishes.lifetime then
            self:data()[guid] = nil
        end
    end
end

function Wishes:tick(now, allowed)
    local core = self.core
    if self.checkAt and now >= self.checkAt then
        self.checkAt = nil
        self:collect()
    end
    if not self.transport then
        return false
    end
    local at = core.platform:serverTime()
    if not self.probed then
        self.probeAt = self.probeAt or now + 20 + core.platform.jitter() * 20
        if at and now >= self.probeAt and core:transportReady() and self.transport:enqueue({ "H" }) then
            self.probed, self.probeAt = true, nil
            -- Who asked before this one came, or was away at the last change, has no other
            -- way to know it.
            self.shareAt = self.shareAt or now
            self:prune(at)
        end
    elseif self.shareAt and now >= self.shareAt and core:transportReady() then
        self.shareAt = nil
        self.transport:enqueue(self:packets(), nil, "wishes")
    end
    return self.transport:tick(now, allowed)
end

-- Who looks for what ---------------------------------------------------------------

local function byPresence(a, b)
    if a.online ~= b.online then
        return a.online
    end
    return a.name < b.name
end

local function entry(guid, member, items)
    return {
        guid = guid,
        name = member.target or "?",
        classID = member.classID,
        online = not addon.RosterReader.away(member),
        items = items,
    }
end

-- The other members with something `wanted` in their list, who is online first.
function Wishes:seeking(wanted)
    local rows, members = {}, self.core.roster and self.core.roster.members or {}
    for guid, row in pairs(Wishes.enabled and self:data() or {}) do
        local member, items = members[guid], {}
        for _, id in ipairs(member and type(row) == "table" and row.ids or {}) do
            if wanted(id) then
                items[#items + 1] = id
            end
        end
        if #items > 0 and guid ~= self.core.character then
            rows[#rows + 1] = entry(guid, member, items)
        end
    end
    table.sort(rows, byPresence)
    return rows
end

--- Who looks for a piece: { guid, name, classID, online, items }.
function Wishes:seekers(id)
    return self:seeking(function(other)
        return other == id
    end)
end

--- Who looks for pieces of a dungeon, with the pieces. Lists of dungeons ask it
--- for every row: the answer is kept for a few seconds.
function Wishes:seekersIn(key)
    local now, kept = self.core.platform:time() or 0, self.kept
    if not kept or kept.revision ~= self.revision or now >= kept.til or now < kept.til - 10 then
        kept = { revision = self.revision, til = now + 10, rows = {} }
        self.kept = kept
    end
    kept.rows[key] = kept.rows[key]
        or self:seeking(function(id)
            return #addon.DungeonCatalogue.sources(key, id) > 0
        end)
    return kept.rows[key]
end
