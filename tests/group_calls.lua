-- The searches of the guild as the player meets them, in the whole addon
-- (tests/game.lua): the card that waits for an answer, the button beside the
-- minimap and the quick panel, with the mouse and with the joystick.
local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- The guild of the previews without searches, and what the client was asked.
local function start()
    local game = Game.start(addon, World, { guild = true })
    local core, ui, api = game.core, game.ui, game.env
    local peers, state = {}, { sounds = 0, flashes = 0 }
    for _, player in ipairs(game.world.players) do
        peers[#peers + 1] = player ~= game.player and player.core or nil
    end
    game.state, game.peers = state, peers
    function api.InCombatLockdown()
        return state.combat == true
    end
    function api.IsInInstance()
        return state.instance == true, state.instance and "party" or "none"
    end
    function api.IsInGroup()
        return state.group == true
    end
    function api.FlashClientIcon()
        state.flashes = state.flashes + 1
    end
    local play = game.runtime.Sounds.play
    function game.runtime.Sounds.play(asked, kind)
        if kind == "groups" or kind == "quests" then
            state.sounds = state.sounds + 1
        end
        return play(asked, kind)
    end
    core.platform.api = setmetatable({}, {
        __index = function(_, name)
            return api[name]
        end,
    })
    function game.at()
        return core.platform:serverTime()
    end
    function game.clear()
        for _, peer in ipairs(peers) do
            for _, entry in ipairs(peer.groups:own(game.at())) do
                peer.groups:withdraw(entry.key)
            end
        end
        game.tick(20)
        core.settings.groupOffers = nil
        core.groups.offerCache = nil
        ui:hideNotices()
        ui.pendingNotices = nil
        game.tick(6)
        state.sounds, state.flashes = 0, 0
        equal(#core.groups:offers(game.at()), 0)
        equal(ui.groupAlert ~= nil and ui.groupAlert:shown(), false)
    end
    -- A battleground or a dungeon for the level of the player, by another member.
    function game.search(index, input)
        local status, key = peers[index].groups:publish(input or { kind = "pvp", activity = 1 })
        equal(status, "signalPublished")
        return key
    end
    function game.card()
        return ui.groupAlert and ui.groupAlert:shown() and ui.groupAlert.card or nil
    end
    function game.button()
        return ui.groupHud.minimap
    end
    function game.noErrors()
        equal(#game.client.errors, 0, game.client.errors[1])
    end
    return game
end

local dungeon = { kind = "dungeon", activity = 102, roles = 4, xp = true, loot = true }

test("a search stays on the screen until it is answered, with one sound", function()
    local game = start()
    game.clear()
    equal(game.button():IsShown(), true)
    equal(game.button().light, nil)
    local first = game.search(1, dungeon)
    game.tick(20)
    local second = game.search(4)
    game.tick(20)
    local card = assert(game.card(), "no card")
    equal(game.ui.groupAlert.key, first)
    equal(card.position:GetText(), "1 di 2")
    -- The second is heard too: who does not look at the screen would miss it.
    equal(game.state.sounds, 2)
    equal(game.state.flashes, 2)
    equal(game.button().count.label:GetText(), "2")
    equal(game.button().light, "pulse")
    -- Nobody looks: two minutes later it is still there, and silent.
    game.tick(120)
    equal(game.card(), card)
    equal(game.state.sounds, 2)
    card.later:Click()
    game.tick(1)
    equal(game.ui.groupAlert.key, second)
    equal(card.position:GetText(), "2 di 2")
    equal(game.state.sounds, 2)
    equal(game.button().count.label:GetText(), "1")
    card.join:Click()
    game.tick(1)
    equal(game.card(), nil)
    equal(game.core.groups:wants(second, game.core.character), true)
    equal(game.core.groups:wants(first, game.core.character), false)
    equal(game.button().light, nil)
    equal(game.button().count:IsShown(), false)
    -- Later another one starts from the first again, and is heard.
    game.peers[4].groups:withdraw(second)
    game.tick(20)
    game.search(3, { kind = "pvp", activity = 1 })
    game.tick(20)
    equal(assert(game.card()).position:GetText(), "")
    equal(game.state.sounds, 3)
    -- Withdrawn by its author, the card goes.
    game.clear()
    game.noErrors()
end)

test("who is busy reads the number, then finds the searches still open", function()
    local game = start()
    game.clear()
    local keys = { "combat", "instance", "group" }
    for _, busy in ipairs(keys) do
        game.state[busy] = true
        local first, gone = game.search(1, dungeon), game.search(4)
        game.tick(40)
        equal(game.card(), nil)
        equal(game.state.sounds + game.state.flashes, 0)
        equal(game.button().count.label:GetText(), "2")
        equal(game.button().light, nil)
        -- Closed in the meantime: nothing will say that it was there.
        game.peers[4].groups:withdraw(gone)
        game.tick(20)
        game.state[busy] = nil
        game.tick(1)
        equal(game.card(), nil)
        equal(game.button().light, "pulse")
        game.tick(6)
        equal(assert(game.card(), busy).kicker:GetText(), game.runtime.L.groupAlertBusy)
        equal(game.card().position:GetText(), "")
        equal(game.ui.groupAlert.key, first)
        equal(game.state.sounds, 1)
        -- Busy again: a fight leaves the card there, a dungeon takes it away.
        game.state[busy] = true
        game.tick(1)
        equal(game.card() ~= nil, busy == "combat")
        game.state[busy] = nil
        game.clear()
    end
    game.noErrors()
end)

test("the silence and the options leave only the number", function()
    local game = start()
    game.clear()
    local prefs = game.runtime.Notifications.preferences(game.core.settings, true)
    prefs.groupFlash = false
    game.search(4)
    game.tick(20)
    equal(game.state.sounds, 1)
    equal(game.state.flashes, 0)
    assert(game.card()).mute:Click()
    game.tick(1)
    equal(game.card(), nil)
    equal(game.button().light, nil)
    equal(game.button().count.label:GetText(), "1")
    game.search(1, dungeon)
    game.tick(20)
    equal(game.card(), nil)
    equal(game.state.sounds, 1)
    equal(game.button().count.label:GetText(), "2")
    -- The panel says it, and ends it.
    game.press(game.button())
    local panel = game.ui.groupQuick.card
    equal(panel.silence:IsShown(), true)
    game.press(panel.wake)
    equal(panel.silence:IsShown(), false)
    game.press(panel.close)
    game.tick(1)
    assert(game.card())
    -- Without the buttons of the minimap this one goes too, or alone.
    for _, name in ipairs({ "minimapHidden", "groupButton" }) do
        game.core.settings[name] = name == "minimapHidden"
        game.tick(1)
        equal(game.button():IsShown(), false)
        game.core.settings[name] = nil
        game.tick(1)
        equal(game.button():IsShown(), true)
    end
    game.noErrors()
end)

test("what waits is still there after a reload", function()
    local game = start()
    game.clear()
    local key = game.search(1, dungeon)
    game.tick(20)
    assert(game.card())
    local record = game.core.settings.groupOffers[game.core.character][key]
    equal(record.state, "open")
    equal(record.heard, true)
    equal(record.seen, nil)
    -- The interface starts again from what is saved: the card, without a sound.
    game.ui.groupAlert:finish()
    game.ui.groupAlert = nil
    game.tick(2)
    assert(game.card())
    equal(game.ui.groupAlert.key, key)
    equal(game.state.sounds, 1)
    game.noErrors()
end)

test("two clicks search for the last dungeon, and join who already searches", function()
    local game = start()
    game.clear()
    local quick = game.ui.groupQuick
    game.press(game.button())
    equal(quick:shown(), true)
    local rows = quick.card.rows
    local picked = rows[2].entry.activity.id
    game.press(rows[2])
    equal(quick.card.go.label:GetText(), game.runtime.L.groupQuick.search)
    game.press(quick.card.go)
    equal(quick:shown(), false)
    local own = game.core.groups:own(game.at())
    equal(#own, 1)
    equal(own[1].row.activity, picked)
    -- While the player searches the button is that of the search, as before.
    game.tick(1)
    equal(game.ui.groupHud.card:IsShown(), true)
    equal(game.button().light, "search")
    game.press(game.button())
    equal(quick:shown(), false)
    game.core.groups:withdraw(own[1].key)
    game.tick(2)
    -- From now on that dungeon leads: the button, then the gold one.
    game.press(game.button())
    equal(rows[1].entry.activity.id, picked)
    equal(quick.chosen.activity.id, picked)
    equal(quick.card.now:IsShown(), false)
    -- A guildmate searches for another one meanwhile: the choice stays.
    local key = game.search(1, dungeon)
    game.tick(20)
    equal(quick.chosen.activity.id, picked)
    equal(game.card(), nil)
    equal(quick.card.calling[1].entry.key, key)
    game.press(quick.card.close)
    game.press(game.button())
    equal(quick.chosen.key, key)
    equal(quick.card.go.label:GetText(), game.runtime.L.signalInterested)
    -- Looking at it stops the pulse, not the number.
    game.tick(1)
    equal(game.button().light, nil)
    equal(game.button().count.label:GetText(), "1")
    game.press(quick.card.go)
    game.tick(1)
    equal(game.core.groups:wants(key, game.core.character), true)
    equal(#game.core.groups:own(game.at()), 0)
    equal(game.card(), nil)
    game.noErrors()
end)

test("the searches of the guild stand apart from the dungeons", function()
    local game = start()
    game.clear()
    local quick, texts = game.ui.groupQuick, game.runtime.L.groupQuick
    game.press(game.button())
    local card = quick.card
    local function names()
        local found = {}
        for _, row in ipairs(quick.list) do
            found[#found + 1] = row.activity.id
        end
        return table.concat(found, " ")
    end
    local before, height = names(), card:GetHeight()
    local first = card.rows[1].entry
    -- Under the pointer nothing moves: a dungeon already searched says so where it is.
    card.IsMouseOver = function()
        return true
    end
    local key, other = game.search(1, dungeon), game.search(4)
    game.tick(20)
    equal(card.now:IsShown(), false)
    equal(card.rows[1].entry.id, first.id)
    equal(card:GetHeight(), height)
    equal(names(), before)
    local found
    for _, row in ipairs(quick.list) do
        found = found or row.key == key
    end
    equal(found, true)
    -- Once it is away they have a part of their own.
    card.IsMouseOver = nil
    game.tick(1)
    equal(card.now:IsShown(), true)
    local calling = {}
    for index, control in ipairs(card.calling) do
        calling[index] = control:IsShown() and control.entry.key
        if control.entry.key == key then
            equal(control.slots:IsShown(), true)
        else
            equal(control.tag:GetText(), texts.kinds.pvp)
        end
    end
    table.sort(calling)
    local both = { key, other }
    table.sort(both)
    equal(table.concat(calling, " "), table.concat(both, " "))
    equal(names():find("102", 1, true), nil)
    -- The choice made before is still the one of the gold button.
    equal(quick.chosen.id, first.id)
    game.noErrors()
end)

test("every dungeon is one click away, with its levels, and the rest in Compagni", function()
    local game = start()
    game.clear()
    local ui, colors = game.ui, game.runtime.Theme.colors
    game.press(game.button())
    local card = ui.groupQuick.card
    local near = #ui.groupQuick.list
    game.press(card.levels.buttons.all)
    assert(#ui.groupQuick.list > near, "the other dungeons are missing")
    local function seen(id)
        for _, control in ipairs(card.rows) do
            if control:IsShown() and control.entry.activity.id == id then
                return control.tag:GetText(), (control.tag:GetTextColor())
            end
        end
    end
    local said, color = seen(101)
    equal(said, "52–60")
    equal(color, colors.railText[1])
    said, color = seen(104)
    equal(said, "45–52")
    equal(color, colors.muted[1])
    game.press(card.levels.buttons.near)
    equal(#ui.groupQuick.list, near)
    game.press(card.levels.buttons.all)
    -- Too high for the player.
    local level = game.core.groups.level
    game.core.groups.level = function()
        return 50
    end
    game.tick(1)
    equal(select(2, seen(101)), colors.dangerText[1])
    game.core.groups.level = level
    game.tick(1)
    game.press(card.others)
    equal(ui:onScreen(), true)
    equal(ui.page, "groups")
    equal(ui.groups.screen, "board")
    equal(ui.groupQuick:shown(), false)
    -- The page shows every search: nothing is left to look at.
    game.search(4)
    game.tick(20)
    equal(game.core.groups:unseen(game.at()), false)
    game.noErrors()
end)

test("with the joystick a search takes the wheel, Y and X", function()
    local game = start()
    game.clear()
    local run, api = game.runtime, game.env
    api.Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
    api.C_InputInterfaceStyle = {
        GetCurrentStyle = function()
            return 1
        end,
    }
    function api.IsKeyDown()
        return false
    end
    local wheel = run.GamepadWheel
    wheel.ui, wheel.active, wheel.complete = game.ui, true, true
    local function press(button)
        local ear = wheel.ear
        -- What opens under the thumb is not pressed.
        for _ = 1, 8 do
            if ear:IsShown() then
                ear:GetScript("OnUpdate")(ear, 0.05)
            end
        end
        assert(ear:IsShown(), "nobody hears " .. button)
        ear:GetScript("OnGamePadButtonDown")(ear, button)
        ear:GetScript("OnGamePadButtonUp")(ear, button)
        game.client.settle()
    end
    local function own()
        return game.core.groups:own(game.at())
    end
    wheel.open()
    press("PAD4")
    equal(game.ui.groupQuick:shown(), true)
    equal(wheel.mode, "page")
    -- The cross starts from what is already chosen, not from the roles.
    equal(run.GamepadPage.current(), game.ui.groupQuick:chosenRow())
    equal(game.ui.groupQuick:chosenRow().entry, game.ui.groupQuick.chosen)
    -- A search for the first row moves the others: the cross stays on its dungeon.
    press("PADDDOWN")
    local quick, entry = game.ui.groupQuick, run.GamepadPage.current().entry
    local wanted = { kind = "dungeon", activity = quick.list[1].activity.id, roles = 4, xp = true }
    local came = game.search(1, wanted)
    game.tick(20)
    press("PADDDOWN")
    press("PADDUP")
    equal(quick.card.now:IsShown(), true)
    equal(run.GamepadPage.current().entry, entry)
    -- A and X are heard also right after the window was drawn again.
    game.tick(0.5)
    press("PAD1")
    equal(quick.chosen, entry)
    game.peers[1].groups:withdraw(came)
    game.tick(20)
    press("PAD3")
    equal(#own(), 1)
    equal(game.ui.groupQuick:shown(), false)
    game.core.groups:withdraw(own()[1].key)
    game.tick(1)
    wheel.open()
    press("PAD4")
    press("PAD2")
    equal(game.ui.groupQuick:shown(), false)
    equal(#own(), 0)
    -- The card of a guildmate: A joins, B refuses, RB wants silence.
    local key = game.search(4)
    game.tick(20)
    assert(game.card())
    wheel.answer()
    press("PAD1")
    equal(game.core.groups:wants(key, game.core.character), true)
    game.clear()
    game.search(4)
    game.tick(20)
    wheel.answer()
    press("PADRSHOULDER")
    equal(game.core.groups:muted(game.at()), true)
    equal(game.card(), nil)
    game.noErrors()
end)
