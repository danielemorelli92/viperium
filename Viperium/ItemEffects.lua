local _, addon = ...
-- What an enchant or a "Use:", "Equip:" or "Chance on hit:" line is worth,
-- as an average amount of the stats the score already weighs. Pure: it reads
-- the line once, when UpgradeReader reads the item, and the read is cached.
--
-- * a permanent bonus counts in full;
-- * a "Use:" bonus counts as amount x duration / cooldown;
-- * a weapon's "Chance on hit:" counts at one proc per minute, the most
--   common published rate, because the game never shows it;
-- * a bonus that needs a place, a time of day or a creature type counts only
--   for the part that always works.
--
-- Rates and their sources: docs/research/gear/scoring/item-effects.md.
-- Forever has no Italian client, so the lines read here are English; a line
-- that no rule describes stays "unknown" and is never given a number.
local Effects = {}
addon.ItemEffects = Effects

Effects.procsPerMinute = 1

-- Rating points of 1%, so a percent bonus is weighed as the ratings are.
local function rating(stat, percent)
    return percent * addon.Upgrade.level60RatingsPerPercent[stat]
end

local flat = {
    ["strength"] = { "strength" },
    ["agility"] = { "agility" },
    ["stamina"] = { "stamina" },
    ["intellect"] = { "intellect" },
    ["spirit"] = { "spirit" },
    ["all stats"] = { "strength", "agility", "stamina", "intellect", "spirit" },
    ["armor"] = { "armor" },
    ["reinforced armor"] = { "armor" },
    ["defense"] = { "defense" },
    ["defense rating"] = { "defense" },
    ["block value"] = { "blockValue" },
    ["shield block value"] = { "blockValue" },
    ["attack power"] = { "attackPower" },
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
local resistances =
    { "fireResistance", "natureResistance", "frostResistance", "shadowResistance", "arcaneResistance" }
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
    ["spell hit"] = { "spellHit", "hit" },
    ["chance to get a critical strike with spells"] = { "spellCrit", "crit" },
    ["spell critical strike"] = { "spellCrit", "crit" },
    ["chance to hit with ranged weapons"] = { "rangedHit", "hit" },
    ["chance to get a critical strike with ranged weapons"] = { "rangedCrit", "crit" },
    ["haste"] = { "haste", "haste" },
    ["attack speed"] = { "attackSpeed", "haste" },
    ["melee attack speed"] = { "attackSpeed", "haste" },
}

local number = "([%d][%d%.,]*)"

local function amount(text)
    local value = tonumber((text:gsub(",", ""):gsub("%.$", "")))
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
    local value = text:match("^" .. number .. " mana per 5 sec$")
        or text:match("^mana regen " .. number .. " per 5 sec$")
        or text:match("^" .. number .. " mana every 5 sec$")
    if value then
        local count = amount(value)
        if count then
            add(values, "mana", count)
        end
        return count ~= nil
    end
    local name, percent
    name, value, percent = text:match("^(.-) by " .. number .. "(%%?)$")
    if not name then
        name, value, percent = text:match("^(.-) ?%+" .. number .. "(%%?)$")
    end
    if not name or name == "" then
        value, percent, name = text:match("^%+?" .. number .. "(%%?) (.+)$")
    end
    local count = value and amount(value)
    return count ~= nil and named(name, count, percent == "%", values)
end

-- A list of bonuses: the whole text, or both sides of an "and", "," or "/".
local function bonuses(text, values)
    local whole = {}
    if atom(text, whole) then
        for stat, value in pairs(whole) do
            add(values, stat, value)
        end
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
                for stat, value in pairs(parts) do
                    add(values, stat, value)
                end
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
    "^knocks? target silly",
    "^silences? ",
    "^disarms? ",
    "^dispels? ",
    "^slows? ",
    "^removes? 1 ",
    "^escape all immobilizing",
    "^allows you to look",
    "^increase the duration of fear",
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
    local rest = text:gsub(number .. " ?%a* damage every " .. number .. " sec(.*)", function(each, step, tail)
        local lasts = tail:match("for " .. number .. " sec") or tail:match("lasts for " .. number .. " sec")
        local hit, every, duration = amount(each), amount(step), lasts and amount(lasts)
        if hit and every and duration then
            total = (total or 0) + hit * duration / every
        end
        return ""
    end)
    for value in rest:gmatch(number .. " ?%a* damage") do
        total = (total or 0) + (amount(value) or 0)
    end
    for value in rest:gmatch("steals? " .. number .. " life") do
        total = (total or 0) + (amount(value) or 0)
    end
    -- "42 fire and 14 frost damage": the first amount has no "damage" of its own.
    local first = rest:match(number .. " %a+ and " .. number .. " %a+ damage")
    if first and not rest:find(" by " .. first, 1, true) then
        total = (total or 0) + (amount(first) or 0)
    end
    return total and total > 0 and total or nil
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

-- "Values" of one sentence, or nil when no rule describes it. `share` is the
-- part of the time a bonus with a duration is up.
local function sentence(text, facts, values)
    if matches(situational, text) then
        return true
    end
    local body, lasts, unit = text:match("^(.-) for " .. number .. " (%a+)$")
    local duration = lasts and units[unit] and amount(lasts) and amount(lasts) * units[unit]
    local timed = facts.trigger == "onUse" or facts.trigger == "onProc"
    if timed then
        local every = facts.trigger == "onUse" and facts.cooldown
            or facts.trigger == "onProc" and facts.period
        if every then
            local restored = text:match("^restores " .. number .. " mana$")
                or text:match("^instantly restores " .. number .. " mana$")
            local each, step, over = text:match(
                "^restores " .. number .. " mana every " .. number .. " sec for " .. number .. " sec$"
            )
            local mana = restored and amount(restored)
                or each
                    and amount(each)
                    and amount(step)
                    and amount(over)
                    and amount(each) * amount(over) / amount(step)
            if mana then
                add(values, "mana", mana * 5 / every)
                return true
            end
            local parts = {}
            if duration and buff(body, parts) then
                for stat, value in pairs(parts) do
                    add(values, stat, value * math.min(1, duration / every))
                end
                return true
            end
            if facts.trigger == "onProc" and facts.weapon then
                local hit = damage(text)
                if hit then
                    add(values, "weaponDps", hit / every)
                    return true
                end
                if text:find("^grants an extra attack on your next swing") and facts.speed and facts.dps then
                    add(values, "weaponDps", facts.speed * facts.dps / every)
                    return true
                end
            end
        end
        return worthless(text)
    end
    local own = text:match("^melee attacks with this weapon deal " .. number .. " %a+ damage$")
        or text:match("^%+?" .. number .. " weapon damage$")
        or text:match("^weapon damage %+" .. number .. "$")
        or text:match("^scope %(%+" .. number .. " damage%)$")
    if own then
        local value = facts.weapon and facts.speed and amount(own)
        if value then
            add(values, "weaponDps", value / facts.speed)
        end
        return value ~= nil and value ~= false
    end
    local extra = text:match("^" .. number .. "%% chance on melee hit to gain 1 extra attack$")
    if extra and amount(extra) then
        add(values, "attackSpeed", rating("haste", amount(extra)))
        return true
    end
    local parts = {}
    if not duration and buff(text, parts) then
        for stat, value in pairs(parts) do
            add(values, stat, value)
        end
        return true
    end
    return worthless(text)
end

local prefixes = { "^enchanted: *", "^use: *", "^equip: *", "^chance on hit: *" }

--- Reads one line. `facts` holds trigger ("onUse", "onProc", "onEquip", or
--- nil for an enchant), cooldown (seconds, when the client knows it), and for
--- a weapon weapon = true, speed and dps. Returns "counted" with the values,
--- "neutral" when the line changes nothing the score weighs, or "unknown"
--- with the values of the part it could read.
function Effects.read(line, facts)
    if type(line) ~= "string" or line == "" then
        return "unknown", {}
    end
    local text = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " "):lower()
    text = addon.trim(text)
    for _, prefix in ipairs(prefixes) do
        text = text:gsub(prefix, "")
    end
    local cooldown
    cooldown, text = cooldownIn(text)
    facts = {
        trigger = facts.trigger,
        cooldown = cooldown or facts.cooldown,
        weapon = facts.weapon,
        speed = facts.speed,
        dps = facts.dps,
        period = facts.weapon and 60 / Effects.procsPerMinute or nil,
    }
    local values, understood, any = {}, true, false
    for part in (text .. " "):gsub("%.%s+", "\n"):gmatch("[^\n]+") do
        part = addon.trim(part)
        if part ~= "" then
            any = true
            understood = sentence(part, facts, values) and understood
        end
    end
    for stat, value in pairs(values) do
        values[stat] = math.floor(value * 100 + 0.5) / 100
        if values[stat] == 0 then
            values[stat] = nil
        end
    end
    if not any or not understood then
        return "unknown", values
    end
    return next(values) and "counted" or "neutral", values
end

-- Weapon enchants whose tooltip shows only a name, by enchant ID: what one
-- proc gives and how often (procs per minute).
local enchants = {
    [803] = { stat = "weaponDps", perMinute = 6, amount = 40 }, -- Fiery Weapon
    [1898] = { stat = "weaponDps", perMinute = 6, amount = 30 }, -- Lifestealing
    [1900] = { stat = "strength", perMinute = 1, amount = 100, duration = 15 }, -- Crusader
}
-- Control, movement, threat, professions and creature types: nothing weighed.
local neutral = {}
for _, id in ipairs({
    37, -- Weapon Chain
    249, -- Minor Beastslayer
    464, -- Mithril Spurs
    844, -- Mining
    845, -- Herbalism
    846, -- Fishing
    853, -- Lesser Beastslayer
    854, -- Lesser Elemental Slayer
    865, -- Skinning
    906, -- Advanced Mining
    909, -- Advanced Herbalism
    910, -- Stealth
    911, -- Minor Speed
    912, -- Demonslaying
    930, -- Riding Skill
    1894, -- Icy Chill
    1899, -- Unholy Weapon
    2603, -- Eternium Line
    2613, -- Threat
    2621, -- Subtlety
}) do
    neutral[id] = true
end

--- The value of a permanent enchant from its ID and tooltip lines, for one
--- the client does not already count in the item's stats.
function Effects.enchant(id, lines, facts)
    local known = enchants[id]
    if known then
        local value = known.amount * known.perMinute * (known.duration or 1) / 60
        return "counted", { [known.stat] = value }
    end
    if neutral[id] then
        return "neutral", {}
    end
    if #lines == 0 then
        return "unknown", {}
    end
    local values, state = {}, "neutral"
    for _, line in ipairs(lines) do
        local read, found =
            Effects.read(line, { weapon = facts.weapon, speed = facts.speed, dps = facts.dps })
        for stat, value in pairs(found) do
            add(values, stat, value)
        end
        if read == "unknown" then
            state = "unknown"
        elseif read == "counted" and state == "neutral" then
            state = "counted"
        end
    end
    return state, values
end
