local _, addon = ...
local Upgrade, Reader, Bag = addon.Upgrade, addon.UpgradeReader, addon.BagUpgrade
local Service = {}
Service.__index = Service
addon.Upgrades = Service

-- Item metadata cache: two generations, so a full young generation retires
-- only the entries that were not used since the previous turnover. A
-- generation holds the Per me catalogue of a level (each item under its ID
-- and its link), so a pass or a profile switch never reads it again.
local cacheGeneration = 1024
-- Item data requests allowed per second when a caller sets no pass budget.
local requestRate = 8
-- Item arrivals are folded into one revision change per interval.
local arrivalInterval = 1
-- Seconds the Per me scan waits for an item it asked the client for. An item
-- still unreadable after that (never sent, or known with no stats) is set
-- aside for the session: the scan stops waiting for it and the list settles.
-- An arrival that makes it readable brings it back.
local itemWait = 10
Service.itemWait = itemWait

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

--- Whether the active character can use an item (C_PlayerInfo.CanUseItem),
--- kept with the saved read of the item for this level until eligibility
--- changes (a trained skill, talents, a level).
function Service:usable(item)
    local id = item.id
    local saved = item.savedRead and addon.ReadCache.usable(self.core, id)
    if saved ~= nil and saved ~= false then
        return saved
    end
    local platform = self.core.platform
    local player = platform.api.C_PlayerInfo
    local usable = player and platform:read(player.CanUseItem, id)
    -- Only a yes is kept: a no may only mean the client had not loaded
    -- the item yet, and is asked again.
    if usable == true then
        addon.ReadCache.rememberUsable(self.core, id, usable)
    end
    return usable
end

function Service:invalidateEligibility()
    self.items, self.olderItems, self.itemAliases, self.cachedCount = {}, {}, {}, 0
    -- Saved reads go too: a tooltip requirement (a skill, a reputation) or
    -- CanUseItem may answer differently now.
    addon.ReadCache.forgetItems(self.core, nil, function()
        return true
    end)
    self:setRatingFactors(nil, nil)
    self:dirty(true)
end

-- The client's rating conversions at a level. Each change of the cached
-- conversions moves `ratingRevision`, which the Per me memo and scan carry.
function Service:setRatingFactors(level, factors)
    if self.ratingFactors ~= factors or self.ratingLevel ~= level then
        self.ratingRevision = (self.ratingRevision or 0) + 1
    end
    self.ratingLevel, self.ratingFactors = level, factors
end

--- The player's rating conversions (rating per percent read from the
--- client) at the current level, read once per level. They depend on the
--- character's level only, not on the build: the automatic build and a
--- build chosen by hand value ratings with the same conversions. Nil when
--- the roster level and the client level differ (a level-up being read).
function Service:ratingConversions(member)
    local platform = self.core.platform
    local nativeLevel = platform:read(platform.api.UnitLevel, "player")
    if not addon.isInteger(nativeLevel, 1, 255) or nativeLevel ~= member.level then
        self:setRatingFactors(nil, nil)
    elseif self.ratingLevel ~= nativeLevel or not self.ratingFactors then
        local factors = Reader.ratingFactors(platform)
        -- The roster can lag the client, including during a level-up read.
        if platform:read(platform.api.UnitLevel, "player") == nativeLevel then
            self:setRatingFactors(nativeLevel, factors)
        else
            self:setRatingFactors(nil, nil)
        end
    end
    return self.ratingFactors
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

function Service:remember(query, item)
    if (self.cachedCount or 0) >= cacheGeneration then
        -- The retired generation leaves the per-item alias index as well.
        for key, retired in pairs(self.olderItems) do
            local aliases = retired.id and self.itemAliases[retired.id]
            if aliases then
                aliases[key] = nil
                if not next(aliases) then
                    self.itemAliases[retired.id] = nil
                end
            end
        end
        self.olderItems, self.items, self.cachedCount = self.items, {}, 0
    end
    self.items[query] = item
    self.cachedCount = (self.cachedCount or 0) + 1
    if item.id then
        local aliases = self.itemAliases[item.id] or {}
        aliases[query] = true
        self.itemAliases[item.id] = aliases
    end
end

function Service:requestAllowed(now)
    if self.budget then
        return self.budget > 0
    end
    local window = self.requestWindow
    if not window or now >= window.at + 1 or now < window.at then
        window = { at = now, count = 0 }
        self.requestWindow = window
    end
    return window.count < requestRate
end

function Service:spendRequest()
    if self.budget then
        self.budget = self.budget - 1
    elseif self.requestWindow then
        self.requestWindow.count = self.requestWindow.count + 1
    end
end

function Service:resolve(query, request)
    if addon.Profile.id(query) then
        query = tostring(query)
    end
    local cached = self.items[query]
    if cached then
        return cached
    end
    cached = self.olderItems and self.olderItems[query]
    if cached then
        self.olderItems[query] = nil
        self:remember(query, cached)
        return cached
    end
    -- A plain item ID read in an earlier session (same character, level,
    -- addon version and client build) is not asked of the client again.
    local plainID = addon.Profile.id(tonumber(query))
    local saved = plainID and tostring(plainID) == query and addon.ReadCache.item(self.core, plainID)
    if not plainID and type(query) == "string" then
        -- The default link of a saved item is the same read.
        local linked = addon.Profile.id((addon.Order.item(query)))
        saved = linked and addon.ReadCache.item(self.core, linked)
        if saved and saved.link ~= query then
            saved = nil
        end
    end
    if saved then
        self:remember(query, saved)
        return saved
    end
    local item, errorKey, id, diagnostic = Reader.item(self.core.platform, query)
    if item and plainID and tostring(plainID) == query then
        addon.ReadCache.rememberItem(self.core, plainID, item)
    end
    local pending = self.inventoryPendingReads
    if item and id then
        self.askedAt[id], self.unavailable[id] = nil, nil
    elseif pending and errorKey == "upgradeLoading" and id then
        -- The Per me scan waits a bounded time for an item, from the first
        -- read that found it loading: past it, the item is no longer
        -- loading for the scan (Service.itemWait).
        local asked, now = self.askedAt[id], self.core.platform:time()
        if self.unavailable[id] or (asked and now and now - asked >= itemWait) then
            self.unavailable[id] = true
            return nil, "upgradeItemUnreadable", diagnostic
        end
        self.askedAt[id] = asked or now
    end
    if pending and not item and errorKey == "upgradeLoading" and id then
        pending.waiting[id] = true
        -- Every item a Per me pass found loading, across its passes: only
        -- their arrivals start a follow-up pass (Service:itemChanged).
        self.personalWaits[id] = true
        if #pending < 4 and not pending.seen[id] then
            pending.seen[id] = true
            pending[#pending + 1] = query
        end
    end
    if item then
        self:remember(query, item)
    elseif request and id then
        local platform = self.core.platform
        local now = platform:time()
        if now and now >= (self.requests[id] or 0) and self:requestAllowed(now) then
            local items = platform.api.C_Item
            if items then
                self.requests[id] = now + 20
                self:spendRequest()
                platform:read(items.RequestLoadItemDataByID, id)
            end
        end
    end
    return item, errorKey, diagnostic
end

-- What a comparison reads from an item, as one string: an arrival whose read
-- gives the same string changed nothing.
local function fingerprint(item)
    if type(item) ~= "table" then
        return ""
    end
    local parts = {
        tostring(item.name),
        tostring(item.link),
        tostring(item.invType),
        tostring(item.minLevel),
        tostring(item.itemLevel),
        tostring(item.setID),
        tostring(item.unique),
        tostring(item.partial),
        tostring(item.tooltipComplete),
        tostring(item.requirementsRead),
        tostring(#(item.effects or {})),
        tostring(item.speed),
        tostring(item.limit),
        tostring(item.category),
        tostring(item.uniqueAlone),
        tostring(item.blocked),
    }
    local keys = {}
    for key in pairs(item.stats or {}) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    for _, key in ipairs(keys) do
        parts[#parts + 1] = key .. "=" .. tostring(item.stats[key])
    end
    return table.concat(parts, "|")
end

-- An item arrival never retires comparisons by itself. The client fires it
-- for every request, also for items it already knew (tooltips and other
-- addons ask all the time), so a cached item is read again and kept when
-- nothing changed. A changed or newly arrived item is announced through
-- `arrivalRevision` and `rereadAt`: the Per me scan reads it in a follow-up
-- pass and keeps its list meanwhile. `revision` changes once per interval
-- so pages refresh.
function Service:itemChanged(id)
    if not addon.Profile.id(id) then
        return
    end
    local observed = self.inventoryItemObservation
    local waiting = observed and observed.pendingReads and observed.pendingReads.waiting
    local relevant = self.requests[id] ~= nil or waiting and waiting[id] == true
    local returned = false
    local awaited = self.personalWaits[id] or waiting and waiting[id] == true
    if self.unavailable[id] then
        awaited = false
        -- An item set aside counts only once it can be read: the client
        -- also fires the event for items it answers without the data.
        relevant = false
        if Reader.item(self.core.platform, tostring(id)) then
            self.unavailable[id], self.askedAt[id] = nil, nil
            relevant, returned = true, true
        end
    end
    local personal = awaited or returned
    relevant = relevant or personal
    self.personalWaits[id] = nil
    if waiting then
        waiting[id] = nil
    end
    self.requests[id] = nil
    local aliases, changed = self.itemAliases[id], false
    for key in pairs(aliases or {}) do
        local cached = self.items[key] or self.olderItems[key]
        if cached then
            local fresh = Reader.item(self.core.platform, key)
            if fresh and fingerprint(fresh) ~= fingerprint(cached) then
                changed = true
            end
        end
    end
    if changed then
        addon.ReadCache.forgetItems(self.core, id)
        for key in pairs(aliases) do
            if self.items[key] then
                self.items[key] = nil
                self.cachedCount = math.max(0, (self.cachedCount or 0) - 1)
            end
            self.olderItems[key] = nil
        end
        self.itemAliases[id] = nil
    end
    if relevant or changed then
        self.arrivalRevision = (self.arrivalRevision or 0) + 1
        self.lastArrivalAt = self.core.platform:time()
        if changed or returned then
            -- Comparisons made with the earlier read are made again.
            self.rereadAt = self.rereadAt or {}
            self.rereadAt[id] = self.arrivalRevision
            self.rereadRevision = self.arrivalRevision
        end
        self.arrived = true
    end
    -- What the Per me scan waits on: an item it found loading, one it had
    -- set aside, or a changed read. Other reads (recipes, reputation
    -- rewards, tooltips) bump `arrivalRevision` only, and never start a
    -- follow-up pass of Per me.
    if personal or changed then
        self.personalArrivals = (self.personalArrivals or 0) + 1
        self.lastPersonalArrivalAt = self.core.platform:time()
    end
    if self.core:verified() then
        local now = self.core.platform:serverTime()
        local ready = {}
        for guid, job in pairs(self.waitingCrafts) do
            if not now or now > job.at + 30 then
                self.waitingCrafts[guid] = nil
            elseif job.id == id then
                self.waitingCrafts[guid] = nil
                ready[guid] = job
            end
        end
        for guid, job in pairs(ready) do
            self:keepCraft(guid, job)
        end
    end
end

-- Mental Dexterity from Shaman tree 1082, build 71346. No new score weights.
local mentalDexterityRatios = { 0.33, 0.66, 1 }
local spiritualGuidanceDamageRatios = { 0.01, 0.03, 0.05, 0.06, 0.08 }
local function appliedRank(talents, node, entry, spell, maxRank)
    local rank
    for _, talent in ipairs(talents) do
        if talent.nodeID == node and talent.entryID == entry and talent.spellID == spell then
            if rank or not addon.isInteger(talent.rank, 1, maxRank) then
                return nil
            end
            rank = talent.rank
        end
    end
    return rank
end

-- `real` (a build chosen by hand) carries the committed talents and observed
-- primary stat of the character: the talent ranks are the character's, the
-- scale whose weights they change is the chosen one.
local function applyLocalAttributeTalent(context, platform, real)
    local build = context.buildIdentity
    if not build then
        return
    end
    local talents, primaryInput = build.talents, context.primaryInput
    if real then
        talents, primaryInput = real.talents, real.primary
    elseif context.buildStatus ~= "committed" or context.simulation then
        return
    end
    local weights, rank, kind = context.weights, nil, nil
    if build.classID == 7 then
        local melee = primaryInput == 2 or (context.baseModelId or context.modelId) == "shamanEnhancement"
        if context.scale == "physical" and melee then
            rank = appliedRank(talents, 104755, 129415, 415140, 3)
            kind = "attack"
        elseif (context.scale == "HEALER" or context.scale == "caster") and primaryInput == 4 then
            rank = appliedRank(talents, 104756, 129416, 17485, 5)
            kind = "intellect"
        end
    elseif build.classID == 11 and context.scale == "HEALER" then
        -- Tree 1089, definition 134372, total Spirit aura, curve 85407.
        rank = appliedRank(talents, 104911, 129571, 1309631, 3)
        kind = "spirit"
    elseif build.classID == 11 and context.scale == "caster" and primaryInput == 4 then
        -- Tree 1089, definition 134419, Intellect curve 85361, not the legacy node.
        rank = appliedRank(talents, 104958, 129618, 17003, 5)
        kind = "druidIntellect"
    elseif build.classID == 5 and (context.scale == "HEALER" or context.scale == "caster") then
        -- Tree 1114, definition 135383: separate damage (83160) and healing (87617) curves.
        rank = appliedRank(talents, 105853, 130582, 14901, 5)
        kind = "spiritualGuidance"
    elseif build.classID == 8 and context.scale == "caster" and primaryInput == 4 then
        -- Tree 1112, definition 135330: use only the global Intellect effect (curve 83100).
        rank = appliedRank(talents, 105800, 130529, 11232, 5)
        kind = "arcaneIntellect"
    end
    if not rank then
        return
    end
    local client = platform:build()
    -- Verified on 1.60.1.71346; later builds of the same client keep it.
    if not addon.buildAtLeast(client, "1.60.1", 71346) then
        return
    end
    if kind == "attack" then
        local ratio = mentalDexterityRatios[rank]
        context.mentalDexterityRatio = ratio
        weights.intellect = (weights.intellect or 0) + ratio * weights.attackPower
    elseif kind == "intellect" then
        local ratio = rank * 0.02
        context.ancestralKnowledgeRatio = ratio
        weights.intellect = weights.intellect * (1 + ratio)
    elseif kind == "druidIntellect" then
        local ratio = rank * 0.02
        context.heartIntellectRatio = ratio
        weights.intellect = weights.intellect * (1 + ratio)
    elseif kind == "arcaneIntellect" then
        local ratio = rank * 0.02
        context.arcaneMindIntellectRatio = ratio
        weights.intellect = weights.intellect * (1 + ratio)
    elseif kind == "spiritualGuidance" then
        -- Value only the item Spirit delta, not the character's already modified totals.
        local ratio = context.scale == "HEALER" and rank * 5 / 100 or spiritualGuidanceDamageRatios[rank]
        context.spiritualGuidanceRatio = ratio
        weights.spirit = weights.spirit + ratio * weights.spellPower
    elseif kind == "spirit" then
        local ratio = rank * 5 / 100
        context.livingSpiritRatio = ratio
        weights.spirit = weights.spirit * (1 + ratio)
    end
end

-- `build` replaces the active build of the player's own character with the one
-- of its second talent group (ProfileReader.otherBuild).
function Service:loadout(member, mode, observedItems, trace, selection, build)
    self:checkVersion()
    local core = self.core
    local own = member.guid == core.character
    if selection and (not own or selection.owner ~= member.guid or selection.classID ~= member.classID) then
        return nil
    end
    local personalRevision = own and (self.personalRevision or 0) or nil
    local personalOwner = own and member.guid or nil
    local function noEquipment()
        if own then
            return {
                own = true,
                level = member.level,
                personalRevision = personalRevision,
                personalOwner = personalOwner,
                manualSelection = selection,
            }
        end
    end
    if selection and (core.profiles.buildTransition or core.profiles.equipmentComparisonPending) then
        return noEquipment()
    end
    local localProfile = own and core.profiles:localProfile(member.guid)
    local profile = localProfile or not selection and core.profiles:memberProfile(member.guid)
    if not profile or not profile.equipment then
        return noEquipment()
    end
    local equipment, slotTimes, pending = {}, {}, false
    local handRows = {}
    local pendingEquippedLinks = localProfile and 0 or nil
    for _, slot in ipairs(addon.Profile.slots) do
        local row = profile.equipment[slot]
        if localProfile and (slot == "MainHandSlot" or slot == "SecondaryHandSlot") then
            handRows[slot] = row
        end
        local pendingLink = localProfile and row and row.id ~= false and row.pendingLink == true
        if pendingLink then
            pendingEquippedLinks = pendingEquippedLinks + 1
        end
        if row then
            if pendingLink then
                slotTimes[slot] = row.linkObservedAt
            else
                slotTimes[slot] = row.observedAt
            end
            if observedItems and addon.Profile.id(row.id) then
                observedItems[row.id] = true
            end
        end
        if row and row.id == false then
            equipment[slot] = false
        elseif row and row.link then
            local item, issue = self:resolve(row.link, true)
            if item then
                local copy = {}
                for key, value in pairs(item) do
                    copy[key] = value
                end
                copy.observedAt = slotTimes[slot]
                if pendingLink then
                    copy.partial, copy.pendingLink = true, true
                end
                equipment[slot] = copy
            elseif issue == "upgradeLoading" then
                pending = true
            end
        end
        if trace and trace.slot == slot then
            if not row then
                trace.profileState = "row-missing"
            elseif row.id == false then
                trace.profileState = "empty-confirmed"
            elseif equipment[slot] then
                trace.profileState = "resolved"
            elseif row.link then
                trace.profileState = "link-unresolved"
            elseif addon.Profile.id(row.id) then
                trace.profileState = "id-without-link"
            end
        end
    end
    local lastLogoutAt = profile.lastLogoutAt
    local context
    if selection then
        -- Dual wield is the character's own capability, as for the automatic
        -- build: without it a one-hand pair could only be a partial estimate,
        -- and the hit band past the cap depends on it.
        local observed = core.platform:read(core.platform.api.CanDualWield)
        context =
            Upgrade.manualContext(member, selection.key, type(observed) == "boolean" and observed or nil)
    else
        profile = own and build or core.profiles:scoringProfile(member.guid, profile)
        local primary = profile.combat and profile.combat.primary
        local dual
        if own then
            local observed = core.platform:read(core.platform.api.CanDualWield)
            if type(observed) == "boolean" then
                dual = observed
            end
        end
        context = Upgrade.context(member, profile, primary, dual, mode)
    end
    local ratingCache
    if context then
        context.remoteHands = not own
        if own and not selection then
            applyLocalAttributeTalent(context, core.platform)
        elseif own then
            -- A build chosen by hand: only the committed talents of the
            -- character count, never ranks the chosen role would assume.
            local scoring = core.profiles:scoringProfile(member.guid, profile)
            local values = scoring.buildStatus == "committed" and scoring.talents and scoring.talents.values
            if type(values) == "table" then
                local combat = scoring.combat or {}
                applyLocalAttributeTalent(
                    context,
                    core.platform,
                    { talents = values, primary = combat.primary }
                )
            end
        end
        local factors = own and self:ratingConversions(member) or nil
        if own then
            -- Only the player's own hit and expertise are readable; other
            -- members keep uncapped values and a partial mark. The current
            -- percentage is the character's (gear, race, talents), the cap
            -- bands are the scored role's, so a build chosen by hand uses it.
            -- A conversion the client does not answer is the level-60 one.
            Upgrade.applyCombatState(
                context,
                Reader.combatState(core.platform),
                Upgrade.capFactors(context, factors)
            )
            -- Rating per percent does not depend on the build: a build chosen
            -- by hand is valued with the same client conversions. Other
            -- members keep the level-60 conversions Upgrade.context set.
            Upgrade.applyRatingFactors(context, factors)
            -- Remember the client conversions the context was built from.
            ratingCache = factors
        end
        context.slotTimes = slotTimes
        local referenceAt = self.core.platform:serverTime()
        if member.presence == "memberStatusOffline" then
            referenceAt = lastLogoutAt
        end
        return {
            equipment = equipment,
            context = context,
            manualSelection = selection,
            evidenceOwned = true,
            own = own,
            personalRevision = personalRevision,
            personalOwner = personalOwner,
            ratingCache = ratingCache,
            ratingRevision = own and (self.ratingRevision or 0) or nil,
            temporaryCache = self.temporaryCache,
            temporaryProfile = localProfile,
            temporaryRows = handRows,
            pendingEquippedLinks = pendingEquippedLinks,
            referenceAt = referenceAt,
            level = member.level,
            pending = pending,
        }
    end
    return noEquipment()
end

-- The cache is an observation epoch, not a timeless property of an item link.
-- Held snapshots cannot acquire a new local effect after an invalidation.
function Service:temporaryHands(loadout)
    local profiles = self.core.profiles
    local profile = loadout.temporaryProfile
    -- A profile chosen by hand is a simulation of the weights only: the
    -- oils and stones on the worn weapons are the character's, as observed.
    local coherent = loadout.own
        and (not loadout.context.simulation or loadout.manualSelection ~= nil)
        and profile
        and loadout.temporaryCache == self.temporaryCache
        and not profiles.temporaryEquipmentPending
        and (not profiles.due.equipment or profiles.equipmentSlots ~= nil)
    local temporary = loadout.context.temporaryHands or {}
    for _, slot in ipairs({ "MainHandSlot", "SecondaryHandSlot" }) do
        local equipped = loadout.equipment[slot]
        -- A weapon in the bags carries no oil or stone.
        local state = equipped and (equipped.held and "inactive" or "unknown") or nil
        if equipped and not equipped.held and coherent then
            local row = profile.equipment and profile.equipment[slot]
            local id, identity = addon.Order.item(row and row.link)
            if
                row
                and row == loadout.temporaryRows[slot]
                and not row.pendingLink
                and row.id == id
                and id == equipped.id
                and identity == equipped.identity
                and row.observedAt == equipped.observedAt
                and addon.isInteger(row.observedAt, 1, 4294967295)
                and row.linkObservedAt == row.observedAt
            then
                local cached = self.temporaryCache[slot]
                if
                    not cached
                    or cached.row ~= row
                    or cached.identity ~= identity
                    or cached.at ~= row.observedAt
                then
                    cached = {
                        row = row,
                        identity = identity,
                        at = row.observedAt,
                        state = Reader.temporary(self.core.platform, slot, equipped),
                    }
                    self.temporaryCache[slot] = cached
                end
                state = cached.state
            end
        end
        temporary[slot] = state
    end
    loadout.context.temporaryHands = temporary
end

-- 71346: Shaman TraitDefinition 134205, curves 85302/85303 (15%, 30%).
-- Marginal contribution of the replacement's observed Intellect; not DPS or HPS.
local function mentalQuicknessDelta(result, build)
    local rank
    for _, talent in ipairs(build.talents) do
        if talent.nodeID == 104744 and talent.entryID == 129404 and talent.spellID == 30812 then
            if rank or not addon.isInteger(talent.rank, 1, 2) then
                return nil
            end
            rank = talent.rank
        end
    end
    if not rank or #result.replace ~= 1 or result.combinationPartial then
        return nil
    end
    local function intellect(item)
        local observation = item and item.statData and item.statData.intellect
        return observation
                and observation.state == "known"
                and observation.unit == "points"
                and observation.value
            or nil
    end
    local before, after = intellect(result.equipped[result.replace[1]]), intellect(result.item)
    if before ~= nil and after ~= nil then
        return (after - before) * (rank * 0.15)
    end
end

function Service:measure(input, loadout, manual, slotTrace)
    if not loadout then
        return nil, "upgradeNoEquipment"
    end
    local item, problem, diagnostic = self:resolve(input, true)
    if not item then
        return nil, problem, nil, diagnostic
    end
    local platform = self.core.platform
    -- A profile chosen by hand is measured by the automatic build's rules:
    -- weapons by the character's own proficiencies (C_PlayerInfo.CanUseItem)
    -- and its observed dual wield, bags by capacity, which no build changes.
    if item.bagKind then
        if not loadout.own then
            return nil, "upgradeBagLocal"
        end
        local candidate = {}
        for key, value in pairs(item) do
            candidate[key] = value
        end
        candidate.eligible, candidate.eligibility = Reader.player(platform, candidate, loadout.level)
        if not candidate.eligible then
            return nil, "upgradeIneligible", candidate
        end
        local comparison, reason = Bag.compare(platform, candidate, loadout.level)
        if comparison then
            local bag = comparison.bag
            comparison.previous = bag.name and { bag.name } or not bag.id and {} or nil
            self:stampPersonalResult(comparison, loadout)
            Upgrade.completeEvidence(comparison, loadout.referenceAt)
        end
        return comparison, reason, candidate
    end
    if not loadout.context then
        return nil, "upgradeNoEquipment", item
    end
    -- Sliced consumers can hold a loadout across an eligibility/level invalidation.
    -- Do not let an old snapshot keep using the invalidated conversion cache.
    if loadout.own and loadout.ratingCache then
        local member = self.core.roster.members[self.core.character]
        if loadout.ratingCache ~= self.ratingFactors or not member or member.level ~= self.ratingLevel then
            -- The hit and expertise cap state carries the same conversions, so
            -- a held loadout cannot keep valuing capped stats with them either.
            -- Ratings fall back to the level-60 conversion.
            Upgrade.applyRatingFactors(loadout.context, nil)
            loadout.context.capState, loadout.ratingCache = nil, nil
        end
    end
    local preferred, lighter = Upgrade.recommendsArmor(item, loadout.context)
    local candidate = {}
    for key, value in pairs(item) do
        candidate[key] = value
    end
    if loadout.onlySlot then
        -- A piece of the list of the member's class (PreRaid): it can be worn,
        -- at worst after training a weapon.
        candidate.eligible = true
        candidate.eligibility = { value = true, state = "known", source = "pre-raid list" }
    elseif loadout.own then
        candidate.savedUsable = self:usable(candidate)
        candidate.eligible, candidate.eligibility = Reader.player(platform, candidate, loadout.level)
    else
        candidate.eligible, candidate.eligibility =
            Reader.member(platform, candidate, loadout.equipment, loadout.context)
    end
    if not candidate.eligible then
        local reason = not loadout.own
                and Upgrade.isArmorSlot(candidate)
                and candidate.eligibility.value == nil
                and "upgradeEligibilityUnknown"
            or "upgradeIneligible"
        return nil, reason, candidate
    end
    -- A preference is not a proficiency: a comparison asked by hand still
    -- answers. Inferred remote material-armor use is not native eligibility
    -- evidence.
    local armorConditional = Upgrade.isArmorSlot(candidate)
        and (
            (not preferred and not lighter and not loadout.context.modelSupported)
            or candidate.eligibility.state ~= "known"
        )
    if not manual and not preferred then
        return nil, "upgradeArmorMismatch", candidate
    end
    local options = Upgrade.slotOptions(candidate.invType)
    if options and (options[1] == "MainHandSlot" or options[1] == "SecondaryHandSlot") then
        self:temporaryHands(loadout)
    end
    -- Only Service-created loadouts can reuse a prepared projection. The
    -- existing revision retires it, and held loadouts may lose rating factors
    -- or temporary hand evidence even without a new loadout object.
    local prepared
    if loadout.evidenceOwned then
        local context = loadout.context
        local hands = context.temporaryHands
        local main = hands and hands.MainHandSlot
        local off = hands and hands.SecondaryHandSlot
        local evidence = loadout.comparisonEvidence
        if
            not evidence
            or evidence.revision ~= self.revision
            or evidence.ratingFactors ~= context.ratingFactors
            or evidence.hadHands ~= (hands ~= nil)
            or evidence.main ~= main
            or evidence.off ~= off
        then
            evidence = {
                revision = self.revision,
                ratingFactors = context.ratingFactors,
                hadHands = hands ~= nil,
                main = main,
                off = off,
                prepared = Upgrade.prepareEvidence(context, nil, nil, loadout.equipment),
            }
            loadout.comparisonEvidence = evidence
        end
        prepared = evidence.prepared
    end
    local result = Upgrade.compare(
        candidate,
        loadout.equipment,
        loadout.context,
        nil,
        nil,
        prepared,
        true,
        manual,
        slotTrace,
        loadout.onlySlot
    )
    if candidate.eligibility.state ~= "known" then
        candidate.partial = true
        if result then
            result.partial = true
        end
    end
    if not result then
        return nil, "upgradeNotComparable", candidate
    end
    local context = loadout.context
    local build = context.buildIdentity
    local dps = result.changes.weaponDps
    if
        manual
        and loadout.own
        and result.slot == "RangedSlot"
        and dps
        and dps.delta ~= 0
        and not context.simulation
        and context.buildStatus == "committed"
        and build
        and build.classID == 3
    then
        local client = platform:build()
        -- Verified on 1.60.1.71346; later builds of the same client keep it.
        if addon.buildAtLeast(client, "1.60.1", 71346) then
            for _, talent in ipairs(build.talents) do
                if
                    talent.nodeID == 104981
                    and talent.entryID == 129645
                    and talent.spellID == 1317257
                    and talent.rank == 1
                then
                    result.striderKickMeleeNote = true
                    break
                end
            end
        end
    end
    if result.mutilateDaggerWarning then
        local client = platform:build()
        -- Verified on 1.60.1.71346; later builds of the same client keep it.
        if not addon.buildAtLeast(client, "1.60.1", 71346) then
            result.mutilateDaggerWarning = nil
        end
    end
    if
        manual
        and loadout.own
        and build
        and build.classID == 11
        and not context.simulation
        and context.buildStatus == "committed"
    then
        local client = platform:build()
        -- Verified on 1.60.1.71346; later builds of the same client keep it.
        if addon.buildAtLeast(client, "1.60.1", 71346) and not platform:inCombat() then
            result.activeFormSpellID = addon.ProfileReader.activeFormSpellID(platform)
        end
    end
    if
        manual
        and loadout.own
        and build
        and build.classID == 7
        and not context.simulation
        and context.buildStatus == "committed"
    then
        local client = platform:build()
        -- Verified on 1.60.1.71346; later builds of the same client keep it.
        if addon.buildAtLeast(client, "1.60.1", 71346) then
            result.mentalQuicknessPowerDelta = mentalQuicknessDelta(result, build)
        end
    end
    result.outsideArmorPreference = not preferred
    result.lighterArmor = lighter
    result.version = Upgrade.version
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
    if result.observedAt and loadout.referenceAt and result.observedAt <= loadout.referenceAt then
        result.observationAge = loadout.referenceAt - result.observedAt
    end
    if result.observationAge == nil or result.observationAge > 86400 then
        result.partial = true
    end
    -- During a local spec/role change a generic estimate can describe the item,
    -- but it must not become an automatic recommendation before the new build.
    if loadout.own and not context.simulation and context.buildStatus == "pending" then
        result.buildTransitionPartial, result.deltaPartial, result.partial = true, true, true
    end
    self:stampPersonalResult(result, loadout)
    Upgrade.completeEvidence(result, loadout.referenceAt)
    if result.partialAlternative then
        local alternative = result.partialAlternative
        if armorConditional then
            alternative.armorConditional = true
        end
        if
            alternative.observedAt
            and loadout.referenceAt
            and alternative.observedAt <= loadout.referenceAt
        then
            alternative.observationAge = loadout.referenceAt - alternative.observedAt
        end
        if result.buildTransitionPartial then
            alternative.buildTransitionPartial, alternative.deltaPartial, alternative.partial =
                true, true, true
        end
        Upgrade.completeEvidence(alternative, loadout.referenceAt)
    end
    return result, "upgradeNotComparable", candidate
end

--- As `loadout`, on the best pieces the player owns for that build instead of
--- the worn ones (OwnedGear): what a piece still to get has to beat. The same
--- as `loadout` for other members, whose bags are not shared.
function Service:loadoutOwned(member, mode, observedItems, trace, selection, build)
    local loadout = self:loadout(member, mode, observedItems, trace, selection, build)
    return self:withOwned(loadout, mode, selection, build)
end

function Service:withOwned(loadout, mode, selection, build)
    local id = selection and "profile:" .. selection.key
        or build and "second"
        or mode and "role:" .. mode
        or "active"
    return addon.OwnedGear.best(self, loadout, id)
end

--- The player's owned loadout for the automatic build. With a dual
--- specialization it carries the one of the second build (`second`,
--- `activeLabel`). The second value is the loadout of the worn pieces.
function Service:loadoutBoth(member, observedItems)
    local worn = self:loadout(member, nil, observedItems)
    local held = self:withOwned(worn)
    local second, label
    if worn and worn.own then
        second, label = addon.DungeonLoot.second(self, member, worn)
    end
    if not second then
        return held, worn
    end
    -- The worn loadout stays without the second build: a piece of the other
    -- set is not better than this one because it is not on.
    local loadout = {}
    for key, value in pairs(held) do
        loadout[key] = value
    end
    loadout.second, loadout.activeLabel = second, label
    loadout.heldKey = (held.heldKey or "") .. "/" .. (second.loadout.heldKey or "")
    return loadout, worn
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
    local result, reason, candidate, diagnostic = self:measure(input, loadout, manual)
    if reason ~= "upgradeLoading" and reason ~= "upgradeIneligible" then
        result = self:pairBuilds(input, result, loadout, manual)
    end
    return result, reason, candidate, diagnostic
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

function Service.eligibleRecipe(entry)
    local output = entry.output
    return output
        and output.item
        and output.minimum
        and output.minimum > 0
        and output.minimum == output.maximum
        and output.requirementsKnown
        and (not output.requirements or #output.requirements == 0)
end

local eligibleRecipe = Service.eligibleRecipe

-- `manual`, for a Per me profile chosen by hand, gives that profile's
-- loadout, the measure (the scan's memo) and the test of a positive estimate.
function Service:offerRows(step, cacheOnly, manual)
    local core = self.core
    if not core:verified() then
        return {}, 0
    end
    local loadout
    if manual then
        loadout = manual.loadout
    else
        loadout = self:loadoutBoth(core.roster.members[core.character])
    end
    local measure = manual and manual.measure
        or function(input, held)
            return self:measureBoth(input, held)
        end
    local accept = manual and manual.accept or addon.Upgrade.isRecommendation
    local rows, compared, pending = {}, {}, 0
    if loadout then
        for _, member in ipairs(core:visibleMembers() or {}) do
            if member.guid ~= core.character and core.crafting:isArtisan(member.guid) then
                local profile = core.profiles:memberProfile(member.guid)
                if
                    not cacheOnly
                    and (not profile or core.profiles.stale[member.guid])
                    and member.presence ~= "memberStatusOffline"
                then
                    core.profiles:requestMemberProfile(member.guid, true)
                    pending = pending + 1
                end
                for profession, group in pairs(profile and profile.recipes or {}) do
                    for recipe, entry in pairs(group.values) do
                        if step then
                            step()
                        end
                        if
                            eligibleRecipe(entry)
                            and core.crafting:eligible(member.guid, {
                                recipe = recipe,
                                profession = profession,
                                item = entry.output.item,
                            }, profile)
                        then
                            local key = tostring(entry.output.item)
                            if compared[key] == nil then
                                local result, reason = measure(key, loadout)
                                compared[key] = result or false
                                if reason == "upgradeLoading" then
                                    pending = pending + 1
                                end
                            end
                            local comparison = compared[key]
                            if accept(comparison) and comparison.item.transferable == true then
                                rows[#rows + 1] = {
                                    guid = member.guid,
                                    member = member.target,
                                    item = entry.output.item,
                                    profession = profession,
                                    recipe = recipe,
                                    comparison = comparison,
                                    name = entry.name,
                                    output = entry.output,
                                }
                            end
                        end
                    end
                end
            end
        end
    end
    rows = addon.sortRows(rows, function(a, b)
        if a.comparison.metric ~= b.comparison.metric then
            return not a.comparison.metric
        end
        if a.comparison.delta ~= b.comparison.delta then
            return a.comparison.delta > b.comparison.delta
        end
        if a.item ~= b.item then
            return a.item < b.item
        end
        if a.guid ~= b.guid then
            return a.guid < b.guid
        end
        return a.recipe < b.recipe
    end, step ~= nil)
    return rows, pending
end

function Service:offers()
    self.budget = 8
    local rows, pending = self:offerRows()
    self.budget = nil
    return rows, pending
end

function Service:offersChunk(scan, cacheOnly)
    if
        not scan
        or scan.revision ~= self.revision
        or scan.bagRevision ~= self.bagRevision
        or scan.cacheOnly ~= cacheOnly
        or scan.owner ~= self.core.character
    then
        local worker = coroutine.create(function()
            local count = 0
            return self:offerRows(function()
                count = count + 1
                if count > 64 then
                    count = 1
                    coroutine.yield()
                end
            end, cacheOnly)
        end)
        scan = {
            worker = worker,
            revision = self.revision,
            bagRevision = self.bagRevision,
            cacheOnly = cacheOnly,
            owner = self.core.character,
        }
    end
    self.budget = 8
    local ok, rows, pending = coroutine.resume(scan.worker)
    self.budget = nil
    if not ok then
        if addon.DebugLog then
            addon.DebugLog.capture(rows, true)
        end
        return nil, {}, 0
    elseif coroutine.status(scan.worker) == "dead" then
        if
            scan.revision ~= self.revision
            or scan.bagRevision ~= self.bagRevision
            or scan.owner ~= self.core.character
        then
            return scan
        end
        return nil, rows, pending
    end
    return scan
end

local function orderEligible(service, row)
    if not service.core:verified() then
        return false
    end
    local artisan = service.core.crafting
    local profile = service.core.profiles:memberProfile(row.guid)
    local group = profile and profile.recipes and profile.recipes[row.profession]
    local entry = group and group.values[row.recipe]
    return entry and eligibleRecipe(entry) and artisan:eligible(row.guid, row, profile)
end

-- Advisory button state only. It must not sample a new scoring snapshot.
-- Order actions still use canOrder, including its original fresh comparison.
function Service:canPresentOrder(row, result)
    return result
        and result.contractVersion == 1
        and not result.simulation
        and result.item.id == row.item
        and orderEligible(self, row)
        and addon.Upgrade.isRecommendation(result)
        and result.item.transferable == true
end

function Service:canOrder(row)
    if not orderEligible(self, row) then
        return false
    end
    local result = self:compare(tostring(row.item), nil, nil, true)
    return addon.Upgrade.isRecommendation(result) and result.item.transferable == true
end

function Service:recordCraft(data)
    local core = self.core
    if type(data) ~= "table" or not core:verified() or not core.profiles.recipePaneOpen then
        return
    end
    local platform, trades = core.platform, core.platform.api.C_TradeSkillUI
    if
        not trades
        or platform:read(trades.IsTradeSkillLinked) ~= false
        or platform:read(trades.IsTradeSkillGuild) ~= false
        or platform:read(trades.IsTradeSkillGuildMember) ~= false
        or platform:read(trades.IsNPCCrafting) ~= false
    then
        return
    end
    local id, link, guid =
        platform:plain(data.itemID), platform:plain(data.hyperlink), platform:plain(data.itemGUID)
    local item, variant = addon.Order.item(link)
    local now = platform:serverTime()
    if
        not now
        or not variant
        or item ~= id
        or platform:plain(data.isEnchant) ~= false
        or not addon.Profile.validText(guid, 64)
        or self.craftGUIDs[guid]
    then
        return
    end
    local quantity = platform:plain(data.quantity)
    if addon.isInteger(quantity, 1, addon.Order.maxQuantity) then
        addon.OrderReadiness.record(core.crafting, guid, id, variant, quantity, now)
    end
    local info = platform:read(trades.GetBaseProfessionInfo)
    local profession = type(info) == "table" and addon.Profile.id(platform:plain(info.professionID))
    local profile = core.profiles:localProfile(core.character)
    if
        not profession
        or not core.crafting:registered(core.character, profession)
        or not addon.Order.offerMatches(profile and profile.recipes and profile.recipes[profession], 0, id)
    then
        return
    end
    self:keepCraft(guid, { id = id, link = link, at = now })
end

function Service:keepCraft(guid, craft)
    local core = self.core
    local now = core.platform:serverTime()
    if not now or self.craftGUIDs[guid] then
        return
    end
    for _, order in ipairs(core.crafting:list()) do
        if order.assignee == core.character and order.item == craft.id and addon.Order.open(order, now) then
            return
        end
    end
    local craftedItem, reason = self:resolve(craft.link, true)
    if not craftedItem and reason == "upgradeLoading" then
        local size = 0
        for known, pending in pairs(self.waitingCrafts) do
            if now > pending.at + 30 then
                self.waitingCrafts[known] = nil
            else
                size = size + 1
            end
        end
        if size < 12 and now <= craft.at + 30 then
            self.waitingCrafts[guid] = craft
        end
        return
    end
    if not craftedItem or not craftedItem.transferable or craftedItem.bagKind then
        return
    end
    if #self.craftOrder >= 64 then
        self.craftGUIDs[table.remove(self.craftOrder, 1)] = nil
    end
    self.craftGUIDs[guid] = true
    self.craftOrder[#self.craftOrder + 1] = guid
    for _, record in ipairs(self.crafted) do
        if record.link == craft.link then
            record.at = now
            return
        end
    end
    if #self.crafted >= 12 then
        local removed = table.remove(self.crafted, 1)
        self.recipientResults[removed.link] = nil
    end
    self.crafted[#self.crafted + 1] = craft
    self:dirty()
end

function Service:recipientRows(input, step)
    local core = self.core
    if not core:verified() then
        return {}
    end
    local rows, contexts = {}, {}
    local item = self:resolve(input, true)
    if not item then
        return {}, true
    end
    local _, variant = addon.Order.item(input)
    if item.transferable and not item.bagKind then
        for _, member in ipairs(core:visibleMembers() or {}) do
            if member.guid ~= core.character then
                if step then
                    step()
                end
                local loadout = self:loadout(member)
                local result = self:measure(input, loadout)
                local _, observed = addon.Order.item(result and result.item and result.item.link)
                if
                    addon.Upgrade.isRecommendation(result)
                    and result.observedAt
                    and (not variant or observed == variant)
                then
                    rows[#rows + 1] = { guid = member.guid, member = member.target, comparison = result }
                    contexts[member.guid] = loadout and loadout.context
                end
            end
        end
    end
    return Upgrade.rankRecipients(rows, contexts, core.platform:serverTime())
end

function Service:recipients(input)
    self.budget = 8
    local rows = self:recipientRows(input)
    self.budget = nil
    return rows
end

-- Snapshot validity is independent of the ranking policy. A bounded lifetime
-- also retires observations that age without a profile or roster event.
function Service:recipientIdentity(snapshot, input)
    local core = self.core
    return snapshot
        and core:verified()
        and snapshot.owner == core.character
        and snapshot.roster == core.roster
        and snapshot.revision == self.revision
        and snapshot.input == input
end

function Service:recipientCurrent(snapshot, input)
    return self:recipientIdentity(snapshot, input)
        and snapshot.untilAt ~= nil
        and (self.core.platform:time() or 0) < snapshot.untilAt
end

-- Only the visible view renews this single, short-lived request.
function Service:requestRecipients(input)
    if not input then
        self.recipientRequest = nil
        return
    end
    local request = self.recipientRequest or {}
    request.input, request.untilAt = input, (self.core.platform:time() or 0) + 1
    self.recipientRequest = request
end

function Service:recipientDue(craft, now, visible)
    local result = self.recipientResults[craft.link]
    local retry = result and result.retry
    if self:recipientIdentity(retry, craft.link) and (retry.count >= 3 or now < retry.after) then
        return false
    end
    -- A reading on screen is made again just before it expires, by the time the
    -- last one took: the new rows replace the old ones and the page is never empty.
    return not self:recipientIdentity(result, craft.link)
        or (visible and now + (result.took or 0) + 1 >= (result.untilAt or 0))
end

function Service:recipientStatus(input)
    local result = self.recipientResults[input]
    if self:recipientCurrent(result, input) then
        return result.rows, false
    end
    return {}, true
end

function Service:recipientComparison(input, entry)
    local _, variant = addon.Order.item(input)
    if not variant or not entry then
        return nil
    end
    local rows, pending = self:recipientStatus(input)
    if not pending then
        local visible = false
        for _, member in ipairs(self.core:visibleMembers() or {}) do
            if member.guid == entry.guid then
                visible = true
                break
            end
        end
        if not visible or not self:recipientCurrent(self.recipientResults[input], input) then
            return nil
        end
        for _, row in ipairs(rows) do
            if row.guid == entry.guid then
                local result = row.comparison
                local _, observed = addon.Order.item(result.item and result.item.link)
                if observed == variant and row.rankAge and row.rankAge <= 86400 and row.rankAge >= 0 then
                    return result
                end
                return nil
            end
        end
    end
end

-- Applies item arrivals as one revision change, at most once per interval.
function Service:flushArrivals(now)
    if self.arrived and now >= (self.nextArrivalAt or 0) then
        self.arrived, self.nextArrivalAt = nil, now + arrivalInterval
        self:dirty()
    end
end

function Service:tick(now)
    self:checkVersion()
    self:flushArrivals(now)
    if addon.OwnedGear.refresh(self, now) then
        self:dirty(true)
        self.core.activities:invalidate()
    end
    addon.UpgradeRecipeNotice.tick(self, now)
    if now < (self.nextRecipientsAt or 0) or #self.crafted == 0 then
        return
    end
    self.nextRecipientsAt = now + 0.5
    if not self.core:verified() then
        self.recipientScan, self.recipientParked, self.recipientRequest = nil, nil, nil
        return
    end
    local request = self.recipientRequest
    local visible = request and now < request.untilAt and request.input
    local function usable(scan)
        return scan
            and scan.owner == self.core.character
            and scan.roster == self.core.roster
            and self.recipientResults[scan.input] == scan.result
    end
    local scan = self.recipientScan
    if not usable(scan) then
        scan = nil
    end
    local parked = self.recipientParked
    if not usable(parked) or parked.revision ~= self.revision then
        parked = nil
    end
    local function start(craft, foreground)
        local input = craft.link
        local result = self.recipientResults[input] or { rows = {} }
        local worker = coroutine.create(function()
            local remaining = 4
            return self:recipientRows(input, function()
                if remaining == 0 then
                    remaining = 4
                    coroutine.yield()
                end
                remaining = remaining - 1
            end)
        end)
        self.recipientResults[input] = result
        return {
            craft = craft,
            startedAt = now,
            worker = worker,
            result = result,
            revision = self.revision,
            owner = self.core.character,
            roster = self.core.roster,
            input = input,
            foreground = foreground,
        }
    end
    -- Stop TTL-only work as soon as its request disappears. Background work
    -- may still be necessary for a new craft or a changed revision.
    if scan and scan.foreground and scan.input ~= visible then
        if not self:recipientIdentity(scan.result, scan.input) then
            scan.foreground = false
        else
            scan = nil
        end
    end
    if visible and (not scan or scan.input ~= visible) then
        for _, craft in ipairs(self.crafted) do
            if craft.link == visible and self:recipientDue(craft, now, true) then
                if parked and parked.input == visible then
                    scan, parked = parked, scan
                    scan.foreground = true
                else
                    if scan and not scan.foreground then
                        parked = scan
                    end
                    scan = start(craft, true)
                end
                break
            end
        end
    end
    if not scan then
        scan, parked = parked, nil
    end
    if not scan then
        local count = #self.crafted
        for offset = 0, count - 1 do
            local index = ((self.recipientCursor or 0) + offset) % count + 1
            local craft = self.crafted[index]
            if self:recipientDue(craft, now, false) then
                scan = start(craft, false)
                self.recipientCursor = index
                break
            end
        end
    end
    self.recipientScan, self.recipientParked = scan, parked
    if not scan then
        return
    end
    self.budget = 8
    local ok, rows, retryNeeded = coroutine.resume(scan.worker)
    self.budget = nil
    if not ok or coroutine.status(scan.worker) == "dead" then
        self.recipientScan = nil
        if not ok or retryNeeded then
            local retry = scan.result.retry
            local count = self:recipientIdentity(retry, scan.input) and retry.count or 0
            scan.result.retry = {
                owner = scan.owner,
                roster = scan.roster,
                revision = scan.revision,
                input = scan.input,
                count = count + 1,
                after = now + 2,
            }
            if not ok and addon.DebugLog then
                addon.DebugLog.capture(rows, true)
            end
            return
        end
        if
            not self.core:verified()
            or scan.revision ~= self.revision
            or scan.owner ~= self.core.character
            or scan.roster ~= self.core.roster
            or scan.input ~= scan.craft.link
            or self.recipientResults[scan.input] ~= scan.result
        then
            return
        end
        scan.result.retry = nil
        scan.result.rows = rows
        scan.result.revision, scan.result.owner, scan.result.roster = scan.revision, scan.owner, scan.roster
        scan.result.input, scan.result.untilAt = scan.input, now + 15
        scan.result.took = now - scan.startedAt
        local classified = false
        for _, row in ipairs(rows) do
            if row.rankLevel ~= nil then
                classified = true
            end
            if row.rankAge and row.rankAge >= 0 and row.rankAge <= 86400 then
                scan.result.untilAt = math.min(scan.result.untilAt, now + 86401 - row.rankAge)
            end
        end
        if classified and not scan.craft.notified then
            scan.craft.notified = true
            self.core:notify("noticeCraftOpportunity", true, nil, scan.craft.link)
        end
    end
end
