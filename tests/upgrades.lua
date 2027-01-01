local addon, World, equal, test = ...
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

test("signed upgrades use class, role and committed talent ranks independently of item level", function()
    local equipped = gear(1, "INVTYPE_CHEST", { strength = 8, stamina = 1 })
    local candidate = gear(999, "INVTYPE_ROBE", { strength = 2, stamina = 8 })
    local member = { classID = 1, level = 40 }
    local profile = { combat = { role = "DAMAGER" }, talents = { values = {} } }
    local result =
        assert(Upgrade.compare(candidate, { ChestSlot = equipped }, Upgrade.context(member, profile, 1)))
    assert(result.delta < 0)
    equal(result.changes.strength.delta, -6)
    equal(result.changes.stamina.delta, 7)
    profile.combat.preferred = "TANK"
    result = assert(Upgrade.compare(candidate, { ChestSlot = equipped }, Upgrade.context(member, profile, 1)))
    assert(result.delta > 0)
    candidate.minLevel = 41
    equal(Upgrade.compare(candidate, { ChestSlot = equipped }, Upgrade.context(member, profile, 1)), nil)

    local twoHand = gear(88, "INVTYPE_2HWEAPON", { weaponDps = 12 })
    local baseline =
        { MainHandSlot = gear(3, "INVTYPE_WEAPON", { weaponDps = 10 }), SecondaryHandSlot = false }
    profile.combat.preferred = nil
    local noTalent = Upgrade.compare(twoHand, baseline, Upgrade.context(member, profile, 1))
    profile.talents.values = { { spellID = 12163, rank = 3 } }
    local talent = Upgrade.compare(twoHand, baseline, Upgrade.context(member, profile, 1))
    assert(talent.delta > noTalent.delta)
end)

test("rings, trinkets and weapon swaps respect uniqueness and unreadable slots", function()
    local context = Upgrade.context({ classID = 4, level = 40 }, { combat = { role = "DAMAGER" } }, 2, true)
    local weak = gear(5, "INVTYPE_FINGER", { agility = 1 })
    local strong = gear(6, "INVTYPE_FINGER", { agility = 5 })
    local offer = gear(10, "INVTYPE_FINGER", { agility = 9 })
    equal(Upgrade.compare(offer, { Finger0Slot = strong, Finger1Slot = weak }, context).slot, "Finger1Slot")
    weak.category, offer.category, offer.limit, offer.unique = 8, 8, 1, true
    equal(Upgrade.compare(offer, { Finger0Slot = strong, Finger1Slot = weak }, context).slot, "Finger1Slot")
    -- An unread second ring slot leaves the unique group unverified: the
    -- comparison stays a partial estimate and is never recommended.
    local unread = assert(Upgrade.compare(offer, { Finger0Slot = strong }, context))
    assert(unread.uniquePartial and not Upgrade.isRecommendation(unread))
    local trinket = gear(20, "INVTYPE_TRINKET", { stamina = 9 })
    equal(
        Upgrade.compare(trinket, { Trinket0Slot = false, Trinket1Slot = false }, context).slot,
        "Trinket0Slot"
    )

    local main = gear(50, "INVTYPE_WEAPON", { weaponDps = 10 })
    local off = gear(51, "INVTYPE_WEAPON", { weaponDps = 8 })
    local two = gear(52, "INVTYPE_2HWEAPON", { weaponDps = 11 })
    local result = assert(Upgrade.compare(two, { MainHandSlot = main, SecondaryHandSlot = off }, context))
    equal(#result.replace, 2)
    equal(result.offhandCovered, false)
    assert(result.delta < 0)
    equal(Upgrade.compare(two, { MainHandSlot = main }, context), nil)
    local otherTwo = gear(53, "INVTYPE_2HWEAPON", { weaponDps = 14 })
    local equipped = { MainHandSlot = two, SecondaryHandSlot = false }
    result = assert(Upgrade.compare(otherTwo, equipped, context))
    equal(result.offhandCovered, true)
    equal(#result.replace, 1)
    assert(math.abs(result.baseline - 11 * 5.3) < 1e-9)
    equal(result.gearLevel, two.itemLevel)
    result = assert(Upgrade.compare(main, equipped, context))
    equal(result.offhandCovered, true)
    assert(math.abs(result.baseline - 11 * 5.3) < 1e-9)
    local offOnly = gear(34, "INVTYPE_WEAPONOFFHAND", { agility = 100 })
    offOnly.weapon = true
    equal(Upgrade.compare(offOnly, { MainHandSlot = two, SecondaryHandSlot = false }, context), nil)
    context.dualWield = false
    equal(Upgrade.compare(offOnly, { MainHandSlot = main, SecondaryHandSlot = false }, context), nil)
end)

test("temporary role simulations keep unweighted changes and the automatic comparison intact", function()
    local member = { classID = 11, level = 35 }
    local profile = { combat = { role = "DAMAGER", primary = 2 }, talents = { values = {} } }
    local equipped = {
        MainHandSlot = gear(5, "INVTYPE_2HWEAPON", { weaponDps = 27.7, attackPower = 32 }),
        SecondaryHandSlot = false,
    }
    local staff = gear(6, "INVTYPE_2HWEAPON", { weaponDps = 16.2, spellPower = 28 })
    local physical = assert(Upgrade.compare(staff, equipped, Upgrade.context(member, profile)))
    local caster =
        assert(Upgrade.compare(staff, equipped, Upgrade.context(member, profile, nil, nil, "caster")))
    assert(physical.delta < 0 and caster.delta > 0)
    equal(physical.changes.spellPower.delta, 28)
    equal(physical.changes.spellPower.points, 0)
    equal(caster.changes.weaponDps.delta, -11.5)
    equal(caster.changes.weaponDps.points, 0)
    equal(Upgrade.context(member, profile).scale, "physical")
    equal(profile.combat.primary, 2)
end)

local function itemAPI(core, items)
    local api = core.platform.api
    -- Rating conversions apply only while the client reports the roster level.
    api.UnitLevel = api.UnitLevel
        or function()
            local member = core.roster.members[core.character]
            return member and member.level
        end
    local function configured(value)
        return items[type(value) == "number" and value or addon.Order.item(value)]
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
                -- The client answers with the requested variant.
                local variant = type(query) == "string" and query:match("item:[^|]+")
                return item.name,
                    variant and ("|H%s|h[%s]|h"):format(variant, item.name) or item.link,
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
        GetItemUniquenessByID = function()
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

-- The client reports the equipped hands and no temporary enchant on them.
local function plainHands(core)
    local api = core.platform.api
    local indices = { MainHandSlot = 16, SecondaryHandSlot = 17 }
    api.Enum.WeaponSlot = { MainHand = 0, OffHand = 1 }
    api.C_PaperDollInfo = api.C_PaperDollInfo or {}
    api.C_PaperDollInfo.GetInventorySlotInfo = function(slot)
        return indices[slot]
    end
    local function row(index)
        local profile = core.profiles:localProfile(core.character)
        for slot, at in pairs(indices) do
            local equipped = at == index and profile and profile.equipment[slot]
            if equipped and equipped.link then
                return equipped
            end
        end
    end
    api.GetInventoryItemID = function(_, index)
        local equipped = row(index)
        return equipped and equipped.id
    end
    api.GetInventoryItemLink = function(_, index)
        local equipped = row(index)
        return equipped and equipped.link
    end
    api.C_Item.GetWeaponEnchantInfo = function()
        return { { hasEnchant = false } }
    end
end

-- The local build counts only once the native reader committed it.
local function commit(core, profile)
    core.profiles.buildStatus = "committed"
    core.profiles.buildSnapshot = { talents = profile.talents, combat = profile.combat }
end

local function seed(core, equipment, recipe, slot)
    local guid, at = core.character, core.platform:serverTime()
    local profile = addon.Store.profile(core.db, core.identity.key, guid, true)
    profile.combat = { role = "DAMAGER", observedAt = at, skills = {} }
    profile.talents = { group = 1, values = {}, observedAt = at }
    profile.equipment = {
        [slot or "ChestSlot"] = {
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
    commit(core, profile)
    return profile
end

test("Feral recommendations handle the reported Forever tank and leveling weapon choices", function()
    local world = World.new()
    local player = world:player("Feral", 1)
    player.classID, player.level = 11, 37
    local core = world:connect(player)
    world:step(4)
    local function weapon(id, stats)
        return entry(id, 38, stats, { slot = "INVTYPE_2HWEAPON", class = 2 })
    end
    local worn, alliance, striking, harpoon = 101, 285350, 102, 274601
    itemAPI(core, {
        [worn] = weapon(worn, {
            RESISTANCE0_NAME = 60,
            ITEM_MOD_ATTACK_POWER_SHORT = 32,
            ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 27.7,
        }),
        [alliance] = weapon(alliance, {
            ITEM_MOD_STAMINA_SHORT = 9,
            ITEM_MOD_SPIRIT_SHORT = 9,
            ITEM_MOD_SPELL_POWER_SHORT = 28,
            ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 16.2,
        }),
        [striking] = weapon(striking, {
            ITEM_MOD_STRENGTH_SHORT = 9,
            ITEM_MOD_STAMINA_SHORT = 6,
            ITEM_MOD_INTELLECT_SHORT = 14,
            ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 31.3,
        }),
        [harpoon] = weapon(harpoon, {
            ITEM_MOD_STAMINA_SHORT = 15,
            ITEM_MOD_DODGE_RATING_SHORT = 12,
            ITEM_MOD_HIT_RATING_SHORT = 5,
            ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 35.7,
        }),
    })
    local api = core.platform.api
    api.CR_DODGE, api.CR_HIT_MELEE = 13, 6
    local conversions = 0
    api.GetCombatRatingBonusForCombatRatingValue = function(rating, value)
        conversions = conversions + 1
        return value / (rating == api.CR_DODGE and 12 or 10)
    end
    -- The current hit chance is readable for the player, well below the cap.
    api.GetCombatRatingBonus = function()
        return 2
    end
    api.GetHitModifier = function()
        return 0
    end
    local profile = seed(core, worn)
    local equipped = profile.equipment.ChestSlot
    profile.equipment = { MainHandSlot = equipped, SecondaryHandSlot = { id = false } }
    profile.combat = { role = "TANK", primary = 4 }
    commit(core, profile)
    plainHands(core)
    profile.talents.values = {
        { spellID = 16934, rank = 5 },
        { spellID = 16940, rank = 2 },
        { spellID = 16929, rank = 3 },
        { spellID = 16942, rank = 3 },
        { spellID = 16947, rank = 5 },
        { spellID = 16958, rank = 2 },
        { spellID = 16972, rank = 3 },
        { spellID = 1238122, rank = 1 },
        { spellID = 417051, rank = 3 },
    }

    local staff, banked = assert(core.upgrades:compare(striking)), assert(core.upgrades:compare(alliance))
    local spear = assert(core.upgrades:compare(harpoon))
    equal(spear.scale, "feralBear")
    equal(spear.offhandCovered, true)
    equal(#spear.replace, 1)
    equal(staff.changes.intellect.points, 0)
    equal(staff.changes.armor.delta, -60)
    assert(staff.changes.attackPower.points < 0 and staff.changes.weaponDps.points > 0)
    -- Engine 5: weapon DPS counts fully in Bear Form, so the faster staff is a
    -- marginal Bear upgrade while Harpoon of Command stays clearly ahead.
    assert(banked.delta < 0 and staff.delta > 0 and spear.delta > 5 * staff.delta)
    equal(spear.changes.dodge.delta * spear.ratingFactors.dodge, 1)
    equal(spear.changes.hit.delta * spear.ratingFactors.hit, 0.5)
    equal(spear.partial, false)
    equal(conversions, 2)

    local catSpear = assert(core.upgrades:compare(harpoon, nil, "physical"))
    equal(catSpear.scale, "feralCat")
    -- Cat weights follow the timesaver.gg set (1 weapon DPS = 14 AP, 1 Strength
    -- = 2 AP): Striking Staff's +3.6 DPS and 9 Strength (about 68 AP) beat the
    -- worn staff's 32 AP, so it is a Cat upgrade too, behind the Harpoon.
    local catStaff = core.upgrades:compare(striking, nil, "physical")
    assert(catSpear.delta > 0 and catStaff.delta > 0 and catSpear.delta > catStaff.delta)
    assert(core.upgrades:compare(alliance, nil, "physical").delta < 0)

    local private = core.private:record()
    private.bags = { containers = { { slots = { { id = alliance }, { id = striking }, { id = harpoon } } } } }
    local scan = addon.UpgradeSuggestions.inventory(core.upgrades, nil, core.platform:time())
    equal(#scan.rows, 2)
    local found = { [scan.rows[1].id] = true, [scan.rows[2].id] = true }
    assert(found[harpoon] and found[striking])

    local member = core.roster.members[core.character]
    member.level = member.level + 1
    assert(core.upgrades:compare(harpoon))
    equal(conversions, 4)
    local fallback = Upgrade.context(member, profile)
    local ratingItem = gear(3, "INVTYPE_2HWEAPON", { dodge = 12, feralAttackPower = 20 })
    local base = { MainHandSlot = gear(4, "INVTYPE_2HWEAPON", { stamina = 1 }), SecondaryHandSlot = false }
    local partial = assert(Upgrade.compare(ratingItem, base, fallback))
    equal(partial.partial, false)
    assert(partial.changes.feralAttackPower.points > 0)
    profile.combat.role = "DAMAGER"
    equal(Upgrade.context(member, profile).scale, "feralCat")
    equal(Upgrade.context(member, profile, nil, false, "TANK").scale, "feralBear")
    equal(Upgrade.context(member, profile, nil, false, "caster").scale, "caster")
    profile.combat.preferred = "HEALER"
    equal(Upgrade.context(member, profile).scale, "HEALER")
end)

test("between tank and healer the talents decide before the declared role and the client's", function()
    local druid = { classID = 11, level = 60 }
    local function scale(member, spell, role, preferred, mask, status)
        local context = Upgrade.context(member, {
            buildStatus = status or "committed",
            combat = { role = role, preferred = preferred, preferredRoles = mask },
            talents = { values = { { spellID = spell, rank = 5 } } },
        })
        return context.scale, context.variant
    end
    local restoration, feral, balance = 17104, 16934, 16814
    -- Declared tank, or tank and healer with a client still on the other build.
    for _, case in ipairs({ { "HEALER", "TANK" }, { "TANK", "TANK", 3 }, { "TANK" }, { nil, "TANK", 3 } }) do
        local kind, variant = scale(druid, restoration, case[1], case[2], case[3])
        equal(kind, "HEALER")
        equal(variant, "druidRestoration")
    end
    -- A Balance Druid does not tank: it heals when it says so.
    equal(scale(druid, balance, "TANK", "TANK", 3), "HEALER")
    equal(scale(druid, balance, "TANK", "TANK"), "caster")
    -- Feral and Fury leave the choice to the declaration.
    equal(scale(druid, feral, "DAMAGER", "TANK"), "feralBear")
    equal(scale(druid, feral, "DAMAGER"), "feralCat")
    -- Damage is a choice of its own.
    equal(scale(druid, restoration, "HEALER", "DAMAGER"), "physical")
    local warrior = { classID = 1, level = 60 }
    equal(scale(warrior, 12163, "DAMAGER", "TANK"), "TANK")
    -- Talents that are not confirmed decide nothing.
    equal(scale(druid, restoration, "TANK", "TANK", nil, "pending"), "feralBear")
end)

test("generic ratings use the client conversion, else the level-60 table at every level", function()
    local member = { classID = 1, level = 30 }
    local profile = { combat = { role = "DAMAGER", primary = 1 }, talents = { values = {} } }
    local context = Upgrade.context(member, profile, 1)
    equal(context.scale, "physical")
    -- 1.16 per crit rating at the level-60 conversion is 16.24 per 1%.
    assert(math.abs(context.percentWeights.crit - 1.16 * 14) < 1e-9)
    -- Without a client conversion the level-60 table converts (engine 8):
    -- the 3.2.1 probe read it at level 50, so the change is not partial.
    equal(context.ratingFactors.crit, 1 / 14)
    local item = gear(30, "INVTYPE_CHEST", { crit = 14 })
    local base = { ChestSlot = gear(29, "INVTYPE_CHEST", { stamina = 0 }) }
    local raw = assert(Upgrade.compare(item, base, context))
    equal(raw.ratingPartial, false)
    assert(math.abs(raw.changes.crit.points - 14 * 1.16) < 1e-9)
    -- The player's own conversion comes first (14 rating = 2% here).
    Upgrade.applyRatingFactors(context, { crit = 2 / 14 })
    equal(context.ratingFactors.crit, 2 / 14)
    local converted = assert(Upgrade.compare(item, base, context))
    equal(converted.ratingPartial, false)
    assert(math.abs(converted.changes.crit.points - 2 * 1.16 * 14) < 1e-9)
    -- An unusable client value falls back to the table.
    Upgrade.applyRatingFactors(context, { crit = 0 / 0, hit = -1 })
    equal(context.ratingFactors.crit, 1 / 14)
    equal(context.ratingFactors.hit, 1 / 10)
    -- A rating weighted per percent with no conversion at all (a held
    -- loadout whose conversions were cleared) is still partial.
    context.ratingFactors = {}
    equal(assert(Upgrade.compare(item, base, context)).ratingPartial, true)
    -- At level 60 another member's rating is not partial.
    local remote = Upgrade.context({ classID = 1, level = 60 }, profile, 1)
    equal(assert(Upgrade.compare(item, base, remote)).ratingPartial, false)
    -- Casters weigh per percent too, with the spell conversion.
    local mage = Upgrade.context(
        { classID = 8, level = 30 },
        { combat = { role = "DAMAGER" }, talents = { values = {} } }
    )
    equal(mage.scale, "caster")
    assert(math.abs(mage.percentWeights.crit - 0.86 * 14) < 1e-9)
    Upgrade.applyRatingFactors(mage, { crit = 1, spellCrit = 1 / 14, hit = 1 })
    equal(mage.ratingFactors.crit, 1 / 14)
    equal(mage.ratingFactors.hit, 1 / 10)
    local hunter = Upgrade.context(
        { classID = 3, level = 30 },
        { combat = { role = "DAMAGER" }, talents = { values = {} } }
    )
    equal(hunter.caps.hit.kind, "ranged")
    Upgrade.applyRatingFactors(hunter, { hit = 1, rangedHit = 0.1 })
    equal(hunter.ratingFactors.hit, 0.1)
    local mageItem = gear(30, "INVTYPE_CHEST", { crit = 14 })
    local spell = assert(Upgrade.compare(mageItem, base, mage))
    equal(spell.ratingPartial, false)
    assert(math.abs(spell.changes.crit.points - 14 * 0.86) < 1e-9)
end)

test("a Druid tank uses the Bear model without talent evidence", function()
    local member = { classID = 11, level = 20 }
    -- Observed tank role in a committed build with no Feral talents yet.
    local own = Upgrade.context(member, { combat = { role = "TANK" }, talents = { values = {} } })
    equal(own.scale, "feralBear")
    equal(own.modelKind, "specific")
    equal(own.weights.parry, nil)
    equal(own.weights.blockValue, nil)
    -- Another member's scoring profile keeps only the declared role: Bear, but
    -- not a supported model.
    local remote = Upgrade.context(member, {
        combat = { preferred = "TANK" },
        buildStatus = "unverified-remote",
    })
    equal(remote.scale, "feralBear")
    equal(remote.modelSupported, false)
    -- Without a tank role nothing identifies Cat or Balance.
    local unknown =
        Upgrade.context(member, { combat = { preferred = "DAMAGER" }, buildStatus = "unverified-remote" })
    equal(unknown.modelKind, "generic")
end)

test("damage of one school counts only for the builds that cast it", function()
    local function weights(classID, key)
        return assert(Upgrade.manualContext({ classID = classID, level = 60 }, "model:" .. key)).weights
    end
    equal(weights(5, "priestShadow").shadowDamage, 1)
    equal(weights(5, "priestShadow").holyDamage, nil)
    equal(weights(5, "priestHoly").holyDamage, nil)
    equal(weights(8, "mageFire").fireDamage, 1)
    equal(weights(8, "mageFire").frostDamage, nil)
    equal(weights(7, "shamanElemental").natureDamage, 0.69)
    equal(weights(1, "warriorFury").fireDamage, nil)
    -- No build gets more from the schools together than from every school at once.
    local schools = { "holy", "fire", "nature", "frost", "shadow", "arcane" }
    for classID, rows in pairs(addon.ClassSpecs.list) do
        for _, spec in ipairs(rows) do
            local sum, own = 0, weights(classID, spec.id)
            for _, school in ipairs(schools) do
                sum = sum + (own[school .. "Damage"] or 0)
            end
            assert(sum <= (own.spellDamage or 0) + 0.001, spec.id)
        end
    end
    -- Against players the shares are those of the same build.
    equal(weights(8, "pvpMageFrost").frostDamage, weights(8, "pvpMageFrost").spellDamage)
end)

test("piercing and the damage of each blow count only for who uses them", function()
    local function weights(classID, key)
        return assert(Upgrade.manualContext({ classID = classID, level = 60 }, "model:" .. key)).weights
    end
    equal(weights(5, "priestShadow").spellPiercing, 2.49)
    equal(weights(8, "mageFire").spellPiercing, 2)
    equal(weights(5, "priestHoly").spellPiercing, nil)
    equal(weights(1, "warriorFury").spellPiercing, nil)
    equal(weights(4, "rogueCombat").physicalDamage, 8 * weights(4, "rogueCombat").attackPower)
    equal(weights(8, "mageFire").physicalDamage, nil)
end)

test("Retribution uses hybrid damage weights and compares weapon damage for Seal of Command", function()
    local member = { classID = 2, level = 39 }
    local combat = { role = "DAMAGER", primary = 4 }
    local talents = { values = { { spellID = 20375, rank = 1 }, { spellID = 20111, rank = 3 } } }
    local context = Upgrade.context(member, { combat = combat, talents = talents }, 4)
    equal(context.scale, "retribution")
    assert(context.weights.strength > context.weights.spellPower)
    assert(context.weights.spellPower > 0 and context.weights.holyDamage > 0)
    assert(context.weights.expertise > 0)

    local fast = gear(101, "INVTYPE_2HWEAPON", { weaponDps = 30 })
    local slow = gear(102, "INVTYPE_2HWEAPON", { weaponDps = 30 })
    fast.speed, slow.speed = 2.8, 3.6
    local equipment = { MainHandSlot = fast, SecondaryHandSlot = false }
    local result = assert(Upgrade.compare(slow, equipment, context))
    assert(result.delta > 0 and result.changes.weaponHit.points > 0)
    -- Without Retribution talents the generic model applies (2.31 line), and
    -- it gives weapon speed no value.
    local untrained = Upgrade.context(member, { combat = combat, talents = { values = {} } }, 4)
    assert(untrained.scale ~= "retribution")
    local same = Upgrade.compare(slow, equipment, untrained)
    assert(same == nil or same.delta == 0)
    equal(
        Upgrade.context(member, { combat = { preferred = "HEALER" }, talents = talents }, 4).scale,
        "HEALER"
    )
    equal(Upgrade.context(member, { combat = combat, talents = talents }, 4, nil, "caster").scale, "caster")
    local fallback = Upgrade.context(member, { combat = { primary = 4 } }, 4)
    -- Intellect as the client's primary stat does not make a caster of it.
    equal(fallback.scale, "physical")
    assert(fallback.inferred)
end)

test(
    "Paladin recommendations prefer plate from level 40 and keep lighter armor only when it scores higher",
    function()
        local world = World.new()
        local player = world:player("Paladin", 1)
        player.classID, player.level = 2, 39
        local core = world:connect(player)
        world:step(4)
        local strength = "ITEM_MOD_STRENGTH_SHORT"
        local worn = entry(10, 10, { [strength] = 3 }, { subclass = 3 })
        local leather = entry(11, 12, { ITEM_MOD_SPELL_POWER_SHORT = 50 }, { subclass = 2 })
        local mail = entry(12, 14, { [strength] = 8 }, { subclass = 3 })
        local plate = entry(13, 14, { [strength] = 12 }, { subclass = 4, required = 40 })
        local cloak = entry(14, 14, { [strength] = 6 }, { subclass = 1, slot = "INVTYPE_CLOAK" })
        itemAPI(core, { [10] = worn, [11] = leather, [12] = mail, [13] = plate, [14] = cloak })
        local profile = seed(core, 10)
        profile.combat.primary = 4
        -- Committed Retribution talents select the Paladin damage model.
        profile.talents.values = { { spellID = 20375, rank = 1 }, { spellID = 20111, rank = 3 } }
        local at = core.platform:serverTime()
        profile.equipment.BackSlot = { id = false, observedAt = at }
        local record = core.private:record()
        record.bags = {
            observedAt = at,
            containers = { { slots = { { id = 11 }, { id = 12 }, { id = 13 }, { id = 14 } } } },
        }
        local function recommended(scan)
            local result = {}
            for _, row in ipairs(scan.rows) do
                result[row.id] = true
            end
            return result
        end
        -- A piece still to get: what is in the bags already counts as owned.
        local function offered(id)
            local bags = record.bags
            record.bags = nil
            local result, reason = core.upgrades:compare(id, nil, nil, true)
            record.bags = bags
            return result, reason
        end
        local scan = addon.UpgradeSuggestions.inventory(core.upgrades, nil, core.platform:time())
        local before = recommended(scan)
        assert(before[11] and before[12] and before[14] and not before[13])
        local lighter = assert(offered(11))
        equal(lighter.lighterArmor, true)
        equal(lighter.outsideArmorPreference, false)
        equal(assert(offered(12)).lighterArmor, false)
        core.roster.members[core.character].level = 40
        local after =
            recommended(addon.UpgradeSuggestions.inventory(core.upgrades, scan, core.platform:time()))
        -- Mail is one kind lighter than plate, leather two.
        assert(not after[11] and after[12] and after[13] and after[14])
        local _, reason = offered(11)
        equal(reason, "upgradeArmorMismatch")
        -- Asked by hand, the comparison still answers.
        local asked = assert(core.upgrades:compare(11))
        equal(asked.outsideArmorPreference, true)
        equal(asked.armorConditional, nil)
        equal(assert(offered(12)).lighterArmor, true)
        equal(assert(offered(13)).lighterArmor, false)
        -- A lighter piece that does not outscore the equipped one is never suggested.
        local weak = entry(15, 14, { [strength] = 2 }, { subclass = 3 })
        itemAPI(core, { [10] = worn, [11] = leather, [12] = mail, [13] = plate, [14] = cloak, [15] = weak })
        record.bags.containers[1].slots[5] = { id = 15 }
        core.upgrades:bagChanged()
        local final =
            recommended(addon.UpgradeSuggestions.inventory(core.upgrades, nil, core.platform:time()))
        assert(final[13] and not final[15])
        -- Heavier armor than the preference stays a manual comparison only.
        local mage = Upgrade.context({ classID = 8, level = 40 }, { combat = { role = "DAMAGER" } }, 4)
        local robe = gear(30, "INVTYPE_CHEST", { intellect = 9 })
        robe.armor, robe.subclass = true, 2
        local allowed, light = Upgrade.recommendsArmor(robe, mage)
        equal(allowed, false)
        equal(light, false)
    end
)

test("a piece still to get is compared with the best owned one, the bags with the worn one", function()
    local world = World.new()
    local player = world:player("TwoSets", 1)
    player.classID, player.level = 1, 40
    local core = world:connect(player)
    world:step(4)
    local worn = entry(10, 10, { ITEM_MOD_STRENGTH_SHORT = 3 }, { subclass = 4 })
    local better = entry(11, 12, { ITEM_MOD_STRENGTH_SHORT = 12 }, { subclass = 4 })
    local between = entry(12, 12, { ITEM_MOD_STRENGTH_SHORT = 8 }, { subclass = 4 })
    local best = entry(13, 12, { ITEM_MOD_STRENGTH_SHORT = 20 }, { subclass = 4 })
    itemAPI(core, { [10] = worn, [11] = better, [12] = between, [13] = best })
    local profile, service = seed(core, 10), core.upgrades
    local at = core.platform:serverTime()
    local record = core.private:record()
    assert(service:compare(12, nil, nil, true).delta > 0)
    -- The bank was seen three days ago: what it holds is still owned.
    record.bank =
        { observedAt = at - 259200, containers = { { slots = { { id = 11, link = better.link } } } } }
    equal(assert(service:compare(12, nil, nil, true)).delta < 0, true)
    local gain = assert(service:compare(13, nil, nil, true))
    equal(Upgrade.isRecommendation(gain), true)
    equal(gain.equipped.ChestSlot.id, 11)
    equal(gain.dataConfidence, assert(service:compare(13)).dataConfidence)
    equal(
        addon.ComparisonPresentation.replaced(gain),
        addon.L.equipmentHeld.bank:format(addon.Widgets.display(better.name))
    )
    -- By hand the comparison stays with the worn piece.
    equal(assert(service:compare(12)).equipped.ChestSlot.id, 10)
    local scan = addon.UpgradeSuggestions.inventory(service, nil, core.platform:time())
    equal(#scan.rows, 1)
    equal(scan.rows[1].id, 11)
    equal(scan.rows[1].comparison.equipped.ChestSlot.id, 10)
    -- The profile the guild reads keeps the worn piece only.
    equal(profile.equipment.ChestSlot.id, 10)
    local revision = service.personalRevision or 0
    record.bank = nil
    -- One build of the character for each tick.
    for index = 1, 8 do
        service:tick(core.platform:time() + 10 + index / 10)
    end
    equal(service.personalRevision, revision + 1)
end)

test("the first slice of a scan counts the time of the loadouts", function()
    local world = World.new()
    local player = world:player("Slices", 1)
    player.classID, player.level = 1, 40
    local core = world:connect(player)
    world:step(4)
    itemAPI(core, {
        [10] = entry(10, 10, { ITEM_MOD_STRENGTH_SHORT = 3 }, { subclass = 4 }),
        [11] = entry(11, 12, { ITEM_MOD_STRENGTH_SHORT = 12 }, { subclass = 4 }),
    })
    seed(core, 10)
    core.private:record().bags =
        { observedAt = core.platform:serverTime(), containers = { { slots = { { id = 11 } } } } }
    local service, clock = core.upgrades, 0
    core.platform.api.debugprofilestop = function()
        return clock
    end
    local both = service.loadoutBoth
    service.loadoutBoth = function(...)
        clock = clock + 10
        return both(...)
    end
    local inventory = addon.UpgradeSuggestions.inventory
    local scan = inventory(service, nil, core.platform:time())
    equal(scan.itemObservation.phase, "loadout")
    equal(scan.itemObservation.read, 0)
    assert(scan.worker and not scan.rows)
    scan = inventory(service, scan, core.platform:time())
    equal(scan.worker, nil)
    equal(#scan.rows, 1)
    -- Loadouts read within the budget leave room for the rest.
    service.loadoutBoth = nil
    equal(#inventory(service, nil, core.platform:time()).rows, 1)
end)

test("a piece counts the same bare, enchanted or crafted, whatever way its link is written", function()
    -- The client leaves the zeros of a link empty; older versions wrote them.
    local function zeros(id, name, enchant, maker)
        return ("|Hitem:%d:%d:0:0:0:0:0:0:60:::::::::%s:|h[%s]|h"):format(
            id,
            enchant or 0,
            maker or "",
            name or "Fixture"
        )
    end
    local function case(link, enchant, maker)
        local world = World.new()
        local player = world:player("Links", 1)
        player.classID, player.level = 1, 40
        local core = world:connect(player)
        world:step(4)
        itemAPI(core, {
            [10] = entry(10, 10, { ITEM_MOD_STRENGTH_SHORT = 3 }, { subclass = 4 }),
            [11] = entry(11, 12, { ITEM_MOD_STRENGTH_SHORT = 9 }, { subclass = 4 }),
            [12] = entry(12, 12, { ITEM_MOD_STRENGTH_SHORT = 12 }, { subclass = 4 }),
        })
        -- The client counts the enchant among the stats of the item.
        local api = core.platform.api
        api.Enum.TooltipDataLineType.ItemEnchantmentPermanent = 15
        local stats, tooltip = api.C_Item.GetItemStats, api.C_TooltipInfo.GetHyperlink
        api.C_Item.GetItemStats = function(query)
            local read = stats(query)
            if read and query:find("item:%d+:1900:") then
                return { ITEM_MOD_STRENGTH_SHORT = read.ITEM_MOD_STRENGTH_SHORT + 4 }
            end
            return read
        end
        api.C_TooltipInfo.GetHyperlink = function(query)
            if query:find("item:%d+:1900:") then
                return { lines = { { type = 0 }, { type = 15, leftText = "+4 Forza" } } }
            end
            return tooltip(query)
        end
        local profile, service = seed(core, 10), core.upgrades
        profile.equipment.ChestSlot.link = link(10, nil, enchant, maker)
        core.private:record().bags = {
            observedAt = core.platform:serverTime(),
            containers = { { slots = { { id = 11, link = link(11, nil, enchant, maker) } } } },
        }
        local label = link(11, nil, enchant, maker)
        local result = assert(service:compare(label), label)
        equal(result.changes.strength.delta, 6)
        equal(result.item.permanentEnchant.value, enchant or 0)
        equal(result.item.enchantStats and result.item.enchantStats.strength, enchant and 4 or nil)
        equal(result.deltaPartial, false)
        assert(Upgrade.isRecommendation(result), label)
        -- It is advised from the bags, and it is what a new piece has to beat.
        local rows = addon.UpgradeSuggestions.inventory(service, nil, core.platform:time()).rows
        equal(#rows, 1)
        equal(rows[1].id, 11)
        local later = assert(service:compare(12, nil, nil, true))
        equal(later.equipped.ChestSlot.id, 11)
        equal(later.changes.strength.delta, 3)
        assert(Upgrade.isRecommendation(later), label)
        return result.delta
    end
    local expected = case(World.itemLink)
    for _, link in ipairs({ World.itemLink, zeros }) do
        for _, enchant in ipairs({ false, 1900 }) do
            for _, maker in ipairs({ false, World.maker }) do
                equal(case(link, enchant or nil, maker or nil), expected)
            end
        end
    end
    -- Two copies of a piece are the same item, whoever made them and wherever
    -- their links were written; an enchanted copy is not.
    local _, mine = addon.Order.item(World.itemLink(11, nil, nil, World.maker))
    local _, theirs =
        addon.Order.item((World.itemLink(11, nil, nil, "Player-1-000000FF"):gsub(":60::", ":12:71:")))
    local _, enchanted = addon.Order.item(World.itemLink(11, nil, 1900, World.maker))
    equal(mine, theirs)
    assert(mine ~= enchanted)
end)

test("personal upgrades reuse private observations and deduplicate equipment across sources", function()
    local world = World.new()
    local player = world:player("Wearer", 1)
    player.classID, player.level = 1, 40
    local core = world:connect(player)
    world:step(4)
    local worn = entry(10, 10, { ITEM_MOD_STRENGTH_SHORT = 3 }, { subclass = 4 })
    local held = entry(11, 12, { ITEM_MOD_STRENGTH_SHORT = 9 }, { subclass = 4 })
    local banked = entry(12, 14, { ITEM_MOD_STRENGTH_SHORT = 8 }, { subclass = 4 })
    local reward = entry(13, 14, { ITEM_MOD_STRENGTH_SHORT = 12 }, { subclass = 4 })
    itemAPI(core, { [10] = worn, [11] = held, [12] = banked, [13] = reward })
    seed(core, 10)
    local at = core.platform:serverTime()
    local record = core.private:record()
    record.bags = { observedAt = at, containers = { { slots = { { id = 11 } } } } }
    record.bank = {
        observedAt = at - 90,
        containers = { { slots = { { id = 12, link = banked.link }, { id = 11 } } } },
    }
    local scan = addon.UpgradeSuggestions.inventory(core.upgrades, nil, core.platform:time())
    equal(#scan.rows, 2)
    equal(assert(core.upgrades:compare(13)).item.name, reward.name)
    local quest = {
        id = 99,
        kind = "quest",
        name = "Missione di prova",
        reward = { id = 13, name = reward.name, delta = 9 },
    }
    local dungeon =
        { id = 98, kind = "dungeon", loot = { upgrades = { { id = 11, name = held.name, delta = 6 } } } }
    local owned, acquire = addon.UpgradeSuggestions.merge(
        scan.rows,
        { quests = { quest }, dungeons = { dungeon } },
        {}
    )
    equal(owned[1].kind, "bags")
    equal(owned[1].comparison.equipped[owned[1].comparison.slot].name, worn.name)
    equal(owned[2].kind, "bank")
    equal(owned[2].observedAt, at - 90)
    equal(#acquire, 1)
    equal(acquire[1].source, quest)
    equal(acquire[1].input, 13)
    core.upgrades:dirty()
    equal(addon.UpgradeSuggestions.inventory(core.upgrades, scan, core.platform:time()), scan)
    -- A quest of the data that is in the journal too is one way, not two.
    local result = assert(core.upgrades:compare(13))
    result.partial, result.dataConfidence = nil, "observed"
    local known = addon.WorldGear.source(core, 13, "q99")
    local route = { key = known.key, kind = "quest", data = known, state = "unknown" }
    quest.reward.comparisonResult = result
    scan.rows.pilot = { ChestSlot = { cache = { { comparison = result, sources = { route } } } } }
    local groups = select(
        3,
        addon.UpgradeSuggestions.merge(scan.rows, { quests = { quest }, dungeons = {} }, {}, {}, function()
            return true
        end)
    )
    local routes
    for _, group in ipairs(groups) do
        routes = group.comparison == result and group.routes or routes
    end
    equal(#routes, 1)
    equal(routes[1].evidence[1], route)
    equal(routes[1].action.source, quest)
    -- Its button opens the quest: only the reviewed ones can be refused.
    equal(addon.RewardEquipmentReader.rewardQuestAvailable(core, 99), true)
    equal(addon.RewardEquipmentReader.rewardQuestAvailable(core, 2904), false)
end)

test("gear offers disclose a selected copy and retire it after a complete bag read", function()
    local world = World.new()
    local owner, buyer = world:player("Owner", 1), world:player("Buyer", 2)
    owner.level, owner.classID, buyer.level, buyer.classID = 40, 1, 40, 1
    local from, to = world:connect(owner), world:connect(buyer)
    world:step(4)
    local exchange = from.gearOffers
    local held = entry(11, 12, { ITEM_MOD_STRENGTH_SHORT = 9 }, { subclass = 4 })
    local items = { [10] = entry(10, 10, { ITEM_MOD_STRENGTH_SHORT = 3 }, { subclass = 4 }), [11] = held }
    itemAPI(from, items)
    itemAPI(to, items)
    seed(to, 10)
    from.platform.api.C_Item.GetItemInfoInstant = function(query)
        local id = addon.Order.item(query)
        return id, nil, nil, items[id] and items[id].slot
    end
    local private = from.private:record()
    local function bags(complete, slots)
        private.bags = {
            complete = complete,
            observedAt = from.platform:serverTime(),
            containers = { { slots = slots } },
        }
        from.private.due.bags = nil
    end
    bags(true, { { id = 11, link = held.link, bound = true } })
    equal(exchange:change(held.link), "gearOfferMissing")
    bags(true, { { id = 11, link = held.link, bound = false } })
    equal(exchange:choices("fixture")[1].link, held.link)
    equal(exchange:change(held.link), "gearOfferPublished")
    equal(exchange:change(held.link), "gearOfferAlreadyListed")
    world:step(12)
    local at = to.platform:serverTime()
    local options = to.gearOffers:options(nil, at).rows
    equal(#options, 1)
    equal(options[1].listing.owner, owner.guid)
    assert(math.abs(options[1].comparison.delta - 6 * 1.1) < 1e-9)
    local original
    for _, packet in ipairs(world.traffic) do
        if packet.prefix == exchange.prefix and packet.message:match("^G|A|") then
            original = packet.wire or packet.message
            assert(not packet.message:find("Fixture", 1, true))
            break
        end
    end
    assert(original)
    bags(false, {})
    world:step(6)
    assert(to.gearOffers:find(owner.guid, 11, to.platform:serverTime()))
    bags(true, { { id = 11, link = held.link } })
    world:step(6)
    assert(to.gearOffers:find(owner.guid, 11, to.platform:serverTime()))
    bags(true, {})
    world:step(12)
    equal(to.gearOffers:find(owner.guid, 11, to.platform:serverTime()), nil)
    to:receive(exchange.prefix, original, "GUILD", owner.name)
    equal(to.gearOffers:find(owner.guid, 11, to.platform:serverTime()), nil)
end)

test("gear offers withdrawn leave their place to the others", function()
    local world = World.new()
    local owner = world:player("Owner", 1)
    local core = world:connect(owner)
    world:step(4)
    local service, at = core.gearOffers, core.platform:serverTime()
    local function store(id, state, revision)
        return service:store({
            owner = owner.guid,
            id = id,
            variant = "item:" .. id .. ":0",
            state = state,
            changed = at,
            revision = revision,
            expires = at + 3600,
        }, at)
    end
    -- Eight at a time, however many were withdrawn before.
    for round = 0, 2 do
        for id = round * 8 + 1, round * 8 + 8 do
            equal(store(id, "A", 1), true)
        end
        equal(store(99, "A", 1), false)
        for id = round * 8 + 1, round * 8 + 8 do
            equal(store(id, "X", 2), true)
        end
    end
    -- What is kept of one member has a bound too, until it expires.
    equal(store(99, "A", 1), false)
    at = at + 3600
    equal(store(99, "A", 1), true)
    equal(#service:list(at), 1)
end)

test("a Forever item read keeps uncertainty, restrictions and asynchronous loading", function()
    local world = World.new()
    local player = world:player("Observer", 1)
    player.classID, player.level = 1, 40
    local core = world:connect(player)
    world:step(4)
    local effects = { lines = {
        { type = 0, leftText = "30 Armatura" },
        { type = 45 },
    } }
    local items = {
        [10] = entry(10, 30, { ITEM_MOD_STRENGTH_SHORT = 11 }),
        [11] = entry(11, 32, { ITEM_MOD_STRENGTH_SHORT = 14 }, effects),
        [12] = entry(12, 32, { ITEM_MOD_STRENGTH_SHORT = 50 }, { blocked = true }),
        [21] = entry(21, 32, { ITEM_MOD_STRENGTH_SHORT = 2 }, {
            slot = "INVTYPE_WEAPON",
            class = 2,
            subclass = 7,
            lines = { { type = 0, leftText = "(9,5 danni al secondo)", rightText = "Velocità 2,4" } },
        }),
    }
    itemAPI(core, items)
    seed(core, 10)
    local result = assert(core.upgrades:compare("11"))
    equal(result.changes.strength.delta, 3)
    assert(result.partial)
    local _, restricted = core.upgrades:compare("12")
    equal(restricted, "upgradeIneligible")
    local weapon = assert(core.upgrades:resolve("21"))
    equal(weapon.stats.weaponDps, 9.5)
    equal(weapon.speed, 2.4)
    local _, loading = core.upgrades:compare("13")
    equal(loading, "upgradeLoading")
    equal(core.testRequestedItem, 13)
    items[13] = entry(13, 36, { ITEM_MOD_STRENGTH_SHORT = 17 })
    core.upgrades:itemChanged(13)
    assert(core.upgrades:compare("13"))
end)

test("craftable comparisons use provable recipe requirements and rank actual crafted recipients", function()
    local world = World.new()
    local maker = world:player("Tailor", 1)
    local buyer = world:player("Receiver", 6)
    local other = world:player("Later", 6)
    maker.classID, buyer.classID, other.classID = 1, 1, 1
    maker.level, buyer.level, other.level = 35, 35, 35
    local ca, cb, cc = world:connect(maker), world:connect(buyer), world:connect(other)
    world:step(5)
    local now = ca.platform:serverTime()
    -- Cloaks: remote material-armor use is never native evidence, so crafted
    -- armor pieces are not offered to other members (2.31 line).
    local function cloak(id, level, stats)
        return entry(id, level, stats, { subclass = 1, slot = "INVTYPE_CLOAK" })
    end
    local items = {
        [10] = cloak(10, 12, { ITEM_MOD_STRENGTH_SHORT = 2 }),
        [11] = cloak(11, 30, { ITEM_MOD_STRENGTH_SHORT = 5 }),
        [20] = cloak(20, 31, { ITEM_MOD_STRENGTH_SHORT = 20 }),
        [21] = cloak(21, 32, { ITEM_MOD_STRENGTH_SHORT = 30 }),
    }
    -- What comes out of a craft carries the maker in its link.
    items[20].link = World.itemLink(20, nil, nil, World.maker)
    itemAPI(ca, items)
    itemAPI(cb, items)
    seed(ca, 11, {
        [1] = {
            name = "Tested schematic",
            observedAt = now,
            output = { item = 20, minimum = 1, maximum = 1, requirementsKnown = true },
        },
        [2] = {
            name = "Unknown requirements",
            observedAt = now,
            output = { item = 21, minimum = 1, maximum = 1 },
        },
    }, "BackSlot")
    seed(cb, 10, nil, "BackSlot")
    seed(cc, 11, nil, "BackSlot")
    equal(ca.crafting:setRegistration(197, true), "craftSaved")
    cb.profiles:requestMemberProfile(ca.character)
    world:step(20)
    local remote = assert(cb.profiles:memberProfile(ca.character), "artisan profile has not arrived")
    assert(cb.crafting:isArtisan(ca.character), "registration has not arrived")
    assert(remote.recipes[197].values[1].output.requirementsKnown, "recipe completeness has not arrived")
    assert(cb.upgrades:compare("20"), "known output cannot be compared")
    local offers = cb.upgrades:offers()
    equal(#offers, 1)
    equal(offers[1].item, 20)
    assert(cb.upgrades:canOrder(offers[1]))
    local notices = addon.UpgradeRecipeNotice
    notices.learned(ca.profiles, 1)
    local authorProfile = ca.profiles:localProfile(ca.character)
    local observed = ca.platform:serverTime()
    authorProfile.recipes[197].values[1].observedAt = observed
    notices.observeRecipes(ca.profiles, authorProfile, observed)
    world:step(10)
    local notified = 0
    for _, row in ipairs(addon.Notifications.list(cb.settings, cb.character, cb.platform:serverTime())) do
        if row.key == "noticeRecipeUpgrade" then
            notified = notified + 1
        end
    end
    equal(notified, 1)
    notices.receive(cb.upgrades, notices.packet(197, 1, 20, observed), ca.character)
    equal(#cb.upgrades.recipeUpgradeQueue, 0)
    ca.profiles:requestMemberProfile(cb.character)
    world:step(12)
    ca.profiles:requestMemberProfile(cc.character)
    world:step(12)
    local trades = ca.platform.api.C_TradeSkillUI
    trades.IsTradeSkillLinked = function()
        return false
    end
    trades.IsTradeSkillGuild = function()
        return false
    end
    trades.IsTradeSkillGuildMember = function()
        return false
    end
    trades.IsNPCCrafting = function()
        return false
    end
    trades.GetBaseProfessionInfo = function()
        return { professionID = 197 }
    end
    ca.profiles:setRecipePane(true)
    local event = { itemID = 20, hyperlink = items[20].link, itemGUID = "Item-1-0001", isEnchant = false }
    ca.upgrades:recordCraft(event)
    ca.upgrades:recordCraft(event)
    equal(#ca.upgrades.crafted, 1)
    local recipients = ca.upgrades:recipients(items[20].link)
    local late = cloak(23, 31, { ITEM_MOD_STRENGTH_SHORT = 21 })
    late.link = World.itemLink(23, nil, nil, World.maker)
    ca.profiles:localProfile(ca.character).recipes[197].values[3] = {
        name = "Late output",
        observedAt = now,
        output = { item = 23, minimum = 1, maximum = 1 },
    }
    ca.upgrades:recordCraft({
        itemID = 23,
        hyperlink = late.link,
        itemGUID = "Item-1-0002",
        isEnchant = false,
    })
    assert(ca.upgrades.waitingCrafts["Item-1-0002"])
    ca.profiles:setRecipePane(false)
    items[23] = late
    ca.upgrades:itemChanged(23)
    equal(#ca.upgrades.crafted, 2)
    equal(ca.upgrades.crafted[2].link, late.link)
    equal(ca.upgrades.waitingCrafts["Item-1-0002"], nil)
    assert(ca.crafting:save({
        id = "1234567890abcdef",
        owner = cb.character,
        assignee = ca.character,
        item = 23,
        status = "assigned",
        sent = 0,
        received = 0,
        created = now,
        expires = now + 86400,
    }))
    ca.profiles:setRecipePane(true)
    ca.upgrades:recordCraft({
        itemID = 23,
        hyperlink = late.link,
        itemGUID = "Item-1-0003",
        isEnchant = false,
    })
    equal(ca.upgrades.craftGUIDs["Item-1-0003"], nil)
    equal(#recipients, 2)
    equal(recipients[1].guid, cb.character)
    equal(recipients[1].comparison.gearLevel, 12)
    equal(recipients[2].guid, cc.character)
    world:step(5)
    local background, pending = ca.upgrades:recipientStatus(items[20].link)
    equal(pending, false)
    equal(background[1].guid, cb.character)
    for _, packet in ipairs(world.traffic) do
        assert(not packet.message:find("Item%-1%-0001"))
    end
end)

test("compact recipe records keep unknown requirements unknown", function()
    local row = "g|197|1800000000|Tailoring~r|12||Fixture coat|123|1|1||"
    local old = assert(addon.ProfileCodec.decode(row .. "|0", 1800000000))
    equal(old.recipes[197].values[12].output.requirementsKnown, nil)
    local current = assert(addon.ProfileCodec.decode(row .. "|1", 1800000000))
    equal(current.recipes[197].values[12].output.requirementsKnown, true)
    equal(addon.ProfileCodec.decode(row .. "|2", 1800000000), nil)
end)

test("bag comparisons use equipped capacity, matching families and a dedicated reagent slot", function()
    local world = World.new()
    local player = world:player("Carrier", 1)
    player.classID, player.level = 1, 40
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
    }
    itemAPI(core, items)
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
    local generic = assert(core.upgrades:compare("210"))
    equal(generic.metric, "capacity")
    equal(generic.delta, 8)
    equal(generic.bag.id, 200)
    equal(generic.bag.used, 9)
    local herb = assert(core.upgrades:compare("211"))
    equal(herb.bag.id, 202)
    equal(herb.delta, 12)
    local reagent = assert(core.upgrades:compare("212"))
    equal(reagent.bag.id, 203)
    equal(reagent.item.bagKind, "reagent")
    equal(core.upgrades:compare("214").delta, -4)
    local _, family = core.upgrades:compare("213")
    equal(family, "upgradeBagFamily")
    currentSizes[1] = nil
    local partial = assert(core.upgrades:compare("210"))
    equal(partial.bag.id, 201)
    equal(partial.partial, true)
    equal(addon.BagUpgrade.capacity("18 Slots Herb Bag", "%d Slots %s"), 18)
    equal(addon.BagUpgrade.capacity("Required level 18", "%d Slots %s"), nil)
end)

test(
    "permanent modifications, active temporary enchants and set observations preserve native scoring",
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
        equal(result.item.upgradeRank.maximum, 4)
        equal(result.sets[1].before, 2)
        equal(result.sets[1].after, 1)
        equal(result.sets[1].complete, false)
        equal(result.sets[2].after, 1)
        assert(result.partial)

        api.Enum.WeaponSlot = { MainHand = 0, OffHand = 1 }
        api.C_Item.GetWeaponEnchantInfo = function(slot)
            return { { hasEnchant = slot == 0 } }
        end
        -- Only the exact equipped variant is sampled; both hands hold it here.
        local held = World.itemLink(50)
        api.C_PaperDollInfo = {
            GetInventorySlotInfo = function(slot)
                return slot == "MainHandSlot" and 16 or 17
            end,
        }
        api.GetInventoryItemID = function()
            return 50
        end
        api.GetInventoryItemLink = function()
            return held
        end
        local _, identity = addon.Order.item(held)
        local weapon = { id = 50, identity = identity }
        equal(addon.UpgradeReader.temporary(core.platform, "MainHandSlot", weapon), "active")
        equal(addon.UpgradeReader.temporary(core.platform, "SecondaryHandSlot", weapon), "inactive")
        equal(addon.UpgradeReader.temporary(core.platform, "MainHandSlot", nil), "unknown")
        local unknown = assert(core.upgrades:compare(World.itemLink(22, nil, 72)))
        equal(unknown.item.enchantStats, nil)
        assert(math.abs(unknown.delta - 1.1) < 1e-9)
        equal(unknown.item.partial, false)
    end
)

test("Forever spell stats stay separate so healers do not count spell damage as healing", function()
    local world = World.new()
    local player = world:player("Healer", 1)
    player.classID, player.level = 5, 60
    local core = world:connect(player)
    world:step(4)
    local items = {
        [10] = entry(10, 50, { ITEM_MOD_INTELLECT_SHORT = 1 }, { slot = "INVTYPE_CLOAK" }),
        -- Hide of the Wild pattern: +42 healing and +14 damage on one item.
        [11] = entry(11, 57, {
            ITEM_MOD_SPELL_HEALING_DONE_SHORT = 42,
            ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 14,
        }, { slot = "INVTYPE_CLOAK" }),
        [12] = entry(12, 57, { ITEM_MOD_SPELL_POWER_SHORT = 20 }, { slot = "INVTYPE_CLOAK" }),
        [13] = entry(13, 57, {
            ITEM_MOD_BLOCK_RATING_SHORT = 10,
            ITEM_MOD_BLOCK_VALUE_SHORT = 20,
            ITEM_MOD_RANGED_ATTACK_POWER_SHORT = 12,
        }, { slot = "INVTYPE_CLOAK" }),
    }
    itemAPI(core, items)
    local healing = assert(core.upgrades:resolve("11"))
    equal(healing.stats.healing, 42)
    equal(healing.stats.spellDamage, 14)
    equal(healing.stats.spellPower, nil)
    local shield = assert(core.upgrades:resolve("13"))
    equal(shield.stats.blockRating, 10)
    equal(shield.stats.blockValue, 20)
    equal(shield.stats.rangedAttackPower, 12)

    local equipped = { BackSlot = gear(1, "INVTYPE_CLOAK", {}) }
    local healer = Upgrade.context({ classID = 5, level = 60 }, { combat = { preferred = "HEALER" } }, 4)
    local caster = Upgrade.context({ classID = 5, level = 60 }, { combat = { role = "DAMAGER" } }, 4)
    local function delta(item, context)
        local copy = {}
        for key, value in pairs(item) do
            copy[key] = value
        end
        copy.eligible, copy.unique = true, false
        return assert(Upgrade.compare(copy, equipped, context)).delta
    end
    equal(delta(healing, healer), 42)
    equal(delta(healing, caster), 14)
    local power = assert(core.upgrades:resolve("12"))
    equal(delta(power, healer), 20)
    equal(delta(power, caster), 20)

    local tank = Upgrade.context({ classID = 1, level = 60 }, { combat = { preferred = "TANK" } }, 1)
    assert(tank.weights.blockValue > 0)
    equal(tank.weights.blockRating, 0)
    equal(tank.weights.block, nil)
end)

test("fist weapons require the Fist Weapons skill and unknown skill rows are ignored", function()
    local world = World.new()
    local player = world:player("Brawler", 1)
    player.classID, player.level = 7, 30
    local core = world:connect(player)
    world:step(4)
    local items = {
        [40] = entry(40, 20, { ITEM_MOD_STRENGTH_SHORT = 4, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10 }, {
            slot = "INVTYPE_WEAPON",
            class = 2,
            subclass = 13,
        }),
    }
    itemAPI(core, items)
    core.platform.api.Enum.ItemWeaponSubclass = { Sword1H = 7, Unarmed = 13 }
    local fist = assert(core.upgrades:resolve("40"))
    equal(fist.skill, 473)
    local reader = addon.UpgradeReader
    local unarmedOnly = { level = 30, skills = { [162] = { rank = 150 } }, armor = {} }
    local trained = { level = 30, skills = { [473] = { rank = 1 } }, armor = {} }
    -- Without the skill row the use stays unknown, not refused.
    equal(reader.member(core.platform, fist, {}, unarmedOnly), nil)
    unarmedOnly.skills[473] = { rank = 0 }
    equal(reader.member(core.platform, fist, {}, unarmedOnly), false)
    equal(reader.member(core.platform, fist, {}, trained), true)
    assert(addon.Profile.weaponSkills[473])

    local profile = {
        combat = {
            observedAt = 1800000000,
            skills = { [473] = { rank = 5, maximum = 150, name = "Fist", observedAt = 1800000000 } },
        },
    }
    local body = addon.ProfileCodec.encode(profile)
    local decoded = assert(addon.ProfileCodec.decode(body, 1800000000))
    equal(decoded.combat.skills[473].rank, 5)
    local future = assert(addon.ProfileCodec.decode(body .. "~W|99999|1|5|1800000000|Future", 1800000000))
    equal(future.combat.skills[99999], nil)
    equal(future.combat.skills[473].rank, 5)
end)

test("weapon slots follow class roles: off-hand talents, ranged weapons, wands and relics", function()
    local function context(classID, role, primary, mode, talents)
        return Upgrade.context(
            { classID = classID, level = 60 },
            { combat = { role = role }, talents = { values = talents or {} } },
            primary,
            true,
            mode
        )
    end
    local function ranged(dps, invType)
        local item = gear(70 + dps, invType or "INVTYPE_RANGED", { weaponDps = dps })
        item.weapon = true
        return item
    end
    local melee = { MainHandSlot = gear(60, "INVTYPE_WEAPON", { weaponDps = 20 }), SecondaryHandSlot = false }
    local function rangedGain(ctx, item)
        local equipment = { RangedSlot = ranged(10, item.invType) }
        for key, value in pairs(melee) do
            equipment[key] = value
        end
        return assert(Upgrade.compare(item, equipment, ctx)).delta
    end
    local warrior, hunter = context(1, "DAMAGER", 1), context(3, "DAMAGER", 2)
    local mage = context(8, "DAMAGER", 4)
    -- Ten ranged DPS: worth little to a Warrior, a core stat for a Hunter, and wand DPS for a caster.
    local warriorBow, hunterBow = rangedGain(warrior, ranged(20)), rangedGain(hunter, ranged(20))
    equal(warriorBow, 7)
    equal(hunterBow, 32)
    equal(rangedGain(mage, ranged(20, "INVTYPE_RANGEDRIGHT")), 20)
    equal(rangedGain(context(5, "DAMAGER", 4), ranged(20, "INVTYPE_RANGEDRIGHT")), 30)
    -- A Hunter's melee weapon is a minor stat compared with a Warrior's.
    local sword = gear(61, "INVTYPE_WEAPON", { weaponDps = 30 })
    warrior.dualWield, hunter.dualWield = false, false
    local hunterMelee = assert(Upgrade.compare(sword, melee, hunter)).delta
    local warriorMelee = assert(Upgrade.compare(sword, melee, warrior)).delta
    equal(warriorMelee, 70)
    assert(hunterMelee > 0 and hunterMelee < warriorMelee / 20)

    -- Off-hand: the measured value, reached with the matching Forever talent.
    local dual = { MainHandSlot = gear(62, "INVTYPE_WEAPON", { weaponDps = 20 }), SecondaryHandSlot = false }
    local offhand = gear(63, "INVTYPE_WEAPON", { weaponDps = 10 })
    offhand.unique = false
    local rogue = context(4, "DAMAGER", 2)
    local plain = assert(Upgrade.compare(offhand, dual, rogue))
    equal(plain.slot, "SecondaryHandSlot")
    equal(plain.delta, 7.35)
    local specialized = context(4, "DAMAGER", 2, nil, { { spellID = 13715, rank = 2 } })
    equal(assert(Upgrade.compare(offhand, dual, specialized)).delta, 14.7)
    local fury = context(1, "DAMAGER", 1, nil, { { spellID = 23584, rank = 5 } })
    assert(math.abs(assert(Upgrade.compare(offhand, dual, fury)).delta - 13.3) < 1e-9)

    -- Relics use the ranged slot and compare only through readable stats.
    equal(Upgrade.slotOptions("INVTYPE_RELIC")[1], "RangedSlot")
    local paladin = context(2, "DAMAGER", 1)
    local libram = gear(80, "INVTYPE_RELIC", { strength = 4 })
    local relicResult = assert(Upgrade.compare(libram, { RangedSlot = false }, paladin))
    equal(relicResult.slot, "RangedSlot")
    assert(relicResult.delta > 0)
    equal(Upgrade.compare(gear(81, "INVTYPE_RELIC", {}), { RangedSlot = false }, paladin), nil)
end)

test("class weights and talent multipliers follow the documented Forever sources", function()
    local function weights(classID, role, primary, mode, talents)
        return assert(
            Upgrade.context(
                { classID = classID, level = 60 },
                { combat = { role = role }, talents = { values = talents or {} } },
                primary,
                false,
                mode
            )
        ).weights
    end
    local warrior = weights(1, "DAMAGER", 1)
    equal(warrior.strength, 1.1)
    equal(warrior.agility, 0.87)
    equal(warrior.attackPower, 0.5)
    -- Weapon DPS is worth 14 attack power, as one DPS equals 14 attack power.
    equal(warrior.weaponDps, 14 * warrior.attackPower)
    local enhancement = weights(7, "DAMAGER", 2)
    equal(enhancement.strength, 1.1)
    assert(enhancement.agility < enhancement.strength)
    equal(weights(7, "DAMAGER", 4, "physical").strength, 1.1)
    local rogue = weights(4, "DAMAGER", 2)
    assert(rogue.agility > rogue.strength and rogue.strength > 0)
    local balance = weights(11, "DAMAGER", 4)
    equal(balance.crit, 0.57)
    equal(balance.spellDamage, 1)
    equal(balance.healing, nil)
    assert(weights(8, "DAMAGER", 4).hit > 1 and weights(8, "DAMAGER", 4).crit > balance.crit)

    local protection = Upgrade.context(
        { classID = 2, level = 60 },
        { combat = { preferred = "TANK" }, talents = { values = { { spellID = 20143, rank = 5 } } } },
        1
    )
    local chest = gear(90, "INVTYPE_CHEST", { armor = 100 })
    local result = assert(Upgrade.compare(chest, { ChestSlot = false }, protection))
    assert(math.abs(result.delta - 100 * 0.085 * 1.1) < 1e-9)
    -- Deflection and the retired Improved Devotion Aura ID no longer scale item stats.
    local warriorTank = Upgrade.context(
        { classID = 1, level = 60 },
        { combat = { preferred = "TANK" }, talents = { values = { { spellID = 16462, rank = 5 } } } },
        1
    )
    equal(#warriorTank.talents, 0)
    local parry = gear(91, "INVTYPE_CHEST", { parry = 10 })
    assert(math.abs(assert(Upgrade.compare(parry, { ChestSlot = false }, warriorTank)).delta - 1.3) < 1e-9)
    equal(Upgrade.version, 20)
end)

test("weight versions, coalesced item arrivals, bounded requests and a two-generation cache", function()
    local world = World.new()
    local player = world:player("Scanner", 1)
    player.classID, player.level = 1, 40
    local core = world:connect(player)
    world:step(4)
    local items = { [10] = entry(10, 10, { ITEM_MOD_STRENGTH_SHORT = 3 }, { subclass = 4 }) }
    itemAPI(core, items)
    seed(core, 10)
    local service = core.upgrades
    local requested = {}
    core.platform.api.C_Item.RequestLoadItemDataByID = function(id)
        requested[#requested + 1] = id
    end

    local revision = service.revision
    assert(service:loadout(core.roster.members[core.character]))
    equal(service.revision, revision)
    local original = Upgrade.version
    Upgrade.version = original + 1
    assert(service:loadout(core.roster.members[core.character]))
    assert(service.revision > revision)
    equal(service.weightsVersion, Upgrade.version)
    Upgrade.version = original
    service:checkVersion()

    for id = 500, 530 do
        service:resolve(tostring(id), true)
    end
    equal(#requested, 8)
    service.budget = 2
    for id = 600, 610 do
        service:resolve(tostring(id), true)
    end
    service.budget = nil
    equal(#requested, 10)

    revision = service.revision
    for id = 500, 507 do
        items[id] = entry(id, 10, { ITEM_MOD_STRENGTH_SHORT = 1 }, { subclass = 4 })
        service:itemChanged(id)
    end
    equal(service.revision, revision)
    local now = core.platform:time()
    service:flushArrivals(now)
    equal(service.revision, revision + 1)
    service:itemChanged(600)
    service:itemChanged(601)
    service:flushArrivals(now)
    equal(service.revision, revision + 1)
    service:flushArrivals(now + 1)
    equal(service.revision, revision + 2)

    -- The text of an item may arrive in two times: whatever a comparison reads
    -- from it retires the earlier read, the speed of a weapon too.
    items[700] = entry(700, 10, { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 9 }, {
        slot = "INVTYPE_WEAPON",
        class = 2,
        subclass = 7,
        lines = { { type = 0, leftText = "Fixture 700" } },
    })
    equal(assert(service:resolve("700")).speed, nil)
    service:itemChanged(700)
    equal(service.rereadAt and service.rereadAt[700], nil)
    items[700].lines = { { type = 0, leftText = "Fixture 700", rightText = "Velocità 2,4" } }
    service:itemChanged(700)
    assert(service.rereadAt[700])
    equal(assert(service:resolve("700")).speed, 2.4)
    service:flushArrivals(now + 2)

    service:invalidateEligibility()
    local first = assert(service:resolve("500"))
    for id = 1000, 1000 + 1023 do
        items[id] = entry(id, 10, { ITEM_MOD_STRENGTH_SHORT = 1 }, { subclass = 4 })
        if id == 1100 then
            equal(service:resolve("500"), first)
        end
        assert(service:resolve(tostring(id)))
    end
    -- The recently used entry survives a generation turnover; an unused one does not.
    equal(service.items["500"], nil)
    equal(service.olderItems["500"], first)
    equal(service:resolve("500"), first)
    equal(service.items["500"], first)
end)

test("hit and expertise lose value past the Forever boss caps for the player's own comparisons", function()
    local function close(actual, expected)
        assert(math.abs(actual - expected) < 1e-9, ("expected %s, got %s"):format(expected, actual))
    end
    local function context(classID, role, primary, dual)
        return assert(
            Upgrade.context(
                { classID = classID, level = 60 },
                { combat = { role = role }, talents = { values = {} } },
                primary,
                dual
            )
        )
    end
    local factors = { hit = 0.1, expertise = 0.1 }
    local ring = gear(70, "INVTYPE_FINGER", { hit = 10 })
    local empty = { Finger0Slot = false, Finger1Slot = false }
    equal(Upgrade.hitCaps.melee, 8)
    equal(Upgrade.hitCaps.spell, 17)

    -- Remote members keep the uncapped weight and the comparison is partial.
    local remote = assert(Upgrade.compare(ring, empty, context(1, "DAMAGER", 1)))
    close(remote.delta, 25.5)
    equal(remote.capUnknown, true)
    equal(remote.partial, true)

    -- 7.5% now: half of the 1% stays below the 8% melee cap.
    local own = Upgrade.applyCombatState(context(1, "DAMAGER", 1), { hit = { melee = 7.5 } }, factors)
    local capped = assert(Upgrade.compare(ring, empty, own))
    close(capped.delta, 12.75)
    close(capped.changes.hit.points, 12.75)
    equal(capped.capUnknown, false)
    equal(capped.partial, false)
    close(capped.caps.hit.after, 8.5)
    -- A dual wielder still removes some white misses past the cap.
    local dual = Upgrade.applyCombatState(context(1, "DAMAGER", 1, true), { hit = { melee = 7.5 } }, factors)
    close(assert(Upgrade.compare(ring, empty, dual)).delta, 25.5 * 0.55)

    -- Replacing a hit ring at the cap: the equipped hit is removed first.
    local capRing = gear(71, "INVTYPE_FINGER", { hit = 10 })
    local bigger = gear(72, "INVTYPE_FINGER", { hit = 20, stamina = 4 })
    local worn = { Finger0Slot = capRing, Finger1Slot = gear(73, "INVTYPE_FINGER", { stamina = 50 }) }
    local atCap = Upgrade.applyCombatState(context(1, "DAMAGER", 1), { hit = { melee = 8 } }, factors)
    local swap = assert(Upgrade.compare(bigger, worn, atCap))
    equal(swap.slot, "Finger0Slot")
    close(swap.changes.hit.points, 0)
    close(swap.delta, 4 * 0.125)
    close(swap.caps.hit.after, 9)

    -- Casters use the 17% spell cap; hunters their ranged hit.
    local mage =
        Upgrade.applyCombatState(context(8, "DAMAGER", 4), { hit = { spell = 16, melee = 0 } }, factors)
    close(assert(Upgrade.compare(gear(74, "INVTYPE_FINGER", { hit = 20 }), empty, mage)).delta, 14.6)
    local hunter =
        Upgrade.applyCombatState(context(3, "DAMAGER", 2), { hit = { ranged = 8, melee = 0 } }, factors)
    -- A ranged-capped Hunter gains nothing from hit alone (melee hit is 0 here).
    equal(Upgrade.compare(ring, empty, hunter), nil)

    -- Expertise: full to 6.5%; tanks keep 40% of it up to 14% (parry).
    local blade = gear(75, "INVTYPE_FINGER", { expertise = 20 })
    local tank =
        Upgrade.applyCombatState(context(1, "TANK", 1), { hit = { melee = 0 }, expertise = 6 }, factors)
    close(assert(Upgrade.compare(blade, empty, tank)).delta, 2.63 / 0.1 * (0.5 + 1.5 * 0.4))
    local fury =
        Upgrade.applyCombatState(context(1, "DAMAGER", 1), { hit = { melee = 0 }, expertise = 6 }, factors)
    close(assert(Upgrade.compare(blade, empty, fury)).delta, 1 / 0.1 * 0.5)
    -- An unreadable conversion leaves the stat uncapped.
    local unknown = Upgrade.applyCombatState(context(1, "DAMAGER", 1), { hit = { melee = 9 } }, {})
    equal(assert(Upgrade.compare(ring, empty, unknown)).capUnknown, true)
end)

test("the hit of one kind of attack stops at the same cap as the hit of every attack", function()
    local empty = { Trinket0Slot = false, Trinket1Slot = false }
    for _, case in ipairs({
        { stat = "spellHit", classID = 8, primary = 4, kind = "spell" },
        { stat = "rangedHit", classID = 3, primary = 2, kind = "ranged" },
        { stat = "feralHit", classID = 11, primary = 2, kind = "melee" },
        { stat = "offhandHit", classID = 1, primary = 1, kind = "melee" },
    }) do
        local function gain(stat, current)
            local context = Upgrade.context(
                { classID = case.classID, level = 60 },
                { combat = { role = "DAMAGER", primary = case.primary }, talents = { values = {} } },
                case.primary
            )
            Upgrade.applyCombatState(context, { hit = { [case.kind] = current } }, { hit = 0.1 })
            local trinket = gear(76, "INVTYPE_TRINKET", { [stat] = 10, stamina = 1 })
            return assert(Upgrade.compare(trinket, empty, context)).delta
        end
        local cap = Upgrade.hitCaps[case.kind]
        local whole, past = gain("hit", 0), gain("hit", cap)
        assert(whole > past, case.stat)
        for current, expected in pairs({ [0] = whole, [cap - 0.5] = (whole + past) / 2, [cap] = past }) do
            local value = gain(case.stat, current)
            assert(math.abs(value - expected) < 1e-9, ("%s at %s: %s"):format(case.stat, current, value))
        end
    end
end)

test("the player's hit chance sums rating bonus and modifier like the Forever character pane", function()
    local api = {
        CR_HIT_MELEE = 6,
        CR_HIT_RANGED = 7,
        CR_HIT_SPELL = 8,
        GetCombatRatingBonus = function(rating)
            return ({ [6] = 4, [7] = 4, [8] = 4 })[rating]
        end,
        GetHitModifier = function()
            return 3
        end,
        GetRangedHitModifier = function()
            return 0
        end,
        GetExpertise = function()
            return 2.5, 2.5, 0
        end,
    }
    local platform = {
        api = api,
        plain = function(_, value)
            return value
        end,
        read = function(_, method, ...)
            if type(method) == "function" then
                return (method(...))
            end
        end,
    }
    local state = addon.UpgradeReader.combatState(platform)
    equal(state.hit.melee, 7)
    equal(state.hit.ranged, 4)
    equal(state.hit.spell, nil)
    equal(state.expertise, 2.5)
end)

test("tank weights follow the Forever Protection and Bear sources", function()
    local function weights(classID, talents)
        return assert(
            Upgrade.context(
                { classID = classID, level = 60 },
                { combat = { preferred = "TANK" }, talents = { values = talents or {} } },
                1
            )
        ).weights
    end
    -- Protection Warrior: WoWSims Forever, balanced sets, Stamina 1.15 scaled
    -- to 1.4: hit 0.68, expertise 2.16 and weapon DPS 1.39.
    local warrior = weights(1)
    assert(math.abs(warrior.hit - 0.68 * 1.4 / 1.15) < 0.01)
    assert(math.abs(warrior.expertise - 2.16 * 1.4 / 1.15) < 0.01)
    assert(math.abs(warrior.weaponDps - 1.39 * 1.4 / 1.15) < 0.01)
    assert(warrior.stamina > warrior.strength and warrior.strength > warrior.agility)
    -- Protection Paladin threat comes from spell power; no Warrior value leaks.
    local paladin = weights(2)
    equal(paladin.spellPower, 0.7)
    equal(paladin.strength, 0.3)
    equal(paladin.hit, 0.46)
    equal(paladin.weaponDps, 1.4)
    -- Bear: one simulated weapon DPS is worth 14 attack power in Bear Form.
    -- The Bear model needs committed Feral talents (2.31 line).
    local bear = weights(11, {
        { spellID = 16934, rank = 5 },
        { spellID = 16940, rank = 2 },
        { spellID = 16929, rank = 3 },
        { spellID = 16942, rank = 3 },
        { spellID = 16947, rank = 5 },
    })
    assert(math.abs(bear.weaponDps / bear.attackPower - 14) < 0.2)
    assert(bear.expertise > bear.hit and bear.hit > bear.crit)
end)

-- In-game report (3.0.1, level 48 Feral): Serpent Gloves (5970: cloth, 25
-- armor, +6 Agility, +7 spell power) were listed against the worn Glyphed
-- Mitts (6419: leather, 66 armor, +8 Strength, +7 Agility). World of Tools'
-- Gear+ rates them -4.0% Bear and -6.6% Cat. Item stats: Forever database
-- (outof.games and metaforge.app item pages for 5970 and 6419).
test("Serpent Gloves are a downgrade from Glyphed Mitts for a level-48 Feral Druid", function()
    local world = World.new()
    local player = world:player("Feral", 1)
    player.classID, player.level = 11, 48
    local core = world:connect(player)
    world:step(4)
    local mitts, serpent = 6419, 5970
    local equipLine = "Equip: Increases damage and healing done by magical spells and effects by up to 7."
    local items = {
        [mitts] = entry(mitts, 38, {
            RESISTANCE0_NAME = 66,
            ITEM_MOD_STRENGTH_SHORT = 8,
            ITEM_MOD_AGILITY_SHORT = 7,
        }, { slot = "INVTYPE_HAND", subclass = 2, required = 33 }),
        [serpent] = entry(serpent, 23, {
            RESISTANCE0_NAME = 25,
            ITEM_MOD_AGILITY_SHORT = 6,
            ITEM_MOD_SPELL_POWER_SHORT = 7,
        }, {
            slot = "INVTYPE_HAND",
            subclass = 1,
            required = 18,
            lines = { { type = 0, leftText = "Serpent Gloves" }, { type = 45, leftText = equipLine } },
        }),
    }
    -- A representative level-45 leather kit around the gloves (fixture items,
    -- not the reporter's gear): the percentage is of the whole worn score.
    local kit = {
        HeadSlot = { "INVTYPE_HEAD", 100, 9, 9, 8 },
        ShoulderSlot = { "INVTYPE_SHOULDER", 90, 7, 7, 6 },
        BackSlot = { "INVTYPE_CLOAK", 35, 0, 6, 6 },
        ChestSlot = { "INVTYPE_CHEST", 130, 10, 10, 9 },
        WristSlot = { "INVTYPE_WRIST", 50, 5, 5, 4 },
        WaistSlot = { "INVTYPE_WAIST", 65, 7, 6, 6 },
        LegsSlot = { "INVTYPE_LEGS", 115, 10, 10, 9 },
        FeetSlot = { "INVTYPE_FEET", 85, 7, 7, 7 },
        MainHandSlot = { "INVTYPE_2HWEAPON", 0, 10, 0, 10, 40 },
    }
    local profile = seed(core, mitts, nil, "HandsSlot")
    local id = 900600
    for slot, row in pairs(kit) do
        id = id + 1
        items[id] = entry(id, 45, {
            RESISTANCE0_NAME = row[2] > 0 and row[2] or nil,
            ITEM_MOD_STRENGTH_SHORT = row[3] > 0 and row[3] or nil,
            ITEM_MOD_AGILITY_SHORT = row[4] > 0 and row[4] or nil,
            ITEM_MOD_STAMINA_SHORT = row[5],
            ITEM_MOD_DAMAGE_PER_SECOND_SHORT = row[6],
        }, { slot = row[1], subclass = 2, class = row[6] and 2 or 4 })
        profile.equipment[slot] = profile.equipment[slot]
            or {
                id = id,
                link = items[id].link,
                observedAt = profile.equipment.HandsSlot.observedAt,
                linkObservedAt = profile.equipment.HandsSlot.observedAt,
            }
    end
    profile.equipment.SecondaryHandSlot = { id = false, observedAt = profile.equipment.HandsSlot.observedAt }
    itemAPI(core, items)
    profile.combat = { role = "DAMAGER", primary = 2, observedAt = profile.combat.observedAt, skills = {} }
    profile.talents.values = {
        { spellID = 16934, rank = 5 },
        { spellID = 16942, rank = 3 },
        { spellID = 16947, rank = 5 },
        { spellID = 16972, rank = 3 },
        { spellID = 16998, rank = 2 },
    }
    commit(core, profile)
    core.upgrades:dirty(true)
    local cat = assert(core.upgrades:compare(serpent))
    equal(cat.scale, "feralCat")
    equal(cat.slot, "HandsSlot")
    -- Spell power is worthless to a Cat; the lost Strength, Agility and armor
    -- outweigh nothing gained.
    equal(cat.changes.spellPower.points, 0)
    assert(cat.delta < 0 and cat.gainPercent < 0, "Cat delta " .. cat.delta)
    -- The green "Equip:" line is the spell power stat, not an unknown effect,
    -- and an item outside any set is a verified absence: the comparison is
    -- complete, a confirmed (negative) result rather than an estimate.
    equal(cat.effectPartial, false)
    equal(cat.item.setState, "known")
    equal(cat.dataConfidence, "observed")
    equal(cat.deltaPartial, false)
    assert(not Upgrade.isRecommendation(cat))
    local bear = assert(core.upgrades:compare(serpent, nil, "TANK"))
    equal(bear.scale, "feralBear")
    assert(bear.delta < 0 and bear.gainPercent < 0, "Bear delta " .. bear.delta)
    -- Gear+ shows -4.0% Bear and -6.6% Cat for the reporter's own kit; on this
    -- representative kit both stay small whole-character losses of the same sign.
    assert(bear.gainPercent > -10 and bear.gainPercent < -1, "Bear % " .. bear.gainPercent)
    assert(cat.gainPercent > -10 and cat.gainPercent < -1, "Cat % " .. cat.gainPercent)
    equal(addon.ComparisonPresentation.percent(cat):sub(1, 1), "-")
end)

test("the total of the worn gear follows the rating conversions", function()
    local context = assert(
        Upgrade.context(
            { classID = 8, level = 48 },
            { combat = { role = "DAMAGER", primary = 4 }, talents = { values = {} } },
            4
        )
    )
    local worn = { HeadSlot = gear(1, "INVTYPE_HEAD", { spellPower = 10, crit = 14 }) }
    local first = Upgrade.equippedScore(worn, context)
    equal(Upgrade.equippedScore(worn, context), first)
    context.ratingFactors = { crit = 0.5 }
    local fresh = { HeadSlot = worn.HeadSlot }
    equal(Upgrade.equippedScore(worn, context), Upgrade.equippedScore(fresh, context))
    assert(Upgrade.equippedScore(worn, context) ~= first)
end)

test("role sanity: casters, healers, tanks and hunters prefer their own stats", function()
    local function context(classID, role, primary)
        return assert(
            Upgrade.context(
                { classID = classID, level = 48 },
                { combat = { role = role, primary = primary }, talents = { values = {} } },
                primary
            )
        )
    end
    local function percent(classID, role, primary, worn, offered)
        local equipped = {
            HeadSlot = gear(1, "INVTYPE_HEAD", worn),
            ChestSlot = gear(2, "INVTYPE_CHEST", { stamina = 10, armor = 100 }),
        }
        local result = assert(
            Upgrade.compare(gear(3, "INVTYPE_HEAD", offered), equipped, context(classID, role, primary))
        )
        assert(result.gainPercent and result.equippedScore > 0)
        return result.gainPercent, result
    end
    -- Mage: spell damage beats the same amount of Strength, and the reverse.
    assert(percent(8, "DAMAGER", 4, { strength = 10 }, { spellPower = 10 }) > 0)
    assert(percent(8, "DAMAGER", 4, { spellPower = 10 }, { strength = 10 }) < 0)
    -- Priest healer: healing power beats spell damage, which heals nothing.
    local heal, result = percent(5, "HEALER", 4, { spellDamage = 10 }, { healing = 10 })
    assert(heal > 0 and result.scale == "HEALER")
    -- Protection Warrior: Stamina and defense beat the same points of Strength.
    assert(percent(1, "TANK", 1, { strength = 10 }, { stamina = 8, defense = 4 }) > 0)
    -- Hunter: Agility beats Strength; Intellect alone is a loss against it.
    assert(percent(3, "DAMAGER", 2, { strength = 10 }, { agility = 10 }) > 0)
    assert(percent(3, "DAMAGER", 2, { agility = 10 }, { intellect = 10 }) < 0)
    -- Rogue: a cloth spell item is a downgrade from Agility leather.
    assert(percent(4, "DAMAGER", 2, { agility = 8, armor = 60 }, { spellPower = 12, armor = 25 }) < 0)
end)

test("the Per me list is saved and shown at the next login until its inputs change", function()
    local guid = "Player-1-00000001"
    local link = "|cff1eff00|Hitem:6419::::::::48:::::|h[Glyphed Mitts]|h|r"
    local profile = {
        equipment = { HandsSlot = { id = 6419, link = link } },
        combat = { role = "DAMAGER", primary = 2 },
        talents = { values = { { spellID = 16934, rank = 5 } } },
    }
    local record = {}
    local core = {
        character = guid,
        roster = { members = { [guid] = { classID = 11, level = 48 } } },
        profiles = {
            localProfile = function()
                return profile
            end,
        },
        private = {
            record = function()
                return record
            end,
        },
        upgrades = {
            currentPersonalResult = function()
                return true
            end,
        },
        platform = {
            serverTime = function()
                return 1800000000
            end,
        },
    }
    local view = setmetatable({ core = core, pageSize = 10, inventory = {}, pending = 0 }, {
        __index = addon.UpgradeView,
    })
    local member = core.roster.members[guid]
    local context = Upgrade.context(member, { combat = profile.combat, talents = { values = {} } }, 2)
    local worn = gear(6419, "INVTYPE_HAND", { strength = 8, agility = 7, armor = 66 })
    worn.name = "Glyphed Mitts"
    local offered = gear(900700, "INVTYPE_HAND", { strength = 12, agility = 10, armor = 70 })
    offered.name, offered.link = "Fixture Gloves", "|Hitem:900700::::::::48:::::|h[Fixture Gloves]|h"
    local result = assert(Upgrade.compare(offered, { HandsSlot = worn, ChestSlot = false }, context))
    local listed = { input = offered.link, comparisonResult = result, pilotSources = {} }
    view:saveSnapshot({ { { section = "Mani" }, listed } })
    local saved = assert(record.upgradeSnapshot)
    equal(#saved.rows, 1)
    equal(saved.rows[1].id, 900700)
    local pages = assert(view:savedSnapshot())
    equal(pages[1][1].section, "Mani")
    local cached = assert(pages[1][2].cached)
    equal(cached.name, "Fixture Gloves")
    equal(cached.link, offered.link)
    equal(cached.gain, addon.ComparisonPresentation.percent(result))
    assert(cached.replaces:find("Glyphed Mitts", 1, true))
    -- A new worn item, level or talent retires the saved list.
    profile.talents.values[1].rank = 4
    equal(view:savedSnapshot(), nil)
    profile.talents.values[1].rank = 5
    assert(view:savedSnapshot())
    member.level = 49
    equal(view:savedSnapshot(), nil)
end)

test("Diagnostica reports the client's defense, parry and block conversions without scoring them", function()
    local api = { CR_DEFENSE_SKILL = 2, CR_PARRY = 4 }
    api.UnitLevel = function()
        return 50
    end
    api.GetCombatRatingBonusForCombatRatingValue = function(rating, value)
        return value / (rating == 2 and 1.5 or 10.5)
    end
    api.GetCombatRating = function(rating)
        return rating == 2 and 12 or 0
    end
    api.GetCombatRatingBonus = function(rating)
        return rating == 2 and 8 or 0
    end
    api.UnitDefense = function()
        return 250, 8
    end
    api.GetDodgeChance = function()
        return 21.25
    end
    local line = addon.UpgradeReader.defenseReadout(addon.Platform.new(api))
    equal(
        line,
        "defense ratings | level=50 | defense=id2 per100=66.667 rating=12 bonus=8 | parry=id4 per100=9.524 rating=0 bonus=0 | block=NA | skill=250+8 | chance dodge=21.25 parry=NA block=NA"
    )
    -- A client without any of these answers still gives a readable line.
    equal(
        addon.UpgradeReader.defenseReadout(addon.Platform.new({})),
        "defense ratings | level=NA | defense=NA | parry=NA | block=NA | skill=NA+NA | chance dodge=NA parry=NA block=NA"
    )
end)

test("Diagnostica shows the defense conversions and current values in two short rows", function()
    local api = { CR_DEFENSE_SKILL = 2, CR_PARRY = 4 }
    api.UnitLevel = function()
        return 50
    end
    api.GetCombatRatingBonusForCombatRatingValue = function(rating, value)
        return value / (rating == 2 and 1.5 or 10.5)
    end
    api.GetCombatRating = function(rating)
        return rating == 2 and 12 or 0
    end
    api.UnitDefense = function()
        return 250, 8
    end
    api.GetDodgeChance = function()
        return 21.25
    end
    local rows = addon.UpgradeReader.defenseRows(addon.Platform.new(api), addon.L)
    equal(rows[1], "Per 100 rating: Defense 66.667 (12) · Parry 9.524 (0) · Block NA")
    equal(rows[2], "Defense 250+8 · Dodge 21.25 · Parry NA · Block NA · liv. 50")
end)

test("Per me column sorting reorders rows inside each group and repeats carried headings", function()
    local View = addon.UpgradeView
    local view = setmetatable(
        { pageSize = 4, sort = { field = "best", descending = false } },
        { __index = View }
    )
    view.sortKeys = function(_, listed)
        return { best = listed.name, slot = "", replaces = "", gain = listed.gain }
    end
    local first, second = { section = "Prima" }, { section = "Seconda" }
    local function row(name, gain)
        return { name = name, gain = gain }
    end
    local pages = {
        { first, row("c", 9), row("a", 8), row("d", 7) },
        { first, row("b", 6), second, row("z", 5) },
        { second, row("y", 4) },
    }
    local function names(result)
        local out = {}
        for _, page in ipairs(result) do
            local line = {}
            for _, listed in ipairs(page) do
                line[#line + 1] = listed.section or listed.name
            end
            out[#out + 1] = table.concat(line, ",")
        end
        return table.concat(out, "|")
    end
    equal(names(view:sortedPages(pages, true)), "Prima,a,b,c|Prima,d,Seconda,y|Seconda,z")
    view.sort = { field = "gain", descending = false }
    equal(names(view:sortedPages(pages, true)), "Seconda,y,z|Prima,b,d,a|Prima,c")
    -- The best gain first, whatever order the rows came in: inside each group
    -- and among the groups.
    view.sort = { field = "gain", descending = true }
    pages[1][2].gain, pages[3][2].gain = 1, 30
    view.sortProjection = nil
    equal(names(view:sortedPages(pages, true)), "Seconda,y,z|Prima,a,d,b|Prima,c")
    -- The headings of the sources keep the order of their best gain, also
    -- when folded; the gain column turns it around.
    local near, far = { section = "Near", group = { best = 9 } }, { section = "Far", group = { best = 2 } }
    local sources = { { near, row("a", 9), far } }
    equal(names(view:sortedPages(sources, true)), "Near,a,Far")
    view.sort = { field = "gain", descending = false }
    equal(names(view:sortedPages(sources, true)), "Far,Near,a")
    view.sort = { field = "best", descending = true }
    equal(names(view:sortedPages(sources, true)), "Near,a,Far")
end)
