local _, addon = ...
-- The build of a character, from its role and talents or as chosen by hand,
-- and what the engine needs of it: weights, caps, conversions and talents.
local Druid, Paladin, Specs = addon.DruidUpgrade, addon.PaladinUpgrade, addon.ClassSpecs
local Upgrade, Pvp = addon.Upgrade, addon.PvpWeights
local Weights = Upgrade.Weights
local roleWeights, classWeights = Weights.roles, Weights.classes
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

local function finishContext(context, classID, pvp)
    if pvp then
        Pvp.apply(context, pvp, level60RatingsPerPercent)
    end
    Upgrade.capRules(context, classID)
    Upgrade.applyDefenseModel(context)
    Upgrade.applyRatingFactors(context, nil)
    return context
end

function Upgrade.context(member, profile, primary, dualWield, mode, manualKey)
    local manualKind, manualId, manualModel, manualSpec, pvp
    if manualKey ~= nil then
        manualKind, manualId, manualModel, manualSpec, pvp = manualChoice(member.classID, manualKey)
        if not manualKind then
            return nil
        end
        -- Dual wield stays: it is the character's own capability (observed
        -- by the caller), and the dual-wield band past the hit cap needs it.
        profile, primary = { buildStatus = "manual" }, nil
        mode = manualKind == "generic" and manualId or nil
    end
    local combat = profile.combat or {}
    local fallback = profile.buildStatus ~= nil and profile.buildStatus ~= "committed"
    local context = {
        level = member.level,
        preferredArmor = member.level and member.level >= 40 and heavierArmor[member.classID]
            or classArmor[member.classID],
        dualWield = dualWield,
        skills = combat.skills or {},
        armor = combat.armor or {},
        talents = {},
        buildStatus = profile.buildStatus,
    }
    local build
    if manualKind then
        build = {
            classID = member.classID,
            level = member.level,
            talents = {},
            ranks = {},
            model = manualModel,
            variant = (manualModel or manualSpec) and manualId or nil,
            spec = manualSpec,
            source = "simulation",
            supported = false,
            simulation = mode or manualSpec and manualSpec.mode or "physical",
        }
    else
        build = Upgrade.resolveBuild(member, profile, mode)
    end
    local talentIdentity = {}
    for i, talent in ipairs(build.talents) do
        if
            member.classID == 4
            and profile.buildStatus == "committed"
            and not build.simulation
            and talent.nodeID == 105709
            and talent.entryID == 130438
            and talent.spellID == 399956
            and talent.rank == 1
        then
            context.mutilateObserved = true
        end
        talentIdentity[i] = {
            nodeID = talent.nodeID,
            entryID = talent.entryID,
            spellID = talent.spellID,
            rank = talent.rank,
        }
    end
    context.buildIdentity = {
        classID = build.classID,
        specialization = build.specialization,
        group = build.group,
        configID = build.configID,
        level = build.level,
        talents = talentIdentity,
        role = build.role,
    }
    context.buildObservedAt = build.observedAt
    context.combatObservedAt = combat.observedAt
    context.talentsObserved = not fallback and profile.talents ~= nil and profile.talents.values ~= nil
    context.modelKind = (build.model or build.spec) and "specific" or "generic"
    context.variant = build.variant
    context.modelSource, context.modelSupported = build.source, build.supported
    context.simulation = build.simulation
    local role = build.role
    local talents = build.talents
    if build.model then
        context.scale = build.variant
        if manualKind then
            -- No observed ranks are supplied to an explicitly chosen model.
            local ok = pcall(build.model, context, talents, build.ranks)
            if not ok or type(context.weights) ~= "table" or not next(context.weights) then
                return nil
            end
            for _, weight in pairs(context.weights) do
                if type(weight) ~= "number" or weight ~= weight or math.abs(weight) == math.huge then
                    return nil
                end
            end
            context.simulation = context.role == "TANK" and "TANK"
                or context.role == "HEALER" and "HEALER"
                or "physical"
        else
            build.model(context, talents, build.ranks)
        end
        context.inferred = fallback or profile.talents == nil
        return finishContext(context, member.classID, pvp)
    end
    primary = not fallback and (primary or combat.primary) or nil
    local spec = build.spec
    if spec then
        -- The talents say more than the role and primary stat of the client:
        -- a Shaman with Enhancement talents fights in melee whatever stat the
        -- client names.
        context.modelId, context.attack = spec.id, spec.attack
        mode = spec.mode
    end
    local stat = primaryStats[primary] or classPrimary[member.classID]
    -- What the class can play comes before the client's primary stat, and for
    -- Shaman and Druid so do the first talents.
    local kind = damageKinds[member.classID] or Specs.damageKind(member.classID, talents)
    if role == "HEALER" or kind == "caster" then
        stat = "intellect"
    elseif kind == "physical" and stat == "intellect" then
        stat = classPrimary[member.classID] == "strength" and "strength" or "agility"
    end
    if not stat then
        return nil
    end
    local scale = role == "TANK" and "TANK"
        or role == "HEALER" and "HEALER"
        or (stat == "intellect" and "caster" or "physical")
    if roleWeights[mode] then
        scale = mode
        role = (mode == "TANK" or mode == "HEALER") and mode or "DAMAGER"
        if mode == "caster" or mode == "HEALER" then
            stat = "intellect"
        elseif mode == "physical" and stat == "intellect" then
            stat = classPrimary[member.classID] == "strength" and "strength" or "agility"
        end
    end
    local weights = { stamina = 0.2 }
    for key, value in pairs(roleWeights[scale]) do
        weights[key] = value
    end
    for key, value in pairs(classWeights[scale] and classWeights[scale][member.classID] or {}) do
        weights[key] = value
    end
    for key, value in pairs(spec and spec.weights or {}) do
        weights[key] = value
    end
    if not weights[stat] then
        weights[stat] = role == "TANK" and 0.55 or 1
    end
    local invalidTalent = false
    -- Only a recognized build is known to use the strikes the share counts.
    if spec and scale == "physical" then
        context.weaponSpeed = spec.weaponSpeed or weaponSpeeds[member.classID]
    end
    for _, talent in ipairs(talents) do
        -- Shadow Focus counts for one school: the client leaves it out of the
        -- spell hit it reports.
        if talent.spellID == 15260 and scale == "caster" and addon.isInteger(talent.rank, 1, 5) then
            context.schoolHit = talent.rank
        end
        local rule = talentRules[talent.spellID]
        if rule then
            -- A foreign talent or impossible rank is incomplete evidence, not a bonus.
            if rule.classID ~= member.classID or not addon.isInteger(talent.rank, 1, rule.maxRank) then
                invalidTalent = true
            else
                context.talents[#context.talents + 1] = talent
            end
        end
    end
    -- The measured off hand has its talent at full ranks: a character starts
    -- from the value without it, and `score` adds the ranks observed.
    local training = offhandTalents[member.classID]
    if training and scale == "physical" and not manualKind then
        context.offhandShare = 1 / (1 + talentRules[training].perRank * talentRules[training].maxRank)
    end
    context.role, context.scale, context.weights = role, scale, weights
    context.primaryInput, context.primaryStat = primary, stat
    -- Generic weights are per rating point at the level-60 conversion.
    -- Expressed per 1%, they value a rating with the conversion the client
    -- reads for the scored attack kind (melee, ranged for Hunters, spell for
    -- casters and healers), else with the level-60 table. The 3.2.1 probe
    -- read the same conversion for all three kinds, so the per-percent
    -- weights are those of the sourced per-rating ones, for every role.
    local percents = {}
    for key, ratings in pairs(level60RatingsPerPercent) do
        if (weights[key] or 0) > 0 then
            percents[key] = weights[key] * ratings
        end
    end
    context.percentWeights, context.derivedPercentWeights = percents, true
    context.inferred = fallback
        or invalidTalent
        or (build.source == "fallback" and registry[member.classID] ~= nil)
        or profile.talents == nil
        or (not spec and (role == nil or primaryStats[primary] == nil))
    return finishContext(context, member.classID, pvp)
end

function Upgrade.manualContext(member, key, dualWield)
    if not member or not key then
        return nil
    end
    return Upgrade.context(member, {}, nil, dualWield, nil, key)
end
