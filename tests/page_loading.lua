-- Standalone: lua tests/page_loading.lua [--measure] [view ...] (run by
-- scripts/check.sh).
--
-- First open of every page and sub-view after the login preload (3.2.4).
-- Boots the real addon on the preview client with the fixture guild of
-- tests/preview_fixtures.lua (plus the Leatherworking recipe catalogue of
-- tests/recipe_world.lua), lets the login preload finish with real frames
-- (0.1 s each: OnUpdate scripts, tickers every half second), then opens each
-- view of Fixtures.views and counts the seconds until no loading state is on
-- screen: an inline skeleton (LoadingView) or a "reading / loading" line.
--
-- --measure prints the time of every view; without it the run fails when a
-- view in `instant` shows a loading state on its first open, or any view
-- stays loading longer than `limit` seconds.
bit = require("bit")

local measure, only = false, {}
for _, value in ipairs(arg or {}) do
    if value == "--measure" then
        measure = true
    else
        only[value] = true
    end
end

local addon = {}
local files = {}
do
    assert(loadfile("tests/database.lua"))()()
    local toc = assert(io.open("Viperium/Viperium.toc", "r"))
    for line in toc:lines() do
        if line:match("%.lua$") then
            files[#files + 1] = line
            if line ~= "Main.lua" then
                assert(loadfile("Viperium/" .. line))("Viperium", addon)
            end
        end
    end
    toc:close()
end
local World = assert(loadfile("tests/world.lua"))(addon)
local Client = assert(loadfile("tests/preview_client.lua"))()
local fixtures = assert(loadfile("tests/preview_fixtures.lua"))()
local RecipeWorld = assert(loadfile("tests/recipe_world.lua"))()

local client = Client.new({ width = 1600, height = 1000 })
local world = World.new()
local player = world:administrator(world:player("Muzio Visconti", 1))
local env = world:api(player)
for key, value in pairs(client.env) do
    env[key] = value
end
setmetatable(env, { __index = _G })
env._G = env
env.SlashCmdList = {}
env.print = function() end
env.Minimap = client.new("Frame", env.UIParent, { _name = "Minimap" })
env.Minimap:SetSize(140, 140)
env.Minimap:SetPoint("TOPRIGHT", -20, -20)
env.GameTooltip = env.CreateFrame("GameTooltip", "GameTooltip", env.UIParent)
env.GameTooltip:Hide()
env.GameTooltip.SetOwner = function(self, owner)
    self.owner = owner
end
env.GameTooltip.IsOwned = function(self, owner)
    return self.owner == owner
end
env.GetCursorPosition = function()
    return 0, 0
end
env.ViperiumDB = nil
local profileClock = 0
env.debugprofilestop = function()
    return profileClock
end

local context = fixtures.prepare(world, player, env, addon)
RecipeWorld.install(env, addon, { profession = 165, name = "Conciatura" })

local runtime = {}
local mainUi
assert(loadfile("tests/database.lua"))()(env)
for _, file in ipairs(files) do
    local chunk = assert(loadfile("Viperium/" .. file))
    setfenv(chunk, env)("Viperium", runtime)
    if file == "Base.lua" then
        runtime.configuredGuildHash = addon.Auth.nameDigest(world.guildName)
        runtime.administratorName = player.name
    elseif file == "UI.lua" then
        local construct = runtime.UI.new
        runtime.UI.new = function(...)
            local made = construct(...)
            mainUi = mainUi or made
            return made
        end
    elseif file == "LoadingView.lua" then
        -- Every inline skeleton, to see which are on screen.
        local construct = runtime.LoadingView.new
        runtime.LoadingView.skeletons = {}
        runtime.LoadingView.new = function(...)
            local made = construct(...)
            local list = runtime.LoadingView.skeletons
            list[#list + 1] = made
            return made
        end
    end
end

local root
for _, object in ipairs(client.objects) do
    if object._events.PLAYER_ENTERING_WORLD then
        root = object
    end
end
local function fire(event, ...)
    if root._events[event] then
        root._scripts.OnEvent(root, event, ...)
    end
end

-- One frame of 0.1 s; tickers, deliveries and peers every half second.
local frames = 0
local function frame()
    frames = frames + 1
    world.now = world.now + 0.1
    profileClock = profileClock + 100
    if frames % 5 == 0 then
        for _, ticker in ipairs(client.tickers or {}) do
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
    client.settle(1)
end
local function tick(seconds)
    for _ = 1, math.floor((seconds or 1) * 10 + 0.5) do
        frame()
    end
    client.settle()
end

fire("ADDON_LOADED", "Viperium")
fire("PLAYER_ENTERING_WORLD")
local core = assert(mainUi, "Main.lua built no UI").core
player.core = core
fire("GUILD_ROSTER_UPDATE")
tick(3)
fixtures.populate(context, core, tick)
tick(2)
assert(core:ready(), "the fixture guild did not become ready: " .. tostring(core.reason))

-- The login preload ends (its own caps bound it).
for _ = 1, 1200 do
    if core.preload.finished then
        break
    end
    frame()
end
assert(core.preload.finished, "the login preload did not finish")
local preloadTime = core.preload.finished - core.preload.started
-- The preload asked the guild for its gear offers (In gilda opens on them).
assert(core.gearOffers.probed, "the login preload sent no gear offers probe")

-- Loading states ------------------------------------------------------------------

local L = runtime.L
local loadingKeys = {
    "recipeCatalogReading",
    "craftMissing",
    "lootLoadingNames",
    "calendarGameLoading",
    "upgradeActiveBuildUpdating",
    "gearOffersReading",
    "gearOffersInventoryReading",
    "upgradePersonalReading",
    "upgradeLoading",
    "activityReading",
    "activityLootLoading",
    "activityLootSearchLoading",
    "dashboardLoading",
    "dashboardRefreshing",
    "loadingGuild",
    "reputationItemLoading",
    "reputationPageLoading",
}
local loadingTexts = {}
for _, key in ipairs(loadingKeys) do
    if type(L[key]) == "string" then
        loadingTexts[L[key]] = key
    end
end

local ui = mainUi
-- The key of the loading state on screen, or nil.
local function loadingState()
    for _, skeleton in ipairs(runtime.LoadingView.skeletons) do
        if skeleton.message and skeleton.pane:IsVisible() then
            return "skeleton:" .. (loadingTexts[skeleton.message] or skeleton.message)
        end
    end
    if ui.loading and ui.loading.pane:IsVisible() then
        return "screen"
    end
    for _, object in ipairs(client.objects) do
        if object._kind == "FontString" and object:IsVisible() then
            local text = object:GetText()
            local key = text and loadingTexts[text]
            if key then
                return key
            end
        end
    end
end

-- Views ------------------------------------------------------------------------------

-- Views that must show their content on the first open after the preload
-- (the fixes of 3.2.4 and the pages preloaded before).
local instant = {
    ["artigianato-ricette"] = true,
    ["artigianato-ricette-borse"] = true,
    ["artigianato-ricette-richieste"] = true,
    ["artigianato-ricette-disponibili"] = true,
    ["artigianato-ordini"] = true,
    ["artigianato-profilo"] = true,
    ["progressione-equipaggiamento"] = true,
    ["progressione-equipaggiamento-offerte"] = true,
    ["avventure-spedizioni"] = true,
    ["home"] = true,
    ["home-reputazioni"] = true,
    ["progressione-reputazioni"] = true,
    ["progressione-reputazioni-dettaglio"] = true,
    ["progressione-reputazioni-guida"] = true,
    ["progressione-reputazioni-guida-missioni"] = true,
    ["progressione-reputazioni-ricompense"] = true,
    ["progressione-reputazioni-ricompense-oggetto"] = true,
    ["eventi-calendario"] = true,
    ["eventi-calendario-agenda"] = true,
}
local limit = 30
local skip = { caricamento = true }

client.tick = tick
local views = fixtures.views(ui, client)
ui:show()
client.settle()
local rows, failures = {}, {}
-- The window is solid: clicks and the wheel over its empty stone must not
-- reach the action bars or the camera below.
if not ui.frame._mouse or not ui.frame._scripts.OnMouseWheel then
    failures[#failures + 1] = "the main window lets clicks or the wheel through"
end
for _, view in ipairs(views) do
    if not skip[view.name] and not view.root and (next(only) == nil or only[view.name]) then
        client.errors = {}
        local ok, problem = pcall(view.open)
        local state = ok and loadingState() or nil
        local first = state
        local seconds = 0
        while state and seconds < limit do
            frame()
            seconds = seconds + 0.1
            state = loadingState()
        end
        rows[#rows + 1] = {
            name = view.name,
            first = first,
            seconds = seconds,
            stuck = state,
            error = not ok and tostring(problem):match("^[^\n]*") or nil,
        }
        if ok and view.after then
            pcall(view.after, ui)
        end
        if instant[view.name] and first then
            failures[#failures + 1] = ("%s opened on a loading state (%s, %.1fs)"):format(
                view.name,
                first,
                seconds
            )
        end
        if state then
            failures[#failures + 1] = ("%s still loading after %ds (%s)"):format(view.name, limit, state)
        end
    end
end

local lines = {
    ("page loading: preload %.1fs (%s), %d views, %d opened on a loading state"):format(
        preloadTime,
        core.preload:diagnostic():match("| (roster=.-) |") or "?",
        #rows,
        (function()
            local count = 0
            for _, row in ipairs(rows) do
                count = count + (row.first and 1 or 0)
            end
            return count
        end)()
    ),
}
for _, row in ipairs(rows) do
    if measure or row.first then
        lines[#lines + 1] = ("  %-52s %5.1fs %s%s"):format(
            row.name,
            row.seconds,
            row.first or "-",
            row.error and (" error: " .. row.error) or ""
        )
    end
end
local text = table.concat(lines, "\n")
if #failures > 0 and not measure then
    error("page_loading: " .. table.concat(failures, "; ") .. "\n" .. text, 0)
end
print(text)
for _, message in ipairs(measure and failures or {}) do
    print("FAIL " .. message)
end
