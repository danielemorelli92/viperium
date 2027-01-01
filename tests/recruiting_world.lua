-- What the tests of the recruiting campaign share: the client around each member and a
-- guild where the first three can invite.
local _, World, equal = ...
local ORGRIMMAR, BARRENS = 1454, 1413
local Campaign = { orgrimmar = ORGRIMMAR, barrens = BARRENS }

--- The client around a member: the zone, General and what is written there.
function Campaign.client(world, player, map, invites)
    local core = player.core
    local api = core.platform.api
    player.map, player.said, player.whispers = map, {}, {}
    api.Enum.UIMapType = { Zone = 3, Dungeon = 4, Micro = 5 }
    local names = { [ORGRIMMAR] = "Orgrimmar", [BARRENS] = "The Barrens" }
    api.C_Map = {
        GetBestMapForUnit = function()
            return player.map
        end,
        GetMapInfo = function(id)
            return names[id] and { mapType = 3, name = names[id], parentMapID = 1 }
        end,
    }
    api.CanGuildInvite = function()
        return invites
    end
    api.UnitIsAFK = function()
        return player.afk == true
    end
    api.GetUnitSpeed = function()
        return player.speed or 0
    end
    api.C_ChatInfo.GetChannelInfoFromIdentifier = function(index)
        if index ~= "1" or player.outside then
            return nil
        end
        local name = player.general or "General - " .. (names[player.map] or "")
        return { zoneChannelID = 1, localID = 1, name = name }
    end
    api.C_ChatInfo.SendChatMessage = function(text, kind, _, target)
        if kind == "WHISPER" then
            player.whispers[#player.whispers + 1] = { text = text, to = target }
            return
        elseif kind == "GUILD" then
            player.guildChat = (player.guildChat or 0) + 1
            player.guildText = text
            return
        end
        equal(kind, "CHANNEL")
        player.said[#player.said + 1] = { text = text, at = world.now, map = player.map }
        if not player.muted then
            core.recruiting:channelLine(text, player.name, player.guid)
        end
    end
    core.recruitWatch = function(channel, system)
        player.channel, player.system = channel, system
    end
    return core.recruiting
end

--- Leader, deputy and officer can invite; the others cannot.
function Campaign.guild(maps)
    local world, players, services = World.new(), {}, {}
    for index, name in ipairs({ "Leader", "Deputy", "Officer", "Aria", "Bruno" }) do
        players[index] = world:player(name, math.min(index, 5))
        players[index].classID, players[index].level = 1, 60
    end
    for index, player in ipairs(players) do
        world:connect(player)
        services[index] = Campaign.client(world, player, maps and maps[index] or ORGRIMMAR, index <= 3)
    end
    world:step(20)
    return world, players, services
end

--- These take part, one after the other.
function Campaign.join(world, services, ...)
    for _, index in ipairs({ ... }) do
        equal(services[index]:join(), "recruitJoined")
        world:step(11)
    end
end

return Campaign
