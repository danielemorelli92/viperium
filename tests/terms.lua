local _, _, equal, test = ...
local questIT = assert(loadfile("tests/questit.lua"))()

-- The addon up to Terms.lua, with the given QuestIT.
local function load(root)
    local env = setmetatable({ QuestIT = root }, { __index = _G })
    env._G = env
    assert(loadfile("tests/database.lua"))()(env)
    local addon = {}
    for line in io.lines("Viperium/Viperium.toc") do
        if line:match("%.lua$") then
            setfenv(assert(loadfile("Viperium/" .. line)), env)("Viperium", addon)
            if line == "Terms.lua" then
                return addon
            end
        end
    end
end

local function strings(values, visit, seen)
    seen = seen or {}
    if seen[values] then
        return
    end
    seen[values] = true
    for key, value in pairs(values) do
        for _, part in ipairs({ key, value }) do
            if type(part) == "string" then
                visit(part)
            elseif type(part) == "table" then
                strings(part, visit, seen)
            end
        end
    end
end

local function check(addon, stamina, trinket, faction, druid)
    strings(addon, function(text)
        if text:find("{[^{}]*|") then
            error("not resolved: " .. text:sub(1, 200))
        end
    end)
    equal(addon.L.upgradeStats.stamina, stamina)
    equal(addon.L.goalsSlots.Trinket0Slot, trinket)
    equal(addon.L.recipeSourceBrief.alliance, faction)
    equal(addon.ClassGuideContent.classes[11].builds[3].name, druid)
end

test("names inside the texts are English unless QuestIT translates the interface", function()
    local broken = questIT()
    broken.Core.Italian = function()
        error("changed")
    end
    for _, root in ipairs({ false, {}, "QuestIT", questIT(false), questIT(true, false), broken }) do
        check(load(root), "Stamina", "Trinkets", "Asta (solo Alliance)", "Bear")
    end
end)

test("names inside the texts are Italian with QuestIT active", function()
    check(load(questIT()), "Tempra", "Monili", "Asta (solo Alleanza)", "Orso")
end)
