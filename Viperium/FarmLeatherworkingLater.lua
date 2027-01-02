local _, addon = ...
-- What the steps after the guided Leatherworking batch take from what is left, and
-- the stop that gets their materials together with those of the batch.
local Adapter = addon.FarmLeatherworkingSlice
local materialInBags, matchesMaterials = Adapter.inBags, Adapter.matchesMaterials
local THICK_LEATHER, RUGGED_LEATHER = Adapter.leathers.thick, Adapter.leathers.rugged

function Adapter.projection(bands, current, observed, forSupply)
    local result = { steps = {} }
    local learned = {}
    local recipes = observed.capture and observed.capture.recipes or {}
    for _, recipe in ipairs(recipes) do
        learned[recipe.id] = recipe
    end
    local canConvert = Adapter.ruggedConversion(observed.capture)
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
                    local crafts = thick and math.min(row.missing, math.floor(thick / Adapter.rugged.thick))
                        or 0
                    if crafts > 0 then
                        local consumed = crafts * Adapter.rugged.thick
                        remaining[THICK_LEATHER] = thick - consumed
                        row.fromConversion, row.missing = crafts, row.missing - crafts
                        step.conversion = {
                            recipe = Adapter.rugged.spell,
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
        and Adapter.observedReserve(inventory, observation)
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
            -- `now` is the part of the quantity for the current stage.
            local row = { id = id, inBags = inBags, quantity = 0, now = 0, total = 0 }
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
                    item.quantity, item.now = action.quantity, action.quantity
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
