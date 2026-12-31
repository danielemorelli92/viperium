local addon = ...
local World = {}
World.__index = World

local ranks = { "Native leader", "Native deputy", "Native officer", "Veteran", "Regular", "New member" }
local classes = { [1] = "Guerriero", [2] = "Paladino", [8] = "Mago" }
local guildName = "  Fixture Guild  "
local epoch = 1800000000
local administratorName = addon.administratorName

function World.new()
    addon.administratorName = administratorName
    return setmetatable(
        { now = 0, players = {}, messages = {}, traffic = {}, guildName = guildName, maxQueue = 0 },
        World
    )
end

function World:player(name, order)
    local index = #self.players + 1
    local player = {
        index = index,
        guid = ("Player-100-%08X"):format(index),
        name = name:find("[ %-]") and name or name .. " Fixture",
        order = order,
        guild = 17,
        initialized = true,
        registerCode = 0,
    }
    self.players[index] = player
    return player
end

-- Designates a fixture character as the addon administrator for this world.
function World.administrator(_, player)
    addon.administratorName = player.name
    return player
end

-- An item link as the client writes it: a field that is zero stays empty, the
-- level is the one of who reads the link, and what a player made carries the
-- maker (`World.maker`).
World.maker = "Player-1-00000001"
function World.itemLink(id, name, enchant, maker)
    return ("|Hitem:%d:%s:::::::60:::::::::%s:|h[%s]|h"):format(
        id,
        enchant or "",
        maker or "",
        name or "Fixture"
    )
end

-- A dungeon as the group finder of the client describes it.
function World.activity(name, low, high)
    return {
        categoryID = 2,
        shortName = name,
        minLevel = low,
        minLevelSuggestion = low,
        maxLevelSuggestion = high,
    }
end

-- What the correction form of versions before 3.10 did: an entry out of the
-- rules in the ledger of the race. `honest` keeps the checks of this version.
function World.correct(core, record, target, delta, reason, honest)
    local service, me = core.competitions, core.character
    local at = core.platform:serverTime()
    local entry = {
        id = service:id(),
        actor = me,
        target = target,
        at = at,
        observed = at,
        zone = 0,
        rule = 0,
        amount = 0,
        delta = delta,
        reason = reason,
        source = "C",
    }
    if record.event.owner ~= me then
        record.pending[entry.id] =
            { actor = me, frames = addon.CompetitionWire.entry(record.event, entry, true) }
        service.nextRetry = 0
        return true
    end
    if not honest then
        service.adjustments.allows = function()
            return true
        end
    end
    local saved = service:commitEntry(record, entry, me)
    service.adjustments.allows = nil
    return saved
end

function World:api(player)
    local world = self
    local function talentConfig(configID)
        return player.talentConfigs and player.talentConfigs[configID - 100]
    end
    return {
        WOW_PROJECT_ID = 18,
        Enum = {
            ClubType = { Guild = 2 },
            ClubMemberPresence = {
                Unknown = 0,
                Online = 1,
                OnlineMobile = 2,
                Offline = 3,
                Away = 4,
                Busy = 5,
            },
            RegisterAddonMessagePrefixResult = { Success = 0, DuplicatePrefix = 1 },
            SendAddonMessageResult = {
                Success = 0,
                AddonMessageThrottle = 3,
                ChannelThrottle = 8,
                AddOnMessageLockdown = 11,
            },
        },
        GetBuildInfo = function()
            return "1.60.1", "71139", "Nov 25 2026", 16001
        end,
        GetCurrentRegion = function()
            return 3
        end,
        GetTime = function()
            return world.now
        end,
        GetServerTime = function()
            return epoch + math.floor(world.now)
        end,
        date = os.date,
        GetNormalizedRealmName = function()
            return ""
        end,
        UnitGUID = function()
            return player.guid
        end,
        IsInGuild = function()
            if player.membershipUnknown then
                return nil
            end
            -- `unnamed`: only this client names no guild, as after a loading screen.
            return player.guild ~= nil and not player.unnamed
        end,
        IsGuildLeader = function()
            return player.overrideLeader or player.order == 1
        end,
        InCombatLockdown = function()
            return player.combat == true
        end,
        issecretvalue = function(value)
            return value == world.secret and world.secret ~= nil
        end,
        GetGuildInfo = function()
            return player.guild and not player.unnamed and world.guildName or nil
        end,
        GuildControlGetRankName = function(order)
            return ranks[order]
        end,
        GuildControlGetNumRanks = function()
            return player.rankCount or #ranks
        end,
        C_GuildInfo = {
            GuildRoster = function()
                player.rosterRequests = (player.rosterRequests or 0) + 1
            end,
        },
        C_CreatureInfo = {
            GetClassInfo = function(id)
                return classes[id] and { className = classes[id] } or nil
            end,
            GetRaceInfo = function(id)
                return id == 1 and { raceName = "Umano" } or nil
            end,
        },
        C_SkillInfo = {
            GetSkillLineInfoByID = function(id)
                return player.weaponSkills and player.weaponSkills[id]
            end,
        },
        C_SpecializationInfo = {
            GetSpecialization = function()
                return player.combatRole and 1
            end,
            GetSpecializationInfo = function()
                return 1, "Specializzazione fixture", nil, nil, player.combatRole, player.primaryStat
            end,
            GetActiveSpecGroup = function()
                return player.talentGroup
            end,
            GetCombatConfigIDForSpecGroup = function(group)
                return player.talentConfigs and player.talentConfigs[group] and group + 100
            end,
        },
        C_Traits = {
            ConfigHasStagedChanges = function(configID)
                return talentConfig(configID).staged == true
            end,
            GetConfigInfo = function(configID)
                return talentConfig(configID) and { treeIDs = { configID } }
            end,
            GetTreeNodes = function(treeID)
                return talentConfig(treeID).nodeIDs
            end,
            GetNodeInfo = function(configID, nodeID)
                return talentConfig(configID).nodes[nodeID]
            end,
            GetEntryInfo = function(_, entryID)
                return { definitionID = entryID }
            end,
            GetDefinitionInfo = function(definitionID)
                return { spellID = definitionID }
            end,
        },
        C_Spell = {
            GetSpellName = function(spellID)
                return player.talentSpellNames and player.talentSpellNames[spellID]
            end,
        },
        C_TradeSkillUI = {
            IsTradeSkillReady = function()
                return player.recipePane ~= nil
            end,
            IsTradeSkillLinked = function()
                return player.recipePane and player.recipePane.linked == true or false
            end,
            IsTradeSkillGuild = function()
                return false
            end,
            IsTradeSkillGuildMember = function()
                return false
            end,
            IsNPCCrafting = function()
                return false
            end,
            GetChildProfessionInfo = function()
                return player.recipePane.profession
            end,
            GetAllRecipeIDs = function()
                return player.recipePane.ids
            end,
            GetRecipeInfo = function(id)
                return player.recipePane.known[id]
            end,
            GetRecipeSchematic = function(id)
                local pane = player.recipePane
                return pane.outputs and pane.outputs[id]
            end,
            GetRecipeRequirements = function(id)
                local pane = player.recipePane
                return pane.requirements and pane.requirements[id]
            end,
            GetProfessionInfoByRecipeID = function(id)
                local pane = player.recipePane
                return pane.owners and pane.owners[id] or pane.profession
            end,
        },
        C_PaperDollInfo = {
            GetInventorySlotInfo = function(slot)
                if player.equipment then
                    for index, name in ipairs(addon.Profile.slots) do
                        if name == slot then
                            return index,
                                "Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. name:gsub("%d?Slot$", "")
                        end
                    end
                end
            end,
        },
        GetInventoryItemID = function(unit, index)
            assert(unit == "player")
            local item = player.equipment[addon.Profile.slots[index]]
            return item and item.id
        end,
        GetInventoryItemLink = function(unit, index)
            assert(unit == "player")
            local item = player.equipment[addon.Profile.slots[index]]
            return item and item.link
        end,
        GetProfessions = function()
            if player.professionSlots then
                return unpack(player.professionSlots, 1, 7)
            end
        end,
        GetProfessionInfo = function(index)
            local row = player.professions and player.professions[index]
            if row then
                return row.name, 0, row.rank, row.maximum, 1, 0, row.id
            end
        end,
        C_Club = {
            IsEnabled = function()
                return player.initialized or nil
            end,
            GetGuildClubId = function()
                if player.initialized and not player.unnamed then
                    return player.guild
                end
            end,
            GetClubInfo = function(guild)
                return { clubType = 2, clubId = guild, name = world.guildName }
            end,
            GetClubMembers = function(guild)
                if player.rosterDelayed then
                    return {}
                end
                local ids = {}
                for _, candidate in ipairs(world.players) do
                    if candidate.guild == guild then
                        ids[#ids + 1] = candidate.index
                    end
                end
                return ids
            end,
            GetMemberInfoForSelf = function()
                return { guid = player.guid, name = player.name, isSelf = true }
            end,
            GetMemberInfo = function(_, id)
                local candidate = world.players[id]
                return {
                    guid = candidate.guid,
                    name = candidate.name,
                    guildRankOrder = candidate.order,
                    guildRank = candidate.label or ranks[candidate.order],
                    classID = candidate.classID,
                    race = candidate.raceID,
                    level = candidate.level,
                    presence = candidate.presence,
                    zone = candidate.zone,
                    lastOnlineYear = candidate.lastOnlineYear,
                    lastOnlineMonth = candidate.lastOnlineMonth,
                    lastOnlineDay = candidate.lastOnlineDay,
                    lastOnlineHour = candidate.lastOnlineHour,
                    memberNote = "private fixture",
                    officerNote = "private officer fixture",
                }
            end,
        },
        C_ChatInfo = {
            RegisterAddonMessagePrefix = function()
                return player.registerCode
            end,
            IsAddonMessagePrefixRegistered = function()
                return player.alreadyRegistered == true
            end,
            -- A boss or a battleground: `silenced` neither speaks nor hears.
            InChatMessagingLockdown = function()
                return player.silenced == true
            end,
            SendAddonMessage = function(prefix, message, channel, target)
                if player.silenced then
                    world.refused = (world.refused or 0) + 1
                    return 11
                end
                local body = addon.Release.unwrap(message)
                local packet = {
                    from = player,
                    prefix = prefix,
                    message = body or message,
                    wire = message,
                    channel = channel,
                    target = target,
                    at = world.now,
                }
                local code = world.sendResult and world.sendResult(packet)
                if code and code ~= 0 then
                    return code
                end
                world.traffic[#world.traffic + 1] = packet
                if not world.drop or not world.drop(packet) then
                    world.messages[#world.messages + 1] = packet
                end
                return 0
            end,
        },
    }
end

function World:connect(player, db, setHash)
    local platform = addon.Platform.new(self:api(player))
    local seed = player.index * 302879
    platform.jitter = function()
        seed = (seed * 48271) % 2147483647
        return (seed % 401) / 100
    end
    local core = addon.Core.new(platform, db)
    player.core = core
    if setHash ~= false and core.settings then
        core.settings.guildHash = addon.Auth.nameDigest(guildName)
    end
    core:enter()
    return core
end

function World:deliver()
    local messages = self.messages
    self.messages = {}
    for _, packet in ipairs(messages) do
        for _, recipient in ipairs(self.players) do
            if
                recipient.core
                and not recipient.silenced
                and recipient ~= packet.from
                and recipient.guild == packet.from.guild
            then
                local recipientName = recipient.name:gsub("-", " ")
                local grouped = (packet.channel == "RAID" or packet.channel == "PARTY")
                    and packet.from.grouped
                    and recipient.grouped
                if packet.channel == "GUILD" or grouped or packet.target == recipientName then
                    local sender = packet.from.name:gsub(" ", "-")
                    recipient.core:receive(
                        packet.prefix,
                        packet.wire or packet.message,
                        packet.channel,
                        sender
                    )
                end
            end
        end
    end
end

-- Changes a member's native presence and raises the roster event on every
-- connected client, like CLUB_MEMBER_PRESENCE_UPDATED.
function World:setPresence(player, presence)
    player.presence = presence
    for _, other in ipairs(self.players) do
        if other.core then
            other.core:rosterChanged(false)
        end
    end
end

function World:logout(player)
    player.core = nil
    self:setPresence(player, 3)
end

function World:count(from, filter)
    local total = 0
    for _, packet in ipairs(self.traffic) do
        if packet.at > from and (not filter or filter(packet)) then
            total = total + 1
        end
    end
    return total
end

function World:step(seconds)
    for _ = 1, seconds * 2 do
        self.now = self.now + 0.5
        for _, player in ipairs(self.players) do
            if player.core then
                player.core:tick()
            end
        end
        self:deliver()
        for _, player in ipairs(self.players) do
            local sync = player.core and player.core.sync
            if sync then
                self.maxQueue = math.max(self.maxQueue, #sync.queue)
            end
        end
    end
end

return World
