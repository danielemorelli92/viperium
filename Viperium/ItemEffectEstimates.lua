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

-- Assumptions of ours. A summoned creature deals, after the target's armor,
-- this much damage per second for each of its levels (Book of the Dead: a level
-- 60 Skeleton swings for 60 a second before armor), and stays this long when
-- the line says only "a short period of time".
Estimates.creatureDamage, Estimates.creatureStay = 0.65, 15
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

local number = "([%d][%d%.,]*)"
local units = { sec = 1, min = 60 }

local function n(text)
    return tonumber((text:gsub(",", ""):gsub("%.$", "")))
end

local function base()
    return addon.ItemEffects
end

-- Damage per second of the wearer or of who fights for them. A weapon carries
-- it as its own; a line only casters use gives spell damage; otherwise each
-- model weighs one of the two.
local function damage(perSecond, facts, spell)
    if spell then
        return { spellDamage = perSecond * base().castTime }
    end
    if facts.weapon and facts.trigger == "onProc" then
        return { weaponDps = perSecond }
    end
    return {
        spellDamage = perSecond * base().castTime,
        attackPower = perSecond * base().attackPowerPerDps,
    }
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
    local whole = addon.ItemEffectRates.summons[facts.id] or level * Estimates.creatureDamage * lasts
    return damage(whole / math.max(every, lasts), facts, spell)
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
    -- It only adds to the damage the weapon's own proc already counts.
    { "^movement can generate static electricity$", neutral },
}

--- The value of a whole line, already in lower case and without its prefix and
--- cooldown, or nil when no rule here describes it.
function Estimates.read(text, facts)
    text = text:gsub("%.$", "")
    local every
    if facts.trigger == "onUse" then
        every = facts.cooldown
    elseif facts.trigger == "onProc" then
        every = facts.period
    else
        every = facts.every
    end
    for _, rule in ipairs(rules) do
        local found = { text:find(rule[1]) }
        if found[1] then
            return rule[2](facts, every, unpack(found, 3)) or nil
        end
    end
end
