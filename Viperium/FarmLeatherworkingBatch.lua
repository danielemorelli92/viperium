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

-- Up to `wanted` units of an item from what is spare in the bags, through other
-- conversions too. Appends the convert actions in the order to do them, takes the
-- materials with `from:use(id, count)` and returns the units made. `from` is a
-- Batch, or something else with its `makes`, `worth` (false for a conversion that
-- wastes money), `free` and `use`.
local function convert(from, id, wanted, actions, depth)
    -- What can be had of an item: spare units plus what can be made of them.
    local function potential(item, left)
        local count, make = from:free(item), left > 0 and from.makes[item]
        if not make or #make.materials ~= 1 or not from.worth(item, make) then
            return count
        end
        local input = make.materials[1]
        return count + math.floor(potential(input[1], left - 1) / input[2]) * make.quantity
    end
    local make = from.makes[id]
    if not make or wanted <= 0 or not from.worth(id, make) then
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
        local short = need - from:free(row[1])
        if short > 0 then
            from:use(row[1], -convert(from, row[1], short, actions, deeper - 1))
        end
        from:use(row[1], need)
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

-- What a recipe that is not ready yet waits for, by the evidence of its crafts.
local awaited = {
    exact = "await_eligible_orange_recipe",
    estimate = "await_eligible_estimate_recipe",
    conditional = "await_eligible_attempt_recipe",
}

-- Whether the recipe can be crafted for points now, with the colour its number
-- of crafts asks for.
local function eligible(recipe, evidence)
    local colour = recipe and recipe.difficulty
    local gives = colour == "optimal" or colour == "medium" or colour == "easy"
    return recipe ~= nil
        and recipe.skillUpConfirmed == true
        and recipe.gates == "clear"
        and gives
        and (evidence ~= "exact" or colour == "optimal")
end

-- The crafts of a step without a sure number: evidence, crafts, source. Supplies
-- are bundled for up to five attempts, a shopping budget; a recipe worked out by
-- ProfessionChoice brings its average crafts for them.
local function attempts(route, skill, target, materials)
    if not route.advised and route.recipe.id == 10487 and skill.rank == 195 and target == 205 then
        -- Crix's Forever guide estimates 15+ kits from 195 to 205.
        return "estimate", 15, "Crix: Thick Armor Kit 195–205 (15+)"
    end
    for _, material in ipairs(materials) do
        if route.advised or vendorReagents[material[1]] then
            return "conditional", route.advised and route.lot or math.min(5, target - skill.rank)
        end
    end
    return "conditional", 1
end

-- The crafts of this batch: { evidence, target, count, materials, source }. Nil
-- while the reading of the recipe does not agree with the documents, and then
-- `result` says what is missing.
local function crafts(skill, capture, route, result)
    local evidence, target, count, materials, detail = Adapter.batchEvidence(route, skill.rank, skill.maximum)
    if evidence == "gap" then
        result.reason = detail
        return nil
    end
    if not capture or capture.rank ~= skill.rank or capture.maximum ~= skill.maximum then
        result.status = "await_recipe_observation"
        return nil
    end
    local recipe
    for _, row in ipairs(capture.recipes or {}) do
        if row.id == route.recipe.id then
            recipe = row
            break
        end
    end
    if not eligible(recipe, evidence) then
        result.status = awaited[evidence]
        return nil
    end
    if not matchesMaterials(recipe.materials, materials) then
        result.status = "unverified_materials"
        return nil
    end
    if evidence == "conditional" then
        evidence, count, detail = attempts(route, skill, target, materials)
    end
    return { evidence = evidence, target = target, count = count, materials = materials, source = detail }
end

-- One batch while it is planned: `rows` are its materials with what to do for
-- each, `inputs` the materials to complete before making one of them.
local Batch = {}
Batch.__index = Batch

-- Nil until the bags have been read.
function Batch.new(lot, skill, route, faction, level, observed)
    local record, conversion = observed.record, observed.conversion or {}
    local inventory, pending = record and record.farmInventory, record and record.farmPending or {}
    if not inventory or not inventory.bags or pending.bags then
        return nil
    end
    local observation = observed.withdrawal
    local self = setmetatable({
        lot = lot,
        route = route,
        faction = faction,
        level = level,
        skinning = observed.skinning,
        localMap = observed.localMap,
        record = record,
        inventory = inventory,
        pending = pending,
        conversion = conversion,
        makes = conversionsFor(observed.capture, conversion.makes),
        worth = conversion.worth or always,
        later = laterNeeds(skill, faction, route),
        spare = {},
        rows = {},
        shortages = {},
        inputs = {},
        byInput = {},
        direct = {},
    }, Batch)
    -- The reserve read together with the bags, and which one it is.
    self.reserve = observation and not pending[observation.source] and observedReserve(inventory, observation)
    self.source = self.reserve and observation.source
    for _, material in ipairs(lot.materials) do
        self.direct[material[1]] = true
    end
    return self
end

-- Spare units of an item: neither this batch nor a later step takes them.
function Batch:free(id)
    if self.spare[id] == nil then
        local units = (materialInBags(self.inventory.bags, id) or 0) - (self.later[id] or 0)
        for _, material in ipairs(self.lot.materials) do
            if material[1] == id then
                units = units - material[2] * self.lot.count
            end
        end
        self.spare[id] = math.max(0, units)
    end
    return self.spare[id]
end

function Batch:use(id, quantity)
    self.spare[id] = self:free(id) - quantity
end

-- Purchases on their way are in the mail too, whatever its last read says.
function Batch:bought(source, id)
    local units = source == "mailbox" and addon.AuctionPurchases.bought(self.record, id) or 0
    return units > 0 and units or nil
end

-- What a bank or mailbox holds: the units, or nil and true when it has to be
-- opened first.
function Batch:reserved(source, id)
    local coming, bank = self:bought(source, id), self.conversion.bank
    if self.inventory[source] then
        local saved = not self.pending[source] and materialInBags(reserveSnapshot(self.inventory, source), id)
        return saved and saved + (coming or 0) or coming, not saved
    elseif coming then
        return coming, false
    elseif source == "bank" and not self.pending.bank and bank then
        local units = bank(id)
        return units and units > 0 and units or nil, false
    end
    return nil, false
end

-- The units of a material to make when only some of its own are at hand: the
-- others get a row each (`makes` = { item, quantity }).
function Batch:produce(row, wanted)
    local make = self.makes[row.id]
    for _, input in ipairs(make.materials) do
        if self.direct[input[1]] then
            return 0
        end
    end
    local times, lacking = self.conversion.part(row.id, make, math.ceil(wanted / make.quantity), function(id)
        local units = self:free(id)
        for _, source in ipairs(reserveSources) do
            units = units + (self:reserved(source, id) or 0)
        end
        return units - (self.byInput[id] and self.byInput[id].quantity or 0)
    end)
    row.lacking = lacking
    local ready = times
    for _, input in ipairs(make.materials) do
        ready = math.min(ready, math.floor(self:free(input[1]) / input[2]))
    end
    -- With everything in the bags it is a conversion to do at once.
    if times <= ready then
        return 0
    end
    local units = math.min(wanted, times * make.quantity)
    for _, input in ipairs(make.materials) do
        local id = input[1]
        local entry = self.byInput[id]
        if not entry then
            entry = { id = id, quantity = 0, inBags = self:free(id) }
            entry.target = { item = row.id, quantity = 0 }
            self.byInput[id], self.inputs[#self.inputs + 1] = entry, entry
        end
        entry.quantity = entry.quantity + input[2] * times
        if entry.target.item == row.id then
            entry.target.quantity = entry.target.quantity + units
        end
    end
    return units
end

-- Takes a material from the bank and from the mail. Returns the units still
-- missing, and the place to open first when nobody knows what it holds.
function Batch:withdraw(row, remaining)
    local id, actions = row.id, row.actions
    local inReserve = self.reserve and materialInBags(self.reserve, id)
    if inReserve and inReserve > 0 and remaining > 0 then
        local quantity = math.min(remaining, inReserve)
        actions[#actions + 1] = {
            kind = "withdraw",
            source = self.source,
            quantity = quantity,
            observedAt = self.reserve.observedAt,
        }
        self.withdraws, remaining = true, remaining - quantity
    end
    if inReserve then
        row.reserves = { [self.source] = inReserve }
    end
    -- The last complete read of bank and mail counts as stock. One that
    -- changed since, or that lacks the item's count, has to be opened.
    local unread
    for _, source in ipairs(reserveSources) do
        local saved, closed
        if inReserve and source == self.source then
            saved = self:bought(source, id)
        else
            saved, closed = self:reserved(source, id)
        end
        unread = unread or closed and source or nil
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
                self.withdraws, remaining = true, remaining - quantity
            end
        end
    end
    return remaining, unread
end

-- Makes a material with what the bags hold, also when it covers only a part.
-- Returns the units still missing.
function Batch:make(row, remaining)
    local id, make = row.id, self.makes[row.id]
    if not make then
        return remaining
    end
    local units = not row.makes and self.conversion.part and self:produce(row, remaining) or 0
    if units > 0 then
        return remaining - units
    end
    units = convert(self, id, remaining, row.actions, 3)
    if units > 0 then
        self.converts = true
        return math.max(0, remaining - units)
    elseif not self.worth(id, make) then
        -- Possible, but dearer than buying: the view says so.
        local refused = {}
        local dearer = { makes = { [id] = make }, worth = always, use = always }
        function dearer.free(_, item)
            return self:free(item)
        end
        row.refused = convert(dearer, id, remaining, refused, 0) > 0 and refused[1] or nil
    end
    return remaining
end

-- Adds a material { id, total, inBags, locations, makes } with what to do for it.
function Batch:add(row)
    row.bagsObservedAt, row.actions = self.inventory.bags.observedAt, {}
    if row.inBags > 0 then
        row.actions[1] = { kind = "in_bags", quantity = math.min(row.total, row.inBags) }
    end
    local remaining, unread = self:withdraw(row, row.total - math.min(row.inBags, row.total))
    -- Production counts only after an actual bag read. An unread bank or
    -- mailbox may hold the item itself: it is opened first.
    if remaining > 0 and not unread then
        remaining = self:make(row, remaining)
    end
    if remaining > 0 then
        row.uncovered = remaining
        if unread then
            -- What is missing is unknown until that reserve is read.
            row.actions[#row.actions + 1] = { kind = "verify_reserve", source = unread, quantity = remaining }
            row.needsReserve, self.verifies = true, true
        else
            row.missing, self.shortages[row.id] = remaining, remaining
        end
    end
    self.rows[#self.rows + 1] = row
end

-- The materials of the batch, then those to complete before making one of them.
-- False when the bags are not readable.
function Batch:collect()
    for _, material in ipairs(self.lot.materials) do
        local id = material[1]
        local inBags, locations = materialInBags(self.inventory.bags, id)
        if inBags == nil then
            return false
        end
        self:add({
            id = id,
            total = material[2] * self.lot.count,
            inBags = inBags,
            locations = locations,
        })
    end
    for _, input in ipairs(self.inputs) do
        local _, locations = materialInBags(self.inventory.bags, input.id)
        self:add({
            id = input.id,
            total = input.quantity,
            inBags = input.inBags,
            locations = locations,
            makes = input.target,
        })
    end
    return true
end

-- Where a missing material is gathered, as an action; nil when nobody documents
-- a place that suits the character. `known` are the documented sources.
function Batch:gathering(row, known, vendor)
    local id, skinning, level = row.id, self.skinning, self.level
    local function gather(action)
        action.kind, action.conditional, action.quantity = "gather", true, row.missing
        return action
    end
    local zone = row.zones and row.zones[1]
    if zone then
        return gather({ map = zone.map, npc = zone.npc, zone = zone, alternative = row.zones[2] })
    elseif known.farming then
        return gather({ map = 1444, npc = 5292 })
    elseif
        id == LIGHT_LEATHER
        and skinning
        and skinning.id == SKINNING
        and addon.isInteger(skinning.rank, 1, 300)
        and addon.SignalModel.level(level)
    then
        local map, alternative = addon.ProfessionAdvice.leatherFarmMaps(id, skinning, level)
        return map and gather({ map = map, alternative = alternative }) or nil
    elseif id == 2319 or id == 4234 or id == RUGGED_LEATHER then
        return Adapter.leatherSkillup(id, skinning, self.faction, level)
    elseif id ~= THICK_LEATHER and not vendor and self.conversion.place then
        -- Scales, cloth, elements: where GatheringPlaces documents them.
        local place = self.conversion.place(id)
        local spot = place and place.how and place.how .. " · " .. place.zones or nil
        return place and gather({ map = place.map, text = place.text, spot = spot }) or nil
    end
end

-- The documented sources of what is missing, by item.
function Batch:documented()
    local profile
    -- The catalog recommends Feralas. Use its documented level 43–44 yeti
    -- example only with the conservative 220 Skinning band and level 44.
    if Adapter.feralasEligible(self.skinning, self.level) then
        profile = { professions = { values = { self.skinning } } }
    end
    local route, result = self.route, {}
    local _, _, sources = addon.RewardRecipeMaterials.mediumKitSources({
        state = "short",
        recipe = { id = route.recipe.id, item = route.preview and route.preview.item },
        shortages = self.shortages,
    }, profile, self.faction, self.level)
    for _, source in ipairs(sources or {}) do
        result[source.id] = source.evidence
    end
    return result
end

-- Says where each missing material comes from: a purchase, and a place to gather
-- it when there is one.
function Batch:findSources()
    local documented, sold = self:documented(), self.conversion.vendor
    for _, row in ipairs(self.rows) do
        local id = row.id
        -- What is made was chosen by its price: its materials are bought.
        row.zones = not row.makes
                and Adapter.gatheringZones(self.route.recipe.id, id, self.skinning, self.level, self.localMap)
            or nil
        if self.shortages[id] then
            local known = documented[id] or {}
            local vendor = known.vendor
                or vendorReagents[id]
                or not tradeableReagents[id]
                    and (sold and sold(id, row.missing) or addon.ProfessionCosts.supply(id) ~= nil)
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
            local place = not row.makes and self:gathering(row, known, vendor) or nil
            row.actions[#row.actions + 1] = place
            if row.makes then
                row.gatheringSource = "price"
            elseif id == THICK_LEATHER and not place then
                row.gatheringSource = "unknown"
            end
        end
    end
end

-- What to do first with the whole batch.
function Batch:status()
    local short = next(self.shortages) ~= nil
    return self.withdraws and "withdraw"
        or self.verifies and not short and "verify_reserves"
        or short and "needs_materials"
        or self.converts and "convert"
        or "covered"
end

--- The current batch of { id, rank, maximum }: { status, from, target, craftCount,
--- materials, evidence, ... }. `observed` has what was read: `capture`, `record`
--- (saved bags, bank and mail), `withdrawal`, `skinning`, `localMap`, the `previous`
--- plan, the `route` step and the `conversion` rules of ProfessionChoice.
function Adapter.plan(skill, faction, level, observed)
    local route = observed.route or addon.RewardRecipeMaterials.leatherworkingRoute(skill, faction)
    local result = { scope = "slice", status = "outside_slice" }
    if not route or skill.rank == 300 then
        return result
    elseif skill.rank == skill.maximum then
        result.status = "at_cap"
        return result
    end
    local record, previous = observed.record, observed.previous
    if skill.rank < skill.maximum and previous and previous.recalculateAfterCraft then
        local bags = record and record.farmInventory and record.farmInventory.bags
        if
            not bags
            or not addon.isInteger(bags.observedAt, 1, 4294967295)
            or bags.observedAt <= previous.observedBagsAt
        then
            result.status = "await_craft_observation"
            return result
        end
    end
    local lot = crafts(skill, observed.capture, route, result)
    if not lot then
        return result
    end
    local batch = Batch.new(lot, skill, route, faction, level, observed)
    if not batch or not batch:collect() then
        result.status = "await_inventory"
        return result
    end
    batch:findSources()
    result.status, result.evidence = batch:status(), lot.evidence
    result.from, result.target, result.craftCount = skill.rank, lot.target, lot.count
    result.skillGainGuaranteed = lot.evidence == "exact"
    result.recipe, result.materials = route.recipe.id, batch.rows
    if lot.evidence == "estimate" then
        result.source = lot.source
    elseif lot.evidence == "conditional" then
        result.target = nil
        result.lotOnly, result.recalculateAfterCraft = true, true
        result.observedBagsAt = batch.inventory.bags.observedAt
    end
    return result
end
