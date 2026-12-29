local _, addon = ...
-- The plan of one guided Leatherworking batch: how many crafts, what of it is in
-- the bags, in the bank or in the mail, what to make and where the rest is from.
local Adapter = addon.FarmLeatherworkingSlice
local Data = addon.FarmLeatherworkingSliceData
local vendorReagents = Data.vendorReagents
local tradeableReagents = Data.tradeableReagents
local verifiedReagents = Data.verifiedReagents
local materialInBags, matchesMaterials = Adapter.inBags, Adapter.matchesMaterials
local reserveSources, reserveSnapshot, observedReserve =
    Adapter.reserves, Adapter.reserveSnapshot, Adapter.observedReserve
local SKINNING, SCRAPS, LIGHT_LEATHER = 393, Adapter.leathers.scraps, Adapter.leathers.light
local THICK_LEATHER, RUGGED_LEATHER = Adapter.leathers.thick, Adapter.leathers.rugged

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
    if Adapter.ruggedConversion(capture) then
        result[RUGGED_LEATHER] = { quantity = 1, materials = { { THICK_LEATHER, Adapter.rugged.thick } } }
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
    local evidence, target, count, expected, detail = Adapter.batchEvidence(route, skill.rank, skill.maximum)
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
                    and (sold and sold(row.id, row.missing) or addon.ProfessionCosts.supply(row.id) ~= nil)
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
                local bridge = Adapter.leatherSkillup(row.id, skinning, faction, level)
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
