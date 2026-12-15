local _, addon = ...
local RecipeMaterials = {}
addon.RewardRecipeMaterials = RecipeMaterials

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

local function profession(professions, id)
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

function RecipeMaterials.progress(profile, faction, level, id)
    id = id or SKILL
    local professions = profile and profile.professions
    local skill = profession(professions, id)
    if not skill then
        if professions and professions.removed and professions.removed[id] then
            return { state = "unlearned" }
        end
        return { state = "unobserved" }
    end
    local advice = addon.ProfessionAdvice
    local entry = advice.rankEntry(id)
    local result = { skill = skill, state = "unsupported" }
    if entry and skill.maximum == entry.cap and skill.rank == entry.cap then
        result.state = "complete"
    else
        local route = advice.rankRoute(id, skill.maximum, faction)
        if route then
            result.source, result.target = route.source, route.target
            result.map, result.trainer = route.source.map, route.source.npc
            result.book = route.action == "book" and route.source or nil
            if skill.rank < route.minimum then
                result.state, result.requirement = "skill", route.minimum
            elseif route.level and not addon.SignalModel.level(level) then
                result.state = "levelUnknown"
            elseif route.level and level < route.level then
                result.state, result.requirement = "level", route.level
            else
                result.state, result.levelUnverified = route.action, route.levelUnverified
            end
        end
    end
    return result
end

local tiers = { optimal = 3, medium = 2, easy = 1 }
local stockEvidence = { covered = 3, short = 2, unknown = 1 }

-- This checks one craft, not a series or a guaranteed skill point. Bound
-- both rows and distinct item count reads; no scan of bags or recipe panels.
function RecipeMaterials.nextPoints(skill, capture, stock)
    if not skill or skill.rank >= skill.maximum then
        return nil
    end
    local result = { target = math.min(skill.rank + 5, skill.maximum), state = "uncaptured" }
    if not capture or capture.rank ~= skill.rank or capture.maximum ~= skill.maximum then
        return result
    end
    local gated, counts, reads = false, {}, 0
    local function materialState(slots)
        if not slots or #slots > 6 then
            return "unknown"
        end
        local totals = {}
        local ids = {}
        for _, slot in ipairs(slots) do
            local reagent = slot.options and #slot.options == 1 and slot.options[1]
            if not reagent or reagent.currency or not addon.Profile.id(reagent.id) then
                return "unknown"
            end
            if totals[reagent.id] == nil then
                ids[#ids + 1] = reagent.id
            end
            totals[reagent.id] = (totals[reagent.id] or 0) + slot.quantity
        end
        local unknown, shortages = false, nil
        for _, id in ipairs(ids) do
            if counts[id] == nil and reads < 12 then
                reads = reads + 1
                local count = stock(id)
                counts[id] = addon.isInteger(count, 0, 10000000) and count or false
            end
            local count = counts[id]
            unknown = unknown or not count
            if count and count < totals[id] then
                shortages = shortages or {}
                shortages[id] = totals[id] - count
            end
        end
        return shortages and "short" or unknown and "unknown" or "covered", shortages, unknown, totals
    end
    local bestTier, bestStock, bestTotals = 0, 0, nil
    local rows = capture.recipes or {}
    for i = 1, math.min(24, #rows) do
        local recipe = rows[i]
        local tier = tiers[recipe.difficulty]
        if recipe.skillUpConfirmed and recipe.gates == "gated" then
            gated = true
        elseif recipe.skillUpConfirmed and recipe.gates == "clear" and tier and tier >= bestTier then
            local materials, shortages, stockIncomplete, totals = materialState(recipe.materials)
            local evidence = stockEvidence[materials]
            if
                tier > bestTier
                or evidence > bestStock
                or (evidence == bestStock and recipe.id < result.recipe.id)
            then
                result.recipe, result.state, result.shortages = recipe, materials, shortages
                result.stockIncomplete = stockIncomplete
                bestTier, bestStock, bestTotals = tier, evidence, totals
            end
        end
    end
    if not result.recipe then
        result.state = gated and "gated" or "unconfirmed"
    end
    if skill.id == 165 and bestTotals then
        result.leatherworkingStock = {
            thick = bestTotals[4304] and { have = counts[4304] or nil, need = bestTotals[4304] },
            silken = bestTotals[4291] and { have = counts[4291] or nil, need = bestTotals[4291] },
        }
    end
    return result
end

function RecipeMaterials.thickLeatherFeralas(profile, faction, level)
    if faction == "Horde" then
        local skinning = profession(profile and profile.professions, 393)
        return addon.ProfessionAdvice.leatherFarmMaps(4304, skinning, level) == 1444
    end
    return false
end

-- Forever: repeat only the known missing reagents for the exact observed
-- recipe/output pair. Recipe requirements and quantities are never static here.
-- https://www.wowhead.com/forever/spell=2165/medium-armor-kit
-- https://db.icy-veins.com/wow-forever/npcs/3256 · https://foreverdb.net/npc/3482-tariqa
function RecipeMaterials.mediumKitSources(result, profile, faction)
    local recipe = result and result.recipe
    if
        faction ~= "Horde"
        or not recipe
        or result.state ~= "short"
        or recipe.id ~= 2165
        or recipe.item ~= 2313
    then
        return nil
    end
    local shortages = result.shortages or {}
    local skinning = profession(profile and profile.professions, 393)
    local leather = skinning and skinning.rank > 0 and shortages[2319] or nil
    return leather, shortages[2320]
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
    local skill = profession(professions, SKILL)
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
