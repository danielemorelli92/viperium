local _, addon = ...
local Wire, Desktop, Links = addon.RecordWire, addon.DesktopData, addon.GuildLinks
local Codec = { prefix = "VIPERIUMDS1", maxParts = 8 }
local Service = {}
Service.__index = Service
addon.Discord = Service
Service.prefix, Service.codec = Codec.prefix, Codec

-- Members with the desktop companion share what it read with the online guild:
--   P  who is on Discord, kept for the session
--   I  the Discord name of the sender, from the access with Discord in the app
--   M  the other characters of the sender's player, who have the same name
--   A  the Discord answers to an event, from an officer
--   U  the last list is still true (DiscordLive.lua, with the live reading)
-- L was a name chosen by hand in the versions before 3.32: nobody reads it.
-- The addon administrator alone sends, and the others accept only from there:
--   K  the invite to the guild's Discord (D) or Telegram (T), empty when removed
local bodyLimit = Codec.maxParts * Wire.partSize
-- An older list says nothing about who is there now.
Service.lifetime = 6 * 3600
-- Members who come online hear the invites again, at most this often.
Service.linkPause = 300
-- Other characters of one player in a record.
Service.altLimit = 30

local function escape(text)
    return (
        Wire.escape(text):gsub("[,;:]", function(mark)
            return ("%%%02X"):format(mark:byte())
        end)
    )
end

local function unescape(text)
    return text and Desktop.name(Wire.unescape(text) or nil)
end

local function split(text, mark)
    local result = {}
    for part in text:gmatch("[^" .. mark .. "]+") do
        result[#result + 1] = part
    end
    return result
end

-- Names join while they fit, so a crowded server still sends its first ones.
local function pack(room, rows)
    local parts = {}
    for _, row in ipairs(rows) do
        local part = escape(row)
        room = room - #part - 1
        if room < 0 then
            break
        end
        parts[#parts + 1] = part
    end
    return table.concat(parts, ","), room
end

local function unpackNames(text)
    local rows = {}
    for _, part in ipairs(split(text, ",")) do
        rows[#rows + 1] = unescape(part)
    end
    return rows
end

function Codec.presence(row)
    local head = ("P|%d|%d|%s|"):format(row.at, row.online, escape(row.server))
    local room, channels = bodyLimit - #head - 1, {}
    for _, channel in ipairs(row.voice) do
        local caption = escape(channel.name)
        if room < #caption + 2 then
            break
        end
        local members
        members, room = pack(room - #caption - 2, channel.members)
        channels[#channels + 1] = caption .. ":" .. members
        room = math.max(room, 0)
    end
    return head .. table.concat(channels, ";") .. "|" .. (pack(room, row.others))
end

function Codec.answers(key, row)
    local body = ("A|%d|%s|"):format(row.at, key)
    local parts, room = {}, bodyLimit - #body
    for _, answer in ipairs(row.rows) do
        local part = escape(answer.name) .. ":" .. answer.state .. ":" .. escape(answer.account or "")
        room = room - #part - 1
        if room < 0 then
            break
        end
        parts[#parts + 1] = part
    end
    return body .. table.concat(parts, ",")
end

function Codec.unpack(body, at)
    local kind, moment, rest = body:match("^([PIMAKU])|(%d+)|(.*)$")
    moment = Wire.number(moment)
    if not moment or moment < 1 or moment > at + 120 then
        return nil
    end
    if kind == "I" then
        local name = rest == "" and "" or unescape(rest)
        return name and { kind = kind, at = moment, name = name }
    elseif kind == "M" then
        local alts = split(rest, ",")
        for _, guid in ipairs(alts) do
            if not addon.isGUID(guid) then
                return nil
            end
        end
        return #alts <= Service.altLimit and { kind = kind, at = moment, alts = alts } or nil
    elseif kind == "U" then
        local base = Wire.number(rest)
        return base and { kind = kind, at = moment, base = base } or nil
    elseif kind == "K" then
        local channel, code = rest:match("^([DT])|(.*)$")
        if channel and (code == "" or Links.valid(channel, code)) then
            return { kind = kind, at = moment, channel = channel, code = code }
        end
        return nil
    elseif kind == "A" then
        local key, list = rest:match("^([^|]+)|([^|]*)$")
        if not key or not Desktop.eventKey(key) then
            return nil
        end
        local rows = {}
        for _, part in ipairs(split(list, ",")) do
            local name, state, account = part:match("^([^:]+):([CUN]):([^:]*)$")
            name = unescape(name)
            if name then
                rows[#rows + 1] = { name = name, state = state, account = unescape(account) }
            end
        end
        return { kind = kind, at = moment, key = key, rows = rows }
    end
    local online, server, channels, others = rest:match("^(%d+)|([^|]+)|([^|]*)|([^|]*)$")
    server, online = unescape(server), Wire.number(online)
    if not server or not online then
        return nil
    end
    local voice = {}
    for _, channel in ipairs(split(channels, ";")) do
        local caption, members = channel:match("^([^:]+):([^:]*)$")
        caption = unescape(caption)
        if caption then
            voice[#voice + 1] = { name = caption, members = unpackNames(members) }
        end
    end
    return {
        kind = kind,
        at = moment,
        server = server,
        online = online,
        voice = voice,
        others = unpackNames(others),
    }
end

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

local function fold(text)
    return text and addon.asciiLower(addon.trim(text))
end

--- The characters that this one calls its player's own. Those used with the
--- addon on this PC are known; the others say it in their record.
function Service:alts(guid)
    local own = self.core.guild.members
    if own[guid] then
        return own
    end
    local data = self:data()
    local row = data and type(data.alts) == "table" and data.alts[guid]
    return row and row.guids or {}
end

--- One player: each of the two characters names the other.
function Service:samePlayer(first, second)
    return first == second or (self:alts(first)[second] and self:alts(second)[first]) == true
end

--- Gives to all the characters of a player the last name read on one of
--- them. Returns whether the name of this character changed.
function Service:settle(guid)
    local data = self:data()
    if not data then
        return false
    end
    local group, newest = { guid }, data.identities[guid]
    for other in pairs(self:alts(guid)) do
        if other ~= guid and self:samePlayer(guid, other) then
            group[#group + 1] = other
            local row = data.identities[other]
            if row and (not newest or row.at > newest.at) then
                newest = row
            end
        end
    end
    local changed = false
    for _, other in ipairs(newest and group or {}) do
        local row = data.identities[other]
        if not row or row.at < newest.at then
            data.identities[other] = { name = newest.name, at = newest.at }
            changed = changed or other == guid
        end
    end
    return changed
end

--- Which character of the player to show: this one, else who is online, else
--- the highest level.
local function preferred(core, first, second)
    if first.guid == core.character or second.guid == core.character then
        return first.guid == core.character and first or second
    end
    local here = first.presence ~= "memberStatusOffline"
    if here ~= (second.presence ~= "memberStatusOffline") then
        return here and first or second
    end
    local a, b = first.level or 0, second.level or 0
    if a ~= b then
        return a > b and first or second
    end
    return first.guid < second.guid and first or second
end

--- The members with each Discord name, for `member` of a whole list; with
--- `first` only those of these two names.
function Service:holders(first, second)
    local data, roster = self:data(), self.core.roster
    local holders = {}
    for guid, row in pairs(data and roster and data.identities or {}) do
        local member = roster.members[guid]
        local own = member and fold(row.name) or ""
        if own ~= "" and (not first or own == first or own == second) then
            holders[own] = holders[own] or {}
            table.insert(holders[own], member)
        end
    end
    return holders
end

--- The member with one of these Discord names. Several characters may
--- have it: one is believed only if all the others name it as their player's,
--- so nobody takes the name of somebody else.
function Service:member(name, account, holders)
    local first, second = fold(name), fold(account)
    holders = holders or self:holders(first, second)
    local claims = { unpack(holders[first] or {}) }
    for _, member in ipairs(second ~= first and holders[second] or {}) do
        claims[#claims + 1] = member
    end
    local found
    for _, member in ipairs(claims) do
        local believed = true
        for _, other in ipairs(claims) do
            if other ~= member and not self:alts(other.guid)[member.guid] then
                believed = false
                break
            end
        end
        if believed then
            found = found and preferred(self.core, found, member) or member
        end
    end
    return found
end

--- The member of another player who already has this Discord name.
function Service:takenBy(name)
    local member = self:member(name)
    return member and not self.core.guild.members[member.guid] and member or nil
end

--- Whether the newest list has this member in a voice channel.
function Service:inVoice(guid)
    local at = self.core.platform:serverTime()
    local presence = at and self:presence(at)
    local data = presence and self:data()
    local row = data and data.identities[guid]
    if not row or row.name == "" then
        return false
    end
    for _, channel in ipairs(presence.voice) do
        for _, name in ipairs(channel.members) do
            if fold(name) == fold(row.name) then
                -- Of the characters of one player only one is shown there.
                local member = self:member(row.name)
                return member ~= nil and member.guid == guid
            end
        end
    end
    return false
end

function Service:ownName()
    local data = self:data()
    local row = data and data.identities[self.core.character]
    return row and row.name or ""
end

--- Saves the Discord name read by the app for all the characters of this PC; an
--- empty text removes it. Returns "unavailable" when it must be tried again and
--- "taken" when another member has it.
function Service:setName(text)
    local at = self.core.platform:serverTime()
    local name = addon.trim(text or "")
    if not self.transport or not at or not self.core:transportReady() then
        return "unavailable"
    end
    if name ~= "" and self:takenBy(name) then
        return "taken"
    end
    local names = self:data(true).identities
    local previous = names[self.core.character]
    names[self.core.character] = { name = name, at = math.max(at, previous and previous.at + 1 or 0) }
    self:settle(self.core.character)
    self.transport:enqueue(self:namePackets(), nil, "name")
end

function Service:namePackets()
    local data, core = self:data(), self.core
    local row = data and data.identities[core.character]
    if not row then
        return nil
    end
    local packets = Wire.frames(("I|%d|%s"):format(row.at, escape(row.name)), Codec.maxParts)
    local alts, at = {}, core.platform:serverTime()
    for guid in pairs(row.name ~= "" and at and core.guild.members or {}) do
        if guid ~= core.character and core.roster.members[guid] then
            alts[#alts + 1] = guid
        end
    end
    if #alts > 0 then
        table.sort(alts)
        local body = ("M|%d|%s"):format(at, table.concat(alts, ",", 1, math.min(#alts, Service.altLimit)))
        for _, frame in ipairs(Wire.frames(body, Codec.maxParts)) do
            packets[#packets + 1] = frame
        end
    end
    return packets
end

local function savedLink(data, channel)
    local row = data and type(data.links) == "table" and data.links[channel]
    if type(row) == "table" and addon.isInteger(row.at, 1, 4294967295) then
        return row
    end
end

--- The address of the guild's Discord ("D") or Telegram ("T"): the one the
--- administrator saved, else the default. Nil once the administrator removed it.
function Service:link(channel)
    local row = savedLink(self:data(), channel)
    if row and row.code == "" then
        return nil
    end
    return row and Links.url(channel, row.code) or Links.url(channel, Links.defaults[channel])
end

--- The invites the administrator saved, for the app: { [channel] = { at, code } }.
--- One the administrator never touched is absent, and the app has the same default.
function Service:savedLinks()
    local result = {}
    for _, channel in ipairs(Links.order) do
        local row = savedLink(self:data(), channel)
        result[channel] = row and { at = row.at, code = row.code }
    end
    return result
end

--- Saves an invite for the whole guild; an empty text removes it.
function Service:setLink(channel, text)
    local core = self.core
    local at = core.platform:serverTime()
    if not self.transport or not at or not core:transportReady() then
        return "unavailable"
    elseif not core.policy:manage() then
        return "guildLinkDenied"
    end
    local empty = addon.trim(text or "") == ""
    local code = empty and "" or Links.parse(channel, text)
    if not code then
        return "guildLinkInvalid"
    end
    local previous = savedLink(self:data(), channel)
    local row = {
        kind = "K",
        channel = channel,
        code = code,
        at = math.max(at, previous and previous.at + 1 or 0),
    }
    if not self:acceptSnapshot(row, core.character) then
        return "unavailable"
    end
    self.transport:enqueue(self:linkPackets(channel), nil, "link" .. channel)
    return empty and "guildLinkRemoved" or "guildLinkSaved"
end

function Service:linkPackets(channel)
    local row = savedLink(self:data(), channel)
    return row and Wire.frames(("K|%d|%s|%s"):format(row.at, channel, row.code), Codec.maxParts)
end

--- Sends the invites to the guild, or to one member. Only the administrator's
--- client does: nobody would accept them from another one.
function Service:shareLinks(recipient)
    if not self.core.policy:manage() then
        return
    end
    for _, channel in ipairs(Links.order) do
        local packets = self:linkPackets(channel)
        if packets then
            self.transport:enqueue(packets, recipient, not recipient and "link" .. channel or nil)
        end
    end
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
    local data = self:data(true)
    if row.kind == "I" then
        local previous = data.identities[actor]
        if previous and previous.at >= row.at then
            return false
        end
        data.identities[actor] = { name = row.name, at = row.at }
        self:settle(actor)
        if row.name == "" and type(data.alts) == "table" then
            data.alts[actor] = nil
        end
        return true
    elseif row.kind == "M" then
        data.alts = type(data.alts) == "table" and data.alts or {}
        local previous = data.alts[actor]
        if previous and previous.at >= row.at then
            return false
        end
        local guids = {}
        for _, guid in ipairs(row.alts) do
            guids[guid] = core.roster.members[guid] and true or nil
        end
        data.alts[actor] = { at = row.at, guids = guids }
        self:settle(actor)
        return true
    elseif row.kind == "K" then
        local previous = savedLink(data, row.channel)
        if not addon.Permissions.canManage(core.roster, actor) or (previous and previous.at >= row.at) then
            return false
        end
        data.links = type(data.links) == "table" and data.links or {}
        data.links[row.channel] = { at = row.at, code = row.code }
        return true
    end
    local previous = data.answers[row.key]
    if
        not self:mayAnswer(actor)
        or not core.calendar:get(row.key)
        or (previous and previous.at >= row.at)
    then
        return false
    end
    data.answers[row.key] = { at = row.at, rows = row.rows }
    return true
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
