local source = assert(arg[1])
local addon = {}
for _, name in ipairs({
    "Base",
    "Locale",
    "Profile",
    "SignalModel",
    "ProfessionAdvice",
    "RewardRecipeMaterials",
    "FarmSlicePlanner",
    "FarmLeatherworkingSlice",
}) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end
local adapter = addon.FarmLeatherworkingSlice
local skill = { id = 165, rank = 1, maximum = 300 }
local route = adapter.coverage(skill, "Horde", 44)
local spans, recipes = {}, {}
local expectedStart = 1
for _, step in ipairs(route.bands) do
    assert(step.from == expectedStart and step.target > step.from)
    expectedStart = step.target
    recipes[step.recipe.id] = true
    spans[step.state] = (spans[step.state] or 0) + 1
    if step.state == "gap" then
        assert(step.reason and not step.craftCount and not step.materials)
    else
        assert(step.craftCount and #step.materials > 0 and step.requiresRecipeObservation)
        for _, row in ipairs(step.materials) do
            assert(row.total > 0 and not row.inBags and not row.actions)
        end
        if step.state == "exact" then
            assert(step.craftCount == step.target - step.from)
        elseif step.state == "estimate" then
            assert(step.source)
        else
            assert(step.state == "conditional" and step.lotOnly and step.craftCount == 1)
        end
    end
    print(
        ("%03d–%03d %s %d %s"):format(
            step.from,
            step.target,
            step.state,
            step.recipe.id,
            step.reason or tostring(step.craftCount)
        )
    )
end
local recipeCount = 0
for _ in pairs(recipes) do
    recipeCount = recipeCount + 1
end
assert(expectedStart == 300 and recipeCount == 14)

local exact = { { 2, 20 }, { 40, 70 }, { 75, 115 }, { 125, 145 }, { 150, 195 }, { 205, 225 }, { 235, 285 } }
local estimates = { [1] = { 30, 35 }, [30] = { 40, 14 }, [225] = { 235, 20 }, [290] = { 300, 27 } }
local counts = { exact = 0, estimate = 0, conditional = 0, gap = 0 }
local conditionalVerified, conditionalAbsent = 0, 0
local emptyInventory = {
    farmInventory = {
        bags = { complete = true, observedAt = 100, containers = { [0] = { slots = {} } } },
        bank = {},
        mailbox = {},
    },
}
for rank = 1, 299 do
    skill.rank = rank
    local plan = adapter.coverage(skill, "Horde", 44)
    local first = plan.bands[1]
    local expected = estimates[rank] and "estimate" or "conditional"
    for _, interval in ipairs(exact) do
        if rank >= interval[1] and rank < interval[2] then
            expected = "exact"
        end
    end
    assert(first.from == rank and first.state == expected, tostring(rank))
    if estimates[rank] then
        assert(first.target == estimates[rank][1] and first.craftCount == estimates[rank][2])
    elseif expected == "conditional" then
        local rows = {}
        for _, row in ipairs(first.materials) do
            rows[#rows + 1] = { quantity = row.total, options = { { id = row.id } } }
        end
        local recipe = {
            id = first.recipe.id,
            materials = rows,
            difficulty = "medium",
            skillUpConfirmed = true,
            gates = "clear",
        }
        local capture = { rank = rank, maximum = 300, recipes = { recipe } }
        local lot = adapter.plan(skill, capture, emptyInventory, "Horde")
        if rank == 195 then
            assert(lot.evidence == "estimate" and lot.target == 205 and lot.craftCount == 15)
        else
            assert(
                lot.evidence == "conditional"
                    and lot.target == nil
                    and lot.lotOnly
                    and lot.craftCount >= 1
                    and lot.craftCount <= math.min(5, first.target - rank)
            )
        end
        conditionalVerified = conditionalVerified + 1
        capture.recipes = {}
        local missing = adapter.plan(skill, capture, emptyInventory, "Horde")
        assert(missing.status == "await_eligible_attempt_recipe" and not missing.materials)
        conditionalAbsent = conditionalAbsent + 1
    end
    counts[first.state] = counts[first.state] + 1
end
assert(counts.exact == 223 and counts.estimate == 4 and counts.conditional == 72 and counts.gap == 0)
assert(conditionalVerified == 72 and conditionalAbsent == 72)
assert(spans.exact == 11 and spans.estimate == 4 and spans.conditional == 5 and not spans.gap)

for _, cap in ipairs({ { 75, 150, 10, 3365 }, { 150, 225, 20, 3007 }, { 225, 300, 35, 11098 } }) do
    skill.rank, skill.maximum = cap[1], cap[1]
    local locked = adapter.coverage(skill, "Horde", cap[3] - 1)
    local ready = adapter.coverage(skill, "Horde", cap[3])
    assert(locked.nextAction.kind == "trainer" and not locked.nextAction.eligible)
    assert(ready.nextAction.target == cap[2] and ready.nextAction.eligible)
    assert(ready.nextAction.source.npcID == cap[4] and ready.bands[1].beyondCap)
    assert(not adapter.coverage(skill, "Horde").nextAction.levelKnown)
end
skill.rank, skill.maximum = 300, 300
local complete = adapter.coverage(skill, "Horde", 44)
assert(#complete.bands == 0 and complete.nextAction.kind == "complete")
skill.rank, skill.maximum = 225, 230
assert(adapter.coverage(skill, "Horde", 44).bands[1].state == "conditional")
assert(adapter.coverage(skill, "Alliance", 44) == nil)

print(
    ("PASS %d recipe bands; spans exact=%d estimate=%d conditional=%d gap=0; ranks exact=%d estimate=%d conditional=%d gap=%d; cap=1"):format(
        recipeCount,
        spans.exact,
        spans.estimate,
        spans.conditional,
        counts.exact,
        counts.estimate,
        counts.conditional,
        counts.gap
    )
)

local rug = {
    id = 19058,
    difficulty = "medium",
    skillUpConfirmed = true,
    gates = "clear",
    materials = { { quantity = 5, options = { { id = 8170 } } } },
}
skill.rank, skill.maximum = 225, 300
local capture = { rank = 225, maximum = 300, recipes = { rug } }
local record = {
    farmInventory = {
        bags = {
            complete = true,
            observedAt = 101,
            containers = {
                [0] = { slots = { { id = 8170, count = 70 } } },
            },
        },
        bank = { complete = true, observedAt = 91, containers = {} },
        mailbox = { observedAt = 91, slots = {} },
    },
}
local consulted = adapter.coverage(skill, "Horde", 44, { capture = capture, record = record })
assert(consulted.current.evidence == "estimate" and not consulted.current.skillGainGuaranteed)
assert(consulted.current.craftCount == 20 and consulted.current.materials[1].total == 100)
assert(consulted.current.materials[1].inBags == 70 and consulted.current.materials[1].uncovered == 30)
assert(consulted.bands[2].from == 235 and not consulted.bands[2].materials[1].inBags)
skill.rank, capture.rank = 226, 226
local one = adapter.plan(skill, capture, record, "Horde")
assert(one.evidence == "conditional" and one.materials[1].total == 5 and one.target == nil)
rug.difficulty = "trivial"
assert(adapter.plan(skill, capture, record, "Horde").status == "await_eligible_attempt_recipe")
local scraps = {
    id = 2881,
    difficulty = "optimal",
    skillUpConfirmed = true,
    gates = "clear",
    materials = { { quantity = 3, options = { { id = 2934 } } } },
}
skill.rank, capture.rank, capture.recipes = 1, 1, { scraps }
local early = adapter.plan(skill, capture, record, "Horde")
assert(early.target == 30 and early.craftCount == 35 and early.materials[1].total == 105)
skill.rank, capture.rank, scraps.difficulty = 20, 20, "medium"
assert(adapter.plan(skill, capture, record, "Horde").materials[1].total == 3)
capture.recipes = {}
assert(adapter.plan(skill, capture, record, "Horde").status == "await_eligible_attempt_recipe")
print("PASS observed estimate allocates current stock once and leaves future batches unallocated")
