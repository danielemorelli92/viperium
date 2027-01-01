-- The builds against players: every one has a guide, weights that agree with
-- it and a place in the menu of Equipaggiamento. Simulated: NOT RUN on Forever.
local addon, _, equal, test = ...
local Upgrade, Pvp, Guide, L = addon.Upgrade, addon.PvpWeights, addon.ClassGuide, addon.L

local function each(check)
    for _, classID in ipairs(Guide.classes()) do
        for _, build in ipairs(Guide.get(classID).builds) do
            if build.mode == "pvp" then
                check(classID, build)
            end
        end
    end
end

local function manual(classID, id, dualWield)
    return assert(Upgrade.manualContext({ classID = classID, level = 60 }, "model:" .. id, dualWield), id)
end

test("every specialization has a guide against players and item weights of its own", function()
    local guides, played = 0, {}
    each(function(classID, build)
        guides = guides + 1
        local row = assert(Pvp.get(build.id, classID), build.id .. " has no weights")
        equal(row.base, build.suits)
        played[row.base] = true
        equal(Pvp.get(build.id, classID % 11 + 1), nil)
    end)
    local weighted = 0
    for classID, rows in pairs(Pvp.list) do
        weighted = weighted + #rows
        for _, spec in ipairs(addon.ClassSpecs.list[classID]) do
            -- A Hunter fighting in melee has the traps guide.
            assert(played[spec.id] or spec.id == "hunterMelee", spec.id .. " has no guide against players")
        end
    end
    equal(weighted, guides)
    assert(played.feralBear and played.feralCat and played.retribution)
end)

test("a build against players keeps the role of its base and replaces its weights", function()
    each(function(classID, build)
        local context, base = manual(classID, build.id), manual(classID, build.suits)
        equal(context.modelId, build.id)
        equal(context.baseModelId, build.suits)
        equal(context.modelKind, "specific")
        equal(context.role, base.role)
        equal(context.scale, base.scale)
        local weights = Pvp.get(build.id, classID).weights
        for stat, weight in pairs(weights) do
            equal(context.weights[stat], weight)
            local ratings = Upgrade.level60RatingsPerPercent[stat]
            if ratings and weight > 0 then
                equal(context.percentWeights[stat], weight * ratings)
            end
        end
        for stat, weight in pairs(context.weights) do
            -- One school of magic, piercing and the damage of a blow follow the
            -- spell damage or the attack power of this build.
            local rule = addon.Upgrade.Weights.relative[stat]
            local school = stat:find("%aDamage$") and weight <= (weights.spellDamage or 0)
                or rule and weight > 0 and weights[rule.per]
            assert(
                weights[stat] or stat == "defense" or school,
                build.id .. " keeps the raid value of " .. stat
            )
        end
        assert(context.weights.stamina > base.weights.stamina or base.role == "TANK", build.id)
        assert(L.upgradeManualModelNames[build.id]:find("PvP", 1, true), build.id)
        assert(L.upgradeModes[build.id]:find("PvP", 1, true), build.id)
    end)
end)

test("the order of the statistics in a guide is the one that scores the items", function()
    local primary = {
        strength = true,
        agility = true,
        stamina = true,
        intellect = true,
        spirit = true,
        attackPower = true,
        spellPower = true,
        healing = true,
    }
    each(function(classID, build)
        local context, last = manual(classID, build.id), math.huge
        for _, row in ipairs(build.stats) do
            local weight = context.weights[row[1]] or 0
            assert(weight > 0, build.id .. " gives no value to " .. row[1])
            if primary[row[1]] then
                assert(weight <= last, build.id .. ": " .. row[1] .. " is out of place")
                last = weight
            end
        end
        local cap = context.caps.hit
        if build.caps.hit then
            equal(cap.bands[1][1], build.caps.hit)
            assert(context.weights.hit > 0, build.id)
        else
            equal(context.weights.hit, nil)
        end
    end)
end)

test("against players the hit cap is lower and dual wielding still gains past it", function()
    equal(manual(1, "pvpWarriorFury", true).caps.hit.bands[2][2], Pvp.dualWieldPastCap)
    equal(manual(1, "pvpWarriorFury", false).caps.hit.bands[2][2], 0)
    equal(manual(1, "warriorFury", true).caps.hit.bands[1][1], 8)
    equal(manual(3, "pvpHunterMarksman").caps.hit.kind, "ranged")
    equal(manual(1, "pvpWarriorProtection").caps.expertise.bands[2][2], Pvp.expertiseCaps.parryValue)
    -- Below 60 the opponents are other players all the same.
    local young = assert(Upgrade.manualContext({ classID = 8, level = 35 }, "model:pvpMageFire"))
    equal(young.caps.hit.bands[1][1], 4)
end)

test("the menu offers the builds against players only by hand", function()
    local member = { classID = 11, level = 60 }
    local offered = {}
    for _, row in ipairs(Upgrade.manualProfiles(member)) do
        offered[row.id] = row
    end
    assert(offered.pvpCat.pvp and offered.pvpCarrier.pvp and not offered.feralCat.pvp)
    for _, row in ipairs(addon.UpgradeView.buildProfiles(member)) do
        assert(not Pvp.get(row.id, 11), row.id)
    end
    equal(Upgrade.manualContext({ classID = 1, level = 60 }, "model:pvpMageFire"), nil)
end)
