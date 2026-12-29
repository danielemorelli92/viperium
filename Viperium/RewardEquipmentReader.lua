local _, addon = ...
local Reader = {}
addon.RewardEquipmentReader = Reader

local catalogue = addon.DungeonCatalogue

-- Use the source index directly: the Attività shortlist has already discarded
-- alternatives by score. Candidate IDs here come from a small reviewed catalogue.
function Reader.dungeonSources(key, id, state, ordinaryEntrance)
    local sources = {}
    for _, group in ipairs(catalogue.sources(key, id)) do
        local boss = group.kind == "boss"
        sources[#sources + 1] = {
            key = ("dungeon:%s:%s:%d"):format(key, group.kind, group.id),
            kind = "dungeon",
            dungeon = key,
            name = catalogue.sourceName(group),
            drop = "possible",
            ordinaryEntrance = ordinaryEntrance,
            -- Forever: a group member can open the outdoor gate with the Skeleton Key.
            hint = key == "scholomance" and { reason = "rewardScholomanceGate" } or nil,
            state = state,
            effort = boss and "high" or nil,
            effortReason = boss and addon.L.rewardDungeonBossDrop or nil,
        }
    end
    return sources
end

-- Dungeons whose loot can still matter at a level: those the character can
-- enter (a few levels of margin) and that are not far below it; raids at 60.
local dungeonAbove, dungeonBelow = 3, 12
function Reader.dungeonRelevant(key, level)
    local entry = addon.DungeonData.instances[key]
    local range = entry and entry.level
    if not range or type(level) ~= "number" then
        return false
    end
    if entry.raid then
        return level >= 60
    end
    return range[1] <= level + dungeonAbove and range[2] >= level - dungeonBelow
end

-- Required levels read in earlier sessions, so an item the character cannot
-- wear yet is not requested from the server again. Kept in the character's
-- private record under the engine version.
function Reader.knownLevels(core)
    local record = core.private and core.private:record()
    if type(record) ~= "table" then
        return nil
    end
    local cache = record.upgradeItemLevels
    local build = addon.ReadCache.buildKey(core)
    if
        type(cache) ~= "table"
        or cache.engine ~= addon.Upgrade.version
        or cache.build ~= build
        or type(cache.levels) ~= "table"
    then
        cache = { engine = addon.Upgrade.version, build = build, levels = {} }
        record.upgradeItemLevels = cache
    end
    return cache.levels
end

-- Dungeon loot of the whole catalogue for a slot, for the active character:
-- what the class wears, from dungeons that suit the level, without items
-- already known to need a higher level. Higher dungeons come first, so
-- their items are requested first. With `contexts`, the builds of the
-- character, what one of them may be suggested.
function Reader.dungeonCandidates(core, slot, contexts)
    local member = core.roster and core.roster.members[core.character]
    local level, classID = member and member.level, member and member.classID
    if type(level) ~= "number" or not classID then
        return {}
    end
    local platform = core.platform
    local known = Reader.knownLevels(core) or {}
    local function suits(facts)
        for _, context in ipairs(contexts or {}) do
            if addon.UpgradeSuggestions.wearable(facts, context, classID, level) then
                return true
            end
        end
        return not contexts and addon.DungeonLootModel.forClass(facts, classID, level)
    end
    local rows = {}
    for _, row in ipairs(catalogue.slotItems(platform, slot)) do
        local required = known[row.id]
        if
            not (type(required) == "number" and required > level)
            and suits(catalogue.itemFacts(platform, row.id))
        then
            local top
            for _, key in ipairs(row.dungeons) do
                if Reader.dungeonRelevant(key, level) then
                    local range = addon.DungeonData.instances[key].level
                    top = math.max(top or 0, range[2])
                end
            end
            if top then
                rows[#rows + 1] = { row = row, top = top }
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.top ~= b.top then
            return a.top > b.top
        end
        return a.row.id < b.row.id
    end)
    local entries = {}
    for _, entry in ipairs(rows) do
        local dungeons = {}
        for _, key in ipairs(entry.row.dungeons) do
            if Reader.dungeonRelevant(key, level) then
                dungeons[#dungeons + 1] = key
            end
        end
        entries[#entries + 1] = { id = entry.row.id, dungeons = dungeons }
    end
    return entries
end

local function extendCatalogueCandidates(slot, candidates, core, contexts)
    local entries = core and Reader.dungeonCandidates(core, slot, contexts) or {}
    local byID = {}
    for _, candidate in ipairs(candidates) do
        byID[candidate.id] = candidate
    end
    for _, entry in ipairs(entries) do
        local candidate = byID[entry.id]
        local existing = {}
        for _, source in ipairs(candidate and candidate.sources or {}) do
            existing[source.key] = true
        end
        for _, dungeon in ipairs(entry.dungeons) do
            for _, source in ipairs(Reader.dungeonSources(dungeon, entry.id, "unknown")) do
                if not existing[source.key] then
                    if not candidate then
                        candidate = { id = entry.id, sources = {} }
                        byID[entry.id] = candidate
                        candidates[#candidates + 1] = candidate
                    end
                    candidate.sources = candidate.sources or {}
                    candidate.sources[#candidate.sources + 1] = source
                    existing[source.key] = true
                end
            end
        end
    end
    return candidates
end

local function slotComparison(core, candidates, slot, invType, strict, trace)
    local service = core.upgrades
    if not core:verified() then
        return nil, "unavailable"
    end
    if core.profiles.equipmentComparisonPending then
        return nil, "upgradeLoading"
    end
    local member = core.roster.members[core.character]
    if trace and (slot == "ShoulderSlot" or slot == "NeckSlot") then
        trace.slot = slot
    end
    local loadout = member and service:loadoutOwned(member, nil, nil, trace and trace.slot and trace)
    if not loadout or not loadout.context or not loadout.equipment then
        return nil, "upgradeNoEquipment"
    end
    local byLink
    if trace then
        byLink = {}
        local equipped = loadout.equipment[slot]
        trace.equipped = equipped == false and "empty"
            or type(equipped) == "table" and "equipped"
            or "unknown"
    end
    local function measure(link)
        local comparison, problem, item = service:measure(link, loadout, false)
        local eligibility = item and item.eligibility
        local excluded = not comparison
            and eligibility
            and eligibility.state == "known"
            and eligibility.value == false
        local entry = byLink and byLink[link]
        if entry then
            if not comparison then
                entry.outcome = excluded and "excluded" or (problem or "unknown")
            elseif comparison.slot ~= slot or comparison.comparisonMetric ~= "score" then
                entry.outcome = "other-slot"
            elseif not service:currentPersonalResult(comparison) then
                entry.outcome = "stale"
            elseif
                comparison.partial
                or comparison.deltaPartial
                or comparison.dataConfidence ~= "observed"
            then
                entry.outcome = "partial"
            else
                entry.outcome = addon.Upgrade.isRecommendation(comparison) and "positive" or "not-positive"
            end
        end
        return comparison, excluded, problem
    end
    local function current(comparison)
        return service:currentPersonalResult(comparison)
    end
    local rows, pending, scored, incomplete = {}, false, {}, nil
    for _, candidate in ipairs(candidates) do
        local entry
        if trace then
            entry = { id = candidate.id, outcome = "not-measured" }
            trace[#trace + 1] = entry
        end
        if strict or #candidate.sources > 0 then
            local item, problem = service:resolve(candidate.id, true)
            if item and item.invType == invType and item.link and item.identity then
                if entry then
                    byLink[item.link] = entry
                end
                local sources = candidate.sources
                if strict then
                    sources = nil
                    local comparison, notApplicable, measureProblem = measure(item.link)
                    if not comparison then
                        if
                            measureProblem
                            and not notApplicable
                            and measureProblem ~= "upgradeArmorMismatch"
                        then
                            incomplete = true
                        end
                    elseif comparison.slot == slot and comparison.comparisonMetric == "score" then
                        if
                            not current(comparison)
                            or comparison.partial
                            or comparison.deltaPartial
                            or comparison.dataConfidence ~= "observed"
                        then
                            incomplete = true
                        elseif addon.Upgrade.isRecommendation(comparison) then
                            scored[item.link] = comparison
                            sources = candidate.sources or { candidate.readSource(core.platform) }
                        end
                    end
                end
                if entry and sources then
                    entry.routes = #sources
                end
                for _, source in ipairs(sources or {}) do
                    rows[#rows + 1] =
                        { key = item.identity, item = item.link, name = item.name, source = source }
                end
            else
                if entry then
                    entry.outcome = problem or "item-unread"
                end
                if problem == "upgradeLoading" then
                    pending = true
                end
            end
        end
    end
    local rewards = addon.RewardEquipment
    local cache = rewards.buildCache(rows, strict and function(link)
        return scored[link]
    end or measure, current)
    local result = rewards.project(cache)
    result.cache = cache
    result.current = loadout.equipment[slot]
    result.pending = pending
    result.incomplete = incomplete
    return result
end

function Reader.head(core, candidates, trace)
    return slotComparison(core, candidates, "HeadSlot", "INVTYPE_HEAD", false, trace)
end

function Reader.darkmoonSource(platform)
    local needed = 1200
    local source = {
        key = "event:darkmoon:14828:19491",
        kind = "event",
        name = "Gelvas Grimegate",
        state = "unknown",
        detail = addon.L.rewardDarkmoonCountUnknown,
        -- Forever quest 7981, a ticket turn-in during the faire; not vendor stock.
        offer = addon.L.rewardDarkmoonObservedOffer:format(needed),
    }
    local api = platform.api
    local count = platform:read(
        api.C_Item and api.C_Item.GetItemCount or api.GetItemCount,
        19182,
        false,
        false,
        false,
        false
    )
    if addon.isInteger(count, 0, 10000000) then
        source.detail = addon.L.rewardDarkmoonCount:format(count, needed)
        if count < needed then
            source.state = "locked"
            source.detail = source.detail .. " " .. addon.L.rewardDarkmoonShort:format(needed - count)
        end
    end
    return source
end

function Reader.blacksmithSource(profile, platform)
    local data = addon.RewardRecipeMaterials.blacksmith(profile, platform)
    local source = {
        key = "craft:164:9935",
        kind = "craft",
        number = 164,
        name = addon.L.rewardBlacksmithing,
        state = "unknown",
        hint = data.hint,
    }
    if data.materialsState == "missing" and not data.hasUnknownMaterials then
        source.state = "locked"
        source.effort = "moderate"
        source.effortReason =
            addon.L.rewardCraftMissing:format(data.materials[1].missing, data.materials[2].missing)
    elseif data.materialsState == "known" then
        -- Stored personal recipe evidence does not capture current craftability.
        source.detail = addon.L.rewardCraftRequirementsUnknown
    end
    return source
end

local function reputation(platform, key, factionID, minimumRank)
    local api = platform.api.C_Reputation
    local at = platform:serverTime()
    local native = api and platform:read(api.GetFactionDataByID, factionID)
    if type(native) == "table" and platform:plain(native.factionID) == factionID then
        local rank = platform:plain(native.reaction)
        return addon.RewardWorldSources.reputation(
            { key = key, factionID = factionID, minimumRank = minimumRank },
            { value = { [factionID] = { rank = rank, observedAt = at } }, observedAt = at },
            at
        )
    end
end

function Reader.everlookSource(platform)
    local source = {
        key = "reputation:577:265577",
        kind = "reputation",
        name = "Zippie Fizzbolt",
        state = "unknown",
        detail = addon.L.rewardEverlookUnknown,
        -- ForeverDB in-game merchant observation, not current stock or final price.
        offer = addon.L.rewardEverlookObservedOffer,
    }
    local data = reputation(platform, source.key, 577, 5)
    if data then
        source.state = data.state
        if data.minimumMet == true then
            source.detail = addon.L.rewardEverlookRankMet
        elseif data.minimumMet == false then
            source.detail = addon.L.rewardEverlookRankMissing
        end
    end
    return source
end

local function darkspearSource(platform)
    local source = {
        key = "reputation:2798:263570",
        kind = "reputation",
        name = "Creeg Bothunk",
        state = "unknown",
        detail = addon.L.rewardDarkspearUnknown,
        offer = addon.L.rewardDarkspearObservedVendor,
    }
    local data = reputation(platform, source.key, 2798, 8)
    if data then
        source.state = data.state
        if data.minimumMet == true then
            source.detail = addon.L.rewardDarkspearRankMet
        elseif data.minimumMet == false then
            source.detail = addon.L.rewardDarkspearRankMissing
        end
    end
    return source
end

-- Pinned QuestUtils uses these getters with an explicit quest ID. Never
-- select a journal row, request data, or substitute a catalogue reward here.
Reader.rewardQuestIDs = { 94972, 93848, 2904 }

function Reader.rewardTurnedIn(core, id)
    for _, questID in ipairs(Reader.rewardQuestIDs) do
        if questID == id then
            local pending = core.rewardTurnIns or {}
            pending[id] = core.character
            core.rewardTurnIns = pending
            return true
        end
    end
    return false
end

local function questReady(core, questID)
    local platform = core.platform
    local log = platform.api.C_QuestLog
    local onQuest = log and platform:read(log.IsOnQuest, questID)
    local pending = core.rewardTurnIns
    if pending and pending[questID] and pending[questID] == core.character then
        -- A turn-in can arrive before the journal stops reporting the quest.
        if onQuest == false then
            pending[questID] = nil
        end
        return false
    end
    return log and onQuest == true and platform:read(log.ReadyForTurnIn, questID) == true
end

local function questChoiceSource(core, questID, itemID, name, detail)
    local platform = core.platform
    local api = platform.api
    if not questReady(core, questID) or platform:read(api.HaveQuestRewardData, questID) == false then
        return nil
    end
    local count = platform:read(api.GetNumQuestLogChoices, questID)
    if not addon.isInteger(count, 1, 8) or type(api.GetQuestLogChoiceInfo) ~= "function" then
        return nil
    end
    for index = 1, count do
        local ok, _, _, _, _, usable, item = pcall(api.GetQuestLogChoiceInfo, index, questID)
        if ok and platform:plain(usable) == true and platform:plain(item) == itemID then
            return {
                key = ("quest:%d:%d"):format(questID, itemID),
                kind = "quest",
                questID = questID,
                name = name,
                state = "ready",
                detail = detail,
            }
        end
    end
end

local function twilightChoiceSource(core)
    return questChoiceSource(core, 94972, 279859, addon.L.rewardTwilightQuest, addon.L.rewardTwilightChoice)
end

function Reader.neckCandidates(core, includeCatalogue)
    local candidates = {
        { id = 19491, readSource = Reader.darkmoonSource },
        -- Forever 71346 server evidence: neck, equip level 39. The canonical
        -- comparison checks the observed item and the current character.
        -- https://theforeverera.com/en/items/7722/
        { id = 7722, sources = Reader.dungeonSources("scarletCathedral", 7722, "unknown") },
    }
    local source = twilightChoiceSource(core)
    if source then
        candidates[#candidates + 1] = { id = 279859, sources = { source } }
    end
    if includeCatalogue then
        candidates = extendCatalogueCandidates("NeckSlot", candidates, core)
    end
    return candidates, { [94972] = source ~= nil }
end

function Reader.pilotNeck(core, trace)
    if not core:verified() then
        return nil, "unavailable"
    end
    if core.profiles.equipmentComparisonPending then
        return nil, "upgradeLoading"
    end
    local candidates = Reader.neckCandidates(core)
    return slotComparison(core, candidates, "NeckSlot", "INVTYPE_NECK", true, trace)
end

local function hermitSource(core)
    return questChoiceSource(core, 93848, 275737, addon.L.rewardHermitQuest, addon.L.rewardHermitChoice)
end

local function fairywingSource(core)
    return questChoiceSource(core, 2904, 9536, addon.L.rewardFairywingQuest, addon.L.rewardFairywingChoice)
end

local questSources = {
    [94972] = twilightChoiceSource,
    [93848] = hermitSource,
    [2904] = fairywingSource,
}

--- Whether a quest can still give its piece. Only the reviewed ones are read
--- in the journal: nothing speaks against the others.
function Reader.rewardQuestAvailable(core, id)
    local read = questSources[id]
    return not read or read(core) ~= nil
end

function Reader.shoulderCandidates(core, observeChoices, includeCatalogue, contexts)
    -- Forever 71346: 14503 is an observed Ras Frostwhisper drop; 272105
    -- an observed Horde merchant offer. Neither proves current access.
    local candidates = {
        { id = 14503, sources = Reader.dungeonSources("scholomance", 14503, "unknown") },
        -- Forever 71346: equip level 37, Glutton loot observed in Razorfen Downs.
        -- https://foreverdb.net/item/10774-fleshhide-shoulders
        -- Wowhead Forever 1.60.1 lists entrance and optional quests separately.
        { id = 10774, sources = Reader.dungeonSources("razorfenDowns", 10774, "unknown", true) },
        { id = 5404, sources = Reader.dungeonSources("wailingCaverns", 5404, "unknown") },
    }
    local platform = core.platform
    if platform:read(platform.api.UnitFactionGroup, "player") == "Horde" then
        candidates[#candidates + 1] = { id = 272105, readSource = darkspearSource }
    end
    local observed = {}
    local function appendQuest(questID, itemID)
        local read = questSources[questID]
        if observeChoices then
            local source = read(core)
            observed[questID] = source ~= nil
            if source then
                candidates[#candidates + 1] = { id = itemID, sources = { source } }
            end
        elseif questReady(core, questID) then
            candidates[#candidates + 1] = {
                id = itemID,
                readSource = function()
                    return read(core)
                end,
            }
        end
    end
    appendQuest(93848, 275737)
    appendQuest(2904, 9536)
    if includeCatalogue then
        candidates = extendCatalogueCandidates("ShoulderSlot", candidates, core, contexts)
    end
    return candidates, observed
end

function Reader.pilotShoulder(core, trace)
    if not core:verified() then
        return nil, "unavailable"
    end
    if core.profiles.equipmentComparisonPending then
        return nil, "upgradeLoading"
    end
    local candidates = Reader.shoulderCandidates(core)
    return slotComparison(core, candidates, "ShoulderSlot", "INVTYPE_SHOULDER", true, trace)
end

function Reader.leatherworkingSource(profile, platform)
    local professions = profile and profile.professions
    local removed = professions and professions.removed
    local learned
    local name

    if professions and professions.values then
        for _, row in ipairs(professions.values) do
            if row.id == 165 then
                learned = true
                name = row.name
                break
            end
        end
    end

    if removed and removed[165] == true then
        learned = false
        name = nil
    end

    local group = profile and profile.recipes and profile.recipes[165]
    local row = group and group.values and group.values[10507]
    local observed = learned == true and row ~= nil and row.output ~= nil and row.output.item == 8176

    local readable = learned == true
        and group == nil
        and addon.RewardRecipeMaterials.canReadCrafts(platform, 165)

    return {
        key = "craft:165:10507",
        kind = "craft",
        number = 165,
        name = addon.L.professionNames[165],
        state = "unknown",
        detail = addon.L.rewardCraftRequirementsUnknown,
        hint = addon.RewardEvidence.profession(observed, learned, readable, name),
    }
end

function Reader.headCandidates(core, includeCatalogue, contexts)
    local profile = core.profiles:localProfile(core.character)
    local candidates = {
        { id = 274609, sources = Reader.dungeonSources("drownedCity", 274609, "unknown") },
        { id = 7922, sources = { Reader.blacksmithSource(profile, core.platform) } },
        { id = 274756, sources = { Reader.everlookSource(core.platform) } },
        { id = 8176, sources = { Reader.leatherworkingSource(profile, core.platform) } },
    }
    if includeCatalogue then
        candidates = extendCatalogueCandidates("HeadSlot", candidates, core, contexts)
    end
    return candidates
end

function Reader.pilotHead(core, trace)
    if not core:verified() then
        return nil, "unavailable"
    end
    if core.profiles.equipmentComparisonPending then
        return nil, "upgradeLoading"
    end
    return Reader.head(core, Reader.headCandidates(core), trace)
end

local additionalSlots = {
    HandsSlot = { id = 5970, dungeon = "wailingCaverns", invType = "INVTYPE_HAND" },
    BackSlot = { id = 6449, dungeon = "wailingCaverns", invType = "INVTYPE_CLOAK" },
    WristSlot = { id = 19508, dungeon = "scarletCathedral", invType = "INVTYPE_WRIST" },
    ChestSlot = { id = 6473, dungeon = "wailingCaverns", invType = "INVTYPE_CHEST" },
    FeetSlot = { id = 10411, dungeon = "wailingCaverns", invType = "INVTYPE_FEET" },
    WaistSlot = { id = 10412, dungeon = "wailingCaverns", invType = "INVTYPE_WAIST" },
    LegsSlot = { id = 10410, dungeon = "wailingCaverns", invType = "INVTYPE_LEGS" },
}

-- Slots covered by the dungeon catalogue alone, without a reviewed baseline
-- item: rings, trinkets, weapons and the ranged slot (relics included).
local catalogueSlots = {
    Finger0Slot = true,
    Finger1Slot = true,
    Trinket0Slot = true,
    Trinket1Slot = true,
    MainHandSlot = true,
    SecondaryHandSlot = true,
    RangedSlot = true,
}

function Reader.catalogueCandidate(slot, includeCatalogue, core, contexts)
    if catalogueSlots[slot] then
        return nil, nil, {}, includeCatalogue and extendCatalogueCandidates(slot, {}, core, contexts) or nil
    end
    local candidate = additionalSlots[slot]
    if candidate then
        local sources = Reader.dungeonSources(candidate.dungeon, candidate.id, "unknown")
        local candidates
        if includeCatalogue then
            local baseline = #sources > 0 and { { id = candidate.id, sources = sources } } or {}
            candidates = extendCatalogueCandidates(slot, baseline, core, contexts)
        end
        return candidate.id, candidate.invType, sources, candidates
    end
end

function Reader.supportsAdditionalSlot(slot)
    return additionalSlots[slot] ~= nil
end

function Reader.readAdditionalSlot(core, slot, trace)
    local id, invType, sources = Reader.catalogueCandidate(slot)
    if not id then
        return nil, "rewardSlotNotCovered"
    end
    return slotComparison(core, { { id = id, sources = sources } }, slot, invType, true, trace)
end
