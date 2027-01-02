-- Standalone: lua tests/page_loading.lua [--measure] [view ...] (run by
-- scripts/check.sh).
--
-- First open of every page and sub-view after the login preload (3.2.4).
-- Starts the real addon in the guild of the previews (tests/game.lua) with the
-- Leatherworking recipe catalogue of tests/recipe_world.lua, lets the login
-- preload finish with real frames (0.1 s each), then opens each page of the
-- previews and counts the seconds until no loading state is on screen: an
-- inline skeleton (LoadingView) or a "reading / loading" line.
--
-- --measure prints the time of every view; without it the run fails when a
-- view in `instant` shows a loading state on its first open, or any view
-- stays loading longer than `limit` seconds.
local measure, only = false, {}
for _, value in ipairs(arg or {}) do
    if value == "--measure" then
        measure = true
    else
        only[value] = true
    end
end

local Game = assert(loadfile("tests/game.lua"))()
local RecipeWorld = assert(loadfile("tests/recipe_world.lua"))()
local addon, World = Game.library()

-- The simulated time of the profiler, and every inline skeleton that is made.
local profileClock, skeletons = 0, {}
local game = Game.start(addon, World, {
    guild = true,
    frames = 5,
    before = function(game)
        game.env.debugprofilestop = function()
            return profileClock
        end
        RecipeWorld.install(game.env, addon, { profession = 165, name = "Conciatura" })
    end,
    loaded = function(game)
        local construct = game.runtime.LoadingView.new
        function game.runtime.LoadingView.new(...)
            local made = construct(...)
            skeletons[#skeletons + 1] = made
            return made
        end
    end,
    eachFrame = function()
        profileClock = profileClock + 100
    end,
})
local client, ui, core, L = game.client, game.ui, game.core, game.runtime.L

assert(core.preload.finished, "the login preload did not finish")
local preloadTime = core.preload.finished - core.preload.started
-- The preload asked the guild for its gear offers (In gilda opens on them).
assert(core.gearOffers.probed, "the login preload sent no gear offers probe")

-- Loading states ------------------------------------------------------------------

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

-- The key of the loading state on screen, or nil.
local function loadingState()
    for _, skeleton in ipairs(skeletons) do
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
local skip = { caricamento = true, ["home-in-lettura"] = true }

local views = game.views()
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
            game.frame()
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
