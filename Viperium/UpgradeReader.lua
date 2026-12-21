local _, addon = ...
local Bag = addon.BagUpgrade
local Reader = {}
addon.UpgradeReader = Reader

function Reader.cursorItem(platform)
    local read = platform.api.GetCursorInfo
    if type(read) ~= "function" then
        return nil
    end
    local ok, kind, id, link = pcall(read)
    if not ok or platform:plain(kind) ~= "item" or not addon.Profile.id(platform:plain(id)) then
        return nil
    end
    link = platform:plain(link)
    return addon.Order.item(link) == id and link or tostring(id)
end

-- Forever item stat keys (71346 ItemSparse): SPELL_POWER raises damage and
-- healing, SPELL_HEALING_DONE only healing and SPELL_DAMAGE_DONE only damage.
-- A "+healing" item carries both of the latter at a 3:1 ratio, so they stay
-- separate. Block chance rating and shield block value are distinct stats.
local statNames = {
    STRENGTH = "strength",
    AGILITY = "agility",
    STAMINA = "stamina",
    INTELLECT = "intellect",
    SPIRIT = "spirit",
    ATTACK_POWER = "attackPower",
    RANGED_ATTACK_POWER = "rangedAttackPower",
    FERAL_ATTACK_POWER = "feralAttackPower",
    SPELL_POWER = "spellPower",
    SPELL_DAMAGE_DONE = "spellDamage",
    HOLY_DAMAGE_DONE = "holyDamage",
    SPELL_HEALING_DONE = "healing",
    HEALING_DONE = "healing",
    CRIT_RATING = "crit",
    HIT_RATING = "hit",
    EXPERTISE_RATING = "expertise",
    HASTE_RATING = "haste",
    DEFENSE_SKILL_RATING = "defense",
    DODGE_RATING = "dodge",
    PARRY_RATING = "parry",
    BLOCK_RATING = "blockRating",
    BLOCK_VALUE = "blockValue",
    MANA_REGENERATION = "mana",
    ARMOR = "armor",
    RESISTANCE0_NAME = "armor",
    DAMAGE_PER_SECOND = "weaponDps",
}

-- Item weapon subclass to the skill line that gates it. The subclass named
-- Unarmed is Fist Weapons (skill 473); skill 162 is the Unarmed skill.
local weaponSkills = {
    Sword1H = 43,
    Axe1H = 44,
    Bows = 45,
    Guns = 46,
    Mace1H = 54,
    Sword2H = 55,
    Staff = 136,
    Mace2H = 160,
    Axe2H = 172,
    Dagger = 173,
    Thrown = 176,
    Crossbow = 226,
    Wand = 228,
    Polearm = 229,
    Unarmed = 473,
}

local function numeric(value, low, high)
    return type(value) == "number" and value >= low and value <= high
end

local ratingGlobals = {
    dodge = "CR_DODGE",
    hit = "CR_HIT_MELEE",
    crit = "CR_CRIT_MELEE",
    haste = "CR_HASTE_MELEE",
    expertise = "CR_EXPERTISE",
}

function Reader.ratingFactors(platform)
    local api, factors = platform.api, {}
    for stat, global in pairs(ratingGlobals) do
        local rating = platform:plain(api[global])
        if addon.isInteger(rating, 1, 100) then
            local percent = platform:read(api.GetCombatRatingBonusForCombatRatingValue, rating, 100)
            if numeric(percent, 0.0001, 1000) then
                factors[stat] = percent / 100
            end
        end
    end
    return factors
end

-- The Forever character pane (Camelot PaperDollFrameStats, build 71139) shows
-- hit as GetCombatRatingBonus(CR_HIT_*) plus Get*HitModifier() (talents and
-- auras) and expertise as the first return of GetExpertise(), in percent.
local hitSources = {
    melee = { "CR_HIT_MELEE", "GetHitModifier" },
    ranged = { "CR_HIT_RANGED", "GetRangedHitModifier" },
    spell = { "CR_HIT_SPELL", "GetSpellHitModifier" },
}

function Reader.combatState(platform)
    local api, state = platform.api, { hit = {} }
    for kind, source in pairs(hitSources) do
        local rating = platform:plain(api[source[1]])
        local bonus = addon.isInteger(rating, 1, 100) and platform:read(api.GetCombatRatingBonus, rating)
        local modifier = platform:read(api[source[2]])
        if numeric(bonus, 0, 100) and numeric(modifier, -100, 100) then
            state.hit[kind] = bonus + modifier
        end
    end
    local expertise = platform:read(api.GetExpertise)
    if numeric(expertise, 0, 100) then
        state.expertise = expertise
    end
    return state
end

local function readInfo(platform, query)
    local items = platform.api.C_Item
    if not items or type(items.GetItemInfo) ~= "function" then
        return nil
    end
    local ok, name, link, _, itemLevel, level, _, _, _, slot, _, _, class, subclass, bind, _, setID =
        pcall(items.GetItemInfo, query)
    if not ok then
        return nil
    end
    name, link, level, slot =
        platform:plain(name), platform:plain(link), platform:plain(level), platform:plain(slot)
    return name,
        link,
        level,
        slot,
        platform:plain(class),
        platform:plain(subclass),
        platform:plain(bind),
        platform:plain(setID),
        platform:plain(itemLevel)
end

local function amountIn(text, template)
    if type(text) ~= "string" or type(template) ~= "string" then
        return nil
    end
    local prefix, suffix = template:match("^(.-)%%s(.-)$")
    if not prefix or (#prefix == 0 and #suffix == 0) then
        return nil
    end
    local start, finish = text:find(prefix, 1, true)
    if not start then
        return nil
    end
    local ending = suffix == "" and #text + 1 or text:find(suffix, finish + 1, true)
    if not ending then
        return nil
    end
    local number = tonumber((addon.trim(text:sub(finish + 1, ending - 1)):gsub(",", ".")))
    if numeric(number, 0, 10000000) then
        return number
    end
end

local function readTooltip(platform, link, item)
    local api = platform.api
    local reader, enum = api.C_TooltipInfo, api.Enum
    local types = enum and enum.TooltipDataLineType
    local data = reader and platform:read(reader.GetHyperlink, link)
    local lines = type(data) == "table" and platform:plain(data.lines)
    if not types or type(lines) ~= "table" or #lines == 0 or #lines > 100 then
        item.partial = true
        return
    end
    item.requirementsRead = true
    local requirements = enum.TooltipDataUsageRequirementType
    for _, raw in ipairs(lines) do
        local line = platform:plain(raw)
        if type(line) ~= "table" then
            item.requirementsRead, item.partial = false, true
        else
            local kind = platform:plain(line.type)
            local left, right = platform:plain(line.leftText), platform:plain(line.rightText)
            if kind == nil then
                item.requirementsRead = false
            elseif kind == types.UsageRequirement then
                if not requirements or platform:plain(line.requirementType) ~= requirements.Level then
                    item.specialRequirement = true
                    if platform:plain(line.isRequirementMet) ~= true then
                        item.blocked = true
                    end
                end
            elseif kind == types.ErrorLine or kind == types.DisabledLine then
                item.blocked = true
                item.specialRequirement = true
            else
                local effect
                if kind == types.ItemEnchantmentPermanent then
                    effect = "enchant"
                elseif
                    kind == types.ItemSpellTriggerOnUse
                    or kind == types.ItemSpellTriggerOnProc
                    or kind == types.ItemSpellTriggerOnEquip
                then
                    effect = "trigger"
                elseif kind == types.GemSocket or kind == types.GemSocketEnchantment then
                    effect = "socket"
                end
                if effect then
                    item.partial = true
                    local description = addon.Profile.validText(left, 240) and left or nil
                    if description and #item.effects < 12 then
                        item.effects[#item.effects + 1] = { kind = effect, text = description }
                    end
                end
            end
            if item.bagKind then
                item.capacity = item.capacity or Bag.capacity(left, api.CONTAINER_SLOTS)
            end
            item.stats.armor = item.stats.armor or amountIn(left, api.ARMOR_TEMPLATE)
            if item.weapon then
                item.stats.weaponDps = item.stats.weaponDps or amountIn(left, api.DPS_TEMPLATE)
                local speed = type(api.SPEED) == "string" and api.SPEED .. " %s"
                item.speed = item.speed or amountIn(right, speed)
            end
        end
    end
end

local function readUnique(platform, item)
    local get = platform.api.C_Item.GetItemUniquenessByID
    if type(get) ~= "function" then
        return
    end
    local ok, unique, _, limit, category = pcall(get, item.link)
    if ok then
        unique, limit, category = platform:plain(unique), platform:plain(limit), platform:plain(category)
        if type(unique) == "boolean" then
            item.unique = unique
        end
        if addon.isInteger(limit, 1, 255) and addon.Profile.id(category) then
            item.limit, item.category = limit, category
        end
    end
end

local function itemStats(platform, link)
    local source = platform:read(platform.api.C_Item.GetItemStats, link)
    if type(source) ~= "table" then
        return nil
    end
    local stats, partial = {}, false
    for raw, hidden in pairs(source) do
        local key, value = platform:plain(raw), platform:plain(hidden)
        if type(key) == "string" and numeric(value, -10000000, 10000000) then
            local suffix = key:match("^ITEM_MOD_(.+)_SHORT$")
            local stat = statNames[suffix or key]
            if stat then
                stats[stat] = math.max(stats[stat] or value, value)
            elseif value ~= 0 then
                partial = true
            end
        else
            partial = true
        end
    end
    return stats, partial
end

local function readEnhancements(platform, item, sourceStats)
    local api = platform.api.C_Item
    local data = platform:read(api.GetItemUpgradeInfo, item.link)
    if type(data) == "table" then
        local current, maximum = platform:plain(data.currentLevel), platform:plain(data.maxLevel)
        if addon.isInteger(current, 1, 100) and addon.isInteger(maximum, current, 100) then
            item.upgradeRank = { current = current, maximum = maximum }
        end
    end
    -- Change only the permanent enchant field. The base query retains the item context and gems.
    local stem, enchant, suffix = item.identity:match("^(item:%d+:)(%d+)(.*)$")
    if
        not stem
        or not addon.isInteger(tonumber(enchant), 1, 4294967295)
        or (suffix ~= "" and suffix:sub(1, 1) ~= ":")
    then
        return
    end
    item.partial = true
    local base = itemStats(platform, stem .. "0" .. suffix)
    if base and next(base) then
        local deltas = {}
        for key, value in pairs(sourceStats) do
            if base[key] and value ~= base[key] then
                deltas[key] = value - base[key]
            end
        end
        item.enchantStats = next(deltas) and deltas or nil
    end
end

function Reader.item(platform, input)
    local id, variant = addon.Order.item(input)
    if not id then
        return nil, "upgradeInput"
    end
    local query = variant and input or id
    local name, link, level, slot, class, subclass, bind, setID, itemLevel = readInfo(platform, query)
    if not name or not link then
        return nil, "upgradeLoading", id
    end
    local items, enum = platform.api.C_Item, platform.api.Enum or {}
    local bagKind = Bag.kind(enum, class, subclass, slot)
    if not bagKind and not addon.Upgrade.slotOptions(slot) then
        return nil, "upgradeUnsupported"
    end
    if
        not addon.isInteger(level, 0, 255)
        or not addon.isInteger(class, 0, 255)
        or not addon.isInteger(subclass, 0, 255)
    then
        return nil, "upgradeLoading", id
    end
    local classes = enum.ItemClass or {}
    local bindTypes = enum.ItemBind or {}
    local variantLink = variant and input or link
    local stats, partial
    if bagKind then
        stats = {}
    else
        stats, partial = itemStats(platform, variantLink)
        if not stats then
            return nil, "upgradeLoading", id
        end
    end
    local item = {
        id = id,
        name = name,
        link = variantLink,
        identity = variant or select(2, addon.Order.item(link)) or tostring(id),
        invType = slot,
        class = class,
        subclass = subclass,
        minLevel = level,
        itemLevel = addon.isInteger(itemLevel, 0, 100000) and itemLevel or nil,
        stats = stats,
        effects = {},
        bagKind = bagKind,
        setID = addon.Profile.id(setID),
        weapon = class == classes.Weapon,
        armor = class == classes.Armor,
        transferable = type(bind) == "number"
            and (bind == bindTypes.None or bind == bindTypes.OnEquip or bind == bindTypes.OnUse),
        partial = partial or addon.Profile.id(setID) ~= nil,
    }
    if not bagKind then
        readEnhancements(platform, item, stats)
    end
    readTooltip(platform, variantLink, item)
    readUnique(platform, item)
    if bagKind then
        item.family = platform:read(items.GetItemFamily, item.link)
        if not item.requirementsRead or item.family == nil then
            return nil, "upgradeLoading", id
        end
        return item
    end
    if item.weapon and not item.stats.weaponDps then
        item.partial = true
    end
    if item.unique == nil then
        item.partial = true
    end
    local itemSpell = platform:read(items.GetItemSpell, link)
    if itemSpell then
        item.partial = true
        if addon.Profile.validText(itemSpell, 240) and #item.effects == 0 then
            item.effects[1] = { kind = "trigger", text = itemSpell }
        end
    end
    if item.weapon then
        for key, skill in pairs(weaponSkills) do
            if enum.ItemWeaponSubclass and enum.ItemWeaponSubclass[key] == subclass then
                item.skill = skill
            end
        end
    end
    return item
end

function Reader.player(platform, item)
    local player = platform.api.C_PlayerInfo
    return player
        and platform:read(player.CanUseItem, item.id) == true
        and item.requirementsRead
        and not item.blocked
end

function Reader.primary(platform)
    local specs = platform.api.C_SpecializationInfo
    local index = specs and platform:read(specs.GetSpecialization)
    if index and type(specs.GetSpecializationInfo) == "function" then
        local ok, _, _, _, _, _, primary = pcall(specs.GetSpecializationInfo, index)
        return ok and platform:plain(primary) or nil
    end
end

function Reader.member(platform, item, equipment, context)
    if not item.requirementsRead or item.specialRequirement or item.unique == nil then
        return false
    end
    if item.weapon then
        local skill = item.skill and context.skills[item.skill]
        return skill and skill.rank > 0 or false
    end
    local armor = platform.api.Enum and platform.api.Enum.ItemArmorSubclass
    if item.armor and armor and item.subclass == armor.Generic and item.invType ~= "INVTYPE_HOLDABLE" then
        return true
    end
    if item.armor and armor and context.armor then
        for subclass, spell in pairs(addon.Profile.armorProficiencies) do
            if item.subclass == armor[subclass] and context.armor[spell] then
                return true
            end
        end
    end
    for _, equipped in pairs(equipment) do
        if
            equipped
            and equipped.class == item.class
            and equipped.subclass == item.subclass
            and (item.invType ~= "INVTYPE_HOLDABLE" or equipped.invType == item.invType)
        then
            return true
        end
    end
    return false
end

function Reader.temporary(platform, slot)
    local api = platform.api
    local slots = api.Enum and api.Enum.WeaponSlot
    local slotID = slots
        and ((slot == "MainHandSlot" and slots.MainHand) or (slot == "SecondaryHandSlot" and slots.OffHand))
    local rows = slotID and api.C_Item and platform:read(api.C_Item.GetWeaponEnchantInfo, slotID)
    if type(rows) == "table" then
        for _, raw in pairs(rows) do
            local row = platform:plain(raw)
            if type(row) == "table" and platform:plain(row.hasEnchant) == true then
                return true
            end
        end
    end
    return false
end
