local source = assert(arg[1], "Pass the Viperium runtime directory")
local addon = {}
for _, file in ipairs({ "Base", "Profile", "SignalModel", "ProfessionAdvice", "RewardRecipeMaterials" }) do
    assert(loadfile(source .. "/" .. file .. ".lua"))("Viperium", addon)
end

local model = addon.RewardRecipeMaterials
local skill = { id = 165, rank = 274, maximum = 300 }
local profile = { professions = { values = { skill } } }
local function recommendation(rank)
    skill.rank = rank
    return model.progress(profile, "Horde", 60, skill.id).recipe
end

assert(recommendation(274).id == 19071, "keep the preceding Headband band")
for _, rank in ipairs({ 275, 294, 295, 299 }) do
    local recipe = recommendation(rank)
    assert(
        recipe.id == 19082
            and recipe.source == "vendor"
            and recipe.pattern == 15756
            and recipe.npc == "Jase Farlane",
        ("missing buyable fallback at %d"):format(rank)
    )
end
assert(model.nextPoints(skill, nil, function()
    error("read without a capture")
end).state == "uncaptured")

local preferred = recommendation(275)
local belt = {
    id = 19092,
    difficulty = "optimal",
    skillUpConfirmed = true,
    gates = "clear",
    materials = { { quantity = 14, options = { { id = 8170 } } } },
}
local capture = { rank = 275, maximum = 300, recipes = { belt } }
local result = model.nextPoints(skill, capture, function()
    return 14
end, preferred.id)
assert(result.state == "covered" and result.recipe.id == 19092, "confirmed learned belt remains actionable")
print("PASS Leatherworking 274/275, 294/295 and 299: vendor fallback and learned belt preserved")
