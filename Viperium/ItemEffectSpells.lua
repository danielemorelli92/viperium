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

-- `every`: seconds between two casts. `amount`: damage or healing of a cast,
-- with 200 spell power or the weapon of a level-60 character in it. `gain`:
-- what one point of spell power adds. `cost`: mana. `ticks`: seconds the damage
-- lasts. `kind`: who the spell serves.
local spells = {
    ["lightning bolt"] = { kind = "spell", every = 3, amount = 500, gain = 0.71, cost = 220 },
    ["chain lightning"] = { kind = "spell", every = 12, amount = 650, gain = 0.71, cost = 495 },
    ["flame shock"] = { kind = "spell", every = 12, amount = 730, gain = 0.61, cost = 410, ticks = 12 },
    ["healing wave"] = { kind = "heal", every = 6, amount = 1790, gain = 0.86, cost = 620 },
    ["lesser healing wave"] = { kind = "heal", every = 4, amount = 910, gain = 0.43, cost = 380 },
    ["stormstrike"] = { kind = "melee", every = 8, amount = 300 },
    ["healing stream"] = { kind = "heal", every = 120, cost = 80 },
    ["mana spring"] = { kind = "heal", every = 120, cost = 100 },
    ["healing touch"] = { kind = "heal", every = 7, amount = 2530, gain = 1, cost = 840 },
    ["rejuvenation"] = { kind = "heal", every = 6, amount = 940, gain = 0.8, cost = 360, ticks = 12 },
    ["swiftmend"] = { kind = "heal", every = 15, amount = 900 },
    ["moonfire"] = { kind = "spell", every = 12, amount = 740, gain = 0.73, cost = 375, ticks = 12 },
    ["wrath"] = { kind = "spell", every = 4, amount = 330, gain = 0.57, cost = 120 },
    ["starfire"] = { kind = "spell", every = 7, amount = 730, gain = 1, cost = 340 },
    ["insect swarm"] = { kind = "spell", every = 12, amount = 375, gain = 0.95, cost = 160, ticks = 12 },
    ["rip"] = { kind = "melee", every = 28, amount = 900, ticks = 12 },
    ["holy light"] = { kind = "heal", every = 6, amount = 1720, gain = 0.71, cost = 660 },
    ["flash of light"] = { kind = "heal", every = 2.5, amount = 390, gain = 0.43, cost = 140 },
    ["holy shock"] = { kind = "heal", every = 10, amount = 600, gain = 0.43, cost = 325 },
    ["judgement"] = { kind = "melee", every = 10, amount = 250 },
    ["swift judgement"] = { kind = "melee", every = 60, amount = 250 },
    ["seal"] = { kind = "melee", every = 30, cost = 210 },
    ["arcane shot"] = { kind = "ranged", every = 6, amount = 300, cost = 190 },
    ["multi-shot"] = { kind = "ranged", every = 6, amount = 500, cost = 240 },
    ["aimed shot"] = { kind = "ranged", every = 6, amount = 900, cost = 310 },
    ["frostbolt"] = { kind = "spell", every = 3, amount = 640, gain = 0.81, cost = 290 },
    ["mind blast"] = { kind = "spell", every = 8, amount = 600, gain = 0.43, cost = 350 },
    ["greater heal"] = { kind = "heal", every = 6, amount = 2130, gain = 0.86, cost = 710 },
    ["flash heal"] = { kind = "heal", every = 4, amount = 910, gain = 0.43, cost = 380 },
    ["power word: shield"] = { kind = "heal", every = 15, amount = 950, cost = 500 },
    ["shapeshifting"] = { kind = "melee", every = 30, cost = 680 },
}
-- Spells that change nothing in a fight against a boss: control, movement and
-- escapes, with every bonus an item gives them.
local idle = {
    "hamstring",
    "sprint",
    "ghost wolf",
    "fade",
    "counterspell",
    "kick",
    "feign death",
    "hammer of justice",
    "repentance",
    "cleanse",
    "grounding totem",
    "entangling roots",
    "blink",
    "vanish",
    "intercept",
    "psychic scream",
    "polymorph",
}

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
