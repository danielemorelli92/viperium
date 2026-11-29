local _, addon = ...
local Reader = {}
addon.UpgradeReader = Reader

local statNames = {
    STRENGTH = "strength",
    AGILITY = "agility",
    STAMINA = "stamina",
    INTELLECT = "intellect",
    SPIRIT = "spirit",
    ATTACK_POWER = "attackPower",
    SPELL_POWER = "spellPower",
    SPELL_HEALING_DONE = "healing",
    HEALING_DONE = "healing",
    CRIT_RATING = "crit",
    HIT_RATING = "hit",
    HASTE_RATING = "haste",
    DEFENSE_SKILL_RATING = "defense",
    DODGE_RATING = "dodge",
    PARRY_RATING = "parry",
    BLOCK_RATING = "block",
    BLOCK_VALUE = "block",
    MANA_REGENERATION = "mana",
    ARMOR = "armor",
    DAMAGE_PER_SECOND = "weaponDps",
}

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
    Unarmed = 162,
}

local function numeric(value, low, high)
    return type(value) == "number" and value >= low and value <= high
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
            elseif
                kind == types.ItemSpellTriggerOnUse
                or kind == types.ItemSpellTriggerOnEquip
                or kind == types.ItemSpellTriggerOnProc
                or kind == types.ItemEnchantmentPermanent
                or kind == types.GemSocket
                or kind == types.GemSocketEnchantment
            then
                item.partial = true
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
    if not addon.Upgrade.slotOptions(slot) then
        return nil, "upgradeUnsupported"
    end
    if
        not addon.isInteger(level, 0, 255)
        or not addon.isInteger(class, 0, 255)
        or not addon.isInteger(subclass, 0, 255)
    then
        return nil, "upgradeLoading", id
    end
    local items, enum = platform.api.C_Item, platform.api.Enum or {}
    local classes = enum.ItemClass or {}
    local bindTypes = enum.ItemBind or {}
    local source = platform:read(items.GetItemStats, variant and input or link)
    if type(source) ~= "table" then
        return nil, "upgradeLoading", id
    end
    local item = {
        id = id,
        name = name,
        link = link,
        identity = variant or select(2, addon.Order.item(link)) or tostring(id),
        invType = slot,
        class = class,
        subclass = subclass,
        minLevel = level,
        itemLevel = addon.isInteger(itemLevel, 0, 100000) and itemLevel or nil,
        stats = {},
        weapon = class == classes.Weapon,
        armor = class == classes.Armor,
        transferable = type(bind) == "number"
            and (bind == bindTypes.None or bind == bindTypes.OnEquip or bind == bindTypes.OnUse),
        partial = addon.Profile.id(setID) ~= nil,
    }
    for raw, hidden in pairs(source) do
        local key, value = platform:plain(raw), platform:plain(hidden)
        if type(key) == "string" and numeric(value, -10000000, 10000000) then
            local suffix = key:match("^ITEM_MOD_(.+)_SHORT$")
            local stat = statNames[suffix or key]
            if stat then
                item.stats[stat] = math.max(item.stats[stat] or value, value)
            elseif value ~= 0 then
                item.partial = true
            end
        else
            item.partial = true
        end
    end
    readTooltip(platform, variant and input or link, item)
    readUnique(platform, item)
    if item.weapon and not item.stats.weaponDps then
        item.partial = true
    end
    if item.unique == nil then
        item.partial = true
    end
    local itemSpell = platform:read(items.GetItemSpell, link)
    if itemSpell then
        item.partial = true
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
