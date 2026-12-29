local _, addon = ...
-- The loadout every comparison of `Upgrades` starts from: what a member wears
-- or owns, and the context that values it for a build.
local Upgrade, Reader = addon.Upgrade, addon.UpgradeReader
local Service = addon.Upgrades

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

-- What a rank of a talent makes of the attributes on the items (build 71346).
-- No new score weights.
local mentalDexterityRatios = { 0.33, 0.66, 1 }
local spiritualGuidanceDamageRatios = { 0.01, 0.03, 0.05, 0.06, 0.08 }

-- 2% more Intellect a rank; `field` tells the pages by how much.
local function moreIntellect(field)
    return function(context, rank)
        local ratio = rank * 0.02
        context[field] = ratio
        context.weights.intellect = context.weights.intellect * (1 + ratio)
    end
end

-- Node, entry and spell of the talent, its ranks and what they change.
local attributeTalents = {
    -- Shaman tree 1082: attack power from Intellect.
    mentalDexterity = {
        104755,
        129415,
        415140,
        3,
        function(context, rank)
            local weights, ratio = context.weights, mentalDexterityRatios[rank]
            context.mentalDexterityRatio = ratio
            weights.intellect = (weights.intellect or 0) + ratio * weights.attackPower
        end,
    },
    ancestralKnowledge = { 104756, 129416, 17485, 5, moreIntellect("ancestralKnowledgeRatio") },
    -- Druid tree 1089, definition 134372, total Spirit aura, curve 85407.
    livingSpirit = {
        104911,
        129571,
        1309631,
        3,
        function(context, rank)
            local ratio = rank * 5 / 100
            context.livingSpiritRatio = ratio
            context.weights.spirit = context.weights.spirit * (1 + ratio)
        end,
    },
    -- Druid tree 1089, definition 134419, Intellect curve 85361, not the legacy node.
    heartOfTheWild = { 104958, 129618, 17003, 5, moreIntellect("heartIntellectRatio") },
    -- Priest tree 1114, definition 135383: separate damage (83160) and healing
    -- (87617) curves. Value only the item Spirit delta, not the character's
    -- already modified totals.
    spiritualGuidance = {
        105853,
        130582,
        14901,
        5,
        function(context, rank)
            local weights = context.weights
            local ratio = context.scale == "HEALER" and rank * 5 / 100 or spiritualGuidanceDamageRatios[rank]
            context.spiritualGuidanceRatio = ratio
            weights.spirit = weights.spirit + ratio * weights.spellPower
        end,
    },
    -- Mage tree 1112, definition 135330: use only the global Intellect effect (curve 83100).
    arcaneMind = { 105800, 130529, 11232, 5, moreIntellect("arcaneMindIntellectRatio") },
}

local function attributeTalentOf(context, primary)
    local classID, scale = context.buildIdentity.classID, context.scale
    local spells = scale == "HEALER" or scale == "caster"
    if classID == 7 and scale == "physical" then
        local melee = primary == 2 or (context.baseModelId or context.modelId) == "shamanEnhancement"
        return melee and attributeTalents.mentalDexterity
    elseif classID == 7 then
        return spells and primary == 4 and attributeTalents.ancestralKnowledge
    elseif classID == 11 and scale == "HEALER" then
        return attributeTalents.livingSpirit
    elseif classID == 11 then
        return scale == "caster" and primary == 4 and attributeTalents.heartOfTheWild
    elseif classID == 5 then
        return spells and attributeTalents.spiritualGuidance
    elseif classID == 8 then
        return scale == "caster" and primary == 4 and attributeTalents.arcaneMind
    end
end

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

-- The attribute the committed talents of the character make worth more.
local function applyAttributeTalent(service, context, talents, primary)
    local talent = attributeTalentOf(context, primary)
    local rank = talent and appliedRank(talents, talent[1], talent[2], talent[3], talent[4])
    if rank and service:knownClient() then
        talent[5](context, rank)
    end
end

local function canDualWield(platform)
    local observed = platform:read(platform.api.CanDualWield)
    if type(observed) == "boolean" then
        return observed
    end
end

-- The context of the build a loadout is for: chosen by hand (`selection`), the
-- one of the second talent group (`build`) or the active one.
local function loadoutContext(service, member, profile, mode, selection, build)
    local core = service.core
    local profiles, platform, own = core.profiles, core.platform, member.guid == core.character
    if selection then
        -- Dual wield is the character's own capability, as for the automatic
        -- build: without it a one-hand pair could only be a partial estimate,
        -- and the hit band past the cap depends on it.
        local context = Upgrade.manualContext(member, selection.key, canDualWield(platform) or nil)
        -- Only the committed talents of the character count, never ranks the
        -- chosen role would assume.
        local scoring = context and profiles:scoringProfile(member.guid, profile)
        local talents = scoring and scoring.buildStatus == "committed" and scoring.talents
        if talents and type(talents.values) == "table" then
            local primary = scoring.combat and scoring.combat.primary
            applyAttributeTalent(service, context, talents.values, primary)
        end
        return context
    end
    local scoring = own and build or profiles:scoringProfile(member.guid, profile)
    local dual
    if own then
        dual = canDualWield(platform)
    end
    local context = Upgrade.context(member, scoring, scoring.combat and scoring.combat.primary, dual, mode)
    if context and own and context.buildStatus == "committed" and not context.simulation then
        applyAttributeTalent(service, context, context.buildIdentity.talents, context.primaryInput)
    end
    return context
end

-- What a diagnosis wants to know of a slot of the profile.
local function slotState(row, piece)
    if not row then
        return "row-missing"
    elseif row.id == false then
        return "empty-confirmed"
    elseif piece then
        return "resolved"
    elseif row.link then
        return "link-unresolved"
    elseif addon.Profile.id(row.id) then
        return "id-without-link"
    end
end

-- The pieces of a profile, each with the time it was seen. For the player,
-- `rows` are those of the hands and `pendingLinks` counts the pieces whose link
-- the client has not given yet.
local function wornPieces(service, profile, own, observedItems, trace)
    local worn = { equipment = {}, times = {}, rows = {}, pendingLinks = own and 0 or nil, pending = false }
    for _, slot in ipairs(addon.Profile.slots) do
        local row = profile.equipment[slot]
        if own and (slot == "MainHandSlot" or slot == "SecondaryHandSlot") then
            worn.rows[slot] = row
        end
        local pendingLink = own and row and row.id ~= false and row.pendingLink == true
        if pendingLink then
            worn.pendingLinks = worn.pendingLinks + 1
            worn.times[slot] = row.linkObservedAt
        elseif row then
            worn.times[slot] = row.observedAt
        end
        if observedItems and row and addon.Profile.id(row.id) then
            observedItems[row.id] = true
        end
        if row and row.id == false then
            worn.equipment[slot] = false
        elseif row and row.link then
            local item, issue = service:resolve(row.link, true)
            if item then
                local piece = addon.copy(item)
                piece.observedAt = worn.times[slot]
                if pendingLink then
                    piece.partial, piece.pendingLink = true, true
                end
                worn.equipment[slot] = piece
            elseif issue == "upgradeLoading" then
                worn.pending = true
            end
        end
        if trace and trace.slot == slot then
            trace.profileState = slotState(row, worn.equipment[slot]) or trace.profileState
        end
    end
    return worn
end

--- What a member wears and how it is valued. `mode` asks for another role
--- table, `selection` for a profile chosen by hand, and `build` replaces the
--- active build of the player's own character with the one of its second talent
--- group (ProfileReader.otherBuild). Without pieces or without a context the
--- player's loadout has neither; another member has none (nil).
function Service:loadout(member, mode, observedItems, trace, selection, build)
    self:checkVersion()
    local core = self.core
    local profiles, own = core.profiles, member.guid == core.character
    if selection and (not own or selection.owner ~= member.guid or selection.classID ~= member.classID) then
        return nil
    end
    local loadout = {
        own = own,
        level = member.level,
        personalRevision = own and (self.personalRevision or 0) or nil,
        personalOwner = own and member.guid or nil,
        manualSelection = selection,
    }
    local bare = own and loadout or nil
    if selection and (profiles.buildTransition or profiles.equipmentComparisonPending) then
        return bare
    end
    local localProfile = own and profiles:localProfile(member.guid)
    local profile = localProfile or not selection and profiles:memberProfile(member.guid)
    if not profile or not profile.equipment then
        return bare
    end
    local worn = wornPieces(self, profile, localProfile and true or false, observedItems, trace)
    local context = loadoutContext(self, member, profile, mode, selection, build)
    if not context then
        return bare
    end
    context.remoteHands, context.slotTimes = not own, worn.times
    if own then
        -- Only the player's own hit and expertise are readable; other
        -- members keep uncapped values and a partial mark. The current
        -- percentage is the character's (gear, race, talents), the cap
        -- bands are the scored role's, so a build chosen by hand uses it.
        -- A conversion the client does not answer is the level-60 one.
        local factors = self:ratingConversions(member)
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
        loadout.ratingCache, loadout.ratingRevision = factors, self.ratingRevision or 0
    end
    loadout.equipment, loadout.context = worn.equipment, context
    loadout.temporaryCache = self.temporaryCache
    loadout.temporaryProfile, loadout.temporaryRows = localProfile, worn.rows
    loadout.pendingEquippedLinks, loadout.pending = worn.pendingLinks, worn.pending
    loadout.referenceAt = core.platform:serverTime()
    if member.presence == "memberStatusOffline" then
        loadout.referenceAt = profile.lastLogoutAt
    end
    return loadout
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
    local loadout = addon.copy(held)
    loadout.second, loadout.activeLabel = second, label
    loadout.heldKey = (held.heldKey or "") .. "/" .. (second.loadout.heldKey or "")
    return loadout, worn
end
