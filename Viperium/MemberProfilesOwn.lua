local _, addon = ...
-- What the addon reads of the player's own character: when each part is due, the
-- reading, and what has to be worked out again after it.
local Store, Profile = addon.Store, addon.Profile
local Reader = addon.ProfileReader
local MemberProfiles = addon.MemberProfiles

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
    local function read()
        return addon.RecipeReader.scan(self.platform, at, before, function(skill, rows)
            if core.character == owner then
                core.activities:observeProfession(skill, rows)
            end
        end)
    end
    local function keep(data)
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
    end
    if core.slices then
        core.slices:run("recipes", read, keep)
    else
        keep(read())
    end
end

-- The saved profile of the player's own character.
local function ownProfile(core, create)
    return Store.profile(core.db, core.identity.key, core.identity.guid, create)
end

-- What was read in the window of a profession that is gone says nothing any more.
local function forgetCaptures(activities, former, data, retired)
    local gone = {}
    for id in pairs(activities:professionCaptures() or {}) do
        -- The reader retains old removal markers for transport; an unchanged
        -- marker is not a new local removal, even in the same second.
        local removed = data.removed
            and data.removed[id]
            and not (former and former.removed and former.removed[id])
        if removed or (retired and retired[id]) then
            gone[#gone + 1] = id
        end
    end
    for _, id in ipairs(gone) do
        activities:forgetProfessionCaptures(id)
    end
end

-- One reading for each part of the player's own profile: it saves what it finds
-- and retires what was worked out with the old one. Each is called with the
-- saved profile (nil when there is none), the server time and the clock.
local readings = {}

function readings.equipment(self, profile, at, now)
    local core = self.core
    local data, complete = Reader.equipment(self.platform, at, self.equipmentSlots)
    if complete or not self.equipmentComparisonPending then
        self.equipmentSlots = nil
    end
    if complete then
        self.equipmentRetries, self.equipmentRetryAt = 0, nil
    elseif self.equipmentChangedByPlayer then
        self:retryEquipment(now)
    end
    local changed = data and Profile.observeEquipment(profile or ownProfile(core, true), data, at)
    if changed and self.equipmentChangedByPlayer then
        self.equipmentAnnouncementAt = now + 2
    end
    -- A complete read can confirm no change. Consumers that saw the transition
    -- still need to rebuild, without adding a timer.
    local settled = complete and self.equipmentComparisonPending
    if settled then
        self.equipmentComparisonPending = nil
    end
    if changed or settled or self.temporaryEquipmentPending then
        core.upgrades:dirty(true)
        core.activities:invalidate()
    end
    self.temporaryEquipmentPending, self.equipmentChangedByPlayer = nil, nil
end

-- The build in play: talents and role, and the build of the second group.
function readings.combat(self, profile, at)
    local core = self.core
    local talents, combat, status = Reader.build(self.platform, at, profile and profile.combat)
    if talents or combat then
        profile = profile or ownProfile(core, true)
        profile.talents = talents or profile.talents
        profile.combat = combat or profile.combat
    end
    self.buildStatus = status
    self.buildSnapshot = status == "committed" and { talents = talents, combat = combat } or nil
    self.otherBuild, self.otherBuildStatus = nil, nil
    if self.buildSnapshot then
        self.buildTransition = nil
        self.otherBuild, self.otherBuildStatus = Reader.otherBuild(self.platform, at, combat)
    end
    core.upgrades:dirty(true)
    core.activities:invalidate()
end

-- Ranks only: the trained skills were checked unchanged, so the build and every
-- comparison stay as they are. True when they did change: the build is due.
function readings.skills(self, profile, at)
    local combat = profile and Reader.combat(self.platform, at, profile.combat)
    if not combat then
        return false
    elseif learnedSkills(combat) ~= learnedSkills(profile.combat) then
        return true
    end
    profile.combat = combat
    if self.buildSnapshot and self.buildSnapshot.combat then
        self.buildSnapshot.combat = combat
    end
    return false
end

function readings.professions(self, profile, at)
    local core = self.core
    local data = Reader.professions(self.platform, at, profile and profile.professions)
    if not data then
        return
    end
    profile = profile or ownProfile(core, true)
    local former = profile.professions
    forgetCaptures(core.activities, former, data, Profile.retireReplacedProfessions(profile, data))
    profile.professions = data
    if not Profile.sameProfessions(former, data) then
        core.crafting:invalidateCatalogue()
        core.guidamiInputsChanged = true
        core.upgrades:dirty(false)
        core.activities:invalidate()
    end
    addon.SpecializationNotice.check(core)
end

function readings.recipes(self, _, at)
    self:readRecipes(at)
end

local readingOrder = { "equipment", "professions", "combat", "skills", "recipes" }

--- Reads the parts of the player's own profile that are due.
function MemberProfiles:refreshProfile(now)
    if self.equipmentRetryAt and now >= self.equipmentRetryAt then
        self.equipmentRetryAt = nil
        self:equipmentChanged()
    end
    local core = self.core
    if not next(self.due) or not core:ready() then
        return
    end
    local retrained = false
    for _, part in ipairs(readingOrder) do
        local due = self.due[part]
        if due and now >= due then
            self.due[part] = nil
            local at = self.platform:serverTime()
            if at and self.platform:matches(core.identity) then
                retrained = readings[part](self, ownProfile(core, false), at, now) or retrained
            end
        end
    end
    if retrained then
        self:markProfileDirty("combat", true)
    end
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
