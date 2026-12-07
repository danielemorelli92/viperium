local _, addon = ...
local Store, Profile = addon.Store, addon.Profile
local Reader = addon.ProfileReader
local MemberProfiles = {}
MemberProfiles.__index = MemberProfiles
addon.MemberProfiles = MemberProfiles
local equipmentNoticeInterval = 5 * 60

local profileReaders = {
    professions = Reader.professions,
    talents = Reader.talents,
    combat = Reader.combat,
}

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
    self.announcementAt, self.nextAnnouncement = nil, 0
    self.equipmentAnnouncementAt, self.nextEquipmentAnnouncement = nil, 0
    self.equipmentSlots, self.equipmentChangedByPlayer, self.retryEquipmentAfterCombat = nil, nil, nil
    self.learnedForUpgrade, self.recipeNotices, self.nextRecipeNoticeAt = {}, {}, nil
end

function MemberProfiles:start(now)
    if not self.started then
        self.started = true
        self.due = { equipment = now, professions = now, talents = now, combat = now }
        if self.recipePaneOpen then
            self.due.recipes = now
        end
    end
end

function MemberProfiles:startTransport()
    if not self.transport and self.platform:register(addon.ProfileSync.prefix) then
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

function MemberProfiles:tick(now, canSend)
    if canSend and self.transport and now >= self.nextAnnouncement then
        local ordinary = self.announcementAt and now >= self.announcementAt
        local equipment = self.equipmentAnnouncementAt
            and now >= self.equipmentAnnouncementAt
            and now >= self.nextEquipmentAnnouncement
            and not self.platform:inCombat()
        if ordinary or equipment then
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
    end
    if canSend and self.transport and addon.UpgradeRecipeNotice.send(self, now) then
        return true
    end
    return self.transport and self.transport:tick(now, canSend)
end

function MemberProfiles:announceChange()
    local now = self.started and self.platform:time()
    if now and not self.announcementAt then
        self.announcementAt = now + 2
    end
end

function MemberProfiles:invalidateRemote(guid)
    local now = self.platform:time()
    if now and Store.remoteProfile(self.core.guild, guid, false) then
        self.stale[guid] = now
        if self.core.crafting:isArtisan(guid) then
            self.core.crafting:invalidateCatalogue()
        end
        self.core.upgrades:dirty()
    end
end

-- The caller has already verified the roster for this pass through the directory.
function MemberProfiles:isKnown(guid)
    local core = self.core
    return (core.guild.members[guid] and Store.profile(core.db, core.identity.key, guid, false))
        or Store.remoteProfile(core.guild, guid, false)
        or core.roster.members[self.sources[guid]]
end

function MemberProfiles:markProfileDirty(category)
    local now = self.platform:time()
    if self.started and now then
        if category == "equipment" then
            self.equipmentSlots = nil
        end
        self.due[category] = self.due[category] or now + 0.5
    end
end

function MemberProfiles:equipmentChanged(slot)
    if not self.started then
        return
    end
    local queued = self.due.equipment
    if not queued then
        local now = self.platform:time()
        if not now then
            return
        end
        self.due.equipment = now + 0.5
    end
    if not addon.isInteger(slot, 1, 64) then
        self.equipmentSlots = nil
    elseif not queued or self.equipmentSlots then
        self.equipmentSlots = self.equipmentSlots or {}
        self.equipmentSlots[slot] = true
    end
    self.equipmentChangedByPlayer = true
end

function MemberProfiles:equipmentCombatEnded()
    if self.retryEquipmentAfterCombat then
        self.retryEquipmentAfterCombat = nil
        self:equipmentChanged()
    end
end

function MemberProfiles:recipeDataChanged()
    self:markProfileDirty("professions")
    if self.recipePaneOpen then
        self:markProfileDirty("recipes")
    end
end

function MemberProfiles:setRecipePane(open)
    self.recipePaneOpen = open
    if open then
        self:markProfileDirty("recipes")
    else
        self.due.recipes = nil
    end
end

function MemberProfiles:itemInfoUpdated(id)
    if not addon.isInteger(id, 1, 4294967295) or not self.core.identity then
        return
    end
    local profile = self:localProfile(self.core.identity.guid)
    local equipment = profile and profile.equipment
    if type(equipment) == "table" then
        for _, slot in ipairs(Profile.slots) do
            local item = equipment[slot]
            if type(item) == "table" and item.id == id and item.pendingLink then
                self:equipmentChanged()
                return
            end
        end
    end
end

function MemberProfiles:refreshProfile(now)
    if not next(self.due) or not self.core:ready() then
        return
    end
    for category, due in pairs(self.due) do
        if now >= due then
            self.due[category] = nil
            local at = self.platform:serverTime()
            if at and self.platform:matches(self.core.identity) then
                local profile =
                    Store.profile(self.core.db, self.core.identity.key, self.core.identity.guid, false)
                local data, changed
                if category == "equipment" then
                    local complete
                    data, complete = Reader.equipment(self.platform, at, self.equipmentSlots)
                    self.equipmentSlots = nil
                    if self.equipmentChangedByPlayer and not complete and self.platform:inCombat() then
                        self.retryEquipmentAfterCombat = true
                    end
                elseif category == "recipes" then
                    data = addon.RecipeReader.scan(
                        self.platform,
                        at,
                        profile and profile.recipes,
                        function(skill, rows)
                            self.core.activities:observeProfession(skill, rows)
                        end
                    )
                else
                    data = profileReaders[category](self.platform, at, profile and profile[category])
                end
                if data then
                    profile = profile
                        or Store.profile(self.core.db, self.core.identity.key, self.core.identity.guid, true)
                    if category == "equipment" then
                        changed = Profile.observeEquipment(profile, data, at)
                        if changed and self.equipmentChangedByPlayer then
                            self.equipmentAnnouncementAt = now + 2
                        end
                    else
                        if category == "professions" then
                            Profile.retireReplacedProfessions(profile, data)
                        end
                        profile[category] = data
                        if category == "recipes" then
                            addon.UpgradeRecipeNotice.observeRecipes(self, profile, at)
                        end
                        if category == "recipes" or category == "professions" then
                            self.core.crafting:invalidateCatalogue()
                        end
                    end
                    if category ~= "equipment" or changed then
                        local loadout = category == "equipment"
                            or category == "combat"
                            or category == "talents"
                        self.core.upgrades:dirty(loadout)
                        if loadout then
                            self.core.activities:invalidate()
                        end
                    end
                end
                if category == "equipment" then
                    self.equipmentChangedByPlayer = nil
                end
            end
        end
    end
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

function MemberProfiles:requestMemberProfile(guid, background)
    local core = self.core
    local now = self.platform:time()
    if not now or not self.transport or not core:transportReady() or localProfile(core, guid) then
        return
    end
    if background and self.transport.pending then
        return
    end
    local member = core.roster.members[guid]
    if not member or not member.target or guid == core.identity.guid then
        return
    end
    local candidates = {}
    if member.presence ~= "memberStatusOffline" then
        candidates[#candidates + 1] = guid
    end
    local source = self.sources[guid]
    if source and core.roster.members[source] and source ~= guid then
        candidates[#candidates + 1] = source
    end
    for _, candidate in ipairs(core.roster.namedMembers) do
        local other = candidate.guid
        if
            other ~= guid
            and other ~= source
            and core.sync.peers[other]
            and candidate.presence ~= "memberStatusOffline"
        then
            candidates[#candidates + 1] = other
            if #candidates >= 4 then
                break
            end
        end
    end
    self.transport:request(guid, now, candidates)
end

function MemberProfiles:outgoingProfile(owner, offset)
    local core = self.core
    if not core:verified() then
        return nil
    end
    -- Received profiles are deliberately excluded from both the payload and its directory.
    local profile = localProfile(core, owner)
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

function MemberProfiles:setPreferredRole(role)
    local at = self.platform:serverTime()
    if
        not at
        or not self.core:ready()
        or not self.platform:matches(self.core.identity)
        or (role and not Profile.combatRoles[role])
    then
        return false
    end
    local profile = Store.profile(self.core.db, self.core.identity.key, self.core.identity.guid, true)
    local data = type(profile.combat) == "table" and profile.combat or {}
    data.preferred, data.observedAt = role or nil, at
    profile.combat = data
    self.core.upgrades:dirty(true)
    self.core.activities:invalidate()
    return true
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
    Profile.merge(Store.remoteProfile(core.guild, guid, true), incoming, guid == sender, at)
    if incoming.recipes or incoming.professions then
        core.crafting:invalidateCatalogue()
    end
    if complete and addon.DebugLog then
        addon.DebugLog.event("profile_received")
    end
    if guid == sender and complete and started and (not self.stale[guid] or started >= self.stale[guid]) then
        self.stale[guid] = nil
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
    return true
end
