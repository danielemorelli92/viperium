-- What a player meets in several pages of the whole window: the order of the
-- loot, the signs of the quests, the only gold button, the button after the
-- last field, the names of the filters, the key of the window and the way back.
local addon, World, equal, test = ...
local Model = addon.DungeonLootModel

-- The window opens once, for the first test that needs it.
local stage

-- A test with the window open on a page, at its normal size.
local function page(name, key, run)
    test(name, function()
        stage = stage or assert(loadfile("tests/preview_world.lua"))()(addon, World)
        local ui, client = stage.ui, stage.client
        stage.resize(1120, 720)
        ui:navigate("overview")
        ui:navigate(key)
        client.settle()
        local ok, problem = xpcall(function()
            run(ui, stage.runtime, stage.core)
        end, debug.traceback)
        local reported = client.errors[1]
        client.errors, client.hovered = {}, nil
        ui:navigate("overview")
        client.settle()
        if not ok then
            error(problem, 0)
        end
        equal(reported, nil)
    end)
end

local function clean(text)
    return (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

test("the loot that improves the player stands first, the largest gain on top", function()
    local facts = { class = 4, subclass = 1, invType = "INVTYPE_CHEST" }
    local gains = { [3] = 4, [4] = 12 }
    local options = {
        everyone = true,
        level = 60,
        facts = function()
            return facts
        end,
        contexts = function()
            return {}
        end,
    }
    local function order()
        local ids = {}
        for _, section in ipairs(Model.sections({ items = { 1, 2, 3, 4 } }, options)) do
            for _, row in ipairs(section.rows) do
                ids[#ids + 1] = row.id
            end
        end
        return table.concat(ids, " ")
    end
    local plain = order()
    options.gain = function(id)
        return gains[id]
    end
    equal(order(), "4 3 1 2")
    gains = {}
    equal(order(), plain)
end)

page("the loot never changes place under the pointer", "dungeonLoot", function(ui)
    local view = ui.dungeonLoot
    view:open("maraudon")
    local function first()
        return view.sections[1].rows[1].id
    end
    local function last()
        local rows = view.sections[1].rows
        return rows[#rows].id
    end
    local source
    for _, group in ipairs(addon.DungeonCatalogue.lootGroups("maraudon").groups) do
        view:chooseSource(group)
        if view.sections[1] and #view.sections[1].rows > 1 then
            source = group
            break
        end
    end
    assert(source, "a source with two pieces")
    for _ = 1, 200 do
        if view.upgrades:done(view:compared(view.source)) then
            break
        end
        view:refresh()
    end
    view:refresh()
    local target = last()
    assert(target ~= first())
    local kept = view.upgrades.values[target]
    view.upgrades.values[target] = { percent = 99 }
    stage.client.hovered = view.loot
    view:refresh()
    equal(last(), target)
    stage.client.hovered = nil
    view:refresh()
    equal(first(), target)
    view.upgrades.values[target] = kept
end)

page("a quest shows the sign that the game gives to its state", "rewardExperience", function(ui)
    local view = ui.rewardExperience
    view:choose("all")
    local entries = {}
    for index, evidence in ipairs({ "offer", "active", "turnIn", "other" }) do
        entries[index] = { title = evidence, place = "", state = "", evidence = evidence }
    end
    view:fill(entries)
    local function sign(index)
        local icon = view.rows[index].icon
        return tostring(icon:GetTexture()):match("(%a+)QuestIcon"), icon._desaturated == true
    end
    local shown = {}
    for index = 1, 4 do
        local name, grey = sign(index)
        shown[index] = name .. (grey and " grey" or "")
    end
    equal(table.concat(shown, ", "), "Available, Active grey, Active, Available")
end)

page("only the first piece that can be reserved has the gold button", "calendar", function(ui, _, core)
    local view = ui.calendar
    view:plan("barrowDeeps")
    view.form.fields.minimum:SetText("")
    stage.press(view.form.saveButton)
    local record = core.calendar:get(view.key)
    equal(core.calendar:respond(record, "C", "D"), "calendarResponseSaved")
    view:refresh()
    stage.press(view.raidTabs.buttons.reserves)
    local function gold()
        local rows = {}
        for index, row in ipairs(view.reserves.list.rows) do
            if row:IsShown() and row.action:IsShown() and row.action.kind == "primary" then
                rows[#rows + 1] = index
            end
        end
        return rows
    end
    stage.press(view.reserves.filters.buttons.best)
    local rows = gold()
    equal(#rows, 1)
    local first = view.reserves.list.rows[rows[1]].entry.id
    for index = 1, rows[1] - 1 do
        equal(view.reserves.list.rows[index].action:IsShown(), false)
    end
    -- Once it is reserved the gold goes to the next one, if another can be.
    stage.press(view.reserves.list.rows[rows[1]].action)
    for _, index in ipairs(gold()) do
        assert(view.reserves.list.rows[index].entry.id ~= first)
    end
    stage.press(view.reserves.filters.buttons.all)
    equal(#gold(), 0)
    core.guild.calendar[view.key] = nil
end)

page(
    "the button to publish follows the last field, at the bottom only when they scroll",
    "groups",
    function(ui)
        local view = ui.groups
        for _, category in ipairs({ "questing", "help", "dungeon", "battleground" }) do
            view:begin(category)
            stage.client.settle()
            local fields, button = view.fieldsScroll, view.publishButton
            local gap = fields:GetBottom() - button:GetTop()
            assert(gap >= 0 and gap <= 40, category .. " " .. gap)
            equal(view.scrolling, false)
        end
        view:begin("questing")
        stage.client.settle()
        local body = view.fieldsScroll:GetParent()
        assert(view.publishButton:GetBottom() - body:GetBottom() > 100)
        stage.resize(724, 500)
        for _, category in ipairs({ "questing", "help", "dungeon", "battleground" }) do
            view:begin(category)
            stage.client.settle()
            local bottom = view.publishButton:GetBottom() - body:GetBottom()
            assert(bottom >= -0.5, category)
            assert(not view.scrolling or bottom < 1, category)
            assert(view.fieldsScroll:GetBottom() >= view.publishButton:GetTop(), category)
        end
    end
)

page("what is missing to help somebody is said in words", "groups", function(ui)
    ui.groups:openShellTab("help")
    stage.client.settle()
    local help = ui.groups.help
    local function words(count, others)
        local _, _, needs = help:describe({
            kind = "gear",
            slot = "WristSlot",
            item = 15077,
            materials = { state = "some", id = 8170, count = count, others = others },
        })
        return needs.text
    end
    equal(words(1, 0), "ne manca 1")
    equal(words(6, 0), "ne mancano 6")
    equal(words(6, 1), "ne mancano 6, più un altro materiale")
    equal(words(1, 2), "ne manca 1, più altri 2 materiali")
end)

page("the filters of the events keep their names in the smallest window", "calendar", function(ui)
    local view = ui.calendar
    for _, width in ipairs({ 1120, 724 }) do
        stage.resize(width, width == 724 and 500 or 720)
        for _, chip in ipairs(view.legend) do
            if chip:IsShown() then
                assert(chip.label:IsShown() and clean(chip.label:GetText()) ~= "", chip.key)
                assert(chip:GetRight() <= view.board:GetRight() + 0.5, chip.key .. " " .. width)
                assert(chip:GetBottom() >= view.board:GetTop() + view.boardTop, chip.key)
            end
        end
    end
end)

page("the key that opens the window is assigned in Opzioni", "options", function(ui, runtime, core)
    local env, L, control = stage.env, runtime.L, ui.options.shortcut
    local bound, saved, held = { ["ALT-V"] = "VIPERIUM_TOGGLE", B = "OPENALLBAGS" }, 0, nil
    local kept, fighting = {}, false
    local function give(name, value)
        kept[name] = rawget(env, name)
        env[name] = value
    end
    give("GetBindingKey", function(action)
        for key, name in pairs(bound) do
            if name == action then
                return key
            end
        end
    end)
    give("GetBindingAction", function(key)
        return bound[key] or ""
    end)
    give("SetBinding", function(key, action)
        if key == "BUTTON1" then
            return false
        end
        bound[key] = action
        return true
    end)
    give("SaveBindings", function()
        saved = saved + 1
    end)
    give("GetCurrentBindingSet", function()
        return 1
    end)
    give("IsControlKeyDown", function()
        return held == "CTRL"
    end)
    local combat = core.platform.api.InCombatLockdown
    core.platform.api.InCombatLockdown = function()
        return fighting
    end
    local function label()
        return control.label:GetText()
    end
    local function key(name)
        control.keys._scripts.OnKeyDown(control.keys, name)
        stage.client.settle()
    end
    local ok, problem = pcall(function()
        control:refresh()
        equal(label(), "ALT-V")
        -- Esc gives up, and a modifier alone is not a key yet.
        stage.press(control.button)
        equal(label(), L.optionsShortcutPress)
        key("LCTRL")
        equal(control.listening, true)
        key("ESCAPE")
        equal(control.listening, false)
        equal(control.keys:IsShown(), false)
        equal(label(), "ALT-V")
        -- A free key is saved at once and the old one is free again.
        stage.press(control.button)
        held = "CTRL"
        key("G")
        held = nil
        equal(bound["CTRL-G"], "VIPERIUM_TOGGLE")
        equal(bound["ALT-V"], nil)
        equal(saved, 1)
        equal(label(), "CTRL-G")
        -- A taken key asks first.
        stage.press(control.button)
        key("B")
        equal(bound.B, "OPENALLBAGS")
        assert(control.question:IsShown())
        stage.press(control.question.buttons[1])
        equal(bound.B, "OPENALLBAGS")
        stage.press(control.button)
        key("B")
        stage.press(control.question.buttons[2])
        equal(bound.B, "VIPERIUM_TOGGLE")
        equal(bound["CTRL-G"], nil)
        equal(saved, 2)
        -- The game refuses it, a fight begins, the page closes.
        stage.press(control.button)
        key("BUTTON1")
        equal(label(), L.optionsShortcutRefused)
        equal(bound.B, "VIPERIUM_TOGGLE")
        stage.press(control.button)
        control.keys._scripts.OnEvent(control.keys, "PLAYER_REGEN_DISABLED")
        equal(control.listening, false)
        equal(label(), L.optionsShortcutCombat)
        fighting = true
        stage.press(control.button)
        equal(control.listening, false)
        fighting = false
        stage.press(control.button)
        equal(control.listening, true)
        ui:navigate("overview")
        equal(control.listening, false)
        equal(saved, 2)
    end)
    core.platform.api.InCombatLockdown = combat
    for _, name in ipairs({
        "GetBindingKey",
        "GetBindingAction",
        "SetBinding",
        "SaveBindings",
        "GetCurrentBindingSet",
        "IsControlKeyDown",
    }) do
        env[name] = kept[name]
    end
    assert(ok, problem)
end)
