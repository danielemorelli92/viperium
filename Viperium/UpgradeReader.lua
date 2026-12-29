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

-- A stat the client gives only in the text of the item (`fromText`).
local function tooltipStat(item, stat, value)
    if value ~= nil and not item.statData[stat] then
        item.statData[stat] = { value = value, state = "known", fromText = true }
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

-- What GetItemInfo answers, or nil while the client has not loaded the item.
local function readInfo(platform, query)
    local items = platform.api.C_Item
    if not items or type(items.GetItemInfo) ~= "function" then
        return nil
    end
    local ok, name, link, _, itemLevel, level, _, _, _, slot, _, _, class, subclass, bind, _, setID =
        pcall(items.GetItemInfo, query)
    name, link = platform:plain(name), platform:plain(link)
    if not ok or not name or not link then
        return nil
    end
    return {
        name = name,
        link = link,
        itemLevel = platform:plain(itemLevel),
        level = platform:plain(level),
        slot = platform:plain(slot),
        class = platform:plain(class),
        subclass = platform:plain(subclass),
        bind = platform:plain(bind),
        setID = platform:plain(setID),
        setSecret = platform.api.issecretvalue and platform.api.issecretvalue(setID),
    }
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

-- What the client said of one value. `state` is "known", "missing" (no answer)
-- or "conflict" (two answers, or one out of range); the last two have no value.
local function observation(value, state)
    return { value = value, state = state or (value == nil and "missing" or "known") }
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

-- A line with a requirement: the level apart, the others only as what they
-- leave open or forbid.
local function readRequirement(platform, item, line, kinds)
    local kind, met = platform:plain(line.requirementType), platform:plain(line.isRequirementMet)
    if kinds and kinds.Level ~= nil and kind == kinds.Level then
        if type(met) == "boolean" then
            item.levelMet = item.levelMet or {}
            item.levelMet[#item.levelMet + 1] = met
        end
        return
    end
    item.specialRequirement = true
    if met == false then
        item.blocked = true
    elseif met ~= true or type(kind) ~= "number" then
        item.requirementsUnknown = true
    end
end

-- A line with an enchant, an effect or a socket.
local function readEffect(item, types, kind, text)
    local effect, trigger
    if kind == types.ItemEnchantmentPermanent then
        effect = "enchant"
    elseif kind == types.ItemSpellTriggerOnUse then
        effect, trigger = "trigger", "onUse"
    elseif kind == types.ItemSpellTriggerOnProc then
        effect, trigger = "trigger", "onProc"
    elseif kind == types.ItemSpellTriggerOnEquip then
        effect, trigger = "trigger", "onEquip"
    elseif kind == types.GemSocket or kind == types.GemSocketEnchantment then
        effect = "socket"
    end
    -- An "Equip:" line whose amount is already a GetItemStats stat (Forever
    -- renders spell power, attack power and ratings this way) is that stat,
    -- not an extra effect.
    if not effect or (trigger == "onEquip" and coveredByStats(item, text)) then
        return
    end
    -- Triggers are weighed by `valueEffects`; enchants do not count.
    if effect == "socket" then
        item.partial = true
    end
    local description = addon.Profile.validText(text, 240) and text or nil
    if (description or trigger) and #item.effects < 12 then
        item.effects[#item.effects + 1] = { kind = effect, text = description or "?", trigger = trigger }
    elseif trigger then
        item.triggerOverflow, item.partial = true, true
    end
end

local function readCapacity(item, api, text)
    local capacity = Bag.capacity(text, api.CONTAINER_SLOTS)
    if not capacity then
        return
    end
    if item.capacity and item.capacity ~= capacity then
        item.capacity, item.capacityConflict = nil, true
    elseif not item.capacityConflict then
        item.capacity = capacity
    end
end

-- The damage per second and the speed, as the text of a weapon shows them.
local function readWeapon(item, api, left, right)
    local field = item.statData.weaponDps
    -- The line of an enchanted weapon may include the enchant.
    local dps = not (item.enchantIgnored and field) and amountIn(left, api.DPS_TEMPLATE)
    if dps and field and field.fromText and field.value ~= dps then
        field.value, field.state = nil, "conflict"
        item.stats.weaponDps, item.partial = nil, true
    elseif dps and field and field.state == "known" and field.value ~= dps then
        -- The display may be rounded; do not assume a conversion or replace the structured value.
        item.dpsDisagreement, item.partial = true, true
    elseif dps then
        tooltipStat(item, "weaponDps", dps)
    end
    local speed = amountIn(right, type(api.SPEED) == "string" and api.SPEED .. " %s")
    if speed and (speed == 0 or (item.speed and item.speed ~= speed)) then
        item.speed, item.speedConflict, item.partial = nil, true, true
    elseif speed and not item.speedConflict then
        item.speed = speed
    end
end

-- The amounts the client gives only in the text.
local function readAmounts(item, api, left, right)
    if item.bagKind then
        readCapacity(item, api, left)
    end
    tooltipStat(item, "armor", amountIn(left, api.ARMOR_TEMPLATE))
    if item.invType == "INVTYPE_SHIELD" and type(api.SHIELD_BLOCK_TEMPLATE) == "string" then
        -- "%d Block": the shield's block value when GetItemStats has none.
        tooltipStat(item, "blockValue", amountIn(left, (api.SHIELD_BLOCK_TEMPLATE:gsub("%%d", "%%s"))))
    end
    if item.weapon then
        readWeapon(item, api, left, right)
    end
end

-- Reads the text of the item, and returns what it says of its copies and
-- whether it names the set of the item ("Name (2/5)").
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
    local copies, set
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
                readRequirement(platform, item, line, enum.TooltipDataUsageRequirementType)
            elseif kind == types.ErrorLine or kind == types.DisabledLine then
                item.blocked, item.specialRequirement = true, true
            else
                readEffect(item, types, kind, left)
            end
            readAmounts(item, api, left, right)
            set = set or type(left) == "string" and left:find("%(%d+/%d+%)%s*$") ~= nil
            copies = copies ~= "group" and uniqueLine(left, api) or copies
        end
    end
    return item.tooltipComplete and copies or nil, set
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
                    data[stat] = { value = value, state = "known" }
                elseif field.value ~= value then
                    field.state, field.value = "conflict", nil
                    if issues then
                        issues.alias_conflict = true
                    end
                end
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
    local info = readInfo(platform, bare)
    local _, identity = addon.Order.item(info and info.link)
    if identity ~= bare then
        item.enchantDelta = observation(nil, identity and "conflict" or "missing")
        return
    end
    if not addon.isInteger(info.itemLevel, 0, 100000) or item.itemLevel == nil then
        item.enchantDelta = observation(nil, "missing")
        return
    end
    if info.itemLevel ~= item.itemLevel then
        item.enchantDelta = observation(nil, "conflict")
        return
    end
    if not base or basePartial or item.partialStats then
        item.enchantDelta = observation(nil, "missing")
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
    item.enchantDelta = observation(deltas, incomplete and "missing" or "known")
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
        item.permanentEnchant = observation(nil, "missing")
        item.partial = true
        return
    end
    item.permanentEnchant = observation(enchantID)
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

-- The skill line of the weapon, by its subclass.
local function readSkill(item, enum)
    for key, skill in pairs(weaponSkills) do
        if enum.ItemWeaponSubclass and enum.ItemWeaponSubclass[key] == item.subclass then
            if item.skill and item.skill ~= skill then
                item.skill, item.skillConflict = nil, true
            elseif not item.skillConflict then
                item.skill = skill
            end
        end
    end
end

-- The spell of the item, and what its effects are worth. A spell none of the
-- lines speaks of is an effect nobody can weigh.
local function readSpell(platform, item)
    local ok, name, spell = pcall(platform.api.C_Item.GetItemSpell or error, item.link)
    name = ok and platform:plain(name) or nil
    valueEffects(platform, item, name and addon.Profile.id(platform:plain(spell)) or nil)
    if not name then
        return
    end
    for _, effect in ipairs(item.effects) do
        if effect.kind == "trigger" then
            return
        end
    end
    item.partial = true
    if #item.effects < 12 then
        local text = addon.Profile.validText(name, 240) and name or "?"
        item.effects[#item.effects + 1] = { kind = "trigger", text = text }
    else
        item.triggerOverflow = true
    end
end

-- The variant (`item:...`) the client answers with, or nil while the answer
-- lacks something or is about another item.
local function answeredVariant(info, id, variant)
    if
        not info
        or not addon.isInteger(info.class, 0, 255)
        or not addon.isInteger(info.subclass, 0, 255)
        or not addon.isInteger(info.level, 0, 255)
        or type(info.slot) ~= "string"
    then
        return nil
    end
    local returnedID, returned = addon.Order.item(info.link)
    if returnedID ~= id or (variant and returned ~= variant) then
        return nil
    end
    return returned
end

-- "known" also for an item outside any set: GetItemInfo gives no setID, and a
-- complete text without a "Name (n/m)" line confirms it.
local function setState(item, secret, named)
    if secret then
        return "missing"
    elseif item.setIdentityUnknown then
        return "conflict"
    end
    return (item.setID or (item.tooltipComplete and not named)) and "known" or "missing"
end

--- What the client knows of an item (an ID or a link), or nil and the reason
--- as an error key; "upgradeLoading" brings the ID too. `partial` marks a read
--- with something missing, doubtful or not understood.
function Reader.item(platform, input)
    local id, variant = addon.Order.item(input)
    if not id then
        return nil, "upgradeInput"
    end
    local info = readInfo(platform, variant and input or id)
    local identity = answeredVariant(info, id, variant)
    if not identity then
        return nil, "upgradeLoading", id
    end
    local enum = platform.api.Enum or {}
    local bagKind = Bag.kind(enum, info.class, info.subclass, info.slot)
    if not bagKind and not addon.Upgrade.slotOptions(info.slot) then
        return nil, "upgradeUnsupported"
    end
    local link = info.link
    if variant and not link:find("|Hitem:", 1, true) and input:find("|Hitem:", 1, true) then
        link = input
    end
    local stats, statData, partial, issues = {}, {}, nil, nil
    if not bagKind then
        stats, partial, statData, issues = itemStats(platform, link)
        if not stats then
            return nil, "upgradeLoading", id
        end
    end
    local classes, bindTypes, bind = enum.ItemClass or {}, enum.ItemBind or {}, info.bind
    local setID = addon.Profile.id(info.setID)
    local item = {
        id = id,
        name = info.name,
        link = link,
        identity = identity,
        invType = info.slot,
        class = info.class,
        subclass = info.subclass,
        minLevel = info.level,
        itemLevel = addon.isInteger(info.itemLevel, 0, 100000) and info.itemLevel or nil,
        stats = stats,
        statData = statData,
        effects = {},
        bagKind = bagKind,
        setID = setID,
        setIdentityUnknown = not not (info.setSecret or (info.setID ~= nil and not setID)),
        weapon = info.class == classes.Weapon,
        weaponUnknown = type(classes.Weapon) ~= "number" or nil,
        armor = info.class == classes.Armor,
        transferable = type(bind) == "number"
            and (bind == bindTypes.None or bind == bindTypes.OnEquip or bind == bindTypes.OnUse),
        partial = partial,
        partialStats = partial,
        statProjectionIssues = issues,
    }
    if not bagKind then
        readEnhancements(platform, item, stats)
    end
    local copies, named = readTooltip(platform, link, item)
    if item.permanentEnchant and item.permanentEnchant.value == 0 then
        for _, effect in ipairs(item.effects) do
            if effect.kind == "enchant" then
                item.permanentEnchant, item.partial = observation(nil, "conflict"), true
            end
        end
    end
    readUnique(platform, item, copies)
    if item.weapon then
        readSkill(item, enum)
    end
    item.setState = setState(item, info.setSecret, named)
    if
        (not bagKind and not item.itemLevel)
        or not item.requirementsRead
        or item.requirementsUnknown
        or item.skillConflict
        or item.weaponUnknown
        or (not item.weapon and item.statData.weaponDps ~= nil)
    then
        item.partial = true
    end
    if bagKind then
        item.family = platform:read(platform.api.C_Item.GetItemFamily, item.link)
        if not item.requirementsRead or item.family == nil then
            return nil, "upgradeLoading", id
        end
        return item
    end
    if (item.weapon and not item.stats.weaponDps) or item.unique == nil then
        item.partial = true
    end
    readSpell(platform, item)
    return item
end

-- Whether the player can use the item: the answer, and how it is known.
function Reader.player(platform, item, level)
    local player = platform.api.C_PlayerInfo
    -- A saved answer of this character and level (ReadCache) stands for the read.
    local usable = item.savedUsable
    if usable == nil then
        usable = player and platform:read(player.CanUseItem, item.id)
    end
    if item.minLevel and type(level) == "number" then
        local enough = level >= item.minLevel
        for _, met in ipairs(item.levelMet or {}) do
            if met ~= enough then
                return nil, observation(nil, "conflict")
            end
        end
        if not enough then
            return false, observation(false)
        end
    end
    if usable == false or item.blocked then
        return false, observation(false)
    end
    if
        usable ~= true
        or not item.minLevel
        or type(level) ~= "number"
        or not item.requirementsRead
        or item.requirementsUnknown
    then
        return nil, observation(nil)
    end
    return true, observation(true)
end

-- The same for another member, from what the profile tells: "inferred" from
-- the skills, the armor and the pieces the member wears.
function Reader.member(platform, item, equipment, context)
    local function inferred(value)
        return value, observation(value, "inferred")
    end
    if item.minLevel and context.level and context.level < item.minLevel then
        return false, observation(false)
    end
    if
        not item.minLevel
        or not context.level
        or not item.requirementsRead
        or item.requirementsUnknown
        or item.specialRequirement
        or item.unique == nil
        or item.weaponUnknown
    then
        return nil, observation(nil)
    end
    if item.weapon then
        local skill = item.skill and context.skills and context.skills[item.skill]
        if skill and addon.isInteger(skill.rank, 0, 65535) then
            return inferred(skill.rank > 0)
        end
        return nil, observation(nil)
    end
    local armor = platform.api.Enum and platform.api.Enum.ItemArmorSubclass
    if item.armor and armor and item.subclass == armor.Generic and item.invType ~= "INVTYPE_HOLDABLE" then
        return inferred(true)
    end
    if item.armor and armor and context.armor then
        for subclass, spell in pairs(addon.Profile.armorProficiencies) do
            if item.subclass == armor[subclass] and context.armor[spell] == true then
                return inferred(true)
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
            return inferred(true)
        end
    end
    return nil, observation(nil)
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
