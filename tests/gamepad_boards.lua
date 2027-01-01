local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- The addon with the gamepad interface on and the window closed.
local function start()
    local game = Game.start(addon, World, { guild = true })
    local run, api = game.runtime, game.core.platform.api
    api.Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
    api.C_InputInterfaceStyle = {
        GetCurrentStyle = function()
            return 1
        end,
    }
    api.IsKeyDown = function()
        return false
    end
    -- The one the sample guild has: each test shows its own.
    game.ui:hideNotices()
    game.ui.pendingNotices = nil
    local pad = { game = game, run = run, ui = game.ui, wheel = run.GamepadWheel, boards = run.GamepadBoards }
    pad.wheel.ui, pad.wheel.active, pad.wheel.complete = game.ui, true, true
    function pad.wait(seconds)
        local ear = pad.wheel.ear
        for _ = 1, math.floor(seconds / 0.05 + 0.5) do
            if ear:IsShown() then
                ear:GetScript("OnUpdate")(ear, 0.05)
            end
        end
        game.client.settle()
    end
    function pad.press(...)
        for _, button in ipairs({ ... }) do
            local ear = pad.wheel.ear
            assert(ear:IsShown(), "nobody hears " .. button)
            ear:GetScript("OnGamePadButtonDown")(ear, button)
            ear:GetScript("OnGamePadButtonUp")(ear, button)
            game.client.settle()
        end
    end
    -- What the line of the buttons says, by picture.
    function pad.says()
        local said = {}
        for _, part in ipairs(run.GamepadPage.strip.parts) do
            if part.icon:IsShown() then
                said[#said + 1] = part.text:GetText()
            end
        end
        return table.concat(said, ", ")
    end
    function pad.notice(hint)
        local closed, opened = false, false
        local card
        card = run.NoticeCard.new(game.core, function()
            closed = true
            card:Hide()
        end, function()
            opened = true
            card:Hide()
        end)
        card:present({ kicker = "Prova", title = "Un avviso", hint = hint and run.L.noticeOpen, seconds = 20 })
        game.ui.toasts[#game.ui.toasts + 1] = card
        game.client.settle()
        return card, function()
            return closed, opened
        end
    end
    return pad
end

test("a notice says how to answer, and takes the joystick only when asked", function()
    local pad = start()
    local card, state = pad.notice(true)
    pad.boards.tick(pad.ui, true, true)
    assert(pad.boards.sign:IsShown() and pad.boards.sign.text:GetText() == pad.run.L.gamepadPage.open)
    equal(pad.wheel.mode, nil)
    pad.wheel.answer()
    equal(pad.wheel.mode, "page")
    assert(not pad.ui:onScreen() and card.held, "the window opened, or its time runs")
    equal(pad.says(), "Apri, Opzioni avvisi, Chiudi")
    pad.press("PAD1")
    assert(not select(2, state()), "what opens under the thumb is not pressed")
    pad.wait(0.4)
    pad.press("PAD1")
    assert(select(2, state()) and pad.wheel.mode == nil and not card.held)
    pad.boards.tick(pad.ui, true, true)
    assert(not pad.boards.sign:IsShown())
end)

test("B closes a notice and only leaves what is there to stay", function()
    local pad = start()
    local card, state = pad.notice(true)
    pad.wheel.answer()
    pad.wait(0.4)
    -- The one that closes it is the window: here the list of its notices.
    card.notice = nil
    pad.press("PAD2")
    assert(not card:IsShown() and pad.wheel.mode == nil and not state())
    local env = pad.game.client.env or _G
    local frame = env.CreateFrame("Frame", nil, env.UIParent)
    frame:SetSize(200, 120)
    frame:SetPoint("CENTER")
    local close = pad.run.Theme.iconButton(frame, "close", "Chiudi", 20, function()
        frame:Hide()
    end)
    close:SetPoint("TOPRIGHT")
    local go = pad.run.Theme.actionButton(frame, "secondary", "Mappa", 90, function() end, 30)
    go:SetPoint("BOTTOMLEFT", 10, 10)
    local x, y = 0, 0
    function frame.nudge(right, up)
        x, y = x + right, y + up
    end
    pad.game.client.settle()
    pad.boards.take(pad.ui, { frame = frame, keep = true })
    pad.wait(0.4)
    assert(pad.says():find("Gioco", 1, true) and pad.says():find("Sposta", 1, true), pad.says())
    pad.press("PAD4", "PADDRIGHT", "PADDUP", "PADDUP", "PAD1")
    equal(x, pad.boards.step)
    equal(y, 2 * pad.boards.step)
    pad.press("PAD2")
    assert(frame:IsShown() and pad.wheel.mode == nil)
    pad.boards.take(pad.ui, { frame = frame, keep = true })
    pad.wait(0.4)
    for _ = 1, 4 do
        if pad.run.GamepadPage.current() ~= close then
            pad.press("PADDUP", "PADDRIGHT")
        end
    end
    pad.press("PAD1")
    assert(not frame:IsShown() and pad.wheel.mode == nil, "its own button does not close it")
end)

test("the roll has the buttons of the client, and the loot comes before the rest", function()
    local pad = start()
    pad.notice(true)
    local env, pressed = pad.game.client.env or _G, nil
    local frame = env.CreateFrame("Frame", nil, env.UIParent)
    frame:SetSize(300, 200)
    frame:SetPoint("CENTER")
    local parts = {}
    for index, key in ipairs({ "N", "G", "P" }) do
        parts[key] = env.CreateFrame("Button", nil, frame)
        parts[key]:SetSize(50, 50)
        parts[key]:SetPoint("LEFT", index * 60, 0)
        parts[key]:SetScript("OnClick", function()
            pressed = key
        end)
    end
    pad.ui.lootDesk.roll.frame, pad.ui.lootDesk.roll.parts = frame, parts
    pad.game.client.settle()
    for button, key in pairs({ PAD1 = "N", PAD3 = "G", PAD2 = "P" }) do
        equal(pad.boards.first(pad.ui).frame, frame)
        pad.wheel.answer()
        pad.press(button)
        equal(pressed, nil)
        pad.wait(0.4)
        pad.press(button)
        equal(pressed, key)
        equal(pad.wheel.mode, nil)
        pressed = nil
    end
    -- After the choice the window only shows how it goes.
    parts.N:Hide()
    assert(pad.boards.first(pad.ui).frame ~= frame)
end)

test("a whisper shows who wrote, and its answer", function()
    local pad = start()
    pad.run.WhisperWindow.heard(pad.game.core.platform, "Alba Prova", "Ci sei?")
    pad.boards.whispered(pad.ui, "Alba Prova", "Ci sei?")
    pad.game.client.settle()
    local card = pad.ui.whisperCard
    assert(card and card:IsShown() and card.title:GetText() == "Alba Prova")
    pad.run.WhisperWindow.heard(pad.game.core.platform, "Alba Prova", "Ehi")
    pad.boards.whispered(pad.ui, "Alba Prova", "Ehi")
    equal(pad.ui.whisperCard, card)
    equal(card.detail:GetText(), "Ehi")
    pad.boards.tick(pad.ui, true, true)
    equal(pad.boards.sign.text:GetText(), pad.run.L.gamepadBoards.answer)
    pad.wheel.answer()
    assert(pad.run.WhisperWindow.frame:IsShown() and not card:IsShown())
    pad.press("PAD2")
    assert(pad.wheel.mode == nil and not pad.run.WhisperWindow.frame:IsShown())
end)

test("the cross goes from a board to the one beside it", function()
    local pad = start()
    local first = pad.notice(true)
    local second = pad.notice(true)
    pad.wheel.answer()
    equal(pad.run.GamepadPage.ui.frame, first)
    pad.press("PADDUP")
    equal(pad.run.GamepadPage.ui.frame, second)
    assert(second.held and not first.held)
    pad.press("PADDDOWN")
    equal(pad.run.GamepadPage.ui.frame, first)
    pad.press("PADBACK")
    assert(pad.wheel.mode == nil and first:IsShown() and second:IsShown())
end)
