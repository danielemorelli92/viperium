local source = assert(arg[1])
local addon = {}
for _, name in ipairs({ "Base", "FarmSlicePlanner" }) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end

-- Synthetic fixture authorized for the offline slice. These are not live item or recipe IDs.
local raw, refined, lw, skinning = 1, 2, 165, 393
local a = { id = 1, from = 298, to = 299, eligible = true, materials = { { refined, 2 } } }
local b = { id = 2, from = 298, to = 299, eligible = true, materials = { { raw, 3 } } }
local c = { id = 3, from = 299, to = 300, eligible = true, materials = { { refined, 2 }, { raw, 1 } } }
local input = {
    rank = 298,
    target = 300,
    cap = 300,
    recipes = { a, b, c },
    stock = { [raw] = 4, [refined] = 2 },
    professions = { [lw] = true },
    conversion = { materials = { { raw, 2 } }, output = { refined, 1 } },
    sources = {
        [raw] = { { kind = "purchase" }, { kind = "gather", profession = skinning, eligible = true } },
    },
}
local plan = addon.FarmSlicePlanner.plan

local function replay(result)
    local stock = { [raw] = input.stock[raw] or 0, [refined] = input.stock[refined] or 0 }
    local consumed, rank = {}, input.rank
    for _, step in ipairs(result.steps) do
        assert(step.from == rank)
        for _, use in ipairs(step.uses) do
            assert(use.quantity == use.fromStock + use.unresolved)
            assert(stock[use.id] >= use.fromStock)
            stock[use.id] = stock[use.id] - use.fromStock
            consumed[use.id] = (consumed[use.id] or 0) + use.unresolved
        end
        if step.kind == "conversion" then
            assert(step.to == rank)
            stock[step.output.id] = stock[step.output.id] + step.output.quantity
        else
            assert(step.to == rank + 1 and step.to <= input.cap)
            rank = step.to
        end
    end
    assert(rank == input.target)
    for _, requirement in ipairs(result.requirements) do
        assert(consumed[requirement.id] == (requirement.missing or requirement.toVerify))
        consumed[requirement.id] = nil
    end
    for _, quantity in pairs(consumed) do
        assert(quantity == 0)
    end
    return stock
end

local best = plan(input)
assert(best.scope == "slice" and best.status == "ready" and #best.requirements == 0)
assert(#best.steps == 2 and best.steps[1].id == b.id and best.steps[2].id == c.id)
local remaining = replay(best)
assert(remaining[raw] == 0 and remaining[refined] == 0)
assert(input.stock[raw] == 4 and input.stock[refined] == 2)

input.recipes = { c, a }
local fallback = plan(input)
assert(fallback.status == "needs_materials" and fallback.steps[1].id == a.id)
assert(
    #fallback.requirements == 1
        and fallback.requirements[1].id == raw
        and fallback.requirements[1].missing == 1
)
replay(fallback)

input.rank, input.stock, input.recipes = 299, { [raw] = 2, [refined] = 1 }, { c, b, a }
local nextPlan = plan(input)
assert(nextPlan.status == "needs_materials" and #nextPlan.steps == 2)
assert(nextPlan.steps[1].kind == "conversion" and nextPlan.steps[2].id == c.id)
assert(#nextPlan.requirements == 1 and nextPlan.requirements[1].id == raw)
local requirement = nextPlan.requirements[1]
assert(requirement.missing == 1 and #requirement.sources == 1)
assert(requirement.sources[1].kind == "purchase" and not requirement.sources[1].priceKnown)
assert(requirement.sources[1].unitPrice == nil)
replay(nextPlan)
input.professions[skinning] = true
requirement = plan(input).requirements[1]
assert(requirement.missing == 1 and requirement.sources[2].kind == "gather")
input.sources[raw][2].eligible = false
assert(#plan(input).requirements[1].sources == 1)

input.stock[raw] = nil
local unknown = plan(input)
assert(unknown.status == "stock_unknown")
replay(unknown)
input.conversion = nil
requirement = plan(input).requirements[1]
assert(requirement.id == raw and requirement.missing == nil and requirement.toVerify == 1)
input.stock[raw] = 0
assert(plan(input).status == "needs_materials" and plan(input).requirements[1].missing == 1)

input.rank, input.stock, input.target, input.cap = 298, { [raw] = 3, [refined] = 2 }, 299, 299
input.recipes = { b, a, c }
assert(plan(input).steps[1].id == a.id)
input.recipes = { a, c, b }
assert(plan(input).steps[1].id == a.id)
input.target = 300
assert(plan(input).status == "invalid_input")
input.target, input.rank = 299, 299
assert(plan(input).status == "ready" and #plan(input).steps == 0)
input.rank, input.recipes, input.cap, input.target = 299, { c }, 300, 300
c.eligible = false
assert(plan(input).status == "no_route")
c.to = 299
assert(plan(input).status == "invalid_input")
print(
    "PASS FARM-02A non-greedy route, isolated replan, conservation, sources, unknowns, ties, cap and transitions"
)
