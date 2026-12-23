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
-- that Stamina stays 1.35. Percentages are per 1%, converted with the
-- client's reading or the level-60 table (engine 8); the per-rating values
-- are the same weights at that table (12 dodge, 10 hit, 14 crit, 10 haste or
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
    -- Cat: timesaver.gg Forever Feral weights (dated 2026-12-01, page checked
    -- 2026-12-21) in the physical unit, half an attack power: Strength 2 AP,
    -- Agility 2.3, weapon DPS 14 (Forever form attacks use the weapon's DPS),
    -- 1% hit 28 and 1% crit 32 AP, Stamina 0.3, Intellect 0.1, armor 0.02.
    -- The source gives no haste, dodge or expertise value; haste and dodge keep
    -- their earlier attack power ratio and expertise stays unweighted.
    feralCat = {
        stats = {
            strength = 1,
            agility = 1.15,
            stamina = 0.15,
            intellect = 0.05,
            armor = 0.01,
            attackPower = 0.5,
            feralAttackPower = 0.5,
            dodge = 0.28,
            hit = 1.4,
            crit = 1.14,
            haste = 0.5,
            weaponDps = 7,
        },
        percentages = { dodge = 3.3, hit = 14, crit = 16, haste = 5 },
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
