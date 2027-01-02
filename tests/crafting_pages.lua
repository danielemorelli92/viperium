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

page("an old cancelled order is only in the register, with the own direct ones", function(core, ui)
    local L = addon.L
    local at, others = core.platform:serverTime(), {}
    for guid in pairs(core.roster.members) do
        others[#others + 1] = guid ~= core.character and guid or nil
    end
    local function direct(owner, target, days)
        return order(core, {
            owner = owner,
            target = target,
            status = "cancelled",
            created = at - 9 * Date.day,
            changed = at - days * Date.day,
        })
    end
    local old, recent = direct(core.character, others[1], 4), direct(core.character, others[1], 1)
    local asked, private = direct(others[1], core.character, 4), direct(others[1], others[2], 4)
    ui:navigate("crafting")
    local view = ui.crafting
    local lists, held = view.board:orders(), {}
    equal(#lists.mine, 1)
    equal(lists.mine[1], recent)
    equal(#lists.forMe, 0)
    equal(#lists.all, 1)
    for _, row in ipairs(lists.audit) do
        held[row] = true
    end
    assert(held[old] and held[recent] and held[asked] and not held[private])
    view.filter = "audit"
    view:show("board")
    equal(view.board.register.rows[1].cells.artisan:GetText() ~= L.craftNobody, true)
    -- Who may not open the register has no list of it.
    local allowed = view.canViewAudit
    view.canViewAudit = function()
        return false
    end
    equal(#view.board:orders().audit, 0)
    view.canViewAudit = allowed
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
    view:shellPath()[1].open()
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

-- The form of an order for a recipe with two materials, of which the bags hold
-- `bags[item]`.
local function draft(core, ui, bags, fields)
    local view = ui.crafting
    ui:navigate("crafting")
    core.platform.api.C_Item.GetItemCount = function(id)
        return bags[id] or 0
    end
    local row = {
        item = 4305,
        recipe = 8489,
        profession = 197,
        professionName = "Sartoria",
        name = "Tunica di seta",
        output = {
            item = 4305,
            minimum = 1,
            maximum = 1,
            materials = {
                { quantity = 6, options = { { id = 2592 } } },
                { quantity = 3, options = { { id = 4291 } } },
            },
        },
    }
    for key, value in pairs(fields or {}) do
        row[key] = value
    end
    view:openForm(row)
    return view
end

-- The materials that the order would be published with.
local function published(core, view)
    local create, asked = core.crafting.create, nil
    core.crafting.create = function(_, fields)
        asked = fields
    end
    view:submit()
    core.crafting.create = create
    return asked.materials
end

page("one choice says who brings the materials of an order", function(core, ui)
    local words, native = addon.L.craftSupply, core.platform.api.C_Item.GetItemCount
    local view = draft(core, ui, { [2592] = 4, [4291] = 3 })
    local function choose(key)
        stage.press(view.supplyChoice.buttons[key])
    end
    local first, second = view.draftRows[1], view.draftRows[2]
    equal(view.supplyChoice.buttons.mine:GetText(), words.mine)
    equal(view.supplyChoice.current, "mine")
    equal(published(core, view), "2592:6:6,4291:3:3")
    equal(first.have:GetText(), addon.L.craftHaveSome:format(4, 2))
    equal(second.have:GetText(), addon.L.craftHaveAll:format(3))
    equal(first.mine:IsVisible(), false)
    choose("maker")
    equal(published(core, view), "2592:6:0,4291:3:0")
    equal(first.have:GetText(), addon.L.craftHaveSome:format(4, 2))
    equal(first.mine:IsVisible(), false)
    -- A part each begins from the bags, and goes on by hand.
    choose("share")
    equal(published(core, view), "2592:6:4,4291:3:3")
    equal(first.mine:IsVisible(), true)
    stage.press(first.mine.less)
    equal(published(core, view), "2592:6:3,4291:3:3")
    -- Another quantity keeps the choice, and what was set by hand.
    view.inputs.quantity:SetText("2")
    equal(view.supplyChoice.current, "share")
    equal(published(core, view), "2592:12:3,4291:6:3")
    choose("maker")
    view.inputs.quantity:SetText("3")
    equal(published(core, view), "2592:18:0,4291:9:0")
    choose("mine")
    view.inputs.quantity:SetText("1")
    equal(published(core, view), "2592:6:6,4291:3:3")
    -- A material added by hand follows the choice too.
    view:editMaterial(nil, 2319)
    equal(view.materialPromised:IsVisible(), false)
    view.materialNeeded:SetText("5")
    view:saveMaterial()
    equal(published(core, view), "2592:6:6,4291:3:3,2319:5:5")
    -- The next order begins again from the first choice.
    choose("maker")
    view = draft(core, ui, {})
    equal(view.supplyChoice.current, "mine")
    view:show("board")
    core.platform.api.C_Item.GetItemCount = native
end)

page("the choice of the materials fits every window and every order", function(core, ui)
    local native = core.platform.api.C_Item.GetItemCount
    for _, width in ipairs({ 1120, 900, 880, 724 }) do
        stage.resize(width, 542)
        local view = draft(core, ui, {})
        stage.client.settle()
        local bar, options = view.supplyChoice, view.draftOptions
        assert(bar:GetRight() <= options:GetRight() + 0.5, width)
        assert(view.methodChoice:GetRight() <= view.draftDetails:GetRight() + 0.5, width)
    end
    stage.resize(1120, 720)
    -- Without known materials there is nothing to choose.
    local view = draft(core, ui, {}, { output = { item = 4305, minimum = 1, maximum = 1 } })
    equal(view.supplyChoice:IsVisible(), false)
    equal(view.materialChoice:IsVisible(), true)
    equal(published(core, view), "")
    -- An enchant, and an order for one artisan.
    view = draft(core, ui, { [2592] = 1 }, { service = true })
    stage.press(view.supplyChoice.buttons.share)
    equal(published(core, view), "2592:6:1,4291:3:0")
    view.target = "Player-1-00000002"
    view:refresh()
    stage.press(view.supplyChoice.buttons.maker)
    equal(published(core, view), "2592:6:0,4291:3:0")
    view:show("board")
    core.platform.api.C_Item.GetItemCount = native
end)
