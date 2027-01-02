local _, addon = ...
-- What comes next in a profession at a rank: the documented recipe, creature or
-- zone below the cap, the next rank at it. Fishing and Cooking also together.
local RecipeMaterials = addon.RewardRecipeMaterials
local profession, leatherworkingRecipe = RecipeMaterials.profession, RecipeMaterials.leatherworkingRecipe
local Data = addon.RewardRecipeMaterialsData
local leatherworking = Data.leatherworking
local skinningBands = Data.skinningBands
local firstAidBandageBands = Data.firstAidBandageBands
local artisanFirstAid = Data.artisanFirstAid
local cookingBands = Data.cookingBands
local combinedStages = Data.combinedStages

local FIRST_AID, LEATHERWORKING, COOKING, MINING, FISHING, SKINNING = 129, 165, 185, 186, 356, 393
-- The caps of the four ranks.
local caps = { [75] = true, [150] = true, [225] = true, [300] = true }

local function currentBand(bands, rank)
    for index = #bands, 1, -1 do
        if rank >= bands[index][1] then
            return bands[index]
        end
    end
end

-- Whether a recipe is among the saved ones of a profession.
local function observed(profile, id, recipe)
    local recipes = profile.recipes and profile.recipes[id]
    return recipes and recipes.values and recipes.values[recipe]
end

local function readable(skill)
    return addon.isInteger(skill.maximum, 1, 300) and addon.isInteger(skill.rank, 1, skill.maximum)
end

-- What the documented steps say below the cap, by profession. Each one fills
-- `result` and returns true, or leaves the answer to the next rank.
local practices = {}

practices[LEATHERWORKING] = function(result)
    local skill = result.skill
    if not readable(skill) then
        result.state = "observationUnknown"
        return true
    elseif skill.rank < skill.maximum then
        result.state = "craft"
        result.recipe = leatherworkingRecipe(currentBand(leatherworking, skill.rank))
        return true
    end
end

-- The creatures to skin at this rank. Too strong for the character: the
-- strongest it can handle, while skinning it can still give points.
local function skinningBand(rank, level)
    local target = currentBand(skinningBands, rank)
    if target[4] and addon.SignalModel.level(level) and level < target[4] then
        for index = #skinningBands, 1, -1 do
            local easier = skinningBands[index]
            if easier[4] and level >= easier[4] then
                local needs = easier[4] <= 20 and (easier[4] - 10) * 10 or easier[4] * 5
                return rank < needs + 75 and easier or target
            end
        end
    end
    return target
end

practices[SKINNING] = function(result, _, level)
    local skill = result.skill
    if not readable(skill) then
        result.state = "observationUnknown"
        return true
    elseif skill.rank >= skill.maximum then
        return
    end
    local target = skinningBand(skill.rank, level)
    result.state = "gather"
    result.map, result.npc = target[2], target[3]
    result.minimumLevel, result.maximumLevel = target[4], target[5]
    if result.minimumLevel and not addon.SignalModel.level(level) then
        result.state = "gatherLevelUnknown"
    elseif result.minimumLevel and level < result.minimumLevel then
        result.state, result.requirement = "gatherLevel", result.minimumLevel
    end
    return true
end

practices[FIRST_AID] = function(result, profile)
    local rank, maximum = result.skill.rank, result.skill.maximum
    if not caps[maximum] then
        return
    elseif maximum == 75 and addon.isInteger(rank, 1, 39) then
        result.state = "firstAidStarter"
        result.recipe = { id = 3275, name = "Linen Bandage" }
        return true
    elseif addon.isInteger(rank, 40, math.min(224, maximum - 1)) then
        local band = currentBand(firstAidBandageBands, rank)
        result.state = "firstAidStarter"
        result.recipe = {
            id = band[2],
            name = band[3],
            clothCount = band[4],
            cloth = band[5],
            pattern = not observed(profile, FIRST_AID, band[2]) and band[6] or nil,
        }
        if result.recipe.pattern then
            local vendor = addon.ProfessionAdvice.rankRoute(FIRST_AID, 150, "Horde").source
            result.map, result.trainer = vendor.map, vendor.npc
        end
        return true
    elseif maximum == 300 and addon.isInteger(rank, 225, 299) then
        local recipe = currentBand(artisanFirstAid, rank)
        result.state = "craft"
        result.recipe = { id = recipe[2], name = recipe[3], source = recipe[4] }
        if recipe[4] == "trainer" then
            local doctor = addon.ProfessionAdvice.rankRoute(FIRST_AID, 225, "Horde").source
            result.map, result.trainer = doctor.map, doctor.npc
        end
        return true
    end
end

practices[COOKING] = function(result, profile)
    local skill = result.skill
    if not caps[skill.maximum] or not addon.isInteger(skill.rank, 1, skill.maximum - 1) then
        return
    end
    local band = currentBand(cookingBands, skill.rank)
    local known = observed(profile, COOKING, band[2])
    result.state = "cookingPractice"
    result.recipe = {
        id = band[2],
        name = band[3],
        reagents = band[4],
        sourceHint = not known and band[5] or nil,
        pattern = not known and band[7] or nil,
    }
    result.map = not known and band[6] or nil
    return true
end

practices[FISHING] = function(result)
    local rank, maximum = result.skill.rank, result.skill.maximum
    if maximum == 300 and addon.isInteger(rank, 225, 299) then
        result.state, result.map = "fishingPractice", 1445
        return true
    elseif addon.isInteger(maximum, 2, 300) and addon.isInteger(rank, 1, 224) and rank < maximum then
        -- Waters for the meantime: the next rank is said all the same.
        result.fishingHint = rank < 75 and "rewardFishingStarterPractice"
            or rank < 150 and "rewardFishingCityPractice"
            or "rewardFishingExpertPractice"
    end
end

local function miningPractice(result, faction)
    if not readable(result.skill) then
        result.state = "miningUnknown"
        return true
    end
    local hint = addon.ProfessionAdvice.miningRoute(result.skill, faction)
    if hint then
        result.state, result.miningHint = "miningGather", hint
        return true
    end
end

-- The step of the five crafting professions with a leveling route.
local function routeStep(result, faction)
    local routes, skill = addon.ProfessionRoutes, result.skill
    local step = routes and routes.available(skill, faction) and routes.step(skill, faction)
    if step and skill.rank < skill.maximum then
        result.state = step.disenchant and "disenchant" or "craft"
        result.recipe, result.route = step.recipe, step
        return true
    end
end

-- The next rank: who teaches it, or what it still asks for.
local function nextRank(result, faction, level)
    local skill, advice = result.skill, addon.ProfessionAdvice
    local entry = advice.rankEntry(skill.id)
    if entry and skill.maximum == entry.cap and skill.rank == entry.cap then
        result.state = "complete"
        return
    end
    local route = advice.rankRoute(skill.id, skill.maximum, faction)
    if not route then
        return
    end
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

--- What a profession asks for now: { skill, state, recipe, map, ... }. Without
--- documented steps for this rank it is the next rank.
function RecipeMaterials.progress(profile, faction, level, id)
    local professions = profile and profile.professions
    local skill = profession(professions, id)
    if not skill then
        local removed = professions and professions.removed and professions.removed[id]
        return { state = removed and "unlearned" or "unobserved" }
    end
    local result = { skill = skill, state = "unsupported" }
    local practice = faction == "Horde" and practices[id]
    if
        not (practice and practice(result, profile, level))
        and not routeStep(result, faction)
        and not (id == MINING and miningPractice(result, faction))
    then
        nextRank(result, faction, level)
    end
    return result
end

-- Each supported recipe uses one of its linked fish per craft. Use full-route
-- estimates only at their documented start, otherwise stop at the first yellow.
local function combinedCraft(stage, cooking, have)
    local batch = stage.batch
    local estimated = batch.count ~= nil and cooking.rank == stage.minimum and cooking.maximum >= batch.target
    local target = estimated and batch.target or math.min(cooking.maximum, stage.difficulty[2])
    if (stage.spell == 7751 and not estimated) or cooking.rank >= target then
        return nil
    end
    return {
        recipe = { id = stage.spell, name = batch.name },
        target = target,
        craftCount = estimated and batch.count or target - cooking.rank,
        estimatedCraftCount = estimated,
        reagents = { { id = stage.raw, need = 1, have = have } },
    }
end

--- Where the fish of a stage is caught at this rank of Fishing, { map, location,
--- fishingMinimum, fishingNoEscape }: the waters of the stage, else the poorer
--- ones that ask for less. Nil while none is within reach.
function RecipeMaterials.stageWaters(stage, rank)
    local lower = stage.lowerWaters
    if addon.isInteger(rank, stage.fishingMinimum or 1, 300) then
        return stage
    end
    return lower and addon.isInteger(rank, lower.fishingMinimum, 300) and lower or nil
end

function RecipeMaterials.combinedAvailable(profile, faction)
    local professions = profile and profile.professions
    return faction == "Horde" and profession(professions, 185) ~= nil and profession(professions, 356) ~= nil
end

function RecipeMaterials.combinedStep(profile, faction, level, stock)
    if not RecipeMaterials.combinedAvailable(profile, faction) then
        return { state = "unavailable" }
    end
    local cooking = profession(profile.professions, 185)
    if
        not addon.isInteger(cooking.maximum, 1, 100000)
        or not addon.isInteger(cooking.rank, 1, cooking.maximum)
    then
        return { state = "unknown" }
    end
    if cooking.rank >= 300 then
        return { state = "outside" }
    end
    local fishing = profession(profile.professions, 356)
    local artisanFishingPending = fishing.rank == 225 and fishing.maximum == 225
    if cooking.rank == cooking.maximum then
        local unlock = RecipeMaterials.progress(profile, faction, level, 185)
        local fishingProgress = RecipeMaterials.progress(profile, faction, level, 356)
        return {
            state = "cap",
            unlock = unlock,
            bookCount = unlock.book and stock(unlock.book.item),
            fishingHint = fishingProgress.fishingHint,
            fishingUnlock = artisanFishingPending and fishingProgress or nil,
        }
    end

    local index = 1
    for candidate = #combinedStages, 2, -1 do
        if cooking.rank >= combinedStages[candidate].minimum then
            index = candidate
            break
        end
    end
    local stage = combinedStages[index]
    local recipes = profile.recipes and profile.recipes[185]
    local known = recipes and recipes.values or {}
    local state, craft = "verifyRecipe", nil
    if known[stage.spell] then
        local raw = stock(stage.raw)
        local have = addon.isInteger(raw, 0, 100000) and raw or nil
        craft = combinedCraft(stage, cooking, have)
        if have then
            -- Preserve the current route and bridge decisions for the later stages.
            local needed = stage.spell == 7751 and craft and craft.craftCount or 1
            state = have >= needed and "cook" or "fish"
        else
            state = "verifyStock"
        end
    elseif addon.isInteger(stock(stage.recipe), 1, 100000) then
        state = "learn"
    end

    local fishingRankKnown = addon.isInteger(fishing.maximum, 1, 300)
        and addon.isInteger(fishing.rank, 1, fishing.maximum)
    local waters = fishingRankKnown and RecipeMaterials.stageWaters(stage, fishing.rank) or nil
    if state == "fish" and stage.fishingMinimum and not waters then
        state = fishingRankKnown and "fishingSkill" or "fishingUnknown"
    elseif state == "cook" and craft and fishingRankKnown and not waters then
        -- No more of this fish can be caught: only what is there is cooked.
        craft.craftCount = math.min(craft.craftCount, craft.reagents[1].have)
        craft.target = math.min(craft.target, cooking.rank + craft.craftCount)
    end

    local previous = combinedStages[index - 1]
    if
        index >= 3
        and (state == "fish" or state == "verifyRecipe")
        and cooking.rank < previous.difficulty[4]
        and known[previous.spell]
        and addon.isInteger(stock(previous.raw), 1, 100000)
    then
        return { state = "bridgeCook", stage = previous }
    end

    local result = { state = state, stage = stage, craft = craft, waters = waters }
    -- A fishing destination is actionable only with a confirmed recipe and a usable fishing route.
    if state == "fish" or not stage.fishingMinimum then
        result.map = (waters or stage).map
    end
    if
        (state == "cook" and artisanFishingPending)
        or (
            (state == "fish" or state == "fishingSkill")
            and fishingRankKnown
            and fishing.rank == fishing.maximum
            and fishing.rank < 300
        )
    then
        result.fishingUnlock = RecipeMaterials.progress(profile, faction, level, 356)
    end
    if state == "fishingSkill" then
        -- Where to raise Fishing until the fish of the stage is within reach: no
        -- waters at the cap of its rank, which `fishingUnlock` raises first.
        result.fishingHint = RecipeMaterials.progress(profile, faction, level, 356).fishingHint
        result.fishingNeeded = (stage.lowerWaters or stage).fishingMinimum
    end
    return result
end
