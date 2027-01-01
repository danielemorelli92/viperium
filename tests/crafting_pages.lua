-- Artigianato and Ricette in the whole window: what a player reads and what the
-- buttons do (tests/preview_world.lua).
local addon, World, equal, test = ...
local Date = addon.CalendarDate

-- The window opens once, for the first test that needs it.
local stage

-- A test with the window open. The orders of the guild come back at the end.
local function page(name, run)
    test(name, function()
        stage = stage or assert(loadfile("tests/preview_world.lua"))()(addon, World)
        local core, ui, client = stage.core, stage.ui, stage.client
        local kept = core.guild.crafting
        core.guild.crafting = { shared = {}, personal = {}, artisans = kept.artisans, intents = {} }
        core.crafting.listCache = nil
        -- The widths below are those of the page beside the narrow menu.
        core.settings.railWide = nil
        stage.resize(1120, 720)
        ui:navigate("overview")
        local ok, problem = xpcall(function()
            run(core, ui)
        end, debug.traceback)
        local reported = client.errors[1]
        client.errors = {}
        core.guild.crafting, core.crafting.listCache = kept, nil
        ui:navigate("overview")
        client.settle()
        if not ok then
            error(problem, 0)
        end
        equal(reported, nil)
    end)
end

local serial = 0

-- An order as it arrives from its customer.
local function order(core, fields)
    local at = core.platform:serverTime()
    serial = serial + 1
    local row = {
        id = ("%016x"):format(0xC0000 + serial),
        owner = core.character,
        item = 8193,
        recipe = 10548,
        profession = 165,
        quantity = 5,
        status = "open",
        method = 0,
        notes = "",
        reason = "",
        created = at - 3600,
        changed = at - 3600,
        expires = at + 5 * Date.day,
        revision = 1,
        generation = 0,
        sent = 0,
        received = 0,
        materials = {},
    }
    for key, value in pairs(fields or {}) do
        row[key] = value
    end
    assert(core.crafting:save(row))
    return row
end

-- A recipe that the client has read.
local function pattern(core, item)
    local recipe = {
        item = item,
        spell = 900000 + item,
        name = "Pattern: Swift Boots",
        profession = 165,
        professionName = "Conciatura",
        rank = 200,
        transferable = true,
    }
    core.recipes.metadata[item] = { recipe, nil, 165 }
    return recipe
end

local function covers(a, b)
    return a:IsVisible()
        and b:IsVisible()
        and a:GetLeft() < b:GetRight()
        and b:GetLeft() < a:GetRight()
        and a:GetBottom() < b:GetTop()
        and b:GetBottom() < a:GetTop()
end

page("the card of a recipe leaves the filters free at every width of the window", function(core, ui)
    ui:navigate("recipeExchange")
    local view = ui.recipeExchange
    local recipe = pattern(core, 7453)
    for _, width in ipairs({ 1120, 980, 940, 900, 820 }) do
        stage.resize(width, 640)
        view:open(recipe.item, nil, nil, true)
        stage.client.settle()
        equal(view.wide and view.side:IsVisible(), true)
        for _, control in ipairs({ view.search, view.skills, view.modes }) do
            equal(covers(view.side, control), false, width)
        end
        -- It ends with the list next to it.
        equal(view.side:GetTop(), view.list:GetTop(), width)
        equal(view.side:GetBottom(), view.list:GetBottom(), width)
    end
    view.selection = nil
end)

page("the pages of the orders and of the recipes write the time of Rome", function(core, ui)
    -- Summer and winter, on a computer of another country.
    local env, computer = stage.env, stage.env.date
    env.date = function()
        return "ora del computer"
    end
    core.platform.api.date = env.date
    local at, other = core.platform:serverTime(), nil
    for guid in pairs(core.roster.members) do
        other = guid ~= core.character and guid or other
    end
    local function made(owner)
        local changed = Date.timestamp(2026, 11, 20, 23, 15)
        return order(core, {
            owner = owner,
            created = Date.timestamp(2026, 7, 3, 22, 30),
            changed = changed,
            expires = at + Date.day,
            revision = 2,
            lastAction = "extend",
            auditHistory = owner == core.character and {
                {
                    actor = owner,
                    action = "extend",
                    row = 0,
                    quantity = 6,
                    source = "manual",
                    revision = 2,
                    at = changed,
                },
            } or nil,
        })
    end
    ui:navigate("crafting")
    local view = ui.crafting
    for _, owner in ipairs({ core.character, other }) do
        local row = made(owner)
        view.filter = "audit"
        view:show("board")
        equal(view.board.register.rows[1].cells.at:GetText(), "4 lug 2026")
        view:selectOrder(row)
        view.partHistory = true
        view:refresh()
        equal(view.timeline[1].when:GetText():find("sab 21 nov 2026 00:15", 1, true), 1)
        equal(view.timeline[2].when:GetText(), "sab 4 lug 2026 00:30")
        core.guild.crafting.shared, core.crafting.listCache = {}, nil
    end
    local summer = Date.timestamp(2026, 7, 3, 22, 30)
    view.selectedRecipe =
        { name = "Pattern: Swift Boots", professionName = "Conciatura", item = 7453, observedAt = summer }
    view.selectedRecipe.guid, view.selectedRecipe.member = core.character, "Muzio"
    view:show("recipe")
    equal(view.recipeMeta:GetText(), "Muzio · " .. addon.L.craftRecipeKnown:format("sab 4 lug 2026 00:30"))
    -- A copy in the bank, as the last visit left it.
    local record = core.private:record()
    local bank = record.bank
    pattern(core, 7453)
    record.bank = {
        complete = true,
        observedAt = summer,
        containers = { { slots = { { id = 7453, count = 1, bound = false } } } },
    }
    core.recipes.inventoryCache, core.recipes.findCache = {}, {}
    ui:navigate("recipeExchange")
    ui.recipeExchange.mode = "bags"
    ui.recipeExchange:refresh()
    equal(ui.recipeExchange.rows[1].where:GetText(), addon.L.recipeOwnedBank:format("sab 4 lug 2026 00:30"))
    record.bank, ui.recipeExchange.mode = bank, "missing"
    core.recipes.inventoryCache, core.recipes.findCache = {}, {}
    env.date, core.platform.api.date = computer, computer
end)

page("the catalogue answers every key at once, without reading the guild again", function(_, ui)
    ui:navigate("crafting")
    local view = ui.crafting
    local list = view.catalog
    view:openShellTab("catalog")
    for _ = 1, 40 do
        stage.world.now = stage.world.now + 0.05
        list.driver._scripts.OnUpdate(list.driver, 0.05)
    end
    local whole = #list.table.entries
    assert(whole > 2, "the artisans of the fixture guild")
    equal(#list.table.entries, list:known())
    local read, Catalog = 0, stage.runtime.CraftCatalog
    local start = Catalog.start
    Catalog.start = function(...)
        read = read + 1
        return start(...)
    end
    stage.type(list.search, "tunica di")
    equal(#list.table.entries, 1)
    equal(list.table.rows[1].entry.name, "Tunica di seta")
    equal(list.loader.pane:IsVisible(), false)
    -- A search without an answer says so, and the list comes back with the text.
    stage.type(list.search, "nessuna ricetta")
    equal(#list.table.entries, 0)
    equal(list.loader.pane:IsVisible(), false)
    stage.type(list.search, "")
    equal(#list.table.entries, whole)
    equal(list:known(), whole)
    equal(read, 0)
    Catalog.start = start
    view:show("board")
end)

page("every order begins in 'Cosa si può ordinare', with the same button", function(_, ui)
    local L = addon.L
    ui:navigate("crafting")
    local view = ui.crafting
    local list = view.catalog
    stage.press(view.board.create)
    equal(view:shellTab(), "catalog")
    equal(view:shellPath(), nil)
    for _ = 1, 40 do
        stage.world.now = stage.world.now + 0.05
        list.driver._scripts.OnUpdate(list.driver, 0.05)
    end
    local function row(name)
        for _, control in ipairs(list.table.rows) do
            if control:IsVisible() and control.entry.name == name then
                return control
            end
        end
        error("not in the list: " .. name)
    end
    equal(row("Tunica di seta").order:GetText(), L.helpOrder)
    -- The search is still there on the way back.
    stage.type(list.search, "di")
    local found = #list.table.entries
    stage.press(row("Tunica di seta"))
    equal(view.screen, "recipe")
    equal(view.recipePublic:GetText(), L.helpOrder)
    stage.press(view.recipePublic)
    equal(view.screen, "create")
    equal(view:shellPath()[1].text, L.navigationTabs["crafting#catalog"])
    stage.press(view.draftBack)
    equal(view.screen, "catalog")
    equal(#list.table.entries, found)
    -- "Cambia" keeps what was written.
    stage.press(row("Tunica di seta").order)
    view.inputs.notes:SetText("Per il raid")
    view.inputs.quantity:SetText("3")
    stage.press(view.itemChange)
    equal(view.screen, "catalog")
    equal(view:shellPath()[2].text, L.craftChooseRecipe)
    for _ = 1, 40 do
        stage.world.now = stage.world.now + 0.05
        list.driver._scripts.OnUpdate(list.driver, 0.05)
    end
    stage.press(row("Mantello runico").order)
    equal(view.screen, "create")
    equal(view.formRecipeName, "Mantello runico")
    equal(view.inputs.notes:GetText(), "Per il raid")
    equal(view.inputs.quantity:GetText(), "3")
    -- Elsewhere the change is forgotten: the next order is a new one.
    stage.press(view.itemChange)
    view:openShellTab("catalog")
    equal(view:shellPath(), nil)
    view:openForm(list.table.entries[1])
    equal(view.inputs.notes:GetText(), "")
    view:show("board")
end)
