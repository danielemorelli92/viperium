local _, addon = ...
-- The group and its loot as the client tells them: who is here, who gives the
-- loot, what a body holds, `/roll`, the hand-over and the lines of the chat.
-- Read online, not yet seen in Forever: every call may be missing or refused.
local Group = { master = 2 }
addon.LootGroup = Group

local nameKey = addon.OutsideModel.nameKey

-- Every value of a client call, in plain; nil when it fails.
local function values(platform, method, ...)
    if type(method) ~= "function" then
        return nil
    end
    local packed = { pcall(method, ...) }
    if not packed[1] then
        return nil
    end
    local list = {}
    for index = 2, 14 do
        list[index - 1] = platform:plain(packed[index])
    end
    return list
end

function Group.together(platform)
    return platform:read(platform.api.IsInGroup) == true
end

function Group.channel(platform)
    return platform:read(platform.api.IsInRaid) == true and "RAID" or "PARTY"
end

--- Who is in the group, the player included: { guid, unit, name, key, classID,
--- online, lead, assist, byGuid, byKey }. Who the client hides is left out.
function Group.members(platform)
    local api = platform.api
    local list = { byGuid = {}, byKey = {}, hidden = 0 }
    if not Group.together(platform) then
        return list
    end
    local raid = Group.channel(platform) == "RAID"
    for index = raid and 1 or 0, raid and 40 or 4 do
        local unit = raid and "raid" .. index or index == 0 and "player" or "party" .. index
        if index == 0 or platform:read(api.UnitExists, unit) == true then
            local guid = platform:read(api.UnitGUID, unit)
            local name = platform:read(api.GetUnitName or api.UnitName, unit, true)
            local key = nameKey(name)
            if addon.isGUID(guid) and key and not list.byGuid[guid] then
                local class = values(platform, api.UnitClass, unit)
                local member = {
                    guid = guid,
                    unit = unit,
                    index = index,
                    name = name:gsub("%-", " "),
                    key = key,
                    classID = class and class[3] or nil,
                    online = platform:read(api.UnitIsConnected, unit) ~= false,
                    lead = platform:read(api.UnitIsGroupLeader, unit) == true,
                    assist = platform:read(api.UnitIsGroupAssistant, unit) == true,
                }
                list[#list + 1], list.byGuid[guid], list.byKey[key] = member, member, member
            else
                list.hidden = list.hidden + 1
            end
        end
    end
    return list
end

--- A member of the group by the name of a chat line, also by the first name
--- alone when nobody else has it.
function Group.byName(members, name)
    local key = nameKey(name)
    if not key then
        return nil
    elseif members.byKey[key] then
        return members.byKey[key]
    end
    local found
    for _, member in ipairs(members) do
        if member.key:match("^%S+") == key then
            if found then
                return nil
            end
            found = member
        end
    end
    return found
end

-- Who gives the loot ---------------------------------------------------------------

--- How the loot is shared and who gives it: the number of the method, nil when
--- the client does not say, and the member of the group.
function Group.looter(platform, members)
    local api = platform.api
    local party = api.C_PartyInfo
    local read = values(platform, party and party.GetLootMethod) or values(platform, api.GetLootMethod)
    local method = read and read[1]
    if method == "master" then
        method = Group.master
    end
    if method ~= Group.master then
        return type(method) == "number" and method or type(method) == "string" and 0 or nil
    end
    for _, member in ipairs(members) do
        local place = member.unit:match("^raid(%d+)$")
        if place then
            if tonumber(place) == read[3] then
                return method, member
            end
        elseif member.index == read[2] then
            return method, member
        end
    end
    return method
end

--- Asks for Master Loot, given by the player. True only says it was asked.
function Group.askMaster(platform)
    local api = platform.api
    local party = api.C_PartyInfo
    local name = platform:read(api.GetUnitName or api.UnitName, "player", true)
    if party and type(party.SetLootMethod) == "function" then
        return (pcall(party.SetLootMethod, Group.master, name))
    end
    return type(api.SetLootMethod) == "function" and (pcall(api.SetLootMethod, "master", name))
end

--- The quality from which who gives the loot has it, nil when unknown.
function Group.threshold(platform)
    local api = platform.api
    local party = api.C_PartyInfo
    local value = platform:read(party and party.GetLootThreshold or api.GetLootThreshold)
    return type(value) == "number" and value or nil
end

-- The body ---------------------------------------------------------------------------

--- What the open loot window holds: { slot, item, link, quality }.
function Group.body(platform)
    local api, list = platform.api, {}
    local count = platform:read(api.GetNumLootItems)
    for slot = 1, addon.isInteger(count, 1, 60) and count or 0 do
        local link = platform:read(api.GetLootSlotLink, slot)
        local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
        if addon.isInteger(id, 1, 9999999) then
            local info = values(platform, api.GetLootSlotInfo, slot)
            local quality = info and info[5]
            local source = platform:read(api.GetLootSourceInfo, slot)
            list[#list + 1] = {
                slot = slot,
                source = type(source) == "string" and source or nil,
                item = id,
                link = link,
                quality = type(quality) == "number" and quality or addon.Theme.itemQuality(id),
            }
        end
    end
    return list
end

--- Gives what is in a slot of the open body to a member of the group.
function Group.give(platform, slot, member)
    local api = platform.api
    if type(api.GiveMasterLoot) ~= "function" then
        return false
    end
    for index = 1, 40 do
        local name = platform:read(api.GetMasterLootCandidate, slot, index)
        if name and nameKey(name) == member.key then
            return (pcall(api.GiveMasterLoot, slot, index))
        end
    end
    return false
end

--- Opens a trade with a member of the group; the client may refuse.
function Group.trade(platform, member)
    local open = platform.api.InitiateTrade
    return type(open) == "function" and not platform:inCombat() and (pcall(open, member.unit))
end

--- Who is on the other side of a trade that both accepted, and what the player
--- gives: key, { [item] = count }.
function Group.trading(platform)
    local api, items = platform.api, {}
    local partner = nameKey(platform:read(api.GetUnitName or api.UnitName, "NPC", true))
    for slot = 1, 6 do
        local link = platform:read(api.GetTradePlayerItemLink, slot)
        local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
        if id then
            items[id] = (items[id] or 0) + 1
        end
    end
    return partner, items
end

-- `/roll` and the chat -------------------------------------------------------------------

--- Rolls as `/roll` does.
function Group.roll(platform)
    local roll = platform.api.RandomRoll
    return type(roll) == "function" and (pcall(roll, 1, 100))
end

-- The line of `/roll` in the language of the client, as a pattern and the place
-- of each value in it.
local built, pattern, order
local function rollPattern(platform)
    local text = platform.api.RANDOM_ROLL_RESULT
    text = type(text) == "string" and text or "%s rolls %d (%d-%d)"
    if built ~= text then
        built, order = text, {}
        local rest, place = text, 0
        pattern = "^"
        while true do
            local from, to, position, kind = rest:find("%%(%d?)%$?([sd])")
            if not from then
                break
            end
            place = place + 1
            order[place] = tonumber(position) or place
            pattern = pattern
                .. rest:sub(1, from - 1):gsub("%p", "%%%0")
                .. (kind == "s" and "(.-)" or "(%d+)")
            rest = rest:sub(to + 1)
        end
        pattern = pattern .. rest:gsub("%p", "%%%0") .. "$"
    end
    return pattern, order
end

--- A line of `/roll`: { name, value, low, high }; nil for any other line.
function Group.readRoll(platform, text)
    if type(text) ~= "string" then
        return nil
    end
    local form, places = rollPattern(platform)
    local found = { text:match(form) }
    if #found ~= 4 then
        return nil
    end
    local read = {}
    for index, value in ipairs(found) do
        read[places[index]] = value
    end
    local value, low, high = tonumber(read[2]), tonumber(read[3]), tonumber(read[4])
    return read[1] and value and low and high and { name = read[1], value = value, low = low, high = high }
        or nil
end

--- Writes to the group; `loud` as a raid warning, where the player may.
function Group.say(platform, text, loud)
    local api = platform.api
    local chat = api.C_ChatInfo
    local send = chat and chat.SendChatMessage or api.SendChatMessage
    if type(send) ~= "function" or platform:silenced() then
        return false
    end
    local channel = Group.channel(platform)
    if
        loud
        and channel == "RAID"
        and (
            platform:read(api.UnitIsGroupLeader, "player") == true
            or platform:read(api.UnitIsGroupAssistant, "player") == true
        )
    then
        channel = "RAID_WARNING"
    end
    return (pcall(send, text, channel))
end
