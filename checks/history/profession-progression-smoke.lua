local source = assert(arg[1], "Pass the path to the Viperium runtime directory")
local addon = {}
for _, file in ipairs({ "Base", "SignalModel", "ProfessionAdvice", "RewardRecipeMaterials" }) do
    assert(loadfile(source .. "/" .. file .. ".lua"))("Viperium", addon)
end

local function progress(id, rank, cap, level)
    local profile = { professions = { values = { { id = id, rank = rank, maximum = cap } } } }
    return addon.RewardRecipeMaterials.progress(profile, "Horde", level, id)
end

local crafting = progress(165, 125, 150, 35)
assert(crafting.state == "craft" and crafting.recipe.id == 3780, "Leatherworking recipe progression")
local trainer = progress(165, 150, 150, 35)
assert(
    trainer.state == "trainer" and trainer.target == 225 and trainer.trainer == "Una",
    "Leatherworking rank unlock"
)
local gathering = progress(393, 100, 150, 35)
assert(
    gathering.state == "gather" and gathering.map == 1413 and gathering.npc == "Thunderhawk Hatchling",
    "Skinning gathering progression"
)
local skinningTrainer = progress(393, 150, 150, 35)
assert(skinningTrainer.state == "trainer" and skinningTrainer.target == 225, "Skinning rank unlock")
print("PASS Leatherworking and Skinning progression and rank unlocks")

for _, id in ipairs({ 185, 356 }) do
    local blocked = progress(id, 124, 150, 35)
    assert(blocked.state == "skill" and blocked.requirement == 125, "Book unlock below skill 125")
    local eligible = progress(id, 125, 150, 35)
    assert(eligible.state == "book" and eligible.target == 225, "Book unlock at skill 125")
end
print("PASS Cooking and Fishing books blocked at skill 124 and eligible at skill 125")
