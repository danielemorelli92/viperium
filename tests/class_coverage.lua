-- No class or build of a Horde member is left without support: every talent
-- tree is recognized and scored with its own role, has a name and can be
-- chosen by hand, and every class has its weapons, trainer list and quests.
local addon, equal, test = ...
local Specs, Upgrade, L = addon.ClassSpecs, addon.Upgrade, addon.L
local classes = { 1, 2, 3, 4, 5, 7, 8, 9, 11 }

-- One talent of each tree, in the order of the talent window, and the build
-- it stands for: { spell, model, role table }.
local builds = {
    [1] = {
        { 12294, "warriorArms", "physical" },
        { 23881, "warriorFury", "physical" },
        { 23922, "warriorProtection", "TANK" },
    },
    [2] = {
        { 20216, "paladinHoly", "HEALER" },
        { 20925, "paladinProtection", "TANK" },
        { 20375, "retribution", "retribution" },
    },
    [3] = {
        { 19574, "hunterBeast", "physical" },
        { 19454, "hunterMarksman", "physical" },
        { 19306, "hunterSurvival", "physical" },
    },
    [4] = {
        { 399956, "rogueAssassination", "physical" },
        { 13750, "rogueCombat", "physical" },
        { 14185, "rogueSubtlety", "physical" },
    },
    [5] = {
        { 10060, "priestDiscipline", "HEALER" },
        { 14898, "priestHoly", "HEALER" },
        { 15473, "priestShadow", "caster" },
    },
    [7] = {
        { 16166, "shamanElemental", "caster" },
        { 17364, "shamanEnhancement", "physical" },
        { 16190, "shamanRestoration", "HEALER" },
    },
    [8] = {
        { 12042, "mageArcane", "caster" },
        { 11366, "mageFire", "caster" },
        { 11426, "mageFrost", "caster" },
    },
    [9] = {
        { 18265, "warlockAffliction", "caster" },
        { 18788, "warlockDemonology", "caster" },
        { 17877, "warlockDestruction", "caster" },
    },
    [11] = {
        { 24858, "druidBalance", "caster" },
        { 17007, "feralCat", "feralCat" },
        { 18562, "druidRestoration", "HEALER" },
    },
}

local function context(classID, talents, combat, primary)
    return assert(Upgrade.context({ classID = classID, level = 60 }, {
        combat = combat or {},
        talents = { values = talents },
        buildStatus = "committed",
    }, primary, false))
end

test("the talents of every class name its build and its role without help from the client", function()
    for _, classID in ipairs(classes) do
        for tree, build in ipairs(builds[classID]) do
            local spell, model, scale = unpack(build)
            local talents = { { spellID = spell, rank = 5 } }
            equal(Specs.tree(classID, talents), tree)
            local result = context(classID, talents)
            equal(result.modelId or result.scale, model)
            equal(result.scale, scale)
            equal(result.modelKind, "specific")
            equal(result.modelSupported, true)
            assert(L.upgradeManualModelNames[model] and L.upgradeModes[model], model .. ": no name")
            for stat, weight in pairs(result.weights) do
                assert(type(weight) == "number" and weight >= 0, model .. ": " .. stat)
            end
            local bis = { TANK = "armor", HEALER = "healing", caster = "spellDamage" }
            assert(result.weights[bis[scale] or "weaponDps"] > 0, model .. ": main stat without weight")
        end
    end
end)

test("every build can be chosen by hand and says what it scores", function()
    for _, classID in ipairs(classes) do
        local member, offered = { classID = classID, level = 60 }, {}
        for _, row in ipairs(Upgrade.manualProfiles(member)) do
            assert(Upgrade.manualContext(member, row.key), row.key)
            offered[row.id] = true
        end
        for _, build in ipairs(builds[classID]) do
            assert(offered[build[2]], build[2] .. " is not offered")
        end
        for _, row in ipairs(addon.UpgradeView.buildProfiles(member)) do
            assert(row.role and row.label and row.label ~= row.id, row.key)
        end
    end
    -- The other ways to play a tree.
    equal(Upgrade.manualContext({ classID = 11, level = 60 }, "model:feralBear").role, "TANK")
    equal(Upgrade.manualContext({ classID = 7, level = 60 }, "generic:TANK").role, "TANK")
    equal(Upgrade.manualContext({ classID = 3, level = 60 }, "model:hunterMelee").simulation, "physical")
    equal(Upgrade.manualContext({ classID = 1, level = 60 }, "model:mageFire"), nil)
end)

test("a build needs three ranks in one tree and yields to the role the player declares", function()
    equal(Specs.tree(8, { { spellID = 11366, rank = 2 } }), nil)
    equal(Specs.tree(8, { { spellID = 11366, rank = 4 }, { spellID = 11426, rank = 4 } }), nil)
    equal(Specs.tree(8, { { spellID = 12294, rank = 5 } }), nil) -- a Warrior talent
    equal(context(8, {}, { role = "DAMAGER" }, 4).modelKind, "generic")
    local holy = { { spellID = 14898, rank = 5 } }
    equal(context(5, holy, { role = "HEALER" }, 4).modelId, "priestHoly")
    local damage = context(5, holy, { role = "HEALER", preferred = "DAMAGER" }, 4)
    equal(damage.modelId, nil)
    equal(damage.scale, "caster")
    -- A few Retribution points do not turn a Holy Paladin into one.
    local paladin = { { spellID = 20216, rank = 5 }, { spellID = 20375, rank = 1 } }
    equal(context(2, paladin).modelId, "paladinHoly")
    equal(context(2, paladin, { preferred = "DAMAGER" }).scale, "retribution")
    -- Enhancement fights in melee even when the client names Intellect, and
    -- tanks when the player says so.
    local enhancement = { { spellID = 17364, rank = 3 } }
    equal(context(7, enhancement, { role = "DAMAGER" }, 4).scale, "physical")
    equal(context(7, enhancement, { role = "DAMAGER", preferred = "TANK" }, 4).scale, "TANK")
end)

test("specializations of one class weigh what makes them different", function()
    local function weights(classID, tree)
        return context(classID, { { spellID = builds[classID][tree][1], rank = 5 } }).weights
    end
    assert(weights(8, 1).intellect > weights(8, 2).intellect)
    assert(weights(8, 2).crit > weights(8, 3).crit)
    -- Simulated: crit leads a Discipline Priest, haste a Holy one.
    assert(weights(5, 1).crit > weights(5, 2).crit and weights(5, 2).haste > weights(5, 1).haste)
    assert(weights(4, 1).crit > weights(4, 3).crit)
    assert(weights(1, 1).weaponDps > weights(1, 2).weaponDps)
    equal(weights(11, 3).spirit, weights(11, 3).healing)
    local ranged = context(3, { { spellID = 19306, rank = 5 } })
    local melee = context(3, {
        { spellID = 19306, rank = 5 },
        { spellID = 1310627, rank = 5 },
        { spellID = 1317257, rank = 1 },
    })
    equal(melee.modelId, "hunterMelee")
    equal(melee.caps.hit.kind, "melee")
    equal(ranged.caps.hit.kind, "ranged")
    assert(melee.weights.weaponDps > melee.weights.rangedDps)
    assert(ranged.weights.rangedDps > ranged.weights.weaponDps)
end)

test("every class sees the weapons it can train on Forever", function()
    -- rankedboost.com and conquestcapped.com weapon trainers, 2026-12-24.
    local trained = {
        [1] = "0 1 2 3 4 5 6 7 8 10 13 15 16 18",
        [2] = "0 1 4 5 6 7 8",
        [3] = "0 1 2 3 6 7 8 10 13 15 16 18",
        [4] = "0 2 3 4 7 13 15 16 18",
        [5] = "4 10 15 19",
        [7] = "0 1 4 5 10 13 15",
        [8] = "7 10 15 19",
        [9] = "7 10 15 19",
        [11] = "4 5 6 10 13 15",
    }
    for classID, expected in pairs(trained) do
        local kinds = {}
        for kind = 0, 19 do
            if
                kind ~= 14 and addon.DungeonLootModel.forClass({ class = 2, subclass = kind }, classID, 60)
            then
                kinds[#kinds + 1] = kind
            end
        end
        equal(table.concat(kinds, " "), expected)
    end
end)

test("every class has its trainer list, and talent ranks only with the talent", function()
    for _, classID in ipairs(classes) do
        local levels = {}
        for _, row in ipairs(addon.TrainingData[classID]) do
            levels[row[3]] = true
        end
        for level = 4, 60, 2 do
            assert(levels[level], ("class %d has nothing to learn at %d"):format(classID, level))
        end
        assert(next(addon.TrainingTalents[classID]))
    end
    local function names(spells)
        local found = {}
        for _, row in ipairs(assert(addon.TrainingReader.estimate(1, 60, spells))) do
            found[row.name] = (found[row.name] or 0) + 1
        end
        return found
    end
    local fury = names({ { id = 23881, name = "Bloodthirst", rank = "Rank 1" } })
    assert(fury.Bloodthirst and not fury["Mortal Strike"] and not fury["Shield Slam"])
    local none = names({ { id = 6673, name = "Battle Shout", rank = "Rank 1" } })
    assert(not none.Bloodthirst and none["Heroic Strike"])
end)

test("every class has reviewed Horde quests for the abilities a trainer does not teach", function()
    -- { class, race, level, spell }: what a Horde character of that race
    -- unlocks with a quest, from the level the quest asks for.
    for _, case in ipairs({
        { 1, 2, 10, 71 },
        { 1, 2, 30, 2458 },
        { 2, 5, 12, 7328 },
        { 5, 5, 10, 2652 },
        { 5, 5, 20, 1277324 },
        { 5, 8, 10, 9035 },
        { 5, 8, 20, 18137 },
        { 7, 2, 4, 8071 },
        { 7, 6, 4, 8071 },
        { 7, 8, 10, 3599 },
        { 7, 8, 20, 5394 },
        { 9, 2, 10, 697 },
        { 9, 2, 20, 712 },
        { 9, 5, 20, 712 },
        { 9, 8, 30, 691 },
        { 11, 6, 10, 5487 },
        { 11, 6, 16, 1066 },
        { 11, 34, 20, 768 },
    }) do
        local classID, race, level, spell = unpack(case)
        local found
        for _, quest in pairs(addon.QuestData.quests) do
            local allowed = not quest.races
            for _, id in ipairs(quest.races or {}) do
                allowed = allowed or id == race
            end
            if quest.class == classID and allowed and quest.minimum <= level and quest.recommend then
                for _, id in ipairs(quest.goal or quest.spells or {}) do
                    found = found or id == spell
                end
            end
        end
        assert(found, ("class %d race %d: no quest for spell %d"):format(classID, race, spell))
    end
end)
