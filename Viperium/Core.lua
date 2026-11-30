local _, addon = ...
local Auth, Store = addon.Auth, addon.Store
local Notifications, Wire = addon.Notifications, addon.Wire
local Core = {}
Core.__index = Core
addon.Core = Core

function Core.new(platform, saved)
    local build = platform:build()
    local db, issue
    if build.project == addon.project then
        db, issue = Store.open(saved)
    else
        issue = "wrongClient"
    end
    local self = setmetatable({
        platform = platform,
        build = build,
        db = db,
        settings = db and db["local"],
        issue = issue,
        state = "unknown",
        reason = issue or "checking",
        retry = 1,
        requestAt = 0,
    }, Core)
    self.policy = addon.GuildPolicy.new(self)
    self.profiles = addon.MemberProfiles.new(self)
    self.crafting = addon.Crafting.new(self)
    self.upgrades = addon.Upgrades.new(self)
    self.private = addon.Private.new(platform, self.settings)
    self.recipes = addon.RecipeExchange.new(self)
    self.calendar = addon.Calendar.new(self)
    self.groups = addon.Groups.new(self)
    self.competitions = addon.Competitions.new(self)
    return self
end

function Core:schedule(at)
    self.refreshAt = self.refreshAt and math.min(self.refreshAt, at) or at
end

function Core:enter()
    local now = self.platform:time()
    if not now then
        self.reason = "clockUnavailable"
        return
    end
    self.entered = true
    self.absenceSince = nil
    self:invalidate(true)
end

function Core:invalidate(membership)
    if not self.entered or not self.db then
        return
    end
    local now = self.platform:time()
    if not now then
        return
    end
    self.roster = nil
    self.policy:invalidateRoster()
    self.retry = 1
    if membership then
        self.state, self.reason = "unknown", "checking"
    end
    self:schedule(now + (membership and 0 or 0.75))
end

function Core:notify(key, centerOnly, subject, scope)
    local guid = self.character
    local at = self.platform:serverTime()
    if Notifications.add(self.settings, guid, key, at, subject, scope) and not centerOnly and self.toast then
        self.toast(key, subject)
    end
end

function Core:clearSession()
    if self.sync then
        self:notify("noticeAccess")
    end
    self.guild, self.roster, self.sync = nil, nil, nil
    self.policy:reset()
    self.profiles:reset()
    self.crafting:reset()
    self.recipes:reset()
    self.calendar:reset()
    self.groups:reset()
    self.competitions:reset()
    self.upgrades = addon.Upgrades.new(self)
    self.platform.lastSendCode = nil
end

function Core:refresh(now)
    self.refreshAt = nil
    local identity = self.platform:identity()
    local previous = self.character
    if identity.guid then
        self.character = identity.guid
    end
    if previous ~= self.character then
        self.absenceSince = nil
        self:clearSession()
    end
    local state, reason, absenceSince =
        Auth.evaluate(identity, addon.configuredGuildHash or self.settings.guildHash, now, self.absenceSince)
    if addon.DebugLog and state ~= self.state then
        addon.DebugLog.event("access_" .. state)
    end
    self.state, self.reason, self.absenceSince = state, reason, absenceSince
    if self.identity and self.identity.key ~= identity.key then
        self:clearSession()
    end
    self.identity = identity
    if state ~= "authorized" then
        self:clearSession()
        if state == "denied" and identity.kind == "absent" then
            Store.retire(self.db, identity.guid, nil, identity.region)
        elseif state == "denied" and identity.kind == "guild" then
            -- A different native guild proves departure. Changes to the local hash
            -- or a rename leave the current guild's partition locked and intact.
            Store.retire(self.db, identity.guid, identity.key, identity.region)
        end
        if state == "unknown" and reason ~= "needsHash" and reason ~= "hashUnavailable" then
            self:schedule(now + self.retry)
            self.retry = math.min(self.retry * 2, 30)
        end
        return
    end
    Store.retire(self.db, identity.guid, identity.key, identity.region)
    self.guild = Store.associate(self.db, identity.key, identity.guid)
    if self.guild.characterLinks and not self.guild.characterLinksAt then
        self.guild.characterLinksAt = self.platform:serverTime()
    end
    local roster = addon.RosterReader.read(self.platform, identity)
    if not roster then
        self.roster = nil
        self.policy:invalidateRoster()
        if now >= self.requestAt then
            self.requestAt = now + 10
            self.platform:requestRoster()
        end
        self:schedule(now + self.retry)
        self.retry = math.min(self.retry * 2, 30)
        return
    end
    self.roster = roster
    self.upgrades:dirty()
    self.policy:readRoster()
    self.profiles:start(now)
    if not self.registered then
        self.registered = self.platform:register()
    end
    if self.registered then
        if not self.sync then
            self:startSync(now)
        end
        self.profiles:startTransport()
        self.crafting:start(now)
        self.recipes:start()
        self.calendar:start(now)
        self.groups:start(now)
        self.competitions:start(now)
        self.sync:pruneRoster(roster.members)
        self.policy:checkPending(now)
        self.retry = 1
        -- A slow refresh recovers from a missed roster or club event.
        self:schedule(now + 90)
    else
        self:notify("noticeChat")
        if addon.DebugLog then
            addon.DebugLog.event("prefix_failed")
        end
        self:schedule(now + self.retry)
        self.retry = math.min(self.retry * 2, 30)
    end
end

function Core:ready()
    return self.state == "authorized" and self.guild ~= nil and self.roster ~= nil
end

function Core:verified()
    return self:ready() and self.platform:matches(self.identity)
end

function Core:transportReady()
    if not self:ready() or not self.sync then
        return false
    end
    if not self.platform:matches(self.identity) then
        self:invalidate(true)
        return false
    end
    return true
end

function Core:startSync(now)
    self.sync = addon.Sync.new({
        nonce = function(serial)
            return self.platform:nonce(self.identity.guid .. ":" .. tostring(serial))
        end,
        jitter = function()
            return self.platform.jitter()
        end,
        policy = function()
            return self.policy:authoredPolicy()
        end,
        apply = function(actor, policy)
            return self.policy:apply(actor, policy, self.platform:time())
        end,
        send = function(message, guid)
            return self:sendAddon(message, guid)
        end,
        failed = function()
            self:notify("noticeSend")
        end,
    }, now, self.roster.size)
end

function Core:sendAddon(message, guid, prefix)
    if
        not guid
        and (
            prefix == addon.ProfileSync.prefix
            or (prefix == addon.RecipeExchange.prefix and message:match("^F|"))
            or (prefix == addon.CompetitionWire.prefix and message:match("^[ANR]|"))
            or (prefix == addon.OrderWire.prefix and message:match("^[PAQEK]|"))
        )
    then
        return "dropped"
    end
    if not self:transportReady() then
        return "dropped"
    end
    if not guid then
        return self.platform:send(message, "GUILD", nil, prefix)
    end
    local member = self.roster.members[guid]
    if member and member.target then
        return self.platform:send(message, "WHISPER", member.target, prefix)
    end
    return "dropped"
end

function Core:tick()
    if not self.entered or not self.db then
        return
    end
    local now = self.platform:time()
    if not now then
        return
    end
    if self.refreshAt and now >= self.refreshAt then
        self:refresh(now)
    end
    self.profiles:refreshProfile(now)
    if self:ready() and self.sync then
        self.sync:tick(now)
        local craftingTransport = self.crafting.transport
        local canSend = self.sync:canSendBackground(now)
        if self:ready() and craftingTransport then
            self.crafting:maintain(now)
            canSend = canSend and not craftingTransport:tick(now, true)
        end
        if self:ready() then
            local sentEvent = self.calendar:tick(now, canSend)
            canSend = canSend and not sentEvent
            local sentGroup = self.groups:tick(now, canSend)
            canSend = canSend and not sentGroup
            local sentCompetition = self.competitions:tick(now, canSend)
            canSend = canSend and not sentCompetition
            local sentRecipe = self.recipes:tick(now, canSend)
            canSend = canSend and not sentRecipe
        end
        if self:ready() and self.profiles.transport then
            self.profiles.transport:tick(now, canSend)
        end
    end
end

function Core:receive(prefix, message, channel, sender)
    local profilePacket = prefix == addon.ProfileSync.prefix
        and channel == "WHISPER"
        and self.profiles.transport
    local orderPacket = prefix == addon.OrderWire.prefix
        and (channel == "WHISPER" or channel == "GUILD")
        and self.crafting.transport
    local recipePacket = prefix == addon.RecipeExchange.prefix
        and (channel == "WHISPER" or channel == "GUILD")
        and self.recipes.registered
    local calendarPacket = prefix == addon.CalendarWire.prefix
        and (channel == "WHISPER" or channel == "GUILD")
        and self.calendar.transport
    local groupPacket = prefix == addon.GroupWire.prefix
        and (channel == "WHISPER" or channel == "GUILD")
        and self.groups.transport
    local competitionPacket = prefix == addon.CompetitionWire.prefix
        and (channel == "WHISPER" or channel == "GUILD")
        and self.competitions.transport
    if
        (
            not competitionPacket
            and not groupPacket
            and not calendarPacket
            and not profilePacket
            and not orderPacket
            and not recipePacket
            and (prefix ~= addon.prefix or (channel ~= "GUILD" and channel ~= "WHISPER"))
        ) or not self:transportReady()
    then
        return
    end
    local member = addon.RosterReader.resolve(self.roster, sender)
    local now = self.platform:time()
    if member and member.guid ~= self.identity.guid and now then
        if profilePacket then
            profilePacket:receive(message, member.guid, now)
        elseif orderPacket then
            orderPacket:receive(message, channel, member.guid, now)
        elseif recipePacket then
            self.recipes:receive(message, channel, member.guid, now)
        elseif calendarPacket then
            calendarPacket:receive(message, channel, member.guid, now)
        elseif groupPacket then
            groupPacket:receive(message, channel, member.guid, now)
        elseif competitionPacket then
            competitionPacket:receive(message, channel, member.guid, now)
        else
            self.sync:receive(message, channel, member.guid, now)
        end
    end
end

function Core:discover()
    local now = self.platform:time()
    if now and self:transportReady() then
        self.sync:discover(now)
        return "nextDiscovery"
    end
    return "unavailable"
end

function Core:setHash(hash)
    if not self.settings then
        return "unavailable"
    end
    if addon.configuredGuildHash then
        return "hashConfigured"
    end
    hash = addon.asciiLower(addon.trim(hash or ""))
    if not addon.isHex(hash, 64) then
        return "configInvalid"
    end
    if hash ~= self.settings.guildHash then
        self.settings.guildHash = hash
        self:clearSession()
        self:invalidate(true)
    end
    return "configSaved"
end

function Core:hash()
    if self.entered and self.build.project == addon.project then
        return self.platform:identity().digest
    end
end

function Core:visibleMembers()
    if not self:ready() or not self.platform:matches(self.identity) then
        return nil
    end
    local roster, identity = self.roster, self.identity
    local guid = identity.guid
    if self.policy:can("guildDiagnostics") then
        return roster.namedMembers, true
    end
    local visible = {}
    local peers = self.sync and self.sync.peers
    for _, member in ipairs(roster.namedMembers) do
        local memberGuid = member.guid
        if memberGuid == guid or (peers and peers[memberGuid]) or self.profiles:isKnown(memberGuid) then
            visible[#visible + 1] = member
        end
    end
    return visible, false
end

function Core:report()
    local L = addon.L
    local sync = self:ready() and self.sync
    local build = self.build
    local lines = {
        L.reportVersion:format(addon.version, Wire.protocol, Store.schema),
        L.reportBuild:format(
            build.version or L.none,
            build.build or L.none,
            build.interface or L.none,
            build.project or L.none
        ),
        L.status:format(L[self.reason]),
        L.reportRoster:format(self:ready() and L.yes or L.no),
        L.reportChat:format(
            self:ready() and self.registered and L.yes or L.no,
            self.platform.registerCode or L.none,
            self.platform.lastSendCode or L.none
        ),
        L.reportPeers:format(sync and sync.peerCount or 0),
        L.reportTraffic:format(sync and sync.heard or 0, sync and sync.sent or 0, sync and sync.failed or 0),
        L.reportRejected:format(sync and sync.rejected or 0, sync and sync.incompatible or 0),
    }
    if addon.DebugLog then
        lines[#lines + 1] = L.debugMode
    end
    if self.policy:can("guildDiagnostics") then
        lines[#lines + 1] = L.reportGuild:format(
            self.roster.size,
            self.policy.master and self.policy.master.revision or 0,
            self.policy.deputy and self.policy.deputy.revision or 0
        )
    end
    return lines
end
