local _, addon = ...
-- The comparison of two pieces, in words: why the gain is what it is, line by
-- line, and the effects of the pieces with what they count for.
local L, Widgets = addon.L, addon.Widgets
local P = addon.ComparisonPresentation
local Comparison = addon.UpgradeComparisonView

local function add(lines, text)
    lines[#lines + 1] = text
end

--- The stats a comparison changes, the ones that weigh most first. A rating is
--- told in percent, when its conversion is known.
function Comparison.changes(result)
    local rows = {}
    for key, change in pairs(result.changes) do
        local _, moves = P.number(change.delta, 2, true)
        local points, weighs = P.number(change.points, 2, true)
        if moves ~= 0 or weighs ~= 0 then
            local factor = result.ratingFactors and result.ratingFactors[key]
            local amount, sign = P.number(change.delta * (factor or 1), 2, true)
            rows[#rows + 1] = {
                key = key,
                label = (factor and L.upgradeRatingStats or L.upgradeStats)[key],
                moves = moves ~= 0,
                amount = factor and amount .. "%" or amount,
                sign = sign,
                scored = factor or weighs ~= 0,
                points = points,
                weight = math.abs(change.points),
            }
        end
    end
    table.sort(rows, function(a, b)
        if a.weight ~= b.weight then
            return a.weight > b.weight
        end
        return a.key < b.key
    end)
    return rows
end

-- The build the score is made for, and when its numbers were read.
local function addBuild(lines, result)
    if result.dataConfidence == "observed" then
        add(lines, L.comparisonDataObserved)
    end
    local labels = P.labels(result)
    if #labels > 0 then
        add(lines, table.concat(labels, " · "))
    end
    if result.referenceAt then
        add(lines, L.comparisonReferenceAt:format(addon.CalendarWords.shortMoment(result.referenceAt)))
    end
    if P.metric(result) == "score" then
        local version, level = P.number(result.modelVersion, 0), P.number(result.level, 0)
        add(lines, L.comparisonModelVersion:format(version, level))
    end
    P.reasons(result, lines)
    if result.striderKickMeleeNote then
        add(lines, L.comparisonStriderKickMelee)
    end
    if result.mutilateDaggerWarning then
        add(lines, L.comparisonMutilateDaggers)
    end
end

local function addBag(lines, result)
    local used = result.bag.used
    if used then
        add(lines, L.upgradeBagUsed:format(used))
        if used > result.candidateCapacity then
            add(lines, L.upgradeBagOccupied)
        end
    end
end

-- The model, the kind of armor and what the points are made of.
local function addScore(lines, result)
    add(lines, L.upgradeUsingScale:format(L.upgradeModes[result.modelId] or L.comparisonUnknown))
    if result.outsideArmorPreference then
        add(lines, L.upgradeArmorMismatch)
    elseif result.lighterArmor then
        add(lines, L.upgradeLighterArmor)
    end
    if result.armorConditional then
        add(lines, L.upgradeArmorConditional)
    end
    local parts = result.scoreBreakdown
    add(
        lines,
        L.comparisonBreakdown:format(
            P.number(parts.item, 2, true),
            P.number(parts.set, 2, true),
            (P.number(parts.effect, 2, true))
        )
    )
end

local function addStats(lines, changes)
    for _, row in ipairs(changes) do
        add(
            lines,
            (row.scored and L.upgradeStat or L.upgradeRawStat):format(row.label, row.amount, row.points)
        )
    end
end

local function addCaps(lines, result)
    for _, stat in ipairs({ "hit", "expertise" }) do
        local cap = result.caps and result.caps[stat]
        if cap then
            local now, after, enough = P.number(cap.current, 1), P.number(cap.after, 1), P.number(cap.cap, 1)
            add(lines, L.upgradeCapLine:format(L.upgradeCapStats[stat], now, after, enough))
        end
    end
end

-- The talents that make more of a stat, or another one of it: what the page says
-- of them when the stat changes.
local conversions = {
    { ratio = "mentalDexterityRatio", stat = "intellect", text = L.comparisonMentalDexterity },
    { ratio = "ancestralKnowledgeRatio", stat = "intellect", text = L.comparisonAncestralKnowledge },
    { ratio = "livingSpiritRatio", stat = "spirit", text = L.comparisonLivingSpirit },
    { ratio = "heartIntellectRatio", stat = "intellect", text = L.comparisonHeartIntellect },
    { ratio = "arcaneMindIntellectRatio", stat = "intellect", text = L.comparisonArcaneMindIntellect },
    { ratio = "spiritualGuidanceRatio", stat = "spirit", text = L.comparisonSpiritualGuidance },
}

local function addTalents(lines, result)
    for _, rule in ipairs(conversions) do
        local ratio, change = result[rule.ratio], result.changes[rule.stat]
        if ratio and change and change.delta ~= 0 then
            add(lines, rule.text:format((P.number(ratio * 100, 0))))
        end
    end
end

-- The block of two shields, when the score of the build does not count it.
local function addShields(lines, result)
    local offered, worn = result.item, result.equipped.SecondaryHandSlot
    if
        result.blockValueScored
        or result.slot ~= "SecondaryHandSlot"
        or offered.invType ~= "INVTYPE_SHIELD"
        or not worn
        or worn.invType ~= "INVTYPE_SHIELD"
    then
        return
    end
    local function number(value, signed)
        return (P.number(value, 2, signed))
    end
    local before, after = addon.Upgrade.shieldBlockValue(worn), addon.Upgrade.shieldBlockValue(offered)
    local line = L.upgradeShieldBlockValue:format(number(before), number(after))
    if before and after then
        line = line .. L.upgradeShieldBlockDelta:format(number(after - before, true))
    end
    add(lines, line)
end

local function addSpeed(lines, result)
    if result.item.speed then
        local worn = result.equipped[result.slot]
        local speed = worn and worn.speed and P.number(worn.speed, 2) or L.none
        add(lines, L.upgradeSpeed:format(P.number(result.item.speed, 2), speed))
    end
end

-- What the player has to look at before trusting the gain.
local function addConditions(lines, result)
    if result.combinationPartial then
        add(lines, L.upgradeHandConditional)
    end
    if result.uniquePartial then
        add(lines, L.upgradeUniqueConditional)
    end
end

local function temporaryLabel(slot, state)
    local label = state == "active" and L.upgradeTemporary
        or state == "inactive" and L.upgradeTemporaryInactive
        or nil
    return label and label:format(L.equipmentSlots[slot])
end

-- The slot where the piece may gain more, less surely than in the one shown.
local function addAlternative(lines, other)
    add(lines, P.alternative(other))
    addConditions(lines, other)
    for _, hand in ipairs({ "MainHandSlot", "SecondaryHandSlot" }) do
        if other.temporary[hand] == "active" then
            add(lines, temporaryLabel(hand, "active"))
        end
    end
end

--- Why the gain is what it is, line by line. `changes` comes from
--- Comparison.changes; `effects`, when the player asked for them, from
--- Comparison.effects.
function Comparison.explanation(result, changes, effects)
    local lines = {}
    addBuild(lines, result)
    if P.metric(result) == "capacity" then
        addBag(lines, result)
        return lines
    end
    addScore(lines, result)
    addStats(lines, changes)
    addCaps(lines, result)
    if result.wandDpsUnweighted then
        add(lines, L.comparisonWandDpsUnweighted)
    end
    addTalents(lines, result)
    addShields(lines, result)
    addSpeed(lines, result)
    addConditions(lines, result)
    if result.partialAlternative then
        addAlternative(lines, result.partialAlternative)
    end
    if result.observedAt then
        add(lines, L.profileObserved:format(addon.CalendarWords.shortMoment(result.observedAt)))
    end
    for _, line in ipairs(effects or {}) do
        add(lines, line)
    end
    return lines
end

-- The rank of a piece, its effects and its enchant, under its name.
local function addPiece(lines, item, heading)
    local block = {}
    if item.upgradeRank then
        add(block, L.upgradeRank:format(item.upgradeRank.current, item.upgradeRank.maximum))
    end
    for _, effect in ipairs(item.effects or {}) do
        add(block, L.upgradeEffectKind[effect.kind]:format(Widgets.display(effect.text)))
    end
    local enchant = item.permanentEnchant
    if enchant and enchant.state == "known" then
        add(
            block,
            enchant.value == 0 and L.upgradeEnchantAbsent or L.upgradeEnchantObserved:format(enchant.value)
        )
    end
    local stats = {}
    for stat in pairs(item.enchantStats or {}) do
        stats[#stats + 1] = stat
    end
    table.sort(stats)
    for _, stat in ipairs(stats) do
        local amount = P.number(item.enchantStats[stat], 2, true)
        add(block, L.upgradeEnchantStat:format(L.upgradeStats[stat], amount))
    end
    if #block > 0 then
        add(lines, heading:format(Widgets.display(addon.GameNames.item(item.name))))
        for _, line in ipairs(block) do
            add(lines, line)
        end
    end
end

local function addSet(lines, set)
    local name = addon.ItemSetNames[set.id] or L.upgradeUnknownSet .. " #" .. set.id
    local label = set.complete and L.upgradeSetComplete or L.upgradeSetPartial
    add(lines, label:format(name, set.before, set.after))
    for _, bonus in ipairs(set.bonuses) do
        local change = bonus.after and L.upgradeSetActivated or L.upgradeSetDeactivated
        add(lines, L.upgradeSetThreshold:format(bonus.threshold, change))
        add(lines, L.upgradeSetContribution:format((P.number(bonus.points, 2, true))))
    end
end

--- The effects of the pieces, their enchants and their sets, line by line.
function Comparison.effects(_, result)
    local lines = {}
    addPiece(lines, result.item, L.upgradeEffectCandidate)
    for _, slot in ipairs(result.replace) do
        if result.equipped[slot] then
            addPiece(lines, result.equipped[slot], L.upgradeEffectEquipped)
        end
        add(lines, temporaryLabel(slot, result.temporary[slot]))
    end
    for _, set in ipairs(result.sets) do
        addSet(lines, set)
    end
    for _, effect in ipairs(result.effects) do
        if effect.state == "counted" then
            local sign = effect.after and "+ " or "- "
            add(lines, sign .. Widgets.display(effect.text) .. ": " .. L.upgradeEffectCounted)
        end
    end
    return lines
end
