local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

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

-- The row of a form about `key`, and the press of the cross on it.
local function rowOf(form, key)
    for index = 1, form.count do
        if form.rows[index].entry == key then
            return form.rows[index]
        end
    end
end

local function onto(pad, form, key)
    for _ = 1, 40 do
        if pad.seen() == rowOf(form, key) then
            pad.wait(0.4)
            return pad.seen()
        end
        pad.press("PADDDOWN")
    end
    error("the cross does not reach " .. key)
end

local function raid(pad)
    local service = pad.ui.calendarPad.service
    local key, record = next(pad.game.core.calendar:data())
    local current = record.current
    current.kind, current.title, current.location = "raid", "Onyxia's Lair", "Onyxia's Lair"
    service.canAct = function()
        return true
    end
    return key, service
end

test("an event is made with the joystick: each row turns where it stands", function()
    local pad = start("calendar")
    local view = pad.ui.calendarPad
    view:openForm()
    pad.wait(0.4)
    local form = view.form.pad
    equal(pad.seen().entry, "place")
    local days = onto(pad, form, "day")
    local was = days.value:GetText()
    pad.press("PADDRIGHT")
    assert(days.value:GetText() ~= was, "right is the day after")
    equal(pad.seen(), days)
    pad.press("PADDLEFT")
    equal(days.value:GetText(), was)
    -- A opens the month; LB and RB turn it and B leaves it alone.
    pad.press("PAD1")
    pad.wait(0.4)
    assert(pad.page.covered, "the month is over the form")
    pad.press("PADRSHOULDER", "PAD2")
    equal(view.screen, "form")
    equal(pad.seen(), days)
    local hours = onto(pad, form, "hour")
    was = hours.value:GetText()
    pad.press("PADDRIGHT")
    assert(hours.value:GetText() ~= was)
    pad.press("PAD1")
    assert(pad.run.ChoiceList.owner == hours, "A opens the hours")
    pad.press("PAD2")
    equal(pad.seen(), hours)
    pad.press("PAD3")
    pad.game.client.settle()
    assert(view.screen ~= "form" or not form.gold:IsEnabled() or view.message, "X answers")
    if view.screen == "form" then
        pad.press("PAD2")
    end
    assert(view.screen ~= "form", "B leaves the form")
end)

test("what was refused is said until a choice changes, and B leads back on what was made", function()
    local pad = start("calendar")
    local view, L = pad.ui.calendarPad, pad.run.L
    view:openForm()
    pad.wait(0.4)
    local form = view.form.pad
    pad.press("PADDRIGHT")
    onto(pad, form, "tanks")
    while view.form.counts.tanks < 2 do
        pad.press("PADDRIGHT")
    end
    pad.press("PAD3")
    equal(form.about:GetText(), L.calendarQuotaTooMany)
    pad.press("PADDDOWN", "PADDUP")
    equal(form.about:GetText(), L.calendarQuotaTooMany)
    pad.press("PADDLEFT")
    equal(form.about:GetText(), L.padForm.seatsAbout)
    while view.form.counts.tanks > 1 do
        pad.press("PADDLEFT")
    end
    pad.press("PAD3")
    equal(view.screen, "detail")
    local made = view.key
    pad.wait(0.4)
    pad.press("PAD2")
    equal(view.screen, "board")
    equal(pad.seen().entry, made)
end)

test("a search is made with the joystick: the kind redraws the rows under the choice", function()
    local pad = start("groups")
    local view = pad.ui.groupsPad
    view:begin("dungeon")
    pad.wait(0.4)
    local form = view.formPad
    for _ = 1, 20 do
        pad.press("PADDUP")
    end
    local seen = pad.seen()
    equal(seen, form.rows[1])
    assert(seen.turn, "the first row turns")
    for _ = 1, 4 do
        pad.press("PADDRIGHT")
        equal(pad.seen(), rowOf(form, seen.entry))
    end
    pad.press("PAD2")
    assert(view.screen ~= "form", "B leaves the form")
end)

test("an announcement is written with the joystick and then corrected", function()
    local pad = start("announcements")
    local view, L, service = pad.ui.announcementsPad, pad.run.L, pad.game.core.announcements
    local policy = pad.game.core.policy
    policy.displayCan = function()
        return true
    end
    policy.can = policy.displayCan
    view:refresh()
    local many = #view.list.entries - 1
    view.list.entries[many + 1].open()
    pad.wait(0.4)
    assert(view.composing and not view.form.gold:IsEnabled(), "nothing to publish yet")
    equal(pad.seen().entry, "text")
    pad.press("PAD1")
    assert(pad.run.Letters.field == view.text, "A opens the letters")
    pad.run.Letters.write(view.text, "Stasera Onyxia")
    pad.press("PAD2")
    equal(pad.seen().entry, "text")
    assert(view.form.gold:IsEnabled())
    equal(view.form.text:GetText(), "Stasera Onyxia")
    local lasts = onto(pad, view.form, "hours")
    equal(lasts.value:GetText(), "1 giorno")
    pad.press("PADDRIGHT")
    equal(lasts.value:GetText(), "2 giorni")
    local given
    local save = service.save
    service.save = function(self, text, hours, record, ...)
        given = { text, hours, record }
        return save(self, text, hours, record, ...)
    end
    pad.press("PAD3")
    equal(given[1], "Stasera Onyxia")
    equal(given[2], 48)
    equal(given[3], nil)
    assert(L[view.message], "it says what came of it")
    if view.composing then
        pad.press("PAD2")
        equal(view.composing, nil)
    end
    equal(pad.ui.page, "announcements")
end)

test("a new form left with B finds its words again, until it is sent", function()
    local pad = start("calendar")
    local view = pad.ui.calendarPad
    view:openForm()
    local fields = view.form.fields
    fields.description:SetText("Portate le pozioni")
    view:openBoard()
    view:openForm(nil, nil)
    equal(fields.description:GetText(), "Portate le pozioni")
    -- What is being changed has its own words, and does not take them away.
    local record = select(2, next(pad.game.core.calendar:data()))
    view:openForm(record)
    assert(fields.description:GetText() ~= "Portate le pozioni")
    view:openForm()
    equal(fields.description:GetText(), "Portate le pozioni")
    fields.description:SetText("")
    view:openBoard()
    view:openForm()
    equal(fields.description:GetText(), "", "what was deleted stays deleted")
    fields.description:SetText("Portate le pozioni")
    -- The name of an event without a place, but not over the dungeon of a button.
    local free
    for _, kind in ipairs(view.form.kinds) do
        free = not addon.CalendarPlan.hasPlace(kind) and kind or free
    end
    view.form:chooseKind(assert(free))
    fields.title:SetText("Festa")
    view:openBoard()
    view:openForm()
    equal(view.form.kindChoice, free)
    equal(fields.title:GetText(), "Festa")
    view:openBoard()
    view:plan("stratholme")
    assert(fields.title:GetText():find("Stratholme"), fields.title:GetText())
    view.form:save()
    assert(view.screen ~= "form", view.message)
    view:openForm()
    equal(fields.description:GetText(), "")

    view = pad.ui.announcementsPad
    if not view then
        pad.ui:openTab("announcements")
        view = pad.ui.announcementsPad
    end
    pad.game.core.policy.displayCan = function()
        return true
    end
    view:compose()
    view.text:SetText("Stasera Onyxia")
    view:close()
    view:compose()
    equal(view.text:GetText(), "Stasera Onyxia")
end)

test("a race and an order left with B find their words again", function()
    local pad = start("competitions")
    local view = pad.ui.competitionsPad
    view.service.canCreate = function()
        return true
    end
    view:openForm()
    view.kind = addon.CompetitionModel.battleground
    view.formFields.title:SetText("Stoffe")
    view:show("board")
    view:openForm()
    equal(view.screen, "form")
    equal(view.formFields.title:GetText(), "Stoffe")
    view.kind = addon.CompetitionModel.battleground
    view:publish()
    assert(view.screen ~= "form", view.message)
    view:openForm()
    equal(view.formFields.title:GetText(), "")

    pad = start("crafting")
    view = pad.ui.craftingPad
    local function recipe(item)
        return {
            recipe = item,
            item = item,
            name = "Robe",
            words = "robe",
            profession = 197,
            professionName = "Tailoring",
            makers = {},
            output = { item = item, minimum = 1, maximum = 1, materials = {} },
        }
    end
    view:openForm(recipe(2580))
    view.inputs.notes:SetText("Entro domenica")
    view:openForm(recipe(2580))
    equal(view.inputs.notes:GetText(), "Entro domenica")
    view:openForm(recipe(2581))
    equal(view.inputs.notes:GetText(), "", "of another piece")
end)

test("an event planned for a day opens the form on that day", function()
    local pad = start("calendar")
    local view = pad.ui.calendarPad
    local Date = addon.CalendarDate
    local day = Date.midnight(Date.toRome(pad.game.core.platform:serverTime())) + 5 * Date.day
    view:plan({ content = "onyxiasLair", day = day })
    equal(view.screen, "form")
    equal(view.form.start.civilDay, day)
end)

test("the rules of the loot are kept one by one, and the choice stays on the row", function()
    local pad = start("calendar")
    local view = pad.ui.calendarPad
    local key, service = raid(pad)
    local given = {}
    service.setReserveRules = function(_, _, rules)
        given[#given + 1] = rules
        return "reservesSaved"
    end
    view:openEvent(key)
    view:openChapter("rules")
    pad.wait(0.4)
    local form = view.rules.pad
    equal(pad.seen().entry, "raid")
    assert(not rowOf(form, "count"):IsEnabled(), "the raid comes first")
    pad.press("PADDRIGHT")
    equal(#given, 1)
    assert(given[1].raid)
    equal(pad.seen().entry, "raid")
    equal(form.problem, nil)
    pad.press("PAD2")
    equal(view.screen, "board")
end)

test("Opzioni with the joystick: what is of the mouse is not there, a switch turns", function()
    local pad = start("options")
    local view, L = pad.ui.optionsPad, pad.run.L
    local names = {}
    for index = 1, view.pad.count do
        names[view.pad.rows[index].name:GetText()] = view.pad.rows[index]
    end
    equal(names[L.optionsMenu], nil)
    equal(names[L.optionsWindowSize], nil)
    equal(names[L.optionsShortcut], nil)
    assert(not view.mouse.pane:IsShown())
    -- Its own switch only by A: a slip of the cross would take the page away.
    equal(names[L.gamepadWheel.option].turn, nil)
    local control = onto(pad, view.pad, names["Pulsante sulla minimappa"].entry)
    local was = control.value:GetText()
    pad.press("PADDLEFT")
    assert(control.value:GetText() ~= was)
    equal(pad.seen(), control)
    pad.press("PAD1")
    equal(control.value:GetText(), was)
    equal(pad.seen(), control)
end)

test("Suoni with the joystick: a choice is heard, X plays it again and never changes it", function()
    local pad = start()
    local api, played = pad.game.core.platform.api, {}
    api.SOUNDKIT = { UI_BNET_TOAST = 7, MAP_PING = 8, RAID_WARNING = 9, GAMEPAD_RADIAL_MENU_OPEN = 11 }
    api.PlaySound = function(id)
        played[#played + 1] = id
        return id ~= 9
    end
    pad.ui:show()
    pad.ui:navigate("sounds")
    pad.game.client.settle()
    pad.wheel.take()
    local view, run, core = pad.ui.soundsPad, pad.run, pad.game.core
    local words, Sounds = run.L.soundPage, run.Sounds
    equal(pad.ui.activeView, view)
    equal(view.pad.gold:IsShown(), false)
    equal(#view:more(), 0)
    onto(pad, view.pad, "orders")
    equal(view.pad.gold:IsShown(), true)
    played = {}
    pad.press("PADDRIGHT")
    equal(Sounds.chosen(core, "orders"), "ping")
    pad.press("PAD3", "PAD3")
    equal(table.concat(played, ","), "8,8,8")
    equal(Sounds.chosen(core, "orders"), "ping")
    equal(pad.seen().entry, "orders")
    -- The list of all the sounds; the game does not play this one.
    pad.press("PAD1")
    equal(run.ChoiceList.owner, rowOf(view.pad, "orders"))
    pad.press("PAD2")
    Sounds.choose(core, "orders", "raid")
    view:listen("orders")
    equal(rowOf(view.pad, "orders").text:GetText(), words.unheard)
    pad.press("PADDDOWN")
    pad.wait(0.4)
    equal(view.pad.text:GetText(), words.padAbout)
    -- Nothing to hear where there is silence.
    onto(pad, view.pad, "racePoints")
    equal(view.pad.gold:IsEnabled(), false)
    equal(view:more()[1][1], words.padReset)
    view:more()[1][2]:Click()
    equal(Sounds.chosen(core, "orders"), "pop")
    equal(#view:more(), 0)
    Sounds.setOn(core, false)
    view:refresh()
    equal(view.pad.count, 1)
end)

test("Avvisi with the joystick: when, where and how long, and a notice to try", function()
    local pad = start("notificationSettings")
    local view, run, core = pad.ui.notificationSettingsPad, pad.run, pad.game.core
    local Notice = run.Notifications
    equal(pad.ui.activeView, view)
    -- Every kind of notice has its line, here and in the page of the mouse.
    local listed = {}
    for _, group in ipairs(run.InboxView.groups) do
        for index = 2, #group do
            listed[group[index]] = true
        end
    end
    for _, category in ipairs(Notice.categories) do
        assert(listed[category], category .. " is not in the options")
    end
    onto(pad, view.pad, "orders")
    pad.press("PADDRIGHT")
    equal(Notice.explicitMode(core.settings, "orders"), "popup")
    pad.press("PADDLEFT")
    equal(Notice.preferences(core.settings).orders, nil)
    onto(pad, view.pad, "duration")
    pad.press("PADDRIGHT")
    equal(Notice.duration(core.settings), 8)
    onto(pad, view.pad, "eventPersistent")
    pad.press("PADDRIGHT")
    equal(Notice.preferences(core.settings).eventPersistent, false)
    local shown = 0
    core.previewNotice = function()
        shown = shown + 1
    end
    view:refresh()
    pad.press("PAD3")
    equal(shown, 1)
    onto(pad, view.pad, "sounds")
    pad.press("PAD1")
    equal(pad.ui.page, "sounds")
    pad.press("PAD2")
    equal(pad.ui.page, "notificationSettings")
    equal(pad.seen().entry, "sounds")
end)

test("a feast and a quest of a dungeon have the head of the joystick, and lose it with the mouse", function()
    local pad = start("overview")
    local ui, platform = pad.ui, pad.game.core.platform
    platform.serverTime = function()
        return 1798286400 -- 26 December 13:00.
    end
    ui:navigate("worldEvents", nil, "winterVeil")
    pad.game.client.settle()
    local feast, mouse = ui.worldEventsPad, ui.worldEvents
    equal(ui.activeView, feast)
    assert(feast.cover.sheet.pane:IsShown() and not mouse.band:IsShown() and not mouse.strip:IsShown())
    pad.press("PADRSHOULDER")
    equal(mouse.section, 1)
    equal(feast:head().chapter, 1)
    equal(feast:more()[1][1], pad.run.L.guideFollow)
    ui:navigate("dungeonQuests", nil, { key = "maraudon", quest = 7067 })
    pad.game.client.settle()
    assert(mouse.band:IsShown() and mouse.strip:IsShown())
    local quest = ui.dungeonQuestsPad
    equal(ui.activeView, quest)
    equal(quest:head().title, quest.mouse:row(7067).title)
    assert(not quest.mouse.name:IsShown() and not quest.mouse.next:IsShown())
    pad.trigger("PADRTRIGGER")
    assert(quest.mouse.quest and quest.mouse.quest ~= 7067 or #quest.mouse.quests == 1)
end)

test("every page has its own for the joystick, but the one with texts to copy", function()
    local pad = start("overview")
    local ui, left = pad.ui, {}
    for _, section in ipairs(pad.run.Shell.groups) do
        for _, page in ipairs(section.pages) do
            page = page == "overview" and "dashboard" or page:match("^[^#]+")
            if pad.run.pageAvailable(page) then
                ui:readyView(page)
                if ui:viewOf(page) == ui[page] then
                    left[#left + 1] = page
                end
            end
        end
    end
    table.sort(left)
    -- Equipaggiamento is one board with two dresses (PadEquipment.lua).
    equal(table.concat(left, ","), "diagnostics,upgrades")
end)

test("an order is written with the joystick, its materials too", function()
    local pad = start("crafting")
    local view = pad.ui.craftingPad
    view.service.hasSupplier = function()
        return true
    end
    view:openForm({
        recipe = 12,
        item = 2580,
        name = "Robe",
        words = "robe",
        profession = 197,
        professionName = "Tailoring",
        makers = {},
        output = {
            item = 2580,
            minimum = 1,
            maximum = 1,
            materials = {
                { quantity = 3, options = { { id = 401 } } },
                { quantity = 2, options = { { id = 402 } } },
            },
        },
    })
    equal(view.screen, "create")
    pad.wait(0.4)
    local form = view.orderPad
    equal(pad.seen().entry, "quantity")
    pad.press("PADDRIGHT")
    equal(pad.seen().value:GetText(), "2")
    equal(pad.seen().entry, "quantity")
    local many = #view.formMaterials
    assert(many > 0, "the materials of the recipe")
    local item = view.formMaterials[1].item
    onto(pad, form, "material:" .. item)
    local offered
    for _, row in ipairs(view:more()) do
        offered = row[2]
    end
    assert(offered, "«Altro» takes the material away")
    offered:Click("LeftButton")
    equal(#view.formMaterials, many - 1)
    equal(rowOf(form, "material:" .. item), nil)
    pad.wait(0.4)
    equal(pad.seen().entry, "material:" .. view.formMaterials[1].item)
    view.formMaterials = { view.formMaterials[1] }
    view:more()[1][2]:Click("LeftButton")
    pad.wait(0.4)
    equal(pad.seen().entry, "add")
    pad.press("PAD2")
    assert(view.screen ~= "create", "B leaves the form")
end)

test("the soft reserves with the joystick: X reserves and only «Altro» gives up", function()
    local pad = start("calendar")
    local view, L, Reserves = pad.ui.calendarPad, pad.run.L, pad.run.RaidReserves
    local key, service = raid(pad)
    local own, other = pad.game.core.character, nil
    local members, seats = pad.game.core.roster.members, {}
    for guid in pairs(members) do
        other = guid ~= own and guid or other
    end
    local function seat(guid)
        seats[guid] = seats[guid] or { guid = guid, member = members[guid], items = {}, valid = 0 }
        return seats[guid]
    end
    Reserves.read = function()
        local board = {
            rules = { raid = "onyxiasLair", count = 2, closed = false },
            byGuid = { [own] = seat(own), [other] = seat(other) },
            members = { seat(own), seat(other) },
            byItem = {},
            hard = {},
            heirs = {},
            chosen = 0,
        }
        for _, entry in ipairs(board.members) do
            entry.valid = #entry.items
            for _, item in ipairs(entry.items) do
                board.byItem[item.id] = board.byItem[item.id] or {}
                table.insert(board.byItem[item.id], entry)
            end
        end
        return board
    end
    Reserves.bookable = function()
        return true
    end
    service.reserveProblem = function() end
    service.toggleReserve = function(_, _, id, guid)
        local items = seat(guid or own).items
        for index, item in ipairs(items) do
            if item.id == id then
                table.remove(items, index)
                return "reservesSaved"
            end
        end
        items[#items + 1] = { id = id, state = "ok" }
        return "reservesSaved"
    end
    view:openEvent(key)
    view:openChapter("reserves")
    pad.wait(0.4)
    local list = view.reserves.list
    equal(#list.entries, 2)
    assert(list.entries[1].extra, "two places are free")
    pad.press("PAD1")
    equal(list.listed, "best")
    pad.wait(0.4)
    pad.trigger("PADRTRIGGER")
    equal(list.listed, "all")
    pad.press("PADDDOWN")
    pad.wait(0.4)
    local row, piece = pad.seen(), list.shown.key
    pad.press("PAD3")
    equal(#seat(own).items, 1)
    equal(pad.seen(), row)
    equal(list.shown.key, piece)
    -- X pressed twice does not take it back.
    equal(list.shown.primary, nil)
    pad.press("PAD3")
    equal(#seat(own).items, 1)
    local drop = view:more()[1]
    equal(drop[1], L.reserves.drop)
    drop[2]:Click("LeftButton")
    equal(#seat(own).items, 0)
    pad.trigger("PADRTRIGGER")
    equal(list.listed, "taken")
    pad.wait(0.4)
    pad.trigger("PADRTRIGGER")
    equal(list.listed, "people")
    pad.wait(0.4)
    pad.press("PADDDOWN")
    pad.wait(0.4)
    pad.press("PAD3")
    equal(view.reserveFor, other)
    equal(#view:shellPath(), 3)
    pad.wait(0.4)
    pad.press("PAD2")
    equal(view.screen, "reserves")
    equal(view.reserveFor, nil)
    pad.wait(0.4)
    pad.press("PAD2")
    equal(view.screen, "board")
end)

test("the map of a piece with the joystick: LB and RB turn the zones, B closes it, X leads there", function()
    local pad = start("calendar")
    local run, opened = pad.run, 0
    local places = {
        { map = 1434, points = { { 0.3, 0.3 }, { 0.31, 0.3 }, { 0.7, 0.7 } } },
        { map = 1446, points = { { 0.4, 0.6 } } },
    }
    local function open()
        run.SourceMapView.shared(pad.game.core).open("Robe", {}, places, 1434)
        opened = opened + 1
        pad.wait(0.4)
    end
    open()
    local map = run.PadMap.spots
    assert(map.frame:IsVisible() and pad.page.root == map.frame, "the map has the joystick")
    equal(map.view.map, 1434)
    pad.press("PADRSHOULDER")
    equal(map.view.map, 1446)
    equal(pad.ui.page, "calendar")
    pad.press("PAD2")
    assert(not map.frame:IsShown() and pad.ui:onScreen(), "B closes only the map")
    open()
    local led
    local lead = run.WorldMap.lead
    run.WorldMap.lead = function(_, zone, x)
        led = { zone, x }
    end
    pad.press("PAD3")
    run.WorldMap.lead = lead
    equal(led[1], 1434)
    assert(led[2] < 40, "where most of them are")
    assert(not map.frame:IsShown() and not pad.ui.frame:IsShown(), "the game is in sight")
    equal(opened, 2)
end)

test("«Dove farmare» with the joystick: LT and RT go round the areas, X leaves the small map", function()
    local pad = start("calendar")
    local core, run, ui = pad.game.core, pad.run, pad.ui
    local values = core.profiles:localProfile(core.character).professions.values
    values[#values + 1] = { slot = 5, id = 182, name = "", rank = 170, maximum = 300 }
    assert(ui:openGathering({ skill = 182 }))
    pad.wait(0.4)
    local farm = run.PadMap.gathering
    local areas = #farm.route.areas
    assert(areas > 1 and #farm.zones > 1, "several areas and zones")
    equal(farm.target, 1)
    pad.trigger("PADRTRIGGER")
    equal(farm.target, 2)
    pad.wait(0.4)
    pad.press("PADRSHOULDER")
    equal(farm.map, farm.zones[2].map)
    equal(farm.target, 1)
    pad.wait(0.4)
    pad.press("PADLSHOULDER")
    pad.wait(0.4)
    pad.trigger("PADRTRIGGER")
    local map = farm.map
    pad.wait(0.4)
    pad.press("PAD3")
    assert(not farm.room.frame:IsShown() and not ui.frame:IsShown())
    assert(ui.gatheringMap.frame:IsShown() and ui.gatheringMap.small)
    equal(ui.gatheringMap.map, map)
    equal(ui.gatheringMap.target, 2)
    equal(pad.wheel.mode, nil)
    ui:show()
    assert(not farm.room.frame:IsShown(), "the map does not come back with the window")
    -- Nor does it hide a page chosen in the wheel.
    pad.wheel.take()
    assert(ui:openGathering({ skill = 182 }) and farm.room.frame:IsVisible())
    ui:navigate("members")
    pad.wait(0.4)
    assert(not farm.room.frame:IsShown() and pad.page.root == ui.frame, "the page is in sight")
end)

test("a race with the joystick: joined with X, its standings, and B goes back a step at a time", function()
    local pad = start("competitions")
    local view, core, L = pad.ui.competitionsPad, pad.game.core, pad.run.L
    local service = core.competitions
    local at = core.platform:serverTime()
    service.canCreate = function()
        return true
    end
    view:openForm()
    pad.wait(0.4)
    local form = view.raceForms.form
    equal(pad.seen().entry, "kind")
    assert(not form.gold:IsEnabled(), "without a title there is no race")
    local kind = view.kind
    pad.press("PADDRIGHT")
    assert(view.kind ~= kind and pad.seen().entry == "kind", "right is another kind, the choice stays")
    while view.kind ~= 5 do
        pad.press("PADDRIGHT")
    end
    onto(pad, form, "title")
    pad.press("PAD1")
    assert(pad.run.Letters.field == view.formFields.title, "A opens the letters")
    pad.run.Letters.write(view.formFields.title, "Corsa a piedi")
    pad.press("PAD2")
    equal(view.screen, "form")
    -- What gives points: X puts it in, B comes back to the form.
    onto(pad, form, "loot")
    pad.press("PAD1")
    equal(view.screen, "lootRules")
    pad.press("PAD3")
    equal(#view.rules.drafts[5], 1)
    pad.press("PAD2")
    equal(view.screen, "form")
    equal(pad.seen().entry, "loot")
    local rule = onto(pad, form, "rule:" .. view.rules.drafts[5][1].id)
    pad.press("PADDRIGHT")
    equal(view.rules.drafts[5][1].points, 2)
    equal(pad.seen(), rule)
    onto(pad, form, "prize:1")
    pad.press("PADDRIGHT")
    equal(view.formFields.title:GetText(), "Corsa a piedi")
    equal((view.prizeInputs:values())[1], 25)
    local sent
    service.create = function(_, row)
        sent = row
        return "competitionInvalid"
    end
    pad.press("PAD3")
    equal(sent.title, "Corsa a piedi")
    equal(sent.prizes[1], 25)
    equal(view.screen, "form")
    assert(form.about:GetText():find(L.competitionInvalid, 1, true), "what is wrong is beside the button")
    pad.press("PAD2")
    equal(view.screen, "board")
    -- A race in progress.
    local owner
    for guid in pairs(core.roster.members) do
        owner = guid ~= core.character and guid or owner
    end
    local event = {
        id = ("e"):rep(16),
        owner = owner,
        title = "Caccia",
        description = "",
        prize = "",
        start = at - 600,
        duration = 60,
        kind = 5,
        zone = 0,
        teams = 0,
        minimum = 0,
        maximum = 0,
        hidden = false,
        prizes = { 100, 50, 25 },
        rules = { { id = 1, points = 2 } },
    }
    local record =
        { event = event, players = {}, ledger = {}, index = {}, pending = {}, duels = {}, head = 0 }
    record.players[owner] = { at = at - 700, team = 0, revision = 1 }
    local key = pad.run.CompetitionModel.key(event)
    core.guild.competitions[key] = record
    local joined
    service.join = function(_, current, team)
        joined = { current, team }
        record.players[core.character] = { at = at, team = team, revision = 1 }
        return "competitionJoined"
    end
    view:refresh()
    view.list.entries[1].open()
    pad.wait(0.4)
    equal(view.screen, "detail")
    pad.press("PAD3")
    equal(joined[1], record)
    equal(view.screen, "detail")
    assert(not view.raceCard.gold:IsShown(), "who is in has nothing golden to do")
    pad.press("PADRSHOULDER")
    equal(view.screen, "results")
    pad.trigger("PADRTRIGGER")
    equal(view.audit, true)
    pad.press("PADLSHOULDER")
    equal(view.screen, "detail")
    local offered = {}
    for _, entry in ipairs(view:more()) do
        offered[entry[1]] = entry[2]
    end
    assert(offered[L.competitionLeave], "leaving is in «Altro»")
    offered[L.competitionLeave]:Click()
    pad.wait(0.4)
    assert(view.confirm:IsShown(), "after the start it is asked first")
    pad.press("PAD2")
    assert(not view.confirm:IsShown())
    equal(view.screen, "detail")
    pad.press("PAD2")
    equal(view.screen, "board")
    pad.trigger("PADRTRIGGER")
    equal(view.listed, "past")
end)

test("who manages a race with the joystick: made, its loot, and closed once it was asked", function()
    local pad = start("competitions")
    local view, core, L = pad.ui.competitionsPad, pad.game.core, pad.run.L
    local service = core.competitions
    service.canCreate = function()
        return true
    end
    local function offered(caption)
        for _, entry in ipairs(view:more()) do
            if entry[1] == caption then
                return entry[2]
            end
        end
    end
    view:openForm()
    pad.wait(0.4)
    local form = view.raceForms.form
    view.kind = 2
    view.formFields.title:SetText("Stoffe")
    view:refresh()
    -- The letters lie over the search of a zone, which is open under them.
    onto(pad, form, "place")
    pad.press("PAD1")
    local letters, picker = pad.run.Letters, view.picker
    assert(letters.field and picker.pane:IsShown(), "A opens the search with its letters")
    assert(letters.card:GetFrameLevel() > picker.card.body:GetFrameLevel() + 2, "the letters are on top")
    pad.press("PAD2", "PAD2")
    local day = onto(pad, form, "day")
    local before = day.value:GetText()
    pad.press("PADDRIGHT")
    assert(day.value:GetText() ~= before, "the row says the new day at once")
    -- X only puts a piece in the race, each in turn; «Altro» takes the chosen one off.
    onto(pad, form, "loot")
    pad.press("PAD1")
    assert(not offered(L.lootRemove))
    pad.press("PAD3", "PAD3", "PADDDOWN", "PAD3")
    equal(#view.rules.drafts[2], 2)
    offered(L.lootRemove):Click()
    equal(#view.rules.drafts[2], 1)
    pad.press("PAD2")
    equal(pad.seen().entry, "loot")
    pad.press("PAD3")
    equal(view.screen, "detail", view.message)
    local key = view.key
    pad.press("PAD2")
    equal(pad.seen().entry, key)
    -- Over since a while: X leads to the closing and, pressed again, only asks.
    local record = service:get(key)
    record.event.start = core.platform:serverTime() - 2 * record.event.duration * 60
    record.players[core.character] = { at = record.event.start - 60, team = 0, revision = 1 }
    view:refresh()
    pad.wait(0.4)
    pad.press("PAD1")
    equal(view.key, key)
    pad.press("PAD3")
    equal(view.screen, "final")
    pad.press("PAD3")
    assert(view.confirm:IsShown() and not record.seal, "nothing is closed by pressing X twice")
    pad.press("PAD2")
    pad.wait(0.4)
    equal(view.screen, "final")
    pad.press("PAD3")
    pad.wait(0.4)
    local ear = pad.wheel.ear
    ear:GetScript("OnGamePadButtonDown")(ear, "PAD1")
    pad.wait(1.5)
    ear:GetScript("OnGamePadButtonUp")(ear, "PAD1")
    assert(record.seal, "A, held, closes it")
    equal(view.screen, "detail")
    -- The button of the standings is where B comes back.
    pad.press("PAD1")
    equal(view.screen, "results")
    pad.press("PAD2")
    equal(view.screen, "detail")
    equal(pad.seen().entry, L.padRaces.standings)
end)

test("X acts on each entry of a list, also after one that has nothing for it", function()
    local pad = start("calendar")
    local list, asked = pad.ui.calendarPad.list, nil
    assert(not list.shown.primary, "a race has no answer in the calendar")
    for _ = 1, #list.entries do
        if not list.shown.primary then
            pad.press("PADDDOWN")
            pad.wait(0.4)
        end
    end
    list.shown.primary[2] = function()
        asked = list.shown.key
    end
    pad.press("PAD3")
    equal(asked, list.shown.key)
end)

test("a tournament with the joystick: made, a stage by hand with its points, and closed", function()
    local pad = start("tournaments")
    local view, core, L = pad.ui.tournamentsPad, pad.game.core, pad.run.L
    local service = core.competitions.tournaments
    core.competitions.canCreate = function()
        return true
    end
    service.canEdit = function()
        return true
    end
    view:redraw()
    view:addEditor("create")
    pad.wait(0.4)
    local form = view.formPad
    equal(pad.seen().entry, "title")
    view.titleInput:SetText("Coppa")
    view:redraw()
    local last = onto(pad, form, "last")
    local before = last.value:GetText()
    for _ = 1, 3 do
        pad.press("PADDRIGHT")
    end
    assert(last.value:GetText() ~= before, "the row says the new day at once")
    onto(pad, form, "prize:1")
    pad.press("PADDRIGHT")
    pad.press("PAD3")
    equal(view.screen, "board", view.message)
    local record = view:record()
    equal(record.header.title, "Coppa")
    equal(record.header.finish - record.header.first, 4 * 86400)
    equal(view.listed, "stages")
    view:addEditor("newStage")
    view.titleInput:SetText("Pesca")
    view:redraw()
    pad.wait(0.4)
    pad.press("PAD3")
    equal(view.screen, "stage", view.message)
    local function offered(caption)
        for _, entry in ipairs(view:more()) do
            if entry[1] == caption then
                return entry[2]
            end
        end
    end
    offered(L.tournamentEnterPoints):Click()
    pad.wait(0.4)
    equal(pad.seen().entry, "add")
    pad.press("PAD1")
    assert(pad.run.ChoiceList.owner, "A opens the members of the guild")
    pad.wait(0.4)
    pad.press("PAD1")
    local guid = next(view.scoring)
    assert(guid, "who was chosen has a row")
    onto(pad, form, "score:" .. guid)
    pad.press("PADDRIGHT", "PADDRIGHT")
    equal(pad.seen().entry, "score:" .. guid)
    pad.press("PAD3")
    equal(view.screen, "stage", view.message)
    equal(view:record().stages[view.stageID].scores[guid], 3)
    offered(L.tournamentConfirmStage):Click()
    assert(not offered(L.tournamentEnterPoints), "a confirmed stage is closed")
    pad.press("PAD2")
    equal(view.screen, "board")
    equal(pad.seen().entry, "stage:" .. view.stageID)
    offered(L.tournamentClose):Click()
    pad.wait(0.4)
    assert(view.confirm:IsShown())
    pad.press("PAD2")
    assert(not view.confirm:IsShown() and view.screen == "board", "B keeps the tournament open")
    local key = view.key
    pad.press("PAD2")
    equal(view.screen, "list")
    equal(pad.seen().entry, key)
end)

test("Missioni with the joystick: a round, the zones and the quests", function()
    local pad = start()
    local ui, api = pad.ui, pad.game.core.platform.api
    api.UnitLevel = function()
        return 50
    end
    local tours, advice = ui.core.tours, ui.core.activities
    local function mission(id, name, kind)
        return { id = id, name = name, offered = kind == "offer", ready = kind == "ready", xp = 900 }
    end
    local function zone(id, name)
        return { id = id, name = name, missions = { mission(2875, "WANTED", "offer") }, refused = {} }
    end
    local function stop(number, title)
        local lines = { { kind = "take", name = title .. " quest", quest = number, mission = {} } }
        return { number = number, title = title, x = 10 * number, y = 20, lines = lines, tags = {} }
    end
    local zones = { zone(1446, "Tanaris"), zone(1444, "Feralas") }
    local followed, later
    tours.zones = function()
        return zones
    end
    tours.row = function(_, id)
        return id == 1446 and zones[1] or id == 1444 and zones[2] or nil
    end
    tours.under = function()
        return followed and { zone = followed, finished = {} } or nil
    end
    tours.read = function(_, id)
        return {
            zone = id,
            name = id == 1446 and "Tanaris" or "Feralas",
            row = tours:row(id),
            stops = { stop(1, "Ada"), stop(2, "Bruno"), stop(3, "Carla") },
            out = { mission(4, "Left behind") },
            meanwhile = {},
            done = 0,
            xp = 500,
        }
    end
    tours.start = function(_, id)
        followed = id
    end
    tours.stop = function()
        followed = nil
    end
    tours.later = function(_, id)
        later = id
    end
    tours.look, tours.tick = function() end, function() end
    advice.advance, advice.keepTours = function() end, function() end
    advice.snapshot = function()
        return advice.result, false
    end
    advice.result = {
        tours = { group = { mission(7068, "Shadowshard Fragments") } },
        quests = {
            { id = 2875, name = "WANTED", kind = "quest", source = "npc", map = 1446, xp = 900 },
            { id = 7068, name = "Shadowshard Fragments", kind = "quest", xp = 500 },
        },
    }
    ui:show()
    ui:openTab("rewardExperience")
    pad.wheel.take()
    pad.wait(0.4)
    local view = ui.rewardExperiencePad
    local tour = view.tour
    equal(tour.name:GetText(), "Ada")
    equal(pad.page.current(), tour.gold)
    pad.trigger("PADRTRIGGER")
    equal(tour.name:GetText(), "Bruno")
    pad.trigger("PADLTRIGGER")
    pad.trigger("PADLTRIGGER")
    equal(tour.name:GetText(), "Carla")
    -- What left the round comes back from «Altro».
    equal(#view:more(), 1)
    pad.press("PADDRIGHT")
    equal(pad.page.current(), tour.change)
    pad.press("PAD1")
    pad.wait(0.4)
    equal(tour.picking, true)
    equal(pad.page.current(), tour.zones.table.rows[1])
    pad.press("PADDDOWN")
    pad.wait(0.4)
    view:more()[1][2]:Click()
    equal(later, 1444)
    equal(tour.zones.shown.key, 1446, "the choice goes after the zone put off")
    pad.press("PAD2")
    pad.wait(0.4)
    equal(tour.picking, false, "B goes back to the round")
    equal(pad.page.current(), tour.gold)
    assert(ui:onScreen(), "B closed the window")
    pad.press("PADRSHOULDER")
    pad.wait(0.4)
    equal(view.chapter, "group")
    equal(view.list.shown.name, "Shadowshard Fragments")
    pad.press("PADRSHOULDER")
    pad.wait(0.4)
    equal(view.chapter, "all")
    equal(#view.list.entries, 2)
    pad.trigger("PADRTRIGGER")
    equal(#view.list.entries, 1)
    -- «Fai spazio»: A asks before abandoning.
    local left, dropped = { mission(2875, "WANTED"), mission(1707, "Water Pouch Bounty") }, {}
    for _, row in ipairs(left) do
        row.part, row.share = 0, 1
    end
    tours.space = function()
        return { unpack(left) }, 0
    end
    tours.lost = function()
        return {}
    end
    tours.drop = function(_, gone)
        dropped[#dropped + 1] = gone.id
        table.remove(left, 1)
        return true, "gone"
    end
    pad.press("PADRSHOULDER")
    pad.wait(0.4)
    equal(view.chapter, "space")
    equal(view.list.shown.key, 2875)
    pad.press("PAD1")
    pad.wait(0.4)
    local confirm = view.space.confirm
    assert(confirm:IsShown())
    -- The red button is held down: a short press does nothing, and B keeps the quest.
    pad.press("PAD1")
    pad.wait(0.4)
    assert(confirm:IsShown() and #dropped == 0)
    pad.press("PAD2")
    pad.wait(0.4)
    assert(not confirm:IsShown() and #dropped == 0, "B keeps the quest")
    assert(ui:onScreen(), "B closed the window")
    view.space.pause = 0
    pad.press("PAD1")
    pad.wait(0.4)
    confirm.buttons[2]:Click("LeftButton")
    view.space.pause = nil
    pad.wait(0.4)
    equal(table.concat(dropped, " "), "2875")
    equal(#view.list.entries, 1)
    equal(view.list.shown.key, 1707)
    -- A link to a quest opens it among all of them.
    ui:navigate("rewardExperience", nil, { kind = "quest", id = 7068 })
    pad.wait(0.4)
    equal(view.list.shown.key, 7068)
    equal(pad.page.current().entry, 7068)
    -- One that no list has comes first, and goes away with another list.
    ui:navigate("rewardExperience", nil, { kind = "quest", id = 99, name = "Far away", source = "npc" })
    pad.wait(0.4)
    equal(view.list.shown.key, 99)
    equal(#view.list.entries, 3)
    pad.trigger("PADRTRIGGER")
    pad.wait(0.4)
    pad.trigger("PADLTRIGGER")
    pad.wait(0.4)
    equal(#view.list.entries, 2)
    -- What is said in chat is also at the foot, for a while.
    pad.run.Widgets.printLine("Ti porto a Tanaris.")
    pad.wait(0.4)
    assert(pad.page.strip.news:IsShown() and pad.page.strip.news:GetText():find("Ti porto", 1, true))
    pad.game.world.now = pad.game.world.now + 6
    pad.wait(0.4)
    assert(
        not (pad.page.strip.news:GetText() or ""):find("Ti porto", 1, true)
            or not pad.page.strip.news:IsShown()
    )
    pad.press("PADRSHOULDER")
    pad.press("PADRSHOULDER")
    pad.wait(0.4)
    equal(view.chapter, "tour")
    pad.press("PAD3")
    equal(followed, 1446)
    assert(not ui:onScreen(), "who starts a round plays")
    -- X never undoes: the second time it goes back to the game, and «Altro» stops.
    ui:show()
    pad.wheel.take()
    pad.wait(0.4)
    view:refresh(true)
    pad.press("PAD3")
    equal(followed, 1446)
    view:refresh(true)
    local more = view:more()
    equal(more[#more - 1][1], pad.run.L.tours.stop)
    more[#more - 1][2]:Click()
    equal(followed, nil)
end)

test("Reclutamento with the joystick: the look, the contacts and the texts", function()
    local pad = start()
    local ui, core = pad.ui, pad.game.core
    local service, api = core.recruiting, core.platform.api
    api.CanGuildInvite = function()
        return true
    end
    core.policy.displayDirects = function()
        return true
    end
    core.settings.recruitStyle = nil
    ui:show()
    ui:openTab("recruiting")
    pad.game.client.settle()
    pad.wait(0.4)
    local view = ui:viewOf("recruiting")
    assert(view.signed and view.listed == "campaign")
    -- X begins: first the look of the button is chosen, and B gives up.
    pad.press("PAD3")
    pad.wait(0.4)
    assert(view.choosing and not service:active())
    equal(view.list.shown.key, "box")
    pad.press("PAD2")
    pad.wait(0.4)
    assert(not view.choosing and ui:onScreen())
    pad.press("PAD3")
    pad.wait(0.4)
    pad.press("PAD3")
    pad.wait(0.4)
    assert(service.joined and not view.choosing, "X does not begin the campaign")
    -- X never leaves it: that is in «Altro».
    pad.press("PAD3")
    pad.wait(0.4)
    assert(service.joined)
    local leaves
    for _, option in ipairs(view:more()) do
        leaves = leaves or option[1] == addon.L.recruit.leaveCampaign
    end
    assert(leaves)
    -- Who answered: X writes to them, A opens the line that invites.
    local at = core.platform:serverTime()
    service:contacts(true)[addon.OutsideModel.nameKey("Zanjara")] = {
        name = "Zanjara",
        classID = 8,
        text = "ciao",
        state = "new",
        from = core.character,
        version = 1,
        map = 1454,
        at = at,
        wrote = at,
        changed = at,
    }
    for _ = 1, 6 do
        if view.listed ~= "contacts" then
            pad.trigger("PADRTRIGGER")
            pad.wait(0.3)
        end
    end
    equal(view.listed, "contacts")
    pad.wait(0.4)
    local done = {}
    view.contactStep = function(_, step)
        done[#done + 1] = step
    end
    pad.press("PAD3", "PAD1")
    equal(done[1], "write")
    equal(done[2], "invite")
    view.contactStep = nil
    -- The texts: nothing to save until one changes.
    for _ = 1, 6 do
        if view.listed ~= "texts" then
            pad.trigger("PADRTRIGGER")
            pad.wait(0.3)
        end
    end
    pad.wait(0.4)
    pad.press("PAD3")
    pad.wait(0.4)
    assert(view.composing)
    local saved
    service.save = function(_, draft)
        saved = draft
        return "recruitSaved"
    end
    pad.press("PAD3")
    assert(not saved, "nothing changed and it is saved")
    pad.press("PADDUP", "PADDUP", "PADDUP", "PADDUP")
    onto(pad, view.form, "city")
    local city = addon.RecruitWire.waits(view:value("w")).city
    pad.press("PADDRIGHT")
    equal(addon.RecruitWire.waits(view:value("w")).city, city + 1)
    pad.wait(0.4)
    pad.press("PAD3")
    assert(saved and saved.w and not view.composing)
end)

test("the recruiting card waits behind a page on the whole screen, with its words at the foot", function()
    local pad = start("home")
    local ui = pad.ui
    local hud = ui.recruitHud
    hud.card:show({ title = "Titolo", lines = { { "Riga" } }, rows = {} }, 0, {})
    pad.wait(0.4)
    local frame = hud.card.frame
    equal(frame:GetAlpha(), 0)
    assert(hud.card:says():find("Titolo", 1, true) and hud.card:says():find("Riga", 1, true))
    frame.held = true
    frame:GetScript("OnUpdate")(frame, 0.1)
    equal(frame:GetAlpha(), 1)
    frame.held = nil
    ui.frame:Hide()
    frame:GetScript("OnUpdate")(frame, 0.1)
    equal(frame:GetAlpha(), 1)
    equal(frame:GetScale(), 1)
end)

test("Discord with the joystick: who is there, and the code of a channel in its sheet", function()
    local pad = start()
    local ui, core = pad.ui, pad.game.core
    local me = core.roster.members[core.character]
    core.discord.presence = function()
        return {
            at = 1,
            online = 2,
            voice = { { name = "Taverna", members = { "Uno" } } },
            others = { "Due" },
        }
    end
    core.discord.member = function(_, name)
        return name == "Uno" and me or nil
    end
    core.discord.link = function(_, channel)
        return channel == "D" and "https://discord.gg/esempio" or nil
    end
    ui:show()
    ui:openTab("discord")
    pad.game.client.settle()
    pad.wait(0.4)
    local view = ui:viewOf("discord")
    equal(view.listed, "people")
    equal(#view.list.entries, 2)
    equal(view.list.shown.name, "Uno")
    assert(not view.plate)
    pad.trigger("PADRTRIGGER")
    pad.wait(0.4)
    equal(view.list.shown.channel, "D")
    assert(view.plate:IsShown(), "no code to frame")
    for _ = 1, 3 do
        pad.press("PADDDOWN")
        pad.wait(0.4)
    end
    equal(view.list.shown.key, "own")
    assert(not view.plate:IsShown(), "the code stays over the name")
    pad.trigger("PADLTRIGGER")
    pad.wait(0.4)
    pad.press("PAD1")
    assert(ui:viewOf("members").memberGuid == me.guid, "A does not open the profile")
end)

test("Accessi with the joystick: LT and RT turn the keys, each opens on its next step", function()
    local pad = start("rewardAccess")
    local ui = pad.ui
    local view = ui:viewOf("rewardAccess")
    local opened
    view.mapped = function(_, place)
        return place ~= nil
    end
    view.openPlace = function(_, place)
        opened = place
    end
    view:choose("dalaran")
    pad.wait(0.4)
    pad.trigger("PADLTRIGGER")
    pad.wait(0.4)
    equal(view.target, "scholomance")
    local shown = view.list.shown
    assert(shown.key:find("^step:"), "it opens on " .. shown.key)
    assert(pad.seen() and shown.primary)
    pad.press("PAD3")
    assert(opened, "X shows nothing on the map")
    for _ = 1, 8 do
        if view.list.shown.key ~= "gate" then
            pad.press("PADDUP")
            pad.wait(0.4)
        end
    end
    equal(view.list.shown.key, "gate")
    assert(view:more()[1][1] == addon.L.guideFollow)
    -- A quest that changes is read again.
    view.fresh = nil
    ui:refresh()
    equal(view.target, "scholomance")
end)

test("Ricette with the joystick: the missing ones, a search, a request and its end in «Altro»", function()
    local pad = start()
    local ui, core = pad.ui, pad.game.core
    local service, words = core.recipes, addon.L.padRecipes
    local skill = { id = 165, name = "Leatherworking", rank = 100, maximum = 150 }
    local function recipe(item, name, rank)
        return {
            item = item,
            spell = 900000 + item,
            name = name,
            profession = 165,
            professionName = "Leatherworking",
            rank = rank,
            transferable = true,
        }
    end
    local wish = { kind = "W", item = 3, spell = 900003, state = "open", expires = 0 }
    local rows = {
        { recipe = recipe(1, "Pattern: Alpha", 40) },
        { recipe = recipe(2, "Pattern: Beta", 120) },
        { recipe = recipe(3, "Pattern: Gamma", 130), wish = wish },
    }
    service.checklist.professions = function()
        return { skill }
    end
    service.checklist.rows = function()
        return rows, "recipeMissingEmpty"
    end
    service.metadataFor = function(_, item)
        return rows[item] and rows[item].recipe
    end
    local published, cancelled
    service.publish = function(_, kind, item, days)
        published = { kind, item, days }
        return "recipeSaved"
    end
    service.cancel = function(_, row)
        cancelled = row
        return "recipeSaved"
    end
    ui:show()
    ui:openTab("recipeExchange")
    pad.game.client.settle()
    pad.wait(0.4)
    local view = ui:viewOf("recipeExchange")
    equal(view.list.shown.entry, rows[2])
    pad.press("PAD3")
    equal(table.concat(published, ","), "W,2,14")
    pad.press("PADDDOWN")
    pad.wait(0.4)
    equal(view.list.shown.entry, rows[3])
    published = nil
    pad.press("PAD3")
    assert(not published and not cancelled, "X takes a request back")
    local first = view:more()[1]
    equal(first[1], addon.L.recipeCancel)
    first[2]:GetScript("OnClick")(first[2])
    equal(cancelled, wish)
    view.search:SetText("alpha")
    view.search.wrote(view.search)
    pad.game.client.settle()
    equal(#view.list.entries, 1)
    equal(view:more()[#view:more()][1], words.clear)
    view.search:SetText("")
    view.search.wrote(view.search)
    equal(#view.list.entries, 3)
    -- The other lists, and back round to the profession.
    for _, key in ipairs({ "bags", "W", "O", 165 }) do
        pad.trigger("PADRTRIGGER")
        pad.wait(0.3)
        equal(view.list.listed, key)
    end
    -- A notice leads to who asks for one.
    view:open(3, "someone", wish)
    equal(view.list.listed, "W")
end)

test("Registro with the joystick: a character, a movement and back onto the rows left", function()
    local pad = start()
    local ui, core = pad.ui, pad.game.core
    local log, me = core.awardLog, core.character
    local other = "Player-1-0000FFFF"
    local function race(title, at)
        local step = { what = "award", at = at, rows = { [me] = { 5, 10, 1 }, [other] = { 2, 0, 2 } } }
        return { key = title, kind = "competition", title = title, at = at, owner = me, steps = { step } }
    end
    local data = { races = { one = race("Prima", 1000), two = race("Seconda", 2000) }, names = {} }
    log.canView = function()
        return true
    end
    log.update = function() end
    log.data = function()
        return data
    end
    log.evidence = function()
        return nil
    end
    ui:show()
    ui:navigate("awardLog")
    pad.game.client.settle()
    local view = ui:readyView("awardLog")
    view:refresh()
    equal(#view.list.entries, 2)
    view:go(other)
    equal(view.list.listed, other)
    equal(#view.list.entries, 2)
    equal(view.list.entries[1].key, "two#1")
    view:go(other, "one#1")
    equal(view.list.listed, "facts")
    local path = view:shellPath()
    equal(#path, 3)
    path[2].open()
    equal(view.list.listed, other)
    equal(view.list.shown.key, "one#1", "B does not come back to the movement")
    view:shellPath()[1].open()
    equal(view.list.shown.key, other, "B does not come back to the character")
    assert(view:shellPath() == nil)
    view.search:SetText("nobody")
    view.search.wrote(view.search)
    equal(#view.list.entries, 0)
    equal(#view:more(), 2)
end)

test("Raid di gilda with the joystick: a roster made, the evenings and who is in it", function()
    local pad = start()
    local ui, core = pad.ui, pad.game.core
    local service, me = core.raidRoster, core.character
    ui:show()
    ui:navigate("goals")
    pad.game.client.settle()
    local view = ui:readyView("goals")
    equal(view.list.listed, "raids")
    -- The first one to make comes before the raids.
    equal(view.list.entries[1].key, "new")
    local function list(key)
        view.listed = key
        view:refresh()
        equal(view.list.listed, key)
    end
    local function press(button)
        button:GetScript("OnClick")(button)
    end
    view.list.entries[1].open()
    equal(view.board:IsShown(), false)
    equal(#view:shellPath(), 2)
    equal(#view:more(), 0)
    view.form.name:SetText("Giovani draghi")
    view.form.name.wrote(view.form.name)
    press(view.form.pad.gold)
    equal(view.board:IsShown(), true)
    local id = service:list()[1].roster.id
    equal(view.list.shown.key, id)
    local function standing()
        return (service:standing(service:get(id), me))
    end
    equal(standing(), "out")
    view.list.shown.primary[2]()
    equal(standing(), "asked")
    equal(view.list.shown.key, id, "the choice does not stay on its roster")
    -- X says an evening and never takes it back, and the choice stays.
    list("mine")
    equal(#view.list.entries, 7)
    local day = view.list.shown.key
    view.list.shown.primary[2]()
    assert(addon.RosterWeek.free(service:week(me), view.shown.today))
    equal(view.list.shown.key, day)
    assert(not view.list.shown.primary, "X pressed twice undoes the evening")
    press(view.without)
    equal(addon.RosterWeek.free(service:week(me), view.shown.today), false)
    view.list.shown.primary[2]()
    view.list.shown.open()
    equal(view.hours.scope, view.shown.today)
    press(view.hours.pad.gold)
    equal(view.board:IsShown(), true)
    list("proposals")
    equal(view.list.shown.key, me)
    view.list.shown.primary[2]()
    equal(standing(), "in")
    -- Nobody asks any more: the page goes back to its first list.
    equal(view.list.listed, "raids")
    list("evenings")
    list("roster")
    equal(#view.list.entries, 1)
    equal(view.list.shown.key, me)
    press(view.leave)
    equal(standing(), "out")
    equal(#view.list.entries, 0)
    -- A raid asked for from elsewhere is the one chosen.
    view:choose("hyjalSummit")
    equal(view.list.listed, "raids")
    equal(view.list.shown.key, "hyjalSummit")
    view:choose(id)
    equal(view.list.shown.key, id)
    -- With two rosters of its raid a date belongs to neither until somebody says it: it has
    -- a row of its own, and X opens the event.
    pad.game.tick(1)
    local other = service:create({
        content = service:get(id).content,
        name = "Altri draghi",
        seats = { T = 2, H = 2, D = 6 },
        leads = {},
    })
    local at = core.platform:serverTime()
    local event = {
        id = ("d"):rep(16),
        owner = me,
        actor = me,
        kind = "raid",
        title = "The Barrow Deeps",
        location = "The Barrow Deeps",
        description = "",
        created = at - 90000,
        changed = at - 90000,
        revision = 1,
        start = at + 4 * 86400,
        cutoff = at + 4 * 86400,
        duration = 180,
        capacity = 10,
        minimum = 0,
        maximum = 0,
        tanks = 2,
        healers = 2,
        damage = 6,
        cancelled = false,
    }
    local key = addon.CalendarEvent.key(me, event.id)
    core.calendar:data(true)[key] = { current = event, responses = {}, decisions = {} }
    view:choose("barrowDeeps")
    equal(view.list.shown.key, "barrowDeeps")
    equal(view.list.shown.text ~= addon.L.goalsNoDate, true)
    -- The lists of a roster that somebody closes meanwhile are those of the first one.
    view.wanted = other
    list("roster")
    equal(view.shown.roster.id, other)
    service:change(other, { state = "x" })
    list("roster")
    equal(view.shown.roster.id, id)
    equal(view.shown.date.key, key, "the only roster of its raid has the date")
    service:change(id, { state = "x" })
    view:choose(nil)
    equal(view.list.entries[1].key, "new")
    view:choose("barrowDeeps")
    view.list.shown.primary[2]()
    equal(ui.page, "calendar")
end)

test("the campaigns that are over with the joystick: A opens one, B comes back to it", function()
    local pad = start()
    local core = pad.game.core
    local service, at = core.recruiting, core.platform:serverTime()
    local function campaign(begun)
        return {
            start = begun,
            stop = begun + 3600,
            starter = core.character,
            people = { [core.character] = { recruiter = true, sent = 3, joined = begun } },
        }
    end
    local rows = { campaign(at - 9000), campaign(at - 90000) }
    service.pastList = function()
        return rows
    end
    service.totals = function()
        return {
            sent = 3,
            replies = 1,
            invited = 1,
            entered = 1,
            recruiters = 1,
            helpers = 0,
            zones = {},
            versions = {},
        }
    end
    service.outcomes = function()
        return { entered = 1, again = 0, running = 0, waiting = 0, silent = 0, refused = 0 }
    end
    core.policy.displayModerates = function()
        return true
    end
    core.policy.displayDirects = core.policy.displayModerates
    pad.ui:show()
    pad.ui:navigate("guildBoard")
    pad.game.client.settle()
    local view = pad.ui:readyView("guildBoard")
    view:show("recruiting")
    local past = view.recruit
    equal(#past.list.entries, 2)
    past:show(rows[2])
    equal(#view:shellPath(), 3)
    equal(past.list.listed, "numbers")
    past.listed = "people"
    past:refresh()
    equal(#past.list.entries, 1)
    view:shellPath()[2].open()
    equal(past.list.shown.key, "past:" .. rows[2].start)
    equal(#view:shellPath(), 2)
    -- A day is what the other lists keep to, until it is taken away.
    service.yieldTotals = function(_, _, chosen)
        local day = { { key = 2, sent = 30, replies = 9, entered = 1, rate = 30 } }
        return { total = {}, zone = {}, band = {}, day = day, chosen = chosen }
    end
    past.listed = "day"
    past:refresh()
    past.list.shown.open()
    equal(past.chosen.day, 2)
    equal(#view:more(), 4)
    past.all:GetScript("OnClick")(past.all)
    equal(past.chosen.day, nil)
end)

test("Amministrazione with the joystick: no choice changes by left and right alone", function()
    local pad = start()
    local ui, core = pad.ui, pad.game.core
    local asked = {}
    core.policy.manage = function()
        return {}
    end
    core.policy.changeCapability = function(_, key, role)
        asked[#asked + 1] = key .. role
    end
    ui:show()
    ui:navigate("administration")
    pad.game.client.settle()
    local view = ui:readyView("administration")
    view:refresh()
    assert(ui.admin.covered and not ui.admin.pane:IsShown())
    local checked = 0
    for index = 1, view.pad.count or #view.pad.rows do
        local data = view.pad.rows[index].data
        if data and (data.choices or data.set) then
            equal(data.turn, false)
            checked = checked + 1
        end
    end
    assert(checked >= 6, "the permissions are not there")
    equal(#asked, 0)
end)

test("A twice leaves the guild as it was: a list begins on the choice, the rest is asked", function()
    local pad = start("administration")
    local core, view = pad.game.core, pad.ui:readyView("administration")
    local release, floors = core.release, 0
    for _, key in ipairs({ "rank:4", "createEvent" }) do
        onto(pad, view.pad, key)
        local before = pad.seen().value:GetText()
        pad.press("PAD1")
        pad.wait(0.4)
        equal(pad.seen().label:GetText(), before)
        pad.press("PAD1")
        pad.wait(0.4)
        equal(rowOf(view.pad, key).value:GetText(), before)
    end
    local set = release.setFloor
    release.setFloor = function(...)
        floors = floors + 1
        return set(...)
    end
    onto(pad, view.pad, "floor")
    local loot = core.discord:allLoot()
    pad.press("PAD1")
    pad.wait(0.4)
    assert(view.confirm:IsShown(), "it was not asked")
    -- The red button is held down: a short press does nothing.
    pad.press("PAD1")
    pad.wait(0.4)
    pad.press("PAD2")
    pad.wait(0.4)
    assert(not view.confirm:IsShown() and floors == 0)
    equal(core.discord:allLoot(), loot)
    equal(pad.seen().entry, "floor")
    pad.press("PAD1")
    pad.wait(0.4)
    view.confirm.buttons[2]:Click("LeftButton")
    equal(floors, 1)
    equal(release.required.text, release.current.text)
end)

test("the copies of who is offline with the joystick: X asks the guild, LT and RT turn the kinds", function()
    local pad = start()
    local ui, core = pad.ui, pad.game.core
    local asked = {}
    core.publicRelay.query = function(_, kind)
        asked[#asked + 1] = kind
        return "relayWaiting"
    end
    ui:show()
    ui:navigate("publicCopies")
    pad.game.client.settle()
    local view = ui:readyView("publicCopies")
    view:refresh()
    view.list.shown.primary[2]()
    equal(asked[1], view.kind)
    view.list.onList("O")
    equal(view.list.listed, "O")
    view.list.shown.primary[2]()
    equal(asked[2], "O")
end)
