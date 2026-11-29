local _, addon = ...
local RecipeReader = {}
addon.RecipeReader = RecipeReader

local textField, traitID = addon.Profile.validText, addon.Profile.id

local function professionIdentity(platform, record)
    if type(record) == "table" then
        local parent = traitID(platform:plain(record.parentProfessionID))
        local skill = parent or traitID(platform:plain(record.professionID))
        local name = parent and platform:plain(record.parentProfessionName)
        if not textField(name, 128) then
            name = platform:plain(record.professionName)
        end
        return skill, textField(name, 128) and name or nil
    end
end

local function recipeOutput(platform, id)
    local schematic = platform:read(platform.api.C_TradeSkillUI.GetRecipeSchematic, id, false)
    if type(schematic) ~= "table" or platform:plain(schematic.recipeID) ~= id then
        return nil
    end
    local minimum = platform:plain(schematic.quantityMin)
    local maximum = platform:plain(schematic.quantityMax)
    if not addon.isInteger(minimum, 0, 65535) or not addon.isInteger(maximum, minimum, 65535) then
        return nil
    end
    local materials, requirements = {}, {}
    local slots = platform:plain(schematic.reagentSlotSchematics)
    if type(slots) == "table" and #slots <= 20 then
        for _, raw in ipairs(slots) do
            local slot = platform:plain(raw)
            if type(slot) == "table" and platform:plain(slot.required) == true then
                local quantity, reagents =
                    platform:plain(slot.quantityRequired), platform:plain(slot.reagents)
                if addon.isInteger(quantity, 1, 65535) and type(reagents) == "table" and #reagents <= 16 then
                    local options = {}
                    for _, rawReagent in ipairs(reagents) do
                        local reagent = platform:plain(rawReagent)
                        if type(reagent) == "table" then
                            local item = traitID(platform:plain(reagent.itemID))
                            local currency = traitID(platform:plain(reagent.currencyID))
                            if item or currency then
                                options[#options + 1] = { id = item or currency, currency = item == nil }
                            end
                        end
                    end
                    if #options > 0 then
                        materials[#materials + 1] = { quantity = quantity, options = options }
                    end
                end
            end
        end
    end
    local native = platform:read(platform.api.C_TradeSkillUI.GetRecipeRequirements, id)
    local requirementsKnown = type(native) == "table" and #native <= 16
    if requirementsKnown then
        for _, raw in ipairs(native) do
            local requirement = platform:plain(raw)
            if type(requirement) == "table" then
                local category, text = platform:plain(requirement.type), platform:plain(requirement.name)
                if addon.isInteger(category, 0, 255) and textField(text, 96) then
                    requirements[#requirements + 1] = { category = category, name = text }
                else
                    requirementsKnown = false
                end
            else
                requirementsKnown = false
            end
        end
    end
    return {
        item = traitID(platform:plain(schematic.outputItemID)),
        minimum = minimum,
        maximum = maximum,
        materials = next(materials) and materials or nil,
        requirements = next(requirements) and requirements or nil,
        requirementsKnown = requirementsKnown or nil,
    }
end

function RecipeReader.scan(platform, observedAt, previous)
    local trades = platform.api.C_TradeSkillUI
    if
        not trades
        or platform:read(trades.IsTradeSkillReady) ~= true
        or platform:read(trades.IsTradeSkillLinked) ~= false
        or platform:read(trades.IsTradeSkillGuild) ~= false
        or platform:read(trades.IsTradeSkillGuildMember) ~= false
        or platform:read(trades.IsNPCCrafting) ~= false
    then
        return nil
    end
    local skill, profession = professionIdentity(platform, platform:read(trades.GetChildProfessionInfo))
    if not skill or not profession then
        skill, profession = professionIdentity(platform, platform:read(trades.GetBaseProfessionInfo))
    end
    local ids = skill and profession and platform:read(trades.GetAllRecipeIDs)
    if type(ids) ~= "table" or #ids < 1 or #ids > 1024 then
        return nil
    end
    local new = {}
    local older = type(previous) == "table" and previous[skill]
    for index = 1, #ids do
        local id = traitID(platform:plain(ids[index]))
        local info = id and platform:read(trades.GetRecipeInfo, id)
        if type(info) == "table" and platform:plain(info.learned) == true then
            local owner = professionIdentity(platform, platform:read(trades.GetProfessionInfoByRecipeID, id))
            local name = platform:plain(info.name)
            if owner == skill and textField(name, 160) then
                local known = type(older) == "table" and type(older.values) == "table" and older.values[id]
                local output = recipeOutput(platform, id) or (type(known) == "table" and known.output) or nil
                if output and type(known) == "table" and known.output and output ~= known.output then
                    output.materials = output.materials or known.output.materials
                    if not output.requirementsKnown then
                        output.requirements = output.requirements or known.output.requirements
                    end
                end
                new[id] = { name = name, observedAt = observedAt, output = output }
            end
        end
    end
    -- A filtered, empty, or partially loaded list cannot invalidate a previously learned recipe.
    if not next(new) then
        return nil
    end
    local groups = {}
    if type(previous) == "table" then
        for id, group in pairs(previous) do
            groups[id] = group
        end
    end
    if type(older) == "table" and type(older.values) == "table" then
        for id, item in pairs(older.values) do
            new[id] = new[id] or item
        end
    end
    local count = 0
    for _ in pairs(new) do
        count = count + 1
    end
    if count > 1024 then
        return nil
    end
    groups[skill] = { name = profession, values = new }
    return groups
end
