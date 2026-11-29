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
    equal(Upgrade.compare(offer, { Finger0Slot = strong }, context), nil)
    local trinket = gear(20, "INVTYPE_TRINKET", { stamina = 9 })
    equal(
        Upgrade.compare(trinket, { Trinket0Slot = false, Trinket1Slot = false }, context).slot,
        "Trinket0Slot"
    )

    local main = gear(50, "INVTYPE_WEAPON", { weaponDps = 10 })
    local off = gear(51, "INVTYPE_WEAPON", { weaponDps = 8 })
    local two = gear(52, "INVTYPE_2HWEAPON", { weaponDps = 12 })
    local result = assert(Upgrade.compare(two, { MainHandSlot = main, SecondaryHandSlot = off }, context))
    equal(#result.replace, 2)
    assert(result.delta < 0)
    equal(Upgrade.compare(two, { MainHandSlot = main }, context), nil)
    local offOnly = gear(34, "INVTYPE_WEAPONOFFHAND", { agility = 100 })
    offOnly.weapon = true
    equal(Upgrade.compare(offOnly, { MainHandSlot = two, SecondaryHandSlot = false }, context), nil)
    context.dualWield = false
    equal(Upgrade.compare(offOnly, { MainHandSlot = main, SecondaryHandSlot = false }, context), nil)
end)

local function itemAPI(core, items)
    local api = core.platform.api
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
    options.name, options.link, options.level =
        "Fixture " .. id, ("|Hitem:%d:0|h[Fixture]|h"):format(id), level
    options.stats, options.slot = stat, options.slot or "INVTYPE_CHEST"
    return options
end

local function seed(core, equipment, recipe)
    local guid, at = core.character, core.platform:serverTime()
    local profile = addon.Store.profile(core.db, core.identity.key, guid, true)
    profile.combat = { role = "DAMAGER", observedAt = at, skills = {} }
    profile.talents = { group = 1, values = {}, observedAt = at }
    profile.equipment = {
        ChestSlot = {
            id = equipment,
            link = ("|Hitem:%d:0|h[Fixture]|h"):format(equipment),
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

test("Forever item metadata preserves uncertainty, restrictions and asynchronous loading", function()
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
    local items = {
        [10] = entry(10, 12, { ITEM_MOD_STRENGTH_SHORT = 2 }),
        [11] = entry(11, 30, { ITEM_MOD_STRENGTH_SHORT = 5 }),
        [20] = entry(20, 31, { ITEM_MOD_STRENGTH_SHORT = 20 }),
        [21] = entry(21, 32, { ITEM_MOD_STRENGTH_SHORT = 30 }),
    }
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
    })
    seed(cb, 10)
    seed(cc, 11)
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
    equal(#recipients, 2)
    equal(recipients[1].guid, cb.character)
    equal(recipients[1].comparison.gearLevel, 12)
    equal(recipients[2].guid, cc.character)
    for _, packet in ipairs(world.traffic) do
        assert(not packet.message:find("Item%-1%-0001"))
    end
end)

test("legacy recipe records remain readable while unknown requirements stay unknown", function()
    local row = "R|197|12|1800000000|Tailoring|Fixture coat|123|1|1||"
    local old = assert(addon.ProfileCodec.decode(row, 1800000000))
    equal(old.recipes[197].values[12].output.requirementsKnown, nil)
    local current = assert(addon.ProfileCodec.decode(row .. "|1", 1800000000))
    equal(current.recipes[197].values[12].output.requirementsKnown, true)
    equal(addon.ProfileCodec.decode(row .. "|2", 1800000000), nil)
end)
