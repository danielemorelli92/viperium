local addon, _, equal, test = ...
local Prices = addon.AuctionPrices
local DAY, NOW = 86400, 1800000000

local function fixture(extra)
    local timers, sent, state = {}, {}, { rows = {}, full = true, ready = true, map = 1454, now = NOW }
    local house = {
        IsThrottledMessageSystemReady = function()
            return state.ready
        end,
        MakeItemKey = function(id)
            return { itemID = id, itemLevel = 0, itemSuffix = 0 }
        end,
        SearchForItemKeys = function(keys, sorts)
            sent[#sent + 1] = { keys = keys, sorts = sorts }
        end,
        SendBrowseQuery = function() end,
        GetBrowseResults = function()
            return state.rows
        end,
        HasFullBrowseResults = function()
            return state.full
        end,
    }
    local api = {
        C_AuctionHouse = house,
        Enum = { AuctionHouseSortOrder = { Price = 0, Name = 1 } },
        C_Timer = {
            After = function(_, callback)
                timers[#timers + 1] = callback
            end,
        },
        C_Map = {
            GetBestMapForUnit = function()
                return state.map
            end,
            GetMapInfo = function()
                return { parentMapID = 0 }
            end,
        },
        UnitGUID = function()
            return "Player-100-0000000A"
        end,
        UnitFactionGroup = function()
            return "Horde"
        end,
        GetServerTime = function()
            return state.now
        end,
        hooksecurefunc = function(object, name, hook)
            local original = object[name]
            object[name] = function(...)
                original(...)
                hook(...)
            end
        end,
    }
    for key, value in pairs(extra or {}) do
        api[key] = value
    end
    local core = { platform = addon.Platform.new(api), settings = {} }
    return Prices.new(core), state, sent, timers, api
end

local function row(id, price, quantity)
    return { itemKey = { itemID = id }, minPrice = price, totalQuantity = quantity }
end

local function runTimers(timers)
    local due = {}
    for index, callback in ipairs(timers) do
        due[index], timers[index] = callback, nil
    end
    for _, callback in ipairs(due) do
        callback()
    end
end

-- A list of facts as one text: "Name: value · detail" lines.
local function factLines(facts)
    local lines = {}
    for index, fact in ipairs(facts) do
        if type(fact) == "table" then
            lines[index] = fact.title and fact.title .. " · " .. (fact.hint or "")
                or fact[1] .. ": " .. fact[2] .. (fact.detail and " · " .. fact.detail or "")
        else
            lines[index] = fact
        end
    end
    return table.concat(lines, "\n")
end

-- What the page says about the chosen recipe.
local function reason(prices, choice)
    return factLines(addon.ProfessionChoice.facts(prices, choice))
end

test("own price search asks every tracked material once, in bounded requests", function()
    local prices, state, sent, timers = fixture()
    prices:opened()
    equal(#sent, 0)
    runTimers(timers)
    equal(#sent, 1)
    local total = 0
    for _ in pairs(prices.wanted) do
        total = total + 1
    end
    -- Favourites that arrive first are read but do not answer the search.
    state.rows = { row(999999, 5, 1) }
    prices:results()
    equal(#sent, 1)
    local asked = 0
    for _ = 1, 20 do
        local keys = sent[#sent].keys
        assert(#keys >= 1 and #keys <= 100)
        asked = asked + #keys
        state.rows = { row(keys[1].itemID, 120, 40) }
        prices:results()
        if not prices.search then
            break
        end
    end
    equal(asked, total)
    equal(prices:auction(sent[1].keys[1].itemID).price, 120)
    equal(prices:auction(sent[1].keys[2].itemID), nil)
    local requests = #sent
    -- A second visit within the pause does not search again.
    prices:closed()
    prices:opened()
    runTimers(timers)
    equal(#sent, requests)
end)

test("a search of the player or a throttled client holds back the own search", function()
    local prices, state, sent, timers, api = fixture()
    prices:opened()
    api.C_AuctionHouse.SendBrowseQuery({})
    runTimers(timers)
    equal(#sent, 0)
    prices:closed()
    state.ready = false
    prices:opened()
    runTimers(timers)
    equal(#sent, 0)
    state.ready = true
    prices:send()
    equal(#sent, 1)
    api.C_AuctionHouse.SendBrowseQuery({})
    equal(prices.search, nil)
    -- The player's results are still read.
    state.rows = { row(2589, 30, 200), row(2589, 28, 5), row(123456, 1, 1) }
    prices:results()
    equal(prices:auction(2589).price, 28)
    equal(prices:auction(2589).quantity, 205)
    equal(prices:auction(123456), nil)
end)

test("a neutral auction house gives no price and starts no search", function()
    local prices, state, sent, timers = fixture()
    state.map = 1446
    prices:opened()
    runTimers(timers)
    state.rows = { row(2589, 30, 200) }
    prices:results()
    equal(#sent, 0)
    equal(prices:auction(2589), nil)
end)

test("closing the auction house ends the search and late callbacks do nothing", function()
    local prices, _, sent, timers = fixture()
    prices:opened()
    prices:closed()
    runTimers(timers)
    equal(#sent, 0)
    prices:opened()
    runTimers(timers)
    equal(#sent, 1)
    runTimers(timers)
    equal(prices.search, nil)
end)

test("a bait price is replaced by the usual one and old prices expire", function()
    local items = {}
    for day = 5, 2, -1 do
        Prices.record(items, 1, 100 + day, 10, NOW - day * DAY)
    end
    Prices.record(items, 1, 20, 1, NOW)
    equal(Prices.expected(items[1], NOW), 104)
    Prices.record(items, 1, 70, 1, NOW)
    equal(Prices.expected(items[1], NOW), 70)
    equal(#items[1].days, 5)
    Prices.record(items, 1, nil, 0, NOW + DAY)
    equal(items[1].q, 0)
    equal(items[1].p, 70)
    Prices.record(items, 2, nil, 0, NOW)
    equal(items[2], nil)
    local prices, state = fixture()
    prices:store().items[2589] = { p = 10, q = 1, t = NOW, days = { "x", { "y", 1 }, {} } }
    equal(prices:auction(2589).price, 10)
    state.now = NOW + 31 * DAY
    equal(prices:auction(2589), nil)
    prices:store().items[2589] = { p = "10", t = {} }
    equal(prices:auction(2589), nil)
end)

test("World of Tools and Auctionator prices are used by age, then by order", function()
    local ages, failing = { [2589] = 0, [2592] = 2 }, false
    local registered
    local prices, _, sent, timers, api = fixture({
        C_GameRules = {
            GetCurrentGameModeRecordID = function()
                return 7
            end,
        },
        WorldOfToolsDB = {
            auctionData = {
                ["100-Horde@7"] = {
                    items = {
                        [2589] = { p = 40, a = 50, at = NOW - 60, n = 9, t = NOW - 60 },
                        [2592] = { p = 70, t = NOW - DAY - 5 },
                        [4306] = { p = "bad", t = NOW },
                        [4338] = 12,
                    },
                },
            },
        },
        Auctionator = {
            API = {
                v1 = {
                    GetAuctionPriceByItemID = function(caller, id)
                        assert(caller == "Viperium" and not failing)
                        return ({ [2589] = 45, [2592] = 60, [4306] = 80 })[id]
                    end,
                    GetAuctionAgeByItemID = function(_, id)
                        return ages[id]
                    end,
                    GetVendorPriceByItemID = function(_, id)
                        return id == 3371 and 20 or nil
                    end,
                    RegisterForDBUpdate = function(_, callback)
                        registered = callback
                    end,
                },
            },
        },
    })
    equal(prices:auction(2589).price, 50)
    equal(prices:auction(2589).source, "worldOfTools")
    equal(prices:auction(2592).price, 70)
    equal(prices:auction(4306).source, "auctionator")
    equal(prices:auction(4338), nil)
    equal(prices:unit(3371).source, "vendor")
    prices:store().items[4306] = { p = 75, q = 4, t = NOW - 10 }
    equal(prices:auction(4306).source, "own")
    -- Their searches are left alone.
    prices:opened()
    runTimers(timers)
    equal(#sent, 0)
    local revision = prices.revision
    registered()
    equal(prices.revision, revision + 1)
    failing = true
    equal(prices:auction(2592).price, 70)
    api.WorldOfToolsDB = { auctionData = "changed" }
    equal(prices:auction(2592), nil)
end)

test("merchant prices count only for unlimited stock paid in money", function()
    local offers = {
        { 3371, { price = 100, stackCount = 5, numAvailable = -1, hasExtendedCost = false } },
        { 3372, { price = 40, stackCount = 1, numAvailable = 3, hasExtendedCost = false } },
        { 8925, { price = 50, stackCount = 1, numAvailable = -1, hasExtendedCost = true } },
        { 999999, { price = 50, stackCount = 1, numAvailable = -1 } },
        -- Route patterns are bought once: limited stock still tells the price.
        { 15725, { price = 12000, stackCount = 1, numAvailable = 1, hasExtendedCost = false } },
        { 15756, { price = 9000, stackCount = 1, numAvailable = 1, hasExtendedCost = true } },
        -- Reputation rewards: one piece, also from limited stock.
        { 19316, { price = 5400, stackCount = 200, numAvailable = 2, hasExtendedCost = false } },
        { 268873, { price = 0, stackCount = 1, numAvailable = -1, hasExtendedCost = true } },
    }
    local prices = fixture({
        GetMerchantNumItems = function()
            return #offers
        end,
        GetMerchantItemID = function(index)
            return offers[index][1]
        end,
        C_MerchantFrame = {
            GetItemInfo = function(index)
                return offers[index][2]
            end,
        },
    })
    prices:merchant()
    equal(prices:vendor(3371), 20)
    -- Limited stock or another currency: the documented price stays.
    equal(prices:store().vendors[3372], nil)
    equal(prices:vendor(3372), 40)
    equal(prices:store().vendors[8925], nil)
    equal(prices:vendor(8925), 500)
    equal(prices:vendor(999999), nil)
    equal(prices:pattern(15725), 12000)
    equal(prices:vendor(15725), nil)
    equal(prices:pattern(15756), nil)
    equal(prices:reward(19316), 27)
    equal(prices:reward(268873), nil)
    equal(prices:store().vendors[19316], nil)
    prices:store().items[3371] = { p = 15, q = 5, t = NOW }
    equal(prices:unit(3371).price, 15)
end)

test("the batch cost counts missing units and says when a price is unknown", function()
    local prices = fixture()
    local store = prices:store()
    store.items[2589] = { p = 30, q = 100, t = NOW - DAY - 1 }
    store.vendors[3371] = 4
    local reagents = { { id = 2589, need = 2, have = 5 }, { id = 3371, need = 1 } }
    local cost = prices:cost(reagents, 10)
    equal(cost.total, 15 * 30 + 10 * 4)
    equal(cost.known, true)
    equal(
        factLines(prices:costFacts(cost)),
        "Da spendere: 4a 90r\nPrezzi d’asta: ieri · letti da Viperium"
    )
    reagents[3] = { id = 765, need = 1 }
    assert(factLines(prices:costFacts(prices:cost(reagents, 10))):find("nella casa d’aste: 1", 1, true))
    equal(factLines(prices:costFacts(prices:cost({ reagents[3] }, 1))), addon.L.priceNone)
    equal(#prices:costFacts(prices:cost({ { id = 765, need = 1, have = 9 } }, 1)), 0)
    equal(prices:money(1234567), "123o 46a")
    equal(prices:money(0), "0r")
end)

test("the cheapest recipe weighs colour, owned materials and full prices", function()
    local prices = fixture()
    local store = prices:store()
    store.items[1] = { p = 100, q = 9, t = NOW }
    store.items[2] = { p = 80, q = 9, t = NOW }
    local function recipe(id, difficulty, item, quantity, gates)
        return {
            id = id,
            name = "R" .. id,
            difficulty = difficulty,
            skillUpConfirmed = true,
            gates = gates or "clear",
            materials = { { quantity = quantity, options = { { id = item } } } },
        }
    end
    local capture = {
        recipes = {
            recipe(10, "optimal", 1, 1),
            recipe(11, "medium", 2, 1),
            recipe(12, "optimal", 3, 1),
            recipe(13, "optimal", 2, 1, "gated"),
        },
    }
    local owned = {}
    local function stock(id)
        return owned[id] or 0
    end
    local best = prices:cheapest(capture, stock)
    equal(best.recipe.id, 10)
    equal(best.cost, 100)
    equal(best.compared, 2)
    equal(best.costs[11], 120)
    owned[2] = 8
    equal(prices:cheapest(capture, stock).recipe.id, 11)
    equal(prices:cheapest({ recipes = { capture.recipes[3] } }, stock), nil)
    equal(prices:cheapest(nil, stock), nil)
end)

-- The owner's case at Leatherworking 205: Home, the guide and the materials
-- each named a different recipe.
local function leather(difficulty)
    local function recipe(id, name, item, thick, silken, colour)
        return {
            id = id,
            name = name,
            item = item,
            difficulty = colour,
            skillUpConfirmed = true,
            gates = "clear",
            materials = {
                { quantity = thick, options = { { id = 4304 } } },
                { quantity = silken, options = { { id = 4291 } } },
            },
        }
    end
    return {
        rank = 205,
        maximum = 225,
        recipes = { recipe(10507, "Nightscape Headband", 8176, 5, 2, difficulty or "medium") },
    },
        recipe(10548, "Nightscape Pants", 8193, 14, 4, "optimal")
end

local function leatherPrices(prices)
    prices:store().items = { [4304] = { p = 500, q = 900, t = NOW }, [4291] = { p = 400, q = 900, t = NOW } }
end

local function none()
    return 0
end

test("one recipe is recommended: the guide's, or a learned one that costs less", function()
    local Choice = addon.ProfessionChoice
    local prices = fixture()
    local skill = { id = 165, name = "Conciatura", rank = 205, maximum = 225 }
    local capture, pants = leather()
    -- No prices: the guide's recipe, still to learn.
    prices:store().items = {}
    local route = Choice.leatherworking(prices, skill, "Horde", capture, none)
    local choice
    equal(route.recipe.id, 10548)
    equal(route.advised, nil)
    leatherPrices(prices)
    route, choice = Choice.leatherworking(prices, skill, "Horde", capture, none)
    equal(route.recipe.id, 10507)
    equal(route.advised, true)
    equal(route.recipe.source, "known")
    equal(route.materials[1][2], 5)
    assert(choice.cost < choice.guideCost)
    assert(reason(prices, choice):find("Nightscape Pants", 1, true))
    -- The catalogue band is not changed by the swap.
    equal(addon.RewardRecipeMaterials.leatherworkingRoute(skill, "Horde").recipe.id, 10548)
    -- A reading of another rank no longer counts.
    capture.rank = 204
    equal(Choice.leatherworking(prices, skill, "Horde", capture, none).recipe.id, 10548)
    -- Any saving counts; at the same cost the guide keeps its place.
    capture.rank = 205
    capture.recipes[2] = pants
    capture.recipes[1].materials[1].quantity, capture.recipes[1].materials[2].quantity = 14, 3
    capture.recipes[1].difficulty = "optimal"
    equal(Choice.leatherworking(prices, skill, "Horde", capture, none).recipe.id, 10507)
    capture.recipes[1].materials[2].quantity = 4
    route, choice = Choice.leatherworking(prices, skill, "Horde", capture, none)
    equal(route.recipe.id, 10548)
    -- The page names no rival when the guide's recipe is the choice.
    assert(not reason(prices, choice):find("Scelta", 1, true))
end)

-- The owner's character: Leatherworking 205, level 50, with a bag count of
-- Thick Leather and the levels its crafts ask for.
local function leatherCore(prices, thick, levels)
    local skill = { id = 165, name = "Conciatura", rank = 205, maximum = 225 }
    local skinning = { id = 393, name = "Skinning", rank = 283, maximum = 300 }
    local capture = leather()
    local platform = prices.platform
    platform.api.C_Item = {
        GetItemInfo = function(id)
            return "Item " .. id, nil, 1, 40, levels[id] or 0
        end,
    }
    local bags = {
        complete = true,
        observedAt = NOW,
        containers = {
            [0] = { slots = { [1] = { id = 4304, count = thick }, [2] = { id = 4291, count = 40 } } },
        },
    }
    local record = { farmInventory = { bags = bags } }
    return {
        character = "A",
        prices = prices,
        platform = platform,
        private = {
            record = function()
                return record
            end,
        },
        profiles = {
            localProfile = function()
                return { professions = { values = { skill, skinning } }, recipes = {} }
            end,
        },
        activities = {
            professionCaptures = function()
                return { [165] = capture }
            end,
        },
    }
end

test("Home knows when the guide's current step is gathering, and what suits the level", function()
    local prices = fixture()
    leatherPrices(prices)
    local Step = addon.ProfessionStep
    -- Leather short: the step is gathering, with the material as its picture.
    local gather = Step.read(leatherCore(prices, 18, { [8176] = 41 }), 165, 50)
    -- Everything in the bags: any other step carries no name of an item.
    local craft = Step.read(leatherCore(prices, 100, { [8176] = 41 }), 165, 50)
    local high = Step.read(leatherCore(prices, 100, { [8176] = 51 }), 165, 50)
    local kit = Step.read(leatherCore(prices, 100, {}), 165, 50)
    -- An item the client has not loaded yet hides nothing.
    local core = leatherCore(prices, 18, {})
    core.platform.api.C_Item.GetItemInfo = function() end
    local unknown = Step.read(core, 165, 50)
    equal(gather.kind, "gather")
    equal(gather.item, 4304)
    assert(gather.text:find("^Raccogli "), gather.text)
    equal(gather.unusable, false)
    equal(craft.kind, "next")
    equal(craft.text, nil)
    equal(craft.crafted, 8176)
    equal(craft.unusable, false)
    equal(high.unusable, true)
    equal(kit.unusable, false)
    equal(unknown.unusable, false)
end)

test("the guided batch plans the chosen recipe in short lots", function()
    local prices = fixture()
    leatherPrices(prices)
    local skill = { id = 165, name = "Conciatura", rank = 205, maximum = 225 }
    local capture = leather()
    local route = addon.ProfessionChoice.leatherworking(prices, skill, "Horde", capture, none)
    local record = {
        farmInventory = {
            bags = {
                complete = true,
                observedAt = NOW,
                containers = { [0] = { slots = { [1] = { id = 4304, count = 18 } } } },
            },
        },
    }
    local coverage = addon.FarmLeatherworkingSlice.coverage(
        skill,
        "Horde",
        50,
        { capture = capture, record = record, route = route }
    )
    local current = coverage.current
    equal(current.recipe, 10507)
    -- Five yellow points take about 7.5 crafts.
    equal(current.craftCount, 8)
    equal(current.lotOnly, nil)
    equal(current.target, 210)
    equal(current.materials[1].id, 4304)
    equal(current.materials[1].total, 40)
    equal(current.materials[1].inBags, 18)
    -- The step worked out comes first, then the documented ones.
    equal(coverage.bands[1].recipe.id, 10507)
    equal(coverage.bands[1].target, 210)
    equal(coverage.bands[2].from, 210)
    equal(coverage.bands[2].recipe.id, 10548)
end)

local function known(id, colour, materials, gates, requirements)
    local slots = {}
    for index, entry in ipairs(materials) do
        slots[index] = { quantity = entry[2], options = { { id = entry[1] } } }
    end
    return {
        id = id,
        name = "R" .. id,
        difficulty = colour,
        skillUpConfirmed = true,
        gates = gates or "clear",
        requirementObservation = requirements and { listKnown = true, values = requirements },
        materials = slots,
    }
end

test("supplies cost what a merchant asks, also before the first visit", function()
    local prices = fixture()
    prices:store().items[4291] = { p = 3000, q = 5, t = NOW }
    equal(prices:unit(4291).price, 500)
    equal(prices:unit(4291).source, "vendor")
    prices:store().vendors[4291] = 450
    equal(prices:unit(4291).price, 450)
end)

-- 26 December 2026: from "Crea 5 Nightscape Pants" to "Impara Wild Leather
-- Boots" after three of them, as every craft had used some of the leather.
test("a step that was started is finished before another recipe is advised", function()
    local Choice = addon.ProfessionChoice
    local prices = fixture()
    local record = {}
    prices.core.private = {
        record = function()
            return record
        end,
    }
    local skill = { id = 165, rank = 210, maximum = 225 }
    local first, second = known(11, "optimal", { { 1, 10 } }), known(12, "optimal", { { 2, 10 } })
    first.grey, second.grey = 260, 260
    local capture = { rank = 210, maximum = 225, recipes = { first, second } }
    local owned = { [1] = 50 }
    local function ask()
        capture.rank = skill.rank
        return Choice.compare(prices, skill, capture, nil, function(id)
            return owned[id] or 0
        end, false, true)
    end
    prices:store().items = { [1] = { p = 100, q = 999, t = NOW }, [2] = { p = 60, q = 999, t = NOW } }
    local choice = ask()
    equal(choice.recipe.id, 11)
    equal(choice.held, false)
    equal(choice.steps[1].to, 215)
    -- Three crafts later the other one costs less for the next five points.
    skill.rank, owned[1] = 213, 20
    choice = ask()
    equal(choice.recipe.id, 11)
    equal(choice.held, true)
    equal(choice.steps[1].to, 215)
    equal(choice.steps[1].crafts, 2)
    assert(reason(prices, choice):find("Passo iniziato", 1, true))
    -- The step is over: the choice is free again.
    skill.rank, owned[1] = 215, 0
    choice = ask()
    equal(choice.recipe.id, 12)
    equal(choice.held, false)
    equal(record.professionSteps[165].id, 12)
    -- Nothing crafted and nothing in the bags: a better price still counts.
    prices:store().items[1].p = 10
    equal(ask().recipe.id, 11)
    -- Not a recipe that cannot be made any more.
    skill.rank = 216
    capture.recipes = { second }
    equal(ask().recipe.id, 12)
    -- A damaged saved step is no step.
    record.professionSteps[165] = { id = "x", from = 1, to = 900 }
    capture.recipes = { first, second }
    equal(ask().recipe.id, 11)
end)

-- 29 December 2026: "Crea 10" trousers, and another recipe after six or seven of
-- them, as luck had already given all the points the number aimed at.
test("the advice changes only once the advised number of crafts is made", function()
    local Choice = addon.ProfessionChoice
    -- Leatherworking 240 to 255, where the owner saw it. `lucky` says whether a
    -- craft gives a point; `disturb` is what else happens after each craft.
    local function run(lucky, disturb)
        local prices, record = fixture(), {}
        prices.core.private = {
            record = function()
                return record
            end,
        }
        prices:store().items = { [1] = { p = 100, q = 9999, t = NOW }, [2] = { p = 300, q = 9999, t = NOW } }
        local skill = { id = 165, rank = 240, maximum = 300 }
        local first, second = known(11, "medium", { { 1, 10 } }), known(12, "optimal", { { 2, 10 } })
        first.grey, second.grey = 275, 300
        local world = { prices = prices, skill = skill, first = first, second = second, owned = {} }
        world.capture = { rank = 240, maximum = 300, recipes = { first, second } }
        local function ask()
            world.capture.rank = skill.rank
            return Choice.compare(prices, skill, world.capture, nil, function(id)
                return world.owned[id] or 0
            end, false, true)
        end
        local choice = ask()
        equal(choice.recipe.id, 11)
        local count = math.ceil(choice.steps[1].crafts)
        assert(count > 5, "a yellow recipe takes more crafts than points")
        world.owned[1] = count * 10
        for made = 1, count do
            Choice.crafted(prices, 99)
            Choice.crafted(prices, 11)
            world.owned[1] = world.owned[1] - 10
            if lucky(made) then
                skill.rank = skill.rank + 1
            end
            if disturb then
                disturb(world, made)
            end
            choice = ask()
            if made < count then
                equal(choice.recipe.id, 11)
                equal(math.ceil(choice.steps[1].crafts), count - made)
            end
        end
        return choice, skill, record, count
    end
    local function always()
        return true
    end
    local choice, skill, record, count = run(always)
    equal(skill.rank, 240 + count)
    equal(record.professionSteps[165].made, 0)
    equal(choice.held, false)
    -- Without luck the number ends all the same, then a new one is given.
    choice, skill, record = run(function()
        return false
    end)
    equal(skill.rank, 240)
    equal(choice.underWay, nil)
    equal(record.professionSteps[165].made, 0)
    -- A cheaper recipe, a green one, a price that is missing.
    run(always, function(world)
        world.prices:store().items[2].p = 1
        world.prices:changed()
    end)
    run(always, function(world)
        world.first.difficulty = "easy"
    end)
    run(always, function(world, made)
        world.prices:store().items[1] = made % 2 == 0 and { p = 100, q = 9999, t = NOW } or nil
        world.prices:changed()
    end)
end)

test("no more crafts than needed are advised where the points stop", function()
    local Choice = addon.ProfessionChoice
    local prices = fixture()
    prices:store().items = { [1] = { p = 100, q = 9999, t = NOW } }
    local recipe = known(11, "medium", { { 1, 10 } })
    recipe.grey = 260
    local capture = { rank = 222, maximum = 225, recipes = { recipe } }
    local choice = Choice.compare(prices, { id = 165, rank = 222, maximum = 225 }, capture, nil, function()
        return 0
    end, false, true)
    equal(choice.steps[1].to, 225)
    equal(choice.steps[1].crafts, 3)
end)

test("the running addon keeps a comparison until something it used changes", function()
    local Choice = addon.ProfessionChoice
    local prices = fixture()
    prices.core.slices = {}
    prices:store().items = { [1] = { p = 100, q = 999, t = NOW }, [2] = { p = 60, q = 999, t = NOW } }
    local skill = { id = 165, rank = 210, maximum = 225 }
    local capture = { rank = 210, maximum = 225, recipes = { known(11, "optimal", { { 1, 10 } }) } }
    local owned = {}
    local function ask()
        return Choice.compare(prices, skill, capture, nil, function(id)
            return owned[id] or 0
        end, false, true)
    end
    local before = Choice.computed
    local choice = ask()
    equal(choice.cost, 1000)
    owned[99] = 5
    equal(ask(), choice)
    equal(Choice.computed, before + 1)
    owned[1] = 10
    equal(ask().cost, 800)
    prices:store().items[1].p = 200
    prices:changed()
    equal(ask().cost, 1600)
    equal(Choice.computed, before + 3)
end)

test("the running addon counts an item once for each change of the bags", function()
    local owned, bank, asked = { [1] = 10 }, {}, { bags = 0, all = 0 }
    local prices, state = fixture({
        C_Item = {
            GetItemCount = function(id, withBank)
                asked[withBank and "all" or "bags"] = asked[withBank and "all" or "bags"] + 1
                return (owned[id] or 0) + (withBank and bank[id] or 0)
            end,
        },
    })
    local Choice = addon.ProfessionChoice
    prices.core.slices, prices.core.upgrades = {}, { bagRevision = 1 }
    prices:store().items = { [1] = { p = 100, q = 999, t = NOW }, [2] = { p = 60, q = 999, t = NOW } }
    local skill = { id = 165, rank = 210, maximum = 225 }
    local capture = {
        rank = 210,
        maximum = 225,
        recipes = { known(11, "optimal", { { 1, 10 } }), known(12, "optimal", { { 2, 20 } }) },
    }
    local function ask()
        asked.bags, asked.all = 0, 0
        return Choice.compare(prices, skill, capture, nil, Choice.bagStock(prices.platform), false, true)
    end
    local choice, before = ask(), Choice.computed
    equal(choice.recipe.id, 11)
    -- The bags are asked only for what is somewhere, the rest is asked once.
    equal(asked.bags, 1)
    assert(asked.all > 1)
    -- Nothing changed: nobody counts again.
    equal(ask(), choice)
    equal(asked.all, 0)
    -- Something else was looted: the items are counted, the answer stays.
    prices.core.upgrades.bagRevision = 2
    equal(ask(), choice)
    assert(asked.all > 1)
    equal(ask(), choice)
    equal(asked.all, 0)
    -- The bank changes without that signal: a moment later it counts too.
    bank[2] = 300
    equal(ask(), choice)
    state.now = NOW + 2
    equal(ask().recipe.id, 12)
    equal(Choice.computed, before + 1)
end)

test("professions that work at an anvil are compared too, a missing tool is not", function()
    local prices = fixture()
    prices:store().items = {
        [2840] = { p = 10, q = 99, t = NOW },
        [2841] = { p = 100, q = 99, t = NOW },
    }
    local anvil = { { category = 0, name = "Anvil", met = false } }
    local skill = { id = 164, name = "Blacksmithing", rank = 80, maximum = 150 }
    local step = addon.ProfessionRoutes.step(skill, "Horde")
    equal(step.recipe.id, 2668)
    local capture =
        { rank = 80, maximum = 150, recipes = { known(11, "medium", { { 2840, 6 } }, "gated", anvil) } }
    local route = addon.ProfessionChoice.routeStep(prices, skill, step, capture, none)
    equal(route.recipe.id, 11)
    capture.recipes[1].requirementObservation.values[1] = { category = 1, name = "Hammer", met = false }
    equal(addon.ProfessionChoice.routeStep(prices, skill, step, capture, none).recipe.id, 2668)
end)

test("every recipe counts, owned materials once, and what costs less to make is made", function()
    local prices = fixture()
    prices:store().items = {
        [1] = { p = 100, q = 99, t = NOW },
        [2] = { p = 10, q = 99, t = NOW },
        [3] = { p = 50, q = 99, t = NOW },
    }
    local recipes = {}
    for id = 1, 70 do
        recipes[id] = known(100 + id, "optimal", { { 1, 2 } })
    end
    recipes[71] = known(171, "optimal", { { 1, 1 } })
    equal(prices:cheapest({ recipes = recipes }, none).recipe.id, 171)
    -- Item 4 has no price: three of item 2 make it.
    local makes = { [4] = { quantity = 1, materials = { { 2, 3 } } } }
    recipes = { known(1, "optimal", { { 3, 1 } }), known(2, "optimal", { { 4, 1 } }) }
    equal(prices:cheapest({ recipes = recipes }, none).recipe.id, 1)
    local best = prices:cheapest({ recipes = recipes }, none, { makes = makes })
    equal(best.recipe.id, 2)
    equal(best.cost, 30)
    -- Five owned units cover five of the ten needed by the two slots.
    local total = prices:spend({ { 1, 1 }, { 1, 1 } }, 5, function()
        return 5
    end)
    equal(total, 500)
    -- A loop between two recipes ends.
    makes = {
        [5] = { quantity = 1, materials = { { 6, 1 } } },
        [6] = { quantity = 1, materials = { { 5, 1 } } },
    }
    local _, priced = prices:spend({ { 5, 1 } }, 1, none, makes)
    equal(priced, false)
end)

test("the guide's recipe steps aside when it is grey or surely dearer", function()
    local prices = fixture()
    local Choice = addon.ProfessionChoice
    prices:store().items = { [1] = { p = 100, q = 9, t = NOW }, [2] = { p = 300, q = 9, t = NOW } }
    local skill = { id = 165, rank = 205, maximum = 225 }
    local capture = { rank = 205, maximum = 225, recipes = { known(11, "optimal", { { 1, 1 } }) } }
    local guide = { id = 10, name = "Guide", materials = { { 2, 1 }, { 999, 1 } } }
    local choice = Choice.compare(prices, skill, capture, guide, none)
    equal(choice.recipe.id, 11)
    equal(choice.guideCost, nil)
    assert(reason(prices, choice):find(addon.L.priceSkippedOne, 1, true))
    -- What can be worked out wins over a guide's recipe without a price.
    guide.materials[1][1] = 1
    equal(Choice.compare(prices, skill, capture, guide, none).recipe.id, 11)
    prices.core.profiles = {
        localProfile = function()
            return { recipes = { [165] = { values = { [10] = { name = "Guide" } } } } }
        end,
    }
    choice = Choice.compare(prices, skill, capture, guide, none)
    equal(choice.recipe.id, 11)
    equal(choice.guideDone, true)
end)

test("materials in the bank are not bought again", function()
    local prices = fixture({
        GetItemCount = function(id, bank)
            return bank and id == 2 and 50 or 0
        end,
    })
    prices:store().items = { [1] = { p = 100, q = 9, t = NOW }, [2] = { p = 300, q = 9, t = NOW } }
    local capture = {
        rank = 205,
        maximum = 225,
        recipes = { known(11, "optimal", { { 1, 1 } }), known(12, "optimal", { { 2, 1 } }) },
    }
    local choice = addon.ProfessionChoice.compare(
        prices,
        { id = 165, rank = 205, maximum = 225 },
        capture,
        { id = 11, name = "R11" },
        none
    )
    equal(choice.recipe.id, 12)
    equal(choice.cost, 0)
end)

-- The owner's screenshots: Leatherworking 210, 21 Thick Leather of 210, 99
-- Heavy Leather, six of which make one Thick Leather.
local function pantsBatch(prices, bags, recipes, reagents)
    local function saved(item, materials)
        return {
            name = "R" .. item,
            output = {
                item = item,
                minimum = 1,
                maximum = 1,
                materials = known(1, "easy", materials).materials,
            },
        }
    end
    local values = { [20650] = saved(4304, { { 4234, 6 } }) }
    for id, entry in pairs(recipes or {}) do
        values[id] = saved(entry[1], entry[2])
    end
    prices.core.character = "A"
    prices.core.profiles = {
        localProfile = function(_, guid)
            return guid == "A" and { recipes = { [165] = { values = values } } } or nil
        end,
    }
    local slots = {}
    for id, count in pairs(bags) do
        slots[#slots + 1] = { id = id, count = count }
    end
    local skill = { id = 165, rank = 210, maximum = 300 }
    local pants = known(10548, "optimal", reagents or { { 4304, 14 }, { 4291, 4 } })
    local route
    if reagents then
        route = addon.RewardRecipeMaterials.leatherworkingRoute(skill, "Horde")
        route.advised, route.target, route.lot, route.firstYellow = true, 225, 15, 230
        route.materials = reagents
    end
    local coverage = addon.FarmLeatherworkingSlice.coverage(skill, "Horde", 50, {
        route = route,
        capture = { rank = 210, maximum = 300, recipes = { pants } },
        record = {
            farmInventory = {
                bags = { complete = true, observedAt = NOW, containers = { [0] = { slots = slots } } },
            },
        },
        conversion = addon.ProfessionChoice.conversion(prices, 165),
    })
    if reagents then
        return nil, nil, coverage.current
    end
    local entry = coverage.current.materials[1]
    equal(entry.id, 4304)
    equal(entry.total, 210)
    local converts = {}
    for _, action in ipairs(entry.actions) do
        if action.kind == "convert" then
            converts[#converts + 1] = action
        end
    end
    return entry, converts, coverage.current
end

test("owned leather is converted for the batch when that saves money", function()
    local prices = fixture()
    local items = { [4304] = { p = 493, q = 900, t = NOW }, [4234] = { p = 80, q = 900, t = NOW } }
    prices:store().items = items
    local entry, converts, current = pantsBatch(prices, { [4304] = 21, [4234] = 99 })
    equal(#converts, 1)
    equal(converts[1].quantity, 16)
    equal(converts[1].consumed, 96)
    equal(converts[1].input, 4234)
    equal(entry.missing, 173)
    equal(addon.RewardRecipeMaterialsView.currentAction(current).kind, "convert")
    -- Six Heavy Leather sold for more than a Thick Leather costs.
    items[4234].p = 100
    entry, converts = pantsBatch(prices, { [4304] = 21, [4234] = 99 })
    equal(#converts, 0)
    equal(entry.missing, 189)
    equal(entry.refused.quantity, 16)
    -- Without a price nothing can be refused.
    items[4234] = nil
    entry, converts = pantsBatch(prices, { [4304] = 21, [4234] = 99 })
    equal(#converts, 1)
    equal(entry.missing, 173)
end)

-- The owner's Wild Leather Boots at 223: Cured Thick Hide (8172) is made of a
-- Thick Hide (8169) and a Deeprock Salt (8150). One hide in the bags, no salt.
test("a material is made with what is owned, buying only what lacks for it", function()
    local prices = fixture()
    local items = {
        [4304] = { p = 100, q = 900, t = NOW },
        [8172] = { p = 1300, q = 900, t = NOW },
        [8169] = { p = 1000, q = 900, t = NOW },
        [8150] = { p = 200, q = 900, t = NOW },
    }
    prices:store().items = items
    local cured = { [10482] = { 8172, { { 8169, 1 }, { 8150, 1 } } } }
    local wanted = { { 8172, 2 } }
    local function boots(bags)
        local _, _, current = pantsBatch(prices, bags, cured, wanted)
        local rows = {}
        for _, entry in ipairs(current.materials) do
            rows[entry.id] = entry
        end
        return rows, addon.RewardRecipeMaterialsView.currentAction(current)
    end
    local all = 2 * 15
    local rows, action = boots({ [8169] = 1 })
    local material
    equal(rows[8172].missing, all - 1)
    equal(rows[8150].missing, 1)
    equal(rows[8150].makes.item, 8172)
    equal(rows[8169].missing, nil)
    equal(action.kind, "purchase")
    -- With both in the bags the hide is cured; the others are bought.
    rows, action = boots({ [8169] = 1, [8150] = 1 })
    equal(action.kind, "convert")
    equal(rows[8172].missing, all - 1)
    equal(rows[8150], nil)
    -- Hides that nobody has to buy, in the bank the addon has not read yet.
    local bank = { [8169] = 3 }
    prices.platform.api.C_Item = {
        GetItemCount = function(id, withBank)
            return withBank and bank[id] or 0
        end,
    }
    rows = boots({})
    equal(rows[8169].actions[1].kind, "withdraw")
    equal(rows[8169].actions[1].quantity, 3)
    equal(rows[8150].missing, 3)
    equal(rows[8172].missing, all - 3)
    bank[8169] = nil
    -- A salt without a price may not be on sale: the guide never waits for it.
    items[8150] = nil
    rows, action, material = boots({ [8169] = 1 })
    equal(rows[8150], nil)
    equal(rows[8172].missing, all)
    equal(rows[8172].lacking[1].id, 8150)
    equal(action.kind, "purchase")
    equal(material.id, 8172)
    -- Raw hides and salt for much less than the cured ones: all are made.
    items[8150], items[8169].p = { p = 100, q = 900, t = NOW }, 500
    rows = boots({ [8169] = 1, [8150] = 1 })
    equal(rows[8172].missing, nil)
    equal(rows[8169].missing, all - 1)
    equal(rows[8169].inBags, 1)
    equal(rows[8150].missing, all - 1)
    -- Everything in the bags: all of them are cured at once.
    action = select(2, boots({ [8169] = all, [8150] = all }))
    equal(action.kind, "convert")
    equal(action.quantity, all)
    -- The owner's auction house: 6s 13c and 2s 50c against 12s 99c.
    items[8172].p, items[8169].p, items[8150].p = 1299, 613, 250
    rows, action, material = boots({ [8169] = 1, [8150] = 1, [8172] = 1 })
    equal(rows[8172].missing, nil)
    equal(rows[8169].missing, all - 2)
    equal(action.kind, "purchase")
    assert(material.makes and material.makes.quantity == all - 1)
    -- Too few on sale: only what they are enough for.
    items[8150].q = 5
    rows = boots({})
    equal(rows[8150].missing, 5)
    equal(rows[8172].missing, all - 5)
    items[8150].q = 900
    -- Bought in part, then the cured ones become as cheap: it is finished.
    items[8172].p = 900
    rows = boots({ [8169] = all })
    equal(rows[8172].missing, nil)
    equal(rows[8150].missing, all)
    items[8172].p = 1300
    -- The page of the other professions counts the same way.
    items[8169].p, items[8150].p = 1200, 200
    local makes = Prices.makes(165, prices.core.profiles:localProfile("A").recipes[165].values)
    local plan = prices:plan(wanted, 15, function(id)
        return id == 8169 and 1 or 0
    end, makes)
    equal(plan.used[8169], 1)
    equal(plan.made[1].quantity, 1)
    equal(#plan.missing, 2)
    local total = prices:spend(wanted, 15, function(id)
        return id == 8169 and 1 or 0
    end, makes)
    equal(total, (all - 1) * 1300 + 200)
end)

test("conversions go through several steps and spare what later steps need", function()
    local prices = fixture()
    prices:store().items = {
        [4304] = { p = 1000, q = 900, t = NOW },
        [4234] = { p = 100, q = 900, t = NOW },
        [2319] = { p = 10, q = 900, t = NOW },
    }
    local medium = { [20649] = { 4234, { { 2319, 5 } } } }
    -- 10 Heavy + 14 from 70 Medium = 24, so 4 Thick; no Medium beyond that.
    local entry, converts = pantsBatch(prices, { [4304] = 21, [4234] = 10, [2319] = 74 }, medium)
    equal(#converts, 2)
    equal(converts[1].item, 4234)
    equal(converts[1].quantity, 14)
    equal(converts[1].consumed, 70)
    equal(converts[2].item, 4304)
    equal(converts[2].quantity, 4)
    equal(entry.missing, 185)
    -- Rugged Leather belongs to the next steps of the guide.
    prices:store().items[8170] = { p = 1, q = 900, t = NOW }
    entry, converts = pantsBatch(
        prices,
        { [4304] = 21, [8170] = 60 },
        { [20650] = { 4304, { { 8170, 1 } } } }
    )
    equal(#converts, 0)
    equal(entry.missing, 189)
end)

-- Sell prices as the merchant shows them; nil = the client has not loaded it.
local function sells(prices, values)
    prices.platform.api.C_Item = {
        GetItemInfo = function(id)
            if values[id] then
                return "Item " .. id, nil, 1, 1, 0, nil, nil, 1, nil, nil, values[id]
            end
        end,
        RequestLoadItemDataByID = function() end,
    }
end

test("resale takes the better of merchant and auction, a few pieces only", function()
    local prices = fixture()
    local items = { [50] = { p = 1000, q = 2, t = NOW } }
    prices:store().items = items
    sells(prices, { [50] = 100 })
    local resale = prices:resale(50, 10, 0, 100000)
    equal(resale.auction, 3)
    equal(resale.total, 3 * 950 + 7 * 100)
    equal(resale.vendor, true)
    -- Two are still unsold: one more counts. None beyond that.
    equal(prices:resale(50, 10, 2, 100000).total, 950 + 9 * 100)
    equal(prices:resale(50, 10, 9, 100000).total, 1000)
    -- An absurd listing is worth what the materials cost, no more.
    equal(prices:resale(50, 10, 0, 600).total, 600 + 7 * 100)
    -- A busy market takes more; an old or empty one nothing.
    items[50].q = 80
    equal(prices:resale(50, 10, 0, 100000).auction, 8)
    items[50].q = 0
    equal(prices:resale(50, 10, 0, 100000).total, 1000)
    items[50].q, items[50].t = 5, NOW - 8 * DAY
    equal(prices:resale(50, 10, 0, 100000).total, 1000)
    -- An item still loading counts nothing, and its arrival asks for a redraw.
    sells(prices, {})
    equal(prices:resale(51, 10, 0, 100).total, 0)
    local revision = prices.revision
    prices:itemChanged(52)
    equal(prices.revision, revision)
    prices:itemChanged(51)
    equal(prices.revision, revision + 1)
end)

test("the resale can change the recipe, and the page says where it comes from", function()
    local prices = fixture()
    local Choice = addon.ProfessionChoice
    prices:store().items = { [1] = { p = 100, q = 99, t = NOW }, [2] = { p = 300, q = 99, t = NOW } }
    local skill = { id = 165, rank = 205, maximum = 225 }
    local cheap, dear = known(11, "optimal", { { 1, 1 } }), known(12, "optimal", { { 2, 1 } })
    cheap.item, dear.item = 61, 62
    local capture = { rank = 205, maximum = 225, recipes = { cheap, dear } }
    local guide = { id = 11, name = "R11" }
    sells(prices, { [61] = 10, [62] = 20 })
    local choice = Choice.compare(prices, skill, capture, guide, none)
    equal(choice.recipe, nil)
    equal(choice.cost, 90)
    sells(prices, { [61] = 10, [62] = 250 })
    choice = Choice.compare(prices, skill, capture, guide, none)
    equal(choice.recipe.id, 12)
    equal(choice.cost, 50)
    local line = reason(prices, choice)
    assert(line:find("Vendita: 2a 50r a punto · vendendoli al mercante", 1, true), line)
    sells(prices, { [61] = 10, [62] = 350 })
    choice = Choice.compare(prices, skill, capture, guide, none)
    equal(choice.cost, -50)
    line = reason(prices, choice)
    assert(line:find("A punto: guadagni 50r · vendita già contata", 1, true), line)
    -- The guide's recipe, not learned: its product is read from the client, and
    -- without one neither side counts the resale.
    guide = { id = 10, name = "Guide", materials = { { 1, 2 } } }
    choice = Choice.compare(prices, skill, capture, guide, none)
    equal(choice.recipe.id, 11)
    equal(choice.guideCost, 200)
    equal(choice.cost, 100)
    equal(choice.resale, nil)
    guide.item = 63
    sells(prices, { [61] = 10, [62] = 350, [63] = 260 })
    choice = Choice.compare(prices, skill, capture, guide, none)
    equal(choice.recipe, nil)
    equal(choice.guideCost, -60)
    assert(reason(prices, choice):find("2a 60r a punto", 1, true))
end)

-- The owner's screenshot at Leatherworking 210: Tunic and Headband green,
-- Pants orange, 35 Thick Leather and 10 Silken Thread. The prices of the leather
-- come from the screenshots, those the merchant pays are examples.
test("a green recipe never wins on what its many crafts sell for", function()
    local prices = fixture()
    prices:store().items = { [4304] = { p = 493, q = 900, t = NOW } }
    prices:store().vendors[4291] = 450
    sells(prices, { [8175] = 5000, [8176] = 3500, [8193] = 6500 })
    local function stock(id)
        return id == 4304 and 35 or id == 4291 and 10 or 0
    end
    local tunic = known(10499, "easy", { { 4304, 7 }, { 4291, 2 } })
    local headband = known(10507, "easy", { { 4304, 5 }, { 4291, 2 } })
    local pants = known(10548, "optimal", { { 4304, 14 }, { 4291, 4 } })
    tunic.item, headband.item, pants.item = 8175, 8176, 8193
    local skill = { id = 165, rank = 210, maximum = 300 }
    local capture = { rank = 210, maximum = 300, recipes = { tunic, headband, pants } }
    local best = prices:cheapest(capture, stock)
    -- Twenty tunics bring in more than five pants: this is what misled it.
    assert(best.costs[10499] < best.costs[10548])
    equal(best.recipe.id, 10548)
    local route = addon.ProfessionChoice.leatherworking(prices, skill, "Horde", capture, stock)
    equal(route.recipe.id, 10548)
    -- The guide's recipe, with the crafts worked out here.
    equal(route.target, 215)
    equal(route.lot, 5)
    -- Not learned yet, the guide's orange recipe still comes before a green one.
    capture.recipes[3] = nil
    equal(addon.ProfessionChoice.leatherworking(prices, skill, "Horde", capture, stock).recipe.id, 10548)
    -- With green ones only, the better of them.
    equal(prices:cheapest(capture, stock).recipe.id, 10499)
end)

test("a yellow recipe wins when it costs less, not when it only sells more", function()
    local prices = fixture()
    prices:store().items = { [1] = { p = 100, q = 9, t = NOW }, [2] = { p = 300, q = 9, t = NOW } }
    local yellow, orange = known(11, "medium", { { 1, 1 } }), known(12, "optimal", { { 2, 1 } })
    yellow.item, orange.item = 61, 62
    local capture = { rank = 205, maximum = 225, recipes = { yellow, orange } }
    sells(prices, { [61] = 0, [62] = 0 })
    equal(prices:cheapest(capture, none).recipe.id, 11)
    sells(prices, { [61] = 400, [62] = 310 })
    local best = prices:cheapest(capture, none)
    assert(best.costs[11] < best.costs[12] and best.costs[12] < 0)
    equal(best.recipe.id, 12)
end)

test("the chance falls in a line from the yellow to the grey rank", function()
    local function near(actual, expected)
        assert(math.abs(actual - expected) < 0.001, ("%s ~= %s"):format(actual, expected))
    end
    -- Seen in the game: Embossed Leather Gloves, 93% at 72, 90% at 73, 87% at 74.
    local gloves = { id = 3756, difficulty = "medium" }
    near(1 / Prices.crafts(gloves, 72, 1), 28 / 30)
    near(1 / Prices.crafts(gloves, 73, 1), 27 / 30)
    near(Prices.crafts(gloves, 72, 3), 30 / 28 + 30 / 27 + 30 / 26)
    -- Orange turning yellow inside the lot.
    near(Prices.crafts({ id = 3756, difficulty = "optimal" }, 68, 3), 3)
    near(Prices.crafts({ id = 3756, difficulty = "optimal" }, 69, 3), 2 + 30 / 29)
    -- Only the grey rank known: the colour bounds the yellow one.
    local crafts = Prices.crafts({ id = 1, difficulty = "medium", grey = 220 }, 200, 1)
    near(crafts, 1.5)
    crafts = Prices.crafts({ id = 1, difficulty = "easy", grey = 220 }, 210, 1)
    near(crafts, 3)
    -- Grey after two more points: no promise beyond them.
    local _, reached = Prices.crafts({ id = 1, difficulty = "easy", grey = 212 }, 210, 5)
    equal(reached, 2)
    -- A grey rank that contradicts the colour is ignored.
    near(Prices.crafts({ id = 1, difficulty = "medium", grey = 150 }, 200, 5), 7.5)
    near(Prices.crafts({ id = 1, difficulty = "optimal", gains = 2 }, 200, 5), 2.5)
end)

-- A client that describes recipes not learned yet: { [spell] = { item,
-- materials, requirements } }, for a character that knows only `known`.
local function learner(skill, described, saved, extra)
    local api = {
        C_TradeSkillUI = {
            GetRecipeInfo = function(id)
                return described[id] and { name = "R" .. id, learned = false } or nil
            end,
            GetRecipeSchematic = function(id)
                local entry = described[id]
                if not entry then
                    return nil
                end
                local slots = {}
                for index, reagent in ipairs(entry[2]) do
                    slots[index] = {
                        required = true,
                        quantityRequired = reagent[2],
                        reagents = { { itemID = reagent[1] } },
                    }
                end
                return {
                    recipeID = id,
                    quantityMin = 1,
                    quantityMax = 1,
                    outputItemID = entry[1],
                    reagentSlotSchematics = slots,
                }
            end,
            GetRecipeRequirements = function(id)
                return described[id] and described[id][3] or {}
            end,
        },
    }
    for key, value in pairs(extra or {}) do
        api[key] = value
    end
    local prices, state = fixture(api)
    local values = {}
    for _, id in ipairs(saved) do
        values[id] = { name = "R" .. id }
    end
    local profile = { recipes = { [skill] = { values = values } } }
    prices.core.character = "A"
    prices.core.profiles = {
        -- As MemberProfiles: without the character there is no profile.
        localProfile = function(_, guid)
            return guid == "A" and profile or nil
        end,
    }
    return prices, state, values
end

test("a recipe still to learn is advised when it pays for its lesson", function()
    local Choice = addon.ProfessionChoice
    local boots = { 8197, { { 4304, 10 } } }
    -- Leatherworking 210: Nightscape Pants known, Nightscape Boots not.
    local prices = learner(165, { [10558] = boots }, { 10548 })
    prices:store().items = { [4304] = { p = 500, q = 900, t = NOW }, [4291] = { p = 400, q = 900, t = NOW } }
    local skill = { id = 165, name = "Conciatura", rank = 210, maximum = 225 }
    local pants = known(10548, "optimal", { { 4304, 14 }, { 4291, 4 } })
    local capture = { rank = 210, maximum = 225, recipes = { pants } }
    local route, choice = Choice.leatherworking(prices, skill, "Horde", capture, none)
    equal(route.recipe.id, 10558)
    equal(route.recipe.source, "trainer")
    equal(route.recipe.npc, "Hahrana Ironhide")
    equal(route.preview.map, 1444)
    -- 45 silver over the 15 points left before the rank cap.
    equal(choice.learn.points, 15)
    equal(choice.cost, 5000 + 4500 / 15)
    equal(choice.guideCost, 14 * 500 + 4 * 400)
    assert(reason(prices, choice):find("Impararla: 45a · divisi su 15 punti", 1, true))
    -- Until it is learned the step is the lesson, not the materials.
    local coverage = addon.FarmLeatherworkingSlice.coverage(skill, "Horde", 50, {
        capture = capture,
        record = { farmInventory = {} },
        route = route,
    })
    equal(coverage.current.status, "await_eligible_estimate_recipe")
    -- A saving under a tenth is not worth the trip.
    boots[2][1][2] = 17
    prices = learner(165, { [10558] = boots }, { 10548 })
    prices:store().items = { [4304] = { p = 500, q = 900, t = NOW } }
    pants.materials = known(1, "optimal", { { 4304, 18 } }).materials
    equal(Choice.leatherworking(prices, skill, "Horde", capture, none).recipe.id, 10548)
    -- Too close to the rank cap to earn the price back.
    boots[2][1][2] = 10
    local late, _, values = learner(165, { [10558] = boots }, { 10548 })
    late:store().items = { [4304] = { p = 500, q = 900, t = NOW } }
    skill.rank, capture.rank = 224, 224
    equal(Choice.leatherworking(late, skill, "Horde", capture, none).recipe.id, 10548)
    -- Once learned it is no longer an offer.
    skill.rank, capture.rank = 210, 210
    values[10558] = { name = "Boots" }
    equal(#addon.RecipeOffers.list(late, skill, values, none), 0)
end)

test("only green recipes known: the lesson of an orange one comes first", function()
    local prices = learner(165, { [10552] = { 8191, { { 4304, 14 } } } }, { 10507, 10548 })
    prices:store().items = { [4304] = { p = 500, q = 900, t = NOW } }
    local skill = { id = 165, name = "Conciatura", rank = 215, maximum = 225 }
    local capture = {
        rank = 215,
        maximum = 225,
        recipes = { known(10507, "easy", { { 4304, 1 } }) },
    }
    local route = addon.ProfessionChoice.leatherworking(prices, skill, "Horde", capture, none)
    equal(route.recipe.id, 10552)
    equal(route.recipe.source, "trainer")
end)

test("a pattern is bought where it costs less, or just used when owned", function()
    local Offers = addon.RecipeOffers
    local skill = { id = 165, name = "Conciatura", rank = 240, maximum = 300 }
    local prices, _, values = learner(165, { [19049] = { 15083, { { 8170, 8 } } } }, { 19058 })
    local function first(stock)
        return Offers.list(prices, skill, values, stock or none)[1].learn
    end
    local learn = first()
    equal(learn.source, "vendor")
    equal(learn.cost, 12000)
    equal(learn.place.npc, "Werg Thickblade")
    -- The price a merchant showed replaces the published one.
    prices:store().patterns[15725] = 10800
    equal(first().cost, 10800)
    equal(first().seen, true)
    prices:store().items[15725] = { p = 9000, q = 1, t = NOW }
    learn = first()
    equal(learn.source, "auction")
    equal(learn.cost, 9000)
    equal(learn.place, nil)
    learn = first(function(id)
        return id == 15725 and 1 or 0
    end)
    equal(learn.source, "owned")
    equal(learn.cost, 0)
    -- Without a reading of the profession nobody knows what is missing.
    equal(#Offers.list(prices, skill, {}, none), 0)
end)

test("Guidami names the auction house beside the merchant of a pattern", function()
    local bind, loaded, asked = 2, true, 0
    local prices, state = fixture({
        C_Item = {
            GetItemInfo = function(id)
                if loaded then
                    return "Item " .. id, nil, 1, 1, 1, "", "", 1, "", 1, 1, 9, 1, bind
                end
            end,
            RequestLoadItemDataByID = function()
                asked = asked + 1
            end,
        },
    })
    prices.platform.api.Enum.ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3 }
    prices.core.prices = prices
    local view = setmetatable({ core = prices.core }, { __index = addon.RewardRecipeMaterialsView })
    local labels = addon.L.guidamiFacts
    local gauntlets =
        { id = 19049, source = "vendor", pattern = 15725, npc = "Werg Thickblade", price = 12000 }
    local function shown(recipe)
        local fact = view:marketFact(recipe or gauntlets)
        return fact and fact[1] == labels.orAuction and fact[2]
    end
    local store = prices:store()
    -- Nobody looked: go and see. Somebody sells it, also for more: the price.
    equal(shown(), labels.orAuctionLook)
    store.items[15725] = { p = 15000, q = 1, t = NOW }
    equal(shown(), prices:money(15000))
    local facts = view:recipeFacts({ recipe = gauntlets })
    equal(facts[#facts][1], labels.orAuction)
    equal(facts[#facts - 1][2], prices:money(12000))
    -- Just looked and none: silent, then worth another look.
    store.items[15725] = { p = 15000, q = 0, t = NOW }
    assert(not shown())
    state.now = NOW + 13 * 3600
    equal(shown(), labels.orAuctionLook)
    -- Our own search keeps no row of a pattern never on sale.
    store.items[15725], store.at = nil, state.now
    assert(not shown())
    store.at = nil
    -- Bound, already at the auction house, or taught by a trainer.
    bind = 1
    assert(not shown())
    bind = 2
    assert(not shown({ id = 19049, source = "auction", pattern = 15725, price = 9000 }))
    assert(not shown({ id = 10548, source = "trainer" }))
    facts = view:recipeFacts({ recipe = { id = 19049, source = "auction", pattern = 15725, price = 9000 } })
    equal(facts[1][1], labels.auction)
    -- An item the client has not loaded is asked for once, and its arrival
    -- draws the step again.
    loaded = false
    assert(not shown() and not shown())
    equal(asked, 1)
    local revision = prices.revision
    loaded = true
    prices:itemChanged(15725)
    assert(prices.revision > revision)
    equal(shown(), labels.orAuctionLook)
end)

test("patterns met at a merchant are remembered with the place", function()
    local reader = addon.RecipeItemReader.read
    local offered, extended = 1, false
    local prices, _, values = learner(197, { [777] = { 778, { { 4338, 2 } } } }, { 12053 }, {
        GetMerchantNumItems = function()
            return 1
        end,
        GetMerchantItemID = function()
            return 776
        end,
        GetMerchantItemInfo = function()
            return "Pattern", nil, 5000, 1, offered, true, nil, extended
        end,
        UnitName = function()
            return "Millie Gregorian"
        end,
    })
    addon.RecipeItemReader.read = function(_, item)
        return item == 776 and { item = 776, spell = 777, profession = 197, rank = 190 } or nil
    end
    local trades = prices.platform.api.C_TradeSkillUI
    trades.GetRecipeInfo = function(id)
        return id == 777 and { name = "Robe", learned = false, maxTrivialLevel = 235 } or nil
    end
    local ok, problem = pcall(function()
        prices:merchant()
        local skill = { id = 197, name = "Sartoria", rank = 195, maximum = 225 }
        local offer = addon.RecipeOffers.list(prices, skill, values, none)[1]
        equal(offer.id, 777)
        equal(offer.learn.source, "vendor")
        equal(offer.learn.cost, 5000)
        equal(offer.learn.place.npc, "Millie Gregorian")
        equal(offer.learn.place.map, 1454)
        skill.rank = 189
        equal(#addon.RecipeOffers.list(prices, skill, values, none), 0)
        -- Paid with another currency: not a price to compare.
        extended = true
        prices:merchant()
        skill.rank = 195
        equal(#addon.RecipeOffers.list(prices, skill, values, none), 0)
    end)
    addon.RecipeItemReader.read = reader
    assert(ok, problem)
end)

test("a pattern the client still loads at the merchant waits for its rank", function()
    local reader, loaded, open = addon.RecipeItemReader.read, false, true
    local prices, _, values = learner(197, { [777] = { 778, { { 4338, 2 } } } }, { 12053 }, {
        GetMerchantNumItems = function()
            return open and 1 or 0
        end,
        GetMerchantItemID = function()
            return 776
        end,
        GetMerchantItemInfo = function()
            return "Pattern", nil, 5000, 1, 1, true, nil, false
        end,
        UnitName = function()
            return "Millie Gregorian"
        end,
    })
    -- Known from the client's own tables before its tooltip arrives.
    addon.RecipeItemReader.read = function(_, item)
        return item == 776 and { item = 776, spell = 777, profession = 197, rank = loaded and 190 or nil }
            or nil
    end
    local trades = prices.platform.api.C_TradeSkillUI
    trades.GetRecipeInfo = function(id)
        return id == 777 and { name = "Robe", learned = false, maxTrivialLevel = 235 } or nil
    end
    local function offered(rank)
        local skill = { id = 197, name = "Sartoria", rank = rank, maximum = 225 }
        return #addon.RecipeOffers.list(prices, skill, values, none)
    end
    local ok, problem = pcall(function()
        prices:merchant()
        equal(prices:store().recipes[776], nil)
        equal(offered(20), 0)
        -- An older version kept it without the rank: it is no advice either.
        prices:store().recipes[776] = { spell = 777, skill = 197 }
        equal(offered(20), 0)
        prices:merchant()
        loaded = true
        prices:itemChanged(776)
        equal(prices:store().recipes[776].rank, 190)
        equal(offered(189), 0)
        equal(offered(195), 1)
        -- Arrived after the merchant was left: read at the next visit.
        prices:store().recipes[776], loaded = nil, false
        prices:merchant()
        loaded, open = true, false
        prices:itemChanged(776)
        equal(prices:store().recipes[776], nil)
    end)
    addon.RecipeItemReader.read = reader
    assert(ok, problem)
end)

test("a pattern somebody else met is read again at the merchant", function()
    local reader = addon.RecipeItemReader.read
    local prices = fixture({
        GetMerchantNumItems = function()
            return 1
        end,
        GetMerchantItemID = function()
            return 776
        end,
        GetMerchantItemInfo = function()
            return "Pattern", nil, 4500, 1, -1, true, nil, false
        end,
        UnitName = function()
            return "Millie Gregorian"
        end,
    })
    local told = {}
    prices.core.fieldData = {
        items = function(_, kind)
            return kind == "R" and { [776] = true } or {}
        end,
        seen = function(_, kind, id)
            return kind == "R" and id == 776 and { price = 5000, npc = 1 } or nil
        end,
        npc = function()
            return { name = "Millie Gregorian", map = 1454 }
        end,
        speaker = function()
            return { reaction = 5, npc = 1 }
        end,
        price = function(_, kind, id, copper)
            told[#told + 1] = kind .. id .. "=" .. copper
        end,
    }
    addon.RecipeItemReader.read = function(_, item)
        return item == 776 and { item = 776, spell = 777, profession = 197, rank = 190 } or nil
    end
    local ok, problem = pcall(function()
        equal(prices:pattern(776), 5000)
        prices:merchant()
        -- This character's own price, told to the others as a pattern's.
        equal(prices:pattern(776), 4500)
        equal(table.concat(told, " "), "R776=4500")
        equal(prices:store().recipes[776].rank, 190)
        equal(prices:store().vendors[776], nil)
    end)
    addon.RecipeItemReader.read = reader
    assert(ok, problem)
end)

test("every crafting profession offers lessons, with a trainer to visit", function()
    for _, skill in ipairs({ 129, 164, 165, 171, 185, 197, 202, 333 }) do
        local rows = addon.TrainerRecipes[skill]
        local described = {}
        for _, entry in ipairs(rows) do
            assert(entry[2] <= entry[3] and entry[3] < entry[4], entry[6])
            described[entry[1]] = { 1, { { 2, 1 } } }
        end
        local prices, _, values = learner(skill, described, { 1 })
        for _, entry in ipairs(rows) do
            local offers =
                addon.RecipeOffers.list(prices, { id = skill, rank = entry[2], maximum = 300 }, values, none)
            local found
            for _, offer in ipairs(offers) do
                found = offer.id == entry[1] and offer or found
            end
            assert(found, entry[6])
            assert(found.learn.cost > 0 and found.learn.place.npc and found.learn.place.map, entry[6])
        end
    end
end)

test("routes, Cooking and First Aid advise a lesson too", function()
    local Choice = addon.ProfessionChoice
    -- Blacksmithing 85: Rough Bronze Shoulders, at an anvil.
    local anvil = { { type = 0, name = "Anvil", met = false } }
    local prices = learner(164, { [3328] = { 3480, { { 2841, 2 } }, anvil } }, { 2668 })
    prices:store().items = { [2841] = { p = 100, q = 99, t = NOW }, [2589] = { p = 10, q = 99, t = NOW } }
    local skill = { id = 164, name = "Forgiatura", rank = 85, maximum = 150 }
    local step = addon.ProfessionRoutes.step(skill, "Horde")
    local capture =
        { rank = 85, maximum = 150, recipes = { known(2668, "optimal", { { 2841, 6 } }, "gated", {}) } }
    step = Choice.routeStep(prices, skill, step, capture, none)
    equal(step.recipe.id, 3328)
    equal(step.place.npc, "Saru Steelfury")
    equal(step.recipe.price, 500)
    -- Cooking 80: Dry Pork Ribs, over a fire.
    local fire = { { type = 0, name = "Cooking Fire", met = false } }
    prices = learner(185, { [2546] = { 2687, { { 2677, 1 } }, fire } }, { 8607 })
    prices:store().items = { [2677] = { p = 20, q = 99, t = NOW }, [3173] = { p = 300, q = 99, t = NOW } }
    skill = { id = 185, name = "Cucina", rank = 80, maximum = 150 }
    capture = { rank = 80, maximum = 150, recipes = { known(8607, "medium", { { 3173, 1 } }, "gated", {}) } }
    local result, choice = Choice.nextPoints(prices, skill, capture, none, { id = 8607, name = "Bear" })
    equal(result.state, "learn")
    equal(result.recipe.id, 2546)
    equal(result.learn.source, "trainer")
    equal(result.place.npc, "Zamja")
    equal(choice.learn.cost, 150)
    -- First Aid 180: the manual from the merchant.
    prices = learner(129, { [7929] = { 6451, { { 4306, 2 } } } }, { 7928 })
    prices:store().items = { [4306] = { p = 100, q = 99, t = NOW } }
    skill = { id = 129, name = "Primo soccorso", rank = 180, maximum = 225 }
    capture = { rank = 180, maximum = 225, recipes = { known(7928, "easy", { { 4306, 1 } }) } }
    result = Choice.nextPoints(prices, skill, capture, none, { id = 7929, name = "Heavy Silk Bandage" })
    equal(result.state, "learn")
    equal(result.recipe.id, 7929)
    equal(result.learn.pattern, 16112)
    equal(result.place.npc, "Balai Lok'Wein")
end)

test("a dropped recipe is advised only while somebody sells it", function()
    local Offers, Choice = addon.RecipeOffers, addon.ProfessionChoice
    local reader = addon.RecipeItemReader.read
    -- Gemmed Copper Gauntlets, taught by any item of the catalogue.
    local pattern
    for _, item in ipairs(addon.RecipeItems[164]) do
        pattern = pattern or item
    end
    local bound, restricted = false, false
    addon.RecipeItemReader.read = function(_, item)
        return item == pattern
                and {
                    item = item,
                    spell = 3325,
                    profession = 164,
                    rank = 35,
                    transferable = not bound,
                    restricted = restricted,
                }
            or nil
    end
    local function offered(listing)
        local prices, _, values = learner(164, { [3325] = { 3474, { { 2840, 2 } } } }, { 2662 })
        prices:store().items = {
            [2840] = { p = 50, q = 99, t = NOW },
            [2835] = { p = 900, q = 99, t = NOW },
            [pattern] = listing,
        }
        local skill = { id = 164, name = "Forgiatura", rank = 40, maximum = 75 }
        return Offers.list(prices, skill, values, none)[1], prices, skill
    end
    equal(offered(nil), nil)
    local offer, prices, skill = offered({ p = 600, q = 1, t = NOW })
    equal(offer.id, 3325)
    equal(offer.learn.source, "auction")
    equal(offer.learn.cost, 600)
    equal(offer.learn.pattern, pattern)
    -- Nobody documents its ranks: they follow the trainers' recipes nearby.
    equal(offer.yellow, 75)
    equal(offer.grey, 115)
    local capture = { rank = 40, maximum = 75, recipes = { known(2662, "optimal", { { 2840, 8 } }) } }
    local step = Choice.routeStep(prices, skill, addon.ProfessionRoutes.step(skill, "Horde"), capture, none)
    equal(step.recipe.id, 3325)
    equal(step.recipe.source, "auction")
    -- An old price, none on sale, or a pattern that cannot change hands.
    equal(offered({ p = 600, q = 1, t = NOW - 3 * 86400 }), nil)
    equal(offered({ p = 600, q = 0, t = NOW }), nil)
    bound = true
    equal(offered({ p = 600, q = 1, t = NOW }), nil)
    bound, restricted = false, true
    equal(offered({ p = 600, q = 1, t = NOW }), nil)
    addon.RecipeItemReader.read = reader
end)

test("a recipe on a cooldown of days is no way to raise a profession", function()
    -- Transmute: Mithril to Truesilver, which would even pay for itself.
    local prices, _, values = learner(171, { [11480] = { 6037, { { 3860, 1 } } } }, { 11449 })
    prices:store().items = {
        [3860] = { p = 100, q = 900, t = NOW },
        [6037] = { p = 5000, q = 90, t = NOW },
        [3821] = { p = 400, q = 900, t = NOW },
    }
    prices.platform.api.C_TradeSkillUI.GetRecipeInfo = function(id)
        return { name = "R" .. id, learned = false, maxTrivialLevel = 300 }
    end
    local transmute = known(11480, "optimal", { { 3860, 1 } })
    local potion = known(11449, "medium", { { 3821, 2 } })
    transmute.item, transmute.grey = 6037, 300
    local capture = { rank = 230, maximum = 300, recipes = { transmute, potion } }
    equal(prices:cheapest(capture, none).recipe.id, 11449)
    -- Nor one to learn from a merchant met on the way.
    prices:store().recipes[9305] = { spell = 11480, skill = 171, rank = 225, npc = "Test", map = 1446 }
    prices:store().patterns[9305] = 10
    local skill = { id = 171, name = "Alchimia", rank = 230, maximum = 300 }
    for _, offer in ipairs(addon.RecipeOffers.list(prices, skill, values, none)) do
        assert(offer.id ~= 11480)
    end
end)

test("of two patterns for the same recipe the owned one counts, else the cheaper", function()
    local reader, items = addon.RecipeItemReader.read, addon.RecipeItems[164]
    addon.RecipeItems[164] = { 9000001, 9000002, 9000003 }
    addon.RecipeItemReader.read = function(_, item)
        return { item = item, spell = 3325, profession = 164, rank = 35, transferable = true }
    end
    local ok, problem = pcall(function()
        local prices, _, values = learner(164, { [3325] = { 3474, { { 2840, 2 } } } }, { 2662 })
        prices:store().items = {
            [9000001] = { p = 700, q = 1, t = NOW },
            [9000002] = { p = 600, q = 1, t = NOW },
            [9000003] = { p = 900, q = 1, t = NOW },
        }
        local skill = { id = 164, name = "Forgiatura", rank = 40, maximum = 75 }
        local function first(owned)
            local offer = addon.RecipeOffers.list(prices, skill, values, function(id)
                return id == owned and 1 or 0
            end)[1]
            return offer.learn
        end
        equal(first().pattern, 9000002)
        equal(first().cost, 600)
        equal(first(9000001).source, "owned")
        equal(first(9000001).pattern, 9000001)
    end)
    addon.RecipeItemReader.read, addon.RecipeItems[164] = reader, items
    assert(ok, problem)
end)

test("a point of Mining and a level change a comparison of a moment ago", function()
    local Choice, reader, items = addon.ProfessionChoice, addon.RecipeItemReader.read, addon.RecipeItems[164]
    local ok, problem = pcall(function()
        -- Copper Chain Belt needs no lesson; the pattern on sale wants level 20.
        local prices = learner(164, { [3325] = { 3474, { { 2840, 1 } } } }, { 2662 })
        addon.RecipeItems[164] = { 9000001 }
        addon.RecipeItemReader.read = function(_, item)
            return { item = item, spell = 3325, profession = 164, rank = 35, level = 20, transferable = true }
        end
        prices:store().items = {
            [2770] = { p = 1, q = 999, t = NOW },
            [2771] = { p = 1, q = 999, t = NOW },
            [2841] = { p = 900, q = 999, t = NOW },
            [9000001] = { p = 10, q = 1, t = NOW },
        }
        local mining = { id = 186, rank = 64, maximum = 75 }
        local profile, member = prices.core.profiles:localProfile("A"), { level = 19 }
        profile.professions = { values = { mining } }
        prices.core.slices, prices.core.roster = {}, { members = { A = member } }
        local capture = { rank = 40, maximum = 75, recipes = { known(2662, "optimal", { { 2841, 6 } }) } }
        local function ask()
            local skill = { id = 164, rank = 40, maximum = 75 }
            return Choice.compare(prices, skill, capture, nil, none, true, true)
        end
        equal(ask().cost, 5400)
        -- Bronze is smelted from here on: the ore costs less than the bars.
        mining.rank = 65
        assert(ask().cost < 100, ask().cost)
        equal(ask().recipe.id, 2662)
        member.level = 20
        equal(ask().recipe.id, 3325)
    end)
    addon.RecipeItemReader.read, addon.RecipeItems[164] = reader, items
    assert(ok, problem)
end)

test("the auction search covers the patterns of the professions still growing", function()
    local prices = learner(164, {}, { 1 })
    local profile = prices.core.profiles.localProfile(nil, "A")
    profile.professions = { values = { { id = 164, rank = 40 }, { id = 171, rank = 300 } } }
    local ids = prices:searched()
    assert(ids[addon.RecipeItems[164][1]])
    assert(not ids[addon.RecipeItems[171][#addon.RecipeItems[171]]])
    assert(
        not prices:tracked()[addon.RecipeItems[164][1]]
            or addon.RecipeOffers.patterns({})[addon.RecipeItems[164][1]]
    )
end)

test("Cooking with Fishing goes on with the fish, never with food to gather elsewhere", function()
    local Choice = addon.ProfessionChoice
    local prices = learner(185, {}, { 7755, 3376 })
    local profile = prices.core.profiles.localProfile(nil, "A")
    local cooking = { id = 185, name = "Cucina", rank = 135, maximum = 225 }
    local fishing = { id = 356, name = "Pesca", rank = 140, maximum = 225 }
    profile.professions = { values = { cooking, fishing } }
    prices:store().items = {
        [6308] = { p = 200, q = 99, t = NOW },
        [3685] = { p = 80, q = 99, t = NOW },
        [2692] = { p = 40, q = 99, t = NOW },
    }
    local capture = {
        rank = 135,
        maximum = 225,
        recipes = {
            known(7755, "optimal", { { 6308, 1 } }, "gated", {}),
            known(3376, "optimal", { { 3685, 1 }, { 2692, 1 } }, "gated", {}),
        },
    }
    prices.core.prices = prices
    local function combined(stock)
        return Choice.combined(prices.core, profile, "Horde", 40, capture, stock or none)
    end
    local step, other, choice = combined()
    equal(step.state, "fish")
    equal(other, nil)
    assert(choice.fished and choice.cost <= 0)
    -- Free also for a client that counts the bags and finds no fish in them.
    prices.platform.api.C_Item = {
        GetItemCount = function()
            return 0
        end,
    }
    step, other, choice = combined(Choice.bagStock(prices.platform))
    equal(step.state, "fish")
    equal(other, nil)
    assert(choice.fished and choice.cost <= 0)
    prices.platform.api.C_Item = nil
    -- At the rank cap of Fishing too: the food needs it.
    fishing.rank = 225
    step, other, choice = combined()
    equal(step.stage.raw, 6308)
    equal(step.state, "fish")
    equal(other, nil)
    assert(choice.fished)
    -- What is already gathered is cooked first, and only for as long as it lasts.
    other, choice = select(
        2,
        combined(function(id)
            return id == 3685 and 12 or 0
        end)
    )
    equal(other.recipe.id, 3376)
    assert(other.craftCount >= 5 and other.craftCount <= 12, other.craftCount)
    assert(not choice.fished)
    other = select(
        2,
        combined(function(id)
            return id == 3685 and 2 or 0
        end)
    )
    equal(other, nil)
    -- Without a reading of the recipes the guide stays as it was.
    capture.rank = 100
    step, other = combined()
    equal(step.state, "fish")
    equal(other, nil)
end)

test("Cooking 225 with Fishing: fish at Tanaris, not the clams of the chowder", function()
    local Choice, L = addon.ProfessionChoice, addon.L
    local prices = learner(185, {}, { 18238, 20626 })
    local profile = prices.core.profiles.localProfile(nil, "A")
    local fishing = { id = 356, name = "Pesca", rank = 225, maximum = 225 }
    profile.professions = { values = { { id = 185, name = "Cucina", rank = 235, maximum = 300 }, fishing } }
    -- The clams cost less than the fish at the auction house.
    prices:store().items = {
        [4603] = { p = 900, q = 99, t = NOW },
        [7974] = { p = 5, q = 999, t = NOW },
    }
    local capture = {
        rank = 235,
        maximum = 300,
        recipes = {
            known(18238, "optimal", { { 4603, 1 } }, "gated", {}),
            known(20626, "optimal", { { 7974, 2 }, { 2692, 1 }, { 1179, 1 } }, "gated", {}),
        },
    }
    prices.core.prices = prices
    local function combined(stock)
        return Choice.combined(prices.core, profile, "Horde", 50, capture, stock or none)
    end
    local step, other, choice = combined(function()
        return 0
    end)
    equal(step.state, "fish")
    equal(step.map, 1446)
    equal(other, nil)
    assert(choice.fished)
    -- The clams the owner had already gathered: only milk and spices to buy.
    _, other = combined(function(id)
        return id == 7974 and 116 or 0
    end)
    equal(other.recipe.id, 20626)
    equal(other.shortages[7974], nil)
    assert(other.shortages[1179])
    local seller = addon.RewardRecipeMaterials.guidamiMerchantSource(prices.core, 1179)
    assert(seller.name and seller.map and seller.x, "milk")
    -- Fishing too low for Tanaris: the same fish in the water that asks for less.
    local function without()
        return 0
    end
    fishing.rank = 180
    step, other, choice = combined(without)
    equal(step.state, "fish")
    equal(step.map, 1434)
    equal(other, nil)
    assert(choice.fished)
    -- Too low for that one as well: where to raise it, or who teaches its next rank.
    fishing.rank, fishing.maximum = 120, 150
    step, other = combined(without)
    equal(step.state, "fishingSkill")
    equal(step.fishingNeeded, 130)
    equal(other, nil)
    assert(L[step.fishingHint] and L.homeGatherWaters[step.fishingHint])
    fishing.rank, fishing.maximum = 75, 75
    step = combined(without)
    equal(step.fishingHint, nil)
    equal(step.fishingUnlock.state, "trainer")
    -- What is in the bags is cooked, and no more of it is asked for.
    step = combined(function(id)
        return id == 4603 and 3 or 0
    end)
    equal(step.state, "cook")
    equal(step.craft.craftCount, 3)
end)

-- Cooking 235 with Fishing 225: the fish of Tanaris and the clams of the chowder.
local function clamsAndFish()
    local prices, record = learner(185, {}, { 18238, 20626 }), {}
    local profile = prices.core.profiles.localProfile(nil, "A")
    local cooking = { id = 185, name = "Cucina", rank = 235, maximum = 300 }
    profile.professions = { values = { cooking, { id = 356, name = "Pesca", rank = 225, maximum = 225 } } }
    prices.core.prices = prices
    prices.core.private = {
        record = function()
            return record
        end,
    }
    local capture = {
        rank = 235,
        maximum = 300,
        recipes = {
            known(18238, "optimal", { { 4603, 1 } }, "gated", {}),
            known(20626, "optimal", { { 7974, 2 }, { 2692, 1 }, { 1179, 1 } }, "gated", {}),
        },
    }
    local world = { prices = prices, cooking = cooking, record = record, owned = {} }
    function world.ask()
        capture.rank = cooking.rank
        return addon.ProfessionChoice.combined(prices.core, profile, "Horde", 50, capture, function(id)
            return world.owned[id] or 0
        end)
    end
    return world
end

test("gathered food is cooked to its last craft, then the path goes fishing", function()
    local world = clamsAndFish()
    world.owned = { [7974] = 24, [2692] = 20, [1179] = 20 }
    for left = 12, 1, -1 do
        local _, other = world.ask()
        equal(other.recipe.id, 20626)
        equal(math.ceil(other.craftCount), left)
        addon.ProfessionChoice.crafted(world.prices, 20626)
        world.cooking.rank = world.cooking.rank + 1
        world.owned[7974], world.owned[2692], world.owned[1179] = 2 * left - 2, 7 + left, 7 + left
    end
    local step, other = world.ask()
    equal(step.state, "fish")
    equal(other, nil)
end)

test("a step begun on food to gather asks for no more of it", function()
    local Choice, world = addon.ProfessionChoice, clamsAndFish()
    local function begun(made, clams)
        world.record.professionSteps =
            { [185] = { id = 20626, from = 235, to = 285, count = 58, made = made, at = NOW } }
        world.owned = { [7974] = clams }
        return world.ask()
    end
    -- As an older version of the addon left it: 116 clams to gather, 40 found.
    local _, other, choice = begun(3, 40)
    equal(other.recipe.id, 20626)
    equal(other.craftCount, 20)
    local plan = Choice.plan(world.prices, 185, Choice.rows(other), other.craftCount, function(id)
        return world.owned[id] or 0
    end)
    for _, missing in ipairs(plan.missing) do
        assert(missing[1] ~= 7974, "no more clams")
    end
    local title = Choice.facts(world.prices, choice)[1].title
    equal(title, addon.L.priceReadyTitle)
    _, other = begun(3, 1)
    equal(other, nil)
    -- Not begun, and too few for the next points.
    _, other = begun(0, 8)
    equal(other, nil)
end)

test("fish still to catch leaves its place to gathered food, fish caught does not", function()
    local world = clamsAndFish()
    local _, other = world.ask()
    equal(other, nil)
    world.owned = { [7974] = 30 }
    _, other = world.ask()
    equal(other.recipe.id, 20626)
    world = clamsAndFish()
    world.ask()
    world.owned = { [4603] = 2, [7974] = 30 }
    _, other = world.ask()
    equal(other, nil)
end)

test("materials name a zone, and the creature to kill or skin", function()
    local Places = addon.GatheringPlaces
    local place = Places.material(12184, 40, {})
    equal(place.kind, "kill")
    equal(place.name, "Highland Thrasher")
    equal(place.maps[1], 1417)
    -- Too strong for the character, or a profession it lacks.
    equal(Places.material(12184, 20, {}), nil)
    equal(Places.material(4304, 48, {}), nil)
    equal(Places.material(4304, 48, { [393] = 205 }), nil)
    equal(Places.material(4304, 48, { [393] = 220 }).name, "Feral Scar Yeti")
    equal(Places.material(785, 20, { [182] = 49 }), nil)
    equal(Places.material(785, 20, { [182] = 50 }).kind, "herb")
    equal(Places.material(3860, 40, { [186] = 175 }).name, "Mithril Deposit")
    equal(Places.material(2996, 15, {}).name, "Venture Co. Drudger")
    equal(Places.material(8365, 40, { [356] = 150 }).maps[1], 1417)
    equal(Places.material(8365, 40, {}), nil)
    -- Gems come from the veins, alloys from the ore they start with.
    equal(Places.material(1206, 20, { [186] = 65 }).name, "Tin Vein")
    equal(Places.material(1206, 20, { [186] = 64 }), nil)
    equal(Places.material(2841, 20, { [186] = 65 }).kind, "ore")
    equal(Places.material(7069, 40, {}).name, "Whirlwind Ripper")
    -- Every rank of Herbalism and Mining names something to look for.
    for _, id in ipairs({ 182, 186 }) do
        for rank = 1, 299 do
            local names, other = Places.leveling(id, rank)
            assert(
                names[1] and other and other ~= addon.ProfessionAdvice.gatheringZone(id, rank),
                id .. ":" .. rank
            )
        end
    end
    -- Every rank of Skinning has a creature the character can handle.
    for rank = 25, 299 do
        local maximum = rank < 75 and 75 or rank < 150 and 150 or rank < 225 and 225 or 300
        local profile = { professions = { values = { { id = 393, rank = rank, maximum = maximum } } } }
        local progress = addon.RewardRecipeMaterials.progress(profile, "Horde", 60, 393)
        assert(progress.npc and progress.map, rank)
    end
end)

-- The online guides are the control of the calculation, not its source.

test("without a reading of this rank the saved recipes and their ranks decide", function()
    local Choice = addon.ProfessionChoice
    local prices = fixture()
    prices:store().items = { [1] = { p = 100, q = 9, t = NOW }, [2] = { p = 300, q = 9, t = NOW } }
    local function saved(item)
        return {
            name = "Saved " .. item,
            output = {
                item = 100 + item,
                minimum = 1,
                maximum = 1,
                materials = { { quantity = 1, options = { { id = item } } } },
            },
        }
    end
    -- Blacksmithing at 60: Copper Mace (55-95) and Copper Axe (60-100) still
    -- give points, the Coarse Sharpening Stone is grey from 55.
    local values = { [2737] = saved(1), [2738] = saved(2), [2665] = saved(1) }
    prices.core.profiles = {
        localProfile = function()
            return { recipes = { [164] = { values = values } } }
        end,
    }
    local skill = { id = 164, rank = 60, maximum = 75 }
    local guide = { id = 2738, name = "Copper Axe", materials = { { 2, 1 } } }
    local choice = Choice.compare(prices, skill, nil, guide, none, true)
    equal(choice.recipe.id, 2737)
    equal(choice.estimated, true)
    equal(choice.recipe.difficulty, "medium")
    equal(choice.second.recipe.id, 2738)
    assert(reason(prices, choice):find(addon.L.priceEstimated, 1, true))
    -- An old reading of another rank does not stop the calculation either.
    choice = Choice.compare(prices, skill, { rank = 59, maximum = 75, recipes = {} }, guide, none, true)
    equal(choice.recipe.id, 2737)
    -- Without a guide the answer is the same.
    equal(Choice.compare(prices, skill, nil, nil, none, true).recipe.id, 2737)
end)

test("the guide's recipe is only a declared fallback", function()
    local Choice, L = addon.ProfessionChoice, addon.L
    local prices = fixture()
    prices:store().items = {}
    local skill = { id = 164, rank = 60, maximum = 75 }
    local guide = { id = 2738, name = "Copper Axe", materials = { { 2, 1 } } }
    local choice = Choice.compare(prices, skill, nil, guide, none, true)
    equal(choice.recipe, nil)
    assert(reason(prices, choice):find(L.priceFallbackRecipes, 1, true))
    local capture = { rank = 60, maximum = 75, recipes = { known(2737, "medium", { { 1, 1 } }) } }
    choice = Choice.compare(prices, skill, capture, guide, none, true)
    equal(choice.recipe, nil)
    assert(reason(prices, choice):find(L.priceFallbackPrices, 1, true))
end)

test("every recipe of the guides passes the data of the calculation", function()
    local Routes, Offers = addon.ProfessionRoutes, addon.RecipeOffers
    local wrong = {}
    for _, id in ipairs({ 164, 171, 197, 202, 333 }) do
        for rank = 1, 299 do
            local step = Routes.step({ id = id, rank = rank, maximum = 300 }, "Horde")
            local _, grey = Offers.ranks(step.recipe and step.recipe.id)
            if grey and rank >= grey then
                wrong[#wrong + 1] = ("%d %s at %d, grey %d"):format(id, step.recipe.name, rank, grey)
            end
        end
    end
    equal(table.concat(wrong, "\n"), "")
end)

test("the plan of a batch uses, makes and buys by the rule of the cost", function()
    local prices = fixture()
    prices:store().items = {
        [1] = { p = 100, q = 9, t = NOW },
        [2] = { p = 20, q = 9, t = NOW },
        [3] = { p = 10, q = 9, t = NOW },
    }
    local function stock(id)
        return id == 1 and 2 or id == 2 and 3 or 0
    end
    local makes = { [1] = { quantity = 2, materials = { { 2, 3 } }, skill = 186 } }
    local plan = prices:plan({ { 1, 1 }, { 3, 2 } }, 5, stock, makes)
    -- Two bars owned, three needed: two crafts of six ores, three of them owned.
    equal(plan.used[1], 2)
    equal(plan.used[2], 3)
    equal(#plan.made, 1)
    equal(plan.made[1].item, 1)
    equal(plan.made[1].quantity, 4)
    equal(plan.made[1].crafts, 2)
    equal(plan.missing[1][1], 2)
    equal(plan.missing[1][2], 3)
    equal(plan.missing[2][1], 3)
    equal(plan.missing[2][2], 10)
    -- Dearer to make than to buy.
    prices:store().items[2].p = 300
    plan = prices:plan({ { 1, 1 } }, 5, none, makes)
    equal(#plan.made, 0)
    equal(plan.missing[1][2], 5)
    -- Nobody sells it: made, but essences are not swapped back and forth.
    prices:store().items = {}
    equal(#prices:plan({ { 1, 1 } }, 2, none, makes).made, 1)
    makes[1].swap = true
    equal(#prices:plan({ { 1, 1 } }, 2, none, makes).made, 0)
end)

test("a merchant sells what the auction house has not, or not enough of", function()
    local prices = fixture()
    local store = prices:store()
    store.vendors[1], store.items[1] = 500, { p = 300, q = 0, t = NOW }
    -- Nobody sells it there any more: the last price is no price to pay.
    equal(prices:unit(1).source, "vendor")
    equal(prices:unit(1).price, 500)
    -- Two on sale and five to buy: all five from the merchant, who has them.
    store.items[1].q = 2
    equal(prices:unit(1).price, 300)
    local total, priced, scarce = prices:spend({ { 1, 1 } }, 5, none)
    equal(total, 2500)
    equal(priced, true)
    equal(scarce, false)
    equal(prices:cost({ { id = 1, need = 1, have = 1 } }, 6).total, 2500)
    local function nowhere() end
    local function source(crafts)
        return addon.ProfessionChoice.plan(prices, 164, { { 1, 1 } }, crafts, none, nowhere).sources[1]
    end
    equal(source(5), "vendor")
    equal(source(2), "auction")
    local conversion = addon.ProfessionChoice.conversion(prices, 165)
    equal(conversion.vendor(1, 5), true)
    equal(conversion.vendor(1, 2), false)
    equal((prices:spend({ { 1, 1 } }, 2, none)), 600)
    -- Without a merchant the recipe says that its materials are not all there.
    store.vendors[1] = nil
    equal(select(3, prices:spend({ { 1, 1 } }, 5, none)), true)
    equal(source(5), "auction")
end)

test("what nobody sells any more is made, also when it was on sale once", function()
    local prices = fixture()
    local items = { [1] = { p = 900, q = 0, t = NOW }, [2] = { p = 1000, q = 900, t = NOW } }
    prices:store().items = items
    local makes = { [1] = { quantity = 1, materials = { { 2, 1 } } } }
    local total, priced, scarce = prices:spend({ { 1, 1 } }, 3, none, makes)
    equal(total, 3000)
    equal(priced, true)
    equal(scarce, false)
    local plan = prices:plan({ { 1, 1 } }, 3, none, makes)
    equal(plan.made[1].quantity, 3)
    equal(plan.missing[1][1], 2)
    equal(#plan.missing, 1)
    equal(prices:worthMaking(1, makes[1], 3, none, true), 3)
    local conversion = addon.ProfessionChoice.conversion(prices, 165)
    equal(conversion.worth(1, makes[1]), true)
    -- One is still on sale, for less: that one is bought, the others are made.
    items[1].q = 1
    equal((prices:spend({ { 1, 1 } }, 3, none, makes)), 900 + 2 * 1000)
    plan = prices:plan({ { 1, 1 } }, 3, none, makes)
    equal(plan.made[1].quantity, 2)
    equal(plan.missing[2][1], 1)
    equal(plan.missing[2][2], 1)
    equal(prices:worthMaking(1, makes[1], 3, none, true), 2)
    -- Without a price of its material it is made too, but essences are not swapped.
    items[1].q, items[2] = 0, nil
    equal(prices:plan({ { 1, 1 } }, 3, none, makes).made[1].quantity, 3)
    makes[1].swap = true
    equal(#prices:plan({ { 1, 1 } }, 3, none, makes).made, 0)
end)

test("a material is not made of what is not on sale while somebody sells it finished", function()
    local prices = fixture()
    -- Copper Bars at 100 and Copper Ore at 30, of which only five are on sale.
    local items = { [1] = { p = 100, q = 900, t = NOW }, [2] = { p = 30, q = 5, t = NOW } }
    prices:store().items = items
    local makes = { [1] = { quantity = 1, materials = { { 2, 1 } } } }
    local function ores(id)
        return id == 2 and 3 or 0
    end
    local total, _, scarce = prices:spend({ { 1, 1 } }, 20, ores, makes)
    equal(total, 5 * 30 + 12 * 100)
    equal(scarce, false)
    local plan = prices:plan({ { 1, 1 } }, 20, ores, makes)
    equal(plan.used[2], 3)
    equal(plan.made[1].quantity, 8)
    equal(plan.missing[1][1], 2)
    equal(plan.missing[1][2], 5)
    equal(plan.missing[2][1], 1)
    equal(plan.missing[2][2], 12)
    -- None at all: every bar is bought.
    items[2].q = 0
    total, _, scarce = prices:spend({ { 1, 1 } }, 20, none, makes)
    equal(total, 2000)
    equal(scarce, false)
    equal(#prices:plan({ { 1, 1 } }, 20, none, makes).made, 0)
end)

test("what a craft leaves over is not something the character owned", function()
    local prices = fixture()
    prices:store().items = {
        [1] = { p = 100, q = 900, t = NOW },
        [2] = { p = 20, q = 900, t = NOW },
    }
    -- Two bars a smelt: the second material takes the one left over.
    local makes = {
        [1] = { quantity = 2, materials = { { 2, 1 } } },
        [3] = { quantity = 1, materials = { { 1, 1 } } },
    }
    local materials = { { 1, 1 }, { 3, 1 } }
    local plan = prices:plan(materials, 1, none, makes)
    equal(next(plan.used), nil)
    equal(#plan.missing, 1)
    equal(plan.missing[1][2], 1)
    plan = prices:plan(materials, 1, function(id)
        return id == 1 and 1 or 0
    end, makes)
    equal(plan.used[1], 1)
end)

test("essences are swapped one way only, and units on sale are counted once", function()
    local prices = fixture()
    local items = { [10938] = { p = 40, q = 900, t = NOW }, [10939] = { p = 90, q = 900, t = NOW } }
    prices:store().items = items
    -- Five lesser ones owned: three become a greater one and the others are
    -- bought, not broken up to be put together again.
    local plan = addon.ProfessionChoice.plan(prices, 333, { { 10939, 1 } }, 10, function(id)
        return id == 10938 and 5 or 0
    end, function() end)
    equal(#plan.made, 1)
    equal(plan.made[1].item, 10939)
    equal(plan.made[1].quantity, 1)
    equal(plan.used[10938], 3)
    equal(plan.missing[1][1], 10939)
    equal(plan.missing[1][2], 9)
    -- Copper Bars for the recipe and for its bolts: eight are not twice eight.
    items[1], items[2] = { p = 10, q = 8, t = NOW }, { p = 50, q = 900, t = NOW }
    local makes = { [2] = { quantity = 1, materials = { { 1, 1 } } } }
    local total, _, scarce = prices:spend({ { 1, 1 }, { 2, 1 } }, 8, none, makes)
    equal(total, 8 * 10 + 8 * 50)
    equal(scarce, false)
    plan = prices:plan({ { 1, 1 }, { 2, 1 } }, 8, none, makes)
    equal(#plan.made, 0)
    equal(plan.missing[1][2], 8)
    equal(plan.missing[2][2], 8)
end)

test("the steps up to the cap are worked out, with what they take", function()
    local Choice = addon.ProfessionChoice
    local prices = fixture()
    prices:store().items = {
        [1] = { p = 100, q = 9, t = NOW },
        [2] = { p = 150, q = 9, t = NOW },
    }
    -- Copper Mace (yellow 55, grey 95) is dearer to repeat than the axe
    -- (60 and 100) once its crafts give fewer points.
    prices.core.profiles = {
        localProfile = function()
            return { recipes = { [164] = { values = { [2737] = {}, [2738] = {} } } } }
        end,
    }
    local mace, axe = known(2737, "optimal", { { 1, 1 } }), known(2738, "optimal", { { 2, 1 } })
    local capture = { rank = 50, maximum = 90, recipes = { mace, axe } }
    local skill = { id = 164, rank = 50, maximum = 90 }
    local choice = Choice.compare(prices, skill, capture, nil, none, true, true)
    local steps = choice.steps
    equal(steps[1].recipe.id, 2737)
    equal(steps[1].from, 50)
    equal(steps[#steps].to, 90)
    local crafts, axes = 0, false
    for index, step in ipairs(steps) do
        assert(step.crafts >= step.to - step.from - 1e-9, step.crafts)
        equal(step.from, index == 1 and 50 or steps[index - 1].to)
        crafts, axes = crafts + step.crafts, axes or step.recipe.id == 2738
    end
    assert(crafts > 40 and axes)
    -- The page and Guidami take the number of crafts and the end from there.
    local route = Choice.routeStep(prices, skill, {
        minimum = 40,
        target = 60,
        crafts = 20,
        recipe = { id = 2738, name = "Axe" },
        materials = { { 2, 1 } },
    }, capture, none)
    equal(route.recipe.id, 2737)
    equal(route.finish, steps[1].to)
    equal(route.remaining, math.ceil(steps[1].crafts))
    -- Without the learned recipes only the first points are certain.
    prices.core.profiles = nil
    equal(#Choice.compare(prices, skill, capture, nil, none, true, true).steps, 1)
end)

test("the other professions and the essences supply a craft", function()
    local Choice = addon.ProfessionChoice
    local prices = fixture()
    prices:store().items = {
        [2840] = { p = 100, q = 9, t = NOW },
        [2770] = { p = 30, q = 9, t = NOW },
        [10938] = { p = 10, q = 9, t = NOW },
        [10939] = { p = 90, q = 9, t = NOW },
    }
    local smelt = {
        output = { item = 2840, minimum = 1, materials = { { quantity = 1, options = { { id = 2770 } } } } },
    }
    local profile = {
        professions = { values = { { id = 164, rank = 20 }, { id = 186, rank = 20 } } },
        recipes = { [186] = { values = { [2657] = smelt } } },
    }
    prices.core.profiles = {
        localProfile = function()
            return profile
        end,
    }
    local function nowhere() end
    local plan = Choice.plan(prices, 164, { { 2840, 2 } }, 3, none, nowhere)
    equal(plan.made[1].item, 2840)
    equal(plan.made[1].make.skill, 186)
    equal(plan.missing[1][1], 2770)
    equal(plan.sources[2770], "auction")
    plan = Choice.plan(prices, 164, { { 2840, 2 } }, 3, none, function(id)
        return id == 2770
    end)
    equal(plan.sources[2770], "gather")
    -- Three lesser essences cost less than a greater one.
    plan = Choice.plan(prices, 333, { { 10939, 1 } }, 2, none, nowhere)
    equal(plan.made[1].make.swap, true)
    equal(plan.missing[1][1], 10938)
    equal(plan.missing[1][2], 6)
end)

test("any fish within reach is free while Fishing grows", function()
    local prices = learner(185, {}, { 7755, 7828 })
    local profile = prices.core.profiles.localProfile(nil, "A")
    local fishing = { id = 356, name = "Pesca", rank = 150, maximum = 225 }
    profile.professions = { values = { { id = 185, name = "Cucina", rank = 135, maximum = 225 }, fishing } }
    prices:store().items = {
        [6308] = { p = 200, q = 99, t = NOW },
        [8365] = { p = 300, q = 99, t = NOW },
    }
    -- The fish of the stage gives a yellow recipe, another one an orange one.
    local capture = {
        rank = 135,
        maximum = 225,
        recipes = {
            known(7755, "medium", { { 6308, 1 } }, "gated", {}),
            known(20916, "optimal", { { 8365, 1 } }, "gated", {}),
        },
    }
    prices.core.prices = prices
    local _, other, choice = addon.ProfessionChoice.combined(prices.core, profile, "Horde", 40, capture, none)
    equal(other.recipe.id, 20916)
    assert(choice.cost <= 0, choice.cost)
end)

test("Home names what to gather for every crafting profession", function()
    local prices = fixture()
    prices:store().items = { [2592] = { p = 100, q = 900, t = NOW } }
    local bags, bank = 0, 0
    local core = leatherCore(prices, 0, {})
    local skill = { id = 197, name = "Sartoria", rank = 80, maximum = 150 }
    core.profiles.localProfile = function()
        return { professions = { values = { skill } }, recipes = {} }
    end
    core.activities.professionCaptures = function()
        local recipe = known(1, "optimal", { { 2592, 3 } })
        return { [197] = { rank = 80, maximum = 150, recipes = { recipe } } }
    end
    core.platform.api.C_Item.GetItemCount = function(_, withBank)
        return bags + (withBank and bank or 0)
    end
    prices.core.profiles, prices.core.prices = core.profiles, prices
    local step = addon.ProfessionStep.read(core, 197, 30)
    equal(step.kind, "gather")
    equal(step.item, 2592)
    assert(step.text:find("Item 2592", 1, true) and step.map)
    -- Enough of it, in the bags or in the bank: the step is not gathering.
    bags = 900
    equal(addon.ProfessionStep.read(core, 197, 30).kind, "next")
    bags, bank = 0, 900
    equal(addon.ProfessionStep.read(core, 197, 30).kind, "next")
end)

test("a missing material always has a step, whatever recipe the prices chose", function()
    local prices = fixture()
    -- The owner's Turtle Scale Helm at 216: leather in the bags, no scales and
    -- no thread. Nothing named where they come from and the guide stood still.
    prices:store().items = { [8167] = { p = 368, q = 900, t = NOW } }
    local helm = known(10552, "optimal", { { 4304, 14 }, { 8167, 24 }, { 8343, 1 }, { 99999, 1 } })
    local capture = { rank = 216, maximum = 300, recipes = { helm } }
    local skill = { id = 165, name = "Conciatura", rank = 216, maximum = 300 }
    local slots = { { id = 4304, count = 210 }, { id = 8167, count = 3 } }
    local record = {
        farmInventory = {
            bags = { complete = true, observedAt = NOW, containers = { [0] = { slots = slots } } },
        },
    }
    local function plan(conversion)
        local route = addon.RewardRecipeMaterials.leatherworkingRoute(skill, "Horde")
        route.advised, route.target, route.lot, route.firstYellow = true, 221, 5, 225
        route.recipe, route.materials = { id = 10552 }, Prices.materials(helm.materials)
        return addon.FarmLeatherworkingSlice.coverage(skill, "Horde", 50, {
            capture = capture,
            record = record,
            route = route,
            conversion = conversion,
        }).current
    end
    local current = plan(addon.ProfessionChoice.conversion(prices, 165, function(item)
        return item == 8167 and { map = 1446, text = "Tanaris" } or nil
    end))
    equal(current.status, "needs_materials")
    local action, material = addon.RewardRecipeMaterialsView.currentAction(current)
    equal(action.kind, "gather")
    equal(action.map, 1446)
    equal(action.quantity, 117)
    equal(material.id, 8167)
    for _, entry in ipairs(current.materials) do
        assert((entry.missing or 0) == 0 or addon.RewardRecipeMaterialsView.currentAction({
            materials = { entry },
        }), entry.id)
    end
    equal(current.materials[3].actions[1].source, "vendor")
    equal(current.materials[4].actions[1].source, "auction")
    -- Without prices or places the material is still looked for.
    action = addon.RewardRecipeMaterialsView.currentAction(plan(nil))
    equal(action.kind, "purchase")
end)

test("a recipe whose materials are not on sale, or an income only hoped for, steps aside", function()
    local prices = fixture()
    prices:store().items = {
        [1] = { p = 10, q = 9, t = NOW },
        [2] = { p = 50, q = 900, t = NOW },
    }
    local scales, plain = known(11, "optimal", { { 1, 24 } }), known(12, "optimal", { { 2, 10 } })
    local capture = { rank = 216, maximum = 300, recipes = { scales, plain } }
    -- 120 needed and 9 on sale: the lowest price says nothing of the others.
    equal(prices:cheapest(capture, none).recipe.id, 12)
    prices:store().items[1].q = 900
    equal(prices:cheapest(capture, none).recipe.id, 11)
    -- Both pay for themselves. The auction house would bring more for the dear
    -- one, but the merchant pays more for the other.
    scales.item, plain.item = 61, 62
    sells(prices, { [61] = 100, [62] = 900 })
    prices:store().items[2].p = 5
    prices:store().items[61] = { p = 9000, q = 90, t = NOW }
    local best = prices:cheapest(capture, none)
    equal(best.recipe.id, 12)
    assert(best.costs[11] <= 0 and best.costs[12] < 0)
end)

-- The owner's rule: say how to get what is missing, or show nothing, and never
-- call a number an estimate.
test("the texts of the professions admit no gap and no estimate", function()
    local pages = { "^farm", "^price", "^gather", "^guidami", "^learning", "^profession" }
    for _, prefix in ipairs({ "Profession", "Craft", "Leather", "Guardian", "Material", "Recipe" }) do
        pages[#pages + 1] = "^reward" .. prefix
    end
    local words = { "stima", "indicativ", "non not[ao]", "ncora lett", "incomplet", "parzial", "on risulta" }
    words[#words + 1] = "circa "
    local function check(key, text)
        if type(text) == "table" then
            for _, value in pairs(text) do
                check(key, value)
            end
            return
        end
        for _, word in ipairs(words) do
            assert(not text:lower():find(word), key .. ": " .. text)
        end
    end
    for key, text in pairs(addon.L) do
        for _, page in ipairs(pages) do
            if type(key) == "string" and key:find(page) then
                check(key, text)
            end
        end
    end
end)

-- 2 January 2027: "Impara Winter Boots" an hour after the end of Winter Veil.
test("the merchant of a feast is advised only while it runs", function()
    local reader, Date = addon.RecipeItemReader.read, addon.CalendarDate
    local prices, state, values = learner(165, { [44953] = { 34086, { { 8170, 4 } } } }, { 19058 })
    addon.RecipeItemReader.read = function(_, item)
        return item == 34262 and { item = item, spell = 44953, profession = 165, rank = 285 } or nil
    end
    local trades = prices.platform.api.C_TradeSkillUI
    trades.GetRecipeInfo = function(id)
        return id == 44953 and { name = "Winter Boots", learned = false, maxTrivialLevel = 320 } or nil
    end
    local store = prices:store()
    store.recipes[34262] =
        { spell = 44953, skill = 165, rank = 285, npc = "Nardstrum Copperpinch", map = 1458 }
    store.patterns[34262] = 5000
    store.vendors[17194] = 2
    local skill = { id = 165, name = "Leatherworking", rank = 290, maximum = 300 }
    local function offered()
        for _, offer in ipairs(addon.RecipeOffers.list(prices, skill, values, none)) do
            if offer.id == 44953 then
                return offer.learn
            end
        end
    end
    local view = setmetatable({ core = prices.core }, { __index = addon.RewardRecipeMaterialsView })
    local boots =
        { id = 44953, source = "vendor", pattern = 34262, npc = "Nardstrum Copperpinch", price = 5000 }
    local function leaves()
        for _, fact in ipairs(view:recipeFacts({ recipe = boots })) do
            if fact[1] == addon.L.guidamiFacts.leaves then
                return fact[2]
            end
        end
    end
    local ok, problem = pcall(function()
        prices.core.prices = prices
        state.now = Date.parseRome("01/01/2027 12:00")
        equal(offered().source, "vendor")
        equal(prices:vendor(17194), 2)
        equal(leaves(), "domani 06:00")
        state.now = Date.parseRome("02/01/2027 06:05")
        equal(offered(), nil)
        equal(prices:vendor(17194), nil)
        equal(leaves(), nil)
        -- What takes its place is sold all year: Jase Farlane's headband.
        local route = addon.ProfessionChoice.leatherworking(prices, skill, "Horde", nil, none)
        equal(route.recipe.id, 19082)
        -- Somebody may still auction the pattern.
        store.items[34262] = { p = 7000, q = 1, t = state.now }
        equal(offered().source, "auction")
        -- Any pattern of the same merchants, also one not in our data.
        store.items[34262] = nil
        store.recipes[34262], store.recipes[999001] = nil, store.recipes[34262]
        store.patterns[999001] = 5000
        equal(offered(), nil)
    end)
    addon.RecipeItemReader.read = reader
    assert(ok, problem)
end)
