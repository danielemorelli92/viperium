local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- The window on the whole screen and what goes on behind it: the character who
-- was running, the questions of the client, the joystick put away.
local function start(page)
    local game = Game.start(addon, World, { guild = true })
    local run, api = game.runtime, game.core.platform.api
    local wheel, pages = run.GamepadWheel, run.GamepadPage
    local pad = { ui = game.ui, run = run, page = pages, wheel = wheel, game = game, api = api, style = 1 }
    api.Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
    api.C_InputInterfaceStyle = {
        GetCurrentStyle = function()
            return pad.style
        end,
    }
    local names = { "Left", "Right", "Movement", "Camera" }
    pad.sticks = { Left = 0, Right = 0, Movement = 0, Camera = 0 }
    api.C_GamePad = {
        GetActiveDeviceID = function()
            return 1
        end,
        GetDeviceMappedState = function()
            local sticks = {}
            for index, name in ipairs(names) do
                sticks[index] = { x = 0, y = pad.sticks[name] }
            end
            return { labelStyle = "Shapes", sticks = sticks }
        end,
        StickIndexToConfigName = function(index)
            return names[index + 1]
        end,
    }
    api.IsKeyDown = function()
        return false
    end
    wheel.ui = game.ui
    game.core.settings.joystickTaught = true
    wheel.tick(game.ui)
    if page then
        game.ui:show()
        game.ui:openTab(page)
        game.client.settle()
    end
    function pad.press(...)
        for _, button in ipairs({ ... }) do
            local ear = wheel.ear
            assert(ear:IsShown(), "nobody hears " .. button)
            ear:GetScript("OnGamePadButtonDown")(ear, button)
            ear:GetScript("OnGamePadButtonUp")(ear, button)
            game.client.settle()
        end
    end
    -- One move of a stick, up or down; whether the game hears it.
    function pad.push(stick, y)
        pad.sticks[stick] = y
        local ear, passed = wheel.ear, nil
        if not ear:IsShown() then
            return true
        end
        ear.SetPropagateKeyboardInput = function(_, on)
            passed = on
        end
        ear:GetScript("OnGamePadStick")(ear, stick, 0, y, 1)
        return passed
    end
    -- What the client asks, and the looks of the page at it.
    function pad.ask(event, ...)
        local ears = pad.ui.stageParts.ears
        ears:GetScript("OnEvent")(ears, event, ...)
    end
    function pad.look(count)
        local ears = pad.ui.stageParts.ears
        for _ = 1, count do
            local beat = ears:GetScript("OnUpdate")
            if beat then
                beat(ears, run.GamepadStage.look)
            end
        end
    end
    function pad.window(name)
        local window = { shown = true }
        function window:IsShown()
            return self.shown
        end
        api[name] = window
        return window
    end
    return pad
end

test("a run that began before the page ends for the game, whichever name of the stick comes first", function()
    for _, order in ipairs({ { "Left", "Movement" }, { "Movement", "Left" } }) do
        local pad = start("overview")
        pad.sticks.Left, pad.sticks.Movement = 1, 1
        pad.wheel.take()
        local heard, first = { Left = 1, Movement = 1 }, pad.page.chosen.control
        local function both(left, movement)
            for _, name in ipairs(order) do
                local y = name == "Left" and left or movement
                if pad.push(name, y) then
                    heard[name] = y
                end
            end
        end
        both(0.9, 0.9)
        both(0.3, 0.1)
        equal(pad.page.chosen.control, first, "the run does not move the choice")
        both(0.02, 0)
        assert(heard.Left < 0.2, "the game heard the end of it")
        equal(heard.Movement, 0, "under both names")
        -- The next push is for the page.
        both(-0.9, -0.9)
        equal(heard.Movement, 0)
        assert(heard.Left < 0.2 and pad.page.chosen.control ~= first)
    end
end)

test("a slow walk that began before the page ends for the game", function()
    local pad = start("overview")
    pad.sticks.Left, pad.sticks.Movement = 0.3, 0.12
    pad.wheel.take()
    assert(pad.push("Movement", 0))
end)

test("with the wheel open the character walks over the game, and not behind a page", function()
    local pad = start("overview")
    pad.wheel.take()
    pad.wheel.open()
    assert(pad.ui.stage and pad.ui:onScreen())
    assert(not pad.push("Movement", 1), "nobody would see where")
    pad.push("Movement", 0)
    pad.press("PAD2")
    equal(pad.wheel.mode, "page")
    pad.press("PADBACK")
    pad.wheel.open()
    assert(pad.push("Movement", 1) and pad.push("Left", 1))
end)

test("the joystick put away with the window open leaves the page of the mouse", function()
    local pad = start("overview")
    pad.wheel.take()
    equal(pad.ui.activeView, pad.ui.dashboardPad)
    pad.style = 0
    pad.wheel.tick(pad.ui)
    pad.game.client.settle()
    equal(pad.ui.stage, nil)
    assert(pad.ui:onScreen())
    equal(pad.ui.activeView, pad.ui.dashboard)
end)

test("the page comes back after the questions that leave the player where they were", function()
    local pad = start("members")
    local named = {
        START_LOOT_ROLL = "GamepadGroupLootRollFrame",
        PARTY_INVITE_REQUEST = "StaticPopup2",
        QUEST_DETAIL = "QuestFrame",
        ROLE_POLL_BEGIN = "RolePollPopup",
        READY_CHECK = false,
        CONFIRM_SUMMON = false,
        RESURRECT_REQUEST = false,
        DUEL_REQUESTED = false,
        PLAYER_DEAD = false,
    }
    for event, name in pairs(named) do
        pad.wheel.take()
        assert(pad.ui.stage)
        local window = pad.window(name or "StaticPopup1")
        pad.ask(event)
        assert(not pad.ui:onScreen(), event)
        pad.look(3)
        assert(not pad.ui:onScreen(), event .. " still waits")
        window.shown = false
        pad.look(2)
        equal(pad.ui:onScreen(), name ~= false, event)
    end
    -- A question that is not where it is looked for: better away than over it.
    pad.wheel.take()
    pad.ask("START_LOOT_ROLL")
    pad.look(2)
    assert(not pad.ui:onScreen())
    -- Of what a group of the list answers only the invitation is a question.
    pad.wheel.take()
    pad.ask("LFG_LIST_APPLICATION_STATUS_UPDATED", 1, "applied")
    assert(pad.ui:onScreen())
    pad.ask("LFG_LIST_APPLICATION_STATUS_UPDATED", 1, "invited")
    assert(not pad.ui:onScreen())
end)

test("a question of the game while the wheel is open over a page: B goes to the game", function()
    local pad = start("overview")
    pad.wheel.take()
    pad.wheel.open()
    pad.ask("READY_CHECK")
    assert(not pad.ui:onScreen())
    if pad.wheel.mode then
        pad.press("PAD2")
    end
    assert(not pad.ui:onScreen() and pad.wheel.mode == nil)
end)

test("X never takes back what it did: that is in Altro, under the name of the chosen row", function()
    local pad = start("groups")
    pad.wheel.take()
    local words, groups, view = pad.run.L, pad.game.core.groups, pad.ui.groupsPad
    local function choose(key)
        local way, _, stop = "PADDUP", pad.page.current()
        for index = 1, 2 * #view.list.entries do
            if stop.entry == key then
                break
            end
            way = index > #view.list.entries and "PADDDOWN" or way
            pad.press(way)
            _, stop = pad.page.current()
        end
        equal(stop.entry, key)
        pad.page.tick(1)
    end
    -- What «Altro» offers for the chosen row, by caption.
    local function offered()
        pad.press("PAD4")
        local card, found = pad.run.GamepadSheet.card, {}
        for _, row in ipairs(card.rows) do
            if row:IsShown() then
                found[row.label:GetText()] = row
            end
        end
        return found, card.title:GetText()
    end
    local theirs
    for _, entry in ipairs(view.list.entries) do
        local search = view.searches[entry.key]
        local act = search and entry.primary and entry.primary[1]
        theirs = theirs or act == words.signalInterested and entry.key
    end
    choose(theirs)
    pad.press("PAD3")
    assert(select(2, groups:interestRoster(theirs)), "X says it")
    pad.page.tick(1)
    equal(view.list.shown.key, theirs)
    assert(not view.list.gold:IsShown(), "a second X does nothing")
    pad.press("PAD3")
    assert(select(2, groups:interestRoster(theirs)))
    local found, title = offered()
    equal(title, view.list.shown.name)
    found[words.signalInterestCancel]:Click("LeftButton")
    pad.game.client.settle()
    assert(not select(2, groups:interestRoster(theirs)))
    -- The player's own.
    local status, key =
        groups:publish({ kind = "dungeon", activity = 101, roles = 1, xp = true, loot = true })
    equal(status, "signalPublished")
    view:refresh()
    pad.game.client.settle()
    choose(key)
    assert(view.list.shown.open and not view.list.gold:IsShown())
    pad.press("PAD3")
    assert(groups:get(key), "X does not close it")
    offered()[words.signalWithdraw]:Click("LeftButton")
    pad.game.client.settle()
    assert(not groups:get(key) or groups:get(key).state ~= "open", "Altro does")
end)

test("Y right after a move offers what concerns the row just chosen", function()
    local pad = start("members")
    pad.wheel.take()
    local list, invited = pad.ui.membersPad.list, nil
    pad.page.tick(1)
    local before = list.shown.key
    pad.press("PADDDOWN")
    local _, stop = pad.page.current()
    assert(stop.entry ~= before)
    pad.press("PAD4")
    equal(list.shown.key, stop.entry, "the sheet followed the choice first")
    equal(pad.run.GamepadSheet.card.title:GetText(), list.shown.name)
    pad.run.GroupParts.invite = function(_, member)
        invited = member.guid
        return "groupsInvited"
    end
    pad.page.tick(1)
    pad.press("PAD1")
    equal(invited, stop.entry)
end)

test("the cross stops on a row that came after the page was read, and reaches the last one", function()
    local pad = start("groups")
    pad.wheel.take()
    local list, groups = pad.ui.groupsPad.list, pad.game.core.groups
    local many = #list.entries
    local function walk()
        for index = 1, #list.entries do
            equal(select(2, pad.page.current()).entry, list.entries[index].key)
            pad.press("PADDDOWN")
        end
        for _ = 1, #list.entries do
            pad.press("PADDUP")
        end
    end
    walk()
    equal(
        groups:publish({ kind = "pvp", activity = pad.run.SignalModel.pvp.battleground }),
        "signalPublished"
    )
    pad.ui:refreshPage()
    equal(#list.entries, many + 1)
    pad.page.tick(pad.page.look)
    walk()
end)

test("a page that is still of the mouse is larger on the stage, and as before without it", function()
    local pad = start("competitions")
    local ui = pad.ui
    local zoom = pad.run.GamepadStage.zoom
    equal(ui.competitions.pane:GetScale(), 1)
    pad.wheel.take()
    equal(ui.competitions.pane:GetScale(), zoom)
    ui:navigate("calendar")
    local view = ui.calendarPad
    equal(view.pane:GetScale(), 1)
    local key, event = next(pad.game.core.calendar:data())
    view:openEvent(key)
    equal(view.pane:GetScale(), 1)
    view:openForm()
    equal(view.screen, "form")
    equal(view.pane:GetScale(), 1)
    event.current.kind = "raid"
    view:openReserves(key)
    equal(view.screen, "reserves")
    equal(view.pane:GetScale(), zoom)
    view:openBoard()
    equal(view.pane:GetScale(), 1)
    ui:navigate("competitions")
    pad.style = 0
    pad.wheel.tick(ui)
    pad.game.client.settle()
    equal(ui.competitions.pane:GetScale(), 1)
end)

test("what is open on the stage is not drawn from the start while nobody touches it", function()
    local pad = start("notifications")
    local ui, Calendar = pad.ui, pad.run.CalendarView
    pad.wheel.take()
    ui:navigate("calendar")
    local key, event = next(pad.game.core.calendar:data())
    event.current.kind = "raid"
    ui.calendarPad:openEvent(key)
    pad.game.client.settle()
    local was, anew = Calendar.refresh, 0
    Calendar.refresh = function(self, quiet)
        anew = anew + (quiet and 0 or 1)
        return was(self, quiet)
    end
    for _ = 1, 3 do
        ui:refresh(false, true)
    end
    equal(anew, 0)
    ui.calendarPad:openReserves(key)
    anew = 0
    for _ = 1, 3 do
        ui:refresh(false, true)
    end
    Calendar.refresh = was
    equal(anew, 0)
    equal(ui.calendarPad.pane:GetScale(), pad.run.GamepadStage.zoom)
end)
