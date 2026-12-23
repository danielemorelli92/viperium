local source = assert(arg[1], "Pass the path to the Viperium runtime directory")
local addon = {}
for _, file in ipairs({ "Base", "SignalModel", "ProfessionAdvice", "RewardRecipeMaterials" }) do
    assert(loadfile(source .. "/" .. file .. ".lua"))("Viperium", addon)
end

local cases = {
    { id = 129, trainer = "Arnok", npcID = 3373, map = 1454, book = 16084 },
    { id = 185, trainer = "Aska Mistrunner", npcID = 3026, map = 1456, book = 16072 },
    { id = 356, trainer = "Lumak", npcID = 3332, map = 1454, book = 16083 },
}

local failed = 0
for _, case in ipairs(cases) do
    local ok, message = pcall(function()
        local skill = { id = case.id, rank = 49, maximum = 75 }
        local profile = { professions = { values = { skill } } }
        local function readProgress(rank, cap, level)
            skill.rank, skill.maximum = rank, cap
            return addon.RewardRecipeMaterials.progress(profile, "Horde", level, skill.id)
        end

        local route =
            assert(addon.ProfessionAdvice.rankRoute(skill.id, 75, "Horde"), "missing Journeyman route")
        assert(
            route.minimum == 50 and route.target == 150 and route.level == nil,
            "incorrect rank requirements"
        )
        assert(route.source.npcID == case.npcID, "incorrect trainer NPC ID")
        local below = readProgress(49, 75)
        assert(below.state == "skill" and below.requirement == 50, "49/75 should require skill 50")
        for _, rank in ipairs({ 50, 75 }) do
            local eligible = readProgress(rank, 75)
            assert(eligible.state == "trainer" and eligible.target == 150, "expected trainer and cap 150")
            assert(
                eligible.trainer == case.trainer and eligible.map == case.map,
                "incorrect trainer destination"
            )
            assert(eligible.levelUnverified == true, "unverified level should be reported")
        end

        local reread = readProgress(75, 150, 35)
        assert(
            reread.state == "skill" and reread.requirement == 125 and reread.target == 225,
            "rereading cap 150 should advance to the Expert skill requirement"
        )
        assert(reread.book and reread.book.item == case.book, "incorrect Expert book after reread")
    end)
    print(("%s %s%s"):format(ok and "PASS" or "FAIL", case.trainer, ok and "" or " | " .. tostring(message)))
    if not ok then
        failed = failed + 1
    end
end
print(("%d passed, %d failed"):format(#cases - failed, failed))
os.exit(failed == 0 and 0 or 1)
