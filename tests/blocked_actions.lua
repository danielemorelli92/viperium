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
    local line = addon.WhisperWindow.open
    addon.WhisperWindow.open = function() end
    local sweep = addon.BlockedSweep.new(core, ui, function()
        done = done + 1
    end)
    equal(sweep:start(), nil)
    while sweep.running do
        -- The client refuses something in the wait at the end.
        if sweep.index == #sweep.queue then
            Windows.refused("ADDON_ACTION_FORBIDDEN", "Viperium", "SetPreferredGamepadInteractTarget()")
        end
        later()
    end
    addon.WhisperWindow.open = line
    equal(sweep.rows[#sweep.rows].refused, true)
    sweep.rows[#sweep.rows] = nil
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

test("with the gamepad interface a whisper never touches the chat of the client", function()
    local _, cores = guild()
    local platform = cores[2].platform
    local api, calls, sent = platform.api, 0, {}
    Windows.start(cores[2], window)
    local told = api.ChatFrameUtil
    api.ChatFrameUtil = {
        SendTell = function()
            calls = calls + 1
        end,
    }
    api.C_ChatInfo = setmetatable({
        SendChatMessage = function(text, kind, _, name)
            sent[#sent + 1] = kind .. " " .. name .. " " .. text
        end,
    }, { __index = api.C_ChatInfo })
    local open, opened = addon.WhisperWindow.open, nil
    addon.WhisperWindow.open = function(_, name, text)
        opened = name .. " " .. tostring(text)
    end
    gamepad(api, true)
    Windows.whisper(platform, "Alfa", "ciao")
    addon.WhisperWindow.open = open
    equal(calls, 0)
    equal(opened, "Alfa ciao")
    gamepad(api, false)
    Windows.whisper(platform, "Alfa")
    equal(calls, 1)
    -- What the window sends, and when it keeps the text.
    local Line, text, shown = addon.WhisperWindow, "  ciao  ", true
    local frame, field, status = Line.frame, Line.field, Line.status
    Line.platform, Line.name = platform, "Alfa"
    Line.field = {
        GetText = function()
            return text
        end,
        SetText = function(_, value)
            text = value
        end,
    }
    Line.frame = {
        Hide = function()
            shown = false
        end,
        SetHeight = function() end,
    }
    Line.status = {
        GetText = function() end,
        SetText = function() end,
    }
    local locked = true
    api.C_ChatInfo.InChatMessagingLockdown = function()
        return locked
    end
    Line.send()
    equal(#sent, 0)
    equal(shown, true)
    locked = false
    Line.send()
    equal(table.concat(sent, ","), "WHISPER Alfa ciao")
    equal(shown, false)
    equal(text, "")
    Line.send()
    equal(#sent, 1)
    Line.frame, Line.field, Line.status = frame, field, status
    api.ChatFrameUtil = told
end)

test("a mark is found on the chat line and on the place a taken entry leaves", function()
    local _, cores = guild()
    local api = cores[2].platform.api
    gamepad(api, true)
    local stack = { {} }
    api.GamepadSharedUtility.InputBindingManager.bindingSetStack = stack
    api.issecurevariable = function(holder, key)
        if holder == stack and key == 2 or holder == api and key == "LAST_ACTIVE_CHAT_EDIT_BOX" then
            return false, "Viperium"
        end
        return true, nil
    end
    equal(table.concat(Windows.marks(cores[2].platform), ","), "bindingSetStack,LAST_ACTIVE_CHAT_EDIT_BOX")
end)

test("a field of ours never takes the keyboard from the chat with the gamepad interface", function()
    local _, cores = guild()
    local api, taken, current = cores[2].platform.api, 0, { chatFrame = {} }
    local field = {
        SetFocus = function()
            taken = taken + 1
        end,
    }
    api.GetCurrentKeyBoardFocus = function()
        return current
    end
    gamepad(api, true)
    Windows.start(cores[2], window)
    addon.Theme.focus(field)
    equal(taken, 0)
    current = {}
    addon.Theme.focus(field)
    current = nil
    addon.Theme.focus(field)
    equal(taken, 2)
    current = { chatFrame = {} }
    gamepad(api, false)
    addon.Theme.focus(field)
    equal(taken, 3)
end)

test("with the gamepad interface Escape and the chat have nothing of Viperium", function()
    local _, cores = guild()
    local platform, ran = cores[2].platform, {}
    local api = platform.api
    local _, later = gamepad(api, true)
    local told = api.ChatFrameUtil
    api.UISpecialFrames, api.SlashCmdList, api.hash_SlashCmdList = { "ClientFrame" }, {}, {}
    api.ChatFrameUtil = { DisplayHelpTextSimple = function() end }
    local hook = api.hooksecurefunc
    api.hooksecurefunc = function(holder, key, run)
        local before = holder[key]
        holder[key] = function(...)
            before(...)
            run(...)
        end
    end
    Windows.start(cores[2], window)
    Windows.closeOnEscape("ViperiumTestFrame")
    Windows.commands(platform, function(input)
        ran[#ran + 1] = input
    end)
    Windows.sync(platform)
    equal(#Windows.listed(platform), 0)
    equal(table.concat(api.UISpecialFrames, ","), "ClientFrame")
    equal(api.SLASH_VIPERIUM1, nil)
    -- The command still works, out of the call of the chat.
    local function typed(text)
        api.ChatFrameUtil.DisplayHelpTextSimple({
            editBox = {
                GetText = function()
                    return text
                end,
            },
        })
    end
    typed("/VM  ubrs ")
    equal(#ran, 0)
    later()
    typed("/viperium")
    later()
    typed("/vmx ubrs")
    equal(later(), false)
    equal(table.concat(ran, ","), "ubrs,")
    -- With mouse and keyboard both are there, and they go at the change.
    gamepad(api, false)
    Windows.sync(platform)
    local found = Windows.listed(platform)
    equal(addon.contains(found, "ViperiumTestFrame") and addon.contains(found, "/viperium"), true)
    api.hash_SlashCmdList["/VM"] = api.SlashCmdList.VIPERIUM
    local line, lines = addon.Widgets.printLine, {}
    addon.Widgets.printLine = function(text)
        lines[#lines + 1] = text
    end
    -- The event tells the new interface while the client still gives the old.
    Windows.sync(platform, 1)
    gamepad(api, true)
    Windows.sync(platform)
    addon.Widgets.printLine = line
    equal(#Windows.listed(platform), 0)
    equal(api.hash_SlashCmdList["/VM"], nil)
    equal(#lines, 1)
    equal(lines[1], addon.L.blockedReload)
    api.ChatFrameUtil, api.hooksecurefunc = told, hook
    api.UISpecialFrames, api.SlashCmdList, api.hash_SlashCmdList = nil, nil, nil
end)

test("a mark that comes by itself is found by the beat, and a refusal says from where", function()
    local _, cores = guild()
    local api = cores[2].platform.api
    local marks = gamepad(api, true)
    Windows.start(cores[2], window)
    Windows.sync(cores[2].platform)
    marks.fallThroughCatcherActive = "Viperium"
    Windows.happened("loot")
    for _ = 1, 3 * Windows.every do
        Windows.tick()
    end
    equal(#Windows.list(), 1)
    equal(Windows.list()[1].event .. " " .. Windows.list()[1].method, "marked fallThroughCatcherActive")
    equal(Windows.list()[1].events, "loot:0")
    api.debugstack = function()
        return "[Interface/AddOns/Viperium/Main.lua]:9: in function <x>\n[C]: in function 'SetPreferredGamepadInteractTarget'\n"
            .. "[Interface/AddOns/Blizzard_GamepadActionBars/MainActionBarFrame.lua]:373: in function 'UpdateInteractIcons'\n"
    end
    Windows.refused("ADDON_ACTION_FORBIDDEN", "Viperium", "SetPreferredGamepadInteractTarget()")
    equal(Windows.list()[1].from, "MainActionBarFrame.lua:373")
    api.debugstack = nil
end)
