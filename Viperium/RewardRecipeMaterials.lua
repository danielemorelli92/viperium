local _, addon = ...
-- The model of the professions: which ones the character has, the documented
-- Leatherworking route, the recipes and materials of the routes.
local RecipeMaterials = {}
addon.RewardRecipeMaterials = RecipeMaterials

-- The facts are in ViperiumDB/RewardRecipeMaterialsData.lua.
local Data = addon.RewardRecipeMaterialsData
local leatherworking = Data.leatherworking
local leatherworkingAlternative = Data.leatherworkingAlternative
local leatherworkingYellow = Data.leatherworkingYellow
local cookingBands = Data.cookingBands
local leatherworkingPreviews = Data.leatherworkingPreviews
local guardianPreparation = Data.guardianPreparation
local leatherworkingEstimates = Data.leatherworkingEstimates
local leatherworkingMaterials = Data.leatherworkingMaterials
local firstAidBatches = Data.firstAidBatches

local SKILL, RECIPE, OUTPUT = 164, 9935, 7922
local REQUIRED = { [3859] = 14, [7966] = 1 }
local ORDER = { 3859, 7966 }

local function readableTradeList(api)
    if not api then
        return false
    end
    for _, key in ipairs({
        "IsTradeSkillReady",
        "IsTradeSkillLinked",
        "IsTradeSkillGuild",
        "IsTradeSkillGuildMember",
        "IsNPCCrafting",
        "GetAllRecipeIDs",
        "GetRecipeInfo",
        "GetProfessionInfoByRecipeID",
    }) do
        if type(api[key]) ~= "function" then
            return false
        end
    end
    return type(api.GetChildProfessionInfo) == "function" or type(api.GetBaseProfessionInfo) == "function"
end

function RecipeMaterials.canReadCrafts(platform, id)
    if id ~= 182 and id ~= 186 and id ~= 393 and id ~= 356 then
        return readableTradeList(platform.api.C_TradeSkillUI)
    end
    return false
end

local function matchesPilot(materials)
    if type(materials) ~= "table" or #materials ~= 2 then
        return false
    end
    local seen = {}
    for i = 1, 2 do
        local slot = materials[i]
        local option = type(slot) == "table" and slot.options and #slot.options == 1 and slot.options[1]
        local id = option and not option.currency and option.id
        if not id or not REQUIRED[id] or seen[id] or REQUIRED[id] ~= slot.quantity then
            return false
        end
        seen[id] = true
    end
    return true
end

--- The row of a profession in the professions of a profile, nil without it.
function RecipeMaterials.profession(professions, id)
    for _, row in ipairs(professions and professions.values or {}) do
        if row.id == id then
            return row
        end
    end
end

function RecipeMaterials.skills(profile)
    local professions = profile and profile.professions
    local observed = {}
    local advice = addon.ProfessionAdvice
    for _, row in ipairs(professions and professions.values or {}) do
        if advice.rankEntry(row.id) then
            observed[#observed + 1] = row
        end
    end
    -- Stable across refreshes; preserve the current smith-first landing.
    table.sort(observed, function(a, b)
        if a.id == SKILL or b.id == SKILL then
            return a.id == SKILL and b.id ~= SKILL
        end
        return a.id < b.id
    end)
    return observed
end

function RecipeMaterials.leatherworkingRecipe(band)
    return { id = band[2], name = band[3], source = band[4], pattern = band[5], npc = band[6] }
end

-- The documented rank where a Leatherworking recipe stops being orange.
function RecipeMaterials.orangeEnd(id)
    local alternative = leatherworkingAlternative[id]
    return leatherworkingYellow[id] or alternative and alternative.yellow or nil
end

function RecipeMaterials.leatherworkingRoute(skill, faction, inspected)
    if
        not skill
        or skill.id ~= 165
        or faction ~= "Horde"
        or not addon.isInteger(skill.maximum, 1, 300)
        or not addon.isInteger(skill.rank, 1, skill.maximum)
    then
        return nil
    end
    local current = #leatherworking
    while skill.rank < leatherworking[current][1] do
        current = current - 1
    end
    local index = inspected or current
    local band, nextBand = leatherworking[index], leatherworking[index + 1]
    if not band then
        return nil
    end
    local target = nextBand and nextBand[1] or 300
    local spell = band[2]
    local preview = leatherworkingPreviews[spell]
    return {
        current = current,
        index = index,
        last = #leatherworking,
        minimum = band[1],
        target = target,
        recipe = RecipeMaterials.leatherworkingRecipe(band),
        preview = preview,
        firstYellow = leatherworkingYellow[spell],
        materials = leatherworkingMaterials[spell] or (preview and preview.materials),
        estimate = leatherworkingEstimates[spell],
    }
end

function RecipeMaterials.leatherworkingPreparation(skill, current, selection, stock)
    local totals, steps = {}, {}
    local function add(band, first, last, materials)
        local start = math.max(skill.rank, first)
        if start >= last then
            return
        end
        local key = band[2] .. ":" .. first
        local step = { key = key, recipe = band[2], name = band[3], start = start, target = last }
        steps[#steps + 1] = step
        if not selection[key] then
            return
        end
        step.selected = true
        local finish = math.min(last, skill.maximum)
        if materials and finish > start then
            step.included = finish
            for _, reagent in ipairs(materials) do
                local id, quantity = unpack(reagent)
                totals[id] = (totals[id] or 0) + (finish - start) * quantity
            end
        end
        step.needsEstimate = not materials and finish > start
        step.needsRank = last > skill.maximum
    end
    for index = current, #leatherworking do
        local band, nextBand = leatherworking[index], leatherworking[index + 1]
        local spell, start = band[2], band[1]
        local target = nextBand and nextBand[1] or 300
        local orangeEnd = math.max(start, math.min(target, leatherworkingYellow[spell]))
        local catalogued = leatherworkingPreviews[spell]
        local materials = spell == 7156 and guardianPreparation or catalogued and catalogued.materials
        add(band, start, orangeEnd, materials)
        add(band, orangeEnd, target, nil)
    end
    local items = {}
    for item, total in pairs(totals) do
        local count = stock(item)
        local have = addon.isInteger(count, 0, 10000000) and count or nil
        items[#items + 1] =
            { id = item, total = total, have = have, missing = have and math.max(0, total - have) }
    end
    table.sort(items, function(a, b)
        return a.id < b.id
    end)
    return steps, items
end

-- Taught recipes of the guided routes by the name a trainer lists them with
-- (the client's language, or English), and the patterns sold by vendors.
function RecipeMaterials.trainerRecipes(platform)
    local spell = platform.api.C_Spell
    local names, taught = {}, addon.ProfessionRoutes.learnable()
    for _, band in ipairs(leatherworking) do
        if band[4] == "trainer" then
            taught[band[2]] = band[3]
        end
    end
    for id, english in pairs(addon.RecipeOffers and addon.RecipeOffers.names() or {}) do
        taught[id] = taught[id] or english
    end
    for id, english in pairs(taught) do
        local name = spell and platform:read(spell.GetSpellName, id)
        names[type(name) == "string" and name or english] = id
    end
    return names
end

--- The patterns of the Leatherworking guide, as ProfessionRoutes.patterns.
function RecipeMaterials.leatherworkingPatterns()
    local rows = {}
    for _, band in ipairs(leatherworking) do
        local preview = leatherworkingPreviews[band[2]]
        if band[5] and preview then
            local sold = band[4] == "vendor"
            rows[#rows + 1] = {
                skill = 165,
                pattern = band[5],
                spell = band[2],
                name = band[3],
                rank = preview.minimum,
                cost = sold and addon.ProfessionCosts.pattern(band[5]) or nil,
                place = sold and { npc = band[6], map = preview.map } or nil,
            }
        end
    end
    return rows
end

function RecipeMaterials.vendorPatterns()
    local _, ids = addon.ProfessionRoutes.learnable()
    for _, band in ipairs(leatherworking) do
        if band[4] == "vendor" then
            ids[band[5]] = true
        end
    end
    if addon.RecipeOffers then
        addon.RecipeOffers.patterns(ids)
    end
    return ids
end

-- Adds the materials of the Leatherworking, First Aid and Cooking guides to
-- `ids`, for the auction prices.
function RecipeMaterials.trackedMaterials(ids)
    for _, preview in pairs(leatherworkingPreviews) do
        ids[preview.item] = true
        for _, reagent in ipairs(preview.materials) do
            ids[reagent[1]] = true
        end
    end
    for _, materials in pairs(leatherworkingMaterials) do
        for _, reagent in ipairs(materials) do
            ids[reagent[1]] = true
        end
    end
    for _, batch in pairs(firstAidBatches) do
        ids[batch[3]] = true
    end
    for _, band in ipairs(cookingBands) do
        for _, id in ipairs(band[4]) do
            ids[id] = true
        end
    end
    for _, id in ipairs({ 2318, 2319, 4234, 4304, 8170 }) do
        ids[id] = true
    end
end

-- Pass only the current character's local profile. No profession/inventory
-- scan: use its existing observation plus two carried-item reads on demand.
function RecipeMaterials.blacksmith(profile, platform)
    local result = {
        professionID = SKILL,
        recipeID = RECIPE,
        outputItemID = OUTPUT,
        recipeState = "unknown",
        materialsState = "unknown",
        materials = {},
    }
    local professions = profile and profile.professions
    local skill = RecipeMaterials.profession(professions, SKILL)
    local learned, skillName = skill and true or nil, skill and skill.name
    if not learned and professions and professions.removed and professions.removed[SKILL] then
        learned = false
        result.recipeState = "missing"
    end
    local group = profile and profile.recipes and profile.recipes[SKILL]
    local row = learned and group and group.values and group.values[RECIPE]
    if not row then
        result.hint = addon.RewardEvidence.profession(
            false,
            learned,
            not group and readableTradeList(platform.api.C_TradeSkillUI),
            skillName
        )
        return result
    end
    result.recipeState = "known"

    local output = row.output
    if not output or output.item ~= OUTPUT or not matchesPilot(output.materials) then
        result.hint = addon.RewardEvidence.external()
        return result
    end

    local api = platform.api
    local readCount = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    local missing, unknown = false, false
    for _, id in ipairs(ORDER) do
        local item = { itemID = id, required = REQUIRED[id], state = "unknown" }
        local carried = platform:read(readCount, id, false)
        if addon.isInteger(carried, 0, 10000000) then
            item.missing = math.max(0, item.required - carried)
            item.state = item.missing > 0 and "missing" or "known"
            missing = missing or item.missing > 0
        else
            unknown = true
        end
        result.materials[#result.materials + 1] = item
    end
    result.materialsState = missing and "missing" or (unknown and "unknown" or "known")
    result.hasUnknownMaterials = unknown
    result.requirementsMet = output.requirementsKnown == true and not next(output.requirements or {})
    if unknown then
        result.hint = addon.RewardEvidence.profession(false)
    end
    -- Sufficient materials alone do not prove crafting is possible right now.
    return result
end
