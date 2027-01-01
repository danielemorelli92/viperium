local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- The addon with the gamepad interface on.
local function start()
    local game = Game.start(addon, World, { guild = true })
    local run, api = game.runtime, game.core.platform.api
    api.Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
    api.C_InputInterfaceStyle = {
        GetCurrentStyle = function()
            return 1
        end,
    }
    local pad = { held = {}, sent = {}, game = game, run = run, ui = game.ui, wheel = run.GamepadWheel }
    api.IsKeyDown = function(key)
        return pad.held[key] == true
    end
    api.C_ChatInfo = api.C_ChatInfo or {}
    api.C_ChatInfo.SendChatMessage = function(text, kind, _, name)
        pad.sent[#pad.sent + 1] = { text, kind, name }
    end
    pad.wheel.ui = game.ui
    function pad.wait(seconds)
        local ear = pad.wheel.ear
        for _ = 1, math.max(1, math.floor(seconds / 0.05 + 0.5)) do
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
    -- Goes to a control with the cross, as a player would.
    function pad.reach(wanted)
        for _ = 1, 40 do
            local control = run.GamepadPage.current()
            if control == wanted then
                return
            end
            local at, to = { control:GetCenter() }, { wanted:GetCenter() }
            local x, y = to[1] - at[1], to[2] - at[2]
            local first = math.abs(y) > 20 and (y > 0 and "PADDUP" or "PADDDOWN")
                or x > 0 and "PADDRIGHT"
                or "PADDLEFT"
            pad.press(first)
            if run.GamepadPage.current() == control then
                pad.press(x > 0 and "PADDRIGHT" or "PADDLEFT")
            end
        end
        error("never reached " .. tostring(wanted.verb))
    end
    function pad.letter(letter)
        for _, key in ipairs(run.Letters.card.pad.list) do
            if key.letter == letter then
                return key
            end
        end
    end
    return pad
end

test("a whisper is answered with a ready sentence, and the joystick goes back to the game", function()
    local pad = start()
    local window = pad.run.WhisperWindow
    window.heard(pad.game.core.platform, "Alba Prova", "Vieni a Scholomance?")
    pad.wheel.answer()
    assert(window.frame:IsShown() and not pad.ui:onScreen(), "the window of the addon opened")
    assert(window.list.quote:GetText():find("Vieni a Scholomance?", 1, true))
    equal(pad.run.GamepadPage.current().entry.text, pad.run.L.phrases.reply[1])
    pad.press("PAD1")
    equal(#pad.sent, 0, "what opens under the thumb is not pressed")
    pad.wait(0.4)
    pad.press("PADDDOWN", "PAD1")
    equal(#pad.sent, 1)
    equal(pad.sent[1][1], pad.run.L.phrases.reply[2])
    equal(pad.sent[1][3], "Alba Prova")
    assert(not window.frame:IsShown() and pad.wheel.mode == nil)
    equal(window.waiting(), nil)
    -- The sentence used stands at the top the next time.
    window.heard(pad.game.core.platform, "Alba Prova", "Ci sei?")
    pad.wheel.answer()
    equal(pad.run.GamepadPage.current().entry.text, pad.run.L.phrases.reply[2])
    pad.press("PAD2")
    assert(not window.frame:IsShown() and pad.wheel.mode == nil and #pad.sent == 1)
end)

test("a whisper waits for a while, and not after it was answered in the chat", function()
    local pad = start()
    local window, platform = pad.run.WhisperWindow, pad.game.core.platform
    window.heard(platform, "Alba Prova", "Ciao")
    window.answered("Bruno Prova")
    assert(window.waiting())
    window.answered("Alba Prova")
    equal(window.waiting(), nil)
    window.heard(platform, "Alba Prova", "Ciao")
    local wait = window.waiting()
    wait.at = wait.at - window.answerable - 1
    equal(window.waiting(), nil)
    -- A whisper the client keeps secret has nothing to answer to.
    window.heard(platform, nil, nil)
    equal(window.waiting(), nil)
end)

test("a sentence has its names, or is left out", function()
    local phrases = start().run.Phrases
    local list = phrases.list({ kind = "group", place = "Scholomance", role = "DPS" })
    equal(list[1].text, "Ciao! Per Scholomance vengo come DPS.")
    equal(
        phrases.list({ kind = "group", place = "Scholomance" })[1].text,
        "Arrivo tra 10 minuti, mi aspettate?"
    )
    equal(
        phrases.fill("{item}!", { item = "|cff1eff00|Hitem:1:2|h[Cintura del Vespro]|h|r" }),
        "Cintura del Vespro!"
    )
    equal(phrases.fill("{item}!", { item = "100%" }), "100%!")
    for kind, own in pairs(start().run.L.phrases) do
        for _, text in ipairs(own) do
            assert(#text <= 120, kind .. ": " .. text)
        end
    end
end)

test("another message is written with the letters on the screen", function()
    local pad = start()
    local window = pad.run.WhisperWindow
    window.heard(pad.game.core.platform, "Alba Prova", "Ciao")
    pad.wheel.answer()
    pad.wait(0.4)
    for _ = 1, 12 do
        pad.press("PADDDOWN")
    end
    pad.press("PAD1")
    assert(window.line:IsShown() and not window.list:IsShown())
    pad.press("PAD2")
    assert(window.list:IsShown() and not window.line:IsShown(), "B closes instead of going back")
    for _ = 1, 12 do
        pad.press("PADDDOWN")
    end
    pad.press("PAD1")
    local keys = {}
    for _, key in ipairs(window.line.letters.pad.list) do
        keys[key.letter] = key
    end
    for _, letter in ipairs({ "G", "R", "A" }) do
        pad.reach(keys[letter])
        pad.press("PAD1")
    end
    equal(window.field:GetText(), "Gra")
    local chip = window.line.letters.chips[1]
    equal(chip.word, "grazie")
    pad.reach(chip)
    pad.press("PAD1")
    equal(window.field:GetText(), "grazie ")
    pad.press("PAD3")
    equal(window.field:GetText(), "grazie")
    pad.reach(window.button)
    pad.press("PAD1")
    equal(pad.sent[1][1], "grazie")
    assert(pad.wheel.mode == nil)
end)

test("the search lights only the letters that lead somewhere", function()
    local pad = start()
    pad.ui:show()
    pad.ui:navigate("search")
    pad.game.client.settle()
    pad.wheel.take()
    local letters = pad.run.Letters
    local field = letters.field
    assert(field and field == pad.ui.searchPad.field, "the letters do not open with the page")
    pad.wait(0.4)
    for _, letter in ipairs({ "M", "A", "R" }) do
        local key = pad.letter(letter)
        assert(key:IsEnabled(), letter .. " is dark")
        pad.reach(key)
        pad.press("PAD1")
    end
    equal(field:GetText():lower(), "mar")
    assert(not pad.letter("Z"):IsEnabled() and pad.letter("A"):IsEnabled())
    equal(letters.card.rows[1].name:GetText(), "Maraudon")
    pad.press("PAD3", "PAD3")
    equal(field:GetText():lower(), "m")
    pad.press("PAD3", "PAD3")
    equal(field:GetText(), "")
    for _, letter in ipairs({ "M", "A", "R" }) do
        pad.reach(pad.letter(letter))
        pad.press("PAD1")
    end
    pad.reach(letters.card.rows[1])
    pad.press("PAD1")
    assert(not letters.field and pad.ui.page ~= "search", "the result does not open")
    equal(pad.wheel.mode, "page")
end)

test("the letters close with the window, whatever closes it", function()
    local pad = start()
    pad.ui:show()
    pad.ui:navigate("search")
    pad.game.client.settle()
    pad.wheel.take()
    assert(pad.run.Letters.field, "the letters do not open with the page")
    -- As the map of the game and a fight do.
    pad.ui.frame:Hide()
    assert(not pad.run.Letters.field, "the letters stay open in a closed window")
    pad.ui:show()
    pad.ui:openTab("diagnostics")
    pad.game.client.settle()
    pad.wheel.take()
    pad.wait(0.4)
    assert(pad.run.GamepadPage.current():IsVisible(), "the joystick is on letters that are gone")
end)

test("a field of numbers moves with left and right, and runs when held", function()
    local pad = start()
    pad.ui:show()
    pad.ui:navigate("members")
    pad.game.client.settle()
    pad.wheel.take()
    local field = pad.run.Theme.input(pad.ui.frame, 60, 2, 30)
    field:SetNumeric(true)
    local letters = pad.run.Letters
    letters.number(field, 1)
    equal(field:GetText(), "1")
    letters.number(field, -1, 10)
    equal(field:GetText(), "0")
    letters.number(field, 1, 500)
    equal(field:GetText(), "99")
    equal(pad.run.Theme.typed(field, false), true)
    equal(pad.run.Theme.typed(field, false), false)
end)

test("letters of two bytes come and go whole, and the limit holds", function()
    local pad = start()
    local letters = pad.run.Letters
    local field = pad.run.Theme.textField(pad.ui.frame, 100, "", 5)
    letters.write(field, "perch" .. "é")
    equal(field:GetText(), "perch")
    letters.write(field, "pié")
    letters.erase(field)
    equal(field:GetText(), "pi")
    equal(letters.lower("CITTÀ È"), "città è")
end)

test("the notes of a field are put in and taken out without writing", function()
    local pad = start()
    pad.ui:show()
    pad.ui:navigate("members")
    pad.game.client.settle()
    pad.wheel.take()
    local letters, notes = pad.run.Letters, pad.run.L.letters.orderNotes
    local field = pad.run.Theme.textField(pad.ui.frame, 200, "Note", 100)
    field.notes = notes
    field:SetText("Alba.")
    pad.run.GamepadPage.write(field)
    pad.game.client.settle()
    pad.wait(0.6)
    local board = letters.card.board
    equal(pad.run.GamepadPage.current(), board.rows[1])
    pad.press("PAD1", "PADDDOWN", "PAD1")
    equal(field:GetText(), "Alba. " .. notes[1] .. " " .. notes[2])
    pad.press("PADDUP", "PAD1")
    equal(field:GetText(), "Alba. " .. notes[2])
    pad.press("PADDDOWN", "PADDDOWN", "PADDDOWN", "PAD1")
    assert(letters.card.board ~= board, "the letters do not open")
    pad.press("PAD2")
    equal(letters.card.board, board)
    pad.press("PAD2")
    equal(letters.field, nil)
    equal(field:GetText(), "Alba. " .. notes[2])
end)

test("the invite is a code to frame with the phone, the same each time", function()
    local code = start().run.QRCode
    local rows, size = code.make("https://discord.gg/VX5sS44C2j")
    equal(size, 29)
    local sum = 0
    for y = 0, size - 1 do
        for x = 0, size - 1 do
            assert(type(rows[y][x]) == "boolean", "a module is missing")
            sum = (sum * 2 + (rows[y][x] and 1 or 0)) % 1000003
        end
    end
    -- Read back by a real reader of codes (OpenCV) when it was written.
    equal(sum, 963590)
    equal(select(2, code.make(("a"):rep(78))), 33)
    equal(code.make(("a"):rep(79)), nil)
end)

test("the buttons are explained once, the first time the window has the joystick", function()
    local pad = start()
    local lesson, settings = pad.run.GamepadLesson, pad.ui.core.settings
    pad.wheel.active, pad.wheel.complete = true, true
    pad.wheel.take()
    pad.game.client.settle()
    assert(lesson.shown.shade:IsVisible())
    pad.wait(0.6)
    equal(pad.run.GamepadPage.current(), lesson.shown.done)
    pad.press("PAD2")
    assert(not lesson.shown.shade:IsShown() and pad.ui:onScreen())
    pad.wheel.release()
    pad.wheel.take()
    assert(settings.joystickTaught and not lesson.shown.shade:IsShown())
end)

test("the joystick shakes for what runs out, and stops by itself", function()
    local pad = start()
    local api, core, done = pad.game.core.platform.api, pad.ui.core, {}
    api.C_GamePad = {
        SetVibration = function(kind, strength)
            done[#done + 1] = kind .. strength
        end,
        StopVibration = function()
            done[#done + 1] = "stop"
        end,
    }
    assert(pad.run.GamepadKeys.shake(core))
    pad.game.client.settle()
    equal(table.concat(done, " "), "Low0.5 stop")
    pad.run.Notifications.preferences(core.settings, true).vibration = false
    assert(not pad.run.GamepadKeys.shake(core))
    equal(#done, 2)
end)

test("the search of the members lights the letters that go on, and opens one from there", function()
    local pad = start()
    pad.ui:show()
    pad.ui:navigate("members")
    pad.game.client.settle()
    pad.wheel.take()
    local view = pad.ui.activeView
    view.memberFilter = "all"
    view:refresh()
    local first = assert(view.table.entries[1], "nobody in the guild")
    local field = view.membersSearch
    pad.run.GamepadPage.write(field)
    pad.game.client.settle()
    pad.run.Letters.write(field, first.target:sub(1, 2))
    pad.run.Letters.refresh()
    local _, rows = field.letters(field:GetText())
    equal(rows[1].key, first.guid)
    assert(field.letters(field:GetText())[first.target:sub(3, 3):lower()], "the next letter is dark")
    assert(not pad.run.SearchIndex.following("al", { "Alba Riva" }).r)
    rows[1].open()
    equal(view.memberGuid, first.guid)
end)

test("LT and RT go through the stops of a round", function()
    local pad = start()
    pad.ui:show()
    pad.ui:navigate("rewardExperience")
    pad.game.client.settle()
    pad.wheel.take()
    local view = pad.ui.activeView
    local page, chosen = view.tour, nil
    local Theme = pad.run.Theme
    for index = 1, 2 do
        page.rows[index] = Theme.tableRow(page.scroll.content, function()
            chosen = index
        end)
    end
    Theme.selectRow(page.rows[1], true)
    assert(page.scroll.far and page.scroll.turn(1))
    equal(chosen, 2)
end)
