-- Starts the whole addon as the game does: the files of the TOC one after the
-- other in the environment of a client, then the events that Main.lua waits
-- for. The client is the one of tests/preview_client.lua, where sizes, focus
-- and visibility are real, and the player leads the guild of the previews
-- (tests/preview_fixtures.lua).
--
--   local Game = assert(loadfile("tests/game.lua"))()
--   local game = Game.start(addon, World, { guild = true })
--   game.ui:navigate("groups")
--   game.tick(2)
local Client = assert(loadfile("tests/preview_client.lua"))()
local fixtures = assert(loadfile("tests/preview_fixtures.lua"))()
local Game = { fixtures = fixtures }

local files = {}
for line in io.lines("Viperium/Viperium.toc") do
    if line:match("%.lua$") then
        files[#files + 1] = line
    end
end

--- What tests/run.lua gives to its files, for a test that runs by itself: the
--- addon as a library, without Main.lua, and the World that uses it.
function Game.library()
    bit = require("bit")
    local addon = {}
    assert(loadfile("tests/database.lua"))()()
    for _, file in ipairs(files) do
        if file ~= "Main.lua" then
            assert(loadfile("Viperium/" .. file))("Viperium", addon)
        end
    end
    return addon, assert(loadfile("tests/world.lua"))(addon)
end

--- Loads the addon in `game.env`, for that guild and that administrator or as it
--- is published. Its private table comes in `game.runtime`, and the window that
--- Main.lua makes at the login in `game.ui`.
function Game.load(game, guildName, administratorName)
    local runtime, missing, without = {}, game.missing or {}, game.without or {}
    game.runtime = runtime
    for _, file in ipairs(files) do
        if missing[file] then
            -- The count of the packages (scripts/package.py).
            runtime.files = (runtime.files or 0) + 1
        elseif not without[file] then
            local run = setfenv(assert(loadfile("Viperium/" .. file)), game.env)
            if next(missing) and file ~= "Main.lua" then
                -- The client goes on with the next file after an error.
                pcall(run, "Viperium", runtime)
            else
                run("Viperium", runtime)
            end
            if file == "Wishes.lua" and game.wishes then
                -- "Lo voglio" is hidden: its own tests show it.
                runtime.Wishes.enabled = true
            end
        end
    end
    if not (runtime.Auth and runtime.UI) then
        return game
    end
    if guildName then
        runtime.configuredGuildHash = runtime.Auth.nameDigest(guildName)
        runtime.administratorName = administratorName or runtime.administratorName
    end
    -- The windows made after the first one are those of the rehearsals.
    local construct = runtime.UI.new
    function runtime.UI.new(...)
        local made = construct(...)
        game.ui = game.ui or made
        return made
    end
    return game
end

--- The function that sends an event of `client` to Main.lua, if it listens.
function Game.sender(client)
    local root
    for _, object in ipairs(client.objects) do
        root = object._events.PLAYER_ENTERING_WORLD and object or root
    end
    assert(root, "Main.lua registered no event frame")
    return function(event, ...)
        if root._events[event] then
            root._scripts.OnEvent(root, event, ...)
        end
    end
end

-- The globals that the client gives to the addons of `player`.
local function environment(client, world, player, saved)
    local env = world:api(player)
    for key, value in pairs(client.env) do
        env[key] = value
    end
    setmetatable(env, { __index = _G })
    env._G, env.SlashCmdList, env.ViperiumDB = env, {}, saved
    function env.print() end
    function env.GetCursorPosition()
        return 0, 0
    end
    env.Minimap = client.new("Frame", env.UIParent, { _name = "Minimap" })
    env.Minimap:SetSize(140, 140)
    env.Minimap:SetPoint("TOPRIGHT", -20, -20)
    env.GameTooltip = env.CreateFrame("GameTooltip", "GameTooltip", env.UIParent)
    env.GameTooltip:Hide()
    function env.GameTooltip:SetOwner(owner)
        self.owner = owner
    end
    function env.GameTooltip:IsOwned(owner)
        return self.owner == owner
    end
    return env
end

-- How time passes: game.tick, game.wait and, with `frames`, game.frame.
local function addTime(game, options)
    local client, world, frames, passed = game.client, game.world, options.frames, 0

    --- What each half second brings: the ticker of the addon, the messages on
    --- their way and the other members.
    function game.beat()
        for _, ticker in ipairs(client.tickers or {}) do
            if not ticker.cancelled then
                ticker.fn(ticker)
            end
        end
        world:deliver()
        for _, peer in ipairs(world.players) do
            if peer.core and peer ~= game.player then
                peer.core:tick()
            end
        end
    end

    --- One frame of the window.
    function game.frame()
        passed = passed + 1
        world.now = world.now + 0.5 / frames
        if options.eachFrame then
            options.eachFrame(game)
        end
        if passed % frames == 0 then
            game.beat()
        end
        client.settle(1)
    end

    --- Lets `seconds` pass.
    function game.tick(seconds)
        if frames then
            for _ = 1, math.floor(seconds * 2 * frames + 0.5) do
                game.frame()
            end
            return
        end
        for _ = 1, seconds * 2 do
            world.now = world.now + 0.5
            game.beat()
        end
        client.settle()
    end

    --- Lets time pass until `done()`, or for `limit` seconds. Returns how many
    --- have passed.
    function game.wait(done, limit)
        local start = world.now
        local step = frames and 0.5 / frames or 1
        for _ = 1, math.floor(limit / step + 0.5) do
            if done() then
                break
            end
            game.tick(step)
        end
        return world.now - start
    end
end

-- What the player does with the window.
local function addHands(game)
    --- The pages of the previews, in their order and by name; `open` shows one.
    function game.views()
        game.client.tick = game.tick
        local views = fixtures.views(game.ui, game.client)
        for _, view in ipairs(views) do
            views[view.name] = view
        end
        return views
    end

    --- The window at this size, laid out again.
    function game.resize(width, height)
        game.ui.preferredWidth, game.ui.preferredHeight = width, height
        game.ui:applyWindowBounds()
        game.client.settle()
    end

    --- The new text of a box after a key press.
    function game.type(box, text)
        box:SetFocus()
        box._text = text
        box:editLabel():SetText(text)
        box._scripts.OnTextChanged(box, true)
    end

    --- Presses a button.
    function game.press(control)
        assert(control:IsVisible() and control:IsEnabled(), "a player cannot press this button")
        control._scripts.OnClick(control, "LeftButton")
        game.client.settle()
    end

    --- The captions of a menu, as the player reads them when it opens.
    function game.captions(menu)
        assert(menu:IsVisible() and menu:IsEnabled(), "a player cannot open this menu")
        local captions = {}
        for index, entry in ipairs(menu:menuEntries()) do
            captions[index] = tostring(entry.text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        end
        return captions
    end

    --- Opens a menu and gives the function that presses an entry of it.
    function game.menu(menu, caption)
        for index, known in ipairs(game.captions(menu)) do
            if known == caption then
                local entry = menu:menuEntries()[index]
                return function()
                    entry.callback(entry.data)
                    game.client.settle()
                end
            end
        end
        error("not in the menu: " .. caption)
    end
end

--- Starts the addon and logs the player in. `options`, for what differs:
---   guild      the guild has its data and the login preload is over;
---   alone      a guild with no one else, whose administrator is not the player;
---   saved      the SavedVariables of the last logout;
---   frames     frames of the window in each half second: with five each one is
---              the 0.1 s of their OnUpdate. Without it they come at the end of
---              each wait;
---   before     function(game): changes the client before the addon is loaded;
---   loaded     function(game): changes the addon before its first event;
---   missing    { [file] = true }: files the client does not see, as after an
---              update with the game open; the game comes back as it started;
---   without    { [file] = true }: files that this package does not have;
---   eachFrame  function(game): what else happens in each frame.
--- Returns the game: client, world, player, env, runtime, ui, core, `fire` for
--- the events and the functions above.
function Game.start(addon, World, options)
    options = options or {}
    local client, world = Client.new({ width = 1600, height = 1000 }), World.new()
    function client.now()
        return world.now
    end
    local player = options.alone and world:player("Muzio", 1)
        or world:administrator(world:player("Muzio Visconti", 1))
    local env = environment(client, world, player, options.saved)
    local game = { client = client, world = world, player = player, env = env }
    if not options.alone then
        game.context = fixtures.prepare(world, player, env, addon)
    end
    game.missing, game.without = options.missing, options.without
    if options.before then
        options.before(game)
    end
    assert(loadfile("tests/database.lua"))()(env)
    Game.load(game, world.guildName, not options.alone and player.name)
    game.fire = Game.sender(client)
    addTime(game, options)
    addHands(game)
    if options.loaded then
        options.loaded(game)
    end
    game.fire("ADDON_LOADED", "Viperium")
    game.fire("PLAYER_ENTERING_WORLD")
    if game.missing then
        return game
    end
    game.core = assert(game.ui, "Main.lua built no window").core
    player.core = game.core
    game.fire("GUILD_ROSTER_UPDATE")
    if options.guild then
        game.context.runtime = game.runtime
        game.tick(3)
        fixtures.populate(game.context, game.core, game.tick)
        game.tick(2)
        game.wait(function()
            return game.core.preload.finished
        end, 120)
        assert(game.core:ready(), "the fixture guild is not ready: " .. tostring(game.core.reason))
    end
    return game
end

return Game
