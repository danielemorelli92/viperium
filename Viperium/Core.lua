local _, addon = ...
local Auth, Store, Permissions = addon.Auth, addon.Store, addon.Permissions
local Notifications, Platform, Wire = addon.Notifications, addon.Platform, addon.Wire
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
    return setmetatable({
        platform = platform,
        build = build,
        db = db,
        settings = db and db["local"],
        issue = issue,
        state = "unknown",
        reason = issue or "checking",
        retry = 1,
        requestAt = 0,
        pending = {},
        profileDue = {},
    }, Core)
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
    self.roster, self.master, self.deputy = nil, nil, nil
    self.retry = 1
    if membership then
        self.state, self.reason = "unknown", "checking"
    end
    self:schedule(now + (membership and 0 or 0.75))
end

function Core:notify(key)
    local guid = self.character
    local at = self.platform:serverTime()
    if Notifications.add(self.settings, guid, key, at) and self.toast then
        self.toast(key)
    end
end

function Core:clearSession()
    if self.sync then
        self:notify("noticeAccess")
    end
    self.guild, self.roster, self.master, self.deputy, self.sync = nil, nil, nil, nil, nil
    self.pending, self.profileDue = {}, {}
    self.profileStarted = nil
    self.profileSync = nil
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
    local roster = self.platform:roster(identity)
    if not roster then
        self.roster, self.master, self.deputy = nil, nil, nil
        if now >= self.requestAt then
            self.requestAt = now + 10
            self.platform:requestRoster()
        end
        self:schedule(now + self.retry)
        self.retry = math.min(self.retry * 2, 30)
        return
    end
    self.roster = roster
    self.master, self.deputy = Permissions.current(self.guild, roster)
    if not self.profileStarted then
        self.profileStarted = true
        self.profileDue.equipment, self.profileDue.professions = now, now
        self.profileDue.talents = now
        self.profileDue.combat = now
        if self.recipePaneOpen then
            self.profileDue.recipes = now
        end
    end
    if not self.registered then
        self.registered = self.platform:register()
    end
    if self.registered then
        if not self.sync then
            self:startSync(now)
        end
        if not self.profileSync and self.platform:register(addon.ProfileSync.prefix) then
            self.profileSync = addon.ProfileSync.new(self)
        end
        self.sync:pruneRoster(roster.members)
        self:checkPending(now)
        self.retry = 1
        -- A slow refresh recovers from a missed roster or club event.
        self:schedule(now + 90)
    else
        self:notify("noticeChat")
        self:schedule(now + self.retry)
        self.retry = math.min(self.retry * 2, 30)
    end
end

function Core:ready()
    return self.state == "authorized" and self.guild ~= nil and self.roster ~= nil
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

function Core:can(capability)
    return self:ready()
        and self.platform:matches(self.identity)
        and Permissions.can(self.roster, self.master, self.deputy, self.identity.guid, capability)
end

function Core:authoredPolicy()
    local me = self.identity.guid
    if self.master and self.master.actor == me then
        return self.master.raw
    end
    if self.deputy and self.deputy.actor == me then
        return self.deputy.raw
    end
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
            return self:authoredPolicy()
        end,
        apply = function(actor, policy)
            return self:apply(actor, policy, self.platform:time())
        end,
        send = function(message, guid)
            if not self:transportReady() then
                return "dropped"
            end
            if not guid then
                return self.platform:send(message, "GUILD")
            end
            local member = self.roster.members[guid]
            if member and member.target then
                return self.platform:send(message, "WHISPER", member.target)
            end
            return "dropped"
        end,
        failed = function()
            self:notify("noticeSend")
        end,
    }, now, self.roster.size)
end

function Core:markProfileDirty(category)
    local now = self.platform:time()
    if self.profileStarted and now and not self.profileDue[category] then
        self.profileDue[category] = now + 0.5
    end
end

function Core:setRecipePane(open)
    self.recipePaneOpen = open
    if open then
        self:markProfileDirty("recipes")
    else
        self.profileDue.recipes = nil
    end
end

function Core:itemInfoUpdated(id)
    if not addon.isInteger(id, 1, 4294967295) or not self.identity then
        return
    end
    local profile = self:localProfile(self.identity.guid)
    local equipment = profile and profile.equipment
    if type(equipment) == "table" then
        for _, slot in ipairs(addon.Profile.slots) do
            local item = equipment[slot]
            if type(item) == "table" and item.id == id and item.pendingLink then
                self:markProfileDirty("equipment")
                return
            end
        end
    end
end

function Core:refreshProfile(now)
    if not self:ready() then
        return
    end
    for category, due in pairs(self.profileDue) do
        if now >= due then
            self.profileDue[category] = nil
            local at = self.platform:serverTime()
            if at and self.platform:matches(self.identity) then
                local profile = Store.profile(self.db, self.identity.key, self.identity.guid, false)
                local data = addon.Profile[category](self.platform, at, profile and profile[category])
                if data then
                    profile = profile or Store.profile(self.db, self.identity.key, self.identity.guid, true)
                    if category == "equipment" then
                        profile.equipment = type(profile.equipment) == "table" and profile.equipment or {}
                        for slot, item in pairs(data) do
                            local previous = profile.equipment[slot]
                            if item.link then
                                item.linkObservedAt = at
                            elseif item.id then
                                item.pendingLink = true
                                if type(previous) == "table" and previous.id == item.id then
                                    item.link, item.linkObservedAt = previous.link, previous.linkObservedAt
                                end
                            end
                            profile.equipment[slot] = item
                        end
                    else
                        profile[category] = data
                    end
                end
            end
        end
    end
end

function Core:localProfile(guid)
    if not self:ready() or not self.guild.members[guid] or not self.platform:matches(self.identity) then
        return nil
    end
    local member = self.roster.members[guid]
    if member and member.nameKey then
        return Store.profile(self.db, self.identity.key, guid, false)
    end
end

function Core:memberProfile(guid)
    if not self:ready() or not self.platform:matches(self.identity) then
        return nil
    end
    local localProfile = self:localProfile(guid)
    local remote = self.guild.remoteProfiles
    if localProfile then
        return localProfile
    end
    if self.roster.members[guid] and type(remote) == "table" and type(remote[guid]) == "table" then
        return remote[guid]
    end
end

function Core:requestMemberProfile(guid)
    local now = self.platform:time()
    if now and self.profileSync and self:transportReady() and not self:localProfile(guid) then
        self.profileSync:request(guid, now)
    end
end

function Core:setPreferredRole(role)
    local at = self.platform:serverTime()
    if
        not at
        or not self:ready()
        or not self.platform:matches(self.identity)
        or (role and not addon.Profile.combatRoles[role])
    then
        return false
    end
    local profile = Store.profile(self.db, self.identity.key, self.identity.guid, true)
    local data = type(profile.combat) == "table" and profile.combat or {}
    data.preferred, data.observedAt = role or nil, at
    profile.combat = data
    return true
end

function Core:applyMemberProfile(guid, incoming, sender, at)
    if
        not next(incoming)
        or not self:transportReady()
        or guid == self.identity.guid
        or not self.roster.members[guid]
        or not self.roster.members[sender]
        or self:localProfile(guid)
    then
        return
    end
    if incoming.link and incoming.link.main and not self.roster.members[incoming.link.main] then
        incoming.link = nil
    end
    local profiles = self.guild.remoteProfiles
    if type(profiles) ~= "table" then
        profiles = {}
        self.guild.remoteProfiles = profiles
    end
    local target = profiles[guid]
    if type(target) ~= "table" then
        target = {}
        profiles[guid] = target
    end
    addon.ProfileCodec.merge(target, incoming, guid == sender, at)
end

function Core:forgetRosterMember(memberID)
    if not self:ready() or not self.platform:matches(self.identity) then
        return
    end
    local guid = self.roster.byClubMember[memberID]
    if not guid then
        return
    end
    if type(self.guild.remoteProfiles) == "table" then
        self.guild.remoteProfiles[guid] = nil
    end
    if self.profileSync then
        for owner, provider in pairs(self.profileSync.sources) do
            if owner == guid or provider == guid then
                self.profileSync.sources[owner] = nil
            end
        end
    end
end

function Core:recordLogout()
    local at = self.platform:serverTime()
    local profile = self.identity and self:localProfile(self.identity.guid)
    if at and profile then
        profile.lastLogoutAt = at
    end
end

function Core:characterLink(guid)
    if not self:localProfile(guid) then
        return nil
    end
    local links = self.guild.characterLinks
    if type(links) ~= "table" or not self:localProfile(links.main) then
        return nil
    end
    local main = self.roster.members[links.main]
    if guid == links.main then
        return "main", main
    elseif type(links.alts) == "table" and links.alts[guid] == true then
        return "alt", main
    end
    return nil, main
end

function Core:setMainCharacter(target)
    local guid = self.identity and self.identity.guid
    if not guid or not self:localProfile(guid) or (target and not self:localProfile(target)) then
        return false
    end
    local role, currentMain = self:characterLink(guid)
    local links = self.guild.characterLinks
    if not target then
        if role == "main" then
            if type(links.alts) == "table" and next(links.alts) then
                return false
            end
            self.guild.characterLinks = nil
        elseif type(links) == "table" and type(links.alts) == "table" then
            links.alts[guid] = nil
        end
    elseif target == guid then
        if currentMain and currentMain.guid == guid then
            return true
        end
        if currentMain and role ~= "alt" then
            return false
        end
        local alts = currentMain and links.alts or {}
        if currentMain then
            alts[currentMain.guid] = true
            alts[guid] = nil
        end
        self.guild.characterLinks = { main = guid, alts = alts }
    else
        if currentMain and currentMain.guid ~= target then
            return false
        end
        if not currentMain then
            links = { main = target, alts = {} }
            self.guild.characterLinks = links
        end
        links.alts = type(links.alts) == "table" and links.alts or {}
        links.alts[guid] = true
    end
    self.guild.characterLinksAt = self.platform:serverTime() or self.guild.characterLinksAt
    return true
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
    if next(self.profileDue) then
        self:refreshProfile(now)
    end
    if self:ready() and self.sync then
        self.sync:tick(now)
        if self.profileSync and self:ready() then
            self.profileSync:tick(now)
        end
    end
end

function Core:receive(prefix, message, channel, sender)
    local profilePacket = prefix == addon.ProfileSync.prefix and channel == "WHISPER" and self.profileSync
    if
        (not profilePacket and (prefix ~= addon.prefix or (channel ~= "GUILD" and channel ~= "WHISPER")))
        or not self:transportReady()
    then
        return
    end
    local member = Platform.resolve(self.roster, sender)
    local now = self.platform:time()
    if member and member.guid ~= self.identity.guid and now then
        if profilePacket then
            profilePacket:receive(message, member.guid, now)
        else
            self.sync:receive(message, channel, member.guid, now)
        end
    end
end

function Core:checkPending(now)
    for actor, candidate in pairs(self.pending) do
        if not now or candidate.expires <= now then
            self.pending[actor] = nil
        else
            local result = Permissions.apply(
                self.guild,
                self.roster,
                self.master,
                self.deputy,
                actor,
                candidate.operation,
                self.platform:serverTime()
            )
            if result ~= "waiting" then
                self.pending[actor] = nil
            end
            if result == "applied" then
                self.master, self.deputy = Permissions.current(self.guild, self.roster)
            end
        end
    end
end

function Core:apply(actor, policy, now)
    if not self:ready() then
        return "rejected"
    end
    local result = Permissions.apply(
        self.guild,
        self.roster,
        self.master,
        self.deputy,
        actor,
        policy,
        self.platform:serverTime()
    )
    if result == "applied" then
        self.master, self.deputy = Permissions.current(self.guild, self.roster)
        if policy.kind == "M" then
            self:checkPending(now)
        end
    elseif result == "waiting" and now then
        local count = 0
        for guid, entry in pairs(self.pending) do
            if entry.expires <= now then
                self.pending[guid] = nil
            else
                count = count + 1
            end
        end
        if count < 8 and not self.pending[actor] then
            self.pending[actor] = { operation = policy, expires = now + 25 }
        end
    end
    return result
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

function Core:manage()
    if self:ready() and self.platform:matches(self.identity) then
        return Permissions.canManage(self.roster, self.master, self.identity.guid)
    end
end

function Core:visibleMembers()
    if not self:ready() or not self.platform:matches(self.identity) then
        return nil
    end
    local roster, identity = self.roster, self.identity
    local guid = identity.guid
    if Permissions.can(roster, self.master, self.deputy, guid, "guildDiagnostics") then
        return roster.namedMembers, true
    end
    local visible = {}
    local peers = self.sync and self.sync.peers
    for _, member in ipairs(roster.namedMembers) do
        local memberGuid = member.guid
        if
            memberGuid == guid
            or (peers and peers[memberGuid])
            or (self.guild.members[memberGuid] and Store.profile(self.db, identity.key, memberGuid, false))
            or (type(self.guild.remoteProfiles) == "table" and type(self.guild.remoteProfiles[memberGuid]) == "table")
            or (self.profileSync and self.roster.members[self.profileSync.sources[memberGuid]])
        then
            visible[#visible + 1] = member
        end
    end
    return visible, false
end

function Core:role()
    if self:ready() and self.platform:matches(self.identity) then
        return Permissions.roleFor(self.roster, self.master, self.identity.guid)
    end
end

function Core:masterDraft()
    if self:manage() ~= "master" then
        return nil
    end
    local mapping = Permissions.rankMapping(self.roster, self.master)
    local ranks = mapping and { unpack(mapping) } or { "-", "-", "-", "-", "-" }
    return {
        kind = "M",
        ranks = ranks,
        delegate = self.master and self.master.delegate,
        caps = self.master and self.master.caps or Permissions.defaultCaps,
        revision = (self.master and self.master.revision or 0) + 1,
    }
end

function Core:commit(draft)
    local at, now = self.platform:serverTime(), self.platform:time()
    if not draft or not at or not now or not self:manage() then
        return "policyInvalid"
    end
    draft.at = at
    local operation = Wire.packPolicy(draft)
    if not operation or self:apply(self.identity.guid, operation, now) ~= "applied" then
        return "policyInvalid"
    end
    if self.sync then
        self.sync:announce(now)
    end
    return "policySaved"
end

function Core:mapRank(role, order)
    local draft = self:masterDraft()
    if not draft or not addon.isInteger(role, 2, 6) or not addon.isInteger(order, 0, 32) or order == 1 then
        return "policyInvalid"
    end
    local rank = self.roster.ranks[order]
    if order > 0 and not rank then
        return "policyInvalid"
    end
    draft.ranks[role - 1] = rank and rank.key or "-"
    return self:commit(draft)
end

function Core:defaultRanks()
    local draft = self:masterDraft()
    if not draft or not self.roster.automaticRanks then
        return "policyInvalid"
    end
    draft.ranks = { unpack(self.roster.automaticRanks) }
    return self:commit(draft)
end

function Core:delegate(name)
    local draft = self:masterDraft()
    if not draft then
        return "policyInvalid"
    end
    local member = Platform.resolve(self.roster, name)
    if name == "-" then
        draft.delegate = nil
    elseif member and member.rankKey and member.rankKey == draft.ranks[1] then
        draft.delegate = member.guid
    else
        return "policyInvalid"
    end
    return self:commit(draft)
end

function Core:changeCapability(key, level)
    local authority = self:manage()
    if not authority or not addon.isInteger(level, 0, 5) then
        return "policyInvalid"
    end
    local draft
    if authority == "master" then
        draft = self:masterDraft()
    else
        draft = {
            kind = "V",
            parent = self.master.id,
            parentActor = self.master.actor,
            caps = self.deputy and self.deputy.caps or self.master.caps,
            revision = (self.deputy and self.deputy.revision or 0) + 1,
        }
    end
    if draft then
        for i, capability in ipairs(Permissions.capabilities) do
            if capability.key == key then
                draft.caps = draft.caps:sub(1, i - 1) .. tostring(level) .. draft.caps:sub(i + 1)
                return self:commit(draft)
            end
        end
    end
    return "policyInvalid"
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
    if self:can("guildDiagnostics") then
        lines[#lines + 1] = L.reportGuild:format(
            self.roster.size,
            self.master and self.master.revision or 0,
            self.deputy and self.deputy.revision or 0
        )
    end
    return lines
end
