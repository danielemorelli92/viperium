local _, addon = ...
local RosterReader = {}
addon.RosterReader = RosterReader

local function creatureName(platform, method, id, key)
    local creature = platform.api.C_CreatureInfo
    local record = creature and id and platform:read(creature[method], id)
    local value = type(record) == "table" and platform:plain(record[key])
    if type(value) == "string" and #value > 0 and #value <= 128 and not value:find("%c") then
        return value
    end
end

function RosterReader.raceName(platform, member)
    return creatureName(platform, "GetRaceInfo", member.raceID, "raceName")
end

--- Whether the roster shows that nothing sent by the addon reaches this member
--- now: out of the game, or only in the companion app, which has the guild chat
--- but no addon. An unknown presence is not away.
function RosterReader.away(member)
    return member.presence == "memberStatusOffline" or member.presence == "memberStatusMobile"
end

-- Presence hidden by the native API remains unknown; only a fully identical
-- observed roster can reuse its previous indexes and UI caches. The zones do
-- not count: see `takeZones`.
function RosterReader.same(left, right)
    if
        left == nil
        or left.size ~= right.size
        or left.rankCount ~= right.rankCount
        or left.leader ~= right.leader
        or left.complete ~= right.complete
    then
        return false
    end
    for order = 1, right.rankCount or 0 do
        local a, b = left.ranks[order], right.ranks[order]
        if (a and a.key) ~= (b and b.key) then
            return false
        end
    end
    for guid, row in pairs(right.members) do
        local old = left.members[guid]
        if
            not old
            or old.level ~= row.level
            or old.presence ~= row.presence
            or old.target ~= row.target
            or old.rankKey ~= row.rankKey
            or old.classID ~= row.classID
            or old.className ~= row.className
            or old.raceID ~= row.raceID
        then
            return false
        end
        local a, b = old.lastOnline, row.lastOnline
        if (a and a.unit) ~= (b and b.unit) or (a and a.value) ~= (b and b.value) then
            return false
        end
    end
    for id, guid in pairs(right.byClubMember) do
        if guid ~= left.byClubMember[id] then
            return false
        end
    end
    for id in pairs(left.byClubMember) do
        if not right.byClubMember[id] then
            return false
        end
    end
    return true
end

local function makeRankKey(platform, order, label)
    if not addon.isInteger(order, 1, 32) or type(label) ~= "string" or #label == 0 or #label > 100 then
        return nil
    end
    local cached = platform.rankCache[order]
    if cached and cached.label == label then
        return cached.key
    end
    local digest = addon.sha256(tostring(order) .. "\0" .. label)
    if digest then
        local key = digest:sub(1, 16)
        platform.rankCache[order] = { key = key, label = label }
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

-- The ranks of the guild as the guild controls give them.
local function readRanks(platform, roster)
    local api = platform.api
    local rankCount = platform:read(api.GuildControlGetNumRanks)
    if not addon.isInteger(rankCount, 1, 32) then
        return
    end
    roster.rankCount = rankCount
    for order = 1, rankCount do
        local label = platform:read(api.GuildControlGetRankName, order)
        local key = makeRankKey(platform, order, label)
        if key then
            roster.ranks[order] = { key = key, label = label }
        end
    end
end

-- A zone as the guild list of the client writes it.
local function zoneName(platform, value)
    value = platform:plain(value)
    return type(value) == "string" and #value > 0 and #value <= 100 and value or nil
end

-- One member of the community: what the client says of the character, without
-- the values it keeps secret. `classNames` holds the names already read.
local function readMember(platform, row, guid, ranks, classNames)
    local rank, label = platform:plain(row.guildRankOrder), platform:plain(row.guildRank)
    local rankKey = makeRankKey(platform, rank, label)
    local catalog = rankKey and ranks[rank]
    if catalog and catalog.key ~= rankKey then
        rankKey = nil
    end
    local presenceValues = platform.api.Enum and platform.api.Enum.ClubMemberPresence
    local presence = presenceStatus(platform:plain(row.presence), presenceValues)
    local level, classID, raceID =
        platform:plain(row.level), platform:plain(row.classID), platform:plain(row.race)
    classID = addon.isInteger(classID, 1, 255) and classID or nil
    if classID and classNames[classID] == nil then
        classNames[classID] = creatureName(platform, "GetClassInfo", classID, "className") or false
    end
    return {
        guid = guid,
        level = addon.isInteger(level, 1, 255) and level or nil,
        classID = classID,
        className = classNames[classID] or nil,
        raceID = addon.isInteger(raceID, 1, 65535) and raceID or nil,
        rankKey = rankKey,
        rankOrder = rankKey and rank or nil,
        rankLabel = rankKey and label or nil,
        presence = presence,
        zone = presence == "memberStatusOnline" and zoneName(platform, row.zone) or nil,
        lastOnline = presence == "memberStatusOffline" and readLastOnline(platform, row) or nil,
    }
end

-- The zones from the older guild list, for a client whose list of the community
-- leaves them out: the zone is its sixth value, the GUID the seventeenth.
local function readZones(platform, roster)
    local method = platform.api.GetGuildRosterInfo
    for index = 1, type(method) == "function" and roster.size or 0 do
        local row = { pcall(method, index) }
        local member = row[1] and roster.members[platform:plain(row[18])]
        if member and member.presence == "memberStatusOnline" then
            member.zone = zoneName(platform, row[7])
        end
    end
end

--- The members move all the time and nothing is worked out from where they are:
--- the roster in use takes the zones of the `same` one just read.
function RosterReader.takeZones(kept, read)
    for guid, member in pairs(read.members) do
        kept.members[guid].zone = member.zone
    end
end

-- The members who can be written to, in the order of their names: a name that
-- two characters carry belongs to neither.
local function sortNamed(roster)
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
end

-- The keys of the five ranks under the leader, for a guild that has exactly six.
local function automaticRanks(roster)
    if not roster.leader or roster.rankCount ~= 6 or not roster.ranks[1] then
        return nil
    end
    local ranks = {}
    for order = 2, 6 do
        local rank = roster.ranks[order]
        if not rank then
            return nil
        end
        ranks[order - 1] = rank.key
    end
    return ranks
end

function RosterReader.read(platform, identity)
    local club = platform.api.C_Club
    local list = platform:read(club.GetClubMembers, identity.clubId)
    if type(list) ~= "table" or #list == 0 or #list > 1000 then
        return nil
    end
    local own = platform:read(club.GetMemberInfoForSelf, identity.clubId)
    if type(own) ~= "table" or platform:plain(own.guid) ~= identity.guid then
        return nil
    end
    local roster = { members = {}, byName = {}, byClubMember = {}, ranks = {}, size = 0 }
    local classNames = {}
    local leaders, repeatedMember, zoned = 0, false, false
    local nativeLeader = platform:read(platform.api.IsGuildLeader)
    readRanks(platform, roster)
    for _, memberId in ipairs(list) do
        local row = platform:read(club.GetMemberInfo, identity.clubId, memberId)
        local guid = type(row) == "table" and platform:plain(row.guid)
        if addon.isGUID(guid) and roster.members[guid] then
            repeatedMember = true
        elseif addon.isGUID(guid) then
            local member = readMember(platform, row, guid, roster.ranks, classNames)
            roster.members[guid] = member
            zoned = zoned or member.zone ~= nil
            local opaqueID = platform:plain(memberId)
            if type(opaqueID) == "string" or addon.isInteger(opaqueID, 0, 9007199254740991) then
                roster.byClubMember[opaqueID] = guid
            end
            roster.size = roster.size + 1
            if member.rankOrder == 1 then
                leaders, roster.leader = leaders + 1, guid
            end
            local fullName = regionalName(platform:plain(row.name))
            if fullName then
                member.target = fullName
                indexUnique(roster.byName, addon.asciiLower(fullName), guid)
            end
        end
    end
    -- Whether every member of the list could be read: GuildDiary.lua tells from it
    -- who left.
    roster.complete = roster.size == #list
    sortNamed(roster)
    if not roster.members[identity.guid] then
        return nil
    end
    if not zoned then
        readZones(platform, roster)
    end
    if
        repeatedMember
        or leaders ~= 1
        or type(nativeLeader) ~= "boolean"
        or nativeLeader ~= (roster.leader == identity.guid)
    then
        roster.leader = nil
    end
    roster.automaticRanks = automaticRanks(roster)
    return roster
end

function RosterReader.resolve(roster, name)
    local fullName = regionalName(name)
    local guid = fullName and roster.byName[addon.asciiLower(fullName)]
    return guid and roster.members[guid] or nil
end
