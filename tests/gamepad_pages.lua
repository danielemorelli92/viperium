local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

local all = { "PADDUP", "PADDRIGHT", "PADDDOWN", "PADDLEFT" }

-- The addon with the gamepad interface on and the joystick in the window.
local function start(page)
    local game = Game.start(addon, World, { guild = true })
    local run = game.runtime
    local wheel, pages, api = run.GamepadWheel, run.GamepadPage, game.core.platform.api
    api.Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
    api.C_InputInterfaceStyle = {
        GetCurrentStyle = function()
            return 1
        end,
    }
    local held = {}
    api.IsKeyDown = function(key)
        return held[key] == true
    end
    wheel.ui = game.ui
    if page then
        game.ui:show()
        game.ui:openTab(page)
        game.client.settle()
    end
    wheel.take()
    local pad = { ui = game.ui, run = run, page = pages, wheel = wheel, held = held, game = game }
    function pad.wait(seconds)
        local ear = wheel.ear
        for _ = 1, math.max(1, math.floor(seconds / 0.05 + 0.5)) do
            if ear:IsShown() then
                ear:GetScript("OnUpdate")(ear, 0.05)
            end
        end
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
    function pad.trigger(button)
        held[button] = true
        pad.wait(0.05)
        held[button] = nil
        pad.wait(0.05)
    end
    function pad.seen()
        return pages.current()
    end
    return pad
end

test("the joystick wanders in every page and never loses its place", function()
    local pad = start()
    local seeds = tonumber(os.getenv("PRESSES") or 60)
    for _, group in ipairs(pad.run.Shell.groups) do
        for _, key in ipairs(group.pages) do
            if pad.ui.tabs[key].available then
                local trail = {}
                math.randomseed(#key * 7 + seeds)
                pad.ui:show()
                pad.ui:openTab(key)
                pad.game.client.settle()
                for _ = 1, seeds do
                    if pad.wheel.mode ~= "page" then
                        -- It may have walked over its own switch in Opzioni.
                        pad.game.core.settings.joystickOff = nil
                        pad.wheel.tick(pad.ui)
                        pad.wheel.take()
                    end
                    local dice, button = math.random(20), nil
                    button = dice <= 11 and all[math.random(4)]
                        or dice <= 14 and "PAD1"
                        or dice == 15 and "PAD2"
                        or dice == 16 and "PAD4"
                        or dice == 17 and "PADLSHOULDER"
                        or dice == 18 and "PADRSHOULDER"
                        or dice == 19 and "PAD3"
                    trail[#trail + 1] = button or "RT"
                    local ok, problem = pcall(function()
                        if button then
                            pad.press(button)
                        else
                            pad.trigger("PADRTRIGGER")
                        end
                        pad.wait(0.4)
                        local control, stop = pad.seen()
                        if pad.wheel.mode == "page" and stop then
                            assert(control:IsVisible(), "the choice is not on screen")
                            assert(pad.page.glow:IsShown(), "no frame around the choice")
                        end
                    end)
                    if not ok then
                        error(
                            key
                                .. " on "
                                .. pad.ui.page
                                .. " after "
                                .. table.concat(trail, " ")
                                .. "\n"
                                .. problem,
                            0
                        )
                    end
                end
            end
        end
    end
end)

-- The way of the cross, without moving: inside the list first, then out of it.
local function beside(pad, stops, from, x, y)
    local near = y ~= 0 and from.scroll and pad.run.GamepadStops.next(stops, from, x, y, true)
    return near or pad.run.GamepadStops.next(stops, from, x, y)
end

-- Everything of the page on screen that can be pressed is on the way of the
-- cross. What a scrolled part hides comes in sight when it is chosen, as it does
-- while playing, and the way goes on from there.
local function reachesAll(pad, name)
    pad.game.client.settle()
    pad.page.read()
    local stops, seen = pad.page.found.stops, {}
    local _, first = pad.seen()
    local queue = { first and first.control }
    seen[queue[1] or 0] = true
    while queue[1] do
        local control, from = table.remove(queue), nil
        for _, stop in ipairs(stops) do
            from = stop.control == control and stop or from
        end
        if from and pad.run.GamepadStops.hidden(from) and pad.run.GamepadStops.reveal(from) then
            pad.game.client.settle()
            pad.page.read()
            stops, from = pad.page.found.stops, nil
            for _, stop in ipairs(stops) do
                from = stop.control == control and stop or from
            end
        end
        for _, way in ipairs(from and { { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } } or {}) do
            local stop = not (way[1] ~= 0 and from.control.turn) and beside(pad, stops, from, way[1], way[2])
            if stop and not seen[stop.control] then
                seen[stop.control] = true
                queue[#queue + 1] = stop.control
            end
        end
    end
    for _, stop in ipairs(stops) do
        assert(
            seen[stop.control] or pad.run.GamepadStops.hidden(stop),
            name .. ": out of reach " .. tostring(pad.page.caption(stop.control))
        )
    end
    return #stops
end

-- What the game itself does: up, again and again, from the step to do now.
test("in a class quest opened further down, the cross goes up to what it gives", function()
    local pad = start("classGuide")
    pad.ui.classGuide:showQuests()
    pad.wait(0.4)
    local view, met = pad.ui.classGuide, {}
    local function go(button, done)
        for _ = 1, 12 do
            local control, stop = pad.seen()
            if done(control, stop) then
                return
            end
            met[#met + 1] = button .. " " .. tostring(pad.page.caption(control) or control.itemLink)
            pad.press(button)
        end
        error("the cross does not get there: " .. table.concat(met, ", "))
    end
    go("PADDRIGHT", function(_, stop)
        return stop and stop.scroll == view.scroll
    end)
    view.scroll:SetVerticalScroll(60)
    go("PADDUP", function(control)
        return control.itemLink == "item:18466"
    end)
end)

test("the cross reaches everything that can be pressed", function()
    local pad = start()
    for _, group in ipairs(pad.run.Shell.groups) do
        for _, key in ipairs(group.pages) do
            if pad.ui.tabs[key].available then
                pad.ui:openTab(key)
                reachesAll(pad, key)
            end
        end
    end
end)

test("the cross reaches every chapter of a reputation, its stages and its sources", function()
    local pad = start("reputations")
    local view = pad.ui.reputations
    for _, id in ipairs({ 576, 729, 529 }) do
        view:select(id)
        for _, chapter in ipairs({ "climb", "quests", "rewards" }) do
            view:show(chapter)
            assert(reachesAll(pad, id .. " " .. chapter) > 3)
        end
    end
end)

test("A opens a row, B comes back to it", function()
    local pad = start("members")
    local first = pad.seen()
    pad.press("PADDDOWN", "PADDDOWN")
    local control, stop = pad.seen()
    assert(control ~= first and stop.entry ~= nil)
    local entry = stop.entry
    pad.press("PAD1")
    pad.wait(0.4)
    assert(not control:IsVisible(), "the profile took the place of the list")
    pad.press("PAD2")
    local _, back = pad.seen()
    equal(back.entry, entry)
    equal(pad.ui:onScreen(), true)
    pad.press("PAD2")
    equal(pad.ui:onScreen(), false)
end)

test("a long list scrolls under the cross and keeps the thing chosen", function()
    local pad = start("members")
    local seen = {}
    for _ = 1, 40 do
        local _, stop = pad.seen()
        seen[stop.entry or 0] = true
        pad.press("PADDDOWN")
    end
    local count = 0
    for _ in pairs(seen) do
        count = count + 1
    end
    local _, last = pad.seen()
    assert(count > 12 and last.scroll:GetVerticalScroll() > 0, "rows out of sight are reached")
    assert(not pad.run.GamepadStops.hidden(last))
end)

test("X presses the golden button from anywhere, and the cross does not stop on it", function()
    local pad = start("groups")
    local list = pad.ui.groupsPad.list
    while not (list.shown and list.shown.primary) do
        pad.press("PADDDOWN")
        pad.page.tick(1)
    end
    local gold = pad.page.golden()
    equal(gold.kind, "primary")
    for _, stop in ipairs(pad.page.found.stops) do
        assert(stop.control ~= gold)
    end
    local pressed = 0
    gold:SetScript("OnClick", function()
        pressed = pressed + 1
    end)
    pad.press("PAD3")
    equal(pressed, 1)
end)

test("Y opens what is not at hand, and A waits before it chooses there", function()
    local pad = start("members")
    local chip, on = pad.game.client.env.CreateFrame("Button", nil, pad.ui.frame), false
    chip:SetScript("OnClick", function()
        on = not on
    end)
    chip:Hide()
    pad.ui.membersPad.more = {
        {
            "Tank",
            chip,
            checked = function()
                return on
            end,
        },
    }
    pad.press("PAD4")
    local sheet = pad.run.GamepadSheet
    assert(sheet.shade:IsShown())
    local row = pad.seen()
    equal(row.value:GetText(), "No")
    pad.press("PAD1")
    equal(row.value:GetText(), "No")
    pad.wait(0.4)
    pad.press("PAD1")
    equal(row.value:GetText(), "Sì")
    assert(sheet.shade:IsShown(), "a switch leaves it open")
    pad.press("PAD2")
    assert(not sheet.shade:IsShown() and pad.ui:onScreen())
    pad.press("PAD4", "PADBACK")
    assert(not sheet.shade:IsShown(), "it leaves with the joystick")
end)

test("what cannot be undone asks for A held down", function()
    local pad = start("options")
    local control, pressed = pad.seen(), 0
    equal(control.turn, nil)
    control.kind = "red"
    control:SetScript("OnClick", function()
        pressed = pressed + 1
    end)
    pad.press("PAD1")
    pad.wait(1.5)
    equal(pressed, 0)
    local ear = pad.wheel.ear
    ear:GetScript("OnGamePadButtonDown")(ear, "PAD1")
    pad.wait(0.8)
    equal(pressed, 0)
    pad.wait(0.3)
    equal(pressed, 1)
    ear:GetScript("OnGamePadButtonUp")(ear, "PAD1")
end)

test("LT and RT turn when let go, and only alone", function()
    local pad = start("upgrades")
    local board = pad.ui.upgrades.board
    local slot = board.slot
    local first = board.chosen
    assert(#board.shown > 1, "a slot with more than one choice")
    pad.wait(0.4)
    pad.trigger("PADRTRIGGER")
    equal(board.chosen, board.shown[2])
    pad.trigger("PADLTRIGGER")
    equal(board.chosen, first)
    pad.held.PADLTRIGGER = true
    pad.wait(0.05)
    pad.press("PADLSHOULDER")
    pad.held.PADLTRIGGER = nil
    pad.wait(0.05)
    equal(board.chosen, first)
    equal(board.slot, slot)
end)

test(
    "Equipaggiamento with the joystick: a grid of slots, the comparison follows, the mouse has its row",
    function()
        local pad = start("upgrades")
        local board = pad.ui.upgrades.board
        local _, stop = pad.seen()
        equal(stop.control.slot, board.slot)
        local rows = {}
        for _, cell in ipairs(board.cells) do
            rows[math.floor(cell:GetTop() + 0.5)] = true
        end
        local count = 0
        for _ in pairs(rows) do
            count = count + 1
        end
        equal(count, 3)
        for _, button in ipairs({ "PADDRIGHT", "PADDLEFT", "PADDDOWN", "PADDUP" }) do
            pad.press(button)
            pad.wait(0.4)
            local control = pad.seen()
            if control.slot then
                equal(board.slot, control.slot)
            end
        end
        -- The stronger of two rings has the choices of the other, not an empty panel.
        local places, open = board.model.bySlot, board.slot
        local one, two = places.Finger0Slot, places.Finger1Slot
        local kept = { one.choices, one.better, two.choices }
        one.choices, one.better = {}, "Finger1Slot"
        two.choices = #two.choices > 0 and two.choices or places[open].choices
        board:select("Finger0Slot")
        equal(board.chosen, two.choices[1])
        equal(board.kicker:GetText(), "Da mettere in Ring 2")
        assert(not board.notice:IsShown())
        one.choices, one.better, two.choices = unpack(kept, 1, 3)
        board:select(open)
        -- Another page and back: on the slot left there.
        local left = board.slot
        pad.ui:openTab("dungeonLoot")
        pad.game.client.settle()
        pad.ui:openTab("upgrades")
        pad.game.client.settle()
        pad.wait(0.4)
        equal(board.slot, left)
        equal(pad.seen().slot, left)
        -- A piece worn: the page goes on to the next one, and so does the joystick.
        local now = pad.game.core.platform:time() or 0
        for _, row in ipairs(board.model.slots) do
            if row.wear then
                board:select(row.slot)
                board.asked = { id = board.chosen.id, link = board.chosen.link, slot = row.slot, at = now }
                row.worn, row.wear = board.chosen, nil
                break
            end
        end
        local worn = board.asked.slot
        board:draw(board.model, board.reading, now)
        pad.wait(0.6)
        assert(board.slot ~= worn, "the next slot")
        equal(pad.seen().slot, board.slot)
        -- Back to the mouse.
        pad.press("PADBACK")
        pad.ui:show()
        pad.ui:openTab("upgrades")
        pad.game.client.settle()
        pad.ui.upgrades:refresh()
        equal(board.staged, false)
        equal(board.frame:GetScale(), 1)
        assert(board.strip.turn and not board.choices:IsShown())
    end
)

test("a notice over a page is a line at the foot until the joystick asks for it", function()
    local pad = start("bisRoad")
    pad.wait(0.4)
    -- The one that LT + View opens, of those the evening already has.
    local card, line = pad.run.GamepadBoards.first(pad.ui).frame, pad.page.strip
    card:GetScript("OnUpdate")(card, 1)
    equal(card:GetAlpha(), 0)
    assert(line.news:IsShown())
    assert(line.news:GetText():find(card.title:GetText(), 1, true), line.news:GetText())
    pad.wheel.answer()
    card:GetScript("OnUpdate")(card, 1)
    assert(card.held and card:GetAlpha() == 1, "asked for, it is there")
    assert(not line.news:IsShown())
end)

test("Percorso BIS with the joystick: three lists, the goals with LB RB, the detail and back", function()
    local pad = start("bisRoad")
    local view = pad.ui.bisRoadPad
    local member = pad.game.core.roster.members[pad.game.core.character]
    member.classID, member.level = 11, 60
    view:chooseBuild("feralBear")
    for _ = 1, 40 do
        view:refresh()
        pad.game.client.settle()
    end
    pad.wait(0.4)
    local list = view.list
    assert(#list.entries > 0, "somewhere to go")
    equal(list.shown, list.entries[1])
    assert(list.shown.primary and view.signed)
    local names = {}
    for index = 1, #list.names do
        names[index] = view.tab
        if view.tab == "gear" then
            equal(#list.entries, 16)
            pad.press("PADDDOWN")
            pad.wait(0.4)
            equal(list.shown.key, list.entries[2].key)
            assert(list.shown.primary, "the first step to have the piece")
        end
        pad.trigger("PADRTRIGGER")
        pad.wait(0.4)
    end
    equal(table.concat(names, " "), "todo meanwhile gear")
    equal(view.tab, "todo")
    local mode = view.reading.mode
    pad.press("PADRSHOULDER")
    assert(view.reading.mode ~= mode, "the other goal")
    pad.press("PADLSHOULDER")
    equal(view.reading.mode, mode)
    pad.wait(0.4)
    -- The chain of the set has a detail of its own.
    pad.trigger("PADRTRIGGER")
    pad.wait(0.4)
    local key = list.shown.key
    pad.press("PAD1")
    pad.wait(0.4)
    assert(view.help.detail and view.help.detail.frame:IsVisible() and not list.pane:IsShown())
    assert(not view.signed and #view:more() == 0)
    pad.press("PAD2")
    pad.wait(0.4)
    assert(list.pane:IsVisible() and view.signed)
    equal(list.shown.key, key)
    -- «Altro» opens the builds, which stay open until one is chosen.
    local List = pad.run.ChoiceList
    pad.press("PAD4")
    pad.wait(0.1)
    pad.press("PAD1")
    List.screen:GetScript("OnUpdate")(List.screen, 0.02)
    equal(List.owner, view.builds)
    pad.wait(0.3)
    -- It begins on the build shown; the one of the player is the first.
    for _ = 1, 40 do
        if pad.seen() ~= List.rows[1] then
            pad.press("PADDUP")
            pad.wait(0.3)
        end
    end
    pad.press("PAD1")
    equal(List.owner, nil)
    equal(view:otherBuild(), nil)
end)

test("the cross held down goes on by itself", function()
    local pad = start("members")
    local ear = pad.wheel.ear
    local _, from = pad.seen()
    ear:GetScript("OnGamePadButtonDown")(ear, "PADDDOWN")
    pad.wait(0.3)
    local _, second = pad.seen()
    pad.wait(0.4)
    local _, later = pad.seen()
    assert(from.entry ~= second.entry and later.entry ~= second.entry)
    ear:GetScript("OnGamePadButtonUp")(ear, "PADDDOWN")
    pad.wait(0.5)
    local _, last = pad.seen()
    pad.wait(0.5)
    equal(select(2, pad.seen()).entry, last.entry)
end)

test("the choice stays on its row, in sight, when others come above it", function()
    local pad = start("members")
    local view = pad.ui.activeView
    local list, more = view.list, 0
    for _ = 1, 7 do
        pad.press("PADDDOWN")
        pad.wait(0.3)
    end
    local chosen, set = pad.page.chosen.entry, list.set
    function list.set(own, names, key, entries, message)
        local rows = {}
        for index = 1, more do
            rows[index] = { key = "new" .. index, name = "Nuovo " .. index }
        end
        for _, entry in ipairs(entries) do
            rows[#rows + 1] = entry
        end
        return set(own, names, key, rows, message)
    end
    for count = 1, 3 do
        more = count
        view:refresh()
        pad.wait(0.5)
        local stop = pad.page.chosen
        equal(stop.entry, chosen)
        assert(stop.control:GetBottom() >= stop.scroll:GetBottom() - 1, "the row is out of sight")
    end
end)

test("A and X do nothing when the page has moved under them, and a list opens again", function()
    local pad = start("upgrades")
    local list, menu = pad.run.ChoiceList, nil
    for _, stop in ipairs(pad.page.found.stops) do
        menu = menu or stop.control.viperiumChoices and stop.control
    end
    pad.page.click(menu)
    assert(list.menu:IsVisible() and pad.page.root == list.menu)
    -- The list closes by itself, and B is pressed before the next look.
    list.close()
    pad.press("PAD2")
    assert(list.menu:IsShown(), "not taken away for good")
    pad.wheel.take()
    pad.ui:openTab("calendar")
    pad.press("PAD1")
    equal(pad.ui.page, "calendar")
    equal(pad.ui.calendarPad.key, nil, "no event was opened in place of what was chosen")
end)

test("the joystick turns itself off in Opzioni, and the pictures follow what is in sight", function()
    local pad = start("options")
    pad.wheel.tick(pad.ui)
    pad.wheel.take()
    local settings = pad.game.core.settings
    local toggle = pad.ui.options and pad.ui.options.wheel or pad.ui[pad.ui.page].wheel
    pad.page.click(toggle)
    equal(settings.joystickOff, true)
    assert(not pad.wheel.active and not pad.wheel.ear:IsShown())
    local ear = pad.wheel.ear
    ear:GetScript("OnGamePadButtonDown")(ear, "PAD1")
    assert(not pad.page.goldSign:IsShown() and not pad.page.strip:IsShown())
end)

test("with the joystick the window takes the whole screen, and is as before without", function()
    local pad = start("members")
    local game, frame = pad.game, pad.ui.frame
    local stage = game.runtime.GamepadStage
    frame:Hide()
    pad.ui:show()
    game.client.settle()
    local function where()
        local point, _, other, x, y = frame:GetPoint(1)
        local size = { point, other or point, x, y, frame:GetWidth(), frame:GetHeight() }
        return table.concat(size, " ") .. frame:GetFrameStrata()
    end
    local before, scaled = where(), 1
    frame.SetScale = function(_, value)
        scaled = value
    end
    for _, screen in ipairs({ { 1600, 1000 }, { 1280, 720 }, { 3440, 1440 } }) do
        game.client.screenWidth, game.client.screenHeight = unpack(screen)
        pad.wheel.take()
        local scale = screen[2] / stage.height
        assert(math.abs(scaled - scale) < 0.001)
        equal(frame:GetWidth(), math.min(stage.widest, screen[1] / scale))
        equal(frame:GetHeight(), stage.height - stage.top - stage.foot)
        equal(frame:GetFrameStrata(), "HIGH", "under the questions of the game")
        for _, name in ipairs({ "rail", "closeButton", "searchButton", "settingsButton", "resizeHandle" }) do
            assert(not pad.ui[name]:IsShown(), name)
        end
        pad.press("PADFORWARD")
        assert(pad.wheel.frame:IsShown(), "the wheel opens in its place")
        assert(not frame:IsShown() and not pad.page.strip:IsShown() and not pad.ui.stage)
    end
    game.client.screenWidth, game.client.screenHeight = 1600, 1000
    pad.ui:show()
    game.client.settle()
    equal(where(), before)
    equal(scaled, 1)
    assert(pad.ui.rail:IsShown() and pad.ui.closeButton:IsShown() and pad.ui.searchButton:IsShown())
end)

test("the page on the whole screen leaves when the game asks something", function()
    local pad = start("members")
    pad.game.core.settings.joystickTaught = true
    pad.wheel.tick(pad.ui)
    pad.wheel.take()
    local ears = pad.ui.stageParts.ears
    ears:GetScript("OnEvent")(ears, "START_LOOT_ROLL")
    assert(not pad.ui.frame:IsShown() and not pad.wheel.ear:IsShown())
    equal(pad.ui.stage, nil)
    -- Back once the question has its answer.
    local api, shown = pad.game.core.platform.api, true
    api.GamepadGroupLootRollFrame = {
        IsShown = function()
            return shown
        end,
    }
    local function look(count)
        for _ = 1, count do
            local beat = ears:GetScript("OnUpdate")
            if beat then
                beat(ears, 0.5)
            end
        end
    end
    look(4)
    assert(not pad.ui.frame:IsShown(), "the question is still there")
    shown = false
    look(1)
    assert(pad.ui.stage and pad.wheel.ear:IsShown(), "the page is back with the joystick")
    equal(ears:GetScript("OnUpdate"), nil)
    -- Not when the player went on, nor after a death.
    shown = true
    ears:GetScript("OnEvent")(ears, "START_LOOT_ROLL")
    pad.wheel.open()
    look(2)
    equal(ears:GetScript("OnUpdate"), nil)
    shown = false
    look(2)
    assert(not pad.ui.frame:IsShown())
    pad.wheel.release()
    pad.wheel.take()
    ears:GetScript("OnEvent")(ears, "PLAYER_DEAD")
    equal(ears:GetScript("OnUpdate"), nil)
    assert(not pad.ui.frame:IsShown())
end)

test("Panoramica with the joystick: the large part follows the choice, A opens, X does", function()
    local pad = start("overview")
    local home = pad.ui.dashboardPad
    equal(pad.ui.activeView, home)
    local shelves, seen = home.shelves, 0
    for _, step in ipairs({ "", "PADDRIGHT", "PADDDOWN", "PADDDOWN", "PADDLEFT" }) do
        if step ~= "" then
            pad.press(step)
        end
        pad.page.tick(1)
        local data = pad.page.chosen.control.data
        assert(data, "only the cards are stopped on")
        equal(shelves.shown, data)
        seen = seen + 1
    end
    equal(seen, 5)
    local key = shelves.focus
    home:refresh(true)
    equal(shelves.focus, key, "drawn again on the same card")
    pad.press("PAD4")
    pad.wait(0.5)
    pad.press("PAD1")
    assert(home.settings and home.settings.shade:IsShown(), "Altro holds the choice of the guides")
    pad.press("PAD2")
    assert(not home.settings.shade:IsShown())
    local opened
    shelves.shown.open = function()
        opened = true
    end
    pad.press("PAD1")
    assert(opened)
    pad.press("PADBACK")
    pad.ui:show()
    pad.game.client.settle()
    equal(pad.ui.activeView, pad.ui.dashboard, "with the mouse the page of the mouse")
end)

test("an event that waits is the first thing of Panoramica, and X answers it", function()
    local pad = start("overview")
    pad.press("PADBACK")
    local record, restore = Game.fixtures.waitingEvent(pad.run, pad.game.core)
    local core, answer = pad.game.core, nil
    core.calendar.respond = function(_, event, state, role)
        answer = { event, state, role }
        return "calendarResponseSaved"
    end
    local mine = 4
    core.groups.myRoles = function()
        return mine
    end
    pad.wheel.take()
    local home = pad.ui.dashboardPad
    home:refresh(true)
    pad.press("PADDUP", "PADDUP", "PADDUP", "PADDUP", "PADDUP", "PADDUP", "PADDLEFT", "PADDLEFT", "PADDLEFT")
    pad.page.tick(1)
    equal(pad.page.chosen.control.data.title, record.current.title)
    pad.press("PAD3")
    equal(answer[1], record)
    equal(answer[2] .. answer[3], "CD")
    -- Nothing waits any more: the card stays with the answer until the page is left.
    local Waiting = pad.run.HomeWaiting
    local event, list = Waiting.event, Waiting.list
    Waiting.event = function() end
    Waiting.list = function()
        return {}
    end
    home:refresh(true)
    pad.page.tick(1)
    local data = pad.page.chosen.control.data
    equal(data.title, record.current.title)
    equal(data.label, pad.run.L.calendarOwn.C)
    equal(data.primary, nil)
    home.pane:Hide()
    home.pane:Show()
    home:refresh(true)
    pad.page.tick(1)
    assert(pad.page.chosen.control.data.title ~= record.current.title, "the page was left")
    Waiting.event, Waiting.list = event, list
    home:refresh(true)
    pad.press("PADDUP", "PADDUP", "PADDUP", "PADDUP", "PADDUP", "PADDUP", "PADDLEFT", "PADDLEFT", "PADDLEFT")
    -- Two roles: the event asks which, on its page.
    mine, answer = 6, nil
    home:refresh(true)
    pad.page.tick(1)
    pad.press("PAD3")
    equal(answer, nil)
    restore()
end)

test("Membri with the joystick: the sheet follows the choice, LT and RT change the list", function()
    local pad = start("members")
    local view, core = pad.ui.membersPad, pad.game.core
    equal(pad.ui.activeView, view)
    local list = view.list
    equal(view.listed, "online")
    for _ = 1, 9 do
        pad.press("PADDDOWN")
        pad.page.tick(1)
        equal(list.shown, pad.seen().data)
    end
    equal(list.count:GetText(), addon.L.padList.place:format(10, #list.entries))
    local key = list.focus
    view:refresh()
    equal(list.focus, key, "made again on the same member")
    equal(select(2, pad.seen()).entry, key)
    local seen = {}
    for _ = 1, #list.names do
        pad.trigger("PADRTRIGGER")
        seen[view.listed] = #list.entries
        equal(#list.entries, list.names[list.at][3])
        pad.page.tick(1)
        equal(list.shown, pad.seen().data)
    end
    equal(view.listed, "online", "the lists go round")
    assert(seen.all > seen.online and seen.tank < seen.online and seen.damager)
    local told
    pad.run.GroupParts.whisper = function(_, member)
        told = member.guid
    end
    while list.focus == core.character do
        pad.press("PADDDOWN")
        pad.page.tick(1)
    end
    pad.press("PAD3")
    equal(told, list.focus)
    pad.press("PAD4")
    pad.wait(0.4)
    -- What concerns the chosen member is above, under their name.
    equal(pad.run.GamepadSheet.card.title:GetText(), list.shown.name)
    pad.press("PADDDOWN", "PAD1")
    equal(pad.run.Letters.field, view.membersSearch, "the first of the page looks for a name")
    pad.press("PAD2")
    pad.ui:openMember(told)
    equal(view.memberGuid, told, "a link of another page opens here")
    pad.press("PADBACK")
    pad.ui:show()
    equal(pad.ui.activeView, pad.ui.members)
end)

-- The captions of «Altro», which stays open and closes with B.
local function others(pad)
    pad.press("PAD4")
    pad.wait(0.4)
    local names = {}
    for index, row in ipairs(pad.run.GamepadSheet.card.rows) do
        names[index] = row:IsShown() and row.label:GetText() or nil
    end
    assert(pad.run.GamepadSheet.shade:IsShown(), "it stays open")
    pad.press("PAD2")
    return table.concat(names, ",")
end

test("a reputation with the joystick: its head and chapters, and the mouse finds its own again", function()
    local pad = start("reputations")
    local view, mouse = pad.ui.reputationsPad, pad.ui.reputations
    pad.wait(0.6)
    pad.press("PAD1")
    pad.wait(0.6)
    local guide, cover = mouse.guide, view.cover
    equal(cover.sheet.pane:IsVisible(), true)
    equal(cover.sheet.title:GetText(), guide.status.faction.name)
    equal(guide.band:IsShown(), false)
    equal(guide.strip:IsShown(), false)
    pad.press("PADRSHOULDER")
    equal(guide.chapter, "quests")
    pad.press("PADRSHOULDER")
    equal(guide.chapter, "rewards")
    equal(guide.rewards.pane:IsVisible(), true)
    local before = guide.status.faction.id
    pad.trigger("PADRTRIGGER")
    assert(guide.status.faction.id ~= before, "LT and RT go to the next one")
    equal(guide.chapter, "rewards", "and the chapter stays")
    equal(cover.sheet.title:GetText(), guide.status.faction.name)
    local id = pad.run.Guides.id("reputation", guide.status.faction.id)
    local guides = pad.run.Guides.of(pad.ui.core)
    local followed = guides:follows(id) ~= nil
    assert(others(pad):find(pad.run.L.guideFollow, 1, true))
    pad.press("PAD4")
    pad.wait(0.4)
    pad.press("PAD1")
    equal(guides:follows(id) ~= nil, not followed)
    pad.press("PAD2")
    pad.press("PAD2")
    equal(cover.sheet.pane:IsShown(), false)
    pad.press("PAD1")
    pad.press("PADBACK")
    pad.ui:show()
    equal(guide.band:IsShown(), true)
    equal(guide.strip:IsShown(), true)
    equal(mouse.pane:GetScale(), 1)
    equal(mouse.pane:GetNumPoints(), 2)
end)

test("Classe with the joystick: the chapters, the three guides and another build from «Altro»", function()
    local pad = start("classGuide")
    local view, mouse = pad.ui.classGuidePad, pad.ui.classGuide
    pad.wait(0.6)
    local sheet, build = view.cover.sheet, mouse.build
    equal(pad.ui.activeView, view)
    equal(sheet.title:GetText(), build.name)
    equal(mouse.band:IsShown(), false)
    pad.press("PADRSHOULDER")
    equal(mouse.section, "rotation")
    equal(sheet.chapters.chosen, "rotation")
    pad.trigger("PADRTRIGGER")
    equal(mouse.build.mode, "pvp")
    equal(sheet.title:GetText(), mouse.build.name)
    pad.trigger("PADLTRIGGER")
    equal(mouse.build, build)
    pad.press("PAD4")
    pad.wait(0.4)
    pad.press("PAD1")
    pad.wait(0.4)
    local List = pad.run.ChoiceList
    List.screen:GetScript("OnUpdate")(List.screen, 0.02)
    equal(List.owner, mouse.builds, "the builds stay open")
    pad.press("PADDDOWN", "PAD1")
    pad.wait(0.4)
    assert(mouse.build ~= build and mouse.build.mode ~= "pvp")
    equal(sheet.title:GetText(), mouse.build.name)
    view:openShellTab("quests")
    equal(mouse.questMode, true)
    equal(sheet.chapters:IsShown(), false)
    pad.page.read()
    pad.trigger("PADLTRIGGER")
    equal(mouse.questMode, false, "one leaves the quests with the button that led there")
    pad.trigger("PADRTRIGGER")
    equal(mouse.questMode, true)
    pad.press("PADBACK")
    pad.ui:show()
    equal(mouse.band:IsShown(), true)
    equal(mouse.pane:GetScale(), 1)
end)

test("B goes back on the one that was opened, also after turning its chapters", function()
    for _, page in ipairs({ "members", "reputations" }) do
        local pad = start(page)
        pad.wait(0.6)
        local first = pad.page.chosen.entry
        pad.press("PADDDOWN", "PADDDOWN")
        pad.wait(0.4)
        local opened = pad.page.chosen.entry
        assert(opened ~= first)
        pad.press("PAD1")
        pad.wait(0.4)
        pad.press("PADRSHOULDER")
        pad.trigger("PADRTRIGGER")
        pad.wait(0.4)
        pad.press("PAD2")
        equal(pad.page.chosen.entry, opened, page)
    end
end)

test("a profile with the joystick: X writes, the sections are in the bar, LT and RT change member", function()
    local pad = start("members")
    local view = pad.ui.membersPad
    local told
    for _, entry in ipairs(view.list.entries) do
        local row = entry.make and entry.make() or entry
        told = told or row.primary and row.key
    end
    view:openMember(told)
    pad.page.read()
    pad.wait(0.4)
    local sheet, profile = view.cover.sheet, view.profileView
    equal(sheet.pane:IsVisible(), true)
    equal(sheet.gold:IsShown(), true)
    local wrote = 0
    profile.contact:SetScript("OnClick", function()
        wrote = wrote + 1
    end)
    pad.press("PAD3")
    equal(wrote, 1)
    pad.press("PADRSHOULDER")
    equal(profile.section, "equipment")
    equal(sheet.chapters.chosen, "equipment")
    assert(others(pad):find(pad.run.L.padMembers.invite, 1, true))
    pad.trigger("PADRTRIGGER")
    assert(view.memberGuid ~= told)
    equal(sheet.title:GetText(), pad.run.Widgets.display(profile.selected.target))
    view:openMember(view.core.character)
    equal(sheet.gold:IsShown(), false, "nobody writes to themselves")
    pad.press("PAD2")
    equal(sheet.pane:IsShown(), false)
    equal(view.list.pane:IsVisible(), true)
end)

test("an event with the joystick: X answers, the choice stays there, its chapters are in the bar", function()
    local pad = start("calendar")
    local view, L = pad.ui.calendarPad, pad.run.L
    local key
    for _, entry in ipairs(view.list.entries) do
        key = entry.primary and entry.key or key
    end
    view:openEvent(key)
    pad.page.read()
    pad.wait(0.4)
    local card, given = view.card, {}
    equal(pad.seen(), card.gold)
    view.service.respond = function(_, record, status, role)
        given[#given + 1] = status .. role
        record.responses[view.core.character] = {
            actor = view.core.character,
            status = status,
            role = role,
            at = pad.ui.core.platform:serverTime(),
            revision = 1,
        }
        return "calendarResponseSaved"
    end
    pad.press("PADDUP")
    equal(pad.seen().turn ~= nil, true, "the roles are turned")
    pad.press("PADDLEFT")
    equal(view.roleIndex, 2)
    pad.press("PAD3")
    pad.wait(0.4)
    equal(given[1], "CH")
    equal(card.gold:IsShown(), false)
    local control = pad.seen()
    equal(control.kind, "chosen", "the gold frame is on the answer given")
    equal(control.label:GetText(), pad.run.CalendarWords.answer(view.service:get(key).current, "C", "H"))
    pad.press("PADDDOWN", "PAD1")
    pad.wait(0.4)
    equal(given[2], "UH")
    equal(pad.seen().label:GetText(), L.calendarAnswers.U, "on the new one, not on the old")
    equal(pad.seen().kind, "chosen")
    local more = others(pad)
    equal(more:find(L.calendarAnswers.R, 1, true), nil, "what is in sight is not repeated")
    pad.press("PADRSHOULDER")
    equal(view.screen, "lineup")
    equal(view.signed, true)
    equal(view.answered.entries[1].guid ~= nil, true)
    pad.press("PADLSHOULDER")
    equal(view.screen, "detail")
    pad.press("PAD2")
    equal(view.screen, "board")
end)

test("who organizes a raid with the joystick: a place, an invitation, the end asks first", function()
    local pad = start("calendar")
    local view, L = pad.ui.calendarPad, pad.run.L
    local service, done = view.service, {}
    local key
    for _, entry in ipairs(view.list.entries) do
        key = service:get(entry.key) and entry.key or key
    end
    local record, me = service:get(key), view.core.character
    for _, member in ipairs(view.core.roster.namedMembers) do
        if member.guid ~= me and not done.guid then
            done.guid = member.guid
            record.current.minimum, record.current.maximum = 0, 0
            record.responses[member.guid] =
                { actor = member.guid, status = "C", role = "D", at = record.current.created, revision = 1 }
        end
    end
    service.canAct = function()
        return true
    end
    service.decide = function(_, _, guid, choice)
        done.decided = guid .. choice
        return "calendarSaved"
    end
    service.invite = function(_, _, guid)
        done.invited = guid
        return "calendarInvited"
    end
    view:openEvent(key)
    pad.page.read()
    assert(others(pad):find(L.calendarEdit, 1, true))
    view.cancel:Click()
    pad.wait(0.4)
    equal(view.confirm:IsShown(), true)
    pad.press("PAD2")
    equal(view.confirm:IsShown(), false)
    pad.press("PADRSHOULDER")
    pad.wait(0.4)
    while view.answered.shown.guid ~= done.guid do
        pad.press("PADDDOWN")
        pad.page.tick(1)
    end
    pad.press("PAD3")
    equal(done.invited, done.guid)
    assert(others(pad):find(L.calendarWait, 1, true))
    pad.press("PAD4")
    pad.wait(0.4)
    pad.press("PADDDOWN", "PAD1")
    equal(done.decided, done.guid .. "W")
end)

test("the four chapters of a raid are turned by the same buttons, also those of the mouse", function()
    local pad = start("calendar")
    local view = pad.ui.calendarPad
    local service, key = view.service, nil
    for _, entry in ipairs(view.list.entries) do
        key = service:get(entry.key) and entry.key or key
    end
    local current = service:get(key).current
    current.kind, current.title, current.location = "raid", "Onyxia's Lair", "Onyxia's Lair"
    service.canAct = function()
        return true
    end
    view:openEvent(key)
    pad.page.read()
    local walked = {}
    for index = 1, 4 do
        pad.wait(0.4)
        walked[index] = view.screen
        equal(pad.ui.page, "calendar")
        equal(#view:shellPath(), 2)
        pad.press("PADRSHOULDER")
    end
    equal(table.concat(walked, " "), "detail lineup reserves rules")
    equal(view.screen, "detail")
    pad.press("PADLSHOULDER")
    equal(view.screen, "rules")
    pad.press("PAD2")
    equal(view.screen, "board")
end)

test("a search with the joystick: X joins, the choice stays, and «Altro» takes it back", function()
    local pad = start("groups")
    local view, L = pad.ui.groupsPad, pad.run.L
    local service, key = view.service, nil
    for _, entry in ipairs(view.list.entries) do
        key = entry.primary and entry.primary[1] == L.signalInterested and entry.key or key
    end
    assert(key, "a search one can join")
    view:select(key)
    pad.page.read()
    pad.wait(0.4)
    equal(pad.seen(), view.card.gold)
    local interested = false
    service.interestRoster = function()
        return {}, interested
    end
    service.setInterest = function(_, _, active)
        interested = active
        return active and "signalInterestAdded" or "signalInterestRemoved"
    end
    pad.press("PAD3")
    pad.wait(0.4)
    equal(interested, true)
    equal(view.screen, "details")
    equal(view.card.gold:IsShown(), false)
    equal(pad.seen().inSight, true, "on what is left to do")
    assert(others(pad):find(L.signalInterestCancel, 1, true))
    view.giveUp:Click()
    equal(interested, false)
    pad.press("PAD2")
    equal(view.screen, "board")
end)

test("one's own search with the joystick: the choice stays on the same person", function()
    local pad = start("groups")
    local view = pad.ui.groupsPad
    local service, guild = view.service, view.core.roster.namedMembers
    local me, get, key, party = view.core.character, service.get, nil, {}
    for _, entry in ipairs(view.list.entries) do
        key = get(service, entry.key) and entry.key or key
    end
    service.get = function(...)
        return setmetatable({ owner = me, kind = "help" }, { __index = get(...) })
    end
    service.people = function()
        local people = {}
        for index = 1, 5 do
            local member = guild[index]
            people[index] = { guid = member.guid, member = member, own = member.guid == me, online = true }
        end
        return people
    end
    view.core.platform.inOwnGroup = function(_, guid)
        return party[guid] == true
    end
    view:select(key)
    pad.page.read()
    pad.wait(0.4)
    pad.press("PADDRIGHT", "PADDDOWN")
    local _, stop = pad.seen()
    local entry, top = stop.entry, stop.control:GetTop()
    assert(entry:find("^whisper:"), entry)
    view:refresh()
    pad.page.read()
    equal(select(2, pad.seen()).entry, entry)
    -- Who enters the group leaves the list: the others move up, the choice with them.
    party[guild[1].guid] = true
    view:refresh()
    pad.page.read()
    equal(select(2, pad.seen()).entry, entry)
    assert(pad.seen():GetTop() > top)
end)

test("Compagni and Eventi with the joystick: every list, every sheet, the page of one under A", function()
    for page, screen in pairs({ groups = "details", calendar = "detail" }) do
        local pad = start(page)
        local view = pad.ui[page .. "Pad"]
        local list, opened = view.list, 0
        equal(pad.ui.activeView, view)
        for _ = 1, #list.names do
            pad.trigger("PADRTRIGGER")
            for index = 1, #list.entries do
                local _, stop = pad.seen()
                equal(stop.entry, list.entries[index].key)
                pad.page.tick(1)
                equal(list.shown.key, stop.entry)
                assert(list.sheet:IsShown() and (list.sheet.title:GetText() or "") ~= "")
                pad.press("PADDDOWN")
            end
        end
        for index, entry in ipairs(list.entries) do
            local leaves = entry.key:find("^activity:") or entry.key == "new"
            if not leaves and entry.verb ~= addon.L.calendarOpenRace and opened == 0 then
                for _ = 1, #list.entries do
                    pad.press("PADDUP")
                end
                for _ = 2, index do
                    pad.press("PADDDOWN")
                end
                equal(select(2, pad.seen()).entry, entry.key)
                pad.press("PAD1")
                pad.wait(0.4)
                if view.screen == screen then
                    opened = opened + 1
                    equal(view.signed, true)
                    pad.press("PAD2")
                    equal(view.screen, "board")
                    equal(select(2, pad.seen()).entry, entry.key, "back on the same one")
                end
            end
        end
        equal(#view:more() > 0, true)
        equal(opened, 1, page)
        pad.press("PADBACK")
        pad.ui:show()
        equal(pad.ui.activeView, pad.ui[page])
    end
end)

-- Opens a dungeon or the guide of one of its stops with the joystick in hand.
local function dungeon(key, chapter)
    local pad = start("dungeonLoot")
    pad.game.core.settings.joystickTaught = true
    pad.ui:navigate("activities", nil, { dungeonKey = key, chapter = chapter })
    pad.game.client.settle()
    pad.page.read()
    return pad, pad.ui.activitiesPad
end

test("the dungeons with the joystick: LT and RT change the group, A opens one and B comes back", function()
    local pad = start("dungeonLoot")
    local view = pad.ui.dungeonLootPad
    local names = view.shelves.bar.names
    assert(#names >= 2)
    local before = view.group
    pad.trigger("PADRTRIGGER")
    assert(view.group ~= before, "another group")
    local _, stop = pad.seen()
    local shown = view.shelves.shown.key
    equal(stop.entry, shown)
    equal(stop.control, view.shelves.pools.cards[1])
    pad.press("PAD1")
    equal(pad.ui.page, "activities")
    equal(pad.ui.activitiesPad.key, shown)
    pad.press("PAD2")
    equal(pad.ui.page, "dungeonLoot")
    equal(view.group == before, false)
    equal(view.shelves.shown.key, shown)
end)

test("a link to a piece opens the chapter of the loot with the joystick", function()
    local pad = dungeon("blackrockDepths")
    local boss, chest
    for _, group in ipairs(pad.run.DungeonCatalogue.lootGroups("blackrockDepths").groups) do
        boss, chest = boss or group.index and group, chest or not group.index and group
    end
    pad.ui:navigate("dungeonLoot", nil, { key = "blackrockDepths", group = boss, item = boss.items[1] })
    equal(pad.ui.page, "dungeonGuide")
    equal(pad.ui.dungeonGuidePad.chapter, "loot")
    equal(pad.ui.dungeonGuidePad.chosen.group, boss)
    pad.ui:navigate("dungeonLoot", nil, { key = "blackrockDepths", group = chest })
    equal(pad.ui.page, "activities")
    equal(pad.ui.activitiesPad.chapter, "loot")
end)

test("a dungeon with the joystick: LB and RB go through its chapters, A opens a boss", function()
    local pad, view = dungeon("blackrockDepths")
    equal(view.chapter, "bosses")
    pad.press("PADRSHOULDER")
    equal(view.chapter, "quests")
    assert(view.questHost:IsVisible() and not view.sheet.scroll:IsShown())
    pad.press("PADRSHOULDER")
    equal(view.chapter, "loot")
    assert(not view.questHost:IsVisible())
    for _, section in ipairs(view:lootSections()) do
        for _, item in ipairs(section.rows) do
            assert(item.group, "a piece says where it comes from")
        end
    end
    pad.press("PADRSHOULDER")
    equal(view.chapter, "bosses")
    pad.press("PAD1")
    equal(pad.ui.page, "dungeonGuide")
    local guide = pad.ui.dungeonGuidePad
    equal(guide.chosen.kind, "overview")
    pad.press("PAD2")
    equal(pad.ui.page, "activities")
    pad.ui:navigate("activities", nil, { dungeonKey = "blackrockDepths", chapter = "loot" })
    assert(not view.route.frame:IsShown(), "the same dungeon, on another chapter")
end)

test("a boss with the joystick: LT and RT change boss and keep the chapter", function()
    local pad = dungeon("blackrockDepths")
    local stops = pad.run.DungeonRoute.stops("blackrockDepths")
    local first
    for index, stop in ipairs(stops) do
        first = not first and stop.kind == "boss" and index or first
    end
    pad.ui:navigate("dungeonGuide", nil, { key = "blackrockDepths", group = stops[first].group })
    pad.game.client.settle()
    pad.page.read()
    local guide = pad.ui.dungeonGuidePad
    equal(guide.chosen.name, stops[first].name)
    equal(guide.chapter, "do")
    pad.press("PADLSHOULDER")
    equal(guide.chapter, "loot")
    pad.trigger("PADRTRIGGER")
    equal(guide.chosen.name, stops[first + 1].name)
    equal(guide.chapter, "loot")
    pad.trigger("PADLTRIGGER")
    equal(guide.chosen.name, stops[first].name)
end)

-- Whether the line of the buttons has these words.
local function says(pad, words)
    for _, piece in ipairs(pad.page.strip.parts) do
        if piece.text:IsShown() and piece.text:GetText() == words then
            return true
        end
    end
    return false
end

test("B goes back to the page one came from, on the same thing", function()
    local pad, view = dungeon("blackrockDepths", "loot")
    local words = pad.run.L.gamepadPage
    pad.press("PADDDOWN", "PADDDOWN")
    local _, piece = pad.seen()
    assert(piece.entry)
    pad.press("PAD1")
    equal(pad.ui.page, "upgrades")
    assert(says(pad, words.back))
    pad.press("PAD2")
    equal(pad.ui.page, "activities")
    equal(view.chapter, "loot")
    equal(select(2, pad.seen()).entry, piece.entry)
    -- The form of a search, asked with X, is left in one press.
    pad.press("PAD3")
    equal(pad.ui.page, "groups")
    pad.press("PAD2")
    equal(pad.ui.page, "activities")
    equal(select(2, pad.seen()).entry, piece.entry)
    -- A page that no press led to begins anew.
    pad.press("PAD1")
    pad.ui:openTab("members")
    pad.game.client.settle()
    pad.press("PADDDOWN")
    assert(says(pad, words.close))
    pad.press("PAD2")
    assert(not pad.ui:onScreen())
end)

test("after a boss the dungeon is on the last one seen", function()
    local pad, view = dungeon("blackrockDepths")
    pad.press("PADDDOWN", "PADDDOWN", "PAD1")
    equal(pad.ui.page, "dungeonGuide")
    local guide = pad.ui.dungeonGuidePad
    local first = guide.chosen
    pad.trigger("PADRTRIGGER")
    pad.trigger("PADRTRIGGER")
    assert(guide.chosen ~= first)
    pad.press("PAD2")
    equal(pad.ui.page, "activities")
    equal(pad.seen(), view.route:token(guide.chosen))
    assert(view.sheet.scroll:GetVerticalScroll() > 0, "its row is in sight")
end)

test("the loot of a dungeon says whether the comparison is over", function()
    local pad, view = dungeon("blackrockDepths", "loot")
    local L = pad.run.L
    assert(not view.none:IsShown())
    for _, case in ipairs({
        { { useful = {}, pending = true }, L.activityLootLoading },
        { { useful = {}, noEquipment = true }, L.activityLootNoEquipment },
        { { useful = {} }, L.padDungeon.none },
    }) do
        view.selected = setmetatable({ loot = case[1] }, { __index = view.selected })
        view:place()
        assert(view.none:IsShown())
        equal(view.none:GetText(), case[2])
    end
end)

test("the chapters of a dungeon end above its buttons, also without the golden one", function()
    local pad, view = dungeon("blackrockDepths", "loot")
    local place = pad.run.GamepadStops.place
    for _, key in ipairs({ "blackrockDepths", "ragefireChasm" }) do
        view:open(key, "loot")
        pad.game.client.settle()
        assert(view.map:IsShown())
        assert(place(view.sheet.scroll)[2] >= place(view.map)[4], key)
    end
    assert(not view.group:IsShown(), "nobody looks for company for a dungeon this low")
end)

test("«Altro» of a dungeon puts its guide in Panoramica, and says when there is no place", function()
    local pad, view = dungeon("blackrockDepths")
    local L, guides = pad.run.L, pad.run.Guides.of(pad.game.core)
    local entry = view:more()[1]
    equal(entry[1], L.guideFollow)
    local before = entry.checked()
    entry[2]:Click("LeftButton")
    equal(entry.checked(), not before)
    if entry.checked() then
        entry[2]:Click("LeftButton")
    end
    guides.full = function()
        return true
    end
    entry = view:more()[1]
    equal(entry.checked, nil)
    pad.page.click(entry[2])
    equal(pad.ui.page, "overview")
    pad.press("PAD2")
    equal(pad.ui.page, "activities")
end)

test("every stop of every dungeon has its chapters with the joystick", function()
    local pad = dungeon("blackrockDepths")
    local widest = 0
    for _, entry in ipairs(pad.run.DungeonCatalogue.journal()) do
        pad.ui:navigate("dungeonGuide", nil, { key = entry.key })
        local guide = pad.ui.dungeonGuidePad
        for _, stop in ipairs(guide.stops) do
            guide:choose(stop)
            for _, chapter in ipairs(guide:chapterList()) do
                guide.chapter = chapter[1]
                guide:layoutPage()
                equal(guide.chapter, chapter[1])
                if chapter[1] == "abilities" then
                    widest = math.max(widest, guide.sheet.holder:GetHeight() - guide.sheet.room)
                end
            end
        end
    end
    assert(widest < 80, "the abilities of a boss are more than a page")
end)

test("the maps of every dungeon with the joystick: LT and RT go through all the stops", function()
    local pad = dungeon("blackrockDepths")
    local guide, maps = nil, 0
    local button = pad.run.PadParts.button + 10
    local function walk(entry, ways)
        pad.ui:navigate("dungeonGuide", nil, { key = entry.key })
        guide = pad.ui.dungeonGuidePad
        guide:choose(guide.stops[#guide.stops])
        for _, stop in ipairs(guide.stops) do
            if stop.kind == "overview" then
                guide:choose(stop)
            end
        end
        if guide.chosen.kind ~= "overview" or not guide:hasMaps() then
            return
        end
        guide.chapter = "maps"
        guide:layoutPage()
        equal(guide.place, 1, "a dungeon starts from its first stop")
        local seen, parts, steps = {}, 0, {}
        for _ = 1, #guide.bar.names do
            local point, name = guide.point, entry.key .. " " .. guide.place
            local part = point.part.index
            parts = parts + (seen[part] and 0 or 1)
            seen[part] = true
            assert((guide.panel.name:GetText() or "") ~= "", name)
            local text = guide.panel.text
            assert((text:GetText() or "") ~= "", name .. ": nothing beside the map")
            local low = text:GetStringHeight() + 98
            local floor = guide.panel:GetHeight()
                - 22
                - (guide.fight:IsShown() and button or 0)
                - (guide.lead:IsShown() and button or 0)
            assert(low <= floor, name .. ": the words are too many")
            if ways and point.caption and point.at % 1 == 0 then
                assert(not steps[point.at], name .. ": the same stop twice")
                steps[point.at] = true
            end
            guide.bar.turn(1)
        end
        equal(guide.place, 1)
        assert(parts >= math.max(1, #(guide.guide.parts or {})), entry.key .. ": a map is never shown")
        maps = maps + 1
    end
    local journal = pad.run.DungeonCatalogue.journal()
    for _, entry in ipairs(journal) do
        walk(entry, pad.run.DungeonMapWays.offered(entry.key))
    end
    assert(maps > 10, "the dungeons have no maps")
    -- The bosses of the tavern are drawn on a floor of their own: they have their stops too.
    guide.routes.blackrockDepths = "all"
    walk({ key = "blackrockDepths" }, true)
    local names = {}
    for _, name in ipairs(guide.bar.names) do
        names[name[2]] = true
    end
    for number = 1, 19 do
        assert(names[pad.run.L.padGuide.stop:format(number)], "stop " .. number .. " is missing")
    end
    guide.routes.blackrockDepths = nil
    -- From a stop to its boss and back.
    pad.ui:navigate("dungeonGuide", nil, { key = "blackrockDepths" })
    guide:choose(guide.stops[1])
    for _, stop in ipairs(guide.stops) do
        if stop.kind == "overview" then
            guide:choose(stop)
        end
    end
    pad.page.read()
    pad.wait(0.4)
    pad.press("PADRSHOULDER")
    equal(guide.chapter, "maps")
    equal(guide.place, 1)
    pad.wait(0.4)
    pad.trigger("PADRTRIGGER")
    equal(guide.place, 2)
    pad.wait(0.4)
    pad.trigger("PADLTRIGGER")
    equal(guide.place, 1)
    assert(guide.point.boss and pad.seen() == guide.fight)
    pad.wait(0.4)
    local boss = guide.point.boss
    pad.press("PAD1")
    equal(guide.chosen, boss)
    equal(guide.chapter, "do")
    assert(not guide.mapPane:IsShown() and guide.sheet.scroll:IsShown())
    -- B leads back to the stop, also after another boss and another chapter.
    pad.wait(0.4)
    pad.trigger("PADRTRIGGER")
    assert(guide.chosen ~= boss)
    pad.wait(0.4)
    pad.press("PADRSHOULDER")
    pad.press("PAD2")
    assert(pad.ui.page == "dungeonGuide" and guide.mapPane:IsShown(), "back on the map")
    equal(guide.place, 1)
    equal(pad.seen(), guide.fight)
end)

test("the ways of a dungeon are chosen with the joystick too", function()
    local pad = dungeon("blackrockDepths")
    pad.ui:navigate("dungeonGuide", nil, { key = "blackrockDepths" })
    local guide = pad.ui.dungeonGuidePad
    equal(guide.chosen.kind, "overview")
    local first, routes = guide:route()
    assert(guide.active and #routes > 1)
    pad.page.read()
    local found
    for _, stop in ipairs(pad.page.found.stops) do
        local card = stop.control
        found = found or card.chosen and not card.chosen:IsShown() and card
    end
    assert(found, "the second way is a stop")
    pad.page.click(found)
    assert(guide:route() ~= first, "another way")
end)

test("Notifiche with the joystick: A opens and marks as read, «Altro» does it for all", function()
    local pad = start("notifications")
    local ui, run, core = pad.ui, pad.run, pad.game.core
    local view = ui.notificationsPad
    equal(ui.activeView, view)
    local unread = view.unread
    assert(unread > 1, "the fixture has no notices")
    local notice = view.list.shown.key
    pad.press("PAD1")
    assert(ui.page ~= "notifications" and notice.read, "the notice does not open")
    pad.press("PAD2")
    equal(ui.page, "notifications")
    equal(view.list.shown.key, notice)
    equal(view.unread, unread - 1)
    pad.wait(0.4)
    pad.trigger("PADRTRIGGER")
    equal(view.listed, "unread")
    equal(#view.list.entries, unread - 1)
    pad.page.click(view.markRead)
    equal(view.unread, 0)
    equal(#view.list.entries, 0)
    pad.trigger("PADLTRIGGER")
    equal(view.listed, "all")
    assert(#run.InboxView.notices(core, core.platform:serverTime()) == #view.list.entries)
    equal(#view:more(), 2)
end)

test("Cerca with the joystick keeps what the letters found, by kind", function()
    local pad = start("search")
    local ui, letters = pad.ui, pad.run.Letters
    local view = ui.searchPad
    equal(letters.field, view.field)
    letters.write(view.field, "mar")
    for _ = 1, 400 do
        view.nextStep, view.nextDraw = 0, 0
        view:step()
    end
    letters.close()
    pad.page.read()
    local first = view.list.shown.key
    pad.press("PADDDOWN")
    assert(view.list.shown.key ~= first)
    local chosen = view.list.shown.key
    -- The names that arrive draw the list again under the choice.
    view:draw()
    pad.page.read()
    equal(view.list.shown.key, chosen)
    pad.wait(0.4)
    pad.trigger("PADRTRIGGER")
    assert(view.listed ~= "pages")
    pad.press("PAD3")
    equal(letters.field, view.field)
    letters.write(view.field, "zzzqqq")
    letters.close()
    pad.page.read()
    equal(view.list.shown.key, "again")
    pad.wait(0.6)
    pad.press("PAD1")
    equal(letters.field, view.field)
end)

test("Scaglie with the joystick: three lists, and who may gives them from «Altro»", function()
    local pad = start("treasury")
    local view = pad.ui.treasuryPad
    for _, key in ipairs({ "ways", "shop", "movements" }) do
        pad.trigger("PADRTRIGGER")
        equal(view.listed, key)
        assert(view.list.shown and #view.list.shown.sheet().facts >= 2)
    end
    -- One more movement does not take the choice away.
    local function movement(id)
        return { id = id, at = id, amount = 5, reason = "by hand " .. id, direct = true }
    end
    local given = { movement(20), movement(10) }
    local scaglie = pad.run.Scaglie
    local movements = scaglie.movements
    scaglie.movements = function()
        return given
    end
    view:refresh()
    pad.page.read()
    for _ = 1, 2 do
        pad.wait(0.4)
        pad.press("PADDDOWN")
    end
    equal(view.list.shown.name, "by hand 10")
    table.insert(given, 1, movement(30))
    view:refresh()
    pad.page.read()
    equal(view.list.shown.name, "by hand 10")
    scaglie.movements = movements
    view.core.competitions.adjustments.canAdjust = function()
        return true
    end
    view:refresh()
    equal(#view:more(), 1)
    pad.page.click(view.give)
    assert(view.adjusting and not view.list.pane:IsShown())
    equal(view.pane:GetScale(), pad.run.GamepadStage.zoom)
    pad.press("PAD2")
    assert(not view.adjusting and view.list.pane:IsShown(), "B does not come back to Scaglie")
    equal(view.pane:GetScale(), 1)
end)

test("Panoramica with the joystick: X congratulates once for what a guildmate reached", function()
    local pad = start()
    local core, said = pad.game.core, {}
    local guid
    for each in pairs(core.roster.members) do
        guid = each ~= core.character and each or guid
    end
    local at = core.platform:serverTime()
    core.guild.diary = {
        milestones = { { kind = "level", guid = guid, name = core.roster.members[guid].target, at = at } },
    }
    core.platform.api.C_ChatInfo = setmetatable({
        SendChatMessage = function(text, kind)
            said[#said + 1] = { text, kind }
        end,
    }, { __index = core.platform.api.C_ChatInfo })
    pad.ui:show()
    pad.ui:navigate("overview")
    local home = pad.ui.dashboardPad
    home:refresh(true)
    local function tile()
        for _, row in ipairs(home.model:guildRows(home.model:gather(at), at)) do
            if row.title:find("è al 60", 1, true) then
                return row
            end
        end
    end
    equal(tile().button, "Complimenti")
    tile().run()
    equal(#said, 1)
    equal(said[1][2], "GUILD")
    equal(tile().button, nil)
end)

test("Quadro with the joystick: a column at a time, the days and the campaigns in «Altro»", function()
    local pad = start()
    local policy = pad.game.core.policy
    policy.displayModerates = function()
        return true
    end
    policy.displayDirects = policy.displayModerates
    pad.ui:show()
    pad.ui:navigate("guildBoard")
    pad.game.client.settle()
    pad.page.read()
    local view = pad.ui.guildBoardPad
    equal(pad.ui.activeView, view)
    for _ = 1, 8 do
        pad.trigger("PADRTRIGGER")
        assert(view.list.shown == nil or view.list.shown.sheet())
    end
    equal(view.listed, "brief")
    pad.page.click(view.periods[30])
    equal(view.days, 30)
    pad.page.click(view.campaigns)
    assert(view.recruitPlace:IsShown() and not view.list.pane:IsShown())
    pad.press("PAD2")
    assert(view.list.pane:IsShown() and not view.recruitPlace:IsShown(), "B does not come back")
    equal(pad.ui.page, "guildBoard")
end)

-- Artigianato with a tailor in the guild, who makes a robe, and what they ordered.
local function workshop()
    local pad = start()
    local core = pad.game.core
    local service, other = core.crafting, nil
    for guid in pairs(core.roster.members) do
        other = guid ~= core.character and (not other or guid < other) and guid or other
    end
    local at = core.platform:serverTime()
    local function order(id, owner)
        return {
            owner = owner,
            id = id,
            item = "2580",
            variant = "2580",
            quantity = 2,
            profession = 197,
            recipe = 12,
            method = 0,
            status = "open",
            created = at,
            expires = at + 86400,
            revision = 1,
            sent = 0,
            received = 0,
            notes = "Per il raid",
            materials = { { item = "401", needed = 10, promised = 7, received = 0, returned = 0 } },
            history = {},
        }
    end
    local orders = { order("1", core.character), order("2", other) }
    service.list = function()
        return orders
    end
    service.get = function(_, owner, id)
        for _, row in ipairs(orders) do
            if row.owner == owner and row.id == id then
                return row
            end
        end
    end
    pad.ui:show()
    pad.ui:navigate("crafting")
    pad.game.client.settle()
    pad.page.read()
    return pad, pad.ui.craftingPad, orders, other
end

test("Artigianato with the joystick: the orders by list, A opens one and B comes back", function()
    local pad, view, orders = workshop()
    equal(pad.ui.activeView, view)
    equal(view.filter, "mine")
    equal(view.list, nil)
    local list = view.board.list
    equal(list.shown.order, orders[1])
    local sheet = list.shown.sheet()
    assert(sheet.parts[1][2][1][3]:find("7", 1, true), "what is promised is not told")
    -- What takes back is never on X.
    equal(list.shown.primary, nil)
    local offered = {}
    for _, row in ipairs(view:more()) do
        offered[row[1]] = row[2]
    end
    assert(offered["Annulla"] and offered["Proroga"] and offered["Nuovo ordine"])
    pad.press("PAD1")
    equal(view.screen, "detail")
    assert(view.signed and view.pane:GetScale() == 1)
    pad.press("PAD2")
    equal(view.screen, "board")
    equal(view.pane:GetScale(), 1)
    equal(list.shown.order, orders[1])
    pad.wait(0.4)
    pad.trigger("PADRTRIGGER")
    equal(view.filter, "all")
    pad.page.click(offered["Annulla"])
    -- It asks first, and B keeps the order.
    equal(view.board.confirm:IsShown(), true)
    pad.page.read()
    pad.wait(0.6)
    pad.press("PAD2")
    equal(view.board.confirm:IsShown(), false)
    equal(view.screen, "board")
end)

test("the page of an order with the joystick: how many, X once, and what takes back asks first", function()
    local pad, view, orders = workshop()
    local mine, done = orders[1], {}
    mine.assignee, mine.status, mine.sent = orders[2].owner, "working", 1
    view.nextStep = function()
        return { action = "receive", caption = "Ricevuti", text = "Sono arrivati", quantity = 2 }
    end
    view.service.act = function(_, _, action, amount)
        done[#done + 1] = action .. (amount and ":" .. tostring(amount) or "")
        return "craftSaved"
    end
    view:selectOrder(mine)
    pad.game.client.settle()
    pad.page.read()
    equal(view.amount, 2)
    local function press(caption)
        for _, place in ipairs(view.orderCard.placed) do
            if place.control.entry == caption then
                place.control:Click("LeftButton")
                return
            end
        end
        error("no " .. caption)
    end
    press("Uno in meno")
    equal(view.amount, 1)
    press("Uno in meno")
    equal(view.amount, 1)
    pad.wait(0.6)
    pad.press("PAD3", "PAD3")
    equal(table.concat(done, " "), "receive:1", "X pressed twice takes the next step too")
    local offered = {}
    for _, row in ipairs(view:more()) do
        offered[row[1]] = row[2]
    end
    assert(offered["Proroga di 3 giorni"] and offered["Annulla"])
    pad.page.click(offered["Annulla"])
    equal(view.board.confirm:IsShown(), true)
    equal(#done, 1)
end)

test("the page of a recipe and the profile of the artisan with the joystick", function()
    local pad, view = workshop()
    view.selectedRecipe = {
        guid = "x",
        member = "Dante",
        profession = 197,
        professionName = "Tailoring",
        recipe = 1,
        item = 2581,
        name = "Robe",
    }
    view:show("recipe")
    assert(view.signed)
    equal(#view:more(), 1)
    -- Nobody takes orders for it: X has nothing to press.
    assert(not view.recipeCard.gold:IsShown())
    view.skillsOf = function()
        return { { id = 197, name = "Tailoring", rank = 10, maximum = 75 }, { id = 356, name = "Fishing" } }
    end
    local asked = {}
    view.service.setRegistration = function(_, id, on)
        asked[#asked + 1] = id .. tostring(on)
        return "craftSaved"
    end
    pad.ui:openTab("crafting#registration")
    pad.game.client.settle()
    assert(view.signed)
    equal(view.screen, "registration")
    local found
    for _, row in ipairs(view.profileForm.rows) do
        if row:IsShown() and row.entry == 197 then
            found = row
        end
        assert(row.entry ~= 356, "a profession without recipes is offered")
    end
    found:Click("LeftButton")
    equal(asked[1], "197true")
end)

test("a notice of an order opens its page, and the menu the list, with the joystick", function()
    local pad, view, orders = workshop()
    view:selectOrder(orders[2])
    equal(view.screen, "detail")
    pad.ui:openTab("crafting#catalog")
    pad.ui:navigate("crafting")
    equal(view.screen, "board")
    equal(pad.ui.crafting, nil)
end)

test("what can be ordered with the joystick: by profession, X orders, the letters search", function()
    local pad, view = workshop()
    local function recipe(id, profession, name)
        return {
            guid = "x",
            member = "Dante",
            profession = profession,
            professionName = profession == 197 and "Tailoring" or "Leatherworking",
            recipe = id,
            item = 2580 + id,
            name = name,
            words = name:lower(),
            makers = { { guid = "x", name = "Dante" } },
            output = {
                item = 2580 + id,
                minimum = 1,
                maximum = 1,
                materials = { { quantity = 3, options = { { id = 401 } } } },
            },
        }
    end
    local catalog = view.catalog
    catalog.advance = function() end
    view.service.hasSupplier = function()
        return true
    end
    pad.ui:openTab("crafting#catalog")
    local recipes = { recipe(1, 197, "Robe"), recipe(2, 165, "Boots"), recipe(3, 197, "Cloak") }
    catalog.all = recipes
    catalog:find()
    view:refresh()
    pad.page.read()
    equal(#catalog.board.entries, 3)
    assert(catalog.board.shown.sheet().parts[1][2][1][1] == 401)
    pad.trigger("PADRTRIGGER")
    equal(catalog.usefulOnly, true)
    equal(#catalog.board.entries, 0)
    pad.wait(0.4)
    pad.trigger("PADRTRIGGER")
    assert(catalog.profession, "the professions are not among the lists")
    catalog.search:SetText("robe")
    equal(#catalog.board.entries, 1)
    equal(#view:more(), 2)
    pad.page.read()
    pad.wait(0.6)
    pad.press("PAD3")
    equal(view.screen, "create")
    -- Another recipe for the order being written: B goes back to the order as it
    -- was, even while the list is still empty, and A straight to it.
    view:changeRecipe()
    pad.wait(0.6)
    pad.press("PAD2")
    equal(view.screen, "create")
    view:changeRecipe()
    catalog.all = recipes
    catalog:find()
    view:refresh()
    equal(catalog.board.shown.primary, nil)
    catalog.board.shown.open()
    equal(view.screen, "create")
end)

test("Reputazioni with the joystick: pictures by filter, A opens one over them, B comes back", function()
    local pad = start("reputations")
    local view, mouse = pad.ui.reputationsPad, pad.ui.reputations
    equal(pad.ui.activeView, view)
    equal(view.mouse, mouse)
    pad.trigger("PADRTRIGGER")
    pad.trigger("PADRTRIGGER")
    equal(mouse.filter, "all")
    assert(view.signed and not mouse.pane:IsShown())
    pad.page.read()
    -- A name too long for its line takes a second one.
    local lines = {}
    for _, card in ipairs(view.shelves.pools.cards) do
        lines[card.title:GetText()] = card.title.more > 0 and 2 or 1
    end
    equal(lines["Argent Dawn"], 1)
    equal(lines["Durotar Supply and Logistics"], 2)
    local chosen = view.shelves.shown.key
    pad.press("PAD1")
    equal(mouse.selected, chosen)
    assert(mouse.pane:IsShown() and not view.shelves.pane:IsShown(), "the faction is not over the pictures")
    pad.wait(0.6)
    pad.press("PAD2")
    equal(mouse.selected, nil)
    assert(view.shelves.pane:IsShown() and not mouse.pane:IsShown())
    equal(view.shelves.shown.key, chosen)
    -- A link opens one at once, and the mouse finds its own page again.
    pad.ui:navigate("reputations", nil, chosen)
    assert(mouse.pane:IsShown())
    pad.wait(0.6)
    pad.press("PADBACK")
    pad.ui:show()
    pad.game.client.settle()
    equal(pad.ui.activeView, mouse)
    assert(mouse.pane:IsShown() and not view.pane:IsShown())
    equal(mouse.pane:GetScale(), 1)
end)

test("Scoperte with the joystick: a shelf for each kind, X leads there", function()
    local pad = start("collection")
    local view, mouse = pad.ui.collectionPad, pad.ui.collection
    local led
    mouse.track = function(_, row)
        led = row
    end
    mouse.rows = nil
    pad.game.core.activities.snapshot = function()
        return {
            collection = {
                {
                    special = {
                        key = "baubleBag",
                        kind = "bag",
                        item = 1,
                        level = 30,
                        steps = {},
                        minimum = 20,
                    },
                    state = "now",
                    id = 7,
                    map = 1434,
                    x = 10,
                    y = 20,
                    name = "A Bag",
                },
                {
                    special = { key = "barov", kind = "tool", item = 2, level = 58, steps = {} },
                    state = "done",
                },
            },
        }
    end
    view:refresh(true)
    pad.page.read()
    equal(#view.shelves.pools.tiles > 0, true)
    equal(view.shelves.shown.key, "baubleBag")
    if view.shelves.shown.primary then
        view.shelves.shown.primary[2]()
        equal(led.id, 7)
    end
    pad.trigger("PADRTRIGGER")
    equal(mouse.filter, "done")
    equal(view.shelves.shown.key, "barov")
    -- Its page has the head of the joystick, and one golden button at most.
    view:select("baubleBag")
    assert(view.cover.sheet.pane:IsShown() and not mouse.name:IsShown())
    view:select(nil)
    assert(not view.cover.sheet.pane:IsShown())
end)

test("Professioni with the joystick: a picture each, the guide of one opens over them", function()
    local pad = start("rewardRecipeMaterials")
    local view, mouse = pad.ui.rewardRecipeMaterialsPad, pad.ui.rewardRecipeMaterials
    equal(pad.ui.activeView, view)
    -- Without professions the view of the mouse says what to learn.
    if not (mouse.skills and mouse.skills[1]) then
        assert(mouse.pane:IsShown())
    end
    mouse.skills = { { id = 197, name = "Tailoring", rank = 120, maximum = 150 } }
    mouse.nextSteps = { [197] = { line = "Crea una tunica" } }
    mouse.refresh = function() end
    view:refresh()
    pad.page.read()
    equal(view.shelves.shown.key, "skill:197")
    equal(view.shelves.shown.count, "120/150")
    pad.wait(0.4)
    pad.press("PAD1")
    equal(mouse.selectedSkill, 197)
    assert(mouse.pane:IsShown() and not view.signed)
    -- X starts the guide and never stops it, which is in «Altro».
    mouse.guideToggle:Show()
    local started = 0
    mouse.setGuidamiActive = function()
        started, mouse.farmingEnabled = started + 1, true
    end
    mouse.stopGuidami = function()
        mouse.farmingEnabled = nil
    end
    view:head().gold[2]()
    equal(started, 1)
    equal(view:head().gold, nil)
    equal(#view:more(), 2)
    view.stop:GetScript("OnClick")(view.stop)
    equal(#view:more(), 1)
    -- No chapter of the specialization before the rank of the game.
    equal(view:head().chapters, nil)
    equal(view:head().chapter, "path")
end)

test("Specializzazione with the joystick: the choice, then its guide, and X starts Guidami on it", function()
    local pad = start("rewardRecipeMaterials")
    local core, view, mouse = pad.ui.core, pad.ui.rewardRecipeMaterialsPad, pad.ui.rewardRecipeMaterials
    core.profiles:localProfile(core.character).professions = {
        values = { { slot = 1, id = 165, name = "Leatherworking", rank = 284, maximum = 300 } },
    }
    core.roster.members[core.character].level = 57
    core.settings.specializations = nil
    mouse:refresh(true)
    view:settle()
    -- Just unlocked: the card blinks, over its own line, then the chapter until it is
    -- opened the first time. The same in the two windows.
    local function blinks(control)
        return control.blinking ~= nil and control.blinking:IsShown()
    end
    local card, first = view.shelves.pools.cards[1], mouse.tabs[1]
    assert(blinks(card) and blinks(first))
    assert(first.blinking:GetFrameLevel() > first.band.top:GetFrameLevel())
    equal(card.mark:GetText(), addon.L.specialization.chapters[2])
    mouse:openSkill(165)
    view:settle()
    equal(#view:head().chapters, 2)
    local tabs, second = view.cover.sheet.chapters.tabs, mouse.chapters.buttons[2]
    assert(blinks(tabs[2]) and blinks(second) and not blinks(tabs[1]))
    view:show("special")
    view:settle()
    equal(view:head().chapter, "special")
    assert(not blinks(tabs[2]) and not blinks(second))
    mouse:showCards()
    view:settle()
    assert(not blinks(card) and not blinks(first) and not card.mark:IsShown())
    mouse:showSkill(165, true)
    view:settle()
    local page = mouse.specialization
    assert(page.choice.frame:IsShown() and not view:head().gold)
    local function look()
        pad.wait(0.5)
        view:settle()
        pad.wait(0.5)
    end
    look()
    -- It begins on the advised path, and X takes the one it stands on.
    local columns = page.choice.columns
    equal(pad.page.chosen.control, page.choice.begin)
    equal(pad.page.golden(), columns[1].gold)
    pad.press("PADDRIGHT")
    equal(pad.page.golden(), columns[2].gold)
    pad.press("PAD3")
    look()
    local taken = addon.Specializations.followed(core, 165)
    equal(page.key, taken)
    assert(not page.advised[taken], "X took the advised path from another one")
    assert(mouse.guidamiState.special == taken)
    -- On the guide A does the step and X, from anywhere, starts Guidami.
    equal(pad.page.chosen.control, page:begin())
    equal(pad.page.chosen.control.kind, "secondary")
    equal(pad.page.caption(pad.page.golden()), addon.L.farmToggleOff)
    -- «Cambia scelta» compares them again; B goes back to the guide.
    page.change:GetScript("OnClick")(page.change)
    look()
    assert(not page.key and not view:head().gold)
    equal(pad.page.chosen.control, page.choice.begin)
    pad.press("PAD2")
    look()
    equal(page.key, taken)
    equal(pad.ui.page, "rewardRecipeMaterials")
end)

test("the buttons drawn over a card are reached by the cross, and are in «Altro» too", function()
    local pad = start("rewardRecipeMaterials")
    local game, view, mouse = pad.game, pad.ui.rewardRecipeMaterialsPad, pad.ui.rewardRecipeMaterials
    local Stops = pad.run.GamepadStops
    game.core.profiles:localProfile(game.core.character).professions = {
        values = {
            { slot = 1, id = 202, name = "Engineering", rank = 75, maximum = 150 },
            { slot = 2, id = 186, name = "Mining", rank = 60, maximum = 75 },
        },
    }
    mouse:refresh(true)
    mouse:showSkill(202)
    game.client.settle()
    -- The step is about an item: its card is there to be read, and the two buttons
    -- lie on it without being inside it.
    local card, first, second = mouse.board.action, mouse.gather, mouse.readProfession
    mouse.refresh = function() end
    pad.run.Widgets.setItem(card, 4361)
    for _, button in ipairs(mouse.board.buttons) do
        button:SetShown(button == first or button == second)
    end
    pad.run.Theme.setText(second.label, "Apri Ingegneria")
    mouse:layout()
    view:settle()
    pad.page.chosen, pad.page.kept = nil, {}
    pad.page.read()
    assert(card.itemLink and first:IsVisible() and second:IsVisible())
    equal(first:GetParent() == card, false)
    equal(pad.seen(), first)
    pad.press("PADDRIGHT")
    equal(pad.seen(), second)
    pad.press("PADDUP")
    equal(pad.seen(), card)
    local offered = {}
    for _, control in ipairs(pad.page.chosen.inner) do
        offered[pad.page.caption(control)] = true
    end
    assert(offered["Apri Ingegneria"] and offered[pad.run.L.gatherMapOpen])
    pad.press("PADDDOWN")
    equal(pad.seen(), first)
    for _, from in ipairs({ card, first }) do
        if from == card then
            pad.press("PADDUP")
        end
        equal(pad.seen(), from)
        pad.press("PAD4")
        local rows = {}
        for _, row in ipairs(pad.run.GamepadSheet.card.rows) do
            rows[row:IsShown() and row.label:GetText() or ""] = true
        end
        assert(rows["Apri Ingegneria"] and rows[pad.run.L.gatherMapOpen])
        pad.press("PAD2")
        pad.press("PADDDOWN")
        pad.press("PADDLEFT")
    end
    pad.press("PADDUP", "PADDDOWN")
    equal(pad.seen(), first)
    local opened = 0
    first:SetScript("OnClick", function()
        opened = opened + 1
    end)
    pad.press("PAD1")
    equal(opened, 1)
    -- Nothing of the page is out of the way of the cross.
    local got, queue = { [pad.page.chosen] = true }, { pad.page.chosen }
    while queue[1] do
        local stop = table.remove(queue)
        for _, way in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
            local next = Stops.next(pad.page.found.stops, stop, way[1], way[2])
            if next and not got[next] then
                got[next] = true
                queue[#queue + 1] = next
            end
        end
    end
    for _, stop in ipairs(pad.page.found.stops) do
        assert(got[stop], pad.page.caption(stop.control) or stop.control:GetObjectType())
    end
end)
