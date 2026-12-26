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
-- Bear: the WoWSims Forever weights of the Feral tank (2026-12-25), scaled
-- so that Stamina stays 1.35. Percentages are per 1%, converted with the
-- client's reading or the level-60 table (engine 8); the per-rating values
-- are the same weights at that table (12 dodge, 10 hit, 14 crit, 10 haste or
-- expertise rating per 1%). Weapon DPS counts fully in forms on Forever.
local scales = {
    feralBear = {
        stats = {
            strength = 0.56,
            agility = 0.53,
            stamina = 1.35,
            armor = 0.246,
            attackPower = 0.254,
            feralAttackPower = 0.254,
            defense = 2.27,
            dodge = 0.27,
            hit = 0.89,
            expertise = 2.61,
            crit = 0.42,
            haste = 0.18,
            weaponDps = 3.55,
        },
        percentages = { dodge = 3.24, hit = 8.9, expertise = 26.1, crit = 5.88, haste = 1.8 },
    },
    -- Cat: the WoWSims Forever weights of the Feral cat (2026-12-25) in the
    -- physical unit, half an attack power: Strength 2.44 AP, Agility 2.77,
    -- weapon DPS 8.86, and per rating point hit 2.35, expertise 2.25, crit
    -- 2.17 and haste 0.85. Stamina and armor add no damage: they keep the
    -- small values of timesaver.gg (0.3 and 0.02 AP).
    feralCat = {
        stats = {
            strength = 1.22,
            agility = 1.38,
            stamina = 0.15,
            intellect = 0.1,
            spirit = 0.04,
            mana = 0.15,
            armor = 0.01,
            attackPower = 0.5,
            feralAttackPower = 0.5,
            hit = 1.17,
            expertise = 1.12,
            crit = 1.08,
            haste = 0.42,
            weaponDps = 4.43,
        },
        percentages = { hit = 11.7, expertise = 11.2, crit = 15.2, haste = 4.2 },
    },
}

-- Ranks spent in the Feral Combat tree and elsewhere (also in Diagnostica).
function Druid.feralRanks(talents)
    local feral, other = 0, 0
    for _, talent in ipairs(talents) do
        if feralTalents[talent.spellID] then
            feral = feral + talent.rank
        else
            other = other + talent.rank
        end
    end
    return feral, other
end

local function feralBuild(talents)
    local feral, other = Druid.feralRanks(talents)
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
    -- The third value is the dodge weight before Natural Reaction: a miss
    -- avoids the hit as a dodge does but generates no rage (defense model).
    return weights, percentages, model.percentages.dodge
end
