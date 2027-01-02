local _, addon = ...
local Platform = {}
Platform.__index = Platform
addon.Platform = Platform

function Platform.new(api)
    return setmetatable({ api = api, rankCache = {} }, Platform)
end

function Platform:plain(value)
    if self.api.issecretvalue and self.api.issecretvalue(value) then
        return nil
    end
    return value
end

function Platform:read(method, ...)
    if type(method) == "function" then
        local ok, value = pcall(method, ...)
        if ok then
            return self:plain(value)
        elseif addon.DebugLog then
            pcall(addon.DebugLog.capture, value, true)
        end
    end
end

function Platform:build()
    local api = self.api
    local ok, version, build, _, interface = pcall(api.GetBuildInfo)
    if ok then
        return { version = version, build = build, interface = interface, project = api.WOW_PROJECT_ID }
    end
    return { project = api.WOW_PROJECT_ID }
end

function Platform:time()
    return self:read(self.api.GetTime)
end

function Platform:serverTime()
    local value = self:read(self.api.GetServerTime)
    if addon.isInteger(value, 1, 4294967295) then
        return value
    end
end

function Platform:inCombat()
    local value = self:read(self.api.InCombatLockdown)
    return value == true or value == 1
end

--- Whether the player is in a party or in a raid.
function Platform:inGroup()
    return self:read(self.api.IsInGroup) == true or self:read(self.api.IsInRaid) == true
end

--- Whether the player is in a dungeon, a raid or a battleground.
function Platform:inInstance()
    return self:read(self.api.IsInInstance) == true
end

local function clubKey(id)
    if addon.isInteger(id, 1, 9007199254740991) then
        id = string.format("%.0f", id)
    end
    if type(id) == "string" and #id <= 20 and id:match("^[1-9]%d*$") then
        return id
    end
end

function Platform:identity()
    local api = self.api
    if api.WOW_PROJECT_ID ~= addon.project then
        return { reason = "wrongClient" }
    end
    local club, guildTypes = api.C_Club, api.Enum and api.Enum.ClubType
    if not club or not guildTypes or type(guildTypes.Guild) ~= "number" then
        return { reason = "membershipUnavailable" }
    end
    local guid = self:read(api.UnitGUID, "player")
    local region = self:read(api.GetCurrentRegion)
    if not addon.isGUID(guid) or not addon.isInteger(region, 1, 100) then
        return {}
    end
    local inGuild = self:read(api.IsInGuild)
    local okClub, rawId = pcall(club.GetGuildClubId)
    if not okClub or (api.issecretvalue and api.issecretvalue(rawId)) then
        return {}
    end
    if inGuild == false and rawId == nil and self:read(club.IsEnabled) == true then
        local okName, legacyName = pcall(api.GetGuildInfo, "player")
        if okName and not (api.issecretvalue and api.issecretvalue(legacyName)) and legacyName == nil then
            return { kind = "absent", guid = guid, region = region }
        end
    end
    local id = clubKey(rawId)
    if inGuild ~= true or not id then
        return {}
    end
    local info = self:read(club.GetClubInfo, rawId)
    if
        type(info) ~= "table"
        or self:plain(info.clubType) ~= guildTypes.Guild
        or clubKey(self:plain(info.clubId)) ~= id
    then
        return {}
    end
    local name = self:plain(info.name)
    if type(name) ~= "string" or name == "" then
        return {}
    end
    local legacyName = self:read(api.GetGuildInfo, "player")
    if legacyName and legacyName ~= name then
        return {}
    end
    if self.digestName ~= name then
        self.digestName, self.digest = name, addon.Auth.nameDigest(name)
    end
    return {
        kind = "guild",
        key = string.format("%d:%d:%s", addon.project, region, id),
        region = region,
        clubId = rawId,
        guid = guid,
        name = name,
        digest = self.digest,
    }
end

function Platform:matches(identity)
    local api = self.api
    if
        self:read(api.IsInGuild) ~= true
        or self:read(api.UnitGUID, "player") ~= identity.guid
        or clubKey(self:read(api.C_Club.GetGuildClubId)) ~= clubKey(identity.clubId)
    then
        return false
    end
    local name = self:read(api.GetGuildInfo, "player")
    return name == nil or name == identity.name
end

function Platform:requestRoster()
    local guild = self.api.C_GuildInfo
    if guild then
        self:read(guild.GuildRoster)
    end
end

function Platform:register(prefix)
    local api = self.api
    local chat = api.C_ChatInfo
    local result = api.Enum and api.Enum.RegisterAddonMessagePrefixResult
    if not chat or not result or type(result.Success) ~= "number" then
        return false
    end
    local code = self:read(chat.RegisterAddonMessagePrefix, prefix or addon.prefix)
    if not prefix then
        self.registerCode = type(code) == "number" and code or nil
    end
    return code == result.Success
        or (
            code ~= nil
            and code == result.DuplicatePrefix
            and self:read(chat.IsAddonMessagePrefixRegistered, prefix or addon.prefix) == true
        )
end

--- Whether the client keeps addons from talking, as during a boss or a
--- battleground: what is sent is refused and what others send is not heard.
function Platform:silenced()
    local chat = self.api.C_ChatInfo
    return chat ~= nil and self:read(chat.InChatMessagingLockdown) == true
end

function Platform:send(message, channel, target, prefix)
    local api = self.api
    local chat = api.C_ChatInfo
    local result = api.Enum and api.Enum.SendAddonMessageResult
    if not chat or not result or type(result.Success) ~= "number" then
        return "failed"
    end
    local code = self:read(chat.SendAddonMessage, prefix or addon.prefix, message, channel, target)
    if not prefix then
        self.lastSendCode = type(code) == "number" and code or nil
    end
    if code == result.Success then
        return "sent"
    end
    if
        code ~= nil
        and (
            code == result.AddonMessageThrottle
            or code == result.ChannelThrottle
            -- Not lost, only early: see `silenced`.
            or code == result.AddOnMessageLockdown
        )
    then
        return "throttled"
    end
    if addon.DebugLog then
        addon.DebugLog.event("send_failed")
    end
    return "failed"
end

--- Whether a character is in the player's own party or raid. A unit whose
--- identity the client hides for a moment, as in a fight, keeps the last answer.
function Platform:inOwnGroup(guid)
    local api = self.api
    local known = self.grouped or {}
    self.grouped = known
    if not guid or self:read(api.IsInGroup) == false then
        self.grouped = {}
        return false
    end
    local unit, last = "party", 4
    if self:read(api.IsInRaid) == true then
        unit, last = "raid", 40
    end
    local hidden = false
    for index = 1, last do
        local token = unit .. index
        local value = self:read(api.UnitGUID, token)
        if value == guid then
            known[guid] = true
            return true
        end
        hidden = hidden or value == nil and self:read(api.UnitExists, token) == true
    end
    if not hidden then
        known[guid] = nil
    end
    return known[guid] == true
end

-- Invites a member. With `seats` above a party, a full party becomes a raid
-- first: the client needs a moment, so the next click invites.
function Platform:inviteToParty(target, seats)
    if type(target) ~= "string" or self:inCombat() then
        return false
    end
    local api = self.api
    local inGroup = self:read(api.IsInGroup) == true
    local count = inGroup and self:read(api.GetNumGroupMembers)
    local inRaid = self:read(api.IsInRaid) == true
    local leads = inGroup and self:read(api.UnitIsGroupLeader, "player") == true
    seats = addon.isInteger(seats, 6, 40) and seats or 5
    if inRaid then
        local assists = self:read(api.UnitIsGroupAssistant, "player") == true
        if seats == 5 or not (leads or assists) or not addon.isInteger(count, 1, seats - 1) then
            return false, seats == 5 and "calendarInviteGroup" or "calendarInviteRaid"
        end
    elseif inGroup and seats > 5 and leads and count == 5 then
        local convert = api.C_PartyInfo and api.C_PartyInfo.ConvertToRaid
        if type(convert) ~= "function" or not pcall(convert) then
            return false, "calendarInviteClient"
        end
        return false, "calendarRaidFormed"
    elseif inGroup and (not addon.isInteger(count, 1, 4) or not leads) then
        return false, "calendarInviteGroup"
    end
    local invite = api.C_PartyInfo and api.C_PartyInfo.InviteUnit
    if type(invite) ~= "function" then
        return false, "calendarInviteClient"
    end
    addon.GameWindows.did(self, "invite")
    local called, result = pcall(invite, target)
    return called and result ~= false, "calendarInviteClient"
end

local function equipCall(api)
    local call = api.C_Item and api.C_Item.EquipItemByName or api.EquipItemByName
    return type(call) == "function" and call or nil
end

--- Whether this client lets an addon put a piece on.
function Platform:canWear()
    return equipCall(self.api) ~= nil
end

--- Asks the client to put on a piece of the bags, a link or an id, in `slot`
--- when it is given. True only says that it was asked: the client may want a
--- confirmation (a piece that binds) or refuse, and the worn pieces tell. In
--- combat it would pick the piece up instead of putting it on.
function Platform:wear(piece, slot)
    local api, place = self.api, nil
    local call, paper = equipCall(api), api.C_PaperDollInfo
    if not call or not piece or self:inCombat() then
        return false
    end
    if slot then
        place = self:read(paper and paper.GetInventorySlotInfo or api.GetInventorySlotInfo, slot)
        if not addon.isInteger(place, 1, 64) then
            return false
        end
    end
    addon.GameWindows.did(self, "wear")
    return (pcall(call, piece, place))
end

function Platform:nonce(salt)
    local seed = ("%s:%s:%d:%d"):format(salt, self:time(), math.random(0, 65535), math.random(0, 65535))
    return addon.sha256(seed):sub(1, 16)
end

function Platform.jitter()
    return math.random(0, 400) / 100
end

--- How long after login a service asks the guild for what it missed. A client
--- without any stored record asks a little later: it needs everything.
function Platform:probeDelay(stored)
    return self.jitter() * (stored and 1 or 2) + (stored and 0 or 5)
end
