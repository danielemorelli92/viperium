local _, addon = ...
-- The effects of an item that no single bonus describes: creatures it calls,
-- healing and absorption, weaknesses it leaves on the target, one class spell
-- it improves. Each line gets the average it is worth, in the stats the score
-- weighs, from measured numbers where they exist and from the assumptions
-- below where they do not. Pure, as ItemEffects, which asks here first.
--
-- Sources and reasons: docs/research/gear/scoring/item-effects.md.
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

local number = "([%d][%d%.,]*)"
local units = { sec = 1, min = 60 }

local function n(text)
    return tonumber((text:gsub(",", ""):gsub("%.$", "")))
end

local function base()
    return addon.ItemEffects
end

-- Damage per second of the wearer or of who fights for them. A weapon carries
-- it as its own; a line only casters use gives spell damage; the rest is
-- `strike`, which the score weighs once, by what the build does best.
local function damage(perSecond, facts, spell)
    if spell then
        return { spellDamage = perSecond * base().castTime }
    end
    if facts.weapon and facts.trigger == "onProc" then
        return { weaponDps = perSecond }
    end
    return { strike = perSecond * base().attackPowerPerDps }
end

local function survival(perSecond)
    return { survival = perSecond * Estimates.staminaPerDamage }
end

local function healing(perSecond)
    return { healing = perSecond * base().castTime }
end

local function rating(stat, percent)
    return percent * addon.Upgrade.level60RatingsPerPercent[stat]
end

-- How many copies of a stacking effect are up on average.
local function copies(lasts, every, most)
    return math.min(most or 1, lasts / every)
end

local function creature(facts, lasts, every, spell)
    local level = math.min(60, facts.level or 60)
    local hits = math.max(0, 1 - Estimates.creatureMiss * (60 - level))
    local whole = addon.ItemEffectRates.summons[facts.id]
        or (level / 60) ^ 2 * hits * Estimates.creatureDamage * lasts
    return damage(whole / math.max(every, lasts), facts, spell)
end

-- Damage a blow or a shot adds, as damage per second of the weapon in hand.
local function onEveryBlow(facts, hit)
    if facts.weapon and facts.speed then
        return { weaponDps = hit / facts.speed }
    end
    return { meleePower = hit * base().attackPowerPerDps / base().swing }
end

-- Seconds between two effects of "a N% chance" for each blow taken.
local function struckEvery(chance)
    return base().blowEvery * 100 / n(chance)
end

-- Less armor on the target, for who strikes it.
local function sunder(facts, armor, up)
    local part = armor * up / Estimates.armorScale
    if facts.weapon and facts.dps then
        return { weaponDps = facts.dps * Estimates.physicalShare * part }
    end
    return { attackPower = Estimates.meleeDps * part * base().attackPowerPerDps }
end

local function weaker(power, up)
    return survival(power / base().attackPowerPerDps * up)
end

local nothing = {}
local function neutral()
    return nothing
end

-- { pattern of the whole line, function(facts, every, captures...) }. `every`
-- is the time between two uses or two procs, or nil when nothing tells it. A
-- rule that returns nil leaves the line to ItemEffects.
local rules = {
    -- Creatures.
    {
        "^summons an? .- that will protect you for " .. number .. " (%a+)$",
        function(facts, every, lasts, unit)
            return every and units[unit] and creature(facts, n(lasts) * units[unit], every)
        end,
    },
    {
        "^calls forth an? .- to protect you in battle for a short period of time$",
        function(facts, every)
            return every and creature(facts, Estimates.creatureStay, every)
        end,
    },
    {
        "^summons an? .- that fires at targets, dealing " .. number .. " %a+ damage",
        function(facts, every, hit)
            -- Six shots before it leaves.
            local whole = addon.ItemEffectRates.summons[facts.id] or 6 * n(hit)
            return every and damage(whole / every, facts)
        end,
    },
    {
        "^chance on harmful spell ?cast to summon an? .- for " .. number .. " sec$",
        function(facts, every, lasts)
            return creature(facts, n(lasts), every, true)
        end,
    },
    {
        "^healing spells have a chance to call forth an? .- to protect you in battle for "
            .. number
            .. " sec$",
        function(facts, every, lasts)
            return creature(facts, n(lasts), every, true)
        end,
    },
    {
        "^killing a non%-trivial enemy has a chance to raise an? .- for " .. number .. " min$",
        function(facts, _, lasts)
            -- One kill in twenty.
            return creature(facts, n(lasts) * 60, Estimates.killEvery * 20)
        end,
    },
    -- Shahram casts one of six spells: Flames (125 damage) 34 times in 100,
    -- Will (50 to all stats for 20 sec) 25, Fist (30% attack speed for 8 sec) 10.
    {
        "^summons the infernal spirit of shahram$",
        function(_, every)
            if not every then
                return
            end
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
    -- Healing and absorption.
    {
        "^instantly restores " .. number .. " life$",
        function(_, every, amount)
            return every and survival(n(amount) / every)
        end,
    },
    {
        "^restores " .. number .. " health%. can only be used at %d+%% health$",
        function(_, every, amount)
            return every and survival(n(amount) / every)
        end,
    },
    {
        "healing yourself for " .. number .. " and your nearest ally for " .. number .. "$",
        function(_, every, own)
            return every and survival(n(own) / every)
        end,
    },
    {
        "^cause party members within %d+ yds to regenerate "
            .. number
            .. " health every "
            .. number
            .. " sec$",
        function(_, _, amount, step)
            return survival(n(amount) / n(step))
        end,
    },
    {
        "^shields the wielder from physical damage, absorbing " .. number .. " damage",
        function(_, every, amount)
            return every and survival(n(amount) / every)
        end,
    },
    {
        "^a protective mana shield surrounds the caster absorbing "
            .. number
            .. " damage%. while the shield holds, increases mana regeneration by "
            .. number
            .. " every 5 sec for "
            .. number
            .. " min$",
        function(_, every, amount, mana, lasts)
            if not every then
                return
            end
            -- The shield holds half of its time.
            local values = survival(n(amount) / every)
            values.mana = n(mana) * copies(n(lasts) * 60, every) / 2
            return values
        end,
    },
    {
        "^increases healing received by up to " .. number .. " for " .. number .. " sec$",
        function(_, every, amount, lasts)
            return every and survival(n(amount) / Estimates.healEvery * copies(n(lasts), every))
        end,
    },
    {
        "^while in combat, your healing spells have a chance to grant an ally "
            .. number
            .. " armor for "
            .. number
            .. " sec$",
        function(_, every, armor, lasts)
            -- 50 armor avoid one damage per second on a tank.
            return healing(n(armor) / 50 * copies(n(lasts), every))
        end,
    },
    {
        "^channels " .. number .. " health into mana every " .. number .. " sec for " .. number .. " sec$",
        function(_, every, amount, step, lasts)
            if not every then
                return
            end
            local perSecond = n(amount) * n(lasts) / n(step) / every
            local values = survival(-perSecond)
            values.mana = perSecond * 5
            return values
        end,
    },
    {
        "^tap your mind, restoring "
            .. number
            .. " mana over %d+ sec, but reducing intellect by "
            .. number
            .. " for "
            .. number
            .. " min$",
        function(_, every, mana, intellect, lasts)
            return every
                and {
                    mana = n(mana) * 5 / every,
                    intellect = -n(intellect) * copies(n(lasts) * 60, every),
                }
        end,
    },
    -- What the wearer suffers less.
    {
        "^when struck in combat has a chance to reduce all damage taken by "
            .. number
            .. " for "
            .. number
            .. " sec$",
        function(_, _, amount, lasts)
            -- 6 blows in 100, and then a pause of 30 seconds.
            local every = base().blowEvery * 100 / 6 + 30
            return survival(n(amount) / base().blowEvery * copies(n(lasts), every))
        end,
    },
    {
        "^reduces target enemy's attack power by " .. number .. " for " .. number .. " sec$",
        function(_, every, power, lasts)
            return every and survival(n(power) / base().attackPowerPerDps * copies(n(lasts), every))
        end,
    },
    {
        "^damage caused by the target is reduced by " .. number .. " for " .. number .. " min$",
        function(_, every, amount, lasts)
            return every and survival(n(amount) / base().blowEvery * copies(n(lasts) * 60, every))
        end,
    },
    {
        "^increases your chance to dodge by " .. number .. "%% for " .. number .. " sec or until ",
        function(_, every, percent, lasts)
            return every and { dodge = rating("dodge", n(percent) * copies(n(lasts), every)) }
        end,
    },
    -- What who strikes the wearer suffers.
    {
        "^" .. number .. " %a+ damage dealt to attackers$",
        function(_, _, hit)
            return { reflected = n(hit) * base().attackPowerPerDps / base().blowEvery }
        end,
    },
    {
        "^increases %a+ resistance by %d+ and deals "
            .. number
            .. " %a+ damage to anyone who strikes you with a melee attack for "
            .. number
            .. " min$",
        function(_, every, hit, lasts)
            local whole = n(hit) * base().attackPowerPerDps / base().blowEvery
            return every and { reflected = whole * copies(n(lasts) * 60, every) }
        end,
    },
    {
        "^when struck in combat has a "
            .. number
            .. "%% chance of raising a thorny shield that inflicts "
            .. number
            .. " %a+ damage to attackers when hit .- for "
            .. number
            .. " sec$",
        function(_, _, chance, hit, lasts)
            local every = base().blowEvery * 100 / n(chance)
            local whole = n(hit) * base().attackPowerPerDps / base().blowEvery
            return { reflected = whole * copies(n(lasts), every) }
        end,
    },
    -- Weaknesses left on the target.
    {
        "increasing physical damage taken by " .. number .. " for " .. number .. " min(.*)$",
        function(facts, every, amount, lasts, rest)
            local most = rest:match("stacks up to (%d+) times")
            return every
                and facts.speed
                and {
                    weaponDps = n(amount) * copies(n(lasts) * 60, every, most and n(most)) / facts.speed,
                }
        end,
    },
    {
        "^punctures target's armor,? lowering it by " .. number .. "(.*)$",
        function(facts, every, armor, rest)
            local most = rest:match("applied up to (%d+) times")
            return every
                and facts.dps
                and {
                    weaponDps = facts.dps * Estimates.physicalShare * n(armor) * copies(
                        30,
                        every,
                        most and n(most)
                    ) / Estimates.armorScale,
                }
        end,
    },
    {
        "^channels a bolt of lightning .- causing "
            .. number
            .. " %a+ damage%. the caster is then surrounded ",
        function(facts, every, hit)
            return every and damage(n(hit) / every, facts)
        end,
    },
    -- Damage of a whole fight.
    {
        "^dealing damage has a chance to deal " .. number .. " %a+ damage to you or your current target",
        function(facts, every, hit)
            -- One in four strikes the wearer.
            return damage(0.75 * n(hit) / every, facts)
        end,
    },
    {
        "^your attacks have a chance to wax, dealing "
            .. number
            .. " %a+ damage or wane, granting "
            .. number
            .. " strength for "
            .. number
            .. " sec$",
        function(_, every, hit, strength, lasts)
            return {
                weaponDps = n(hit) / 2 / every,
                strength = n(strength) / 2 * copies(n(lasts), every),
            }
        end,
    },
    {
        "^misses with .- have a " .. number .. "%% chance to strike again$",
        function(facts, _, chance)
            -- One swing in ten misses.
            return facts.dps and { weaponDps = facts.dps * n(chance) / 1000 }
        end,
    },
    {
        "^each swing alternates your attack speed between "
            .. number
            .. "%% faster and "
            .. number
            .. "%% slower$",
        function(_, _, faster, slower)
            -- Two swings take the time of 1 / (1 + faster) and 1 / (1 - slower).
            local speed = 2 / (1 / (1 + n(faster) / 100) + 1 / (1 - n(slower) / 100))
            return { attackSpeed = rating("haste", (speed - 1) * 100) }
        end,
    },
    {
        "^improves your chance to hit with off hand attacks by " .. number .. "%%$",
        function(_, _, percent)
            -- The off hand deals a quarter of the damage.
            return { offhandHit = rating("hit", n(percent) / 4) }
        end,
    },
    -- One point of weapon skill is 0.1% to hit, on Classic's table.
    {
        "^increased feral combat %+" .. number .. "$",
        function(_, _, points)
            return { feralHit = rating("hit", n(points) / 10) }
        end,
    },
    {
        "^increased [%a%-]+ ?%a* %+" .. number .. "$",
        function(facts, _, points)
            return facts.weapon and { hit = rating("hit", n(points) / 10) }
        end,
    },
    {
        "^increases damage dealt by your pet by " .. number .. "%%$",
        function(_, _, percent)
            local more = Estimates.petDamage * n(percent) / 100
            return { petAttack = more * base().attackPowerPerDps, petSpell = more * base().castTime }
        end,
    },
    {
        "^gives " .. number .. " additional intellect to party members ",
        function(_, _, amount)
            -- It lasts longer than its cooldown.
            return { intellect = n(amount) }
        end,
    },
    {
        "^reduces the mana cost of spells by " .. number .. "%%$",
        function(_, _, percent)
            return { mana = Estimates.manaSpent * n(percent) / 100 * 5 }
        end,
    },
    -- One spell of a class, at level 60: its cost, damage or healing, and how
    -- often it is cast.
    {
        "^reduces the mana cost of riptide by " .. number .. "%%$",
        function(_, _, percent)
            return { healerMana = 230 * n(percent) / 100 * 5 / 8 }
        end,
    },
    {
        "^increases the maximum number of charges on your water shield by " .. number .. "$",
        function(_, _, charges)
            -- 2% of 5000 mana, once a minute.
            return { mana = 100 * n(charges) * 5 / 60 }
        end,
    },
    {
        "^increases the damage of your shock spells by " .. number .. "%%$",
        function(facts, _, percent)
            return damage(530 * n(percent) / 100 / 6, facts)
        end,
    },
    {
        "^fire nova damage extends the duration of your flame shock on the target by " .. number .. " sec",
        function(facts, _, longer)
            return damage(320 / 12 * n(longer) / 10, facts)
        end,
    },
    {
        "^wrath critical strikes extend the duration of your insect swarm on the target by "
            .. number
            .. " sec",
        function(facts, _, longer)
            return damage(186 / 12 * n(longer) / 10, facts, true)
        end,
    },
    {
        "^shred damage extends the duration of your rake on the target by " .. number .. " sec",
        function(_, _, longer)
            return { meleePower = 126 / 9 * n(longer) / 6 * base().attackPowerPerDps }
        end,
    },
    {
        "^reduces the energy cost of claw and rake by " .. number .. "$",
        function(_, _, energy)
            -- Every nine seconds; one energy is six damage of a Shred.
            return { meleePower = n(energy) * 6 / 9 * base().attackPowerPerDps }
        end,
    },
    {
        "^reduces the rage cost of maul and swipe by " .. number .. "$",
        function(_, _, rage)
            -- Every five seconds; one rage is 8.5 damage of a Maul.
            return { tankPower = n(rage) * 8.5 / 5 * base().attackPowerPerDps }
        end,
    },
    {
        "^increases the initial healing of regrowth by " .. number .. "%% when cast on ",
        function(_, _, percent)
            -- One cast every seven seconds.
            return healing(1021 * n(percent) / 100 / 7)
        end,
    },
    {
        "^increases the duration of your seal spells by " .. number .. " sec$",
        function(_, _, longer)
            -- 200 mana every 30 seconds.
            return { fightMana = (200 / 30 - 200 / (30 + n(longer))) * 5 }
        end,
    },
    {
        "^causes judgement to heal all nearby party members for " .. number .. "$",
        function(_, _, amount)
            return survival(n(amount) / 10)
        end,
    },
    -- Raids, player versus player, crafts and quests: bonuses of a "Use:".
    {
        "^absorbs " .. number .. " ?(%a*) damage",
        function(_, every, amount, school)
            -- One school of magic is worth nothing, as its resistance.
            if school == "" or school == "physical" or school == "magical" then
                return every and survival(n(amount) / every)
            end
            return nothing
        end,
    },
    {
        "^a shield of force protects you from the next " .. number .. " damage ",
        function(_, every, amount)
            return every and survival(n(amount) / every)
        end,
    },
    {
        "^heal %a+ ?%a* target for " .. number,
        function(_, every, amount)
            return every and healing(n(amount) / every)
        end,
    },
    {
        "^heal your target for " .. number,
        function(_, every, amount)
            return every and healing(n(amount) / every)
        end,
    },
    {
        "^heal yourself for " .. number .. "$",
        function(_, every, amount)
            return every and survival(n(amount) / every)
        end,
    },
    {
        "^restores " .. number .. " health$",
        function(_, every, amount)
            return every and survival(n(amount) / every)
        end,
    },
    {
        "^restores " .. number .. " health, increased by ",
        function(_, every, amount)
            return every and survival(n(amount) / every)
        end,
    },
    {
        "^invoke the will of the shen'dorei, increasing spirit by ",
        function(_, every)
            -- 25 Spirit for 20 seconds.
            return every and { spirit = 25 * copies(20, every) }
        end,
    },
    {
        "^increases frost and shadow spell damage done by up to " .. number .. " for " .. number .. " sec",
        function(_, every, amount, lasts)
            return { spellDamage = n(amount) * copies(n(lasts), every) }
        end,
    },
    {
        "^protects the caster with a holy shield$",
        function(_, every)
            -- 175 damage absorbed.
            return every and survival(175 / every)
        end,
    },
    {
        "^shrinks the target reducing their attack power by " .. number,
        function(_, every, power)
            return every and weaker(n(power), copies(20, every))
        end,
    },
    {
        "^deals " .. number .. " fire damage for " .. number .. " sec to all targets in a cone",
        function(facts, every, hit, lasts)
            return every and damage(n(hit) * n(lasts) / every, facts)
        end,
    },
    {
        "^creates a mobile bomb .- explodes for " .. number .. " fire damage$",
        function(facts, every, hit)
            return every and damage(n(hit) / every, facts)
        end,
    },
    {
        "^increases your armor contribution from items by " .. number .. "%%$",
        function(_, _, percent)
            return { armor = 3000 * n(percent) / 100 }
        end,
    },
    {
        "^reduces the mana cost of your totems by " .. number .. "%%$",
        function(_, _, percent)
            -- 300 mana every 30 seconds.
            return { mana = 300 * n(percent) / 100 * 5 / 30 }
        end,
    },
    {
        "^dispels polymorph .- also restores " .. number .. " health and " .. number .. " mana$",
        function(_, every, health, mana)
            if not every then
                return
            end
            local values = survival(n(health) / every)
            values.mana = n(mana) * 5 / every
            return values
        end,
    },
    {
        "^heals yourself for 15%% of your maximum health",
        function(_, every)
            -- 15% of 5,000 health, twice: healed, and added for its time.
            return every and survival(2 * 750 / every)
        end,
    },
    {
        "^increases maximum health by " .. number .. " for ",
        function(_, every, amount)
            return every and survival(n(amount) / every)
        end,
    },
    {
        "^i?n?s?t?a?n?t?l?y? ?increases? y?o?u?r? ?rage by " .. number .. "$",
        function(_, every, rage)
            -- One rage is 8.5 damage.
            return every and { meleePower = n(rage) * 8.5 / every * base().attackPowerPerDps }
        end,
    },
    {
        "^instantly increases your energy by " .. number .. "$",
        function(_, every, energy)
            -- One energy is six damage.
            return every and { meleePower = n(energy) * 6 / every * base().attackPowerPerDps }
        end,
    },
    {
        "^increases your armor by "
            .. number
            .. " and defense skill by "
            .. number
            .. " for "
            .. number
            .. " sec%. every time you take ",
        function(_, every, armor, defense, lasts)
            -- Half of it, the average while the blows take it away.
            local up = copies(n(lasts), every) / 2
            return { armor = n(armor) * up, defense = n(defense) * up }
        end,
    },
    {
        "^increases your melee and ranged damage by "
            .. number
            .. " for "
            .. number
            .. " sec%. every time you hit a target, this bonus is reduced by "
            .. number,
        function(_, every, hit, _, step)
            -- Every blow until it is spent.
            local whole = n(hit) * (n(hit) / n(step) + 1) / 2
            return every and { attackPower = whole / every * base().attackPowerPerDps }
        end,
    },
    {
        "^increases your spell damage by up to "
            .. number
            .. " and your healing by up to "
            .. number
            .. " for "
            .. number
            .. " sec%. every time you cast a spell, the bonus is reduced by "
            .. number
            .. " spell damage and "
            .. number
            .. " healing$",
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
        "^increases attack power by "
            .. number
            .. " and an additional "
            .. number
            .. " every "
            .. number
            .. " sec%. lasts "
            .. number
            .. " sec$",
        function(_, every, first, step, gap, lasts)
            local average = n(first) + n(step) * (n(lasts) / n(gap) - 1) / 2
            return { attackPower = average * copies(n(lasts), every) }
        end,
    },
    {
        "^increases healing done by the next " .. number .. " spells by up to " .. number .. " for ",
        function(_, every, casts, amount)
            return { healing = n(amount) * copies(n(casts) * 2.5, every) }
        end,
    },
    {
        "^your magical heals provide the target with a shield that absorbs damage equal to "
            .. number
            .. "%% of the amount healed for "
            .. number
            .. " sec$",
        function(_, every, percent, lasts)
            return healing(Estimates.healPerSecond * n(percent) / 100 * copies(n(lasts), every))
        end,
    },
    {
        "^gives a chance on melee or ranged attack to apply an armor penetration effect on you for "
            .. number
            .. " sec, lowering the target's physical armor by "
            .. number
            .. " to your own attacks%. .- up to "
            .. number
            .. " times$",
        function(facts, every, lasts, armor, most)
            -- Two thirds of the copies, the average while they grow.
            local whole = n(armor) * n(most) * 2 / 3
            return every and sunder(facts, whole, copies(n(lasts), every))
        end,
    },
    {
        "^increases damage done by magical spells and effects by up to "
            .. number
            .. ", and decreases the magical resistances of your spell targets by %d+ for "
            .. number
            .. " sec$",
        function(_, every, amount, lasts)
            return { spellDamage = n(amount) * copies(n(lasts), every) }
        end,
    },
    {
        "^increases your critical strike chance with all spells and attacks by "
            .. number
            .. "%% for "
            .. number
            .. " sec or until ",
        function(_, every, percent)
            -- One critical strike takes it away: some ten seconds.
            return { crit = rating("crit", n(percent)) * copies(10, every) }
        end,
    },
    {
        "^marks your target, increasing your critical strike chance against them by "
            .. number
            .. "%% for "
            .. number
            .. " sec",
        function(_, every, percent, lasts)
            return { crit = rating("crit", n(percent)) * copies(n(lasts), every) }
        end,
    },
    {
        "^marks a target for delivery%. .- deal " .. number .. " %a+ damage",
        function(facts, every, hit)
            return every and damage(n(hit) / every, facts)
        end,
    },
    {
        "^calls down a meteor, .- for " .. number .. " total %a+ damage$",
        function(facts, every, hit)
            return every and damage(n(hit) / every, facts)
        end,
    },
    {
        "^creates a cloud of poison .- suffer "
            .. number
            .. " %a+ damage every "
            .. number
            .. " sec.-lasts for "
            .. number
            .. " sec$",
        function(facts, every, hit, step, lasts)
            return every and damage(n(hit) * n(lasts) / n(step) / every, facts)
        end,
    },
    {
        "^increases stamina by " .. number .. " and reduces physical damage taken by " .. number .. " for ",
        function(_, every, stamina, amount)
            -- Two minutes; what it takes away is paid only then.
            local up = copies(125, every)
            local values = survival(n(amount) / base().blowEvery * up)
            values.stamina = n(stamina) * up
            return values
        end,
    },
    {
        "^gives " .. number .. " additional stamina to party members ",
        function(_, _, amount)
            return { stamina = n(amount) }
        end,
    },
    {
        "^restores "
            .. number
            .. " health over "
            .. number
            .. " sec%. .- gain "
            .. number
            .. " strength for ",
        function(_, every, amount, _, strength)
            if not every then
                return
            end
            local values = survival(n(amount) / every)
            values.strength = n(strength) * copies(60, every)
            return values
        end,
    },
    {
        "^summons a mana spring totem for "
            .. number
            .. " sec, restoring "
            .. number
            .. " mana every "
            .. number
            .. " sec",
        function(_, every, lasts, mana, step)
            return every and { mana = n(lasts) / n(step) * n(mana) * 5 / every }
        end,
    },
    -- One use every five minutes of a class trinket.
    {
        "^infuses you with arcane energy, .- will deal " .. number .. " damage to enemies ",
        function(_, every, hit)
            return every and { rangedAttackPower = n(hit) / every * base().attackPowerPerDps }
        end,
    },
    {
        "^instantly clears the cooldowns of aimed shot",
        function(_, every)
            -- One more of each shot.
            return every and { rangedAttackPower = 1700 / every * base().attackPowerPerDps }
        end,
    },
    {
        "^empowers your pet, increasing pet damage by " .. number .. "%% .- for " .. number .. " sec",
        function(_, every, percent, lasts)
            local perSecond = Estimates.petDamage * n(percent) / 100 * copies(n(lasts), every)
            return { petAttack = perSecond * base().attackPowerPerDps, petSpell = perSecond * base().castTime }
        end,
    },
    {
        "^quickens the mind, increasing the mage's casting speed by "
            .. number
            .. "%% for "
            .. number
            .. " sec$",
        function(facts, every, percent, lasts)
            return damage(Estimates.spellDps * n(percent) / 100 * copies(n(lasts), every), facts, true)
        end,
    },
    {
        "^energizes a paladin with light, increasing melee attack speed by "
            .. number
            .. "%% and spell casting speed by "
            .. number
            .. "%% for "
            .. number
            .. " sec$",
        function(_, every, melee, casts, lasts)
            local up = copies(n(lasts), every)
            local values = healing(Estimates.healPerSecond * n(casts) / 100 * up)
            values.attackSpeed = rating("haste", n(melee) * up)
            return values
        end,
    },
    {
        "^aligns the shaman with nature, increasing spell damage by "
            .. number
            .. "%%.- for "
            .. number
            .. " sec$",
        function(facts, every, percent, lasts)
            local part = n(percent) / 100 * copies(n(lasts), every)
            local values = damage(Estimates.spellDps * part, facts, true)
            values.healing = Estimates.healPerSecond * part * base().castTime
            values.mana = -Estimates.manaSpent * part * 5
            return values
        end,
    },
    {
        "^decreases the mana cost of all druid shapeshifting forms by ",
        function(_, every)
            -- Two forms of 680 mana.
            return every and { fightMana = 2 * 680 * 5 / every }
        end,
    },
    {
        "^increases the chance to apply rogue poisons to your target by "
            .. number
            .. "%% for "
            .. number
            .. " sec$",
        function(_, every, percent, lasts)
            -- One blow a second, 130 damage a poison.
            local perSecond = 130 * n(percent) / 100 * copies(n(lasts), every)
            return { meleePower = perSecond * base().attackPowerPerDps }
        end,
    },
    {
        "^reduces the casting time of your [%a ]+ spells by "
            .. number
            .. "%%, and reduces the mana cost of your healing spells by "
            .. number
            .. "%% for "
            .. number
            .. " sec$",
        function(_, every, faster, cheaper, lasts)
            local up = copies(n(lasts), every)
            local values = healing(Estimates.healPerSecond * (1 / (1 - n(faster) / 100) - 1) * up)
            values.healerMana = Estimates.manaSpent * n(cheaper) / 100 * 5 * up
            return values
        end,
    },
    {
        "^increases the damage dealt by your lightning shield spell by "
            .. number
            .. "%% for "
            .. number
            .. " sec$",
        function(_, every, percent, lasts)
            -- One charge of 200 damage every three seconds, for who is struck.
            local perSecond = 200 / 3 * n(percent) / 100 * copies(n(lasts), every)
            return { reflected = perSecond * base().attackPowerPerDps }
        end,
    },
    {
        "^increases the critical hit chance of your destruction spells by "
            .. number
            .. "%% for "
            .. number
            .. " sec$",
        function(_, every, percent, lasts)
            return { spellCrit = rating("crit", n(percent)) * copies(n(lasts), every) }
        end,
    },
    {
        "^increases the critical hit chance of your arcane spells by "
            .. number
            .. "%%, and increases .- by "
            .. number
            .. "%% for "
            .. number
            .. " sec$",
        function(facts, every, percent, bonus, lasts)
            -- One spell in five critical, half as much again.
            local part = (n(percent) + 20 * n(bonus) / 100) / 2 / 100
            return damage(Estimates.spellDps * part * copies(n(lasts), every), facts, true)
        end,
    },
    -- Creatures again.
    {
        "^summons an? .- to your aid for " .. number .. " sec$",
        function(facts, every, lasts)
            return every and creature(facts, n(lasts), every)
        end,
    },
    {
        "^calls forth an? .- ancestor to fight at your side and heal you for " .. number .. " sec$",
        function(facts, every, lasts)
            return every and creature(facts, n(lasts), every)
        end,
    },
    {
        "^activates your .- to fight for you for " .. number .. " (%a+)$",
        function(facts, every, lasts, unit)
            return every and units[unit] and creature(facts, n(lasts) * units[unit], every)
        end,
    },
    {
        "^creates a battle chicken that will fight for you for " .. number .. " min ",
        function(facts, every, lasts)
            return every and creature(facts, n(lasts) * 60, every)
        end,
    },
    {
        "^calls forth 3 servants of the house barov ",
        function(facts, every)
            -- Three weak servants, as one creature, for 20 seconds.
            return every and creature(facts, 20, every)
        end,
    },
    {
        "^page everlook emergency services for .- for " .. number .. " sec$",
        function(_, every, lasts)
            -- As much as a healer.
            return every and healing(Estimates.healPerSecond * copies(n(lasts), every))
        end,
    },
    -- What a weapon or a trinket sets off.
    {
        "^blasts your enemy with lightning, dealing "
            .. number
            .. " %a+ damage .- slowing its attack speed by "
            .. number
            .. "%% for "
            .. number
            .. " sec$",
        function(facts, every, hit, slower, lasts)
            local values = damage(n(hit) / every, facts)
            local avoided = 1 - 1 / (1 + n(slower) / 100)
            values.survival = survival(Estimates.damageTaken * avoided * copies(n(lasts), every)).survival
            return values
        end,
    },
    {
        "^lash the enemy with the rage of sul'thraze, reducing their attack power by "
            .. number
            .. " for "
            .. number
            .. " sec and dealing "
            .. number,
        function(facts, every, power, lasts, hit)
            local values = weaker(n(power), copies(n(lasts), every))
            values.weaponDps = damage(2 * n(hit) / every, facts).weaponDps
            return values
        end,
    },
    {
        "^blasts up to 3 targets for " .. number .. " %a+ damage",
        function(facts, every, hit)
            return damage(n(hit) / every, facts)
        end,
    },
    {
        "^deal " .. number .. " %a+ damage and slow movement speed ",
        function(facts, every, hit)
            return every and damage(n(hit) / every, facts)
        end,
    },
    {
        "^grants 1 extra attack on your next swing$",
        function(facts, every)
            return every and facts.speed and facts.dps and { weaponDps = facts.speed * facts.dps / every }
        end,
    },
    {
        "^decrease the armor of the target by " .. number .. " for " .. number .. " sec",
        function(facts, every, armor, lasts)
            return every and sunder(facts, n(armor), copies(n(lasts), every))
        end,
    },
    {
        "^reduces targets armor by " .. number .. " for " .. number .. " sec$",
        function(facts, every, armor, lasts)
            return every and sunder(facts, n(armor), copies(n(lasts), every))
        end,
    },
    {
        "^reduces an enemy's armor by " .. number .. "%. stacks up to " .. number .. " times$",
        function(facts, every, armor, most)
            -- 45 seconds each.
            return every and sunder(facts, n(armor), copies(45, every, n(most)))
        end,
    },
    {
        "^lowers the attack power of the target by " .. number .. " for " .. number .. " min$",
        function(_, every, power, lasts)
            return every and weaker(n(power), copies(n(lasts) * 60, every))
        end,
    },
    {
        "^reduces t?h?e? ?e?n?e?m?y? ?target's attack power by " .. number .. " for " .. number .. " sec$",
        function(_, every, power, lasts)
            return every and weaker(n(power), copies(n(lasts), every))
        end,
    },
    {
        "^chance on harmful spell cast to reduce target's attack power by "
            .. number
            .. " for "
            .. number
            .. " sec$",
        function(_, every, power, lasts)
            return weaker(n(power), copies(n(lasts), every))
        end,
    },
    {
        "^spell damage taken by target increased by " .. number .. "%% for " .. number .. " sec$",
        function(facts, every, percent, lasts)
            return every
                and damage(Estimates.spellDps * n(percent) / 100 * copies(n(lasts), every), facts, true)
        end,
    },
    {
        "^next spell cast within %d+ sec will cast instantly$",
        function(facts, every)
            -- The time of one cast, 2.5 seconds, once each proc.
            return every and damage(Estimates.spellDps * 2.5 / every, facts, true)
        end,
    },
    {
        "^a burst of energy fills the caster, increasing his damage by "
            .. number
            .. " and armor by "
            .. number
            .. " for "
            .. number
            .. " sec$",
        function(facts, every, hit, armor, lasts)
            local up = every and copies(n(lasts), every)
            return up and facts.speed and { weaponDps = n(hit) / facts.speed * up, armor = n(armor) * up }
        end,
    },
    {
        "^heal yourself for "
            .. number
            .. " and increase your strength by "
            .. number
            .. " for "
            .. number
            .. " sec$",
        function(_, every, amount, strength, lasts)
            if not every then
                return
            end
            local values = survival(n(amount) / every)
            values.strength = n(strength) * copies(n(lasts), every)
            return values
        end,
    },
    {
        "^increases attack power by "
            .. number
            .. ", and attack power against undead by an additional %d+ for "
            .. number
            .. " sec$",
        function(_, every, power, lasts)
            return every and { attackPower = n(power) * copies(n(lasts), every) }
        end,
    },
    {
        "^grants the wielder "
            .. number
            .. " defense, "
            .. number
            .. " armor, "
            .. number
            .. " attack power, .- for "
            .. number
            .. " sec$",
        function(_, every, defense, armor, power, lasts)
            local up = every and copies(n(lasts), every)
            return up and { defense = n(defense) * up, armor = n(armor) * up, attackPower = n(power) * up }
        end,
    },
    {
        "^each melee hit grants you a stack of improving form%. at "
            .. number
            .. " stacks perfect your form, inflicting "
            .. number
            .. " physical damage .- all your stats by "
            .. number
            .. " for "
            .. number
            .. " sec$",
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
    -- Damage added to blows and shots.
    {
        "^has a " .. number .. "%% chance to smite your target for " .. number .. " %a+ damage when you ",
        function(facts, _, chance, hit)
            -- Then a pause of 20 seconds.
            return damage(n(hit) / (base().swing * 100 / n(chance) + 20), facts)
        end,
    },
    {
        "^smite your target with the power of the holy spring, inflicting " .. number .. " %a+ damage$",
        function(facts, every, hit)
            return damage(n(hit) / every, facts)
        end,
    },
    {
        "^" .. number .. "%% chance of dealing " .. number .. " %a+ damage on a successful melee attack$",
        function(facts, _, chance, hit)
            return onEveryBlow(facts, n(hit) * n(chance) / 100)
        end,
    },
    {
        "^grants a chance on striking the enemy for " .. number .. " %a+ damage$",
        function(_, every, hit)
            return { attackPower = n(hit) / every * base().attackPowerPerDps }
        end,
    },
    {
        "^chance to strike your melee target with lightning for " .. number .. " %a+ damage",
        function(_, every, hit)
            return { meleePower = n(hit) / every * base().attackPowerPerDps }
        end,
    },
    {
        "^chance to strike your ranged target with a shadowbolt for " .. number .. " %a+ damage$",
        function(_, every, hit)
            return { weaponDps = n(hit) / every }
        end,
    },
    {
        "^all ranged auto%-attacks conjure an icy bolt .- inflicting " .. number .. " %a+ damage$",
        function(facts, _, hit)
            return onEveryBlow(facts, n(hit))
        end,
    },
    {
        "^thrown attacks explode on impact, causing " .. number .. " %a+ damage to nearby enemies$",
        function(facts, _, hit)
            return onEveryBlow(facts, n(hit))
        end,
    },
    {
        "^adds " .. number .. " %a+ damage to your weapon attack$",
        function(facts, _, hit)
            return onEveryBlow(facts, n(hit))
        end,
    },
    {
        "^deals " .. number .. " %a+ damage to anyone who strikes you with a melee attack$",
        function(_, _, hit)
            return { reflected = n(hit) * base().attackPowerPerDps / base().blowEvery }
        end,
    },
    {
        "^on successful melee or ranged attack gain " .. number .. " mana",
        function(_, _, mana)
            return { fightMana = n(mana) * 5 / base().swing }
        end,
    },
    {
        "^melee attacks have a " .. number .. "%% chance to grant a clearcasting state",
        function(facts, _, chance)
            -- A spell of 300 mana, no more than one every 30 seconds.
            local every = math.max(30, (facts.speed or base().swing) * 100 / n(chance))
            return { fightMana = 300 * 5 / every }
        end,
    },
    {
        "^gives a chance when your harmful spells land to increase the damage of your spells and effects by "
            .. number
            .. " for "
            .. number
            .. " sec$",
        function(_, _, amount, lasts)
            -- Five spells in 100, one every 2.5 seconds.
            return { spellDamage = n(amount) * copies(n(lasts), 2.5 * 100 / 5) }
        end,
    },
    {
        "^"
            .. number
            .. "%% chance on successful spellcast to increase your spirit by "
            .. number
            .. " for "
            .. number
            .. " sec$",
        function(_, _, chance, spirit, lasts)
            return { spirit = n(spirit) * copies(n(lasts), 2.5 * 100 / n(chance)) }
        end,
    },
    {
        "^chance on hit to grant nearby party members " .. number .. "%% increased critical strike chance$",
        function(_, _, percent)
            -- 15 seconds, one in five blows, then a pause of a minute.
            return { crit = rating("crit", n(percent)) * copies(15, 75) }
        end,
    },
    {
        "^sometimes heals bearer of " .. number .. " damage when damaging an enemy in melee",
        function(_, every, amount)
            return survival(n(amount) / every)
        end,
    },
    {
        "^your casts of .- in combat grant up to "
            .. number
            .. " increased healing and up to "
            .. number
            .. " increased damage for "
            .. number
            .. " sec$",
        function(_, _, heal, spell)
            -- The next cast comes before it ends.
            return { healing = n(heal), spellDamage = n(spell) }
        end,
    },
    -- When struck.
    {
        "^when struck in combat has a "
            .. number
            .. "%% chance t?o?o?f? encas[%a ]+ in bone, increasing armor by "
            .. number
            .. " for "
            .. number
            .. " sec$",
        function(_, _, chance, armor, lasts)
            return { armor = n(armor) * copies(n(lasts), struckEvery(chance)) }
        end,
    },
    {
        "^when struck in combat has a "
            .. number
            .. "%% chance of increasing all party member's armor by "
            .. number
            .. " for "
            .. number
            .. " sec",
        function(_, _, chance, armor, lasts)
            -- At most once a minute.
            return { armor = n(armor) * copies(n(lasts), struckEvery(chance) + 60) }
        end,
    },
    {
        "^when struck in combat has a " .. number .. "%% chance to heal you for " .. number .. "$",
        function(_, _, chance, amount)
            return survival(n(amount) / struckEvery(chance))
        end,
    },
    {
        "^when struck has a " .. number .. "%% chance of stealing " .. number .. " life from the attacker ",
        function(_, _, chance, amount)
            local perSecond = n(amount) / struckEvery(chance)
            local values = survival(perSecond)
            values.reflected = perSecond * base().attackPowerPerDps
            return values
        end,
    },
    {
        "^when struck in combat has a "
            .. number
            .. "%% chance to make you invulnerable to melee damage for "
            .. number
            .. " sec%. .- once every "
            .. number
            .. " sec$",
        function(_, _, chance, lasts, pause)
            return survival(Estimates.damageTaken * n(lasts) / (struckEvery(chance) + n(pause)))
        end,
    },
    {
        "^has a "
            .. number
            .. "%% chance when struck in combat of increasing all stats by "
            .. number
            .. " for "
            .. number
            .. " min$",
        function(_, _, chance, stat, lasts)
            -- At most once every two minutes.
            local up = n(stat) * copies(n(lasts) * 60, struckEvery(chance) + 120)
            return { strength = up, agility = up, stamina = up, intellect = up, spirit = up }
        end,
    },
    {
        "^has a chance when struck in combat to increase your chance to block by "
            .. number
            .. "%% for "
            .. number
            .. " sec",
        function(_, every, percent, lasts)
            return { blockRating = rating("blockRating", n(percent)) * copies(n(lasts), every) }
        end,
    },
    {
        "^"
            .. number
            .. "%% chance when struck in melee to gain a holy shield, absorbing "
            .. number
            .. " damage",
        function(_, _, chance, amount)
            return survival(n(amount) / struckEvery(chance))
        end,
    },
    {
        "^when struck by a non%-periodic damage spell you have a "
            .. number
            .. "%% chance of getting a %d+ sec spell shield that absorbs "
            .. number,
        function(_, _, chance, amount)
            -- A harmful spell every 10 seconds, and then a pause of 10.
            return survival(n(amount) / (10 * 100 / n(chance) + 10))
        end,
    },
    {
        "^when the shield blocks, it releases an electrical charge ",
        function()
            -- 100 damage.
            return { reflected = 100 * base().attackPowerPerDps / base().blockEvery }
        end,
    },
    -- Auras for the whole party count for the wearer.
    {
        "^increases the spell critical chance of all party members within %d+ yards by " .. number .. "%%$",
        function(_, _, percent)
            return { spellCrit = rating("crit", n(percent)) }
        end,
    },
    {
        "^increases damage and healing done by magical spells and effects of all party members within %d+ yards by up to "
            .. number
            .. "$",
        function(_, _, amount)
            return { spellPower = n(amount) }
        end,
    },
    {
        "^increases healing done by magical spells and effects of all party members within %d+ yards by up to "
            .. number
            .. "$",
        function(_, _, amount)
            return { healing = n(amount) }
        end,
    },
    {
        "^restores " .. number .. " mana per 5 seconds to all party members ",
        function(_, _, amount)
            return { mana = n(amount) }
        end,
    },
    {
        "^gives " .. number .. " additional armor to nearby party members ",
        function(_, _, amount)
            return { armor = n(amount) }
        end,
    },
    {
        "^%+" .. number .. " attack power in cat, bear, and dire bear forms only$",
        function(_, _, power)
            return { feralAttackPower = n(power) }
        end,
    },
    {
        "^increases spell damage and healing by up to " .. number .. "%. grants an additional ",
        function(_, _, amount)
            return { spellPower = n(amount) }
        end,
    },
    {
        "^improves your chance to get a critical strike with melee and ranged attacks by " .. number .. "%%$",
        function(_, _, percent)
            return { physicalCrit = rating("crit", n(percent)) }
        end,
    },
    {
        "^increases the critical effect chance of your holy spells by " .. number .. "%%$",
        function(_, _, percent)
            return { spellCrit = rating("crit", n(percent)) }
        end,
    },
    {
        "^increases the effects that healing and mana potions have on the wearer by " .. number .. "%%$",
        function(_, _, percent)
            -- A potion of 1,800 every two minutes.
            return { mana = 1800 * n(percent) / 100 * 5 / 120 }
        end,
    },
    {
        "^allows " .. number .. "%% of your mana regeneration to continue while casting$",
        function(_, _, percent)
            -- 200 mana every five seconds out of combat.
            return { mana = 200 * n(percent) / 100 }
        end,
    },
    {
        "^increases spirit by " .. number .. "%%$",
        function(_, _, percent)
            return { spirit = 250 * n(percent) / 100 }
        end,
    },
    -- Pets.
    {
        "^increases the damage done by your pets by " .. number .. "%%$",
        function(_, _, percent)
            local more = Estimates.petDamage * n(percent) / 100
            return { petAttack = more * base().attackPowerPerDps, petSpell = more * base().castTime }
        end,
    },
    {
        "^increases your pet's critical strike chance by " .. number .. "%%$",
        function(_, _, percent)
            local more = Estimates.petDamage * n(percent) / 100
            return { petAttack = more * base().attackPowerPerDps, petSpell = more * base().castTime }
        end,
    },
    -- More bonuses of one spell; the plain ones are in ItemEffectSpells.
    {
        "^gain up to " .. number .. " mana each time you cast healing touch$",
        function(_, _, mana)
            return { healerMana = n(mana) * 5 / 7 }
        end,
    },
    {
        "^regain up to " .. number .. " mana each time you cast lesser healing wave$",
        function(_, _, mana)
            return { healerMana = n(mana) * 5 / 4 }
        end,
    },
    {
        "^your frostbolt spells have a " .. number .. "%% chance to restore " .. number .. " mana when cast$",
        function(_, _, chance, mana)
            return { fightMana = n(chance) / 100 * n(mana) * 5 / 3 }
        end,
    },
    {
        "^causes wrath to have a " .. number .. "%% chance to restore " .. number .. " mana$",
        function(_, _, chance, mana)
            return { fightMana = n(chance) / 100 * n(mana) * 5 / 4 }
        end,
    },
    {
        "^causes holy shock to reduce the cast time of your next holy light .- by " .. number .. " sec$",
        function(_, _, faster)
            -- Every ten seconds.
            return healing(Estimates.healPerSecond * n(faster) / 10)
        end,
    },
    {
        "^each of your heal over time effects on the target reduces .- swiftmend by " .. number .. " sec ",
        function(_, _, faster)
            return healing(900 / (15 - n(faster)) - 900 / 15)
        end,
    },
    {
        "^increases the amount of damage absorbed by power word: shield by " .. number .. "$",
        function(_, _, amount)
            return healing(n(amount) / 15)
        end,
    },
    {
        "^increases the damage absorbed by your mana shield by " .. number .. "$",
        function(_, _, amount)
            -- Once every three minutes.
            return survival(n(amount) / 180)
        end,
    },
    {
        "^increases the holy damage bonus of your judgement of the crusader by " .. number .. "$",
        function(_, _, amount)
            -- A holy blow every five seconds takes a third of it.
            return { meleePower = n(amount) / 3 / 5 * base().attackPowerPerDps }
        end,
    },
    {
        "^increases the melee attack power bonus of your seal of the crusader by "
            .. number
            .. " and .- by "
            .. number
            .. "$",
        function(_, _, _, amount)
            -- The seal is judged at once: only the judgement stays.
            return { meleePower = n(amount) / 3 / 5 * base().attackPowerPerDps }
        end,
    },
    {
        "^increases the block value of your shield by " .. number .. "%% while holy shield is active$",
        function(_, _, percent)
            -- 150 block value.
            return { blockValue = 150 * n(percent) / 100 }
        end,
    },
    {
        "^you gain an additional " .. number .. " rage from activating enrage and an additional ",
        function(_, _, rage)
            -- Once a minute.
            return { tankPower = n(rage) * 8.5 / 60 * base().attackPowerPerDps }
        end,
    },
    {
        "^your enrage ability generates an additional " .. number .. " rage ",
        function(_, _, rage)
            return { tankPower = n(rage) * 8.5 / 60 * base().attackPowerPerDps }
        end,
    },
    {
        "^your lacerate hits have a " .. number .. "%% chance to reset the cooldown on primal bite$",
        function(_, _, chance)
            -- 250 damage, one Lacerate every three seconds.
            return { tankPower = n(chance) / 100 * 250 / 3 * base().attackPowerPerDps }
        end,
    },
    {
        "^your lightning bolt ability can now also trigger the maelstrom weapon talent",
        function(facts)
            -- One cast in 20 made instant, every three seconds.
            return damage(Estimates.spellDps * 2.5 / 60, facts, true)
        end,
    },
    -- Known and worth nothing to the score: what strikes only from afar, mana
    -- for who is struck (no tank weighs it), a random potion, dispels, an imp,
    -- bonuses only against one creature type or while bleeding.
    { "^reduces ranged damage taken by ", neutral },
    { "^when struck in combat, drain %d+ mana from the attacker$", neutral },
    { "chance when struck in combat to gain %d+ mana per 5 sec ", neutral },
    { "^when struck in combat, has a chance to energize you for ", neutral },
    { "when one of your spells is resisted$", neutral },
    { "^reach into the bag and hope for the best$", neutral },
    { "^reduces the mana cost of purify and cleanse ", neutral },
    { " mana per 5 sec to your imp$", neutral },
    { "^judgement casts against %a+ reduce ", neutral },
    { "^shock casts against %a+ reduce ", neutral },
    { "^increases %a+ by %d+ while affected by a bleed$", neutral },
    { "^increases armor by %d+ for %d+ sec but cannot cast spells or attack ", neutral },
    { "^transform all enemies within %d+ yds into ", neutral },
    { "^call upon nature's protection for %d+ sec%. the first enemy ", neutral },
    -- The same for raids, crafts and player versus player: control, travel,
    -- one school of magic, one creature type or place, protection from a pushback.
    { "^gives you a %d+%% chance to avoid interruption ", neutral },
    { "^hamstring rage cost reduced ", neutral },
    { "^increases the speed of your ghost wolf ", neutral },
    { "^reduces the cost of your hamstring ", neutral },
    { "^increases the radius of ", neutral },
    { "^decreases the cooldown of kick ", neutral },
    { "^decreases the cooldown of feign death ", neutral },
    { "^reduces the cooldown of grounding totem ", neutral },
    { "^reduces the cooldown of your shifting power ", neutral },
    { "^increases all resistances by %d+ and ", neutral },
    { "^increases resistances to all schools ", neutral },
    { "^increases your spell resistances ", neutral },
    { "^increases fire resistance by ", neutral },
    { "^your spells pierce %d+ magical resistances", neutral },
    { "^enemy is inflicted with the bleakwood curse ", neutral },
    { "^reflects %a+ spells back ", neutral },
    { "^reduces your damage taken by %d+%% in the battle ring ", neutral },
    { "^protects the wearer from being fully engulfed ", neutral },
    { "^increases your damage against undead ", neutral },
    { "^harmful spell casts and attacks against furbolg ", neutral },
    { "^in a forest or grassland, ", neutral },
    { "^melee attacks deal %d+ additional %a+ damage against frozen targets$", neutral },
    { "^increases strength by %d+ while carrying a full inventory$", neutral },
    { "^when struck by a harmful spell, the caster of that spell ", neutral },
    { "^gives the wearer a %d+%% chance of being able to resurrect ", neutral },
    { "^prevents an attack that would otherwise kill you", neutral },
    { "^on landing a killing blow that grants experience ", neutral },
    { "^chance to embed a seed into enemy ", neutral },
    { "^your well fed buffs metabolize ", neutral },
    { "^increases your pet's armor ", neutral },
    { "^increases your pet's maximum health ", neutral },
    { "^gives invisibility ", neutral },
    { "^heal your pet for ", neutral },
    { "^absorb up to %d+ damage and stun yourself ", neutral },
    { "^increases intellect by %d+ at night$", neutral },
    { "^jumper cables ", neutral },
    { "^while equipped, the wearer suffers less damage from falls$", neutral },
    { "^knocks down all nearby enemies ", neutral },
    { "^disorients the target", neutral },
    { "^transforms? ", neutral },
    { "^returns you to ", neutral },
    { "^calls forth anathema$", neutral },
    { "^calls forth benediction$", neutral },
    { "^creates a portal", neutral },
    { "^safely transport yourself ", neutral },
    { "^rips the dimensional walls ", neutral },
    { "^turns the target into a chicken ", neutral },
    { "^disrupt a magnetic field ", neutral },
    { "^lets you walk on water ", neutral },
    { "^gain the ability to walk on water ", neutral },
    { "^charms? t", neutral },
    { "^fear all demons ", neutral },
    { "^engage in mental combat ", neutral },
    { "^finds the nearest treasure chest", neutral },
    { "^right click to summon ", neutral },
    { "^you feel at peace ", neutral },
    { "^removes ", neutral },
    { "^conjures a lily root ", neutral },
    { "^casts your summon voidwalker spell ", neutral },
    { "^reduces the mana cost of your next revive pet ", neutral },
    { "^your next melee or ranged attack within %d+ sec will root ", neutral },
    { "^refreshes the cooldown of fire ward ", neutral },
    { "^perform a propellerstorm", neutral },
    { " mana over %d+ sec%. must remain seated while drinking$", neutral },
    -- It only adds to the damage the weapon's own proc already counts.
    { "^movement can generate static electricity$", neutral },
}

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
do
    local firsts = {}
    for index, rule in ipairs(rules) do
        firsts[index] = rule[1]:match("^%^(%a+) ")
        if firsts[index] then
            byWord[firsts[index]] = {}
        end
    end
    for index, rule in ipairs(rules) do
        local first = firsts[index]
        if first then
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
    local every
    if facts.trigger == "onUse" then
        every = facts.cooldown
    elseif facts.trigger == "onProc" then
        every = facts.period or facts.every
    else
        every = facts.every
    end
    for _, rule in ipairs(byWord[text:match("^%a+")] or anyWord) do
        local found = { text:find(rule[1]) }
        if found[1] then
            return rule[2](facts, every, unpack(found, 3)) or nil
        end
    end
    return facts.trigger == "onEquip" and addon.ItemEffectSpells.read(text) or nil
end
