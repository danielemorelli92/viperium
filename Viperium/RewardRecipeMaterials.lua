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

-- https://www.wowhead.com/forever/profession-leveling-guides/leatherworking?guide=5
-- Individual spell rows supply difficulty bands. This list suggests recipes
-- to verify; only the profession reader can confirm a learned craft.
local leatherworking = {
    { 1, 2881, "Light Leather", "known" },
    { 30, 2152, "Light Armor Kit", "known" },
    { 40, 3756, "Embossed Leather Gloves", "trainer" },
    { 75, 2165, "Medium Armor Kit", "trainer" },
    { 90, 7135, "Dark Leather Pants", "trainer" },
    { 125, 3780, "Heavy Armor Kit", "trainer" },
    { 150, 7151, "Barbaric Shoulders", "trainer" },
    { 165, 7156, "Guardian Gloves", "trainer" },
    { 185, 10487, "Thick Armor Kit", "trainer" },
    { 205, 10548, "Nightscape Pants", "trainer" },
    { 225, 19058, "Rugged Armor Kit", "trainer" },
    { 235, 19049, "Wicked Leather Gauntlets", "vendor", 15725, "Werg Thickblade" },
    { 255, 19071, "Wicked Leather Headband", "drop", 15744, "Jadefire Trickster" },
    -- Pattern 15756 requires skill 265; spell 19082 turns gray at 305.
    -- Prefer the documented vendor for the fallback. Observed learned crafts
    -- such as Wicked Leather Belt still compete in nextPoints.
    { 275, 19082, "Runic Leather Headband", "vendor", 15756, "Jase Farlane" },
}

-- Forever recipe color thresholds: https://www.method.gg/wow-forever/all-leatherworking-recipes-and-best-leatherworking-gear-in-wow-forever
-- Light Leather: build 71427, https://zephras.com/forever/enUS/spell/2881/
-- Alternate recipes are not route steps: use their own first-yellow boundary.
-- Wowhead Forever spell records 10499, 10507, 10511, 10516, 10518.
local leatherworkingAlternative = {
    [10499] = { yellow = 200, materials = { [4304] = 7, [4291] = 2 } },
    [10507] = { yellow = 200, materials = { [4304] = 5, [4291] = 2 } },
    [10511] = { yellow = 205, materials = { [4304] = 6, [8167] = 12, [8343] = 1 } },
    [10516] = { yellow = 205, materials = { [4304] = 8, [4338] = 6, [4291] = 3 } },
    [10518] = { yellow = 205, materials = { [4304] = 8, [8167] = 12, [8343] = 1 } },
}

local leatherworkingYellow = {
    [2881] = 20,
    [2152] = 30,
    [3756] = 70,
    [2165] = 90,
    [7135] = 115,
    [3780] = 145,
    [7151] = 170,
    [7156] = 185,
    [10487] = 195,
    [10548] = 225,
    [19058] = 225,
    [19049] = 255,
    [19071] = 275,
    [19082] = 285,
}

-- Conservative bands, not the minimum skill required to skin a corpse.
-- NPC levels/zones: Forever NPC records (efficient.games/wowf/npcs).
-- Wowhead Forever Skinning tables also list loot for 8961, 7447 and 7434.
local skinningBands = {
    { 1 },
    { 25, 1413, "Savannah Huntress", 11, 12 },
    { 50, 1413, "Lost Barrens Kodo", 14, 15 },
    { 70, 1413, "Ornery Plainstrider", 16, 17 },
    { 100, 1413, "Thunderhawk Hatchling", 18, 20 },
    { 120, 1413, "Greater Thunderhawk", 23, 24 },
    { 140, 1441, "Needles Cougar", 27, 28 },
    { 155, 1434, "Young Stranglethorn Tiger", 30, 31 },
    { 190, 1434, "Shadowmaw Panther", 38, 38 },
    { 220, 1444, "Feral Scar Yeti", 43, 44 },
    { 235, 1444, "Rage Scar Yeti", 46, 47 },
    { 260, 1448, "Felpaw Ravager", 51, 52 },
    { 275, 1452, "Fledgling Chillwind", 53, 54 },
    { 290, 1452, "Elder Shardtooth", 57, 57 },
    { 295, 1452, "Frostsaber Pride Watcher", 59, 60 },
}

-- Forever guide route transitions. These bands are recommendations, not learning thresholds.
local firstAidBandageBands = {
    { 40, 3276, "Heavy Linen Bandage", 2, "Linen Cloth" },
    { 80, 3277, "Wool Bandage", 1, "Wool Cloth" },
    { 115, 3278, "Heavy Wool Bandage", 2, "Wool Cloth" },
    { 150, 7928, "Silk Bandage", 1, "Silk Cloth" },
    { 180, 7929, "Heavy Silk Bandage", 2, "Silk Cloth", 16112 },
    { 210, 10840, "Mageweave Bandage", 1, "Mageweave Cloth", 16113 },
}

-- First Aid route after the observed Artisan cap. 225 is the route start
-- for the previously learned Mageweave recipe, not its learning threshold.
local artisanFirstAid = {
    { 225, 10840, "Mageweave Bandage", "known" },
    { 240, 10841, "Heavy Mageweave Bandage", "trainer" },
    { 260, 18629, "Runecloth Bandage", "trainer" },
    { 290, 18630, "Heavy Runecloth Bandage", "trainer" },
}

-- Horde cooking route using land ingredients. The first column is a suggested
-- transition, not the minimum skill needed to learn the recipe.
local cookingBands = {
    { 1, 8604, "Herb Baked Egg", { 6889, 2678 } },
    { 40, 8607, "Smoked Bear Meat", { 3173 }, "rewardCookingBearVendor", 1421, 6892 }, -- Andrew Hilbert 3556
    { 75, 2544, "Crab Cake", { 2674, 2678 }, "rewardCookingCrabTrainer", 1456 }, -- Aska Mistrunner 3026
    { 130, 3376, "Curiously Tasty Omelet", { 3685, 2692 }, "rewardCookingOmeletVendor", 1417, 3682 }, -- Keena 2821
    { 175, 15855, "Roast Raptor", { 12184, 2692 }, "rewardCookingRoastRaptorVendor", 1445, 12228 }, -- Ogg'marr 4879
    { 225, 22480, "Tender Wolf Steak", { 12208, 3713 }, "rewardCookingWolfVendor", 1446, 18046 }, -- Dirge 8125
}

-- First yellow skill from the individual Wowhead Forever spell records.
local cookingYellow = {
    [8604] = 45,
    [8607] = 80,
    [2544] = 115,
    [3376] = 170,
    [15855] = 215,
    [22480] = 265,
}

local function currentBand(bands, rank)
    for index = #bands, 1, -1 do
        if rank >= bands[index][1] then
            return bands[index]
        end
    end
end

-- Forever spell records (recipe IDs), product/tooltips and learning sources.
-- https://www.wowhead.com/forever/spell=10487
-- https://www.wowhead.com/forever/spell=10548
-- https://www.wowhead.com/forever/spell=19058
-- https://www.wowhead.com/forever/item=15725
-- https://www.wowhead.com/forever/item=15744
-- https://www.wowhead.com/forever/item=15756
local leatherworkingPreviews = {
    [10487] = { item = 8173, materials = { { 4304, 5 }, { 4291, 1 } } },
    [10548] = {
        item = 8193,
        materials = { { 4304, 14 }, { 4291, 4 } },
        minimum = 205,
        npc = "Hahrana Ironhide",
        map = 1444,
    },
    [19058] = {
        item = 15564,
        materials = { { 8170, 5 } },
        minimum = 225,
        npc = "Hahrana Ironhide",
        map = 1444,
    },
    [19049] = {
        item = 15083,
        materials = { { 8170, 8 }, { 2325, 1 }, { 14341, 1 } },
        minimum = 235,
        map = 1420,
    },
    [19071] = {
        item = 15086,
        materials = { { 8170, 12 }, { 2325, 1 }, { 14341, 1 } },
        minimum = 255,
        map = 1448,
    },
    [19082] = {
        item = 15094,
        materials = { { 8170, 14 }, { 14047, 10 }, { 14341, 1 } },
        minimum = 265,
        map = 1423,
    },
}

-- Guardian Gloves' complete reagent list is documented by its Forever spell.
-- https://www.wowhead.com/forever/spell=7156
local guardianPreparation = { { 4234, 4 }, { 4236, 1 }, { 4291, 1 } }

-- Full observed-start estimates. A shorter cap or an intermediate rank cannot
-- reuse these guide totals.
local leatherworkingEstimates = {
    [19058] = {
        start = 225,
        target = 235,
        crafts = 20,
        source = "https://mobalytics.gg/wow-forever/guides/leatherworking-profession-guide",
    },
    [19082] = {
        start = 290,
        target = 300,
        crafts = 27,
        source = "https://www.wow-professions.com/forever/leatherworking-leveling-guide",
    },
}
local leatherworkingMaterials = {
    [2881] = { { 2934, 3 } }, -- https://www.wowhead.com/forever/spell=2881
    [2152] = { { 2318, 1 } }, -- https://www.wowhead.com/forever/spell=2152
    [7156] = guardianPreparation,
}

local function leatherworkingRecipe(band)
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
        recipe = leatherworkingRecipe(band),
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

-- Fishing locations are indicative. Difficulty thresholds refer to Cooking only.
local combinedStages = {
    {
        minimum = 1,
        raw = 6291,
        recipe = 6325,
        spell = 7751,
        vendor = "Sewa",
        npcID = 3029,
        map = 1456,
        location = "rewardProfessionCombinedThunderBluff",
        difficulty = { 1, 45, 65, 85 },
        -- Full Cooking interval and estimate from the Forever leveling guide.
        -- https://www.wow-professions.com/forever/cooking-leveling-guide
        batch = { target = 50, count = 55, name = "Brilliant Smallfish" },
    },
    {
        minimum = 50,
        raw = 6289,
        recipe = 6328,
        spell = 7753,
        vendor = "Naal",
        npcID = 3027,
        map = 1456,
        location = "rewardProfessionCombinedThunderBluff",
        difficulty = { 50, 90, 110, 130 },
        batch = { target = 100, count = 55, name = "Longjaw Mud Snapper" },
    },
    {
        minimum = 100,
        raw = 6308,
        recipe = 6330,
        spell = 7755,
        difficulty = { 100, 140, 160, 180 },
        map = 1442,
        location = "rewardProfessionCombinedSunRock",
        batch = { name = "Bristle Whisker Catfish" },
    },
    {
        minimum = 175,
        raw = 8365,
        recipe = 17062,
        spell = 20916,
        vendor = "Wulan",
        difficulty = { 175, 215, 235, 255 },
        map = 1445,
        location = "rewardProfessionCombinedDustwallow",
        batch = { target = 225, count = 55, name = "Mithril Headed Trout" },
    },
    {
        minimum = 225,
        raw = 4603,
        recipe = 13939,
        spell = 18238,
        vendor = "Gikkix",
        npcID = 8137,
        vendorLocation = "rewardProfessionCombinedSteamwheedle",
        difficulty = { 225, 265, 285, 305 },
        map = 1446,
        location = "rewardProfessionCombinedTanaris",
        fishingMinimum = 205,
        fishingNoEscape = 300,
        batch = { name = "Spotted Yellowtail" },
    },
}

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

-- Full-interval estimates from the Forever leveling table; never prorated.
-- https://www.wowhead.com/forever/guide/professions/first-aid/overview
local firstAidBatches = {
    -- [starting rank] = { target rank, spell, cloth item, cloth per craft, crafts }
    [1] = { 40, 3275, 2589, 1, 45 },
    [40] = { 80, 3276, 2589, 2, 65 },
    [80] = { 115, 3277, 2592, 1, 50 },
    [115] = { 150, 3278, 2592, 2, 50 },
    [150] = { 180, 7928, 4306, 1, 45 },
    [180] = { 210, 7929, 4306, 2, 45 },
    [210] = { 225, 10840, 4338, 1, 20 },
    [225] = { 240, 10840, 4338, 1, 30 },
    [240] = { 260, 10841, 4338, 2, 30 },
    [260] = { 290, 18629, 14047, 1, 50 },
    [290] = { 300, 18630, 14047, 2, 15 },
}

local tiers = { optimal = 3, medium = 2, easy = 1 }
local stockEvidence = { covered = 3, short = 2, unknown = 1 }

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

-- This checks one craft, not a series or a guaranteed skill point. Bound
-- both rows and distinct item count reads; no scan of bags or recipe panels.
function RecipeMaterials.nextPoints(skill, capture, stock, preferredRecipe)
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
            if
                not reagent
                or reagent.currency
                or not addon.Profile.id(reagent.id)
                or not addon.isInteger(slot.quantity, 1, 65535)
            then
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
    local bestTier, bestPriority, bestStock, bestTotals = 0, 0, 0, nil
    local preferCookable = skill.id == 185
    local rows = capture.recipes or {}
    for i = 1, math.min(24, #rows) do
        local recipe = rows[i]
        local tier = tiers[recipe.difficulty]
        if recipe.skillUpConfirmed and recipe.gates == "gated" then
            gated = true
        elseif
            recipe.skillUpConfirmed
            and recipe.gates == "clear"
            and tier
            and (preferCookable or tier >= bestTier)
        then
            local materials, shortages, stockIncomplete, totals = materialState(recipe.materials)
            local evidence = stockEvidence[materials]
            local priority = tier + (preferCookable and materials == "covered" and 3 or 0)
            if
                priority > bestPriority
                or (
                    priority == bestPriority
                    and (
                        evidence > bestStock
                        or (
                            evidence == bestStock
                            and (
                                recipe.id == preferredRecipe
                                or (result.recipe.id ~= preferredRecipe and recipe.id < result.recipe.id)
                            )
                        )
                    )
                )
            then
                result.recipe, result.state, result.shortages = recipe, materials, shortages
                result.stockIncomplete = stockIncomplete
                bestTier, bestPriority, bestStock, bestTotals = tier, priority, evidence, totals
            end
        end
    end
    if not result.recipe then
        result.state = gated and "gated" or "unconfirmed"
    end

    if result.state == "short" then
        local alternativeTier = 0

        for i = 1, math.min(24, #rows) do
            local recipe = rows[i]
            local tier = tiers[recipe.difficulty]

            if
                recipe.skillUpConfirmed
                and recipe.gates == "clear"
                and tier
                and tier < bestTier
                and tier >= alternativeTier
                and materialState(recipe.materials) == "covered"
                and (tier > alternativeTier or recipe.id < result.coveredAlternative.id)
            then
                result.coveredAlternative = recipe
                alternativeTier = tier
            end
        end
    end

    if bestTotals then
        result.reagents = {}
        for id, quantity in pairs(bestTotals) do
            result.reagents[#result.reagents + 1] = { id = id, need = quantity, have = counts[id] or nil }
        end
        table.sort(result.reagents, function(a, b)
            return a.id < b.id
        end)
    end

    local firstAidBatch = skill.id == 129 and firstAidBatches[skill.rank]
    if
        firstAidBatch
        and skill.maximum >= firstAidBatch[1]
        and result.recipe
        and result.recipe.id == firstAidBatch[2]
        and bestTotals
        and #result.reagents == 1
        and bestTotals[firstAidBatch[3]] == firstAidBatch[4]
    then
        result.target, result.craftCount, result.estimatedCraftCount =
            firstAidBatch[1], firstAidBatch[5], true
    end

    if
        skill.id == 185
        and skill.rank == 175
        and skill.maximum >= 225
        and result.recipe
        and result.recipe.id == 15855
        and bestTotals
        and #result.reagents == 2
        and bestTotals[12184] == 1
        and bestTotals[2692] == 1
    then
        -- The Forever guide estimates 55 Roast Raptors for the full 175–225 interval.
        -- https://www.wow-professions.com/forever/cooking-leveling-guide
        result.target, result.craftCount, result.estimatedCraftCount = 225, 55, true
    elseif skill.id == 185 and result.recipe and bestTotals and result.recipe.difficulty == "optimal" then
        for index, band in ipairs(cookingBands) do
            local nextBand = cookingBands[index + 1]
            local target = math.min(skill.maximum, nextBand and nextBand[1] or 300, cookingYellow[band[2]])
            if skill.rank >= band[1] and skill.rank < target and result.recipe.id == band[2] then
                result.target, result.craftCount = target, target - skill.rank
                break
            end
        end
    end

    if skill.id == 165 and result.recipe and skill.rank < 300 then
        local band, bandTarget
        for index = #leatherworking, 1, -1 do
            if skill.rank >= leatherworking[index][1] then
                band = leatherworking[index]
                local nextBand = leatherworking[index + 1]
                bandTarget = math.min(skill.maximum, nextBand and nextBand[1] or 300)
                break
            end
        end
        local recipe = result.recipe
        if band and band[2] == recipe.id and recipe.difficulty == "medium" then
            local estimate = leatherworkingEstimates[recipe.id]
            if estimate and skill.rank == estimate.start and bandTarget == estimate.target then
                result.target, result.craftCount, result.estimatedCraftCount =
                    estimate.target, estimate.crafts, true
            end
        elseif band and recipe.difficulty == "optimal" and bestTotals and #result.reagents > 0 then
            -- nextPoints only gets here for the current learned, eligible recipe at the observed rank.
            -- Use its difficulty, not the identity or color of the suggested route recipe.
            local alternate = leatherworkingAlternative[recipe.id]
            local match = true
            if alternate then
                local expectedCount = 0
                for item, quantity in pairs(alternate.materials) do
                    expectedCount = expectedCount + 1
                    if bestTotals[item] ~= quantity then
                        match = false
                    end
                end
                match = match and expectedCount == #result.reagents
            end
            if match then
                local yellow = leatherworkingYellow[recipe.id] or (alternate and alternate.yellow)
                if yellow and skill.rank < yellow then
                    result.target = math.min(bandTarget, yellow)
                    result.craftCount = result.target - skill.rank
                    result.estimatedCraftCount = band[2] ~= recipe.id or nil
                    result.orangeBatch = true
                else
                    -- A current orange read supports the next craft only, not a future color.
                    result.target, result.craftCount = skill.rank + 1, 1
                    result.orangeBatch, result.orangeSingleCraft = true, true
                end
            end
        end
    end

    if skill.id == 165 and bestTotals then
        result.leatherworkingStock = {
            thick = bestTotals[4304] and { have = counts[4304] or nil, need = bestTotals[4304] },
            silken = bestTotals[4291] and { have = counts[4291] or nil, need = bestTotals[4291] },
        }
    end
    return result
end

-- Use only the current character's learned schematic and the documented
-- orange interval. Saved conditions and bag quantities are never evidence.
function RecipeMaterials.savedGuardianBatch(skill, progress, recipes, live, stock)
    if
        skill.id ~= 165
        or not progress.recipe
        or progress.recipe.id ~= 7156
        or (live.state ~= "uncaptured" and not (live.recipe and live.recipe.id == 7156 and not live.reagents))
    then
        return nil
    end
    local group = recipes and recipes[165]
    local learned = group and group.values and group.values[7156]
    local output = learned and learned.output
    local target = math.min(skill.maximum, leatherworkingYellow[7156])
    if
        skill.rank >= target
        or not output
        or output.item ~= 5966
        or not addon.RecipeReader.guardianMaterials(output.materials)
    then
        return nil
    end
    local reagents = {}
    for _, slot in ipairs(output.materials) do
        local id = slot.options[1].id
        local have = stock(id)
        reagents[#reagents + 1] = {
            id = id,
            need = slot.quantity,
            have = addon.isInteger(have, 0, 10000000) and have or nil,
        }
    end
    table.sort(reagents, function(a, b)
        return a.id < b.id
    end)
    return {
        state = "savedBatch",
        target = target,
        craftCount = target - skill.rank,
        reagents = reagents,
        recipe = {
            id = 7156,
            name = progress.recipe.name,
            item = output.item,
            outputMinimum = output.minimum,
            outputMaximum = output.maximum,
        },
    }
end

-- Indicative observed points from Wowhead Forever g_mapperData (uiMapId,
-- separate from its AreaTable key). Prices are documented per vendor/item.
-- https://www.wowhead.com/forever/npc=3366/tamar
-- https://www.wowhead.com/forever/npc=5817/shimra
-- https://www.wowhead.com/forever/npc=8363/shadi-mistrunner
local merchantCatalog = {
    [3366] = { name = "Tamar", map = 1454, x = 0.630, y = 0.452, prices = { [4291] = 450 } },
    [5817] = { name = "Shimra", map = 1454, x = 0.480, y = 0.802, items = { [4291] = true } },
    [8363] = { name = "Shadi Mistrunner", map = 1456, x = 0.406, y = 0.636, items = { [4291] = true } },
}
local capitals = {
    [1454] = "Orgrimmar",
    [1456] = "Thunder Bluff",
    [1458] = "Undercity",
}
local silkenThreadVendors = { [1454] = 3366, [1456] = 8363 }

local function capitalOnMap(platform)
    local api = platform.api
    if platform:read(api.IsInInstance) == true then
        return nil
    end
    local maps = api.C_Map
    local types = api.Enum and api.Enum.UIMapType
    local id = maps and platform:read(maps.GetBestMapForUnit, "player")
    for _ = 1, 6 do
        if capitals[id] then
            return id
        end
        local info = addon.Profile.id(id) and platform:read(maps.GetMapInfo, id)
        -- Only a micro-map can inherit a capital; dungeon maps never do.
        if
            not types
            or type(types.Micro) ~= "number"
            or type(info) ~= "table"
            or platform:plain(info.mapType) ~= types.Micro
        then
            break
        end
        id = platform:plain(info.parentMapID)
    end
end

-- Districts a hearthstone can name instead of the city.
local capitalDistricts = {
    ["Valley of Strength"] = 1454,
    ["Valley of Honor"] = 1454,
    ["Valley of Spirits"] = 1454,
    ["Valley of Wisdom"] = 1454,
    ["The Drag"] = 1454,
    ["Lower Rise"] = 1456,
    ["Middle Rise"] = 1456,
    ["High Rise"] = 1456,
    ["Hunter Rise"] = 1456,
    ["Spirit Rise"] = 1456,
    ["Elder Rise"] = 1456,
    ["Trade Quarter"] = 1458,
    ["The Trade Quarter"] = 1458,
}

local function localizedCapital(platform, id)
    return addon.NameCatalog.zoneName(platform, id)
end

local function capitalAtBind(platform)
    -- Forever exposes the localized bind text, with no bind map ID.
    -- Match a localized capital exactly, then an English district name; other
    -- inn names are unresolved.
    local bind = platform:read(platform.api.GetBindLocation)
    if type(bind) ~= "string" or bind == "" then
        return nil
    end
    local matched
    for id in pairs(capitals) do
        if localizedCapital(platform, id) == bind then
            if matched then
                return nil
            end
            matched = id
        end
    end
    return matched or capitalDistricts[bind]
end

-- The city whose trainers are advised: the capital the hearthstone returns
-- to, or nil (callers fall back to the documented trainer). The player's
-- position is not read: pages refresh too often for a map query.
function RecipeMaterials.preferredCapital(platform)
    return capitalAtBind(platform)
end

-- Sends a progress() result to the trainer of the player's city.
function RecipeMaterials.localProgress(progress, id, capital)
    if progress and progress.source and not progress.book then
        local source = addon.ProfessionAdvice.localTrainer(id, progress.source, progress.target, capital)
        progress.source, progress.map, progress.trainer = source, source.map, source.npc
    end
    return progress
end

function RecipeMaterials.silkenThreadSource(platform)
    local current = capitalOnMap(platform)
    local bound = not current and capitalAtBind(platform)
    local preferred = current or bound or 1454
    local vendor = merchantCatalog[silkenThreadVendors[preferred] or silkenThreadVendors[1454]]
    return {
        city = localizedCapital(platform, preferred) or capitals[preferred],
        context = current and "rewardGuardianCityCurrent"
            or bound and "rewardGuardianCityBind"
            or "rewardGuardianCityFallback",
        vendor = vendor.name,
        vendorCity = localizedCapital(platform, vendor.map) or capitals[vendor.map],
        alternative = vendor.map ~= preferred,
        price = vendor.prices and vendor.prices[4291],
        observedInGame = vendor.observedInGame,
    }
end

local function sellsMaterial(vendor, item)
    return (vendor.items and vendor.items[item]) or (vendor.prices and vendor.prices[item] ~= nil)
end

local function catalogVendor(item, map)
    local selected
    for id, vendor in pairs(merchantCatalog) do
        if
            (not map or vendor.map == map)
            and sellsMaterial(vendor, item)
            and (not selected or id < selected)
        then
            selected = id
        end
    end
    return selected and merchantCatalog[selected]
end

local function normalizedPosition(x, y)
    return type(x) == "number"
        and type(y) == "number"
        and x >= 0
        and x <= 1
        and y >= 0
        and y <= 1
        and (x ~= 0 or y ~= 0)
end

local function nearestVendor(platform, item)
    local positioned = 0
    for _, vendor in pairs(merchantCatalog) do
        if sellsMaterial(vendor, item) and normalizedPosition(vendor.x, vendor.y) then
            positioned = positioned + 1
        end
    end
    if positioned < 2 then
        return nil
    end
    local api = platform.api
    local maps = api.C_Map
    if not maps or platform:read(api.IsInInstance) == true then
        return nil
    end
    local map = platform:read(maps.GetBestMapForUnit, "player")
    if not addon.Profile.id(map) then
        return nil
    end
    local position = platform:read(maps.GetPlayerMapPosition, map, "player")
    local point = platform:read(function()
        if position then
            local x, y = position:GetXY()
            return { x = x, y = y }
        end
    end)
    -- The client can change maps while delivering the position sample.
    if platform:read(maps.GetBestMapForUnit, "player") ~= map then
        return nil, true
    end
    local x, y = point and platform:plain(point.x), point and platform:plain(point.y)
    if not normalizedPosition(x, y) then
        return nil
    end
    local scale = platform:read(function()
        if type(maps.GetMapWorldSize) == "function" then
            local width, height = maps.GetMapWorldSize(map)
            return { width = width, height = height }
        end
    end)
    local width, height = scale and platform:plain(scale.width), scale and platform:plain(scale.height)
    if
        type(width) ~= "number"
        or type(height) ~= "number"
        or not (width > 0 and width < math.huge and height > 0 and height < math.huge)
    then
        width, height = 1, 1
    end
    local best, bestDistance, count = nil, nil, 0
    for id, vendor in pairs(merchantCatalog) do
        if vendor.map == map and sellsMaterial(vendor, item) and normalizedPosition(vendor.x, vendor.y) then
            local distance = ((vendor.x - x) * width) ^ 2 + ((vendor.y - y) * height) ^ 2
            count = count + 1
            if not bestDistance or distance < bestDistance or (distance == bestDistance and id < best) then
                best, bestDistance = id, distance
            end
        end
    end
    return count >= 2 and merchantCatalog[best] or nil
end

function RecipeMaterials.guidamiMerchantSource(platform, item)
    if not catalogVendor(item) then
        return nil
    end
    local vendor, mapChanged = nearestVendor(platform, item)
    if not vendor then
        local current = capitalOnMap(platform)
        vendor = current and catalogVendor(item, current)
    end
    if not vendor then
        local bound = capitalAtBind(platform)
        vendor = (bound and catalogVendor(item, bound)) or catalogVendor(item, 1454)
    end
    if not vendor then
        return nil
    end
    local hasPoint = not mapChanged and normalizedPosition(vendor.x, vendor.y)
    return {
        name = vendor.name,
        map = vendor.map,
        price = vendor.prices and vendor.prices[item],
        observedInGame = vendor.observedInGame,
        city = localizedCapital(platform, vendor.map) or capitals[vendor.map],
        x = hasPoint and vendor.x or nil,
        y = hasPoint and vendor.y or nil,
    }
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
local documentedLeatherSources150 = {
    [19058] = { item = 15564, ids = { 8170 } },
    [19049] = { item = 15083, ids = { 8170, 2325, 14341 } },
    [19071] = { item = 15086, ids = { 8170, 2325, 14341 } },
    [19092] = { item = 15088, ids = { 8170, 2325, 14341 } },
    [3780] = { item = 4265, ids = { 4234, 2321 } },
    [7149] = { item = 5963, ids = { 4234, 2321, 1206 } },
    [7151] = { item = 5964, ids = { 4234, 4236, 2321 } },
    [7156] = { item = 5966, ids = { 4234, 4236, 4291 } },
    [10507] = { item = 8176, ids = { 4304, 4291 } },
    [10548] = { item = 8193, ids = { 4304, 4291 } },
}

local function documentedLeatherShortages(result, profile, faction, level)
    local recipe = result and result.recipe
    local entry = recipe and documentedLeatherSources150[recipe.id]
    if faction ~= "Horde" or not entry or recipe.item ~= entry.item or result.state ~= "short" then
        return nil
    end
    local shortages = result.shortages or {}
    local skinning = profession(profile and profile.professions, 393)
    local materials = {}
    for _, id in ipairs(entry.ids) do
        local quantity = shortages[id]
        if addon.isInteger(quantity, 1, 10000000) then
            local evidence = {}
            if id == 2321 or id == 4291 or id == 2325 or id == 14341 then
                evidence.vendor = true
            elseif
                (id == 4234 or id == 4304 or id == 8170)
                and skinning
                and addon.isInteger(skinning.rank, 1, 300)
                and addon.SignalModel.level(level)
            then
                local map = addon.ProfessionAdvice.leatherFarmMaps(id, skinning, level)
                if
                    (id == 4234 and map == 1434)
                    or (id == 4304 and map == 1444)
                    or (id == 8170 and map == 1449)
                then
                    evidence.farming = true
                end
            end
            materials[#materials + 1] = { id = id, quantity = quantity, evidence = evidence }
        end
    end
    if #materials > 0 then
        return materials
    end
end

function RecipeMaterials.mediumKitSources(result, profile, faction, level)
    local documented = documentedLeatherShortages(result, profile, faction, level)
    if documented then
        return nil, nil, documented
    end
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
    local farming = skinning
        and type(skinning.rank) == "number"
        and type(level) == "number"
        and addon.ProfessionAdvice.leatherFarmMaps(2319, skinning, level) == 1413
    local materials = {}
    local function add(id, evidence)
        local quantity = shortages[id]
        if type(quantity) == "number" and quantity > 0 then
            materials[#materials + 1] = {
                id = id,
                quantity = quantity,
                evidence = evidence,
            }
        end
    end
    add(2319, { farming = farming and true or nil, tradeable = true })
    add(2320, { vendor = true, tradeable = true })
    return farming and shortages[2319] or nil, shortages[2320], materials
end

function RecipeMaterials.chooseMaterialSource(evidence, preferences)
    if evidence.farming == true and preferences.farming == true then
        return "farming", "preferred"
    end
    if evidence.vendor == true and preferences.vendor == true then
        return "vendor", "preferred"
    end
    if evidence.tradeable == true then
        if evidence.vendor == false and evidence.farming == false then
            return "auction", "required"
        end
        if preferences.auction == true then
            return "auction", "optional"
        end
    end
    for _, key in ipairs({ "vendor", "farming", "tradeable" }) do
        if evidence[key] ~= true and evidence[key] ~= false then
            return nil, "unknown"
        end
    end
    if evidence.vendor or evidence.farming or evidence.tradeable then
        return nil, "preferences_conflict"
    end
    return nil, "unavailable"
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
