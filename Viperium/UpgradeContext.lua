local _, addon = ...
-- The build of a character, from its role and talents or as chosen by hand,
-- and what the engine needs of it: weights, caps, conversions and talents.
local Druid, Paladin, Specs = addon.DruidUpgrade, addon.PaladinUpgrade, addon.ClassSpecs
local Upgrade, Pvp = addon.Upgrade, addon.PvpWeights
local Weights = Upgrade.Weights
local roleWeights, classWeights = Weights.roles, Weights.classes
local schoolShares, relative = Weights.schools, Weights.relative
local talentRules, offhandTalents, weaponSpeeds = Weights.talents, Weights.offhandTalents, Weights.speeds
local level60RatingsPerPercent = Upgrade.level60RatingsPerPercent

local classPrimary = {
    [1] = "strength",
    [2] = "strength",
    [3] = "agility",
    [4] = "agility",
    [5] = "intellect",
    [6] = "strength",
    [7] = "intellect",
    [8] = "intellect",
    [9] = "intellect",
    [10] = "agility",
    [11] = "agility",
    [12] = "agility",
    [13] = "intellect",
}

-- The only damage kind a class deals. Shaman and Druid have two. The client
-- names a primary stat for the specialization it shows, which with few or no
-- talents can be another one: a Paladin read as Holy has Intellect and is not
-- a caster for that.
local damageKinds = {
    [1] = "physical",
    [2] = "physical",
    [3] = "physical",
    [4] = "physical",
    [5] = "caster",
    [8] = "caster",
    [9] = "caster",
}

Upgrade.damageKinds = damageKinds

local primaryStats = { [1] = "strength", [2] = "agility", [4] = "intellect" }

-- Forever's item armor subclasses. Only the eight armor slots use this preference.
local classArmor = { [1] = 3, [2] = 3, [3] = 2, [4] = 2, [5] = 1, [7] = 2, [8] = 1, [9] = 1, [11] = 2 }

local heavierArmor = { [1] = 4, [2] = 4, [3] = 3, [7] = 3 }

-- Only verified native spec-to-model mappings belong in specs. Existing
-- models use committed talent evidence until Forever's mappings are verified.
local registry = {
    [Druid.classID] = {
        specs = {},
        variants = {
            feralBear = function(context, talents)
                context.role = "TANK"
                context.weights, context.percentWeights, context.missPercentWeight =
                    Druid.weights("feralBear", talents)
            end,
            feralCat = function(context, talents)
                context.role = "DAMAGER"
                context.weights, context.percentWeights = Druid.weights("feralCat", talents)
            end,
        },
        infer = function(combat, talents, mode)
            if mode then
                return Druid.scale(combat.role, talents, mode)
            end
            local feral = Druid.scale("DAMAGER", talents)
            if feral and combat.role ~= "HEALER" then
                return combat.role == "TANK" and "feralBear" or feral
            end
        end,
    },
    [Paladin.classID] = {
        specs = {},
        variants = {
            retribution = function(context, _, ranks)
                context.role = "DAMAGER"
                context.weights, context.percentWeights = Paladin.weights(ranks)
                context.twoHandedWeight = Paladin.twoHandedWeight(ranks)
                context.weaponSpeed = weaponSpeeds[Paladin.classID]
                -- Seal of Command strikes with the weapon: without its speed
                -- the comparison is not complete.
                context.speedRequired = ranks.command ~= nil or nil
            end,
        },
        infer = function(combat, talents, mode)
            -- Without a role of the client a few Retribution points do not
            -- outweigh a Holy or Protection build.
            local tree = Specs.tree(Paladin.classID, talents)
            if not mode and not combat.role and tree and tree ~= 3 then
                return nil
            end
            local ranks = Paladin.retribution(combat, talents, mode)
            if ranks then
                local points = 0
                for _, rank in pairs(ranks) do
                    points = points + rank
                end
                -- The tree also counts the Retribution talents without a
                -- weight of their own.
                if mode == "physical" or ranks.command or points >= 3 or tree == 3 then
                    return "retribution", ranks
                end
            end
        end,
    },
}

local function manualChoice(classID, key)
    if type(key) ~= "string" then
        return
    end
    local kind, id = key:match("^(%a+):(%w+)$")
    if kind == "model" then
        -- A build against players starts from the one it comes from.
        local pvp = Pvp.get(id, classID)
        id = pvp and pvp.base or id
        local models = registry[classID]
        if models and models.variants[id] then
            return kind, id, models.variants[id], nil, pvp
        end
        local spec = Specs.get(id, classID)
        if spec then
            return kind, id, nil, spec, pvp
        end
    elseif kind == "generic" and classPrimary[classID] and roleWeights[id] then
        return kind, id
    end
end

function Upgrade.manualProfiles(member)
    local rows, models = {}, registry[member.classID]
    for id in pairs(models and models.variants or {}) do
        rows[#rows + 1] = { key = "model:" .. id, id = id, kind = "model" }
    end
    table.sort(rows, function(a, b)
        return a.id < b.id
    end)
    for _, spec in ipairs(Specs.list[member.classID] or {}) do
        rows[#rows + 1] = { key = "model:" .. spec.id, id = spec.id, kind = "model" }
    end
    for _, pvp in ipairs(Pvp.list[member.classID] or {}) do
        rows[#rows + 1] = { key = "model:" .. pvp.id, id = pvp.id, kind = "model", pvp = true }
    end
    if classPrimary[member.classID] then
        for _, id in ipairs({ "TANK", "HEALER", "physical", "caster" }) do
            rows[#rows + 1] = { key = "generic:" .. id, id = id, kind = "generic" }
        end
    end
    return rows
end

local function declaresHealing(combat)
    for _, role in ipairs(addon.Profile.rolesOf(addon.Profile.declaredRoles(combat))) do
        if role == "HEALER" then
            return true
        end
    end
    return false
end

-- Pure active-build resolution: verified native mapping (explicit model),
-- committed evidence, then generic fallback. An explicit local simulation
-- replaces only the comparison context, never the active profile.
function Upgrade.resolveBuild(member, profile, mode)
    local combat = profile.combat or {}
    local committed = profile.buildStatus == "committed" or profile.buildStatus == nil
    -- The role the member declared in the profile overrides the observed one,
    -- as in earlier engine versions; it is the player's own statement. Of
    -- several declared roles the active build tells which one is played.
    local declared = addon.Profile.playedRole(combat)
    if declared then
        combat = setmetatable({ role = declared }, { __index = combat })
    end
    local talents = committed and profile.talents and profile.talents.values or {}
    -- Between tank and healer the talents in play come before both: a member
    -- who does the two keeps one declaration while the talents change, and the
    -- client may still name the role of the other build.
    local played = Specs.playedRole(member.classID, talents, combat.role, declaresHealing(combat))
    if played ~= combat.role then
        combat = setmetatable({ role = played }, { __index = combat })
        declared = declared and played
    end
    local simulation = roleWeights[mode] and mode or nil
    local models = registry[member.classID]
    local variant, ranks, source
    if models then
        if simulation then
            variant, ranks = models.infer(combat, talents, simulation)
            source = "simulation"
        elseif committed and profile.talents then
            local explicit = models.specs[combat.specialization]
            if explicit then
                variant, ranks = explicit(combat, talents)
            end
            if variant then
                source = "explicit"
            else
                variant, ranks = models.infer(combat, talents)
                source = "inferred"
            end
        end
        -- Druids tank only in Bear Form, so a tank role (declared, or observed
        -- in a committed build) selects the Bear model without talent evidence;
        -- the generic tank table would value parry and block, which Bears lack.
        local role = declared or (committed and combat.role) or nil
        if not variant and not simulation and member.classID == Druid.classID and role == "TANK" then
            variant, source = "feralBear", "inferred"
        end
    end
    local model = variant and models.variants[variant]
    -- The other specializations: the tree with most committed ranks, when it
    -- plays the role asked for, declared or observed.
    local spec = not model
            and committed
            and profile.talents
            and Specs.infer(member.classID, talents, simulation or combat.role)
        or nil
    if spec then
        variant, source = spec.id, simulation and "simulation" or "inferred"
    end
    return {
        classID = member.classID,
        specialization = committed and combat.specialization or nil,
        group = committed and profile.talents and profile.talents.group or nil,
        configID = committed and profile.talents and profile.talents.configID or nil,
        level = member.level,
        observedAt = committed and profile.talents and profile.talents.observedAt or nil,
        role = declared or committed and combat.role or nil,
        talents = talents,
        simulation = simulation,
        variant = (model or spec) and variant or nil,
        model = model,
        spec = spec,
        ranks = ranks,
        source = (model or spec) and source or (simulation and "simulation" or "fallback"),
        supported = (model or spec) ~= nil and not simulation and committed,
    }
end

-- The build of a profile chosen by hand, the role table it asks for when it is a
-- generic one, and its rules against players. Nil when the class has no such
-- profile.
local function chosenBuild(member, key)
    local kind, id, model, spec, pvp = manualChoice(member.classID, key)
    if not kind then
        return nil
    end
    local mode = kind == "generic" and id or nil
    return {
        classID = member.classID,
        level = member.level,
        talents = {},
        ranks = {},
        model = model,
        variant = (model or spec) and id or nil,
        spec = spec,
        source = "simulation",
        supported = false,
        simulation = mode or spec and spec.mode or "physical",
    },
        mode,
        pvp
end

-- The build a comparison was made for, to tell it from another one.
local function buildIdentity(build)
    local talents = {}
    for i, talent in ipairs(build.talents) do
        talents[i] = {
            nodeID = talent.nodeID,
            entryID = talent.entryID,
            spellID = talent.spellID,
            rank = talent.rank,
        }
    end
    return {
        classID = build.classID,
        specialization = build.specialization,
        group = build.group,
        configID = build.configID,
        level = build.level,
        talents = talents,
        role = build.role,
    }
end

-- Whether a Rogue has Mutilate, which wants a dagger in each hand.
local function knowsMutilate(build, status)
    if build.classID ~= 4 or status ~= "committed" or build.simulation then
        return nil
    end
    for _, talent in ipairs(build.talents) do
        if
            talent.nodeID == 105709
            and talent.entryID == 130438
            and talent.spellID == 399956
            and talent.rank == 1
        then
            return true
        end
    end
end

-- The weights of a class with a model of its own. One chosen by hand gets no
-- observed ranks: false when it cannot do without them.
local function applyModel(context, build, chosen)
    context.scale = build.variant
    if not chosen then
        build.model(context, build.talents, build.ranks)
        return true
    end
    local ok = pcall(build.model, context, build.talents, build.ranks)
    if not ok or type(context.weights) ~= "table" or not next(context.weights) then
        return false
    end
    for _, weight in pairs(context.weights) do
        if not Upgrade.finite(weight) then
            return false
        end
    end
    context.simulation = (context.role == "TANK" or context.role == "HEALER") and context.role or "physical"
    return true
end

local function physicalStat(classID)
    return classPrimary[classID] == "strength" and "strength" or "agility"
end

-- The stat, the role table and the role of a build without a model of its own.
local function playedScale(build, primary, mode)
    local classID, role = build.classID, build.role
    local stat = primaryStats[primary] or classPrimary[classID]
    -- What the class can play comes before the client's primary stat, and for
    -- Shaman and Druid so do the first talents.
    local kind = damageKinds[classID] or Specs.damageKind(classID, build.talents)
    if role == "HEALER" or kind == "caster" then
        stat = "intellect"
    elseif kind == "physical" and stat == "intellect" then
        stat = physicalStat(classID)
    end
    if not stat then
        return nil
    end
    local scale = (role == "TANK" or role == "HEALER") and role
        or stat == "intellect" and "caster"
        or "physical"
    if roleWeights[mode] then
        scale = mode
        role = (mode == "TANK" or mode == "HEALER") and mode or "DAMAGER"
        if mode == "caster" or mode == "HEALER" then
            stat = "intellect"
        elseif mode == "physical" and stat == "intellect" then
            stat = physicalStat(classID)
        end
    end
    return stat, scale, role
end

local function overlay(weights, values)
    for key, value in pairs(values or {}) do
        weights[key] = value
    end
end

-- The role table, with what the class and the specialization change of it.
local function genericWeights(classID, spec, stat, scale, role)
    local weights, class = { stamina = 0.2 }, classWeights[scale]
    overlay(weights, roleWeights[scale])
    overlay(weights, class and class[classID])
    overlay(weights, spec and spec.weights)
    if not weights[stat] then
        weights[stat] = role == "TANK" and 0.55 or 1
    end
    return weights
end

-- Keeps the talents that change what a stat is worth. True when one is of
-- another class or has an impossible rank: incomplete evidence, not a bonus.
local function readTalents(context, build)
    local invalid = false
    for _, talent in ipairs(build.talents) do
        -- Shadow Focus counts for one school: the client leaves it out of the
        -- spell hit it reports.
        if talent.spellID == 15260 and context.scale == "caster" and addon.isInteger(talent.rank, 1, 5) then
            context.schoolHit = talent.rank
        end
        local rule = talentRules[talent.spellID]
        if rule and (rule.classID ~= build.classID or not addon.isInteger(talent.rank, 1, rule.maxRank)) then
            invalid = true
        elseif rule then
            context.talents[#context.talents + 1] = talent
        end
    end
    return invalid
end

-- Generic weights are per rating point at the level-60 conversion. Expressed
-- per 1%, they value a rating with the conversion the client reads for the
-- scored attack kind (melee, ranged for Hunters, spell for casters and
-- healers), else with the level-60 table. The 3.2.1 probe read the same
-- conversion for all three kinds, so the per-percent weights are those of the
-- sourced per-rating ones, for every role.
local function percentWeights(weights)
    local percents = {}
    for key, ratings in pairs(level60RatingsPerPercent) do
        if (weights[key] or 0) > 0 then
            percents[key] = weights[key] * ratings
        end
    end
    return percents
end

-- Damage of one school is worth its share of the damage of every school, Spell
-- Piercing and Physical Damage a multiple of the stat they add to.
local function relativeWeights(context, classID)
    local weights = context.weights
    local id = context.baseModelId or context.modelId or context.variant
    for stat, rule in pairs(relative) do
        local base, factor = weights[rule.per], rule.builds[id] or rule.classes[classID]
        weights[stat] = weights[stat] or base and factor and base * factor
    end
    local shares = schoolShares.builds[id] or schoolShares.classes[classID]
    for school, share in pairs(shares or {}) do
        local stat = school .. "Damage"
        weights[stat] = weights[stat] or weights.spellDamage and weights.spellDamage * share
    end
end

local function finishContext(context, classID, pvp)
    if pvp then
        Pvp.apply(context, pvp, level60RatingsPerPercent)
    end
    relativeWeights(context, classID)
    Upgrade.capRules(context, classID)
    Upgrade.applyDefenseModel(context)
    Upgrade.applyRatingFactors(context, nil)
    return context
end

--- What the engine needs to value items for a member: the build (`resolveBuild`,
--- or with `manualKey` the profile chosen by hand), its weights and its rules.
--- `mode` asks for another role table. Nil when the class cannot play it.
function Upgrade.context(member, profile, primary, dualWield, mode, manualKey)
    local classID, chosen = member.classID, manualKey ~= nil
    local build, pvp
    if chosen then
        build, mode, pvp = chosenBuild(member, manualKey)
        if not build then
            return nil
        end
        -- Dual wield stays: it is the character's own capability (observed
        -- by the caller), and the dual-wield band past the hit cap needs it.
        profile, primary = { buildStatus = "manual" }, nil
    else
        build = Upgrade.resolveBuild(member, profile, mode)
    end
    local combat, spec, status = profile.combat or {}, build.spec, profile.buildStatus
    local fallback = status ~= nil and status ~= "committed"
    local context = {
        level = member.level,
        preferredArmor = member.level and member.level >= 40 and heavierArmor[classID] or classArmor[classID],
        dualWield = dualWield,
        skills = combat.skills or {},
        armor = combat.armor or {},
        talents = {},
        buildStatus = status,
        buildIdentity = buildIdentity(build),
        mutilateObserved = knowsMutilate(build, status),
        talentsObserved = not fallback and profile.talents ~= nil and profile.talents.values ~= nil,
        modelKind = (build.model or spec) and "specific" or "generic",
        variant = build.variant,
        modelSource = build.source,
        modelSupported = build.supported,
        simulation = build.simulation,
    }
    if build.model then
        context.inferred = fallback or profile.talents == nil
        return applyModel(context, build, chosen) and finishContext(context, classID, pvp) or nil
    end
    if spec then
        -- The talents say more than the role and primary stat of the client:
        -- a Shaman with Enhancement talents fights in melee whatever stat the
        -- client names.
        context.modelId, context.attack = spec.id, spec.attack
        mode = spec.mode
    end
    primary = not fallback and (primary or combat.primary) or nil
    local stat, scale, role = playedScale(build, primary, mode)
    if not stat then
        return nil
    end
    context.role, context.scale, context.primaryInput = role, scale, primary
    context.weights = genericWeights(classID, spec, stat, scale, role)
    context.percentWeights = percentWeights(context.weights)
    -- Only a recognized build is known to use the strikes the share counts.
    if spec and scale == "physical" then
        context.weaponSpeed = spec.weaponSpeed or weaponSpeeds[classID]
    end
    local invalidTalent = readTalents(context, build)
    -- The measured off hand has its talent at full ranks: a character starts
    -- from the value without it, and `score` adds the ranks observed.
    local training = talentRules[offhandTalents[classID]]
    if training and scale == "physical" and not chosen then
        context.offhandShare = 1 / (1 + training.perRank * training.maxRank)
    end
    context.inferred = fallback
        or invalidTalent
        or (build.source == "fallback" and registry[classID] ~= nil)
        or profile.talents == nil
        or (not spec and (role == nil or primaryStats[primary] == nil))
    return finishContext(context, classID, pvp)
end

--- The context of a profile of `Upgrade.manualProfiles` chosen by hand.
function Upgrade.manualContext(member, key, dualWield)
    if not member or not key then
        return nil
    end
    return Upgrade.context(member, {}, nil, dualWield, nil, key)
end
