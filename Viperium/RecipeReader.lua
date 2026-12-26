local _, addon = ...
local RecipeReader = {}
addon.RecipeReader = RecipeReader

local textField, traitID = addon.Profile.validText, addon.Profile.id

local guardianQuantities = { [4234] = 4, [4236] = 1, [4291] = 1 }

function RecipeReader.guardianMaterials(slots)
    if type(slots) ~= "table" or #slots ~= 3 then
        return false
    end
    local seen = {}
    for _, slot in ipairs(slots) do
        local options = type(slot) == "table" and slot.options
        local item = type(options) == "table" and #options == 1 and options[1]
        if
            type(item) ~= "table"
            or item.currency
            or not traitID(item.id)
            or not guardianQuantities[item.id]
            or slot.quantity ~= guardianQuantities[item.id]
            or seen[item.id]
        then
            return false
        end
        seen[item.id] = true
    end
    return true
end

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

--- The profession a recipe belongs to, or nil when the client does not name one
--- of those whose windows are read.
function RecipeReader.professionOf(platform, id)
    local trades = platform.api.C_TradeSkillUI
    local info = trades and id and platform:read(trades.GetProfessionInfoByRecipeID, id)
    local skill = professionIdentity(platform, info)
    return addon.TrainerRecipes[skill or 0] and skill or nil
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
    local observedRequirements = {}
    local slots = platform:plain(schematic.reagentSlotSchematics)
    local materialsKnown = type(slots) == "table" and #slots <= 20
    if type(slots) == "table" and #slots <= 20 then
        for _, raw in ipairs(slots) do
            local slot = platform:plain(raw)
            local required = type(slot) == "table" and platform:plain(slot.required)
            if required == true then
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
                    else
                        materialsKnown = false
                    end
                else
                    materialsKnown = false
                end
            elseif type(slot) ~= "table" or required ~= false then
                materialsKnown = false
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
                    local met = platform:plain(requirement.met)
                    local observed = { category = category, name = text }
                    if type(met) == "boolean" then
                        observed.met = met
                    end
                    observedRequirements[#observedRequirements + 1] = observed
                else
                    requirementsKnown = false
                end
            else
                requirementsKnown = false
            end
        end
    end
    -- Enchants target an item instead of producing one (TradeskillRecipeType.Enchant).
    local kinds = platform.api.Enum and platform.api.Enum.TradeskillRecipeType
    local enchant = platform:plain(schematic.recipeType) == (kinds and kinds.Enchant or 3)
    local item = traitID(platform:plain(schematic.outputItemID))
    return {
        item = item,
        enchant = (enchant and not item) or nil,
        minimum = minimum,
        maximum = maximum,
        materials = next(materials) and materials or nil,
        requirements = next(requirements) and requirements or nil,
        requirementsKnown = requirementsKnown or nil,
    },
        materialsKnown and materials or nil,
        {
            listKnown = requirementsKnown,
            values = observedRequirements,
        }
end

-- A guard that the build does not export cannot describe a linked, guild or NPC
-- pane, so its absence counts as false. An exported guard must answer false.
local function denies(platform, method)
    return method == nil or platform:read(method) == false
end

local function ownedProfession(platform, trades)
    if
        not trades
        or platform:read(trades.IsTradeSkillReady) ~= true
        or not denies(platform, trades.IsTradeSkillLinked)
        or not denies(platform, trades.IsTradeSkillGuild)
        or not denies(platform, trades.IsTradeSkillGuildMember)
        or not denies(platform, trades.IsNPCCrafting)
    then
        return nil
    end
    local skill, profession = professionIdentity(platform, platform:read(trades.GetChildProfessionInfo))
    if skill and profession then
        return skill, profession
    end
    return professionIdentity(platform, platform:read(trades.GetBaseProfessionInfo))
end

function RecipeReader.learnedState(platform, skill, id)
    local trades = platform.api.C_TradeSkillUI
    if ownedProfession(platform, trades) ~= skill then
        return nil
    end
    local info = platform:read(trades.GetRecipeInfo, id)
    local owner = professionIdentity(platform, platform:read(trades.GetProfessionInfoByRecipeID, id))
    if type(info) == "table" and owner == skill then
        local learned = platform:plain(info.learned)
        if type(learned) == "boolean" then
            return learned
        end
    end
end

--- A recipe as the client describes it, learned or not, in the shape of a
--- profession reading; nil when it does not know it.
function RecipeReader.describe(platform, id)
    local trades = platform.api.C_TradeSkillUI
    local info = trades and platform:read(trades.GetRecipeInfo, id)
    local output, materials, observation
    if trades then
        output, materials, observation = recipeOutput(platform, id)
    end
    if not output then
        return nil
    end
    info = type(info) == "table" and info or {}
    local name = platform:plain(info.name)
    if not textField(name, 160) then
        local spells = platform.api.C_Spell
        name = spells and platform:read(spells.GetSpellName, id)
    end
    return {
        id = id,
        name = textField(name, 160) and name or nil,
        grey = platform:plain(info.maxTrivialLevel),
        gains = platform:plain(info.numSkillUps),
        item = output.item,
        outputMinimum = output.minimum,
        outputMaximum = output.maximum,
        materials = materials,
        requirementObservation = observation,
        gates = output.requirementsKnown and (next(output.requirements or {}) and "gated" or "clear")
            or "unknown",
    }
end

function RecipeReader.scan(platform, observedAt, previous, observe)
    local trades = platform.api.C_TradeSkillUI
    local skill, profession = ownedProfession(platform, trades)
    local ids = skill and profession and platform:read(trades.GetAllRecipeIDs)
    if type(ids) ~= "table" or #ids < 1 or #ids > 1024 then
        return nil
    end
    local new, progression = {}, observe and {}
    local enum = platform.api.Enum and platform.api.Enum.TradeskillRelativeDifficulty
    local difficulties = enum
            and {
                [enum.Optimal or 0] = "optimal",
                [enum.Medium or 1] = "medium",
                [enum.Easy or 2] = "easy",
            }
        or { [0] = "optimal", [1] = "medium", [2] = "easy" }
    local older = type(previous) == "table" and previous[skill]
    for index = 1, #ids do
        addon.breathe()
        local id = traitID(platform:plain(ids[index]))
        local info = id and platform:read(trades.GetRecipeInfo, id)
        if type(info) == "table" and platform:plain(info.learned) == true then
            local owner = professionIdentity(platform, platform:read(trades.GetProfessionInfoByRecipeID, id))
            local name = platform:plain(info.name)
            if owner == skill and textField(name, 160) then
                local known = type(older) == "table" and type(older.values) == "table" and older.values[id]
                local output, materials, requirementObservation = recipeOutput(platform, id)
                if id == 7156 and not RecipeReader.guardianMaterials(materials) then
                    materials = nil
                end
                if progression then
                    local difficulty = difficulties[platform:plain(info.relativeDifficulty)]
                    local canSkillUp, disabled =
                        platform:plain(info.canSkillUp), platform:plain(info.disabled)
                    -- Capture learned, skill-neutral conversions separately from rank advice.
                    local conversion = skill == 165
                        and (id == 22331 and "ruggedConversion" or id == 2881 and "lightConversion")
                    if
                        conversion
                        and canSkillUp == false
                        and disabled == false
                        and output
                        and output.requirementsKnown
                        and not next(output.requirements or {})
                    then
                        progression[conversion] = {
                            id = id,
                            item = output.item,
                            outputMinimum = output.minimum,
                            outputMaximum = output.maximum,
                            materials = materials,
                            conversionOnly = true,
                        }
                    elseif difficulty and canSkillUp ~= false and disabled ~= true then
                        progression[#progression + 1] = {
                            id = id,
                            name = name,
                            difficulty = difficulty,
                            -- The rank that turns it grey, and the points of
                            -- one successful craft.
                            grey = platform:plain(info.maxTrivialLevel),
                            gains = platform:plain(info.numSkillUps),
                            item = output and output.item,
                            outputMinimum = output and output.minimum,
                            outputMaximum = output and output.maximum,
                            materials = materials,
                            requirementObservation = requirementObservation,
                            requirementsObservedAt = requirementObservation and observedAt or nil,
                            -- Keep the stricter evidence separate from legacy suggestions.
                            skillUpConfirmed = canSkillUp == true and disabled == false,
                            gates = output
                                    and output.requirementsKnown
                                    and (next(output.requirements or {}) and "gated" or "clear")
                                or "unknown",
                        }
                    end
                end
                output = output or (type(known) == "table" and known.output) or nil
                if output and type(known) == "table" and known.output and output ~= known.output then
                    -- Keep the previous schematic when the current read is partial.
                    -- The progression observer above only receives current, complete materials.
                    if
                        (materials == nil or output.materials == nil)
                        and (not output.item or output.item == known.output.item)
                    then
                        output.materials = known.output.materials or output.materials
                    end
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
    local finalSkill, finalProfession = ownedProfession(platform, trades)
    if finalSkill ~= skill or finalProfession ~= profession then
        return nil
    end
    groups[skill] = { name = profession, values = new }
    if observe then
        observe(skill, progression)
    end
    return groups
end
