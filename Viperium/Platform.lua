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

local function creatureName(platform, method, id, key)
    local creature = platform.api.C_CreatureInfo
    local record = creature and id and platform:read(creature[method], id)
    local value = type(record) == "table" and platform:plain(record[key])
    if type(value) == "string" and #value > 0 and #value <= 128 and not value:find("%c") then
        return value
    end
end

function Platform:memberRaceName(member)
    return creatureName(self, "GetRaceInfo", member.raceID, "raceName")
end

function Platform:rankKey(order, label)
    if not addon.isInteger(order, 1, 32) or type(label) ~= "string" or #label == 0 or #label > 100 then
        return nil
    end
    local cached = self.rankCache[order]
    if cached and cached.label == label then
        return cached.key
    end
    local digest = addon.sha256(tostring(order) .. "\0" .. label)
    if digest then
        local key = digest:sub(1, 16)
        self.rankCache[order] = { key = key, label = label }
        return key
    end
end

local function regionalName(value)
    if type(value) ~= "string" or #value > 128 or value:find("[%c|]") then
        return nil
    end
    local first, surname = value:match("^([^%s%-]+)[ %-]([^%s%-]+)$")
    if first then
        return first .. " " .. surname
    end
end

local function indexUnique(index, name, guid)
    if index[name] ~= nil then
        index[name] = false
    else
        index[name] = guid
    end
end

local function presenceStatus(presence, values)
    if type(presence) ~= "number" or not values then
        return "memberStatusUnknown"
    end
    if presence == values.Offline then
        return "memberStatusOffline"
    end
    if presence == values.OnlineMobile then
        return "memberStatusMobile"
    end
    if presence == values.Online or presence == values.Away or presence == values.Busy then
        return "memberStatusOnline"
    end
    return "memberStatusUnknown"
end

local lastOnlineFields = {
    { key = "lastOnlineYear", unit = "years" },
    { key = "lastOnlineMonth", unit = "months" },
    { key = "lastOnlineDay", unit = "days" },
    { key = "lastOnlineHour", unit = "hours" },
}

local function readLastOnline(platform, row)
    local isSecretValue = platform.api.issecretvalue
    for index, field in ipairs(lastOnlineFields) do
        local value = row[field.key]
        if
            (isSecretValue and isSecretValue(value))
            or (value ~= nil and not addon.isInteger(value, 0, 4294967295))
            or (index == 1 and value == nil)
        then
            return nil
        end
        if value and value > 0 then
            return { unit = field.unit, value = value }
        end
        if index == #lastOnlineFields and value == 0 then
            return { unit = "recent" }
        end
    end
end

function Platform:roster(identity)
    local api, club = self.api, self.api.C_Club
    local list = self:read(club.GetClubMembers, identity.clubId)
    if type(list) ~= "table" or #list == 0 or #list > 1000 then
        return nil
    end
    local own = self:read(club.GetMemberInfoForSelf, identity.clubId)
    if type(own) ~= "table" or self:plain(own.guid) ~= identity.guid then
        return nil
    end
    local roster = { members = {}, byName = {}, byClubMember = {}, ranks = {}, size = 0 }
    local presenceValues = api.Enum and api.Enum.ClubMemberPresence
    local classNames = {}
    local leaders, repeatedMember = 0, false
    local nativeLeader = self:read(api.IsGuildLeader)
    local rankCount = self:read(api.GuildControlGetNumRanks)
    if addon.isInteger(rankCount, 1, 32) then
        roster.rankCount = rankCount
        for order = 1, rankCount do
            local label = self:read(api.GuildControlGetRankName, order)
            local key = self:rankKey(order, label)
            if key then
                roster.ranks[order] = { key = key, label = label }
            end
        end
    end
    for _, memberId in ipairs(list) do
        local row = self:read(club.GetMemberInfo, identity.clubId, memberId)
        if type(row) == "table" then
            local guid, name = self:plain(row.guid), self:plain(row.name)
            local rank, label = self:plain(row.guildRankOrder), self:plain(row.guildRank)
            if addon.isGUID(guid) and roster.members[guid] then
                repeatedMember = true
            elseif addon.isGUID(guid) then
                local rankKey = self:rankKey(rank, label)
                local catalog = rankKey and roster.ranks[rank]
                if catalog and catalog.key ~= rankKey then
                    rank, rankKey = nil, nil
                end
                local presence = presenceStatus(self:plain(row.presence), presenceValues)
                local level, classID, raceID =
                    self:plain(row.level), self:plain(row.classID), self:plain(row.race)
                classID = addon.isInteger(classID, 1, 255) and classID or nil
                if classID and classNames[classID] == nil then
                    classNames[classID] = creatureName(self, "GetClassInfo", classID, "className") or false
                end
                local member = {
                    guid = guid,
                    level = addon.isInteger(level, 1, 255) and level or nil,
                    className = classNames[classID] or nil,
                    raceID = addon.isInteger(raceID, 1, 65535) and raceID or nil,
                    rankKey = rankKey,
                    rankOrder = rankKey and rank or nil,
                    rankLabel = rankKey and label or nil,
                    presence = presence,
                    lastOnline = presence == "memberStatusOffline" and readLastOnline(self, row) or nil,
                }
                roster.members[guid] = member
                local opaqueID = self:plain(memberId)
                if type(opaqueID) == "string" or addon.isInteger(opaqueID, 0, 9007199254740991) then
                    roster.byClubMember[opaqueID] = guid
                end
                roster.size = roster.size + 1
                if rank == 1 and rankKey then
                    leaders, roster.leader = leaders + 1, guid
                end
                local fullName = regionalName(name)
                if fullName then
                    member.target = fullName
                    indexUnique(roster.byName, addon.asciiLower(fullName), guid)
                end
            end
        end
    end
    local named = {}
    for _, member in pairs(roster.members) do
        if member.target then
            local nameKey = addon.asciiLower(member.target)
            if roster.byName[nameKey] == false then
                member.target = nil
            else
                member.nameKey = nameKey
                named[#named + 1] = member
            end
        end
    end
    table.sort(named, function(a, b)
        return a.nameKey < b.nameKey
    end)
    roster.namedMembers = named
    if not roster.members[identity.guid] then
        return nil
    end
    if
        repeatedMember
        or leaders ~= 1
        or type(nativeLeader) ~= "boolean"
        or nativeLeader ~= (roster.leader == identity.guid)
    then
        roster.leader = nil
    end
    if roster.leader and roster.rankCount == 6 then
        local ranks = {}
        for order = 1, 6 do
            local rank = roster.ranks[order]
            if not rank then
                break
            end
            ranks[order] = rank.key
        end
        if #ranks == 6 then
            roster.automaticRanks = { unpack(ranks, 2) }
        end
    end
    -- Temporary authority for the private 0.1 client tests. Resolve only a
    -- unique native roster entry and use its GUID for all policy checks.
    if not repeatedMember then
        roster.testLeader = roster.byName["muzio visconti"] or nil
    end
    return roster
end

function Platform.resolve(roster, name)
    local fullName = regionalName(name)
    local guid = fullName and roster.byName[addon.asciiLower(fullName)]
    return guid and roster.members[guid] or nil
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
    if code ~= nil and (code == result.AddonMessageThrottle or code == result.ChannelThrottle) then
        return "throttled"
    end
    return "failed"
end

function Platform:nonce(salt)
    local seed = ("%s:%s:%d:%d"):format(salt, self:time(), math.random(0, 65535), math.random(0, 65535))
    return addon.sha256(seed):sub(1, 16)
end

function Platform.jitter()
    return math.random(0, 400) / 100
end
