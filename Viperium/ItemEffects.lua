local _, addon = ...
-- What a "Use:", "Equip:" or "Chance on hit:" line of an item is worth, as an
-- average amount of the stats the score already weighs. Pure: it reads
-- the line once, when UpgradeReader reads the item, and the read is cached.
--
-- * a permanent bonus counts in full;
-- * a "Use:" bonus counts as amount x duration / cooldown;
-- * a weapon's "Chance on hit:" counts at the rate measured on Forever
--   (ItemEffectRates), or at two procs per minute, the most common one,
--   because the game never shows it;
-- * damage or mana that spells or attacks may trigger counts at the same rate;
--   its damage becomes spell damage or attack power, by what triggers it;
-- * damage that needs neither, as a "Use:" bolt, is `strike`: the score weighs
--   it as the better of the two for the build;
-- * damage to who strikes the wearer counts for tanks only (`reflected`);
-- * a bonus that needs a place, a time of day or a creature type counts only
--   for the part that always works;
-- * creatures, healing, weaknesses left on the target and the spells of one
--   class are estimated line by line (ItemEffectEstimates).
--
-- Rates and their sources: docs/research/gear/scoring/item-effects.md.
-- Forever has no Italian client, so the lines read here are English; a line
-- that no rule describes stays "unknown" and is never given a number.
local Effects = {}
addon.ItemEffects = Effects

Effects.procsPerMinute = 1
-- The same for a weapon's "Chance on hit:".
Effects.weaponProcsPerMinute = 2
-- Seconds before a "Use:" effect returns, when neither the client nor
-- ItemEffectRates tells it: the most common one.
Effects.useCooldown = 300
-- Seconds of a cast whose damage grows by one for each point of spell damage,
-- and attack power worth one damage per second.
Effects.castTime, Effects.attackPowerPerDps = 3.5, 14
-- Assumptions of ours: the swing of a weapon whose speed the line does not
-- tell, and what a tank meets, one blow every two seconds, one in five blocked.
Effects.swing, Effects.blowEvery, Effects.blockEvery = 2.5, 2, 10

-- Rating points of 1%, so a percent bonus is weighed as the ratings are.
local function rating(stat, percent)
    return percent * addon.Upgrade.level60RatingsPerPercent[stat]
end
Effects.rating = rating

-- A number in a line, and its value.
local number = "([%d][%d%.,]*)"

local function numberOf(text)
    return tonumber((text:gsub(",", ""):gsub("%.$", "")))
end
Effects.value = numberOf

--- A pattern written with # for a number, which it captures.
function Effects.pattern(text)
    return (text:gsub("#", function()
        return number
    end))
end

-- The patterns of this file, each made once.
local patterns = setmetatable({}, {
    __index = function(made, text)
        made[text] = Effects.pattern(text)
        return made[text]
    end,
})

local flat = {
    ["strength"] = { "strength" },
    ["agility"] = { "agility" },
    ["stamina"] = { "stamina" },
    ["intellect"] = { "intellect" },
    ["spirit"] = { "spirit" },
    ["all attributes"] = { "strength", "agility", "stamina", "intellect", "spirit" },
    ["all stats"] = { "strength", "agility", "stamina", "intellect", "spirit" },
    ["armor"] = { "armor" },
    ["reinforced armor"] = { "armor" },
    ["defense"] = { "defense" },
    ["defense rating"] = { "defense" },
    ["block value"] = { "blockValue" },
    ["shield block value"] = { "blockValue" },
    ["attack power"] = { "attackPower" },
    ["melee and ranged attack power"] = { "attackPower" },
    ["the block value of your shield"] = { "blockValue" },
    ["melee attack power"] = { "attackPower" },
    ["ranged attack power"] = { "rangedAttackPower" },
    ["spell power"] = { "spellPower" },
    ["spell damage"] = { "spellDamage" },
    ["damage spells"] = { "spellDamage" },
    ["damage done"] = { "spellDamage" },
    ["spell damage and healing"] = { "spellPower" },
    ["healing and spell damage"] = { "spellPower" },
    ["damage and healing spells"] = { "spellPower" },
    ["damage and healing done"] = { "spellPower" },
    ["damage and healing"] = { "spellPower" },
    ["healing"] = { "healing" },
    ["healing done"] = { "healing" },
    ["healing spells"] = { "healing" },
    ["healing power"] = { "healing" },
    ["mana regen"] = { "mana" },
    ["mana regeneration"] = { "mana" },
    ["fire resistance"] = { "fireResistance" },
    ["nature resistance"] = { "natureResistance" },
    ["frost resistance"] = { "frostResistance" },
    ["shadow resistance"] = { "shadowResistance" },
    ["arcane resistance"] = { "arcaneResistance" },
}
flat["spell piercing"], flat["spell penetration"] = { "spellPiercing" }, { "spellPiercing" }
flat["physical damage"] = { "physicalDamage" }
local resistances =
    { "fireResistance", "natureResistance", "frostResistance", "shadowResistance", "arcaneResistance" }
for _, school in ipairs({ "holy", "fire", "nature", "frost", "shadow", "arcane" }) do
    local stat = { school .. "Damage" }
    flat[school .. " damage"], flat[school .. " spell damage"], flat[school .. " damage done"] =
        stat, stat, stat
end
flat["all resistances"], flat["resist all"], flat["resistances"] = resistances, resistances, resistances

-- Percent bonuses: the canonical stat and the rating whose conversion it uses.
local percents = {
    ["dodge"] = { "dodge", "dodge" },
    ["chance to dodge"] = { "dodge", "dodge" },
    ["chance to dodge an attack"] = { "dodge", "dodge" },
    ["parry"] = { "parry", "parry" },
    ["chance to parry an attack"] = { "parry", "parry" },
    ["chance to parry attacks"] = { "parry", "parry" },
    ["chance to parry"] = { "parry", "parry" },
    ["block"] = { "blockRating", "blockRating" },
    ["chance to block"] = { "blockRating", "blockRating" },
    ["chance to block attacks with a shield"] = { "blockRating", "blockRating" },
    ["hit"] = { "hit", "hit" },
    ["chance to hit"] = { "hit", "hit" },
    ["critical"] = { "crit", "crit" },
    ["critical strike"] = { "crit", "crit" },
    ["critical strike chance"] = { "crit", "crit" },
    ["chance to get a critical strike"] = { "crit", "crit" },
    ["chance to hit with spells"] = { "spellHit", "hit" },
    ["spell hit chance"] = { "spellHit", "hit" },
    ["the critical hit chance of spells"] = { "spellCrit", "crit" },
    ["block chance"] = { "blockRating", "blockRating" },
    ["spell hit"] = { "spellHit", "hit" },
    ["chance to get a critical strike with spells"] = { "spellCrit", "crit" },
    ["spell critical strike"] = { "spellCrit", "crit" },
    ["chance to hit with ranged weapons"] = { "rangedHit", "hit" },
    ["chance to get a critical strike with ranged weapons"] = { "rangedCrit", "crit" },
    ["haste"] = { "haste", "haste" },
    ["attack speed"] = { "attackSpeed", "haste" },
    ["melee attack speed"] = { "attackSpeed", "haste" },
}

local function amount(text)
    local value = numberOf(text)
    return value and value > 0 and value < 100000 and value or nil
end

local units = { sec = 1, second = 1, seconds = 1, s = 1, min = 60, minute = 60, minutes = 60, m = 60 }
units.hour, units.hours, units.hr, units.hrs, units.secs, units.mins = 3600, 3600, 3600, 3600, 1, 60

-- "2 min", "1 min 30 sec", "45s": seconds, or nil.
local function seconds(text)
    local total
    for value, unit in text:gmatch(number .. "%s*(%a+)") do
        local each = units[unit]
        local count = amount(value)
        if not each or not count then
            return nil
        end
        total = (total or 0) + count * each
    end
    return total
end

local function add(values, stat, value)
    values[stat] = (values[stat] or 0) + value
end

-- `share` is the part of the time the bonuses are up, when it is not all of it.
local function addAll(values, bonus, share)
    for stat, value in pairs(bonus) do
        add(values, stat, value * (share or 1))
    end
end

local function named(name, value, percent, values)
    name = addon.trim(name)
    if percent then
        local rule = percents[name]
        if rule then
            add(values, rule[1], rating(rule[2], value))
            return true
        end
        return false
    end
    for _, stat in ipairs(flat[name] or {}) do
        add(values, stat, value)
    end
    return flat[name] ~= nil
end

-- One bonus: "agility by 33", "+15 agility", "agility +15", "40 strength".
local function atom(text, values)
    text = addon.trim(text)
    text = text:gsub(" for all magical spells and effects$", "")
        :gsub(" done by magical spells and effects", " done")
        :gsub(" done by all magical spells and effects", " done")
        :gsub(" by up to ", " by ")
        :gsub("^your ", "")
        :gsub("^additional ", "")
        :gsub(", doubled against .+$", "")
    local value = text:match(patterns["^# mana per 5 sec$"])
        or text:match(patterns["^mana regen # per 5 sec$"])
        or text:match(patterns["^# mana every 5 sec$"])
    if value then
        local count = amount(value)
        if count then
            add(values, "mana", count)
        end
        return count ~= nil
    end
    local name, percent
    name, value, percent = text:match(patterns["^(.-) by #(%%?)$"])
    if not name then
        name, value, percent = text:match(patterns["^(.-) ?%+#(%%?)$"])
    end
    if not name or name == "" then
        value, percent, name = text:match(patterns["^%+?#(%%?) (.+)$"])
    end
    local count = value and amount(value)
    return count ~= nil and named(name, count, percent == "%", values)
end

-- A list of bonuses: the whole text, or both sides of an "and", "," or "/".
local function bonuses(text, values)
    local whole = {}
    if atom(text, whole) then
        addAll(values, whole)
        return true
    end
    for _, separator in ipairs({ "/", ", and ", ", ", " and " }) do
        local from = 1
        while true do
            local first, last = text:find(separator, from, true)
            if not first then
                break
            end
            local parts = {}
            if atom(text:sub(1, first - 1), parts) and bonuses(text:sub(last + 1), parts) then
                addAll(values, parts)
                return true
            end
            from = last + 1
        end
    end
    return false
end

local function buff(text, values)
    local body = text:gsub("^increases? ", "")
        :gsub("^improves? ", "")
        :gsub("^grants? ", "")
        :gsub("^gain ", "")
        :gsub("^restores? ", "")
    return bonuses(body, values)
end

-- Sentences that change a bonus only in some places, hours or against some
-- creatures: the part that always works is already counted.
local situational = {
    "^this .- is doubled ",
    "^gets you quite drunk",
    "^they are prone to explode",
    "^warning: ",
    "^demons and beasts are rooted ",
    "^restore %d+ times as much ",
    "^this .- is tripled ",
    "^deals %d+ times as much damage ",
    "^deals %d+ times as much ",
    "^attacks against .- as likely ",
    "^restores %d+ times as much ",
    "^mechanical targets take ",
    "^in .- areas?, ",
    "^in an? stronghold or city, ",
    "^if there is ",
    "^increases damage done to ",
    "^allows the acquisition of ",
    "^does not stack ",
    "^this effect does not stack ",
    " areas$",
    " when fighting ",
    " against undead$",
    "^lasts ",
    "^canines and ",
    "^trolls ",
    "^deals %d+%% increased damage to targets ",
    "^all damage done is then transferred ",
    "^will affect up to ",
    "^can be used ",
    "^can only be used ",
    "^must ",
    "^only works in ",
    "^usable at ",
    "^each jump reduces ",
    "^this spell damage increase is doubled ",
    "^inflicts %d+ times as much damage ",
    "^the damage increase is ",
    "^damage range and school change ",
    "^damage is doubled in ",
    "^damage is tripled against ",
    "^when you have not moved for ",
    "^this effect cannot occur more than once every ",
    "^%a+ are stunned for ",
    "^orcs and ogres are stunned for ",
}

-- Effects no role of the score weighs, as resistances: control, movement,
-- threat, stealth, professions and the like.
local utility = {
    "movement speed",
    "run speed",
    "running and swimming",
    "swim speed",
    "mount speed",
    "threat",
    "stealth",
    "pick ?pocket",
    "lockpicking",
    "difficult lock",
    "fishing",
    "mining",
    "herbalism",
    "skinning",
    "cooking speed",
    "crafting time",
    "disenchant",
    "underwater breath",
    "water breathing",
    "falling",
    "fall speed",
    "^immune to disarm",
    "^unable to be tracked",
    "^reduces the hit chance of .- effects against you",
    "^reduces the duration of ",
    "^stuns? ",
    "^stacks up to ",
    "^knocks? target silly",
    "^silences? ",
    "^disarms? ",
    "^dispels? ",
    "^slows? ",
    "^removes? 1 ",
    "^escape all immobilizing",
    "^allows you to look",
    "^increase the duration of fear",
    "^reduces the range enemies detect you",
    "^you enter stealth",
    "^charm a targeted ",
    "^skin a humanoid",
    "^dig up a grave",
    "^sift through ",
    "^chop nearby ",
    "^releases the spirit from ",
    "^weakens the servants of ",
    "^combines .- to ",
    "^allows wielder to see ",
    "^ignore all damage taken from .- lava",
    "^increases? experience gained",
    "^charge an enemy, knocking it silly",
    "^any damage caused will revive ",
    "^also knocks you down",
    "^harness the power of lightning to strike the target, stunning",
    "^stuns target and yourself",
    "^deceive enemies ",
    "^energize the lodestone ",
    "^raise the severed head ",
    "^negates the next knockback ",
    "^reduces the cast time of spells and effects that revive",
    "increasing the casting time of all spells",
    "^dying ",
    " damage of your next fall",
    "^increases melee attack range ",
    "chance to remove 1 ",
    -- Drinks, for who sits out of combat.
    "^restores [%d%.,]+ mana over %d+ sec$",
    -- One school of magic, as the resistances.
    "^spell damage received is reduced ",
    "^%a+ damage taken increased by ",
    "^absorbs [%d%.,]+ %a+ damage for ",
    -- A creature type.
    "^spells and attacks against ",
    "^restores [%d%.,]+ %a+ when you kill a ",
    -- One blow in a whole fight.
    "^after entering combat, reduce the next instance ",
}

-- A useful bonus beside a utility: the line is not worth nothing.
local mixed = { "weapon damage", " increases strength " }

local function matches(list, text)
    for _, pattern in ipairs(list) do
        if text:find(pattern) then
            return true
        end
    end
    return false
end

local function worthless(text)
    return matches(utility, text) and not matches(mixed, text)
end

-- The damage one proc deals, or nil when the sentence states none.
local function damage(text)
    if
        text:find("absorb", 1, true)
        or text:find("damage taken", 1, true)
        or text:find("weapon damage", 1, true)
    then
        return nil
    end
    local total
    -- "10 nature damage every 1 sec ... for 7 sec" ticks; "18 damage over 6 sec" is a sum.
    local rest = text:gsub(patterns["# ?%a* damage every # sec(.*)"], function(each, step, tail)
        local lasts = tail:match(patterns["for # sec"]) or tail:match(patterns["lasts for # sec"])
        local hit, every, duration = amount(each), amount(step), lasts and amount(lasts)
        if hit and every and duration then
            total = (total or 0) + hit * duration / every
        end
        return ""
    end)
    -- "10 health and mana every 1 sec for 10 sec", taken from the target.
    rest = rest:gsub(patterns["# health ?[%a ]- every # sec[^%d]- for # sec"], function(each, step, lasts)
        local hit, every, duration = amount(each), amount(step), amount(lasts)
        if hit and every and duration then
            total = (total or 0) + hit * duration / every
        end
        return ""
    end)
    rest = rest:gsub(" or %a+ damage", " damage")
    for value in rest:gmatch(patterns["# ?%a* damage"]) do
        total = (total or 0) + (amount(value) or 0)
    end
    for value in rest:gmatch(patterns["steal[sing]* # life"]) do
        total = (total or 0) + (amount(value) or 0)
    end
    -- "42 fire and 14 frost damage": the first amount has no "damage" of its own.
    local first = rest:match(patterns["# %a+ and # %a+ damage"])
    if first and not rest:find(" by " .. first, 1, true) then
        total = (total or 0) + (amount(first) or 0)
    end
    return total and total > 0 and total or nil
end

-- What may set off an effect of an "Equip:" line, and what it is worth to:
-- the spells or the blows of the wearer, or the blows the wearer takes.
local triggers = {
    { "^chance on harmful spell ?cast to (.+)$", "spell" },
    { "^chance on landing a damaging spell to (.+)$", "spell" },
    { "^harmful spell casts have a chance to (.+)$", "spell" },
    { "^chance on hit to (.+)$", "hit" },
    { "^attacks have a chance to (.+)$", "hit" },
    { "^melee and ranged attacks have a chance to (.+)$", "hit" },
    { patterns["^when struck in combat has a #%% chance of (.+)$"], "struck", true },
    { patterns["^when struck in melee combat, has a #%% chance of (.+)$"], "struck", true },
    { "^when damaged, has a chance to (.+)$", "struck" },
}

local function manaIn(text)
    local value = text:match(patterns["restore # mana"])
        or text:match(patterns["drain # mana"])
        or text:match(patterns["^reduce the mana cost of your next spell cast within %d+ sec by #$"])
    return value and amount(value)
end

-- The average of what a trigger sets off once every `every` seconds.
local function triggered(text, kind, every, facts, values)
    -- One of two effects, or a shield that answers the next blows.
    if text:find(" or wane", 1, true) or text:find("to attackers when hit", 1, true) then
        return false
    end
    local extra = text:match("^grant (%d) extra attacks on your next swing$")
    if extra then
        if kind == "hit" and facts.weapon and facts.speed and facts.dps then
            add(values, "weaponDps", tonumber(extra) * facts.speed * facts.dps / every)
            return true
        end
        return false
    end
    local body, lasts = text:match(patterns["^(.-) for # sec$"])
    local parts, duration = {}, lasts and amount(lasts)
    if duration and buff(body:gsub("^grant you ", ""), parts) then
        addAll(values, parts, math.min(1, duration / every))
        return true
    end
    local mana, hit = kind ~= "struck" and manaIn(text), damage(text)
    if hit and kind == "spell" then
        add(values, "spellDamage", hit * Effects.castTime / every)
    elseif hit and kind == "struck" then
        add(values, "reflected", hit * Effects.attackPowerPerDps / every)
    elseif hit and facts.weapon then
        add(values, "weaponDps", hit / every)
    elseif hit then
        add(values, "attackPower", hit * Effects.attackPowerPerDps / every)
    end
    if mana then
        add(values, "fightMana", mana * 5 / every)
    end
    return (hit or mana) ~= nil and (hit or mana) ~= false
end

-- Damage added to every spell, blow or block, without a chance.
local function constant(text, facts, values)
    local cast = text:match(patterns["^harmful spell casts sear the target for # %a+ damage$"])
    local both = text:match(patterns["^spells and attacks deal # %a+ damage$"])
    local melee = text:match(patterns["^adds # %a+ damage to your melee attacks$"])
        or text:match(patterns["^melee weapon attacks deal # %a+ damage to both you and your target$"])
    local block = text:match(patterns["^deals # ?%a* damage every time you block$"])
        or text:match(patterns["^deals # ?%a* damage whenever you block$"])
    local struck = text:match("^when struck in combat,? y?o?u? ?inflicts? (.+) to the attacker$")
    local first, step, stacks = text:match(
        patterns["^melee attacks with this weapon torture the target, dealing # %a+ damage and increasing your damage dealt to that target with this effect by #, stacking up to (%d+) times$"]
    )
    local swing = facts.weapon and facts.speed or Effects.swing
    local value = amount(cast or both or melee or block or first or "") or struck and damage(struck)
    if not value then
        return false
    end
    if cast or both then
        add(values, "spellDamage", value)
    end
    if both then
        add(values, "attackPower", value * Effects.attackPowerPerDps / swing)
    elseif first then
        -- Half of the stacks, the average while they grow.
        local grown = value + (amount(step) or 0) * tonumber(stacks) / 2
        add(values, "weaponDps", grown / swing)
    elseif melee then
        add(values, "meleePower", value * Effects.attackPowerPerDps / swing)
    elseif block then
        add(values, "reflected", value * Effects.attackPowerPerDps / Effects.blockEvery)
    elseif struck then
        add(values, "reflected", value * Effects.attackPowerPerDps / Effects.blowEvery)
    end
    return true
end

local function reaction(text, facts, values)
    text = text:gsub("^your ", "")
    for _, rule in ipairs(triggers) do
        local first, second = text:match(rule[1])
        if first then
            local chance = rule[3] and amount(first)
            local every = chance and Effects.blowEvery * 100 / chance or facts.every
            return triggered(rule[3] and second or first, rule[2], every, facts, values)
        end
    end
    return constant(text, facts, values)
end

-- Damage of a "Use:" line on the wearer's own target, and nothing else.
local function strike(text)
    for _, word in ipairs({ "summon", "strikes you", "protect", "charge", "reduc", "into mana" }) do
        if text:find(word, 1, true) then
            return nil
        end
    end
    return damage(text)
end

local function cooldownIn(text)
    local inside = text:match("%(([^()]-) cooldown%)")
    if not inside then
        return nil, text
    end
    local rest = text:gsub("%s*%([^()]- cooldown%)", "")
    -- "(proc chance: 10%, 45s cooldown)" is not a plain cooldown.
    return seconds(inside), rest
end

-- Mana given back each time, at once or over some seconds.
local function manaRestored(text)
    local whole = text:match(patterns["^restores # mana$"])
        or text:match(patterns["^instantly restores # mana$"])
    if whole then
        return amount(whole)
    end
    local each, step, lasts = text:match(patterns["^restores # mana every # sec for # sec$"])
    if each and amount(each) and amount(step) and amount(lasts) then
        return amount(each) * amount(lasts) / amount(step)
    end
end

-- What a proc of a weapon adds to its blows.
local function weaponProc(text, every, facts, values)
    local certain = text:match(
        patterns["^all attacks are guaranteed to land and will be critical strikes for the next # sec$"]
    )
    if certain and amount(certain) then
        add(values, "crit", rating("crit", 100 * amount(certain) / every))
        return true
    end
    local plus, gap, lasts =
        text:match(patterns["^attack all nearby enemies, dealing weapon damage plus # every # sec for # sec"])
    if plus and facts.speed and facts.dps and amount(gap) and amount(lasts) then
        local blow = facts.speed * facts.dps + (amount(plus) or 0)
        add(values, "weaponDps", blow * amount(lasts) / amount(gap) / every)
        return true
    end
    local hit = damage(text)
    if hit then
        add(values, "weaponDps", hit / every)
        return true
    end
    if text:find("^grants an extra attack on your next swing") and facts.speed and facts.dps then
        add(values, "weaponDps", facts.speed * facts.dps / every)
        return true
    end
    return false
end

-- An effect that returns every so often: a "Use:" after its cooldown, a "Chance
-- on hit:" at the rate of its procs. True when a rule describes it.
local function repeated(text, body, duration, facts, values)
    local every = facts.cooldown
    if facts.trigger == "onProc" then
        every = facts.period
    end
    if not every then
        return false
    end
    local mana = manaRestored(text)
    if mana then
        add(values, "mana", mana * 5 / every)
        return true
    end
    local parts = {}
    if duration and buff(body, parts) then
        addAll(values, parts, math.min(1, duration / every))
        return true
    end
    local cheaper, span = text:match(patterns["^reduces the mana cost of all spells by # for # sec$"])
    if cheaper and amount(cheaper) and amount(span) then
        add(values, "mana", amount(cheaper) * amount(span) / Effects.castTime * 5 / every)
        return true
    end
    if facts.trigger == "onUse" then
        local burst = strike(text)
        if burst then
            add(values, "strike", burst * Effects.attackPowerPerDps / every)
        end
        return burst ~= nil
    end
    return facts.weapon and weaponProc(text, every, facts, values)
end

-- An "Equip:" line: a bonus always there, or what a chance or a condition of the
-- line gives on average. True when a rule describes it.
local function permanent(text, duration, facts, values)
    local own = text:match(patterns["^melee attacks with this weapon deal # %a+ damage$"])
        or text:match(patterns["^%+?# weapon damage$"])
        or text:match(patterns["^weapon damage %+#$"])
    if own then
        local value = facts.weapon and facts.speed and amount(own)
        if value then
            add(values, "weaponDps", value / facts.speed)
        end
        return value ~= nil and value ~= false
    end
    local extra = text:match(patterns["^#%% chance on melee hit to gain 1 extra attack$"])
    if extra and amount(extra) then
        add(values, "attackSpeed", rating("haste", amount(extra)))
        return true
    end
    if reaction(text, facts, values) then
        facts.average = true
        return true
    end
    local low, limit = text:match(
        patterns["^improves your chance to get a critical strike or heal by #%% against targets below #%% health$"]
    )
    if low and amount(low) and amount(limit) then
        add(values, "crit", rating("crit", amount(low) * amount(limit) / 100))
        facts.average = true
        return true
    end
    local parts = {}
    if not duration and buff(text, parts) then
        addAll(values, parts)
        return true
    end
    return false
end

-- Adds to `values` what one sentence is worth; false when no rule describes it.
local function sentence(text, facts, values)
    if matches(situational, text) then
        return true
    end
    if facts.trigger == "onProc" then
        text = text:gsub("^knocks target silly for %d+ sec and ", "")
    end
    local body, lasts, unit = text:match(patterns["^(.-) for # (%a+)$"])
    local duration = lasts and units[unit] and amount(lasts) and amount(lasts) * units[unit]
    local known
    if facts.trigger == "onUse" or facts.trigger == "onProc" then
        known = repeated(text, body, duration, facts, values)
    else
        known = permanent(text, duration, facts, values)
    end
    return known or worthless(text)
end

local prefixes = { "^use: *", "^equip: *", "^chance on hit: *" }

--- Reads one line. `facts` holds trigger ("onUse", "onProc" or "onEquip"),
--- cooldown (seconds, when the client knows it), id, level (what it requires) and
--- itemLevel of the item, and
--- for a weapon weapon = true, speed and dps. Returns "counted" with the values,
--- "neutral" when the line changes nothing the score weighs, or "unknown"
--- with the values of the part it could read. The third result is true when an
--- "Equip:" line holds averages, which no stat of the item can already hold.
function Effects.read(line, facts)
    if type(line) ~= "string" or line == "" then
        return "unknown", {}
    end
    local text = line
        :gsub("|c%x%x%x%x%x%x%x%x", "")
        :gsub("|r", "")
        -- The client may join a number and its unit with a no-break space.
        :gsub("\194\160", " ")
        :gsub("%s+", " ")
        :lower()
    text = addon.trim(text)
    for _, prefix in ipairs(prefixes) do
        text = text:gsub(prefix, "")
    end
    -- "270 to 450" is worth its middle. The point after it ends the sentence.
    text = text:gsub("(%d[%d,]*%.?%d*) to (%d[%d,]*%.?%d*)", function(low, high)
        local point = high:match("%.$") or ""
        low, high = numberOf(low), numberOf(high)
        return low and high and ("%g"):format((low + high) / 2) .. point
    end)
    local cooldown
    cooldown, text = cooldownIn(text)
    -- "... every 1 sec. Lasts for 10 sec." is one sentence for `damage`.
    text = text:gsub("%. lasts for (%d+ sec)", " lasts for %1")
        :gsub("%. effect lasts for (%d+ sec)", " for %1")
    local rates, id = addon.ItemEffectRates, facts.id
    local often = rates.perMinute[id]
    local pause = rates.pauses[id] or 0
    facts = {
        id = id,
        level = facts.level,
        itemLevel = facts.itemLevel,
        trigger = facts.trigger,
        cooldown = cooldown or rates.cooldowns[id] or facts.cooldown or Effects.useCooldown,
        weapon = facts.weapon,
        speed = facts.speed,
        dps = facts.dps,
        period = facts.weapon and 60 / (often or Effects.weaponProcsPerMinute) + pause or nil,
        every = 60 / (often or Effects.procsPerMinute) + pause,
    }
    local values, understood, any = {}, true, false
    local estimate = addon.ItemEffectEstimates.read(text, facts)
    if estimate then
        for stat, value in pairs(estimate) do
            values[stat] = value
        end
        any, facts.average, text = true, true, ""
    end
    for part in (text .. " "):gsub("%.%s+", "\n"):gmatch("[^\n]+") do
        part = addon.trim(part)
        if part ~= "" then
            any = true
            understood = sentence(part, facts, values) and understood
        end
    end
    if facts.average and not often and not rates.summons[id] then
        addon.ItemEffectEstimates.limit(values, facts)
    end
    for stat, value in pairs(values) do
        values[stat] = math.floor(value * 100 + 0.5) / 100
        if values[stat] == 0 then
            values[stat] = nil
        end
    end
    if not any or not understood then
        return "unknown", values, facts.average
    end
    return next(values) and "counted" or "neutral", values, facts.average
end
