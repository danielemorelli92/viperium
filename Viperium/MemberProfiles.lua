local _, addon = ...
local Store, Profile = addon.Store, addon.Profile
local Reader = addon.ProfileReader
local MemberProfiles = {}
MemberProfiles.__index = MemberProfiles
addon.MemberProfiles = MemberProfiles
local equipmentNoticeInterval = 5 * 60

local profileReaders = {
    professions = Reader.professions,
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

function MemberProfiles:markProfileDirty(category, resetEligibility)
    if resetEligibility then
        self.core.upgrades:invalidateEligibility()
    end
    if not self.started then
        return
    end
    if category == "talents" or category == "combat" then
        self.buildTransition = self.buildTransition or self.buildSnapshot ~= nil
        self.buildSnapshot, self.buildStatus, self.otherBuild = nil, "pending", nil
        if not resetEligibility then
            self.core.upgrades:dirty(true)
        end
        self.core.activities:invalidate()
        category = "combat"
    end
    local now = self.platform:time()
    if now then
        if category == "equipment" then
            self.equipmentSlots = nil
        end
        self.due[category] = self.due[category] or now + 0.5
    end
end

-- What a skill line change can alter for comparisons: which weapon skills
-- are trained, the armor proficiencies and the profession specializations.
-- Skill-ups (weapon, defense, gathering ranks) change none of them.
local function learnedSkills(combat)
    if type(combat) ~= "table" then
        return nil
    end
    local parts = {}
    for _, id in ipairs(Profile.weaponSkillIDs) do
        local row = type(combat.skills) == "table" and combat.skills[id]
        if type(row) == "table" and type(row.rank) == "number" and row.rank > 0 then
            parts[#parts + 1] = "w" .. id
        end
    end
    for _, spell in pairs(Profile.armorProficiencies) do
        if type(combat.armor) == "table" and combat.armor[spell] then
            parts[#parts + 1] = "a" .. spell
        end
    end
    for id in pairs(type(combat.professionSpecs) == "table" and combat.professionSpecs or {}) do
        parts[#parts + 1] = "p" .. tostring(id)
    end
    table.sort(parts)
    return table.concat(parts, ",")
end

-- SKILL_LINES_CHANGED: true when the trained skills differ from the ones the
-- saved profile holds (a new weapon skill, an armor proficiency), so the
-- comparisons must be made again. A plain skill-up only refreshes the saved
-- ranks later, without retiring the build or the item reads.
function MemberProfiles:skillLinesChanged()
    if not self.started or not self.core.identity then
        return true
    end
    local profile = self:localProfile(self.core.identity.guid)
    local saved = learnedSkills(profile and profile.combat)
    local current = learnedSkills(Reader.combat(self.platform, self.platform:serverTime() or 0, nil))
    if not saved or not current or saved ~= current then
        return true
    end
    local now = self.platform:time()
    if now then
        self.due.skills = self.due.skills or now + 5
    end
    return false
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
    local wasPending = self.equipmentComparisonPending
    self.equipmentComparisonPending = true
    local indices = self.platform.equipmentIndices
    local name = addon.isInteger(slot, 1, 64) and indices and indices[slot]
    local handsChanged = (not name or name == "MainHandSlot" or name == "SecondaryHandSlot")
        and not self.temporaryEquipmentPending
    if handsChanged then
        self.temporaryEquipmentPending = true
    end
    -- Coalesce repeated events, but retire old results before the queued read.
    if not wasPending or handsChanged then
        self.core.upgrades:dirty(true)
    end
    if not name then
        self.equipmentSlots = nil
    elseif (not queued and not wasPending) or self.equipmentSlots then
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

-- The comparisons wait for a complete reading of what changed, and no event may
-- follow one that failed: it is tried again, less and less often, for six minutes.
function MemberProfiles:retryEquipment(now)
    if self.platform:inCombat() then
        self.retryEquipmentAfterCombat = true
    elseif self.equipmentRetries < 10 then
        self.equipmentRetries = self.equipmentRetries + 1
        self.equipmentRetryAt = now + math.min(2 ^ self.equipmentRetries, 60)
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

-- Whether a reading found recipes that the saved profile did not have.
local function learnedMore(former, group)
    local known = type(former) == "table" and type(former.values) == "table" and former.values or {}
    for id in pairs(group.values) do
        if not known[id] then
            return true
        end
    end
    return false
end

-- What follows a reading of the open profession.
function MemberProfiles:recipesRead(profile, data, at)
    local core = self.core
    local former, longer = type(profile.recipes) == "table" and profile.recipes or {}, false
    profile.recipes = data
    for profession, group in pairs(data) do
        if former[profession] ~= group and learnedMore(former[profession], group) then
            longer = true
            core.crafting:renewRegistration(profession)
        end
    end
    if longer then
        self:announceChange()
    end
    addon.UpgradeRecipeNotice.observeRecipes(self, profile, at)
    -- Ricette mancanti: in place, from the saved set.
    if core.recipes then
        core.recipes:learnedChanged()
    end
    core.crafting:invalidateCatalogue()
    core.guidamiInputsChanged = true
    core.upgrades:dirty(false)
end

-- The open profession, read over a few frames: hundreds of recipes, and the
-- client asks for a new reading at every craft.
function MemberProfiles:readRecipes(at)
    local core = self.core
    local owner, guild = core.character, core.identity.key
    local function saved(create)
        return Store.profile(core.db, guild, owner, create)
    end
    local before = saved(false)
    before = before and before.recipes
    core.slices:run("recipes", function()
        return addon.RecipeReader.scan(self.platform, at, before, function(skill, rows)
            if core.character == owner then
                core.activities:observeProfession(skill, rows)
            end
        end)
    end, function(data)
        if not data or not core:ready() or core.character ~= owner or core.identity.key ~= guild then
            return
        end
        local profile = saved(true)
        if profile.recipes ~= before then
            -- Changed meanwhile, by a profession that was replaced.
            self:markProfileDirty("recipes")
            return
        end
        self:recipesRead(profile, data, at)
    end)
end

function MemberProfiles:refreshProfile(now)
    if self.equipmentRetryAt and now >= self.equipmentRetryAt then
        self.equipmentRetryAt = nil
        self:equipmentChanged()
    end
    if not next(self.due) or not self.core:ready() then
        return
    end
    -- New keys are not added to self.due while it is traversed.
    local retrain = false
    for category, due in pairs(self.due) do
        if now >= due then
            self.due[category] = nil
            local at = self.platform:serverTime()
            if at and self.platform:matches(self.core.identity) then
                local profile =
                    Store.profile(self.core.db, self.core.identity.key, self.core.identity.guid, false)
                local data, changed, equipmentComplete
                if category == "equipment" then
                    data, equipmentComplete = Reader.equipment(self.platform, at, self.equipmentSlots)
                    if equipmentComplete or not self.equipmentComparisonPending then
                        self.equipmentSlots = nil
                    end
                    if equipmentComplete then
                        self.equipmentRetries, self.equipmentRetryAt = 0, nil
                    elseif self.equipmentChangedByPlayer then
                        self:retryEquipment(now)
                    end
                elseif category == "talents" or category == "combat" then
                    local paired = category == "combat" and "talents" or "combat"
                    if self.due[paired] then
                        self.due[paired] = nil
                    end
                    local talents, combat, status =
                        Reader.build(self.platform, at, profile and profile.combat)
                    if talents or combat then
                        profile = profile
                            or Store.profile(
                                self.core.db,
                                self.core.identity.key,
                                self.core.identity.guid,
                                true
                            )
                        if talents then
                            profile.talents = talents
                        end
                        if combat then
                            profile.combat = combat
                        end
                    end
                    self.buildStatus = status
                    self.buildSnapshot = status == "committed" and { talents = talents, combat = combat }
                        or nil
                    self.otherBuild, self.otherBuildStatus = nil, nil
                    if self.buildSnapshot then
                        self.buildTransition = nil
                        self.otherBuild, self.otherBuildStatus = Reader.otherBuild(self.platform, at, combat)
                    end
                    self.core.upgrades:dirty(true)
                    self.core.activities:invalidate()
                elseif category == "skills" then
                    -- Ranks only: the trained skills were checked unchanged, so
                    -- the build and every comparison stay as they are.
                    local combat = profile and Reader.combat(self.platform, at, profile.combat)
                    if combat and learnedSkills(combat) == learnedSkills(profile.combat) then
                        profile.combat = combat
                        if self.buildSnapshot and self.buildSnapshot.combat then
                            self.buildSnapshot.combat = combat
                        end
                    elseif combat then
                        retrain = true
                    end
                elseif category == "recipes" and self.core.slices then
                    self:readRecipes(at)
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
                            local retired = Profile.retireReplacedProfessions(profile, data)
                            local activity = self.core.activities
                            local captures = type(activity.professionCaptures) == "function"
                                    and activity:professionCaptures()
                                or (
                                    activity.professionOwner == self.core.character
                                    and activity.professionRecipes
                                )
                            if captures then
                                local former = profile.professions
                                local dropped = {}
                                for id in pairs(captures) do
                                    -- The reader retains old removal markers for transport; an unchanged
                                    -- marker is not a new local removal, even in the same second.
                                    local newlyRemoved = data.removed
                                        and data.removed[id]
                                        and not (former and former.removed and former.removed[id])
                                    if (retired and retired[id]) or newlyRemoved then
                                        dropped[#dropped + 1] = id
                                    end
                                end
                                for _, id in ipairs(dropped) do
                                    if type(activity.forgetProfessionCaptures) == "function" then
                                        activity:forgetProfessionCaptures(id)
                                    else
                                        captures[id] = nil
                                        activity:invalidate()
                                    end
                                end
                            end
                        end
                        if category == "recipes" then
                            self:recipesRead(profile, data, at)
                        else
                            profile[category] = data
                        end
                        if category == "professions" then
                            self.core.crafting:invalidateCatalogue()
                            self.core.guidamiInputsChanged = true
                        end
                    end
                    if category ~= "recipes" and (category ~= "equipment" or changed) then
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
                    -- A complete read can confirm no change. Consumers that saw
                    -- the transition still need to rebuild, without adding a timer.
                    local completedTransition = self.equipmentComparisonPending and equipmentComplete
                    if completedTransition then
                        self.equipmentComparisonPending = nil
                    end
                    if (self.temporaryEquipmentPending or completedTransition) and not changed then
                        self.core.upgrades:dirty(true)
                        self.core.activities:invalidate()
                    end
                    self.temporaryEquipmentPending = nil
                    self.equipmentChangedByPlayer = nil
                end
            end
        end
    end
    if retrain then
        self:markProfileDirty("combat", true)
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

--- Declares the roles the character plays, as a mask; 0 leaves the choice to
--- the active build. Gruppi offers them too, until others are chosen there.
function MemberProfiles:setPreferredRoles(mask)
    local at = self.platform:serverTime()
    if
        not at
        or not self.core:ready()
        or not self.platform:matches(self.core.identity)
        or not addon.isInteger(mask, 0, 7)
    then
        return false
    end
    local profile = Store.profile(self.core.db, self.core.identity.key, self.core.identity.guid, true)
    local data = type(profile.combat) == "table" and profile.combat or {}
    local roles = Profile.rolesOf(mask)
    data.preferred, data.observedAt = roles[1], at
    data.preferredRoles = #roles > 1 and mask or nil
    profile.combat = data
    self.core.groups:forgetRoles()
    self.core.upgrades:dirty(true)
    self.core.activities:invalidate()
    self:announceChange()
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
