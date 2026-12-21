local _, addon = ...
local Druid = { classID = 11 }
addon.DruidUpgrade = Druid

-- Definition spell IDs in the Forever Feral Combat tree.
local feralTalents = {
    [16929] = true, -- Thick Hide
    [16934] = true, -- Ferocity
    [16940] = true, -- Brutal Impact
    [16942] = true, -- Sharpened Claws
    [16947] = true, -- Feral Instinct
    [16958] = true, -- Blood Frenzy
    [16966] = true, -- Shredding Attacks
    [16972] = true, -- Predatory Strikes
    [16998] = true, -- Savage Fury
    [17002] = true, -- Feral Swiftness
    [17007] = true, -- Leader of the Pack
    [17056] = true, -- Furor
    [407995] = true, -- Primal Bite
    [417051] = true, -- Natural Reaction
    [1223242] = true, -- Natural Instinct
    [1223246] = true, -- Rend and Tear
    [1238122] = true, -- Feral Charge
    [1322605] = true, -- Shifting Power
    [1328613] = true, -- Predatory Discipline
    [1328617] = true, -- Lacerate
}

-- Relative scoring preferences. Ratings use separate weights when converted
-- to percentage points by the current character's client.
-- Bear: mean of the two WoWSims-derived Forever Bear sets (Wowhead Forever
-- Pawn string, 2026-12-06, and method.gg EP, 2026-12-11), scaled by 1.44 so
-- that Stamina stays 1.35. Percentages are per 1%; the per-rating fallbacks
-- use the level-60 conversion (12 dodge, 10 hit, 14 crit, 10 haste or
-- expertise rating per 1%). Weapon DPS counts fully in forms on Forever.
local scales = {
    feralBear = {
        stats = {
            strength = 0.7,
            agility = 0.72,
            stamina = 1.35,
            armor = 0.28,
            attackPower = 0.32,
            feralAttackPower = 0.32,
            defense = 1.77,
            dodge = 0.18,
            hit = 0.99,
            expertise = 2.74,
            crit = 0.53,
            haste = 0.58,
            weaponDps = 4.51,
        },
        percentages = { dodge = 2.2, hit = 9.9, expertise = 27.4, crit = 7.4, haste = 5.8 },
    },
    feralCat = {
        stats = {
            strength = 0.85,
            agility = 1.1,
            stamina = 0.45,
            armor = 0.06,
            attackPower = 0.45,
            feralAttackPower = 0.45,
            dodge = 0.25,
            hit = 0.55,
            crit = 0.62,
            haste = 0.45,
            weaponDps = 0.85,
        },
        percentages = { dodge = 3, hit = 5.5, crit = 6.2, haste = 4.5 },
    },
}

local function feralBuild(talents)
    local feral, other = 0, 0
    for _, talent in ipairs(talents) do
        if feralTalents[talent.spellID] then
            feral = feral + talent.rank
        else
            other = other + talent.rank
        end
    end
    return feral >= 3 and feral > other
end

function Druid.scale(role, talents, mode)
    if mode == "TANK" or (not mode and role == "TANK") then
        return "feralBear", "TANK"
    end
    if mode == "physical" then
        return "feralCat", "DAMAGER"
    end
    if not mode and role ~= "HEALER" and feralBuild(talents) then
        return "feralCat", "DAMAGER"
    end
end

function Druid.weights(scale, talents)
    local model = scales[scale]
    local weights, percentages = {}, {}
    for key, value in pairs(model.stats) do
        weights[key] = value
    end
    for key, value in pairs(model.percentages) do
        percentages[key] = value
    end
    if scale == "feralBear" then
        for _, talent in ipairs(talents) do
            if talent.spellID == 417051 then
                -- Natural Reaction makes dodges generate rage in addition to avoidance.
                local rageWeight = 1 + 0.03 * math.min(talent.rank, 5)
                weights.dodge = weights.dodge * rageWeight
                percentages.dodge = percentages.dodge * rageWeight
                break
            end
        end
    end
    return weights, percentages
end
