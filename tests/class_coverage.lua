-- No class or build of a Horde member is left without support: every talent
-- tree is recognized and scored with its own role, has a name and can be
-- chosen by hand, and every class has its weapons, trainer list and quests.
local addon, _, equal, test = ...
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

test("few talents or none never give a class a role it does not play", function()
    local physical, caster = { 1, 2, 3, 4 }, { 5, 8, 9 }
    -- 1 Strength, 2 Agility, 4 Intellect: the client names the stat of the
    -- specialization it shows, also when that is not the one in play.
    for _, role in ipairs({ "DAMAGER", false }) do
        for _, primary in ipairs({ 1, 2, 4, false }) do
            local function scale(classID, talents)
                local result = context(classID, talents or {}, { role = role or nil }, primary or nil)
                return result.scale, result.primaryStat
            end
            for _, classID in ipairs(physical) do
                local kind, stat = scale(classID)
                equal(kind, "physical")
                assert(stat ~= "intellect")
            end
            for _, classID in ipairs(caster) do
                local kind, stat = scale(classID)
                equal(kind, "caster")
                equal(stat, "intellect")
            end
            -- Shaman and Druid: the first point says which damage.
            equal(scale(7, { { spellID = 17364, rank = 1 } }), "physical")
            equal(scale(7, { { spellID = 16166, rank = 1 } }), "caster")
            equal(scale(11, { { spellID = 17007, rank = 1 } }), "physical")
            equal(scale(11, { { spellID = 24858, rank = 1 } }), "caster")
        end
    end
    -- Without talents the client decides for the classes with two kinds.
    equal(context(7, {}, { role = "DAMAGER" }, 4).scale, "caster")
    equal(context(7, {}, { role = "DAMAGER" }, 2).scale, "physical")
    equal(context(11, {}, { role = "DAMAGER" }, 4).scale, "caster")
    for _, classID in ipairs(classes) do
        equal(context(classID, {}, { role = "HEALER" }, 4).scale, "HEALER")
    end
end)

test("a Paladin who deals damage is never named Magico", function()
    local member = { classID = 2, level = 51 }
    -- Holy points with the damage role, one Retribution point, talents of
    -- the tree without a weight of their own.
    local cases = {
        { {}, "physical" },
        { { { spellID = 20216, rank = 5 } }, "physical" },
        { { { spellID = 20117, rank = 2 } }, "physical" },
        { { { spellID = 9452, rank = 3 } }, "retribution" },
    }
    for _, case in ipairs(cases) do
        local profile = {
            combat = { role = "DAMAGER", primary = 4 },
            talents = { values = case[1] },
            buildStatus = "committed",
        }
        equal(Upgrade.context(member, profile, 4, false).scale, case[2])
        local label = addon.UpgradeView.buildLabel(member, Upgrade.resolveBuild(member, profile))
        assert(label == L.upgradeModes.physical or label == L.upgradeManualModelNames.retribution, label)
    end
end)

test("no class is advised armor two kinds lighter, nor cloth for a build that strikes", function()
    -- Armor kinds (1 cloth, 2 leather, 3 mail, 4 plate) advised at 39 and 60.
    local expected = {
        [1] = { physical = { "23", "34" }, TANK = { "23", "34" } },
        [2] = { physical = { "23", "34" }, HEALER = { "23", "34" }, TANK = { "23", "34" } },
        [3] = { physical = { "2", "23" } },
        [4] = { physical = { "2", "2" } },
        [5] = { caster = { "1", "1" }, HEALER = { "1", "1" } },
        [7] = { physical = { "2", "23" }, caster = { "12", "23" }, HEALER = { "12", "23" } },
        [8] = { caster = { "1", "1" } },
        [9] = { caster = { "1", "1" } },
        [11] = { physical = { "2", "2" }, caster = { "12", "12" }, HEALER = { "12", "12" } },
    }
    for classID, modes in pairs(expected) do
        for mode, kinds in pairs(modes) do
            for index, level in ipairs({ 39, 60 }) do
                local loadout =
                    assert(Upgrade.manualContext({ classID = classID, level = level }, "generic:" .. mode))
                local advised = ""
                for kind = 1, 4 do
                    local item = { armor = true, invType = "INVTYPE_CHEST", subclass = kind }
                    advised = advised .. (Upgrade.recommendsArmor(item, loadout) and kind or "")
                end
                equal(advised, kinds[index])
                -- Cloaks are cloth for everyone.
                local cloak = { armor = true, invType = "INVTYPE_CLOAK", subclass = 1 }
                equal(Upgrade.recommendsArmor(cloak, loadout), true)
            end
        end
    end
end)

-- What the class guides say of weapons and hit, in the scores.
local function weapon(id, invType, subclass, speed, dps)
    return {
        id = id,
        identity = "weapon" .. id,
        name = "Weapon " .. id,
        invType = invType,
        class = 2,
        subclass = subclass,
        weapon = true,
        eligible = true,
        minLevel = 1,
        unique = false,
        observedAt = 1800000000,
        speed = speed,
        itemLevel = 60,
        stats = { weaponDps = dps },
    }
end

local function gain(item, worn, scoring)
    return assert(Upgrade.compare(item, worn, scoring))
end

test("between weapons of equal damage per second a recognized build prefers the slower", function()
    local slow = weapon(1, "INVTYPE_2HWEAPON", 1, 3.8, 50)
    local fast = weapon(2, "INVTYPE_2HWEAPON", 1, 2.4, 50)
    local worn = { MainHandSlot = fast, SecondaryHandSlot = false }
    for _, key in ipairs({ "warriorArms", "retribution", "shamanEnhancement" }) do
        local classID = key == "warriorArms" and 1 or key == "retribution" and 2 or 7
        local scoring = Upgrade.manualContext({ classID = classID, level = 60 }, "model:" .. key)
        local result = gain(slow, worn, scoring)
        assert(result.delta > 0 and result.changes.weaponHit.points > 0, key)
        assert(result.explanationConsistent, key)
        -- Damage per second still comes first.
        assert(gain(weapon(3, "INVTYPE_2HWEAPON", 1, 3.8, 25), worn, scoring).delta < 0, key)
        -- At the speed the weights were made with, the value is the weight.
        local usual = weapon(4, "INVTYPE_2HWEAPON", 1, 3.5, 50)
        local bare = gain(usual, { MainHandSlot = false, SecondaryHandSlot = false }, scoring)
        assert(math.abs(bare.delta - 50 * scoring.weights.weaponDps) < 1e-6, key)
    end
    -- Forms swing at their own speed, and a Hunter shoots.
    for _, key in ipairs({ "11:feralCat", "11:feralBear", "3:hunterBeast" }) do
        local classID, id = key:match("^(%d+):(%w+)$")
        local scoring = Upgrade.manualContext({ classID = tonumber(classID), level = 60 }, "model:" .. id)
        equal(scoring.weaponSpeed, nil)
    end
end)

test("the off hand counts what the simulations measure, less without its talent", function()
    for _, row in ipairs({
        { 1, "warriorFury", 23881, 23584, 5, 1.33 },
        { 4, "rogueCombat", 13750, 13715, 2, 1.47 },
        { 4, "rogueAssassination", 399956, 13715, 2, 2.08 },
        { 4, "rogueSubtlety", 14185, 13715, 2, 1.14 },
    }) do
        local classID, model, spell, training, ranks, weight = unpack(row)
        local worn =
            { MainHandSlot = weapon(1, "INVTYPE_WEAPONMAINHAND", 7, 2.6, 40), SecondaryHandSlot = false }
        local off = weapon(2, "INVTYPE_WEAPONOFFHAND", 7, 1.8, 40)
        local function value(talents)
            local scoring = Upgrade.context({ classID = classID, level = 60 }, {
                combat = { role = "DAMAGER" },
                talents = { values = talents },
                buildStatus = "committed",
            }, nil, true)
            equal(scoring.modelId, model)
            return gain(off, worn, scoring).delta
        end
        local trained = value({ { spellID = spell, rank = 5 }, { spellID = training, rank = ranks } })
        assert(math.abs(trained - 40 * weight) < 1e-6, model)
        assert(value({ { spellID = spell, rank = 5 } }) < trained, model)
    end
end)

test("the talents for a type of weapon count for the weapons of that type", function()
    local function value(classID, talent, spell, subclass, invType)
        local scoring = Upgrade.context({ classID = classID, level = 60 }, {
            combat = { role = "DAMAGER" },
            talents = { values = { { spellID = spell, rank = 5 }, { spellID = talent, rank = 5 } } },
            buildStatus = "committed",
        }, nil, false)
        local result = gain(
            weapon(9, invType, subclass, 2.6, 40),
            { MainHandSlot = false, SecondaryHandSlot = false },
            scoring
        )
        assert(result.explanationConsistent)
        return result.changes.weaponTalent and result.changes.weaponTalent.points or 0
    end
    local two, one = "INVTYPE_2HWEAPON", "INVTYPE_WEAPON"
    local axe, mace, sword =
        value(1, 1290261, 12294, 1, two), value(1, 1290261, 12294, 5, two), value(1, 1290261, 12294, 8, two)
    assert(axe > mace and mace > sword and sword > 0)
    equal(value(4, 13960, 13750, 15, one), 60)
    equal(value(4, 13960, 13750, 7, one), 48)
    -- A Warrior talent says nothing of a Rogue.
    equal(value(4, 1290261, 13750, 7, one), 0)
    assert(L.upgradeStats.weaponTalent and L.upgradeStats.weaponHit)
end)

test("hit stops counting sooner while levelling and Shadow Focus lowers what is needed", function()
    local ring = {
        id = 5,
        identity = "ring5",
        name = "Ring",
        invType = "INVTYPE_FINGER",
        itemLevel = 50,
        eligible = true,
        minLevel = 1,
        unique = false,
        observedAt = 1800000000,
        stats = { hit = 10 },
    }
    local worn = { Finger0Slot = false, Finger1Slot = false }
    local function value(classID, level, talents, state)
        local scoring = Upgrade.context({ classID = classID, level = level }, {
            combat = { role = "DAMAGER" },
            talents = { values = talents },
            buildStatus = "committed",
        }, nil, false)
        Upgrade.applyCombatState(scoring, state, { hit = 0.1, expertise = 0.1 })
        local result = Upgrade.compare(ring, worn, scoring)
        return result and result.delta or 0 -- nothing to compare without a value
    end
    local arms, shadow = { { spellID = 12294, rank = 5 } }, { { spellID = 15473, rank = 5 } }
    assert(value(1, 60, arms, { hit = { melee = 6 } }) > 0)
    equal(value(1, 51, arms, { hit = { melee = 6 } }), 0)
    assert(value(1, 51, arms, { hit = { melee = 4 } }) > 0)
    equal(value(5, 51, shadow, { hit = { spell = 6 } }), 0)
    assert(value(5, 60, shadow, { hit = { spell = 13 } }) > 0)
    shadow[2] = { spellID = 15260, rank = 5 }
    equal(value(5, 60, shadow, { hit = { spell = 13 } }), 0)
    -- The guide shows the same caps.
    local _, _, caps = addon.ClassGuide.stats(1, "warriorArms", 51)
    equal(caps.hit, 6)
    _, _, caps = addon.ClassGuide.stats(1, "warriorArms", 60)
    equal(caps.hit, 8)
end)
