local source = assert(arg[1], "Pass the path to the Viperium runtime directory")
local addon = {}
for _, file in ipairs({ "Base", "SignalModel", "ProfessionAdvice", "RewardRecipeMaterials" }) do
    assert(loadfile(source .. "/" .. file .. ".lua"))("Viperium", addon)
end

local cases = {
    {
        name = "First Aid 225/225, level 34",
        id = 129,
        cap = 225,
        level = 34,
        action = "quest",
        quest = 6622,
        gate = 35,
        target = 300,
        state = "level",
        requirement = 35,
    },
    {
        name = "First Aid 225/225, level 35, no lead quest recorded",
        id = 129,
        cap = 225,
        level = 35,
        action = "quest",
        quest = 6622,
        gate = 35,
        target = 300,
        state = "quest",
    },
    {
        name = "Cooking 150/150",
        id = 185,
        cap = 150,
        level = 35,
        action = "book",
        item = 16072,
        target = 225,
        state = "book",
    },
    {
        name = "Cooking explicitly unlearned (negative control)",
        id = 185,
        level = 35,
        state = "unlearned",
    },
    {
        name = "Fishing 150/150, level 19",
        id = 356,
        cap = 150,
        level = 19,
        action = "book",
        item = 16083,
        gate = 20,
        target = 225,
        state = "level",
        requirement = 20,
    },
    {
        name = "Fishing 150/150, level 20",
        id = 356,
        cap = 150,
        level = 20,
        action = "book",
        item = 16083,
        gate = 20,
        target = 225,
        state = "book",
    },
}

local failed = 0
local function check(errors, field, observed, expected)
    if observed ~= expected then
        errors[#errors + 1] = ("%s expected %s, got %s"):format(field, tostring(expected), tostring(observed))
    end
end

print("Profession unlock regression | " .. _VERSION .. " | " .. source)
for _, case in ipairs(cases) do
    local errors = {}
    local professions = { values = {}, removed = {} }
    if case.cap then
        professions.values[1] = { id = case.id, rank = case.cap, maximum = case.cap }
        local route = addon.ProfessionAdvice.rankRoute(case.id, case.cap, "Horde")
        if not route then
            errors[#errors + 1] = "Advice.rankRoute returned nil"
        else
            check(errors, "route.action", route.action, case.action)
            check(errors, "route.target", route.target, case.target)
            local key = case.quest and "quest" or "item"
            check(errors, "route.source." .. key, route.source and route.source[key], case.quest or case.item)
            if case.gate then
                check(errors, "route.level", route.level, case.gate)
            end
        end
    else
        professions.removed[case.id] = true
    end

    local progress =
        addon.RewardRecipeMaterials.progress({ professions = professions }, "Horde", case.level, case.id)
    check(errors, "progress.state", progress.state, case.state)
    check(errors, "progress.requirement", progress.requirement, case.requirement)
    check(errors, "progress.target", progress.target, case.target)
    if case.item then
        check(errors, "progress.book.item", progress.book and progress.book.item, case.item)
    elseif case.quest then
        check(errors, "progress.source.quest", progress.source and progress.source.quest, case.quest)
    end

    if #errors == 0 then
        print("PASS " .. case.name)
    else
        failed = failed + 1
        print("FAIL " .. case.name .. " | " .. table.concat(errors, " | "))
    end
end

print(("%d passed, %d failed"):format(#cases - failed, failed))
os.exit(failed == 0 and 0 or 1)
