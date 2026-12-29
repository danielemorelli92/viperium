local addon, World, files, equal, test = ...
-- Guidami and the pages of the professions in the real addon, with its window,
-- on the simulated client: what the player sees while time and events go by.
local Client = assert(loadfile("tests/preview_client.lua"))()
local Fixtures = assert(loadfile("tests/preview_fixtures.lua"))()

local client, world = Client.new({ width = 1600, height = 1000 }), World.new()
local player = world:administrator(world:player("Muzio Visconti", 1))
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
Fixtures.prepare(world, player, env, addon)

local runtime, ui, root = {}, nil, nil
assert(loadfile("tests/database.lua"))()(env)
for _, file in ipairs(files) do
    setfenv(assert(loadfile("Viperium/" .. file)), env)("Viperium", runtime)
    if file == "Base.lua" then
        runtime.configuredGuildHash = addon.Auth.nameDigest(world.guildName)
        runtime.administratorName = player.name
    elseif file == "UI.lua" then
        local construct = runtime.UI.new
        runtime.UI.new = function(...)
            local made = construct(...)
            ui = ui or made
            return made
        end
    end
end
for _, object in ipairs(client.objects) do
    if object._events.PLAYER_ENTERING_WORLD then
        root = object
    end
end

-- Half a second for each turn of the ticker, ten frames in it.
local function wait(seconds)
    for _ = 1, seconds * 2 do
        world.now = world.now + 0.5
        for _, ticker in ipairs(client.tickers or {}) do
            if not ticker.cancelled then
                ticker.fn(ticker)
            end
        end
        world:deliver()
        client.settle(10)
    end
end
local function fire(event, ...)
    root._scripts.OnEvent(root, event, ...)
end
fire("ADDON_LOADED", "Viperium")
fire("PLAYER_ENTERING_WORLD")
fire("GUILD_ROSTER_UPDATE")
local core = ui.core
for _ = 1, 60 do
    wait(1)
    if core.preload.finished then
        break
    end
end
assert(core:ready() and core.preload.finished, "the login of the test is over")

local bags, api = {}, core.platform.api
api.C_Item.GetItemCount = function(id)
    return bags[id] or 0
end

-- The professions of the character and what their windows showed.
local function learn(values, captures)
    core.profiles:localProfile(core.character).professions = { observedAt = world.now, values = values }
    for id, recipes in pairs(captures or {}) do
        for _, row in ipairs(values) do
            if row.id == id then
                core.activities:professionCaptures()[id] =
                    { rank = row.rank, maximum = row.maximum, recipes = recipes }
            end
        end
    end
    core.guidamiInputsChanged = true
end

-- { [item] = price } as the auction house answered them.
local function price(rows)
    local store = core.prices:store()
    for id, copper in pairs(rows) do
        core.prices.record(store.items, id, copper, 300, core.platform:serverTime())
    end
    core.prices:changed()
end

local function food(id, name, item, material)
    return {
        id = id,
        name = name,
        item = item,
        difficulty = "optimal",
        skillUpConfirmed = true,
        gates = "clear",
        materials = { { quantity = 1, options = { { id = material } } } },
    }
end
local raptor = food(15855, "Roast Raptor", 12210, 12184)
local cooking = { id = 185, name = "Cucina", rank = 180, maximum = 225 }
local leather = { id = 165, name = "Conciatura", rank = 205, maximum = 225 }

-- The page of the professions, on `skill`.
local function open(skill)
    ui:show()
    ui:navigate("rewardRecipeMaterials")
    ui.rewardRecipeMaterials:showSkill(skill)
    return ui.rewardRecipeMaterials
end

-- Guidami started on `skill`, with the window of Viperium closed again.
local function follow(skill)
    local view = open(skill)
    view:setGuidamiActive(true, true)
    ui:toggle()
    wait(2)
    return view, ui.guidamiObjective
end

local function fact(view, name)
    for _, row in ipairs(view.guidamiState.facts or {}) do
        if type(row) == "table" and row[1] == name then
            return row[2]
        end
    end
end

-- Each test leaves the professions, the bags and the prices as it found them.
local function guided(name, run)
    test(name, function()
        local kept = core.profiles:localProfile(core.character).professions
        local ok, message = xpcall(run, debug.traceback)
        if ui.rewardRecipeMaterials then
            ui.rewardRecipeMaterials:stopGuidami()
        end
        core.profiles:localProfile(core.character).professions = kept
        core.activities:professionCaptures()[185] = nil
        core.private:record().professionSteps = nil
        core.prices:store().items, bags = {}, {}
        core.prices:changed()
        client.errors = {}
        assert(ok, message)
    end)
end

guided("new prices reach the window of Guidami without waiting for the bags", function()
    learn({ cooking }, { [185] = { raptor } })
    local view, card = follow(185)
    equal(card:IsShown(), true)
    equal(view.guidamiState.action, "gather")
    equal(fact(view, runtime.L.guidamiFacts.auction), runtime.L.guidamiFacts.auctionUnread)
    price({ [12184] = 150 })
    wait(2)
    equal(fact(view, runtime.L.guidamiFacts.auction), core.prices:money(150 * view.guidamiState.left))
end)

guided("a level gained reaches the step once the guild list says it", function()
    local member = core.roster.members[core.character]
    local level = member.level
    learn({ { id = 182, name = "Erbalismo", rank = 225, maximum = 225 } })
    member.level = 24
    local view = follow(182)
    equal(view.guidamiState.action, "next")
    member.level = 25
    wait(2)
    local action = view.guidamiState.action
    member.level = level
    equal(action, "trainer")
end)

guided("the window of Guidami comes back after a loading screen", function()
    learn({ cooking }, { [185] = { raptor } })
    local view, card = follow(185)
    local title = view.guidamiState.title
    -- The client names no guild for a moment.
    local guild = player.guild
    player.guild = nil
    fire("PLAYER_ENTERING_WORLD", false, false)
    wait(1)
    equal(card:IsShown(), false)
    player.guild = guild
    wait(5)
    equal(core:ready(), true)
    equal(card:IsShown(), true)
    equal(view.guidamiState.title, title)
end)

guided("who leaves the guild keeps no button of Guidami on the minimap", function()
    learn({ cooking }, { [185] = { raptor } })
    local _, card = follow(185)
    equal(ui.guidamiMinimap:IsShown(), true)
    local guild = player.guild
    player.guild = nil
    fire("PLAYER_GUILD_UPDATE", "player")
    wait(60)
    local shown = ui.guidamiMinimap:IsShown()
    equal(card:IsShown(), false)
    player.guild = guild
    fire("PLAYER_GUILD_UPDATE", "player")
    wait(10)
    equal(core:ready(), true)
    equal(shown, false)
end)

guided("a profession unlearned while Guidami follows it ends the guide", function()
    learn({ cooking }, { [185] = { raptor } })
    local view, card = follow(185)
    learn({ leather })
    wait(2)
    equal(card:IsShown(), false)
    equal(view.guided, nil)
    equal(ui.guidamiMinimap:IsShown(), false)
end)

guided("a later step with a name on its way does not break the page", function()
    -- The stage after this one takes four materials: the second has no name yet.
    local nameOf, infoOf = api.C_Item.GetItemNameByID, api.C_Item.GetItemInfo
    local late = 10940
    api.C_Item.GetItemNameByID = function(id)
        return id ~= late and ("Oggetto " .. id) or nil
    end
    api.C_Item.GetItemInfo = function(id, ...)
        if id ~= late then
            return infoOf(id, ...)
        end
    end
    learn({ { id = 333, name = "Incantamento", rank = 91, maximum = 150 } })
    local ok, message = pcall(function()
        local view = open(333)
        view.board.routeExpanded = true
        view:refresh(true)
        view.board.routeExpanded = nil
    end)
    api.C_Item.GetItemNameByID, api.C_Item.GetItemInfo = nameOf, infoOf
    assert(ok, message)
end)
