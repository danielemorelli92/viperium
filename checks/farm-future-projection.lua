local source = assert(arg[1])
local addon = {}
for _, name in ipairs({
    "Base",
    "Locale",
    "Profile",
    "SignalModel",
    "ProfessionAdvice",
    "RewardRecipeMaterials",
    "Platform",
    "RecipeReader",
    "FarmLeatherworkingSlice",
}) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end

local recipes = {
    [19071] = { item = 15086, slots = { { 8170, 12 }, { 2325, 1 }, { 14341, 1 } } },
    [19082] = { item = 15094, slots = { { 8170, 14 }, { 14047, 10 }, { 14341, 1 } } },
    [22331] = { item = 8170, slots = { { 4304, 6 } } },
}
local learned, disabled, canGain = true, false, false
local function owned()
    return { professionID = 165, professionName = "Leatherworking" }
end
local function no()
    return false
end
local platform = addon.Platform.new({
    C_TradeSkillUI = {
        IsTradeSkillReady = function()
            return true
        end,
        IsTradeSkillLinked = no,
        IsTradeSkillGuild = no,
        IsTradeSkillGuildMember = no,
        IsNPCCrafting = no,
        GetChildProfessionInfo = owned,
        GetProfessionInfoByRecipeID = owned,
        GetAllRecipeIDs = function()
            return { 22331, 19071, 19082 }
        end,
        GetRecipeInfo = function(id)
            if id == 22331 then
                return {
                    learned = learned,
                    disabled = disabled,
                    canSkillUp = canGain,
                    name = "Rugged Leather",
                }
            end
            return {
                learned = true,
                disabled = false,
                canSkillUp = true,
                relativeDifficulty = 0,
                name = "Recipe",
            }
        end,
        GetRecipeRequirements = function()
            return {}
        end,
        GetRecipeSchematic = function(id)
            local slots = {}
            for _, row in ipairs(recipes[id].slots) do
                slots[#slots + 1] =
                    { required = true, quantityRequired = row[2], reagents = { { itemID = row[1] } } }
            end
            return {
                recipeID = id,
                outputItemID = recipes[id].item,
                quantityMin = 1,
                quantityMax = 1,
                reagentSlotSchematics = slots,
            }
        end,
    },
})
local skill = { id = 165, rank = 270, maximum = 300 }
local stock = {
    { id = 8170, count = 190 },
    { id = 4304, count = 63 },
    { id = 2325, count = 5 },
    { id = 14341, count = 15 },
    { id = 14047, count = 100 },
}
local record = {
    farmInventory = {
        bags = { complete = true, observedAt = 101, containers = { [0] = { slots = stock } } },
        bank = { complete = true, observedAt = 101, containers = { [6] = { slots = {} } } },
        mailbox = { observedAt = 101, slots = {} },
    },
}
local adapter = addon.FarmLeatherworkingSlice
local function run(project, supply)
    local capture = { rank = skill.rank, maximum = skill.maximum }
    assert(addon.RecipeReader.scan(platform, 101, nil, function(id, rows)
        assert(id == 165 and #rows == 2)
        capture.recipes = rows
    end))
    return adapter.coverage(
        skill,
        "Horde",
        50,
        { record = record, capture = capture, project = project, supply = supply }
    )
end
local current = run(false)
assert(not current.projection and current.current.status == "covered")
local result = run(true)
assert(result.current.recipe == 19071 and result.current.target == 275)
assert(result.current.materials[1].total == 60 and result.current.craftCount == current.current.craftCount)
local first, second = table.unpack(result.projection.steps)
assert(#result.projection.steps == 2 and first.recipe.id == 19082 and first.status == "exact")
assert(first.from == 275 and first.target == 285 and first.craftCount == 10)
assert(first.materials[1].id == 8170 and first.materials[1].total == 140)
assert(
    first.materials[1].fromBags == 130
        and first.materials[1].fromConversion == 10
        and first.materials[1].missing == 0
)
assert(
    first.conversion.recipe == 22331 and first.conversion.consumed == 60 and first.conversion.produced == 10
)
assert(
    second.from == 285
        and second.status == "quantity_unknown"
        and not second.materials
        and not second.craftCount
)
assert(stock[1].count == 190 and stock[2].count == 63)
stock[1].count = 40
local supply = run(false, true)
local planned = supply.supplyProjection.steps[1]
assert(
    planned.materials[1].fromBags == 0
        and planned.materials[1].fromConversion == 10
        and planned.materials[1].missing == 130
        and planned.conversion.consumed == 60
)
skill.rank = 275
stock[1].count = 130
local reached = run(false).current
assert(reached.status == "convert")
local conversion = reached.materials[1].actions[2]
assert(
    conversion.kind == "convert"
        and conversion.input == 4304
        and conversion.consumed == 60
        and conversion.quantity == 10
)
stock[1].count = 190
skill.rank = 270
learned = false
first = run(true).projection.steps[1]
assert(not first.conversion and first.materials[1].missing == 10)
learned, disabled = true, true
assert(not run(true).projection.steps[1].conversion)
disabled, canGain = false, true
assert(not run(true).projection.steps[1].conversion)
canGain = false
skill.rank = 285
local gap = run(true)
assert(gap.current.lotOnly and gap.projection.steps[1].status == "upstream_unresolved")
assert(not gap.projection.steps[1].craftCount and not gap.projection.steps[1].materials)
print(
    "PASS FARM-NEXT: learned neutral conversion, current reservation, optional two-step projection and yellow boundary"
)
