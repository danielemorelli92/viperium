local addon, _, equal, test = ...
local NOW = 1798300000
local BAG, ITEM = 0, 4304

-- One character with a bag, a mailbox and an auction house. `state.bags` and
-- `state.mail` are lists of { item, count }.
local function fixture(settings)
    local state = { now = NOW, clock = 100, bags = {}, mail = {}, auctions = {} }
    local house = {
        ConfirmCommoditiesPurchase = function() end,
        PlaceBid = function() end,
        GetAuctionInfoByID = function(id)
            return state.auctions[id]
        end,
    }
    local api = {
        C_AuctionHouse = house,
        hooksecurefunc = function(object, name, hook)
            local original = object[name]
            object[name] = function(...)
                original(...)
                hook(...)
            end
        end,
        Enum = { BagIndex = { Backpack = BAG, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 } },
        GetTime = function()
            return state.clock
        end,
        GetServerTime = function()
            return state.now
        end,
        GetCurrentRegion = function()
            return 3
        end,
        UnitGUID = function()
            return "Player-100-0000000A"
        end,
        C_Container = {
            GetContainerNumSlots = function(id)
                return id == BAG and 16 or 0
            end,
            GetContainerItemInfo = function(_, slot)
                local row = state.bags[slot]
                return row and { itemID = row[1], stackCount = row[2] } or nil
            end,
        },
        GetInboxNumItems = function()
            return #state.mail, state.mailTotal or #state.mail
        end,
        GetInboxHeaderInfo = function(index)
            return nil, nil, "Auction House", "Won", 0, state.mail[index][3] or 0, 30, 1
        end,
        HasInboxItem = function(_, slot)
            return slot == 1
        end,
        GetInboxItem = function(index)
            return "Item", state.mail[index][1], 0, state.mail[index][2]
        end,
        GetItemCount = function(id)
            local count = 0
            for _, row in pairs(state.bags) do
                count = count + (row[1] == id and row[2] or 0)
            end
            return count
        end,
    }
    local platform = addon.Platform.new(api)
    local private = addon.Private.new(platform, settings or {})
    local purchases = addon.AuctionPurchases.watch(platform, private)
    local function pass()
        state.clock, state.now = state.clock + 3, state.now + 3
        private:tick()
    end
    local function scan()
        private:dirty("bags")
        pass()
    end
    local function waiting(item)
        local mail = private:mailStock()
        return mail and mail(item or ITEM, api.GetItemCount(item or ITEM)) or 0
    end
    local function buy(count, item)
        house.ConfirmCommoditiesPurchase(item or ITEM, count)
        purchases:commodityDone(true)
    end
    local function open()
        private:mailbox("MAIL_SHOW")
        private:mailbox("MAIL_INBOX_UPDATE")
        pass()
    end
    private:enter()
    pass()
    return {
        state = state,
        api = api,
        house = house,
        platform = platform,
        private = private,
        purchases = purchases,
        pass = pass,
        scan = scan,
        waiting = waiting,
        buy = buy,
        open = open,
    }
end

test("only a purchase the auction house confirmed counts, never a bid", function()
    local game = fixture()
    game.house.ConfirmCommoditiesPurchase(ITEM, 5)
    equal(game.waiting(), 0)
    game.purchases:commodityDone(false)
    game.purchases:commodityDone(true)
    equal(game.waiting(), 0)
    local revision = game.private.learningRevision or 0
    game.buy(5)
    equal(game.waiting(), 5)
    assert(game.private.learningRevision > revision)
    game.buy(2)
    equal(game.waiting(), 7)
    game.state.auctions = {
        [1] = { itemKey = { itemID = 99 }, buyoutAmount = 500, minBid = 100 },
        [2] = { itemKey = { itemID = 99 }, minBid = 100 },
    }
    game.house.PlaceBid(1, 100)
    game.house.PlaceBid(2, 100)
    game.purchases:auctionDone(1)
    game.purchases:auctionDone(2)
    equal(game.waiting(99), 0)
    game.house.PlaceBid(1, 500)
    equal(game.waiting(99), 0)
    game.purchases:auctionDone(1)
    game.purchases:auctionDone(1)
    equal(game.waiting(99), 1)
end)

test("a purchase survives a reload and is counted once in the mail and in the bags", function()
    local settings = {}
    fixture(settings).buy(4)
    local game = fixture(settings)
    equal(game.waiting(), 4)
    -- The list of the mail is late: it proves nothing yet.
    game.open()
    equal(game.waiting(), 4)
    game.state.mail = { { ITEM, 3 }, { ITEM, 1 } }
    game.private:mailbox("MAIL_INBOX_UPDATE")
    game.pass()
    equal(game.waiting(), 4)
    equal(addon.AuctionPurchases.bought(game.private:record(), ITEM), 0)
    -- Half of it taken: also before the bags are read again.
    game.state.mail, game.state.bags = { { ITEM, 1 } }, { { ITEM, 3 } }
    game.private:dirty("bags")
    equal(game.waiting(), 1)
    game.pass()
    equal(game.waiting(), 1)
    game.state.mail, game.state.bags = {}, { { ITEM, 4 } }
    game.scan()
    equal(game.waiting(), 0)
end)

test("what is taken without a whole read of the mail is not counted again", function()
    local game = fixture()
    game.buy(4)
    -- More mail than the client lists: it is never read whole.
    game.state.mail, game.state.mailTotal = { { ITEM, 4 } }, 90
    game.open()
    equal(game.waiting(), 4)
    game.state.bags = { { ITEM, 3 } }
    game.scan()
    equal(game.waiting(), 1)
    game.private:mailbox("MAIL_CLOSED")
    -- The last one reaches the bags after the mailbox closed.
    game.state.bags = { { ITEM, 4 } }
    game.scan()
    equal(game.waiting(), 0)

    -- Mail read whole, then closed at once after a pickup.
    game = fixture()
    game.state.mail = { { ITEM, 6 } }
    game.open()
    game.buy(2)
    equal(game.waiting(), 8)
    game.state.bags = { { ITEM, 6 } }
    game.private:mailbox("MAIL_CLOSED")
    game.scan()
    equal(game.waiting(), 2)
    -- Loot far from the mailbox takes nothing from it.
    game.state.clock = game.state.clock + 60
    game.state.bags = { { ITEM, 9 } }
    game.scan()
    equal(game.waiting(), 2)
end)

test("a purchase that is not in the mail any more is forgotten in the end", function()
    local game = fixture()
    game.buy(4)
    game.state.now = NOW + addon.AuctionPurchases.delivery + 60
    equal(game.waiting(), 4)
    game.open()
    equal(game.waiting(), 0)
    game.buy(4)
    game.state.now = game.state.now + 31 * 86400
    game.scan()
    equal(game.waiting(), 0)
end)

test("Guidami moves on to the next purchase, then to the mail, then to the craft", function()
    local game = fixture()
    game.api.UnitFactionGroup = function()
        return "Horde"
    end
    game.api.C_Map = {
        GetBestMapForUnit = function()
            return 1454
        end,
        GetMapInfo = function()
            return { parentMapID = 0 }
        end,
    }
    local core = { platform = game.platform, settings = {}, private = game.private, character = "A" }
    core.prices = addon.AuctionPrices.new(core)
    for id = 1, 3 do
        core.prices:store().items[id] = { p = 100, q = 99, t = NOW }
    end
    local view = setmetatable(
        { core = core, farmSource = {}, requestRouteItem = function() end },
        { __index = addon.RewardRecipeMaterialsView }
    )
    view.materialPlace = function() end
    local skill = { id = 164, name = "Blacksmithing", rank = 80, maximum = 150 }
    local function state()
        local reagents = {}
        for id = 1, 3 do
            reagents[id] = { id = id, need = 2, have = game.api.GetItemCount(id) }
        end
        view.evidence = {
            progress = { state = "craft" },
            result = { recipe = { id = 11, name = "R11" }, reagents = reagents, craftCount = 2 },
        }
        return view:pathState(skill, {}, "Horde", 50)
    end
    local L = addon.L
    local step = state()
    equal(#step.lines, 3)
    equal(step.action, "purchase")
    -- One bought: the others are left, that one is ticked at the end.
    game.buy(4, 1)
    step = state()
    equal(step.item, 2)
    equal(#step.lines, 3)
    equal(step.lines[3].id, 1)
    equal(step.lines[3].have, step.lines[3].need)
    -- A part of the last one: the mail is not in the bags.
    game.buy(4, 2)
    game.buy(1, 3)
    step = state()
    equal(step.item, 3)
    equal(step.left, 3)
    equal(step.goal.have, 0)
    equal(step.facts[1][1], L.guidamiFacts.inMailbox)
    equal(step.linesTitle, L.guidamiInMail)
    equal(#step.lines, 2)
    equal(step.next.title, L.professionStepTitles.mailbox)
    game.buy(3, 3)
    step = state()
    equal(step.action, "withdraw")
    equal(step.kind, L.guidamiKinds.mailbox)
    equal(step.title, L.professionStepTitles.mailbox)
    equal(#step.lines, 3)
    -- One left in the mail, then the craft.
    game.state.bags = { { 1, 4 }, { 2, 4 } }
    game.state.mail = { { 3, 4 } }
    game.open()
    step = state()
    equal(step.item, 3)
    equal(step.left, 4)
    game.state.bags[3], game.state.mail = { 3, 4 }, {}
    game.scan()
    equal(state().action, "craft")
end)

test("the stop at the bank does not count what waits in the mail as in the bags", function()
    local core = { platform = fixture().platform, settings = {} }
    core.prices = addon.AuctionPrices.new(core)
    local view = setmetatable({ core = core }, { __index = addon.RewardRecipeMaterialsView })
    -- Ten units: two in the bags, five in the bank, three in the mail.
    local plan = { used = { [ITEM] = 10 }, bank = { [ITEM] = 5 }, mail = { [ITEM] = 3 } }
    plan.missing, plan.made = {}, {}
    local groups = view:procurement({ plan = plan }, 164)
    equal(groups.withdraw[1].missing, 5)
    equal(groups.withdraw[1].have, 2)
    equal(groups.withdraw[1].total, 10)
    -- The mail comes after the bank.
    equal(groups.mail[1].have, 7)
end)

test("the Leatherworking batch counts purchases with the mail already read", function()
    local function plan(record, observation)
        local skill = { id = 165, rank = 210, maximum = 300 }
        local route = addon.RewardRecipeMaterials.leatherworkingRoute(skill, "Horde")
        route.advised, route.target, route.lot, route.firstYellow = true, 225, 10, 230
        route.materials = { { ITEM, 2 }, { 8167, 1 } }
        local current = addon.FarmLeatherworkingSlice.coverage(skill, "Horde", 50, {
            route = route,
            withdrawal = observation,
            capture = {
                rank = 210,
                maximum = 300,
                recipes = {
                    {
                        id = route.recipe.id,
                        difficulty = "optimal",
                        skillUpConfirmed = true,
                        gates = "clear",
                        materials = {
                            { quantity = 2, options = { { id = ITEM } } },
                            { quantity = 1, options = { { id = 8167 } } },
                        },
                    },
                },
            },
            record = record,
        }).current
        return current, addon.RewardRecipeMaterialsView.currentAction(current)
    end
    local bags = { complete = true, observedAt = NOW, containers = { [0] = { slots = {} } } }
    local record = { farmInventory = { bags = bags } }
    local need = {}
    for _, row in ipairs(plan(record).materials) do
        need[row.id] = row.total
    end
    -- One material bought: the other is next, though the mail was never read.
    record.auctionBought = { [ITEM] = { count = need[ITEM], at = NOW } }
    local current, action, material = plan(record)
    equal(current.materials[1].uncovered, nil)
    equal(material.id, 8167)
    assert(action.kind ~= "withdraw")
    -- Both: the mail. Part of one was read there, the rest is on its way.
    record.auctionBought[8167] = { count = need[8167] - 1, at = NOW }
    record.farmInventory.mailbox = { slots = { { id = 8167, count = 1 } }, observedAt = NOW }
    local observations =
        { false, { source = "mailbox", bags = bags, snapshot = record.farmInventory.mailbox } }
    for _, observation in ipairs(observations) do
        current, action = plan(record, observation or nil)
        equal(current.status, "withdraw")
        equal(action.source, "mailbox")
        equal(current.materials[2].reserves.mailbox, need[8167])
        equal(current.materials[2].uncovered, nil)
        local withdrawals = 0
        for _, row in ipairs(current.materials[2].actions) do
            withdrawals = withdrawals + (row.kind == "withdraw" and row.quantity or 0)
        end
        equal(withdrawals, need[8167])
    end
end)
