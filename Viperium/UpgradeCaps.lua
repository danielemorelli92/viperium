local _, addon = ...
-- Ratings as percentages, the caps of hit and expertise and what a point of
-- defense avoids.
local Upgrade, Pvp = addon.Upgrade, addon.PvpWeights

-- Hit chance (percent) that removes misses against a level-63 raid boss on
-- Forever 1.60.1: 8% for melee, ranged and special attacks, 17% for spells.
-- Sources (consulted 2026-12-21): Icy Veins Forever Protection Warrior and
-- Feral stat priorities, method.gg "How does hit chance work in WoW Forever",
-- conquestcapped.com Forever hit cap and the timesaver.gg Upgrade Finder,
-- whose weights stop at the 8% cap.
Upgrade.hitCaps = { melee = 8, ranged = 8, spell = 17 }

-- Expertise removes the boss's 6.5% dodge, then up to 14% its parry, which
-- only matters when attacking from the front (tanks). timesaver.gg values the
-- second band at 46/115 of the first for Protection Warriors.
Upgrade.expertiseCaps = { dodge = 6.5, parry = 14, parryValue = 0.4 }

-- Below level 60 there are no raid bosses: the caps are those of an enemy two
-- levels above, as in dungeons (WoWSims Forever, attack table).
local levellingHitCaps = { melee = 6, ranged = 6, spell = 6 }

local levellingExpertiseCaps = { dodge = 6, parry = 6, parryValue = 0.4 }

--- The hit caps and the expertise caps that matter at a level.
function Upgrade.capsAt(level)
    if level and level < 60 then
        return levellingHitCaps, levellingExpertiseCaps
    end
    return Upgrade.hitCaps, Upgrade.expertiseCaps
end

-- Past the yellow cap a dual-wielding melee still removes some white misses
-- (about 27-29% are needed); timesaver.gg calls that value small.
local dualWieldPastCap = 0.1

-- Piecewise value bands for the capped stats: { upper percent, multiplier }.
function Upgrade.capRules(context, classID)
    local kind = "melee"
    if context.scale == "caster" or context.scale == "HEALER" then
        kind = "spell"
    elseif context.scale == "physical" and classID == 3 and context.attack ~= "melee" then
        kind = "ranged"
    end
    local tank = context.role == "TANK"
    local hitCaps, expertiseCaps = Upgrade.capsAt(context.level)
    local pastCap = dualWieldPastCap
    if context.pvp then
        hitCaps, expertiseCaps, pastCap = Pvp.hitCaps, Pvp.expertiseCaps, Pvp.dualWieldPastCap
    end
    local past = (kind == "melee" and context.dualWield and not tank) and pastCap or 0
    local rules = { hit = { kind = kind, bands = { { hitCaps[kind], 1 }, { math.huge, past } } } }
    if kind == "melee" then
        local caps = expertiseCaps
        rules.expertise = {
            bands = tank and { { caps.dodge, 1 }, { caps.parry, caps.parryValue }, { math.huge, 0 } }
                or { { caps.dodge, 1 }, { math.huge, 0 } },
        }
    end
    context.caps = rules
    return context
end

-- Value, in percent at full weight, of the band between `from` and `to`.
function Upgrade.covered(bands, from, to)
    local total, low = 0, 0
    for _, band in ipairs(bands) do
        local a, b = math.max(from, low), math.min(to, band[1])
        if b > a then
            total = total + (b - a) * band[2]
        end
        low = band[1]
    end
    return total
end

-- Applies the current character's hit and expertise (percentages read from
-- the client) and their per-rating conversion. Without both, the stat stays
-- uncapped and a comparison that changes it is marked partial.
function Upgrade.applyCombatState(context, state, factors)
    context.capState = {}
    for stat, rule in pairs(context.caps or {}) do
        local current = state and (stat == "hit" and state.hit and state.hit[rule.kind] or state[stat])
        local factor = factors and factors[stat]
        if type(current) == "number" and stat == "hit" and rule.kind == "spell" then
            current = current + (context.schoolHit or 0)
        end
        if type(current) == "number" and type(factor) == "number" and factor > 0 then
            context.capState[stat] = { current = current, factor = factor }
        end
    end
    return context
end

-- Level-60 combat ratings per 1% (forever-stat-weights-71542.md). The
-- Forever probe of 3.2.1 (client 1.60.1.71619, a level-50 character) read
-- exactly these conversions from GetCombatRatingBonusForCombatRatingValue,
-- for melee, ranged and spell hit, crit and haste alike: on Forever the
-- conversion does not depend on the level, at least between 50 and 60, nor
-- on the attack kind. The table is the conversion whenever the client gives
-- none (another member, an unanswered read) and below level 60.
local level60RatingsPerPercent =
    { hit = 10, crit = 14, haste = 10, expertise = 10, dodge = 12, parry = 15, blockRating = 5 }

Upgrade.level60RatingsPerPercent = level60RatingsPerPercent

-- The reader's keys for the ranged and spell conversions of a stat.
local kindRatingKeys = {
    ranged = { hit = "rangedHit", crit = "rangedCrit", haste = "rangedHaste" },
    spell = { hit = "spellHit", crit = "spellCrit", haste = "spellHaste" },
}

local function usableFactor(value)
    return type(value) == "number" and value == value and value > 0 and value < math.huge
end

--- Sets `context.ratingFactors` (percent per rating point) for every stat the
--- model weighs per percent. The client's own conversion (`client`, from
--- UpgradeReader.ratingFactors) comes first, for the attack kind the model
--- scores (melee, ranged or spell); a stat it does not answer uses the
--- level-60 table. `context.ratingFactorSources` says which, per stat.
function Upgrade.applyRatingFactors(context, client)
    local factors, sources = {}, {}
    local hit = context.caps and context.caps.hit
    local keys = kindRatingKeys[hit and hit.kind] or {}
    for stat in pairs(context.percentWeights or {}) do
        local ratings = level60RatingsPerPercent[stat]
        local read = client and client[keys[stat] or stat]
        if usableFactor(read) then
            factors[stat], sources[stat] = read, "client"
        elseif ratings then
            factors[stat], sources[stat] = 1 / ratings, "level60"
        end
    end
    context.ratingFactors, context.ratingFactorSources = factors, sources
    return factors
end

--- The conversion the hit and expertise caps use: the client's own, else
--- the level-60 table (same precedence as `applyRatingFactors`).
function Upgrade.capFactors(context, client)
    local factors = {}
    for stat, rule in pairs(context.caps or {}) do
        local key = kindRatingKeys[rule.kind] and kindRatingKeys[rule.kind][stat] or stat
        local read = client and client[key]
        factors[stat] = usableFactor(read) and read or 1 / level60RatingsPerPercent[stat]
    end
    return factors
end

-- Defense. Items carry DEFENSE_SKILL_RATING and CR_DEFENSE_SKILL converts
-- 1 rating to 1 defense skill point (per100 = 100 in the 3.2.1 probe). The
-- client does not report it through GetCombatRating (0 with 9 rating worn)
-- and UnitDefense is missing from client 71619, so the owner checked it in
-- game: removing 6 defense without changing Agility moved dodge from 22.724%
-- to 22.484%, exactly 0.04% per point, the classic rule (each point also
-- adds 0.04% to miss, parry and block and removes 0.04% from the chance to
-- be critically hit).
Upgrade.defensePerPoint = { miss = 0.04, dodge = 0.04, parry = 0.04, block = 0.04, critTaken = 0.04 }

Upgrade.defenseSkillPerRating = 1

-- The avoidance each tank model can use. A Bear cannot parry or block; it
-- keeps miss, dodge and the lower chance to be critically hit.
local defenseAvoidance = {
    TANK = { "miss", "dodge", "parry", "block", "critTaken" },
    feralBear = { "miss", "dodge", "critTaken" },
}

-- The per-percent weight of each avoidance, from the model's own per-percent
-- weights. A miss avoids the hit as a dodge does, so it takes the dodge
-- weight (without a Bear's rage from Natural Reaction, which only dodges
-- give). A critical hit deals twice the damage, so 1% fewer crits saves one
-- normal hit per hundred, as 1% more dodge does: critTaken takes the same
-- weight as a miss.
local function avoidanceWeight(context, kind)
    local percents = context.percentWeights or {}
    if kind == "miss" or kind == "critTaken" then
        return context.missPercentWeight or percents.dodge
    elseif kind == "block" then
        return percents.blockRating
    elseif kind == "dodge" or kind == "parry" then
        return percents[kind]
    end
end

--- Replaces a tank model's defense weight with the avoidance a defense
--- point gives, when `Upgrade.defensePerPoint` is set; otherwise nothing.
function Upgrade.applyDefenseModel(context, perPoint)
    perPoint = perPoint or Upgrade.defensePerPoint
    local kinds = defenseAvoidance[context.scale]
    if type(perPoint) ~= "table" or not kinds then
        return context
    end
    local weight, parts = 0, {}
    for _, kind in ipairs(kinds) do
        local value = avoidanceWeight(context, kind)
        if type(perPoint[kind]) == "number" and value then
            parts[kind] = perPoint[kind] * value * Upgrade.defenseSkillPerRating
            weight = weight + parts[kind]
        end
    end
    context.weights.defense = weight
    context.defenseModel = { perPoint = perPoint, parts = parts }
    return context
end
