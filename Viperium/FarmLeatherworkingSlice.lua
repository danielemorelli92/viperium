local _, addon = ...
local Adapter = {}
addon.FarmLeatherworkingSlice = Adapter

local SKINNING = 393

local function materialInBags(bags, itemID)
    if
        type(bags) ~= "table"
        or bags.complete ~= true
        or not addon.isInteger(bags.observedAt, 1, 4294967295)
        or type(bags.containers) ~= "table"
        or not next(bags.containers)
    then
        return nil
    end
    local count, locations = 0, {}
    for container, bag in pairs(bags.containers) do
        if type(bag.slots) ~= "table" then
            return nil
        end
        for slot, item in pairs(bag.slots) do
            if item.id == itemID then
                if not addon.isInteger(item.count, 1, 10000000) then
                    return nil
                end
                count = count + item.count
                locations[#locations + 1] = { container = container, slot = slot, quantity = item.count }
            end
        end
    end
    table.sort(locations, function(a, b)
        if a.container ~= b.container then
            return a.container < b.container
        end
        return a.slot < b.slot
    end)
    if addon.isInteger(count, 0, 10000000) then
        return count, locations
    end
end

-- Count of an item in a complete bag snapshot, nil when it is not readable.
function Adapter.inBags(bags, itemID)
    return (materialInBags(bags, itemID))
end

local SCRAPS, LIGHT_LEATHER, THICK_LEATHER = 2934, 2318, 4304
local vendorReagents =
    { [2320] = true, [2321] = true, [4340] = true, [2325] = true, [4291] = true, [14341] = true }
local tradeableReagents = {
    [2934] = true,
    [2318] = true,
    [2319] = true,
    [4234] = true,
    [4236] = true,
    [4304] = true,
    [8170] = true,
    [14047] = true,
}

local reserveSources = { "bank", "mailbox" }

local function reserveSnapshot(inventory, source)
    local snapshot = inventory[source]
    if
        source == "mailbox"
        and type(snapshot) == "table"
        and snapshot.complete ~= false
        and type(snapshot.slots) == "table"
    then
        return { complete = true, observedAt = snapshot.observedAt, containers = { [0] = snapshot } }
    end
    return snapshot
end

local function observedReserve(inventory, observation)
    if
        not observation
        or observation.bags ~= inventory.bags
        or (observation.source ~= "bank" and observation.source ~= "mailbox")
    then
        return nil
    end
    local snapshot = observation.snapshot
    if
        not snapshot
        or snapshot ~= inventory[observation.source]
        or snapshot.observedAt ~= observation.bags.observedAt
    then
        return nil
    end
    -- The caller attests these exact snapshots were read together. Equal
    -- timestamps alone cannot establish that two SavedVariables reads agree.
    return reserveSnapshot(inventory, observation.source)
end

local function matchesMaterials(slots, expected)
    if type(slots) ~= "table" or #slots ~= #expected then
        return false
    end
    local counts = {}
    for _, row in ipairs(slots) do
        local option = row.options and row.options[1]
        if
            not option
            or #row.options ~= 1
            or option.currency
            or not addon.isInteger(option.id, 1, 4294967295)
            or counts[option.id] ~= nil
        then
            return false
        end
        counts[option.id] = row.quantity
    end
    for _, row in ipairs(expected) do
        if counts[row[1]] ~= row[2] then
            return false
        end
    end
    return true
end

-- Offline-only evidence from the individual Wowhead Forever spell records.
-- Rows fill catalog gaps without changing the installed guide.
local verifiedReagents = {
    [3756] = { { 2318, 3 }, { 2320, 2 } },
    [2165] = { { 2319, 4 }, { 2320, 1 } },
    [7135] = { { 2319, 12 }, { 4340, 1 }, { 2321, 1 } },
    [3780] = { { 4234, 5 }, { 2321, 1 } },
    [7151] = { { 4234, 8 }, { 4236, 1 }, { 2321, 2 } },
}
Adapter.firstGray = {
    [2881] = 40,
    [2152] = 60,
    [3756] = 100,
    [2165] = 105,
    [7135] = 140,
    [3780] = 165,
    [7151] = 190,
    [7156] = 205,
    [10487] = 215,
    [10548] = 245,
    [19058] = 245,
    [19049] = 275,
    [19071] = 295,
    [19082] = 305,
}
local guide = "https://www.wow-professions.com/forever/leatherworking-leveling-guide"
local published = {
    [2881] = { start = 1, target = 30, crafts = 35, source = guide },
    [2152] = { start = 30, target = 40, crafts = 14, source = guide },
}

local function batchEvidence(route, start, cap)
    local id = route.recipe.id
    local target = math.min(route.target, cap)
    local materials = route.materials or verifiedReagents[id]
    -- The recipe worked out by ProfessionChoice brings its own crafts.
    local estimate = not route.advised and (published[id] or route.estimate) or nil
    if estimate and start == estimate.start and target == estimate.target and materials then
        return "estimate", target, estimate.crafts, materials, estimate.source
    end
    local orangeEnd = math.min(route.firstYellow, target)
    -- Its number of crafts comes from the chance of a point at each rank; it is
    -- sure only while the recipe is orange.
    if route.advised and orangeEnd < target then
        return "estimate", target, route.lot, materials
    end
    if orangeEnd > start then
        if materials then
            return "exact", orangeEnd, orangeEnd - start, materials
        end
        return "gap", orangeEnd, nil, nil, "undocumented_reagents"
    end
    if estimate and start < estimate.start then
        target = math.min(estimate.start, target)
    end
    local gray = Adapter.firstGray[id]
    if materials and gray and start < gray then
        return "conditional", math.min(gray, target), 1, materials
    end
    return "gap", target, nil, nil, "no_verified_skill_up_recipe"
end

function Adapter.feralasEligible(skinning, level)
    return skinning
        and skinning.id == SKINNING
        and addon.isInteger(skinning.rank, 220, 300)
        and addon.SignalModel.level(level)
        and level >= 44
        and addon.ProfessionAdvice.leatherFarmMaps(THICK_LEATHER, skinning, level) == 1444
end

-- Forever NPC Skinning tables confirm item 2934 for both level 1–2 mobs.
-- The Forever starter guide confirms required Skinning 1 and the Durotar
-- start in Valley of Trials. Quest 788 ties that start to Mottled Boars.
-- https://www.wowhead.com/forever/npc=3098/mottled-boar
-- https://www.wowhead.com/forever/npc=2955/plainstrider
-- https://www.wowhead.com/forever/guide/professions/skinning/overview-leveling
local starterZones = {
    {
        map = 1411,
        material = SCRAPS,
        npc = 3098,
        npcName = "Mottled Boar",
        areaKey = "farmValleyOfTrials",
        materialName = "Ruined Leather Scraps",
    },
    {
        map = 1412,
        material = SCRAPS,
        npc = 2955,
        npcName = "Plainstrider",
        materialName = "Ruined Leather Scraps",
    },
}
local starterZonesMulgoreFirst = { starterZones[2], starterZones[1] }

function Adapter.readStarterMap(platform)
    local api = platform.api
    if platform:read(api.IsInInstance) == true or not api.C_Map then
        return nil
    end
    local maps = api.C_Map
    local types = api.Enum and api.Enum.UIMapType
    local id = platform:read(maps.GetBestMapForUnit, "player")
    for _ = 1, 6 do
        if id == starterZones[1].map or id == starterZones[2].map then
            return id
        end
        if not addon.Profile.id(id) or not types then
            return nil
        end
        local info = platform:read(maps.GetMapInfo, id)
        if type(info) ~= "table" then
            return nil
        end
        local mapType = platform:plain(info.mapType)
        if type(mapType) ~= "number" or (mapType ~= types.Micro and mapType ~= types.Zone) then
            return nil
        end
        id = platform:plain(info.parentMapID)
    end
end

local feralasZones = {
    {
        map = 1444,
        material = THICK_LEATHER,
        npc = 5292,
        npcName = "Feral Scar Yeti",
        materialName = "Thick Leather",
    },
}

-- FARM-SOURCES. Level and Skinning gates cover the top of each mob's
-- documented range. These descriptors identify zones, never spawn pins.
-- https://www.wowhead.com/forever/npc=3247/thunderhawk-hatchling
-- https://www.wowhead.com/forever/npc=3249/greater-thunderhawk
-- https://www.wowhead.com/forever/npc=4248/pesterhide-hyena
-- https://www.wowhead.com/forever/npc=6506/ravasaur-runner
local hatchling = {
    map = 1413,
    material = 2319,
    npc = 3247,
    npcName = "Thunderhawk Hatchling",
    materialName = "Medium Leather",
}
local barrensZones = { hatchling }
local barrensAlternatives = {
    hatchling,
    {
        map = 1413,
        material = 2319,
        npc = 3249,
        npcName = "Greater Thunderhawk",
        materialName = "Medium Leather",
    },
}
local leatherZones = {
    [2319] = { rank = 100, level = 20, zones = barrensZones },
    [4234] = {
        rank = 135,
        level = 27,
        zones = {
            {
                map = 1441,
                material = 4234,
                npc = 4248,
                npcName = "Pesterhide Hyena",
                materialName = "Heavy Leather",
            },
        },
    },
    [8170] = {
        rank = 250,
        level = 50,
        zones = {
            {
                map = 1449,
                material = 8170,
                npc = 6506,
                npcName = "Ravasaur Runner",
                materialName = "Rugged Leather",
            },
        },
    },
}

-- Beside the documented goals above: a creature for Light Leather, and one for
-- Thick Leather before the yetis of Feralas are within reach. From the hardest.
-- https://db.icy-veins.com/wow-forever/npcs/3099 (3246, 5425), 24 December 2026
local easierZones = {
    [LIGHT_LEATHER] = {
        {
            rank = 30,
            level = 11,
            zones = {
                {
                    map = 1413,
                    material = LIGHT_LEATHER,
                    npc = 3246,
                    npcName = "Fleeting Plainstrider",
                    materialName = "Light Leather",
                },
            },
        },
        {
            rank = 1,
            level = 5,
            zones = {
                {
                    map = 1411,
                    material = LIGHT_LEATHER,
                    npc = 3099,
                    npcName = "Dire Mottled Boar",
                    materialName = "Light Leather",
                },
            },
        },
    },
    [THICK_LEATHER] = {
        {
            rank = 210,
            level = 40,
            zones = {
                {
                    map = 1446,
                    material = THICK_LEATHER,
                    npc = 5425,
                    npcName = "Starving Blisterpaw",
                    materialName = "Thick Leather",
                },
            },
        },
    },
}

function Adapter.gatheringZones(recipeID, materialID, skinning, level, localMap)
    if
        not skinning
        or skinning.id ~= SKINNING
        or not addon.isInteger(skinning.rank, 1, 300)
        or not addon.SignalModel.level(level)
    then
        return nil
    end
    if recipeID == 2881 and materialID == SCRAPS then
        return localMap == starterZones[2].map and starterZonesMulgoreFirst or starterZones
    end
    -- The Thick Armor Kit keeps the documented sources of its own guide step.
    if recipeID ~= 10487 and materialID == THICK_LEATHER and Adapter.feralasEligible(skinning, level) then
        return feralasZones
    end
    for _, row in ipairs(recipeID ~= 10487 and easierZones[materialID] or {}) do
        if skinning.rank >= row.rank and level >= row.level then
            return row.zones
        end
    end
    local entry = leatherZones[materialID]
    if not entry or skinning.rank < entry.rank or level < entry.level then
        return nil
    end
    if materialID == 2319 and skinning.rank >= 120 and level >= 24 then
        return barrensAlternatives
    end
    return entry.zones
end

-- Greater Thunderhawk (23–24) requires 115–120 Skinning. At 120–134
-- both levels are within 19 points of requirement.
-- Feral Scar Yeti (43–44) requires 215–220. At 220–249 its largest
-- margin is 34, within the documented skill-up range. Only the Ravasaur
-- Runner (49–50) is the goal for Rugged Leather, starting at rank 250.
-- https://www.foreverartisan.app/guides/skinning/#how-gathering-skill-ups-work
-- https://www.wowhead.com/forever/npc=5292/feral-scar-yeti
-- https://www.wowhead.com/forever/npc=6506/ravasaur-runner
local function leatherSkillup(materialID, skinning, faction, level)
    local source = leatherZones[materialID]
    if
        not skinning
        or skinning.id ~= SKINNING
        or not addon.isInteger(skinning.maximum, 1, 300)
        or not addon.isInteger(skinning.rank, 1, skinning.maximum)
        or not addon.SignalModel.level(level)
        or level < source.level
        or skinning.rank >= source.rank
    then
        return nil
    end
    local rugged = materialID == 8170
    if rugged and not Adapter.feralasEligible(skinning, level) then
        return nil
    end
    if skinning.rank == skinning.maximum then
        local unlock = addon.ProfessionAdvice.rankRoute(SKINNING, skinning.maximum, faction)
        if unlock and unlock.action == "trainer" and unlock.source and skinning.rank >= unlock.minimum then
            return {
                kind = "skinning_trainer",
                map = unlock.source.map,
                npc = unlock.source.npc,
                target = unlock.target,
                levelUnverified = unlock.levelUnverified,
            }
        end
        return nil
    end
    local target = math.min(skinning.maximum, source.rank)
    if rugged then
        local yeti = feralasZones[1]
        return { kind = "skinning_skillup", map = yeti.map, npc = yeti.npcName, target = target }
    end
    if materialID == 2319 then
        -- Ornery Plainstrider (16–17) requires 80–85. At 85–99 both
        -- levels remain within 19 points of requirement.
        if skinning.rank < 75 then
            return nil
        end
        if skinning.rank >= 80 and skinning.rank < 85 then
            -- Zhevra Charger (17–18): (level - 10) * 10 gives 80 at level 18.
            -- The NPC observation is from beta 70338.
            -- https://www.wowhead.com/forever/npc=3426/zhevra-charger
            -- https://www.wowhead.com/forever/guide/professions/skinning/overview-leveling
            -- https://www.wow-professions.com/forever/skinning-leveling-guide#75
            return {
                kind = "skinning_skillup",
                map = source.zones[1].map,
                npc = "Zhevra Charger",
                target = math.min(target, 85),
            }
        end
        local guidance = addon.RewardRecipeMaterials.progress(
            { professions = { values = { skinning } } },
            faction,
            level,
            SKINNING
        )
        if
            guidance.state == "gather"
            and guidance.map == 1413
            and guidance.npc == "Ornery Plainstrider"
            and guidance.minimumLevel == 16
            and guidance.maximumLevel == 17
        then
            -- The Forever guide recommends level 16–17 targets from
            -- 75 through 79. Ornery Plainstrider #3245 is catalogued in the Barrens.
            -- https://www.wow-professions.com/forever/skinning-leveling-guide#75
            -- https://wowforever.ninja/npcs/3245-ornery-plainstrider/
            return {
                kind = "skinning_skillup",
                map = guidance.map,
                npc = guidance.npc,
                target = skinning.rank < 80 and math.min(target, 80) or target,
            }
        end
        return nil
    end
    if skinning.rank < 120 then
        return nil
    end
    local guidance = addon.RewardRecipeMaterials.progress(
        { professions = { values = { skinning } } },
        faction,
        level,
        SKINNING
    )
    if
        guidance.state == "gather"
        and guidance.map == 1413
        and guidance.npc == "Greater Thunderhawk"
        and guidance.minimumLevel == 23
        and guidance.maximumLevel == 24
    then
        return { kind = "skinning_skillup", map = guidance.map, npc = guidance.npc, target = target }
    end
end

-- Forever #22331 consumes 6 Thick Leather and produces 1 Rugged Leather.
-- Its color thresholds are 225/225/225/225. The live reader must also
-- confirm the learned, ungated recipe does not grant points.
-- https://www.wowhead.com/forever/spell=22331/rugged-leather
local RUGGED_CONVERSION, RUGGED_LEATHER, THICK_PER_RUGGED = 22331, 8170, 6

local function ruggedConversion(capture)
    local recipe = capture and capture.recipes and capture.recipes.ruggedConversion
    return recipe
        and recipe.id == RUGGED_CONVERSION
        and recipe.conversionOnly == true
        and addon.isInteger(capture.rank, 225, 300)
        and recipe.item == RUGGED_LEATHER
        and recipe.outputMinimum == 1
        and recipe.outputMaximum == 1
        and matchesMaterials(recipe.materials, { { THICK_LEATHER, THICK_PER_RUGGED } })
end

-- The conversions the reading confirms as neutral, as { [item] = { quantity,
-- materials } }. `makes` adds what the saved recipes make (AuctionPrices.makes).
local function conversionsFor(capture, makes)
    local result = addon.copy(makes or {})
    -- Light Leather #2881 is already catalogued as three scraps per craft.
    -- Require a current, neutral schematic and a verified single-item yield.
    local light = capture.recipes and capture.recipes.lightConversion
    if
        light
        and light.id == 2881
        and light.conversionOnly == true
        and light.item == LIGHT_LEATHER
        and light.outputMinimum == 1
        and light.outputMaximum == 1
        and matchesMaterials(light.materials, { { SCRAPS, 3 } })
    then
        result[LIGHT_LEATHER] = { quantity = 1, materials = { { SCRAPS, 3 } } }
    end
    if ruggedConversion(capture) then
        result[RUGGED_LEATHER] = { quantity = 1, materials = { { THICK_LEATHER, THICK_PER_RUGGED } } }
    end
    return result
end

-- What the later steps take: the ones worked out from the context
-- (`route.later`), then those of the guide, at least one craft for each point.
local function laterNeeds(skill, faction, route)
    local steps = route.steps or {}
    local current, from = route.current, steps[1] and steps[#steps].to or 0
    local needs = addon.copy(route.later or {})
    local routeSkill = { id = skill.id, rank = skill.rank, maximum = skill.maximum }
    for index = (current or 300) + 1, 300 do
        local band = addon.RewardRecipeMaterials.leatherworkingRoute(routeSkill, faction, index)
        if not band then
            break
        end
        for _, row in ipairs(band.materials or verifiedReagents[band.recipe.id] or {}) do
            needs[row[1]] = (needs[row[1]] or 0)
                + row[2] * math.max(0, band.target - math.max(band.minimum, from))
        end
    end
    return needs
end

-- Up to `wanted` units of an item from what `free(id)` says is spare in the
-- bags, through other conversions too. Appends the convert actions in the
-- order to do them, takes the materials with `use(id, count)` and returns the
-- units made. `worth(id, make)` refuses a conversion that wastes money.
local function convert(id, wanted, makes, free, use, worth, actions, depth)
    -- What can be had of an item: spare units plus what can be made of them.
    local function potential(item, left)
        local count, make = free(item), left > 0 and makes[item]
        if not make or #make.materials ~= 1 or not worth(item, make) then
            return count
        end
        local input = make.materials[1]
        return count + math.floor(potential(input[1], left - 1) / input[2]) * make.quantity
    end
    local make = makes[id]
    if not make or wanted <= 0 or not worth(id, make) then
        return 0
    end
    local crafts = math.ceil(wanted / make.quantity)
    -- Only a conversion of one material goes through others: with more, two
    -- chains could count the same units.
    local deeper = #make.materials == 1 and depth or 0
    for _, row in ipairs(make.materials) do
        crafts = math.min(crafts, math.floor(potential(row[1], deeper) / row[2]))
    end
    if crafts < 1 then
        return 0
    end
    local inputs = {}
    for index, row in ipairs(make.materials) do
        local need = row[2] * crafts
        local short = need - free(row[1])
        if short > 0 then
            use(row[1], -convert(row[1], short, makes, free, use, worth, actions, deeper - 1))
        end
        use(row[1], need)
        inputs[index] = { id = row[1], quantity = need }
    end
    actions[#actions + 1] = {
        kind = "convert",
        item = id,
        quantity = crafts * make.quantity,
        consumed = inputs[1].quantity,
        input = inputs[1].id,
        inputs = inputs,
    }
    return crafts * make.quantity
end

local function always()
    return true
end

local function routeBatch(
    skill,
    capture,
    record,
    route,
    faction,
    skinning,
    level,
    observation,
    localMap,
    conversion
)
    local result = { scope = "slice", status = "outside_slice" }
    if skill.rank == skill.maximum then
        result.status = "at_cap"
        return result
    end
    local evidence, target, count, expected, detail = batchEvidence(route, skill.rank, skill.maximum)
    if evidence == "gap" then
        result.reason = detail
        return result
    end
    if not capture or capture.rank ~= skill.rank or capture.maximum ~= skill.maximum then
        result.status = "await_recipe_observation"
        return result
    end
    local recipe
    for _, row in ipairs(capture.recipes or {}) do
        if row.id == route.recipe.id then
            recipe = row
            break
        end
    end
    local difficulty = recipe and recipe.difficulty
    local readable = difficulty == "optimal" or difficulty == "medium" or difficulty == "easy"
    local compatible = readable and (evidence ~= "exact" or difficulty == "optimal")
    if not recipe or recipe.skillUpConfirmed ~= true or recipe.gates ~= "clear" or not compatible then
        local waiting = {
            exact = "await_eligible_orange_recipe",
            estimate = "await_eligible_estimate_recipe",
            conditional = "await_eligible_attempt_recipe",
        }
        result.status = waiting[evidence]
        return result
    end
    if not matchesMaterials(recipe.materials, expected) then
        result.status = "unverified_materials"
        return result
    end
    if evidence == "conditional" then
        if not route.advised and route.recipe.id == 10487 and skill.rank == 195 and target == 205 then
            -- Crix's Forever guide estimates 15+ kits from 195 to 205.
            evidence, count, detail = "estimate", 15, "Crix: Thick Armor Kit 195–205 (15+)"
        else
            for _, material in ipairs(expected) do
                if route.advised or vendorReagents[material[1]] then
                    -- Bundle supplies for up to five attempts. This is a shopping
                    -- budget; a chosen recipe brings its average crafts for them.
                    count = route.advised and route.lot or math.min(5, target - skill.rank)
                    break
                end
            end
        end
    end
    local inventory = record and record.farmInventory
    local pending = (record and record.farmPending) or {}
    if not inventory or not inventory.bags or pending.bags then
        result.status = "await_inventory"
        return result
    end

    local reserve = observation
        and not pending[observation.source]
        and observedReserve(inventory, observation)
    -- Spare units of an item: neither this batch nor a later step takes them.
    local makes = conversionsFor(capture, conversion and conversion.makes)
    local worth = conversion and conversion.worth or always
    local spare, later = {}, laterNeeds(skill, faction, route)
    local function free(id)
        if spare[id] == nil then
            local units = (materialInBags(inventory.bags, id) or 0) - (later[id] or 0)
            for _, material in ipairs(expected) do
                if material[1] == id then
                    units = units - material[2] * count
                end
            end
            spare[id] = math.max(0, units)
        end
        return spare[id]
    end
    local function use(id, quantity)
        spare[id] = free(id) - quantity
    end
    -- What a bank or mailbox holds: the units, the units not yet read by this
    -- plan (`saved`), or nil and true when it has to be opened first.
    -- Purchases on their way are in the mail too, whatever its last read says.
    local function bought(source, id)
        local units = source == "mailbox" and addon.AuctionPurchases.bought(record, id) or 0
        return units > 0 and units or nil
    end
    local function reserved(source, id)
        local coming = bought(source, id)
        if inventory[source] then
            local saved = not pending[source] and materialInBags(reserveSnapshot(inventory, source), id)
            return saved and saved + (coming or 0) or coming, not saved
        elseif coming then
            return coming, false
        elseif source == "bank" and not pending.bank and conversion and conversion.bank then
            local units = conversion.bank(id)
            return units and units > 0 and units or nil, false
        end
        return nil, false
    end
    local rows, shortages = {}, {}
    local verify, withdraw, converted = false, false, false
    -- Making a material when only some of its own are at hand. The others get a
    -- row each (`makes` = { item, quantity }). Returns the units it will give.
    local inputs, byInput, direct = {}, {}, {}
    for _, material in ipairs(expected) do
        direct[material[1]] = true
    end
    local function produce(row, wanted)
        local make = makes[row.id]
        for _, input in ipairs(make.materials) do
            if direct[input[1]] then
                return 0
            end
        end
        local crafts, lacking = conversion.part(row.id, make, math.ceil(wanted / make.quantity), function(id)
            local units = free(id)
            for _, source in ipairs(reserveSources) do
                units = units + (reserved(source, id) or 0)
            end
            return units - (byInput[id] and byInput[id].quantity or 0)
        end)
        row.lacking = lacking
        local ready = crafts
        for _, input in ipairs(make.materials) do
            ready = math.min(ready, math.floor(free(input[1]) / input[2]))
        end
        -- With everything in the bags it is a conversion to do at once.
        if crafts <= ready then
            return 0
        end
        local units = math.min(wanted, crafts * make.quantity)
        for _, input in ipairs(make.materials) do
            local id = input[1]
            local entry = byInput[id]
            if not entry then
                entry = { id = id, quantity = 0, inBags = free(id) }
                entry.target = { item = row.id, quantity = 0 }
                byInput[id], inputs[#inputs + 1] = entry, entry
            end
            entry.quantity = entry.quantity + input[2] * crafts
            if entry.target.item == row.id then
                entry.target.quantity = entry.target.quantity + units
            end
        end
        return units
    end
    local function add(id, total, inBags, locations, purpose)
        local remaining = total - math.min(inBags, total)
        local inReserve = reserve and materialInBags(reserve, id)
        local row = {
            id = id,
            total = total,
            inBags = inBags,
            bagsObservedAt = inventory.bags.observedAt,
            locations = locations,
            makes = purpose,
            actions = {},
        }
        local actions = row.actions
        if inBags > 0 then
            actions[#actions + 1] = { kind = "in_bags", quantity = math.min(total, inBags) }
        end
        if inReserve and inReserve > 0 and remaining > 0 then
            local quantity = math.min(remaining, inReserve)
            actions[#actions + 1] = {
                kind = "withdraw",
                source = observation.source,
                quantity = quantity,
                observedAt = reserve.observedAt,
            }
            withdraw = true
            remaining = remaining - quantity
        end
        if inReserve then
            row.reserves = { [observation.source] = inReserve }
        end
        -- The last complete read of bank and mail counts as stock. One that
        -- changed since, or that lacks the item's count, has to be opened.
        local unread
        for _, source in ipairs(reserveSources) do
            local saved, closed
            if not reserve or source ~= observation.source or inReserve == nil then
                saved, closed = reserved(source, id)
            else
                saved = bought(source, id)
            end
            if closed then
                unread = unread or source
            end
            if saved then
                row.reserves = row.reserves or {}
                row.reserves[source] = (row.reserves[source] or 0) + saved
                local quantity = math.min(remaining, saved)
                local last = actions[#actions]
                if quantity > 0 and last and last.kind == "withdraw" and last.source == source then
                    last.quantity, remaining = last.quantity + quantity, remaining - quantity
                elseif quantity > 0 then
                    actions[#actions + 1] =
                        { kind = "withdraw", source = source, quantity = quantity, saved = true }
                    withdraw, remaining = true, remaining - quantity
                end
            end
        end
        local made = 0
        -- What the bags can be turned into, also when it covers only a part.
        -- Production counts only after an actual bag read. An unread bank or
        -- mailbox may hold the item itself: it is opened first.
        if remaining > 0 and not unread and makes[id] and not purpose and conversion and conversion.part then
            made = produce(row, remaining)
            remaining = remaining - made
        end
        if remaining > 0 and not unread and makes[id] and made == 0 then
            made = convert(id, remaining, makes, free, use, worth, actions, 3)
            if made > 0 then
                remaining, converted = math.max(0, remaining - made), true
            elseif not worth(id, makes[id]) then
                -- Possible, but dearer than buying: the view says so.
                local refused = {}
                local possible = convert(
                    id,
                    remaining,
                    { [id] = makes[id] },
                    free,
                    function() end,
                    always,
                    refused,
                    0
                )
                row.refused = possible > 0 and refused[1] or nil
            end
        end
        if remaining > 0 then
            row.uncovered = remaining
            if unread then
                -- What is missing is unknown until that reserve is read.
                actions[#actions + 1] = { kind = "verify_reserve", source = unread, quantity = remaining }
                row.needsReserve, verify = true, true
            else
                row.missing, shortages[id] = remaining, remaining
            end
        end
        rows[#rows + 1] = row
    end
    for _, material in ipairs(expected) do
        local id = material[1]
        local inBags, locations = materialInBags(inventory.bags, id)
        if inBags == nil then
            result.status = "await_inventory"
            return result
        end
        add(id, material[2] * count, inBags, locations)
    end
    -- The materials to complete before making another one, after those above.
    for _, input in ipairs(inputs) do
        local _, locations = materialInBags(inventory.bags, input.id)
        add(input.id, input.quantity, input.inBags, locations, input.target)
    end
    local profile
    -- The catalog recommends Feralas. Use its documented level 43–44 yeti
    -- example only with the conservative 220 Skinning band and level 44.
    if Adapter.feralasEligible(skinning, level) then
        profile = { professions = { values = { skinning } } }
    end
    local _, _, sources = addon.RewardRecipeMaterials.mediumKitSources({
        state = "short",
        recipe = { id = route.recipe.id, item = route.preview and route.preview.item },
        shortages = shortages,
    }, profile, faction, level)
    local sourceEvidence = {}
    for _, source in ipairs(sources or {}) do
        sourceEvidence[source.id] = source.evidence
    end
    for _, row in ipairs(rows) do
        local zones = Adapter.gatheringZones(route.recipe.id, row.id, skinning, level, localMap)
        if row.makes then
            -- Chosen by its price: it is bought, not gathered.
            zones = nil
        end
        local candidate = zones and zones[1]
        row.zones = zones
        if shortages[row.id] then
            local known = sourceEvidence[row.id] or {}
            local sold = conversion and conversion.vendor
            local vendor = known.vendor
                or vendorReagents[row.id]
                or not tradeableReagents[row.id]
                    and (sold and sold(row.id) or addon.ProfessionCosts.supply(row.id) ~= nil)
            -- A recipe chosen by price may ask for any material. What no merchant
            -- sells is looked for at the auction house, also without a documented
            -- source: a missing material always has a step, or the guide would
            -- stand still.
            row.actions[#row.actions + 1] = {
                kind = "purchase",
                conditional = true,
                source = vendor and "vendor" or "auction",
                quantity = row.missing,
                priceKnown = false,
            }
            if row.makes then
                row.gatheringSource = "price"
            elseif candidate then
                row.actions[#row.actions + 1] = {
                    kind = "gather",
                    conditional = true,
                    quantity = row.missing,
                    map = candidate.map,
                    npc = candidate.npc,
                    zone = candidate,
                    alternative = zones[2],
                }
            elseif known.farming then
                row.actions[#row.actions + 1] = {
                    kind = "gather",
                    conditional = true,
                    quantity = row.missing,
                    map = 1444,
                    npc = 5292,
                }
            elseif
                row.id == LIGHT_LEATHER
                and skinning
                and skinning.id == SKINNING
                and addon.isInteger(skinning.rank, 1, 300)
                and addon.SignalModel.level(level)
            then
                local map, alternative = addon.ProfessionAdvice.leatherFarmMaps(row.id, skinning, level)
                if map then
                    row.actions[#row.actions + 1] = {
                        kind = "gather",
                        conditional = true,
                        quantity = row.missing,
                        map = map,
                        alternative = alternative,
                    }
                end
            elseif row.id == 2319 or row.id == 4234 or row.id == 8170 then
                local bridge = leatherSkillup(row.id, skinning, faction, level)
                if bridge then
                    row.actions[#row.actions + 1] = bridge
                end
            elseif row.id == THICK_LEATHER then
                row.gatheringSource = "unknown"
            elseif not vendor and conversion and conversion.place then
                -- Scales, cloth, elements: where GatheringPlaces documents them.
                local place = conversion.place(row.id)
                if place then
                    row.actions[#row.actions + 1] = {
                        kind = "gather",
                        conditional = true,
                        quantity = row.missing,
                        map = place.map,
                        text = place.text,
                        spot = place.how and place.how .. " · " .. place.zones or nil,
                    }
                end
            end
        end
    end

    result.status = withdraw and "withdraw"
        or verify and not next(shortages) and "verify_reserves"
        or next(shortages) and "needs_materials"
        or converted and "convert"
        or "covered"
    result.from, result.target, result.craftCount = skill.rank, target, count
    result.skillGainGuaranteed, result.recipe, result.materials = evidence == "exact", route.recipe.id, rows
    result.evidence = evidence
    if evidence == "estimate" then
        result.source = detail
    end
    if evidence == "conditional" then
        result.target = nil
        result.lotOnly, result.recalculateAfterCraft = true, true
        result.observedBagsAt = inventory.bags.observedAt
    end
    return result
end

function Adapter.plan(
    skill,
    capture,
    record,
    faction,
    skinning,
    level,
    observation,
    previous,
    localMap,
    route,
    conversion
)
    route = route or addon.RewardRecipeMaterials.leatherworkingRoute(skill, faction)
    if not route or skill.rank == 300 then
        return { scope = "slice", status = "outside_slice" }
    end
    if skill.rank < skill.maximum and previous and previous.recalculateAfterCraft then
        local bags = record and record.farmInventory and record.farmInventory.bags
        if
            not bags
            or not addon.isInteger(bags.observedAt, 1, 4294967295)
            or bags.observedAt <= previous.observedBagsAt
        then
            return { scope = "slice", status = "await_craft_observation" }
        end
    end
    return routeBatch(
        skill,
        capture,
        record,
        route,
        faction,
        skinning,
        level,
        observation,
        localMap,
        conversion
    )
end

local function futureProjection(bands, current, observed, forSupply)
    local result = { steps = {} }
    local learned = {}
    local recipes = observed.capture and observed.capture.recipes or {}
    for _, recipe in ipairs(recipes) do
        learned[recipe.id] = recipe
    end
    local canConvert = ruggedConversion(observed.capture)
    local inventory = observed.record and observed.record.farmInventory
    local bags = inventory and inventory.bags
    local blocked = not current
        or not current.target
        or (
            current.status ~= "covered"
            and (not forSupply or (current.status ~= "needs_materials" and current.status ~= "withdraw"))
        )
    local remaining = {}
    if not blocked then
        for _, row in ipairs(current.materials) do
            remaining[row.id] = math.max(0, (materialInBags(bags, row.id) or 0) - row.total)
        end
        for _, row in ipairs(current.materials) do
            for _, action in ipairs(row.actions) do
                for _, input in ipairs(action.kind == "convert" and action.inputs or {}) do
                    local id = input.id
                    remaining[id] =
                        math.max(0, (remaining[id] or materialInBags(bags, id) or 0) - input.quantity)
                end
            end
        end
    end
    local function stock(id)
        if remaining[id] == nil then
            local amount = materialInBags(bags, id)
            remaining[id] = amount or false
        end
        return remaining[id]
    end

    for index = 2, math.min(3, #bands) do
        local band = bands[index]
        local step = { from = band.from, target = band.target, recipe = band.recipe }
        result.steps[#result.steps + 1] = step
        local recipe = learned[band.recipe.id]
        local observedReagents = {}
        for _, row in ipairs(band.materials or {}) do
            observedReagents[#observedReagents + 1] = { row.id, row.total / band.craftCount }
        end
        if band.lotOnly or band.state == "gap" then
            step.status = "quantity_unknown"
        elseif blocked then
            step.status = "upstream_unresolved"
        elseif band.beyondCap then
            step.status = "rank_locked"
        elseif
            not recipe
            or recipe.gates ~= "clear"
            or recipe.skillUpConfirmed ~= true
            or not matchesMaterials(recipe.materials, observedReagents)
        then
            step.status = "recipe_unverified"
        else
            step.status, step.craftCount, step.materials = band.state, band.craftCount, {}
            for _, row in ipairs(band.materials) do
                local available = stock(row.id)
                local reserved = available and math.min(available, row.total)
                step.materials[#step.materials + 1] = {
                    id = row.id,
                    total = row.total,
                    fromBags = reserved or nil,
                    missing = reserved and row.total - reserved or nil,
                }
                if reserved then
                    remaining[row.id] = available - reserved
                end
            end
        end
        blocked = blocked or not step.materials
    end

    -- Direct needs of both steps have priority. Only the unreserved Thick
    -- Leather can become Rugged Leather, and each batch consumes it once.
    if canConvert then
        for _, step in ipairs(result.steps) do
            for _, row in ipairs(step.materials or {}) do
                if row.id == RUGGED_LEATHER and row.missing and row.missing > 0 then
                    local thick = stock(THICK_LEATHER)
                    local crafts = thick and math.min(row.missing, math.floor(thick / THICK_PER_RUGGED)) or 0
                    if crafts > 0 then
                        local consumed = crafts * THICK_PER_RUGGED
                        remaining[THICK_LEATHER] = thick - consumed
                        row.fromConversion, row.missing = crafts, row.missing - crafts
                        step.conversion = {
                            recipe = RUGGED_CONVERSION,
                            crafts = crafts,
                            input = THICK_LEATHER,
                            consumed = consumed,
                            output = RUGGED_LEATHER,
                            produced = crafts,
                        }
                    end
                end
            end
        end
    end
    return result
end

-- The current lot keeps its own craft totals. A stop only extends its
-- procurement action with requirements from the same verified source.
function Adapter.supplyStop(current, projection, observed, choice, material, previous)
    if not projection or not current or not current.target then
        return nil
    end
    local kind = choice and choice.kind
    local reuse = previous
        and previous.rank == current.from
        and previous.recipe == current.recipe
        and (
            (not choice and current.status == "covered")
            or (kind == "purchase" and (previous.zone or previous.source == "bank"))
        )
    local stop
    if reuse then
        stop = previous
    elseif kind == "withdraw" and choice.source == "bank" then
        stop = { kind = kind, source = "bank" }
    elseif kind == "purchase" and choice.source == "vendor" then
        local vendor = observed.vendor(material.id)
        if vendor then
            stop = { kind = kind, source = "vendor", vendor = vendor }
        end
    elseif kind == "gather" and choice.zone then
        stop = { kind = kind, zone = choice.zone, item = material.id, zones = { choice.zone } }
    end
    if not stop then
        return nil
    end
    local inventory, observation = observed.record.farmInventory, observed.withdrawal
    local pending = observed.record.farmPending or {}
    local bank = stop.source == "bank"
        and not pending.bank
        and observation
        and observation.source == "bank"
        and observedReserve(inventory, observation)
    if stop.source == "bank" and not bank then
        return nil
    end

    local function matches(id, recipe)
        if stop.zone then
            local zones =
                Adapter.gatheringZones(recipe, id, observed.skinning, observed.level, observed.localMap)
            return stop.item == id and zones and zones[1] == stop.zone
        elseif stop.vendor then
            local vendor = observed.vendor(id)
            return vendor and vendor.map == stop.vendor.map and vendor.name == stop.vendor.name
        end
        return true
    end
    local rows, byItem = {}, {}
    local function entry(id)
        if not byItem[id] then
            local inBags = materialInBags(inventory.bags, id)
            if inBags == nil then
                return nil
            end
            local row = { id = id, inBags = inBags, quantity = 0, total = 0 }
            byItem[id], rows[#rows + 1] = row, row
        end
        return byItem[id]
    end
    for _, row in ipairs(current.materials) do
        if matches(row.id, current.recipe) then
            local item = entry(row.id)
            item.total = row.total
            for _, action in ipairs(row.actions) do
                if action.kind == stop.kind and action.source == stop.source then
                    item.quantity = action.quantity
                end
            end
        end
    end
    local added, estimated = false, current.evidence == "estimate"
    for _, step in ipairs(projection.steps) do
        for _, row in ipairs(step.materials or {}) do
            if row.missing and matches(row.id, step.recipe.id) then
                local item = entry(row.id)
                local missing = row.missing
                if bank then
                    local available = materialInBags(bank, row.id)
                    missing = math.min(missing, math.max(0, (available or 0) - item.quantity))
                end
                item.total = item.total + row.total - (row.fromConversion or 0)
                item.quantity = item.quantity + missing
                added = added or missing > 0
                estimated = estimated or (missing > 0 and step.status == "estimate")
            end
        end
    end
    if not added and (stop.zone or #rows < 2) then
        return nil
    end
    local active = {}
    for _, row in ipairs(rows) do
        if row.quantity > 0 then
            active[#active + 1] = row
        end
    end
    if #active == 0 then
        return nil
    end
    table.sort(active, function(a, b)
        return a.id < b.id
    end)
    return {
        kind = stop.kind,
        source = stop.source,
        zone = stop.zone,
        zones = stop.zones,
        item = stop.item,
        vendor = stop.vendor,
        rank = current.from,
        recipe = current.recipe,
        rows = active,
        estimated = estimated,
    }
end

-- Future entries describe catalog evidence. Only the observed current batch
-- allocates stock; future quantities must be replanned from a new observation.
function Adapter.coverage(skill, faction, level, observed)
    local model = addon.RewardRecipeMaterials
    local route = model.leatherworkingRoute(skill, faction)
    if not route then
        return nil
    end
    local result = { scope = "catalog", from = skill.rank, target = 300, bands = {} }
    local routeSkill = { id = skill.id, maximum = 300, rank = skill.rank }
    -- Up to the cap the steps worked out from the context, when there are any.
    for _, row in ipairs(observed and observed.route and observed.route.steps or {}) do
        local crafts = math.ceil(row.crafts)
        local step = {
            from = row.from,
            target = row.to,
            state = "estimate",
            recipe = { id = row.recipe.id, name = row.recipe.name, item = row.recipe.item },
            learn = row.recipe.learn,
            craftCount = crafts,
            beyondCap = false,
            materials = {},
            requiresRecipeObservation = true,
        }
        for _, material in ipairs(row.materials) do
            step.materials[#step.materials + 1] = { id = material[1], total = material[2] * crafts }
        end
        result.bands[#result.bands + 1] = step
        routeSkill.rank = row.to
    end
    while routeSkill.rank < 300 do
        local band = model.leatherworkingRoute(routeSkill, faction)
        local finish = band.target
        -- Split the observed cap if it falls within a catalog band. Beyond it,
        -- evidence describes the unlocked path, not the current ability.
        if routeSkill.rank < skill.maximum then
            finish = math.min(finish, skill.maximum)
        end
        local state, target, count, reagents, detail = batchEvidence(band, routeSkill.rank, finish)
        local step = {
            from = routeSkill.rank,
            target = target,
            state = state,
            reason = state == "gap" and detail or nil,
            recipe = band.recipe,
            craftCount = count,
            beyondCap = routeSkill.rank >= skill.maximum,
        }
        if count then
            step.materials = {}
            for _, material in ipairs(reagents) do
                step.materials[#step.materials + 1] = { id = material[1], total = material[2] * count }
            end
            step.requiresRecipeObservation = true
            if state == "estimate" then
                step.source = detail
            end
            if state == "conditional" then
                step.lotOnly = true
            end
        end
        result.bands[#result.bands + 1] = step
        routeSkill.rank = target
    end
    if skill.rank == skill.maximum then
        if skill.maximum == 300 then
            result.nextAction = { kind = "complete" }
        else
            local unlock = addon.ProfessionAdvice.rankRoute(skill.id, skill.maximum, faction)
            if unlock then
                local ready = addon.SignalModel.level(level)
                    and level >= unlock.level
                    and skill.rank >= unlock.minimum
                result.nextAction = {
                    kind = unlock.action,
                    source = unlock.source,
                    target = unlock.target,
                    minimum = unlock.minimum,
                    requiredLevel = unlock.level,
                    eligible = ready == true,
                    levelKnown = addon.SignalModel.level(level) == true,
                }
            else
                result.nextAction = { kind = "gap", reason = "undocumented_rank_unlock" }
            end
        end
    elseif observed then
        result.current = Adapter.plan(
            skill,
            observed.capture,
            observed.record,
            faction,
            observed.skinning,
            level,
            observed.withdrawal,
            observed.previous,
            observed.localMap,
            observed.route,
            observed.conversion
        )
        if observed.project then
            result.projection = futureProjection(result.bands, result.current, observed)
        end
        if observed.supply then
            result.supplyProjection = result.current.status == "covered" and result.projection
                or futureProjection(result.bands, result.current, observed, true)
        end
    end
    return result
end
