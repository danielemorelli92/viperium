local _, addon = ...
local Auth, Store = addon.Auth, addon.Store
local Notifications, Wire = addon.Notifications, addon.Wire
local Core = {}
Core.__index = Core
addon.Core = Core

local dataPrefixes = {
    [addon.prefix] = true,
    [addon.PublicRelay.prefix] = true,
    [addon.ProfileSync.prefix] = true,
    [addon.OrderWire.prefix] = true,
    [addon.RecipeExchange.prefix] = true,
    [addon.CalendarWire.prefix] = true,
    [addon.SignalWire.prefix] = true,
    [addon.CompetitionWire.prefix] = true,
    [addon.Announcements.prefix] = true,
}
local featureOrder = {
    "crafting",
    "calendar",
    "groups",
    "competitions",
    "recipes",
    "profiles",
    "announcements",
    "publicRelay",
}
if addon.LiveCheckNetwork then
    dataPrefixes[addon.LiveCheckNetwork.prefix] = true
    featureOrder[#featureOrder + 1] = "liveCheckNetwork"
end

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
    self.release = addon.Release.new(self)
    self.policy = addon.GuildPolicy.new(self)
    self.profiles = addon.MemberProfiles.new(self)
    self.crafting = addon.Crafting.new(self)
    self.upgrades = addon.Upgrades.new(self)
    self.private = addon.Private.new(platform, self.settings)
    self.recipes = addon.RecipeExchange.new(self)
    self.calendar = addon.Calendar.new(self)
    self.groups = addon.Groups.new(self)
    self.competitions = addon.Competitions.new(self)
    self.announcements = addon.Announcements.new(self)
    self.publicRelay = addon.PublicRelay.new(self)
    if addon.LiveCheckNetwork then
        self.liveCheckNetwork = addon.LiveCheckNetwork.new(self)
    end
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
    self.roster, self.rosterDirty, self.rosterStaleAt, self.rosterUrgent = nil, nil, nil, true
    self.policy:invalidateRoster()
    self.retry = 1
    if membership then
        self.state, self.reason = "unknown", "checking"
    end
    self:schedule(now)
end

function Core:rosterChanged(urgent)
    local now = self.entered and self.db and self.platform:time()
    if now then
        -- Ordinary roster notifications share the next read. Keep the current
        -- view until that read instead of removing permissions on every event.
        self.rosterDirty = true
        self.rosterUrgent = self.rosterUrgent or urgent ~= false
        self:schedule(now)
    end
end

function Core:notify(key, centerOnly, subject, scope, page, entity, occurredAt, points)
    local guid = self.character
    local at = self.platform:serverTime()
    local guild = self.identity and self.identity.key
    local offline = addon.NoticeSession.wasOffline(self, occurredAt)
    if
        Notifications.add(
            self.settings,
            guid,
            key,
            at,
            subject,
            scope,
            page,
            entity or scope,
            guild,
            offline,
            occurredAt,
            points
        )
        and not offline
        and not centerOnly
        and self.toast
    then
        self.toast(key, subject, points)
    end
end

function Core:clearSession()
    if self.sync then
        self:notify("noticeAccess")
    end
    self.guild, self.roster, self.sync, self.rosterStaleAt = nil, nil, nil, nil
    self.release:reset()
    self.policy:reset()
    if addon.DebugRole then
        addon.DebugRole.set(self, 0)
    end
    self.profiles:reset()
    self.crafting:reset()
    self.recipes:reset()
    self.calendar:reset()
    self.groups:reset()
    self.competitions:reset()
    self.finalizationBackfill, self.nextBackfill = nil, nil
    self.noticeSession = nil
    self.announcements:reset()
    self.publicRelay:reset()
    self.upgrades = addon.Upgrades.new(self)
    self.platform.lastSendCode = nil
end

function Core:retainRoster(now)
    if not self.roster or now - (self.rosterStaleAt or now) >= 8 then
        return false
    end
    if not self.rosterStaleAt and addon.DebugLog then
        addon.DebugLog.event("roster_cached")
    end
    self.rosterStaleAt = self.rosterStaleAt or now
    self.roster.readOnly = true
    return true
end

function Core:refresh(now)
    self.refreshAt, self.rosterDirty, self.rosterUrgent = nil, nil, nil
    self.lastRosterRead = now
    local identity = self.platform:identity()
    if
        not identity.kind
        and self.state == "authorized"
        and self.roster
        and self.identity
        and self.platform:matches(self.identity)
        and self:retainRoster(now)
    then
        self:schedule(now + 1)
        return
    end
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
    self.release:bind(self.guild)
    if self.release.blocked then
        return
    end
    if self.guild.characterLinks and not self.guild.characterLinksAt then
        self.guild.characterLinksAt = self.platform:serverTime()
    end
    local roster = addon.RosterReader.read(self.platform, identity)
    if not roster then
        if not self:retainRoster(now) then
            self.roster, self.rosterStaleAt = nil, nil
            self.policy:invalidateRoster()
        end
        if now >= self.requestAt then
            self.requestAt = now + 10
            self.platform:requestRoster()
        end
        self:schedule(now + self.retry)
        self.retry = math.min(self.retry * 2, 30)
        return
    end
    if self.rosterStaleAt or not addon.RosterReader.same(self.roster, roster) then
        self.roster = roster
        self.upgrades:dirty()
        self.policy:readRoster()
    end
    self.rosterStaleAt = nil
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
        self.announcements:start()
        self.publicRelay:start()
        self.sync:pruneRoster(roster.members)
        self.policy:checkPending(now)
        addon.NoticeSession.start(self, self.platform:serverTime())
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
    return not self.release.blocked
        and self.state == "authorized"
        and self.guild ~= nil
        and self.roster ~= nil
end

function Core:verified()
    if self.release.blocked then
        return false
    end
    if self.rosterDirty then
        local now = self.platform:time()
        if now and (self.rosterUrgent or self.lastRosterRead ~= now) then
            self:refresh(now)
        end
    end
    return self:ready() and self.platform:matches(self.identity)
end

function Core:transportReady()
    if self.rosterDirty then
        self:verified()
    end
    if not self:ready() or not self.sync or self.rosterStaleAt then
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
    if not guid and prefix == addon.PublicRelay.prefix then
        return "dropped"
    end
    if
        not guid
        and (
            (
                prefix == addon.ProfileSync.prefix
                and message ~= "I"
                and not addon.UpgradeRecipeNotice.isPacket(message)
            )
            or (prefix == addon.RecipeExchange.prefix and message:match("^F|"))
            or (prefix == addon.CompetitionWire.prefix and message:match("^[ANRG]|"))
            or (prefix == addon.OrderWire.prefix and message:match("^[PAQEKLJ]|"))
        )
    then
        return "dropped"
    end
    if not self:transportReady() then
        return "dropped"
    end
    local member = guid and self.roster.members[guid]
    if guid and not (member and member.target) then
        return "dropped"
    end
    if type(message) ~= "string" or #message > Wire.maxBytes then
        return "dropped"
    end
    local result = self.platform:send(
        self.release:encode(message),
        guid and "WHISPER" or "GUILD",
        member and member.target,
        prefix
    )
    if prefix and prefix ~= addon.prefix then
        self.sync:paceBackground(self.platform:time(), result)
        local traffic = self.featureTraffic or { sent = 0, failed = 0, throttled = 0 }
        self.featureTraffic = traffic
        if traffic[result] then
            traffic[result] = traffic[result] + 1
        end
    end
    return result
end

function Core:tick()
    if not self.entered or not self.db or self.release.blocked then
        return
    end
    local now = self.platform:time()
    if not now then
        return
    end
    if self.refreshAt and now >= self.refreshAt and (self.rosterUrgent or self.lastRosterRead ~= now) then
        self:refresh(now)
    end
    if self.release.blocked then
        return
    end
    self.profiles:refreshProfile(now)
    if self:ready() and self.sync and not self.rosterStaleAt then
        if now >= (self.noticeCheckpointAt or 0) then
            self.noticeCheckpointAt = now + 5
            local at = self.platform:serverTime()
            if at then
                addon.NoticeSession.checkpoint(self, at)
            end
        end
        if self.noticeSession and self.noticeSession.last and not self.noticeSession.seeded then
            local at = self.platform:serverTime()
            if at then
                addon.NoticeSession.seed(self, at)
            end
        end
        addon.Finalizations.tick(self, now)
        self.upgrades:tick(now)
        self.sync:tick(now)
        self.release:tick(now)
        local canSend = self.sync:canSendBackground(now)
        local first = self.nextFeature or 1
        for offset = 0, #featureOrder - 1 do
            if not self:ready() then
                break
            end
            local index = (first + offset - 1) % #featureOrder + 1
            if self[featureOrder[index]]:tick(now, canSend) then
                canSend = false
                self.nextFeature = index % #featureOrder + 1
            end
        end
    end
end

function Core:receive(prefix, message, channel, sender)
    if self.release.blocked then
        return
    end
    local releasePacket = prefix == addon.Release.prefix and channel == "GUILD" and self.release.registered
    if not releasePacket then
        if not dataPrefixes[prefix] then
            return
        end
        message = self.release:accept(message, channel)
        if not message then
            return
        end
    end
    local relayPacket = prefix == addon.PublicRelay.prefix
        and channel == "WHISPER"
        and self.publicRelay.registered
    local debugPacket = addon.LiveCheckNetwork
        and prefix == addon.LiveCheckNetwork.prefix
        and (channel == "GUILD" or channel == "WHISPER")
    local profileNotice = prefix == addon.ProfileSync.prefix
        and channel == "GUILD"
        and (message == "I" or addon.UpgradeRecipeNotice.isPacket(message))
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
    local groupPacket = prefix == addon.SignalWire.prefix
        and (channel == "WHISPER" or channel == "GUILD")
        and self.groups.transport
    local competitionPacket = prefix == addon.CompetitionWire.prefix
        and (channel == "WHISPER" or channel == "GUILD")
        and self.competitions.transport
    local announcementPacket = prefix == addon.Announcements.prefix
        and self.announcements.transport
        and (channel == "GUILD" or channel == "WHISPER")
    if
        (
            not releasePacket
            and not relayPacket
            and not announcementPacket
            and not debugPacket
            and not competitionPacket
            and not groupPacket
            and not calendarPacket
            and not profilePacket
            and not orderPacket
            and not recipePacket
            and not profileNotice
            and (prefix ~= addon.prefix or (channel ~= "GUILD" and channel ~= "WHISPER"))
        ) or not self:transportReady()
    then
        return
    end
    local member = addon.RosterReader.resolve(self.roster, sender)
    local now = self.platform:time()
    if member and member.guid ~= self.identity.guid and now then
        if releasePacket then
            self.release:receive(message, member.guid, now)
        elseif relayPacket then
            self.publicRelay:receive(message, member.guid, now)
        elseif announcementPacket then
            self.announcements.transport:receive(message, channel, member.guid, now)
        elseif debugPacket then
            self.liveCheckNetwork:receive(message, channel, member.guid, now)
        elseif profileNotice then
            self.profiles:invalidateRemote(member.guid)
            if message ~= "I" then
                addon.UpgradeRecipeNotice.receive(self.upgrades, message, member.guid)
            end
        elseif profilePacket then
            profilePacket:receive(message, member.guid, now)
        elseif orderPacket then
            orderPacket:receive(message, channel, member.guid, now)
        elseif recipePacket then
            self.recipes:receive(message, channel, member.guid, now)
        elseif calendarPacket then
            calendarPacket:receive(message, channel, member.guid, now)
        elseif groupPacket then
            self.groups:receive(message, channel, member.guid, now)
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
        self.release:prompt(now)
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
    if not self:verified() then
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
        L.reportRoster:format(self.rosterStaleAt and L.rosterRefreshing or self:ready() and L.yes or L.no),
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
    local traffic = self.featureTraffic
    if sync then
        lines[#lines + 1] = L.reportFeatureTraffic:format(
            traffic and traffic.sent or 0,
            traffic and traffic.failed or 0,
            traffic and traffic.throttled or 0
        )
        local backlog = 0
        local outgoing = self.guild.outbound and self.guild.outbound[self.character]
        for _, rows in pairs(outgoing or {}) do
            backlog = backlog + #rows
        end
        lines[#lines + 1] = L.reportFeatureBacklog:format(backlog, self.outboxFull or 0)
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
