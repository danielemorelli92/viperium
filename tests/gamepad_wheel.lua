local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- The addon in the window of the previews, with a joystick of our own.
local function start()
    local bindings, held, combat, said, core = {}, {}, false, {}, {}
    local game = Game.start(addon, World, { guild = true })
    local api, wheel = game.core.platform.api, game.runtime.GamepadWheel
    local joystick = { bindings = bindings, core = core, ours = {}, held = held, said = said, api = api }
    game.core.settings.joystickTaught = true
    api.Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
    api.C_InputInterfaceStyle = {
        GetCurrentStyle = function()
            return 1
        end,
    }
    api.C_CVar = setmetatable({
        GetCVar = function(name)
            return name == "GamePadEmulateShift" and "PADLTRIGGER" or "none"
        end,
    }, { __index = api.C_CVar })
    api.Enum.BindingContext = { None = 0, GamepadModeInGameCore = 9 }
    api.GetBindingAction = function(key, _, context)
        return (context == 9 and core or bindings)[key] or ""
    end
    api.SetOverrideBinding = function(owner, _, key, action)
        assert(owner and not combat)
        bindings[key], joystick.ours[key] = action, true
    end
    api.ClearOverrideBindings = function(owner)
        assert(owner and not combat)
        for key in pairs(joystick.ours) do
            bindings[key], joystick.ours[key] = nil, nil
        end
    end
    api.InCombatLockdown = function()
        return combat
    end
    api.C_GamePad = {
        GetActiveDeviceID = function()
            return 1
        end,
        GetDeviceMappedState = function()
            return { labelStyle = "Shapes", sticks = joystick.sticks or {} }
        end,
        StickIndexToConfigName = function(index)
            return ({ [0] = "Movement", "Camera" })[index]
        end,
    }
    api.SOUNDKIT = { GAMEPAD_RADIAL_MENU_HIGHLIGHT = 370996, GAMEPAD_RADIAL_MENU_CLOSE = 371001 }
    api.PlaySound = function(id)
        joystick.sounds = (joystick.sounds or "") .. id .. " "
    end
    api.IsKeyDown = function(key)
        return held[key] == true
    end
    game.runtime.Widgets.printLine = function(text)
        said[#said + 1] = text
    end
    function joystick.fight(on)
        if on then
            -- The event comes before the client locks.
            if wheel.ear and wheel.ear:IsShown() then
                wheel.ear:GetScript("OnEvent")(wheel.ear, "PLAYER_REGEN_DISABLED")
            end
        end
        combat = on
    end
    -- What the client does with a press: whether it goes on to the game.
    function joystick.press(button)
        local ear, passed = wheel.mode and wheel.ear or wheel.gate, nil
        ear.SetPropagateKeyboardInput = function(_, on)
            assert(not combat, "refused in combat")
            passed = on
        end
        assert(ear:IsShown(), "nobody hears " .. button)
        equal(ear:GetScript("OnGamePadButtonDown")(ear, button), passed)
        if ear:GetScript("OnGamePadButtonUp") then
            ear:GetScript("OnGamePadButtonUp")(ear, button)
        end
        return passed
    end
    function joystick.push(x, y, stick)
        local ear, passed = wheel.ear, nil
        ear.SetPropagateKeyboardInput = function(_, on)
            passed = on
        end
        ear:GetScript("OnGamePadStick")(ear, stick or "Camera", x, y, 1)
        return passed
    end
    function joystick.beat(count)
        for _ = 1, count do
            wheel.tick(game.ui)
        end
    end
    -- The gamepad interface is on, and the wheel open.
    function joystick.open()
        joystick.beat(1)
        wheel.open()
    end
    return game, wheel, joystick
end

test("with the joystick the two free keys are taken, and given back when it is turned off", function()
    local game, wheel, joystick = start()
    joystick.fight(true)
    joystick.beat(1)
    assert(not wheel.active, "the keys wait for the end of the fight")
    joystick.fight(false)
    joystick.beat(1)
    equal(#joystick.said, 1)
    assert(not (wheel.frame and wheel.frame:IsShown()), "nothing opens by itself")
    joystick.open()
    equal(joystick.bindings["SHIFT-PADFORWARD"], "VIPERIUM_WHEEL")
    equal(joystick.bindings["SHIFT-PADBACK"], "VIPERIUM_TAKE")
    assert(wheel.complete and wheel.frame:IsShown())
    game.core.settings.joystickOff = true
    joystick.beat(1)
    equal(next(joystick.bindings), nil)
    assert(not wheel.active and not wheel.frame:IsShown() and not wheel.ear:IsShown())
    game.core.settings.joystickOff = nil
    joystick.beat(1)
    assert(wheel.active)
    equal(#joystick.said, 1)
end)

test("a key that does something already stays as it is, and the sticks open the wheel", function()
    local game, wheel, joystick = start()
    -- With a notice on screen the sticks would answer it.
    game.ui:hideNotices()
    game.ui.pendingNotices = nil
    joystick.bindings["SHIFT-PADFORWARD"] = "TOGGLEGAMEMENU"
    joystick.beat(1)
    equal(joystick.bindings["SHIFT-PADFORWARD"], "TOGGLEGAMEMENU")
    assert(not wheel.complete)
    joystick.held.PADLSTICK = true
    joystick.beat(8)
    assert(not wheel.frame, "one stick is not enough")
    joystick.held.PADRSTICK = true
    joystick.beat(1)
    assert(not wheel.frame)
    joystick.beat(1)
    assert(wheel.frame:IsShown())
    wheel.stop()
    equal(joystick.bindings["SHIFT-PADFORWARD"], "TOGGLEGAMEMENU")
    -- Taken only in the keys of the gamepad interface.
    joystick.bindings["SHIFT-PADFORWARD"] = nil
    joystick.core["SHIFT-PADFORWARD"] = "OPENRADIAL"
    joystick.beat(1)
    equal(joystick.bindings["SHIFT-PADFORWARD"], nil)
    equal(joystick.bindings["SHIFT-PADBACK"], "VIPERIUM_TAKE")
    assert(not wheel.complete)
    wheel.stop()
    joystick.core["SHIFT-PADFORWARD"] = nil
    -- LT that is no modifier, as in the gamepad interface: no key of the client, and
    -- the press of Menu is heard with LT held.
    joystick.api.C_CVar.GetCVar = function()
        return "none"
    end
    joystick.bindings["SHIFT-PADFORWARD"] = nil
    joystick.held.PADLSTICK, joystick.held.PADRSTICK = nil, nil
    joystick.beat(1)
    equal(next(joystick.bindings), nil)
    assert(wheel.complete and not wheel.gate)
    local passed
    wheel.watch()
    assert(not wheel.gate, "without LT nobody hears")
    joystick.held.PADLTRIGGER = true
    wheel.watch()
    assert(wheel.gate:IsShown())
    wheel.gate.SetPropagateKeyboardInput = function(_, on)
        passed = on
    end
    local function press(button)
        equal(wheel.gate:GetScript("OnGamePadButtonDown")(wheel.gate, button), passed)
        return passed
    end
    equal(press("PAD1"), true)
    equal(press("PADFORWARD"), false)
    equal(wheel.mode, "wheel")
    assert(not wheel.gate:IsShown())
    assert(wheel.trace():find("lt=plain menu=free view=free share=free pressed=PADFORWARD+lt", 1, true))
    wheel.release()
    wheel.watch()
    assert(wheel.gate:IsShown())
    equal(passed, true)
    equal(press("PAD6"), false)
    equal(wheel.mode, "page")
    wheel.release()
    wheel.watch()
    joystick.fight(true)
    wheel.gate:GetScript("OnEvent")(wheel.gate, "PLAYER_REGEN_DISABLED")
    wheel.watch()
    assert(not wheel.gate:IsShown(), "nobody waits in a fight")
    joystick.fight(false)
    wheel.watch()
    assert(wheel.gate:IsShown())
    joystick.held.PADLTRIGGER = nil
    wheel.watch()
    assert(not wheel.gate:IsShown())
end)

test("the right stick lights a segment and opens it when let go", function()
    local game, wheel, joystick = start()
    equal(wheel.segment(0, 1), 1)
    equal(wheel.segment(1, 1), 2)
    equal(wheel.segment(1, 0), 3)
    equal(wheel.segment(0, -1), 5)
    equal(wheel.segment(-1, 1), 8)
    joystick.open()
    equal(joystick.push(0, 1, "Movement"), true)
    equal(wheel.chosen, nil)
    equal(joystick.push(0.1, 0.1), false)
    -- The same move told under other names, at rest or still inside the dead
    -- zone: it closed the wheel in the game (owner, 2027-01-01).
    joystick.push(0.6, 0)
    equal(wheel.chosen, 3)
    for _, name in ipairs({ "Right", "Look", "Cursor", "Left", "Pad", "Gyro" }) do
        equal(joystick.push(0, 0, name), true)
        equal(joystick.push(0, 1, name), true)
    end
    equal(wheel.chosen, 3)
    joystick.push(0.3, 0)
    assert(wheel.frame:IsShown() and wheel.chosen == 3, "half way back it stays lit")
    assert(wheel.frame:IsShown(), "a stick at rest opens nothing")
    joystick.push(0, -0.9)
    equal(wheel.chosen, 5)
    joystick.push(-0.9, 0)
    equal(wheel.chosen, 7)
    equal(joystick.sounds, "370996 370996 370996 ")
    joystick.push(0, 0)
    equal(joystick.sounds, "370996 370996 370996 371001 ")
    assert(not wheel.frame:IsShown())
    equal(game.runtime.Shell.groupOf(game.ui.page).key, "quests")
    assert(game.runtime.GamepadPage.strip:IsShown())
    -- Already pushed as the wheel opens: it must rest first.
    joystick.sticks = { { x = 0, y = 0 }, { x = 1, y = 0 } }
    wheel.open()
    joystick.push(1, 0)
    joystick.push(1, 0)
    equal(wheel.chosen, nil)
    joystick.push(0, 0)
    assert(wheel.frame:IsShown())
end)

test("the report says what the wheel heard and what closed it", function()
    local _, wheel, joystick = start()
    equal(
        wheel.trace(),
        "WHEEL-01 | lt=off menu=taken view=taken share=no pressed=none keys=default | not_opened"
    )
    joystick.open()
    equal(
        wheel.trace(),
        "WHEEL-01 | lt=Shift menu=free view=free share=free pressed=none keys=default | pad=Shapes closed_by=still_open | no_stick"
    )
    joystick.push(0, 0.6, "Right")
    joystick.push(0, 0.5)
    joystick.push(0, 0.8)
    joystick.push(0, 0)
    equal(
        wheel.trace(),
        "WHEEL-01 | lt=Shift menu=free view=free share=free pressed=none keys=default | pad=Shapes closed_by=stick | Camera last=0.00 far=0.80 count=3, Right last=0.60 far=0.60 count=1"
    )
    -- On the page the sticks are not written down.
    joystick.push(1, 0, "Movement")
    assert(not wheel.trace():find("Movement"))
    wheel.open()
    joystick.press("PAD2")
    equal(
        wheel.trace(),
        "WHEEL-01 | lt=Shift menu=free view=free share=free pressed=none keys=default | pad=Shapes closed_by=PAD2 | no_stick"
    )
    wheel.release()
    wheel.open()
    joystick.fight(true)
    equal(
        wheel.trace(),
        "WHEEL-01 | lt=Shift menu=free view=free share=free pressed=none keys=default | pad=Shapes closed_by=combat | no_stick"
    )
end)

test("the buttons are written as on the joystick in use", function()
    local _, wheel, joystick = start()
    joystick.open()
    equal(wheel.frame.home:GetText(), "Croce Panoramica")
    assert(wheel.frame.help:GetText():find("Cerchio chiudi    Options ruota del gioco", 1, true))
    equal(wheel.about(), "Share apre la ruota di Viperium, L2 + Touchpad riapre la finestra dov'era")
    joystick.api.GetBindingText = function(key, short)
        return short and key ~= "PADBACK" and "|A:Gamepad_" .. key .. "_32:14:14|a" or key
    end
    wheel.open()
    equal(wheel.frame.home:GetText(), "|A:Gamepad_PAD1_32:14:14|a Panoramica")
    assert(wheel.frame.help:GetText():find("|A:Gamepad_PAD2_32:14:14|a chiudi", 1, true))
    -- The client has no picture for it: its name stays.
    assert(wheel.about():find("+ Touchpad riapre", 1, true))
end)

test("on a PlayStation joystick Share alone opens the wheel", function()
    local game, wheel, joystick = start()
    joystick.beat(1)
    -- The client may tell the press before its state can be read, or after: one
    -- press does one thing in both cases.
    local function press(late)
        local function tell()
            if wheel.ear and wheel.ear:IsShown() then
                equal(wheel.ear:GetScript("OnGamePadButtonDown")(wheel.ear, "PADSOCIAL"), true)
            end
        end
        joystick.held.PADSOCIAL = true
        if not late then
            tell()
        end
        wheel.watch()
        if late then
            tell()
        end
        wheel.watch()
        joystick.held.PADSOCIAL = nil
        wheel.watch()
    end
    for _, late in ipairs({ false, true }) do
        press(late)
        equal(wheel.mode, "wheel")
        press(late)
        equal(wheel.mode, nil)
        joystick.held.PADLTRIGGER = true
        press(late)
        equal(wheel.mode, "page")
        joystick.held.PADLTRIGGER = nil
        press(late)
        equal(wheel.mode, "wheel")
        wheel.release()
    end
    joystick.beat(1)
    -- On an Xbox one it stays the button of the pictures.
    wheel.stop()
    joystick.api.C_GamePad.GetDeviceMappedState = function()
        return { labelStyle = "Letters", sticks = {} }
    end
    joystick.beat(1)
    press()
    equal(wheel.mode, nil)
    wheel.open()
    equal(wheel.frame.home:GetText(), "A Panoramica")
    assert(wheel.about():find("LT + Menu apre", 1, true))
    wheel.release()
    -- The button of the minimap gives the joystick to the window it opens.
    wheel.take()
    wheel.release()
    game.ui.frame:Hide()
    game.ui:toggle()
    wheel.clicked(game.ui)
    equal(wheel.mode, "page")
end)

test("another joystick connected while playing brings its own buttons", function()
    local game, wheel, joystick = start()
    local style = "Shapes"
    joystick.api.C_GamePad.GetDeviceMappedState = function()
        return style and { labelStyle = style, sticks = {} }
    end
    local page = game.runtime.GamepadPage
    local function pictures()
        local list = {}
        for _, piece in ipairs(page.strip.parts) do
            if piece.icon:IsShown() then
                list[#list + 1] = piece.icon._atlas
            end
        end
        return table.concat(list, " ")
    end
    joystick.open()
    equal(wheel.frame.home:GetText(), "Croce Panoramica")
    style = "Letters"
    joystick.beat(1)
    equal(wheel.frame.home:GetText(), "A Panoramica")
    equal(wheel.single, false)
    wheel.take()
    assert(pictures():find("xbox1", 1, true) and not pictures():find("-ps-", 1, true))
    style = "Shapes"
    joystick.beat(1)
    assert(pictures():find("-ps-", 1, true) and not pictures():find("xbox1", 1, true))
    -- Taken off, the last one stays.
    style = nil
    joystick.beat(1)
    assert(pictures():find("-ps-", 1, true))
    equal(wheel.single, true)
end)

test("the cross, the two faces and the middle of the wheel", function()
    local game, wheel, joystick = start()
    joystick.open()
    equal(joystick.press("PADDRIGHT"), false)
    equal(wheel.chosen, 3)
    wheel.held.PADDUP = true
    joystick.press("SHIFT-PADDRIGHT")
    equal(wheel.chosen, 2)
    joystick.press("PADRSHOULDER")
    equal(wheel.face, 2)
    equal(wheel.chosen, 2)
    wheel.open()
    joystick.press("PAD1")
    equal(game.runtime.Shell.groupOf(game.ui.page).key, "home")
    -- Every place of both faces opens a page.
    for face = 1, 2 do
        for index, entry in ipairs(wheel.faces[face]) do
            wheel.open()
            wheel.face, wheel.chosen = face, index
            joystick.press("PAD1")
            local group = game.runtime.Shell.groupOf(game.ui.page)
            equal(entry.page or group.key, entry.page and game.ui.page or entry.group)
        end
    end
    wheel.open()
    equal(joystick.press("PADFORWARD"), true)
    assert(not wheel.frame:IsShown() and not wheel.ear:IsShown(), "the game opens its own wheel")
    wheel.open()
    joystick.held.PADLTRIGGER = true
    equal(joystick.press("PADFORWARD"), false)
    assert(not wheel.frame:IsShown(), "LT + Menu closes it and does not open it again")
    joystick.held.PADLTRIGGER = nil
    wheel.open()
    equal(joystick.press("PADLSTICK"), true)
    joystick.push(1, 0)
    joystick.sticks = { { x = 0, y = 0 }, { x = 1, y = 0 } }
    equal(joystick.press("PADRSTICK"), false)
    joystick.push(1, 0)
    equal(wheel.chosen, nil)
    joystick.push(0, 0)
    assert(wheel.frame:IsShown(), "the click took the choice back")
    joystick.press("PAD2")
    assert(not wheel.ear:IsShown())
end)

test("a button held since before comes up for the game too", function()
    local game, wheel, joystick = start()
    joystick.open()
    local ear = wheel.ear
    local passed
    ear.SetPropagateKeyboardInput = function(_, on)
        passed = on
    end
    -- The wheel opened while the player was jumping.
    ear:GetScript("OnGamePadButtonUp")(ear, "PAD1")
    equal(passed, true)
    ear:GetScript("OnGamePadButtonDown")(ear, "PADLSHOULDER")
    equal(passed, false)
    ear:GetScript("OnGamePadButtonUp")(ear, "PADLSHOULDER")
    equal(passed, false)
    -- Kept on the wheel, let go and pressed for the game afterwards.
    ear:GetScript("OnGamePadButtonDown")(ear, "PAD2")
    wheel.open()
    ear:GetScript("OnGamePadButtonUp")(ear, "PAD2")
    equal(passed, true)
    assert(game.ui)
end)

test("the wheel of a rehearsal closes without the gamepad interface", function()
    local game, wheel, joystick = start()
    wheel.open(setmetatable({ sample = true }, { __index = game.ui }))
    assert(wheel.frame:IsShown() and not wheel.active)
    joystick.held.PADLTRIGGER = true
    equal(joystick.press("PADFORWARD"), false)
    assert(not wheel.frame:IsShown() and not wheel.ear:IsShown())
end)

test("a page with the joystick: chapters and the way out", function()
    local game, wheel, joystick = start()
    joystick.open()
    wheel.chosen = 5
    joystick.press("PAD1")
    local first = game.ui.page
    joystick.press("PADRSHOULDER")
    assert(game.ui.page ~= first, "RB goes on")
    joystick.press("PADLSHOULDER")
    equal(game.ui.page, first)
    equal(joystick.push(1, 0), false)
    equal(joystick.push(1, 0, "Movement"), false, "the left stick is the cross")
    joystick.press("PADBACK")
    assert(
        not game.ui.frame:IsShown() and not wheel.ear:IsShown(),
        "the game has the joystick and the screen"
    )
    wheel.take()
    joystick.press("PADFORWARD")
    assert(wheel.frame:IsShown() and not game.runtime.GamepadPage.strip:IsShown())
    assert(not game.ui.frame:IsShown(), "opened again, the wheel closes the window")
    joystick.press("PAD2")
    assert(not wheel.frame:IsShown(), "and B closes the wheel")
    wheel.take()
    equal(game.ui.page, first, "the window is where it was")
    joystick.press("PAD2")
    assert(not game.ui.frame:IsShown() and not wheel.ear:IsShown())
    wheel.take()
    assert(game.ui.frame:IsShown())
    game.ui.frame:Hide()
    assert(not wheel.ear:IsShown(), "closed with the mouse")
end)

test("in combat nothing of the wheel hears the joystick", function()
    local game, wheel, joystick = start()
    joystick.open()
    joystick.fight(true)
    assert(not wheel.frame:IsShown() and not wheel.ear:IsShown())
    wheel.open()
    wheel.take()
    assert(not wheel.ear:IsShown())
    equal(#joystick.said, 3)
    wheel.stop()
    assert(wheel.active, "the keys cannot change in combat")
    joystick.fight(false)
    wheel.take()
    local page = game.ui.page
    joystick.fight(true)
    -- The joystick could not put it away in the middle of a fight.
    assert(not game.ui.frame:IsShown() and not wheel.ear:IsShown())
    joystick.fight(false)
    wheel.take()
    equal(game.ui.page, page)
end)

test("without the gamepad interface nothing of it starts", function()
    local _, wheel, joystick = start()
    joystick.api.C_InputInterfaceStyle.GetCurrentStyle = function()
        return 0
    end
    joystick.beat(2)
    assert(not wheel.active)
    equal(next(joystick.bindings), nil)
    wheel.open()
    wheel.take()
    equal(wheel.ear, nil)
end)

test("beside the wheel: what the lit page is and what waits there", function()
    local game, wheel, joystick = start()
    local words = game.runtime.L
    game.runtime.HomeWaiting.list = function()
        return {
            { title = "Maraudon, domani", page = "calendar" },
            { title = "Due pezzi", page = "upgrades" },
        }
    end
    game.ui.unreadNotices = function()
        return 2
    end
    joystick.open()
    local card = wheel.frame.card
    equal(card.lines[2]:GetText(), "Due pezzi")
    joystick.press("PADDUP")
    equal(card.about:GetText(), words.navigationAbout.equipment)
    equal(card.lines[1]:GetText(), "Due pezzi")
    assert(not card.lines[2]:IsShown())
    joystick.press("PADRSHOULDER")
    equal(card.lines[1]:GetText(), "Maraudon, domani")
    joystick.push(-1, 0)
    equal(card.lines[1]:GetText(), "2 notifiche da leggere")
end)

test("Percorso BIS is there from level 56, and nowhere before", function()
    local game, wheel, joystick = start()
    local ui, core, files = game.ui, game.core, game.runtime
    local at = core.platform:serverTime()
    ui:show()
    local record = {
        current = {
            id = "raid",
            kind = "raid",
            -- Too early for bags and repairs.
            start = at + 2 * 86400,
            cutoff = at + 2 * 86400,
            minimum = 0,
            maximum = 0,
            cancelled = false,
        },
        responses = {},
    }
    for level, open in pairs({ [1] = false, [55] = false, [56] = true, [60] = true }) do
        joystick.api.UnitLevel = function()
            return level
        end
        core.roster.members[core.character].level = level
        -- The wheel closed the window.
        ui:show()
        ui:navigate("overview")
        equal(ui.tabs.bisRoad.available, open)
        equal(ui.railItems.bis:IsShown(), open)
        ui:navigate("bisRoad")
        equal(ui.page == "bisRoad", open)
        local found = false
        for _, page in ipairs(ui:searchPages()) do
            found = found or page.key == "bisRoad"
        end
        equal(found, open)
        local squads = files.Squads.of(core)
        squads.upcoming = function()
            return { { raid = "onyxiasLair", record = { responses = {} } } }
        end
        equal(core.guides:read(files.Guides.id("raid", "onyxiasLair")) ~= nil, open)
        squads.upcoming = nil
        local rows = files.CalendarView.readyRows({ core = core, go = {} }, record, { rules = {} }, at)
        equal(#rows, open and 1 or 0)
        -- Its place in the wheel says from when: nothing lights up or opens there.
        joystick.open()
        equal(
            wheel.frame.segments[2].label:GetText(),
            open and "Percorso BIS" or "Percorso BIS\ndal livello 56"
        )
        equal(wheel.frame.segments[2].icon:GetAlpha(), open and 1 or 0.3)
        joystick.push(0.8, 0.8)
        equal(wheel.chosen, open and 2 or nil)
        joystick.push(0, 0)
        equal(wheel.frame:IsShown(), not open)
        wheel.open()
        joystick.press("PADRSHOULDER")
        joystick.push(0.8, 0.8)
        equal(wheel.chosen, 2)
        joystick.press("PADLSHOULDER")
        equal(wheel.chosen, open and 2 or nil)
        wheel.release()
    end
end)

test("the player chooses the keys of the wheel and of the window", function()
    local _, wheel, joystick = start()
    local letters = { labelStyle = "Letters", sticks = {} }
    joystick.api.C_GamePad.GetDeviceMappedState = function()
        return letters
    end
    joystick.beat(1)
    local held, settings = joystick.held, wheel.ui.core.settings
    local function offered(name, value)
        for _, offer in ipairs(wheel.offers(name)) do
            if offer[1] == value then
                return offer[2]
            end
        end
    end
    -- Once each, and what the game already uses is not among them.
    equal(#wheel.offers("wheel"), 8)
    equal(offered("wheel", "PADLTRIGGER+PADFORWARD"), nil)
    equal(offered("wheel", "default"), "LT + Menu")
    joystick.core["SHIFT-PADLSTICK"] = "SOMETHING"
    equal(#wheel.offers("wheel"), 7)
    equal(offered("take", "PADLTRIGGER+PADLSTICK"), nil)

    wheel.choose("wheel", "PADRTRIGGER+PADRSTICK")
    equal(settings.joystickKeys.wheel, "PADRTRIGGER+PADRSTICK")
    assert(wheel.about():find("RT + R3 apre", 1, true), wheel.about())
    held.PADLTRIGGER = true
    wheel.watch()
    equal(joystick.press("PADFORWARD"), true)
    equal(wheel.mode, nil)
    held.PADLTRIGGER, held.PADRTRIGGER = nil, true
    wheel.watch()
    equal(joystick.press("PADLSTICK"), true)
    equal(joystick.press("PADRSTICK"), false)
    equal(wheel.mode, "wheel")
    -- The same keys close it, and the click of the stick stays away from the game.
    wheel.watch()
    equal(joystick.press("PADRSTICK"), false)
    equal(wheel.mode, nil)
    -- From a page too, where the click alone is the game's.
    wheel.take()
    held.PADRTRIGGER = nil
    equal(joystick.press("PADRSTICK"), true)
    held.PADRTRIGGER = true
    equal(joystick.press("PADRSTICK"), false)
    equal(wheel.mode, "wheel")
    wheel.release()
    held.PADRTRIGGER = nil

    -- The keys of the other one change places with these.
    wheel.choose("take", "PADRTRIGGER+PADRSTICK")
    equal(table.concat({ wheel.chord("take") }, "+"), "PADRTRIGGER+PADRSTICK")
    equal(table.concat({ wheel.chord("wheel") }, "+"), "PADLTRIGGER+PADBACK")
    wheel.choose("wheel", "default")
    wheel.choose("take", "default")
    equal(settings.joystickKeys, nil)
    wheel.choose("take", "PADLTRIGGER+PADFORWARD")
    equal(wheel.caption("wheel"), "LT + View")
    wheel.choose("wheel", "default")
    equal(settings.joystickKeys, nil)

    -- What was saved and is not understood counts for nothing.
    settings.joystickKeys = { wheel = "PAD1", take = 7 }
    joystick.beat(1)
    equal(wheel.caption("wheel"), "LT + Menu")
    settings.joystickKeys = nil
end)

test("other keys for the wheel take the place of Share", function()
    local _, wheel, joystick = start()
    joystick.beat(1)
    equal(wheel.single, true)
    equal(#wheel.offers("wheel"), 9)
    wheel.choose("take", "PADLTRIGGER+PADFORWARD")
    equal(wheel.choice("wheel"), "default")
    equal(wheel.single, true)
    wheel.choose("wheel", "PADRTRIGGER+PADFORWARD")
    equal(wheel.single, false)
    joystick.held.PADSOCIAL = true
    wheel.watch()
    equal(wheel.mode, nil)
    joystick.held.PADSOCIAL = nil
    wheel.choose("wheel", "default")
    equal(wheel.single, true)
    wheel.choose("take", "default")
    equal(wheel.ui.core.settings.joystickKeys, nil)
end)

test("Opzioni has a row for each of the two, with the joystick and with the mouse", function()
    local game, wheel, joystick = start()
    joystick.beat(1)
    local ui = game.ui
    ui:navigate("options")
    wheel.take()
    local mouse = ui.options
    local function rowOf(name)
        for _, row in ipairs(ui:viewOf("options").pad.rows) do
            if row:IsShown() and row.data and row.data.name == name then
                return row
            end
        end
    end
    equal(rowOf("Tasto della ruota").value:GetText(), "Share")
    local row = rowOf("Tasto della finestra")
    equal(row.turn, nil)
    row:SetMenuOpen(true)
    equal(game.runtime.ChoiceList.owner, row)
    game.runtime.ChoiceList.close()
    for _, line in ipairs(mouse.keyRows) do
        assert(line:IsShown())
    end
    -- The entry after the present one is taken, and the row says it by itself.
    game.runtime.ChoiceList.turn(row, 1)
    equal(game.core.settings.joystickKeys.take, "PADLTRIGGER+PADFORWARD")
    equal(rowOf("Tasto della finestra").value:GetText(), wheel.caption("take"))
    game.core.settings.joystickOff = true
    joystick.beat(1)
    mouse:refresh()
    for _, line in ipairs(mouse.keyRows) do
        assert(not line:IsShown())
    end
    game.core.settings.joystickOff, game.core.settings.joystickKeys = nil, nil
end)
