-- Guidami and the pages of the professions in the real addon, with its window,
-- on the simulated client: what the player sees while time and events go by.
local addon, World, equal, test = ...
local game = assert(loadfile("tests/game.lua"))().start(addon, World, { frames = 1 })
local client, world, player, runtime = game.client, game.world, game.player, game.runtime
local ui, core, fire, wait = game.ui, game.core, game.fire, game.tick
game.wait(function()
    return core.preload.finished
end, 60)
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
local trout = food(20916, "Mithril Head Trout", 8364, 8365)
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

guided("the page of a profession is worked out while Guidami follows another", function()
    price({ [12184] = 1500, [8365] = 420 })
    learn({ leather, cooking }, { [185] = { raptor, trout } })
    open(165):setGuidamiActive(true, true)
    local view = open(185)
    wait(2)
    equal(view.guided, 165)
    equal(view.evidence.result.recipe.id, trout.id)
    -- What the other recipe takes is in the bags now: it costs nothing.
    bags[12184] = 60
    fire("BAG_UPDATE_DELAYED")
    wait(3)
    equal(view.evidence.result.recipe.id, raptor.id)
end)

-- Items the client has not loaded yet: named once `answer` has told of them.
local function unloaded(from, to, run)
    local items, loaded, asked = api.C_Item, {}, {}
    local nameOf, infoOf, request = items.GetItemNameByID, items.GetItemInfo, items.RequestLoadItemDataByID
    local function hidden(id)
        return type(id) == "number" and id >= from and id <= to and not loaded[id]
    end
    items.GetItemNameByID = function(id)
        return not hidden(id) and (loaded[id] or nameOf(id)) or nil
    end
    items.GetItemInfo = function(id, ...)
        if not hidden(id) then
            return infoOf(id, ...)
        end
    end
    local saved = runtime.ReadCache.name
    runtime.ReadCache.name = function(kind, id)
        return not (kind == "item" and hidden(id)) and saved(kind, id) or nil
    end
    items.RequestLoadItemDataByID = function(id)
        asked[id] = (asked[id] or 0) + 1
    end
    local ok, message = xpcall(function()
        run(asked, function(id)
            loaded[id] = "Oggetto " .. id
            fire("ITEM_DATA_LOAD_RESULT", id, true)
        end)
    end, debug.traceback)
    items.GetItemNameByID, items.GetItemInfo, items.RequestLoadItemDataByID = nameOf, infoOf, request
    runtime.ReadCache.name = saved
    assert(ok, message)
end

guided("the window of Guidami shows a name as soon as the client has it", function()
    unloaded(90001, 90001, function(asked, answer)
        price({ [90001] = 150 })
        learn({ cooking }, { [185] = { food(15855, "Roast Raptor", 12210, 90001) } })
        local view = follow(185)
        assert(view.guidamiState.title:find("#90001", 1, true), view.guidamiState.title)
        equal(asked[90001], 1)
        answer(90001)
        wait(2)
        assert(view.guidamiState.title:find("Oggetto 90001", 1, true), view.guidamiState.title)
        equal(asked[90001], 1)
    end)
end)

guided("Home asks for the name of what to gather and says it when it has it", function()
    unloaded(2835, 2835, function(asked, answer)
        learn({
            { id = 164, name = "Forgiatura", rank = 1, maximum = 75 },
            { id = 186, name = "Estrazione", rank = 1, maximum = 75 },
        })
        price({ [2835] = 12 })
        equal(runtime.ProfessionStep.read(core, 164, 10).kind, "next")
        equal(asked[2835], 1)
        answer(2835)
        local step = runtime.ProfessionStep.read(core, 164, 10)
        equal(step.kind, "gather")
        assert(step.text:find("Oggetto 2835", 1, true), step.text)
    end)
end)

guided("the names that arrive together redraw the page once", function()
    unloaded(90011, 90018, function(asked, answer)
        local recipe, costs = food(15855, "Roast Raptor", 12210, 90011), { [90011] = 10 }
        for id = 90012, 90018 do
            table.insert(recipe.materials, { quantity = 1, options = { { id = id } } })
            costs[id] = 10
        end
        price(costs)
        learn({ cooking }, { [185] = { recipe } })
        local view = open(185)
        wait(2)
        local drawn, layout = 0, view.layout
        view.layout = function(self)
            drawn = drawn + 1
            layout(self)
        end
        for id = 90011, 90018 do
            equal(asked[id], 1)
            answer(id)
        end
        equal(drawn, 0)
        wait(1)
        view.layout = nil
        assert(drawn > 0 and drawn <= 2, drawn)
        for index = 1, 8 do
            equal(view.reagentRows[index].name:GetText(), "Oggetto " .. 90010 + index)
        end
    end)
end)

guided("the gathering window keeps the area to reach when its size changes", function()
    learn({ { id = 182, name = "Erbalismo", rank = 170, maximum = 225 } })
    assert(ui:openGathering({ skill = 182 }))
    local window, maps = ui.gatheringMap, api.C_Map
    local best, position = maps.GetBestMapForUnit, maps.GetPlayerMapPosition
    window:reach(3)
    local wanted = window.route.areas[3]
    -- The player is nearly there: a lap from here would start with that area.
    maps.GetBestMapForUnit = function()
        return window.map
    end
    maps.GetPlayerMapPosition = function()
        return {
            GetXY = function()
                return wanted.x + 0.01, wanted.y
            end,
        }
    end
    window.shrink:Click()
    local small, now = window.small, window.route.areas[window.target]
    window.shrink:Click()
    local again = window.route.areas[window.target]
    maps.GetBestMapForUnit, maps.GetPlayerMapPosition = best, position
    window.frame:Hide()
    equal(small, true)
    equal(now, wanted)
    equal(again, wanted)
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

guided("a gathering step of the guided batch opens the map of its zone", function()
    local route = runtime.RewardRecipeMaterials.leatherworkingRoute(leather, "Horde")
    local reagents = route.materials or runtime.FarmLeatherworkingSliceData.verifiedReagents[route.recipe.id]
    local recipe, cloth = food(route.recipe.id, route.recipe.name, 5966), reagents[2][1]
    for index, row in ipairs(reagents) do
        recipe.materials[index] = { quantity = row[2], options = { { id = row[1] } } }
    end
    learn({ leather, { id = 393, name = "Scuoiatura", rank = 225, maximum = 225 } }, { [165] = { recipe } })
    -- Everything read, and only the leather to skin is missing.
    local function read(slots)
        return { complete = true, observedAt = world.now, containers = { [0] = { slots = slots } } }
    end
    core.private:record().farmInventory = {
        bags = read({ { id = cloth, count = 200 } }),
        bank = read({}),
        mailbox = { complete = true, observedAt = world.now, slots = {} },
    }
    local view = open(165)
    view:setGuidamiActive(true, true)
    local farm = view.farmingPanel
    local button = farm.mapButtons[1]
    assert(button:IsShown(), "the step has a zone")
    button:Click()
    equal(farm.zone.frame:IsShown(), true)
    button:Click()
    equal(farm.zone.frame:IsShown(), false)
end)

guided("Cooking waits for Fishing: where to fish, where to raise it, who teaches it", function()
    local profile = core.profiles:localProfile(core.character)
    local function step(rank, maximum)
        learn({
            { id = 185, name = "Cucina", rank = 230, maximum = 300 },
            { id = 356, name = "Pesca", rank = rank, maximum = maximum },
        }, { [185] = { food(18238, "Spotted Yellowtail", 6887, 4603) } })
        local recipes = profile.recipes
        profile.recipes = { [185] = { values = { [18238] = { name = "Spotted Yellowtail" } } } }
        local view = open(185)
        local state = view:pathState(view.skills[1], profile, "Horde", 50)
        profile.recipes = recipes
        equal(state.skill, 356)
        return state, view.evidence.combined.state
    end
    local state, shared = step(210, 225)
    equal(shared, "fish")
    equal(state.map.map, 1446)
    state, shared = step(150, 150)
    equal(shared, "fish")
    equal(state.map.map, 1434)
    equal(state.gather.item, 4603)
    state, shared = step(120, 150)
    equal(shared, "fishingSkill")
    equal(state.title, runtime.L.homeGatherWaters.rewardFishingCityPractice)
    equal(state.gather.skill, 356)
    -- At the cap of its rank there is nothing to raise by fishing.
    state, shared = step(75, 75)
    equal(shared, "fishingSkill")
    equal(state.action, "trainer")
    equal(state.map.map, 1454)
end)

guided("the cards of the professions are chosen with the mouse and with the keys", function()
    local aid = { id = 129, name = "Pronto soccorso", rank = 200, maximum = 225 }
    local fishing = { id = 356, name = "Pesca", rank = 91, maximum = 150 }
    learn({ aid, leather, cooking, fishing })
    local view = open(165)
    view:showCards()
    client.settle()
    local first, second, both = view.tabs[1], view.tabs[2], view.tabs[3]
    equal(#view.skills, 3)
    equal(view.guide:IsShown(), false)
    equal(first.marker:IsShown(), false)
    equal(second.marker:IsShown(), true) -- Leatherworking, the last one opened
    -- Cooking and Fishing share a card, with a bar for each.
    equal(both.skillID, "combined")
    assert(both.ranks[1].label:GetText():find("91/150", 1, true))
    assert(both.ranks[2].label:GetText():find("180/225", 1, true))
    assert(both.ranks[1].fraction ~= both.ranks[2].fraction)
    both._scripts.OnEnter(both)
    equal(both.focusLine:IsShown(), true)
    both._scripts.OnLeave(both)
    equal(both.focusLine:IsShown(), false)
    fishing.rank = 92
    learn({ aid, leather, cooking, fishing })
    view:refresh(true)
    assert(both == view.tabs[3] and both.ranks[1].label:GetText():find("92/150", 1, true))
    local press = view.choiceKeys._scripts.OnKeyDown
    press(view.choiceKeys, "TAB")
    equal(view.choiceFocus, 1)
    equal(first.focusLine:IsShown(), true)
    press(view.choiceKeys, "ENTER")
    equal(view.selectedSkill, 129)
    equal(view.guide:IsShown(), true)
    equal(second:IsShown(), false)
    learn({ leather })
    view:showCards()
    equal(first.skillID, 165)
    equal(first:IsShown(), true)
    equal(second:IsShown(), false)
end)

guided("the cards say their next step when the profession on the page is unlearned", function()
    learn({ leather, cooking })
    local view = open(185)
    -- Every reading of the client brings new rows.
    learn({ addon.copy(leather) })
    view:refresh()
    equal(view.guide:IsShown(), false)
    equal(view.tabs[1].skillID, 165)
    equal(view.tabs[1].nextStep:IsShown(), true)
    -- What the page works out stays out of the saved profile.
    equal(core.profiles:localProfile(core.character).professions.values[1].nextLine, nil)
end)

guided("the craft says where the nearest anvil, forge or fire is, or how to light one", function()
    local smithing = { id = 164, name = "Forgiatura", rank = 120, maximum = 150 }
    -- Bronze Axe (an anvil), all its materials in the bags.
    local axe = food(2741, "Bronze Axe", 2849, 2841)
    local where
    api.UnitPosition = function()
        if where then
            return where[1], where[2], 0, where[3]
        end
    end
    api.GetPlayerFacing = function()
        return 0
    end
    bags[2841], bags[12184] = 50, 50
    learn({ smithing, cooking }, { [164] = { axe }, [185] = { raptor } })

    -- Between Razor Hill and Orgrimmar: Razor Hill, with the arrow.
    where = { 600, -4700, 1 }
    local state = open(164).guidamiState
    equal(state.action, "craft")
    equal(state.map.map, 1411)
    equal(state.map.x, 52)
    equal(state.map.label, addon.L.craftStations[1])
    equal(fact(ui.rewardRecipeMaterials, addon.L.craftStations[1]):find("52.0, 40.5", 1, true) ~= nil, true)
    -- Another land, then a place where the client hides the position.
    where = { 2200, 300, 0 }
    core.guidamiInputsChanged = true
    equal(open(164).guidamiState.map.map, 1420)
    where = nil
    core.guidamiInputsChanged = true
    equal(open(164).guidamiState.map.map, 1454)

    -- Cooking, far from any fire: who has the wood lights one on the spot.
    where = { 600, -3000, 1 }
    bags[4470] = 1
    core.guidamiInputsChanged = true
    -- The wood alone does not do without the flint.
    equal(open(185).guidamiState.map ~= nil, true)
    bags[4471] = 1
    core.guidamiInputsChanged = true
    state = open(185).guidamiState
    equal(state.action, "craft")
    equal(state.map, nil)
    equal(state.facts[#state.facts]:find("Puoi accenderlo dove sei, all’aperto: crea", 1, true), 1)
    bags[279981] = 1
    core.guidamiInputsChanged = true
    state = open(185).guidamiState
    equal(state.facts[#state.facts]:find("Puoi accenderlo dove sei, all’aperto: usa", 1, true), 1)
    -- Without wood the nearest fire has the arrow, as one a few steps away.
    bags[4470], bags[279981] = nil, nil
    core.guidamiInputsChanged = true
    equal(open(185).guidamiState.map ~= nil, true)
    bags[4470], where = 1, { 1785, -4440, 1 }
    core.guidamiInputsChanged = true
    equal(open(185).guidamiState.map.map, 1454)
    -- Beside it the step has its place and no arrow.
    where = { 1785, -4494, 1 }
    core.guidamiInputsChanged = true
    state = open(185).guidamiState
    equal(state.map, nil)
    equal(state.place ~= nil, true)

    -- What the recipes ask for, by their spell.
    local Stations = addon.ProfessionStations
    equal(Stations.of(2741, 164), 1)
    equal(Stations.of(nil, 186), 3)
    equal(Stations.of(2963, 197), nil)
    local step = {}
    Stations.add(ui.rewardRecipeMaterials, step, 19066, 165)
    equal(step.map, nil)
    bags[2841], bags[12184], bags[4470], bags[4471] = nil, nil, nil, nil
    api.UnitPosition, api.GetPlayerFacing = nil, nil
end)

guided("Mining followed alone goes on with Engineering once it is learned", function()
    local mining = { id = 186, name = "Estrazione", rank = 40, maximum = 75 }
    learn({ mining })
    local view = follow(186)
    equal(view.guided, 186)
    learn({ mining, { id = 202, name = "Ingegneria", rank = 1, maximum = 75 } })
    view = open(186)
    equal(view.guided, 202)
    equal(view.guidamiState ~= nil, true)
    view:setGuidamiActive(false)
end)

guided("what an engineer makes of what is dug can be bought instead, and made again", function()
    local function makes(item, material)
        local slots = { { quantity = 1, options = { { id = material } } } }
        return { output = { item = item, minimum = 1, materials = slots } }
    end
    learn({
        { id = 202, name = "Ingegneria", rank = 65, maximum = 75 },
        { id = 186, name = "Estrazione", rank = 70, maximum = 75 },
    })
    local profile = core.profiles:localProfile(core.character)
    local recipes = profile.recipes
    profile.recipes = {
        [202] = { name = "Ingegneria", values = { [3918] = makes(4357, 2835), [3922] = makes(4359, 2840) } },
    }
    price({ [4357] = 1, [4359] = 1, [2835] = 500, [2840] = 500, [2770] = 500 })
    local view = open(202)
    local function row()
        for _, one in ipairs(view.reagentRows) do
            if one:IsShown() and one.materialID == 4359 then
                return one
            end
        end
    end
    local function made()
        for _, line in ipairs(view.placeFacts) do
            if type(line) == "table" and line.detail == addon.L.makeDugWhy then
                return true
            end
        end
        return false
    end
    equal(made(), true)
    equal(row().source:IsShown(), true)
    view.farmSource[4359] = "auction"
    view:refresh(true)
    equal(row().source:IsShown(), true)
    view.farmSource[4359] = "gather"
    view:refresh(true)
    equal(made(), true)
    view.farmSource[4359] = nil
    profile.recipes = recipes
end)
