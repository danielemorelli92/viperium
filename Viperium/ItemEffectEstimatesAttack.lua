local _, addon = ...
-- What a line of an item is worth to who attacks: creatures it calls, damage it
-- sets off or adds to every blow, weaknesses it leaves on the target, bonuses
-- that last some time. The form of a rule is in ItemEffectEstimates.
local Effects, Estimates = addon.ItemEffects, addon.ItemEffectEstimates
local n, rating = Effects.value, Effects.rating
local copies, creature, damage, power =
    Estimates.copies, Estimates.creature, Estimates.damage, Estimates.power

local units = { sec = 1, min = 60 }

local function strikes(facts, every, hit)
    return damage(n(hit) / every, facts)
end

local function fights(facts, every, lasts, unit)
    local seconds = units[unit or "sec"]
    return seconds and creature(facts, n(lasts) * seconds, every)
end

local function fightsForCaster(facts, every, lasts)
    return creature(facts, n(lasts), every, true)
end

-- Damage a blow or a shot adds, as damage per second of the weapon in hand.
local function onEveryBlow(facts, hit)
    if facts.weapon and facts.speed then
        return { weaponDps = hit / facts.speed }
    end
    return { meleePower = hit * Effects.attackPowerPerDps / Effects.swing }
end

-- Then a pause of 20 seconds.
local function smites(facts, _, chance, hit)
    return damage(n(hit) / (Effects.swing * 100 / n(chance) + 20), facts)
end

local function everyBlow(facts, _, hit)
    return onEveryBlow(facts, n(hit))
end

-- Less armor on the target, for who strikes it.
local function sunder(facts, armor, up)
    local part = armor * up / Estimates.armorScale
    if facts.weapon and facts.dps then
        return { weaponDps = facts.dps * Estimates.physicalShare * part }
    end
    return power("attackPower", Estimates.meleeDps * part)
end

local function lowersArmor(facts, every, armor, lasts)
    return sunder(facts, n(armor), copies(n(lasts), every))
end

local function spellDamage(_, every, amount, lasts)
    return { spellDamage = n(amount) * copies(n(lasts), every) }
end

local function attackPower(_, every, amount, lasts)
    return { attackPower = n(amount) * copies(n(lasts), every) }
end

-- Creatures.
Estimates.add({
    { "^summons an? .- that will protect you for # (%a+)$", fights },
    { "^calls forth an? .- ancestor to fight at your side and heal you for # sec$", fights },
    { "^activates your .- to fight for you for # (%a+)$", fights },
    {
        "^calls forth an? .- to protect you in battle for a short period of time$",
        function(facts, every)
            return creature(facts, Estimates.creatureStay, every)
        end,
    },
    {
        "^summons an? .- that fires at targets, dealing # %a+ damage",
        function(facts, every, hit)
            -- Six shots before it leaves.
            return damage((addon.ItemEffectRates.summons[facts.id] or 6 * n(hit)) / every, facts)
        end,
    },
    { "^summons an? .- to your aid for # sec$", fights },
    { "^chance on harmful spell ?cast to summon an? .- for # sec$", fightsForCaster },
    {
        "^healing spells have a chance to call forth an? .- to protect you in battle for # sec$",
        fightsForCaster,
    },
    {
        "^killing a non%-trivial enemy has a chance to raise an? .- for # min$",
        function(facts, _, lasts)
            -- One kill in twenty.
            return creature(facts, n(lasts) * 60, Estimates.killEvery * 20)
        end,
    },
    {
        "^creates a battle chicken that will fight for you for # min ",
        function(facts, every, lasts)
            return creature(facts, n(lasts) * 60, every)
        end,
    },
    {
        "^calls forth 3 servants of the house barov ",
        function(facts, every)
            -- Three weak servants, as one creature, for 20 seconds.
            return creature(facts, 20, every)
        end,
    },
    {
        "^summons the infernal spirit of shahram$",
        function(_, every)
            -- One of six spells: Flames (125 damage) 34 times in 100, Will (50 to
            -- all stats for 20 sec) 25, Fist (30% attack speed for 8 sec) 10.
            local will = 0.25 * 50 * 20 / every
            return {
                weaponDps = 0.34 * 125 / every,
                strength = will,
                agility = will,
                stamina = will,
                intellect = will,
                spirit = will,
                attackSpeed = rating("haste", 0.1 * 30 * 8 / every),
            }
        end,
    },
})

-- Weaknesses left on the target.
Estimates.add({
    {
        "increasing physical damage taken by # for # min(.*)$",
        function(facts, every, amount, lasts, rest)
            local most = rest:match("stacks up to (%d+) times")
            return facts.speed
                and { weaponDps = n(amount) * copies(n(lasts) * 60, every, most and n(most)) / facts.speed }
        end,
    },
    {
        "^punctures target's armor,? lowering it by #(.*)$",
        function(facts, every, armor, rest)
            local most = rest:match("applied up to (%d+) times")
            local up = copies(30, every, most and n(most))
            return facts.dps
                and { weaponDps = facts.dps * Estimates.physicalShare * n(armor) * up / Estimates.armorScale }
        end,
    },
    {
        "^gives a chance on melee or ranged attack to apply an armor penetration effect on you for # sec, lowering the target's physical armor by # to your own attacks%. .- up to # times$",
        function(facts, every, lasts, armor, most)
            -- Two thirds of the copies, the average while they grow.
            return sunder(facts, n(armor) * n(most) * 2 / 3, copies(n(lasts), every))
        end,
    },
    { "^decrease the armor of the target by # for # sec", lowersArmor },
    { "^reduces targets armor by # for # sec$", lowersArmor },
    {
        "^reduces an enemy's armor by #%. stacks up to # times$",
        function(facts, every, armor, most)
            -- 45 seconds each.
            return sunder(facts, n(armor), copies(45, every, n(most)))
        end,
    },
    {
        "^spell damage taken by target increased by #%% for # sec$",
        function(facts, every, percent, lasts)
            return damage(Estimates.spellDps * n(percent) / 100 * copies(n(lasts), every), facts, true)
        end,
    },
})

-- Damage that a use, a blow or a spell sets off.
Estimates.add({
    { "^channels a bolt of lightning .- causing # %a+ damage%. the caster is then surrounded ", strikes },
    { "^creates a mobile bomb .- explodes for # fire damage$", strikes },
    { "^marks a target for delivery%. .- deal # %a+ damage", strikes },
    { "^calls down a meteor, .- for # total %a+ damage$", strikes },
    { "^blasts up to 3 targets for # %a+ damage", strikes },
    { "^deal # %a+ damage and slow movement speed ", strikes },
    { "^smite your target with the power of the holy spring, inflicting # %a+ damage$", strikes },
    {
        "^dealing damage has a chance to deal # %a+ damage to you or your current target",
        function(facts, every, hit)
            -- One in four strikes the wearer.
            return damage(0.75 * n(hit) / every, facts)
        end,
    },
    {
        "^deals # fire damage for # sec to all targets in a cone",
        function(facts, every, hit, lasts)
            return damage(n(hit) * n(lasts) / every, facts)
        end,
    },
    {
        "^creates a cloud of poison .- suffer # %a+ damage every # sec.-lasts for # sec$",
        function(facts, every, hit, step, lasts)
            return damage(n(hit) * n(lasts) / n(step) / every, facts)
        end,
    },
    {
        "^your attacks have a chance to wax, dealing # %a+ damage or wane, granting # strength for # sec$",
        function(_, every, hit, strength, lasts)
            return {
                weaponDps = n(hit) / 2 / every,
                strength = n(strength) / 2 * copies(n(lasts), every),
            }
        end,
    },
    {
        "^blasts your enemy with lightning, dealing # %a+ damage .- slowing its attack speed by #%% for # sec$",
        function(facts, every, hit, slower, lasts)
            local values = damage(n(hit) / every, facts)
            local avoided = 1 - 1 / (1 + n(slower) / 100)
            local up = copies(n(lasts), every)
            values.survival = Estimates.survival(Estimates.damageTaken * avoided * up).survival
            return values
        end,
    },
    {
        "^lash the enemy with the rage of sul'thraze, reducing their attack power by # for # sec and dealing #",
        function(facts, every, less, lasts, hit)
            local values = Estimates.weaker(n(less), copies(n(lasts), every))
            values.weaponDps = damage(2 * n(hit) / every, facts).weaponDps
            return values
        end,
    },
    {
        "^has a #%% chance when landing a harmful spell or attack to smite the target for # %a+ damage",
        smites,
    },
    {
        "^has a #%% chance to smite your target for # %a+ damage when you ",
        smites,
    },
    {
        "^grants a chance on striking the enemy for # %a+ damage$",
        function(_, every, hit)
            return power("attackPower", n(hit) / every)
        end,
    },
    {
        "^chance to strike your melee target with lightning for # %a+ damage",
        function(_, every, hit)
            return power("meleePower", n(hit) / every)
        end,
    },
    {
        "^chance to strike your ranged target with a shadowbolt for # %a+ damage$",
        function(_, every, hit)
            return { weaponDps = n(hit) / every }
        end,
    },
    {
        "^next spell cast within %d+ sec will cast instantly$",
        function(facts, every)
            -- The time of one cast, 2.5 seconds, once each proc.
            return damage(Estimates.spellDps * 2.5 / every, facts, true)
        end,
    },
    {
        "^each melee hit grants you a stack of improving form%. at # stacks perfect your form, inflicting # physical damage .- all your stats by # for # sec$",
        function(facts, _, stacks, hit, stat, lasts)
            if not facts.speed then
                return
            end
            local every = n(stacks) * facts.speed / 1.5
            local up = n(stat) * copies(n(lasts), every)
            return {
                weaponDps = n(hit) / every,
                strength = up,
                agility = up,
                stamina = up,
                intellect = up,
                spirit = up,
            }
        end,
    },
})

-- What changes every blow or shot.
Estimates.add({
    { "^all ranged auto%-attacks conjure an icy bolt .- inflicting # %a+ damage$", everyBlow },
    { "^thrown attacks explode on impact, causing # %a+ damage to nearby enemies$", everyBlow },
    { "^adds # %a+ damage to your weapon attack$", everyBlow },
    {
        "^#%% chance of dealing # %a+ damage on a successful melee attack$",
        function(facts, _, chance, hit)
            return onEveryBlow(facts, n(hit) * n(chance) / 100)
        end,
    },
    {
        "^grants 1 extra attack on your next swing$",
        function(facts, every)
            return facts.speed and facts.dps and { weaponDps = facts.speed * facts.dps / every }
        end,
    },
    {
        "^misses with .- have a #%% chance to strike again$",
        function(facts, _, chance)
            -- One swing in ten misses.
            return facts.dps and { weaponDps = facts.dps * n(chance) / 1000 }
        end,
    },
    {
        "^each swing alternates your attack speed between #%% faster and #%% slower$",
        function(_, _, faster, slower)
            -- Two swings take the time of 1 / (1 + faster) and 1 / (1 - slower).
            local speed = 2 / (1 / (1 + n(faster) / 100) + 1 / (1 - n(slower) / 100))
            return { attackSpeed = rating("haste", (speed - 1) * 100) }
        end,
    },
    {
        "^improves your chance to hit with off hand attacks by #%%$",
        function(_, _, percent)
            -- The off hand deals a quarter of the damage.
            return { offhandHit = rating("hit", n(percent) / 4) }
        end,
    },
    -- One point of weapon skill is 0.1% to hit, on Classic's table.
    {
        "^increased feral combat %+#$",
        function(_, _, points)
            return { feralHit = rating("hit", n(points) / 10) }
        end,
    },
    {
        "^increased [%a%-]+ ?%a* %+#$",
        function(facts, _, points)
            return facts.weapon and { hit = rating("hit", n(points) / 10) }
        end,
    },
})

-- Bonuses that last some time.
Estimates.add({
    { "^increases frost and shadow spell damage done by up to # for # sec", spellDamage },
    {
        "^increases damage done by magical spells and effects by up to #, and decreases the magical resistances of your spell targets by %d+ for # sec$",
        spellDamage,
    },
    {
        "^increases attack power by #, and attack power against undead by an additional %d+ for # sec$",
        attackPower,
    },
    {
        "^increases attack power by # and an additional # every # sec%. lasts # sec$",
        function(_, every, first, step, gap, lasts)
            local average = n(first) + n(step) * (n(lasts) / n(gap) - 1) / 2
            return { attackPower = average * copies(n(lasts), every) }
        end,
    },
    {
        "^increases your melee and ranged damage by # for # sec%. every time you hit a target, this bonus is reduced by #",
        function(_, every, hit, _, step)
            -- Every blow until it is spent.
            local whole = n(hit) * (n(hit) / n(step) + 1) / 2
            return power("attackPower", whole / every)
        end,
    },
    {
        "^increases your spell damage by up to # and your healing by up to # for # sec%. every time you cast a spell, the bonus is reduced by # spell damage and # healing$",
        function(_, every, spell, heal, lasts, spellStep, healStep)
            -- A cast every 2.5 seconds.
            local spent, up = (n(lasts) / 2.5 - 1) / 2, copies(n(lasts), every)
            return {
                spellDamage = (n(spell) - n(spellStep) * spent) * up,
                healing = (n(heal) - n(healStep) * spent) * up,
            }
        end,
    },
    {
        "^gives a chance when your harmful spells land to increase the damage of your spells and effects by # for # sec$",
        function(_, _, amount, lasts)
            -- Five spells in 100, one every 2.5 seconds.
            return { spellDamage = n(amount) * copies(n(lasts), 2.5 * 100 / 5) }
        end,
    },
    {
        "^increases your critical strike chance with all spells and attacks by #%% for # sec or until ",
        function(_, every, percent)
            -- One critical strike takes it away: some ten seconds.
            return { crit = rating("crit", n(percent)) * copies(10, every) }
        end,
    },
    {
        "^marks your target, increasing your critical strike chance against them by #%% for # sec",
        function(_, every, percent, lasts)
            return { crit = rating("crit", n(percent)) * copies(n(lasts), every) }
        end,
    },
    {
        "^chance on hit to grant nearby party members #%% increased critical strike chance$",
        function(_, _, percent)
            -- 15 seconds, one in five blows, then a pause of a minute.
            return { crit = rating("crit", n(percent)) * copies(15, 75) }
        end,
    },
    {
        "^a burst of energy fills the caster, increasing his damage by # and armor by # for # sec$",
        function(facts, every, hit, armor, lasts)
            local up = copies(n(lasts), every)
            return facts.speed and { weaponDps = n(hit) / facts.speed * up, armor = n(armor) * up }
        end,
    },
})
