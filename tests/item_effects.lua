-- The value of the "Use:", "Equip:" and "Chance on hit:" lines
-- (ItemEffects), alone and through a real item read, and the words the
-- comparison may no longer show. The lines are synthetic, in the wording of
-- the Forever client.
local addon, World, equal, test = ...
local Effects, Upgrade = addon.ItemEffects, addon.Upgrade

local function check(line, facts, state, expected)
    -- The value of the rule alone: the limit by item level has its own test.
    facts.itemLevel = facts.itemLevel or 1000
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
    -- Without a cooldown in the text: the client's, the item's own, then five minutes.
    check("Use: Increases your Agility by 40 for 30 sec.", use, "counted", { agility = 4 })
    local id, seconds = next(addon.ItemEffectRates.cooldowns)
    check(
        "Use: Increases your Agility by 40 for 30 sec.",
        { trigger = "onUse", id = id },
        "counted",
        { agility = math.floor(4000 * math.min(1, 30 / seconds) + 0.5) / 100 }
    )
end)

test("item effects: a weapon proc is damage per second at the rate of the weapon", function()
    local proc = { trigger = "onProc", weapon = true, speed = 2.5, dps = 40 }
    check("Chance on hit: Blasts a target for 120 Frost damage.", proc, "counted", { weaponDps = 4 })
    -- Measured on Forever: Dragon's Call goes off 4.5 times a minute and then waits 45 seconds.
    proc.id = 10847
    check("Chance on hit: Blasts a target for 120 Frost damage.", proc, "counted", { weaponDps = 2.06 })
    proc.id = nil
    check(
        "Chance on hit: Poisons target for 10 Nature damage every 3 sec for 18 sec.",
        proc,
        "counted",
        { weaponDps = 2 }
    )
    check(
        "Chance on hit: Hurls a fiery ball that causes 100 Fire damage and an additional 20 damage over 6 sec.",
        proc,
        "counted",
        { weaponDps = 4 }
    )
    check("Chance on hit: Increases Strength by 200 for 12 sec.", proc, "counted", { strength = 80 })
    check("Chance on hit: Stuns target for 3 sec.", proc, "neutral")
    check(
        "Chance on hit: Shields the wielder from physical damage, absorbing 105 damage. Lasts 20 sec.",
        proc,
        "counted",
        { survival = 5.6 }
    )
    check(
        "Melee attacks with this weapon deal 25 Frost damage.",
        { trigger = "onEquip", weapon = true, speed = 2.5 },
        "counted",
        { weaponDps = 10 }
    )
end)

test("item effects: a range is worth its middle, and the lines read on 2027-01-01 are known", function()
    local equip, use = { trigger = "onEquip" }, { trigger = "onUse", cooldown = 300 }
    local _, range = Effects.read("Use: Restores 375 to 625 mana.", use)
    local _, middle = Effects.read("Use: Restores 500 mana.", use)
    assert(next(range))
    for stat, value in pairs(middle) do
        equal(range[stat], value)
    end
    -- At the end of a sentence it leaves the next one alone.
    local _, ended =
        Effects.read("Use: Heals you for 120 to 180. Increases your armor by 320 for 20 sec.", use)
    assert(ended.armor)
    for _, line in ipairs({
        "Equip: Has a 15% chance when landing a harmful spell or attack to Smite the target for 101 to 123 Holy damage. Damage is tripled against Undead.",
        "Equip: Your healing spells have a chance to bestow a wisp onto your target which heals them for 720 health over 18 sec. If brought below 20% health, it flourishes to instantly heal for its remaining potential.",
        "Equip: Reduces the target enemy's attack power by 60 for 30 sec.",
        "Equip: Deals 20 to 30 Physical damage every time you block.",
    }) do
        equal(Effects.read(line, equip), "counted")
    end
    equal(
        Effects.read(
            "Equip: Harmful spell casts against Demons have a chance to deal 368 to 416 Shadowflame damage.",
            equip
        ),
        "neutral"
    )
    equal(Effects.read("Equip: Something nobody wrote yet for 3 to 5 damage.", equip), "unknown")
end)

test("item effects: a chance on hit that is not of a weapon goes off like an effect of any item", function()
    local proc = { trigger = "onProc", weapon = false }
    local equip = { trigger = "onEquip", itemLevel = 1000 }
    check(
        "Chance on hit: Quickens the mind, increasing the Mage's casting speed by 33% for 6 sec.",
        proc,
        "counted",
        { spellDamage = 28.88 }
    )
    for _, line in ipairs({
        "Blasts up to 3 targets for 120 Nature damage.",
        "Increases Frost and Shadow spell damage done by up to 40 for 10 sec.",
        "Chance on harmful spell cast to summon an Imp for 30 sec.",
        "Has a chance when struck in combat to increase your chance to block by 25% for 10 sec.",
    }) do
        local _, expected = Effects.read("Equip: " .. line, equip)
        check("Chance on hit: " .. line, proc, "counted", expected)
    end
end)

test("item effects: what the score does not weigh is neutral, what it cannot read stays open", function()
    local equip = { trigger = "onEquip" }
    check("Equip: Increases your effective stealth level by 1.", equip, "neutral")
    check("Equip: +78 Attack Power against Undead.", equip, "neutral")
    check("Equip: Dying inflicts 420 Holy damage to all enemies within 15 yds.", equip, "neutral")
    check(
        "Equip: Healing spells have a chance to call forth an Onyxia Whelpling to protect you.",
        equip,
        "unknown"
    )
    check("Equip: Reduces the Mana cost of Entangling Roots by 5%.", equip, "neutral")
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

test("item effects: creatures, healing, weaknesses and class spells get an estimate", function()
    local equip, use = { trigger = "onEquip" }, { trigger = "onUse" }
    local proc = { trigger = "onProc", weapon = true, speed = 2, dps = 45 }
    for _, row in ipairs({
        {
            "Use: Summons a Skeleton that will protect you for 1 min. (15 Min Cooldown)",
            { trigger = "onUse", level = 60 },
            { strike = 36.4 },
        },
        {
            "Chance on hit: Calls forth an Emerald Dragon Whelp to protect you in battle for a short period of time.",
            { trigger = "onProc", weapon = true, id = 10847, level = 52 },
            { weaponDps = 11.4 },
        },
        { "Use: Instantly restores 750 life. (5 Min Cooldown)", use, { survival = 4 } },
        {
            "Use: Channels 60 health into mana every 1 sec for 10 sec. (5 Min Cooldown)",
            use,
            { mana = 10, survival = -3.2 },
        },
        {
            "Chance on hit: Reduces target enemy's attack power by 84 for 30 sec.",
            proc,
            { survival = 9.6 },
        },
        {
            "Chance on hit: Punctures target's armor lowering it by 100. Can be applied up to 3 times.",
            proc,
            { weaponDps = 1 },
        },
        {
            "Chance on hit: Leave lacerations on the target, increasing physical damage taken by 1 for 1 min. Stacks up to 5 times.",
            proc,
            { weaponDps = 1 },
        },
        { "Equip: Reduces the Mana cost of Riptide by 5%.", equip, { healerMana = 7.19 } },
        {
            "Equip: Increases damage dealt by your pet by 3%.",
            equip,
            { petAttack = 29.4, petSpell = 7.35 },
        },
        { "Equip: Increased Feral Combat +1.", equip, { feralHit = 1 } },
        {
            "Equip: Each swing alternates your attack speed between 100% faster and 50% slower.",
            equip,
            { attackSpeed = -200 },
        },
    }) do
        check(row[1], row[2], "counted", row[3])
    end
    check("Equip: Restores 9 mana per 5 sec to your Imp.", equip, "neutral")
    check("Use: Reach into the bag and hope for the best.", use, "neutral")
end)

test("item effects: raid, player versus player and crafted items get an estimate", function()
    local equip = { trigger = "onEquip" }
    local use = { trigger = "onUse", cooldown = 120 }
    local proc = { trigger = "onProc", weapon = true, speed = 2, dps = 45 }
    for _, row in ipairs({
        { "Use: Absorbs 900 damage. Lasts 20 sec.", use, { survival = 12 } },
        {
            "Use: Increases attack power by 65 and an additional 65 every 2 sec. Lasts 20 sec.",
            use,
            { attackPower = 59.58 },
        },
        {
            "Use: Increases your melee and ranged attack power by 280. Effect lasts for 20 sec.",
            use,
            { attackPower = 46.67 },
        },
        { "Use: Increases your Spell Hit chance by 6% for 20 sec.", use, { spellHit = 10 } },
        {
            "Use: Increases healing done by the next 5 spells by up to 480 for 30 sec.",
            use,
            { healing = 50 },
        },
        {
            "Chance on hit: Decrease the armor of the target by 100 for 30 sec. While affected, the target cannot stealth or turn invisible.",
            proc,
            { weaponDps = 1 },
        },
        { "Chance on hit: Grants 1 extra attack on your next swing.", proc, { weaponDps = 3 } },
        {
            "Equip: +140 Attack Power in Cat, Bear, and Dire Bear forms only.",
            equip,
            { feralAttackPower = 140 },
        },
        {
            "Equip: Improves your chance to get a Critical Strike with Melee and Ranged attacks by 1.0%.",
            equip,
            { physicalCrit = 14 },
        },
        -- One spell of a class: its cost, critical strikes, power, duration.
        { "Equip: Reduces the Mana cost of your Holy Light ability by 5%.", equip, { healerMana = 27.5 } },
        {
            "Equip: Reduces the mana cost of Flame Shock and Lightning Bolt by 5 Mana.",
            equip,
            { fightMana = 10.42 },
        },
        {
            "Equip: Increases the critical strike chance of your Lightning Bolt spell by 1%.",
            equip,
            { spellDamage = 2.92 },
        },
        { "Equip: Increases healing done by Flash of Light by up to 50.", equip, { healing = 30.1 } },
        { "Equip: Increases the damage done by your Multi-Shot by 3%.", equip, { rangedAttackPower = 35 } },
        { "Equip: Reduces the cooldown of your Swiftmend spell by 3 sec.", equip, { healing = 52.5 } },
        {
            "Equip: Increases the duration of your Flame Shock ability by 3 sec.",
            equip,
            { spellDamage = 53.23 },
        },
    }) do
        check(row[1], row[2], "counted", row[3])
    end
    for _, line in ipairs({
        "Equip: Hamstring Rage cost reduced by 3.",
        "Equip: Increases the duration of your Sprint ability by 3 sec.",
        "Equip: Gives you a 50% chance to avoid interruption caused by damage while casting Mind Blast.",
        "Equip: Reduces the cooldown of your Fade ability by 2 sec.",
        "Use: Absorbs 400 Fire damage. Lasts 1 min.",
        "Use: Reflects Frost spells back at their caster for 5 sec.",
    }) do
        check(line, line:find("^Use") and use or equip, "neutral")
    end
    -- A spell nobody described stays open, also beside a known one.
    check("Equip: Reduces the mana cost of your Unheard Spell by 5%.", equip, "unknown")
    check("Equip: Reduces the mana cost of Holy Light and Unheard Spell by 5%.", equip, "unknown")
end)

test("item effects: what spells, blows and blocks set off counts once a minute", function()
    local equip = { trigger = "onEquip" }
    local staff = { trigger = "onEquip", weapon = true, speed = 2.5, dps = 40 }
    local use = { trigger = "onUse", cooldown = 120 }
    local proc = { trigger = "onProc", weapon = true, speed = 2.5, dps = 40 }
    for _, row in ipairs({
        {
            "Equip: Chance on harmful spell cast to blast a target for 120 Fire damage.",
            staff,
            { spellDamage = 7 },
        },
        {
            "Equip: Chance on landing a damaging spell to deal 120 Shadow damage and restore 60 mana to you.",
            staff,
            { spellDamage = 7, fightMana = 5 },
        },
        { "Equip: Harmful spell casts sear the target for 7 Fire damage.", staff, { spellDamage = 7 } },
        { "Equip: Chance on hit to blast the target for 60 Fire damage.", staff, { weaponDps = 1 } },
        {
            "Equip: Melee and Ranged attacks have a chance to deal 60 Fire damage. Deals 3 times as much damage to Orcs.",
            equip,
            { attackPower = 14 },
        },
        {
            "Equip: Attacks have a chance to grant 2 extra attacks on your next swing.",
            staff,
            { weaponDps = 3.33 },
        },
        { "Equip: Adds 2 Arcane damage to your melee attacks.", equip, { meleePower = 11.2 } },
        {
            "Equip: When struck in combat, inflicts 3 Physical damage to the attacker.",
            equip,
            { reflected = 21 },
        },
        {
            "Equip: When struck in combat has a 5% chance of inflicting 100 Nature damage to the attacker.",
            equip,
            { reflected = 35 },
        },
        { "Equip: Deals 10 Holy damage every time you block.", equip, { reflected = 14 } },
        { "Equip: When damaged, has a chance to grant you 1000 armor for 12 sec.", equip, { armor = 200 } },
        { "Use: Reduces the Mana cost of all spells by 84 for 10 sec.", use, { mana = 10 } },
        {
            "Use: Inflict 100 Fire damage to your current target and an additional 140 damage over 10 sec.",
            use,
            { strike = 28 },
        },
        {
            "Chance on hit: Drains target for 21 Shadow damage every 1 sec and transfers it to the caster. Lasts for 10 sec.",
            proc,
            { weaponDps = 7 },
        },
        {
            "Chance on hit: Knocks target silly for 2 sec and increases Strength by 60 for 20 sec.",
            proc,
            { strength = 40 },
        },
        {
            "Chance on hit: All attacks are guaranteed to land and will be critical strikes for the next 3 sec.",
            proc,
            { crit = 140 },
        },
    }) do
        check(row[1], row[2], "counted", row[3])
    end
    -- An average is told apart from a permanent bonus, which the client may
    -- already count among the stats of the item.
    equal(select(3, Effects.read("Equip: Adds 2 Arcane damage to your melee attacks.", equip)), true)
    equal(select(3, Effects.read("Equip: +30 Attack Power.", equip)), nil)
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

test("an enchant never counts, and the item's own effects do", function()
    local stats = { ITEM_MOD_STRENGTH_SHORT = 5 }
    local line = { { type = 15, leftText = "Strength +7" } }
    -- Whether or not the client counts the enchant in the stats, and whether
    -- or not its line can be read, the item reads as without it.
    for _, case in ipairs({
        { enchant = 71, stats = stats, lines = line },
        { enchant = 71, stats = { ITEM_MOD_STRENGTH_SHORT = 12 }, bareStats = stats, lines = line },
        {
            enchant = 71,
            stats = { ITEM_MOD_STRENGTH_SHORT = 5, ITEM_MOD_AGILITY_SHORT = 7 },
            bareStats = stats,
            lines = line,
        },
        -- A stat of the enchant that no rule knows does not make it partial.
        { enchant = 71, stats = { ITEM_MOD_STRENGTH_SHORT = 5, ODD = 3 }, bareStats = stats, lines = line },
        { enchant = 1900, stats = stats, lines = { { type = 15, leftText = "Crusader" } } },
    }) do
        local item = read(case)
        equal(item.stats.strength, 5)
        equal(item.stats.agility, nil)
        equal(item.partial, false)
        equal(item.permanentEnchant.value, case.enchant)
    end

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
    -- The average of a proc adds to a stat that the item already has.
    local both = read({
        stats = { ITEM_MOD_ATTACK_POWER_SHORT = 20 },
        lines = {
            { type = 45, leftText = "Equip: Melee and Ranged attacks have a chance to deal 60 Fire damage." },
        },
    })
    equal(both.stats.attackPower, 34)
    equal(both.partial, false)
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
    local melee, struck, mana = { meleePower = 14 }, { reflected = 14 }, { fightMana = 5 }
    assert(gain(1, "generic:physical", melee) > 0)
    equal(gain(3, "generic:physical", melee), 0)
    assert(gain(1, "generic:TANK", struck) > 0)
    equal(gain(1, "generic:physical", struck), 0)
    assert(gain(8, "generic:caster", mana) > 0)
    equal(gain(5, "generic:HEALER", mana), 0)
    assert(gain(1, "generic:physical", { physicalCrit = 14 }) > 0)
    equal(gain(8, "generic:caster", { physicalCrit = 14 }), 0)
    -- Healer mana, pet damage and the off hand reach only who uses them.
    assert(gain(7, "generic:HEALER", { healerMana = 5 }) > 0)
    equal(gain(7, "generic:caster", { healerMana = 5 }), 0)
    assert(gain(3, "generic:physical", { petAttack = 14 }) > 0)
    equal(gain(4, "generic:physical", { petAttack = 14 }), 0)
    assert(gain(9, "generic:caster", { petSpell = 7 }) > 0)
    equal(gain(8, "generic:caster", { petSpell = 7 }), 0)
    assert(gain(4, "generic:physical", { offhandHit = 5 }) > 0)
    equal(gain(3, "generic:physical", { offhandHit = 5 }), 0)
    assert(gain(1, "generic:TANK", { survival = 5 }) > gain(1, "generic:physical", { survival = 5 }))
end)

test("direct damage of an item weighs once, for who strikes and for who casts", function()
    -- 500 damage every five minutes: 1.67 a second.
    local _, values = Effects.read("Use: Inflicts 500 Fire damage.", { trigger = "onUse", itemLevel = 1000 })
    equal(values.strike, 23.33)
    equal(values.attackPower, nil)
    equal(values.spellDamage, nil)
    local function worth(classID, key, stats)
        local context = assert(Upgrade.manualContext({ classID = classID, level = 60 }, key, false))
        local item = { id = 1, invType = "INVTYPE_TRINKET", eligible = true, minLevel = 1, unique = false }
        item.identity, item.stats = "item:1", stats
        local empty = { Trinket0Slot = false, Trinket1Slot = false }
        local result = assert(Upgrade.compare(item, empty, context))
        local line = result.changes.strike
        assert(not line or line.points == result.delta and line.delta == stats.strike)
        return result.delta
    end
    local function close(actual, expected)
        assert(math.abs(actual - expected) < 1e-9, ("%s instead of %s"):format(actual, expected))
    end
    local blows, spells = { attackPower = values.strike }, { spellDamage = values.strike / 4 }
    -- Who weighs only one of the two gets what that one is worth.
    close(worth(1, "generic:physical", values), worth(1, "generic:physical", blows))
    close(worth(8, "generic:caster", values), worth(8, "generic:caster", spells))
    -- Who weighs both gets the better, never the sum.
    for _, case in ipairs({
        { 2, "model:retribution" },
        { 2, "model:paladinProtection" },
        { 7, "model:shamanEnhancement" },
        { 2, "model:pvpRetribution" },
    }) do
        local strikes, casts = worth(case[1], case[2], blows), worth(case[1], case[2], spells)
        assert(strikes > 0 and casts > 0, case[2])
        close(worth(case[1], case[2], values), math.max(strikes, casts))
    end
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

test("item effects: an estimate stays in proportion to the level of the item", function()
    local text = "Use: Increases healing done by the next 5 spells by up to 480 for 30 sec."
    local use = { trigger = "onUse", cooldown = 120, itemLevel = 30 }
    -- 50 healing cost 22.5 points; an item of level 30 has 15 for its effect.
    check(text, use, "counted", { healing = 33.33 })
    -- A bonus the client describes in full needs no estimate and no limit.
    check("Use: Increases your Agility by 400 for 30 sec.", use, "counted", { agility = 100 })
    -- What a proc adds is at most a share of the weapon's own damage.
    local proc = { trigger = "onProc", weapon = true, speed = 2, dps = 10, itemLevel = 30 }
    check(
        "Chance on hit: Decrease the armor of the target by 2000 for 30 sec. While affected, the target cannot stealth or turn invisible.",
        proc,
        "counted",
        { weaponDps = 3 }
    )
end)

test("item effects: a known item keeps its value while the client has no text", function()
    local known = addon.ItemEffectValues.read(17774, "onEquip")
    assert(known.strength > 5 and known.strength == known.agility)
    equal(addon.ItemEffectValues.read(17774, "onUse"), nil)
    equal(addon.ItemEffectValues.read(1, "onEquip"), nil)
end)
