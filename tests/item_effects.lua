-- The value of enchants and of the "Use:", "Equip:" and "Chance on hit:"
-- lines (ItemEffects), alone and through a real item read, and the words the
-- comparison may no longer show. The lines are synthetic, in the wording of
-- the Forever client.
local addon, World, equal, test = ...
local Effects, Upgrade = addon.ItemEffects, addon.Upgrade

local function check(line, facts, state, expected)
    local read, values = Effects.read(line, facts)
    assert(read == state, ("%s: %s instead of %s"):format(line, read, state))
    for stat, value in pairs(expected or {}) do
        assert(
            math.abs((values[stat] or 0) - value) < 0.006,
            ("%s: %s=%s"):format(line, stat, tostring(values[stat]))
        )
    end
    for stat in pairs(values) do
        assert(expected and expected[stat], line .. ": unexpected " .. stat)
    end
end

test("item effects: permanent bonuses count in full and percents as ratings", function()
    local equip = { trigger = "onEquip" }
    check("Equip: +30 Attack Power.", equip, "counted", { attackPower = 30 })
    check("Equip: Improves your chance to get a critical strike by 1%.", equip, "counted", { crit = 14 })
    check("Equip: Increases your chance to dodge an attack by 1%.", equip, "counted", { dodge = 12 })
    check("Equip: Restores 5 mana per 5 sec.", equip, "counted", { mana = 5 })
    check(
        "Equip: Improves your chance to hit with ranged weapons by 1.0%.",
        equip,
        "counted",
        { rangedHit = 10 }
    )
    check(
        "Equip: Increases healing done by up to 22 and damage done by up to 7 for all magical spells and effects.",
        equip,
        "counted",
        { healing = 22, spellDamage = 7 }
    )
    -- Only the part that always works counts.
    check(
        "Equip: Improves your chance to get a critical strike by 1.0%. This effect is doubled in Snowy areas.",
        equip,
        "counted",
        { crit = 14 }
    )
    check("Equip: +12 Attack Power, doubled against Undead targets.", equip, "counted", { attackPower = 12 })
end)

test("item effects: Use bonuses are averaged over their cooldown", function()
    local use = { trigger = "onUse" }
    check("Use: Increases your Agility by 40 for 30 sec. (2 Min Cooldown)", use, "counted", { agility = 10 })
    check(
        "Use: Increases your Agility by 40 for 30 sec. (1 Min 30 Sec Cooldown)",
        use,
        "counted",
        { agility = 13.33 }
    )
    check(
        "Use: Increases damage and healing done by magical spells and effects by up to 40 for 15 sec.",
        { trigger = "onUse", cooldown = 60 },
        "counted",
        { spellPower = 10 }
    )
    check("Use: Restores 300 mana. (5 Min Cooldown)", use, "counted", { mana = 5 })
    -- Without a cooldown there is no average, and no number is made up.
    check("Use: Increases your Agility by 40 for 30 sec.", use, "unknown")
    check("Use: Instantly restores 750 life. (5 Min Cooldown)", use, "unknown")
end)

test("item effects: a weapon proc is damage per second at one proc per minute", function()
    local proc = { trigger = "onProc", weapon = true, speed = 2.5, dps = 40 }
    check("Chance on hit: Blasts a target for 120 Frost damage.", proc, "counted", { weaponDps = 2 })
    check(
        "Chance on hit: Poisons target for 10 Nature damage every 3 sec for 18 sec.",
        proc,
        "counted",
        { weaponDps = 1 }
    )
    check(
        "Chance on hit: Hurls a fiery ball that causes 100 Fire damage and an additional 20 damage over 6 sec.",
        proc,
        "counted",
        { weaponDps = 2 }
    )
    check("Chance on hit: Increases Strength by 200 for 12 sec.", proc, "counted", { strength = 40 })
    check("Chance on hit: Stuns target for 3 sec.", proc, "neutral")
    check(
        "Chance on hit: Shields the wielder from physical damage, absorbing 105 damage. Lasts 20 sec.",
        proc,
        "unknown"
    )
    check(
        "Melee attacks with this weapon deal 25 Frost damage.",
        { trigger = "onEquip", weapon = true, speed = 2.5 },
        "counted",
        { weaponDps = 10 }
    )
end)

test("item effects: what the score does not weigh is neutral, what it cannot read stays open", function()
    local equip = { trigger = "onEquip" }
    check("Equip: Increases your effective stealth level by 1.", equip, "neutral")
    check("Equip: +78 Attack Power against Undead.", equip, "neutral")
    check(
        "Equip: When struck in combat has a 1% chance of inflicting 100 Shadow damage to the attacker.",
        equip,
        "unknown"
    )
    check("Equip: Chance on harmful spell cast to blast a target for 77 Fire damage.", equip, "unknown")
    check("Effetto osservato", equip, "unknown")
    check("", equip, "unknown")
    equal(Effects.read(nil, equip), "unknown")
    -- Percentages and huge numbers in odd lines never raise.
    for _, line in ipairs({
        "%d+",
        "100%",
        "Equip: by %",
        "+ Agility",
        ("9"):rep(300) .. " Agility",
    }) do
        equal(Effects.read(line, equip), "unknown")
    end
end)

test("item effects: enchant lines in either order, and enchants with only a name", function()
    local function enchant(id, line, facts, state, expected)
        local read, values = Effects.enchant(id, line and { line } or {}, facts or {})
        equal(read, state)
        for stat, value in pairs(expected or {}) do
            assert(math.abs((values[stat] or 0) - value) < 0.006, (line or id) .. " " .. stat)
        end
    end
    enchant(1, "Enchanted: +15 Agility", nil, "counted", { agility = 15 })
    enchant(1, "Agility +15", nil, "counted", { agility = 15 })
    enchant(1, "All Stats +4", nil, "counted", { strength = 4, spirit = 4 })
    enchant(1, "Attack Power +28/Dodge +1%", nil, "counted", { attackPower = 28, dodge = 12 })
    enchant(1, "+5 Weapon Damage", { weapon = true, speed = 2.5 }, "counted", { weaponDps = 2 })
    enchant(1, "+5 Weapon Damage", { weapon = true }, "unknown")
    enchant(1900, "Crusader", nil, "counted", { strength = 25 })
    enchant(803, "Fiery Weapon", nil, "counted", { weaponDps = 4 })
    enchant(910, "Increased Stealth", nil, "neutral")
    enchant(7941, "Grand Arcanist", nil, "unknown")
    enchant(1, nil, nil, "unknown")
end)

local function read(options)
    local world = World.new()
    local player = world:player("Effects", 1)
    player.classID, player.level = 1, 60
    local core = world:connect(player)
    world:step(4)
    local api = core.platform.api
    local bare, worn = "item:22:0:0", "item:22:" .. (options.enchant or 0) .. ":0"
    api.Enum.ItemClass = { Armor = 4, Weapon = 2 }
    api.Enum.ItemArmorSubclass = { Generic = 0, Cloth = 1, Leather = 2, Mail = 3, Plate = 4 }
    api.Enum.ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3 }
    api.Enum.TooltipDataLineType = {
        None = 0,
        ItemEnchantmentPermanent = 15,
        ItemSpellTriggerOnUse = 44,
        ItemSpellTriggerOnEquip = 45,
        ItemSpellTriggerOnProc = 46,
        UsageRequirement = 43,
        ErrorLine = 41,
    }
    api.Enum.TooltipDataUsageRequirementType = { Level = 5 }
    api.GetSpellBaseCooldown = function(spell)
        equal(spell, 777)
        return 120000, 0
    end
    api.C_Item = {
        GetItemInfo = function(query)
            local link = query == 22 and bare or query
            if link == bare and options.bareMissing then
                return nil
            end
            return "Fixture", link, 3, 60, 1, nil, nil, 1, "INVTYPE_CHEST", nil, nil, 4, 4, 2
        end,
        GetItemStats = function(query)
            return query == worn and options.stats or options.bareStats or options.stats
        end,
        GetItemUniquenessByID = function()
            return false
        end,
        GetItemSpell = function()
            if options.spell then
                return "Fixture spell", 777
            end
        end,
    }
    api.C_TooltipInfo = {
        GetHyperlink = function()
            return { lines = options.lines or { { type = 0, leftText = "Fixture" } } }
        end,
    }
    return assert(addon.UpgradeReader.item(core.platform, worn))
end

test("an item read adds the value of its enchant and effects to its stats", function()
    local stats = { ITEM_MOD_STRENGTH_SHORT = 5 }
    local added = read({
        enchant = 71,
        stats = stats,
        lines = { { type = 15, leftText = "Strength +7" } },
    })
    equal(added.stats.strength, 12)
    equal(added.enchantStats.strength, 7)
    equal(added.partial, false)
    -- The client already counts it: never twice, in any of the two forms.
    local native = read({
        enchant = 71,
        stats = { ITEM_MOD_STRENGTH_SHORT = 12 },
        bareStats = stats,
        lines = { { type = 15, leftText = "Strength +7" } },
    })
    equal(native.stats.strength, 12)
    equal(native.partial, false)
    local other = read({
        enchant = 71,
        stats = { ITEM_MOD_STRENGTH_SHORT = 5, ITEM_MOD_AGILITY_SHORT = 7 },
        bareStats = stats,
        lines = { { type = 15, leftText = "Agility +7" } },
    })
    equal(other.stats.agility, 7)
    equal(other.partial, false)
    -- Nothing to compare with, or an unreadable line: no number is made up.
    local missing = read({
        enchant = 71,
        stats = stats,
        bareMissing = true,
        lines = { { type = 15, leftText = "Strength +7" } },
    })
    equal(missing.stats.strength, 5)
    equal(missing.partial, true)
    local unread = read({ enchant = 71, stats = stats, lines = { { type = 15, leftText = "Rinforzo" } } })
    equal(unread.stats.strength, 5)
    equal(unread.partial, true)

    local use = read({
        stats = stats,
        spell = true,
        lines = { { type = 44, leftText = "Use: Increases Strength by 40 for 30 sec." } },
    })
    equal(use.stats.strength, 15)
    equal(use.effects[1].state, "counted")
    equal(use.partial, false)
    local rated = read({
        stats = { ITEM_MOD_CRIT_RATING_SHORT = 14 },
        lines = { { type = 45, leftText = "Equip: Improves your chance to get a critical strike by 1%." } },
    })
    equal(rated.stats.crit, 14)
    equal(rated.partial, false)
end)

test("bonuses of one attack kind count only for a model that attacks that way", function()
    local member = { classID = 3, level = 60 }
    local plain, scoped = { attackSpeed = 10 }, { rangedCrit = 14 }
    local function gain(classID, key, stats)
        member.classID = classID
        local context = assert(Upgrade.manualContext(member, key))
        Upgrade.applyRatingFactors(context)
        local item = {
            id = 1,
            link = "item:1:0",
            identity = "item:1:0",
            invType = "INVTYPE_CHEST",
            minLevel = 1,
            itemLevel = 60,
            eligible = true,
            stats = stats,
            effects = {},
            unique = false,
        }
        local result = Upgrade.compare(item, { ChestSlot = false }, context)
        return result and result.delta or 0
    end
    assert(gain(1, "generic:physical", plain) > 0)
    equal(gain(8, "generic:caster", plain), 0)
    assert(gain(3, "generic:physical", scoped) > 0)
    equal(gain(1, "generic:physical", scoped), 0)
end)

test("equipment never shows incomplete data or partial estimates", function()
    -- Words of missing data and of partial estimates, in what the equipment
    -- pages and the loot lists say. Say how to get the data, or say nothing.
    local banned = {
        "incomplet",
        "parzial",
        "stima",
        "incert",
        "non noto",
        "non nota",
        "non sappiamo",
        "non conosciamo",
        "mancano dati",
        "dati mancanti",
    }
    local function clean(key, value)
        if type(value) == "table" then
            for child, text in pairs(value) do
                clean(key .. "." .. tostring(child), text)
            end
        elseif type(value) == "string" then
            for _, word in ipairs(banned) do
                assert(not value:lower():find(word, 1, true), key .. ": " .. value)
            end
        end
    end
    local seen = 0
    for key, value in pairs(addon.L) do
        for _, prefix in ipairs({
            "upgrade",
            "comparison",
            "activity",
            "picker",
            "fishing",
            "access",
            "recipeCandidate",
            "gear",
        }) do
            if type(key) == "string" and key:find("^" .. prefix) then
                clean(key, value)
                seen = seen + 1
            end
        end
    end
    assert(seen > 200, seen)
end)
