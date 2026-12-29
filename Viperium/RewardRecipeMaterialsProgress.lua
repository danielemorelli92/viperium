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

local function currentBand(bands, rank)
    for index = #bands, 1, -1 do
        if rank >= bands[index][1] then
            return bands[index]
        end
    end
end

function RecipeMaterials.progress(profile, faction, level, id)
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
    if faction == "Horde" and (id == 165 or id == 393) then
        if
            not addon.isInteger(skill.maximum, 1, 300) or not addon.isInteger(skill.rank, 1, skill.maximum)
        then
            result.state = "observationUnknown"
            return result
        end
        if skill.rank < skill.maximum then
            if id == 165 then
                local recipe = currentBand(leatherworking, skill.rank)
                result.state = "craft"
                result.recipe = leatherworkingRecipe(recipe)
            else
                local target = currentBand(skinningBands, skill.rank)
                result.state = "gather"
                -- A creature too strong for the character: the strongest one it
                -- can handle, while skinning it can still give points.
                if target[4] and addon.SignalModel.level(level) and level < target[4] then
                    for index = #skinningBands, 1, -1 do
                        local easier = skinningBands[index]
                        if easier[4] and level >= easier[4] then
                            local needs = easier[4] <= 20 and (easier[4] - 10) * 10 or easier[4] * 5
                            target = skill.rank < needs + 75 and easier or target
                            break
                        end
                    end
                end
                result.map, result.npc = target[2], target[3]
                result.minimumLevel, result.maximumLevel = target[4], target[5]
                if result.minimumLevel and not addon.SignalModel.level(level) then
                    result.state = "gatherLevelUnknown"
                elseif result.minimumLevel and level < result.minimumLevel then
                    result.state, result.requirement = "gatherLevel", result.minimumLevel
                end
            end
            return result
        end
    end
    -- The five crafting professions with a leveling route.
    local routes = addon.ProfessionRoutes
    local step = routes and routes.available(skill, faction) and routes.step(skill, faction)
    if step and skill.rank < skill.maximum then
        result.state = step.disenchant and "disenchant" or "craft"
        result.recipe, result.route = step.recipe, step
        return result
    end
    if faction == "Horde" and id == 129 and skill.maximum == 75 and addon.isInteger(skill.rank, 1, 39) then
        result.state = "firstAidStarter"
        result.recipe = { id = 3275, name = "Linen Bandage" }
        return result
    end
    if
        faction == "Horde"
        and id == 129
        and (skill.maximum == 75 or skill.maximum == 150 or skill.maximum == 225 or skill.maximum == 300)
        and addon.isInteger(skill.rank, 40, math.min(224, skill.maximum - 1))
    then
        local band = currentBand(firstAidBandageBands, skill.rank)
        local recipes = profile.recipes and profile.recipes[id]
        local observed = recipes and recipes.values and recipes.values[band[2]]
        result.state = "firstAidStarter"
        result.recipe = {
            id = band[2],
            name = band[3],
            clothCount = band[4],
            cloth = band[5],
            pattern = not observed and band[6] or nil,
        }
        if result.recipe.pattern then
            local vendor = advice.rankRoute(id, 150, faction).source
            result.map, result.trainer = vendor.map, vendor.npc
        end
        return result
    end
    if
        faction == "Horde"
        and id == 129
        and skill.maximum == 300
        and addon.isInteger(skill.rank, 225, 299)
    then
        local recipe = currentBand(artisanFirstAid, skill.rank)
        result.state = "craft"
        result.recipe = { id = recipe[2], name = recipe[3], source = recipe[4] }
        if recipe[4] == "trainer" then
            local doctor = advice.rankRoute(id, 225, faction).source
            result.map, result.trainer = doctor.map, doctor.npc
        end
        return result
    end
    if
        faction == "Horde"
        and id == 185
        and (skill.maximum == 75 or skill.maximum == 150 or skill.maximum == 225 or skill.maximum == 300)
        and addon.isInteger(skill.rank, 1, skill.maximum - 1)
    then
        local band = currentBand(cookingBands, skill.rank)
        local recipes = profile.recipes and profile.recipes[id]
        local observed = recipes and recipes.values and recipes.values[band[2]]
        result.state = "cookingPractice"
        result.recipe = {
            id = band[2],
            name = band[3],
            reagents = band[4],
            sourceHint = not observed and band[5] or nil,
            pattern = not observed and band[7] or nil,
        }
        result.map = not observed and band[6] or nil
        return result
    end
    -- Suggested waters by skill band, independent of eligibility for the next rank.
    if
        faction == "Horde"
        and id == 356
        and addon.isInteger(skill.maximum, 2, 300)
        and addon.isInteger(skill.rank, 1, 224)
        and skill.rank < skill.maximum
    then
        if skill.rank < 75 then
            result.fishingHint = "rewardFishingStarterPractice"
        elseif skill.rank < 150 then
            result.fishingHint = "rewardFishingCityPractice"
        else
            result.fishingHint = "rewardFishingExpertPractice"
        end
    end
    if
        faction == "Horde"
        and id == 356
        and skill.maximum == 300
        and addon.isInteger(skill.rank, 225, 299)
    then
        result.state, result.map = "fishingPractice", 1445
        return result
    end
    if id == 186 then
        if
            not addon.isInteger(skill.rank, 1, 300)
            or not addon.isInteger(skill.maximum, 1, 300)
            or skill.rank > skill.maximum
        then
            result.state = "miningUnknown"
            return result
        end
        local hint = advice.miningRoute(skill, faction)
        if hint then
            result.state, result.miningHint = "miningGather", hint
            return result
        end
    end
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
    if state == "fish" and stage.fishingMinimum then
        if not fishingRankKnown then
            state = "fishingUnknown"
        elseif fishing.rank < stage.fishingMinimum then
            state = "fishingSkill"
        end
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

    local result = { state = state, stage = stage, craft = craft }
    -- A fishing destination is actionable only with a confirmed recipe and a usable fishing route.
    if state == "fish" or not stage.fishingMinimum then
        result.map = stage.map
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
    return result
end
