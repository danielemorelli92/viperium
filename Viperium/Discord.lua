local _, addon = ...
local Wire, Desktop = addon.RecordWire, addon.DesktopData
-- The guild's Discord: who is there, the Discord name of each member, the
-- answers to the events and the invites. Here are what the app of this PC wrote
-- and the exchange with the guild; DiscordCodec.lua has the records,
-- DiscordNames.lua whose name is whose, DiscordLinks.lua the invites.
local Codec = { prefix = "VIPERIUMDS1", maxParts = 8 }
local Service = {}
Service.__index = Service
addon.Discord = Service
Service.prefix, Service.codec = Codec.prefix, Codec

-- An older list says nothing about who is there now.
Service.lifetime = 6 * 3600
-- Members who come online hear the invites again, at most this often.
Service.linkPause = 300
-- Other characters of one player in a record.
Service.altLimit = 30

function Service.new(core)
    return setmetatable({ core = core }, Service)
end

function Service:reset()
    self.transport, self.received, self.shareAt = nil, nil, nil
    self.shared, self.nextProbe, self.nextReply = nil, nil, nil
    self.linksAt, self.linksJoins, self.inherited = nil, nil, nil
    self.answerAt, self.asked, self.nameAt = nil, nil, nil
end

--- What the app of this PC wrote, read once for each session.
function Service:own(at)
    if not self.read then
        local source = self.core.platform.api.ViperiumDesktop
        self.read = {
            app = type(source) == "table",
            presence = Desktop.presence(source, at),
            me = Desktop.me(source, at),
            answers = Desktop.answers(source, at),
        }
    end
    return self.read
end

function Service:start()
    if not self.transport and self.core.platform:register(Codec.prefix) then
        self.transport = addon.RecordTransport.new(self.core, self, Codec)
        self.inherited = self:settle(self.core.character)
    end
end

function Service:data(create)
    local guild = self.core.guild
    if guild and type(guild.discord) ~= "table" and create then
        guild.discord = { identities = {}, answers = {} }
    end
    local data = guild and guild.discord
    if data then
        -- Names chosen by hand, until 3.31, prove nothing.
        data.names = nil
        data.identities = type(data.identities) == "table" and data.identities or {}
    end
    return data or nil
end

--- The newest known list, or nil when none is recent.
function Service:presence(at)
    local own, received = self:own(at).presence, self.received
    local row = own
    if received and (not own or received.at > own.at) then
        row = received
    end
    return row and at - row.at <= Service.lifetime and row or nil
end

--- The Discord answers to an event with the member of each, when known.
function Service:answers(key)
    local data = self:data()
    local saved = data and data.answers[key]
    local rows, holders = {}, nil
    for index, row in ipairs(saved and saved.rows or {}) do
        holders = holders or self:holders()
        local member = self:member(row.name, row.account, holders)
        rows[index] = { name = row.name, state = row.state, member = member }
    end
    return rows
end

function Service:mayAnswer(guid)
    local core = self.core
    return addon.Permissions.can(core.roster, core.policy.record, guid, "publishAnnouncement")
end

local function sameRows(a, b)
    if #a ~= #b then
        return false
    end
    for index, row in ipairs(a) do
        local other = b[index]
        if row.name ~= other.name or row.state ~= other.state or row.account ~= other.account then
            return false
        end
    end
    return true
end

function Service:acceptAnswers(data, row, actor)
    local previous = data.answers[row.key]
    if
        not self:mayAnswer(actor)
        or not self.core.calendar:get(row.key)
        or (previous and previous.at >= row.at)
    then
        return false
    end
    data.answers[row.key] = { at = row.at, rows = row.rows }
    return true
end

-- What keeps each kind of record that is saved, unless a newer one is there.
local accepters = { I = "acceptName", M = "acceptAlts", K = "acceptLink", A = "acceptAnswers" }

--- A record of the guild; `actor` is who sent it. False when it is refused.
function Service:acceptSnapshot(row, actor)
    local core = self.core
    if not core:verified() or not core.roster.members[actor] then
        return false
    end
    if row.kind == "P" then
        if self.received and self.received.at >= row.at then
            return false
        end
        self.received, self.answerAt = row, nil
        return true
    elseif row.kind == "U" then
        return self:confirm(row)
    end
    return self[accepters[row.kind]](self, self:data(true), row, actor)
end

--- Sends once per session what the app read, unless a fresher list is around,
--- and the Discord name that this character just had from another one.
function Service:share(at)
    local own, transport = self:own(at), self.transport
    if self.inherited then
        self.inherited = nil
        transport:enqueue(self:namePackets(), nil, "name")
    end
    local presence = own.presence
    if presence and at - presence.at <= Service.lifetime and self:presence(at) == presence then
        self:spread(at, true)
    end
    if not self:mayAnswer(self.core.character) then
        return
    end
    for key, row in pairs(own.answers) do
        local known = self.core.calendar:get(key) and (self:data(true).answers[key] or { at = 0, rows = {} })
        if known and row.at > known.at and not sameRows(row.rows, known.rows) then
            self.core.guild.discord.answers[key] = row
            transport:enqueue(Wire.frames(Codec.answers(key, row), Codec.maxParts), nil, key)
        end
    end
end

function Service:prune()
    local data, core = self:data(), self.core
    if not data or not core.roster then
        return
    end
    for key in pairs(data.answers) do
        if not core.calendar:get(key) then
            data.answers[key] = nil
        end
    end
end

--- Asks the online members for what they know; the pages call it when open.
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

function Service:recover(recipient, now, at)
    if now < (self.nextReply or 0) then
        return false
    end
    self.nextReply = now + 5
    local transport, own = self.transport, self:own(at)
    transport:enqueue(self:namePackets(), recipient)
    self:shareLinks(recipient)
    if own.presence and self:presence(at) == own.presence then
        transport:enqueue(Wire.frames(Codec.presence(own.presence), Codec.maxParts), recipient)
    end
    if self:mayAnswer(self.core.character) then
        local data = self:data()
        for key in pairs(own.answers) do
            local row = data and data.answers[key]
            if row then
                transport:enqueue(Wire.frames(Codec.answers(key, row), Codec.maxParts), recipient)
            end
        end
    end
end

function Service:tick(now, allowed)
    local core = self.core
    if not self.transport then
        return false
    end
    if not self.shared then
        -- A fresher list may arrive first: then this one stays here.
        self.shareAt = self.shareAt or now + 15 + core.platform.jitter() * 5
        local at = now >= self.shareAt and core.platform:serverTime()
        if at and core:transportReady() then
            self.shared = true
            self:prune()
            self:share(at)
        end
    elseif core.sync and core.sync.joins ~= self.linksJoins and now >= (self.linksAt or 0) then
        if core:transportReady() then
            self.linksJoins, self.linksAt = core.sync.joins, now + Service.linkPause
            self:shareLinks()
        end
    end
    local at = self.shared and core.platform:serverTime()
    if at then
        self:keepCurrent(now, at)
        if not self:own(at).named and now >= (self.nameAt or 0) then
            self.nameAt = now + 5
            self:own(at).named = self:applyName(at)
        end
    end
    return self.transport:tick(now, allowed)
end
