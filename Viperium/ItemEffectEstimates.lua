local _, addon = ...
-- The effects of an item that no single bonus describes: creatures it calls,
-- healing and absorption, weaknesses it leaves on the target, one class spell
-- it improves. Each line gets the average it is worth, in the stats the score
-- weighs, from measured numbers where they exist and from the assumptions
-- below where they do not. Pure, as ItemEffects, which asks here first. Here the
-- assumptions and what the rules share; the rules, one for each line, are in the
-- files ItemEffectEstimatesAttack, Defense, Class and Neutral.
--
-- Sources and reasons: docs/research/gear/scoring/item-effects.md.
local Effects = addon.ItemEffects
local Estimates = {}
addon.ItemEffectEstimates = Estimates

-- Assumptions of ours. A summoned creature of level 60 deals this much damage
-- per second after the target's armor (Book of the Dead: its Skeleton swings
-- for 60 a second before armor). A lower one deals the square of its share of
-- 60, and misses 2% more for each level the target has over it. It stays this
-- long when the line says only "a short period of time".
Estimates.creatureDamage, Estimates.creatureMiss, Estimates.creatureStay = 39, 0.02, 15
-- An effect nobody measured is worth at most this many points of stats for
-- each item level: a rare trinket has 0.43, an epic one 0.55. The damage it
-- adds to a weapon is at most this share of the weapon's own.
Estimates.pointsPerLevel, Estimates.weaponShare = 0.5, 0.3
-- Stamina worth one damage per second avoided or healed: the armor that
-- avoids it on a tank, at the weights of a tank.
Estimates.staminaPerDamage = 1.6
-- What one armor point takes from a blow: 1 / (5500 + the armor of a level-60
-- creature), and the wearer's physical damage as a multiple of the weapon's.
Estimates.armorScale, Estimates.physicalShare = 9000, 2
-- Seconds between two heals received, the damage of a pet, and the mana a
-- caster spends, each second.
Estimates.healEvery, Estimates.petDamage, Estimates.manaSpent = 2.5, 70, 40
-- Seconds between two creatures killed.
Estimates.killEvery = 30
-- What a raider deals each second with spells or with blows, heals each second,
-- and what the blows of a boss take from a tank after armor.
Estimates.spellDps, Estimates.meleeDps = 250, 300
Estimates.healPerSecond, Estimates.damageTaken = 300, 100

-- Damage per second as attack power, in the stat of who uses it.
function Estimates.power(stat, perSecond)
    return { [stat] = perSecond * Effects.attackPowerPerDps }
end

-- Damage per second of the wearer or of who fights for them. A weapon carries
-- it as its own; a line only casters use gives spell damage; the rest is
-- `strike`, which the score weighs once, by what the build does best.
function Estimates.damage(perSecond, facts, spell)
    if spell then
        return { spellDamage = perSecond * Effects.castTime }
    end
    if facts.weapon and facts.trigger == "onProc" then
        return { weaponDps = perSecond }
    end
    return Estimates.power("strike", perSecond)
end

function Estimates.petAttacks(perSecond)
    return { petAttack = perSecond * Effects.attackPowerPerDps, petSpell = perSecond * Effects.castTime }
end

function Estimates.survival(perSecond)
    return { survival = perSecond * Estimates.staminaPerDamage }
end

-- Less attack power for who strikes the wearer.
function Estimates.weaker(power, up)
    return Estimates.survival(power / Effects.attackPowerPerDps * up)
end

function Estimates.healing(perSecond)
    return { healing = perSecond * Effects.castTime }
end

-- How many copies of a stacking effect are up on average.
function Estimates.copies(lasts, every, most)
    return math.min(most or 1, lasts / every)
end

function Estimates.creature(facts, lasts, every, spell)
    local level = math.min(60, facts.level or 60)
    local hits = math.max(0, 1 - Estimates.creatureMiss * (60 - level))
    local whole = addon.ItemEffectRates.summons[facts.id]
        or (level / 60) ^ 2 * hits * Estimates.creatureDamage * lasts
    return Estimates.damage(whole / math.max(every, lasts), facts, spell)
end

-- Points of an item's budget that one point of a stat costs, by who uses it.
-- An item serves one of them at a time, so only the dearest side counts.
local sides = {
    {
        strength = 1,
        agility = 1,
        attackPower = 0.5,
        rangedAttackPower = 0.5,
        meleePower = 0.5,
        tankPower = 0.5,
        reflected = 0.5,
        petAttack = 0.5,
        strike = 0.5,
    },
    {
        intellect = 1,
        spirit = 1,
        spellDamage = 0.86,
        petSpell = 0.86,
        mana = 2.5,
        fightMana = 2.5,
        -- Four points of attack power are the damage of one of spell damage.
        strike = 0.215,
    },
    { intellect = 1, spirit = 1, healing = 0.45, mana = 2.5, healerMana = 2.5 },
}
local shared = {
    stamina = 0.67,
    survival = 0.67,
    armor = 0.1,
    defense = 1,
    blockValue = 0.5,
    blockRating = 1,
    dodge = 1,
    parry = 1,
    crit = 1,
    spellCrit = 1,
    hit = 1,
    attackSpeed = 1,
}

--- Keeps an average nobody measured in proportion to the level of the item.
function Estimates.limit(values, facts)
    local dearest, common = 0, 0
    for _, side in ipairs(sides) do
        local points = 0
        for stat, cost in pairs(side) do
            points = points + math.max(0, values[stat] or 0) * cost
        end
        dearest = math.max(dearest, points)
    end
    for stat, cost in pairs(shared) do
        common = common + math.max(0, values[stat] or 0) * cost
    end
    local most = Estimates.pointsPerLevel * (facts.itemLevel or 60)
    local part = most / math.max(most, dearest + common)
    if part < 1 then
        for stat, value in pairs(values) do
            if stat ~= "weaponDps" and stat ~= "feralAttackPower" then
                values[stat] = value * part
            end
        end
    end
    if values.weaponDps and facts.weapon and facts.dps then
        values.weaponDps = math.min(values.weaponDps, facts.dps * Estimates.weaponShare)
    end
end

-- The rules that a line can match, by its first word, in their order: a rule
-- that begins with a whole word only for the lines that begin with it.
local byWord, anyWord = {}, {}

--- Adds the rules of a file: { pattern of the whole line, function(facts, every,
--- captures...) }. # is a number (ItemEffects.pattern) and `every` the seconds
--- between two uses or two procs. The first rule that matches answers; one that
--- returns nothing leaves the line to ItemEffects.
function Estimates.add(rules)
    for _, rule in ipairs(rules) do
        rule[1] = Effects.pattern(rule[1])
        local first = rule[1]:match("^%^(%a+) ")
        if first then
            byWord[first] = byWord[first] or addon.copy(anyWord)
            table.insert(byWord[first], rule)
        else
            table.insert(anyWord, rule)
            for _, list in pairs(byWord) do
                table.insert(list, rule)
            end
        end
    end
end

--- The value of a whole line, already in lower case and without its prefix and
--- cooldown, or nil when no rule here describes it.
function Estimates.read(text, facts)
    text = text:gsub("%.$", "")
    local every = facts.every
    if facts.trigger == "onUse" then
        every = facts.cooldown
    elseif facts.trigger == "onProc" then
        every = facts.period or facts.every
    end
    for _, rule in ipairs(byWord[text:match("^%a+")] or anyWord) do
        local found = { text:find(rule[1]) }
        if found[1] then
            return rule[2](facts, every, unpack(found, 3)) or nil
        end
    end
    return facts.trigger == "onEquip" and addon.ItemEffectSpells.read(text) or nil
end
