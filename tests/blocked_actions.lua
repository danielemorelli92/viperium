local addon, World, equal, test = ...
local Windows, Reports = addon.GameWindows, addon.DataReports

local function guild()
    local world = World.new()
    local cores = {}
    for index, name in ipairs({ "Muzio", "Beta" }) do
        local player = world:player(name, index == 1 and 1 or 6)
        player.presence = 1
        if index == 1 then
            world:administrator(player)
        end
        cores[index] = world:connect(player)
    end
    world:step(60)
    return world, cores
end

-- The gamepad interface, a clock of our own for the delayed looks, and the
-- values the client would find marked.
local function gamepad(api, on)
    api.Enum = setmetatable({ InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 } }, { __index = api.Enum })
    api.C_InputInterfaceStyle = {
        GetCurrentStyle = function()
            return on and 1 or 0
        end,
    }
    local later, marks = {}, {}
    api.C_Timer = {
        After = function(_, run)
            later[#later + 1] = run
        end,
    }
    api.GamepadMode = { FrameControlsManager = { shownFrames = { {} } } }
    api.GamepadSharedUtility = { InputBindingManager = { bindingSetStack = {} } }
    api.issecurevariable = function(holder, key)
        if marks[key] and holder[key] ~= marks then
            return false, marks[key]
        end
        return true, nil
    end
    return marks,
        function()
            local run = table.remove(later, 1)
            if run then
                run()
            end
            return run ~= nil
        end
end

local window = {
    page = "dungeonLoot",
    onScreen = function()
        return true
    end,
}

test("a refused action is kept once, counted, and only when it is of Viperium", function()
    local _, cores = guild()
    local core = cores[2]
    gamepad(core.platform.api, true)
    Windows.start(core, window)
    for _ = 1, 3000 do
        Windows.refused("ADDON_ACTION_FORBIDDEN", "Viperium", "SetPreferredGamepadInteractTarget()")
    end
    Windows.refused("ADDON_ACTION_FORBIDDEN", "AnotherAddon", "TargetUnit()")
    local rows = Windows.list()
    equal(#rows, 1)
    equal(rows[1].method, "SetPreferredGamepadInteractTarget")
    equal(rows[1].count, 3000)
    equal(rows[1].page, "dungeonLoot")
    equal(rows[1].after, "none")
    equal(rows[1].gamepad, true)
    for index = 1, 50 do
        Windows.refused("ADDON_ACTION_BLOCKED", "Viperium", "Method" .. index)
    end
    equal(#Windows.list(), Windows.limit)
end)

test("the administrator gets a refusal with the differences, in words", function()
    local world, cores = guild()
    local pace, settle, spread = Reports.pace, Reports.settle, Reports.spread
    Reports.pace, Reports.settle, Reports.spread = 1, 0, 0
    gamepad(cores[2].platform.api, true)
    cores[2].platform.api.C_Timer = nil
    Windows.start(cores[2], window)
    Windows.did(cores[2].platform, "map")
    Windows.refused("ADDON_ACTION_FORBIDDEN", "Viperium", "SetPreferredGamepadInteractTarget()")
    Windows.tick()
    world:step(90)
    Reports.pace, Reports.settle, Reports.spread = pace, settle, spread
    local rows = addon.ReportList.rows(cores[1])
    equal(#rows, 1)
    equal(
        rows[1].detail,
        addon.ReportList.blocked("SetPreferredGamepadInteractTarget", "forbidden", "dungeonLoot", "map", true)
    )
    equal(rows[1].line:find("SetPreferredGamepadInteractTarget dungeonLoot map", 1, true) ~= nil, true)
    equal(rows[1].line:find("Beta", 1, true), nil)
    equal(#cores[2].dataReports:own().rows, 0)
end)

test("with the gamepad interface a mark is found at the action that left it", function()
    local _, cores = guild()
    local core = cores[2]
    local marks, later = gamepad(core.platform.api, true)
    Windows.start(core, window)
    Windows.did(core.platform, "map")
    equal(later(), true)
    equal(#Windows.list(), 0)
    marks.currentCoreBindingActive = "Viperium"
    marks.isUIFocused = "AnotherAddon"
    Windows.did(core.platform, "whisper")
    later()
    local rows = Windows.list()
    equal(#rows, 1)
    equal(
        rows[1].event .. " " .. rows[1].method .. " " .. rows[1].after,
        "marked currentCoreBindingActive whisper"
    )
    -- With mouse and keyboard nothing is read.
    gamepad(core.platform.api, false)
    Windows.did(core.platform, "map")
    equal(Windows.checking, nil)
end)

test("the windows of the client open from its own code with the gamepad interface", function()
    local _, cores = guild()
    local platform = cores[2].platform
    local api, calls = platform.api, {}
    local function note(name)
        return function(id)
            calls[#calls + 1] = name .. " " .. tostring(id)
        end
    end
    gamepad(api, true)
    api.OpenWorldMap = note("lua map")
    api.C_Map = setmetatable({ OpenWorldMap = note("map") }, { __index = api.C_Map })
    api.QuestMapFrame_OpenToQuestDetails = note("details")
    api.GetQuestUiMapID = function()
        return 1411
    end
    api.C_SuperTrack = { SetSuperTrackedQuestID = note("follow") }
    equal(addon.Navigation.openQuest(platform, 25), true)
    equal(table.concat(calls, ","), "map 1411,follow 25")
    gamepad(api, false)
    calls = {}
    equal(addon.Navigation.openQuest(platform, 25), true)
    equal(table.concat(calls, ","), "details 25")
end)

test("the sweep names the step that leaves a mark", function()
    local _, cores = guild()
    local core = cores[2]
    local marks, later = gamepad(core.platform.api, true)
    marks.isUIFocused = "Viperium"
    Windows.start(core, window)
    local opened, done = {}, 0
    local ui = {
        show = function() end,
        openGuidamiProfession = function()
            return false
        end,
    }
    function ui.navigate(_, page)
        opened[#opened + 1] = page
        if page == "upgrades" then
            marks.focusedFrame = "Viperium"
        end
    end
    local sweep = addon.BlockedSweep.new(core, ui, function()
        done = done + 1
    end)
    equal(sweep:start(), nil)
    while sweep.running do
        later()
    end
    equal(done, 1)
    equal(opened[#opened], "diagnostics")
    equal(sweep.rows[1].name, addon.L.blockedBefore)
    local found = {}
    for index = 2, #sweep.rows do
        if sweep.rows[index].state == "error" then
            found[#found + 1] = table.concat(sweep.rows[index].marks, ",")
        end
    end
    equal(table.concat(found, " "), "focusedFrame")
    gamepad(core.platform.api, false)
    equal(sweep:start(), "blockedNoGamepad")
end)
