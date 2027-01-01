local _, addon = ...
-- The profiles of the members: those saved here, the ones asked for and received,
-- the news of a change, and the links between the characters of one account.
local Store, Profile = addon.Store, addon.Profile
local MemberProfiles = {}
MemberProfiles.__index = MemberProfiles
addon.MemberProfiles = MemberProfiles
local equipmentNoticeInterval = 5 * 60

function MemberProfiles.new(core)
    local self = setmetatable({ core = core, platform = core.platform }, MemberProfiles)
    self:reset()
    return self
end

function MemberProfiles:reset()
    self.due = {}
    self.started = nil
    self.transport = nil
    self.sources = {}
    self.stale = {}
    self.buildSnapshot, self.buildTransition = nil, nil
    self.buildStatus = "unavailable"
    self.announcementAt, self.nextAnnouncement = nil, 0
    self.equipmentAnnouncementAt, self.nextEquipmentAnnouncement = nil, 0
    self.equipmentSlots, self.equipmentChangedByPlayer, self.retryEquipmentAfterCombat = nil, nil, nil
    self.equipmentRetries, self.equipmentRetryAt = 0, nil
    self.temporaryEquipmentPending, self.equipmentComparisonPending = nil, nil
    self.learnedForUpgrade, self.recipeNotices, self.nextRecipeNoticeAt = {}, {}, nil
end

function MemberProfiles:start(now)
    if not self.started then
        self.started = true
        self.due = { equipment = now, professions = now, combat = now }
        if self.recipePaneOpen then
            self.due.recipes = now
        end
        -- What was out of date at the end of the last session still is.
        local saved = self.core.guild.remoteProfiles
        for guid, profile in pairs(type(saved) == "table" and saved or {}) do
            if type(profile) == "table" and profile.outdated then
                self.stale[guid] = now
            end
        end
    end
end

-- Members who left while this character was away raise no event: their profile
-- goes once the roster has not shown them for a week.
local function forgetDeparted(core)
    local at = core.platform:serverTime()
    local profiles = core.guild.remoteProfiles
    for guid, profile in pairs(at and type(profiles) == "table" and profiles or {}) do
        if core.roster.members[guid] then
            profile.missingAt = nil
        else
            profile.missingAt = addon.isInteger(profile.missingAt, 1, at) and profile.missingAt or at
            if at - profile.missingAt > 7 * 86400 then
                profiles[guid] = nil
            end
        end
    end
end

function MemberProfiles:startTransport()
    if not self.transport and self.platform:register(addon.ProfileSync.prefix) then
        forgetDeparted(self.core)
        local core, platform = self.core, self.platform
        self.transport = addon.ProfileSync.new({
            nonce = function(owner, attempt)
                return platform:nonce(owner .. ":" .. tostring(attempt))
            end,
            send = function(message, recipient)
                return core:sendAddon(message, recipient, addon.ProfileSync.prefix)
            end,
            serverTime = function()
                return platform:serverTime()
            end,
            readLocal = function(owner, offset)
                return self:outgoingProfile(owner, offset)
            end,
            accept = function(owner, profile, sender, at, complete, started)
                self:receiveProfile(owner, profile, sender, at, complete, started)
            end,
        })
    end
end

-- Tells the guild that this profile changed. True when a turn to send was used.
function MemberProfiles:announce(now)
    if now < self.nextAnnouncement then
        return false
    end
    local ordinary = self.announcementAt and now >= self.announcementAt
    local equipment = self.equipmentAnnouncementAt
        and now >= self.equipmentAnnouncementAt
        and now >= self.nextEquipmentAnnouncement
        and not self.platform:inCombat()
    if not ordinary and not equipment then
        return false
    end
    local result = self.core:sendAddon("I", nil, addon.ProfileSync.prefix)
    if result == "sent" then
        if ordinary then
            self.announcementAt = nil
        end
        if self.equipmentAnnouncementAt then
            self.equipmentAnnouncementAt = nil
            self.nextEquipmentAnnouncement = now + equipmentNoticeInterval
            if equipment and addon.DebugLog then
                addon.DebugLog.event("equipment_profile_announced")
            end
        end
    end
    self.nextAnnouncement = now + 15
    return true
end

function MemberProfiles:tick(now, canSend)
    if canSend and self.transport then
        if self:announce(now) then
            return true
        end
        -- After that notice, which dates the profile: who reads it at once finds
        -- the new recipe and does not read it twice.
        if not self.announcementAt and addon.UpgradeRecipeNotice.send(self, now) then
            return true
        end
    end
    return self.transport and self.transport:tick(now, canSend)
end

function MemberProfiles:announceChange()
    local now = self.started and self.platform:time()
    if now and not self.announcementAt then
        self.announcementAt = now + 2
    end
end

--- Sends what the addon itself added to the player's combat record: the newer
--- date is what makes the others take it.
function MemberProfiles:publishCombat(combat, at)
    combat.observedAt = math.max(at, combat.observedAt + 1)
    self:announceChange()
end

--- What is saved of a member is no longer what they have. `changedAt`, in server
--- time, dates news that can arrive late: a reading made after it is good.
function MemberProfiles:invalidateRemote(guid, changedAt)
    local now, at = self.platform:time(), self.platform:serverTime()
    local saved = now and Store.remoteProfile(self.core.guild, guid, false)
    if not saved then
        return
    end
    if changedAt and at then
        if changedAt < (saved.readAt or saved.syncedAt or 0) then
            return
        end
        -- One second less: the server time has no fractions.
        now = now - math.max(0, at - changedAt - 1)
    end
    self.stale[guid] = math.max(self.stale[guid] or now, now)
    saved.outdated = true
    if self.core.crafting:isArtisan(guid) then
        self.core.crafting:invalidateCatalogue()
    end
    self.core.upgrades:dirty()
end

-- The caller has already verified the roster for this pass through the directory.
function MemberProfiles:isKnown(guid)
    local core = self.core
    return (core.guild.members[guid] and Store.profile(core.db, core.identity.key, guid, false))
        or Store.remoteProfile(core.guild, guid, false)
        or core.roster.members[self.sources[guid]]
end

local function localProfile(core, guid)
    local member = core.roster.members[guid]
    if core.guild.members[guid] and member and member.nameKey then
        return Store.profile(core.db, core.identity.key, guid, false)
    end
end

function MemberProfiles:localProfile(guid)
    if self.core:verified() then
        return localProfile(self.core, guid)
    end
end

function MemberProfiles:memberProfile(guid)
    local core = self.core
    if not core:verified() or not core.roster.members[guid] then
        return nil
    end
    return localProfile(core, guid) or Store.remoteProfile(core.guild, guid, false)
end

-- Remote combat and talent records carry separate timestamps and merge independently,
-- so nothing proves they share a capture.
-- Keep the historical profile intact; only the scoring view is conservative.
function MemberProfiles:scoringProfile(guid, profile)
    local own = guid == self.core.character
    local snapshot = own and self.buildSnapshot
    if snapshot and snapshot.talents == profile.talents and snapshot.combat == profile.combat then
        return { combat = snapshot.combat, talents = snapshot.talents, buildStatus = "committed" }
    end
    local combat = profile.combat or {}
    local status = own and (self.buildStatus == "committed" and "changed" or self.buildStatus)
        or "unverified-remote"
    return {
        combat = {
            skills = combat.skills,
            armor = combat.armor,
            preferred = Profile.playedRole(combat),
            preferredRoles = combat.preferredRoles,
        },
        buildStatus = status,
    }
end

-- Who can be asked for a member's profile: the member in the game, or the
-- character of the same account that is there now. When nobody is known, a few
-- others are asked whether they play that character too.
local function whoKnows(self, member)
    local core, guid = self.core, member.guid
    if member.presence == "memberStatusOnline" then
        return { guid }
    end
    local source = core.roster.members[self.sources[guid]]
    if member.presence == "memberStatusOffline" and source and source.presence ~= "memberStatusOffline" then
        return { source.guid }
    end
    local candidates = {}
    if member.presence ~= "memberStatusOffline" then
        candidates[1] = guid
    end
    for _, other in ipairs(core.roster.namedMembers) do
        if
            other.guid ~= guid
            and core.sync.peers[other.guid]
            and other.presence ~= "memberStatusOffline"
            and #candidates < 4
        then
            candidates[#candidates + 1] = other.guid
        end
    end
    return candidates, candidates[1] ~= guid
end

function MemberProfiles:requestMemberProfile(guid, background)
    local core = self.core
    local now = self.platform:time()
    if not now or not self.transport or not core:transportReady() or localProfile(core, guid) then
        return
    end
    local member = core.roster.members[guid]
    if
        not member
        or not member.target
        or guid == core.identity.guid
        -- No client was heard that could answer.
        or (background and not core.sync.peers[guid])
    then
        return
    end
    local candidates, guess = whoKnows(self, member)
    self.transport:request(guid, now, candidates, guess and "guess" or background and "background" or "page")
end

-- Who was away or in a fight does not hear that a profile changed: for the pages that
-- count the whole guild it is read again after this long.
local AGE = 12 * 3600

--- Whether the profile of a member has to be read: never received, changed since, or old.
function MemberProfiles:isOld(guid)
    local profile, at = self:memberProfile(guid), self.platform:serverTime()
    return not profile
        or self.stale[guid] ~= nil
        or not localProfile(self.core, guid) and at ~= nil and at - (profile.readAt or 0) > AGE
end

--- Asks in the background, one member at a time, for the profiles that have to be read:
--- first those never received, then those read longest ago.
function MemberProfiles:requestOld(guids)
    local sync, rows = self.core.sync, {}
    for _, guid in ipairs(guids) do
        if guid ~= self.core.character and sync and sync.peers[guid] and self:isOld(guid) then
            local profile = self:memberProfile(guid)
            rows[#rows + 1] = { guid = guid, at = profile and (profile.readAt or 0) or -1 }
        end
    end
    table.sort(rows, function(a, b)
        return a.at < b.at or a.at == b.at and a.guid < b.guid
    end)
    for _, row in ipairs(rows) do
        self:requestMemberProfile(row.guid, true)
    end
end

function MemberProfiles:outgoingProfile(owner, offset)
    local core = self.core
    if not core:verified() then
        return nil
    end
    -- Received profiles are deliberately excluded from both the payload and its directory.
    local profile = localProfile(core, owner)
    if
        profile
        and owner == core.character
        and self:scoringProfile(owner, profile).buildStatus ~= "committed"
    then
        local view = {}
        for key, value in pairs(profile) do
            view[key] = value
        end
        view.talents = nil
        profile = view
    end
    if offset ~= 0 then
        return profile
    end
    local owners = {}
    if owner == core.identity.guid then
        for _, member in ipairs(core.roster.namedMembers) do
            if member.guid ~= owner and localProfile(core, member.guid) then
                owners[#owners + 1] = member.guid
                if #owners == 16 then
                    break
                end
            end
        end
    end
    local link
    if profile and core.guild.characterLinksAt then
        local role, main = self:characterLink(owner)
        link = { observedAt = core.guild.characterLinksAt, main = role and main.guid or nil }
    end
    return profile, owners, link
end

function MemberProfiles:receiveProfile(guid, incoming, sender, at, complete, started)
    local core = self.core
    if not core:transportReady() or not core.roster.members[guid] or not core.roster.members[sender] then
        return
    end
    if guid == sender then
        for _, owner in ipairs(incoming.owners or {}) do
            if owner ~= core.identity.guid and core.roster.members[owner] then
                self.sources[owner] = sender
            end
        end
    end
    incoming.owners = nil
    if not next(incoming) or guid == core.identity.guid or localProfile(core, guid) then
        return
    end
    if incoming.link and incoming.link.main and not core.roster.members[incoming.link.main] then
        incoming.link = nil
    end
    local saved = Store.remoteProfile(core.guild, guid, true)
    Profile.merge(saved, incoming, guid == sender, at)
    if incoming.recipes or incoming.professions then
        core.crafting:invalidateCatalogue()
    end
    if complete and addon.DebugLog then
        addon.DebugLog.event("profile_received")
    end
    if guid == sender and complete and started then
        saved.readAt = at - math.ceil(self.platform:time() - started)
        if not self.stale[guid] or started >= self.stale[guid] then
            self.stale[guid], saved.outdated = nil, nil
        end
    end
    core.upgrades:dirty()
end

function MemberProfiles:forgetRosterMember(memberID)
    if not self.core:ready() or not self.platform:matches(self.core.identity) then
        return
    end
    local guid = self.core.roster.byClubMember[memberID]
    if not guid then
        return
    end
    Store.removeRemoteProfile(self.core.guild, guid)
    self.stale[guid] = nil
    for owner, provider in pairs(self.sources) do
        if owner == guid or provider == guid then
            self.sources[owner] = nil
        end
    end
end

function MemberProfiles:recordLogout()
    local at = self.platform:serverTime()
    local profile = self.core.identity and self:localProfile(self.core.identity.guid)
    if at and profile then
        profile.lastLogoutAt = at
    end
end

function MemberProfiles:characterLink(guid)
    if not self:localProfile(guid) then
        return nil
    end
    local links = self.core.guild.characterLinks
    if type(links) ~= "table" or not self:localProfile(links.main) then
        return nil
    end
    local main = self.core.roster.members[links.main]
    if guid == links.main then
        return "main", main
    elseif type(links.alts) == "table" and links.alts[guid] == true then
        return "alt", main
    end
    return nil, main
end

function MemberProfiles:setMainCharacter(target)
    local guid = self.core.identity and self.core.identity.guid
    if not guid or not self:localProfile(guid) or (target and not self:localProfile(target)) then
        return false
    end
    local role, currentMain = self:characterLink(guid)
    local links = self.core.guild.characterLinks
    if not target then
        if role == "main" then
            if type(links.alts) == "table" and next(links.alts) then
                return false
            end
            self.core.guild.characterLinks = nil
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
        self.core.guild.characterLinks = { main = guid, alts = alts }
    else
        if currentMain and currentMain.guid ~= target then
            return false
        end
        if not currentMain then
            links = { main = target, alts = {} }
            self.core.guild.characterLinks = links
        end
        links.alts = type(links.alts) == "table" and links.alts or {}
        links.alts[guid] = true
    end
    self.core.guild.characterLinksAt = self.platform:serverTime() or self.core.guild.characterLinksAt
    self:announceChange()
    return true
end
