local _, addon = ...
local Wire, Service = addon.RecordWire, addon.Discord
local Codec = Service.codec

-- Whose Discord name is whose: the name of each character, the characters of
-- one player, and the member that a name of the list or of an answer belongs to.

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
    local packets = Wire.frames(("I|%d|%s"):format(row.at, Codec.escape(row.name)), Codec.maxParts)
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

function Service:acceptName(data, row, actor)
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
end

function Service:acceptAlts(data, row, actor)
    data.alts = type(data.alts) == "table" and data.alts or {}
    local previous = data.alts[actor]
    if previous and previous.at >= row.at then
        return false
    end
    local guids = {}
    for _, guid in ipairs(row.alts) do
        guids[guid] = self.core.roster.members[guid] and true or nil
    end
    data.alts[actor] = { at = row.at, guids = guids }
    self:settle(actor)
    return true
end

--- Gives this player the name read by the app after the access with Discord.
--- Returns whether nothing is left to do in this session.
function Service:applyName(at)
    local me = self:own(at).me
    if not me then
        return true
    end
    local data, own = self:data(true), self:ownName()
    if me.name == "" then
        -- Only what this PC gave: the app of another one may still have the access.
        if
            type(data.app) == "table"
            and data.app.name == own
            and own ~= ""
            and self:setName("") == "unavailable"
        then
            return false
        end
        data.app = nil
        return true
    end
    local status = own ~= me.name and self:setName(me.name) or nil
    if status == "unavailable" then
        return false
    end
    self.refused = status == "taken" and me.name or nil
    if not self.refused then
        data.app = { name = me.name }
    end
    return true
end
