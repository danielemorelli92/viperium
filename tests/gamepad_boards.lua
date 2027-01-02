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
    game.core.groups:mute(game.core.platform:serverTime())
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
    local roll = pad.ui.lootDesk.roll
    roll.frame, roll.parts, roll.face = frame, parts, "choose"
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
    -- After the choice the window only shows how it goes, until it asks again.
    parts.N:Hide()
    roll.face = "rank"
    assert(pad.boards.first(pad.ui).frame ~= frame)
    for _, face in ipairs({ "lost", "gone" }) do
        roll.face = face
        equal(pad.boards.first(pad.ui).frame, frame)
    end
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

test("the X of a title is beside it, and a held button that closes its board ends there", function()
    local pad = start()
    local env, theme = pad.game.client.env or _G, pad.run.Theme
    local frame = env.CreateFrame("Frame", nil, env.UIParent)
    frame:SetSize(268, 120)
    frame:SetPoint("CENTER")
    local hidden, left = 0, 0
    local header = env.CreateFrame("Button", nil, frame)
    header:SetPoint("TOPLEFT")
    header:SetSize(268, 24)
    header:SetScript("OnClick", function() end)
    local sign = theme.iconButton(header, "close", "Nascondi", 18, function()
        hidden = hidden + 1
    end)
    sign:SetPoint("RIGHT", -3, 0)
    local quit = theme.actionButton(frame, "red", "Esci", 90, function()
        left = left + 1
        frame:Hide()
    end, 30)
    quit:SetPoint("BOTTOMLEFT", 10, 10)
    pad.game.client.settle()
    pad.boards.take(pad.ui, { frame = frame, keep = true })
    pad.wait(0.4)
    equal(pad.run.GamepadPage.current(), quit)
    pad.press("PADDUP", "PADDRIGHT")
    equal(pad.run.GamepadPage.current(), sign)
    pad.press("PAD1", "PADDLEFT")
    equal(hidden, 1)
    equal(pad.run.GamepadPage.current(), header)
    pad.press("PADDDOWN")
    local ear = pad.wheel.ear
    ear:GetScript("OnGamePadButtonDown")(ear, "PAD1")
    pad.wait(pad.run.GamepadPage.hold + 0.2)
    equal(left, 1)
    equal(pad.wheel.mode, nil)
end)

test("a whisper put aside waits no more, and one that came in a fight shows afterwards", function()
    local pad = start()
    local window, platform, fight = pad.run.WhisperWindow, pad.game.core.platform, false
    function platform.inCombat()
        return fight
    end
    window.waits = {}
    window.heard(platform, "Alba Prova", "Ci sei?")
    fight = true
    pad.boards.tick(pad.ui, true, true)
    assert(not pad.ui.whisperCard or not pad.ui.whisperCard:IsShown(), "a notice in a fight")
    fight = false
    pad.boards.tick(pad.ui, true, true)
    local card = pad.ui.whisperCard
    equal(card.title:GetText(), "Alba Prova")
    window.heard(platform, "Bruno Prova", "Ehi")
    pad.boards.tick(pad.ui, true, true)
    equal(card.title:GetText(), "Bruno Prova")
    -- The last first, then the one before; then the key opens the window.
    for _, name in ipairs({ "Bruno Prova", "Alba Prova" }) do
        pad.wheel.answer()
        assert(window.frame:IsShown() and window.name == name, tostring(window.name))
        pad.wait(0.4)
        pad.press("PAD2")
        assert(not window.frame:IsShown() and pad.wheel.mode == nil)
        pad.boards.tick(pad.ui, true, true)
    end
    equal(window.waiting(), nil)
    -- Nothing to answer to in what the client keeps secret.
    assert(not window.heard(platform, nil, nil))
    for _, toast in ipairs(pad.ui.toasts) do
        toast:Hide()
    end
    pad.wheel.answer()
    assert(pad.ui:onScreen())
end)

test("a board that closes over the open window leaves it as it is", function()
    local pad = start()
    pad.ui:show()
    pad.ui:navigate("members")
    pad.game.client.settle()
    pad.wheel.take()
    local scale = pad.ui.frame:GetScale()
    local card = pad.notice(true)
    pad.wheel.release()
    pad.wheel.answer()
    equal(pad.run.GamepadPage.ui.frame, card)
    pad.wait(0.4)
    card.notice = nil
    pad.press("PAD2")
    assert(not card:IsShown())
    equal(pad.run.GamepadPage.ui, pad.ui)
    equal(pad.ui.frame:GetScale(), scale)
end)

test("the rehearsals of Diagnostica answer to the joystick, and give it back", function()
    local pad = start()
    pad.ui:show()
    pad.ui:navigate("diagnostics")
    local list = pad.ui.diagnostics.rehearsals
    list:start("recruitAnswer")
    local stage = list.rehearsal
    local function pass(seconds)
        for _ = 1, seconds * 2 do
            pad.game.world.now = pad.game.world.now + 0.5
            stage.ticker.fn(stage.ticker)
        end
        pad.game.client.settle()
    end
    pass(3)
    assert(not pad.ui:onScreen())
    pad.wheel.answer()
    equal(pad.run.GamepadPage.ui.frame, stage.ui.recruitHud.card.frame)
    pad.wheel.release()
    -- Its own wheel has invented numbers and opens nothing; then the real one.
    list:start("wheel")
    pass(3)
    assert(pad.wheel.mode == "wheel" and pad.wheel.ui ~= pad.ui)
    pad.press("PADRSHOULDER", "PADDLEFT", "PAD1")
    assert(pad.wheel.mode == nil and not pad.ui:onScreen())
    equal(pad.wheel.ui, pad.ui)
    stage:finish(true)
    assert(pad.ui:onScreen())
end)

test("the wheel opened over a board: B goes back to the board", function()
    local pad = start()
    pad.run.WhisperWindow.heard(pad.game.core.platform, "Alba Prova", "Ci sei?")
    pad.boards.whispered(pad.ui, "Alba Prova", "Ci sei?")
    pad.game.client.settle()
    pad.wheel.answer()
    local window = pad.run.WhisperWindow.frame
    assert(window:IsShown() and pad.wheel.mode == "page")
    pad.press("PADFORWARD")
    equal(pad.wheel.mode, "wheel")
    pad.press("PAD2")
    assert(not pad.ui:onScreen(), "the page opened in place of the board")
    assert(window:IsShown(), "the board went away")
    equal(pad.wheel.mode, "page")
    equal(pad.run.GamepadPage.ui.frame, window)
end)

test("a notice that stays: the wheel over it, B goes back to it", function()
    local pad = start()
    local first = pad.notice(true)
    pad.wheel.answer()
    equal(pad.run.GamepadPage.ui.frame, first)
    pad.press("PADFORWARD")
    pad.press("PAD2")
    assert(not pad.ui:onScreen(), "the page opened in place of the board")
    equal(pad.run.GamepadPage.ui.frame, first)
    assert(first.held, "its time runs while it is read")
end)

test("a board that went away while the wheel was open: B goes to the game", function()
    local pad = start()
    local first = pad.notice(true)
    pad.wheel.answer()
    pad.press("PADFORWARD")
    first:Hide()
    pad.press("PAD2")
    assert(not pad.ui:onScreen(), "the page opened by itself")
    equal(pad.wheel.mode, nil)
end)

test("the window opened over a card of a rehearsal is not left without the joystick", function()
    local pad = start()
    pad.ui:show()
    pad.ui:navigate("diagnostics")
    local list = pad.ui.diagnostics.rehearsals
    list:start("recruitAnswer")
    local stage = list.rehearsal
    for _ = 1, 6 do
        pad.game.world.now = pad.game.world.now + 0.5
        stage.ticker.fn(stage.ticker)
    end
    pad.game.client.settle()
    pad.wheel.answer()
    assert(pad.wheel.mode == "page" and not pad.ui:onScreen())
    pad.ui:show()
    pad.game.client.settle()
    assert(pad.ui:onScreen())
    equal(pad.ui.stage ~= nil, pad.wheel.mode == "page", "on the whole screen only with the joystick in it")
end)

test("pressing A again and again on Abbandona keeps the quest", function()
    local pad = start()
    local tours, card, gone = pad.ui.core.tours, pad.ui.tourCard, 0
    local mission = { id = 2875, name = "WANTED", xp = 10, full = 100, share = 0.1, part = 0 }
    local state = { kind = "leave", count = 1, mission = mission, round = { zone = 1446, name = "Tanaris" } }
    tours.tick = function()
        return state
    end
    tours.lost = function()
        return {}
    end
    tours.canAbandon = function()
        return true
    end
    tours.abandon = function()
        gone = gone + 1
        return true
    end
    tours.keep = function() end
    pad.run.Navigation.questStage = function()
        return "active"
    end
    local now = 100
    card.core.platform.time = function()
        return now
    end
    card:tick()
    pad.game.client.settle()
    pad.boards.take(pad.ui, { frame = card.frame, keep = true })
    pad.wait(0.4)
    pad.run.GamepadPage.click(card.frame.abandon)
    equal(card.asked, 2875)
    pad.wait(0.4)
    equal(pad.run.GamepadPage.current(), card.frame.keep)
    -- Too soon to be an answer, with the mouse too.
    card.frame.abandon:Click("LeftButton")
    equal(gone, 0)
    now = 101
    card.frame.abandon:Click("LeftButton")
    equal(gone, 1)
end)

test("the guide in a dungeon: its shapes, its map and the steps with the joystick alone", function()
    local pad = start()
    local walk, page = pad.ui.dungeonWalk, pad.run.GamepadPage
    walk:arrive("sunkenTemple", "")
    pad.game.client.settle()
    local card, saved = walk.card, walk:saved()
    pad.boards.take(pad.ui, { frame = card, keep = true })
    pad.wait(0.4)
    local function press(control)
        assert(control:IsShown(), "it is not there to press")
        page.click(control)
        pad.game.client.settle()
        assert(card:IsShown() and pad.wheel.mode == "page", "the joystick lost the window")
        assert(page.current() and page.current():IsVisible(), "nothing is chosen")
    end
    press(card.tune)
    press(card.shapeRow.shapes.wide)
    assert(saved.width == 460 and saved.height == 200 and card.map.pane:IsShown())
    press(card.shapeRow.shapes.low)
    equal(saved.height, 190)
    press(card.figure)
    assert(card.map.pane:IsShown())
    press(card.figure)
    assert(not card.map.pane:IsShown())
    press(card.figure)
    press(card.tune)
    press(card.done)
    local function shoulder()
        for _, board in ipairs(pad.boards.list(pad.ui)) do
            if board.frame == card then
                return board.pad().PADLSHOULDER
            end
        end
    end
    -- In a low window the way back has no button: the shoulder still does it.
    local after = walk.plan.step
    -- Not where the step is not shown: nothing would tell what it did.
    for _, open in ipairs({ "listing", "collapsed" }) do
        local holder = open == "listing" and walk or saved
        holder[open] = true
        walk:refresh()
        equal(shoulder(), nil)
        holder[open] = nil
    end
    walk:refresh()
    assert(shoulder(), "no way back")
    shoulder()[2]()
    assert(walk.plan.step ~= after)
    press(card.tune)
    press(card.shapeRow.shapes.tall)
    assert(saved.width == nil and saved.height == nil)
    press(card.list:IsShown() and card.list or card.stepsSign)
    assert(card.guide:IsShown() and card.shut:IsShown())
    press(card.shut)
    pad.press("PAD2")
    assert(card:IsShown() and pad.wheel.mode == nil, "B leaves the window where it is")
end)

test("the window of a round takes the size it is given, and says what matters in a low one", function()
    local pad = start()
    local tours, card = pad.ui.core.tours, pad.ui.tourCard
    local function mission(id, name)
        return { id = id, name = name, xp = 3000, level = 41 }
    end
    local justice = mission(1690, "Wastewander Justice")
    local stop = {
        number = 1,
        field = true,
        x = 62,
        y = 35,
        title = "Wastewander Bandit",
        lines = {},
        tags = {},
        tasks = { { kind = "work", quest = 1690, mission = justice } },
    }
    local round = {
        zone = 1446,
        name = "Tanaris",
        total = 3,
        done = 0,
        stops = { stop },
        meanwhile = {},
        row = { missions = { justice }, refused = {} },
    }
    tours.tick = function()
        return { kind = "stop", round = round, stop = stop }
    end
    card:tick()
    pad.game.client.settle()
    local width, height = card.frame:GetWidth(), card.frame:GetHeight()
    equal(width, 348)
    card:resize(5000, nil)
    equal(card.frame:GetWidth(), 680)
    card:resize(300, 20)
    equal(card.frame:GetWidth(), 300)
    equal(select(2, card:measures()), 120)
    assert(card.frame:GetHeight() < height, "a low window leaves out what matters less")
    -- It is there again at the next login, and a double click puts it back.
    equal(card:saved().width, 300)
    card:resize(nil)
    equal(card.frame:GetWidth(), width)
    equal(card.frame:GetHeight(), height)
end)

test("no picture shows through the figure of a creature, at any drawing", function()
    local pad = start()
    local env, file, model = pad.game.env, nil, nil
    local create = env.CreateFrame
    env.CreateFrame = function(kind, ...)
        if kind ~= "PlayerModel" then
            return create(kind, ...)
        end
        model = create("Frame", ...)
        model.SetCreature = function() end
        model.GetModelFileID = function()
            return file
        end
        return model
    end
    local sheet = pad.run.QuestTourSheet.new(create("Frame", nil, env.UIParent))
    local function draw(npc)
        sheet:start()
        sheet:face(0, 0, 72, { npc = npc })
        sheet:finish()
        return sheet.pools.face72[1]
    end
    local function wait(seconds)
        model:GetScript("OnUpdate")(model, seconds)
    end
    local face = draw(9167)
    assert(model:IsShown() and not face.icon:IsShown(), "the picture while the figure loads")
    file = 1
    wait(0.1)
    -- Every creature killed draws the window again.
    assert(draw(9167) == face and not face.icon:IsShown(), "the picture is back at the second drawing")
    -- Another one that the client does not have: the picture after a while.
    file = nil
    draw(1)
    assert(not face.icon:IsShown())
    wait(3)
    assert(face.icon:IsShown(), "an empty face")
    draw(1)
    assert(face.icon:IsShown(), "the picture goes away at the next drawing")
    -- It came late.
    model:GetScript("OnModelLoaded")(model)
    assert(not face.icon:IsShown())
    env.CreateFrame = create
end)

test("many things to prepare stay on the screen: the others come as the first are answered", function()
    local pad = start()
    local tours, card = pad.ui.core.tours, pad.ui.tourCard
    local chapter = { id = 339, name = "Chapter I", xp = 3000, level = 41 }
    local rows, chosen = {}, {}
    for page = 1, 15 do
        rows[page] =
            { item = 2725 + page, name = "Page " .. page, state = "missing", have = 0, bank = 0, left = 1 }
        rows[page].mission = chapter
    end
    local stop = { number = 1, x = 50, y = 50, title = "Barnil", lines = {}, tags = {}, tasks = {} }
    local round = { zone = 1434, name = "Stranglethorn Vale", total = 3, done = 0, stops = { stop } }
    tours.tick = function()
        local pack = { rows = rows, sign = tostring(#rows) }
        return { kind = "prepare", round = round, stop = stop, pack = pack }
    end
    tours.choose = function(_, item, way)
        chosen[#chosen + 1] = item .. way
        table.remove(rows, 1)
    end
    card:tick()
    pad.game.client.settle()
    assert(card.frame:GetHeight() <= 600, "as tall as the screen allows")
    local first = card.sheet:answer()
    -- The joystick begins on an answer, not on "Salta".
    equal(card.frame.begin, first)
    local shown = card.sheet.used.row
    assert(shown >= 2 and shown < 15, "only those with room")
    first:GetScript("OnClick")(first)
    equal(chosen[1], "2726buy")
    equal(card.sheet.used.row, shown)
    equal(card.sheet.pools.row[1].title:GetText(), "Procurati Page 2")
end)
