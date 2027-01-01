local _, addon = ...
-- Equipaggiamento, the suggestions: which pieces are looked for in each slot,
-- which comparison counts as a gain, and the comparisons kept between two passes.
local Suggestions = {}
addon.UpgradeSuggestions = Suggestions
Suggestions.pilotSlots = {
    "HandsSlot",
    "BackSlot",
    "NeckSlot",
    "HeadSlot",
    "ShoulderSlot",
    "WristSlot",
    "ChestSlot",
    "WaistSlot",
    "LegsSlot",
    "FeetSlot",
    "Finger0Slot",
    "Finger1Slot",
    "Trinket0Slot",
    "Trinket1Slot",
    "MainHandSlot",
    "SecondaryHandSlot",
    "RangedSlot",
}

-- Item weapon subclass (Enum.ItemWeaponSubclass) to the skill line that
-- gates it; Miscellaneous (14) needs none. Fishing poles are not listed.
local weaponSkill = {
    [0] = 44,
    [1] = 172,
    [2] = 45,
    [3] = 46,
    [4] = 54,
    [5] = 160,
    [6] = 229,
    [7] = 43,
    [8] = 55,
    [10] = 136,
    [13] = 473,
    [15] = 173,
    [16] = 176,
    [18] = 226,
    [19] = 228,
}

-- Whether the character has trained the weapon kind of catalogue facts. When
-- no trained weapon skill has been read yet, the class filter of the
-- catalogue stands alone.
function Suggestions.proficient(facts, skills)
    if type(facts) ~= "table" or facts.class ~= 2 or facts.subclass == 14 then
        return true
    end
    if type(skills) ~= "table" or next(skills) == nil then
        return true
    end
    local skill = weaponSkill[facts.subclass]
    local row = skill and skills[skill]
    return type(row) == "table" and addon.isInteger(row.rank, 1, 65535) or false
end

-- Whether an item of this inventory type goes in the slot.
local function fits(slot, invType)
    for _, option in ipairs(addon.Upgrade.slotOptions(invType) or {}) do
        if option == slot then
            return true
        end
    end
    return false
end
Suggestions.fits = fits

local manualReasons = {
    buildEvidenceUnverified = true,
    genericInputsInferredOrIncomplete = true,
    buildInferredOrIncomplete = true,
    simulation = true,
    modelNotCalibrated = true,
    genericFallback = true,
}

-- Open points that the automatic build lists too (an enchant whose share of
-- the worn item is not verified): the estimate stays a "stima parziale".
local manualReasonPrefixes = { "enchantInclusionUnverified:" }

local function manualReason(reason)
    if manualReasons[reason] then
        return true
    end
    for _, prefix in ipairs(manualReasonPrefixes) do
        if type(reason) == "string" and reason:sub(1, #prefix) == prefix then
            return true
        end
    end
    return false
end

-- Whether the only open points of an estimate for a profile chosen by hand
-- are those of the simulation itself: nothing that arrives later completes it.
local function settledEstimate(result)
    for _, reason in ipairs(result.unknownReasons or {}) do
        if not manualReason(reason) then
            return false
        end
    end
    return true
end

-- A comparison made for the profile chosen by hand, admitted by the rules of
-- the automatic build: a complete delta always; with `estimates`, for the
-- catalogue and the expedition loot, also an incomplete one that points to a
-- gain (an enchanted worn item, an unscored Use or Equip effect), which the
-- list marks "stima parziale".
function Suggestions.manualEstimate(service, result, selection, estimates)
    if
        not selection
        or not result
        or result.manualSelection ~= selection
        or not result.simulation
        or result.buildStatus ~= "manual"
        or result.comparisonMetric ~= "score"
        or not result.item
        or result.deltaPartial and not (estimates and Suggestions.likelyGain(result))
        or not service:currentPersonalResult(result, selection)
        or not result.eligibility
        or result.eligibility.state ~= "known"
        or result.eligibility.value ~= true
    then
        return false
    end
    local kind, id = selection.key:match("^(%a+):(%w+)$")
    return result.modelId == id and result.modelKind == (kind == "model" and "specific" or "generic")
end

local function positive(service, result, selection, estimates)
    if selection then
        -- Bag capacity does not depend on the build: the same gate as the
        -- automatic build, for the comparison made for this profile.
        if result and result.comparisonMetric == "capacity" then
            return addon.Upgrade.isRecommendation(result) and service:currentPersonalResult(result, selection)
        end
        return Suggestions.manualEstimate(service, result, selection, estimates) and result.delta > 0
    end
    return addon.Upgrade.isRecommendation(result)
end
Suggestions.positive = positive

-- service:measure through the scan's memo: a pass after item arrivals makes
-- again only the comparisons of items read for the first time or read again.
function Suggestions.measure(service, input, loadout)
    local memo = service.inventoryMemo
    -- A comparison belongs to the profile it was made for, and to the
    -- client rating conversions it was valued with (a level-up retires it).
    local selection = loadout and loadout.manualSelection
    local key = tostring(input)
        .. (selection and "|" .. selection.key or "")
        .. (loadout and loadout.ratingRevision and "|r" .. loadout.ratingRevision or "")
        .. (loadout and loadout.heldKey and "|h" .. loadout.heldKey or "")
    local id = tonumber((addon.Order.item(input)))
    -- Only for a piece already worn is a copy at hand another question.
    if loadout and loadout.copies and addon.Upgrade.isWorn({ id = id or input }, loadout.equipment) then
        key = key .. "|c"
    end
    local entry = memo and memo[key]
    if entry then
        local reread = id and service.rereadAt and service.rereadAt[id]
        -- Bag capacity comparisons also depend on the bags worn.
        local bags = entry.bagRevision == (service.bagRevision or 0)
        -- A partial comparison stands until an item arrives or the bags
        -- change: either may complete it, so the next pass makes it again.
        local fresh = not entry.partial or entry.at == (service.arrivalRevision or 0) and bags
        if fresh and (not reread or reread <= entry.at) and (bags or not entry.capacity) then
            return entry.result, entry.reason, entry.candidate
        end
    end
    local measure = loadout and loadout.second and service.measureBoth or service.measure
    local result, reason, candidate = measure(service, input, loadout)
    -- Only final answers are kept: a partial comparison may complete later.
    -- An estimate for a profile chosen by hand is partial by nature: it is
    -- final when its only open points are those of the simulation.
    local final = reason ~= "upgradeLoading"
        and not (result and (result.partial or result.deltaPartial or result.buildTransitionPartial))
    if selection and result and reason ~= "upgradeLoading" and not final then
        final = settledEstimate(result) and Suggestions.manualEstimate(service, result, selection)
    end
    -- A partial comparison is kept too, for the passes that start before
    -- any item arrives (a skill-up, a bag update): the same inputs give the
    -- same estimate. One made for a build in transition is never kept.
    local keep = final or reason ~= "upgradeLoading" and not (result and result.buildTransitionPartial)
    if memo and keep then
        memo[key] = {
            result = result,
            reason = reason,
            candidate = candidate,
            partial = not final or nil,
            at = service.arrivalRevision or 0,
            bagRevision = service.bagRevision or 0,
            capacity = (result and result.comparisonMetric == "capacity" or candidate and candidate.bagKind)
                    and true
                or nil,
        }
    end
    return result, reason, candidate
end

-- Whether a piece may be suggested to a build: for armor the rule of the
-- comparison itself, so that what is looked for is what it accepts.
function Suggestions.wearable(facts, context, classID, level)
    if facts and facts.class == 4 and addon.Upgrade.isArmorSlot(facts) and facts.subclass then
        return (
            addon.Upgrade.recommendsArmor(
                { armor = true, invType = facts.invType, subclass = facts.subclass },
                context
            )
        )
    end
    return addon.DungeonLootModel.forClass(facts, classID, level)
end

-- Whether a piece belongs among those of a character: what the class wears, and the
--- lighter armor that may be suggested to one of its builds. `contexts` answers the
--- contexts of the builds, and is asked only when the class alone says no.
function Suggestions.suits(facts, classID, level, contexts)
    if addon.DungeonLootModel.forClass(facts, classID, level) then
        return true
    end
    for _, context in ipairs(contexts()) do
        if Suggestions.wearable(facts, context, classID, level) then
            return true
        end
    end
    return false
end

--- The builds of the character the pieces are chosen for: a double
-- specialization has two.
function Suggestions.buildsOf(loadout)
    local second = loadout.second and loadout.second.loadout
    return second and second.context and { loadout, second } or { loadout }
end

local function reviewedCandidates(slot, core, contexts)
    local reader = addon.RewardEquipmentReader
    if slot == "NeckSlot" then
        local candidates, quests = reader.neckCandidates(core, true)
        return candidates, "INVTYPE_NECK", quests
    elseif slot == "HeadSlot" then
        return reader.headCandidates(core, true, contexts), "INVTYPE_HEAD"
    elseif slot == "ShoulderSlot" then
        local candidates, quests = reader.shoulderCandidates(core, true, true, contexts)
        return candidates, "INVTYPE_SHOULDER", quests
    end
    local id, invType, sources, candidates = reader.catalogueCandidate(slot, true, core, contexts)
    if candidates and #candidates > 0 then
        return candidates, invType
    end
    if id and #sources > 0 then
        return { { id = id, sources = sources } }, invType
    end
end

-- The dungeon catalogue and the best of the other sources (WorldGear). The last
-- answer: whether these have a piece for the slot that is no better.
function Suggestions.catalogueCandidates(slot, core, loadout, step)
    local builds, contexts = Suggestions.buildsOf(loadout), {}
    for index, build in ipairs(builds) do
        contexts[index] = build.context
    end
    local candidates, invType, quests = reviewedCandidates(slot, core, contexts)
    local byID, rows = {}, {}
    for _, candidate in ipairs(candidates or {}) do
        -- The reader may keep its own rows: the sources join a copy.
        local row = { id = candidate.id, readSource = candidate.readSource, sources = {} }
        for index, source in ipairs(candidate.sources or {}) do
            row.sources[index] = source
        end
        rows[#rows + 1], byID[row.id] = row, row
    end
    local beaten = false
    for _, build in ipairs(builds) do
        local others, weaker = addon.WorldGear.candidates(core, slot, build, step)
        beaten = beaten or weaker
        for _, found in ipairs(others) do
            local known = byID[found.id]
            if not known then
                rows[#rows + 1], byID[found.id] = found, found
            else
                local have = {}
                for _, source in ipairs(known.sources) do
                    have[source.key] = true
                end
                for _, source in ipairs(found.sources) do
                    if not have[source.key] then
                        known.sources[#known.sources + 1] = source
                    end
                end
            end
        end
    end
    return #rows > 0 and rows or candidates, invType, quests, beaten
end

local pairedSlots = { "Finger0Slot", "Finger1Slot", "Trinket0Slot", "Trinket1Slot" }

--- What each worn ring and trinket adds by itself: a new one is compared with
--- the weaker of the two only, the stronger is judged by these.
function Suggestions.wornWorth(loadout)
    local worth = {}
    if not loadout.context.weights then
        return worth
    end
    for _, slot in ipairs(pairedSlots) do
        local item = loadout.equipment[slot]
        worth[slot] = item and addon.Upgrade.itemScore(item, slot, loadout.context) or nil
    end
    return worth
end

-- The roles a class can fill; the detail shows the gain for each.
local roleModes = {
    [1] = { "TANK", "physical" },
    [2] = { "TANK", "physical", "HEALER" },
    [5] = { "HEALER", "caster" },
    -- An Enhancement Shaman tanks dungeons (Rockbiter, Spirit Weapons).
    [7] = { "TANK", "physical", "caster", "HEALER" },
    [11] = { "TANK", "physical", "caster", "HEALER" },
}
Suggestions.roleModes = roleModes

-- `pause` lets a frame go between one role and the next.
function Suggestions.roleContexts(service, member, pause)
    local roles = {}
    for _, mode in ipairs(roleModes[member.classID] or {}) do
        if pause then
            pause()
        end
        local loadout = service:loadoutOwned(member, mode)
        if loadout and loadout.context then
            roles[#roles + 1] = { mode = mode, context = loadout.context, equipment = loadout.equipment }
        end
    end
    return #roles > 1 and roles or nil
end

-- An incomplete comparison that still points to a gain: Per me and the loot of
-- an expedition list it as "stima parziale".
function Suggestions.likelyGain(result, reason, candidate)
    if
        not result
        or not result.item
        or result.eligibility and result.eligibility.value == false
        or result.item.eligibility and result.item.eligibility.value == false
        or candidate and candidate.eligibility and candidate.eligibility.value == false
        or reason == "upgradeIneligible"
        or reason == "upgradeArmorMismatch"
        -- Only a likely gain is worth listing as an estimate: an incomplete
        -- comparison that already scores lower is never shown as an upgrade.
        or not (type(result.delta) == "number" and result.delta > 0)
        or result.buildTransitionPartial
        or result.armorConditional
    then
        return false
    end
    -- A replaced item whose new link is still unread is not the worn item.
    for _, equipped in pairs(result.equipped or {}) do
        if equipped and equipped.pendingLink then
            return false
        end
    end
    return true
end
