-- Boots the whole addon, window included, inside the fixture guild of the
-- previews, for the tests that open a page and press its buttons. The files
-- come from the TOC and Main.lua drives them, on the simulated client of
-- tests/preview_client.lua: sizes, focus and visibility are real there.
return function(addon, World)
    local Client = assert(loadfile("tests/preview_client.lua"))()
    local fixtures = assert(loadfile("tests/preview_fixtures.lua"))()
    local client, world = Client.new({ width = 1600, height = 1000 }), World.new()
    local player = world:administrator(world:player("Muzio Visconti", 1))
    local env = world:api(player)
    for key, value in pairs(client.env) do
        env[key] = value
    end
    setmetatable(env, { __index = _G })
    env._G, env.SlashCmdList, env.ViperiumDB = env, {}, nil
    env.print = function() end
    env.Minimap = client.new("Frame", env.UIParent, { _name = "Minimap" })
    env.GameTooltip = env.CreateFrame("GameTooltip", "GameTooltip", env.UIParent)
    env.GetCursorPosition = function()
        return 0, 0
    end
    local context = fixtures.prepare(world, player, env, addon)
    local runtime, ui = {}, nil
    context.runtime = runtime
    assert(loadfile("tests/database.lua"))()(env)
    for file in io.lines("Viperium/Viperium.toc") do
        if file:match("%.lua$") then
            setfenv(assert(loadfile("Viperium/" .. file)), env)("Viperium", runtime)
            if file == "Base.lua" then
                runtime.configuredGuildHash = addon.Auth.nameDigest(world.guildName)
                runtime.administratorName = player.name
            elseif file == "UI.lua" then
                local construct = runtime.UI.new
                runtime.UI.new = function(...)
                    ui = construct(...)
                    return ui
                end
            end
        end
    end
    local root
    for _, object in ipairs(client.objects) do
        root = object._events.PLAYER_ENTERING_WORLD and object or root
    end
    local stage = {
        client = client,
        world = world,
        player = player,
        env = env,
        runtime = runtime,
    }

    --- An event of the game, for the addon.
    function stage.fire(event, ...)
        if root._events[event] then
            root._scripts.OnEvent(root, event, ...)
        end
    end

    --- Lets `seconds` pass for the window and for the other members.
    function stage.tick(seconds)
        for _ = 1, seconds * 2 do
            world.now = world.now + 0.5
            for _, ticker in ipairs(client.tickers) do
                if not ticker.cancelled then
                    ticker.fn(ticker)
                end
            end
            world:deliver()
            for _, peer in ipairs(world.players) do
                if peer.core and peer ~= player then
                    peer.core:tick()
                end
            end
        end
        client.settle()
    end

    --- The window at this size, laid out again.
    function stage.resize(width, height)
        ui.preferredWidth, ui.preferredHeight = width, height
        ui:applyWindowBounds()
        client.settle()
    end

    --- The new text of a box after a key press of the player.
    function stage.type(box, text)
        box:SetFocus()
        box._text = text
        box:editLabel():SetText(text)
        box._scripts.OnTextChanged(box, true)
    end

    --- Presses a button of the window.
    function stage.press(control)
        assert(control:IsVisible() and control:IsEnabled(), "a player cannot press this button")
        control._scripts.OnClick(control, "LeftButton")
        client.settle()
    end

    stage.fire("ADDON_LOADED", "Viperium")
    stage.fire("PLAYER_ENTERING_WORLD")
    stage.ui, stage.core = ui, ui.core
    player.core = ui.core
    stage.fire("GUILD_ROSTER_UPDATE")
    stage.tick(3)
    fixtures.populate(context, ui.core, stage.tick)
    for _ = 1, 120 do
        if ui.core.preload.finished then
            break
        end
        stage.tick(1)
    end
    assert(ui.core:ready(), "the fixture guild is ready")
    assert(#client.errors == 0, client.errors[1])
    ui:show()
    client.settle()
    return stage
end
