local _, addon = ...
-- The comparisons of the addon, `core.upgrades`: which ones are still good, and
-- the measure of an item for a member. The other files of the service:
-- UpgradesItems, UpgradesLoadout, UpgradesOffers, UpgradesRecipients.
local Upgrade, Reader, Bag = addon.Upgrade, addon.UpgradeReader, addon.BagUpgrade
local Service = {}
Service.__index = Service
addon.Upgrades = Service

function Service.new(core)
    return setmetatable({
        core = core,
        items = {},
        itemAliases = {},
        requests = {},
        askedAt = {},
        unavailable = {},
        personalWaits = {},
        revision = 0,
        weightsVersion = Upgrade.version,
        olderItems = {},
        temporaryCache = {},
        crafted = {},
        craftGUIDs = {},
        craftOrder = {},
        waitingCrafts = {},
        recipientResults = {},
        recipeUpgradeQueue = {},
        recipeUpgradeSeen = {},
        recipeUpgradeOrder = {},
    }, Service)
end

function Service:currentPersonalResult(result, selection)
    if not result or result.personalOwner ~= self.core.character or result.manualSelection ~= selection then
        return false
    end
    if selection then
        local member = self.core.roster.members[self.core.character]
        if not member or selection.owner ~= self.core.character or selection.classID ~= member.classID then
            return false
        end
    end
    if result.personalRevision ~= (self.personalRevision or 0) then
        return false
    end
    if result.comparisonMetric == "capacity" then
        return result.personalBagRevision == self:wornBagRevision()
    end
    local profiles = self.core.profiles
    return not (profiles and (profiles.equipmentComparisonPending or selection and profiles.buildTransition))
end

function Service:stampPersonalResult(result, loadout)
    if result and loadout.own then
        result.personalRevision = loadout.personalRevision or (self.personalRevision or 0)
        result.personalBagRevision = self:wornBagRevision()
        result.personalOwner = loadout.personalOwner or self.core.character
        result.manualSelection = loadout.manualSelection
        if not self:currentPersonalResult(result, loadout.manualSelection) then
            result.buildTransitionPartial, result.deltaPartial, result.partial = true, true, true
        end
    end
end

function Service:dirty(loadout)
    self.revision = self.revision + 1
    if loadout then
        self.personalRevision = (self.personalRevision or 0) + 1
        self.loadoutRevision = (self.loadoutRevision or 0) + 1
        self.temporaryCache = {}
    end
end

--- Changes when a bag worn is swapped, not at every loot: what a bag is worth
--- depends on the ones worn alone.
function Service:wornBagRevision()
    local bags = self.bagRevision or 0
    if self.wornReadAt ~= bags then
        local worn = Bag.worn(self.core.platform)
        if not worn or worn ~= self.wornBags then
            self.wornRevision = (self.wornRevision or 0) + 1
        end
        self.wornBags, self.wornReadAt = worn, bags
    end
    return self.wornRevision
end

function Service:bagChanged()
    self.bagRevision = (self.bagRevision or 0) + 1
    -- A bag signal may accompany a temporary enchant application (an oil, a
    -- sharpening stone). The cached hand observations are read again: only
    -- a changed one retires the comparisons, a plain loot keeps them.
    if next(self.temporaryCache) then
        local changed = false
        for slot, cached in pairs(self.temporaryCache) do
            local row = cached.row
            local equipped = row and { id = row.id, identity = cached.identity }
            if not equipped or Reader.temporary(self.core.platform, slot, equipped) ~= cached.state then
                changed = true
                break
            end
        end
        if changed then
            self:dirty(true)
            self.core.activities:invalidate()
        end
    else
        self.temporaryCache = {}
    end
end

--- The automatic Per me scan the login preload ran, for the page to
--- continue: the scan checks itself that character, level, gear and build
--- are still the ones it was made for, and starts again otherwise.
function Service:takePreloadScan()
    local scan = self.preloadScan
    self.preloadScan, self.preloadAdopted, self.preloadAdoptedScan = nil, true, scan
    if scan and scan.owner == self.core.character and scan.selection == nil then
        return scan
    end
end

-- Comparisons are cached only through revisions. A different weights version
-- invalidates every scan and dependent activity recommendation.
function Service:checkVersion()
    if self.weightsVersion ~= Upgrade.version then
        self.weightsVersion = Upgrade.version
        self:dirty(true)
        if self.core.activities then
            self.core.activities:invalidate()
        end
    end
end

--- Whether the client is one the talents and forms were verified on: build
--- 1.60.1.71346; later builds of the same client keep them.
function Service:knownClient()
    return addon.buildAtLeast(self.core.platform:build(), "1.60.1", 71346)
end

-- A bag is compared by capacity, which no build changes.
local function measureBag(service, item, loadout)
    if not loadout.own then
        return nil, "upgradeBagLocal"
    end
    local platform, candidate = service.core.platform, addon.copy(item)
    candidate.eligible, candidate.eligibility = Reader.player(platform, candidate, loadout.level)
    if not candidate.eligible then
        return nil, "upgradeIneligible", candidate
    end
    local comparison, reason = Bag.compare(platform, candidate, loadout.level)
    if comparison then
        local bag = comparison.bag
        comparison.previous = bag.name and { bag.name } or not bag.id and {} or nil
        service:stampPersonalResult(comparison, loadout)
        Upgrade.completeEvidence(comparison, loadout.referenceAt)
    end
    return comparison, reason, candidate
end

-- Sliced consumers can hold a loadout across an eligibility/level invalidation.
-- Do not let an old snapshot keep using the invalidated conversion cache.
local function retireRatings(service, loadout)
    if not loadout.own or not loadout.ratingCache then
        return
    end
    local member = service.core.roster.members[service.core.character]
    if loadout.ratingCache ~= service.ratingFactors or not member or member.level ~= service.ratingLevel then
        -- The hit and expertise cap state carries the same conversions, so
        -- a held loadout cannot keep valuing capped stats with them either.
        -- Ratings fall back to the level-60 conversion.
        Upgrade.applyRatingFactors(loadout.context, nil)
        loadout.context.capState, loadout.ratingCache = nil, nil
    end
end

-- The item with whether the member of the loadout can use it. A profile chosen
-- by hand is measured by the automatic build's rules: weapons by the
-- character's own proficiencies (C_PlayerInfo.CanUseItem) and its observed dual
-- wield.
local function candidateFor(service, item, loadout)
    local platform, candidate = service.core.platform, addon.copy(item)
    if loadout.onlySlot then
        -- A piece of the list of the member's class (PreRaid): it can be worn,
        -- at worst after training a weapon.
        candidate.eligible, candidate.eligibility = true, { value = true, state = "known" }
    elseif loadout.own then
        candidate.savedUsable = service:usable(candidate)
        candidate.eligible, candidate.eligibility = Reader.player(platform, candidate, loadout.level)
    else
        candidate.eligible, candidate.eligibility =
            Reader.member(platform, candidate, loadout.equipment, loadout.context)
    end
    return candidate
end

local function striderKick(talents)
    for _, talent in ipairs(talents) do
        if
            talent.nodeID == 104981
            and talent.entryID == 129645
            and talent.spellID == 1317257
            and talent.rank == 1
        then
            return true
        end
    end
end

-- What only one class has to know of a result.
local function addClassNotes(service, result, loadout, manual)
    local context = loadout.context
    if result.mutilateDaggerWarning and not service:knownClient() then
        result.mutilateDaggerWarning = nil
    end
    if not manual or not loadout.own or context.simulation or context.buildStatus ~= "committed" then
        return
    end
    local build, dps = context.buildIdentity, result.changes.weaponDps
    if build.classID == 3 and result.slot == "RangedSlot" and dps and dps.delta ~= 0 then
        result.striderKickMeleeNote = service:knownClient() and striderKick(build.talents) or nil
    elseif build.classID == 11 and service:knownClient() and not service.core.platform:inCombat() then
        result.activeFormSpellID = addon.ProfileReader.activeFormSpellID(service.core.platform)
    end
end

local function ageOf(result, referenceAt)
    if result.observedAt and referenceAt and result.observedAt <= referenceAt then
        return referenceAt - result.observedAt
    end
end

-- How old and how sure a result is, and the names of the pieces it replaces.
-- `armorConditional`: the kind of armor, or whether the member can wear it, is
-- only inferred.
local function completeResult(service, result, loadout, armorConditional)
    local referenceAt = loadout.referenceAt
    if armorConditional then
        result.armorConditional, result.deltaPartial, result.partial = true, true, true
    end
    result.previous = {}
    for _, slot in ipairs(result.replace) do
        local equipped = result.equipped[slot]
        if equipped and equipped.name then
            result.previous[#result.previous + 1] = equipped.name
        end
    end
    result.observationAge = ageOf(result, referenceAt)
    if result.observationAge == nil or result.observationAge > 86400 then
        result.partial = true
    end
    -- During a local spec/role change a generic estimate can describe the item,
    -- but it must not become an automatic recommendation before the new build.
    if loadout.own and not loadout.context.simulation and loadout.context.buildStatus == "pending" then
        result.buildTransitionPartial, result.deltaPartial, result.partial = true, true, true
    end
    service:stampPersonalResult(result, loadout)
    Upgrade.completeEvidence(result, referenceAt)
    local alternative = result.partialAlternative
    if alternative then
        alternative.armorConditional = armorConditional or nil
        alternative.observationAge = ageOf(alternative, referenceAt)
        if result.buildTransitionPartial then
            alternative.buildTransitionPartial, alternative.deltaPartial, alternative.partial =
                true, true, true
        end
        Upgrade.completeEvidence(alternative, referenceAt)
    end
end

--- What an item gains for the member of a loadout, or nil and why not; then the
--- item as it was measured. `manual` is a comparison asked by hand: a kind of
--- armor never suggested gets an answer too. For `slotTrace` see Upgrade.compare.
function Service:measure(input, loadout, manual, slotTrace)
    if not loadout then
        return nil, "upgradeNoEquipment"
    end
    local item, problem = self:resolve(input, true)
    if not item then
        return nil, problem
    elseif item.bagKind then
        return measureBag(self, item, loadout)
    end
    local context = loadout.context
    if not context then
        return nil, "upgradeNoEquipment", item
    end
    retireRatings(self, loadout)
    local preferred, lighter = Upgrade.recommendsArmor(item, context)
    local candidate = candidateFor(self, item, loadout)
    if not candidate.eligible then
        local unknown = not loadout.own
            and Upgrade.isArmorSlot(candidate)
            and candidate.eligibility.value == nil
        return nil, unknown and "upgradeEligibilityUnknown" or "upgradeIneligible", candidate
    end
    if not manual and not preferred then
        return nil, "upgradeArmorMismatch", candidate
    end
    local slot = (Upgrade.slotOptions(candidate.invType) or {})[1]
    if slot == "MainHandSlot" or slot == "SecondaryHandSlot" then
        self:temporaryHands(loadout)
    end
    local result =
        Upgrade.compare(candidate, loadout.equipment, context, manual, slotTrace, loadout.onlySlot, true)
    local known = candidate.eligibility.state == "known"
    if not known then
        candidate.partial = true
    end
    if not result then
        return nil, "upgradeNotComparable", candidate
    end
    result.partial = result.partial or not known
    addClassNotes(self, result, loadout, manual)
    result.outsideArmorPreference, result.lighterArmor = not preferred, lighter
    result.version = Upgrade.version
    -- A preference is not a proficiency: a comparison asked by hand still
    -- answers. Inferred remote material-armor use is not native eligibility
    -- evidence.
    local conditional = Upgrade.isArmorSlot(candidate)
        and ((not preferred and not lighter and not context.modelSupported) or not known)
    completeResult(self, result, loadout, conditional)
    return result, "upgradeNotComparable", candidate
end

local function worth(result)
    return addon.Upgrade.isRecommendation(result) and 2
        or addon.UpgradeSuggestions.likelyGain(result) and 1
        or 0
end

--- `result` (the comparison of `input` for the active build) or the one for
--- the second build, when only that one improves. With a gain, `builds` lists
--- the names of the builds the item improves, the one of the result first.
function Service:pairBuilds(input, result, loadout, manual)
    local second = loadout and loadout.second
    if not second or result and result.comparisonMetric == "capacity" then
        return result
    end
    local other = self:measure(input, second.loadout, manual)
    local own, paired = worth(result), worth(other)
    if paired > own then
        other.builds = { second.label, own > 0 and loadout.activeLabel or nil }
        return other
    elseif own > 0 then
        result.builds = { loadout.activeLabel, paired > 0 and second.label or nil }
    end
    return result
end

--- As `measure`, for a loadout of `loadoutBoth`.
function Service:measureBoth(input, loadout, manual)
    local result, reason, candidate = self:measure(input, loadout, manual)
    if reason ~= "upgradeLoading" and reason ~= "upgradeIneligible" then
        result = self:pairBuilds(input, result, loadout, manual)
    end
    return result, reason, candidate
end

function Service:compare(input, guid, mode, recommended, selection)
    local core = self.core
    if not core:verified() then
        return nil, "unavailable"
    end
    local member = core.roster.members[guid or core.character]
    if not member then
        return nil, "upgradeNoEquipment"
    end
    if recommended and not mode and not selection and member.guid == core.character then
        return self:measureBoth(input, self:loadoutBoth(member), false)
    end
    local read = recommended and self.loadoutOwned or self.loadout
    return self:measure(input, read(self, member, mode, nil, nil, selection), not recommended)
end

function Service:tick(now)
    self:checkVersion()
    self:flushArrivals(now)
    if addon.OwnedGear.refresh(self, now) then
        self:dirty(true)
        self.core.activities:invalidate()
    end
    addon.UpgradeRecipeNotice.tick(self, now)
    self:tickRecipients(now)
end
