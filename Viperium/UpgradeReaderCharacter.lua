local _, addon = ...
-- What the client says of the character: rating conversions, hit and defense,
-- who may use an item, whether a weapon has a temporary enchant.
local Reader = addon.UpgradeReader
local numeric, observation = Reader.numeric, Reader.observation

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
