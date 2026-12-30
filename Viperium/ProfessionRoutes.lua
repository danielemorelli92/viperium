local _, addon = ...
local Routes = {}
addon.ProfessionRoutes = Routes

-- The facts are in ViperiumDB/ProfessionRoutesData.lua.
local Data = addon.ProfessionRoutesData
local routes = Data.routes

-- Leveling routes 1-300 of the crafting professions without their own guided
-- path. The steps and the average number of crafts come from the community
-- guides of Wowhead for WoW Forever (stored copies of 22 December 2026): the
-- totals are averages, never a promise of skill points.

local function describe(id, route, index)
    local row = route[index]
    local following = route[index + 1]
    local step = {
        index = index,
        last = #route,
        minimum = row[1],
        target = following and following[1] or 300,
        disenchant = row.disenchant,
    }
    if not row.disenchant then
        step.recipe = {
            id = row[2],
            name = row[3],
            source = row.source or "trainer",
            pattern = row.pattern,
            npc = row.npc and row.npc.npc,
        }
        step.crafts, step.materials = row[4], row[5]
        step.place = row.npc
    end
    step.skill = id
    return step
end

-- The taught recipes of every route, { [spell] = English name }, and the
-- patterns its vendors sell, { [item] = true }.
function Routes.learnable()
    local taught, patterns = {}, {}
    for _, route in pairs(routes) do
        for _, row in ipairs(route) do
            if not row.disenchant and not row.source then
                taught[row[2]] = row[3]
            elseif row.source == "vendor" and row.pattern then
                patterns[row.pattern] = true
            end
        end
    end
    return taught, patterns
end

-- Calls visit(source, npc, pattern item, recipe spell) for every route recipe
-- learned from a vendor, a creature or a quest giver.
function Routes.recipeSources(visit)
    for _, route in pairs(routes) do
        for _, row in ipairs(route) do
            if row.npc and row.source and row.source ~= "trainer" and row.source ~= "known" then
                visit(row.source, row.npc, row.pattern, row[2])
            end
        end
    end
end

--- The patterns of the routes: { skill, pattern, spell, name, rank, cost,
--- place }. Without a place a pattern can only come from the auction house: it
--- is a drop, or its merchant asks for a reputation.
function Routes.patterns()
    local rows, seen = {}, {}
    for skill, route in pairs(routes) do
        for _, row in ipairs(route) do
            if row.pattern and not seen[row.pattern] then
                seen[row.pattern] = true
                local place = row.source == "vendor" and row.npc and not row.npc.note and row.npc or nil
                rows[#rows + 1] = {
                    skill = skill,
                    pattern = row.pattern,
                    spell = row[2],
                    name = row[3],
                    rank = row[1],
                    cost = place and addon.ProfessionCosts.pattern(row.pattern) or nil,
                    place = place,
                }
            end
        end
    end
    return rows
end

-- Adds the item IDs of every route's materials to `ids`.
function Routes.materials(ids)
    for _, route in pairs(routes) do
        for _, row in ipairs(route) do
            for _, reagent in ipairs(row[5] or {}) do
                ids[reagent[1]] = true
            end
        end
    end
end

function Routes.available(skill, faction)
    return type(skill) == "table"
        and routes[skill.id] ~= nil
        and faction == "Horde"
        and addon.isInteger(skill.maximum, 1, 300)
        and addon.isInteger(skill.rank, 1, skill.maximum)
end

-- The step of the current rank, or the inspected one. `remaining` is the
-- estimate of the crafts still to do before the step or the rank cap ends,
-- `finish` the rank they reach (nil beyond the cap).
function Routes.step(skill, faction, inspected)
    if not Routes.available(skill, faction) then
        return nil
    end
    local route = routes[skill.id]
    local current = #route
    while skill.rank < route[current][1] do
        current = current - 1
    end
    local index = inspected or current
    if not route[index] then
        return nil
    end
    local step = describe(skill.id, route, index)
    step.current = current
    local start = math.max(skill.rank, step.minimum)
    local finish = math.min(step.target, skill.maximum)
    if start < finish then
        step.finish = finish
        if step.crafts then
            local share = (finish - start) / (step.target - step.minimum)
            step.remaining = math.max(1, math.ceil(step.crafts * share))
        end
    end
    return step
end

--- The stage `index` of a route, whatever the rank.
function Routes.stage(id, index)
    local route = routes[id]
    return route and route[index] and describe(id, route, index) or nil
end

-- Where the recipe of a step is learned: its vendor, creature or quest
-- giver, else a trainer of that rank, in the player's city when it has one.
function Routes.learnAt(step, capital)
    if step.place then
        return step.place
    end
    if step.recipe and step.recipe.source == "trainer" then
        local advice = addon.ProfessionAdvice
        local trainer = advice.recipeTrainer(step.skill, step.minimum, nil, capital)
        if trainer or step.minimum < 225 then
            return trainer
        end
        local senior = advice.seniorTrainer(step.skill)
        if senior and step.skill == 333 then
            senior.note = "uldaman"
        end
        return senior
    end
end
