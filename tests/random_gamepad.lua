-- Evenings played at random with the joystick alone: buttons, sticks, whispers, notices,
-- fights, loading screens, windows of every size, with a guild full of data and with none.
-- After each move the joystick belongs to somebody, and the player can always give it back
-- to the game.
--
--   SEEDS=100-400 MOVES=200 lua tests/run.lua random_gamepad
--   STORY=1 SEEDS=112-112 lua tests/run.lua random_gamepad       tells what happens
local addon, World, _, test = ...
local Game = assert(loadfile("tests/game.lua"))()
local Random = assert(loadfile("tests/random_world.lua"))(addon, World)
local number, one = Random.number, Random.one

local buttons = {
    "PADDUP",
    "PADDRIGHT",
    "PADDDOWN",
    "PADDLEFT",
    "PAD1",
    "PAD2",
    "PAD3",
    "PAD4",
    "PADLSHOULDER",
    "PADRSHOULDER",
    "PADFORWARD",
    "PADBACK",
    "PADLTRIGGER",
    "PADRTRIGGER",
    "PADLSTICK",
    "PADRSTICK",
    "PADSOCIAL",
}
local sizes = { { 900, 600 }, { 1120, 720 }, { 1320, 840 }, { 760, 520 } }
local screens = { { 1600, 1000 }, { 1365, 768 }, { 1024, 768 }, { 2400, 1000 } }

-- A client with the gamepad interface, which refuses in a fight what the real one refuses.
local function start(full)
    local game = Game.start(addon, World, { guild = full, alone = not full })
    local run, api = game.runtime, game.core.platform.api
    local pad = {
        game = game,
        run = run,
        ui = game.ui,
        wheel = run.GamepadWheel,
        held = {},
        bound = {},
        played = {},
        trail = {},
        -- The left stick as it is, and as the game last heard it.
        lean = { 0, 0 },
        walks = { Left = 0, Movement = 0 },
    }
    pad.style, pad.shapes = 1, full
    api.Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
    api.C_InputInterfaceStyle = {
        GetCurrentStyle = function()
            return pad.style
        end,
    }
    api.C_CVar = setmetatable({
        GetCVar = function(name)
            -- In the gamepad interface LT is no modifier; for the other evenings it is.
            return not full and name == "GamePadEmulateShift" and "PADLTRIGGER" or "none"
        end,
    }, { __index = api.C_CVar })
    api.C_GamePad = {
        GetActiveDeviceID = function()
            return 1
        end,
        GetDeviceMappedState = function()
            local sticks = { { x = pad.lean[1], y = pad.lean[2] }, { x = 0, y = 0 } }
            return { labelStyle = pad.shapes and "Shapes" or "Letters", sticks = sticks }
        end,
        StickIndexToConfigName = function(index)
            return ({ [0] = "Movement", "Camera" })[index]
        end,
        SetVibration = function() end,
        StopVibration = function() end,
    }
    api.IsKeyDown = function(key)
        return pad.held[key] == true
    end
    api.InCombatLockdown = function()
        return pad.fighting == true
    end
    local function locked(name)
        if pad.fighting then
            error("ADDON_ACTION_BLOCKED " .. name, 0)
        end
    end
    api.GetBindingAction = function(key)
        return pad.bound[key] or ""
    end
    api.SetOverrideBinding = function(_, _, key, action)
        locked("SetOverrideBinding")
        pad.bound[key] = action
    end
    api.ClearOverrideBindings = function()
        locked("ClearOverrideBindings")
        pad.bound = {}
    end
    api.C_ChatInfo = api.C_ChatInfo or {}
    api.C_ChatInfo.SendChatMessage = function() end
    run.Widgets.printLine = function() end
    pad.locked = locked
    return pad
end

-- What the client does with the press of a button: the frame that hears it first, then,
-- if it lets it go on, the keys of the player.
local function down(pad, button)
    local ear = pad.wheel.ear
    pad.held[button] = true
    local kept = false
    local watch = pad.wheel.gate
    if not (ear and ear:IsShown()) then
        pad.wheel.watch()
        watch = pad.wheel.gate
    end
    if not (ear and ear:IsShown()) and watch and watch:IsShown() then
        ear = watch
    end
    if ear and ear:IsShown() then
        ear.SetPropagateKeyboardInput = function(_, on)
            pad.locked("SetPropagateKeyboardInput")
            kept = not on
        end
        ear:GetScript("OnGamePadButtonDown")(ear, button)
    end
    pad.played[button] = not kept or nil
    if not kept and not pad.fighting then
        local action = pad.held.PADLTRIGGER and pad.bound["SHIFT-" .. button]
        if action == "VIPERIUM_WHEEL" then
            pad.wheel.open()
        elseif action == "VIPERIUM_TAKE" then
            pad.wheel.answer()
        end
    end
end

local function up(pad, button)
    pad.held[button] = nil
    local ear, kept = pad.wheel.ear, false
    if ear and ear:IsShown() then
        ear.SetPropagateKeyboardInput = function(_, on)
            pad.locked("SetPropagateKeyboardInput")
            kept = not on
        end
        ear:GetScript("OnGamePadButtonUp")(ear, button)
    end
    assert(not (kept and pad.played[button]), button .. " stays down for the game")
    pad.played[button] = nil
end

local function wait(pad, seconds)
    for _ = 1, math.floor(seconds / 0.05 + 0.5) do
        pad.wheel.watch()
        local ear = pad.wheel.ear
        if ear and ear:IsShown() then
            ear:GetScript("OnUpdate")(ear, 0.05)
        end
    end
    pad.game.client.settle()
end

local function press(pad, button)
    down(pad, button)
    pad.game.client.settle()
    up(pad, button)
end

-- An event of the client to every frame that listens, as for a fight.
local function event(pad, name, ...)
    for _, object in ipairs(pad.game.client.objects) do
        if object._events[name] and object._scripts.OnEvent then
            object._scripts.OnEvent(object, name, ...)
        end
    end
end

local function chord(pad, button)
    down(pad, "PADLTRIGGER")
    press(pad, button)
    up(pad, "PADLTRIGGER")
end

local function fight(pad, on)
    if on then
        event(pad, "PLAYER_REGEN_DISABLED")
        pad.fighting = true
    else
        pad.fighting = nil
        event(pad, "PLAYER_REGEN_ENABLED")
    end
end

local function push(pad, x, y)
    local ear = pad.wheel.ear
    if ear and ear:IsShown() then
        ear.SetPropagateKeyboardInput = function()
            pad.locked("SetPropagateKeyboardInput")
        end
        ear:GetScript("OnGamePadStick")(ear, "Camera", x, y, 1)
    end
end

-- The left stick moves: the client tells it under two names, one after the other.
local function lean(pad, x, y)
    local ear, covered = pad.wheel.ear, pad.ui.stage ~= nil and pad.ui:onScreen()
    local rested = pad.lean[1] == 0 and pad.lean[2] == 0
    pad.lean = { x, y }
    local far = math.sqrt(x * x + y * y)
    local names = number(2) == 1 and { "Left", "Movement" } or { "Movement", "Left" }
    for _, name in ipairs(names) do
        local kept = false
        if ear and ear:IsShown() then
            ear.SetPropagateKeyboardInput = function(_, on)
                pad.locked("SetPropagateKeyboardInput")
                kept = not on
            end
            -- Only "Movement" has the dead zone taken off.
            local still = far == 0 and name == "Left" and 0.02 or 0
            ear:GetScript("OnGamePadStick")(ear, name, x + still, y, 1)
            pad.game.client.settle()
        end
        if not kept then
            pad.walks[name] = far
        end
        assert(not (covered and rested and far > 0 and not kept), "the character walks behind the page")
        assert(covered or not kept, "nothing covers the game and the character stands still")
    end
end

-- What the game asks without being looked for, which the page must not cover.
local questions = {
    { "READY_CHECK" },
    { "PARTY_INVITE_REQUEST", "Alba" },
    { "QUEST_DETAIL" },
    { "LFG_LIST_APPLICATION_STATUS_UPDATED", 1, "invited", "applied", "Gruppo" },
}

local serial = 0

-- What can happen, and how often.
local moves = {
    {
        40,
        "press",
        function(pad)
            local button = one(buttons)
            press(pad, button)
            return button
        end,
    },
    {
        14,
        "cross",
        function(pad)
            local button = buttons[number(4)]
            press(pad, button)
            return button
        end,
    },
    {
        5,
        "hold",
        function(pad)
            local button = one(buttons)
            down(pad, button)
            wait(pad, number(25) / 10)
            -- Let go later sometimes, or with something else on screen.
            if number(3) > 1 then
                up(pad, button)
            end
            return button
        end,
    },
    {
        4,
        "let go",
        function(pad)
            for button in pairs(pad.held) do
                up(pad, button)
            end
        end,
    },
    {
        10,
        "LT Menu",
        function(pad)
            chord(pad, "PADFORWARD")
        end,
    },
    {
        10,
        "LT View",
        function(pad)
            chord(pad, "PADBACK")
        end,
    },
    {
        8,
        "stick",
        function(pad)
            local angle, far = number(360), number(3) / 3
            push(pad, math.sin(angle) * far, math.cos(angle) * far)
            wait(pad, 0.2)
            if number(4) > 1 then
                push(pad, 0, 0)
            end
        end,
    },
    {
        10,
        "walk",
        function(pad)
            if pad.lean[1] ~= 0 or pad.lean[2] ~= 0 then
                -- It may come back through the middle values or at once.
                if number(2) == 1 then
                    lean(pad, pad.lean[1] * 0.2, pad.lean[2] * 0.2)
                end
                return lean(pad, 0, 0)
            end
            local angle, far = number(360), number(10) / 10
            lean(pad, math.sin(angle) * far, math.cos(angle) * far)
            wait(pad, 0.1)
            return far
        end,
    },
    {
        5,
        "question",
        function(pad)
            local question = one(questions)
            event(pad, unpack(question))
            assert(not (pad.ui.stage and pad.ui:onScreen()), "the page covers " .. question[1])
            return question[1]
        end,
    },
    {
        4,
        "fight",
        function(pad)
            if not pad.fighting then
                fight(pad, true)
            end
        end,
    },
    {
        9,
        "peace",
        function(pad)
            if pad.fighting then
                fight(pad, false)
            end
        end,
    },
    {
        8,
        "whisper",
        function(pad)
            serial = serial + 1
            local name = ({ "Alba Riva", "Nessuno-Regno", "Zed" })[number(3)]
            pad.game.fire(
                "CHAT_MSG_WHISPER",
                "Ci sei? " .. serial,
                name,
                "",
                "",
                "",
                "",
                0,
                0,
                "",
                0,
                serial,
                "Player-1-0001"
            )
            return name
        end,
    },
    {
        3,
        "secret whisper",
        function(pad)
            pad.game.fire("CHAT_MSG_WHISPER", nil, nil)
        end,
    },
    {
        4,
        "loading",
        function(pad)
            pad.game.fire("LOADING_SCREEN_ENABLED")
            pad.game.fire("PLAYER_LEAVING_WORLD")
            pad.game.tick(1)
            pad.game.fire("PLAYER_ENTERING_WORLD", false, false)
            pad.game.fire("ZONE_CHANGED_NEW_AREA")
        end,
    },
    {
        4,
        "window",
        function(pad)
            pad.ui:toggle()
        end,
    },
    {
        6,
        "page",
        function(pad)
            if not pad.ui:onScreen() then
                return
            end
            local open = {}
            for _, group in ipairs(pad.run.Shell.groups) do
                for _, key in ipairs(group.pages) do
                    if pad.ui.tabs[key].available then
                        open[#open + 1] = key
                    end
                end
            end
            local key = one(open)
            if key then
                pad.ui:openTab(key)
            end
            return key
        end,
    },
    {
        3,
        "Esc",
        function(pad)
            if pad.ui.frame then
                pad.ui.frame:Hide()
            end
        end,
    },
    {
        4,
        "size",
        function(pad)
            local size = one(sizes)
            if not pad.ui.frame then
                return
            end
            pad.game.resize(size[1], size[2])
            return size[1]
        end,
    },
    {
        2,
        "screen",
        function(pad)
            local screen, client = one(screens), pad.game.client
            client.screenWidth, client.screenHeight = screen[1], screen[2]
            client.generation = client.generation + 1
            event(pad, "DISPLAY_SIZE_CHANGED")
            event(pad, "UI_SCALE_CHANGED")
            return screen[1]
        end,
    },
    {
        2,
        "interface",
        function(pad)
            pad.style = 1 - pad.style
            pad.game.tick(1)
            return pad.style
        end,
    },
    {
        4,
        "notice",
        function(pad)
            local key = one({ "noticeOrder", "noticeRecipeWanted", "noticeOrder" })
            serial = serial + 1
            pad.game.core:notify(key, false, "Prova " .. serial, "prova" .. serial, "crafting")
            return key
        end,
    },
    {
        5,
        "rehearsal",
        function(pad)
            if pad.fighting then
                return
            end
            pad.ui:show()
            if not pad.ui:onScreen() then
                return
            end
            pad.ui:navigate("diagnostics")
            local list = pad.ui.diagnostics and pad.ui.diagnostics.rehearsals
            if list and pad.ui.page == "diagnostics" then
                pad.ui.diagnostics.mode = "rehearsals"
                pad.ui.diagnostics:refresh()
                local id = one(pad.run.Rehearsal.order)
                list:start(id)
                return id
            end
        end,
    },
    {
        14,
        "time",
        function(pad)
            local seconds = number(6)
            wait(pad, 0.5)
            pad.game.tick(seconds)
            return seconds
        end,
    },
}
local total = 0
for _, move in ipairs(moves) do
    total = total + move[1]
end

local byName = {}
for _, move in ipairs(moves) do
    byName[move[2]] = move
end

-- Who plays wants the joystick back in Viperium more often than not.
local function draw(pad)
    if not pad.wheel.mode and not pad.fighting and number(2) == 1 then
        return byName[number(4) == 1 and "LT Menu" or "LT View"]
    elseif pad.fighting and number(3) == 1 then
        return byName.peace
    end
    local dice = number(total)
    for _, move in ipairs(moves) do
        dice = dice - move[1]
        if dice <= 0 then
            return move
        end
    end
end

-- Who has the joystick, and whether what is drawn says the same.
local function check(pad)
    local wheel, page = pad.wheel, pad.run.GamepadPage
    local hears = wheel.ear ~= nil and wheel.ear:IsShown()
    assert(not (hears and wheel.gate and wheel.gate:IsShown()), "two frames hear")
    assert((wheel.mode ~= nil) == hears, "mode " .. tostring(wheel.mode) .. " and ear " .. tostring(hears))
    assert(not (pad.fighting and hears), "it hears in a fight")
    local drawn = wheel.frame ~= nil and wheel.frame:IsShown()
    assert(drawn == (wheel.mode == "wheel"), "the wheel is " .. (drawn and "left on screen" or "not there"))
    if wheel.mode == "page" then
        assert(page.ui and page.ui.frame:IsVisible(), "it has the joystick and is not on screen")
    else
        assert(not page.ui, "a page believes it has the joystick")
        for _, part in ipairs({ "glow", "edge", "goldSign" }) do
            assert(not (page[part] and page[part]:IsShown()), part .. " left on screen")
        end
        local line = page.strip
        assert(
            not (line and line:IsShown()) or pad.ui:onScreen(),
            "the line of the buttons without its window"
        )
    end
    if pad.lean[1] == 0 and pad.lean[2] == 0 then
        assert(pad.walks.Movement == 0 and pad.walks.Left < 0.2, "the character walks by itself")
    end
    assert(#pad.game.client.errors == 0, table.concat(pad.game.client.errors, "\n"))
end

-- With time to look again, what is chosen is in front of the player.
local function looked(pad)
    wait(pad, 0.5)
    local page = pad.run.GamepadPage
    -- The page may have just moved, by itself or for the choice resting there: the next
    -- look finds it.
    for _ = 1, 4 do
        if pad.wheel.mode == "page" and page.chosen and not page.current():IsVisible() then
            pad.wheel.ear:GetScript("OnUpdate")(pad.wheel.ear, 0.05)
        end
    end
    if pad.wheel.mode == "page" and page.chosen then
        local control = page.current()
        assert(control:IsVisible(), "the choice is not on screen")
        assert(page.glow:IsShown(), "no frame around the choice")
        local root = control
        while root and root ~= page.root do
            root = root:GetParent()
        end
        assert(root, "the choice is outside of what is open")
        -- Beside a list stands the sheet of the row in the gold frame: X acts on it.
        local list = pad.ui.activeView and pad.ui.activeView.list
        for _, row in ipairs(list and list.sheet and list.table.rows or {}) do
            assert(row ~= control or list.shown.key == row.entry, "the sheet is not that of the chosen row")
        end
    end
end

-- From wherever it is, B alone gives the joystick back to the game.
local function wayOut(pad)
    if pad.fighting then
        fight(pad, false)
    end
    for button in pairs(pad.held) do
        up(pad, button)
    end
    push(pad, 0, 0)
    for _ = 1, 30 do
        if not pad.wheel.mode then
            break
        end
        wait(pad, 0.5)
        press(pad, "PAD2")
    end
    assert(not pad.wheel.mode, "thirty times B and the joystick is still taken")
    check(pad)
end

-- The joystick is asked for again, and is there: no board keeps it from the others.
local function wayIn(pad)
    if pad.style ~= 1 or pad.game.core.settings and pad.game.core.settings.joystickOff then
        pad.style = 1
        if pad.game.core.settings then
            pad.game.core.settings.joystickOff = nil
        end
    end
    pad.game.tick(1)
    if not pad.wheel.active then
        return
    end
    -- A rehearsal may have just opened its own wheel, which the same keys close.
    wayOut(pad)
    for _, button in ipairs({ "PADBACK", "PADFORWARD" }) do
        chord(pad, button)
        assert(pad.wheel.mode, "LT with " .. button .. " does nothing")
        wait(pad, 0.5)
        check(pad)
        if pad.wheel.mode == "page" then
            local page = pad.run.GamepadPage
            local control = page.current()
            assert(not page.found.stops[1] or control and control:IsVisible(), "nothing is chosen")
        end
        wayOut(pad)
    end
end

-- With the joystick back in the game and the window closed, the window is as large and
-- where it was, whatever was done meanwhile.
local function bounds(pad)
    local frame = pad.ui.frame
    local point, _, other, x, y = frame:GetPoint(1)
    return ("%s %s %d %d, %d x %d, %.2f"):format(
        point,
        tostring(other or point),
        x or 0,
        y or 0,
        frame:GetWidth(),
        frame:GetHeight(),
        frame:GetScale()
    )
end

local function restored(pad)
    if not pad.ui.frame then
        return
    end
    pad.ui.frame:Hide()
    pad.game.client.settle()
    if pad.ui.windowPage ~= pad.ui.page then
        -- Chosen while it was closed: the page takes its size when it is drawn.
        return
    end
    local before = bounds(pad)
    pad.ui:applyWindowBounds()
    local own = bounds(pad)
    assert(before == own, "the window stays " .. before .. " and not " .. own)
end

local function evening(full)
    return function()
        local pad = start(full)
        pad.game.tick(1)
        local length = tonumber(os.getenv("MOVES") or 60)
        local ok, problem = xpcall(function()
            for step = 1, length do
                local move = draw(pad)
                pad.trail[#pad.trail + 1] = move[2]
                local told = move[3](pad)
                if told ~= nil then
                    pad.trail[#pad.trail] = move[2] .. " " .. tostring(told)
                end
                if os.getenv("STORY") then
                    print(step, pad.trail[#pad.trail], pad.wheel.mode, pad.ui.page)
                end
                check(pad)
                if number(3) == 1 then
                    looked(pad)
                end
                if step % 20 == 0 then
                    pad.trail[#pad.trail + 1] = "way out"
                    wayOut(pad)
                    wayIn(pad)
                    restored(pad)
                end
            end
        end, debug.traceback)
        if not ok then
            error(problem .. "\n  after: " .. table.concat(pad.trail, ", ", math.max(1, #pad.trail - 25)), 0)
        end
    end
end

test("evenings with the joystick alone, in a guild full of data", function()
    Random.play(3, evening(true))
end)

test("evenings with the joystick alone, in an empty guild", function()
    Random.play(3, evening(false))
end)
