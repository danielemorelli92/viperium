local _, addon = ...
local Planner = {}
addon.FarmSlicePlanner = Planner

local MAX_ITEM = 4294967295

local function copy(values)
    local result = {}
    for key, value in pairs(values) do
        result[key] = value
    end
    return result
end

local function append(values, value)
    local result = copy(values)
    result[#result + 1] = value
    return result
end

local function validMaterials(materials)
    if type(materials) ~= "table" or #materials < 1 or #materials > 8 then
        return false
    end
    local seen = {}
    for index = 1, #materials do
        local row = materials[index]
        if
            type(row) ~= "table"
            or not addon.isInteger(row[1], 1, MAX_ITEM)
            or not addon.isInteger(row[2], 1, 32)
            or seen[row[1]]
        then
            return false
        end
        seen[row[1]] = true
    end
    return true
end

-- Materials use the existing { itemID, quantity } catalog rows. Only explicit,
-- eligible one-point transitions and one optional skill-neutral conversion
-- belong to this offline slice. A missing stock key means unobserved.
local function validate(input)
    if
        type(input) ~= "table"
        or not addon.isInteger(input.cap, 1, 300)
        or not addon.isInteger(input.rank, 1, input.cap)
        or not addon.isInteger(input.target, input.rank, math.min(input.cap, input.rank + 2))
        or type(input.stock) ~= "table"
        or type(input.recipes) ~= "table"
        or #input.recipes > 8
    then
        return nil
    end
    for id, quantity in pairs(input.stock) do
        if not addon.isInteger(id, 1, MAX_ITEM) or not addon.isInteger(quantity, 0, 10000000) then
            return nil
        end
    end
    local conversion = input.conversion
    if
        conversion
        and (
            type(conversion) ~= "table"
            or not validMaterials(conversion.materials)
            or not validMaterials({ conversion.output })
            or #conversion.materials ~= 1
            or conversion.materials[1][1] == conversion.output[1]
        )
    then
        return nil
    end
    local recipes, seen = {}, {}
    for index = 1, #input.recipes do
        local recipe = input.recipes[index]
        if
            type(recipe) ~= "table"
            or not addon.isInteger(recipe.id, 1, MAX_ITEM)
            or seen[recipe.id]
            or not addon.isInteger(recipe.from, 1, 299)
            or recipe.to ~= recipe.from + 1
            or not validMaterials(recipe.materials)
        then
            return nil
        end
        seen[recipe.id] = true
        recipes[index] = recipe
    end
    table.sort(recipes, function(a, b)
        return a.id < b.id
    end)
    return recipes
end

local function spend(state, materials, count, observed)
    local uses = {}
    for _, row in ipairs(materials) do
        local id, needed = row[1], row[2] * count
        local fromStock = math.min(state.stock[id] or 0, needed)
        if fromStock > 0 then
            state.stock[id] = state.stock[id] - fromStock
        end
        local extra = needed - fromStock
        if extra > 0 then
            state.extra[id] = (state.extra[id] or 0) + extra
            if observed[id] == nil then
                state.unknown = state.unknown + extra
            else
                state.missing = state.missing + extra
            end
        end
        uses[#uses + 1] = { id = id, quantity = needed, fromStock = fromStock, unresolved = extra }
    end
    return uses
end

local function conversionChoices(recipe, conversion, stock)
    if conversion then
        local output = conversion.output
        for _, row in ipairs(recipe.materials) do
            if row[1] == output[1] then
                local short = math.max(0, row[2] - (stock[row[1]] or 0))
                return math.ceil(short / output[2])
            end
        end
    end
    return 0
end

local function better(state, best)
    if not best then
        return true
    end
    if (state.unknown == 0) ~= (best.unknown == 0) then
        return state.unknown == 0
    end
    return state.missing + state.unknown < best.missing + best.unknown
end

local function sourcesFor(input, id)
    local options = {}
    local sources = input.sources and input.sources[id]
    for _, source in ipairs(sources or {}) do
        if source.kind == "purchase" then
            local price = source.unitPrice
            options[#options + 1] = {
                kind = "purchase",
                priceKnown = addon.isInteger(price, 0, MAX_ITEM),
                unitPrice = addon.isInteger(price, 0, MAX_ITEM) and price or nil,
            }
        elseif
            source.kind == "gather"
            and source.eligible == true
            and source.profession
            and input.professions
            and input.professions[source.profession] == true
        then
            options[#options + 1] = { kind = "gather", profession = source.profession }
        end
    end
    return options
end

function Planner.plan(input)
    local result = { scope = "slice", status = "invalid_input" }
    local recipes = validate(input)
    if not recipes then
        return result
    end
    result.from, result.target, result.cap = input.rank, input.target, input.cap

    local best, uncertain
    local function search(rank, state)
        if rank == input.target then
            uncertain = uncertain or state.unknown > 0
            if better(state, best) then
                best = state
            end
            return
        end
        for _, recipe in ipairs(recipes) do
            if recipe.from == rank and recipe.eligible == true then
                -- Stable ties follow recipe ID, then favor the applicable conversion
                -- over sourcing its output directly. Prices do not rank paths.
                for count = conversionChoices(recipe, input.conversion, state.stock), 0, -1 do
                    local nextState = {
                        stock = copy(state.stock),
                        extra = copy(state.extra),
                        missing = state.missing,
                        unknown = state.unknown,
                        steps = state.steps,
                    }
                    if count > 0 then
                        local conversion = input.conversion
                        local uses = spend(nextState, conversion.materials, count, input.stock)
                        local id, quantity = conversion.output[1], conversion.output[2] * count
                        nextState.stock[id] = (nextState.stock[id] or 0) + quantity
                        nextState.steps = append(nextState.steps, {
                            kind = "conversion",
                            from = rank,
                            to = rank,
                            count = count,
                            uses = uses,
                            output = { id = id, quantity = quantity },
                        })
                    end
                    local uses = spend(nextState, recipe.materials, 1, input.stock)
                    nextState.steps = append(nextState.steps, {
                        kind = "craft",
                        id = recipe.id,
                        from = rank,
                        to = recipe.to,
                        uses = uses,
                    })
                    search(recipe.to, nextState)
                end
            end
        end
    end
    search(input.rank, { stock = copy(input.stock), extra = {}, missing = 0, unknown = 0, steps = {} })

    if not best then
        result.status = "no_route"
        return result
    end
    result.steps, result.requirements = best.steps, {}
    result.status = "ready"
    if best.missing + best.unknown > 0 then
        result.status = uncertain and "stock_unknown" or "needs_materials"
    end
    local ids = {}
    for id in pairs(best.extra) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local known = input.stock[id] ~= nil
        result.requirements[#result.requirements + 1] = {
            id = id,
            missing = known and best.extra[id] or nil,
            toVerify = not known and best.extra[id] or nil,
            sources = known and sourcesFor(input, id) or {},
        }
    end
    return result
end
