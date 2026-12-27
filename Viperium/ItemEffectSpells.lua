local _, addon = ...
-- Bonuses to one spell of a class: "Reduces the mana cost of your Holy Light
-- ability by 5%", "Increases the critical strike chance of your Lightning Bolt
-- by 1%". The spell facts are those of the highest rank at level 60; how often
-- a spell is cast in a fight is an assumption of ours. Pure: ItemEffectEstimates
-- asks here for the lines its own rules do not describe.
--
-- Sources and reasons: docs/research/gear/scoring/item-effects.md.
local Spells = {}
addon.ItemEffectSpells = Spells

-- The facts are in ViperiumDB/ItemEffectSpellsData.lua.
local Data = addon.ItemEffectSpellsData
local spells = Data.spells
local idle = Data.idle

local number = "([%d][%d%.,]*)"

local function n(text)
    return tonumber((text:gsub(",", ""):gsub("%.$", "")))
end

-- One stat and its value.
local function each(perSecond, kind)
    local effects = addon.ItemEffects
    if kind == "spell" then
        return { "spellDamage", perSecond * effects.castTime }
    elseif kind == "heal" then
        return { "healing", perSecond * effects.castTime }
    elseif kind == "ranged" then
        return { "rangedAttackPower", perSecond * effects.attackPowerPerDps }
    end
    return { "meleePower", perSecond * effects.attackPowerPerDps }
end

-- More damage or healing in every cast.
local function more(spell, amount)
    return each(amount / spell.every, spell.kind)
end

local function cheaper(spell, mana)
    return { spell.kind == "heal" and "healerMana" or "fightMana", mana * 5 / spell.every }
end

-- { pattern of the line, function(spell, amount, percent) }: the pattern
-- captures the spells, the amount and, where it can be there, the "%".
local rules = {
    {
        "^reduces the mana cost of (.+) by " .. number .. "(%%?)",
        function(spell, amount, percent)
            return spell.cost and cheaper(spell, percent and spell.cost * amount / 100 or amount)
        end,
    },
    {
        "^decreases the mana cost of (.+) by " .. number .. "(%%?)",
        function(spell, amount, percent)
            return spell.cost and cheaper(spell, percent and spell.cost * amount / 100 or amount)
        end,
    },
    {
        "^increases the critical [hs]%a+ chance of (.+) by " .. number .. "(%%)$",
        function(spell, amount)
            -- A critical heal or spell gives half as much again, a blow twice.
            local extra = (spell.kind == "melee" or spell.kind == "ranged") and 1 or 0.5
            return spell.amount and more(spell, spell.amount * extra * amount / 100)
        end,
    },
    {
        "^increases the damage of (.+) by " .. number .. "(%%?)$",
        function(spell, amount, percent)
            return spell.amount and more(spell, percent and spell.amount * amount / 100 or amount)
        end,
    },
    {
        "^increases the damage %a+ by (.+) by " .. number .. "(%%?)$",
        function(spell, amount, percent)
            return spell.amount and more(spell, percent and spell.amount * amount / 100 or amount)
        end,
    },
    {
        "^increases the damage of (.+) by up to " .. number .. "()$",
        function(spell, amount)
            return spell.gain and more(spell, spell.gain * amount)
        end,
    },
    {
        "^increases d%a+ done by (.+) by up to " .. number .. "()$",
        function(spell, amount)
            return spell.gain and more(spell, spell.gain * amount)
        end,
    },
    {
        "^increases healing done by (.+) by up to " .. number .. "()$",
        function(spell, amount)
            return spell.gain and more(spell, spell.gain * amount)
        end,
    },
    {
        "^reduces the cooldown of (.+) by " .. number .. "() sec$",
        function(spell, amount)
            local rate = 1 / math.max(1, spell.every - amount) - 1 / spell.every
            return spell.amount and each(spell.amount * rate, spell.kind)
        end,
    },
    {
        "^increases the duration of (.+) by " .. number .. "() sec$",
        function(spell, amount)
            return spell.ticks and more(spell, spell.amount * amount / spell.ticks)
        end,
    },
    {
        "^reduces the casting time of (.+) by " .. number .. "() sec$",
        function(spell, amount)
            -- The time saved goes to more of the same spell.
            return spell.amount and more(spell, spell.amount * amount / spell.every)
        end,
    },
}

-- "your lightning bolt spell", "wrath and starfire": the names alone.
local function names(text)
    local list = {}
    text = text:gsub(" totems?$", ""):gsub(" and ", ","):gsub(", ?or ", ",")
    for name in text:gmatch("[^,]+") do
        name = addon
            .trim(name)
            :gsub("^your ", "")
            :gsub(" spells?$", "")
            :gsub(" abilit%a+$", "")
            :gsub(" talents?$", "")
        list[#list + 1] = name
    end
    return list
end

function Spells.isIdle(name)
    for _, spell in ipairs(idle) do
        if name == spell then
            return true
        end
    end
    return false
end

--- The value of a line, in lower case and without prefix and final stop: a
--- table of stats, empty for a spell that changes nothing, or nil when the
--- line names a spell unknown here.
function Spells.read(text)
    if not text:find("^[idr]%a+ ") then
        return nil
    end
    for _, rule in ipairs(rules) do
        local found, amount, mark = text:match(rule[1])
        if found then
            local values = {}
            for _, name in ipairs(names(found)) do
                local spell = spells[name]
                if spell then
                    local worth = rule[2](spell, n(amount), mark == "%")
                    if not worth then
                        return nil
                    end
                    values[worth[1]] = (values[worth[1]] or 0) + worth[2]
                elseif not Spells.isIdle(name) then
                    return nil
                end
            end
            return values
        end
    end
end
