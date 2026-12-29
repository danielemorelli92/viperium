local _, addon = ...
local Auth, Store = addon.Auth, addon.Store
local Notifications, Wire = addon.Notifications, addon.Wire
local Core = {}
Core.__index = Core
addon.Core = Core

Core.sendAddon = addon.GuildTransport.send
Core.receive = addon.GuildTransport.receive

local featureOrder = {
    "crafting",
    "calendar",
    "groups",
    "competitions",
    "recipes",
    "gearOffers",
    "fieldData",
    "profiles",
    "announcements",
    "discord",
    "questShares",
    "publicRelay",
    "guildCopies",
}
if addon.LiveCheckNetwork then
    featureOrder[#featureOrder + 1] = "liveCheckNetwork"
end
if addon.LiveCheckShare then
    featureOrder[#featureOrder + 1] = "liveCheckShare"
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
    Notifications.migrate(self.settings)
    self.release = addon.Release.new(self)
    self.policy = addon.GuildPolicy.new(self)
    self.profiles = addon.MemberProfiles.new(self)
    self.crafting = addon.Crafting.new(self)
    self.upgrades = addon.Upgrades.new(self)
    self.reputationGains = addon.ReputationGains.new(self)
    self.gearOffers = addon.GearOffers.new(self)
    self.fieldData = addon.FieldData.new(self)
    self.dataReports = addon.DataReports.new(self)
    self.private = addon.Private.new(platform, self.settings, self.fieldData)
    self.recipes = addon.RecipeExchange.new(self)
    self.calendar = addon.Calendar.new(self)
    self.groups = addon.Groups.new(self)
    self.outside = addon.OutsideSearch.new(self)
    self.activities = addon.Activities.new(self)
    self.prices = addon.AuctionPrices.new(self)
    self.competitions = addon.Competitions.new(self)
    self.awardLog = addon.AwardLog.new(self)
    self.announcements = addon.Announcements.new(self)
    self.discord = addon.Discord.new(self)
    self.questShares = addon.QuestShares.new(self)
    self.publicRelay = addon.PublicRelay.new(self)
    self.guildCopies = addon.GuildCopies.new(self)
    if addon.LiveCheckNetwork then
        self.liveCheckNetwork = addon.LiveCheckNetwork.new(self)
    end
    if addon.LiveCheckShare then
        self.liveCheckShare = addon.LiveCheckShare.new(self)
    end
    self.preload = addon.Preload.new(self)
    addon.ReadCache.attach(self)
    addon.activeCore = self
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
    -- After a loading screen the client can report no guild for a while, as at
    -- login: the short window of a departure seen live does not apply.
    self.absenceSince, self.guildSeen = nil, nil
    if
        self.entered
        and self.state == "authorized"
        and self.identity
        and self.platform:matches(self.identity)
    then
        self:rosterChanged()
        return
    end
    self.entered = true
    self:invalidate(true)
    if self.db then
        self.preload:start()
    end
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

local noticeEvidence = {
    noticeCalendarStart = "calendar_notice_start",
    noticeCalendarEnd = "calendar_notice_end",
    noticeCompetitionPoints = "competition_points_notified",
    noticeRecipeWanted = "recipe_request_notified",
}

function Core:notify(key, centerOnly, subject, scope, page, entity, occurredAt, points, importance)
    local guid = self.character
    local at = self.platform:serverTime()
    local guild = self.identity and self.identity.key
    local offline = addon.NoticeSession.wasOffline(self, occurredAt)
    local popup, recorded, entry = Notifications.add(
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
    if recorded then
        if addon.DebugLog and noticeEvidence[key] and not self.rehearsal then
            addon.DebugLog.event(noticeEvidence[key])
        end
        if popup and not offline and not centerOnly and self.toast then
            self.toast(key, subject, points, entry, importance)
        end
    end
end

--- Tells something to the characters of this account that it concerns: to this
--- one now, to the others in their center, as what happened while they were
--- offline. They share the records, so at their login it is no news any more.
--- What one of them did (`actor`) is news for none.
function Core:notifyCharacters(actor, concerns, key, subject, scope, page, entity, occurredAt, points)
    local members = self.guild and self.guild.members or {}
    if members[actor] or actor == self.character then
        return
    end
    if concerns(self.character) then
        self:notify(key, false, subject, scope, page, entity, occurredAt, points)
    end
    for guid in pairs(members) do
        if guid ~= self.character and concerns(guid) then
            Notifications.add(
                self.settings,
                guid,
                key,
                self.platform:serverTime(),
                subject,
                scope,
                page,
                entity or scope,
                self.identity and self.identity.key,
                true,
                occurredAt,
                points
            )
        end
    end
end

--- Records a client-side fault in the technical log shown on Diagnostics.
function Core:logTechnical(kind)
    addon.TechnicalLog.record(self.settings, self.character, kind, self.platform:serverTime())
end

--- Whether this character is the addon administrator. The verified roster
--- decides when known; before it loads, the character's own name is compared
--- so the technician can still read diagnostics during access problems. This
--- only gates local views and grants no authority.
function Core:localAdministrator()
    if self.roster then
        return addon.Permissions.isAdministrator(self.roster, self.character)
    end
    local name = self.platform:read(self.platform.api.UnitName, "player")
    return type(name) == "string" and name == addon.administratorName
end

--- Ends the shared session. `lost` marks a real loss of access (another
--- guild, a hash mismatch, a confirmed departure): only that goes to the
--- technical log. A pause while the client briefly reports no guild (a
--- loading screen, zoning, a reload) is normal and is not logged; the
--- session comes back on the next read.
function Core:clearSession(lost)
    if self.joined and lost then
        self.joined = nil
        self:logTechnical("access")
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
    self.outside:reset()
    self.activities:reset()
    self.competitions:reset()
    self.awardLog:reset()
    self.finalizationBackfill, self.nextBackfill = nil, nil
    self.noticeSession = nil
    self.announcements:reset()
    self.discord:reset()
    self.questShares:reset()
    self.gearOffers:reset()
    self.fieldData:reset()
    self.dataReports:reset()
    self.publicRelay:reset()
    self.guildCopies:reset()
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
        self.absenceSince, self.guildSeen, self.joined = nil, nil, nil
        self:clearSession()
    end
    if identity.kind == "guild" then
        self.guildSeen = true
    end
    local state, reason, absenceSince = Auth.evaluate(
        identity,
        addon.configuredGuildHash or self.settings.guildHash,
        now,
        self.absenceSince,
        Auth.absenceWindow(self.guildSeen, self.clubsLoaded)
    )
    if addon.DebugLog and state ~= self.state then
        addon.DebugLog.event("access_" .. state)
    end
    self.state, self.reason, self.absenceSince = state, reason, absenceSince
    if
        state == "unknown"
        and self.sync
        and self.identity
        and (identity.kind == "absent" or not identity.kind)
    then
        -- The client names no guild for a moment (a loading screen): nothing is
        -- shown or sent, and the session goes on when it names the same one.
        self.pausedAt = self.pausedAt or now
        if now - self.pausedAt < 30 then
            self:schedule(now + self.retry)
            self.retry = math.min(self.retry * 2, 30)
            return
        end
    end
    self.pausedAt = nil
    if self.identity and self.identity.key ~= identity.key then
        -- A different guild is a real change; a missing key is a pause.
        self:clearSession(self.identity.key ~= nil and identity.key ~= nil)
    end
    self.identity = identity
    if state ~= "authorized" then
        self:clearSession(state == "denied")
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
        self.discord:start()
        self.questShares:start()
        self.gearOffers:start()
        self.fieldData:start(now)
        self.dataReports:start(now)
        self.publicRelay:start()
        self.guildCopies:start(now)
        self.sync:observeRoster(roster.members, now)
        addon.NoticeSession.start(self, self.platform:serverTime())
        self.retry = 1
        -- A slow refresh recovers from a missed roster or club event.
        self:schedule(now + 90)
    else
        self:logTechnical("chat")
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
    elseif self.state == "authorized" and not self.roster and self.refreshAt then
        -- A member has just left and the roster waits for the next tick: what
        -- arrives meanwhile is sent once, so it is read now instead of lost.
        local now = self.platform:time()
        if now and now >= self.refreshAt then
            self:refresh(now)
        end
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
    -- Until the access is lost, whatever pauses come before.
    self.joined = true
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
            return self.policy:apply(actor, policy)
        end,
        send = function(message, guid)
            return self:sendAddon(message, guid)
        end,
        failed = function()
            self:logTechnical("send")
        end,
    }, now, self.roster.size)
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
    if self:ready() then
        self.activities:continueScan(now)
        -- Reputation items that improve the character, kept current after
        -- the login preload (level, gear, build).
        self.reputationGains:background()
    end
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
        self.awardLog:tick(now)
        self.upgrades:tick(now)
        addon.GuildRuns.of(self):tick(now)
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
        -- Never takes a turn from the others: it speaks when nobody else does.
        self.dataReports:tick(now, canSend and self:ready())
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
    for _, line in ipairs(addon.BattlegroundHonor.report(self.competitions)) do
        lines[#lines + 1] = line
    end
    for _, line in ipairs(addon.TechnicalLog.lines(self.settings, self.character, self.platform:serverTime())) do
        lines[#lines + 1] = line
    end
    if self:ready() then
        lines[#lines + 1] = L.reportFieldData:format(self.fieldData:totals())
    end
    if self.policy:can("guildDiagnostics") then
        local policy = self.policy
        lines[#lines + 1] = L.reportGuild:format(
            self.roster.size,
            policy.record and policy.record.revision or 0,
            L.policySources[policy:source()]
        )
    end
    return lines
end
