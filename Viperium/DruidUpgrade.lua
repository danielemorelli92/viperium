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
local scales = {
    feralBear = {
        stats = {
            strength = 0.56,
            agility = 1.15,
            stamina = 1.35,
            armor = 0.14,
            attackPower = 0.38,
            feralAttackPower = 0.38,
            defense = 1.3,
            dodge = 0.70,
            hit = 0.40,
            crit = 0.38,
            haste = 0.23,
            weaponDps = 0.50,
        },
        percentages = { dodge = 8.5, hit = 4.2, crit = 3.8, haste = 2.3 },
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
