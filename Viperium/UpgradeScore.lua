local _, addon = ...
-- What an item is worth in a slot, stat by stat, and what counts toward the
-- cap of a stat.
local Upgrade = addon.Upgrade
local talentRules = Upgrade.Weights.talents

-- The order in which the stats are added up and listed.
local statOrder = {
    "strength",
    "agility",
    "stamina",
    "intellect",
    "spirit",
    "armor",
    "attackPower",
    "feralAttackPower",
    "rangedAttackPower",
    "spellPower",
    "spellDamage",
    "holyDamage",
    "fireDamage",
    "natureDamage",
    "frostDamage",
    "shadowDamage",
    "arcaneDamage",
    "spellPiercing",
    "physicalDamage",
    "healing",
    "defense",
    "dodge",
    "parry",
    "blockRating",
    "blockValue",
    "hit",
    "expertise",
    "crit",
    "haste",
    "mana",
    "weaponDps",
    "attackSpeed",
    "spellHit",
    "spellCrit",
    "rangedHit",
    "rangedCrit",
    "meleePower",
    "reflected",
    "fightMana",
    "survival",
    "healerMana",
    "tankPower",
    "feralHit",
    "offhandHit",
    "petAttack",
    "petSpell",
    "physicalCrit",
    "strike",
}

-- Bonuses of one attack kind (ItemEffects), in points of the stat that weighs
-- them: they count only for a model that attacks that way, for a tank, for a
-- healer, for who attacks at all or for everyone, and with `classes` only for
-- the classes that can use them. `survival` is damage avoided or healed, in
-- points of Stamina. `strike` is damage that depends on no blow and no spell
-- of the wearer: it does not grow with either, so it weighs once, as the one
-- the model values more (`directDamageWeight`).
local kindStats = {
    attackSpeed = { stat = "haste", melee = true, ranged = true },
    spellHit = { stat = "hit", spell = true },
    spellCrit = { stat = "crit", spell = true },
    rangedHit = { stat = "hit", ranged = true },
    rangedCrit = { stat = "crit", ranged = true },
    physicalCrit = { stat = "crit", melee = true, ranged = true },
    meleePower = { stat = "attackPower", melee = true },
    reflected = { stat = "attackPower", tank = true },
    fightMana = { stat = "mana", attacker = true },
    survival = { stat = "stamina", all = true },
    healerMana = { stat = "mana", healer = true },
    tankPower = { stat = "attackPower", tank = true },
    feralHit = { stat = "hit", melee = true, classes = { [11] = true } },
    offhandHit = { stat = "hit", melee = true, classes = { [1] = true, [4] = true, [7] = true } },
    petAttack = { stat = "attackPower", all = true, classes = { [3] = true } },
    petSpell = { stat = "spellDamage", all = true, classes = { [9] = true } },
    strike = { stat = "attackPower", all = true },
}

-- What one point of `strike` weighs: the attack power or the spell damage that
-- would deal the same damage (ItemEffects).
local function directDamageWeight(weights)
    local effects = addon.ItemEffects
    local spell = (weights.spellDamage or 0) * effects.castTime / effects.attackPowerPerDps
    return math.max(weights.attackPower or 0, spell)
end

-- Stats no role weighs (UpgradeReader maps them from the 3.2.1 probe keys).
-- They score zero and appear in the detail as plain changes.
Upgrade.unweightedStats = {}

for _, school in ipairs({ "holy", "fire", "nature", "frost", "shadow", "arcane" }) do
    Upgrade.unweightedStats[#Upgrade.unweightedStats + 1] = school .. "Resistance"
end

for _, creature in ipairs({
    "Humanoid",
    "Beast",
    "Demon",
    "Dragonkin",
    "Elemental",
    "Giant",
    "Mechanical",
    "Undead",
}) do
    Upgrade.unweightedStats[#Upgrade.unweightedStats + 1] = "attackPowerVs" .. creature
end

for _, stat in ipairs(Upgrade.unweightedStats) do
    statOrder[#statOrder + 1] = stat
end
Upgrade.statOrder = statOrder

local function countsFor(only, context)
    local identity = context.buildIdentity
    if only.classes and not only.classes[identity and identity.classID] then
        return false
    end
    local hit = context.caps and context.caps.hit
    return only.all
        or only[hit and hit.kind]
        or only.healer and context.role == "HEALER"
        or only.tank and context.role == "TANK"
        or only.attacker and context.role ~= "HEALER"
end

-- The bonuses of one kind of attack that weigh as each stat.
local kindsOf = {}

for _, kind in ipairs(statOrder) do
    local only = kindStats[kind]
    if only then
        kindsOf[only.stat] = kindsOf[only.stat] or {}
        table.insert(kindsOf[only.stat], kind)
    end
end

--- What counts toward the cap of a stat: the stat itself and the bonuses that
--- hold for one kind of attack only.
function Upgrade.capAmount(stats, stat, context)
    local amount, kinds = stats[stat] or 0, kindsOf[stat]
    for index = 1, kinds and #kinds or 0 do
        local kind = kinds[index]
        if stats[kind] and countsFor(kindStats[kind], context) then
            amount = amount + stats[kind]
        end
    end
    return amount
end

-- What the talents add with this main-hand weapon.
local function weaponTalentPoints(item, context)
    local points = 0
    for _, talent in ipairs(context.talents) do
        local rule = talentRules[talent.spellID]
        local perRank = rule and rule.weapons and rule.role == context.scale and rule.weapons[item.subclass]
        if perRank then
            points = points + perRank * math.min(talent.rank, rule.maxRank) * item.stats.weaponDps
        end
    end
    return points
end

-- The speeds the weights were made with, for the classes without their own.
local twoHandSpeed, oneHandSpeed, daggerSubclass = 3.5, 2.6, 15

-- The part of a melee weapon's points that follows its average blow, and the
-- speed those points were measured with.
local function blowShare(item, context)
    local rule = context.weaponSpeed
    if not rule or not item.speed or item.speed <= 0 then
        return nil
    end
    return rule.share,
        rule.reference
            or item.invType == "INVTYPE_2HWEAPON" and twoHandSpeed
            or item.subclass == daggerSubclass and rule.dagger
            or oneHandSpeed
end

-- An off-hand swing deals half damage before talents. The physical tables
-- measure the off hand (`offhandDps`) with its talent at full ranks.
local offhandFactor = 0.5

--- The points of an item in a slot. Each stat adds its line to `changes`, with
--- the sign of `factor`: -1 for a piece that goes, 1 for the one that comes.
function Upgrade.score(item, slot, context, changes, factor)
    local sum = 0
    if not item then
        return sum
    end
    local stats, weights, capState = item.stats, context.weights, context.capState
    local twoHanded = item.invType == "INVTYPE_2HWEAPON" and context.twoHandedWeight
    -- Of the many stats an item has a few: the loop costs little for the others.
    for index = 1, #statOrder do
        local stat = statOrder[index]
        local value = stats[stat]
        if value then
            local only, weighed = kindStats[stat], stat
            if only then
                weighed = countsFor(only, context) and only.stat
            end
            local weight = weighed and weights[weighed] or 0
            if stat == "weaponDps" and slot == "RangedSlot" then
                weight = weights.rangedDps or 0
            elseif stat == "strike" then
                weight = directDamageWeight(weights)
            end
            local offhand = stat == "weaponDps" and slot == "SecondaryHandSlot"
            local measured = offhand and weights.offhandDps
            weight = measured or weight
            if capState and capState[weighed] and weight > 0 then
                -- Capped stats are scored for the whole replacement in `evaluate`.
                value = nil
            end
            if value then
                local conversion = weighed and context.ratingFactors and context.ratingFactors[weighed]
                if conversion and context.percentWeights and context.percentWeights[weighed] then
                    weight = conversion * context.percentWeights[weighed]
                end
                if weight > 0 then
                    for _, talent in ipairs(context.talents) do
                        local rule = talentRules[talent.spellID]
                        if
                            rule
                            and rule.stat == stat
                            and (not rule.role or rule.role == context.scale)
                            and (not rule.slot or slot == rule.slot)
                            and (not rule.invType or rule.invType == item.invType)
                        then
                            weight = weight * (1 + rule.perRank * math.min(talent.rank, rule.maxRank))
                        end
                    end
                    if offhand then
                        weight = weight
                            * (measured and context.offhandShare or not measured and offhandFactor or 1)
                    elseif stat == "weaponDps" and twoHanded then
                        weight = weight * twoHanded
                    end
                end
                local points = value * weight
                if stat == "weaponDps" and slot == "MainHandSlot" and points > 0 then
                    local share, reference = blowShare(item, context)
                    if share then
                        local blow = points * share * item.speed / reference
                        local line = changes.weaponHit or { delta = 0, points = 0 }
                        line.points = line.points + factor * blow
                        line.delta = line.delta + factor * value * item.speed
                        changes.weaponHit = line
                        points, sum = points * (1 - share), sum + blow
                    end
                    local bonus = weaponTalentPoints(item, context)
                    if bonus > 0 then
                        local line = changes.weaponTalent or { delta = 0, points = 0 }
                        line.points, line.delta = line.points + factor * bonus, line.delta + factor * bonus
                        changes.weaponTalent = line
                        sum = sum + bonus
                    end
                end
                sum = sum + points
                local line = changes[stat] or { delta = 0, points = 0 }
                line.points, line.delta = line.points + factor * points, line.delta + factor * value
                changes[stat] = line
            end
        end
    end
    return sum
end

-- The score of everything worn under one context, the base of the gain
-- percentage (as World of Tools' Gear+ shows it: the change of the whole
-- character, not of the slot). Capped stats count at their plain weight.
-- A scan compares hundreds of items against the same worn gear: the total is
-- kept for as long as the loadout's own tables live, and made again when the
-- rating conversions change.
local equippedScores = setmetatable({}, { __mode = "k" })

function Upgrade.equippedScore(equipment, context)
    local kept = equippedScores[equipment]
    if not kept then
        kept = setmetatable({}, { __mode = "k" })
        equippedScores[equipment] = kept
    end
    local known = kept[context]
    if known and known.factors == context.ratingFactors then
        return known.total
    end
    local plain = setmetatable({ capState = false }, { __index = context })
    local total = 0
    for _, slot in ipairs(addon.Profile.slots) do
        local item = equipment[slot]
        if type(item) == "table" and type(item.stats) == "table" then
            total = total + Upgrade.score(item, slot, plain, {}, 1)
        end
    end
    kept[context] = { factors = context.ratingFactors, total = total }
    return total
end

--- What an item adds by itself in a slot, before limits and set bonuses.
function Upgrade.itemScore(item, slot, context)
    return Upgrade.score(item, slot, setmetatable({ capState = false }, { __index = context }), {}, 1)
end
