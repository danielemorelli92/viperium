local addon, World, files, equal, test = ...
local Client = assert(loadfile("tests/preview_client.lua"))()

-- The whole addon on the geometry-aware client, as a member of a small guild
-- sees it: the window, the menu and the notices, with real frames and clicks.
local function boot()
    local client, world = Client.new({ width = 1600, height = 1000 }), World.new()
    local player = world:player("Muzio", 1)
    local env = world:api(player)
    for key, value in pairs(client.env) do
        env[key] = value
    end
    setmetatable(env, { __index = _G })
    env._G, env.SlashCmdList, env.print = env, {}, function() end
    env.Minimap = client.new("Frame", env.UIParent, { _name = "Minimap" })
    env.GameTooltip = env.CreateFrame("GameTooltip", "GameTooltip", env.UIParent)
    env.GetCursorPosition = function()
        return 0, 0
    end
    env.ViperiumDB = nil
    assert(loadfile("tests/database.lua"))()(env)
    local game = { client = client, world = world, player = player, env = env, runtime = {} }
    for _, file in ipairs(files) do
        setfenv(assert(loadfile("Viperium/" .. file)), env)("Viperium", game.runtime)
        if file == "Base.lua" then
            game.runtime.configuredGuildHash = addon.Auth.nameDigest(world.guildName)
        elseif file == "UI.lua" then
            local construct = game.runtime.UI.new
            game.runtime.UI.new = function(...)
                local made = construct(...)
                game.ui = game.ui or made
                return made
            end
        end
    end
    local root
    for _, object in ipairs(client.objects) do
        root = object._events.PLAYER_ENTERING_WORLD and object or root
    end
    function game.fire(event, ...)
        root._scripts.OnEvent(root, event, ...)
    end
    function game.tick(seconds)
        for _ = 1, seconds * 2 do
            world.now = world.now + 0.5
            for _, ticker in ipairs(client.tickers or {}) do
                if not ticker.cancelled then
                    ticker.fn(ticker)
                end
            end
            world:deliver()
            client.settle(1)
        end
    end
    game.fire("ADDON_LOADED", "Viperium")
    game.fire("PLAYER_ENTERING_WORLD")
    player.core = game.ui.core
    game.fire("GUILD_ROSTER_UPDATE")
    game.tick(3)
    assert(game.ui.core:ready(), "the guild is read")
    return game
end

-- What the client's error handler hears; `limit` stops a page made for ever.
local function listen(game, limit)
    local heard = {}
    game.env.geterrorhandler = function()
        return function(problem)
            heard[#heard + 1] = problem
            assert(#heard <= limit, "the page is made again and again")
        end
    end
    return heard
end

test("a link of a floating card opens its page before the window was ever opened", function()
    local game = boot()
    local ui = game.ui
    equal(ui.frame, nil)
    ui:openFromOutside("rewardAccess", "scholomance")
    assert(ui:onScreen())
    equal(ui.page, "rewardAccess")
    equal(ui.rewardAccess.target, "scholomance")
    -- The page belongs to the window, so it goes away with it.
    equal(ui.rewardAccess.pane:GetParent(), ui.frame)
    ui.frame:Hide()
    assert(not ui.rewardAccess.pane:IsVisible())
end)

test("a page that cannot be made stays closed, and Home gives way to the text of the window", function()
    local game = boot()
    local ui, runtime = game.ui, game.runtime
    local heard = listen(game, 3)
    ui:show()
    game.world.now = game.world.now + 60
    -- An error while Home is made: the window opens on its own text.
    runtime.Dashboard.new = function()
        error("home")
    end
    game.tick(60)
    equal(#heard, 1)
    equal(ui.page, "overview")
    assert(ui.body:IsShown() and ui.body:GetText():find(runtime.L.authorized, 1, true))
    -- The other pages still open, and a broken one leads back there.
    runtime.RewardAccessView.new = function()
        error("access")
    end
    ui:navigate("options")
    equal(ui.activeView, ui.options)
    ui:navigate("rewardAccess", nil, "scholomance")
    ui:navigate("rewardAccess", nil, "scholomance")
    equal(#heard, 2)
    equal(ui.page, "overview")
    assert(ui.body:IsShown())
end)

test("Home that breaks after it was made closes too", function()
    local game = boot()
    local ui = game.ui
    ui:show()
    game.tick(60)
    equal(ui.activeView, ui.dashboard)
    local drawn = 0
    ui.dashboard.refresh = function(view)
        drawn = drawn + 1
        assert(drawn < 5, "Home is drawn again and again")
        view.failed = true
    end
    game.tick(1)
    equal(drawn, 1)
    equal(ui.activeView, nil)
    assert(ui.body:IsShown())
end)
