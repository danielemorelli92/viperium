local _, addon = ...
-- The recipe that an item teaches, from its tooltip and its spell: profession, skill
-- and level that it asks for, and whether it can change hands.
local Reader = {}
addon.RecipeItemReader = Reader

local professionKeys = {
    Alchemy = 171,
    Blacksmithing = 164,
    Cooking = 185,
    Enchanting = 333,
    Engineering = 202,
    FirstAid = 129,
    Fishing = 356,
    Inscription = 773,
    Jewelcrafting = 755,
    Leatherworking = 165,
    Tailoring = 197,
}

local id = addon.Profile.id

local primary = {
    [164] = true,
    [165] = true,
    [171] = true,
    [197] = true,
    [202] = true,
    [333] = true,
    [755] = true,
    [773] = true,
}

function Reader.primaryProfession(profession)
    return primary[profession] == true
end

function Reader.itemID(input)
    if type(input) ~= "string" or #input > 1024 then
        return nil
    end
    return id(tonumber(input:match("^%s*(%d+)%s*$") or input:match("|Hitem:(%d+)[:|]")))
end

local function requirementPattern(format)
    if type(format) ~= "string" or not format:find("%d", 1, true) then
        return nil
    end
    local pattern = format:gsub("%%s", "\001"):gsub("%%d", "\002")
    pattern = pattern:gsub("(%W)", "%%%1"):gsub("%%\001", ".-"):gsub("%%\002", "(%%d+)")
    return "^" .. pattern .. "$"
end

local function professionSpec(platform, line, label, profession)
    local specializations = addon.Profile.professionSpecializations
    local spell = id(platform:plain(line.spellID))
    if spell and specializations[spell] == profession then
        return spell
    end
    local api = platform.api
    local template = platform:plain(api.ITEM_REQ_SPECIALIZATION)
    if type(template) ~= "string" or type(label) ~= "string" or not api.C_Spell then
        return nil
    end
    for candidate, owner in pairs(specializations) do
        if owner == profession then
            local name = platform:read(api.C_Spell.GetSpellName, candidate)
            if addon.Profile.validText(name, 128) then
                local ok, text = pcall(string.format, template, name)
                if ok and text == label then
                    return candidate
                end
            end
        end
    end
end

local function requirement(platform, lines, profession)
    local api = platform.api
    local enum = api.Enum or {}
    local types, reasons = enum.TooltipDataLineType or {}, enum.TooltipDataUsageRequirementType or {}
    local pattern = requirementPattern(api.ITEM_MIN_SKILL)
    local levelPattern = requirementPattern(api.ITEM_MIN_LEVEL)
    local rank, level, extra, specialization
    for _, raw in ipairs(lines) do
        local line = platform:plain(raw)
        if type(line) == "table" then
            local label = platform:plain(line.leftText)
            if type(label) == "string" then
                label = label:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            end
            local parsed = type(label) == "string" and pattern and tonumber(label:match(pattern))
            local parsedLevel = type(label) == "string"
                and levelPattern
                and tonumber(label:match(levelPattern))
            if addon.isInteger(parsedLevel, 1, 255) then
                level = math.max(level or 0, parsedLevel)
            elseif addon.isInteger(parsed, 1, 65535) then
                extra = extra or (rank ~= nil and rank ~= parsed)
                rank = rank or parsed
            elseif types.UsageRequirement and platform:plain(line.type) == types.UsageRequirement then
                local reason = platform:plain(line.requirementType)
                if reasons.Specialization ~= nil and reason == reasons.Specialization then
                    local known = professionSpec(platform, line, label, profession)
                    if not known or (specialization and specialization ~= known) then
                        extra = true
                    else
                        specialization = known
                    end
                elseif reasons.NotAlreadyKnown == nil or reason ~= reasons.NotAlreadyKnown then
                    extra = true
                end
            end
        end
    end
    return rank, level, extra or specialization ~= nil, not extra and specialization or nil
end

local function taughtSpell(platform, lines)
    local types = platform.api.Enum and platform.api.Enum.TooltipDataLineType
    if not types or not types.ItemSpellTriggerLearn then
        return nil
    end
    local spell
    for _, raw in ipairs(lines) do
        local line = platform:plain(raw)
        if type(line) == "table" and platform:plain(line.type) == types.ItemSpellTriggerLearn then
            local link = platform:plain(line.leftText)
            local learned = id(platform:plain(line.spellID))
                or id(platform:plain(line.id))
                or (type(link) == "string" and id(tonumber(link:match("|Hspell:(%d+)[:|]"))))
            if not learned and type(platform:plain(line.args)) == "table" then
                for _, value in ipairs(platform:plain(line.args)) do
                    local arg = platform:plain(value)
                    if type(arg) == "table" and platform:plain(arg.field) == "spellID" then
                        learned = id(platform:plain(arg.intVal))
                    end
                end
            end
            if learned and spell and spell ~= learned then
                return nil
            end
            spell = spell or learned
        end
    end
    return spell
end

-- Returns "other" only when the item class is positively known.
function Reader.read(platform, item)
    local api = platform.api
    local items, enums = api.C_Item or {}, api.Enum or {}
    if type(items.GetItemInfoInstant) ~= "function" or not enums.ItemClass then
        return nil, "unresolved"
    end
    local ok, nativeID, _, _, _, _, class, subclass = pcall(items.GetItemInfoInstant, item)
    if
        not ok
        or platform:plain(nativeID) ~= item
        or not addon.isInteger(platform:plain(class), 0, 255)
        or not addon.isInteger(enums.ItemClass.Recipe, 0, 255)
    then
        return nil, "unresolved"
    end
    if platform:plain(class) ~= enums.ItemClass.Recipe then
        return nil, "other"
    end
    local profession
    for key, skill in pairs(professionKeys) do
        if
            addon.isInteger(platform:plain(subclass), 0, 255)
            and (enums.ItemRecipeSubclass or {})[key] == subclass
        then
            profession = skill
            break
        end
    end

    if platform:read(items.IsItemDataCachedByID, item) == false then
        platform:read(items.RequestLoadItemDataByID, item)
    end
    local tooltipAPI = api.C_TooltipInfo or {}
    local tooltip = platform:read(tooltipAPI.GetItemByID, item)
    local lines = type(tooltip) == "table" and platform:plain(tooltip.lines) or nil
    lines = type(lines) == "table" and lines or {}
    local spell = taughtSpell(platform, lines)
    if not spell and type(items.GetItemSpell) == "function" then
        local success, _, spellID = pcall(items.GetItemSpell, item)
        spell = success and id(platform:plain(spellID)) or nil
    end

    local skills = api.C_TradeSkillUI or {}
    local native = spell and platform:read(skills.GetProfessionInfoByRecipeID, spell)
    local owner = type(native) == "table"
        and (id(platform:plain(native.parentProfessionID)) or id(platform:plain(native.professionID)))
    if not owner or (profession and profession ~= owner) then
        return nil, "unresolved", profession
    end
    local name, _, bind = addon.DeliveryReader.itemInfo(platform, item)
    name = name or platform:read(items.GetItemNameByID, item)
    local transferable, kinds = nil, enums.ItemBind
    if kinds and type(bind) == "number" then
        transferable = bind == kinds.None or bind == kinds.OnEquip or bind == kinds.OnUse
    end
    local professionName = platform:plain(native.parentProfessionName)
    if not addon.Profile.validText(professionName, 128) then
        professionName = platform:plain(native.professionName)
    end
    local rank, level, extra, specialization = requirement(platform, lines, owner)
    return {
        item = item,
        spell = spell,
        profession = owner,
        professionName = addon.Profile.validText(professionName, 128) and professionName or nil,
        name = addon.Profile.validText(name, 160) and name or nil,
        transferable = transferable,
        rank = rank,
        level = level,
        restricted = extra == true,
        specialization = specialization,
    }
end

function Reader.learned(platform, spell)
    local api = platform.api
    local info = platform:read((api.C_TradeSkillUI or {}).GetRecipeInfo, spell)
    local learned
    if type(info) == "table" then
        learned = platform:plain(info.learned)
    end
    if learned == true or platform:read((api.C_SpellBook or {}).IsSpellKnown, spell) == true then
        return true
    end
    if learned == false then
        return false
    end
end
