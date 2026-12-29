local addon, World, equal, test = ...
addon.Upgrade.keepsEvidence = true
local Upgrade = addon.Upgrade

local function gear(id, slot, stats)
    return {
        id = id,
        identity = tostring(id),
        invType = slot,
        stats = stats or {},
        eligible = true,
        minLevel = 1,
        unique = false,
        observedAt = 1800000000,
        itemLevel = id,
        weapon = slot == "INVTYPE_WEAPON" or slot == "INVTYPE_2HWEAPON",
    }
end

test("Forever Arms: an out-of-range two-handed talent rank does not increase item score", function()
    local member = { classID = 1, level = 60 }
    local candidate = gear(88, "INVTYPE_2HWEAPON", { weaponDps = 12 })
    local oneHanded = gear(89, "INVTYPE_WEAPON", { weaponDps = 12 })
    local baseline = {
        MainHandSlot = gear(3, "INVTYPE_WEAPON", { weaponDps = 10 }),
        SecondaryHandSlot = false,
    }
    local profile = { combat = { role = "DAMAGER", primary = 1 }, talents = { values = {} } }
    local function compare(item, rank)
        -- Another Arms talent keeps the specialization the same at any rank.
        profile.talents.values = {
            { spellID = 12282, rank = 5 },
            rank and {
                nodeID = 105948,
                entryID = 130678,
                spellID = 12163,
                rank = rank,
            } or nil,
        }
        local context = Upgrade.context(member, profile, 1)
        return assert(Upgrade.compare(item, baseline, context)), context
    end
    local absent = compare(candidate)
    -- Arms weapon DPS weight 8.35 × candidate DPS 12 × the verified 2%, 4%, 6%.
    for rank = 1, 3 do
        local valid = compare(candidate, rank)
        assert(math.abs(valid.delta - absent.delta - 8.35 * 12 * 0.02 * rank) < 1e-8)
    end
    local noOneHandBonus = compare(oneHanded)
    equal(compare(oneHanded, 3).delta, noOneHandBonus.delta)
    for _, rank in ipairs({ 4, 5, 1.5, 0 }) do
        local invalid, context = compare(candidate, rank)
        equal(invalid.delta, absent.delta)
        equal(context.inferred, true)
    end
end)

test("Forever Arms: a foreign two-handed talent cannot inflate another class's comparison", function()
    local candidate = gear(2701, "INVTYPE_2HWEAPON", { weaponDps = 12 })
    local equipped = {
        MainHandSlot = gear(2702, "INVTYPE_WEAPON", { weaponDps = 10 }),
        SecondaryHandSlot = false,
    }
    -- Synthetic generic physical comparison with a known primary stat,
    -- so the invalid talent is the only uncertainty.
    local member = { classID = 7, level = 60 }
    local profile = { combat = { role = "DAMAGER", primary = 2 }, talents = { values = {} } }
    local clean = assert(Upgrade.compare(candidate, equipped, Upgrade.context(member, profile, 1)))
    profile.talents.values = { { spellID = 12163, rank = 3 } }
    local context = Upgrade.context(member, profile, 1)
    local foreign = assert(Upgrade.compare(candidate, equipped, context))
    equal(foreign.deltaRaw, clean.deltaRaw)
    equal(context.inferred, true)
end)

test("Forever tank comparisons do not multiply gear by old aura and flat parry talents", function()
    local baseline = { ChestSlot = gear(2701, "INVTYPE_CHEST", { armor = 100, stamina = 20, parry = 10 }) }
    local armor = gear(2702, "INVTYPE_CHEST", { armor = 114, stamina = 19, parry = 10 })
    local parry = gear(2703, "INVTYPE_CHEST", { armor = 100, stamina = 20, parry = 20 })
    local function compare(item, classID, spellID, rank)
        local context = Upgrade.context({ classID = classID, level = 60 }, {
            combat = { role = "TANK" },
            talents = { values = spellID and { { spellID = spellID, rank = rank } } or {} },
            buildStatus = "committed",
        })
        return assert(Upgrade.compare(item, baseline, context))
    end
    local paladin = compare(armor, 2)
    assert(paladin.delta < 0 and not Upgrade.isRecommendation(paladin))
    local obsolete = compare(armor, 2, 20138, 5)
    equal(obsolete.deltaRaw, paladin.deltaRaw)
    assert(not Upgrade.isRecommendation(obsolete))
    -- Engine 6 models the actual Toughness (20143): +2% item armor per rank,
    -- so 14 armor × 0.085 × 1.10 replaces 14 × 0.085 and the stamina loss stays.
    local toughness = compare(armor, 2, 20143, 5)
    assert(math.abs(toughness.deltaRaw - (paladin.deltaRaw + 14 * 0.085 * 0.1)) < 1e-9)
    assert(not Upgrade.isRecommendation(toughness))
    local warrior = compare(parry, 1)
    local deflection = compare(parry, 1, 16462, 5)
    equal(deflection.changes.parry.points, warrior.changes.parry.points)
    equal(deflection.deltaRaw, warrior.deltaRaw)
    -- Engine 6 weights parry per rating point at level 60, so the level-60
    -- change is not rating-partial; Deflection must leave that verdict alone.
    equal(deflection.ratingPartial, warrior.ratingPartial)
    equal(Upgrade.isRecommendation(deflection), Upgrade.isRecommendation(warrior))
end)

test("Forever Fury: the Rogue off-hand talent never modifies a Warrior comparison", function()
    local main = gear(35, "INVTYPE_WEAPONMAINHAND", { weaponDps = 10 })
    local off = gear(36, "INVTYPE_WEAPONOFFHAND", { weaponDps = 8 })
    local mainUpgrade = gear(37, "INVTYPE_WEAPONMAINHAND", { weaponDps = 12 })
    local offUpgrade = gear(38, "INVTYPE_WEAPONOFFHAND", { weaponDps = 12 })
    main.weapon, off.weapon, mainUpgrade.weapon, offUpgrade.weapon = true, true, true, true
    local equipment = { MainHandSlot = main, SecondaryHandSlot = off }
    local rogueTalent = { nodeID = 113635, entryID = 141297, spellID = 13715, rank = 2 }
    local warriorTalent = { nodeID = 105933, entryID = 130663, spellID = 23584, rank = 5 }
    local function compare(item, classID, talent, status)
        -- A Fury talent keeps the Warrior's weights the same in every case.
        local filler = classID == 1 and { spellID = 12319, rank = 5 } or nil
        local context = Upgrade.context({ classID = classID, level = 60 }, {
            combat = { role = "DAMAGER", primary = classID == 1 and 1 or 2 },
            talents = { values = filler and { filler, talent } or { talent } },
            buildStatus = status,
        }, nil, true)
        return assert(Upgrade.compare(item, equipment, context)), context
    end
    local absent = compare(offUpgrade, 1)
    local wrong, uncertain = compare(offUpgrade, 1, rogueTalent)
    equal(wrong.delta, absent.delta)
    equal(uncertain.inferred, true)
    -- Engine 6 models the Warrior's own Dual Wield Specialization (23584):
    -- +5% off-hand damage per rank on top of the half-weight off-hand swing.
    local warrior = compare(offUpgrade, 1, warriorTalent)
    assert(math.abs(warrior.delta - absent.delta * 1.25) < 1e-9)
    equal(
        compare(offUpgrade, 1, rogueTalent, "unverified-remote").delta,
        compare(offUpgrade, 1, nil, "unverified-remote").delta
    )
    local rogue = compare(offUpgrade, 4)
    local rankTwo = compare(offUpgrade, 4, rogueTalent)
    assert(rankTwo.delta > rogue.delta)
    rogueTalent.rank = 1
    local rankOne = compare(offUpgrade, 4, rogueTalent)
    assert(rankOne.delta > rogue.delta and rankTwo.delta > rankOne.delta)
    equal(compare(mainUpgrade, 4, rogueTalent).delta, compare(mainUpgrade, 4).delta)
    for _, rank in ipairs({ 3, 5, 0, 1.5 }) do
        rogueTalent.rank = rank
        local result, context = compare(offUpgrade, 4, rogueTalent)
        equal(result.delta, rogue.delta)
        equal(context.inferred, true)
    end
    rogueTalent.rank = 2
    equal(compare(offUpgrade, 4, rogueTalent, "pending").delta, rogue.delta)
    equal(compare(offUpgrade, 4, rogueTalent, "unverified-remote").delta, rogue.delta)
end)

local function itemAPI(core, items)
    local api = core.platform.api
    local function configured(value)
        local id, variant = addon.Order.item(value)
        return items[variant] or items[type(value) == "number" and value or id]
    end
    api.Enum.ItemClass = { Armor = 4, Weapon = 2 }
    api.Enum.ItemArmorSubclass = { Generic = 0 }
    api.Enum.ItemWeaponSubclass = { Sword1H = 7 }
    api.Enum.ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3 }
    api.Enum.TooltipDataLineType =
        { None = 0, ItemSpellTriggerOnEquip = 45, UsageRequirement = 43, ErrorLine = 41 }
    api.Enum.TooltipDataUsageRequirementType = { Level = 5 }
    api.ARMOR_TEMPLATE, api.DPS_TEMPLATE, api.SPEED = "%s Armatura", "(%s danni al secondo)", "Velocità"
    api.C_Item = {
        GetItemInfo = function(query)
            local item = configured(query)
            if item then
                return item.name,
                    item.link,
                    2,
                    item.level,
                    item.required or 1,
                    nil,
                    nil,
                    1,
                    item.slot,
                    nil,
                    nil,
                    item.class or 4,
                    item.subclass or 1,
                    item.bind or 2,
                    nil,
                    item.set
            end
        end,
        GetItemStats = function(query)
            local item = configured(query)
            return item and item.stats
        end,
        GetItemUniquenessByID = function(query)
            local item = configured(query)
            if item and item.uniqueness then
                local u = item.uniqueness
                return u.unique, nil, u.limit, u.category
            end
            return false
        end,
        RequestLoadItemDataByID = function(id)
            core.testRequestedItem = id
        end,
    }
    api.C_TooltipInfo = {
        GetHyperlink = function(link)
            local item = configured(link)
            return item and { lines = item.lines or { { type = 0 } } }
        end,
    }
    api.C_PlayerInfo = {
        CanUseItem = function(id)
            return items[id] ~= nil and not items[id].blocked
        end,
    }
end

local function entry(id, level, stat, options)
    options = options or {}
    options.name, options.link, options.level = "Fixture " .. id, World.itemLink(id), level
    options.stats, options.slot = stat, options.slot or "INVTYPE_CHEST"
    return options
end

test("reader normalizes aliases without summing and separates block units", function()
    local world = World.new()
    local core = world:connect(world:player("StatReader", 1))
    itemAPI(core, {
        [10] = entry(10, 30, { STRENGTH = 10 }),
        [11] = entry(11, 30, {
            STRENGTH = 10,
            ITEM_MOD_STRENGTH_SHORT = 10,
            ITEM_MOD_BLOCK_RATING_SHORT = 4,
            ITEM_MOD_BLOCK_VALUE_SHORT = 90,
            ITEM_MOD_HIT_RATING_SHORT = 6,
            HIT_PERCENT = 2,
            DEFENSE_SKILL = 5,
            DEFENSE_SKILL_RATING = 8,
        }),
        [12] = entry(12, 30, { BLOCK_RATING = 4, HIT_RATING = 6, DEFENSE_SKILL_RATING = 8, STRENGTH = 10 }),
        [13] = entry(13, 30, { BLOCK_VALUE = 90 }),
    })
    local reader = addon.UpgradeReader
    local candidate = assert(reader.item(core.platform, "11"))
    local baseline = assert(reader.item(core.platform, "12"))
    equal(candidate.stats.strength, 10)
    equal(candidate.statData.strength.aliases.ITEM_MOD_STRENGTH_SHORT, 10)
    equal(candidate.statData.strength.source, "C_Item.GetItemStats")
    equal(candidate.statData.blockRating.unit, "rating")
    equal(candidate.statData.blockValue.unit, "points")
    equal(candidate.statData.blockValue.value, 90)
    -- Engine 6: block rating keeps its own score key and block value is scored.
    equal(candidate.stats.block, nil)
    equal(candidate.stats.blockRating, 4)
    equal(candidate.stats.blockValue, 90)
    equal(candidate.stats.hit, 6)
    equal(candidate.statData.hitRating.unit, "rating")
    equal(candidate.stats.defense, 8)
    equal(candidate.partial, true)
    local valueOnly = assert(reader.item(core.platform, "13"))
    equal(valueOnly.stats.blockRating, nil)
    equal(valueOnly.stats.blockValue, 90)
    equal(valueOnly.partial, false)
    candidate.eligible, baseline.eligible = true, true
    local context = Upgrade.context({ classID = 1, level = 40 }, { combat = { role = "TANK" } })
    local result = assert(Upgrade.compare(candidate, { ChestSlot = baseline }, context))
    -- Only the 90 block value differs (Protection Warrior weight 0.9); the
    -- unknown HIT_PERCENT and DEFENSE_SKILL keys keep the result partial.
    assert(math.abs(result.delta - 90 * 0.9) < 1e-9)
    equal(result.partial, true)
    equal(result.deltaPartial, true)
    equal(Upgrade.isRecommendation(result), false)
end)

test("reader excludes conflicting aliases even when tooltip offers a fallback", function()
    local world = World.new()
    local core = world:connect(world:player("ConflictReader", 1))
    itemAPI(core, {
        -- Engine 6 keeps SPELL_DAMAGE_DONE as its own stat, so the alias
        -- conflict uses two spellings of SPELL_POWER.
        [10] = entry(10, 30, {
            SPELL_POWER = 4,
            ITEM_MOD_SPELL_POWER_SHORT = 8,
            SPELL_DAMAGE_DONE = 8,
            ARMOR = 20,
            RESISTANCE0_NAME = 30,
        }, { lines = { { type = 0, leftText = "40 Armatura" } } }),
        [11] = entry(11, 30, { SPELL_POWER = 0, SPELL_DAMAGE_DONE = 0 }, {
            lines = { { type = 0, leftText = "40 Armatura" } },
        }),
    })
    local reader = addon.UpgradeReader
    local conflict = assert(reader.item(core.platform, "10"))
    equal(conflict.statData.spellPower.state, "conflict")
    equal(conflict.statData.spellPower.value, nil)
    equal(conflict.statData.spellPower.aliases.ITEM_MOD_SPELL_POWER_SHORT, 8)
    equal(conflict.stats.spellPower, nil)
    equal(conflict.stats.spellDamage, 8)
    equal(conflict.stats.armor, nil)
    equal(conflict.statData.armor.state, "conflict")
    equal(conflict.partial, true)
    local known = assert(reader.item(core.platform, "11"))
    equal(known.stats.spellPower, 0)
    equal(known.statData.spellPower.state, "known")
    equal(known.stats.armor, 40)
    equal(known.statData.armor.source, "C_TooltipInfo.GetHyperlink")
    equal(known.statData.hitRating, nil)
end)

test("U17 requires explicit general power before suggesting healing upgrades", function()
    local world = World.new()
    local player = world:player("CasterStatEvidence", 1)
    player.classID, player.level = 5, 60
    player.combatRole, player.talentGroup = "HEALER", 1
    player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
    local core = world:connect(player)
    core.platform.api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Fixture healer", nil, nil, "HEALER", 4
    end
    world:step(4)
    local items = {
        [1001] = entry(1001, 50, {}, { subclass = 1 }),
        [1002] = entry(1002, 50, { ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 20 }, { subclass = 1 }),
        [1003] = entry(1003, 50, { ITEM_MOD_SPELL_POWER_SHORT = 20 }, { subclass = 1 }),
        [1004] = entry(1004, 50, { UNCONFIRMED_SCHOOL_STAT = 20 }, { subclass = 1 }),
        [1005] = entry(1005, 50, { UNCONFIRMED_SCHOOL_STAT = 20, INTELLECT = 5 }, { subclass = 1 }),
        [1006] = entry(1006, 50, { SPELL_POWER = 20, SPELL_DAMAGE_DONE = 20 }, { subclass = 1 }),
        [1007] = entry(1007, 50, { SPELL_DAMAGE_DONE = 0, HEALING_DONE = 20 }, { subclass = 1 }),
        [1008] = entry(1008, 50, { SPELL_POWER = 25 }, { subclass = 1 }),
        [1009] = entry(1009, 50, { SPELL_POWER = 25, SPELL_DAMAGE_DONE = 20 }, { subclass = 1 }),
    }
    itemAPI(core, items)
    local profile, at = core.profiles:localProfile(player.guid), core.platform:serverTime()
    profile.equipment = { ChestSlot = { id = 1001, link = items[1001].link, observedAt = at } }
    core.upgrades:dirty(true)
    -- Engine 6 keeps SPELL_DAMAGE_DONE apart from general spell power, so
    -- damage-only spell power has no healing value at all (not a partial one).
    local _, damageReason = core.upgrades:compare(1002)
    equal(damageReason, "upgradeNotComparable")
    local unified = assert(core.upgrades:compare(1003))
    equal(unified.scale, "HEALER")
    equal(unified.changes.spellPower.delta, 20)
    equal(unified.healingPowerPartial, false)
    equal(Upgrade.isRecommendation(unified), true)
    local _, reason = core.upgrades:compare(1004)
    equal(reason, "upgradeNotComparable")
    local unknown = assert(core.upgrades:compare(1005))
    local caster = assert(core.upgrades:compare(1002, nil, "caster"))
    equal(caster.healingPowerPartial, false)
    equal(caster.changes.spellPower, nil)
    equal(caster.changes.spellDamage.delta, 20)
    equal(unknown.deltaPartial, true)
    equal(Upgrade.isRecommendation(unknown), false)
    local function suggestion(id)
        core.private:record().bags = { observedAt = at, containers = { { slots = { { id = id } } } } }
        return addon.UpgradeSuggestions.inventory(core.upgrades, nil, core.platform:time()).rows[1]
    end
    equal(suggestion(1002), nil)
    equal(suggestion(1003).id, 1003)
    equal(suggestion(1005), nil)
    equal(suggestion(1006).id, 1006)
    equal(assert(core.upgrades:compare(1006)).changes.spellPower.delta, 20)
    equal(suggestion(1007).id, 1007)
    -- General power 25 counts; the separate spell damage 20 adds nothing for a healer.
    local mixed = assert(core.upgrades:compare(1009))
    equal(mixed.changes.spellPower.delta, 25)
    equal(mixed.deltaRaw, assert(core.upgrades:compare(1008)).deltaRaw)
    equal(suggestion(1009).id, 1009)
    profile.equipment.ChestSlot = { id = 1002, link = items[1002].link, observedAt = at }
    core.upgrades:dirty(true)
    local replaced = assert(core.upgrades:compare(1008))
    assert(replaced.deltaRaw > 0 and not replaced.healingPowerPartial)
    equal(suggestion(1008).id, 1008)
end)

test("U17 keeps school-only equipment out of Mage automatic advice, unlike general spell power", function()
    local world = World.new()
    local player = world:player("MageFireFrostBoundary", 1)
    player.classID, player.level = 8, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
    local core = world:connect(player)
    core.platform.api.GetBuildInfo = function()
        return "1.60.1", "71346"
    end
    core.platform.api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Mage fixture", nil, nil, "DAMAGER", 4
    end
    world:step(4)
    local items = {
        [1201] = entry(1201, 50, { INTELLECT = 10 }, { subclass = 1 }),
        [1202] = entry(1202, 50, { INTELLECT = 15, ITEM_MOD_FROST_DAMAGE_DONE_SHORT = 20 }, { subclass = 1 }),
        [1203] = entry(1203, 50, { INTELLECT = 15, ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = 20 }, { subclass = 1 }),
        [1204] = entry(1204, 50, { INTELLECT = 15, ITEM_MOD_SPELL_POWER_SHORT = 20 }, { subclass = 1 }),
        [1205] = entry(1205, 50, { ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = 20 }, { subclass = 1 }),
    }
    itemAPI(core, items)
    local profile, at = core.profiles:localProfile(player.guid), core.platform:serverTime()
    profile.equipment = { ChestSlot = { id = 1201, link = items[1201].link, observedAt = at } }
    local service = core.upgrades
    for _, id in ipairs({ 1202, 1203 }) do
        -- Versioned labels, synthetic API return values; those are not native API evidence.
        local view = assert(service:compare(id))
        equal(view.deltaPartial, true)
        equal(view.changes.spellPower, nil)
        equal(Upgrade.isRecommendation(view), false)
    end
    local general = assert(service:compare(1204))
    equal(general.changes.spellPower.delta, 20)
    equal(Upgrade.isRecommendation(general), true)
    core.private:record().bags = {
        observedAt = at,
        containers = { { slots = { { id = 1202 }, { id = 1203 }, { id = 1204 } } } },
    }
    local rows = addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
    equal(#rows, 1)
    equal(rows[1].id, 1204)
    profile.equipment.ChestSlot = { id = 1205, link = items[1205].link, observedAt = at }
    service:dirty(true)
    local replacement = assert(service:compare(1204))
    equal(replacement.deltaPartial, true)
    equal(Upgrade.isRecommendation(replacement), false)
end)

test("U17 Arcane Mind changes Intellect advice without converting mana or spell damage", function()
    local world = World.new()
    local player = world:player("MageArcaneMind", 1)
    player.classID, player.level = 8, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    local node = { ID = 105800, activeRank = 2, activeEntry = { entryID = 130529 } }
    player.talentConfigs = { { nodeIDs = { 105800 }, nodes = { [105800] = node } } }
    local core = world:connect(player)
    local api, build, version = core.platform.api, "71346", "1.60.1"
    api.GetBuildInfo = function()
        return version, build
    end
    api.C_Traits.GetEntryInfo = function(_, id)
        return id == 130529 and { definitionID = 135330 } or nil
    end
    api.C_Traits.GetDefinitionInfo = function(id)
        return id == 135330 and { spellID = 11232 } or nil
    end
    api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Mage fixture", nil, nil, "DAMAGER", 4
    end
    world:step(4)
    local items = {
        [1206] = entry(1206, 50, { INTELLECT = 10 }, { subclass = 1 }),
        [1207] = entry(1207, 50, { INTELLECT = 110 }, { subclass = 1 }),
        [1208] = entry(1208, 50, { INTELLECT = 10, ITEM_MOD_SPELL_POWER_SHORT = 45 }, { subclass = 1 }),
    }
    itemAPI(core, items)
    local profile, at = core.profiles:localProfile(player.guid), core.platform:serverTime()
    profile.equipment = { ChestSlot = { id = 1206, link = items[1206].link, observedAt = at } }
    core.private:record().bags =
        { observedAt = at, containers = { { slots = { { id = 1207 }, { id = 1208 } } } } }
    local service = core.upgrades
    local function verify(ratio, delta, first)
        local result = assert(service:compare(1207))
        equal(result.arcaneMindIntellectRatio, ratio)
        equal(result.changes.intellect.delta, 100)
        equal(result.changes.mana, nil)
        equal(result.changes.spellPower, nil)
        assert(math.abs(result.deltaRaw - delta) < 1e-8, tostring(result.deltaRaw))
        assert(math.abs(assert(service:compare(1208)).deltaRaw - 45) < 1e-8)
        local rows = addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
        equal(addon.UpgradeSuggestions.merge(rows)[1].id, first)
    end
    -- Two ranks are no build yet: the Mage Intellect weight 0.42, 100 × 0.42 ×
    -- (1 + ratio) against 45 spell power. Five make an Arcane Mage (0.71).
    verify(0.04, 43.68, 1208)
    node.activeRank = 5
    core.profiles:markProfileDirty("talents")
    assert(not Upgrade.isRecommendation(assert(service:compare(1207))))
    world:step(1)
    verify(0.1, 78.1, 1207)
    equal(assert(service:compare(1207)).modelId, "mageArcane")
    equal(assert(service:compare(1207, nil, "caster")).arcaneMindIntellectRatio, nil)
    build = "71309"
    service:dirty(true)
    verify(nil, 71, 1207)
    -- A later build of the verified 1.60.1 client keeps the talent; another client does not.
    build = "71619"
    service:dirty(true)
    verify(0.1, 78.1, 1207)
    version = "1.60.2"
    service:dirty(true)
    verify(nil, 71, 1207)
end)

test("U19 Spiritual Guidance values item Spirit differently for healing and damage", function()
    local world = World.new()
    local player = world:player("PriestGuidance", 1)
    player.classID, player.level = 5, 60
    player.combatRole, player.talentGroup = "HEALER", 1
    local node = { ID = 105853, activeRank = 1, activeEntry = { entryID = 130582 } }
    player.talentConfigs = { { nodeIDs = { 105853 }, nodes = { [105853] = node } } }
    local core = world:connect(player)
    local api, build, role = core.platform.api, "71346", "HEALER"
    api.GetBuildInfo = function()
        return "1.60.1", build
    end
    api.C_Traits.GetEntryInfo = function(_, id)
        return id == 130582 and { definitionID = 135383 } or nil
    end
    api.C_Traits.GetDefinitionInfo = function(id)
        return id == 135383 and { spellID = 14901 } or nil
    end
    api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Priest fixture", nil, nil, role, 4
    end
    world:step(4)
    local items = {
        [1217] = entry(1217, 50, { SPIRIT = 10 }, { subclass = 1 }),
        [1218] = entry(1218, 50, { SPIRIT = 30 }, { subclass = 1 }),
        [1219] = entry(1219, 50, { SPIRIT = 10, HEALING_DONE = 11 }, { subclass = 1 }),
        [1220] = entry(1220, 50, { SPIRIT = 10, ITEM_MOD_SPELL_POWER_SHORT = 9 }, { subclass = 1 }),
    }
    itemAPI(core, items)
    local profile, at = core.profiles:localProfile(player.guid), core.platform:serverTime()
    profile.equipment = { ChestSlot = { id = 1217, link = items[1217].link, observedAt = at } }
    core.private:record().bags =
        { observedAt = at, containers = { { slots = { { id = 1218 }, { id = 1219 }, { id = 1220 } } } } }
    local service = core.upgrades
    local function verify(ratio, delta, first)
        local result = assert(service:compare(1218))
        equal(result.spiritualGuidanceRatio, ratio)
        equal(result.changes.spirit.delta, 20)
        equal(result.changes.spellPower, nil)
        assert(math.abs(result.deltaRaw - delta) < 1e-8, tostring(result.deltaRaw))
        local rows = addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
        equal(addon.UpgradeSuggestions.merge(rows)[1].id, first)
    end
    -- Engine 6 Priest Spirit weight 0.4 (healing and damage); 20 Spirit plus
    -- the Guidance share against 11 healing (1219) and 9 spell power (1220).
    verify(0.05, 9, 1219)
    node.activeRank = 5
    core.profiles:markProfileDirty("talents")
    assert(not Upgrade.isRecommendation(assert(service:compare(1218))))
    world:step(1)
    verify(0.25, 10.6, 1219)
    equal(assert(service:compare(1218, nil, "HEALER")).spiritualGuidanceRatio, nil)
    role = "DAMAGER"
    core.profiles:markProfileDirty("talents")
    world:step(1)
    verify(0.08, 9.6, 1218)
    build = "71309"
    service:dirty(true)
    verify(nil, 8, 1220)
    build, node.activeRank = "71346", 2
    core.profiles:markProfileDirty("talents")
    world:step(1)
    verify(0.03, 8.6, 1220)
end)

test(
    "U19 records Improved Mind Flay ranks without treating the disputed effect as global Shadow power",
    function()
        local world = World.new()
        local player = world:player("PriestMindFlay", 1)
        player.classID, player.level = 5, 60
        player.combatRole, player.talentGroup = "DAMAGER", 1
        local node = { ID = 105825, activeRank = 0, activeEntry = { entryID = 130554 } }
        player.talentConfigs = { { nodeIDs = { 105825 }, nodes = { [105825] = node } } }
        local core = world:connect(player)
        local api = core.platform.api
        api.GetBuildInfo = function()
            return "1.60.1", "71346"
        end
        api.C_Traits.GetEntryInfo = function(_, id)
            return id == 130554 and { definitionID = 135355 } or nil
        end
        api.C_Traits.GetDefinitionInfo = function(id)
            return id == 135355 and { spellID = 1225139 } or nil
        end
        api.C_SpecializationInfo.GetSpecializationInfo = function()
            return 1, "Shadow fixture", nil, nil, "DAMAGER", 4
        end
        world:step(4)
        local items = {
            [1209] = entry(1209, 50, { SPELL_POWER = 5, INTELLECT = 10 }, { subclass = 1 }),
            [1210] = entry(1210, 50, { SPELL_POWER = 25, INTELLECT = 10 }, { subclass = 1 }),
            [1211] = entry(1211, 50, { SPELL_POWER = 5, INTELLECT = 30 }, { subclass = 1 }),
        }
        itemAPI(core, items)
        local profile, at = core.profiles:localProfile(player.guid), core.platform:serverTime()
        profile.equipment = { ChestSlot = { id = 1209, link = items[1209].link, observedAt = at } }
        core.private:record().bags =
            { observedAt = at, containers = { { slots = { { id = 1210 }, { id = 1211 } } } } }
        local service = core.upgrades
        for rank = 0, 2 do
            if rank > 0 then
                node.activeRank = rank
                core.profiles:markProfileDirty("talents")
                local pending = assert(service:compare(1210))
                equal(#pending.context.buildIdentity.talents, 0)
                equal(Upgrade.isRecommendation(pending), false)
                world:step(1)
            end
            local compare = assert(service:compare(1210))
            local talent = compare.context.buildIdentity.talents[1]
            if rank == 0 then
                equal(talent, nil)
            else
                equal(talent.spellID, 1225139)
                equal(talent.entryID, 130554)
                equal(talent.rank, rank)
            end
            equal(compare.modelConfidence, "generic")
            equal(compare.changes.spellPower.delta, 20)
            assert(math.abs(compare.deltaRaw - 20) < 1e-8)
            local rows = addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
            local ordered = addon.UpgradeSuggestions.merge(rows)
            equal(ordered[1].id, 1210)
            equal(ordered[2].id, 1211)
        end
    end
)

local function seed(core, equipment, recipe)
    local guid, at = core.character, core.platform:serverTime()
    local profile = addon.Store.profile(core.db, core.identity.key, guid, true)
    profile.combat = { role = "DAMAGER", observedAt = at, skills = {} }
    profile.talents = { group = 1, values = {}, observedAt = at }
    profile.equipment = {
        ChestSlot = {
            id = equipment,
            link = World.itemLink(equipment),
            observedAt = at,
            linkObservedAt = at,
        },
    }
    if recipe then
        profile.professions = {
            observedAt = at,
            values = {
                {
                    slot = 1,
                    id = 197,
                    name = "Sartoria",
                    rank = 40,
                    maximum = 75,
                    observedAt = at,
                },
            },
        }
        profile.recipes = { [197] = { name = "Sartoria", values = recipe } }
    end
    return profile
end

test("same ID variants keep independent reader data and compare actual links", function()
    local world = World.new()
    local player = world:player("VariantReader", 1)
    player.classID, player.level = 1, 40
    local core = world:connect(player)
    world:step(4)
    local first, second = "item:50:0:0:0:0:0:0:101", "item:50:0:0:0:0:0:0:202"
    local a = entry(50, 20, { STRENGTH = 3 }, { required = 10 })
    local b = entry(50, 35, { STRENGTH = 12 }, { required = 30 })
    local base = entry(50, 12, { STRENGTH = 1 })
    a.link, b.link = "|H" .. first .. "|h[A]|h", "|H" .. second .. "|h[B]|h"
    itemAPI(core, { [50] = base, [first] = a, [second] = b })
    local profile = seed(core, 50)
    profile.equipment.ChestSlot.link = a.link
    local reads = 0
    local api = core.platform.api.C_Item
    local stats = api.GetItemStats
    api.GetItemStats = function(query)
        reads = reads + 1
        return stats(query)
    end
    local id = assert(core.upgrades:resolve(50))
    local one = assert(core.upgrades:resolve(a.link))
    local two = assert(core.upgrades:resolve(b.link))
    equal(id.stats.strength, 1)
    equal(id.metadata.identity.queryKind, "idDefault")
    equal(one.metadata.identity.queryKind, "variant")
    equal(one.stats.strength, 3)
    equal(two.stats.strength, 12)
    equal(one.id, two.id)
    equal(one.identity, first)
    equal(two.identity, second)
    equal(two.metadata.identity.requested, second)
    equal(two.metadata.itemLevel.value, 35)
    equal(one.metadata.minLevel.value, 10)
    equal(two.metadata.minLevel.value, 30)
    equal(core.upgrades:resolve(b.link), two)
    equal(reads, 3)
    local bare = assert(core.upgrades:resolve(second))
    equal(bare.identity, second)
    equal(bare.link, b.link)
    equal(bare.stats.strength, 12)
    local result = assert(core.upgrades:compare(b.link))
    equal(result.changes.strength.delta, 9)
    equal(result.equipped.ChestSlot.identity, first)
    equal(result.item.identity, second)
    equal(core.upgrades:compare(a.link), nil)
    local wrong = "item:50:0:0:0:0:0:0:303"
    local before = reads
    local unresolved, issue, diagnostic = core.upgrades:resolve(wrong, true)
    equal(unresolved, nil)
    equal(issue, "upgradeLoading")
    equal(diagnostic.identity.state, "conflict")
    equal(core.upgrades.items[wrong], nil)
    equal(reads, before)
    local _, problem, _, details = core.upgrades:compare(wrong)
    equal(problem, "upgradeLoading")
    equal(details.identity.state, "conflict")
    local info = api.GetItemInfo
    api.GetItemInfo = function(query)
        local values = { info(query) }
        if query == wrong then
            values[2] = "50"
        end
        return unpack(values, 1, 17)
    end
    local _, _, missing = core.upgrades:resolve(wrong)
    equal(missing.identity.state, "missing")
    -- A later exact response can resolve; the failed variant never entered the cache.
    local c = entry(50, 41, { STRENGTH = 20 })
    c.link = "|H" .. wrong .. "|h[C]|h"
    api.GetItemInfo = info
    -- Restore the ID-specific mock with the newly available link via a fresh API table.
    itemAPI(core, { [50] = base, [first] = a, [second] = b, [wrong] = c })
    local recovered = assert(core.upgrades:resolve(wrong))
    equal(recovered.identity, wrong)
    equal(recovered.stats.strength, 20)

    -- Invalidate all cached aliases for exactly this ID, including bare and
    -- hyperlink variants. An unrelated ID and immediate duplicate are inert.
    local service = core.upgrades
    local unrelated = entry(51, 20, { STRENGTH = 7 })
    itemAPI(core, { [50] = base, [first] = a, [second] = b, [wrong] = c, [51] = unrelated })
    local preserved = assert(service:resolve(51))
    local revision = service.personalRevision or 0
    local count = service.cachedCount
    -- Engine 6 folds ordinary arrivals into one revision per interval.
    local far = core.platform:time() + 3600
    service:itemChanged(9999)
    equal(service.arrived, nil)
    service:flushArrivals(far)
    equal(service.personalRevision or 0, revision)
    equal(service.cachedCount, count)
    -- The client fires arrivals also for items it already knew: an
    -- unchanged read keeps every cached alias and asks for no new read.
    service:itemChanged(50)
    equal(service.cachedCount, count)
    equal(service.rereadAt and service.rereadAt[50], nil)
    service:flushArrivals(far)
    -- A changed read drops every alias of the ID and is announced through
    -- the arrival revision; comparisons already made are not retired.
    b.stats.STRENGTH = 16
    local arrivals = service.arrivalRevision or 0
    service:itemChanged(50)
    equal(service.arrived, true)
    equal(service.cachedCount, 1)
    equal(service.itemAliases[50], nil)
    equal(service.arrivalRevision, arrivals + 1)
    equal(service.rereadAt[50], service.arrivalRevision)
    service:flushArrivals(far + 10)
    equal(service.personalRevision or 0, revision)
    equal(service:resolve(51), preserved)
    service:itemChanged(50)
    equal(service.arrived, nil)
    equal(service.cachedCount, 1)
    local updatedA = assert(service:resolve(a.link))
    local updatedB = assert(service:resolve(b.link))
    assert(updatedA ~= one and updatedB ~= two)
    equal(updatedA.identity, first)
    equal(updatedB.identity, second)
    equal(updatedA.stats.strength, 3)
    equal(updatedB.stats.strength, 16)
    service:invalidateEligibility()
    equal(next(service.itemAliases), nil)
    equal(next(service.items), nil)
    equal(service.cachedCount, 0)

    -- The alias index has exactly the same lifetime as the two 1024-entry cache generations.
    local many = {}
    for itemID = 1000, 3048 do
        many[itemID] = entry(itemID, 20, { STRENGTH = 1 })
    end
    itemAPI(core, many)
    for itemID = 1000, 3048 do
        assert(service:resolve(itemID))
    end
    equal(service.cachedCount, 1)
    equal(service.items["1000"], nil)
    equal(service.itemAliases[1000], nil)
    equal(service.itemAliases[3048]["3048"], true)
    equal(next(service.itemAliases[3048], "3048"), nil)
end)

test("metadata and eligibility keep missing levels, class, restrictions and false distinct", function()
    local world = World.new()
    local player = world:player("MetadataReader", 1)
    player.classID, player.level = 1, 40
    local core = world:connect(player)
    world:step(4)
    local rows = { [10] = entry(10, 10, { STRENGTH = 1 }) }
    for id = 11, 19 do
        rows[id] = entry(id, 20, { STRENGTH = 5 })
    end
    rows[11].required = 0
    rows[12].lines = { { type = 43, requirementType = 91, isRequirementMet = false } }
    rows[13].lines = { { type = 43, requirementType = 91 } }
    rows[14].lines = { { type = 43, requirementType = 5, isRequirementMet = false } }
    rows[15].required = 41
    itemAPI(core, rows)
    seed(core, 10)
    local api = core.platform.api
    local info = api.C_Item.GetItemInfo
    api.C_Item.GetItemInfo = function(query)
        local values = { info(query) }
        local id = type(query) == "number" and query or addon.Order.item(query)
        if id == 16 then
            values[5] = nil
        elseif id == 17 then
            values[12] = nil
        elseif id == 18 then
            values[4] = nil
        elseif id == 19 then
            values[5] = -1
        end
        return unpack(values, 1, 17)
    end
    local known = assert(core.upgrades:compare(11)).item
    equal(known.metadata.minLevel.value, 0)
    equal(known.metadata.minLevel.state, "known")
    equal(known.metadata.class.value, 4)
    equal(known.metadata.weapon.value, false)
    equal(known.metadata.weapon.state, "known")
    equal(known.metadata.weaponDps.state, "notApplicable")
    equal(known.metadata.speed.state, "notApplicable")
    equal(known.metadata.skill.state, "notApplicable")
    equal(known.metadata.unique.value, false)
    equal(known.eligibility.value, true)
    equal(known.eligibility.state, "known")
    equal(known.eligibility.scope, "itemUseBeforeLoadout")
    equal(core.upgrades:resolve(11).eligibility, nil)
    local result, reason, restricted = core.upgrades:compare(12)
    equal(result, nil)
    equal(reason, "upgradeIneligible")
    equal(restricted.requirementLines[1].met.value, false)
    equal(restricted.requirementLines[1].met.state, "known")
    equal(restricted.eligibility.value, false)
    equal(restricted.eligibility.state, "known")
    local _, _, unknown = core.upgrades:compare(13)
    equal(unknown.metadata.requirements.state, "missing")
    equal(unknown.requirementLines[1].kind.value, 91)
    equal(unknown.requirementLines[1].met.value, nil)
    equal(unknown.eligibility.value, nil)
    equal(unknown.eligibility.state, "missing")
    local _, _, inconsistent = core.upgrades:compare(14)
    equal(inconsistent.eligibility.state, "conflict")
    equal(inconsistent.eligibility.value, nil)
    local _, _, highLevel = core.upgrades:compare(15)
    equal(highLevel.eligibility.state, "known")
    equal(highLevel.eligibility.value, false)
    local _, pending, _, levelData = core.upgrades:compare(16)
    equal(pending, "upgradeLoading")
    equal(levelData.minLevel.state, "missing")
    equal(levelData.minLevel.value, nil)
    equal(core.upgrades.items["16"], nil)
    local _, _, classData = core.upgrades:resolve(17)
    equal(classData.class.state, "missing")
    local unknownLevel = assert(core.upgrades:compare(18))
    equal(unknownLevel.item.metadata.itemLevel.state, "missing")
    equal(unknownLevel.item.itemLevel, nil)
    equal(unknownLevel.partial, true)
    local _, _, badLevel = core.upgrades:resolve(19)
    equal(badLevel.minLevel.state, "conflict")
    equal(badLevel.minLevel.value, nil)
    api.C_PlayerInfo.CanUseItem = function() end
    local _, _, noAPI = core.upgrades:compare(11)
    equal(noAPI.eligibility.state, "missing")
    equal(noAPI.eligibility.value, nil)
    api.C_PlayerInfo.CanUseItem = function()
        return false
    end
    local _, _, denied = core.upgrades:compare(11)
    equal(denied.eligibility.state, "known")
    equal(denied.eligibility.value, false)
end)

test(
    "weapon metadata separates sources, unavailable values, conflicting values and remote proficiency",
    function()
        local world = World.new()
        local player = world:player("WeaponReader", 1)
        player.classID, player.level = 1, 40
        local core = world:connect(player)
        world:step(4)
        local function weapon(id, stats, lines, subclass)
            return entry(
                id,
                30,
                stats,
                { class = 2, subclass = subclass or 7, slot = "INVTYPE_WEAPON", lines = lines }
            )
        end
        itemAPI(core, {
            [20] = weapon(
                20,
                { DAMAGE_PER_SECOND = 9.5 },
                { { type = 0, leftText = "(9,5 danni al secondo)", rightText = "Velocità 2,4" } }
            ),
            [21] = weapon(
                21,
                {},
                { { type = 0, leftText = "(12,5 danni al secondo)", rightText = "Velocità 3,1" } }
            ),
            [22] = weapon(22, { STRENGTH = 1 }, nil, 99),
            [23] = weapon(23, { DAMAGE_PER_SECOND = 0 }, { { type = 0, rightText = "Velocità 0" } }),
            [24] = weapon(24, {}, {
                { type = 0, leftText = "(9 danni al secondo)", rightText = "Velocità 2" },
                { type = 0, leftText = "(10 danni al secondo)", rightText = "Velocità 3" },
            }),
            [25] = weapon(
                25,
                { DAMAGE_PER_SECOND = 11 },
                { { type = 0, leftText = "(10 danni al secondo)" } }
            ),
            [26] = weapon(
                26,
                { DAMAGE_PER_SECOND = -5 },
                { { type = 0, leftText = "(10 danni al secondo)" } }
            ),
        })
        local service = core.upgrades
        local one = assert(service:resolve(20))
        equal(one.metadata.weapon.value, true)
        equal(one.metadata.weaponDps.value, 9.5)
        equal(one.metadata.weaponDps.unit, "damagePerSecond")
        equal(one.metadata.weaponDps.source, "C_Item.GetItemStats")
        equal(one.metadata.tooltipDps.value, 9.5)
        equal(one.metadata.dpsAgreement.state, "known")
        equal(one.metadata.speed.value, 2.4)
        equal(one.metadata.speed.unit, "seconds")
        equal(one.metadata.skill.value, 43)
        equal(one.metadata.skill.unit, "skillID")
        equal(one.metadata.averageDamage.state, "missing")
        local two = assert(service:resolve(21))
        equal(two.stats.weaponDps, 12.5)
        equal(two.metadata.weaponDps.source, "C_TooltipInfo.GetHyperlink")
        equal(two.metadata.dpsAgreement.state, "missing")
        local missing = assert(service:resolve(22))
        equal(missing.metadata.skill.state, "missing")
        equal(missing.metadata.weaponDps.state, "missing")
        equal(missing.metadata.speed.state, "missing")
        equal(missing.stats.weaponDps, nil)
        equal(missing.speed, nil)
        local zero = assert(service:resolve(23))
        equal(zero.metadata.weaponDps.state, "known")
        equal(zero.metadata.weaponDps.value, 0)
        equal(zero.metadata.speed.state, "conflict")
        equal(zero.speed, nil)
        local conflict = assert(service:resolve(24))
        equal(conflict.metadata.weaponDps.state, "conflict")
        equal(conflict.stats.weaponDps, nil)
        equal(conflict.metadata.speed.state, "conflict")
        equal(conflict.speed, nil)
        equal(conflict.partial, true)
        local disagrees = assert(service:resolve(25))
        equal(disagrees.metadata.dpsAgreement.state, "conflict")
        equal(disagrees.stats.weaponDps, 11)
        equal(disagrees.partial, true)
        local negative = assert(service:resolve(26))
        equal(negative.metadata.weaponDps.state, "conflict")
        equal(negative.stats.weaponDps, nil)
        local context = Upgrade.context(
            { classID = 1, level = 40 },
            { combat = { role = "DAMAGER", skills = { [43] = { rank = 3 } } } }
        )
        local remote = {
            own = false,
            level = 40,
            context = context,
            equipment = { MainHandSlot = one, SecondaryHandSlot = false },
        }
        local comparison = assert(service:measure(21, remote, true))
        equal(comparison.item.eligibility.state, "inferred")
        equal(comparison.partial, true)
        local _, _, unknownSkill = service:measure(22, remote, true)
        equal(unknownSkill.eligibility.state, "missing")
        equal(unknownSkill.eligibility.value, nil)
        context.skills = {}
        local _, _, unknownRank = service:measure(21, remote, true)
        equal(unknownRank.eligibility.value, nil)
        context.skills[43] = { rank = 0 }
        local _, _, zeroRank = service:measure(21, remote, true)
        equal(zeroRank.eligibility.value, false)
        equal(zeroRank.eligibility.state, "inferred")
        local api = core.platform.api
        service:invalidateEligibility()
        api.Enum.ItemWeaponSubclass.Axe1H = api.Enum.ItemWeaponSubclass.Sword1H
        local ambiguous = assert(service:resolve(21))
        equal(ambiguous.metadata.skill.state, "conflict")
        equal(ambiguous.skill, nil)
        equal(ambiguous.partial, true)
        service:invalidateEligibility()
        api.Enum.ItemClass.Weapon = nil
        local noClassEnum = assert(service:resolve(21))
        equal(noClassEnum.metadata.weapon.state, "missing")
        equal(noClassEnum.metadata.skill.state, "missing")
        local _, _, noClassCandidate = service:measure(21, remote, true)
        equal(noClassCandidate.eligibility.state, "missing")
    end
)

test("one-sided alias exclusion may affect the delta but never produces a complete comparison", function()
    local world = World.new()
    local core = world:connect(world:player("AsymmetricConflict", 1))
    itemAPI(core, {
        [30] = entry(30, 30, { STRENGTH = 5, ITEM_MOD_STRENGTH_SHORT = 15, STAMINA = 2 }),
        [31] = entry(31, 30, { STRENGTH = 10, STAMINA = 2 }),
    })
    local a, b = assert(core.upgrades:resolve(30)), assert(core.upgrades:resolve(31))
    a.eligible, b.eligible = true, true
    local context = { level = 40, weights = { strength = 1, stamina = 1 }, talents = {}, inferred = false }
    local advantage = assert(Upgrade.compare(b, { ChestSlot = a }, context))
    equal(advantage.delta, 10)
    equal(advantage.partial, true)
    local reverse = assert(Upgrade.compare(a, { ChestSlot = b }, context))
    equal(reverse.delta, -10)
    equal(reverse.partial, true)
end)

test("real marginal comparison separates empty, unknown and incomplete numeric evidence", function()
    local world = World.new()
    local player = world:player("Marginal", 1)
    player.classID, player.level = 1, 40
    player.combatRole, player.talentGroup = "DAMAGER", 1
    player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
    local core = world:connect(player)
    core.platform.api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Specializzazione fixture", nil, nil, "DAMAGER", 1
    end
    world:step(4)
    local items = {
        [10] = entry(10, 30, { STRENGTH = 3, STAMINA = 1 }, { subclass = 4 }),
        [11] = entry(11, 30, { STRENGTH = 12, STAMINA = 1 }, { subclass = 4 }),
        [12] = entry(12, 30, { STRENGTH = 3, ITEM_MOD_STRENGTH_SHORT = 9, STAMINA = 1 }, { subclass = 4 }),
        [13] = entry(13, 30, { STRENGTH = 12, STAMINA = 1, UNKNOWN_STAT = 8 }, { subclass = 4 }),
        [14] = entry(14, 30, { STRENGTH = 3, STAMINA = 1, UNKNOWN_STAT = 8 }, { subclass = 4 }),
        [15] = entry(15, 30, nil, { subclass = 4 }),
        [16] = entry(16, 30, { STRENGTH = 3, STAMINA = 20, ITEM_MOD_STRENGTH_SHORT = 9 }, { subclass = 4 }),
    }
    itemAPI(core, items)
    local profile = core.profiles:localProfile(player.guid)
    equal(core.profiles:scoringProfile(player.guid, profile).buildStatus, "committed")
    profile.equipment = {}
    local service = core.upgrades
    local at = core.platform:serverTime()
    local function wear(id)
        profile.equipment.ChestSlot = id == false and { id = false, observedAt = at }
            or id and { id = id, link = items[id].link, observedAt = at, linkObservedAt = at }
            or nil
        service:dirty(true)
    end
    local function compare(id)
        return service:compare(id)
    end
    local function inventory(id)
        core.private:record().bags = { observedAt = at, containers = { { slots = { { id = id } } } } }
        return addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
    end
    local function check(id, delta, partial)
        local result = assert(compare(id))
        assert(math.abs(result.delta - delta) < 0.000001)
        assert(math.abs(result.value - result.baseline - result.delta) < 0.000001)
        local sum = 0
        for _, line in pairs(result.changes) do
            sum = sum + line.points
        end
        assert(math.abs(sum - result.delta) < 0.000001)
        equal(result.deltaPartial, partial)
        if partial then
            equal(result.partial, true)
        end
        equal(not not Upgrade.isRecommendation(result), not partial and delta > 0)
        equal(#inventory(id), not partial and delta > 0 and 1 or 0)
        local loot = addon.DungeonLoot.evaluate({ id }, function(candidate)
            local comparison, reason, item = compare(candidate)
            return comparison, item and item.name, reason
        end, function() end)
        equal(#loot.upgrades, not partial and delta > 0 and 1 or 0)
        return result
    end
    wear(10)
    local complete = check(11, 9.9, false)
    equal(complete.partial, false)
    check(12, -3.3, true)
    -- Engine 6 physical Stamina weight 0.125: the equipped 3 Strength is lost
    -- and 19 Stamina gained, while the conflicting candidate Strength is excluded.
    check(16, -3.3 + 19 * 0.125, true)
    check(13, 9.9, true)
    wear(12)
    check(11, 13.2, true)
    wear(14)
    check(11, 9.9, true)
    wear(false)
    local empty = check(11, 13.2 + 0.125, false)
    equal(empty.baseline, 0)
    equal(empty.gearLevel, 0)
    wear(nil)
    local result, reason = compare(11)
    equal(result, nil)
    equal(reason, "upgradeNotComparable")
    equal(#inventory(11), 0)
    wear(15)
    equal(compare(11), nil)
    equal(#inventory(11), 0)
    wear(10)
    result, reason = compare(15)
    equal(result, nil)
    equal(reason, "upgradeLoading")
    equal(#inventory(15), 0)
    check(11, 9.9, false)
end)

test("real hand comparisons account for both losses and never assume unknown slots or dual wield", function()
    local world = World.new()
    local player = world:player("Hands", 1)
    player.classID, player.level = 1, 40
    player.combatRole, player.talentGroup = "DAMAGER", 1
    player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
    local remote = world:player("HandPeer", 2)
    remote.classID, remote.level = 1, 40
    local core = world:connect(player)
    core.platform.api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Specializzazione fixture", nil, nil, "DAMAGER", 1
    end
    world:step(4)
    -- The expectations below were written for a weapon DPS weight of 2.5.
    -- Engine 6 weighs Warrior weapon DPS at 7, so the fixture DPS is scaled
    -- to keep the same points: 10 DPS here still scores 25.
    local function weapon(id, slot, dps, partial)
        local stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps * 2.5 / 7 }
        if partial then
            stats.UNKNOWN_STAT = 5
        end
        return entry(
            id,
            30,
            stats,
            { slot = slot, class = 2, subclass = slot == "INVTYPE_2HWEAPON" and 8 or 7 }
        )
    end
    local items = {
        [20] = weapon(20, "INVTYPE_WEAPONMAINHAND", 10),
        [21] = weapon(21, "INVTYPE_WEAPONOFFHAND", 8),
        [22] = weapon(22, "INVTYPE_2HWEAPON", 20),
        [23] = weapon(23, "INVTYPE_2HWEAPON", 25),
        [24] = weapon(24, "INVTYPE_WEAPONMAINHAND", 12),
        [25] = entry(25, 30, { ATTACK_POWER = 6 }, { slot = "INVTYPE_SHIELD", subclass = 6 }),
        [26] = entry(26, 30, { ATTACK_POWER = 8 }, { slot = "INVTYPE_HOLDABLE", subclass = 0 }),
        [27] = entry(27, 30, { ATTACK_POWER = 10 }, { slot = "INVTYPE_SHIELD", subclass = 6 }),
        [28] = weapon(28, "INVTYPE_WEAPONOFFHAND", 12),
        [29] = weapon(29, "INVTYPE_WEAPON", 12),
        [30] = weapon(30, "INVTYPE_WEAPONOFFHAND", 2, true),
        [31] = weapon(31, "INVTYPE_WEAPONMAINHAND", 1, true),
        [32] = weapon(32, "INVTYPE_WEAPONOFFHAND", 6),
        [33] = weapon(33, "INVTYPE_WEAPONMAINHAND", 1),
        [34] = weapon(34, "INVTYPE_WEAPONMAINHAND", 20),
        [35] = entry(35, 30, { ATTACK_POWER = 6 }, { subclass = 4 }),
        [36] = entry(36, 30, { ATTACK_POWER = 20 }, { subclass = 4 }),
        [37] = weapon(37, "INVTYPE_WEAPONMAINHAND", 11),
    }
    itemAPI(core, items)
    local api, service = core.platform.api, core.upgrades
    api.Enum.ItemWeaponSubclass.Sword2H = 8
    local dual, reads = true, 0
    api.CanDualWield = function()
        reads = reads + 1
        return dual
    end
    local profile = core.profiles:localProfile(player.guid)
    equal(core.profiles:scoringProfile(player.guid, profile).buildStatus, "committed")
    local at = core.platform:serverTime()
    local function row(id)
        return id == false and { id = false, observedAt = at }
            or id and { id = id, link = items[id].link, observedAt = at, linkObservedAt = at }
            or nil
    end
    -- Explicit synthetic absence, not an assumption about the native empty-table contract.
    api.Enum.WeaponSlot = { MainHand = 1, OffHand = 2 }
    local temporaryReads = 0
    api.C_Item.GetWeaponEnchantInfo = function()
        temporaryReads = temporaryReads + 1
        return { { hasEnchant = false } }
    end
    local function wear(main, off)
        profile.equipment = { MainHandSlot = row(main), SecondaryHandSlot = row(off) }
        player.equipment =
            { MainHandSlot = main and row(main) or nil, SecondaryHandSlot = off and row(off) or nil }
        service:dirty(true)
    end
    local function close(value, expected)
        assert(math.abs(value - expected) < 0.000001, tostring(value) .. " ~= " .. tostring(expected))
    end
    local function check(id, before, after, count, partial, guid)
        local result = assert(service:compare(id, guid))
        close(result.baseline, before)
        close(result.value, after)
        close(result.delta, after - before)
        equal(#result.replace, count)
        equal(result.deltaPartial, partial)
        equal(not not Upgrade.isRecommendation(result), not partial and after > before)
        local sum = 0
        for _, line in pairs(result.changes) do
            sum = sum + line.points
        end
        close(sum, result.delta)
        return result
    end
    local function unavailable(id)
        local result, reason = service:compare(id)
        equal(result, nil)
        equal(reason, "upgradeNotComparable")
    end
    local function inventory(id)
        core.private:record().bags = { observedAt = at, containers = { { slots = { { id = id } } } } }
        return addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
    end

    -- The measured off hand of a Warrior without Dual Wield Specialization,
    -- against the half swing these numbers were written with.
    local off = 1.33 / 1.25 / 3.5
    wear(20, 21)
    local two = check(22, 25 + 10 * off, 50, 2, false)
    equal(two.replace[1], "MainHandSlot")
    equal(two.replace[2], "SecondaryHandSlot")
    equal(two.equipped.SecondaryHandSlot.id, 21)
    equal(two.temporary.MainHandSlot, "inactive")
    equal(two.temporary.SecondaryHandSlot, "inactive")
    equal(two.temporaryPartial, false)
    equal(#two.previous, 2)
    equal(check(28, 10 * off, 15 * off, 1, false).slot, "SecondaryHandSlot")
    equal(check(24, 25, 30, 1, false).slot, "MainHandSlot")
    wear(20, 25)
    check(22, 28, 50, 2, false)
    equal(check(27, 3, 5, 1, false).slot, "SecondaryHandSlot")
    check(24, 25, 30, 1, false)
    wear(20, 26)
    check(22, 29, 50, 2, false)
    check(27, 4, 5, 1, false)
    wear(20, false)
    check(22, 25, 50, 2, false)
    check(28, 0, 15 * off, 1, false)
    check(25, 0, 3, 1, false)
    dual = false
    unavailable(28)
    check(25, 0, 3, 1, false)
    wear(20, 21)
    equal(check(22, 25 + 10 * off, 50, 2, true).combinationPartial, true)
    equal(check(24, 25, 30, 1, true).combinationPartial, true)
    wear(20, false)
    dual = nil
    equal(check(28, 0, 15 * off, 1, true).combinationPartial, true)
    equal(#inventory(28), 0)
    dual = true
    wear(20, nil)
    unavailable(22)
    unavailable(28)
    unavailable(25)
    unavailable(29)
    equal(check(24, 25, 30, 1, true).combinationPartial, true)
    wear(nil, false)
    unavailable(22)
    unavailable(28)
    unavailable(25)
    wear(false, false)
    check(24, 0, 30, 1, false)
    unavailable(28)
    equal(check(25, 0, 3, 1, true).combinationPartial, true)
    wear(22, false)
    equal(check(23, 50, 62.5, 1, false).offhandCovered, true)
    equal(check(24, 50, 30, 1, false).offhandCovered, true)
    unavailable(28)
    unavailable(25)
    unavailable(26)
    wear(22, nil)
    unavailable(23)
    unavailable(24)
    wear(22, 21)
    unavailable(23)
    unavailable(24)
    unavailable(28)
    wear(20, 22)
    unavailable(22)
    unavailable(24)
    unavailable(28)

    -- An already observed offhand is not a native capability query for another member.
    local received = addon.Store.remoteProfile(core.guild, remote.guid, true)
    received.combat = { skills = { [43] = { rank = 100 }, [55] = { rank = 100 } }, observedAt = at }
    received.equipment = { MainHandSlot = row(20), SecondaryHandSlot = row(21) }
    local beforeReads, beforeTemporary = reads, temporaryReads
    local inferred = check(28, 10 * off, 15 * off, 1, true, remote.guid)
    equal(inferred.combinationPartial, true)
    equal(inferred.item.eligibility.state, "inferred")
    equal(inferred.buildStatus, "unverified-remote")
    local remoteTwo = check(22, 25 + 10 * off, 50, 2, true, remote.guid)
    equal(remoteTwo.combinationPartial, true)
    equal(remoteTwo.temporary.MainHandSlot, "unknown")
    equal(remoteTwo.temporary.SecondaryHandSlot, "unknown")
    equal(remoteTwo.temporaryPartial, true)
    equal(temporaryReads, beforeTemporary)
    equal(reads, beforeReads)
    received.equipment.SecondaryHandSlot = row(false)
    equal(check(28, 0, 15 * off, 1, true, remote.guid).combinationPartial, true)
    received.equipment.SecondaryHandSlot = nil
    equal(service:compare(28, remote.guid), nil)
    equal(reads, beforeReads)
    equal(temporaryReads, beforeTemporary)

    -- The numerically higher offhand delta has incomplete baseline evidence.
    wear(37, 30)
    local chosen = check(29, 27.5, 30, 1, false)
    equal(chosen.slot, "MainHandSlot")
    equal(chosen.partialAlternative.slot, "SecondaryHandSlot")
    close(chosen.partialAlternative.baseline, 2.5 * off)
    close(chosen.partialAlternative.value, 15 * off)
    close(chosen.partialAlternative.delta, 12.5 * off)
    equal(#inventory(29), 1)
    equal(inventory(29)[1].comparison.slot, "MainHandSlot")
    wear(34, 30)
    local partialOnly = check(29, 2.5 * off, 15 * off, 1, true)
    equal(partialOnly.slot, "SecondaryHandSlot")
    equal(#inventory(29), 0)
    -- Reverse ordering: a partial main-hand delta cannot hide the complete offhand.
    wear(31, 32)
    chosen = check(29, 7.5 * off, 15 * off, 1, false)
    equal(chosen.slot, "SecondaryHandSlot")
    equal(chosen.partialAlternative.slot, "MainHandSlot")
    close(chosen.partialAlternative.delta, 27.5)
    equal(#inventory(29), 1)
    wear(20, 21)
    dual = nil
    equal(check(29, 25, 30, 1, true).combinationPartial, true)
    equal(#inventory(29), 0)
    dual = true
    -- Synthetic per-hand observations: a temporary
    -- enchant is named and never counts, so it leaves the comparison complete.
    wear(33, 32)
    local activeHand = 1
    api.C_Item.GetWeaponEnchantInfo = function(slot)
        temporaryReads = temporaryReads + 1
        return { { hasEnchant = slot == activeHand } }
    end
    beforeTemporary = temporaryReads
    chosen = check(29, 2.5, 30, 1, false)
    equal(chosen.slot, "MainHandSlot")
    equal(chosen.temporary.MainHandSlot, "active")
    equal(chosen.temporary.SecondaryHandSlot, nil)
    equal(chosen.temporaryPartial, true)
    equal(chosen.partialAlternative, nil)
    equal(#inventory(29), 1)
    local temporary = check(24, 2.5, 30, 1, false)
    equal(temporary.temporary.MainHandSlot, "active")
    local both = check(22, 2.5 + 7.5 * off, 50, 2, false)
    equal(both.temporary.MainHandSlot, "active")
    equal(both.temporary.SecondaryHandSlot, "inactive")
    equal(both.itemDelta, both.delta)
    equal(both.effectDelta, 0)
    local view = addon.UpgradeComparisonView
    local function visible(result, key, slot)
        local lines = table.concat(view:effects(result), "\n")
        assert(lines:find(addon.L[key]:format(addon.L.equipmentSlots[slot]), 1, true))
    end
    visible(both, "upgradeTemporary", "MainHandSlot")
    visible(both, "upgradeTemporaryInactive", "SecondaryHandSlot")
    -- Fresh compares and consumers share the bounded cache until a signal.
    equal(temporaryReads, beforeTemporary + 2)
    local simulation = assert(service:compare(24, nil, "physical"))
    equal(simulation.temporary.MainHandSlot, "unknown")
    equal(simulation.temporaryPartial, true)
    equal(temporaryReads, beforeTemporary + 2)
    local held = service:loadout(core.roster.members[player.guid])
    local heldResult = assert(service:measure(24, held))
    equal(heldResult.temporary.MainHandSlot, "active")
    equal(rawget(heldResult, "context"), nil)
    local prepared = held.comparisonEvidence.prepared
    equal(assert(service:measure(24, held)).temporary.MainHandSlot, "active")
    equal(held.comparisonEvidence.prepared, prepared)
    equal(temporaryReads, beforeTemporary + 2)

    -- Existing equipment signal, including an unchanged item link: no stale sample
    -- is assigned to the held loadout or to a new one while the read is pending.
    activeHand = 2
    core.profiles:equipmentChanged()
    local retiredResult = assert(service:measure(24, held))
    equal(retiredResult.temporary.MainHandSlot, "unknown")
    assert(held.comparisonEvidence.prepared ~= prepared)
    equal(heldResult.context.temporaryHands.MainHandSlot, "active")
    equal(retiredResult.context.temporaryHands.MainHandSlot, "unknown")
    assert(heldResult.contextFingerprint ~= retiredResult.contextFingerprint)
    equal(check(24, 2.5, 30, 1, true).temporary.MainHandSlot, "unknown")
    equal(temporaryReads, beforeTemporary + 2)
    world:step(1)
    local afterRead = temporaryReads
    chosen = check(29, 2.5, 30, 1, false)
    equal(chosen.slot, "MainHandSlot")
    equal(chosen.temporary.MainHandSlot, "inactive")
    both = check(22, 2.5 + 7.5 * off, 50, 2, false)
    equal(both.temporary.SecondaryHandSlot, "active")
    equal(both.temporary.MainHandSlot, "inactive")
    equal(assert(service:measure(24, held)).temporary.MainHandSlot, "unknown")
    equal(temporaryReads, afterRead + 2)
    equal(#inventory(29), 1)
    local handIndex = api.C_PaperDollInfo.GetInventorySlotInfo("SecondaryHandSlot")
    equal(core.platform.equipmentIndices[handIndex], "SecondaryHandSlot")
    local revision = service.loadoutRevision
    core.profiles:equipmentChanged(handIndex)
    core.profiles:equipmentChanged(handIndex)
    equal(service.loadoutRevision, revision + 1)
    world:step(1)
    equal(service.loadoutRevision, revision + 2)
    equal(check(22, 2.5 + 7.5 * off, 50, 2, false).temporary.SecondaryHandSlot, "active")

    -- A bag invalidation also retires a held snapshot, even with unchanged links.
    held = service:loadout(core.roster.members[player.guid])
    activeHand = nil
    service:bagChanged()
    equal(assert(service:measure(24, held)).temporary.MainHandSlot, "unknown")
    beforeTemporary = temporaryReads
    both = check(22, 2.5 + 7.5 * off, 50, 2, false)
    equal(both.temporary.MainHandSlot, "inactive")
    equal(both.temporary.SecondaryHandSlot, "inactive")
    equal(temporaryReads, beforeTemporary + 2)

    -- Retained link evidence is not a new successful observation, even if the
    -- native link still matches. Neither a pending link nor a replaced row can
    -- inherit a previously sampled temporary effect.
    held = service:loadout(core.roster.members[player.guid])
    profile.equipment.MainHandSlot = row(33)
    equal(assert(service:measure(24, held)).temporary.MainHandSlot, "unknown")
    equal(temporaryReads, beforeTemporary + 2)
    profile.equipment.MainHandSlot.pendingLink = true
    service:dirty(true)
    beforeTemporary = temporaryReads
    equal(check(24, 2.5, 30, 1, true).temporary.MainHandSlot, "unknown")
    equal(temporaryReads, beforeTemporary + 1) -- only the coherent offhand
    chosen = check(29, 7.5 * off, 15 * off, 1, false)
    equal(chosen.partialAlternative.temporary.MainHandSlot, "unknown")
    equal(#inventory(29), 1)
    equal(temporaryReads, beforeTemporary + 1)
    profile.equipment.MainHandSlot.pendingLink = nil
    profile.equipment.MainHandSlot.linkObservedAt = nil
    service:dirty(true)
    beforeTemporary = temporaryReads
    equal(check(24, 2.5, 30, 1, false).temporary.MainHandSlot, "unknown")
    equal(temporaryReads, beforeTemporary + 1)
    profile.equipment.MainHandSlot = row(33)
    player.equipment.MainHandSlot.link = "|Hitem:33:1|h[Different synthetic variant]|h"
    service:dirty(true)
    beforeTemporary = temporaryReads
    equal(check(24, 2.5, 30, 1, false).temporary.MainHandSlot, "unknown")
    equal(temporaryReads, beforeTemporary + 1)
    player.equipment.MainHandSlot.link = items[33].link
    api.C_Item.GetWeaponEnchantInfo = nil
    service:bagChanged()
    both = check(22, 2.5 + 7.5 * off, 50, 2, false)
    equal(both.temporary.SecondaryHandSlot, "unknown")
    equal(both.temporary.MainHandSlot, "unknown")
    equal(#inventory(29), 1)
    -- The unrelated chest comparison remains usable with both hands unknown.
    profile.equipment.ChestSlot = row(35)
    local chest = check(36, 3, 10, 1, false)
    equal(next(chest.temporary), nil)
    equal(#inventory(36), 1)
end)

test(
    "synthetic temporary enchant reader distinguishes explicit absence from unreadable or incoherent data",
    function()
        local world = World.new()
        local player = world:player("TemporaryReader", 1)
        local core = world:connect(player)
        local api, reader = core.platform.api, addon.UpgradeReader
        local main = "|Hitem:501:7:0:19|h[Fixture]|h"
        local off = "|Hitem:502:0:0:3|h[Fixture]|h"
        local equipped = { id = 501, identity = "item:501:7:0:19" }
        local secondary = { id = 502, identity = "item:502:0:0:3" }
        player.equipment = {
            MainHandSlot = { id = 501, link = main },
            SecondaryHandSlot = { id = 502, link = off },
        }
        api.Enum.WeaponSlot = { MainHand = 0, OffHand = 1 }
        api.C_Item = {}
        local rows, calls = nil, 0
        local function sample(slot)
            calls = calls + 1
            equal(slot, 0)
            return rows
        end
        local function read()
            return reader.temporary(core.platform, "MainHandSlot", equipped)
        end
        equal(read(), "unknown") -- no API
        api.C_Item.GetWeaponEnchantInfo = sample
        equal(reader.temporary(core.platform, "MainHandSlot"), "unknown")
        equal(calls, 0)
        equal(read(), "unknown") -- nil
        rows = {}
        equal(read(), "unknown") -- empty is not attested absent
        rows = { {} }
        equal(read(), "unknown")
        rows = { { hasEnchant = false } }
        equal(read(), "inactive")
        rows = { { hasEnchant = false }, { hasEnchant = false } }
        equal(read(), "inactive")
        rows = { { hasEnchant = false }, {} }
        equal(read(), "unknown")
        rows = { { hasEnchant = 0 } }
        equal(read(), "unknown")
        world.secret = {}
        rows = { { hasEnchant = world.secret } }
        equal(read(), "unknown")
        rows = world.secret
        equal(read(), "unknown")
        world.secret = nil
        rows = { { hasEnchant = true }, {} }
        equal(read(), "active")
        local before = calls
        player.equipment.MainHandSlot.link = "|Hitem:501:7:0:20|h[Different variant]|h"
        equal(read(), "unknown")
        equal(calls, before)
        player.equipment.MainHandSlot.link = main
        player.equipment.MainHandSlot.id = 503
        equal(read(), "unknown")
        equal(calls, before)
        player.equipment.MainHandSlot.id = 501
        api.C_Item.GetWeaponEnchantInfo = function(slot)
            calls = calls + 1
            equal(slot, 0)
            player.equipment.MainHandSlot.link = "|Hitem:501:7:0:20|h[Changed during read]|h"
            return { { hasEnchant = true } }
        end
        equal(read(), "unknown")
        equal(calls, before + 1)
        player.equipment.MainHandSlot.link = main
        api.C_Item.GetWeaponEnchantInfo = function(slot)
            equal(slot, 1)
            return { { hasEnchant = false } }
        end
        equal(reader.temporary(core.platform, "SecondaryHandSlot", secondary), "inactive")
        api.C_Item.GetWeaponEnchantInfo = function()
            error("synthetic unavailable")
        end
        equal(read(), "unknown")
    end
)

test(
    "real comparisons discard pending and incomplete build snapshots and recover on committed reads",
    function()
        local world = World.new()
        local player = world:player("Snapshot", 1)
        player.classID, player.level = 1, 40
        local remote = world:player("Remote", 6)
        remote.classID, remote.level = 2, 40
        player.combatRole, player.talentGroup = "DAMAGER", 1
        local learned = { ID = 10, activeRank = 3, activeEntry = { entryID = 12163 } }
        local first = { nodeIDs = { 10 }, nodes = { [10] = learned } }
        local second = { nodeIDs = { 10 }, nodes = {} }
        player.talentConfigs = { first, second }
        local core = world:connect(player)
        world:step(4)
        local function weapon(id, dps)
            return entry(
                id,
                30,
                { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps, ITEM_MOD_STAMINA_SHORT = dps },
                { slot = "INVTYPE_2HWEAPON", class = 2 }
            )
        end
        itemAPI(core, {
            [10] = weapon(10, 10),
            [11] = weapon(11, 20),
            [12] = entry(12, 30, { ITEM_MOD_STRENGTH_SHORT = 10 }, { subclass = 0 }),
            [13] = entry(13, 30, { ITEM_MOD_STRENGTH_SHORT = 20 }, { subclass = 0 }),
        })
        local profile = core.profiles:localProfile(player.guid)
        local at = core.platform:serverTime()
        profile.equipment = {
            MainHandSlot = { id = 10, link = World.itemLink(10), observedAt = at },
            SecondaryHandSlot = { id = false, observedAt = at },
        }
        local function compare(status)
            local result = assert(core.upgrades:compare(11))
            equal(result.buildStatus, status)
            if status ~= "committed" then
                equal(result.partial, true)
            end
            return result.delta
        end
        local committed = compare("committed")

        -- A complete-looking snapshot can still carry an impossible Forever rank.
        -- Exercise the real read, refresh, Service comparison and presentation.
        learned.activeRank = 0
        core.profiles:markProfileDirty("talents")
        world:step(1)
        local rankZero = compare("committed")
        learned.activeRank = 4
        core.profiles:markProfileDirty("talents")
        local duringRefresh = assert(core.upgrades:compare(11))
        equal(duringRefresh.buildStatus, "pending")
        equal(duringRefresh.delta, rankZero)
        world:step(1)
        local invalid = assert(core.upgrades:compare(11))
        equal(invalid.buildStatus, "committed")
        -- The points make it an Arms build (8.35 for each weapon DPS), but the
        -- impossible rank adds no two-handed damage.
        equal(invalid.delta, 10 * 8.35 + 10 * 0.125)
        equal(invalid.partial, true)
        equal(addon.ComparisonPresentation.isPartial(invalid), true)
        -- Partial evidence shows its value without a label.
        assert(
            addon.ComparisonPresentation
                .summary(invalid)
                :find(addon.ComparisonPresentation.gain(invalid), 1, true)
        )
        learned.activeRank = 3
        core.profiles:markProfileDirty("talents")
        world:step(1)
        equal(compare("committed"), committed)

        local historical = profile.talents
        first.staged = true
        core.profiles:markProfileDirty("talents")
        local generic = compare("pending")
        assert(committed > generic)
        world:step(1)
        equal(compare("staged"), generic)
        equal(profile.talents, historical)
        equal(core.profiles:outgoingProfile(player.guid, 0).talents, nil)
        player.talentGroup = 2
        core.profiles:markProfileDirty("talents")
        equal(compare("pending"), generic)
        world:step(1)
        equal(compare("incomplete"), generic)
        equal(profile.talents, historical)
        second.nodes[10] = { ID = 10, activeRank = 0 }
        core.profiles:markProfileDirty("combat")
        world:step(1)
        equal(compare("committed"), generic)
        equal(profile.talents.group, 2)
        equal(profile.talents.configID, 102)
        local combat, talents = profile.combat, profile.talents
        local payload = addon.ProfileCodec.encode(core.profiles:outgoingProfile(player.guid, 0), {}, 0)
        equal(assert(core.upgrades:compare(11, nil, "TANK")).scale, "TANK")
        equal(addon.ProfileCodec.encode(core.profiles:outgoingProfile(player.guid, 0), {}, 0), payload)
        equal(profile.combat, combat)
        equal(profile.talents, talents)
        equal(core.profiles:outgoingProfile(player.guid, 0).combat.role, "DAMAGER")
        first.staged = false
        player.talentGroup = 1
        core.profiles:markProfileDirty("talents")
        world:step(1)
        equal(compare("committed"), committed)

        -- The active config changes inside the combat read, before the talent scan.
        local api = core.platform.api
        local getSkill = api.C_SkillInfo.GetSkillLineInfoByID
        local getConfig = api.C_SpecializationInfo.GetCombatConfigIDForSpecGroup
        local changed = false
        api.C_SkillInfo.GetSkillLineInfoByID = function(id)
            changed = true
            return getSkill(id)
        end
        api.C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function(group)
            return changed and 102 or getConfig(group)
        end
        core.profiles:markProfileDirty("combat")
        world:step(1)
        equal(compare("changed"), generic)
        equal(profile.talents.group, 1)
        api.C_SkillInfo.GetSkillLineInfoByID = getSkill
        api.C_SpecializationInfo.GetCombatConfigIDForSpecGroup = getConfig
        core.profiles:markProfileDirty("combat")
        world:step(1)
        equal(compare("committed"), committed)

        -- Remote talent observations lack a shared capture identity, even with a role.
        local received = addon.Store.remoteProfile(core.guild, remote.guid, true)
        received.combat = { role = "DAMAGER", observedAt = at }
        received.talents = { values = { { spellID = 20375, rank = 1 } }, observedAt = at - 1 }
        received.equipment = { ChestSlot = { id = 12, link = World.itemLink(12), observedAt = at } }
        local result = assert(core.upgrades:compare(13, remote.guid))
        equal(result.buildStatus, "unverified-remote")
        equal(result.scale, "physical")
        equal(result.partial, true)
        equal(received.talents.values[1].spellID, 20375)
        core.roster.members[remote.guid].presence = "memberStatusOffline"
        received.lastLogoutAt = at + 42
        local offline = assert(core.upgrades:compare(13, remote.guid))
        equal(offline.observationAge, 42)
        equal(offline.referenceAt, at + 42)
        equal(offline.modelConfidence, "generic")
        equal(offline.dataConfidence, "partial")
        equal(offline.provenance.equipment, "otherCharacterProfile")
        equal(offline.modelSource, "fallback")
        equal(offline.modelSupported, false)
        local reads = 0
        api.C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function(group)
            reads = reads + 1
            return getConfig(group)
        end
        world:step(2)
        equal(reads, 0)
    end
)

test("real build resolution distinguishes low level, hybrid, simulation and reset", function()
    local world = World.new()
    local player = world:player("Hybrid", 1)
    player.classID, player.level = 2, 5
    player.combatRole, player.talentGroup = "DAMAGER", 1
    local nodes = {
        [10] = { ID = 10, activeRank = 0 },
        [11] = { ID = 11, activeRank = 0 },
    }
    player.talentConfigs = { { nodeIDs = { 10, 11 }, nodes = nodes } }
    local core = world:connect(player)
    world:step(4)
    itemAPI(core, {
        [10] = entry(10, 5, { ITEM_MOD_STRENGTH_SHORT = 2 }, { subclass = 0 }),
        [11] = entry(
            11,
            5,
            { ITEM_MOD_STRENGTH_SHORT = 5, ITEM_MOD_SPELL_POWER_SHORT = 5 },
            { subclass = 0 }
        ),
    })
    local profile = core.profiles:localProfile(player.guid)
    local at = core.platform:serverTime()
    profile.equipment = { ChestSlot = { id = 10, link = World.itemLink(10), observedAt = at } }
    local function compare(mode)
        return assert(core.upgrades:compare(11, nil, mode))
    end
    local low = compare()
    equal(low.buildStatus, "committed")
    equal(low.scale, "physical")
    equal(low.modelSource, "fallback")
    equal(low.modelSupported, false)
    equal(low.partial, true)
    equal(#profile.talents.values, 0)

    player.level = 40
    core.roster.members[player.guid].level = 40
    nodes[10] = { ID = 10, activeRank = 1, activeEntry = { entryID = 20375 } }
    nodes[11] = { ID = 11, activeRank = 5, activeEntry = { entryID = 99999 } }
    local revision = core.upgrades.loadoutRevision
    core.profiles:markProfileDirty("talents", true)
    equal(core.upgrades.loadoutRevision, revision + 1)
    equal(core.upgrades.cachedCount, 0)
    equal(compare().modelSource, "fallback")
    world:step(1)
    local hybrid = compare()
    equal(hybrid.scale, "retribution")
    equal(hybrid.modelSource, "inferred")
    equal(hybrid.modelSupported, true)
    assert(hybrid.changes.spellPower.points > 0)
    local identity = Upgrade.resolveBuild(
        core.roster.members[player.guid],
        core.profiles:scoringProfile(player.guid, profile)
    )
    equal(identity.classID, 2)
    equal(identity.specialization, 1)
    equal(identity.group, 1)
    equal(identity.configID, 101)
    equal(identity.level, 40)
    equal(identity.observedAt, profile.talents.observedAt)
    profile.combat.preferred = "TANK"
    -- Engine 6: a declared preferred role overrides the inferred model.
    local declared = compare()
    equal(declared.scale, "TANK")
    equal(declared.modelSource, "fallback")
    local sim = compare("HEALER")
    equal(sim.scale, "HEALER")
    equal(sim.modelSource, "simulation")
    equal(sim.modelSupported, false)
    equal(sim.simulation, "HEALER")
    equal(compare().delta, declared.delta)
    profile.combat.preferred = nil
    equal(compare().delta, hybrid.delta)

    player.combatRole = "HEALER"
    core.profiles:markProfileDirty("combat")
    world:step(1)
    equal(compare().scale, "HEALER")
    equal(compare().modelSource, "fallback")
    player.combatRole = "DAMAGER"
    nodes[10], nodes[11] = { ID = 10, activeRank = 0 }, { ID = 11, activeRank = 0 }
    core.profiles:markProfileDirty("talents")
    equal(compare().modelSource, "fallback")
    world:step(1)
    local reset = compare()
    equal(reset.modelSource, "fallback")
    equal(reset.modelSupported, false)
    equal(reset.delta, low.delta)
    equal(#profile.talents.values, 0)
end)

test("rating fallbacks and cache provenance survive level changes through compare and consumers", function()
    local world = World.new()
    local player = world:player("RatingLocal", 1)
    player.classID, player.level = 2, 39
    local remote = world:player("RatingRemote", 2)
    remote.classID, remote.level = 2, 20
    local core = world:connect(player)
    world:step(4)
    local slot = { slot = "INVTYPE_NECK", subclass = 0 }
    local function neck(id, stats)
        return entry(id, 20, stats, { slot = slot.slot, subclass = slot.subclass })
    end
    local items = {
        [801] = neck(801, { STRENGTH = 1, HIT_RATING = 2 }),
        [802] = neck(802, { STRENGTH = 20, HIT_RATING = 12 }),
        [803] = neck(803, { STRENGTH = 20, HIT_RATING = 2 }),
        [804] = neck(804, { STRENGTH = 20 }),
        [805] = neck(805, { STRENGTH = 20, BLOCK_RATING = 8, HIT_RATING = 2 }),
        [806] = neck(806, { STRENGTH = 20, EXPERTISE_RATING = 8, HIT_RATING = 2 }),
        [807] = neck(807, { STRENGTH = 20, HIT_RATING = 12, CRIT_RATING = 4 }),
        [808] = neck(808, { STRENGTH = 1 }),
        [809] = neck(809, { STRENGTH = 20, HIT_RATING = 2, CRIT_RATING = 4 }),
        [810] = entry(810, 20, { STRENGTH = 10, HIT_RATING = 12 }, { slot = "INVTYPE_FINGER", subclass = 0 }),
        [811] = entry(811, 20, { STRENGTH = 1, HIT_RATING = 2 }, { slot = "INVTYPE_FINGER", subclass = 0 }),
        [812] = entry(812, 20, { STRENGTH = 20, HIT_RATING = 12 }, { slot = "INVTYPE_FINGER", subclass = 0 }),
    }
    itemAPI(core, items)
    local service, api = core.upgrades, core.platform.api
    local member = core.roster.members[player.guid]
    local at = core.platform:serverTime()
    local function row(id)
        return { id = id, link = items[id].link, observedAt = at, linkObservedAt = at }
    end
    local profile = seed(core, 801)
    profile.equipment = { NeckSlot = row(801) }
    profile.combat = { role = "DAMAGER", primary = 1, observedAt = at }
    profile.talents.values = { { spellID = 20375, rank = 1 } }
    core.profiles.buildSnapshot = { talents = profile.talents, combat = profile.combat }
    local received = addon.Store.remoteProfile(core.guild, remote.guid, true)
    received.equipment = { NeckSlot = row(801) }
    received.combat = { role = "DAMAGER", primary = 1, observedAt = at }
    received.talents = profile.talents
    local nativeLevel, factorReads, levelReads = 39, 0, 0
    local hit, crit = 10, 5
    local changeDuringRead = false
    api.CR_HIT_MELEE, api.CR_CRIT_MELEE = 6, 9
    -- Engine 6 caps hit for the player's own comparison and needs the current
    -- percentage. A fixture character at 0% hit keeps every value below the cap.
    api.GetCombatRatingBonus = function()
        return 0
    end
    api.GetHitModifier = function()
        return 0
    end
    api.UnitLevel = function(unit)
        equal(unit, "player")
        levelReads = levelReads + 1
        return nativeLevel
    end
    api.GetCombatRatingBonusForCombatRatingValue = function(rating, value)
        equal(value, 100)
        factorReads = factorReads + 1
        if changeDuringRead then
            nativeLevel = 40
        end
        if rating == api.CR_HIT_MELEE then
            return hit
        end
        return crit
    end
    local function compare(id, guid, mode)
        return assert(service:compare(id, guid, mode))
    end
    local function check(id, partial, guid, mode)
        local result = compare(id, guid, mode)
        assert(result.delta > 0)
        -- Engine 6 reports a capped stat without the current percentage
        -- (another member, a simulation) as capUnknown instead of ratingPartial.
        equal(result.ratingPartial or result.capUnknown, partial)
        equal(result.deltaPartial, partial)
        equal(Upgrade.isRecommendation(result), not partial)
        return result
    end
    local function inventory(id)
        core.private:record().bags = { observedAt = at, containers = { { slots = { { id = id } } } } }
        return addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
    end

    local initial = check(802, false)
    equal(initial.scale, "retribution")
    equal(initial.ratingFactors.hit, 0.1)
    -- Valued through the cap bands below the cap, so compare within rounding.
    assert(math.abs(initial.changes.hit.points - 33.6) < 1e-9)
    equal(factorReads, 2)
    equal(#inventory(802), 1)
    equal(check(802, false).delta, initial.delta)
    equal(factorReads, 2)
    -- A different-level remote has no coherent dedicated build and no local
    -- conversion: ratings use the level-60 table (engine 8), and only the
    -- unknown current hit percentage keeps a hit change diagnostic.
    local beforeLevels, beforeFactors = levelReads, factorReads
    local other = check(802, true, remote.guid)
    equal(other.buildStatus, "unverified-remote")
    equal(other.ratingFactors.hit, 0.1)
    equal(other.ratingPartial, false)
    equal(other.capUnknown, true)
    equal(#service:recipients(802), 0)
    equal(check(803, false, remote.guid).ratingFactors.hit, 0.1)
    equal(#service:recipients(803), 1)
    equal(levelReads, beforeLevels)
    equal(factorReads, beforeFactors)
    -- Engine 6 values the player's own capped hit through the observed
    -- percentage and conversion, also in a generic local simulation.
    check(802, false, nil, "TANK")
    check(803, false, nil, "TANK")
    equal(factorReads, beforeFactors)

    local held = assert(service:loadout(member))
    nativeLevel, hit = 40, 4
    -- While the roster lags the client the level-60 table converts.
    local lagging = check(802, false)
    equal(lagging.ratingFactors.hit, 0.1)
    equal(factorReads, beforeFactors)
    equal(#inventory(802), 1)
    -- A held loadout loses its client conversions and its cap state.
    local stale = assert(service:measure(802, held))
    assert(stale.capUnknown and not Upgrade.isRecommendation(stale))
    check(803, false)
    member.level = 40
    local nextLevel = check(802, false)
    equal(nextLevel.ratingFactors.hit, 0.04)
    assert(math.abs(nextLevel.changes.hit.points - 13.44) < 1e-9)
    equal(factorReads, beforeFactors + 2)
    equal(#inventory(802), 1)
    local newHeld = assert(service:loadout(member))
    local cachedResult = assert(service:measure(802, newHeld))
    equal(rawget(cachedResult, "context"), nil)
    local prepared = newHeld.comparisonEvidence.prepared
    service:invalidateEligibility()
    local invalidated = assert(service:measure(802, newHeld))
    assert(invalidated.capUnknown)
    assert(newHeld.comparisonEvidence.prepared ~= prepared)
    equal(cachedResult.context.ratingFactors.hit, 0.04)
    equal(invalidated.context.ratingFactors.hit, 0.1)
    assert(cachedResult.contextFingerprint ~= invalidated.contextFingerprint)
    equal(check(802, false).ratingFactors.hit, 0.04)
    equal(factorReads, beforeFactors + 4)

    -- A missing or invalid client factor is the level-60 one, next to a valid
    -- client crit conversion. Expertise stays partial: this fixture client
    -- does not answer GetExpertise, so its cap state is unknown.
    for _, invalid in ipairs({ false, 0, -1, 0 / 0, math.huge, "10" }) do
        hit = invalid
        service:invalidateEligibility()
        local absent = check(802, false)
        equal(absent.ratingFactors.hit, 0.1)
        equal(absent.ratingFactors.crit, 0.05)
        equal(#inventory(802), 1)
        check(804, false)
        check(803, false)
        check(805, false)
        check(806, true)
        check(807, false)
        local validOther = check(809, false)
        assert(math.abs(validOther.changes.crit.points - 3.1) < 1e-9)
        equal(#inventory(803), 1)
        equal(#inventory(809), 1)
    end
    hit = nil
    service:invalidateEligibility()
    check(802, false)
    local conversion = api.GetCombatRatingBonusForCombatRatingValue
    api.GetCombatRatingBonusForCombatRatingValue = nil
    service:invalidateEligibility()
    equal(check(807, false).ratingFactors.crit, 1 / 14)
    api.GetCombatRatingBonusForCombatRatingValue = conversion
    hit = 4
    api.CR_HIT_MELEE = nil
    service:invalidateEligibility()
    -- Without CR_HIT_MELEE the current hit percentage is unreadable too.
    equal(check(802, true).capUnknown, true)
    api.CR_HIT_MELEE = 6
    service:invalidateEligibility()
    check(802, false)
    beforeFactors = factorReads
    for _, invalidLevel in ipairs({ false, 0, -1, 39.5, 0 / 0, "40" }) do
        nativeLevel = invalidLevel
        check(802, false)
        check(803, false)
        equal(factorReads, beforeFactors)
    end
    nativeLevel = nil
    check(802, false)
    check(803, false)
    equal(factorReads, beforeFactors)
    nativeLevel = 40
    check(802, false)
    equal(factorReads, beforeFactors + 2)
    -- A level change during the native sampling batch invalidates the batch.
    nativeLevel, member.level, changeDuringRead = 39, 39, true
    equal(check(802, false).ratingFactors.hit, 0.1)
    equal(service.ratingLevel, nil)
    changeDuringRead, member.level = false, 40
    check(802, false)
    -- Rating present only on the proposed side, and unknown versus known empty.
    profile.equipment.NeckSlot = row(808)
    service:invalidateEligibility()
    hit = nil
    -- The level-60 table converts the rating the client no longer answers.
    check(802, false)
    profile.equipment.NeckSlot = { id = false, observedAt = at }
    check(802, false)
    profile.equipment.NeckSlot = nil
    equal(service:compare(802), nil)
    -- Keep the complete positive replacement even when a capped rating
    -- estimate on the other ring (current hit unreadable) would have a
    -- higher but nonconclusive numerical delta.
    api.GetHitModifier = nil
    service:invalidateEligibility()
    profile.equipment.Finger0Slot, profile.equipment.Finger1Slot = row(810), row(811)
    local selected = check(812, false)
    equal(selected.slot, "Finger0Slot")
    equal(selected.partialAlternative.slot, "Finger1Slot")
    equal(selected.partialAlternative.capUnknown, true)
    assert(selected.partialAlternative.delta > selected.delta)
    equal(#inventory(812), 1)
end)

test("armor one kind lighter is suggested by its score, not on an inferred capability", function()
    local world = World.new()
    local player = world:player("ArmorModel", 1)
    player.classID, player.level = 2, 40
    player.combatRole, player.talentGroup = "DAMAGER", 1
    player.talentConfigs = {
        {
            nodeIDs = { 10 },
            nodes = { [10] = { ID = 10, activeRank = 1, activeEntry = { entryID = 20375 } } },
        },
    }
    local peer = world:player("ArmorPeer", 2)
    peer.classID, peer.level = 2, 40
    local core = world:connect(player)
    world:step(4)
    local items = {
        [10] = entry(10, 30, { STRENGTH = 3 }, { subclass = 4 }),
        [11] = entry(11, 30, { SPELL_POWER = 30 }, { subclass = 3 }),
        [12] = entry(12, 30, { SPELL_POWER = 40 }, { subclass = 3, blocked = true }),
        [13] = entry(13, 30, { SPELL_POWER = 50 }, { subclass = 3, required = 41 }),
        [14] = entry(14, 30, { STRENGTH = 1 }, { subclass = 3 }),
        [15] = entry(15, 30, { STRENGTH = 20 }, { subclass = 4 }),
        [16] = entry(16, 30, { STRENGTH = 2 }, { subclass = 2, slot = "INVTYPE_CLOAK" }),
    }
    itemAPI(core, items)
    local api, service = core.platform.api, core.upgrades
    api.Enum.ItemArmorSubclass = { Generic = 0, Cloth = 1, Leather = 2, Mail = 3, Plate = 4 }
    local profile = core.profiles:localProfile(player.guid)
    local at = core.platform:serverTime()
    local function row(id)
        return { id = id, link = items[id].link, observedAt = at, linkObservedAt = at }
    end
    profile.equipment = { ChestSlot = row(10) }
    service:dirty(true)
    local function inventory(id)
        core.private:record().bags = { observedAt = at, containers = { { slots = { { id = id } } } } }
        return addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
    end
    local result = assert(service:compare(11))
    equal(result.modelSupported, true)
    equal(result.scale, "retribution")
    equal(result.modelConfidence, "heuristic")
    equal(result.modelKind, "specific")
    equal(result.deltaRaw, result.delta)
    equal(result.explanationConsistent, true)
    equal(result.eligibility.state, "known")
    -- Engine 6: lighter armor stays within the preference and is marked lighter.
    equal(result.outsideArmorPreference, false)
    equal(result.lighterArmor, true)
    equal(result.deltaPartial, false)
    equal(result.item.eligibility.value, true)
    assert(result.delta > 0 and Upgrade.isRecommendation(result))
    equal(#inventory(11), 1)
    -- Owned already: nothing more to get from it.
    equal(service:compare(11, nil, nil, true), nil)
    core.private:record().bags = nil
    equal(assert(service:compare(11, nil, nil, true)).delta, result.delta)
    local denied, reason, candidate = service:compare(12)
    equal(denied, nil)
    equal(reason, "upgradeIneligible")
    equal(candidate.eligible, false)
    equal(candidate.eligibility.value, false)
    equal(#inventory(12), 0)
    equal(service:compare(13), nil)
    equal(#inventory(13), 0)
    assert(assert(service:compare(14)).delta < 0)
    equal(#inventory(14), 0)
    equal(#inventory(15), 1)
    local canUse = api.C_PlayerInfo.CanUseItem
    api.C_PlayerInfo.CanUseItem = function() end
    local _, _, notRead = service:compare(11)
    equal(notRead.eligible, nil)
    equal(notRead.eligibility.state, "missing")
    equal(#inventory(11), 0)
    api.C_PlayerInfo.CanUseItem = canUse
    local sim = assert(service:compare(11, nil, "physical"))
    equal(sim.modelSupported, false)
    -- Lighter armor is not outside the preference, so even an unsupported
    -- local simulation is judged by its score alone.
    equal(sim.armorConditional, nil)
    equal(sim.lighterArmor, true)
    equal(Upgrade.isRecommendation(sim), sim.delta > 0)

    local received = addon.Store.remoteProfile(core.guild, peer.guid, true)
    received.equipment = { ChestSlot = row(10), BackSlot = row(16) }
    received.combat = { armor = {}, observedAt = at }
    local nativeCalls = 0
    api.C_PlayerInfo.CanUseItem = function()
        nativeCalls = nativeCalls + 1
        return true
    end
    api.C_SpellBook = api.C_SpellBook or {}
    api.C_SpellBook.IsSpellKnown = function()
        nativeCalls = nativeCalls + 1
        return true
    end
    api.GetCombatRatingBonusForCombatRatingValue = function()
        nativeCalls = nativeCalls + 1
        return 1
    end
    local unknown, issue, unconfirmed = service:compare(11, peer.guid)
    equal(unknown, nil)
    equal(issue, "upgradeEligibilityUnknown")
    equal(unconfirmed.eligible, nil)
    equal(unconfirmed.eligibility.state, "missing")
    -- An equipped cloak does not establish material-armor proficiency.
    -- An absent/false proficiency entry is not a native denial either.
    received.combat.armor[8737] = false
    local _, unknownReason, missing = service:compare(11, peer.guid)
    equal(unknownReason, "upgradeEligibilityUnknown")
    equal(missing.eligible, nil)
    received.combat.armor[8737] = true
    local inferred = assert(service:compare(11, peer.guid))
    equal(inferred.item.eligibility.state, "inferred")
    equal(inferred.modelSupported, false)
    assert(inferred.armorConditional and not Upgrade.isRecommendation(inferred))
    local preferred = assert(service:compare(15, peer.guid))
    equal(preferred.outsideArmorPreference, false)
    equal(preferred.item.eligibility.state, "inferred")
    assert(preferred.armorConditional and not Upgrade.isRecommendation(preferred))
    local _, remoteReason, tooHigh = service:compare(13, peer.guid)
    equal(remoteReason, "upgradeIneligible")
    equal(tooHigh.eligible, false)
    equal(tooHigh.eligibility.state, "known")
    equal(#service:recipients(11), 0)
    equal(#service:recipients(15), 0)
    -- A missing armor enum is not a reason to bypass the slot-level confidence gate.
    api.Enum.ItemClass.Armor = nil
    service:invalidateEligibility()
    local unmapped = assert(service:compare(15, peer.guid))
    assert(unmapped.armorConditional and not Upgrade.isRecommendation(unmapped))
    equal(nativeCalls, 0)
end)

local function bagEvidence(render)
    local world = World.new()
    local player = world:player("Carrier", 1)
    player.classID, player.level = 1, 40
    local peer = world:player("CarrierPeer", 2)
    peer.classID, peer.level = 1, 40
    local core = world:connect(player)
    world:step(4)
    local function bag(id, slots, subclass, family)
        local template = string.format("Borsa (%d posti)", slots)
        return entry(id, 10, {}, {
            slot = "INVTYPE_BAG",
            class = 1,
            subclass = subclass,
            family = family,
            lines = { { type = 0, leftText = template } },
        })
    end
    local items = {
        [200] = bag(200, 10, 0, 0),
        [201] = bag(201, 14, 0, 0),
        [202] = bag(202, 8, 2, 32),
        [203] = bag(203, 16, 11, 0),
        [204] = bag(204, 20, 0, 0),
        [210] = bag(210, 18, 0, 0),
        [211] = bag(211, 20, 2, 32),
        [212] = bag(212, 28, 11, 0),
        [213] = bag(213, 10, 4, 64),
        [214] = bag(214, 6, 0, 0),
        [215] = bag(215, 30, 11, 64),
        [216] = bag(216, 18, 0, 0),
        [217] = bag(217, 18, 0, 0),
        [218] = bag(218, 18, 0, 0),
        [219] = bag(219, 18, 0, 0),
        [220] = bag(220, 18, 0, 0),
        [221] = bag(221, 18, 0, 0),
        [222] = bag(222, 18, 0, 0),
        [230] = entry(230, 10, { STRENGTH = 3 }, { subclass = 4 }),
        [231] = entry(231, 10, { STRENGTH = 4 }, { subclass = 4 }),
    }
    items[215].slot = "INVTYPE_REAGENTBAG"
    items[216].lines[2] = { type = 0, leftText = "Borsa (28 posti)" }
    items[217].lines[2] = { type = 0, leftText = "Borsa (18 posti)" }
    items[218].lines = { { type = 0, leftText = "Borsa" } }
    items[219].uniqueness = { unique = true }
    items[220].uniqueness = { unique = true, limit = 1 }
    items[221].blocked = true
    items[222].family = nil
    -- A bag is never a combat-score item, even if a stat table is returned.
    items[210].stats = { STRENGTH = 500 }
    itemAPI(core, items)
    local profile = seed(core, 230)
    local api = core.platform.api
    api.Enum.ItemClass.Container = 1
    api.Enum.ItemContainerSubclass = { Bag = 0, Reagent = 11 }
    api.Enum.BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5 }
    api.C_Container = {}
    api.CONTAINER_SLOTS = "%2$s (%1$d posti)"
    api.C_Item.GetItemFamily = function(input)
        return items[type(input) == "number" and input or addon.Order.item(input)].family
    end
    local installed = { 200, 201, 202, 204, 203 }
    local currentSizes, free = { 10, 14, 8, 20, 16 }, { 1, 3, 2, 9, 7 }
    api.GetInventoryItemID = function(_, slot)
        return installed[slot - 20]
    end
    api.C_Container.ContainerIDToInventoryID = function(bagIndex)
        return bagIndex + 20
    end
    api.C_Container.GetContainerNumSlots = function(bagIndex)
        return currentSizes[bagIndex]
    end
    api.C_Container.GetContainerNumFreeSlots = function(bagIndex)
        return free[bagIndex], items[installed[bagIndex]].family
    end
    local service = core.upgrades
    local at = core.platform:serverTime()
    local function inventory(...)
        local slots = {}
        for _, id in ipairs({ ... }) do
            slots[#slots + 1] = { id = id }
        end
        core.private:record().bags = { observedAt = at, containers = { { slots = slots } } }
        return addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
    end
    local generic = assert(core.upgrades:compare("210"))
    equal(generic.metric, "capacity")
    equal(generic.comparisonMetric, "capacity")
    equal(generic.modelConfidence, "notApplicable")
    equal(generic.baselineCapacity, 10)
    equal(generic.candidateCapacity, 18)
    equal(generic.baselineScore, nil)
    equal(generic.itemLevels, nil)
    equal(generic.deltaRaw, 8)
    equal(generic.contributions[1].unit, "slots")
    equal(generic.contributions[1].weightedChange, 8)
    equal(generic.explanationConsistent, true)
    equal(generic.equippedIdentities[generic.replacementSlots[1]].id, 200)
    equal(generic.context.bagSlots.Bag_1.size, 10)
    equal(generic.delta, 8)
    equal(generic.bag.id, 200)
    equal(generic.bag.used, 9)
    equal(generic.baseline, 10)
    equal(generic.value, 18)
    equal(generic.changes, nil)
    equal(generic.deltaPartial, false)
    equal(next(generic.item.stats), nil)
    assert(Upgrade.isRecommendation(generic))
    if render then
        core.private:record().bags =
            { observedAt = at, containers = { { slots = { { id = 210, link = items[210].link } } } } }
        render(core, 210, generic, false)
        return
    end
    local rows = addon.UpgradeSuggestions.merge(inventory(210, 231))
    equal(#rows, 2)
    equal(rows[1].id, 231)
    equal(rows[2].comparison.metric, "capacity")
    local herb = assert(core.upgrades:compare("211"))
    equal(herb.bag.id, 202)
    equal(herb.delta, 12)
    local reagent = assert(core.upgrades:compare("212"))
    equal(reagent.bag.id, 203)
    equal(reagent.item.bagKind, "reagent")
    equal(core.upgrades:compare("214").delta, -4)
    equal(#inventory(214), 0)
    local _, reagentFamily = service:compare(215)
    equal(reagentFamily, "upgradeBagFamily")
    equal(#inventory(215), 0)
    local _, capacityConflict, conflicting = service:compare(216)
    equal(capacityConflict, "upgradeBagUnknown")
    equal(conflicting.capacity, nil)
    equal(conflicting.capacityConflict, true)
    equal(#inventory(216), 0)
    equal(assert(service:compare(217)).delta, 8)
    equal(assert(service:compare(219)).delta, 8)
    installed[4], currentSizes[4] = 219, 18
    local _, uniqueEquipped = service:compare(219)
    equal(uniqueEquipped, "upgradeIneligible")
    installed[4], currentSizes[4] = 204, 20
    local _, missingCapacity = service:compare(218)
    equal(missingCapacity, "upgradeBagUnknown")
    equal(#inventory(218), 0)
    local _, incompleteUnique = service:compare(220)
    equal(incompleteUnique, "upgradeBagUnknown")
    equal(#inventory(220), 0)
    local _, denied = service:compare(221)
    equal(denied, "upgradeIneligible")
    equal(#inventory(221), 0)
    local _, missingFamily = service:compare(222)
    equal(missingFamily, "upgradeLoading")
    equal(#inventory(222), 0)
    local _, family = core.upgrades:compare("213")
    equal(family, "upgradeBagFamily")
    currentSizes[1] = nil
    local partial = assert(core.upgrades:compare("210"))
    equal(partial.bag.id, 201)
    equal(partial.partial, true)
    equal(partial.baseline, 14)
    equal(partial.delta, 4)
    -- An unread slot is not counted; a different known compatible positive swap still exists.
    equal(#inventory(210), 1)
    local _, uncertainUnique = service:compare(219)
    equal(uncertainUnique, "upgradeBagUnknown")
    equal(#inventory(219), 0)
    installed[1] = nil
    currentSizes[1] = 0
    local empty = assert(service:compare(210))
    equal(empty.baseline, 0)
    equal(empty.bag.ordinal, 1)
    equal(empty.bag.id, nil)
    equal(empty.delta, 18)
    equal(#empty.previous, 0)
    equal(#inventory(210), 1)
    -- Same missing ID, but without a successful capacity read: no assumed empty slot.
    currentSizes[1] = nil
    equal(assert(service:compare(210)).delta, 4)
    currentSizes[2] = 20
    equal(assert(service:compare(210)).delta, -2)
    equal(#inventory(210), 0)
    -- Capacity zero paired with a present item ID is inconsistent, not a free slot.
    installed[1], currentSizes[1] = 200, 0
    equal(assert(service:compare(210)).delta, -2)
    equal(#inventory(210), 0)
    currentSizes[2], currentSizes[4] = nil, nil
    local noKnown, unknownSlot = service:compare(210)
    equal(noKnown, nil)
    equal(unknownSlot, "upgradeBagUnknown")
    equal(#inventory(210), 0)
    -- A reagent bag never falls back to regular slots.
    currentSizes[5] = nil
    local _, unknownReagent = service:compare(212)
    equal(unknownReagent, "upgradeBagUnknown")
    equal(#inventory(212), 0)
    currentSizes[5], installed[5] = 0, nil
    local emptyReagent = assert(service:compare(212))
    equal(emptyReagent.delta, 28)
    equal(emptyReagent.baseline, 0)
    equal(#inventory(212), 1)
    -- Without a reagent-subclass mapping, do not infer a regular specialty slot.
    api.Enum.ItemContainerSubclass.Reagent = nil
    service:invalidateEligibility()
    local _, unmappedFamily = service:compare(211)
    equal(unmappedFamily, "upgradeUnsupported")
    equal(#inventory(211), 0)
    equal(assert(service:compare(215)).bag.ordinal, 1)
    api.Enum.ItemContainerSubclass.Reagent = 11
    service:invalidateEligibility()
    -- The remote profile is synthetic; it must not trigger local bag/use queries.
    local received = addon.Store.remoteProfile(core.guild, peer.guid, true)
    received.equipment = profile.equipment
    received.combat = { observedAt = at }
    local localReads = 0
    api.C_PlayerInfo.CanUseItem = function()
        localReads = localReads + 1
        return true
    end
    api.GetInventoryItemID = function()
        localReads = localReads + 1
        return nil
    end
    api.C_Container.GetContainerNumSlots = function()
        localReads = localReads + 1
        return 0
    end
    local remote, remoteIssue = service:compare(210, peer.guid)
    equal(remote, nil)
    equal(remoteIssue, "upgradeBagLocal")
    equal(localReads, 0)
    equal(addon.BagUpgrade.capacity("18 Slots Herb Bag", "%d Slots %s"), 18)
    equal(addon.BagUpgrade.capacity("Required level 18", "%d Slots %s"), nil)
end

test(
    "permanent modifications, observed trigger effects and set observations preserve native scoring",
    function()
        local world = World.new()
        local player = world:player("Armorer", 1)
        player.classID, player.level = 1, 40
        local core = world:connect(player)
        world:step(4)
        local items = {
            [20] = entry(20, 30, { ITEM_MOD_STRENGTH_SHORT = 4 }, { set = 7 }),
            [21] = entry(21, 31, { ITEM_MOD_STRENGTH_SHORT = 5 }, { slot = "INVTYPE_SHOULDER", set = 7 }),
            [22] = entry(22, 35, { ITEM_MOD_STRENGTH_SHORT = 5 }, { set = 8 }),
        }
        itemAPI(core, items)
        local profile = seed(core, 20)
        profile.equipment.ShoulderSlot =
            { id = 21, link = items[21].link, observedAt = profile.equipment.ChestSlot.observedAt }
        local api = core.platform.api
        api.Enum.TooltipDataLineType.ItemEnchantmentPermanent = 15
        local info = api.C_Item.GetItemInfo
        api.C_Item.GetItemInfo = function(query)
            local values = { info(query) }
            if type(query) == "string" and query:find("item:22:", 1, true) then
                values[2] = query
            end
            return unpack(values, 1, 17)
        end
        local stats = api.C_Item.GetItemStats
        api.C_Item.GetItemStats = function(query)
            if query:find("item:22:71", 1, true) then
                return { ITEM_MOD_STRENGTH_SHORT = 9 }
            end
            return stats(query)
        end
        api.C_Item.GetItemUpgradeInfo = function()
            return { currentLevel = 2, maxLevel = 4 }
        end
        local tooltip = api.C_TooltipInfo.GetHyperlink
        api.C_TooltipInfo.GetHyperlink = function(link)
            if link:find("item:22:71", 1, true) then
                return {
                    lines = {
                        { type = 0, leftText = "Fixture 22" },
                        { type = 15, leftText = "Rinforzo +4 Forza" },
                        { type = 45, leftText = "Effetto osservato" },
                    },
                }
            end
            return tooltip(link)
        end
        local result = assert(core.upgrades:compare(World.itemLink(22, nil, 71)))
        assert(math.abs(result.delta - 1.1) < 1e-9)
        equal(result.item.enchantStats.strength, 4)
        equal(result.item.effects[1].kind, "enchant")
        equal(result.item.effects[2].kind, "trigger")
        equal(result.item.effects[2].trigger, "onEquip")
        equal(result.item.effects[2].source, "C_TooltipInfo.GetHyperlink")
        equal(result.effectPartial, true)
        equal(result.effectDelta, 0)
        assert(not Upgrade.isRecommendation(result))
        equal(result.item.upgradeRank.maximum, 4)
        equal(result.sets[1].before, 2)
        equal(result.sets[1].after, 1)
        equal(result.sets[1].complete, false)
        equal(result.sets[2].after, 1)
        assert(result.partial)

        local unknown = assert(core.upgrades:compare(World.itemLink(22, nil, 72)))
        -- An enchant the client does not describe is simply left out.
        equal(unknown.item.enchantStats, nil)
        assert(math.abs(unknown.delta - 1.1) < 1e-9)
        equal(unknown.item.partial, false)
    end
)

test(
    "real ranged and jewelry comparisons preserve eligibility, unique alternatives and unknown slots",
    function()
        local world = World.new()
        local player = world:player("RangedJewelry", 1)
        player.classID, player.level = 3, 40
        player.combatRole, player.talentGroup = "DAMAGER", 1
        player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
        local remote = world:player("RangedPeer", 2)
        remote.classID, remote.level = 3, 40
        local core = world:connect(player)
        core.platform.api.C_SpecializationInfo.GetSpecializationInfo = function()
            return 1, "Specializzazione fixture", nil, nil, "DAMAGER", 2
        end
        world:step(4)
        local function ranged(id, slot, subclass, dps, blocked)
            return entry(id, 30, { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps, AGILITY = 1 }, {
                slot = slot,
                class = 2,
                subclass = subclass,
                blocked = blocked,
            })
        end
        local function jewel(id, slot, agility, uniqueness, partial)
            local stats = { AGILITY = agility }
            if partial then
                stats.UNKNOWN_STAT = 3
            end
            return entry(id, 30, stats, { slot = slot, subclass = 0, uniqueness = uniqueness })
        end
        local function unique(category, limit)
            return { unique = true, category = category, limit = limit }
        end
        local ring, trinket = "INVTYPE_FINGER", "INVTYPE_TRINKET"
        local items = {
            [100] = ranged(100, "INVTYPE_RANGED", 2, 10),
            [101] = ranged(101, "INVTYPE_RANGEDRIGHT", 19, 20),
            [102] = ranged(102, "INVTYPE_RANGEDRIGHT", 19, 30, true),
            [103] = ranged(103, "INVTYPE_RANGEDRIGHT", 19, nil),
            [104] = ranged(104, "INVTYPE_THROWN", 16, 25),
            [105] = ranged(105, "INVTYPE_RANGEDRIGHT", 99, 40),
            [106] = entry(
                106,
                30,
                { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 50 },
                { slot = "INVTYPE_WEAPONMAINHAND", class = 2, subclass = 7 }
            ),
            [107] = entry(
                107,
                30,
                { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 20 },
                { slot = "INVTYPE_WEAPONOFFHAND", class = 2, subclass = 7 }
            ),
            [108] = entry(
                108,
                30,
                { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 60 },
                { slot = "INVTYPE_WEAPONMAINHAND", class = 2, subclass = 7 }
            ),
            [109] = ranged(109, "INVTYPE_RANGED", 2, 20),
            [110] = jewel(110, ring, 3),
            [111] = jewel(111, ring, 1, nil, true),
            [112] = jewel(112, ring, 12),
            [113] = jewel(113, ring, 15, unique(8, 1)),
            [114] = jewel(114, ring, 7, unique(8, 1)),
            [115] = jewel(115, ring, 6, unique()),
            [116] = jewel(116, ring, 20, unique()),
            [117] = jewel(117, ring, 20, unique(8)),
            [118] = jewel(118, ring, 20, unique(10, 2)),
            [119] = jewel(119, ring, 3, unique(10, 2)),
            [120] = jewel(120, trinket, 2),
            [121] = jewel(121, trinket, 10, unique(9, 1)),
            [122] = jewel(122, trinket, 4, unique(9, 1)),
            [123] = jewel(123, trinket, 12),
            [124] = jewel(124, trinket, 4, unique(8, 1)),
        }
        local variant = "item:113:0:0:0:0:0:0:101"
        items[variant] = jewel(113, ring, 25, unique(8, 1))
        items[variant].link = "|H" .. variant .. "|h[Variant]|h"
        itemAPI(core, items)
        local api, service = core.platform.api, core.upgrades
        api.Enum.ItemWeaponSubclass.Bows = 2
        api.Enum.ItemWeaponSubclass.Wand = 19
        api.Enum.ItemWeaponSubclass.Thrown = 16
        local profile = core.profiles:localProfile(player.guid)
        local at = core.platform:serverTime()
        local function row(id)
            return id == false and { id = false, observedAt = at }
                or id and { id = id, link = items[id].link, observedAt = at, linkObservedAt = at }
                or nil
        end
        local function wear(a, b, slotA, slotB)
            profile.equipment = { [slotA] = row(a), [slotB] = row(b) }
            service:dirty(true)
        end
        local function inventory(id)
            core.private:record().bags = { observedAt = at, containers = { { slots = { { id = id } } } } }
            return addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
        end
        local function check(id, slot, partial, recommend, guid)
            local result = assert(service:compare(id, guid))
            equal(result.slot, slot)
            equal(#result.replace, 1)
            equal(result.deltaPartial, partial)
            equal(not not Upgrade.isRecommendation(result), recommend)
            if not guid then
                equal(#inventory(id), recommend and 1 or 0)
            end
            return result
        end
        wear(100, nil, "RangedSlot", "MainHandSlot")
        -- Engine 6 Hunter weights: ranged DPS 3.2, melee weapon DPS 0.2.
        local function close(value, expected)
            assert(math.abs(value - expected) < 1e-9, tostring(value) .. " ~= " .. tostring(expected))
        end
        local result = check(101, "RangedSlot", false, true)
        close(result.delta, 10 * 3.2)
        profile.equipment.MainHandSlot = row(106)
        profile.equipment.SecondaryHandSlot = row(107)
        service:dirty(true)
        local withHands = check(101, "RangedSlot", false, true)
        equal(withHands.delta, result.delta)
        equal(withHands.equipped.MainHandSlot, nil)
        equal(withHands.equipped.SecondaryHandSlot, nil)
        -- Hunter ranged damage outweighs the same melee DPS gain.
        profile.equipment.SecondaryHandSlot = row(false)
        service:dirty(true)
        local bow = check(109, "RangedSlot", false, true)
        local sword = assert(service:compare(108))
        equal(sword.slot, "MainHandSlot")
        -- The unread weapon oil never counts.
        equal(sword.temporaryPartial, true)
        equal(sword.deltaPartial, false)
        equal(not not Upgrade.isRecommendation(sword), true)
        close(bow.delta, 10 * 3.2)
        close(sword.delta, 10 * 0.2)
        equal(bow.modelKind, "generic")
        equal(sword.modelKind, "generic")
        equal(sword.equipped.RangedSlot, nil)
        equal(result.item.skill, 228)
        equal(result.item.eligibility.state, "known")
        equal(check(104, "RangedSlot", false, true).item.skill, 176)
        equal(check(105, "RangedSlot", false, true).item.skill, nil)
        local missing = check(103, "RangedSlot", true, false)
        equal(missing.item.eligibility.state, "known")
        equal(missing.item.stats.weaponDps, nil)
        local denied, reason = service:compare(102)
        equal(denied, nil)
        equal(reason, "upgradeIneligible")
        wear(false, nil, "RangedSlot", "SecondaryHandSlot")
        equal(check(101, "RangedSlot", false, true).baseline, 0)
        wear(nil, false, "RangedSlot", "MainHandSlot")
        equal(service:compare(101), nil)
        local received = addon.Store.remoteProfile(core.guild, remote.guid, true)
        received.equipment = { RangedSlot = row(100) }
        received.combat = { skills = { [228] = { rank = 100 } }, observedAt = at }
        local native = api.C_PlayerInfo.CanUseItem
        api.C_PlayerInfo.CanUseItem = function()
            error("remote must not query local eligibility")
        end
        result = check(101, "RangedSlot", true, false, remote.guid)
        equal(result.rangedPartial, true)
        equal(result.item.eligibility.state, "inferred")
        equal(service:compare(105, remote.guid), nil)
        received.combat.skills[228].rank = 0
        equal(service:compare(101, remote.guid), nil)
        received.combat.skills[228] = nil
        equal(service:compare(101, remote.guid), nil)
        api.C_PlayerInfo.CanUseItem = native

        wear(110, 111, "Finger0Slot", "Finger1Slot")
        result = check(112, "Finger0Slot", false, true)
        equal(result.partialAlternative.slot, "Finger1Slot")
        assert(result.partialAlternative.delta > result.delta)
        wear(114, 110, "Finger0Slot", "Finger1Slot")
        equal(check(113, "Finger0Slot", false, true).equipped.Finger0Slot.id, 114)
        wear(113, 110, "Finger0Slot", "Finger1Slot")
        equal(service:compare(113), nil)
        equal(#inventory(113), 0)
        local upgradedVariant = assert(service:compare(items[variant].link))
        equal(upgradedVariant.slot, "Finger0Slot")
        equal(upgradedVariant.delta, 10)
        equal(upgradedVariant.deltaPartial, false)
        wear(119, 110, "Finger0Slot", "Finger1Slot")
        equal(check(118, "Finger0Slot", false, true).delta, 17)
        -- The known same-category trinket is retained in both ring alternatives.
        wear(110, false, "Finger0Slot", "Finger1Slot")
        profile.equipment.Trinket0Slot = row(124)
        service:dirty(true)
        equal(service:compare(113), nil)
        equal(#inventory(113), 0)
        wear(110, nil, "Finger0Slot", "Finger1Slot")
        equal(check(113, "Finger0Slot", true, false).uniquePartial, true)
        wear(110, false, "Finger0Slot", "Finger1Slot")
        equal(check(113, "Finger1Slot", false, true).baseline, 0)
        wear(115, 110, "Finger0Slot", "Finger1Slot")
        result = check(116, "Finger0Slot", false, true)
        equal(result.partialAlternative.slot, "Finger1Slot")
        equal(result.partialAlternative.uniquePartial, true)
        equal(check(117, "Finger1Slot", true, false).uniquePartial, true)
        wear(120, 122, "Trinket0Slot", "Trinket1Slot")
        equal(check(121, "Trinket1Slot", false, true).equipped.Trinket1Slot.id, 122)
        wear(121, 120, "Trinket0Slot", "Trinket1Slot")
        equal(service:compare(121), nil)
        wear(nil, 120, "Trinket0Slot", "Trinket1Slot")
        equal(check(123, "Trinket1Slot", true, false).uniquePartial, true)
        wear(false, 120, "Trinket0Slot", "Trinket1Slot")
        equal(check(123, "Trinket0Slot", false, true).baseline, 0)

        -- The client names no category for an item that is unique by itself.
        -- Its text tells it from one whose category was left out.
        api.ITEM_UNIQUE, api.ITEM_UNIQUE_EQUIPPABLE = "Unique", "Unique-Equipped"
        local function told(id, stamina, text)
            items[id] = jewel(id, trinket, stamina, unique())
            items[id].lines = { { type = 0, leftText = "Fixture " .. id }, { type = 0, leftText = text } }
        end
        told(125, 2, "Unique-Equipped")
        told(126, 4, "Unique")
        told(127, 12, "Unique-Equipped")
        told(128, 14, "Unique-Equipped: Fixtures (1)")
        told(129, 5, "Unique-Equipped: Fixtures (1)")
        wear(125, 126, "Trinket0Slot", "Trinket1Slot")
        equal(check(127, "Trinket0Slot", false, true).delta, 10)
        equal(check(128, "Trinket0Slot", false, true).delta, 12)
        wear(125, 129, "Trinket0Slot", "Trinket1Slot")
        equal(check(127, "Trinket0Slot", false, true).delta, 10)
        result = check(128, "Trinket1Slot", false, true)
        equal(result.partialAlternative.slot, "Trinket0Slot")
        equal(result.partialAlternative.uniquePartial, true)
        -- A second copy is refused as ever.
        wear(127, 126, "Trinket0Slot", "Trinket1Slot")
        equal(service:compare(127), nil)
    end
)

-- U11-1 synthetic set rules: invented IDs, thresholds and quantities, never
-- a Forever catalogue. These fixtures exercise the actual comparison engine.
local syntheticSet = 900001
local function setPiece(id, invType, stats)
    local item = gear(id, invType, stats)
    item.setID = syntheticSet
    return item
end

local function knownEquipment()
    local equipment = {}
    for _, slot in ipairs(addon.Profile.slots) do
        equipment[slot] = false
    end
    return equipment
end

local function syntheticSets()
    return {
        [syntheticSet] = {
            source = "syntheticFixture",
            complete = true,
            members = { [900011] = true, [900012] = true, [900013] = true, [900014] = true },
            bonuses = {
                {
                    threshold = 2,
                    stat = "stamina",
                    amount = 5,
                    unit = "points",
                    excludedFromItemStats = true,
                },
                { threshold = 3, stat = "stamina", amount = 7, unit = "points" },
            },
        },
    }
end

local function setContext()
    return Upgrade.context({ classID = 1, level = 40 }, { combat = { role = "TANK" } }, 1, true, "TANK")
end

local function closeScore(actual, expected)
    assert(math.abs(actual - expected) < 0.000001, tostring(actual) .. " != " .. tostring(expected))
end

local function checkSetAccounting(result)
    closeScore(result.delta, result.value - result.baseline)
    closeScore(result.delta, result.itemDelta + result.setDelta)
    local sum = 0
    for _, line in pairs(result.changes) do
        sum = sum + line.points
    end
    closeScore(sum, result.delta)
end

test("synthetic set thresholds add and subtract only distinct newly active flat bonuses", function()
    local context, definitions = setContext(), syntheticSets()
    local equipment = knownEquipment()
    local old = gear(900020, "INVTYPE_CHEST", { stamina = 2 })
    local candidate = setPiece(900012, "INVTYPE_CHEST", { stamina = 4 })
    equipment.HeadSlot = setPiece(900011, "INVTYPE_HEAD", { stamina = 1 })
    equipment.ChestSlot = old
    local gain = assert(Upgrade.compare(candidate, equipment, context, definitions))
    equal(gain.sets[1].id, syntheticSet)
    equal(gain.sets[1].before, 1)
    equal(gain.sets[1].after, 2)
    equal(gain.sets[1].complete, true)
    equal(gain.sets[1].state, "modeled")
    local bonus = gain.sets[1].bonuses[1]
    equal(#gain.sets[1].bonuses, 1)
    equal(bonus.threshold, 2)
    equal(bonus.before, false)
    equal(bonus.after, true)
    equal(bonus.source, "syntheticFixture")
    closeScore(bonus.points, 5 * context.weights.stamina)
    equal(gain.changes.stamina.delta, 7)
    closeScore(gain.itemDelta, 2 * context.weights.stamina)
    closeScore(gain.setDelta, 5 * context.weights.stamina)
    equal(gain.setPartial, false)
    equal(gain.deltaPartial, false)
    assert(Upgrade.isRecommendation(gain))
    checkSetAccounting(gain)
    equal(equipment.ChestSlot, old)
    equal(candidate.stats.stamina, 4)
    local view = addon.UpgradeComparisonView:effects(gain)
    equal(view[2], addon.L.upgradeSetThreshold:format(2, addon.L.upgradeSetActivated))
    equal(view[3], addon.L.upgradeSetContribution:format("+7.00"))

    equipment.ChestSlot = candidate
    local loss = assert(Upgrade.compare(old, equipment, context, definitions))
    equal(loss.sets[1].before, 2)
    equal(loss.sets[1].after, 1)
    equal(loss.sets[1].bonuses[1].before, true)
    equal(loss.sets[1].bonuses[1].after, false)
    closeScore(loss.setDelta, -gain.setDelta)
    closeScore(loss.delta, -gain.delta)
    equal(loss.changes.stamina.delta, -7)
    checkSetAccounting(loss)
    local sameThreshold = setPiece(900013, "INVTYPE_CHEST", { stamina = 6 })
    local unchanged = assert(Upgrade.compare(sameThreshold, equipment, context, definitions))
    equal(unchanged.sets[1].state, "unchanged")
    equal(#unchanged.sets[1].bonuses, 0)
    equal(unchanged.setDelta, 0)
    equal(unchanged.changes.stamina.delta, 2)
    equal(unchanged.setPartial, false)
    assert(Upgrade.isRecommendation(unchanged))
    -- Without a verified definition, same count of different pieces is not proof.
    local noCatalogue = assert(Upgrade.compare(sameThreshold, equipment, context))
    equal(noCatalogue.sets[1].state, "unknownBonuses")
    equal(noCatalogue.setPartial, true)
    equal(noCatalogue.setDelta, 0)
end)

test(
    "synthetic set multislot loss retains supported contribution but gates unknown effect and inclusion",
    function()
        local context, definitions = setContext(), syntheticSets()
        local equipment = knownEquipment()
        equipment.HeadSlot = setPiece(900011, "INVTYPE_HEAD", { stamina = 1 })
        equipment.MainHandSlot = setPiece(900012, "INVTYPE_WEAPON", { stamina = 2 })
        equipment.SecondaryHandSlot = setPiece(900013, "INVTYPE_WEAPON", { stamina = 3 })
        local candidate = gear(900020, "INVTYPE_2HWEAPON", { stamina = 30 })
        local result = assert(Upgrade.compare(candidate, equipment, context, definitions))
        equal(#result.replace, 2)
        equal(result.sets[1].before, 3)
        equal(result.sets[1].after, 1)
        equal(result.sets[1].state, "unknownEffect")
        equal(#result.sets[1].bonuses, 2)
        equal(result.sets[1].bonuses[1].state, "modeled")
        equal(result.sets[1].bonuses[2].threshold, 3)
        equal(result.sets[1].bonuses[2].state, "unknownEffect")
        equal(result.sets[1].bonuses[2].points, nil)
        equal(result.sets[1].bonuses[2].amount, nil)
        closeScore(result.itemDelta, 25 * context.weights.stamina)
        closeScore(result.setDelta, -5 * context.weights.stamina)
        equal(result.changes.stamina.delta, 20)
        equal(result.setPartial, true)
        equal(result.deltaPartial, true)
        assert(result.delta > 0 and not Upgrade.isRecommendation(result))
        checkSetAccounting(result)
        local lines = addon.UpgradeComparisonView:effects(result)
        -- The bonus nobody can value is named by its threshold, without a note.
        equal(lines[#lines], addon.L.upgradeSetThreshold:format(3, addon.L.upgradeSetDeactivated))
        -- A source without evidence of exclusion cannot add its apparent stat twice.
        definitions[syntheticSet].bonuses[1].excludedFromItemStats = false
        local noDouble = assert(Upgrade.compare(candidate, equipment, context, definitions))
        equal(noDouble.setDelta, 0)
        equal(noDouble.changes.stamina.delta, 25)
        equal(noDouble.setPartial, true)
        checkSetAccounting(noDouble)
        -- A non-synthetic or wrong-unit definition is never admitted.
        definitions[syntheticSet].source = "historicalReference"
        local historic = assert(Upgrade.compare(candidate, equipment, context, definitions))
        equal(historic.sets[1].state, "unknownBonuses")
        equal(historic.setDelta, 0)
        definitions[syntheticSet].source = "syntheticFixture"
        definitions[syntheticSet].bonuses[1].excludedFromItemStats = true
        definitions[syntheticSet].bonuses[1].unit = "rating"
        local wrongUnit = assert(Upgrade.compare(candidate, equipment, context, definitions))
        equal(wrongUnit.setDelta, 0)
        equal(wrongUnit.sets[1].bonuses[1].state, "unknownEffect")
    end
)

test(
    "synthetic set membership deduplicates item IDs and leaves unknown slots and conflicts inconclusive",
    function()
        local context, definitions = setContext(), syntheticSets()
        local equipment = knownEquipment()
        local ring = setPiece(900011, "INVTYPE_FINGER", { stamina = 1 })
        local copy = setPiece(900011, "INVTYPE_FINGER", { stamina = 2 })
        copy.identity = "synthetic:second-copy"
        equipment.Finger0Slot, equipment.Finger1Slot = ring, copy
        local candidate = setPiece(900012, "INVTYPE_FINGER", { stamina = 4 })
        local gain = assert(Upgrade.compare(candidate, equipment, context, definitions))
        equal(gain.sets[1].before, 1)
        equal(gain.sets[1].after, 2)
        equal(gain.setPartial, false)
        closeScore(gain.setDelta, 5 * context.weights.stamina)
        local variant = setPiece(900011, "INVTYPE_FINGER", { stamina = 4 })
        variant.identity = "synthetic:third-copy"
        local same = assert(Upgrade.compare(variant, equipment, context))
        equal(same.sets[1].before, 1)
        equal(same.sets[1].after, 1)
        equal(same.sets[1].state, "unchanged")
        equal(same.setPartial, false)
        equal(same.setDelta, 0)
        -- Distinct counts match, but an unread retained slot could duplicate either piece.
        equipment.Finger1Slot = setPiece(900013, "INVTYPE_FINGER", { stamina = 2 })
        equipment.HeadSlot = nil
        local unknown = assert(Upgrade.compare(candidate, equipment, context, definitions))
        equal(unknown.sets[1].before, 2)
        equal(unknown.sets[1].after, 2)
        equal(unknown.sets[1].complete, false)
        equal(unknown.sets[1].state, "unknownCount")
        equal(unknown.setPartial, true)
        equal(unknown.setDelta, 0)
        assert(not Upgrade.isRecommendation(unknown))
        -- A genuine same-piece variant can retain its independent delta even if an
        -- unchanged slot was not read. A different set ID for that base item cannot.
        local independent = assert(Upgrade.compare(variant, equipment, context, definitions))
        equal(independent.slot, "Finger0Slot")
        equal(independent.sets[1].state, "unchanged")
        equal(independent.setPartial, false)
        assert(Upgrade.isRecommendation(independent))
        variant.setID = syntheticSet + 1
        local conflicting = assert(Upgrade.compare(variant, equipment, context, definitions))
        equal(conflicting.setPartial, true)
        equal(conflicting.setDelta, 0)
        assert(not Upgrade.isRecommendation(conflicting))
    end
)

test("a complete independent slot beats a larger unknown set-dependent estimate", function()
    local context = setContext()
    local equipment = knownEquipment()
    equipment.Finger0Slot = setPiece(900011, "INVTYPE_FINGER", { stamina = 1 })
    equipment.Finger1Slot = gear(900020, "INVTYPE_FINGER", { stamina = 3 })
    local candidate = gear(900021, "INVTYPE_FINGER", { stamina = 5 })
    local result = assert(Upgrade.compare(candidate, equipment, context))
    equal(result.slot, "Finger1Slot")
    equal(result.setPartial, false)
    assert(Upgrade.isRecommendation(result))
    equal(result.partialAlternative.slot, "Finger0Slot")
    equal(result.partialAlternative.setPartial, true)
    assert(result.partialAlternative.delta > result.delta)
end)

test(
    "real set reader and service preserve stat deltas while gating dependent recommendations and view",
    function()
        local world = World.new()
        local player = world:player("SetReader", 1)
        player.classID, player.level = 1, 40
        player.combatRole, player.talentGroup = "DAMAGER", 1
        player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
        local core = world:connect(player)
        world:step(4)
        local items = {
            [900011] = entry(
                900011,
                30,
                { STRENGTH = 3 },
                { set = syntheticSet, slot = "INVTYPE_HEAD", subclass = 4 }
            ),
            [900012] = entry(900012, 30, { STRENGTH = 12 }, { set = syntheticSet, subclass = 4 }),
            [900020] = entry(900020, 30, { STRENGTH = 10 }, { subclass = 4 }),
            [900021] = entry(900021, 30, { STRENGTH = 20 }, { set = -1, subclass = 4 }),
            [900022] = entry(900022, 30, { STRENGTH = 21 }, { set = "restrictedFixture", subclass = 4 }),
        }
        itemAPI(core, items)
        local api, service = core.platform.api, core.upgrades
        api.issecretvalue = function(value)
            return value == "restrictedFixture"
        end
        -- The comparison view must not query local set info (including for remote data).
        local setQueries = 0
        api.C_Item.GetItemSetInfo = function()
            setQueries = setQueries + 1
            return "Unexpected fixture query"
        end
        local profile, at = core.profiles:localProfile(player.guid), core.platform:serverTime()
        profile.equipment = {}
        for _, slot in ipairs(addon.Profile.slots) do
            profile.equipment[slot] = { id = false, observedAt = at }
        end
        local function wear(slot, id)
            profile.equipment[slot] = id
                    and { id = id, link = items[id].link, observedAt = at, linkObservedAt = at }
                or nil
            service:dirty(true)
        end
        wear("HeadSlot", 900011)
        local function inventory(id)
            core.private:record().bags = { observedAt = at, containers = { { slots = { { id = id } } } } }
            return addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
        end
        local gain = assert(service:compare(900012))
        equal(gain.item.metadata.set.value, syntheticSet)
        equal(gain.item.metadata.set.state, "known")
        equal(gain.item.metadata.set.unit, "setID")
        equal(gain.item.metadata.set.source, "C_Item.GetItemInfo")
        equal(gain.sets[1].before, 1)
        equal(gain.sets[1].after, 2)
        equal(gain.sets[1].complete, true)
        equal(gain.sets[1].state, "unknownBonuses")
        equal(gain.setDelta, 0)
        equal(gain.changes.strength.delta, 12)
        equal(gain.setPartial, true)
        assert(gain.delta > 0 and not Upgrade.isRecommendation(gain))
        checkSetAccounting(gain)
        equal(#inventory(900012), 0)
        local lines = addon.UpgradeComparisonView:effects(gain)
        assert(table.concat(lines, "\n"):find("#" .. syntheticSet, 1, true))
        equal(setQueries, 0)
        assert(lines[#lines]:find("#" .. syntheticSet, 1, true))
        -- No observed affected set: ordinary independent comparison retains U10 behavior.
        local independent = assert(service:compare(900020))
        -- A complete tooltip without a set line confirms the item has no set.
        equal(independent.item.metadata.set.state, "known")
        equal(independent.item.metadata.set.value, false)
        equal(independent.setPartial, false)
        equal(independent.setDelta, 0)
        assert(Upgrade.isRecommendation(independent))
        equal(#inventory(900020), 1)
        -- Explicitly invalid or restricted identities cannot become recommendations.
        for _, id in ipairs({ 900021, 900022 }) do
            local invalid = assert(service:compare(id))
            equal(invalid.item.setIdentityUnknown, true)
            equal(invalid.item.metadata.set.state, id == 900021 and "conflict" or "missing")
            equal(invalid.setPartial, true)
            equal(invalid.deltaPartial, true)
            equal(#inventory(id), 0)
        end
        wear("ShoulderSlot", nil)
        local incomplete = assert(service:compare(900012))
        equal(incomplete.sets[1].complete, false)
        equal(incomplete.sets[1].state, "unknownCount")
        equal(incomplete.setPartial, true)
        wear("ChestSlot", 900012)
        local loss = assert(service:compare(900020))
        equal(loss.sets[1].before, 2)
        equal(loss.sets[1].after, 1)
        equal(loss.sets[1].state, "unknownCount")
        equal(loss.changes.strength.delta, -2)
        equal(loss.setDelta, 0)
        equal(loss.setPartial, true)
    end
)

test("a known set counts what its bonuses are worth, and a better piece may still win", function()
    local context, equipment = setContext(), knownEquipment()
    local function piece(id, invType, stats, set)
        local item = gear(id, invType, stats)
        item.setID = set
        return item
    end
    -- Battlegear of Valor: 15 Strength at three pieces.
    local set = 189
    equal(addon.ItemSetBonuses[set][3].strength, 15)
    equipment.HeadSlot = piece(900011, "INVTYPE_HEAD", { stamina = 1 }, set)
    equipment.ShoulderSlot = piece(900012, "INVTYPE_SHOULDER", { stamina = 1 }, set)
    equipment.ChestSlot = piece(900020, "INVTYPE_CHEST", { stamina = 2 })
    local third = piece(900013, "INVTYPE_CHEST", { stamina = 2 }, set)
    local gain = assert(Upgrade.compare(third, equipment, context))
    equal(gain.sets[1].state, "modeled")
    closeScore(gain.setDelta, 15 * context.weights.strength)
    equal(gain.changes.strength.delta, 15)
    equal(gain.setPartial, false)
    assert(Upgrade.isRecommendation(gain))
    checkSetAccounting(gain)
    local lines = table.concat(addon.UpgradeComparisonView:effects(gain), "\n")
    assert(lines:find(addon.ItemSetNames[set], 1, true))
    -- Taking the third piece off loses the same.
    local other = equipment.ChestSlot
    equipment.ChestSlot = third
    closeScore(assert(Upgrade.compare(other, equipment, context)).setDelta, -gain.setDelta)
    -- A piece that reaches no threshold is compared by its own stats.
    equipment.ShoulderSlot, equipment.ChestSlot = false, other
    local second =
        assert(Upgrade.compare(piece(900014, "INVTYPE_CHEST", { stamina = 9 }, set), equipment, context))
    equal(second.setDelta, 0)
    equal(second.setPartial, false)
    assert(Upgrade.isRecommendation(second))
end)

test("a worn shirt or tabard does not hide what a set is worth", function()
    local world = World.new()
    local player = world:player("Dressed", 1)
    player.classID, player.level = 1, 60
    local core = world:connect(player)
    world:step(4)
    -- Two pieces of the set give 50 attack power.
    local set = 41
    equal(addon.ItemSetBonuses[set][2].attackPower, 50)
    local items = {
        [900410] = entry(900410, 55, { STRENGTH = 5 }, { slot = "INVTYPE_HEAD", subclass = 4, set = set }),
        [900411] = entry(900411, 55, { STRENGTH = 5 }, { subclass = 4, set = set }),
        [900412] = entry(900412, 58, { STRENGTH = 15 }, { subclass = 4 }),
        [900490] = entry(900490, 1, {}, { slot = "INVTYPE_TABARD", subclass = 0 }),
        [900491] = entry(900491, 1, {}, { slot = "INVTYPE_BODY", subclass = 0 }),
    }
    itemAPI(core, items)
    local profile, at = seed(core, 900412), core.platform:serverTime()
    core.profiles.buildStatus = "committed"
    core.profiles.buildSnapshot = { talents = profile.talents, combat = profile.combat }
    local service, Loot = core.upgrades, addon.DungeonLoot
    local function compare(chest, candidate, shirt, tabard)
        for slot, id in pairs({
            HeadSlot = 900410,
            ChestSlot = chest,
            ShirtSlot = shirt,
            TabardSlot = tabard,
        }) do
            profile.equipment[slot] =
                { id = id, link = id and items[id].link, observedAt = at, linkObservedAt = id and at }
        end
        for _, slot in ipairs(addon.Profile.slots) do
            profile.equipment[slot] = profile.equipment[slot] or { id = false, observedAt = at }
        end
        service:dirty(true)
        local result = assert(service:compare(candidate))
        equal(result.sets[1].complete, true)
        equal(result.setPartial, false)
        local builds = Loot.builds(service, core.roster.members[core.character])
        return result, (Loot.value(candidate, service, builds))
    end
    for _, cosmetics in ipairs({ { false, false }, { 900491, false }, { false, 900490 }, { 900491, 900490 } }) do
        -- The piece that completes the set: ten strength less, the bonus more.
        local gain, listed = compare(900412, 900411, unpack(cosmetics))
        closeScore(gain.setDelta, 50 * 0.5)
        assert(gain.delta > 0 and Upgrade.isRecommendation(gain))
        equal(listed.id, 900411)
        -- The piece that breaks it: more strength, and still a loss.
        local loss, missing = compare(900411, 900412, unpack(cosmetics))
        closeScore(loss.setDelta, -50 * 0.5)
        closeScore(loss.delta, -gain.delta)
        equal(missing, nil)
    end
end)

test("the hit of a set bonus stops at the cap", function()
    local context, equipment = setContext(), knownEquipment()
    -- The Postmaster gives 10 hit rating, 1%, at five pieces.
    local set, slotsWorn = 81, { "HeadSlot", "ShoulderSlot", "LegsSlot", "FeetSlot" }
    equal(addon.ItemSetBonuses[set][5].hit, 10)
    for index, slot in ipairs(slotsWorn) do
        equipment[slot] = gear(900010 + index, "INVTYPE_HEAD", {})
        equipment[slot].setID = set
    end
    local fifth = gear(900030, "INVTYPE_CHEST", { stamina = 1 })
    fifth.setID = set
    local function hitGain(current)
        context.capState = { hit = { current = current, factor = 0.1 } }
        local result = assert(Upgrade.compare(fifth, equipment, context))
        checkSetAccounting(result)
        return result.setDelta
    end
    local cap = Upgrade.capsAt(40).melee
    local whole = hitGain(0)
    closeScore(whole, 10 * context.weights.hit)
    closeScore(hitGain(cap - 0.5), whole / 2)
    closeScore(hitGain(cap), 0)
    -- Of a companion the current hit is not known: as with the hit of an item,
    -- the gain is not a sure one.
    local function remoteGain()
        context.capState = nil
        local remote = assert(Upgrade.compare(fifth, equipment, context))
        equal(remote.capUnknown, true)
        equal(remote.deltaPartial, true)
        assert(remote.delta > 0 and not Upgrade.isRecommendation(remote))
    end
    remoteGain()
    -- A bonus that holds for one kind of attack only stops there too.
    local row = addon.ItemSetBonuses[set]
    addon.ItemSetBonuses[set] = { [5] = { offhandHit = 10 } }
    context.buildIdentity = { classID = 1 }
    closeScore(hitGain(0), whole)
    closeScore(hitGain(cap), 0)
    remoteGain()
    addon.ItemSetBonuses[set] = row
end)

test("every set row holds thresholds and stats the score knows", function()
    local known = addon.L.upgradeStats
    for set, thresholds in pairs(addon.ItemSetBonuses) do
        assert(type(addon.ItemSetNames[set]) == "string", set)
        for threshold, stats in pairs(thresholds) do
            assert(addon.isInteger(threshold, 2, 9), set)
            assert(next(stats), set)
            for stat, value in pairs(stats) do
                assert(known[stat] and type(value) == "number" and value > 0, set .. ": " .. stat)
            end
        end
    end
end)

-- U11-2: invented effects and scenario; not a Forever catalogue.
local function effectFixture()
    return {
        scenario = "singleUseWindow",
        window = 60,
        definitions = {
            [900101] = {
                source = "syntheticFixture",
                members = { [900111] = true, [900112] = true },
                trigger = "onUse",
                scenario = "singleUseWindow",
                duration = 15,
                cooldown = 90,
                unit = "points",
                stat = "strength",
                amount = 20,
                excludedFromItemStats = true,
                independent = true,
            },
        },
    }
end
local function effectGear(id, strength)
    local item = gear(id, "INVTYPE_FINGER", { strength = strength })
    item.name = "Synthetic item"
    item.effects = {
        {
            kind = "trigger",
            trigger = "onUse",
            source = "syntheticFixture",
            fixtureID = 900101,
            text = "Synthetic effect",
        },
    }
    return item
end

test("synthetic on-use comparison requires explicit applicable scenario and exclusion from stats", function()
    local context = Upgrade.context({ classID = 1, level = 40 }, { combat = { role = "DAMAGER" } }, 1, true)
    local item = effectGear(900111, 10)
    local equipment = { Finger0Slot = gear(900113, "INVTYPE_FINGER", { strength = 2 }), Finger1Slot = false }
    local fixture = effectFixture()
    local result = assert(Upgrade.compare(item, equipment, context, nil, fixture))
    equal(result.effectPartial, false)
    equal(result.changes.strength.delta, 15)
    closeScore(result.delta, result.itemDelta + result.setDelta + result.effectDelta)
    assert(result.effectDelta > 0 and Upgrade.isRecommendation(result))
    equal(result.effects[1].duration, 15)
    equal(result.effects[1].cooldown, 90)
    equal(result.effects[1].source, "syntheticFixture")
    local lines = addon.UpgradeComparisonView:effects(result)
    assert(table.concat(lines, "\n"):find("Synthetic effect", 1, true))
    for _, field in ipairs({
        "duration",
        "cooldown",
        "excludedFromItemStats",
        "unit",
        "amount",
        "independent",
    }) do
        fixture = effectFixture()
        fixture.definitions[900101][field] = nil
        result = assert(Upgrade.compare(item, equipment, context, nil, fixture))
        equal(result.effectPartial, true)
        equal(result.effectDelta, 0)
        assert(not Upgrade.isRecommendation(result))
    end
    fixture = effectFixture()
    fixture.scenario = "other"
    result = assert(Upgrade.compare(item, equipment, context, nil, fixture))
    equal(result.effectPartial, true)
    -- The effect is named once with its item; no line says it is not counted.
    assert(#addon.UpgradeComparisonView:effects(result) > 0)
    for _, line in ipairs(addon.UpgradeComparisonView:effects(result)) do
        assert(not line:find("^[+-] "), line)
    end
    fixture = effectFixture()
    context.remoteHands = true
    equal(assert(Upgrade.compare(item, equipment, context, nil, fixture)).effectPartial, true)
end)

test("effect cancellation needs verified identity and preserves independent ranking", function()
    local context = Upgrade.context({ classID = 1, level = 40 }, { combat = { role = "DAMAGER" } }, 1, true)
    local candidate, old = effectGear(900111, 12), effectGear(900112, 3)
    local equipment = { Finger0Slot = old, Finger1Slot = gear(900114, "INVTYPE_FINGER", { strength = 30 }) }
    local result = assert(Upgrade.compare(candidate, equipment, context, nil, effectFixture()))
    equal(result.effectPartial, false)
    equal(result.effectDelta, 0)
    equal(result.effects[1].state, "unchanged")
    assert(Upgrade.isRecommendation(result))
    result = assert(Upgrade.compare(candidate, equipment, context))
    equal(result.effectPartial, true)
    equal(#result.effects, 2)
    assert(not Upgrade.isRecommendation(result))
    candidate.effects = nil
    equipment.Finger1Slot.stats.strength = 5
    result = assert(Upgrade.compare(candidate, equipment, context))
    equal(result.slot, "Finger1Slot")
    equal(result.effectPartial, false)
    equal(result.partialAlternative.effectPartial, true)
    assert(Upgrade.isRecommendation(result))
    equipment.Finger1Slot.stats.strength = 30
    result = assert(Upgrade.compare(candidate, equipment, context, nil, effectFixture()))
    assert(result.effectDelta < 0)
    equal(result.effectPartial, false)
end)

test("synthetic permanent enchant variants preserve modifiers and native score", function()
    local world = World.new()
    local player = world:player("EnchantFixture", 1)
    player.classID, player.level = 1, 40
    local core = world:connect(player)
    world:step(4)
    local items = {
        [20] = entry(20, 30, { ITEM_MOD_STRENGTH_SHORT = 4 }),
        [22] = entry(22, 35, { ITEM_MOD_STRENGTH_SHORT = 5 }),
    }
    local bare, enchanted = "item:22:0:3:0:-5:42", "item:22:71:3:0:-5:42"
    items[bare] = entry(22, 35, { ITEM_MOD_STRENGTH_SHORT = 5 })
    items[bare].link = bare
    items[enchanted] = entry(22, 35, { ITEM_MOD_STRENGTH_SHORT = 9 })
    items[enchanted].link = enchanted
    itemAPI(core, items)
    seed(core, 20)
    local reader = addon.UpgradeReader
    local naked = assert(reader.item(core.platform, bare))
    equal(naked.permanentEnchant.value, 0)
    local result = assert(core.upgrades:compare(enchanted))
    assert(math.abs(result.delta - 1.1) < 1e-9)
    equal(result.item.enchantStats.strength, 4)
    equal(result.item.enchantDelta.state, "known")
    -- The client counts the enchant in the item's stats; the score does not.
    equal(result.item.stats.strength, 5)
    equal(result.item.partial, false)
    assert(Upgrade.isRecommendation(result))
    local view = addon.UpgradeComparisonView
    local lines = table.concat(view:effects(result), "\n")
    assert(lines:find(addon.L.upgradeEnchantObserved:format(71), 1, true))
    assert(lines:find(addon.L.upgradeEnchantAbsent, 1, true))
    items[bare].link = "item:22:0:4:0:-5:42"
    core.upgrades:invalidateEligibility()
    result = assert(core.upgrades:compare(enchanted))
    equal(result.item.enchantDelta.state, "conflict")
    equal(result.item.enchantStats, nil)
    assert(math.abs(result.delta - 1.1) < 1e-9)
    assert(Upgrade.isRecommendation(result))
    items[bare].link = bare
    items[bare].level = 36
    core.upgrades:invalidateEligibility()
    result = assert(core.upgrades:compare(enchanted))
    equal(result.item.enchantDelta.state, "conflict")
    equal(result.item.enchantStats, nil)
    equal(result.item.permanentEnchant.value, 71)
    assert(math.abs(result.delta - 1.1) < 1e-9)
    assert(Upgrade.isRecommendation(result))
    items[bare].level = nil
    core.upgrades:invalidateEligibility()
    result = assert(core.upgrades:compare(enchanted))
    equal(result.item.enchantDelta.state, "missing")
    equal(result.item.enchantStats, nil)
    equal(result.item.permanentEnchant.value, 71)
    assert(math.abs(result.delta - 1.1) < 1e-9)
    assert(Upgrade.isRecommendation(result))
    items[bare].level = 35
    items[enchanted].level = nil
    local missingOriginal = assert(reader.item(core.platform, enchanted))
    equal(missingOriginal.enchantDelta.state, "missing")
    equal(missingOriginal.enchantStats, nil)
    equal(missingOriginal.permanentEnchant.value, 71)
    items[enchanted].level = 35
    items[bare].link = nil
    local missing = assert(reader.item(core.platform, enchanted))
    equal(missing.enchantDelta.state, "missing")
    core.platform.api.Enum.TooltipDataLineType.ItemEnchantmentPermanent = 15
    items[bare].link = bare
    items[bare].lines = { { type = 15, leftText = "Synthetic contradictory enchant" } }
    local conflicting = assert(reader.item(core.platform, bare))
    equal(conflicting.permanentEnchant.state, "conflict")
    assert(conflicting.partial)
    local unknown = items[22]
    unknown.link = "item:22"
    equal(assert(reader.item(core.platform, "22")).permanentEnchant.state, "missing")
end)

-- U12-1: the existing signed result is the only arithmetic authority.
local function contract(result)
    Upgrade.materializeEvidence(result)
    equal(result.contractVersion, 1)
    equal(result.deltaRaw, result.delta)
    equal(result.deltaRaw, result.value - result.baseline)
    equal(result.explanationConsistent, true)
    local sum = 0
    for _, line in ipairs(result.contributions) do
        sum = sum + line.weightedChange
        assert(line.stat and line.unit and line.rule and line.source)
    end
    assert(
        math.abs(sum - result.deltaRaw)
            <= 1e-9 * math.max(1, math.abs(result.baseline), math.abs(result.value))
    )
    if result.comparisonMetric == "score" then
        equal(result.metric, nil)
        equal(result.baselineScore, result.baseline)
        equal(result.candidateScore, result.value)
        closeScore(
            result.deltaRaw,
            result.scoreBreakdown.item + result.scoreBreakdown.set + result.scoreBreakdown.effect
        )
        equal(result.baselineCapacity, nil)
    else
        equal(result.metric, "capacity")
        equal(result.baselineCapacity, result.baseline)
        equal(result.candidateCapacity, result.value)
        equal(result.baselineScore, nil)
        equal(result.candidateScore, nil)
        equal(result.itemLevels, nil)
    end
    local function finiteTree(value)
        if type(value) == "number" then
            assert(value == value and math.abs(value) < math.huge)
        elseif type(value) == "table" then
            for _, child in pairs(value) do
                finiteTree(child)
            end
        end
    end
    finiteTree(result)
    if result.partialAlternative then
        contract(result.partialAlternative)
    end
end

local function copyTree(value)
    if type(value) ~= "table" then
        return value
    end
    local result = {}
    for key, child in pairs(value) do
        result[key] = copyTree(child)
    end
    return result
end

local function sameTree(left, right)
    equal(type(left), type(right))
    if type(left) ~= "table" then
        equal(left, right)
        return
    end
    for key, value in pairs(left) do
        sameTree(value, right[key])
    end
    for key in pairs(right) do
        assert(left[key] ~= nil)
    end
end

local function hasReason(result, reason)
    for _, value in ipairs(result.unknownReasons) do
        if value == reason then
            return true
        end
    end
    return false
end

test("U12 canonical results preserve raw sign, zero, deterministic contributions and snapshot", function()
    local member = { classID = 1, level = 40 }
    local profile = {
        buildStatus = "committed",
        combat = { role = "DAMAGER", primary = 1 },
        talents = { group = 1, configID = 100, observedAt = 1800000000, values = {} },
    }
    local context = Upgrade.context(member, profile, 1, true)
    local old = gear(100, "INVTYPE_CHEST", { strength = 20, stamina = 10 })
    local equipment = { ChestSlot = old, HeadSlot = false }
    local snapshot, originalProfile, originalContext =
        copyTree(equipment), copyTree(profile), copyTree(context)
    for i = 0, 40 do
        local item = gear(200, "INVTYPE_CHEST", { stamina = 10, strength = i })
        item.eligibility = { state = "known", value = true, source = "syntheticFixture" }
        local originalItem = copyTree(item)
        local a = assert(Upgrade.compare(item, equipment, context))
        local b = assert(
            Upgrade.compare(
                copyTree(item),
                { HeadSlot = false, ChestSlot = copyTree(old) },
                copyTree(context)
            )
        )
        contract(a)
        sameTree(a, b)
        assert(math.abs(a.deltaRaw - 1.1 * (i - 20)) < 1e-9)
        equal(a.modelKind, "generic")
        equal(a.modelConfidence, "generic")
        equal(a.buildId, b.buildId)
        equal(a.contextFingerprint, b.contextFingerprint)
        equal(a.itemLevels.candidate, 200)
        equal(a.itemLevels.slots.ChestSlot, 100)
        equal(a.equippedIdentities.ChestSlot.identity, old.identity)
        assert(Upgrade.isRecommendation(a) == (i > 20))
        sameTree(item, originalItem)
        a.context.weights.strength = 99
        a.provenance.candidate.identity.id = 99
        equal(item.id, 200)
    end
    sameTree(equipment, snapshot)
    sameTree(profile, originalProfile)
    sameTree(context, originalContext)
    local item = gear(201, "INVTYPE_CHEST", { strength = 30 })
    local a = assert(Upgrade.compare(item, equipment, context))
    equipment.HeadSlot = nil
    local b = assert(Upgrade.compare(item, equipment, context))
    assert(a.contextFingerprint ~= b.contextFingerprint)
    equal(a.buildId, b.buildId)
    equal(Upgrade.compare(old, { ChestSlot = old }, context), nil)
end)

test("U12 separates data confidence from model evidence and rejects nonfinite arithmetic", function()
    local member = { classID = 1, level = 40 }
    local profile =
        { buildStatus = "committed", combat = { role = "DAMAGER", primary = 1 }, talents = { values = {} } }
    local context = Upgrade.context(member, profile, 1, true)
    local old = gear(1, "INVTYPE_CHEST", { strength = 2 })
    local item = gear(2, "INVTYPE_CHEST", { strength = 3 })
    item.eligibility = { state = "known", value = true }
    local equipment = { ChestSlot = old }
    local result = assert(Upgrade.compare(item, equipment, context))
    result.observationAge = 0
    Upgrade.completeEvidence(result, result.observedAt)
    equal(result.dataConfidence, "observed")
    equal(result.modelConfidence, "generic")
    assert(hasReason(result, "genericFallback"))
    equal(result.referenceAt, result.observedAt)
    item.metadata = { set = { state = "missing" } }
    result = assert(Upgrade.compare(item, equipment, context))
    result.observationAge = 0
    Upgrade.completeEvidence(result, result.observedAt)
    equal(result.dataConfidence, "partial")
    assert(hasReason(result, "setIdentityUnverified:candidate"))
    assert(Upgrade.isRecommendation(result))
    for _, invalid in ipairs({ math.huge, -math.huge, 0 / 0 }) do
        item.stats.strength = invalid
        equal(Upgrade.compare(item, equipment, context), nil)
    end
    item.stats.strength = 3
    context.weights.strength = math.huge
    equal(Upgrade.compare(item, equipment, context), nil)
    context.weights.strength = 1
    item.itemLevel = math.huge
    equal(Upgrade.compare(item, equipment, context), nil)
end)

test("U12 keeps set and effect accounting, unsupported alternatives and fixture scenarios", function()
    local context, definitions = setContext(), syntheticSets()
    local equipment = knownEquipment()
    equipment.HeadSlot = setPiece(900011, "INVTYPE_HEAD", { stamina = 1 })
    equipment.ChestSlot = gear(900020, "INVTYPE_CHEST", { stamina = 2 })
    local candidate = setPiece(900012, "INVTYPE_CHEST", { stamina = 4 })
    local result = assert(Upgrade.compare(candidate, equipment, context, definitions))
    contract(result)
    assert(result.scoreBreakdown.set > 0)
    equal(result.setChanges[1].state, "modeled")
    sameTree(result.setChanges, result.sets)
    local incomplete = assert(Upgrade.compare(candidate, equipment, context))
    contract(incomplete)
    assert(hasReason(incomplete, "setPartial"))
    assert(not Upgrade.isRecommendation(incomplete))
    local active = Upgrade.context({ classID = 1, level = 40 }, { combat = { role = "DAMAGER" } }, 1, true)
    candidate = effectGear(900111, 12)
    equipment = { Finger0Slot = gear(900113, "INVTYPE_FINGER", { strength = 2 }), Finger1Slot = false }
    local fixture = effectFixture()
    result = assert(Upgrade.compare(candidate, equipment, active, nil, fixture))
    contract(result)
    assert(result.scoreBreakdown.effect > 0)
    equal(result.context.fixtureEffects.scenario, "singleUseWindow")
    equal(result.context.fixtureEffects.window, 60)
    fixture.window = 30
    local different = assert(Upgrade.compare(candidate, equipment, active, nil, fixture))
    contract(different)
    assert(different.contextFingerprint ~= result.contextFingerprint)
    equal(result.context.fixtureEffects.window, 60)
    incomplete = assert(Upgrade.compare(candidate, equipment, active))
    contract(incomplete)
    equal(#incomplete.unsupportedEffects, 1)
    assert(hasReason(incomplete, "effectPartial"))
    equipment = {
        Finger0Slot = effectGear(900112, 3),
        Finger1Slot = gear(900114, "INVTYPE_FINGER", { strength = 5 }),
    }
    candidate.effects = nil
    local selected = assert(Upgrade.compare(candidate, equipment, active))
    contract(selected)
    equal(selected.slot, "Finger1Slot")
    equal(selected.partialAlternative.slot, "Finger0Slot")
    equal(selected.partialAlternative.contextFingerprint, selected.contextFingerprint)
    equal(selected.partialAlternative.effectPartial, true)
    assert(selected.partialAlternative.deltaRaw > selected.deltaRaw)
    assert(Upgrade.isRecommendation(selected))
end)

-- R1: evidence must survive input mutation before the first detail read.
test("U12 R1 deferred details preserve the measured input and do not alias it", function()
    local context, definitions = setContext(), syntheticSets()
    local equipment = knownEquipment()
    equipment.HeadSlot = setPiece(900011, "INVTYPE_HEAD", { stamina = 1 })
    equipment.ChestSlot = gear(900020, "INVTYPE_CHEST", { stamina = 2 })
    equipment.ChestSlot.statData = { stamina = { value = 2, state = "known" } }
    local candidate = setPiece(900012, "INVTYPE_CHEST", { stamina = 4 })
    candidate.statData = { stamina = { value = 4, state = "known" } }
    candidate.metadata = { set = { state = "known", value = syntheticSet } }
    candidate.eligibility = { state = "known", value = true }
    local originalContext, originalEquipment, originalCandidate, originalDefinitions =
        copyTree(context), copyTree(equipment), copyTree(candidate), copyTree(definitions)
    local prepared = Upgrade.prepareEvidence(context, definitions, nil, equipment)
    local result = assert(Upgrade.compare(candidate, equipment, context, definitions, nil, prepared))
    local sibling = assert(Upgrade.compare(candidate, equipment, context, definitions, nil, prepared))
    local reference = assert(
        Upgrade.compare(copyTree(candidate), copyTree(equipment), copyTree(context), copyTree(definitions))
    )
    contract(reference)
    local details = {
        "context",
        "buildId",
        "contextFingerprint",
        "provenance",
        "contributions",
        "setChanges",
        "unsupportedEffects",
    }
    for _, field in ipairs(details) do
        equal(rawget(result, field), nil)
        equal(rawget(sibling, field), nil)
    end
    sameTree(context, originalContext)
    sameTree(equipment, originalEquipment)
    sameTree(candidate, originalCandidate)
    sameTree(definitions, originalDefinitions)
    equal(result.deltaRaw, reference.deltaRaw)
    equal(result.comparisonMetric, reference.comparisonMetric)
    equal(result.dataConfidence, reference.dataConfidence)
    equal(result.modelConfidence, reference.modelConfidence)
    sameTree(result.unknownReasons, reference.unknownReasons)
    -- Change the original profile/gear/fixture before requesting any details.
    context.weights.stamina = 99
    context.buildIdentity.role = "changed"
    equipment.HeadSlot.id = 42
    equipment.NeckSlot = nil
    equipment.ChestSlot.statData.stamina.value = 100
    candidate.statData.stamina.value = 200
    candidate.metadata.set.value = 99
    definitions[syntheticSet].bonuses[1].amount = 999
    result.changes.stamina.points = 1000
    result.sets[1].bonuses[1].points = 1000
    Upgrade.materializeEvidence(result)
    for _, field in ipairs(details) do
        sameTree(result[field], reference[field])
    end
    equal(result.context.loadout.NeckSlot, false)
    result.context.weights.stamina = 111
    result.context.loadout.HeadSlot.identity.id = 111
    result.provenance.candidate.statData.stamina.value = 111
    result.contributions[1].weightedChange = 111
    result.setChanges[1].bonuses[1].points = 111
    Upgrade.materializeEvidence(sibling)
    for _, field in ipairs(details) do
        sameTree(sibling[field], reference[field])
    end
    local fresh =
        assert(Upgrade.compare(originalCandidate, originalEquipment, originalContext, originalDefinitions))
    contract(fresh)
    sameTree(fresh, reference)
end)

test("a comparison made in the game keeps no evidence and has the same outcome", function()
    local function compare()
        local context, equipment = setContext(), knownEquipment()
        equipment.Finger0Slot = effectGear(900112, 3)
        equipment.Finger1Slot = gear(900115, "INVTYPE_FINGER", { strength = 5 })
        return assert(Upgrade.compare(gear(900114, "INVTYPE_FINGER", { strength = 10 }), equipment, context))
    end
    local kept = compare()
    Upgrade.keepsEvidence = false
    local ok, plain = pcall(compare)
    Upgrade.keepsEvidence = true
    assert(ok, plain)
    for _, field in ipairs({
        "context",
        "buildId",
        "contextFingerprint",
        "provenance",
        "contributions",
        "setChanges",
        "unsupportedEffects",
    }) do
        assert(kept[field] ~= nil, field)
        equal(plain[field], nil)
        equal(plain.partialAlternative[field], nil)
        kept[field], kept.partialAlternative[field] = nil, nil
    end
    -- What is left is the same, field by field.
    setmetatable(kept, nil)
    setmetatable(kept.partialAlternative, nil)
    equal(plain.explanationConsistent, true)
    sameTree(plain, kept)
end)

test("U12 R1 alternative detail stays independent and captures the original unknown effects", function()
    local context = Upgrade.context({ classID = 1, level = 40 }, { combat = { role = "DAMAGER" } }, 1, true)
    local item = gear(900114, "INVTYPE_FINGER", { strength = 10 })
    local equipment = {
        Finger0Slot = effectGear(900112, 3),
        Finger1Slot = gear(900115, "INVTYPE_FINGER", { strength = 5 }),
        HeadSlot = false,
    }
    local selected = assert(Upgrade.compare(item, equipment, context))
    local alternative = assert(selected.partialAlternative)
    equal(selected.slot, "Finger1Slot")
    equal(alternative.slot, "Finger0Slot")
    equal(rawget(selected, "context"), nil)
    equal(rawget(alternative, "context"), nil)
    local original = assert(Upgrade.compare(copyTree(item), copyTree(equipment), copyTree(context)))
    contract(original)
    equipment.HeadSlot = nil
    equipment.Finger0Slot.effects = nil
    context.weights.strength = 500
    equal(selected.contextFingerprint, original.contextFingerprint)
    equal(alternative.contextFingerprint, original.partialAlternative.contextFingerprint)
    selected.context.weights.strength = 200
    equal(alternative.context.weights.strength, original.partialAlternative.context.weights.strength)
    sameTree(alternative.unsupportedEffects, original.partialAlternative.unsupportedEffects)
    equal(alternative.deltaRaw, original.partialAlternative.deltaRaw)
    equal(alternative.dataConfidence, original.partialAlternative.dataConfidence)
    assert(Upgrade.isRecommendation(selected))
    assert(not Upgrade.isRecommendation(alternative))
end)

test("U12-2 formatting preserves raw score ranking, zero and nonfinite/unknown evidence", function()
    local P, L = addon.ComparisonPresentation, addon.L
    local cases = {
        { 1.234, "+1.23" },
        { -1.234, "-1.23" },
        { 0, "0.00" },
        { -0.0, "0.00" },
        { 0.0049, "0.00" },
        { -0.0049, "0.00" },
        { 0.0051, "+0.01" },
        { -0.0051, "-0.01" },
    }
    for _, case in ipairs(cases) do
        equal(P.number(case[1], 2, true), case[2])
    end
    equal(P.number(0.005, 2, true), "+" .. ("%.2f"):format(0.005))
    equal(P.number(-0.005, 2, true), "-" .. ("%.2f"):format(0.005))
    equal(P.number(nil, 2, true), L.comparisonUnknown)
    equal(P.number(0 / 0, 2, true), L.comparisonUnknown)
    equal(P.number(math.huge, 2, true), L.comparisonUnknown)
    equal(P.number(-math.huge, 2, true), L.comparisonUnknown)
    equal(P.number(0, 0, true), "0")
    local function row(id, delta)
        return {
            id = id,
            kind = "bags",
            input = id,
            comparison = {
                contractVersion = 1,
                comparisonMetric = "score",
                deltaRaw = delta,
                delta = delta,
                baselineScore = 1,
                candidateScore = 1 + delta,
                dataConfidence = "observed",
                modelConfidence = "heuristic",
                item = { id = id, name = "Prova" },
            },
        }
    end
    local low, high, negative = row(10, 0.001), row(11, 0.004), row(12, -0.001)
    equal(P.gain(low.comparison), P.gain(high.comparison))
    local owned = addon.UpgradeSuggestions.merge({ low, high, negative })
    equal(#owned, 2)
    equal(owned[1], high)
    equal(owned[2], low)
    equal(high.comparison.deltaRaw, 0.004)
    equal(low.comparison.deltaRaw, 0.001)
    equal(negative.comparison.deltaRaw, -0.001)
    local partial = row(13, 30)
    partial.comparison.deltaPartial = true
    owned = addon.UpgradeSuggestions.merge({ low, partial })
    equal(#owned, 1)
    equal(owned[1], low)
    local legacy = { delta = 2, baseline = 1, value = 3 }
    assert(P.isPartial(legacy))
    equal(P.labels(legacy)[1], L.comparisonLegacy)
    equal(#P.labels(legacy), 1)
end)

test("recipient ranking uses replacement level and uniform group tie rules", function()
    local contexts, now = {}, 1800000000
    local function row(guid, level, gain, base, scale, age)
        contexts[guid] = { weights = { strength = 1 }, slotTimes = { ChestSlot = now - (age or 10) } }
        return {
            guid = guid,
            comparison = {
                gearLevel = level,
                replace = { "ChestSlot" },
                delta = gain,
                deltaRaw = gain,
                baselineScore = base,
                comparisonMetric = "score",
                modelKind = "specific",
                modelId = scale,
                modelVersion = 1,
                level = 35,
                scenario = "activeBuild",
                observationAge = age or 10,
                dataConfidence = "observed",
            },
        }
    end
    local a, b = row("a", 30, 15, 100, "x"), row("b", 40, 35, 100, "x")
    equal(Upgrade.rankRecipients({ b, a }, contexts, now)[1], a)
    local c, d, e =
        row("c", 30, 30, 100, "x", 30), row("d", 30, 20, 100, "x", 20), row("e", 30, 10, 100, "x", 10)
    local function permutations(first, second, third)
        return {
            { first, second, third },
            { first, third, second },
            { second, first, third },
            { second, third, first },
            { third, first, second },
            { third, second, first },
        }
    end
    local function verify(first, second, third, method)
        for _, input in ipairs(permutations(c, d, e)) do
            local ranked = Upgrade.rankRecipients(input, contexts, now)
            equal(ranked[1], first)
            equal(ranked[2], second)
            equal(ranked[3], third)
            for _, value in ipairs(ranked) do
                equal(value.rankMethod, method)
                equal(rawget(value.comparison, "contextFingerprint"), nil)
            end
        end
    end
    verify(c, d, e, "relative")
    e.comparison.modelId = "y"
    verify(e, d, c, "evidence")
    e.comparison.modelId = "x"
    contexts.e.weights.strength = 2
    verify(e, d, c, "evidence")
    contexts.e.weights.strength = 1
    e.comparison.baselineScore = 0
    verify(e, d, c, "evidence")
    e.comparison.baselineScore = nil
    verify(e, d, c, "evidence")
    e.comparison.baselineScore = 1e-12
    verify(e, d, c, "evidence")
    e.comparison.baselineScore = 100
    e.comparison.partial = true
    verify(d, c, e, "evidence")
    e.comparison.partial = nil
    -- A valid sub-unit base is not artificially raised to 1.
    e.comparison.baselineScore, e.comparison.deltaRaw, e.comparison.delta = 0.5, 0.2, 0.2
    verify(e, c, d, "relative")
    e.comparison.baselineScore, e.comparison.deltaRaw, e.comparison.delta = 100, 10, 10
    -- Offline age relative to logout may be small; wall-clock slot age is not.
    contexts.e.slotTimes.ChestSlot = now - 86401
    local unknown = row("unknown", nil, 99, 100, "x")
    local incomplete = row("incomplete", 1, 99, 100, "x")
    incomplete.comparison.deltaPartial = true
    local ranked = Upgrade.rankRecipients({ unknown, e, incomplete, b, a }, contexts, now)
    equal(ranked[1], a)
    equal(ranked[2], b)
    for i = 3, 5 do
        equal(ranked[i].rankMethod, "unclassified")
    end
    -- An unknown replacement timestamp invalidates the entire average.
    a.comparison.replace[2] = "SecondaryHandSlot"
    equal(Upgrade.rankRecipients({ a }, contexts, now)[1].rankMethod, "unclassified")
    contexts.a.slotTimes.SecondaryHandSlot = now - 20
    equal(Upgrade.rankRecipients({ a }, contexts, now)[1].rankLevel, 30)
    equal(a.rankAge, 20)
end)

test("recipient tick rejects mixed revisions and keeps exact variants and expiry", function()
    local now, notices = 0, 0
    local members = {}
    for i = 1, 6 do
        members[i] = { guid = "peer" .. i, target = "Peer " .. i }
    end
    local core = {
        character = "owner",
        roster = {},
        platform = {
            time = function()
                return now
            end,
            serverTime = function()
                return 1800000000 + now
            end,
        },
        verified = function()
            return true
        end,
        visibleMembers = function()
            return members
        end,
        notify = function()
            notices = notices + 1
        end,
    }
    local service = addon.Upgrades.new(core)
    local first, second = "item:13:42", "item:13:99"
    local observedAt = 1800000000 - 86397
    service.resolve = function(_, input)
        return { id = 13, link = input, transferable = true }
    end
    service.loadout = function(_, member)
        return {
            guid = member.guid,
            context = { slotTimes = { ChestSlot = observedAt }, weights = { strength = 1 } },
        }
    end
    local calls = 0
    service.measure = function(_, input, loadout)
        calls = calls + 1
        return {
            item = { id = 13, link = input },
            delta = 15,
            deltaRaw = 15,
            observedAt = observedAt,
            gearLevel = 30,
            replace = { "ChestSlot" },
            modelId = "recommended",
            modelKind = "specific",
            modelVersion = 1,
            level = 35,
            scenario = "activeBuild",
            comparisonMetric = "score",
            dataConfidence = "observed",
            baselineScore = 100,
            guid = loadout.guid,
            revision = service.revision,
        }
    end
    service.crafted = { { link = first, notified = true }, { link = second, notified = true } }
    service:tick(now)
    equal(calls, 4)
    assert(service.recipientScan and coroutine.status(service.recipientScan.worker) == "suspended")
    service:dirty()
    now = 0.5
    service:tick(now)
    equal(#service:recipientStatus(first), 0)
    equal(#service:recipientStatus(second), 0)
    equal(service.recipientScan, nil)
    for i = 2, 5 do
        now = i / 2
        service:tick(now)
    end
    local rows, pending = service:recipientStatus(first)
    equal(pending, false)
    equal(#rows, 6)
    local result = assert(service:recipientComparison(first, rows[1]))
    equal(result, rows[1].comparison)
    equal(result.revision, service.revision)
    equal(result.item.link, first)
    equal(result.modelId, "recommended")
    local otherRows = service:recipientStatus(second)
    equal(#otherRows, 6)
    local other = assert(service:recipientComparison(second, otherRows[1]))
    equal(other.item.link, second)
    assert(other ~= result)
    equal(rawget(result, "contextFingerprint"), nil)
    now = 4
    equal(#service:recipientStatus(first), 0)
    equal(service:recipientComparison(first, rows[1]), nil)
    observedAt = 1800000000 - 90000
    service.crafted[1].notified, service.crafted[2].notified = false, false
    -- Expired profiles can be listed only as unclassified, not as fresh detail.
    local before = calls
    for i = 8, 15 do
        now = i / 2
        service:tick(now)
    end
    equal(calls, before)
    -- Explicit visible request refreshes only the selected variant.
    for i = 16, 19 do
        now = i / 2
        service:requestRecipients(first)
        service:tick(now)
    end
    equal(calls, before + 6)
    rows = service:recipientStatus(first)
    equal(#rows, 6)
    equal(rows[1].rankLevel, nil)
    equal(service:recipientComparison(first, rows[1]), nil)
    table.remove(members, 1)
    core.roster = {}
    equal(#service:recipientStatus(first), 0)
    equal(service:recipientComparison(first, rows[1]), nil)
    equal(notices, 0)
end)

test("recipient scheduling is demand driven and prioritizes visible craft", function()
    local now, calls, notices = 0, {}, 0
    local core = {
        character = "owner",
        roster = {},
        platform = {
            time = function()
                return now
            end,
            serverTime = function()
                return 1800000000 + now
            end,
        },
        verified = function()
            return true
        end,
        notify = function()
            notices = notices + 1
        end,
    }
    local service = addon.Upgrades.new(core)
    local first, second, third = "item:13:42", "item:13:99", "item:14:1"
    service.crafted = { { link = first }, { link = second }, { link = third, notified = true } }
    local fail = false
    service.recipientRows = function(_, input, step)
        if fail and input == third then
            calls[input] = (calls[input] or 0) + 1
            return {}, true
        end
        for _ = 1, 10 do
            step()
            calls[input] = (calls[input] or 0) + 1
        end
        return { { rankLevel = 30, rankAge = 0 } }
    end
    local function tick(time, input)
        now = time
        service:requestRecipients(input)
        local before = (calls[first] or 0) + (calls[second] or 0) + (calls[third] or 0)
        service:tick(now)
        assert((calls[first] or 0) + (calls[second] or 0) + (calls[third] or 0) - before <= 4)
    end
    tick(0)
    equal(calls[first], 4)
    tick(0.5, third)
    equal(calls[first], 4)
    equal(calls[third], 4)
    tick(1, third)
    tick(1.5, third)
    equal(calls[third], 10)
    tick(2)
    equal(calls[first], 8)
    for i = 5, 120 do
        tick(i / 2)
    end
    equal(calls[first], 10)
    equal(calls[second], 10)
    equal(calls[third], 10)
    equal(notices, 2)
    equal(#service:recipientStatus(third), 0)
    tick(60.5, third)
    equal(calls[third], 14)
    equal(#service:recipientStatus(third), 0)
    tick(61)
    equal(calls[third], 14)
    for i = 123, 140 do
        tick(i / 2)
    end
    equal(calls[third], 14)
    tick(70.5, third)
    tick(71, third)
    tick(71.5, third)
    equal(calls[third], 24)
    equal(#service:recipientStatus(third), 1)
    fail = true
    for i = 144, 220 do
        tick(i / 2, third)
    end
    equal(calls[third], 27)
    equal(calls[first], 10)
    equal(calls[second], 10)
    equal(notices, 2)
    equal(#service:recipientStatus(third), 0)
end)

test("U14 Arms evidence: generic equal DPS is not a weapon-speed ranking", function()
    local world = World.new()
    local player = world:player("ArmsEvidence", 1)
    local peer = world:player("ArmsPeer", 2)
    player.classID, player.level = 1, 40
    peer.classID, peer.level = 1, 40
    player.combatRole, player.talentGroup = "DAMAGER", 1
    local config = { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } }
    player.talentConfigs = { config, copyTree(config) }
    local core = world:connect(player)
    world:step(4)
    local function weapon(id, lines)
        return entry(id, 30, { DAMAGE_PER_SECOND = 20 }, {
            slot = "INVTYPE_2HWEAPON",
            class = 2,
            subclass = 8,
            lines = lines,
        })
    end
    local function speed(value)
        return { type = 0, rightText = "Velocità " .. value }
    end
    local items = {
        [801] = weapon(801, { speed("2,5") }),
        [802] = weapon(802, { speed("3,5") }),
        [803] = weapon(803),
        [804] = weapon(804, { speed("2,5"), speed("3,5") }),
        [805] = weapon(805, { speed("?") }),
    }
    itemAPI(core, items)
    core.platform.api.Enum.ItemWeaponSubclass.Sword2H = 8
    local service = core.upgrades
    local profile = core.profiles:localProfile(player.guid)
    local at = core.platform:serverTime()
    profile.equipment = {
        MainHandSlot = { id = 801, link = items[801].link, observedAt = at },
        SecondaryHandSlot = { id = false, observedAt = at },
    }
    local function compare(id, guid)
        local result = assert(service:compare(id, guid))
        equal(result.modelKind, "generic")
        equal(result.modelConfidence, "generic")
        equal(result.modelSupported, false)
        assert(hasReason(result, "genericFallback"))
        equal(result.deltaRaw, 0)
        assert(not Upgrade.isRecommendation(result))
        equal(result.item.metadata.averageDamage.state, "missing")
        return result
    end
    local slow = compare(802)
    equal(slow.buildStatus, "committed")
    equal(slow.item.metadata.speed.value, 3.5)
    equal(slow.equipped.MainHandSlot.metadata.speed.value, 2.5)
    assert(slow.item.speed * slow.item.stats.weaponDps > 2.5 * 20)
    equal(compare(803).item.metadata.speed.state, "missing")
    local conflicting = compare(804)
    equal(conflicting.item.metadata.speed.state, "conflict")
    equal(conflicting.deltaPartial, true)
    equal(compare(805).item.metadata.speed.state, "missing")
    player.talentGroup = 2
    core.profiles:markProfileDirty("talents")
    local pending = compare(802)
    equal(pending.buildStatus, "pending")
    equal(pending.partial, true)
    world:step(1)
    local switched = compare(802)
    equal(switched.buildStatus, "committed")
    assert(switched.buildId ~= slow.buildId)
    local received = addon.Store.remoteProfile(core.guild, peer.guid, true)
    received.equipment = copyTree(profile.equipment)
    received.combat = { role = "DAMAGER", skills = { [55] = { rank = 100 } }, observedAt = at }
    local remote = compare(802, peer.guid)
    equal(remote.buildStatus, "unverified-remote")
    equal(remote.dataConfidence, "partial")
    equal(remote.item.eligibility.state, "inferred")
end)

test("U14 Fury evidence: sequential hand changes and remote skill uncertainty", function()
    local world = World.new()
    local player = world:player("FuryEvidence", 1)
    local peer = world:player("FuryPeer", 2)
    player.classID, player.level = 1, 40
    peer.classID, peer.level = 1, 40
    player.combatRole, player.talentGroup = "DAMAGER", 1
    local config = { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } }
    player.talentConfigs = { config, copyTree(config) }
    local core = world:connect(player)
    world:step(4)
    local function weapon(id, slot, dps, subclass)
        return entry(id, 30, { DAMAGE_PER_SECOND = dps }, { slot = slot, class = 2, subclass = subclass })
    end
    local items = {
        [811] = weapon(811, "INVTYPE_2HWEAPON", 20, 8),
        [812] = weapon(812, "INVTYPE_WEAPONMAINHAND", 12, 7),
        [813] = weapon(813, "INVTYPE_WEAPONOFFHAND", 30, 7),
    }
    itemAPI(core, items)
    local api, service = core.platform.api, core.upgrades
    api.Enum.ItemWeaponSubclass.Sword2H = 8
    api.Enum.WeaponSlot = { MainHand = 1, OffHand = 2 }
    api.C_Item.GetWeaponEnchantInfo = function()
        return { { hasEnchant = false } }
    end
    local dual, reads = true, 0
    api.CanDualWield = function()
        reads = reads + 1
        return dual
    end
    local at = core.platform:serverTime()
    local function row(id)
        return id == false and { id = false, observedAt = at }
            or { id = id, link = items[id].link, observedAt = at, linkObservedAt = at }
    end
    local profile = core.profiles:localProfile(player.guid)
    local function wear(main, off)
        profile.equipment = { MainHandSlot = row(main), SecondaryHandSlot = row(off) }
        player.equipment = copyTree(profile.equipment)
        service:dirty(true)
    end
    local function unavailable(id, guid, expected)
        local result, reason, candidate = service:compare(id, guid)
        equal(result, nil)
        equal(reason, expected or "upgradeNotComparable")
        return candidate
    end
    wear(811, false)
    local main = assert(service:compare(812))
    equal(main.modelKind, "generic")
    equal(main.modelSupported, false)
    equal(main.buildStatus, "committed")
    assert(hasReason(main, "genericFallback"))
    equal(main.offhandCovered, true)
    assert(main.deltaRaw < 0)
    unavailable(813)
    wear(812, false)
    local off = assert(service:compare(813))
    equal(off.slot, "SecondaryHandSlot")
    equal(off.item.eligibility.state, "known")
    assert(off.deltaRaw > 0)
    equal(off.combinationPartial, false)
    dual = false
    unavailable(813)
    dual = nil
    local uncertain = assert(service:compare(813))
    equal(uncertain.combinationPartial, true)
    assert(not Upgrade.isRecommendation(uncertain))
    dual = true
    player.talentGroup = 2
    core.profiles:markProfileDirty("talents")
    local pending = assert(service:compare(813))
    equal(pending.buildStatus, "pending")
    equal(pending.partial, true)
    world:step(1)
    local switched = assert(service:compare(813))
    equal(switched.buildStatus, "committed")
    assert(switched.buildId ~= main.buildId)
    local remote = addon.Store.remoteProfile(core.guild, peer.guid, true)
    remote.equipment = copyTree(profile.equipment)
    remote.combat = { role = "DAMAGER", skills = { [43] = { rank = 100 } }, observedAt = at }
    local before = reads
    local inferred = assert(service:compare(813, peer.guid))
    equal(inferred.item.eligibility.state, "inferred")
    equal(inferred.buildStatus, "unverified-remote")
    equal(inferred.combinationPartial, true)
    assert(not Upgrade.isRecommendation(inferred))
    remote.combat.skills = {}
    local missing = assert(unavailable(813, peer.guid, "upgradeIneligible"))
    equal(missing.eligibility.state, "missing")
    remote.combat.skills[43] = { rank = 0 }
    local denied = assert(unavailable(813, peer.guid, "upgradeIneligible"))
    equal(denied.eligibility.state, "inferred")
    equal(denied.eligibility.value, false)
    remote.combat.skills[43] = { rank = 100 }
    remote.equipment.SecondaryHandSlot = nil
    unavailable(813, peer.guid)
    equal(reads, before)
end)

test("U21 Mental Dexterity weights Intellect as attack power in the local physical comparison", function()
    local world = World.new()
    local player = world:player("ShamanMentalDexterity", 1)
    player.classID, player.level = 7, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    local node = { ID = 104755, activeRank = 2, activeEntry = { entryID = 129415 } }
    player.talentConfigs = { { nodeIDs = { 104755 }, nodes = { [104755] = node } } }
    local core = world:connect(player)
    local api, build, primary = core.platform.api, "71346", 2
    api.GetBuildInfo = function()
        return "1.60.1", build
    end
    api.C_Traits.GetEntryInfo = function(_, id)
        return id == 129415 and { definitionID = 134216 } or nil
    end
    api.C_Traits.GetDefinitionInfo = function(id)
        return id == 134216 and { spellID = 415140 } or nil
    end
    api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Shaman physical fixture", nil, nil, "DAMAGER", primary
    end
    world:step(4)
    local items = {
        [881] = entry(881, 50, { AGILITY = 1, INTELLECT = 10 }, { subclass = 3 }),
        [882] = entry(882, 50, { AGILITY = 1, INTELLECT = 20 }, { subclass = 3 }),
        [883] = entry(883, 50, { AGILITY = 1, INTELLECT = 10, ATTACK_POWER = 24 }, { subclass = 3 }),
    }
    itemAPI(core, items)
    local profile, at = core.profiles:localProfile(player.guid), core.platform:serverTime()
    profile.equipment = { ChestSlot = { id = 881, link = items[881].link, observedAt = at } }
    core.private:record().bags =
        { observedAt = at, containers = { { slots = { { id = 882 }, { id = 883 } } } } }
    local service = core.upgrades
    local function verify(level, delta, first)
        local result = assert(service:compare(882))
        equal(result.mentalDexterityRatio, level)
        assert(math.abs(result.deltaRaw - delta) < 1e-8)
        local rows = addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
        local ordered = addon.UpgradeSuggestions.merge(rows)
        equal(ordered[1].id, first)
    end
    -- Engine 6 Enhancement weights: Intellect 1.1 plus the talent share of
    -- attack power at 0.5, against 24 attack power (12 points) on 883.
    verify(0.66, 10 * (1.1 + 0.66 * 0.5), 882)
    node.activeRank = 3
    core.profiles:markProfileDirty("talents")
    equal(assert(service:compare(882)).mentalDexterityRatio, nil)
    world:step(1)
    verify(1, 10 * (1.1 + 0.5), 882)
    equal(assert(service:compare(882, nil, "physical")).mentalDexterityRatio, nil)
    build = "71309"
    service:dirty(true)
    verify(nil, 10 * 1.1, 883)
    build, primary = "71346", 4
    core.profiles:markProfileDirty("talents")
    world:step(1)
    -- The talent is of the Enhancement tree: three ranks say more than the
    -- primary stat the client names.
    equal(assert(service:compare(882)).mentalDexterityRatio, 1)
end)

test("U21 Ancestral Knowledge increases only local Shaman caster or healer item Intellect", function()
    local world = World.new()
    local player = world:player("ShamanAncestralKnowledge", 1)
    player.classID, player.level = 7, 60
    player.combatRole, player.talentGroup = "HEALER", 1
    local node = { ID = 104756, activeRank = 4, activeEntry = { entryID = 129416 } }
    -- Fixture node of the Elemental tree, untrained until the damage build.
    local elemental = { ID = 900001, activeRank = 0, activeEntry = { entryID = 900002 } }
    player.talentConfigs =
        { { nodeIDs = { 104756, 900001 }, nodes = { [104756] = node, [900001] = elemental } } }
    local core = world:connect(player)
    local api, build, role, primary = core.platform.api, "71346", "HEALER", 4
    api.GetBuildInfo = function()
        return "1.60.1", build
    end
    api.C_Traits.GetEntryInfo = function(_, id)
        return id == 129416 and { definitionID = 134217 } or id == 900002 and { definitionID = 900003 } or nil
    end
    api.C_Traits.GetDefinitionInfo = function(id)
        return id == 134217 and { spellID = 17485 } or id == 900003 and { spellID = 16035 } or nil
    end
    api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Shaman caster fixture", nil, nil, role, primary
    end
    world:step(4)
    local items = {
        [885] = entry(885, 50, { INTELLECT = 10 }, { subclass = 3 }),
        [886] = entry(886, 50, { INTELLECT = 210, AGILITY = 1 }, { subclass = 3 }),
        [887] = entry(887, 50, { INTELLECT = 10, HEALING_DONE = 120 }, { subclass = 3 }),
    }
    itemAPI(core, items)
    local profile, at = core.profiles:localProfile(player.guid), core.platform:serverTime()
    profile.equipment = { ChestSlot = { id = 885, link = items[885].link, observedAt = at } }
    core.private:record().bags =
        { observedAt = at, containers = { { slots = { { id = 886 }, { id = 887 } } } } }
    local service = core.upgrades
    local function verify(ratio, delta, first)
        local result = assert(service:compare(886))
        equal(result.ancestralKnowledgeRatio, ratio)
        assert(math.abs(result.deltaRaw - delta) < 1e-8, tostring(result.deltaRaw))
        if first then
            local rows = addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
            equal(addon.UpgradeSuggestions.merge(rows)[1].id, first)
        end
    end
    -- Engine 6 Shaman Intellect weights: 0.55 healing, 0.4 caster damage.
    -- 200 Intellect × weight × (1 + ratio) against 120 healing on 887.
    verify(0.08, 200 * 0.55 * 1.08, 887)
    node.activeRank = 5
    core.profiles:markProfileDirty("talents")
    equal(assert(service:compare(886)).ancestralKnowledgeRatio, nil)
    world:step(1)
    verify(0.10, 200 * 0.55 * 1.1, 886)
    assert(math.abs(assert(service:compare(887)).deltaRaw - 120) < 1e-8)
    equal(assert(service:compare(886, nil, "HEALER")).ancestralKnowledgeRatio, nil)
    build = "71309"
    service:dirty(true)
    verify(nil, 200 * 0.55, 887)
    build, role = "71346", "DAMAGER"
    core.profiles:markProfileDirty("talents")
    world:step(1)
    -- The talent is of the Enhancement tree: alone it makes a melee build,
    -- even when the client names Intellect.
    equal(assert(service:compare(886)).modelId, "shamanEnhancement")
    verify(nil, 200 * 1.1 + 0.77)
    elemental.activeRank = 6
    core.profiles:markProfileDirty("talents")
    world:step(1)
    equal(assert(service:compare(886)).modelId, "shamanElemental")
    verify(0.10, 200 * 0.19 * 1.1)
    -- A build chosen by hand (3.1.0) keeps the character's committed ranks
    -- for the scale it values; the observed primary stat still gates them.
    local member = core.roster.members[core.character]
    local function manual(key)
        local selection = { owner = core.character, classID = 7, key = key, name = key }
        return assert(service:measure(886, service:loadout(member, nil, nil, nil, selection)))
    end
    equal(manual("generic:caster").ancestralKnowledgeRatio, 0.10)
    equal(manual("generic:HEALER").ancestralKnowledgeRatio, 0.10)
    equal(manual("generic:physical").ancestralKnowledgeRatio, nil)
    primary = 2
    core.profiles:markProfileDirty("talents")
    world:step(1)
    equal(assert(service:compare(886)).ancestralKnowledgeRatio, nil)
    equal(manual("generic:caster").ancestralKnowledgeRatio, nil)
end)

test("U21 Mental Quickness projects only observed item Intellect at the applied rank", function()
    local world = World.new()
    local player = world:player("ShamanMentalQuickness", 1)
    player.classID, player.level = 7, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    local node = { ID = 104744, activeRank = 1, activeEntry = { entryID = 129404 } }
    player.talentConfigs = { { nodeIDs = { 104744 }, nodes = { [104744] = node } } }
    local core = world:connect(player)
    local api, build = core.platform.api, "71346"
    api.GetBuildInfo = function()
        return "1.60.1", build
    end
    api.C_Traits.GetEntryInfo = function(_, id)
        return id == 129404 and { definitionID = 134205 } or nil
    end
    api.C_Traits.GetDefinitionInfo = function(id)
        return id == 134205 and { spellID = 30812 } or nil
    end
    world:step(4)
    local items = {
        [875] = entry(875, 50, { INTELLECT = 10 }, { subclass = 0 }),
        [876] = entry(876, 50, { INTELLECT = 20 }, { subclass = 0 }),
        [877] = entry(877, 50, { STAMINA = 8 }, { subclass = 0 }),
    }
    itemAPI(core, items)
    local profile, at = core.profiles:localProfile(player.guid), core.platform:serverTime()
    profile.equipment = { ChestSlot = { id = 875, link = items[875].link, observedAt = at } }
    local function compare(id, expected, recommended)
        local result = assert(core.upgrades:compare(id, nil, nil, recommended))
        equal(result.mentalQuicknessPowerDelta, expected)
        return result.deltaRaw
    end
    local baseline = compare(876, 1.5)
    equal(compare(876, nil, true), baseline)
    compare(877, nil) -- Missing is not zero.
    build = "71309"
    equal(compare(876, nil), baseline)
    build = "71346"
    node.activeRank = 2
    core.profiles:markProfileDirty("talents")
    compare(876, nil) -- Do not use the previous rank while pending.
    world:step(1)
    equal(compare(876, 3), baseline)
    node.activeRank = 0
    core.profiles:markProfileDirty("talents")
    world:step(1)
    -- Without the Enhancement point the Shaman counts as a caster again.
    assert(compare(876, nil) < baseline)
end)

test("U22 Living Spirit scales observed item Spirit only for the local Druid healer", function()
    local world = World.new()
    local player = world:player("DruidLivingSpirit", 1)
    player.classID, player.level = 11, 60
    player.combatRole, player.talentGroup = "HEALER", 1
    local node = { ID = 104911, activeRank = 1, activeEntry = { entryID = 129571 } }
    player.talentConfigs = { { nodeIDs = { 104911 }, nodes = { [104911] = node } } }
    local core = world:connect(player)
    local api, build, role = core.platform.api, "71346", "HEALER"
    api.GetBuildInfo = function()
        return "1.60.1", build
    end
    api.C_Traits.GetEntryInfo = function(_, id)
        return id == 129571 and { definitionID = 134372 } or nil
    end
    api.C_Traits.GetDefinitionInfo = function(id)
        return id == 134372 and { spellID = 1309631 } or nil
    end
    api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Druid healer fixture", nil, nil, role, 4
    end
    world:step(4)
    local items = {
        [888] = entry(888, 50, { SPIRIT = 10 }, { subclass = 2 }),
        [889] = entry(889, 50, { SPIRIT = 50 }, { subclass = 2 }),
        [890] = entry(890, 50, { SPIRIT = 10, HEALING_DONE = 43 }, { subclass = 2 }),
    }
    itemAPI(core, items)
    local profile, at = core.profiles:localProfile(player.guid), core.platform:serverTime()
    profile.equipment = { ChestSlot = { id = 888, link = items[888].link, observedAt = at } }
    core.private:record().bags =
        { observedAt = at, containers = { { slots = { { id = 889 }, { id = 890 } } } } }
    local service = core.upgrades
    local function verify(ratio, delta, first)
        local result = assert(service:compare(889))
        equal(result.livingSpiritRatio, ratio)
        assert(math.abs(result.deltaRaw - delta) < 1e-8, tostring(result.deltaRaw))
        if first then
            local rows = addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
            equal(addon.UpgradeSuggestions.merge(rows)[1].id, first)
        end
    end
    -- Restoration Druid Spirit weighs one healing (engine 9): +40 Spirit is 40
    -- before the talent, so only the higher rank lifts it above +43 healing.
    verify(0.05, 42, 890)
    node.activeRank = 3
    core.profiles:markProfileDirty("talents")
    local pending, issue = service:compare(889)
    equal(pending, nil)
    equal(issue, "upgradeNotComparable")
    world:step(1)
    verify(0.15, 46, 889)
    assert(math.abs(assert(service:compare(890)).deltaRaw - 43) < 1e-8)
    equal(assert(service:compare(889, nil, "HEALER")).livingSpiritRatio, nil)
    build = "71309"
    service:dirty(true)
    verify(nil, 40, 890)
    build, role = "71346", "DAMAGER"
    core.profiles:markProfileDirty("talents")
    world:step(1)
    verify(nil, 10)
end)

test("U22 uses only confirmed Heart of the Wild Intellect without adding a Moonkin multiplier", function()
    local world = World.new()
    local player = world:player("DruidHeart", 1)
    player.classID, player.level = 11, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    local modern = { ID = 104958, activeRank = 2, activeEntry = { entryID = 129618 } }
    local old = { ID = 104794, activeRank = 5, activeEntry = { entryID = 129454 } }
    player.talentConfigs = { { nodeIDs = { 104958, 104794 }, nodes = { [104958] = modern, [104794] = old } } }
    local core = world:connect(player)
    local api, build, shifted = core.platform.api, "71346", false
    api.GetBuildInfo = function()
        return "1.60.1", build
    end
    api.C_Traits.GetEntryInfo = function(_, id)
        local d = id == 129618 and 134419 or id == 129454 and 134255
        return d and { definitionID = d } or nil
    end
    api.C_Traits.GetDefinitionInfo = function()
        return { spellID = 17003 }
    end
    api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Druid caster fixture", nil, nil, "DAMAGER", 4
    end
    api.GetShapeshiftForm = function()
        return shifted and 1 or 0
    end
    api.GetNumShapeshiftForms = function()
        return 1
    end
    api.GetShapeshiftFormInfo = function()
        return nil, shifted, true, 24858
    end
    local totalReads = 0
    api.GetSpellBonusDamage = function()
        totalReads = totalReads + 1
        return 500
    end
    world:step(4)
    local items = {
        [891] = entry(891, 50, { INTELLECT = 10 }, { subclass = 2 }),
        [892] = entry(892, 50, { INTELLECT = 60 }, { subclass = 2 }),
        [893] = entry(893, 50, { INTELLECT = 10, SPELL_POWER = 21 }, { subclass = 2 }),
    }
    itemAPI(core, items)
    local profile, at = core.profiles:localProfile(player.guid), core.platform:serverTime()
    profile.equipment = { ChestSlot = { id = 891, link = items[891].link, observedAt = at } }
    core.private:record().bags =
        { observedAt = at, containers = { { slots = { { id = 892 }, { id = 893 } } } } }
    local service = core.upgrades
    local function verify(ratio, delta, first)
        local result = assert(service:compare(892))
        equal(result.heartIntellectRatio, ratio)
        assert(math.abs(result.deltaRaw - delta) < 1e-8, tostring(result.deltaRaw))
        if first then
            local rows = addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
            equal(addon.UpgradeSuggestions.merge(rows)[1].id, first)
        end
        return result
    end
    -- Engine 5 caster Intellect weighs 0.4 spell power: +50 Intellect is 20
    -- before the talent, so only rank 5 lifts it above the +21 spell power item.
    equal(verify(0.04, 20.8, 893).activeFormSpellID, 0)
    shifted = true
    equal(verify(0.04, 20.8, 893).activeFormSpellID, 24858)
    assert(math.abs(assert(service:compare(893)).deltaRaw - 21) < 1e-8)
    modern.activeRank = 5
    core.profiles:markProfileDirty("talents")
    world:step(1)
    verify(0.10, 22, 892)
    modern.activeRank = 0
    core.profiles:markProfileDirty("talents")
    world:step(1)
    verify(nil, 20, 893)
    modern.activeRank, build = 5, "71309"
    core.profiles:markProfileDirty("talents")
    world:step(1)
    verify(nil, 20, 893)
    equal(totalReads, 0)
end)

test("U22 records only a coherent local Druid shape without changing the score", function()
    local world = World.new()
    local player = world:player("DruidFormRead", 1)
    player.classID, player.level = 11, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
    local core = world:connect(player)
    local api = core.platform.api
    api.GetBuildInfo = function()
        return "1.60.1", "71346"
    end
    api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Druid form fixture", nil, nil, "DAMAGER", 4
    end
    world:step(4)
    local items = {
        [879] = entry(879, 50, {}, { subclass = 0 }),
        [880] = entry(880, 50, { INTELLECT = 10 }, { subclass = 0 }),
    }
    itemAPI(core, items)
    local at = core.platform:serverTime()
    local profile = core.profiles:localProfile(player.guid)
    profile.equipment = { ChestSlot = { id = 879, link = items[879].link, observedAt = at } }
    local base = assert(core.upgrades:compare(880))
    equal(base.activeFormSpellID, nil)
    local index, active, spellID = 2, true, 24858 -- Synthetic ID; no Moonkin mapping is asserted.
    local reads, flip = 0, false
    api.GetShapeshiftForm = function()
        reads = reads + 1
        return index
    end
    api.GetNumShapeshiftForms = function()
        return 3
    end
    api.GetShapeshiftFormInfo = function(i)
        equal(i, 2)
        if flip then
            index = 3
        end
        return nil, active, true, spellID
    end
    local function compare(expected, recommended, mode)
        local result = assert(core.upgrades:compare(880, nil, mode, recommended))
        equal(result.activeFormSpellID, expected)
        equal(result.deltaRaw, base.deltaRaw)
        equal(Upgrade.isRecommendation(result), Upgrade.isRecommendation(base))
    end
    compare(nil, true)
    equal(reads, 0)
    compare(24858)
    spellID = 768
    compare(768)
    active = false
    compare(nil)
    index, active = 0, true
    compare(0)
    index, flip = 2, true
    compare(nil)
    index, flip, spellID = 2, false, "opaque"
    compare(nil)
    flip = true
    local before = reads
    api.InCombatLockdown = function()
        return true
    end
    compare(nil)
    equal(reads, before)
    equal(profile.activeFormSpellID, nil)
end)

local function shieldBlockOnly(renderShield)
    local world = World.new()
    local player = world:player("PaladinShieldBlock", 1)
    player.classID, player.level = 2, 60
    player.combatRole, player.talentGroup = "TANK", 1
    player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
    local core = world:connect(player)
    world:step(4)
    local function shield(id, stats)
        return entry(id, 50, stats, { slot = "INVTYPE_SHIELD", subclass = 6 })
    end
    local items = {
        [870] = entry(870, 50, {}, { slot = "INVTYPE_WEAPONMAINHAND", class = 2, subclass = 7 }),
        [871] = shield(871, { BLOCK_VALUE = 0 }),
        [872] = shield(872, { BLOCK_VALUE = 20 }),
        [873] = shield(873, {}),
        [874] = shield(874, { BLOCK_VALUE = 0 }),
    }
    itemAPI(core, items)
    local at = core.platform:serverTime()
    local profile = core.profiles:localProfile(player.guid)
    profile.equipment = {
        MainHandSlot = { id = 870, link = items[870].link, observedAt = at },
        SecondaryHandSlot = { id = 871, link = items[871].link, observedAt = at },
    }
    player.equipment = copyTree(profile.equipment)
    core.upgrades:dirty(true)
    local result = assert(core.upgrades:compare(872))
    equal(result.scale, "TANK")
    -- Engine 5 scores block value (Protection Paladin 0.42 per point), so the
    -- known change is valued instead of shown as an unweighted line.
    assert(math.abs(result.deltaRaw - 20 * 0.42) < 1e-9)
    assert(math.abs(result.changes.blockValue.points - 20 * 0.42) < 1e-9)
    equal(result.changes.blockValue.delta, 20)
    equal(result.shieldBlockUnweighted, nil)
    if renderShield then
        renderShield(core, result)
    end
    -- A zero block value against a known zero changes nothing.
    equal(core.upgrades:compare(874), nil)
    -- An absent block value on a shield is unknown, not zero: about a third
    -- of the Forever shields carry no block value stat (1.60.1.71346 export).
    local unknown = assert(core.upgrades:compare(873))
    equal(unknown.blockValueUnknown, true)
    equal(unknown.deltaPartial, true)
    equal(unknown.deltaRaw, 0)
    assert(not Upgrade.isRecommendation(unknown))
end

test("U20 Protection: a known shield block value change is scored", shieldBlockOnly)

test("U20 shield block value falls back to the tooltip block line", function()
    local world = World.new()
    local core = world:connect(world:player("ShieldTooltip", 1))
    local function shield(id, stats, lines)
        return entry(id, 50, stats, { slot = "INVTYPE_SHIELD", subclass = 6, lines = lines })
    end
    itemAPI(core, {
        [880] = shield(880, {}, { { type = 0, leftText = "44 Blocco" } }),
        [881] = shield(881, { BLOCK_VALUE = 30 }, { { type = 0, leftText = "31 Blocco" } }),
        [882] = shield(882, {}, { { type = 0, leftText = "Scudo 44 Blocco" } }),
        [883] = entry(883, 50, {}, { lines = { { type = 0, leftText = "44 Blocco" } } }),
    })
    core.platform.api.SHIELD_BLOCK_TEMPLATE = "%d Blocco"
    local reader = addon.UpgradeReader
    local fromTooltip = assert(reader.item(core.platform, "880"))
    equal(fromTooltip.stats.blockValue, 44)
    equal(fromTooltip.statData.blockValue.source, "C_TooltipInfo.GetHyperlink")
    equal(Upgrade.shieldBlockValue(fromTooltip), 44)
    -- The structured stat wins; the tooltip never adds to it.
    local structured = assert(reader.item(core.platform, "881"))
    equal(structured.stats.blockValue, 30)
    equal(structured.statData.blockValue.source, "C_Item.GetItemStats")
    -- Text that is not the bare block line, and non-shields, are ignored.
    equal(assert(reader.item(core.platform, "882")).stats.blockValue, nil)
    equal(assert(reader.item(core.platform, "883")).stats.blockValue, nil)
end)

local function shieldBlockUnweighted(renderShield)
    local world = World.new()
    local player = world:player("ShamanShieldBlock", 1)
    player.classID, player.level = 7, 60
    player.combatRole, player.talentGroup = "HEALER", 1
    player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
    local core = world:connect(player)
    core.platform.api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 3, "Shaman healer fixture", nil, nil, "HEALER", 4
    end
    world:step(4)
    local function shield(id, stats)
        return entry(id, 50, stats, { slot = "INVTYPE_SHIELD", subclass = 6 })
    end
    local items = {
        [876] = entry(876, 50, {}, { slot = "INVTYPE_WEAPONMAINHAND", class = 2, subclass = 4 }),
        [877] = shield(877, { BLOCK_VALUE = 10 }),
        [878] = shield(878, { BLOCK_VALUE = 30 }),
    }
    itemAPI(core, items)
    local at = core.platform:serverTime()
    local profile = core.profiles:localProfile(player.guid)
    profile.equipment = {
        MainHandSlot = { id = 876, link = items[876].link, observedAt = at },
        SecondaryHandSlot = { id = 877, link = items[877].link, observedAt = at },
    }
    player.equipment = copyTree(profile.equipment)
    core.upgrades:dirty(true)
    -- Healer tables give block value no weight: a manual comparison shows the
    -- known change beside an unchanged score and is never a recommendation.
    local result = assert(core.upgrades:compare(878))
    equal(result.scale, "HEALER")
    equal(result.deltaRaw, 0)
    equal(result.shieldBlockUnweighted, true)
    equal(result.blockValueScored, nil)
    assert(not Upgrade.isRecommendation(result))
    if renderShield then
        renderShield(core, result, "10 » 30 (+20)", nil)
    end
    equal(core.upgrades:compare(878, nil, nil, true), nil)
end

test("U20 a healer's shield block value change stays beside the score", shieldBlockUnweighted)

local function protectionEvidence(_, renderShield)
    local world = World.new()
    local player = world:player("ProtectionEvidence", 1)
    local peer = world:player("ProtectionPeer", 2)
    player.classID, player.level = 1, 40
    peer.classID, peer.level = 1, 40
    player.combatRole, player.talentGroup = "TANK", 1
    local config = { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } }
    player.talentConfigs = { config, copyTree(config) }
    local core = world:connect(player)
    world:step(4)
    local function shield(id, stats)
        return entry(id, 30, stats, { slot = "INVTYPE_SHIELD", subclass = 6 })
    end
    local function weapon(id, stats)
        return entry(id, 30, stats, { slot = "INVTYPE_WEAPONMAINHAND", class = 2, subclass = 7 })
    end
    local items = {
        [821] = shield(821, { ARMOR = 100, BLOCK_VALUE = 10, STAMINA = 8 }),
        [822] = shield(822, { ARMOR = 100, BLOCK_VALUE = 30, STAMINA = 8 }),
        [823] = shield(823, { ARMOR = 100, STAMINA = 8 }),
        [824] = shield(824, { ARMOR = 100, BLOCK_VALUE = 0, STAMINA = 8 }),
        [825] = shield(825, {
            ARMOR = 120,
            STAMINA = 4,
            BLOCK_RATING = 2,
            DEFENSE_SKILL_RATING = 3,
            DODGE_RATING = 4,
            PARRY_RATING = 5,
        }),
        [826] = weapon(826, { DAMAGE_PER_SECOND = 12, STAMINA = 8 }),
        [827] = weapon(827, { DAMAGE_PER_SECOND = 20, STAMINA = 2 }),
        [828] = shield(828, { ARMOR = 120, STAMINA = 8 }),
        [829] = shield(829, { ARMOR = 120, BLOCK_VALUE = 0, STAMINA = 8 }),
        [830] = shield(830, { ARMOR = 120, BLOCK_VALUE = "opaque", STAMINA = 8 }),
        [831] = shield(831, nil),
        [832] = shield(832, { ARMOR = 120, STAMINA = 8 }),
        [833] = shield(833, { ARMOR = 120, STAMINA = 8 }),
        [834] = shield(834, { ARMOR = 120, BLOCK_VALUE = "invalid", STAMINA = 8 }),
        [835] = shield(835, { ARMOR = 120, BLOCK_VALUE = 0, ITEM_MOD_BLOCK_VALUE_SHORT = 5, STAMINA = 8 }),
    }
    itemAPI(core, items)
    local api, service = core.platform.api, core.upgrades
    api.Enum.WeaponSlot = { MainHand = 1, OffHand = 2 }
    api.C_Item.GetWeaponEnchantInfo = function()
        return { { hasEnchant = false } }
    end
    local at = core.platform:serverTime()
    local function row(id)
        return { id = id, link = items[id].link, observedAt = at, linkObservedAt = at }
    end
    local profile = core.profiles:localProfile(player.guid)
    profile.equipment = { MainHandSlot = row(826), SecondaryHandSlot = row(821) }
    player.equipment = copyTree(profile.equipment)
    service:dirty(true)
    local function compare(id, guid)
        local result = assert(service:compare(id, guid))
        equal(result.modelKind, "generic")
        equal(result.modelSupported, false)
        assert(hasReason(result, "genericFallback"))
        return result
    end
    local block = compare(822)
    equal(block.scale, "TANK")
    -- Engine 5 scores block value (Protection Warrior 0.9 per point).
    assert(math.abs(block.deltaRaw - 20 * 0.9) < 1e-9)
    equal(block.changes.blockValue.delta, 20)
    equal(block.deltaPartial, false)
    equal(block.item.statData.blockValue.unit, "points")
    equal(block.item.statData.blockValue.value, 30)
    equal(block.equipped.SecondaryHandSlot.statData.blockValue.value, 10)
    equal(block.item.stats.block, nil)
    assert(Upgrade.isRecommendation(block))
    -- An absent block value on a shield is unknown, not none: about a third
    -- of the Forever shields carry no block value stat (1.60.1.71346 export)
    -- although every shield blocks. The tank model weighs it, so the result
    -- is partial and never a recommendation.
    local unknown = compare(823)
    equal(unknown.item.statData.blockValue, nil)
    equal(unknown.changes.blockValue.delta, -10)
    equal(unknown.deltaPartial, true)
    equal(unknown.blockValueUnknown, true)
    assert(not Upgrade.isRecommendation(unknown))
    local zero = compare(824)
    equal(zero.item.statData.blockValue.value, 0)
    equal(zero.item.statData.blockValue.state, "known")
    equal(zero.changes.blockValue.delta, -10)
    equal(zero.deltaPartial, false)
    local trade = compare(825)
    equal(trade.changes.armor.delta, 20)
    equal(trade.changes.stamina.delta, -4)
    equal(trade.item.statData.blockRating.unit, "rating")
    equal(trade.item.statData.defenseRating.value, 3)
    equal(trade.item.statData.dodgeRating.value, 4)
    equal(trade.item.statData.parryRating.value, 5)
    if renderShield then
        renderShield(core, block)
        renderShield(core, unknown)
        renderShield(core, zero)
        renderShield(core, trade)
    end
    local threatProxy = compare(827)
    if renderShield then
        renderShield(core, threatProxy)
    end
    equal(threatProxy.changes.weaponDps.delta, 8)
    equal(threatProxy.changes.stamina.delta, -6)
    player.talentGroup = 2
    core.profiles:markProfileDirty("talents")
    local pending = compare(822)
    equal(pending.buildStatus, "pending")
    equal(pending.partial, true)
    world:step(1)
    profile.equipment.SecondaryHandSlot = row(824)
    player.equipment = copyTree(profile.equipment)
    service:dirty(true)
    local absentAgainstZero = compare(823)
    equal(absentAgainstZero.item.statData.blockValue, nil)
    equal(absentAgainstZero.equipped.SecondaryHandSlot.statData.blockValue.value, 0)
    equal(absentAgainstZero.deltaRaw, 0)
    equal(absentAgainstZero.item.partial, false)
    equal(absentAgainstZero.deltaPartial, true)
    equal(absentAgainstZero.blockValueUnknown, true)
    assert(not Upgrade.isRecommendation(absentAgainstZero))
    local presentation = addon.ComparisonPresentation
    local function inspectPositive(id, missingCandidate)
        local result = compare(id)
        assert(result.deltaRaw > 0)
        equal(result.changes.armor.delta, 20)
        -- One side's shield block value is unreadable: a better score is
        -- shown without a label and is not a recommendation.
        equal(result.deltaPartial, true)
        equal(result.blockValueUnknown, true)
        assert(not Upgrade.isRecommendation(result))
        local absent = missingCandidate and result.item or result.equipped.SecondaryHandSlot
        local zeroItem = missingCandidate and result.equipped.SecondaryHandSlot or result.item
        equal(absent.statData.blockValue, nil)
        equal(zeroItem.statData.blockValue.value, 0)
        local summary, sign = presentation.summary(result)
        equal(result.dataConfidence, "partial")
        equal(presentation.isPartial(result), true)
        equal(sign, 1)
        assert(summary:find(addon.L.upgradePositive, 1, true))
        -- Not a recommendation, so it is not a bag suggestion; the manual
        -- comparison names the unreadable block value.
        if renderShield then
            renderShield(core, result)
        end
        return result
    end
    inspectPositive(828, true)
    world.secret = "opaque"
    local opaque = compare(830)
    assert(opaque.deltaRaw > 0)
    equal(opaque.item.statData.blockValue, nil)
    equal(opaque.item.partialStats, true)
    equal(opaque.deltaPartial, true)
    assert(not Upgrade.isRecommendation(opaque))
    equal(presentation.isPartial(opaque), true)
    world.secret = nil
    local invalid = compare(834)
    equal(invalid.item.partialStats, true)
    equal(invalid.deltaPartial, true)
    assert(not Upgrade.isRecommendation(invalid))
    local conflict = compare(835)
    equal(conflict.item.statData.blockValue.state, "conflict")
    if renderShield then
        renderShield(core, conflict)
    end
    equal(conflict.deltaPartial, true)
    assert(not Upgrade.isRecommendation(conflict))
    local unavailable, issue = service:compare(831)
    equal(unavailable, nil)
    equal(issue, "upgradeLoading")
    local getStats = api.C_Item.GetItemStats
    api.C_Item.GetItemStats = function(query)
        if addon.Order.item(query) == 832 then
            error("synthetic stats failure")
        end
        return getStats(query)
    end
    unavailable, issue = service:compare(832)
    equal(unavailable, nil)
    equal(issue, "upgradeLoading")
    api.C_Item.GetItemStats = nil
    unavailable, issue = service:compare(833)
    equal(unavailable, nil)
    equal(issue, "upgradeLoading")
    api.C_Item.GetItemStats = getStats
    profile.equipment.SecondaryHandSlot = row(823)
    player.equipment = copyTree(profile.equipment)
    service:dirty(true)
    inspectPositive(829, false)
    profile.equipment.SecondaryHandSlot = row(828)
    player.equipment = copyTree(profile.equipment)
    service:dirty(true)
    local reverse = compare(824)
    equal(reverse.changes.armor.delta, -20)
    assert(reverse.deltaRaw < 0)
    -- The equipped 828 has no readable block value.
    equal(reverse.deltaPartial, true)
    equal(reverse.blockValueUnknown, true)
    assert(not Upgrade.isRecommendation(reverse))
    profile.equipment.SecondaryHandSlot = row(824)
    player.equipment = copyTree(profile.equipment)
    service:dirty(true)
    local remote = addon.Store.remoteProfile(core.guild, peer.guid, true)
    remote.equipment = copyTree(profile.equipment)
    remote.combat = { role = "TANK", skills = { [43] = { rank = 100 } }, observedAt = at }
    local inferred = compare(827, peer.guid)
    equal(inferred.buildStatus, "unverified-remote")
    equal(inferred.dataConfidence, "partial")
    equal(inferred.item.eligibility.state, "inferred")
end
test("U14 Protection evidence: shield units and scenario tradeoffs remain generic", protectionEvidence)
test("U14 Forever 71346: public Warrior talent IDs survive the reader and name the specialization", function()
    -- TraitNode → TraitNodeEntry → TraitDefinition → SpellID, from the pinned 71346 DB2 tables.
    local tuples = {
        { 110524, 137214, 141974, 1289682, 2 }, -- Arms: Bloodthrill
        { 105944, 130674, 135475, 1290261, 5 }, -- Arms: Weaponmaster
        { 105953, 130683, 135484, 1323963, 3 }, -- Fury: Furious Precision
        { 113636, 141298, 145966, 1329555, 1 }, -- Fury: Reckless Swings
        { 105961, 130691, 135492, 29787, 3 }, -- Protection: Focused Rage
        { 105971, 130701, 135502, 1310316, 2 }, -- Protection: Master of Defense
    }
    local world = World.new()
    local player = world:player("WarriorTalentRows", 1)
    player.classID, player.level = 1, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    local config = { nodeIDs = {}, nodes = {} }
    for _, tuple in ipairs(tuples) do
        local nodeID, entryID = tuple[1], tuple[2]
        config.nodeIDs[#config.nodeIDs + 1] = nodeID
        config.nodes[nodeID] = { ID = nodeID, activeRank = 0, activeEntry = { entryID = entryID } }
    end
    player.talentConfigs = { config }
    local core = world:connect(player)
    local platform, reader = core.platform, addon.ProfileReader
    local api, currentBuild = platform.api, "71346"
    api.GetBuildInfo = function()
        return "1.60.1", currentBuild, "fixture", 16001
    end
    api.C_Traits.GetConfigInfo = function()
        return { treeIDs = { 1117 } }
    end
    api.C_Traits.GetTreeNodes = function(treeID)
        equal(treeID, 1117)
        return config.nodeIDs
    end
    local entryIndex, spellIndex = {}, {}
    for _, tuple in ipairs(tuples) do
        entryIndex[tuple[2]], spellIndex[tuple[3]] = tuple[3], tuple[4]
    end
    api.C_Traits.GetEntryInfo = function(_, entryID)
        return entryIndex[entryID] and { definitionID = entryIndex[entryID] }
    end
    api.C_Traits.GetDefinitionInfo = function(definitionID)
        return spellIndex[definitionID] and { spellID = spellIndex[definitionID] }
    end

    local at = platform:serverTime()
    local member = { classID = 1, level = 60 }
    local function scoring(talents, status)
        return Upgrade.context(member, {
            combat = { role = player.combatRole, primary = 1 },
            talents = talents,
            buildStatus = status,
        }, 1)
    end
    local builds = { [1] = "warriorArms", [3] = "warriorFury", [5] = "warriorProtection" }
    local function checkPair(i)
        player.combatRole = i == 5 and "TANK" or "DAMAGER"
        for _, row in pairs(config.nodes) do
            row.activeRank = 0
        end
        for k = i, i + 1 do
            local t = tuples[k]
            config.nodes[t[1]].activeRank = t[5]
        end
        local talents, combat, status = reader.build(platform, at)
        equal(status, "committed")
        local seen = {}
        for _, row in ipairs(talents.values) do
            seen[row.nodeID] = row
        end
        equal(#talents.values, 2)
        for k = i, i + 1 do
            local t = tuples[k]
            local actual = assert(seen[t[1]])
            equal(actual.entryID, t[2])
            equal(actual.spellID, t[4])
            equal(actual.rank, t[5])
            equal(actual.definitionID, nil) -- not present in the production snapshot
        end
        local resolved =
            Upgrade.resolveBuild(member, { combat = combat, talents = talents, buildStatus = status })
        equal(resolved.source, "inferred")
        equal(resolved.supported, true)
        local context = scoring(talents, status)
        equal(context.modelKind, "specific")
        equal(context.modelId, builds[i])
        -- Of these only Weaponmaster changes what an item is worth.
        equal(#context.talents, i == 1 and 1 or 0)
        return talents
    end
    equal(platform:build().build, "71346")
    checkPair(1)
    checkPair(5)
    local fury = checkPair(3)
    local remote = scoring(fury, "unverified-remote")
    equal(remote.talentsObserved, false)
    equal(#remote.buildIdentity.talents, 0)
    config.staged = true
    local noSnapshot, status = reader.talents(platform, at)
    equal(noSnapshot, nil)
    equal(status, "staged")
    config.staged = false
    config.nodes[113636].activeRank = 0
    local reset = assert(reader.talents(platform, at))
    equal(#reset.values, 1)
    equal(reset.values[1].nodeID, 105953)

    -- The generic reader forwards unknown/inconsistent facts rather than applying a class registry.
    config.nodes[113636].activeRank = 2
    config.nodes[113636].activeEntry.entryID = 130683
    local crossed = assert(reader.talents(platform, at))
    equal(crossed.values[2].entryID, 130683)
    equal(crossed.values[2].spellID, 1323963)
    equal(crossed.values[2].rank, 2)
    equal(#scoring(crossed, "committed").talents, 0)
    currentBuild = "71309"
    equal(platform:build().build, "71309")
    local older = assert(reader.talents(platform, at))
    equal(#older.values, 2)
    equal(scoring(older, "committed").modelId, "warriorFury")
end)

test("U15 Forever 71346: applied Mutilate observed separately from weapon eligibility", function()
    local world = World.new()
    local player = world:player("RogueMutilateEvidence", 1)
    player.classID, player.level = 4, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    local node = { ID = 105709, activeRank = 1, activeEntry = { entryID = 130438 } }
    local config = { nodeIDs = { 105709 }, nodes = { [105709] = node } }
    player.talentConfigs = { config }
    local platform = world:connect(player).platform
    local api = platform.api
    api.GetBuildInfo = function()
        return "1.60.1", "71346", "fixture", 16001
    end
    api.C_Traits.GetConfigInfo = function()
        return { treeIDs = { 1111 } }
    end
    api.C_Traits.GetTreeNodes = function(treeID)
        equal(treeID, 1111)
        return config.nodeIDs
    end
    api.C_Traits.GetEntryInfo = function(_, entryID)
        return entryID == 130438 and { definitionID = 135239 } or nil
    end
    api.C_Traits.GetDefinitionInfo = function(definitionID)
        return definitionID == 135239 and { spellID = 399956 } or nil
    end
    local reader, at = addon.ProfileReader, platform:serverTime()
    local talents, combat, status = reader.build(platform, at)
    equal(status, "committed")
    equal(#talents.values, 1)
    local row = talents.values[1]
    equal(row.nodeID, 105709)
    equal(row.entryID, 130438)
    equal(row.spellID, 399956)
    equal(row.rank, 1)
    local context = Upgrade.context({ classID = 4, level = 60 }, {
        combat = combat,
        talents = talents,
        buildStatus = status,
    }, 2, true)
    equal(context.modelKind, "generic")
    equal(#context.talents, 0) -- observation alone neither scores a dagger nor limits equipping swords.
    config.staged = true
    local staged, stagedStatus = reader.talents(platform, at)
    equal(staged, nil)
    equal(stagedStatus, "staged")
    config.staged = false
    node.activeRank = 0
    equal(#assert(reader.talents(platform, at)).values, 0)
end)

local function mutilateComparison(renderMutilate)
    local world = World.new()
    local player = world:player("RogueMutilateCompare", 1)
    player.classID, player.level = 4, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    local node = { ID = 105709, activeRank = 1, activeEntry = { entryID = 130438 } }
    player.talentConfigs = { { nodeIDs = { 105709 }, nodes = { [105709] = node } } }
    local core = world:connect(player)
    local api = core.platform.api
    local build = "71346"
    api.GetBuildInfo = function()
        return "1.60.1", build
    end
    api.C_Traits.GetEntryInfo = function(_, id)
        return id == 130438 and { definitionID = 135239 } or nil
    end
    api.C_Traits.GetDefinitionInfo = function(id)
        return id == 135239 and { spellID = 399956 } or nil
    end
    world:step(4)
    local function hand(id, slot, subclass, dps)
        return entry(id, 50, { DAMAGE_PER_SECOND = dps }, { class = 2, subclass = subclass, slot = slot })
    end
    local items = {
        [841] = hand(841, "INVTYPE_WEAPONMAINHAND", 15, 20),
        [842] = hand(842, "INVTYPE_WEAPONOFFHAND", 15, 20),
        [843] = hand(843, "INVTYPE_WEAPONMAINHAND", 7, 24),
        [844] = hand(844, "INVTYPE_WEAPONOFFHAND", 7, 24),
        [845] = hand(845, "INVTYPE_WEAPONOFFHAND", 15, 24),
    }
    itemAPI(core, items)
    api.Enum.ItemWeaponSubclass.Dagger = 15
    api.CanDualWield = function()
        return true
    end
    local profile = core.profiles:localProfile(player.guid)
    local at = core.platform:serverTime()
    profile.equipment = {
        MainHandSlot = { id = 841, link = items[841].link, observedAt = at },
        SecondaryHandSlot = { id = 842, link = items[842].link, observedAt = at },
    }
    local function compare(id, warn, recommended)
        local result = assert(core.upgrades:compare(id, nil, nil, recommended))
        equal(result.mutilateDaggerWarning, warn)
        if renderMutilate then
            renderMutilate(core, result, warn)
        end
        return result
    end
    local main = compare(843, true)
    equal(compare(843, true, true).deltaRaw, main.deltaRaw)
    build = "71309"
    equal(compare(843, nil).deltaRaw, main.deltaRaw)
    build = "71346"
    local off = compare(844, true)
    local dagger = compare(845, nil)
    equal(off.deltaRaw, dagger.deltaRaw)
    equal(Upgrade.isRecommendation(off), Upgrade.isRecommendation(dagger))
    node.activeRank = 0
    core.profiles:markProfileDirty("talents")
    compare(843, nil) -- no warning during refresh.
    world:step(1)
    equal(compare(843, nil).deltaRaw, main.deltaRaw)
end

test("U15 Mutilate warning stays separate from item score and eligibility", mutilateComparison)

test("U16 Forever 71346: a single Hunter talent does not select a model, a trained tree does", function()
    local world = World.new()
    local player = world:player("HunterTalentEvidence", 1)
    player.classID, player.level = 3, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    local config = {}
    player.talentConfigs = { config }
    local platform = world:connect(player).platform
    local api = platform.api
    api.GetBuildInfo = function()
        return "1.60.1", "71346", "fixture", 16001
    end
    api.C_Traits.GetConfigInfo = function()
        return { treeIDs = { 1091 } }
    end
    api.C_Traits.GetTreeNodes = function(treeID)
        equal(treeID, 1091)
        return config.nodeIDs
    end
    local reader, at = addon.ProfileReader, platform:serverTime()
    local probes = {
        { 105007, 129671, 134472, 415370, 1 }, -- Lone Wolf
        { 104998, 129662, 134463, 19507, 5 }, -- Ranged Weapon Specialization
        { 104981, 129645, 134446, 1317257, 1 }, -- Strider Kick
        { 104966, 129627, 134428, 1293241, 1 }, -- Summon Hawk
    }
    for _, probe in ipairs(probes) do
        local nodeID, entryID, definitionID, spellID, rank = unpack(probe)
        local node = { ID = nodeID, activeRank = rank, activeEntry = { entryID = entryID } }
        config.nodeIDs, config.nodes = { nodeID }, { [nodeID] = node }
        api.C_Traits.GetEntryInfo = function(_, id)
            return id == entryID and { definitionID = definitionID } or nil
        end
        api.C_Traits.GetDefinitionInfo = function(id)
            return id == definitionID and { spellID = spellID } or nil
        end
        local talents, combat, status = reader.build(platform, at)
        equal(status, "committed")
        equal(#talents.values, 1)
        local row = talents.values[1]
        equal(row.nodeID, nodeID)
        equal(row.entryID, entryID)
        equal(row.spellID, spellID)
        equal(row.rank, rank)
        local context = Upgrade.context({ classID = 3, level = 60 }, {
            combat = combat,
            talents = talents,
            buildStatus = status,
        }, 2, true)
        equal(context.modelKind, rank >= 3 and "specific" or "generic")
        equal(context.modelId, rank >= 3 and "hunterMarksman" or nil)
        equal(#context.talents, 0)
        config.staged = true
        local staged, stagedStatus = reader.talents(platform, at)
        equal(staged, nil)
        equal(stagedStatus, "staged")
        config.staged = false
        node.activeRank = 0
        equal(#assert(reader.talents(platform, at)).values, 0)
    end
end)

local function striderComparison(render)
    local world = World.new()
    local player = world:player("HunterStriderCompare", 1)
    player.classID, player.level = 3, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    local node = { ID = 104981, activeRank = 1, activeEntry = { entryID = 129645 } }
    player.talentConfigs = { { nodeIDs = { 104981 }, nodes = { [104981] = node } } }
    local core = world:connect(player)
    local api = core.platform.api
    local build = "71346"
    api.GetBuildInfo = function()
        return "1.60.1", build
    end
    api.C_Traits.GetEntryInfo = function(_, id)
        return id == 129645 and { definitionID = 134446 } or nil
    end
    api.C_Traits.GetDefinitionInfo = function(id)
        return id == 134446 and { spellID = 1317257 } or nil
    end
    world:step(4)
    local function bow(id, dps, agility)
        return entry(id, 50, { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps, AGILITY = agility }, {
            class = 2,
            subclass = 2,
            slot = "INVTYPE_RANGED",
        })
    end
    local items = { [991] = bow(991, 10, 1), [992] = bow(992, 20, 1), [993] = bow(993, 10, 3) }
    itemAPI(core, items)
    api.Enum.ItemWeaponSubclass.Bows = 2
    local profile, at = core.profiles:localProfile(player.guid), core.platform:serverTime()
    profile.equipment = { RangedSlot = { id = 991, link = items[991].link, observedAt = at } }
    core.upgrades:dirty(true)
    local function compare(id, note, recommended)
        local result = assert(core.upgrades:compare(id, nil, nil, recommended))
        equal(result.striderKickMeleeNote, note)
        if render then
            render(core, result, note)
        end
        return result
    end
    local withNote = compare(992, true)
    local recommendation = compare(992, nil, true)
    equal(recommendation.deltaRaw, withNote.deltaRaw)
    equal(Upgrade.isRecommendation(recommendation), Upgrade.isRecommendation(withNote))
    compare(993, nil) -- flat stats only.
    build = "71309"
    equal(compare(992, nil).deltaRaw, withNote.deltaRaw)
    build = "71346"
    node.activeRank = 0
    core.profiles:markProfileDirty("talents")
    compare(992, nil)
    world:step(1)
    compare(992, nil)
end

test("U16 Strider Kick note is local, build-specific and manual only", striderComparison)

test("U18–U22: generic comparisons and bag suggestions agree about incomplete item data", function()
    local cases = {
        { "WarlockAffliction", 9, "DAMAGER", 4 },
        { "PriestShadow", 5, "DAMAGER", 4 },
        { "PriestHealer", 5, "HEALER", 4 },
        { "PaladinProtection", 2, "TANK", 1 },
        { "ShamanEnhancement", 7, "DAMAGER", 2 },
        { "DruidBalance", 11, "DAMAGER", 4 },
    }
    for _, case in ipairs(cases) do
        local name, classID, role, primary = unpack(case)
        local world = World.new()
        local player = world:player(name, 1)
        player.classID, player.level = classID, 60
        player.combatRole, player.talentGroup = role, 1
        player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
        local core = world:connect(player)
        core.platform.api.C_SpecializationInfo.GetSpecializationInfo = function()
            return 1, name, nil, nil, role, primary
        end
        world:step(4)
        local items = {
            [910] = entry(910, 50, {}, { subclass = 0 }),
            [911] = entry(
                911,
                50,
                { STAMINA = 8, INTELLECT = 8, AGILITY = 8, STRENGTH = 8 },
                { subclass = 0 }
            ),
            [912] = entry(
                912,
                50,
                { STAMINA = 8, INTELLECT = 8, AGILITY = 8, STRENGTH = 8, UNOBSERVED_EFFECT = 20 },
                { subclass = 0 }
            ),
        }
        itemAPI(core, items)
        local service, at = core.upgrades, core.platform:serverTime()
        local profile = core.profiles:localProfile(player.guid)
        profile.equipment = { ChestSlot = { id = 910, link = items[910].link, observedAt = at } }
        service:dirty(true)
        local full = assert(service:compare(911))
        local partial = assert(service:compare(912))
        equal(full.modelKind, "generic")
        equal(partial.modelKind, "generic")
        equal(full.deltaRaw, partial.deltaRaw)
        assert(full.delta > 0 and Upgrade.isRecommendation(full), name)
        equal(partial.deltaPartial, true)
        equal(Upgrade.isRecommendation(partial), false)
        core.private:record().bags =
            { observedAt = at, containers = { { slots = { { id = 911 }, { id = 912 } } } } }
        local rows = addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
        equal(#rows, 1)
        equal(rows[1].id, 911)
    end
end)

test("U21 Enhancement: weapon speed alone does not create an equipment improvement", function()
    local world = World.new()
    local player = world:player("EnhancementSpeed", 1)
    player.classID, player.level = 7, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
    local core = world:connect(player)
    local primary = 2
    core.platform.api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Enhancement fixture", nil, nil, "DAMAGER", primary
    end
    world:step(4)
    local function axe(id, dps, speed)
        return entry(id, 50, { DAMAGE_PER_SECOND = dps }, {
            class = 2,
            subclass = 0,
            slot = "INVTYPE_WEAPONMAINHAND",
            lines = { { type = 0, rightText = "Velocità " .. speed } },
        })
    end
    local items = { [920] = axe(920, 20, "2,0"), [921] = axe(921, 20, "3,6"), [922] = axe(922, 24, "3,6") }
    itemAPI(core, items)
    core.platform.api.Enum.ItemWeaponSubclass.Axe1H = 0
    local api = core.platform.api
    api.Enum.WeaponSlot = { MainHand = 0, OffHand = 1 }
    api.C_PaperDollInfo = {
        GetInventorySlotInfo = function()
            return 16
        end,
    }
    api.GetInventoryItemID = function()
        return 920
    end
    api.GetInventoryItemLink = function()
        return items[920].link
    end
    api.C_Item.GetWeaponEnchantInfo = function()
        return { { hasEnchant = false } }
    end
    local at = core.platform:serverTime()
    local service = core.upgrades
    core.profiles:localProfile(player.guid).equipment = {
        MainHandSlot = { id = 920, link = items[920].link, observedAt = at, linkObservedAt = at },
        SecondaryHandSlot = { id = false, observedAt = at },
    }
    service:dirty(true)
    local tied = assert(service:compare(921))
    equal(tied.item.metadata.speed.value, 3.6)
    equal(tied.equipped.MainHandSlot.metadata.speed.value, 2)
    equal(tied.deltaRaw, 0)
    equal(Upgrade.isRecommendation(tied), false)
    local stronger = assert(service:compare(922))
    assert(stronger.delta > 0 and Upgrade.isRecommendation(stronger))
    core.private:record().bags =
        { observedAt = at, containers = { { slots = { { id = 921 }, { id = 922 } } } } }
    local rows = addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
    equal(#rows, 1)
    equal(rows[1].id, 922)
    -- The spec name alone is not evidence that the physical fit is calibrated.
    primary = nil
    core.profiles:markProfileDirty("talents")
    world:step(1)
    local unavailable, reason = service:compare(922)
    equal(unavailable, nil)
    equal(reason, "upgradeNotComparable")
    equal(#addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows, 0)
    local simulated = assert(service:compare(922, nil, "physical"))
    equal(simulated.simulation, "physical")
    equal(simulated.modelConfidence, "generic")
    assert(hasReason(simulated, "genericInputsInferredOrIncomplete"))
end)

test(
    "caster replaces both hands with a staff without consuming the wand; healer wand DPS is scored",
    function()
        local world = World.new()
        local player = world:player("CasterWeapons", 1)
        player.classID, player.level = 5, 60
        player.combatRole, player.talentGroup = "DAMAGER", 1
        player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
        local core = world:connect(player)
        local api = core.platform.api
        api.C_SpecializationInfo.GetSpecializationInfo = function()
            return 1, "Caster fixture", nil, nil, player.combatRole, 4
        end
        world:step(4)
        local function item(id, slot, kind, subclass, power, dps)
            return entry(id, 50, { ITEM_MOD_SPELL_POWER_SHORT = power, DAMAGE_PER_SECOND = dps }, {
                class = kind,
                subclass = subclass,
                slot = slot,
            })
        end
        local items = {
            [931] = item(931, "INVTYPE_WEAPONMAINHAND", 2, 15, 20, 12),
            [932] = item(932, "INVTYPE_HOLDABLE", 4, 0, 10),
            [933] = item(933, "INVTYPE_RANGEDRIGHT", 2, 19, 0, 20),
            [934] = item(934, "INVTYPE_2HWEAPON", 2, 10, 28, 16),
            [935] = item(935, "INVTYPE_2HWEAPON", 2, 10, 35, 16),
            [936] = item(936, "INVTYPE_RANGEDRIGHT", 2, 19, 0, 36),
            [937] = item(937, "INVTYPE_RANGEDRIGHT", 2, 19, 5, 36),
        }
        itemAPI(core, items)
        api.Enum.ItemWeaponSubclass.Dagger, api.Enum.ItemWeaponSubclass.Staff, api.Enum.ItemWeaponSubclass.Wand =
            15, 10, 19
        local at = core.platform:serverTime()
        local function row(id)
            return { id = id, link = items[id].link, observedAt = at, linkObservedAt = at }
        end
        local equipment = { MainHandSlot = row(931), SecondaryHandSlot = row(932), RangedSlot = row(933) }
        core.profiles:localProfile(player.guid).equipment = equipment
        local service = core.upgrades
        service:dirty(true)
        local poorer = assert(service:compare(934))
        local better = assert(service:compare(935))
        equal(#better.replace, 2)
        equal(better.equipped.MainHandSlot.id, 931)
        equal(better.equipped.SecondaryHandSlot.id, 932)
        equal(better.equipped.RangedSlot, nil)
        equal(poorer.changes.spellPower.delta, -2)
        equal(better.changes.spellPower.delta, 5)
        assert(poorer.delta < 0 and better.delta > 0)

        player.combatRole = "HEALER"
        core.profiles:markProfileDirty("talents")
        world:step(1)
        -- Engine 4 and later: a Priest healer's wand DPS is worth 1 healing
        -- (Forever healer weights), so wand DPS alone is a scored change.
        local wandDpsOnly = assert(service:compare(936))
        equal(wandDpsOnly.scale, "HEALER")
        equal(wandDpsOnly.deltaRaw, 16)
        equal(wandDpsOnly.wandDpsUnweighted, nil)
        equal(wandDpsOnly.changes.weaponDps.delta, 16)
        equal(wandDpsOnly.changes.weaponDps.points, 16)
        local newWand = items[936]
        newWand.stats.DAMAGE_PER_SECOND = nil
        service:itemChanged(936)
        -- A wand whose DPS cannot be read is partial, never a recommendation.
        local unreadable = assert(service:compare(936))
        equal(unreadable.item.partial, true)
        equal(unreadable.deltaPartial, true)
        assert(not Upgrade.isRecommendation(unreadable))
        newWand.stats.DAMAGE_PER_SECOND = 36
        service:itemChanged(936)
        local wand = assert(service:compare(937))
        equal(wand.scale, "HEALER")
        equal(#wand.replace, 1)
        equal(wand.slot, "RangedSlot")
        equal(wand.changes.spellPower.delta, 5)
        equal(wand.changes.weaponDps.points, 16)
        equal(wand.deltaRaw, 21)
        core.private:record().bags =
            { observedAt = at, containers = { { slots = { { id = 936 }, { id = 937 } } } } }
        local rows = addon.UpgradeSuggestions.merge(
            addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
        )
        equal(rows[1].id, 937)
    end
)

test("Migliorie restarts only for a changed item used by its inventory comparison", function()
    local world = World.new()
    local player = world:player("LateItem", 1)
    player.classID, player.level = 5, 60
    player.combatRole, player.talentGroup = "HEALER", 1
    player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
    local core = world:connect(player)
    core.platform.api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Fixture healer", nil, nil, "HEALER", 4
    end
    world:step(4)
    local items = {
        [1001] = entry(1001, 50, {}, { subclass = 1 }),
        [1002] = entry(1002, 50, { INTELLECT = 1, FUTURE_STAT = 20 }, { subclass = 1 }),
        [1003] = entry(1003, 50, { SPELL_POWER = 4 }, { subclass = 1 }),
    }
    itemAPI(core, items)
    local at = core.platform:serverTime()
    core.profiles:localProfile(player.guid).equipment =
        { ChestSlot = { id = 1001, link = items[1001].link, observedAt = at } }
    core.private:record().bags = { observedAt = at, containers = { { slots = { { id = 1002 } } } } }
    local service = core.upgrades
    service:dirty(true)
    local function scan(previous)
        return addon.UpgradeSuggestions.inventory(service, previous, core.platform:time())
    end
    local before = scan()
    equal(#before.rows, 0)
    assert(service:resolve(1003))
    service:itemChanged(1003)
    equal(scan(before), before)
    -- An arrival that changes nothing never restarts the scan.
    service:itemChanged(1002)
    equal(scan(before), before)
    items[1002].stats = { SPELL_POWER = 20 }
    service:itemChanged(1002)
    local after = scan(before)
    assert(after ~= before, "the inventory scan reused results after its item changed")
    equal(after.rows[1].id, 1002)
    items[1002].stats = { SPELL_POWER = 21 }
    service:itemChanged(1002)
    after = scan(after)
    equal(after.rows[1].comparison.deltaRaw, 21)
    items[1001].stats = { SPELL_POWER = 30 }
    service:itemChanged(1001)
    local equipped = scan(after)
    assert(equipped ~= after)
    equal(#equipped.rows, 0)
    service:itemChanged(9999)
    equal(scan(equipped), equipped)
end)

test("U23 queues a chest change without suggesting the old comparison", function()
    local world = World.new()
    local player = world:player("ChangedChest", 1)
    player.classID, player.level = 8, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
    local core = world:connect(player)
    local api = core.platform.api
    api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Fixture caster", nil, nil, "DAMAGER", 4
    end
    local items = {
        [1001] = entry(1001, 50, {}, { subclass = 1 }),
        [1002] = entry(1002, 50, { ITEM_MOD_SPELL_POWER_SHORT = 10 }, { subclass = 1 }),
        [1003] = entry(1003, 50, { ITEM_MOD_SPELL_POWER_SHORT = 20 }, { subclass = 1 }),
    }
    itemAPI(core, items)
    player.equipment = { ChestSlot = { id = 1001, link = items[1001].link } }
    world:step(4)
    local index = api.C_PaperDollInfo.GetInventorySlotInfo("ChestSlot")
    equal(core.platform.equipmentIndices[index], "ChestSlot")
    local service = core.upgrades
    local held = assert(service:loadout(core.roster.members[player.guid]))
    local initial = assert(service:compare(1002))
    equal(initial.deltaRaw, 10)
    assert(service:currentPersonalResult(initial) and Upgrade.isRecommendation(initial))
    local function scan(previous)
        return addon.UpgradeSuggestions.inventory(service, previous, core.platform:time())
    end
    core.private:record().bags = {
        observedAt = core.platform:serverTime(),
        containers = { { slots = { { id = 1002 } } } },
    }
    local before = scan()
    equal(before.rows[1].id, 1002)

    local revision = service.loadoutRevision
    player.equipment.ChestSlot = { id = 1003, link = items[1003].link }
    core.profiles:equipmentChanged(index)
    core.profiles:equipmentChanged(index)
    local now = assert(service:compare(1002))
    local simulated = assert(service:compare(1002, nil, "caster"))
    -- The scan waits for the new chest: it keeps its list, which the page
    -- shows as updating, and suggests nothing from the old comparison.
    local during = scan(before)
    local suggested = 0
    for _, row in ipairs(during.rows) do
        if service:currentPersonalResult(row.comparison) and Upgrade.isRecommendation(row.comparison) then
            suggested = suggested + 1
        end
    end
    assert(during.worker == nil, "a pass started before the chest was read")
    assert(
        not service:currentPersonalResult(initial) and not Upgrade.isRecommendation(now) and suggested == 0,
        ("queued chest: local=%s simulation=%s suggested=%d"):format(
            now.deltaRaw,
            simulated.deltaRaw,
            suggested
        )
    )
    equal(service.loadoutRevision, revision + 1)
    assert(not service:currentPersonalResult(simulated) and not Upgrade.isRecommendation(simulated))
    world:step(1)
    local after = assert(service:compare(1002))
    equal(after.deltaRaw, -10)
    assert(service:currentPersonalResult(after) and not Upgrade.isRecommendation(after))
    assert(not Upgrade.isRecommendation(assert(service:measure(1002, held))))
    equal(#scan(during).rows, 0)

    -- A failed combat read must not revive the last known positive result.
    player.equipment.ChestSlot = { id = 1001, link = items[1001].link }
    world:step(1)
    core.profiles:equipmentChanged(index)
    world:step(1)
    assert(Upgrade.isRecommendation(assert(service:compare(1002))))
    local last = assert(service:compare(1002))
    local nativeRead = api.GetInventoryItemID
    player.equipment.ChestSlot = { id = 1003, link = items[1003].link }
    player.combat = true
    api.GetInventoryItemID = function(unit, slot)
        assert(slot ~= index, "fixture equipment read unavailable")
        return nativeRead(unit, slot)
    end
    core.profiles:equipmentChanged(index)
    world:step(1)
    assert(not service:currentPersonalResult(last))
    assert(not Upgrade.isRecommendation(assert(service:compare(1002))))
    player.combat = false
    api.GetInventoryItemID = nativeRead
    core.profiles:equipmentCombatEnded()
    world:step(1)
    local recovered = assert(service:compare(1002))
    equal(recovered.deltaRaw, -10)
    assert(service:currentPersonalResult(recovered))
end)

test("a previous build snapshot cannot supply a current gear recommendation", function()
    local world = World.new()
    local player = world:player("ChangedRole", 1)
    player.classID, player.level = 5, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
    local core = world:connect(player)
    core.platform.api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Fixture role", nil, nil, player.combatRole, 4
    end
    world:step(4)
    local items = {
        [1001] = entry(1001, 50, {}, { subclass = 1 }),
        [1002] = entry(1002, 50, { SPELL_DAMAGE_DONE = 20 }, { subclass = 1 }),
        [1003] = entry(1003, 50, { SPELL_POWER = 20 }, { subclass = 1 }),
    }
    itemAPI(core, items)
    local at = core.platform:serverTime()
    core.profiles:localProfile(player.guid).equipment =
        { ChestSlot = { id = 1001, link = items[1001].link, observedAt = at } }
    local service = core.upgrades
    service:dirty(true)
    local held = assert(service:loadout(core.roster.members[player.guid]))
    local first = assert(service:measure(1002, held))
    equal(first.scale, "caster")
    assert(service:currentPersonalResult(first) and Upgrade.isRecommendation(first))
    local function scan(previous)
        return addon.UpgradeSuggestions.inventory(service, previous, core.platform:time())
    end
    core.private:record().bags = { observedAt = at, containers = { { slots = { { id = 1002 } } } } }
    local before = scan()
    equal(before.rows[1].id, 1002)

    player.combatRole = "HEALER"
    core.profiles:markProfileDirty("talents")
    assert(not service:currentPersonalResult(first))
    local pending = service:compare(1002)
    assert(not Upgrade.isRecommendation(pending), "pending build yielded a recommendation")
    assert(pending and pending.buildTransitionPartial)
    local during = scan(before)
    equal(#during.rows, 0)
    world:step(1)
    local old = assert(service:measure(1002, held))
    equal(old.scale, "caster")
    assert(not service:currentPersonalResult(old), "old build relabeled current")
    assert(not Upgrade.isRecommendation(old))
    -- Spell damage alone heals nothing (engine 4 and later), so the current
    -- healer build has no comparison for it rather than the old caster value.
    local healer, issue = service:compare(1002)
    equal(healer, nil)
    equal(issue, "upgradeNotComparable")
    local general = assert(service:compare(1003))
    assert(service:currentPersonalResult(general) and Upgrade.isRecommendation(general))
    core.private:record().bags =
        { observedAt = at, containers = { { slots = { { id = 1002 }, { id = 1003 } } } } }
    local after = scan(during)
    equal(#after.rows, 1)
    equal(after.rows[1].id, 1003)
end)

test("hit rating is linear without observed scenario and verified cap", function()
    local world = World.new()
    local player = world:player("HitComparison", 1)
    player.classID, player.level = 1, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
    local core = world:connect(player)
    core.platform.api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Physical fixture", nil, nil, "DAMAGER", 1
    end
    world:step(4)
    local items = {
        [941] = entry(941, 50, {}, { subclass = 0 }),
        [942] = entry(942, 50, { ITEM_MOD_HIT_RATING_SHORT = 20 }, { subclass = 0 }),
        [943] = entry(943, 50, {}, { slot = "INVTYPE_HEAD", subclass = 0 }),
        [944] = entry(944, 50, { ITEM_MOD_HIT_RATING_SHORT = 100 }, { slot = "INVTYPE_HEAD", subclass = 0 }),
    }
    itemAPI(core, items)
    local at = core.platform:serverTime()
    local function row(id)
        return { id = id, link = items[id].link, observedAt = at, linkObservedAt = at }
    end
    local equipment = { ChestSlot = row(941), HeadSlot = row(943) }
    core.profiles:localProfile(player.guid).equipment = equipment
    local service = core.upgrades
    service:dirty(true)
    local low = assert(service:compare(942))
    equipment.HeadSlot = row(944)
    service:dirty(true)
    local high = assert(service:compare(942))
    -- These are fixture ratings, not percentages or a Forever cap. A linear
    -- generic result uses the same item delta on both otherwise known loadouts.
    equal(low.changes.hit.delta, 20)
    equal(high.changes.hit.delta, 20)
    equal(high.deltaRaw, low.deltaRaw)
    equal(high.modelConfidence, "generic")
    -- Engine 5: without the client's hit percentage the cap cannot be placed,
    -- so the linear value is marked as an unknown cap, not a rating issue.
    equal(high.capUnknown, true)
    equal(high.deltaPartial, true)
    equal(Upgrade.isRecommendation(high), false)
    core.private:record().bags = { observedAt = at, containers = { { slots = { { id = 942 } } } } }
    local rows = addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
    equal(#rows, 0)
end)

test("a held loadout drops its hit cap state when the rating conversions change", function()
    local world = World.new()
    local player = world:player("HeldCap", 1)
    player.classID, player.level = 1, 60
    player.combatRole, player.talentGroup = "DAMAGER", 1
    player.talentConfigs = { { nodeIDs = { 10 }, nodes = { [10] = { ID = 10, activeRank = 0 } } } }
    local core = world:connect(player)
    local api = core.platform.api
    api.C_SpecializationInfo.GetSpecializationInfo = function()
        return 1, "Physical fixture", nil, nil, "DAMAGER", 1
    end
    api.CR_HIT_MELEE = 6
    api.UnitLevel = function()
        return player.level
    end
    api.GetCombatRatingBonusForCombatRatingValue = function(_, value)
        return value / 10
    end
    api.GetCombatRatingBonus = function()
        return 2
    end
    api.GetHitModifier = function()
        return 0
    end
    world:step(4)
    local items = {
        [945] = entry(945, 50, {}, { subclass = 0 }),
        [946] = entry(946, 50, { ITEM_MOD_HIT_RATING_SHORT = 20 }, { subclass = 0 }),
    }
    itemAPI(core, items)
    local at = core.platform:serverTime()
    core.profiles:localProfile(player.guid).equipment =
        { ChestSlot = { id = 945, link = items[945].link, observedAt = at, linkObservedAt = at } }
    local service = core.upgrades
    service:dirty(true)
    local held = assert(service:loadout(core.roster.members[player.guid]))
    local capped = assert(service:measure(946, held))
    equal(capped.caps.hit.current, 2)
    equal(capped.capUnknown, false)
    -- A level or eligibility change retires the conversions the cap state was
    -- built from; a sliced consumer still holding the loadout must not reuse it.
    service:invalidateEligibility()
    local stale = assert(service:measure(946, held))
    equal(stale.caps.hit, nil)
    equal(stale.capUnknown, true)
    equal(stale.deltaPartial, true)
end)

-- Forever probe of 3.2.1 (client 1.60.1.71619, level-50 Tauren Feral Druid).
-- The GetItemStats keys below are the probe's; the probe gives only the
-- defense rating of the two rings, so their Stamina is a fixture value.
local probeItems = {
    shoulder = {
        17749,
        "INVTYPE_SHOULDER",
        2,
        {
            ITEM_MOD_NATURE_RESISTANCE_SHORT = 10,
            RESISTANCE3_NAME = 10,
            ITEM_MOD_AGILITY_SHORT = 15,
            RESISTANCE0_NAME = 111,
            ITEM_MOD_STAMINA_SHORT = 9,
        },
    },
    back = {
        17739,
        "INVTYPE_CLOAK",
        1,
        {
            NATURE_RESISTANCE = 10,
            RESISTANCE3_NAME = 10,
            RESISTANCE0_NAME = 37,
            STAMINA = 12,
        },
    },
    neck = {
        274385,
        "INVTYPE_NECK",
        0,
        {
            ITEM_MOD_ATTACK_POWER_VS_HUMANOID_SHORT = 6,
            ITEM_MOD_ATTACK_POWER_SHORT = 6,
            ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 3,
            ITEM_MOD_STAMINA_SHORT = 10,
        },
    },
    ring1 = { 274642, "INVTYPE_FINGER", 0, { DEFENSE_SKILL_RATING = 3, STAMINA = 6 } },
    ring2 = { 275045, "INVTYPE_FINGER", 0, { DEFENSE_SKILL_RATING = 3, STAMINA = 5 } },
}

local function probeWorld(name, level, before)
    local world = World.new()
    local player = world:player(name, 1)
    player.classID, player.level = 11, level
    local extra = before and before(world)
    local core = world:connect(player)
    world:step(4)
    local items, weaker = {}, {}
    for key, spec in pairs(probeItems) do
        local id, slot, subclass, stats = spec[1], spec[2], spec[3], spec[4]
        items[id] = entry(id, 45, stats, { slot = slot, subclass = subclass })
        -- A weaker worn piece in the same slot (one Stamina).
        local worn = 900000 + id % 100000
        items[worn] = entry(worn, 30, { STAMINA = 1 }, { slot = slot, subclass = subclass })
        weaker[key] = worn
    end
    itemAPI(core, items)
    core.platform.api.Enum.ItemArmorSubclass = { Generic = 0, Cloth = 1, Leather = 2, Mail = 3, Plate = 4 }
    local at = core.platform:serverTime()
    local function row(id)
        return { id = id, link = items[id].link, observedAt = at, linkObservedAt = at }
    end
    local profile = seed(core, weaker.shoulder)
    profile.equipment = {
        ShoulderSlot = row(weaker.shoulder),
        BackSlot = row(weaker.back),
        NeckSlot = row(weaker.neck),
        Finger0Slot = row(weaker.ring1),
        Finger1Slot = row(weaker.ring2),
    }
    profile.combat = { role = "DAMAGER", primary = 2, observedAt = at, skills = {} }
    core.upgrades:dirty(true)
    return world, core, items, row, at, extra
end

test("probe 3.2.1: resistances and attack power against humanoids are known, unweighted stats", function()
    local _, core = probeWorld("ProbeReader", 50)
    local reader = addon.UpgradeReader
    for key, spec in pairs(probeItems) do
        local item = assert(reader.item(core.platform, tostring(spec[1])), key)
        equal(item.partialStats, false)
        equal(item.partial, false)
    end
    local shoulder = assert(reader.item(core.platform, "17749"))
    equal(shoulder.stats.natureResistance, 10)
    equal(shoulder.statData.natureResistance.aliases.RESISTANCE3_NAME, 10)
    equal(shoulder.statData.natureResistance.aliases.ITEM_MOD_NATURE_RESISTANCE_SHORT, 10)
    equal(shoulder.stats.agility, 15)
    equal(assert(reader.item(core.platform, "17739")).stats.natureResistance, 10)
    local neck = assert(reader.item(core.platform, "274385"))
    equal(neck.stats.attackPowerVsHumanoid, 6)
    equal(neck.stats.attackPower, 6)
    equal(neck.stats.defense, 3)
    for index, school in ipairs({ "HOLY", "FIRE", "NATURE", "FROST", "SHADOW", "ARCANE" }) do
        local stat = school:lower() .. "Resistance"
        equal(reader.statName(school .. "_RESISTANCE"), stat)
        equal(reader.statName("ITEM_MOD_" .. school .. "_RESISTANCE_SHORT"), stat)
        equal(reader.statName("RESISTANCE" .. index .. "_NAME"), stat)
    end
    equal(reader.statName("RESISTANCE0_NAME"), "armor")
    equal(reader.statName("ATTACK_POWER_VS_UNDEAD"), "attackPowerVsUndead")
    equal(reader.statName("ITEM_MOD_ATTACK_POWER_VS_BEAST_SHORT"), "attackPowerVsBeast")
    -- School spell damage stays deliberately unknown (class-specific value).
    equal(reader.statName("ITEM_MOD_FIRE_DAMAGE_DONE_SHORT"), nil)
    -- The green "Equip:" line of conditional attack power is that stat, not
    -- an unscored effect.
    local undead = entry(960010, 40, { ATTACK_POWER_VS_UNDEAD = 9, STAMINA = 4 }, {
        slot = "INVTYPE_NECK",
        subclass = 0,
        lines = { { type = 45, leftText = "Equip: +9 Attack Power when fighting Undead." } },
    })
    itemAPI(core, { [960010] = undead })
    local read = assert(reader.item(core.platform, "960010"))
    equal(read.stats.attackPowerVsUndead, 9)
    equal(read.partial, false)
    equal(#read.effects, 0)
end)

test("probe 3.2.1: a level-50 Feral scores the probe items normally in Cat and Bear", function()
    local _, core = probeWorld("ProbeFeral", 50)
    local service = core.upgrades
    for _, mode in ipairs({ "physical", "TANK" }) do
        for key, spec in pairs(probeItems) do
            local result = assert(service:compare(spec[1], nil, mode), key .. " " .. mode)
            assert(result.delta > 0, key .. " " .. mode)
            equal(result.deltaPartial, false)
            equal(result.ratingPartial, false)
            equal(result.item.partial, false)
            for _, stat in ipairs({ "natureResistance", "attackPowerVsHumanoid" }) do
                local line = result.changes[stat]
                if line then
                    equal(line.points, 0)
                    assert(line.delta > 0)
                end
            end
        end
        equal(service:compare(17749, nil, mode).changes.natureResistance.delta, 10)
        equal(service:compare(274385, nil, mode).changes.attackPowerVsHumanoid.delta, 6)
    end
    -- Bear values the rings' defense as 0.04% miss, dodge and crit taken per
    -- point (confirmed in game), at its dodge weight of 3.24 per 1%.
    local ring = assert(service:compare(274642, nil, "TANK"))
    assert(math.abs(ring.changes.defense.points - 3 * 0.04 * 3.24 * 3) < 1e-9)
    -- The labels exist for the detail.
    equal(addon.L.upgradeStats.natureResistance, "Nature Resistance")
    assert(addon.L.upgradeStats.attackPowerVsHumanoid)
    for _, stat in ipairs(addon.Upgrade.unweightedStats) do
        assert(addon.L.upgradeStats[stat], stat)
    end
    for _, stat in ipairs({ "hit", "crit", "haste", "dodge", "expertise", "parry", "blockRating" }) do
        assert(addon.L.upgradeRatingStats[stat], stat)
    end
end)

test("probe 3.2.1: a remote member below level 60 converts ratings with the level-60 table", function()
    local _, core, items, row, at, remote = probeWorld("ProbeLocal", 50, function(world)
        local remote = world:player("ProbeRemote", 2)
        remote.classID, remote.level = 1, 45
        return remote
    end)
    items[960001] = entry(960001, 40, { STRENGTH = 5, CRIT_RATING = 14, HIT_RATING = 10 }, {
        slot = "INVTYPE_NECK",
        subclass = 0,
    })
    items[960002] = entry(960002, 30, { STRENGTH = 5 }, { slot = "INVTYPE_NECK", subclass = 0 })
    local received = addon.Store.remoteProfile(core.guild, remote.guid, true)
    received.equipment = { NeckSlot = row(960002) }
    received.combat = { role = "DAMAGER", primary = 1, observedAt = at, skills = {} }
    core.upgrades:dirty(true)
    local result = assert(core.upgrades:compare(960001, remote.guid))
    equal(result.scale, "physical")
    equal(result.ratingFactors.crit, 1 / 14)
    equal(result.ratingFactors.hit, 1 / 10)
    equal(result.ratingPartial, false)
    -- One crit percent at the Warrior's 16.24 per 1%.
    assert(math.abs(result.changes.crit.points - 1.16 * 14) < 1e-9)
    -- The current hit of another member is unknown: only the capped stat stays open.
    equal(result.capUnknown, true)
    items[960003] = entry(
        960003,
        40,
        { STRENGTH = 5, CRIT_RATING = 14 },
        { slot = "INVTYPE_NECK", subclass = 0 }
    )
    local crit = assert(core.upgrades:compare(960003, remote.guid))
    equal(crit.ratingPartial, false)
    equal(crit.capUnknown, false)
    equal(crit.deltaPartial, false)
end)

test("probe 3.2.1: the shield block value is read from a '%s Block' tooltip line", function()
    local world = World.new()
    local core = world:connect(world:player("ProbeShield", 1))
    itemAPI(core, {
        [1203] = entry(1203, 30, { RESISTANCE0_NAME = 1867, STAMINA = 15, STRENGTH = 6 }, {
            slot = "INVTYPE_SHIELD",
            subclass = 6,
            lines = { { type = 0, leftText = "33 Block" } },
        }),
        [12602] = entry(12602, 30, {
            FIRE_RESISTANCE = 8,
            RESISTANCE2_NAME = 8,
            DEFENSE_SKILL_RATING = 10,
            RESISTANCE0_NAME = 2153,
            STAMINA = 7,
        }, { slot = "INVTYPE_SHIELD", subclass = 6, lines = { { type = 0, leftText = "40 Block" } } }),
    })
    core.platform.api.SHIELD_BLOCK_TEMPLATE = "%s Block"
    local reader = addon.UpgradeReader
    local plain = assert(reader.item(core.platform, "1203"))
    equal(plain.stats.blockValue, 33)
    equal(plain.statData.blockValue.source, "C_TooltipInfo.GetHyperlink")
    equal(addon.Upgrade.shieldBlockValue(plain), 33)
    local fire = assert(reader.item(core.platform, "12602"))
    equal(fire.stats.blockValue, 40)
    equal(fire.stats.fireResistance, 8)
    equal(fire.partialStats, false)
end)

test("defense flag: Bear and Warrior tank value defense as avoidance only when enabled", function()
    local function tank(classID, mode)
        return assert(
            Upgrade.context(
                { classID = classID, level = 50 },
                { combat = { role = "TANK" }, talents = { values = {} } },
                nil,
                false,
                mode
            )
        )
    end
    local item = gear(40, "INVTYPE_NECK", { defense = 10 })
    local base = { NeckSlot = false }
    local function defense(context)
        return assert(Upgrade.compare(item, base, context)).changes.defense.points
    end
    local confirmed = Upgrade.defensePerPoint
    equal(confirmed.dodge, 0.04)
    Upgrade.defensePerPoint = nil
    local bear, warrior, paladin = tank(11), tank(1), tank(2)
    equal(bear.scale, "feralBear")
    equal(warrior.scale, "TANK")
    -- Off: the sourced per-rating weights.
    assert(math.abs(defense(bear) - 22.7) < 1e-9)
    assert(math.abs(defense(warrior) - 3.9) < 1e-9)
    assert(math.abs(defense(paladin) - 11.2) < 1e-9)
    equal(bear.defenseModel, nil)
    local cat = tank(11, "physical")
    equal(cat.weights.defense, nil)
    -- On (the confirmed table): 0.04% per point of each avoidance the model
    -- can use; crit taken is valued as a miss.
    Upgrade.defensePerPoint = confirmed
    local ok, err = pcall(function()
        bear, warrior, paladin, cat = tank(11), tank(1), tank(2), tank(11, "physical")
        -- Bear: miss, dodge and crit taken at 3.24 per 1%; no parry or block.
        assert(math.abs(defense(bear) - 10 * 0.04 * 3.24 * 3) < 1e-9)
        equal(bear.defenseModel.parts.parry, nil)
        equal(bear.defenseModel.parts.block, nil)
        assert(math.abs(bear.defenseModel.parts.critTaken - 0.04 * 3.24) < 1e-9)
        -- Warrior: miss, dodge, crit taken (1.32 per 1% each) and parry (1.95).
        assert(math.abs(defense(warrior) - 10 * 0.04 * (1.32 * 3 + 1.95)) < 1e-9)
        equal(warrior.defenseModel.parts.block or 0, 0)
        -- Paladin: dodge 0.9, parry 0.77, block 0.65 per rating.
        local expected = 0.04 * (0.9 * 12 * 3 + 0.77 * 15 + 0.65 * 5)
        assert(math.abs(defense(paladin) - 10 * expected) < 1e-9)
        equal(cat.weights.defense, nil)
        -- Natural Reaction raises dodge, not the miss share.
        local reaction = assert(
            Upgrade.context(
                { classID = 11, level = 50 },
                { combat = { role = "TANK" }, talents = { values = { { spellID = 417051, rank = 5 } } } }
            )
        )
        assert(math.abs(reaction.defenseModel.parts.miss - 0.04 * 3.24) < 1e-9)
        assert(math.abs(reaction.defenseModel.parts.dodge - 0.04 * 3.24 * 1.15) < 1e-9)
    end)
    Upgrade.defensePerPoint = confirmed
    if not ok then
        error(err, 0)
    end
end)

return function(render, renderShield, renderMutilate, renderStrider)
    striderComparison(renderStrider)
    mutilateComparison(renderMutilate)
    protectionEvidence(render, renderShield)
    shieldBlockOnly(renderShield)
    shieldBlockUnweighted(renderShield)
    bagEvidence(render)
end
