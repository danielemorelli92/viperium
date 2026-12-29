local _, addon = ...
-- What a line of an item is worth to one class, to who has a pet or spends mana,
-- rage and energy, and to the whole party: one spell and its cost, class
-- trinkets, auras. The plain bonuses of one spell are in ItemEffectSpells, the
-- form of a rule in ItemEffectEstimates.
local Effects, Estimates = addon.ItemEffects, addon.ItemEffectEstimates
local n, rating = Effects.value, Effects.rating
local copies, damage, healing = Estimates.copies, Estimates.damage, Estimates.healing
local petAttacks, power, survival = Estimates.petAttacks, Estimates.power, Estimates.survival

local function adds(stat)
    return function(_, _, amount)
        return { [stat] = n(amount) }
    end
end

local function critical(stat)
    return function(_, _, percent)
        return { [stat] = rating("crit", n(percent)) }
    end
end

local function strongerPet(_, _, percent)
    return petAttacks(Estimates.petDamage * n(percent) / 100)
end

local function rageOfEnrage(_, _, rage)
    -- Once a minute; one rage is 8.5 damage.
    return power("tankPower", n(rage) * 8.5 / 60)
end

-- Pets.
Estimates.add({
    { "^increases damage dealt by your pet by #%%$", strongerPet },
    { "^increases the damage done by your pets by #%%$", strongerPet },
    { "^increases your pet's critical strike chance by #%%$", strongerPet },
    {
        "^empowers your pet, increasing pet damage by #%% .- for # sec",
        function(_, every, percent, lasts)
            return petAttacks(Estimates.petDamage * n(percent) / 100 * copies(n(lasts), every))
        end,
    },
})

-- Mana, rage and energy.
Estimates.add({
    {
        "^tap your mind, restoring # mana over %d+ sec, but reducing intellect by # for # min$",
        function(_, every, mana, intellect, lasts)
            return {
                mana = n(mana) * 5 / every,
                intellect = -n(intellect) * copies(n(lasts) * 60, every),
            }
        end,
    },
    {
        "^reduces the mana cost of spells by #%%$",
        function(_, _, percent)
            return { mana = Estimates.manaSpent * n(percent) / 100 * 5 }
        end,
    },
    {
        "^on successful melee or ranged attack gain # mana",
        function(_, _, mana)
            return { fightMana = n(mana) * 5 / Effects.swing }
        end,
    },
    {
        "^melee attacks have a #%% chance to grant a clearcasting state",
        function(facts, _, chance)
            -- A spell of 300 mana, no more than one every 30 seconds.
            local every = math.max(30, (facts.speed or Effects.swing) * 100 / n(chance))
            return { fightMana = 300 * 5 / every }
        end,
    },
    {
        "^increases the effects that healing and mana potions have on the wearer by #%%$",
        function(_, _, percent)
            -- A potion of 1,800 every two minutes.
            return { mana = 1800 * n(percent) / 100 * 5 / 120 }
        end,
    },
    {
        "^allows #%% of your mana regeneration to continue while casting$",
        function(_, _, percent)
            -- 200 mana every five seconds out of combat.
            return { mana = 200 * n(percent) / 100 }
        end,
    },
    {
        "^i?n?s?t?a?n?t?l?y? ?increases? y?o?u?r? ?rage by #$",
        function(_, every, rage)
            -- One rage is 8.5 damage.
            return power("meleePower", n(rage) * 8.5 / every)
        end,
    },
    {
        "^instantly increases your energy by #$",
        function(_, every, energy)
            -- One energy is six damage.
            return power("meleePower", n(energy) * 6 / every)
        end,
    },
})

-- Stats, and auras of the whole party, which count for the wearer.
Estimates.add({
    { "^gives # additional stamina to party members ", adds("stamina") },
    -- It lasts longer than its cooldown.
    { "^gives # additional intellect to party members ", adds("intellect") },
    { "^gives # additional armor to nearby party members ", adds("armor") },
    { "^restores # mana per 5 seconds to all party members ", adds("mana") },
    {
        "^increases damage and healing done by magical spells and effects of all party members within %d+ yards by up to #$",
        adds("spellPower"),
    },
    {
        "^increases healing done by magical spells and effects of all party members within %d+ yards by up to #$",
        adds("healing"),
    },
    { "^increases spell damage and healing by up to #%. grants an additional ", adds("spellPower") },
    { "^%+# attack power in cat, bear, and dire bear forms only$", adds("feralAttackPower") },
    {
        "^increases the spell critical chance of all party members within %d+ yards by #%%$",
        critical("spellCrit"),
    },
    { "^increases the critical effect chance of your holy spells by #%%$", critical("spellCrit") },
    {
        "^improves your chance to get a critical strike with melee and ranged attacks by #%%$",
        critical("physicalCrit"),
    },
    {
        "^your casts of .- in combat grant up to # increased healing and up to # increased damage for # sec$",
        function(_, _, heal, spell)
            -- The next cast comes before it ends.
            return { healing = n(heal), spellDamage = n(spell) }
        end,
    },
    {
        "^increases spirit by #%%$",
        function(_, _, percent)
            return { spirit = 250 * n(percent) / 100 }
        end,
    },
    {
        "^#%% chance on successful spellcast to increase your spirit by # for # sec$",
        function(_, _, chance, spirit, lasts)
            return { spirit = n(spirit) * copies(n(lasts), 2.5 * 100 / n(chance)) }
        end,
    },
    {
        "^invoke the will of the shen'dorei, increasing spirit by ",
        function(_, every)
            -- 25 Spirit for 20 seconds.
            return { spirit = 25 * copies(20, every) }
        end,
    },
})

-- One spell of a class, at level 60: its cost, damage or healing, and how
-- often it is cast.
Estimates.add({
    {
        "^reduces the mana cost of riptide by #%%$",
        function(_, _, percent)
            return { healerMana = 230 * n(percent) / 100 * 5 / 8 }
        end,
    },
    {
        "^increases the maximum number of charges on your water shield by #$",
        function(_, _, charges)
            -- 2% of 5000 mana, once a minute.
            return { mana = 100 * n(charges) * 5 / 60 }
        end,
    },
    {
        "^reduces the mana cost of your totems by #%%$",
        function(_, _, percent)
            -- 300 mana every 30 seconds.
            return { mana = 300 * n(percent) / 100 * 5 / 30 }
        end,
    },
    {
        "^summons a mana spring totem for # sec, restoring # mana every # sec",
        function(_, every, lasts, mana, step)
            return { mana = n(lasts) / n(step) * n(mana) * 5 / every }
        end,
    },
    {
        "^increases the damage of your shock spells by #%%$",
        function(facts, _, percent)
            return damage(530 * n(percent) / 100 / 6, facts)
        end,
    },
    {
        "^fire nova damage extends the duration of your flame shock on the target by # sec",
        function(facts, _, longer)
            return damage(320 / 12 * n(longer) / 10, facts)
        end,
    },
    {
        "^your lightning bolt ability can now also trigger the maelstrom weapon talent",
        function(facts)
            -- One cast in 20 made instant, every three seconds.
            return damage(Estimates.spellDps * 2.5 / 60, facts, true)
        end,
    },
    {
        "^regain up to # mana each time you cast lesser healing wave$",
        function(_, _, mana)
            return { healerMana = n(mana) * 5 / 4 }
        end,
    },
    {
        "^wrath critical strikes extend the duration of your insect swarm on the target by # sec",
        function(facts, _, longer)
            return damage(186 / 12 * n(longer) / 10, facts, true)
        end,
    },
    {
        "^causes wrath to have a #%% chance to restore # mana$",
        function(_, _, chance, mana)
            return { fightMana = n(chance) / 100 * n(mana) * 5 / 4 }
        end,
    },
    {
        "^gain up to # mana each time you cast healing touch$",
        function(_, _, mana)
            return { healerMana = n(mana) * 5 / 7 }
        end,
    },
    {
        "^increases the initial healing of regrowth by #%% when cast on ",
        function(_, _, percent)
            -- One cast every seven seconds.
            return healing(1021 * n(percent) / 100 / 7)
        end,
    },
    {
        "^each of your heal over time effects on the target reduces .- swiftmend by # sec ",
        function(_, _, faster)
            return healing(900 / (15 - n(faster)) - 900 / 15)
        end,
    },
    {
        "^shred damage extends the duration of your rake on the target by # sec",
        function(_, _, longer)
            return power("meleePower", 126 / 9 * n(longer) / 6)
        end,
    },
    {
        "^reduces the energy cost of claw and rake by #$",
        function(_, _, energy)
            -- Every nine seconds; one energy is six damage of a Shred.
            return power("meleePower", n(energy) * 6 / 9)
        end,
    },
    {
        "^reduces the rage cost of maul and swipe by #$",
        function(_, _, rage)
            -- Every five seconds; one rage is 8.5 damage of a Maul.
            return power("tankPower", n(rage) * 8.5 / 5)
        end,
    },
    {
        "^your lacerate hits have a #%% chance to reset the cooldown on primal bite$",
        function(_, _, chance)
            -- 250 damage, one Lacerate every three seconds.
            return power("tankPower", n(chance) / 100 * 250 / 3)
        end,
    },
    { "^you gain an additional # rage from activating enrage and an additional ", rageOfEnrage },
    { "^your enrage ability generates an additional # rage ", rageOfEnrage },
    {
        "^increases the duration of your seal spells by # sec$",
        function(_, _, longer)
            -- 200 mana every 30 seconds.
            return { fightMana = (200 / 30 - 200 / (30 + n(longer))) * 5 }
        end,
    },
    {
        "^causes judgement to heal all nearby party members for #$",
        function(_, _, amount)
            return survival(n(amount) / 10)
        end,
    },
    {
        "^causes holy shock to reduce the cast time of your next holy light .- by # sec$",
        function(_, _, faster)
            -- Every ten seconds.
            return healing(Estimates.healPerSecond * n(faster) / 10)
        end,
    },
    {
        "^increases the holy damage bonus of your judgement of the crusader by #$",
        function(_, _, amount)
            -- A holy blow every five seconds takes a third of it.
            return power("meleePower", n(amount) / 3 / 5)
        end,
    },
    {
        "^increases the melee attack power bonus of your seal of the crusader by # and .- by #$",
        function(_, _, _, amount)
            -- The seal is judged at once: only the judgement stays.
            return power("meleePower", n(amount) / 3 / 5)
        end,
    },
    {
        "^increases the block value of your shield by #%% while holy shield is active$",
        function(_, _, percent)
            -- 150 block value.
            return { blockValue = 150 * n(percent) / 100 }
        end,
    },
    {
        "^your frostbolt spells have a #%% chance to restore # mana when cast$",
        function(_, _, chance, mana)
            return { fightMana = n(chance) / 100 * n(mana) * 5 / 3 }
        end,
    },
    {
        "^increases the damage absorbed by your mana shield by #$",
        function(_, _, amount)
            -- Once every three minutes.
            return survival(n(amount) / 180)
        end,
    },
    {
        "^increases the amount of damage absorbed by power word: shield by #$",
        function(_, _, amount)
            return healing(n(amount) / 15)
        end,
    },
})

-- Class trinkets, one use every five minutes.
Estimates.add({
    {
        "^infuses you with arcane energy, .- will deal # damage to enemies ",
        function(_, every, hit)
            return power("rangedAttackPower", n(hit) / every)
        end,
    },
    {
        "^instantly clears the cooldowns of aimed shot",
        function(_, every)
            -- One more of each shot.
            return power("rangedAttackPower", 1700 / every)
        end,
    },
    {
        "^quickens the mind, increasing the mage's casting speed by #%% for # sec$",
        function(facts, every, percent, lasts)
            return damage(Estimates.spellDps * n(percent) / 100 * copies(n(lasts), every), facts, true)
        end,
    },
    {
        "^energizes a paladin with light, increasing melee attack speed by #%% and spell casting speed by #%% for # sec$",
        function(_, every, melee, casts, lasts)
            local up = copies(n(lasts), every)
            local values = healing(Estimates.healPerSecond * n(casts) / 100 * up)
            values.attackSpeed = rating("haste", n(melee) * up)
            return values
        end,
    },
    {
        "^aligns the shaman with nature, increasing spell damage by #%%.- for # sec$",
        function(facts, every, percent, lasts)
            local part = n(percent) / 100 * copies(n(lasts), every)
            local values = damage(Estimates.spellDps * part, facts, true)
            values.healing = Estimates.healPerSecond * part * Effects.castTime
            values.mana = -Estimates.manaSpent * part * 5
            return values
        end,
    },
    {
        "^decreases the mana cost of all druid shapeshifting forms by ",
        function(_, every)
            -- Two forms of 680 mana.
            return { fightMana = 2 * 680 * 5 / every }
        end,
    },
    {
        "^increases the chance to apply rogue poisons to your target by #%% for # sec$",
        function(_, every, percent, lasts)
            -- One blow a second, 130 damage a poison.
            return power("meleePower", 130 * n(percent) / 100 * copies(n(lasts), every))
        end,
    },
    {
        "^reduces the casting time of your [%a ]+ spells by #%%, and reduces the mana cost of your healing spells by #%% for # sec$",
        function(_, every, faster, cheaper, lasts)
            local up = copies(n(lasts), every)
            local values = healing(Estimates.healPerSecond * (1 / (1 - n(faster) / 100) - 1) * up)
            values.healerMana = Estimates.manaSpent * n(cheaper) / 100 * 5 * up
            return values
        end,
    },
    {
        "^increases the damage dealt by your lightning shield spell by #%% for # sec$",
        function(_, every, percent, lasts)
            -- One charge of 200 damage every three seconds, for who is struck.
            return power("reflected", 200 / 3 * n(percent) / 100 * copies(n(lasts), every))
        end,
    },
    {
        "^increases the critical hit chance of your destruction spells by #%% for # sec$",
        function(_, every, percent, lasts)
            return { spellCrit = rating("crit", n(percent)) * copies(n(lasts), every) }
        end,
    },
    {
        "^increases the critical hit chance of your arcane spells by #%%, and increases .- by #%% for # sec$",
        function(facts, every, percent, bonus, lasts)
            -- One spell in five critical, half as much again.
            local part = (n(percent) + 20 * n(bonus) / 100) / 2 / 100
            return damage(Estimates.spellDps * part * copies(n(lasts), every), facts, true)
        end,
    },
})
