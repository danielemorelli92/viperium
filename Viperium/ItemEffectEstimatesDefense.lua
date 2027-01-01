local _, addon = ...
-- What a line of an item is worth to who is struck or heals: healing, damage
-- absorbed, avoided or given back, armor. The form of a rule is in
-- ItemEffectEstimates.
local Effects, Estimates = addon.ItemEffects, addon.ItemEffectEstimates
local n, rating = Effects.value, Effects.rating
local copies, healing, power = Estimates.copies, Estimates.healing, Estimates.power
local survival, weaker = Estimates.survival, Estimates.weaker

-- Health of the wearer, given back or not lost, once each time.
local function saves(_, every, amount)
    return survival(n(amount) / every)
end

local function heals(_, every, amount)
    return healing(n(amount) / every)
end

local function weakens(_, every, less, lasts)
    return weaker(n(less), copies(n(lasts), every))
end

local function weakensMinutes(_, every, less, lasts)
    return weaker(n(less), copies(n(lasts) * 60, every))
end

-- Damage to each blow taken.
local function thorns(hit)
    return n(hit) * Effects.attackPowerPerDps / Effects.blowEvery
end

local function reflects(_, _, hit)
    return { reflected = thorns(hit) }
end

-- Seconds between two effects of "a N% chance" for each blow taken.
local function struckEvery(chance)
    return Effects.blowEvery * 100 / n(chance)
end

local function savesWhenStruck(_, _, chance, amount)
    return survival(n(amount) / struckEvery(chance))
end

-- Healing and absorption for the wearer.
Estimates.add({
    { "^instantly restores # life$", saves },
    { "^restores # health%. can only be used at %d+%% health$", saves },
    { "healing yourself for # and your nearest ally for #$", saves },
    { "^shields the wielder from physical damage, absorbing # damage", saves },
    { "^a shield of force protects you from the next # damage ", saves },
    { "^heal yourself for #$", saves },
    { "^restores # health$", saves },
    { "^restores # health, increased by ", saves },
    { "^increases maximum health by # for ", saves },
    { "^sometimes heals bearer of # damage when damaging an enemy in melee", saves },
    {
        "^cause party members within %d+ yds to regenerate # health every # sec$",
        function(_, _, amount, step)
            return survival(n(amount) / n(step))
        end,
    },
    {
        "^a protective mana shield surrounds the caster absorbing # damage%. while the shield holds, increases mana regeneration by # every 5 sec for # min$",
        function(_, every, amount, mana, lasts)
            -- The shield holds half of its time.
            local values = survival(n(amount) / every)
            values.mana = n(mana) * copies(n(lasts) * 60, every) / 2
            return values
        end,
    },
    {
        "^increases healing received by up to # for # sec$",
        function(_, every, amount, lasts)
            return survival(n(amount) / Estimates.healEvery * copies(n(lasts), every))
        end,
    },
    {
        "^channels # health into mana every # sec for # sec$",
        function(_, every, amount, step, lasts)
            local perSecond = n(amount) * n(lasts) / n(step) / every
            local values = survival(-perSecond)
            values.mana = perSecond * 5
            return values
        end,
    },
    {
        "^absorbs # ?(%a*) damage",
        function(_, every, amount, school)
            -- One school of magic is worth nothing, as its resistance.
            if school == "" or school == "physical" or school == "magical" then
                return survival(n(amount) / every)
            end
            return {}
        end,
    },
    {
        "^protects the caster with a holy shield$",
        function(_, every)
            -- 175 damage absorbed.
            return survival(175 / every)
        end,
    },
    {
        "^heals yourself for 15%% of your maximum health",
        function(_, every)
            -- 15% of 5,000 health, twice: healed, and added for its time.
            return survival(2 * 750 / every)
        end,
    },
    {
        "^dispels polymorph .- also restores # health and # mana$",
        function(_, every, health, mana)
            local values = survival(n(health) / every)
            values.mana = n(mana) * 5 / every
            return values
        end,
    },
    {
        "^restores # health over # sec%. .- gain # strength for ",
        function(_, every, amount, _, strength)
            local values = survival(n(amount) / every)
            values.strength = n(strength) * copies(60, every)
            return values
        end,
    },
    {
        "^heal yourself for # and increase your strength by # for # sec$",
        function(_, every, amount, strength, lasts)
            local values = survival(n(amount) / every)
            values.strength = n(strength) * copies(n(lasts), every)
            return values
        end,
    },
})

-- Healing of the others.
Estimates.add({
    { "^heal %a+ ?%a* target for #", heals },
    { "^your healing spells have a chance to bestow a wisp onto your target which heals them for #", heals },
    {
        "^while in combat, your healing spells have a chance to grant an ally # armor for # sec$",
        function(_, every, armor, lasts)
            -- 50 armor avoid one damage per second on a tank.
            return healing(n(armor) / 50 * copies(n(lasts), every))
        end,
    },
    {
        "^increases healing done by the next # spells by up to # for ",
        function(_, every, casts, amount)
            return { healing = n(amount) * copies(n(casts) * 2.5, every) }
        end,
    },
    {
        "^your magical heals provide the target with a shield that absorbs damage equal to #%% of the amount healed for # sec$",
        function(_, every, percent, lasts)
            return healing(Estimates.healPerSecond * n(percent) / 100 * copies(n(lasts), every))
        end,
    },
    {
        "^page everlook emergency services for .- for # sec$",
        function(_, every, lasts)
            -- As much as a healer.
            return healing(Estimates.healPerSecond * copies(n(lasts), every))
        end,
    },
})

-- What the wearer suffers less, and armor.
Estimates.add({
    { "^reduces target enemy's attack power by # for # sec$", weakens },
    { "^reduces the target enemy's attack power by # for # sec$", weakens },
    { "^reduces t?h?e? ?e?n?e?m?y? ?target's attack power by # for # sec$", weakens },
    { "^chance on harmful spell cast to reduce target's attack power by # for # sec$", weakens },
    { "^lowers the attack power of the target by # for # min$", weakensMinutes },
    {
        "^shrinks the target reducing their attack power by #",
        function(_, every, less)
            return weaker(n(less), copies(20, every))
        end,
    },
    {
        "^when struck in combat has a chance to reduce all damage taken by # for # sec$",
        function(_, _, amount, lasts)
            -- 6 blows in 100, and then a pause of 30 seconds.
            local every = Effects.blowEvery * 100 / 6 + 30
            return survival(n(amount) / Effects.blowEvery * copies(n(lasts), every))
        end,
    },
    {
        "^damage caused by the target is reduced by # for # min$",
        function(_, every, amount, lasts)
            return survival(n(amount) / Effects.blowEvery * copies(n(lasts) * 60, every))
        end,
    },
    {
        "^increases your chance to dodge by #%% for # sec or until ",
        function(_, every, percent, lasts)
            return { dodge = rating("dodge", n(percent) * copies(n(lasts), every)) }
        end,
    },
    {
        "^increases stamina by # and reduces physical damage taken by # for ",
        function(_, every, stamina, amount)
            -- Two minutes; what it takes away is paid only then.
            local up = copies(125, every)
            local values = survival(n(amount) / Effects.blowEvery * up)
            values.stamina = n(stamina) * up
            return values
        end,
    },
    {
        "^increases your armor contribution from items by #%%$",
        function(_, _, percent)
            return { armor = 3000 * n(percent) / 100 }
        end,
    },
    {
        "^increases your armor by # and defense skill by # for # sec%. every time you take ",
        function(_, every, armor, defense, lasts)
            -- Half of it, the average while the blows take it away.
            local up = copies(n(lasts), every) / 2
            return { armor = n(armor) * up, defense = n(defense) * up }
        end,
    },
    {
        "^grants the wielder # defense, # armor, # attack power, .- for # sec$",
        function(_, every, defense, armor, attack, lasts)
            local up = copies(n(lasts), every)
            return { defense = n(defense) * up, armor = n(armor) * up, attackPower = n(attack) * up }
        end,
    },
})

-- What who strikes the wearer suffers, and what a blow taken sets off.
Estimates.add({
    { "^# %a+ damage dealt to attackers$", reflects },
    { "^deals # %a+ damage to anyone who strikes you with a melee attack$", reflects },
    {
        "^increases %a+ resistance by %d+ and deals # %a+ damage to anyone who strikes you with a melee attack for # min$",
        function(_, every, hit, lasts)
            return { reflected = thorns(hit) * copies(n(lasts) * 60, every) }
        end,
    },
    {
        "^when struck in combat has a #%% chance of raising a thorny shield that inflicts # %a+ damage to attackers when hit .- for # sec$",
        function(_, _, chance, hit, lasts)
            return { reflected = thorns(hit) * copies(n(lasts), struckEvery(chance)) }
        end,
    },
    {
        "^when the shield blocks, it releases an electrical charge ",
        function()
            -- 100 damage.
            return { reflected = 100 * Effects.attackPowerPerDps / Effects.blockEvery }
        end,
    },
    {
        "^when struck in combat has a #%% chance t?o?o?f? encas[%a ]+ in bone, increasing armor by # for # sec$",
        function(_, _, chance, armor, lasts)
            return { armor = n(armor) * copies(n(lasts), struckEvery(chance)) }
        end,
    },
    {
        "^when struck in combat has a #%% chance of increasing all party member's armor by # for # sec",
        function(_, _, chance, armor, lasts)
            -- At most once a minute.
            return { armor = n(armor) * copies(n(lasts), struckEvery(chance) + 60) }
        end,
    },
    { "^when struck in combat has a #%% chance to heal you for #$", savesWhenStruck },
    { "^#%% chance when struck in melee to gain a holy shield, absorbing # damage", savesWhenStruck },
    {
        "^when struck has a #%% chance of stealing # life from the attacker ",
        function(_, _, chance, amount)
            local perSecond = n(amount) / struckEvery(chance)
            local values = power("reflected", perSecond)
            values.survival = survival(perSecond).survival
            return values
        end,
    },
    {
        "^when struck in combat has a #%% chance to make you invulnerable to melee damage for # sec%. .- once every # sec$",
        function(_, _, chance, lasts, pause)
            return survival(Estimates.damageTaken * n(lasts) / (struckEvery(chance) + n(pause)))
        end,
    },
    {
        "^has a #%% chance when struck in combat of increasing all stats by # for # min$",
        function(_, _, chance, stat, lasts)
            -- At most once every two minutes.
            local up = n(stat) * copies(n(lasts) * 60, struckEvery(chance) + 120)
            return { strength = up, agility = up, stamina = up, intellect = up, spirit = up }
        end,
    },
    {
        "^has a chance when struck in combat to increase your chance to block by #%% for # sec",
        function(_, every, percent, lasts)
            return { blockRating = rating("blockRating", n(percent)) * copies(n(lasts), every) }
        end,
    },
    {
        "^when struck by a non%-periodic damage spell you have a #%% chance of getting a %d+ sec spell shield that absorbs #",
        function(_, _, chance, amount)
            -- A harmful spell every 10 seconds, and then a pause of 10.
            return survival(n(amount) / (10 * 100 / n(chance) + 10))
        end,
    },
})
