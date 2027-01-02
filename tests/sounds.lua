local addon, World, equal, test = ...
-- The sounds: what each one starts with, the choices, the silence and the page.
local Game = assert(loadfile("tests/game.lua"))()
local Sounds, L = addon.Sounds, addon.L

-- A client that plays every sound it has, but those in `refused`.
local function player(kit, refused)
    local core = { settings = {}, played = {}, now = 100 }
    core.platform = {
        api = {
            SOUNDKIT = kit,
            PlaySound = function(id)
                if refused and refused[id] then
                    return nil
                end
                core.played[#core.played + 1] = id
                return true
            end,
        },
        time = function()
            return core.now
        end,
        read = function(_, call, ...)
            return call(...)
        end,
    }
    return core
end

test("every sound has a name, a start that can be chosen and a name in the client", function()
    local seen = 0
    for _, group in ipairs(Sounds.groups) do
        assert(L.soundGroups[group.key], group.key)
        for _, kind in ipairs(group.kinds) do
            assert(L.soundKinds[kind], kind)
            local found = false
            local all = setmetatable({}, {
                __index = function()
                    return 1
                end,
            })
            local core = player(all)
            for _, choice in ipairs(Sounds.choicesOf(core, kind)) do
                assert(L.soundChoices[choice], choice)
                found = found or choice == Sounds.chosen(core, kind)
            end
            assert(found, kind)
            seen = seen + 1
        end
    end
    for _, category in ipairs(addon.Notifications.categories) do
        assert(L.soundKinds[category], category)
        Sounds.chosen(player({}), category)
    end
    equal(seen, 26)
end)

-- The names of SOUNDKIT that the client has (1.60.1.71619). One that it does not have
-- is silent there, and no other test would tell.
local KNOWN = [[
    ALARM_CLOCK_WARNING_2 ALARM_CLOCK_WARNING_3 AUCTION_WINDOW_OPEN GAMEPAD_RADIAL_MENU_OPEN
    IG_CHAT_EMOTE_BUTTON IG_MAINMENU_OPTION_CHECKBOX_OFF IG_MAINMENU_OPTION_CHECKBOX_ON
    IG_PLAYER_INVITE IG_QUEST_LIST_COMPLETE LFG_ROLE_CHECK LOOT_WINDOW_COIN_SOUND MAP_PING
    PVP_ENTER_QUEUE PVP_THROUGH_QUEUE QUEST_SESSION_ACTIVATE RAID_WARNING READY_CHECK TELL_MESSAGE
    UI_BNET_TOAST UI_GROUP_FINDER_RECEIVE_APPLICATION UI_MAP_WAYPOINT_CHAT_SHARE
]]

test("every name of a sound is one that the client has", function()
    local known, asked = {}, 0
    for name in KNOWN:gmatch("%S+") do
        known[name] = true
    end
    -- No sound plays here: every name of every choice is tried.
    local silent = setmetatable({}, {
        __index = function()
            return true
        end,
    })
    local names = setmetatable({}, {
        __index = function(_, name)
            assert(known[name], name)
            asked = asked + 1
            return 1
        end,
    })
    local core = player(names, silent)
    for _, kind in ipairs({ "orders", "wheel" }) do
        for _, choice in ipairs(Sounds.choicesOf(core, kind)) do
            Sounds.choose(core, kind, choice)
            equal(Sounds.listen(core, kind), nil)
        end
    end
    assert(asked > 30, asked)
end)

test("a notice sounds once for those in a row, and another sound is still heard", function()
    local core = player({ UI_BNET_TOAST = 7, MAP_PING = 8, RAID_WARNING = 9 })
    equal(Sounds.play(core, "orders"), "UI_BNET_TOAST")
    equal(Sounds.play(core, "events"), nil)
    Sounds.choose(core, "calendar", "raid")
    equal(Sounds.play(core, "calendar"), "RAID_WARNING")
    core.now = 120
    equal(Sounds.play(core, "events"), "UI_BNET_TOAST")
    equal(table.concat(core.played, ","), "7,9,7")
end)

test("a sound can be changed, silenced and put back, and all of them silenced", function()
    local core = player({ UI_BNET_TOAST = 7, TELL_MESSAGE = 8, LOOT_WINDOW_COIN_SOUND = 9 })
    equal(Sounds.play(core, "racePoints"), nil)
    Sounds.choose(core, "racePoints", "coins")
    equal(Sounds.play(core, "racePoints"), "LOOT_WINDOW_COIN_SOUND")
    Sounds.choose(core, "orders", "none")
    equal(Sounds.play(core, "orders"), nil)
    equal(Sounds.changed(core), true)
    Sounds.setOn(core, false)
    equal(Sounds.play(core, "racePoints"), nil)
    equal(Sounds.heard(core, "wheel"), false)
    -- The choices are still there.
    Sounds.setOn(core, true)
    equal(Sounds.chosen(core, "orders"), "none")
    -- The start is not stored, and neither is a choice that does not exist.
    Sounds.choose(core, "orders", "pop")
    Sounds.choose(core, "racePoints", "none")
    equal(core.settings.noticePreferences.sounds, nil)
    core.settings.noticePreferences.sounds = { orders = "trombone", wheel = "raid", events = "wheel" }
    equal(Sounds.chosen(core, "orders"), "pop")
    equal(Sounds.chosen(core, "wheel"), "wheel")
    equal(Sounds.chosen(core, "events"), "pop")
    Sounds.reset(core)
    equal(Sounds.changed(core), false)
end)

test("where the client does not play a sound the next one stands for it", function()
    local core = player({ ALARM_CLOCK_WARNING_3 = 1, UI_BNET_TOAST = 2 }, { true })
    equal(Sounds.play(core, "recruitTurn"), "UI_BNET_TOAST")
    equal(Sounds.play(player({}), "recruitTurn"), nil)
    -- Only what the client has is offered.
    equal(table.concat(Sounds.choicesOf(core, "orders"), ","), "none,pop,level,alarm")
    equal(table.concat(Sounds.choicesOf(core, "wheel"), ","), "none,wheel")
end)

test("the three switches of before become choices", function()
    local function after(prefs)
        local settings = { noticePreferences = prefs }
        addon.Notifications.migrate(settings)
        equal(prefs.sound == nil and prefs.groupSounds == nil and prefs.raceSounds == nil, true)
        return function(kind)
            return Sounds.chosen({ settings = settings }, kind)
        end,
            prefs
    end
    local chosen, prefs = after({ version = 2 })
    equal(chosen("orders") .. chosen("interest") .. chosen("racePoints"), "popapplicationnone")
    equal(prefs.sounds, nil)
    chosen = after({ version = 2, sound = false, raceSounds = false })
    equal(chosen("orders") .. chosen("recruitTurn") .. chosen("interest"), "nonenoneapplication")
    chosen = after({ version = 2, groupSounds = false, raceSounds = true })
    equal(chosen("orders") .. chosen("groups") .. chosen("queue"), "popnonenone")
    equal(chosen("racePoints") .. chosen("raceLead"), "coinslevel")
    -- Up to 3.6.2 the race followed the notices.
    chosen = after({ sound = true })
    equal(chosen("racePoints"), "coins")
end)

-- The page in the whole addon, with a client that has some sounds.
local function open(gamepad)
    local game = Game.start(addon, World, { guild = true })
    local api, played = game.core.platform.api, {}
    api.SOUNDKIT = { UI_BNET_TOAST = 7, RAID_WARNING = 9, GAMEPAD_RADIAL_MENU_OPEN = 11 }
    api.PlaySound = function(id)
        played[#played + 1] = id
        return id ~= 9
    end
    if gamepad then
        api.Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
        api.C_InputInterfaceStyle = {
            GetCurrentStyle = function()
                return 1
            end,
        }
    end
    game.ui:show()
    game.ui:navigate("sounds")
    game.client.settle()
    local rows = {}
    for _, group in ipairs(game.ui.sounds.groups) do
        for _, row in ipairs(group.kinds) do
            rows[row.kind] = row
        end
    end
    return game, game.ui.sounds, rows, played
end

test("the page of the sounds: listen, choose, all silent and back to the start", function()
    local game, view, rows, played = open()
    local run = game.runtime
    equal(rows.wheel:IsShown(), false)
    equal(rows.racePoints.listen:IsEnabled(), false)
    rows.orders.listen:Click()
    rows.orders.listen:Click()
    equal(table.concat(played, ","), "7,7")
    equal(view.resetRow:IsShown(), false)
    -- A choice is heard at once; the game does not play this one, and the row says so.
    run.ChoiceList.turn(rows.orders.menu, 2)
    game.client.settle()
    equal(run.Sounds.chosen(game.core, "orders"), "raid")
    equal(rows.orders.caption:GetText(), run.L.soundPage.unheard)
    equal(view.resetRow:IsShown(), true)
    run.ChoiceList.turn(rows.orders.menu, -2)
    equal(rows.orders.caption:GetText(), run.L.soundKinds.orders)
    run.ChoiceList.turn(rows.orders.menu, -1)
    equal(run.Sounds.chosen(game.core, "orders"), "none")
    equal(rows.orders.listen:IsEnabled(), false)
    view.all:Click()
    equal(rows.orders:IsShown() or view.resetRow:IsShown(), false)
    equal(run.Sounds.play(game.core, "calendar"), nil)
    view.all:Click()
    equal(rows.orders:IsShown(), true)
    view.resetRow.control:Click()
    equal(run.Sounds.chosen(game.core, "orders"), "pop")
    equal(view.resetRow:IsShown(), false)
end)

test("the beat of the addon leaves the lists of the page alone", function()
    local game, view, rows = open()
    local made = 0
    for _, row in pairs(rows) do
        local generate = row.menu.GenerateMenu
        row.menu.GenerateMenu = function(...)
            made = made + 1
            return generate(...)
        end
    end
    for _ = 1, 10 do
        game.ui:refresh(nil, true)
    end
    equal(made, 0)
    game.runtime.Sounds.choose(game.core, "orders", "raid")
    game.ui:refresh(nil, true)
    equal(made, 1)
    view.resetRow.control:Click()
    equal(made, 2)
    equal(rows.orders.menu:GetText(), game.runtime.L.soundChoices.pop)
end)

test("with the joystick the page opens its lists and has the sound of the wheel", function()
    local game, _, rows, played = open(true)
    local run = game.runtime
    equal(rows.wheel:IsShown(), true)
    rows.wheel.listen:Click()
    equal(table.concat(played, ","), "11")
    rows.orders.menu:SetMenuOpen(true)
    equal(run.ChoiceList.owner, rows.orders.menu)
    local list = {}
    for index, row in ipairs(run.ChoiceList.rows) do
        list[index] = row:IsShown() and row.label:GetText() or nil
    end
    equal(table.concat(list, ","), "Nessuno,Avviso leggero,Salita di livello,Avviso di Raid")
    run.ChoiceList.rows[1]:Click()
    equal(run.Sounds.chosen(game.core, "orders"), "none")
end)
