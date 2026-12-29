local _, addon = ...
-- Gilda › Annunci: the short texts that who leads the guild writes for all,
-- how they travel (VIPERIUMN1) and until when they hold.
local Wire = addon.RecordWire
local Codec = { prefix = "VIPERIUMN1", maxParts = 4 }
local Service = {}
Service.__index = Service
addon.Announcements = Service
Service.prefix, Service.codec = Codec.prefix, Codec

local day, limit = 86400, 96

local function key(row)
    return row.owner .. ":" .. row.id
end

local function valid(row, at)
    return addon.isGUID(row.owner)
        and addon.isHex(row.id, 16)
        and addon.isInteger(row.revision, 1, 4294967295)
        and addon.isInteger(row.changed, 1, at + 120)
        and addon.isInteger(row.expires, row.changed + 1, row.changed + 7 * day)
        and row.expires > at
        and (row.state == "A" or row.state == "X" or row.state == "M")
        and addon.CalendarEvent.validText(
            row.text,
            row.state == "A" and 1 or 0,
            row.state == "A" and 180 or 0
        )
end

function Codec.unpack(body, at)
    local owner, id, revision, changed, expires, state, message =
        body:match("^([^|]+)|([^|]+)|(%d+)|(%d+)|(%d+)|([AXM])|(.*)$")
    local row = {
        owner = owner,
        id = id,
        revision = Wire.number(revision),
        changed = Wire.number(changed),
        expires = Wire.number(expires),
        state = state,
        text = message and Wire.unescape(message),
    }
    return valid(row, at) and row or nil
end

function Codec.fragments(row)
    return Wire.frames(
        table.concat({
            row.owner,
            row.id,
            row.revision,
            row.changed,
            row.expires,
            row.state,
            Wire.escape(row.text),
        }, "|"),
        Codec.maxParts
    )
end

function Service.new(core)
    return setmetatable({ core = core }, Service)
end

function Service:reset()
    self.transport, self.nextProbe, self.nextReply, self.nextPrune = nil, nil, nil, nil
    self.probe = nil
    self.listCache = nil
end

function Service:start()
    if not self.transport and self.core.platform:register(Codec.prefix) then
        self.transport = addon.RecordTransport.new(self.core, self, Codec)
        -- The Home page shows announcements: ask at login, not when it opens.
        self.probe = (self.core.platform:time() or 0) + self.core.platform:probeDelay()
    end
end

function Service:data(create)
    local guild = self.core.guild
    if guild and type(guild.announcements) ~= "table" and create then
        guild.announcements = {}
    end
    return guild and type(guild.announcements) == "table" and guild.announcements
end

function Service:can(actor, capability)
    local core = self.core
    return addon.Permissions.can(core.roster, core.policy.record, actor, capability)
end

function Service:get(id, at)
    local row = (self:data() or {})[id]
    if
        row
        and row.state == "A"
        and row.expires > at
        and self.core.roster
        and self.core.roster.members[row.owner]
    then
        return row
    end
end

function Service:prune(at)
    for id, row in pairs(self:data() or {}) do
        if row.expires <= at then
            self.core.guild.announcements[id] = nil
            self.listCache = nil
        end
    end
end

function Service:list(at)
    local cached = self.listCache
    if cached and cached.roster == self.core.roster and at < cached.untilAt then
        return cached.rows
    end
    local rows, untilAt = {}, at + 2
    for id in pairs(self:data() or {}) do
        local row = self:get(id, at)
        if row then
            rows[#rows + 1] = row
            untilAt = math.min(untilAt, row.expires)
        end
    end
    table.sort(rows, function(a, b)
        return a.changed > b.changed or (a.changed == b.changed and key(a) < key(b))
    end)
    self.listCache = { roster = self.core.roster, untilAt = untilAt, rows = rows }
    return rows
end

--- Forgets the provisional copies of `actor`: they were present long enough
--- to confirm them and did not.
function Service:forgetCopies(actor)
    local data = self:data() or {}
    for id, row in pairs(data) do
        if row.copied and row.actor == actor then
            data[id], self.listCache = row.base, nil
        end
    end
end

-- `channel` is "COPY" for a provisional copy handed over by a third member.
function Service:acceptSnapshot(row, actor, at, channel)
    local core, copied = self.core, channel == "COPY"
    if
        not self.transport
        or not core:verified()
        or not valid(row, at)
        or not core.roster.members[row.owner]
    then
        return false
    end
    if row.state == "M" then
        if not self:can(actor, "moderatePublic") then
            return false
        end
    elseif actor ~= row.owner or (row.state ~= "X" and not self:can(actor, "publishAnnouncement")) then
        -- An author can always withdraw their own announcement, even after
        -- losing the rank that allowed them to publish it.
        return false
    end
    local id = key(row)
    local data = self:data(true)
    local held = data[id]
    -- A packet from the author ignores what a third member handed over.
    local previous = held
    if held and held.copied and held.actor == actor and not copied then
        previous = held.base
    end
    if previous then
        if
            row.expires ~= previous.expires
            or previous.state ~= "A"
            or (row.state ~= "M" and (row.revision <= previous.revision or row.changed < previous.changed))
        then
            return false
        end
    elseif not held then
        local count = 0
        self:prune(at)
        for _ in pairs(data) do
            count = count + 1
        end
        if count >= limit then
            return false
        end
    end
    row.actor = actor
    if copied then
        row.copied, row.base = true, held and (held.copied and held.base or not held.copied and held) or nil
    end
    data[id] = row
    self.listCache = nil
    local known = held and held.state == row.state and held.revision == row.revision
    if row.state == "A" and actor ~= core.character and not known then
        core:notify("noticeAnnouncement", false, nil, id, "announcements", id, row.changed)
        if addon.DebugLog then
            addon.DebugLog.event("announcement_received")
        end
    end
    return true
end

function Service:save(text, hours, previous, remove)
    local core = self.core
    local at = core.platform:serverTime()
    if not self.transport or not at or not core:transportReady() then
        return "unavailable"
    end
    if previous and self:get(key(previous), at) ~= previous then
        return "announcementConflict"
    end
    local moderation = remove and previous and previous.owner ~= core.character
    if moderation then
        if not self:can(core.character, "moderatePublic") then
            return "announcementDenied"
        end
    elseif
        (previous and previous.owner ~= core.character)
        or not (remove and previous or self:can(core.character, "publishAnnouncement"))
    then
        return "announcementDenied"
    end
    if (not previous and not addon.isInteger(hours, 1, 168)) or (not remove and type(text) ~= "string") then
        return "announcementInvalid"
    end
    local row = {
        owner = previous and previous.owner or core.character,
        id = previous and previous.id or core.platform:nonce("announcement:" .. core.character),
        revision = previous and previous.revision + 1 or 1,
        changed = at,
        expires = previous and previous.expires or at + hours * 3600,
        state = moderation and "M" or remove and "X" or "A",
        text = remove and "" or addon.trim(text),
    }
    if not valid(row, at) then
        return "announcementInvalid"
    end
    local id = key(row)
    if not self.transport.outbox:canEnqueue(1, id) then
        return "syncQueueFull"
    end
    if not self:acceptSnapshot(row, core.character, at) then
        return "announcementLimit"
    end
    self.transport:enqueue(Codec.fragments(row), nil, id)
    return remove and "announcementRemoved" or "announcementSaved"
end

function Service:touch()
    local now = self.core.platform:time()
    if
        self.transport
        and now
        and now >= (self.nextProbe or 0)
        and self.core:transportReady()
        and self.transport:enqueue({ "H" })
    then
        self.nextProbe = now + 90
    end
end

--- Answers who has just come back with every announcement of this character.
--- Returns false when it must be called again later: see ReplyTurns.
function Service:recover(recipient, now, at)
    -- With a nearly empty queue there is room for all of them.
    if now < (self.nextReply or 0) or #self.transport.queue > 12 then
        return false
    end
    self.nextReply = now + 5
    local rows = {}
    for _, row in pairs(self:data() or {}) do
        if row.actor == self.core.character and row.expires > at then
            rows[#rows + 1] = row
        end
    end
    table.sort(rows, function(a, b)
        return key(a) < key(b)
    end)
    for _, row in ipairs(rows) do
        self.transport:enqueue(Codec.fragments(row), recipient)
    end
end

function Service:tick(now, allowed)
    if self.transport and now >= (self.nextPrune or 0) then
        self.nextPrune = now + 60
        local at = self.core.platform:serverTime()
        if at then
            self:prune(at)
        end
    end
    if self.transport and self.probe and now >= self.probe then
        self.probe = nil
        self:touch()
    end
    return self.transport and self.transport:tick(now, allowed)
end
