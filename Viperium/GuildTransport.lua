local _, addon = ...
local Transport = {}
addon.GuildTransport = Transport

local function isProfileNotice(message)
    return message == "I" or addon.UpgradeRecipeNotice.isPacket(message)
end

local function isWhisperPacket(kinds, message)
    return message:sub(2, 2) == "|" and kinds:find(message:sub(1, 1), 1, true) ~= nil
end

local routes = {
    [addon.prefix] = {
        service = function(core)
            return core.sync
        end,
    },
    [addon.Release.prefix] = {
        service = function(core, channel)
            return channel == "GUILD" and core.release.registered and core.release
        end,
        receive = function(service, message, _, sender, now)
            service:receive(message, sender, now)
        end,
        presence = true,
    },
    [addon.PublicRelay.prefix] = {
        service = function(core, channel)
            return channel == "WHISPER" and core.publicRelay.registered and core.publicRelay
        end,
        receive = function(service, message, _, sender, now)
            service:receive(message, sender, now)
        end,
        whisperOnly = true,
    },
    [addon.ProfileSync.prefix] = {
        service = function(core, channel, message)
            if channel == "WHISPER" then
                return core.profiles.transport
            elseif isProfileNotice(message) then
                return core
            end
        end,
        receive = function(service, message, channel, sender, now)
            if channel == "WHISPER" then
                service:receive(message, sender, now)
            else
                service.profiles:invalidateRemote(sender, addon.UpgradeRecipeNotice.learnedAt(message))
                if message ~= "I" then
                    addon.UpgradeRecipeNotice.receive(service.upgrades, message, sender)
                end
            end
        end,
        broadcast = isProfileNotice,
    },
    [addon.OrderWire.prefix] = {
        service = function(core)
            return core.crafting.transport
        end,
        broadcast = function(message)
            return not isWhisperPacket("PAQEKLJ", message)
        end,
    },
    [addon.RecipeExchange.prefix] = {
        service = function(core)
            return core.recipes.registered and core.recipes
        end,
    },
    [addon.QuestShares.prefix] = {
        service = function(core, channel)
            return channel == "WHISPER" and core.questShares.registered and core.questShares
        end,
        whisperOnly = true,
    },
    [addon.Recruiting.prefix] = {
        service = function(core)
            return core.recruiting.registered and core.recruiting
        end,
        broadcast = function(message)
            return not isWhisperPacket("CM", message)
        end,
    },
    [addon.GearOffers.prefix] = {
        service = function(core)
            return core.gearOffers.outbox and core.gearOffers
        end,
    },
    [addon.FieldData.prefix] = {
        service = function(core)
            return core.fieldData.registered and core.fieldData
        end,
        broadcast = function(message)
            return not isWhisperPacket("Q", message)
        end,
    },
    [addon.DataReports.prefix] = {
        service = function(core, channel)
            return channel == "WHISPER" and core.dataReports.registered and core.dataReports
        end,
        whisperOnly = true,
    },
    [addon.CalendarWire.prefix] = {
        service = function(core)
            return core.calendar.transport
        end,
    },
    [addon.SignalWire.prefix] = {
        service = function(core)
            return core.groups.transport and core.groups
        end,
    },
    [addon.CompetitionWire.prefix] = {
        service = function(core)
            return core.competitions.transport
        end,
        broadcast = function(message)
            return not isWhisperPacket("ANRG", message)
        end,
    },
    [addon.Announcements.prefix] = {
        service = function(core)
            return core.announcements.transport
        end,
    },
    [addon.GuildCopies.prefix] = {
        service = function(core)
            return core.guildCopies.transport
        end,
        broadcast = function(message)
            return message:sub(1, 2) == "D|"
        end,
    },
    [addon.Discord.prefix] = {
        service = function(core)
            return core.discord.transport
        end,
    },
    [addon.Wishes.prefix] = {
        service = function(core)
            return core.wishes.transport
        end,
        broadcast = function(message)
            return message == "H" or message:sub(1, 2) == "D|"
        end,
    },
    [addon.RaidRoster.prefix] = {
        service = function(core)
            return core.raidRoster.transport
        end,
    },
    [addon.RaidReport.prefix] = {
        service = function(core)
            return core.raidReport.transport
        end,
    },
    [addon.RaidCheck.prefix] = {
        service = function(core)
            return core.raidCheck.transport
        end,
    },
}
if addon.LiveCheckNetwork then
    routes[addon.LiveCheckNetwork.prefix] = {
        service = function(core)
            return core.liveCheckNetwork
        end,
    }
end
if addon.LiveCheckShare then
    routes[addon.LiveCheckShare.prefix] = {
        service = function(core, channel)
            return channel == "WHISPER" and core.liveCheckShare.registered and core.liveCheckShare
        end,
        whisperOnly = true,
    }
end

function Transport.send(core, message, guid, prefix)
    local route = routes[prefix or addon.prefix]
    if not route or route.presence or type(message) ~= "string" or #message > addon.Wire.maxBytes then
        return "dropped"
    end
    if not guid and (route.whisperOnly or (route.broadcast and not route.broadcast(message))) then
        return "dropped"
    end
    if not core:transportReady() then
        return "dropped"
    end
    local member = guid and core.roster.members[guid]
    if guid and not (member and member.target) then
        return "dropped"
    end
    local result = core.platform:send(
        core.release:encode(message),
        guid and "WHISPER" or "GUILD",
        member and member.target,
        prefix
    )
    if prefix and prefix ~= addon.prefix then
        core.sync:paceBackground(core.platform:time(), result)
        local traffic = core.featureTraffic or { sent = 0, failed = 0, throttled = 0 }
        core.featureTraffic = traffic
        if traffic[result] then
            traffic[result] = traffic[result] + 1
        end
    end
    return result
end

-- The loot of a raid travels on the channel of the group, where outsiders may
-- write too: only members of the guild are heard.
local function fromGroup(core, packet, channel, sender)
    local night, now = core.lootNight, core.platform:time()
    local message = (channel == "RAID" or channel == "PARTY")
        and night.registered
        and core.release:accept(packet, "GUILD")
    if not message or not now or not core:transportReady() then
        return
    end
    local member = addon.RosterReader.resolve(core.roster, sender)
    if member and member.guid ~= core.identity.guid then
        night:receive(message, channel, member.guid, now)
    end
end

function Transport.receive(core, prefix, packet, channel, sender)
    local route = routes[prefix]
    if core.release.blocked then
        core.release:listen(prefix, packet, channel, sender)
        return
    end
    if prefix == addon.LootNight.prefix then
        fromGroup(core, packet, channel, sender)
        return
    end
    if not route or (channel ~= "GUILD" and channel ~= "WHISPER") then
        return
    end
    local required = core.release.required
    local message, version, mode = packet, nil, nil
    if not route.presence then
        message = core.release:accept(packet, channel)
        local _
        _, version, mode = addon.Release.unwrap(packet)
        if not message then
            -- An excluded release still tells the administrator that a member needs the policy.
            if version and core.roster and core.release:administrator() and core:transportReady() then
                local member = addon.RosterReader.resolve(core.roster, sender)
                local now = core.platform:time()
                if member and member.guid ~= core.identity.guid and now then
                    core.release:observe(member.guid, version, mode, now)
                end
            end
            return
        end
    end
    if not message or not route.service(core, channel, message) or not core:transportReady() then
        return
    end
    -- A pending roster refresh may replace the feature transport or raise the minimum.
    if
        not route.presence
        and required ~= core.release.required
        and not core.release:accept(packet, channel)
    then
        return
    end
    local service = route.service(core, channel, message)
    if not service then
        return
    end
    local member = addon.RosterReader.resolve(core.roster, sender)
    local now = core.platform:time()
    if member and member.guid ~= core.identity.guid and now then
        if not route.presence then
            -- Any accepted packet proves a compatible client and carries its release.
            core.sync:seen(member.guid, now)
            core.release:observe(member.guid, version, mode, now)
        end
        if route.receive then
            route.receive(service, message, channel, member.guid, now)
        else
            service:receive(message, channel, member.guid, now)
        end
    end
end
