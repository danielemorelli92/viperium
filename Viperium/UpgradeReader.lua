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
-- Canonical fields keep their units apart from the scoring projection below.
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
    CRIT_RATING = "critRating",
    HIT_RATING = "hitRating",
    EXPERTISE_RATING = "expertiseRating",
    HASTE_RATING = "hasteRating",
    DEFENSE_SKILL_RATING = "defenseRating",
    DODGE_RATING = "dodgeRating",
    PARRY_RATING = "parryRating",
    BLOCK_RATING = "blockRating",
    BLOCK_VALUE = "blockValue",
    MANA_REGENERATION = "mana",
    ARMOR = "armor",
    RESISTANCE0_NAME = "armor",
    DAMAGE_PER_SECOND = "weaponDps",
}

-- Magic resistances come as a school name and as RESISTANCEn_NAME with the
-- same value (Forever probe, 1.60.1.71619: 17749 NATURE_RESISTANCE:10 and
-- RESISTANCE3_NAME:10; 12602 FIRE_RESISTANCE:8 and RESISTANCE2_NAME:8). They
-- matter only in some encounters: known stats with no weight in any role,
-- so an item that carries one is no longer partial.
for index, school in ipairs({ "holy", "fire", "nature", "frost", "shadow", "arcane" }) do
    local stat = school .. "Resistance"
    statNames[school:upper() .. "_RESISTANCE"] = stat
    statNames["RESISTANCE" .. index .. "_NAME"] = stat
end

-- Attack power against one creature type (probe: neck 274385 carries
-- ATTACK_POWER_VS_HUMANOID:6). No source values it for a role, so it is a
-- known stat with no weight, kept apart from the general attack power.
local creatureTypes = {
    BEAST = "Beast",
    DEMON = "Demon",
    DRAGONKIN = "Dragonkin",
    ELEMENTAL = "Elemental",
    GIANT = "Giant",
    HUMANOID = "Humanoid",
    MECHANICAL = "Mechanical",
    UNDEAD = "Undead",
}
for key, name in pairs(creatureTypes) do
    statNames["ATTACK_POWER_VS_" .. key] = "attackPowerVs" .. name
end

--- The canonical stat a GetItemStats key maps to, or nil (Diagnostica).
function Reader.statName(key)
    if type(key) ~= "string" then
        return nil
    end
    return statNames[key:match("^ITEM_MOD_(.+)_SHORT$") or key]
end

-- Canonical rating fields and the scoring key each one projects to.
local scoreNames = {
    critRating = "crit",
    hitRating = "hit",
    expertiseRating = "expertise",
    hasteRating = "haste",
    defenseRating = "defense",
    dodgeRating = "dodge",
    parryRating = "parry",
    blockRating = "blockRating",
}

local function statUnit(stat)
    if scoreNames[stat] then
        return "rating"
    elseif stat == "weaponDps" then
        return "damagePerSecond"
    elseif stat == "mana" then
        return "unknownInterval"
    end
    return "points"
end

local function tooltipStat(item, stat, value)
    if value ~= nil and not item.statData[stat] then
        item.statData[stat] = {
            value = value,
            unit = statUnit(stat),
            state = "known",
            source = "C_TooltipInfo.GetHyperlink",
        }
        item.stats[stat] = value
    end
end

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

-- Percent per rating point, read from the client. Melee keys are the
-- scoring stats; ranged and spell conversions keep their own keys and
-- Upgrade.applyRatingFactors picks the kind the model scores. The 3.2.1
-- probe (1.60.1.71619, level 50) read the level-60 table for every one of
-- them, melee, ranged and spell alike.
local ratingGlobals = {
    dodge = "CR_DODGE",
    parry = "CR_PARRY",
    blockRating = "CR_BLOCK",
    hit = "CR_HIT_MELEE",
    crit = "CR_CRIT_MELEE",
    haste = "CR_HASTE_MELEE",
    expertise = "CR_EXPERTISE",
    rangedHit = "CR_HIT_RANGED",
    rangedCrit = "CR_CRIT_RANGED",
    rangedHaste = "CR_HASTE_RANGED",
    spellHit = "CR_HIT_SPELL",
    spellCrit = "CR_CRIT_SPELL",
    spellHaste = "CR_HASTE_SPELL",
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

-- What the client answers about defense, parry and block, for Diagnostica.
-- The 3.2.1 probe (1.60.1.71619) read CR_DEFENSE_SKILL per100 = 100 (one
-- rating is one defense point) but GetCombatRating = 0 with 9 rating worn,
-- and UnitDefense is missing from that client: the skill pair below stays NA
-- there. What a point gives was measured in game (Upgrade.defensePerPoint).
local defenseGlobals = {
    { "defense", "CR_DEFENSE_SKILL" },
    { "parry", "CR_PARRY" },
    { "block", "CR_BLOCK" },
}

local function shown(value)
    if type(value) ~= "number" then
        return "NA"
    end
    return (("%.3f"):format(value):gsub("0+$", ""):gsub("%.$", ""))
end

function Reader.defenseValues(platform)
    local api, values = platform.api, { ratings = {} }
    values.level = platform:read(api.UnitLevel, "player")
    for _, entry in ipairs(defenseGlobals) do
        local stat, global = entry[1], entry[2]
        local rating = platform:plain(api[global])
        if addon.isInteger(rating, 1, 100) then
            values.ratings[stat] = {
                id = rating,
                per100 = platform:read(api.GetCombatRatingBonusForCombatRatingValue, rating, 100),
                rating = platform:read(api.GetCombatRating, rating),
                bonus = platform:read(api.GetCombatRatingBonus, rating),
            }
        end
    end
    local ok, base, modifier = pcall(api.UnitDefense or error, "player")
    if ok then
        values.skillBase, values.skillBonus = platform:plain(base), platform:plain(modifier)
    end
    values.dodge = platform:read(api.GetDodgeChance)
    values.parry = platform:read(api.GetParryChance)
    values.block = platform:read(api.GetBlockChance)
    return values
end

function Reader.defenseReadout(platform)
    local values, parts = Reader.defenseValues(platform), {}
    parts[#parts + 1] = "level=" .. shown(values.level)
    for _, entry in ipairs(defenseGlobals) do
        local stat, read = entry[1], values.ratings[entry[1]]
        if read then
            parts[#parts + 1] = ("%s=id%d per100=%s rating=%s bonus=%s"):format(
                stat,
                read.id,
                shown(read.per100),
                shown(read.rating),
                shown(read.bonus)
            )
        else
            parts[#parts + 1] = stat .. "=NA"
        end
    end
    parts[#parts + 1] = ("skill=%s+%s"):format(shown(values.skillBase), shown(values.skillBonus))
    parts[#parts + 1] = ("chance dodge=%s parry=%s block=%s"):format(
        shown(values.dodge),
        shown(values.parry),
        shown(values.block)
    )
    return "defense ratings | " .. table.concat(parts, " | ")
end

--- Two short rows for the Diagnostica table: the conversions per 100
--- rating, then the character's current defense values.
function Reader.defenseRows(platform, L)
    local values = Reader.defenseValues(platform)
    local function conversion(stat, label)
        local read = values.ratings[stat]
        if not read then
            return label .. " NA"
        end
        return ("%s %s (%s)"):format(label, shown(read.per100), shown(read.rating))
    end
    return {
        L.diagnosticsDefenseConversion:format(
            conversion("defense", L.diagnosticsDefenseSkill),
            conversion("parry", L.diagnosticsDefenseParry),
            conversion("block", L.diagnosticsDefenseBlock)
        ),
        L.diagnosticsDefenseCurrent:format(
            shown(values.skillBase),
            shown(values.skillBonus),
            shown(values.dodge),
            shown(values.parry),
            shown(values.block),
            shown(values.level)
        ),
    }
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
    local setSecret = platform.api.issecretvalue and platform.api.issecretvalue(setID)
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
        platform:plain(itemLevel),
        setSecret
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

local function observation(value, source, unit, state)
    return {
        value = value,
        source = source,
        unit = unit,
        state = state or (value == nil and "missing" or "known"),
    }
end

-- Stats Forever shows as green "Equip:" lines rather than "+N Stat" lines.
local equipLineStats = {
    attackPower = true,
    rangedAttackPower = true,
    feralAttackPower = true,
    spellPower = true,
    spellDamage = true,
    holyDamage = true,
    healing = true,
    critRating = true,
    hitRating = true,
    expertiseRating = true,
    hasteRating = true,
    defenseRating = true,
    dodgeRating = true,
    parryRating = true,
    blockRating = true,
    blockValue = true,
    mana = true,
}
-- "Equip: +N Attack Power when fighting <creatures>." is that stat too.
for _, stat in pairs(statNames) do
    if stat:find("^attackPowerVs") then
        equipLineStats[stat] = true
    end
end

-- Whether every number of an "Equip:" line is the value of a known equip
-- stat read from GetItemStats.
local function coveredByStats(item, text)
    if type(text) ~= "string" or not item.statData then
        return false
    end
    local found = false
    for number in text:gmatch("%d+") do
        local value, matched = tonumber(number), false
        for stat, field in pairs(item.statData) do
            if equipLineStats[stat] and field.state == "known" and field.value == value then
                matched = true
                break
            end
        end
        if not matched then
            return false
        end
        found = true
    end
    return found
end

-- Whether a line limits the copies of the item by itself ("Unique-Equipped":
-- "alone") or together with others ("Unique-Equipped: Name (1)": "group").
local function uniqueLine(text, api)
    for _, key in ipairs({ "ITEM_UNIQUE_EQUIPPABLE", "ITEM_UNIQUE" }) do
        local word = api[key]
        if type(text) == "string" and type(word) == "string" and word ~= "" then
            if text == word then
                return "alone"
            elseif text:sub(1, #word) == word then
                return "group"
            end
        end
    end
end

-- Reads the text of the item, and returns what it says of its copies.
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
    item.requirementsRead = type(types.UsageRequirement) == "number"
    item.tooltipComplete = true
    local requirements = enum.TooltipDataUsageRequirementType
    local copies
    for _, raw in ipairs(lines) do
        local line = platform:plain(raw)
        if type(line) ~= "table" then
            item.requirementsRead, item.partial, item.tooltipComplete = false, true, false
        else
            local kind = platform:plain(line.type)
            local left, right = platform:plain(line.leftText), platform:plain(line.rightText)
            if type(kind) ~= "number" then
                item.requirementsRead = false
            elseif kind == types.UsageRequirement then
                local requirementType = platform:plain(line.requirementType)
                local met = platform:plain(line.isRequirementMet)
                local levelRequirement = requirements
                    and requirements.Level ~= nil
                    and requirementType == requirements.Level
                local observedMet
                if type(met) == "boolean" then
                    observedMet = met
                end
                item.requirementLines[#item.requirementLines + 1] = {
                    kind = observation(
                        type(requirementType) == "number" and requirementType or nil,
                        "C_TooltipInfo.GetHyperlink",
                        "requirementType"
                    ),
                    met = observation(observedMet, "C_TooltipInfo.GetHyperlink", "boolean"),
                    level = not not levelRequirement,
                }
                if not levelRequirement then
                    item.specialRequirement = true
                    if met == false then
                        item.blocked = true
                    elseif met ~= true or type(requirementType) ~= "number" then
                        item.requirementsUnknown = true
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
                -- An "Equip:" line whose amount is already a GetItemStats
                -- stat (Forever renders spell power, attack power and
                -- ratings this way) is that stat, not an extra effect.
                if
                    effect == "trigger"
                    and kind == types.ItemSpellTriggerOnEquip
                    and coveredByStats(item, left)
                then
                    effect = nil
                end
                if effect then
                    -- Triggers are weighed by `valueEffects`; enchants do not count.
                    if effect == "socket" then
                        item.partial = true
                    end
                    local description = addon.Profile.validText(left, 240) and left or nil
                    if (description or effect == "trigger") and #item.effects < 12 then
                        local trigger = effect == "trigger"
                                and (kind == types.ItemSpellTriggerOnUse and "onUse" or kind == types.ItemSpellTriggerOnProc and "onProc" or "onEquip")
                            or nil
                        item.effects[#item.effects + 1] = {
                            kind = effect,
                            text = description or "?",
                            trigger = trigger,
                            source = "C_TooltipInfo.GetHyperlink",
                        }
                    elseif effect == "trigger" then
                        item.triggerOverflow, item.partial = true, true
                    end
                end
            end
            if item.bagKind then
                local capacity = Bag.capacity(left, api.CONTAINER_SLOTS)
                if capacity then
                    if item.capacity and item.capacity ~= capacity then
                        item.capacity, item.capacityConflict = nil, true
                    elseif not item.capacityConflict then
                        item.capacity = capacity
                    end
                end
            end
            if type(left) == "string" and left:find("%(%d+/%d+%)%s*$") then
                item.setLineSeen = true
            end
            copies = copies ~= "group" and uniqueLine(left, api) or copies
            tooltipStat(item, "armor", amountIn(left, api.ARMOR_TEMPLATE))
            if item.invType == "INVTYPE_SHIELD" and type(api.SHIELD_BLOCK_TEMPLATE) == "string" then
                -- "%d Block": the shield's block value when GetItemStats has none.
                local template = api.SHIELD_BLOCK_TEMPLATE:gsub("%%d", "%%s")
                tooltipStat(item, "blockValue", amountIn(left, template))
            end
            if item.weapon then
                -- The line of an enchanted weapon may include the enchant.
                local dps = not (item.enchantIgnored and item.statData.weaponDps)
                    and amountIn(left, api.DPS_TEMPLATE)
                if dps then
                    local tooltipDps = item.tooltipDps
                    if not tooltipDps then
                        item.tooltipDps = observation(dps, "C_TooltipInfo.GetHyperlink", "damagePerSecond")
                    elseif tooltipDps.value ~= dps then
                        tooltipDps.value, tooltipDps.state = nil, "conflict"
                        item.partial = true
                    end
                    local field = item.statData.weaponDps
                    if field and field.source == "C_TooltipInfo.GetHyperlink" and field.value ~= dps then
                        field.value, field.state = nil, "conflict"
                        item.stats.weaponDps, item.partial = nil, true
                    elseif field and field.state == "known" and field.value ~= dps then
                        -- The display may be rounded; do not assume a conversion or replace the structured value.
                        item.dpsDisagreement, item.partial = true, true
                    else
                        tooltipStat(item, "weaponDps", dps)
                    end
                end
                local speed = type(api.SPEED) == "string" and api.SPEED .. " %s"
                local value = amountIn(right, speed)
                if value then
                    if value == 0 or (item.speed and item.speed ~= value) then
                        item.speed, item.speedConflict, item.partial = nil, true, true
                    elseif not item.speedConflict then
                        item.speed = value
                    end
                end
            end
        end
    end
    return item.tooltipComplete and copies or nil
end

local function readUnique(platform, item, copies)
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
        elseif limit ~= nil or category ~= nil then
            -- The API pair is not usable as a category constraint. Keep the
            -- ambiguity separate from DPS and native item-use eligibility.
            if addon.isInteger(limit, 1, 255) or addon.Profile.id(category) then
                item.uniqueCategoryIncomplete = true
            end
        elseif unique == true and copies == "alone" then
            -- No category from the API and none in the text: it has none.
            item.uniqueAlone = true
        end
    end
end

local function itemStats(platform, link)
    local source = platform:read(platform.api.C_Item.GetItemStats, link)
    if type(source) ~= "table" then
        return nil
    end
    local stats, data, partial = {}, {}, false
    local issues = addon.debugBuild and {} or nil
    for raw, hidden in pairs(source) do
        local key, value = platform:plain(raw), platform:plain(hidden)
        if type(key) == "string" and numeric(value, -10000000, 10000000) then
            local suffix = key:match("^ITEM_MOD_(.+)_SHORT$")
            local stat = statNames[suffix or key]
            if stat then
                local field = data[stat]
                if not field then
                    field = {
                        value = value,
                        unit = statUnit(stat),
                        state = "known",
                        source = "C_Item.GetItemStats",
                        aliases = {},
                    }
                    data[stat] = field
                elseif field.value ~= value then
                    field.state, field.value = "conflict", nil
                    if issues then
                        issues.alias_conflict = true
                    end
                end
                field.aliases[key] = value
            elseif value ~= 0 then
                partial = true
                if issues then
                    issues.unknown_key = true
                end
            end
        else
            partial = true
            if issues then
                issues.unreadable = true
            end
        end
    end
    for stat, field in pairs(data) do
        if stat == "weaponDps" and field.value and field.value < 0 then
            field.value, field.state = nil, "conflict"
            if issues then
                issues.unsupported_projection = true
            end
        end
        if field.state == "conflict" then
            partial = true
        else
            -- Shield block value has its own weight since engine version 4.
            stats[scoreNames[stat] or stat] = field.value
        end
    end
    return stats, partial, data, partial and issues or nil
end

-- What the enchant adds to the client's stats, only to name it on screen.
local function describeEnchant(platform, item, bare, sourceStats, base, basePartial)
    local source = "itemLink / C_Item.GetItemInfo / C_Item.GetItemStats"
    local name, returned, _, _, _, _, _, _, bareItemLevel = readInfo(platform, bare)
    local _, identity = addon.Order.item(returned)
    if not name or identity ~= bare then
        item.enchantDelta =
            observation(nil, source, "nativeStatDifference", identity and "conflict" or "missing")
        return
    end
    if not addon.isInteger(bareItemLevel, 0, 100000) or item.itemLevel == nil then
        item.enchantDelta = observation(nil, source, "nativeStatDifference", "missing")
        return
    end
    if bareItemLevel ~= item.itemLevel then
        item.enchantDelta = observation(nil, source, "nativeStatDifference", "conflict")
        return
    end
    if not base or basePartial or item.partialStats then
        item.enchantDelta = observation(nil, source, "nativeStatDifference", "missing")
        return
    end
    local deltas = {}
    -- Absent keys are not proof of zero; retain only mutually observed fields.
    local incomplete = false
    for key, value in pairs(sourceStats) do
        if base[key] == nil then
            incomplete = true
        elseif value ~= base[key] then
            deltas[key] = value - base[key]
        end
    end
    for key in pairs(base) do
        if sourceStats[key] == nil then
            incomplete = true
        end
    end
    item.enchantStats = next(deltas) and deltas or nil
    item.enchantDelta =
        observation(deltas, source, "nativeStatDifference", incomplete and "missing" or "known")
end

-- The same enchant can be put on any other item of the slot, so a comparison
-- ignores it on both sides (owner, 2026-12-25): the item is scored with the
-- stats of its own link without the enchant.
local function readEnhancements(platform, item, sourceStats)
    local api = platform.api.C_Item
    local data = platform:read(api.GetItemUpgradeInfo, item.link)
    if type(data) == "table" then
        local current, maximum = platform:plain(data.currentLevel), platform:plain(data.maxLevel)
        if addon.isInteger(current, 1, 100) and addon.isInteger(maximum, current, 100) then
            item.upgradeRank = { current = current, maximum = maximum }
        end
    end
    -- The client leaves a field of the link empty when it is zero.
    local stem, enchant, suffix = item.identity:match("^(item:%d+:)(%d*)(.*)$")
    local enchantID = enchant == "" and 0 or tonumber(enchant)
    if
        not stem
        or not addon.isInteger(enchantID, 0, 4294967295)
        or (suffix ~= "" and suffix:sub(1, 1) ~= ":")
    then
        item.permanentEnchant = observation(nil, "itemLink", "enchantID", "missing")
        item.partial = true
        return
    end
    item.permanentEnchant = observation(enchantID, "itemLink", "enchantID")
    if enchantID == 0 then
        return
    end
    -- Written like the rest of the link: GetItemInfo answers with the same spelling.
    local bare = stem .. (suffix:sub(1, 2) == "::" and "" or "0") .. suffix
    local base, basePartial, baseData, baseIssues = itemStats(platform, bare)
    describeEnchant(platform, item, bare, sourceStats, base, basePartial)
    if base then
        item.stats, item.statData = base, baseData
        item.partial, item.partialStats, item.statProjectionIssues = basePartial, basePartial, baseIssues
        item.enchantIgnored = true
    else
        item.partial = true
    end
end

local function addValues(item, values, permanent)
    local added
    for stat, value in pairs(values) do
        -- A permanent bonus the client already gives as a stat of the item
        -- (as a rating, when the line is in percent) is not added twice.
        if not permanent or stat == "weaponDps" or (permanent[stat] or 0) == 0 then
            item.stats[stat] = (item.stats[stat] or 0) + value
            added = added or {}
            added[stat] = value
        end
    end
    return added
end

local kindBases = {
    attackSpeed = "haste",
    spellHit = "hit",
    rangedHit = "hit",
    spellCrit = "crit",
    rangedCrit = "crit",
}

-- Gives the triggers of a read item their average value in stats
-- (ItemEffects). What no rule describes keeps the item partial, which
-- only sorts it after the others.
local function valueEffects(platform, item, spell)
    local Effects = addon.ItemEffects
    local native = {}
    for stat, value in pairs(item.stats) do
        native[stat] = value
    end
    for stat, base in pairs(kindBases) do
        native[stat] = native[base]
    end
    local facts = {
        id = item.id,
        level = item.minLevel and item.minLevel > 1 and item.minLevel or item.itemLevel,
        itemLevel = item.itemLevel,
        weapon = item.weapon,
        speed = item.speed,
        dps = item.stats.weaponDps,
    }
    local base = platform.api.GetSpellBaseCooldown
    if spell and type(base) == "function" then
        local ok, milliseconds = pcall(base, spell)
        milliseconds = ok and platform:plain(milliseconds)
        if numeric(milliseconds, 1000, 86400000) then
            facts.cooldown = milliseconds / 1000
        end
    end
    local reads, unread = {}, {}
    for index, effect in ipairs(item.effects) do
        if effect.kind == "trigger" then
            facts.trigger = effect.trigger
            local state, values, average = "unknown", {}, nil
            if effect.trigger then
                state, values, average = Effects.read(effect.text, facts)
                if state == "unknown" then
                    unread[effect.trigger] = unread[effect.trigger] or index
                end
            end
            reads[index] = { state = state, values = values, average = average }
        end
    end
    -- The client can give the line of an effect without its text (the spell is
    -- not loaded yet) or in another language: a known item keeps the value its
    -- effects of that kind have by the same rules.
    for index, effect in ipairs(item.effects) do
        local first = effect.trigger and unread[effect.trigger]
        local known = first and addon.ItemEffectValues.read(item.id, effect.trigger)
        if reads[index] and known then
            reads[index] = {
                state = next(known) and "counted" or "neutral",
                values = index == first and known or {},
                average = true,
            }
        end
    end
    for index, effect in ipairs(item.effects) do
        if reads[index] then
            local state, values, average = reads[index].state, reads[index].values, reads[index].average
            effect.state = state
            effect.values =
                addValues(item, values, effect.trigger == "onEquip" and not average and native or nil)
            if state == "unknown" then
                item.partial = true
            end
        end
    end
end

function Reader.item(platform, input)
    local id, variant = addon.Order.item(input)
    if not id then
        return nil, "upgradeInput"
    end
    local query = variant and input or id
    local name, link, level, slot, class, subclass, bind, setID, itemLevel, setSecret =
        readInfo(platform, query)
    local info = "C_Item.GetItemInfo"
    if not name or not link then
        return nil, "upgradeLoading", id, { identity = observation(nil, info, "itemLink") }
    end
    local returnedID, returnedVariant = addon.Order.item(link)
    if returnedID ~= id or (variant and returnedVariant and returnedVariant ~= variant) then
        return nil, "upgradeLoading", id, { identity = observation(nil, info, "itemLink", "conflict") }
    end
    if not returnedVariant then
        return nil, "upgradeLoading", id, { identity = observation(nil, info, "itemLink") }
    end
    local items, enum = platform.api.C_Item, platform.api.Enum or {}
    local function validNumber(value, maximum, unit)
        local valid = addon.isInteger(value, 0, maximum)
        return observation(
            valid and value or nil,
            info,
            unit,
            not valid and value ~= nil and "conflict" or nil
        )
    end
    local classData, subclassData =
        validNumber(class, 255, "classID"), validNumber(subclass, 255, "subclassID")
    local minLevelData, itemLevelData =
        validNumber(level, 255, "level"), validNumber(itemLevel, 100000, "level")
    local identityData = observation(returnedVariant, info, "itemLink")
    identityData.requested = variant
    identityData.queryKind = variant and "variant" or "idDefault"
    if
        classData.state ~= "known"
        or subclassData.state ~= "known"
        or minLevelData.state ~= "known"
        or type(slot) ~= "string"
    then
        return nil,
            "upgradeLoading",
            id,
            {
                identity = identityData,
                class = classData,
                subclass = subclassData,
                minLevel = minLevelData,
                itemLevel = itemLevelData,
                invType = observation(type(slot) == "string" and slot or nil, info, "inventoryType"),
            }
    end
    local bagKind = Bag.kind(enum, class, subclass, slot)
    if not bagKind and not addon.Upgrade.slotOptions(slot) then
        return nil, "upgradeUnsupported"
    end
    local classes = enum.ItemClass or {}
    local bindTypes = enum.ItemBind or {}
    local variantLink = link
    if variant and not link:find("|Hitem:", 1, true) and input:find("|Hitem:", 1, true) then
        variantLink = input
    end
    local stats, partial, statData, statProjectionIssues
    if bagKind then
        stats, statData = {}, {}
    else
        stats, partial, statData, statProjectionIssues = itemStats(platform, variantLink)
        if not stats then
            return nil, "upgradeLoading", id
        end
    end
    local item = {
        id = id,
        name = name,
        link = variantLink,
        identity = returnedVariant,
        invType = slot,
        class = class,
        subclass = subclass,
        minLevel = minLevelData.value,
        itemLevel = itemLevelData.value,
        stats = stats,
        statData = statData,
        effects = {},
        requirementLines = {},
        bagKind = bagKind,
        setID = addon.Profile.id(setID),
        setIdentityUnknown = not not (setSecret or (setID ~= nil and not addon.Profile.id(setID))),
        weapon = class == classes.Weapon,
        armor = class == classes.Armor,
        transferable = type(bind) == "number"
            and (bind == bindTypes.None or bind == bindTypes.OnEquip or bind == bindTypes.OnUse),
        partial = partial,
        partialStats = partial,
        statProjectionIssues = statProjectionIssues,
    }
    if not bagKind then
        readEnhancements(platform, item, stats)
    end
    local copies = readTooltip(platform, variantLink, item)
    if item.permanentEnchant and item.permanentEnchant.value == 0 then
        for _, effect in ipairs(item.effects) do
            if effect.kind == "enchant" then
                item.permanentEnchant.state = "conflict"
                item.permanentEnchant.value = nil
                item.partial = true
            end
        end
    end
    readUnique(platform, item, copies)
    if item.weapon then
        for key, skill in pairs(weaponSkills) do
            if enum.ItemWeaponSubclass and enum.ItemWeaponSubclass[key] == subclass then
                if item.skill and item.skill ~= skill then
                    item.skill, item.skillConflict = nil, true
                elseif not item.skillConflict then
                    item.skill = skill
                end
            end
        end
    end
    local tooltip = "C_TooltipInfo.GetHyperlink"
    local weaponState = not item.weapon
            and (type(classes.Weapon) == "number" and "notApplicable" or "missing")
        or nil
    local requirementsState = (not item.requirementsRead or item.requirementsUnknown) and "missing" or "known"
    local weaponClass
    if type(classes.Weapon) == "number" then
        weaponClass = item.weapon
    end
    -- GetItemInfo gives no setID for an item outside any set. A complete
    -- tooltip without a "Set name (n/m)" line confirms that absence.
    local setValue = item.setID
    if
        setValue == nil
        and not setSecret
        and not item.setIdentityUnknown
        and item.tooltipComplete
        and not item.setLineSeen
    then
        setValue = false
    end
    item.metadata = {
        identity = identityData,
        set = observation(
            setValue,
            info,
            "setID",
            setSecret and "missing" or item.setIdentityUnknown and "conflict" or nil
        ),
        itemLevel = itemLevelData,
        minLevel = minLevelData,
        class = classData,
        subclass = subclassData,
        invType = observation(item.invType, info, "inventoryType"),
        weapon = observation(weaponClass, info .. " / Enum.ItemClass.Weapon", "boolean"),
        requirements = observation(
            requirementsState == "known" and true or nil,
            tooltip,
            "availability",
            requirementsState
        ),
        skill = observation(
            item.skill,
            "Enum.ItemWeaponSubclass / weaponSkills",
            "skillID",
            weaponState or item.skillConflict and "conflict" or nil
        ),
        weaponDps = item.statData.weaponDps
            or observation(nil, "C_Item.GetItemStats / " .. tooltip, "damagePerSecond", weaponState),
        tooltipDps = item.tooltipDps or observation(nil, tooltip, "damagePerSecond", weaponState),
        dpsAgreement = observation(
            nil,
            "C_Item.GetItemStats / " .. tooltip,
            "agreement",
            weaponState or item.dpsDisagreement and "conflict" or nil
        ),
        averageDamage = observation(nil, "not read", "damage", weaponState),
        speed = observation(
            item.speed,
            tooltip,
            "seconds",
            weaponState or item.speedConflict and "conflict" or nil
        ),
        unique = observation(item.unique, "C_Item.GetItemUniquenessByID", "boolean"),
        limit = observation(item.limit, "C_Item.GetItemUniquenessByID", "count"),
        category = observation(item.category, "C_Item.GetItemUniquenessByID", "categoryID"),
    }
    if
        item.statData.weaponDps
        and item.statData.weaponDps.source == "C_Item.GetItemStats"
        and item.statData.weaponDps.state == "known"
        and item.tooltipDps
        and item.tooltipDps.state == "known"
        and not item.dpsDisagreement
    then
        item.metadata.dpsAgreement.value, item.metadata.dpsAgreement.state = true, "known"
    end
    if
        (not bagKind and not item.itemLevel)
        or requirementsState ~= "known"
        or item.skillConflict
        or weaponState == "missing"
        or (not item.weapon and item.statData.weaponDps ~= nil)
    then
        item.partial = true
    end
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
    local spellRead, itemSpell, spellID = pcall(items.GetItemSpell or error, variantLink)
    itemSpell = spellRead and platform:plain(itemSpell) or nil
    spellID = spellRead and platform:plain(spellID)
    valueEffects(platform, item, itemSpell and addon.Profile.id(spellID) or nil)
    if itemSpell then
        local hasTrigger = false
        for _, effect in ipairs(item.effects) do
            hasTrigger = hasTrigger or effect.kind == "trigger"
        end
        if not hasTrigger then
            item.partial = true
            if #item.effects < 12 then
                item.effects[#item.effects + 1] = {
                    kind = "trigger",
                    text = addon.Profile.validText(itemSpell, 240) and itemSpell or "?",
                    source = "C_Item.GetItemSpell",
                }
            else
                item.triggerOverflow = true
            end
        end
    end
    return item
end

local function eligibility(value, state, source)
    local data = observation(value, source, "boolean", state)
    data.scope = "itemUseBeforeLoadout"
    return value, data
end

function Reader.player(platform, item, level)
    local player = platform.api.C_PlayerInfo
    -- A saved answer of this character and level (ReadCache) stands for the read.
    local usable = item.savedUsable
    if usable == nil then
        usable = player and platform:read(player.CanUseItem, item.id)
    end
    local source = "C_PlayerInfo.CanUseItem + C_TooltipInfo.GetHyperlink + level"
    if item.minLevel and type(level) == "number" then
        local enough = level >= item.minLevel
        for _, requirement in ipairs(item.requirementLines or {}) do
            if requirement.level and requirement.met.state == "known" and requirement.met.value ~= enough then
                return eligibility(nil, "conflict", source)
            end
        end
        if not enough then
            return eligibility(false, "known", source)
        end
    end
    if usable == false or item.blocked then
        return eligibility(false, "known", source)
    end
    if
        usable ~= true
        or not item.minLevel
        or type(level) ~= "number"
        or not item.requirementsRead
        or item.requirementsUnknown
    then
        return eligibility(nil, "missing", source)
    end
    return eligibility(true, "known", source)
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
    local source = "profile skills / armor / equipment + item metadata"
    if item.minLevel and context.level and context.level < item.minLevel then
        return eligibility(false, "known", source)
    end
    if
        not item.minLevel
        or not context.level
        or not item.requirementsRead
        or item.requirementsUnknown
        or item.specialRequirement
        or item.unique == nil
        or (item.metadata and item.metadata.weapon and item.metadata.weapon.state == "missing")
    then
        return eligibility(nil, "missing", source)
    end
    if item.weapon then
        local skill = item.skill and context.skills and context.skills[item.skill]
        if skill and addon.isInteger(skill.rank, 0, 65535) then
            return eligibility(skill.rank > 0, "inferred", source)
        end
        return eligibility(nil, "missing", source)
    end
    local armor = platform.api.Enum and platform.api.Enum.ItemArmorSubclass
    if item.armor and armor and item.subclass == armor.Generic and item.invType ~= "INVTYPE_HOLDABLE" then
        return eligibility(true, "inferred", source)
    end
    if item.armor and armor and context.armor then
        for subclass, spell in pairs(addon.Profile.armorProficiencies) do
            if item.subclass == armor[subclass] and context.armor[spell] == true then
                return eligibility(true, "inferred", source)
            end
        end
    end
    for _, equipped in pairs(equipment) do
        if
            equipped
            and equipped.class == item.class
            and equipped.subclass == item.subclass
            and (not addon.Upgrade.isArmorSlot(item) or addon.Upgrade.isArmorSlot(equipped))
            and (item.invType ~= "INVTYPE_HOLDABLE" or equipped.invType == item.invType)
        then
            return eligibility(true, "inferred", source)
        end
    end
    return eligibility(nil, "missing", source)
end

-- Only the caller's current local hand may be sampled. Match the exact equipped
-- variant around the read; missing, restricted or malformed rows are not absence.
function Reader.temporary(platform, slot, equipped)
    local api = platform.api
    if not equipped or not equipped.identity then
        return "unknown"
    end
    local slots = api.Enum and api.Enum.WeaponSlot
    local slotID = slots
        and ((slot == "MainHandSlot" and slots.MainHand) or (slot == "SecondaryHandSlot" and slots.OffHand))
    local read = api.C_Item and api.C_Item.GetWeaponEnchantInfo
    if not addon.isInteger(slotID, 0, 64) or type(read) ~= "function" then
        return "unknown"
    end
    local paper = api.C_PaperDollInfo
    local index = paper and platform:read(paper.GetInventorySlotInfo, slot)
    if not addon.isInteger(index, 1, 64) then
        return "unknown"
    end
    local function matches()
        local nativeID = platform:read(api.GetInventoryItemID, "player", index)
        local id, identity = addon.Order.item(platform:read(api.GetInventoryItemLink, "player", index))
        return nativeID == equipped.id and id == equipped.id and identity == equipped.identity
    end
    if not matches() then
        return "unknown"
    end
    local rows = platform:read(read, slotID)
    if type(rows) ~= "table" or not matches() then
        return "unknown"
    end
    local inactive, unknown = false, false
    for _, raw in pairs(rows) do
        local row = platform:plain(raw)
        local flag = type(row) == "table" and platform:plain(row.hasEnchant)
        if flag == true then
            return "active"
        elseif type(row) == "table" and flag == false then
            inactive = true
        else
            unknown = true
        end
    end
    return inactive and not unknown and "inactive" or "unknown"
end
