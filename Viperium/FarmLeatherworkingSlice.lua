local _, addon = ...
-- The guided Leatherworking batch, the model: what the saved bags, bank and mail
-- hold, how sure the crafts of a documented step are, and the way up to 300.
local Adapter = {}
addon.FarmLeatherworkingSlice = Adapter

-- The facts are in ViperiumDB/FarmLeatherworkingSliceData.lua.
local Data = addon.FarmLeatherworkingSliceData
local verifiedReagents = Data.verifiedReagents
Adapter.firstGray = Data.firstGray
local published = Data.published

-- The leathers the guide knows by name.
Adapter.leathers = { scraps = 2934, light = 2318, thick = 4304, rugged = 8170 }
-- Forever #22331 consumes 6 Thick Leather and produces 1 Rugged Leather.
-- Its color thresholds are 225/225/225/225. The live reader must also
-- confirm the learned, ungated recipe does not grant points.
-- https://www.wowhead.com/forever/spell=22331/rugged-leather
Adapter.rugged = { spell = 22331, thick = 6 }
-- Where units can wait besides the bags, in the order they are asked.
Adapter.reserves = { "bank", "mailbox" }

--- Count of an item in a complete bag snapshot, and where its piles lie: nil
--- when the snapshot is not readable.
function Adapter.inBags(bags, itemID)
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

-- The last read of the bank or of the mail, as a snapshot of bags.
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

Adapter.reserveSnapshot = reserveSnapshot

--- The reserve read together with the bags of now (Private:farmWithdrawal), nil
--- when one of the two has changed since.
function Adapter.observedReserve(inventory, observation)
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

--- Whether the materials the client shows are the expected { { item, quantity } }.
function Adapter.matchesMaterials(slots, expected)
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

-- How sure the crafts from `start` are: "exact" while orange, "estimate" with a
-- published or computed average, "conditional" for single attempts, "gap" when
-- nobody documented them. Then the rank they reach, the crafts, the materials
-- and the source, or the reason of the gap.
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

Adapter.batchEvidence = batchEvidence

--- Whether the reading of the profession confirms the conversion as neutral.
function Adapter.ruggedConversion(capture)
    local recipe = capture and capture.recipes and capture.recipes.ruggedConversion
    return recipe
        and recipe.id == Adapter.rugged.spell
        and recipe.conversionOnly == true
        and addon.isInteger(capture.rank, 225, 300)
        and recipe.item == Adapter.leathers.rugged
        and recipe.outputMinimum == 1
        and recipe.outputMaximum == 1
        and Adapter.matchesMaterials(recipe.materials, { { Adapter.leathers.thick, Adapter.rugged.thick } })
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
            result.projection = Adapter.projection(result.bands, result.current, observed)
        end
        if observed.supply then
            result.supplyProjection = result.current.status == "covered" and result.projection
                or Adapter.projection(result.bands, result.current, observed, true)
        end
    end
    return result
end
